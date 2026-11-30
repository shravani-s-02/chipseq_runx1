#!/usr/bin/env nextflow

nextflow.enable.types = true

record BigwigRec {
    name: String
    bw: Path
}

process COMPUTEMATRIX {
    label 'process_high'
    container 'ghcr.io/bu-cds-bf528/deeptools:latest'

    input:
    sample: BigwigRec
    genes: Path
    window: Integer

    output:
    record(name: sample.name, matrix: file("${sample.name}_matrix.gz"))

    script:
    """
    computeMatrix scale-regions -S ${sample.bw} -R ${genes} \\
        -b ${window} -a ${window} --regionBodyLength 5000 \\
        -p ${task.cpus} -o ${sample.name}_matrix.gz
    """

    stub:
    """
    touch ${sample.name}_matrix.gz
    """
}
