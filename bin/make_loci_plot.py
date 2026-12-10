#!/usr/bin/env python3
"""Signals-only Manhattan plot of the clumps or loci of one analysis (NEAT-Plots).

Each clump/locus is labelled with its lead variant. Writes --out (PNG). With no loci, or more
than NEAT-Plots can label (MAX_SIGNALS), it prints why and writes nothing: the plot is optional.
"""
import argparse as ap
import os
import sys

import pandas as pd
from manhattan_plot import ManhattanPlot

# NEAT-Plots' signal_plot_with_specific exits when asked to label more signals than this.
MAX_SIGNALS = 45


def make_parser():
    parser = ap.ArgumentParser()

    parser.add_argument('--analysis', required=True, help='clump analysis nickname')
    parser.add_argument('--loci', required=True, help='csv file with locus coordinates (clumps or loci)')
    parser.add_argument('--sumstats', nargs='+', required=True, help='per-chromosome clump input files (SNP, P, CHR, BP)')
    parser.add_argument('--out', required=True, help='output PNG')

    return parser


# Parse the arguments
args = make_parser().parse_args()
analysis = args.analysis

# Read in the loci coordinates and rename columns
loci_df = pd.read_csv(args.loci).rename(columns={
    'MIN_POS': 'START', 'MAX_POS': 'END',
    'CHR': '#CHROM', 'BP': 'POS'
})
if len(loci_df) == 0:
    print(f'{args.loci}: no clumps or loci; no plot written')
    sys.exit(0)
if len(loci_df) > MAX_SIGNALS:
    print(f'{args.loci}: {len(loci_df)} signals, more than NEAT-Plots can label ({MAX_SIGNALS}); no plot written')
    sys.exit(0)

# Label each signal with its lead variant
loci_df['ID'] = loci_df['Lead_SNP'].astype(str)
print(loci_df)

# Read in and concatenate all summary stats files
df = pd.concat([pd.read_table(f) for f in sorted(args.sumstats)])
temp_file = f'{analysis}.plot_input.tsv'
df.to_csv(temp_file, sep='\t', index=False)

# Start the Manhattan plot object
mp = ManhattanPlot(temp_file, title=f'Significant GWAS Loci for {analysis.replace("_", " ")}')
mp.load_data(delim='\t')
mp.clean_data(col_map={'CHR': '#CHROM', 'BP': 'POS', 'SNP': 'ID'})
mp.get_thinned_data()

# Set plotting parameters
mp.update_plotting_parameters(
    vertical=True,
    merge_genes=True
)

# Make a signals-only plot
mp.signal_plot_with_specific(loci_df, save=args.out)

os.remove(temp_file)
