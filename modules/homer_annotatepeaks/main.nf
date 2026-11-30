#!/usr/bin/env nextflow

nextflow.enable.types = true

process ANNOTATE {
    label 'process_medium'
    container 'ghcr.io/bu-cds-bf528/homer_samtools:latest'

    input:
    peaks: Path
    genome: Path
    gtf: Path

    output:
    file("annotated_peaks.txt")

    script:
    """
    annotatePeaks.pl ${peaks} ${genome} -gtf ${gtf} -cpu ${task.cpus} > annotated_peaks.txt
    """

    stub:
    """
    touch annotated_peaks.txt
    """
}
