# Ferlab-Ste-Justine/mito-post-processing: Pipeline Summary

This page explains what the pipeline does and why it exists, then how its results could be integrated in Radiant. To run it, see [usage.md](usage.md). For the report and the other files, see [output.md](output.md).

## What the pipeline does

For each sample, it answers five questions about the mitochondrial DNA (chrM) and puts the answers in one Excel report:

1. **Is the data good enough?** It checks the read depth, the mapping and the duplicates.
2. **Which small variants are there, and do they matter?** DRAGEN has already called them. The pipeline adds the gene, the effect on the protein, and what MITOMAP, ClinVar, gnomAD and the in-house database know about each one.
3. **Are large pieces of the genome missing?** It looks for large deletions with eKLIPse.
4. **Which maternal lineage (haplogroup) is it, and is the sample contaminated?**
5. **What do the reads look like?** It adds an IGV picture.

The first sheet of the report only lists the variants to look at first: those at 5% or more that MITOMAP or ClinVar flags. It is a shortlist, and someone still has to interpret it.

## Why mitochondria need their own pipeline

- **Variants aren't just at 0, 50 or 100%.** A cell has hundreds to thousands of copies of this DNA, and often only some of them carry the variant (heteroplasmy). The percentage matters clinically. Pipelines for nuclear DNA assume two copies.
- **Large deletions are a common cause of mitochondrial disease**, such as Kearns-Sayre syndrome, and need a dedicated tool.
- **The biology is different.** Mitochondria have their own genetic code, many disease variants are in tRNA genes, and inheritance is maternal. General annotation and inheritance rules don't fit well.
- **The reference databases are specific**, such as MITOMAP and the haplogroup tree.

## Which input to use

Give the pipeline the whole DRAGEN CRAM and the whole `hard-filtered.vcf.gz` of each sample, with their indexes. It extracts chrM from both.

| Input                                      | Works?                                  |
| ------------------------------------------ | --------------------------------------- |
| Whole exome (WES) files                    | Yes. This is what the lab uses.         |
| Whole genome (WGS) files                   | Should work, but not tested.            |
| Files with only chrM                       | Yes, but there is no need to make them. |
| gVCF, CNV or SV VCF, or a multi-sample VCF | No.                                     |

- **chrM must be in the VCF.** Some exome setups only call variants in the target regions, which can leave chrM out. To check a file: `bcftools view -H -r chrM sample.hard-filtered.vcf.gz | wc -l`
- **The CRAM matters as much as the VCF.** Only the small variants come from the VCF. The deletions, the haplogroup, the quality control and the picture come from the reads in the CRAM.

## Integration in Radiant (proposal)

> [!NOTE]
> Nothing here is built or agreed with the Radiant team yet. It is based on the code of `radiant-portal-pipeline` at commit `9eb9331` (2026-08-11). The portal's API and interface weren't looked at.

Radiant would get structured files, not the Excel report, and chrM would have its own path in Radiant. The Excel report would stay as a document attached to the case.

### chrM in Radiant today

Radiant's germline import accepts chrM, and `snv-post-processing` keeps it unless an intervals file leaves it out, so chrM variants may already be in Radiant. But that import assumes two copies of each chromosome:

- **Zygosity:** a variant at 1% is labelled `HET`, like one at 50%.
- **Inheritance:** chrM uses the autosomal tables, so a variant can be called `autosomal_dominant` or inherited from the father.
- **Frequencies:** only the calls with a GQ of 20 or more are counted. DRAGEN gives no GQ to chrM calls, so none is counted.

### Where each result would go

| Result                              | In Radiant                                                                                                                                                  |
| ----------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Small variants                      | A new mitochondrial occurrence table, with the heteroplasmy, depth and filter. The variant and consequence tables stay shared, as for germline and somatic. |
| Large deletions                     | A small table of their own. eKLIPse's frequency needs a warning, because it can be far too low.                                                             |
| Haplogroup, contamination and depth | One summary row per sample                                                                                                                                  |
| MITOMAP, gnomAD chrM and MLC        | Reference tables in Radiant, so they can be updated without running the samples again                                                                       |
| Excel report and IGV picture        | Documents linked to the case                                                                                                                                |

Radiant could also count the carriers of each variant at 1-5% and at 5% or more as samples arrive. That would replace the two frozen in-house files with a database that grows, which the lab asked for.

[journal.md](journal.md) lists what this pipeline would need to add.

### Suggested order

1. The lab validates the Excel report (v1).
2. This pipeline adds the structured files, without changing the report.
3. Radiant adds the task type, the tables and the display, and takes chrM out of the germline import so that variants don't appear twice.

### To settle with the Radiant team

- Do they agree to a separate mitochondrial table? This decides the format of the files to add, so it comes first.
- Do chrM variants already show up in the portal?
- Is chrM named `M` in their ClinVar table? NCBI's file uses `MT`, and a mismatch would lose the annotations without an error.
- Should the samples of the current in-house database be loaded as a starting point?
