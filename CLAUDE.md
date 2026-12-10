# pmbb-nf-toolkit-plink2-clump

## Contract
- Every process: one resource label (process_single|low|medium|high|long|high_memory) and a `stub:` block.
- Params: every param is in nextflow_schema.json with type + description. Output directory is `outdir`.
- No absolute paths, queue names, hostnames or PMBB identifiers. Site config lives in pmbb-nf-toolkit-site.
- Docker build context is docker/ only. Never COPY pipeline code into the image.
- Image works under Singularity: tools on the image's ENV PATH (no entrypoint/activation), `procps` installed, and `docker/smoke.sh` checks every tool and package (CONVENTIONS.md, Image rule).
- manifest.version and process.container carry `// x-release-please-version`. Never edit versions by hand.

## Commands
- Stub: `nextflow run . -profile test -stub-run --outdir /tmp/stub`
- Tests: `nf-test test --tag core` (all: `nf-test test`)
- README tables: `python3 <actions>/actions/readme-tables/schema_to_md.py`
- Scrub: `pre-commit run --all-files`

## PRs
- Title is a Conventional Commit; use `!` for anything VERSIONING.md calls MAJOR.
- Update README prose in the same PR as behaviour/param changes.

## Pipeline notes
- One entry point, `main.nf`. Flow per (analysis, chromosome): `MAKE_CLUMP_CHR_INPUT` (match sumstats to the LD reference by chr/pos/alleles, rename to reference IDs) → `CALL_PLINK_CLUMP` only where the chromosome's min p < `clump_p1` (plink2 errors otherwise) → `COMPUTE_LD_FOR_CLUMP_SNPS`. Per analysis: `MERGE_CLUMP_RESULTS` (clumps + loci) → plots. Then `COMPILE_RESULTS` and the optional catalog lookup.
- The sumstats sheet (`--sumstats_sheet`) is parsed in `main.nf` (`readSumstatsSheet`). `ld_prefix` with `{chr}` = per-chromosome reference; without = one fileset for all chromosomes (plink2 always gets `--chr`). The workbench columns (`file,ref_prefix,ref_suffix,ref_plink_flag`) are still accepted.
- Sumstats column defaults are the I/O standard v0 (GWAS-SSF) names. Chromosome codes may carry `chr` in the sumstats or the reference; plink2 output uses `--output-chr 26`, so `#CHROM` is numeric (X = 23) in every table.
- Inputs can be https URLs: open them with Nextflow `file()`, never `java.io.File`. Tests read sumstats, genotypes and the catalog slice from pmbb-nf-toolkit-test-data release assets; only `tests/data/sumstats_sheet.csv` is in the repo.
- The GWAS Catalog comes from `--gwas_catalog_file` (local or URL); only when it is unset is it downloaded from `--gwas_catalog_url` (live EBI download; never in CI). The separate known/novel lookup (`LD_GWAS_Catalog_Locus.nf`, trait map + Open Targets) is not here: it is the Phase 3b GWAS_Catalog_Lookup tool.
- Biofilter annotation (`annotate`, `biofilter_*`) was removed in the port; plots label loci by lead variant ID.
- Plots (NEAT-Plots, pinned in the Dockerfile) are optional outputs: none when an analysis has no loci or more than 45 (NEAT-Plots' label limit).
- Every output goes under `${params.outdir}` with `mode: params.publish_dir_mode`. Nothing reads files back from the publish dir.
