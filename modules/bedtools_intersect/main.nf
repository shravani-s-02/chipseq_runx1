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
    // Keep each rep1 peak that reciprocally overlaps a rep2 peak by >= 50%, reported once
    """
    bedtools intersect -a ${rep1} -b ${rep2} -f 0.5 -r -u > repr_peaks.bed
    """

    stub:
    """
    touch repr_peaks.bed
    """
}
