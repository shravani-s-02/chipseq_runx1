# Provided Diagram

```mermaid
flowchart TD
    samples[/"samplesheet.csv<br>IP & INPUT, rep1 & rep2"/]
    genome[/"params.genome<br>hg38 FASTA"/]
    gtf[/"params.gtf"/]
    blacklist[/"params.blacklist<br>ENCODE blacklist BED"/]
    genebed[/"UCSC hg38 gene BED"/]

    FASTQC["FASTQC"]
    TRIM["TRIMMOMATIC"]
    BUILD["BOWTIE2_BUILD"]
    ALIGN["BOWTIE2_ALIGN"]
    SORT["SAMTOOLS_SORT"]
    INDEX["SAMTOOLS_IDX"]
    FLAGSTAT["SAMTOOLS_FLAGSTAT"]
    MULTIQC["MULTIQC"]
    BAMCOV["BAMCOVERAGE"]
    MBWS["MULTIBWSUMMARY"]
    PLOTCOR["PLOTCORRELATION"]
    CMATRIX["COMPUTEMATRIX"]
    PROFILE["PLOTPROFILE"]
    TAGDIR["MAKETAGDIR"]
    PEAKS["FINDPEAKS"]
    POS2BED["POS2BED"]
    INTERSECT["BEDTOOLS_INTERSECT"]
    FILTER["BEDTOOLS_REMOVE_BLACKLIST"]
    ANNOTATE["ANNOTATEPEAKS"]
    MOTIFS["FINDMOTIFSGENOME"]

    samples --> FASTQC
    samples --> TRIM
    genome --> BUILD
    TRIM -- trimmed reads --> ALIGN
    BUILD -- index --> ALIGN
    ALIGN -- BAM --> SORT
    SORT --> INDEX
    SORT --> FLAGSTAT
    FASTQC -- zip --> MULTIQC
    TRIM -- log --> MULTIQC
    FLAGSTAT --> MULTIQC
    INDEX -- sorted BAM + BAI --> BAMCOV
    BAMCOV -- all bigWigs --> MBWS
    MBWS --> PLOTCOR
    BAMCOV -- IP bigWigs only --> CMATRIX
    genebed --> CMATRIX
    CMATRIX --> PROFILE
    SORT --> TAGDIR
    TAGDIR -- IP + INPUT per replicate --> PEAKS
    PEAKS --> POS2BED
    POS2BED -- rep1 + rep2 BEDs --> INTERSECT
    INTERSECT --> FILTER
    blacklist --> FILTER
    FILTER --> ANNOTATE
    FILTER --> MOTIFS
    genome --> ANNOTATE
    gtf --> ANNOTATE
    genome --> MOTIFS
```


# Objective
The objectve is to analyse the immunopreciptation and control across two replicates aligned to the hg38 refrence genome using ChIP-seq. The pipeline takes the samplesheet containing metadata(IP, input, rep1 and rep2) and hg38 FASTA refrence genome. Build a Bowtie2 index of the refrence genome using BOWTIE2_BUILD and run an intial read quality check using FASTQC.Then trim low quality reads with TRIMMOMATIC and align trimmed reads to hg38 using BOWTIE2_ALIGN. Sort/Index the resulting BAM files using SAMTOOLS_SORT and SAMTOOLS_IDX. Collect the alignment stats using SAMTOOLS_FLAGSTAT and aggregate the log files into a single report using MULTIQC. Generate the bigWig files using BAMCOVERAGE from sorted BAM + BAI files. Compare the similarity across samples in all bigWigs using MULITBWSUMMARY and PLOTCORRECLATION. Summarize the IP signal over hg38 gene annotations using COMPUTEMATRIX and PLOTPROFILE. Create HOMER tag directories using  MAKETAGDIR per replicate for IP and INPUT and call the enriched peaks using FINDPEAKS. Convert the peaks to BED format using POS2BED. Find the reproducible peaks across replicates using BEDTOOLS_INTERSECT and filter out ENCODE blacklist regions by using BEDTOOLS_REMOVE_BLACKLIST.Finally annotate the peaks using the annotated gtf file(ANNOTATEPEAKS) and search for encriched sequence motifs against the refrence genome(FINDMOTIFSGENOME).


