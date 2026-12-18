# CLAUDE.md

This file gives Claude Code the context it needs to work effectively in this repository.

## Project overview

`Ferlab-Ste-Justine/mito-post-processing` is a Nextflow DSL2 pipeline that turns the DRAGEN CRAM and hard-filtered VCF of each sample into an Excel report on its mitochondrial DNA (chrM): variants, large deletions, haplogroup, quality control and a picture of the alignments.

It is a port of two CQGC Python scripts (`pipeline.mito.generate_data.py`, `pipeline.mito.make_report.py`). v1 keeps their tools, options and report; replacing the tools comes later. `CHANGELOG.md` lists the differences.

The repo follows nf-core conventions, like its companions `snv-post-processing`, `cnv-post-processing`, `quality-control-pipeline` and `seq-data-validation`. It is _not_ a published nf-core pipeline.

Nextflow version range: `>=24.10.5, <26.0.0`. The pipeline version is in `nextflow.config` (`manifest.version`) and `.nf-core.yml` (`template.version`).

## Flow

`main.nf` calls `MITO_POST_PROCESSING` (`workflows/mito_post_processing.nf`). There is no step or tool selection: every sample goes through every process.

```
CRAM ─ SAMTOOLS_VIEW (chrM BAM) ─┬─ SAMTOOLS_FLAGSTAT ──────┐
                                 ├─ GATK4_DEPTHOFCOVERAGE ──┤
                                 ├─ GATK4_MARKDUPLICATES ───┤
                                 ├─ HAPLOCHECKER ───────────┼─ MITO_REPORT (xlsx)
                                 ├─ EKLIPSE ────────────────┤
                                 └─ IGV_SNAPSHOT ───────────┤
VCF ── BCFTOOLS_VIEW (chrM) ──── ANNOVAR_TABLEANNOVAR ──────┘
```

The joins into `MITO_REPORT` drop a sample that misses one of the files. `tests/default.nf.test` and `tests/stub.nf.test` check the number of tasks of each process for that reason.

## Repository layout

```
main.nf                            entry point
workflows/                         MITO_POST_PROCESSING
subworkflows/local/                pipeline initialisation (samplesheet) and completion
modules/local/                     annovar/tableannovar, eklipse, gatk4/depthofcoverage, haplochecker, igv_snapshot, mito_report
modules/nf-core/                   bcftools/view, gatk4/markduplicates, samtools/{flagstat,view}
bin/mito_report.py                 writes the report
conf/modules.config                options, file names and published files of every process
assets/NC_012920.1.gbk             chrM GenBank record for IGV
scripts/make-test-data.sh          builds data-test/
scripts/upload-test-data.sh        copies data-test/ to S3
scripts/run-test-suite.sh          every local check
scripts/run-smoke-tests.sh         full runs to look at, each in its own results_* folder
```

## Things that are easy to break

- **IDs.** `meta.id` is the samplesheet's `sample`, unique, used for the output folder and the report's name. `meta.labId` is shown in the report and names the other files. Two samples can share a `labId`.
- **The BAM's name.** haplochecker and IGV show it, and eKLIPse's tables are looked up by `labId` in the report. `ext.prefix` must stay `meta.labId` for these processes.
- **Root.** eKLIPse's image only works as root, so the `docker` profile sets `containerOptions = '-u 0:0'` for it. Its script gives the files back to the work folder's owner with a `trap`.
- **IGV never fails.** On an error it waits forever on a dialog, so `IGV_SNAPSHOT` has a short `time`. Its default genome must be a local file: without it, IGV tries to download one.
- **eKLIPse's options.** `--nocolor` must be the last one, and `-tmp` and `-out` must differ, because it deletes its `-tmp` folder.
- **Chromosome name in ANNOVAR.** The databases must use `M`. With `MT`, every variant comes out intergenic, without an error. See `docs/reference_data.md`.
- **Several ALT alleles.** ANNOVAR adds one block of INFO fields per ALT, each starting with `ANNOVAR_DATE`. `bin/mito_report.py` splits on it.
- **The report's layout.** The lab reads it as is: keep the sheets, columns, order and cell types.

## Private content

- The ANNOVAR image (`docker.io/ferlabcrsj/annovar`) and its scripts can't be redistributed: never commit them or copy them to a public place.
- Never commit patient data, the real in-house databases or the names of real samples. The test data comes from the NA12878 control, with made-up in-house databases.

## Conventions

- Pass parameters with the command line or `-params-file`. `-c` is for resources and infrastructure.
- `docker.registry` is `quay.io`: an image from Docker Hub needs the `docker.io/` prefix.
- Add or update nf-core modules with `nf-core modules install|update`. `utils_nextflow_pipeline` and `utils_nfschema_plugin` are pinned to the versions `cnv-post-processing` uses: newer ones need a newer Nextflow or nf-schema.
- Local modules emit `versions.yml` to the `versions` topic, and have a `stub:` block and nf-tests.
- `nextflow_schema.json` is the reference for the parameters. Add a new one there, in `nextflow.config` and in `docs/usage.md`.

## Testing

### Test dataset

The tests read `data-test/` in the launch folder (18 MB, not in git). It is stored in `s3://ferlab-public-dataset/nextflow/mito-post-processing/V1/data-test`, a private bucket. In CI, `.github/actions/copy-test-data` downloads it and is the only place with the path. When the version changes, update it there and here.

### Commands

```bash
docker login                                                 # once, for the private ANNOVAR image
nextflow run . -profile test,docker --outdir results         # full test, about 4 minutes
nextflow run . -profile test,docker -stub --outdir results   # wiring only
nf-test test modules/local/mito_report --profile test,docker # one module
scripts/run-test-suite.sh                                    # everything, before a push
scripts/run-smoke-tests.sh                                   # 3 full runs, results to look at
```

nf-test scans the whole project folder: files it can't read, such as root-owned ones in `work/`, stop it.
