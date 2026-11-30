#!/usr/bin/env nextflow

nextflow.enable.types = true

include { FASTQC }            from './modules/fastqc'
include { TRIM }              from './modules/trimmomatic'
include { BOWTIE2_BUILD }     from './modules/bowtie2_build'
include { BOWTIE2_ALIGN }     from './modules/bowtie2_align'
include { SAMTOOLS_SORT }     from './modules/samtools_sort'
include { SAMTOOLS_IDX }      from './modules/samtools_idx'
include { SAMTOOLS_FLAGSTAT } from './modules/samtools_flagstat'
include { MULTIQC }           from './modules/multiqc'
include { BAMCOVERAGE }       from './modules/deeptools_bamcoverage'

workflow {
    main:
    // One record per sample: name (from CSV) + fastq path
    reads_ch = channel.fromPath(params.subsampled_samplesheet)
        .splitCsv(header: true)
        .map { row -> record(name: row.name, fastq: file(row.path)) }

    // QC and trimming
    fastqc_out = FASTQC(reads_ch)
    trim_out   = TRIM(reads_ch, file(params.adapter_fa))

    // Index genome once, align trimmed reads
    index_out = BOWTIE2_BUILD(file(params.genome))
    align_out = BOWTIE2_ALIGN(
        trim_out.map { t -> record(name: t.name, fastq: t.fastq) },
        index_out
    )

    // Sort, index, stats
    sort_out     = SAMTOOLS_SORT(align_out)
    idx_out      = SAMTOOLS_IDX(sort_out)
    flagstat_out = SAMTOOLS_FLAGSTAT(sort_out)

    // Aggregate QC: FastQC zips + Trimmomatic logs + flagstat
    multiqc_in = fastqc_out.map { r -> r.zip }
        .mix(trim_out.map { r -> r.log })
        .mix(flagstat_out.map { r -> r.flagstat })
        .collect()
        .map { files -> files.toList() }
    multiqc_out = MULTIQC(multiqc_in)

    // Coverage tracks from sorted BAM + BAI
    bw_out = BAMCOVERAGE(idx_out)

    publish:
    fastqc       = fastqc_out.map { r -> [r.zip, r.html] }
    trimmed      = trim_out.map { r -> [r.fastq, r.log] }
    bowtie2_index = index_out.map { r -> r.index }
    bam          = align_out.map { r -> r.bam }
    sorted_bam   = idx_out.map { r -> [r.bam, r.bai] }
    flagstat     = flagstat_out.map { r -> r.flagstat }
    multiqc      = multiqc_out
    bigwig       = bw_out.map { r -> r.bw }
}

output {
    fastqc        { path 'fastqc' }
    trimmed       { path 'trimmed' }
    bowtie2_index { path 'refs' }
    bam           { path 'bam' }
    sorted_bam    { path 'sorted_bam' }
    flagstat      { path 'flagstat' }
    multiqc       { path 'multiqc' }
    bigwig        { path 'bigwig' }
}
