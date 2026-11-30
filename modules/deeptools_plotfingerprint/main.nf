#!/usr/bin/env nextflow

nextflow.enable.types = true

record BamIdx {
    name: String
    bam: Path
    bai: Path
}

process PLOTFINGERPRINT {
    label 'process_medium'
    container 'ghcr.io/bu-cds-bf528/deeptools:latest'

    input:
    aln: BamIdx

    output:
    record(name: aln.name, png: file("${aln.name}_fingerprint.png"))

    script:
    """
    plotFingerprint -b ${aln.bam} -o ${aln.name}_fingerprint.png \\
        --labels ${aln.name} -p ${task.cpus}
    """

    stub:
    """
    touch ${aln.name}_fingerprint.png
    """
}