# Inputs
There are 4 samples(2 IP and 2 inputs for each replicate), they are recorded in a samplesheet with the columns name and path to the dataset.

# Outputs

Per Sample: 
FASTQC zip and and html, 
FASTQ of trimmed reads, 
BAM file of alignment, 
sorted BAM file of alignemnt, 
indexed sorted BAM file of alignment(BAI file), 
txt file which contains log of alignment, 
bigWig file of the BAMCOVERAGE, 
png of fingerprint plot,
tag directories,
txt of peaks per each IP->rep pair,
bed of peaks per each IP->rep pair,
Signal matrix and profile for each of 2 IP samples

Per pipeline run:
Directory of index of refrence genome,
html report of aggregation of QC,
npz file of summarization of all bigWig files,
png of correlation plot,
bed of intersection of peaks,
bed after removing blacklisted peaks,
txt of annotation of peaks,
directory of motifs found


# Pipeline Steps
## Pipeline Table

| Step | Input type | Depends on |
|---|---|---|
| Reference genome hg38|  |  |
| Indexing of reference genome | FASTA file| Reference genome hg38|
| Samplesheet(csv) | - | - |
| Intial QC (FASTQC)| FASTQ | Samplesheet(csv) |
| Trim low quality reads(TRIMMOMATIC) | FASTQ, adapter FASTA (params.adapter_fa) | Samplesheet(csv) |
| Align trimmed reads to reference genome(BOWTIE2_ALIGN) | Directory(indexed reference genome), FASTQ | Indexing reference genome, Trim low quality reads(TRIMMOMATIC)|
| Sort alignment(SAMTOOLS_SORT) | BAM | Align trimmed reads to reference genome(BOWTIE2_ALIGN) |
| Collect alignment stats(SAMTOOLS_FLAGSTAT) | sorted BAM | Sort alignment (SAMTOOLS_SORT) |
| Intial aggregated QC report(MULTIQC) | FastQC zip, Trimmomatic log, flagstat txt | Intial QC(FASTQC), Trim low quality reads(TRIMMOMATIC), Collect alignment stats(SAMTOOLS_FLAGSTAT)|
| Index sorted alignment(SAMTOOLS_IDX) | sorted BAM | Sort alignment(SAMTOOLS_SORT) |
| Generate bigWig files(BAMCOVERAGE) | sorted BAM + BAI | Index sorted alignment(SAMTOOLS_IDX) |
| Fingerprint plot(PLOTFINGERPRINT) | sorted BAM + BAI | Index sorted alignment(SAMTOOLS_IDX) |
| Compare similarity across bigWigs files(MULTIBWSUMMARY) | bw | Generate bigWig files(BAMCOVERAGE) |
| Correlation Plot(PLOTCORRELATION)| npz | Compare similarity across bigWigs files(MULTIBWSUMMARY) |
| IP signals over hg38(COMPUTEMATRIX) | bw | Generate bigWig files(BAMCOVERAGE) |
| Plot IP signals(PLOTPROFILE) | gz | IP signals over hg38(COMPUTEMATRIX)  |
| Create homer tag directories(MAKETAGDIR) | sorted BAM | Sort alignment(SAMTOOLS_SORT) |
| Identify peaks(FINDPEAKS) | directory | Create homer tag directories(MAKETAGDIR)  |
| Convert peaks to BED(POS2BED)| txt | Identify peaks(FINDPEAKS) | 
| Find intersection of peaks(BEDTOOLS_INTERSECT)| bed | Convert peaks to BED(POS2BED) |
| params.blackist | - | - | 
| Filter out ENCODE blacklisted regions(BEDTOOLS_REMOVE_BLACKLIST)| bed, bed| params.blackist, Find intersection of peaks(BEDTOOLS_INTERSECT)| |
| params.gtf | - | - |
| Annotate the peaks(ANNOTATE_PEAKS)| FASTA, bed, gtf | Reference genome hg38, Filter out ENCODE blacklisted regions(BEDTOOLS_REMOVE_BLACKLIST), params.gtf|
| Find motifs genome(FINDMOTIFSGENOME)| bed, FASTA | Filter out ENCODE blacklisted regions(BEDTOOLS_REMOVE_BLACKLIST), Indexing of reference genome |

