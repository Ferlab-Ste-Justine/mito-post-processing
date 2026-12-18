# Ferlab-Ste-Justine/mito-post-processing: Reference Data

All the mitochondrial files use the positions of the revised Cambridge Reference Sequence (rCRS, NC_012920.1), which is GRCh38's chrM.

| Parameter                                   | File                                                                      | Source                                                                                                                               |
| ------------------------------------------- | ------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `reference_fasta`, `reference_fasta_fai`    | Genome the CRAMs were aligned to, with its index                          | DRAGEN's reference (`Homo_sapiens_assembly38.fasta`). A CRAM can't be read without it.                                               |
| `mito_fasta`, `mito_fasta_fai`, `mito_dict` | chrM alone, with its index and dictionary                                 | Made from the genome, [see below](#chrm-fasta)                                                                                       |
| `igv_genome`                                | GenBank record of chrM, for the IGV picture                               | Comes with the pipeline (`assets/NC_012920.1.gbk`), from IGV's genome server                                                         |
| `annovar_db`                                | Folder of ANNOVAR databases                                               | [See below](#annovar-databases)                                                                                                      |
| `mlc_scores`                                | Mitochondrial local constraint of each position: position, score          | [Lake et al., 2024](https://doi.org/10.1038/s41586-024-08048-x)                                                                      |
| `mitomap_disease`, `mitomap_polymorphisms`  | Disease-associated variants, and polymorphisms with their frequency (VCF) | [MITOMAP](https://www.mitomap.org/MITOMAP/resources): `disease.vcf` and `polymorphisms.vcf`                                          |
| `gnomad_mito`                               | gnomAD v3.1 chrM sites (VCF, uncompressed)                                | [gnomAD v3.1](https://storage.googleapis.com/gcp-public-data--gnomad/release/3.1/vcf/genomes/gnomad.genomes.v3.1.sites.chrM.vcf.bgz) |
| `clinvar_mito`                              | The `MT` variants of ClinVar, GRCh38 (VCF, uncompressed)                  | [ClinVar](https://ftp.ncbi.nlm.nih.gov/pub/clinvar/vcf_GRCh38/): `clinvar.vcf.gz`, filtered with `bcftools view -r MT`               |
| `inhouse_db_low`, `inhouse_db_high`         | In-house variants at 1-5% heteroplasmy, and at 5% or more                 | [See below](#in-house-databases)                                                                                                     |

MITOMAP and ClinVar change often. Keep the date in the file name, as in `disease_2024-10-08.vcf`: `pipeline_info/params_*.json` then tells which version each report used.

## chrM FASTA

```bash
samtools faidx Homo_sapiens_assembly38.fasta chrM > Homo_sapiens_assembly38.chrM.fasta
samtools faidx Homo_sapiens_assembly38.chrM.fasta
gatk CreateSequenceDictionary -R Homo_sapiens_assembly38.chrM.fasta
```

## ANNOVAR databases

The folder needs three files:

- `GRCh37_MT_ensGene.txt` and `GRCh37_MT_ensGeneMrna.fa`: the mitochondrial genes of Ensembl. Despite their name, their positions are the rCRS's, so they suit GRCh38's chrM.
- `GRCh37_MT_dbnsfp41c2.txt`: the mitochondrial variants of dbNSFP 4.1c.

> [!WARNING]
> The databases must name the chromosome `M`. ANNOVAR drops the `chr` of `chrM` but doesn't take `M` and `MT` as the same chromosome: with `MT` in the databases, it reports every variant as intergenic, without an error.

The gene files come with ANNOVAR, in its `humandb/` folder, and name the chromosome `MT`. Both must be changed. With only the first one changed, the amino acid changes are `UNKNOWN`:

```bash
awk 'BEGIN { FS = OFS = "\t" } { $3 = "M"; print }' humandb/GRCh37_MT_ensGene.txt > annovar_humandb/GRCh37_MT_ensGene.txt
sed 's/exon at MT:/exon at M:/' humandb/GRCh37_MT_ensGeneMrna.fa > annovar_humandb/GRCh37_MT_ensGeneMrna.fa
```

ANNOVAR doesn't offer `GRCh37_MT_dbnsfp41c2` for download. It is the `MT` part of `hg38_dbnsfp41c`:

```bash
annotate_variation.pl -buildver hg38 -downdb -webfrom annovar dbnsfp41c humandb/
awk 'BEGIN { FS = OFS = "\t" } NR == 1 { print } $1 == "MT" { $1 = "M"; print }' \
    humandb/hg38_dbnsfp41c.txt > annovar_humandb/GRCh37_MT_dbnsfp41c2.txt
```

dbNSFP 4.1c only covers positions 3307 to 14673. The variants outside of it, _MT-CYB_'s included, have no prediction score.

## In-house databases

Two tab-separated files without a header. Each row is a variant: position, REF, ALT and the samples that carry it, separated by commas.

```
310	T	TC	SAMPLE1,SAMPLE2
```

The report gives the number of carriers in each file, the number of distinct samples in both, and the carriers at 5% or more. The pipeline doesn't update these files.
