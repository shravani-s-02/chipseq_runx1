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
- Use only `params.subsampled_samplesheet` for now. Switch to `params.samplesheet` (full data) only
  when the user asks. Peak calling may need the full data.
- Do not set memory in the config labels. The RAM column in the spec is for documentation only.
- PLOTFINGERPRINT (`modules/deeptools_plotfingerprint`, per sample, input sorted BAM + BAI) is in scope,
  but write it **after** the subsampled run through BAMCOVERAGE works.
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

The spec lists `.yml` env files, but they do not exist. Use the containers above, not conda.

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
- Stubs use `touch` for files and `mkdir` for directory outputs. Their filenames must match the real outputs.
- Sample names from the subsampled sheet carry a `_subset` suffix (e.g. `IP_rep1_subset`).
  Account for this when deriving `rep1`/`rep2` or IP/INPUT for FINDPEAKS pairing.
- MULTIQC input: mix the FastQC zips, Trimmomatic logs (Trimmomatic stderr is redirected to
  `${name}_trim.log`) and flagstat files, then `.collect().map { it.toList() }` into a `List<Path>`.

## Outputs
- `outputDir = params.outdir` (`results/`) is set in `nextflow.config`. Publishing uses the workflow
  `publish:` / `output {}` blocks in `main.nf`, with one subfolder per step: `fastqc/`, `trimmed/`,
  `refs/` (bowtie2 index), `bam/`, `sorted_bam/`, `flagstat/`, `multiqc/` and `bigwig/`.
  Add new steps the same way.
- Files are published as **symlinks** into `work/` by default. Deleting `work/` breaks `results/`.
  Use `workflow.output.mode = 'copy'` only if the user asks; copying duplicates the ~4 GB index.

## Known issues
- The template's `executor { $sge {...} $local {...} }` block triggers "Unrecognized config option"
  warnings on Nextflow 26.04, so `queueSize = 8` is probably not applied. It is untouched pending a decision by the user.
- Course reference outputs to compare against are in `/projectnb/bf528/materials/project-3-chipseq/results/`.
- `/projectnb/bf528/materials/project-3-chipseq/refs/peak_calling_function.nf` is the course's snippet
  for FINDPEAKS IP/INPUT pairing. It splits the name on `_` to get the replicate, runs `groupTuple`,
  and emits `(rep, IP, INPUT)`. It uses untyped tuples, so adapt it to records when using it.
