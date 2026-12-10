# Tests

| Layer | Command | Runs in CI |
|---|---|---|
| Pipeline test, `core` tag | `nf-test test --tag core` | every PR |
| Stub run | `nextflow run . -profile test -stub-run --outdir /tmp/stub` | every PR |

The `core` test (`main.nf.test`) runs the `test` profile (`conf/test.config`): three simulated GWAS (EUR qt1 as pfile, EUR bt1 as bfile, AFR bt2 as pfile) clumped on chromosomes 1, 10, 19 and 22 against the 1000 Genomes panel genotypes, then looked up in the panel slice of the GWAS Catalog. It checks that the planted regions (PCSK9, TCF7L2, APOE, APOL1) come out as loci and snapshots the summary tables, the per-analysis clumps/loci and the lead-variant LD files. Plots are checked for existence only.

## Test data feasibility (OVERHAUL_PLAN §7a)

| Item | Value |
|---|---|
| Dataset | `CORE_SIM_SUMSTATS_PANEL` (`core-sim-sumstats-panel-v1`: three of the GWAS-SSF sumstats files), `CORE_1KG_HG38_PANEL_GENO` (`core-1kg-hg38-panel-geno-v1`: the all-sample `core_1kg_hg38_panel` pgen and bed filesets as the LD reference), `REF_GWAS_CATALOG` (`ref-gwas-catalog-v1`: `ref_gwas_catalog_panel.zip`). Only `tests/data/sumstats_sheet.csv` is in this repo |
| Source and licence | 1000 Genomes 30x NYGC phased panel (IGSR open); sumstats simulated from its LD by the test-data repo (no real or PMBB-derived values); GWAS Catalog release 2026-11-19 sliced to the panel regions (EMBL-EBI Terms of Use, attribution) |
| Size | about 60 MB downloaded (pgen/pvar/psam 14 MB, bed/bim/fam 22 MB, sumstats 5.5 MB, catalog 2.2 MB) |
| CI runtime | `core` nf-test about 45-60 s locally with Docker (inputs read by URL from the release assets) |
| §7a option used | Reuse: shared release assets of `pmbb-nf-toolkit-test-data` (option 1, public subset; no new dataset) |

The legacy workbench `test_data/` held the SAIGE example genotypes (`genotype_100markers_2chr`, public, GPL-3.0; fake coordinates) and sumstats simulated on them. Nothing was PMBB-derived. They are not used: the 1000G panel has real GRCh38 coordinates, which the GWAS Catalog lookup needs.
