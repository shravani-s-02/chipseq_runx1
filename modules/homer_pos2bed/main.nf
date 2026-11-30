#!/usr/bin/env nextflow

nextflow.enable.types = true

record PeakRec {
    rep: String
    peaks: Path
}

process POS2BED {
    label 'process_single'
    container 'ghcr.io/bu-cds-bf528/homer_samtools:latest'

    input:
    sample: PeakRec

    output:
    record(rep: sample.rep, bed: file("${sample.rep}_peaks.bed"))

    script:
    """
    pos2bed.pl ${sample.peaks} | grep -v '^#' > ${sample.rep}_peaks.bed
    """

    stub:
    """
    touch ${sample.rep}_peaks.bed
    """
}
