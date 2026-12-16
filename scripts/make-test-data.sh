#!/usr/bin/env bash
# Build the pipeline's test dataset (data-test/) from one NA12878 control.
#
# Usage: scripts/make-test-data.sh <chrM.bam> <chrM.vcf> <databases folder> <output folder>
#
# The databases folder holds the files docs/reference_data.md describes, under the names used below.
# Needs samtools, bgzip and tabix. The dataset has no patient data and no trace of where the control
# was sequenced: sample names, read groups, program lines and flow cell IDs are replaced, and the
# in-house databases are made up. Upload it to the S3 path in .github/actions/copy-test-data.
set -euo pipefail

bam=$1
vcf=$2
db=$3
out=$4
fraction=${FRACTION:-0.045} # about 600x from a 13,000x control

mkdir -p "$out"/{bam,cram,vcf,reference/annovar_humandb}
fasta="$out/reference/Homo_sapiens_assembly38.chrM.fasta"

# Reference files
cp "$db"/Homo_sapiens_assembly38.chrM.{fasta,fasta.fai} "$out/reference/"
sed 's/\tUR:[^\t]*//' "$db/Homo_sapiens_assembly38.chrM.dict" > "${fasta%.fasta}.dict"
cp "$db/MLCscores.txt" "$out/reference/"
cp "$db"/disease_*.vcf "$out/reference/mitomap_disease.vcf"
cp "$db"/polymorphisms_*.vcf "$out/reference/mitomap_polymorphisms.vcf"
cp "$db"/clinvarMT_*.vcf "$out/reference/clinvar_mito.vcf"
cp "$db"/annovar_humandb/GRCh37_MT_ensGene{.txt,Mrna.fa} "$out/reference/annovar_humandb/"
# gnomAD and dbNSFP are large: only the positions of the test variants
for file in gnomad.genomes.v3.1.sites.chrM.vcf annovar_humandb/GRCh37_MT_dbnsfp41c2.txt; do
    awk -F'\t' 'NR == FNR { if (!/^#/) pos[$2]; next } /^#/ || $2 in pos' "$vcf" "$db/$file" \
        > "$out/reference/$file"
done

# Alignments: read pairs with both mates on chrM, so that the header only needs chrM
{
    printf '@HD\tVN:1.6\tSO:coordinate\n'
    samtools view -H "$bam" | grep -P '^@SQ\tSN:chrM\t' | cut -f 1-3
    printf '@RG\tID:NA12878\tSM:NA12878\tPL:ILLUMINA\n'
    samtools view -s "42${fraction#0}" "$bam" chrM \
        | awk 'BEGIN { FS = OFS = "\t" }
            $7 == "=" || $7 == "*" {
                split($1, name, ":")
                $1 = "TEST:1:FLOWCELL:" name[4] ":" name[5] ":" name[6] ":" name[7]
                line = $1
                for (i = 2; i <= 11; i++) line = line OFS $i
                for (i = 12; i <= NF; i++) if ($i !~ /^(RG|SA|XA):/) line = line OFS $i
                print line OFS "RG:Z:NA12878"
            }'
} | samtools view --no-PG -C -T "$fasta" -o "$out/cram/NA12878.chrM.cram" -
samtools index "$out/cram/NA12878.chrM.cram"
# The modules' own tests start from a BAM
samtools view --no-PG -b -T "$fasta" -o "$out/bam/NA12878.chrM.bam" "$out/cram/NA12878.chrM.cram"
samtools index "$out/bam/NA12878.chrM.bam"

# Variants: the chrM calls, plus one made-up chr1 call that the pipeline must leave out
{
    grep '^##' "$vcf" | grep -E '^##(fileformat|FILTER|FORMAT|INFO|contig=<ID=chr(1|M),)'
    printf '#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO\tFORMAT\tNA12878\n'
    printf 'chr1\t10000\t.\tA\tG\t50\tPASS\tDP=30\tGT:AF:DP\t0/1:0.5:30\n'
    grep -v '^#' "$vcf"
} | bgzip > "$out/vcf/NA12878.hard-filtered.vcf.gz"
tabix -p vcf "$out/vcf/NA12878.hard-filtered.vcf.gz"

# In-house databases: every third variant of the control, carried by made-up samples
grep -v '^#' "$vcf" | awk -F'\t' -v OFS='\t' 'NR % 3 == 1 { print $2, $4, $5, "INHOUSE1,INHOUSE2" }' \
    > "$out/reference/inhouse_low.txt"
grep -v '^#' "$vcf" | awk -F'\t' -v OFS='\t' 'NR % 3 == 2 { print $2, $4, $5, "INHOUSE2,INHOUSE3,INHOUSE4" }' \
    > "$out/reference/inhouse_high.txt"

# The second row has no labId: it defaults to sample
cat > "$out/samplesheet.csv" << END_SHEET
sample,labId,runName,cram,crai,vcf,tbi
S1,NA12878_LAB,RUN01,data-test/cram/NA12878.chrM.cram,data-test/cram/NA12878.chrM.cram.crai,data-test/vcf/NA12878.hard-filtered.vcf.gz,data-test/vcf/NA12878.hard-filtered.vcf.gz.tbi
S2,,RUN01,data-test/cram/NA12878.chrM.cram,data-test/cram/NA12878.chrM.cram.crai,data-test/vcf/NA12878.hard-filtered.vcf.gz,data-test/vcf/NA12878.hard-filtered.vcf.gz.tbi
END_SHEET
