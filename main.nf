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
include { PLOTFINGERPRINT }   from './modules/deeptools_plotfingerprint'

workflow {
    main:
    // One record per sample: name (from CSV) + fastq path
    reads_ch = channel.fromPath(params.samplesheet)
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

    // Per-sample fingerprint plot from sorted BAM + BAI
    fingerprint_out = PLOTFINGERPRINT(idx_out)

    publish:
    multiqc     = multiqc_out
    fingerprint = fingerprint_out.map { r -> r.png }
    bigwig      = bw_out.map { r -> r.bw }
}

output {
    multiqc     { path 'multiqc' }
    fingerprint { path 'fingerprint' }
    bigwig      { path 'bigwig' }
}
