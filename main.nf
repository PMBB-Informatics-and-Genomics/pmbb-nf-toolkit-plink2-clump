#!/usr/bin/env nextflow
/*
 * pmbb-nf-toolkit-plink2-clump
 *
 * LD clumping of GWAS summary statistics with plink2 --clump, per analysis and chromosome,
 * against a PLINK LD reference. Clumps are merged into loci (overlapping clumps joined),
 * plotted, and optionally looked up in the GWAS Catalog. See CLAUDE.md and README.md.
 */

nextflow.enable.dsl = 2

include { validateParameters }        from 'plugin/nf-schema'

include { MAKE_CLUMP_CHR_INPUT }      from './modules/make_clump_chr_input'
include { MAKE_MIN_P_TABLE }          from './modules/make_min_p_table'
include { CALL_PLINK_CLUMP }          from './modules/call_plink_clump'
include { COMPUTE_LD_FOR_CLUMP_SNPS } from './modules/compute_ld_for_clump_snps'
include { MERGE_CLUMP_RESULTS }       from './modules/merge_clump_results'
include { COMPILE_RESULTS }           from './modules/compile_results'
include { MAKE_LOCUS_PLOT as PLOT_LOCI }   from './modules/make_locus_plot'
include { MAKE_LOCUS_PLOT as PLOT_CLUMPS } from './modules/make_locus_plot'
include { DOWNLOAD_GWAS_CATALOG }     from './modules/download_gwas_catalog'
include { SPLIT_GWAS_CATALOG_ROWS }   from './modules/split_gwas_catalog_rows'
include { LOOKUP_CLUMPS_IN_CATALOG }  from './modules/lookup_clumps_in_catalog'

/*
 * Sumstats sheet (CSV, one row per analysis):
 *   analysis,sumstats,ld_prefix,ld_format
 * ld_prefix is the LD reference path without extension. If it contains {chr}, the reference is
 * split by chromosome and {chr} is replaced by each chromosome (23 -> X); otherwise it is one
 * fileset for every chromosome. ld_format is bfile (.bed/.bim/.fam) or pfile (.pgen/.pvar/.psam).
 * The workbench layout (analysis,file,ref_prefix,ref_suffix,ref_plink_flag) is also accepted.
 */
def readSumstatsSheet(String sheet) {
    def lines = file(sheet, checkIfExists: true).readLines().findAll { it.trim() && !it.startsWith('#') }
    if (lines.size() < 2) error "sumstats_sheet ${sheet} has no rows"
    def header = lines[0].split(',', -1)*.trim()
    def legacy = header.containsAll(['analysis', 'file', 'ref_prefix', 'ref_suffix', 'ref_plink_flag'])
    def needed = legacy ? [] : ['analysis', 'sumstats', 'ld_prefix', 'ld_format']
    def missing = needed.findAll { !(it in header) }
    if (missing) error "sumstats_sheet ${sheet} is missing columns ${missing} (has ${header})"

    def rows = lines.drop(1).withIndex().collect { line, i ->
        def v = line.replace('${launchDir}', "${workflow.launchDir}").split(',', -1)*.trim()
        if (v.size() != header.size()) error "sumstats_sheet line ${i + 2}: ${v.size()} fields, header has ${header.size()}"
        def r = [header, v].transpose().collectEntries()
        def row = legacy ?
            [analysis: r.analysis, sumstats: r.file, ld_prefix: r.ref_prefix + '{chr}' + r.ref_suffix, ld_format: r.ref_plink_flag.replaceAll('^-+', '')] :
            [analysis: r.analysis, sumstats: r.sumstats, ld_prefix: r.ld_prefix, ld_format: r.ld_format.replaceAll('^-+', '')]
        if (!(row.ld_format in ['bfile', 'pfile'])) error "sumstats_sheet line ${i + 2}: ld_format must be bfile or pfile, not '${row.ld_format}'"
        if (!(row.analysis ==~ /[A-Za-z0-9_.-]+/)) error "sumstats_sheet line ${i + 2}: analysis '${row.analysis}' may only hold letters, digits, '_', '.', '-'"
        row
    }
    def dups = rows*.analysis.countBy { it }.findAll { it.value > 1 }.keySet()
    if (dups) error "sumstats_sheet: duplicate analysis names ${dups}"
    return rows
}

// The three files of one LD reference fileset for a chromosome.
def ldFiles(String prefix, String format, String chr) {
    def p = prefix.replace('{chr}', chr == '23' ? 'X' : chr)
    def exts = format == 'bfile' ? ['.bed', '.bim', '.fam'] : ['.pgen', '.pvar', '.psam']
    return exts.collect { ext -> file(p + ext, checkIfExists: !p.contains('://')) }
}

// MIN_P from a <analysis>.<chr>.min_p.csv (rows ANALYSIS, CHR, MIN_P); 2 when it can't be read.
def readMinP(f) {
    def line = f.readLines().find { it.startsWith('MIN_P,') }
    try { return Double.parseDouble(line.split(',')[1]) } catch (Exception e) { return 2d }
}

