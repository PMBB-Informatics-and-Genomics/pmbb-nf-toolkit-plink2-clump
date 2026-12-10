#!/bin/sh
# Image smoke test (CONVENTIONS.md, Image rule). Runs at build time and again in CI without the
# entrypoint, as a non-root user, the way Singularity runs tasks. Lists every tool the pipeline
# calls and imports every Python package bin/ uses.
set -eu
ps --version >/dev/null   # Nextflow task metrics
bash --version >/dev/null
python --version
plink2 --version
python -c "import numpy, pandas, scipy, matplotlib, seaborn, adjustText, neat_plots; from manhattan_plot import ManhattanPlot"
echo "smoke ok"
