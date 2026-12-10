# Build context is docker/ only (CI builds it with `docker build docker/`). Never COPY pipeline
# code here: Nextflow stages bin/ itself.
#
#   docker build -t pennbiobank/plink-clump:<version> docker/
#
# Contents: Python 3.12 + pandas/numpy/matplotlib (micromamba), PLINK 2 (alpha6, generic x86_64
# build so it runs on CPUs without AVX2), NEAT-Plots at a pinned commit (locus plots).
FROM mambaorg/micromamba:1.5.10

ARG PLINK2_URL=https://s3.amazonaws.com/plink2-assets/alpha6/plink2_linux_x86_64_20250129.zip
ARG NEAT_PLOTS_COMMIT=4032a482fdf4e85488b92bce41fb38f6fb4cea94

COPY --chown=$MAMBA_USER:$MAMBA_USER environment.yml /tmp/environment.yml
RUN micromamba install -y -n base -f /tmp/environment.yml && micromamba clean -afy

# The env must be on PATH in the image itself: Singularity/Apptainer skips the micromamba
# entrypoint that activates it under Docker (CONVENTIONS.md, Image rule). PYTHONPATH holds the
# manhattan-plot/ shim the plot script imports as `from manhattan_plot import ManhattanPlot`.
ENV PATH=/opt/conda/bin:$PATH \
    PYTHONPATH=/opt/manhattan-plot \
    MPLBACKEND=Agg \
    MPLCONFIGDIR=/tmp

USER root
# PLINK 2 and NEAT-Plots, fetched with Python so the image needs no curl/unzip/git.
RUN python -c "import urllib.request, sys; urllib.request.urlretrieve(sys.argv[1], '/tmp/plink2.zip')" "${PLINK2_URL}" \
    && python -m zipfile -e /tmp/plink2.zip /usr/local/bin/ \
    && chmod 755 /usr/local/bin/plink2 \
    && rm /tmp/plink2.zip \
    && python -c "import urllib.request, sys; urllib.request.urlretrieve(sys.argv[1], '/tmp/neat.tar.gz')" \
        "https://github.com/PMBB-Informatics-and-Genomics/NEAT-Plots/archive/${NEAT_PLOTS_COMMIT}.tar.gz" \
    && mkdir -p /tmp/neat && tar -xzf /tmp/neat.tar.gz -C /tmp/neat --strip-components=1 \
    && python -m pip install --no-deps --no-cache-dir /tmp/neat \
    && mv /tmp/neat/manhattan-plot /opt/manhattan-plot \
    && rm -rf /opt/manhattan-plot/__pycache__ /tmp/neat /tmp/neat.tar.gz \
    && chmod -R a+rX /opt/manhattan-plot

# Smoke test, last. Exec form skips micromamba's activating SHELL, so this runs the way
# Singularity does; CI runs it again without the entrypoint, as a non-root user.
COPY smoke.sh /usr/local/bin/nftk-smoke
RUN ["/bin/sh", "/usr/local/bin/nftk-smoke"]
