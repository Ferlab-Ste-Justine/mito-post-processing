# Ferlab-Ste-Justine/mito-post-processing: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v0.1.0 - 2026-12-18

First version: a Nextflow port of the CQGC scripts behind the _hyperexomeV2-mito_ report (`pipeline.mito.generate_data.py` and `pipeline.mito.make_report.py`), with the same tools, options and report.

### `Changed` from the CQGC scripts

- At a site with several ALT alleles, each allele has its own ANNOVAR annotation. The scripts gave all of them the annotation of the last one.
- The annotation files, the heteroplasmy cutoffs and the path behind the IGV links are parameters.
- IGV reads its reference from the pipeline instead of downloading it.
- IGV runs in a new image with the same IGV version (2.10.0), built from the official release: it no longer needs root.
