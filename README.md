# Ferlab-Ste-Justine/mito-post-processing

## Introduction

**Ferlab-Ste-Justine/mito-post-processing** is a bioinformatics pipeline for mitochondrial DNA (chrM). From the DRAGEN CRAM and small-variant VCF of each sample, it produces an Excel report with the variants to look at first, the quality control, all the annotated variants, the large deletions, the haplogroup and a picture of the alignments.

It is a port of the CQGC scripts behind the _hyperexomeV2-mito_ report: same tools, same options and same report.

## Pipeline summary

For each sample:

1. Extract the chrM reads from the CRAM ([SAMtools](https://www.htslib.org/))
2. Quality control: mapping (SAMtools flagstat), depth ([GATK](https://gatk.broadinstitute.org/) DepthOfCoverage) and duplicates (GATK MarkDuplicates)
3. Haplogroup and contamination (haplochecker, from [mtDNA-Server](https://mtdna-server.uibk.ac.at/))
4. Large deletions ([eKLIPse](https://github.com/dooguypapua/eKLIPse))
5. Picture of the alignments ([IGV](https://igv.org/))
6. Extract the chrM variants from the VCF ([BCFtools](https://www.htslib.org/)) and annotate them ([ANNOVAR](https://annovar.openbioinformatics.org/): genes and dbNSFP)
7. Write the report. It adds the MLC score, MITOMAP, gnomAD, ClinVar and in-house data to the variants.

## Usage

Run the pipeline on the test dataset with Docker:

```bash
nextflow run . -profile test,docker --outdir results
```

Run it on your own samples:

```bash
nextflow -c application.config run Ferlab-Ste-Justine/mito-post-processing \
    -r main \
    --input samplesheet.csv \
    --outdir results \
    -params-file params.json
```

For more details, see:

- [docs/pipeline_summary.md](docs/pipeline_summary.md) for what the pipeline does and why, in simple terms
- [docs/usage.md](docs/usage.md) for the samplesheet, the parameters and the access to the private images
- [docs/reference_data.md](docs/reference_data.md) for the reference files and how to get them
- [docs/output.md](docs/output.md) for the report and the other output files

## Credits

Ferlab-Ste-Justine/mito-post-processing was written by Julien Tremblay, from the scripts of the CQGC.

We would like to thank the entire Ferlab team and its partners for their support and collaboration in the development of this pipeline.

## Contributions and Support

If you would like to contribute to this pipeline, please see the [contributing guidelines](.github/CONTRIBUTING.md).

## Citations

An extensive list of references for the tools used by the pipeline can be found in the [`CITATIONS.md`](CITATIONS.md) file.

This pipeline uses code and infrastructure developed and maintained by the [nf-core](https://nf-co.re) community, reused here under the [MIT license](https://github.com/nf-core/tools/blob/main/LICENSE).

> **The nf-core framework for community-curated bioinformatics pipelines.**
>
> Philip Ewels, Alexander Peltzer, Sven Fillinger, Harshil Patel, Johannes Alneberg, Andreas Wilm, Maxime Ulysse Garcia, Paolo Di Tommaso & Sven Nahnsen.
>
> _Nat Biotechnol._ 2020 Feb 13. doi: [10.1038/s41587-020-0439-x](https://dx.doi.org/10.1038/s41587-020-0439-x).
