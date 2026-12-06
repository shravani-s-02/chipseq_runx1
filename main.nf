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
include { MULTIBWSUMMARY }     from './modules/deeptools_multibwsummary'
include { PLOTCORRELATION }    from './modules/deeptools_plotcorrelation'
include { COMPUTEMATRIX }      from './modules/deeptools_computematrix'
include { PLOTPROFILE }        from './modules/deeptools_plotprofile'
include { TAGDIR }             from './modules/homer_maketagdir'
include { FINDPEAKS }          from './modules/homer_findpeaks'
include { POS2BED }            from './modules/homer_pos2bed'
include { BEDTOOLS_INTERSECT } from './modules/bedtools_intersect'
include { BEDTOOLS_REMOVE }    from './modules/bedtools_remove'
include { ANNOTATE }           from './modules/homer_annotatepeaks'
include { FIND_MOTIFS_GENOME } from './modules/homer_findmotifsgenome'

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

    // Sample similarity: all bigWigs -> one summary -> correlation heatmap
    mbws_out = MULTIBWSUMMARY(bw_out.map { r -> r.bw }.collect().map { bws -> bws.toList() })
    corr_out = PLOTCORRELATION(mbws_out, params.corrtype)

    // IP signal over gene bodies (IP bigWigs only)
    matrix_out  = COMPUTEMATRIX(
        bw_out.filter { r -> r.name.startsWith('IP') },
        file(params.ucsc_genes),
        params.window as Integer
    )
    profile_out = PLOTPROFILE(matrix_out)

    // HOMER tag directories from sorted BAMs
    tagdir_out = TAGDIR(sort_out)

    // Pair IP + INPUT per replicate. Names look like IP_rep1 / INPUT_rep1(_subset):
    // field 0 = IP or INPUT, field 1 = rep
    peak_pairs = tagdir_out.collect().flatMap { recs ->
        def tags = recs.toList()
        def reps = tags.collect { r -> r.name.split('_')[1] }.unique().sort()
        reps.collect { rep ->
            def ip      = tags.find { r -> r.name.split('_')[0] == 'IP'    && r.name.split('_')[1] == rep }
            def control = tags.find { r -> r.name.split('_')[0] == 'INPUT' && r.name.split('_')[1] == rep }
            record(rep: rep, ip: ip.tagdir, control: control.tagdir)
        }
    }
    peaks_out = FINDPEAKS(peak_pairs)
    bed_out   = POS2BED(peaks_out)

    // Reproducible peaks: rep1 peaks overlapping rep2, then drop blacklist regions
    rep_beds = bed_out.collect().map { recs ->
        def beds = recs.toList()
        record(
            rep1: beds.find { r -> r.rep == 'rep1' }.bed,
            rep2: beds.find { r -> r.rep == 'rep2' }.bed
        )
    }
    repr_out     = BEDTOOLS_INTERSECT(rep_beds.map { r -> r.rep1 }, rep_beds.map { r -> r.rep2 })
    filtered_out = BEDTOOLS_REMOVE(repr_out, file(params.blacklist))

    // Annotation and known-motif enrichment on the filtered peaks
    annot_out  = ANNOTATE(filtered_out, file(params.genome), file(params.gtf))
    motifs_out = FIND_MOTIFS_GENOME(filtered_out, file(params.genome))

    publish:
    multiqc     = multiqc_out
    qc_stats    = trim_out.map { r -> r.log }.mix(flagstat_out.map { r -> r.flagstat })
    fingerprint = fingerprint_out.map { r -> r.png }
    bigwig      = bw_out.map { r -> r.bw }
    correlation = corr_out
    profile     = profile_out.map { r -> r.png }
    peaks       = peaks_out.map { r -> r.peaks }
    repr_peaks  = repr_out.mix(filtered_out)
    annotation  = annot_out
    motifs      = motifs_out
}

output {
    multiqc     { path 'multiqc'; mode 'copy' }
    qc_stats    { path 'qc_stats'; mode 'copy' }
    fingerprint { path 'fingerprint'; mode 'copy' }
    bigwig      { path 'bigwig'; mode 'copy' }
    correlation { path 'correlation'; mode 'copy' }
    profile     { path 'profile'; mode 'copy' }
    peaks       { path 'peaks'; mode 'copy' }
    repr_peaks  { path 'peaks'; mode 'copy' }
    annotation  { path 'annotation'; mode 'copy' }
    motifs      { path '.'; mode 'copy' }
}
