# Ferlab-Ste-Justine/mito-post-processing: Usage

## Samplesheet

`--input` is a comma-separated file with a header row and one row per sample:

```csv
sample,labId,runName,cram,crai,vcf,tbi
12345,LAB001,RUN01,/data/12345.cram,/data/12345.cram.crai,/data/12345.hard-filtered.vcf.gz,/data/12345.hard-filtered.vcf.gz.tbi
12346,,RUN01,/data/12346.cram,/data/12346.cram.crai,/data/12346.hard-filtered.vcf.gz,/data/12346.hard-filtered.vcf.gz.tbi
```

| Column    | Required | Description                                                                                                                   |
| --------- | -------- | ----------------------------------------------------------------------------------------------------------------------------- |
| `sample`  | Yes      | Sequencing ID of the sample (the CQGC ID). Each one can be listed once. It names the sample's output folder and its report.   |
| `labId`   | No       | Laboratory ID. It is the name shown in the report, in the pictures and in the names of the other files. Defaults to `sample`. |
| `runName` | Yes      | Sequencing run, shown in the report.                                                                                          |
| `cram`    | Yes      | Alignments on GRCh38, with the mitochondrial genome named `chrM`.                                                             |
| `crai`    | Yes      | Index of the CRAM.                                                                                                            |
| `vcf`     | Yes      | DRAGEN hard-filtered small-variant VCF of this one sample, compressed with bgzip. It must include chrM.                       |
| `tbi`     | Yes      | Index of the VCF.                                                                                                             |

`sample`, `labId` and `runName` can only have letters, digits, `.`, `_` and `-`.

The heteroplasmy of each variant is its `FORMAT/AF`, and its depth is `FORMAT/DP`.

## Running the pipeline

```bash
nextflow run Ferlab-Ste-Justine/mito-post-processing \
    -r main \
    -profile docker \
    --input samplesheet.csv \
    --outdir results \
    -params-file params.json
```

Pass the parameters on the command line or with `-params-file`. Keep `-c` for the resources and the infrastructure: parameters set there don't work reliably.

`params.json` mostly lists the reference files ([reference_data.md](reference_data.md) describes each one):

```json
{
  "reference_fasta": "/ref/Homo_sapiens_assembly38.fasta",
  "reference_fasta_fai": "/ref/Homo_sapiens_assembly38.fasta.fai",
  "mito_fasta": "/ref/mito/Homo_sapiens_assembly38.chrM.fasta",
  "mito_fasta_fai": "/ref/mito/Homo_sapiens_assembly38.chrM.fasta.fai",
  "mito_dict": "/ref/mito/Homo_sapiens_assembly38.chrM.dict",
  "annovar_db": "/ref/mito/annovar_humandb",
  "mlc_scores": "/ref/mito/MLCscores.txt",
  "mitomap_disease": "/ref/mito/disease_2024-10-08.vcf",
  "mitomap_polymorphisms": "/ref/mito/polymorphisms_2024-10-08.vcf",
  "gnomad_mito": "/ref/mito/gnomad.genomes.v3.1.sites.chrM.vcf",
  "clinvar_mito": "/ref/mito/clinvarMT_2024-10-08.vcf",
  "inhouse_db_low": "/ref/mito/Database1.txt",
  "inhouse_db_high": "/ref/mito/Database5.txt",
  "igv_link_cram_path": "/data/{runName}/{sample}/{sample}.cram"
}
```

`nextflow run . --help` lists every parameter. These change the report:

| Parameter                  | Default | Description                                                                                                                                                                    |
| -------------------------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `min_heteroplasmy`         | `0.01`  | Lowest heteroplasmy in the SNVs sheet.                                                                                                                                         |
| `summary_min_heteroplasmy` | `0.05`  | Lowest heteroplasmy in the Summary sheet.                                                                                                                                      |
| `igv_link_cram_path`       | none    | Where the IGV links of the report find each CRAM. `{runName}` and `{sample}` are filled in. The computer that runs IGV must be able to read the path. Without it, no IGV link. |
| `publish_all`              | `false` | Also publish the chrM BAM, the chrM VCF and the duplicate-marked BAM.                                                                                                          |

## Container images

Two images are private packages of the `Ferlab-Ste-Justine` organization on the GitHub Container Registry:

- `annovar`, because ANNOVAR's licence doesn't allow redistribution;
- `lucigvsnapshot`, the CQGC's IGV image.

Log in once on the machine that pulls them, with a GitHub token that has the `read:packages` scope:

```bash
docker login ghcr.io
```

eKLIPse's and IGV's images only work as root: eKLIPse's has one of its programs under `/root`, and IGV's `java` can't be run by other users. The `docker` profile runs these two processes as root, and the files they write are then given back to the user who runs the pipeline. With Singularity or Apptainer, which run as the user, these two processes are expected to fail until the images are fixed.

## Core Nextflow arguments

These options are part of Nextflow and use a _single_ hyphen: `-profile`, `-resume`, `-c`, `-r`. See the [Nextflow documentation](https://www.nextflow.io/docs/latest/reference/cli.html#run).

For reproducible results, give the version of the pipeline with `-r`.
