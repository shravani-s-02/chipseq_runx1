# CLAUDE.md

ChIP-seq Nextflow pipeline (BF528 Project 3). `specifications.md` covers the science, step order,
outputs, tool versions and labels; `EXPECTED_OUTPUTS.md` covers per-step filenames and cardinality.
This file records the implementation details and working agreements that are not in either.

## Environment
- Nextflow 26.04 (conda env `nextflow_latest`), run on the BU SCC. Singularity is at `/usr/local/bin/singularity`.
- Every module sets `nextflow.enable.types = true` (static typing preview). Expect the warning
  "Static typing is a preview feature"; it is harmless.
- Commands:
  - Check workflow logic: `nextflow run main.nf -stub-run`
  - Real run: `nextflow run main.nf -profile cluster,singularity`
- `resume = true` is set in `nextflow.config`, so the hg38 Bowtie2 index (built once, takes hours) is reused.

## Working agreements
- **The user starts real (non-stub) runs.** Claude writes the code and checks it only with `-stub-run`.
- `main.nf` reads the **full data** (`params.samplesheet` = `full_samplesheet.csv`, sample names
  without `_subset`). `params.subsampled_samplesheet` remains in the config for quick tests.
- Do not set memory in the config labels. The RAM column in the spec is for documentation only.
- **Do not edit `specifications.md` unless the user explicitly asks for that specific change.**
  Suggest spec changes in chat instead.
- The process is named `SAMTOOLS_IDX`, not `SAMTOOLS_INDEX`.
- Publish both the unsorted BAM and the sorted BAM + BAI.

## Containers (use in every module's `container` directive)
| Tool | Image |
|---|---|
| FastQC | `ghcr.io/bu-cds-bf528/fastqc:latest` |
| MultiQC | `ghcr.io/bu-cds-bf528/multiqc:latest` |
| Bowtie2 (also includes samtools) | `ghcr.io/bu-cds-bf528/bowtie2:latest` |
| deepTools | `ghcr.io/bu-cds-bf528/deeptools:latest` |
| Trimmomatic | `ghcr.io/bu-cds-bf528/trimmomatic:latest` |
| Samtools | `ghcr.io/bu-cds-bf528/samtools:latest` |
| Bedtools | `ghcr.io/bu-cds-bf528/bedtools:latest` |
| HOMER (+ samtools) | `ghcr.io/bu-cds-bf528/homer_samtools:latest` |

Conda env files matching the spec's version table are in `env/` (one `<tool>.yml` each, conda-forge +
bioconda, versions pinned). `bowtie2.yml` and `homer.yml` also include samtools, matching the containers.
Modules use the containers above; they don't reference `env/` (no `conda` directive) unless the user asks.

## Code conventions
- Labels map to `nextflow.config`: `process_single`, `process_low`, `process_medium` and `process_high`.
  Pass the thread count as `${task.cpus}` to each tool's own flag (`-t`, `-threads`, `--threads`, `-p` or `-@`).
- Data flows between processes as **records**, and each one carries the sample `name` from the CSV:
  - reads: `record(name, fastq)`
  - Bowtie2 index: `record(name: genome.baseName, index: bowtie2_index/)`
  - alignment: `record(name, bam)`
  - indexed alignment: `record(name, bam, bai)`
  - QC outputs: `record(name, zip, html)`, `record(name, fastq, log)` and `record(name, flagstat)`
- Each module declares the record types it consumes. When an upstream record has extra fields,
  map it to the exact shape in `main.nf` before passing it on (see the TRIM to BOWTIE2_ALIGN step).
- Name output files with `${name}`, not after the input file (e.g. `${name}.sorted.bam`).
  The one exception is FastQC's real output, which keeps the fastq basename (picked up with a `*_fastqc.zip` glob).
- When stub-testing after a real run, pass `-output-dir` pointing at a scratch dir so the stub
  placeholders don't overwrite the real outputs in `results/`.
- Stubs use `touch` for files and `mkdir` for directory outputs. Their filenames must match the real outputs.
- Full-data sample names are `IP_rep1`, `INPUT_rep2`, etc. (the subsampled sheet adds `_subset`).
  Split on `_` to get IP/INPUT and `rep1`/`rep2` for FINDPEAKS pairing.
