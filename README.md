# PLINK2 Clump

[![CI](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump/actions/workflows/ci.yml/badge.svg)](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump)](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump/releases)
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25071941.svg)](https://doi.org/10.5281/zenodo.25071941)

## Overview

A Nextflow DSL2 pipeline that finds the independent signals in GWAS summary statistics by LD-based clumping with [PLINK 2](https://www.cog-genomics.org/plink/2.0/postproc#clump) (`--clump`). Each summary statistics file (an "analysis") is clumped chromosome by chromosome against a PLINK LD reference panel; physically overlapping clumps are then merged into loci. You get one table of clumps and one of loci for all analyses, the r2 of each lead variant with its neighbours, a signals-only Manhattan plot per analysis and, optionally, a lookup of every clump and locus in the [NHGRI-EBI GWAS Catalog](https://www.ebi.ac.uk/gwas/). Toolkit category: post-gwas.

## Quick start

```bash
nextflow run PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump -r vX.Y.Z -profile docker -params-file params.yaml
```

`params.yaml`:

```yaml
sumstats_sheet: sumstats_sheet.csv
outdir: results
```

`sumstats_sheet.csv`, with a 1000 Genomes reference split by chromosome:

```
analysis,sumstats,ld_prefix,ld_format
EUR_LDL,/path/to/EUR.LDL.tsv.gz,/path/to/1kg/EUR/EUR.chr{chr}.snp.biallelic.dedup,bfile
AFR_LDL,/path/to/AFR.LDL.tsv.gz,/path/to/1kg/AFR/AFR.chr{chr}.snp.biallelic.dedup,bfile
```

A full example is the test profile: [`conf/test.config`](conf/test.config) and [`tests/data/sumstats_sheet.csv`](tests/data/sumstats_sheet.csv).

## Installation

- [Nextflow](https://www.nextflow.io/) >= 24.04.3
- Docker or Singularity/Apptainer. The container image is `pennbiobank/plink2-clump:<version>`; the version matches the pipeline release tag. It holds PLINK 2, Python 3.12 with pandas, and NEAT-Plots.
- PLINK: v2.0.0-b.1.4 (bioconda `plink2=2.0.0b1.post4`, pinned in `docker/environment.yml`; image label `org.pmbb.plink.version`). CI and the LPC test runs use this version.

## Inputs

- **Sumstats sheet** (`--sumstats_sheet`): a CSV with one row per analysis and the columns
  - `analysis`: a name for the run (letters, digits, `_`, `.`, `-`); output files start with it.
  - `sumstats`: the summary statistics file (local path or URL).
  - `ld_prefix`: the LD reference without its extension. If the reference is split by chromosome, write `{chr}` where the chromosome goes (chromosome 23 becomes `X`); otherwise one fileset is used for every chromosome.
  - `ld_format`: `bfile` (`.bed/.bim/.fam`) or `pfile` (`.pgen/.pvar/.psam`).

  The workbench layout (`analysis,file,ref_prefix,ref_suffix,ref_plink_flag`, with the reference at `<ref_prefix><chr><ref_suffix>`) is still read.
- **Summary statistics**: whitespace-separated text, optionally gzipped, one header row. The defaults read the [I/O standard v0 summary statistics](https://github.com/PMBB-Informatics-and-Genomics/pmbb-geno-pheno-toolkit/blob/main/standards/v0/sumstats.md) (GWAS-SSF) columns `chromosome`, `base_pair_location`, `variant_id`, `p_value`, `effect_allele`, `other_allele`; set `--chr_col`, `--pos_col`, `--id_col`, `--p_col`, `--a1_col`, `--a2_col` for other names. Variants are matched to the LD reference by chromosome, position and alleles (either orientation), so the IDs need not agree; a `chr` prefix is allowed in either file.
- **LD reference**: a PLINK 1 or PLINK 2 fileset of a reference panel close to the GWAS ancestry (for example 1000 Genomes per superpopulation).
- **GWAS Catalog** (optional, `--gwas_catalog_lookup`): the ontology-annotated associations file (v1.0.2 layout, TSV or a zip holding it) given by `--gwas_catalog_file`. If that is unset, the full file is downloaded from the EBI at run time.

## Parameters

<!-- params:start -->
### Inputs

Summary statistics, their LD references and the chromosomes to clump.

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--sumstats_sheet` | string |  | yes | CSV with one row per analysis and columns analysis, sumstats, ld_prefix, ld_format. ld_prefix is the LD reference path without extension; put {chr} where the chromosome goes if the reference is split by chromosome. ld_format is bfile (.bed/.bim/.fam) or pfile (.pgen/.pvar/.psam). The workbench columns (analysis, file, ref_prefix, ref_suffix, ref_plink_flag) are also accepted. |
| `--chromosome_list` | array | `["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22"]` |  | Chromosomes to clump. 23 is X (the {chr} placeholder becomes X). |

### Sumstats columns

Column names in every sumstats file. Defaults are the I/O standard v0 (GWAS-SSF) names.

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--chr_col` | string | `chromosome` |  | Chromosome column (a chr prefix is allowed). |
| `--pos_col` | string | `base_pair_location` |  | Base-pair position column. |
| `--id_col` | string | `variant_id` |  | Variant ID column. Reported as Lead_SNP_Input_ID; matching to the LD reference uses chromosome, position and alleles. |
| `--p_col` | string | `p_value` |  | P-value column. |
| `--a1_col` | string | `effect_allele` |  | Effect allele column. |
| `--a2_col` | string | `other_allele` |  | Other allele column. |

### Clumping

plink2 --clump settings (see the PLINK 2 documentation).

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--clump_p1` | number | `5e-08` |  | P-value threshold for lead (index) variants (--clump-p1). |
| `--clump_p2` | number | `1` |  | P-value threshold for the other variants in a clump (--clump-p2). With 1, reference variants missing from the sumstats near a lead variant are added with p = 0.999 so they can still join clumps. |
| `--clump_r2` | number | `0.25` |  | Minimum r2 with the lead variant to join its clump (--clump-r2); also the r2 floor of the lead-variant LD files. |
| `--clump_kb` | integer | `1000` |  | Maximum distance in kb from the lead variant (--clump-kb); also the window of the lead-variant LD files. |

### GWAS Catalog lookup

Optional lookup of clumps and loci in the NHGRI-EBI GWAS Catalog associations file.

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--gwas_catalog_lookup` | boolean | `false` |  | Look up every clump and locus in the GWAS Catalog. |
| `--gwas_catalog_file` | string |  |  | GWAS Catalog associations file (the ontology-annotated v1.0.2 TSV, or a zip holding it). If unset, it is downloaded from gwas_catalog_url at run time. |
| `--traits_of_interest` | array | `[]` |  | Trait names or EFO IDs (e.g. 'LDL cholesterol', 'EFO_0001065'). Matches are case-insensitive substrings of the catalog's MAPPED_TRAIT and EFO ID, and add the *_In_Traits_Of_Interest columns. |

### Output

Where and how results are written.

| Parameter | Type | Default | Required | Description |
|---|---|---|---|---|
| `--outdir` | string | `results` |  | Output directory. |
| `--publish_dir_mode` | string | `copy` |  | How results are published to outdir. |
<!-- params:end -->

## Outputs

Under `--outdir`:

| Path | Format | What |
|---|---|---|
| `Summary/all_clumps.csv` | csv | Every clump of every analysis: lead variant (`Lead_SNP`, reference ID), `#CHROM` (numeric, X = 23), `POS`, `P`, plink2 clump counts (`TOTAL`, `NONSIG`, `S0.05` ... `S0.0001`), members (`SP2`), `Lead_SNP_Input_ID` (the sumstats ID), `MIN_POS`/`MAX_POS` span, `ANALYSIS` |
| `Summary/all_loci.csv` | csv | Same columns, after merging clumps that overlap on the same chromosome; the lead with the smaller p-value is kept and `SP2`/`TOTAL` are combined |
| `Summary/all_analysis_chr_min_pvals.csv` | csv | Minimum p-value per analysis and chromosome, and whether the chromosome was clumped (`Run Clump`) |
| `Summary/all_{clumps,loci}.gwas_catalog_overlap.csv` | csv | With `--gwas_catalog_lookup`: the tables above plus whether the lead variant's position (`Lead_SNP_Match_With_Previosuly_Known`) or the clump/locus span (`Region_Overlap_With_Previously_Known`) holds a genome-wide significant catalog association, the matches as JSON (trait, EFO ID, position, PMID, study), and the same for `--traits_of_interest` |
| `Summary/gwas_catalog_{clumps,loci}_lookup_count_summary.txt` | other | With `--gwas_catalog_lookup`: counts of the flags above |
| `Clump/Results/<analysis>.{clumps,loci}.csv` | csv | Per-analysis versions of the summary tables |
| `Clump/Output/<analysis>.<chr>.{clumps,log}` | other | Raw plink2 `--clump` output and log per clumped chromosome |
| `Clump/LD/<analysis>.<chr>.vcor` | other | plink2 `--r2-unphased` between each lead variant and its neighbours within `--clump_kb` and r2 >= `--clump_r2` |
| `Plots/<analysis>.{loci,clumps}.png` | png | Signals-only Manhattan plot, one panel per locus or clump, labelled by lead variant. Not written when an analysis has no loci or more than 45 |

The columns are also listed in [`docs/outputs.json`](docs/outputs.json). Chromosomes without a variant below `--clump_p1` are not clumped; an analysis with no such variant on any chromosome has no clump or locus rows and no plots.

Every run also writes `manifest.json` to the output directory. It records the pipeline name and version, the I/O standard version, the start time, the parameters used and a list of the output files. Its format is defined by [`manifest.schema.json`](https://github.com/PMBB-Informatics-and-Genomics/pmbb-geno-pheno-toolkit/blob/main/standards/v0/manifest.schema.json).

## Profiles and platforms

- `docker`, `singularity`: run every task in `pennbiobank/plink2-clump:<version>`.
- `slurm`, `lsf`: generic executors with no queue or account; set those in your own config (`-c`).
- `test`: the small public test run (below). Combine with a container profile: `-profile test,docker`.

Resources come from the nf-core style labels in [`conf/base.config`](conf/base.config); override them by process name in your own config. Tested platforms (`toolkit.yml`): local Docker.

## Testing

```bash
nextflow run . -profile test -stub-run --outdir /tmp/stub   # stub run, no container needed
nf-test test --tag core                                     # core test, Docker
```

The core test clumps three simulated GWAS against the 1000 Genomes panel genotypes and looks the results up in a slice of the GWAS Catalog. All inputs are release assets of [pmbb-nf-toolkit-test-data](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-test-data), read by URL. See [`tests/README.md`](tests/README.md).

## Upgrading

From the legacy `pmbb-nf-toolkit-plink-clump` (versions before v1.0.0, now archived as `pmbb-nf-toolkit-plink-clump-legacy`):

- The pipeline was renamed: run `PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump`. The old name now leads to the archived legacy repository, so `nextflow run .../pmbb-nf-toolkit-plink-clump` keeps running the old code. Pin a release with `-r vX.Y.Z`.
- Free the old copy with `nextflow drop PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink-clump` (or delete `~/.nextflow/assets/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink-clump`).
- The image is `pennbiobank/plink2-clump:<version>`.

From the workbench `Plink_Clump`: the descriptor table is now `--sumstats_sheet` (the old columns still work), `clump_options` and `input_colnames` are flat params (`--clump_p1` ... `--clump_kb`, `--chr_col` ... `--a2_col`) whose column defaults are now the GWAS-SSF names, `my_python`/`my_plink2` are gone (tools come from the container), and Biofilter annotation (`annotate`, `biofilter_*`) was removed. The GWAS Catalog can be a local file (`--gwas_catalog_file`). Outputs go under `--outdir` instead of the launch directory; `Summary/plink_clump_params.json` is replaced by `manifest.json`.

If this pipeline was moved to a new repository or reset (a "swap") and you previously pulled it with Nextflow, the cached copy may be stale. Clear it before running again:

```bash
nextflow drop PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump
```

## Citation

Until a DOI is minted, cite the repository URL and release tag: `https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump`, vX.Y.Z. See [CITATION.cff](CITATION.cff). Please also cite PLINK 2 (Chang et al. 2015, *GigaScience* 4:7) and, if you use the lookup, the GWAS Catalog (Cerezo et al. 2025, *Nucleic Acids Res.* 53:D998).

## Changelog

See [CHANGELOG.md](CHANGELOG.md) and the [GitHub releases](https://github.com/PMBB-Informatics-and-Genomics/pmbb-nf-toolkit-plink2-clump/releases).
