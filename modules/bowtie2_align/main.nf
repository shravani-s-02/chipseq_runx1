#!/usr/bin/env nextflow

nextflow.enable.types = true

record FastqRec {
    name: String
    fastq: Path
}

record BowtieIndex {
    name: String
    index: Path
}

process BOWTIE2_ALIGN {
    label 'process_high'
    container 'ghcr.io/bu-cds-bf528/bowtie2:latest'

    input:
    reads: FastqRec
    idx: BowtieIndex

    output:
    record(name: reads.name, bam: file("${reads.name}.bam"))

    script:
    """
    bowtie2 -p ${task.cpus} -x ${idx.index}/${idx.name} -U ${reads.fastq} \\
        | samtools view -bS - > ${reads.name}.bam
    """

    stub:
    """
    touch ${reads.name}.bam
    """
}