- MULTIQC input: mix the FastQC zips, Trimmomatic logs (Trimmomatic stderr is redirected to
  `${name}_trim.log`) and flagstat files, then `.collect().map { it.toList() }` into a `List<Path>`.

## Parameter choices made with the user (beyond the spec's Validation Table)
- **Correlation:** `multiBigwigSummary bins` (10 kb default bins, `--smartLabels`) on all 4 bigWigs, then
  `plotCorrelation --corMethod ${params.corrtype} --whatToPlot heatmap --plotNumbers`, with `params.corrtype = 'pearson'`.
- **Profile:** `computeMatrix scale-regions -b/-a ${params.window} (2000) --regionBodyLength 5000` over
  `params.ucsc_genes`, run on IP bigWigs only (names starting with `IP`). Then `plotProfile`.
- **Peaks:** `findPeaks <IP_tags> -style factor -i <INPUT_tags>`, otherwise HOMER defaults. `pos2bed.pl`
  output has `#` header lines stripped.
- **Reproducible peaks:** `bedtools intersect -a rep1 -b rep2 -f 0.5 -r -u`, a reciprocal overlap of at
  least 50%, keeping the full rep1 peak coordinates. (The spec says "-r"; the user chose 0.5 for `-f`.)
- **Blacklist:** `bedtools intersect -v` against `params.blacklist`.
- **Annotation:** `annotatePeaks.pl <bed> <genome.fa> -gtf <gtf>` (custom genome, not a HOMER preinstalled one).
- **Motifs:** `findMotifsGenome.pl <bed> <genome.fa> motifs -size 200 -nomotif` (known motifs only).
  `-preparsedDir preparsed` is required because the container's HOMER dir is read-only.
- **IP/INPUT pairing** for FINDPEAKS happens in `main.nf`: collect the TAGDIR records, split each name
  on `_` (field 0 = IP/INPUT, field 1 = rep), and emit `record(rep, ip, control)` per replicate.

## Outputs
Publish **only** the outputs below to `results/` (`outputDir = params.outdir`), using the
`publish:` / `output {}` blocks in `main.nf`, one subfolder each. Don't publish intermediates
(trimmed reads, BAMs, the index, the bigWig summary, matrices, tag dirs).

| Output | Process | Subfolder | Status |
|---|---|---|---|
| MultiQC report | MULTIQC | `multiqc/` | published |
| Trimmomatic logs + flagstat (read by `report.ipynb` for the sequenced/mapped reads table) | TRIM, SAMTOOLS_FLAGSTAT | `qc_stats/` | published |
| Fingerprint plots (per sample) | PLOTFINGERPRINT | `fingerprint/` | published |
| bigWig per sample (needed in Phase 2) | BAMCOVERAGE | `bigwig/` | published |
| Correlation plot | PLOTCORRELATION | `correlation/` | published |
| Signal intensity plot (per IP) | PLOTPROFILE | `profile/` | published |
| Per-replicate peaks | FINDPEAKS | `peaks/` | published |
| Reproducible (`repr_peaks.bed`) + blacklist-filtered (`repr_peaks_filtered.bed`) BEDs | BEDTOOLS_INTERSECT, BEDTOOLS_REMOVE | `peaks/` | published |
| Annotated peaks | ANNOTATE | `annotation/` | published |
| Motif results directory | FIND_MOTIFS_GENOME | `motifs/` (published at `.`) | published |

Every output uses `mode 'copy'` in the `output {}` block, so `results/` holds real files, independent of `work/`.
Give new outputs `mode 'copy'` too.

## Known issues
- The template's `executor { $sge {...} $local {...} }` block triggers "Unrecognized config option"
  warnings on Nextflow 26.04, so `queueSize = 8` is probably not applied. It is untouched pending a decision by the user.
- Course reference outputs to compare against are in `/projectnb/bf528/materials/project-3-chipseq/results/`.
- `/projectnb/bf528/materials/project-3-chipseq/refs/peak_calling_function.nf` is the course's snippet
  for FINDPEAKS IP/INPUT pairing. It splits the name on `_` to get the replicate, runs `groupTuple`,
  and emits `(rep, IP, INPUT)`. It uses untyped tuples, so adapt it to records when using it.