# Development Workflow

Every process defines a `stub:` run that produces placeholder output files. All of
the stub runs should use the name from the CSV to identify outputs by their name.

# Environment and Reproducibility

| Tool | Env file | Version |
|---|---|---|
| trimmomatic | trimmomatic.yml | 0.40 |
| fastqc | fastqc.yml | 0.12.1 |
| bowtie2 | bowtie2.yml | 2.5.5 |
| samtools | samtools.yml | 1.23 |
| multiqc | multiqc.yml | 1.33 |
| bedtools | bedtools.yml | 2.31.1 |
| deeptools | deeptools.yml | 3.5.6 |
| homer | homer.yml | 5.1 |

# Resource Requirements

| CPUs | RAM | Label | Rationale |
|---|---|---|---|
| 1 | <1 GB | Single | Operate on small files - SAMTOOLS_IDX, SAMTOOLS_FLAGSTAT, POS2BED, BEDTOOLS_INTERSECT, BEDTOOLS_REMOVE_BLACKLIST, MULTIQC|
| 4 | <2.5GB | Low | FASTQC |
| 8 | 4 - 8 GB | Medium | Sequence processing - TRIMMOMATIC, MAKETAGDIR, FINDPEAKS, BAMCOVERAGE, PLOTFINGERPRINT, ANNOTATEPEAKS, FINDMOTIFSGENOME |
| 16 | 16-32 GB | High | Load large data structures - BOWTIE2_BUILD for hg38, BOWTIE2_ALIGN, SAMTOOLS_SORT, MULTIBWSUMMARY, COMPUTEMATRIX, PLOTCORRELATION, PLOTPROFILE|

# Success Criteria

The stub-run correctly produces named placeholder outputs for each row in the original CSV.

# Out of Scope


# Validation Table
| Step | Parameter justification | Confidence | Validation |
|---|---|---|---|
| Adapter & quality trimming (Trimmomatic) | TruSeq3-SE; ILLUMINACLIP:2:30:10 LEADING:3 TRAILING:3 SLIDINGWINDOW:4:15 MINLEN:36 | High | Check multiqc adapter content adn length distribution before and after trimming |
| Alignment (Bowtie2) | Default (end-to-end, --sensitive), single-end | High |  Confirm alignment rate and check multi mapping vs unique mapping|
| Alignment QC (samtools flagstat + MultiQC) | Default | Medium | In multiqc check that multiqc and low depth libraries are flagged |
| Coverage tracks (deepTools bamCoverage) | --normalizeUsing CPM, --binSize 50 | Low | Inspect bigWigs at positive control loci like RUNX1 targets |
| Sample correlation (multiBigwigSummary + plotCorrelation) | Pearsons correlation | High | Verify biological replicates cluster together and IP is seperated from Input Background |
| Peak calling (HOMER findPeaks) | -style factor transciption factor | Low | Confirm style factor uses narrow settings suited for TF's |
| Reproducible peaks (bedtools intersect) | -r -f 0.5 overlap function | Low | Check rfeciprocal overlap of 0.5 against raw replicate counts |
| Blacklist filtering (bedtools intersect -v) | default | High | Confirm peaks drop modestly in high signal regions |
| Peak annotation (HOMER annotatePeaks) | default| Medium | Verify consistent window definitions |
| Motif finding (HOMER findMotifsGenome) | find given motifs | Medium | Verify background sequence masking and chekc whther know motif enrichment misses any motifs |

