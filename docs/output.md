# Ferlab-Ste-Justine/mito-post-processing: Output

Each sample has its own folder, named after the `sample` column of the samplesheet. The report has the same name. The other files are named after `labId`.

```
{outdir}
├── {sample}/
│   ├── {sample}.chrM.xlsx                        the report
│   ├── annovar/{labId}.GRCh37_MT_multianno.{vcf,txt}
│   ├── eklipse/eKLIPse_{deletions,genes}.csv, eKLIPse_{labId}.png
│   ├── gatk4/{labId}.sample_{summary,statistics}, {labId}.markdup.bam.metrics
│   ├── haplochecker/{labId}.{contamination,haplogrep,hsd}.txt
│   ├── igv/{labId}.png
│   └── samtools/{labId}.flagstat
└── pipeline_info/
```

With `--publish_all`, the folders also have the chrM BAM (`samtools/`), the chrM VCF (`bcftools/`), the duplicate-marked BAM (`gatk4/`) and every other file the tools write.

## Report

The report is an Excel workbook with five sheets.

### Summary

The variants to look at first: those at 5% heteroplasmy or more (`--summary_min_heteroplasmy`) that meet at least one of these conditions:

- MITOMAP gives them the status `Cfrm-[P]` or `Cfrm-[LP]` (confirmed pathogenic or likely pathogenic);
- ClinVar classes them as pathogenic, likely pathogenic, of uncertain significance, or with conflicting classifications of pathogenicity.

`Found in` lists the in-house samples that carry the variant at 5% or more, or `NEW` when there is none.

The IGV picture and the plot of the deletions are below the table.

### QC

| Table                | Content                                                                                                                    |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| Mapping and coverage | Reads and mapping rates (SAMtools flagstat), mean depth and percentage of bases above 10 to 10,000x (GATK DepthOfCoverage) |
| MarkDuplicates       | Duplicates, one row per library                                                                                            |
| Haplogroup           | haplochecker's contamination status, and the haplogroup and level of the major and minor components                        |

All of them only cover the reads extracted from chrM. The depth only counts reads with a mapping quality of 20 or more.

### SNVs

All the SNVs and indels at 1% heteroplasmy or more (`--min_heteroplasmy`), by position, with one row per ALT allele.

| Columns                                       | Source                                                                                                             |
| --------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| `CHROM` to `Status`, `GT`, `DP`, `HF`         | DRAGEN VCF. `Status` is its `FILTER` and `HF`, the heteroplasmy, its `AF`                                          |
| `IGV link`                                    | Opens the CRAM at the variant in an IGV that is running on the same computer. Empty without `--igv_link_cram_path` |
| `Func.ensGene` to `AAChange.ensGene`          | ANNOVAR: region, gene and effect on the protein                                                                    |
| `MLC`                                         | Mitochondrial local constraint score of the position                                                               |
| `SIFT` to `LIST-S2`                           | dbNSFP predictions                                                                                                 |
| `Mitomap\|...`, `gnomad\|...`, `Clinvar\|...` | Matched on position, REF and ALT                                                                                   |
| `dbSNP ID`                                    | ClinVar's `RS`, so it is empty for a variant that isn't in ClinVar                                                 |
| `InHouse 1-5%`, `InHouse 5%+`                 | Number of in-house samples that carry the variant in each heteroplasmy range                                       |
| `InHouse total`                               | Number of distinct samples in the in-house files. A sample without any variant in them isn't counted               |
| `Type`                                        | `SNV` when REF and ALT have the same length, otherwise `InDel`                                                     |
| `Haplo`                                       | The sample's major haplogroup, on the variants that define it                                                      |
| `Franklin`                                    | Opens the variant in Franklin                                                                                      |

### eKLIPse

The deletions found by eKLIPse with their frequency, its table of genes, and its Circos plot.

### IGV

The picture of the alignments over the whole chrM.

## Pipeline information

`pipeline_info/` has what is needed to reproduce the run and to look into problems: the parameters (`params_*.json`), the configuration (`configs/`), the versions of the tools (`mito-post-processing_software_versions.yml`), the log (`nextflow.log`), and Nextflow's execution reports.
