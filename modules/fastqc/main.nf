#!/usr/bin/env nextflow

nextflow.enable.types = true

record FastqRec {
    name: String
    fastq: Path
}

process FASTQC {
    label 'process_low'
    container 'ghcr.io/bu-cds-bf528/fastqc:latest'

    input:
    reads: FastqRec

    output:
    record(name: reads.name, zip: file("*_fastqc.zip"), html: file("*_fastqc.html"))

    script:
    """
    fastqc -t ${task.cpus} ${reads.fastq}
    """

    stub:
    """
    touch ${reads.name}_fastqc.zip
    touch ${reads.name}_fastqc.html
    """
}
