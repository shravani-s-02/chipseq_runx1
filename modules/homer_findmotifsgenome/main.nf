#!/usr/bin/env nextflow

nextflow.enable.types = true

process FIND_MOTIFS_GENOME {
    label 'process_medium'
    container 'ghcr.io/bu-cds-bf528/homer_samtools:latest'

    input:
    peaks: Path
    genome: Path

    output:
    file("motifs")

    script:
    // Known motifs only (-nomotif); -preparsedDir keeps HOMER's background files
    // in the task dir, since the container's install dir is read-only
    """
    mkdir -p preparsed
    findMotifsGenome.pl ${peaks} ${genome} motifs -size 200 -nomotif \\
        -p ${task.cpus} -preparsedDir preparsed
    """

    stub:
    """
    mkdir motifs
    """
}
