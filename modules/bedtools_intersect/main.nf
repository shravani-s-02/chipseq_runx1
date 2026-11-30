#!/usr/bin/env nextflow

nextflow.enable.types = true

process BEDTOOLS_INTERSECT {
    label 'process_single'
    container 'ghcr.io/bu-cds-bf528/bedtools:latest'

    input:
    rep1: Path
    rep2: Path

    output:
    file("repr_peaks.bed")

    script:
    // Keep each rep1 peak that overlaps any rep2 peak (>= 1 bp), reported once
    """
    bedtools intersect -a ${rep1} -b ${rep2} -u > repr_peaks.bed
    """

    stub:
    """
    touch repr_peaks.bed
    """
}
