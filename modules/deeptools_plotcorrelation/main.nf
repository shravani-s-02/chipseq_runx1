#!/usr/bin/env nextflow

nextflow.enable.types = true

process PLOTCORRELATION {
    label 'process_high'
    container 'ghcr.io/bu-cds-bf528/deeptools:latest'

    input:
    npz: Path
    corrtype: String

    output:
    file("correlation_plot.png")

    script:
    """
    plotCorrelation -in ${npz} --corMethod ${corrtype} --whatToPlot heatmap \\
        --plotNumbers -o correlation_plot.png
    """

    stub:
    """
    touch correlation_plot.png
    """
}
