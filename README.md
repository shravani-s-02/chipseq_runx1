# ChIP-seq Analysis of RUNX1 Binding in Breast Cancer Cells

A reproducible, containerized **Nextflow** pipeline that processes RUNX1 ChIP-seq data from MCF-7
breast cancer cells, from raw reads to reproducible peaks, gene annotation and motif enrichment. The
peaks are then integrated with RNA-seq data from the original study (Barutcu et al., 2016; GEO
[GSE75070](https://www.ncbi.nlm.nih.gov/geo/query/acc.cgi?acc=GSE75070)).

Built for BF528 (Applications in Translational Bioinformatics) at Boston University.

- Project instructions: [Project 3 ChIPseq](https://bu-bioinfo.github.io/bf528/projects/project_3_chipseq/)

## Highlights

- 21 modular Nextflow DSL2 processes using static typing and record-based channels
- Every step runs in a pinned Singularity container; matching conda environments are in `env/`
- Runs on an SGE HPC cluster, and `-stub-run` checks the workflow logic without running any tools
- Reproducible peaks are kept by reciprocal overlap between replicates, with ENCODE blacklist filtering
- Downstream report (`report.ipynb` / `report.html`) compares the results against the published study

## Pipeline Overview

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

| Stage | Tools | Key choices |
|---|---|---|
| QC and trimming | FastQC 0.12.1, Trimmomatic 0.40, MultiQC 1.33 | TruSeq3-SE adapters |
| Alignment | Bowtie2 2.5.5, samtools 1.23 | GRCh38 primary assembly |
| Signal QC | deepTools 3.5.6 | 10 kb bins, Pearson correlation; scale-regions ±2 kb, 5 kb gene body |
| Peak calling | HOMER 5.1 | `findPeaks -style factor` with the matched INPUT per replicate |
| Reproducibility | bedtools 2.31.1 | `intersect -f 0.5 -r` (≥50% reciprocal overlap), then `-v` against the ENCODE hg38 blacklist v2 |
| Annotation and motifs | HOMER 5.1 | GENCODE v45 GTF; `findMotifsGenome.pl -size 200 -nomotif` (known motifs) |

## Data

Two RUNX1 IP samples and two input controls (two biological replicates), single-end reads, about
10 to 28M reads per sample. The sample sheets list `name,path`:

- `full_samplesheet.csv`: the full data (default)
- `subsampled_samplesheet.csv`: subsampled reads for quick tests

Reference paths (genome, GTF, blacklist, UCSC gene BED, adapters) are set in `nextflow.config`.

## Usage

Requires Nextflow (≥ 25.x; developed with 26.04) and Singularity.

```bash
# Check the workflow logic without running any tools
nextflow run main.nf -stub-run -output-dir /tmp/stub_results

# Full run on an SGE cluster with containers
nextflow run main.nf -profile cluster,singularity

# Quick test on the subsampled data
nextflow run main.nf -profile cluster,singularity --samplesheet subsampled_samplesheet.csv
```

`resume = true` is set in the config, so the hg38 Bowtie2 index (several hours to build) is reused
on later runs.

## Outputs (`results/`)

| Folder | Contents |
|---|---|
| `multiqc/` | Combined QC report |
| `qc_stats/` | Trimmomatic logs and samtools flagstat per sample |
| `fingerprint/` | deepTools fingerprint plot per sample |
| `bigwig/` | Coverage track per sample |
| `correlation/` | Sample correlation heatmap |
| `profile/` | IP signal profile across gene bodies |
| `peaks/` | Per-replicate peaks, `repr_peaks.bed`, `repr_peaks_filtered.bed` |
| `annotation/` | HOMER-annotated reproducible peaks |
| `motifs/` | HOMER known-motif enrichment results |

## Key Results

- 93.5% to 98.3% of reads mapped to hg38, and 95.6% to 98.9% of reads survived trimming.
- Fingerprint plots show clear IP enrichment over input in both replicates.
- **5,027 reproducible, blacklist-filtered peaks.**
- The IP signal is strongly enriched at transcription start sites, so RUNX1 binds largely at promoters.
- The top four enriched known motifs belong to the **RUNX (Runt) family**, which confirms the IP's
  specificity. bZIP motifs are the main secondary motifs.
- RUNX1 binding at MALAT1 is reproduced. The study's binding/expression overlap analysis (Fig. 2F) is
  also reproduced, with more bound genes found than in the paper. Differences come from hg38 vs hg19,
  the peak caller, and the motif-finding tool; they are discussed in the report.

See `report.html` for the full analysis, figures and discussion.

## Use of AI Assistance

I built the pipeline with help from [Claude Code](https://claude.com/claude-code), Anthropic's AI
coding assistant. Claude wrote the Nextflow modules and workflow wiring and checked the workflow
logic with `-stub-run`. It also helped write the analysis code in `report.ipynb` (data processing and
figure generation). The written interpretation and discussion in the report are my own. I made the analysis decisions: the parameters (e.g. the 50% reciprocal-overlap
threshold, Pearson correlation, known-motif-only search), running the real pipeline on the cluster, and
checking the outputs against the course reference results and the published study. The working
agreements and implementation conventions used with Claude are recorded in `CLAUDE.md`.

## Repository Layout

```
main.nf              # Workflow definition and published outputs
nextflow.config      # Parameters, references, profiles (cluster/singularity/conda/local)
modules/             # One folder per process (main.nf with script and stub)
env/                 # Pinned conda environments matching the container versions
report.ipynb / .html # Analysis report and comparison with the published study
CLAUDE.md            # Implementation conventions and agreements used with Claude Code
specifications.md    # Step-by-step pipeline specification
EXPECTED_OUTPUTS.md  # Expected files and cardinality for each step
```

## Reference

Barutcu AR, et al. *RUNX1 contributes to higher-order chromatin organization and gene regulation in
breast cancer cells.* Biochim Biophys Acta. 2016. GEO: GSE75070.
