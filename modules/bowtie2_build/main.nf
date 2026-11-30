#!/usr/bin/env nextflow

nextflow.enable.types = true

process BOWTIE2_BUILD {
    label 'process_high'
    container 'ghcr.io/bu-cds-bf528/bowtie2:latest'

    input:
    genome: Path

    output:
    record(name: genome.baseName, index: file("bowtie2_index"))

    script:
    """
    mkdir bowtie2_index
    bowtie2-build --threads ${task.cpus} ${genome} bowtie2_index/${genome.baseName}
    """

    stub:
    """
    mkdir bowtie2_index
    """
}
