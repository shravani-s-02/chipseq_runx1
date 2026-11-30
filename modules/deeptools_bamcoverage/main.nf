#!/usr/bin/env nextflow

nextflow.enable.types = true

record BamIdx {
    name: String
    bam: Path
    bai: Path
}

process BAMCOVERAGE {
    label 'process_medium'
    container 'ghcr.io/bu-cds-bf528/deeptools:latest'

    input:
    aln: BamIdx

    output:
    record(name: aln.name, bw: file("${aln.name}.bw"))

    script:
    """
    bamCoverage -b ${aln.bam} -o ${aln.name}.bw \\
        -p ${task.cpus} --normalizeUsing None --binSize 50
    """

    stub:
    """
    touch ${aln.name}.bw
    """
}