workflow {
    validateParameters()

    log.info """\
        pmbb-nf-toolkit-plink2-clump ${workflow.manifest.version}
        ==================================================
        sumstats_sheet     : ${params.sumstats_sheet}
        chromosome_list    : ${params.chromosome_list}
        clump p1 / p2      : ${params.clump_p1} / ${params.clump_p2}
        clump r2 / kb      : ${params.clump_r2} / ${params.clump_kb}
        gwas_catalog_lookup: ${params.gwas_catalog_lookup}
        outdir             : ${params.outdir}
        """.stripIndent()

    def rows = readSumstatsSheet(params.sumstats_sheet.toString())
    def chrs = (params.chromosome_list instanceof Collection ? params.chromosome_list : params.chromosome_list.toString().split(',')).collect { it.toString().trim() }

    // (analysis, chr, sumstats, ld_format, [ld files]) for every analysis x chromosome
    def tasks = []
    rows.each { r -> chrs.each { c -> tasks << [r.analysis, c, file(r.sumstats, checkIfExists: !r.sumstats.contains('://')), r.ld_format, ldFiles(r.ld_prefix, r.ld_format, c)] } }
    inputs = Channel.fromList(tasks)
    ld_ref = inputs.map { a, c, s, fmt, files -> [a, c, fmt, files] }

    MAKE_CLUMP_CHR_INPUT(inputs)

    // plink2 --clump fails when no variant passes clump_p1, so clump only chromosomes that have one
    min_p = MAKE_CLUMP_CHR_INPUT.out.min_p.map { a, c, f -> [a, c, readMinP(f)] }
    to_clump = min_p.filter { a, c, p -> p < params.clump_p1 }.map { a, c, p -> [a, c] }
    MAKE_MIN_P_TABLE(MAKE_CLUMP_CHR_INPUT.out.min_p.map { it[2] }.collect())

    // (analysis, chr, clump input, extract file, ld_format, [ld files])
    clump_in = MAKE_CLUMP_CHR_INPUT.out.clump_input.join(to_clump, by: [0, 1]).join(ld_ref, by: [0, 1])
    CALL_PLINK_CLUMP(clump_in)

    COMPUTE_LD_FOR_CLUMP_SNPS(CALL_PLINK_CLUMP.out.clumps.map { a, c, cl, ex -> [a, c, cl] }.join(ld_ref, by: [0, 1]))

    // per analysis: (analysis, [chr], [clumps], [extract files], [variant maps])
    variant_maps = MAKE_CLUMP_CHR_INPUT.out.variant_map.map { a, c, f -> [a, f] }.groupTuple()
    MERGE_CLUMP_RESULTS(CALL_PLINK_CLUMP.out.clumps.groupTuple().join(variant_maps))

    COMPILE_RESULTS(
        MERGE_CLUMP_RESULTS.out.clumps.map { it[1] }.collect(),
        MERGE_CLUMP_RESULTS.out.loci.map { it[1] }.collect()
    )

    // plots use the clump input of the clumped chromosomes
    plot_sumstats = clump_in.map { a, c, s, ex, fmt, files -> [a, s] }.groupTuple()
    PLOT_LOCI(MERGE_CLUMP_RESULTS.out.loci.join(plot_sumstats), 'loci')
    PLOT_CLUMPS(MERGE_CLUMP_RESULTS.out.clumps.join(plot_sumstats), 'clumps')

    if (params.gwas_catalog_lookup) {
        catalog = params.gwas_catalog_file ?
            Channel.value(file(params.gwas_catalog_file, checkIfExists: !params.gwas_catalog_file.toString().contains('://'))) :
            DOWNLOAD_GWAS_CATALOG()
        SPLIT_GWAS_CATALOG_ROWS(catalog)
        LOOKUP_CLUMPS_IN_CATALOG(SPLIT_GWAS_CATALOG_ROWS.out, COMPILE_RESULTS.out.clumps, COMPILE_RESULTS.out.loci)
    }
}

// manifest.json per the I/O standard v0 (pmbb-geno-pheno-toolkit standards/v0/manifest.schema.json)
def writeRunManifest() {
    def outdir = file(params.outdir)
    def formatOf = { String rel ->
        def name = rel.tokenize('/').last().toLowerCase()
        def ext = name.endsWith('.gz') ? name.tokenize('.')[-2] : name.tokenize('.').last()
        ['tsv', 'csv', 'png', 'html'].contains(ext) ? ext : 'other'
    }
    def skip = ['manifest.json', 'pipeline_report.html', 'pipeline_timeline.html'] as Set
    def outputs = []
    outdir.eachFileRecurse(groovy.io.FileType.FILES) { f ->
        def rel = outdir.relativize(f).toString()
        if (!skip.contains(rel)) outputs << [path: rel, format: formatOf(rel)]
    }
    outputs.sort { it.path }
    def manifest = [
        pipeline   : workflow.manifest.name,
        version    : workflow.manifest.version,
        io_standard: 'v0',
        started    : workflow.start.toString(),
        params     : new TreeMap(params.findAll { k, v -> !(k instanceof String && k.contains('-')) && !(k in ['help', 'helpFull', 'showHidden']) }),
        outputs    : outputs,
    ]
    outdir.resolve('manifest.json').text = groovy.json.JsonOutput.prettyPrint(groovy.json.JsonOutput.toJson(manifest)) + '\n'
}

workflow.onComplete {
    if (workflow.success && !workflow.stubRun) writeRunManifest()
}
