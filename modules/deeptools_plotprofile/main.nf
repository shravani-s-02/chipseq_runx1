#!/usr/bin/env nextflow

nextflow.enable.types = true

record MatrixRec {
    name: String
    matrix: Path
}

process PLOTPROFILE {
    label 'process_high'
    container 'ghcr.io/bu-cds-bf528/deeptools:latest'

    input:
    sample: MatrixRec

    output:
    record(name: sample.name, png: file("${sample.name}_signal_coverage.png"))

    script:
    """
    plotProfile -m ${sample.matrix} -o ${sample.name}_signal_coverage.png
    """

    stub:
    """
    touch ${sample.name}_signal_coverage.png
    """
}
