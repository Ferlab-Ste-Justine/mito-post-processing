#!/usr/bin/env python3
"""Write the mitochondrial DNA report (xlsx) of one sample.

Port of the CQGC script pipeline.mito.make_report.py (hyperexomeV2-mito report). The workbook keeps
the same sheets, columns, cell types and layout; docs/output.md describes them.
"""

import argparse
import csv
import re
import sys
from datetime import datetime

import xlsxwriter

# SNVs sheet: column title and cell type, in order. "InHouse total" is written as text, as in the
# original report.
SNV_COLUMNS = [
    ("CHROM", str),
    ("POS", int),
    ("REF", str),
    ("ALT", str),
    ("Status", str),
    ("IGV link", "link"),
    ("Func.ensGene", str),
    ("Gene.ensGene", str),
    ("GeneDetail.ensGene", str),
    ("ExonicFunc.ensGene", str),
    ("AAChange.ensGene", str),
    ("GT", str),
    ("DP", int),
    ("HF", float),
    ("MLC", float),
    ("SIFT", str),
    ("SIFT4G", str),
    ("MutationTaster", str),
    ("MutationAssessor", str),
    ("PROVEAN", str),
    ("LIST-S2", str),
    ("Mitomap|PubmedIDs", str),
    ("Mitomap|Disease", str),
    ("Mitomap|DiseaseStatus", str),
    ("Mitomap|AC", int),
    ("Mitomap|AF", float),
    ("gnomad|pon_mt_trna_prediction", str),
    ("gnomad|mitotip_trna_prediction", str),
    ("gnomad|AN", int),
    ("gnomad|AC_hom", int),
    ("gnomad|AC_het", int),
    ("gnomad|AF_hom", float),
    ("gnomad|AF_het", float),
    ("Clinvar|CLNDN", str),
    ("Clinvar|CLNHGVS", str),
    ("Clinvar|CLNSIG", str),
    ("dbSNP ID", str),
    ("InHouse 1-5%", int),
    ("InHouse 5%+", int),
    ("InHouse total", str),
    ("Type", str),
    ("Haplo", str),
    ("Franklin", "link"),
]

# Summary sheet: column title, SNVs column it comes from, cell type
SUMMARY_COLUMNS = [
    ("CHROM", "CHROM", str),
    ("POS", "POS", int),
    ("REF", "REF", str),
    ("ALT", "ALT", str),
    ("GENE", "Gene.ensGene", str),
    ("AAchange", "AAChange.ensGene", str),
    ("DP", "DP", int),
    ("HF", "HF", float),
    ("Mitomap disease", "Mitomap|Disease", str),
    ("Mitomap status", "Mitomap|DiseaseStatus", str),
    ("Clinvar CLNDN", "Clinvar|CLNDN", str),
    ("Clinvar CLNSIG", "Clinvar|CLNSIG", str),
    ("InHouse 1-5%", "InHouse 1-5%", int),
    ("InHouse 5%+", "InHouse 5%+", int),
    ("InHouse total", "InHouse total", int),
    ("Type", "Type", str),
    ("Haplo", "Haplo", str),
    ("Franklin link", "Franklin", "link"),
    ("IGV link", "IGV link", "link"),
    ("Found in", "Found in", str),
]
SUMMARY_WRAPPED = {
    "Mitomap disease",
    "Mitomap status",
    "Clinvar CLNDN",
    "Clinvar CLNSIG",
    "InHouse 1-5%",
    "InHouse 5%+",
    "InHouse total",
    "Franklin link",
}

# ANNOVAR INFO key of each annotation column
ANNOVAR_KEYS = {
    "Func.ensGene": "Func.ensGene",
    "Gene.ensGene": "Gene.ensGene",
    "GeneDetail.ensGene": "GeneDetail.ensGene",
    "ExonicFunc.ensGene": "ExonicFunc.ensGene",
    "AAChange.ensGene": "AAChange.ensGene",
    "SIFT": "SIFT_pred",
    "SIFT4G": "SIFT4G_pred",
    "MutationTaster": "MutationTaster_pred",
    "MutationAssessor": "MutationAssessor_pred",
    "PROVEAN": "PROVEAN_pred",
    "LIST-S2": "LIST-S2_pred",
}

# QC sheet, coverage columns: title and DepthOfCoverage column
COVERAGE_COLUMNS = [
    ("Mean coverage", "mean"),
    ("%_bases > 10", "%_bases_above_10"),
    ("%_bases > 100", "%_bases_above_100"),
    ("%_bases > 500", "%_bases_above_500"),
    ("%_bases > 1000", "%_bases_above_1000"),
    ("%_bases > 5000", "%_bases_above_5000"),
    ("%_bases > 10000", "%_bases_above_10000"),
]
DUPLICATE_COLUMNS = [
    ("Read pairs examined", "READ_PAIRS_EXAMINED"),
    ("Duplicates", "READ_PAIR_DUPLICATES"),
    ("Optical dup", "READ_PAIR_OPTICAL_DUPLICATES"),
    ("% duplication", "PERCENT_DUPLICATION"),
]
HAPLOGROUP_COLUMNS = [
    "Contamination",
    "MajorHG",
    "MajorLevel",
    "MajorSNPs",
    "MajorHGvariants",
    "MinorHG",
    "MinorLevel",
    "MinorSNPs",
    "MinorHGvariants",
    "VerifyScore",
    "meanCovVar",
    "HG_Distance",
]
SEPARATOR = "=" * 60


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--sample", required=True, help="CQGC sample ID")
    parser.add_argument("--lab-id", required=True, help="laboratory ID, shown in the report")
    parser.add_argument("--run-name", required=True)
    parser.add_argument("--flagstat", required=True, help="samtools flagstat output")
    parser.add_argument("--coverage", required=True, help="GATK DepthOfCoverage .sample_summary")
    parser.add_argument("--duplicates", required=True, help="GATK MarkDuplicates metrics")
    parser.add_argument("--contamination", required=True, help="haplochecker .contamination.txt")
    parser.add_argument("--haplogrep", required=True, help="haplochecker .haplogrep.txt")
    parser.add_argument("--hsd", required=True, help="haplochecker .hsd.txt")
    parser.add_argument("--variants", required=True, help="VCF annotated by ANNOVAR")
    parser.add_argument("--deletions", required=True, help="eKLIPse_deletions.csv")
    parser.add_argument("--genes", required=True, help="eKLIPse_genes.csv")
    parser.add_argument("--deletions-plot", required=True, help="eKLIPse Circos plot")
    parser.add_argument("--igv-snapshot", required=True)
    parser.add_argument("--mlc", required=True, help="MLC score per position")
    parser.add_argument("--mitomap-disease", required=True)
    parser.add_argument("--mitomap-polymorphisms", required=True)
    parser.add_argument("--gnomad", required=True)
    parser.add_argument("--clinvar", required=True)
    parser.add_argument("--inhouse-low", required=True, help="in-house variants at 1-5%% heteroplasmy")
    parser.add_argument("--inhouse-high", required=True, help="in-house variants at 5%%+ heteroplasmy")
    parser.add_argument("--min-hf", type=float, default=0.01, help="SNVs sheet cutoff")
    parser.add_argument("--summary-min-hf", type=float, default=0.05, help="Summary sheet cutoff")
    parser.add_argument(
        "--igv-cram-path",
        help="CRAM location for the IGV links; {runName} and {sample} are filled in. No link without it",
    )
    parser.add_argument("--output", required=True)
    return parser.parse_args()


# Input files --------------------------------------------------------------------------------------


def read_flagstat(path):
    """Counts and percentages by category. The lines moved between samtools versions, so they are
    read by label."""
    counts, percents = {}, {}
    with open(path) as handle:
        for line in handle:
            match = re.match(r"(\d+) \+ \d+ ([^(]+?)(?: \((.*))?$", line.strip())
            if match:
                count, label, rest = match.groups()
                counts.setdefault(label, count)
                percents.setdefault(label, (rest or "").split("%")[0].split(" ")[0])
    return {
        "# reads": counts["in total"],
        "Secondary": counts["secondary"],
        "% mapped": percents["mapped"],
        "% Paired": percents["properly paired"],
        "% singletons": percents["singletons"],
    }


def read_table(path, delimiter):
    with open(path, newline="") as handle:
        return list(csv.DictReader(handle, delimiter=delimiter, quoting=csv.QUOTE_NONE))


def read_coverage(path):
    rows = [row for row in read_table(path, ",") if row["sample_id"] != "Total"]
    if len(rows) != 1:
        sys.exit(f"ERROR: {path} has {len(rows)} samples, expected one: {[r['sample_id'] for r in rows]}")
    return rows[0]


def read_duplicates(path):
    """One row per library: the table that follows the '## METRICS CLASS' line."""
    with open(path) as handle:
        lines = [line.rstrip("\n") for line in handle]
    start = next(i for i, line in enumerate(lines) if line.startswith("## METRICS CLASS")) + 1
    end = next((i for i in range(start, len(lines)) if not lines[i]), len(lines))
    return list(csv.DictReader(lines[start:end], delimiter="\t"))


def read_haplogroup_variants(haplogrep, hsd):
    """Major haplogroup of the sample and the (position, ref, alt) of its defining variants."""
    major = next((row for row in read_table(haplogrep, "\t") if row["SampleID"].endswith("_maj")), None)
    if major is None:
        return "", set()
    # Found_Polys lists them as 263G; the .hsd.txt file has the reference base
    found = {m.groups() for m in (re.match(r"(\d+)(\D.*)", p) for p in major["Found_Polys"].split()) if m}
    variants = {
        (int(row["Pos"]), row["Ref"], row["Variant"])
        for row in read_table(hsd, "\t")
        if (row["Pos"], row["Variant"]) in found
    }
    return major["Haplogroup"], variants


def parse_info(info):
    """INFO as a dict. ANNOVAR escapes ; and = inside its values."""
    values = {}
    for field in info.split(";"):
        key, _, value = field.partition("=")
        values[key] = value.replace("\\x3b", ";").replace("\\x3d", "=")
    return values


def read_vcf(path):
    with open(path) as handle:
        for line in handle:
            if line.strip() and not line.startswith("#"):
                yield line.rstrip("\n").split("\t")


def read_variants(path, min_hf):
    """The sample's variants, one per ALT allele at min_hf heteroplasmy or more, by position."""
    variants = {}
    for cols in read_vcf(path):
        chrom, pos, _, ref, alts, _, status, info, fmt, sample = cols[:10]
        call = dict(zip(fmt.split(":"), sample.split(":")))
        # ANNOVAR adds one annotation block per ALT allele, each starting with ANNOVAR_DATE
        blocks = info.split("ANNOVAR_DATE=")[1:]
        for index, alt in enumerate(alts.split(",")):
            fraction = float(call["AF"].split(",")[index])
            if fraction < min_hf:
                continue
            key = (int(pos), ref, alt)
            if key in variants:
                sys.exit(f"ERROR: {chrom}:{pos} {ref}>{alt} is in {path} more than once")
            annotation = parse_info(blocks[index])
            variants[key] = {
                "CHROM": chrom,
                "POS": pos,
                "REF": ref,
                "ALT": alt,
                "Status": status,
                "GT": call["GT"],
                "DP": call["DP"],
                "HF": fraction,
                "Type": "SNV" if len(ref) == len(alt) else "InDel",
                "Franklin": f"https://franklin.genoox.com/clinical-db/variant/snp/chrM-{pos}-{ref}-{alt}-hg38",
                **{column: annotation[name] for column, name in ANNOVAR_KEYS.items()},
            }
    return dict(sorted(variants.items(), key=lambda item: item[0][0]))


# Annotation databases -----------------------------------------------------------------------------


def add_vcf_annotation(variants, path, columns, per_allele=False):
    """Add INFO fields of a database VCF. per_allele: the fields have one value per ALT allele."""
    for cols in read_vcf(path):
        alts = cols[4].split(",")
        for index, alt in enumerate(alts):
            variant = variants.get((int(cols[1]), cols[3], alt))
            if variant is None:
                continue
            info = parse_info(cols[7])
            for column, name in columns.items():
                value = info.get(name, "")
                variant[column] = value.split(",")[index] if per_allele and value else value


def add_mlc(variants, path):
    with open(path) as handle:
        scores = {int(pos): round(float(score), 3) for pos, score in (line.split("\t")[:2] for line in handle)}
    for (pos, _, _), variant in variants.items():
        variant["MLC"] = scores.get(pos, "")


def add_inhouse(variants, low_path, high_path):
    """How many in-house samples carry each variant, in each heteroplasmy range."""
    samples = set()
    for path, column in ((low_path, "InHouse 1-5%"), (high_path, "InHouse 5%+")):
        with open(path) as handle:
            for line in handle:
                pos, ref, alt, carriers = line.rstrip().split("\t")
                carrier_list = carriers.split(",")
                samples.update(carrier_list)
                variant = variants.get((int(pos), ref, alt))
                if variant is not None:
                    variant[column] = len(carrier_list)
                    if path == high_path:
                        variant["Found in"] = carriers
    for variant in variants.values():
        variant.setdefault("InHouse 1-5%", 0)
        variant.setdefault("InHouse 5%+", 0)
        variant.setdefault("Found in", "NEW")
        variant["InHouse total"] = len(samples)


def is_reportable(variant, min_hf):
    """Summary sheet rule: enough heteroplasmy, and confirmed (likely) pathogenic in MITOMAP or
    (likely) pathogenic, conflicting or of uncertain significance in ClinVar."""
    significance = variant.get("Clinvar|CLNSIG", "")
    return variant["HF"] >= min_hf and (
        variant.get("Mitomap|DiseaseStatus") in ("Cfrm-[P]", "Cfrm-[LP]")
        or "pathogenic" in significance.lower()
        or "Uncertain_significance" in significance
    )


# Workbook -----------------------------------------------------------------------------------------


def write_cell(sheet, row, col, value, kind, formats, link_text):
    if kind == "link" and value:
        sheet.write_url(row, col, value, formats["link"], link_text)
    elif kind is str:
        # An empty string, unlike a blank cell, keeps the text of the cell before it from running over
        sheet.write_string(row, col, str(value), formats["center"])
    elif value == "":
        sheet.write_blank(row, col, None, formats["center"])
    else:
        sheet.write_number(row, col, kind(value), formats["center"])


def write_row(sheet, row, values, cell_format, start=0):
    for col, value in enumerate(values, start):
        sheet.write_string(row, col, str(value), cell_format)


def write_qc(sheet, args, formats, coverage, haplogroup):
    flagstat = read_flagstat(args.flagstat)
    sheet.write(0, 0, "Quality control report")
    sheet.write(1, 0, f"Run: {args.run_name}")
    sheet.write(2, 0, f"Sample: {args.lab_id}")
    sheet.write(3, 0, f"Generated: {datetime.now():%Y/%m/%d, %H:%M:%S}")

    sheet.write_string(4, 0, SEPARATOR)
    sheet.write_string(5, 0, "Mapping and coverage", formats["title"])
    write_row(sheet, 6, ["Sample name", *flagstat, *(title for title, _ in COVERAGE_COLUMNS)], formats["header"])
    write_row(
        sheet,
        7,
        [args.lab_id, *flagstat.values(), *(coverage[name] for _, name in COVERAGE_COLUMNS)],
        formats["center"],
    )

    sheet.write_string(9, 0, SEPARATOR)
    sheet.write_string(10, 0, "MarkDuplicates", formats["title"])
    write_row(sheet, 11, [title for title, _ in DUPLICATE_COLUMNS], formats["header"])
    row = 12
    for library in read_duplicates(args.duplicates):
        write_row(sheet, row, [library[name] for _, name in DUPLICATE_COLUMNS], formats["center"])
        row += 1

    row += 1
    sheet.write_string(row, 0, SEPARATOR)
    sheet.write_string(row + 1, 0, "Haplogroup", formats["title"])
    write_row(sheet, row + 2, ["Sample name", *HAPLOGROUP_COLUMNS], formats["header"])
    write_row(sheet, row + 3, [args.lab_id, *(haplogroup[name] for name in HAPLOGROUP_COLUMNS)], formats["center"])
    sheet.set_column(0, 0, 60)
    sheet.set_column(1, 12, 15)


def write_snvs(sheet, variants, formats):
    write_row(sheet, 0, [title for title, _ in SNV_COLUMNS], formats["header"])
    for row, variant in enumerate(variants.values(), 1):
        for col, (title, kind) in enumerate(SNV_COLUMNS):
            link_text = "Franklin link" if title == "Franklin" else title
            write_cell(sheet, row, col, variant.get(title, ""), kind, formats, link_text)
    for first, last, width in (
        (2, 3, 5),
        (4, 5, 12),
        (6, 9, 23),
        (10, 10, 45),
        (11, 12, 8),
        (13, 14, 10),
        (15, 20, 17),
        (21, 22, 20),
        (23, 23, 22),
        (24, 25, 18),
        (26, 27, 30),
        (28, 32, 18),
        (33, 34, 25),
        (35, 35, 20),
        (36, 39, 15),
        (40, 42, 10),
    ):
        sheet.set_column(first, last, width)
    sheet.freeze_panes(1, 4)


def write_summary(sheet, args, variants, formats, coverage):
    sheet.write(0, 0, "Run: ", formats["bold"])
    sheet.write(0, 1, args.run_name, formats["bold"])
    sheet.write(1, 0, "Sample: ", formats["bold"])
    sheet.write(1, 1, args.lab_id, formats["bold"])
    sheet.write_string(2, 0, "Mean coverage:", formats["bold"])
    sheet.write_string(2, 1, coverage["mean"], formats["bold"])
    for col, (title, _, _) in enumerate(SUMMARY_COLUMNS):
        sheet.write_string(3, col, title, formats["header_wrap" if title in SUMMARY_WRAPPED else "header"])

    row = 4
    for variant in variants.values():
        if not is_reportable(variant, args.summary_min_hf):
            continue
        for col, (title, source, kind) in enumerate(SUMMARY_COLUMNS):
            if title == "Found in":
                sheet.write_string(row, col, variant[source], formats["left"])
            else:
                write_cell(sheet, row, col, variant.get(source, ""), kind, formats, title.split(" ")[0])
        row += 1
    sheet.set_column(0, 0, 15)
    sheet.insert_image(row, 0, args.igv_snapshot, {"x_scale": 0.75, "y_scale": 0.75})
    sheet.insert_image(row + 2, 13, args.deletions_plot, {"x_scale": 0.15, "y_scale": 0.15})


def write_deletions(sheet, args, formats):
    with open(args.deletions, newline="") as handle:
        rows = list(csv.reader(handle, delimiter=";"))
    row = 0
    for values in rows:
        if values and values[0] in ("Title", args.lab_id):
            write_row(sheet, row, values, formats["header" if values[0] == "Title" else "center"])
            row += 1
    row += 2
    sheet.insert_image(row, 6, args.deletions_plot, {"x_scale": 0.3, "y_scale": 0.3})

    # eKLIPse separates the header's last columns (Type and one per sample) with commas, not
    # semicolons
    with open(args.genes) as handle:
        rows = list(csv.reader((line.replace('","', '";"') for line in handle), delimiter=";"))
    sample_col = rows[0].index(args.lab_id)
    for index, values in enumerate(rows):
        write_row(sheet, row, [*values[:4], values[sample_col]], formats["center" if index else "header"])
        row += 1
    sheet.set_column(0, 0, 10)
    sheet.set_column(1, 5, 15)
    sheet.set_column(10, 10, 50)


def main():
    args = parse_args()

    variants = read_variants(args.variants, args.min_hf)
    add_mlc(variants, args.mlc)
    add_vcf_annotation(
        variants,
        args.mitomap_disease,
        {
            "Mitomap|PubmedIDs": "PubmedIDs",
            "Mitomap|Disease": "Disease",
            "Mitomap|DiseaseStatus": "DiseaseStatus",
        },
        per_allele=True,
    )
    add_vcf_annotation(
        variants, args.mitomap_polymorphisms, {"Mitomap|AC": "AC", "Mitomap|AF": "AF"}, per_allele=True
    )
    add_vcf_annotation(
        variants,
        args.gnomad,
        {
            f"gnomad|{name}": name
            for name in (
                "pon_mt_trna_prediction",
                "mitotip_trna_prediction",
                "AN",
                "AC_hom",
                "AC_het",
                "AF_hom",
                "AF_het",
            )
        },
    )
    add_vcf_annotation(
        variants,
        args.clinvar,
        {"Clinvar|CLNDN": "CLNDN", "Clinvar|CLNHGVS": "CLNHGVS", "Clinvar|CLNSIG": "CLNSIG", "dbSNP ID": "RS"},
    )
    add_inhouse(variants, args.inhouse_low, args.inhouse_high)

    haplogroup_name, haplogroup_variants = read_haplogroup_variants(args.haplogrep, args.hsd)
    cram = args.igv_cram_path
    if cram:
        cram = cram.replace("{runName}", args.run_name).replace("{sample}", args.sample)
    for key, variant in variants.items():
        variant["Haplo"] = haplogroup_name if key in haplogroup_variants else ""
        if cram:
            variant["IGV link"] = (
                f"http://localhost:60151/load?file={cram}&locus=chrM:{key[0]}&genome=hg38&merge=false"
            )

    coverage = read_coverage(args.coverage)
    contamination = read_table(args.contamination, "\t")[0]

    workbook = xlsxwriter.Workbook(args.output)
    formats = {
        "header": workbook.add_format({"bold": True, "underline": True, "align": "center"}),
        "header_wrap": workbook.add_format({"bold": True, "underline": True, "align": "center", "text_wrap": True}),
        "title": workbook.add_format({"bold": True, "align": "center"}),
        "bold": workbook.add_format({"bold": True}),
        "center": workbook.add_format({"align": "center"}),
        "left": workbook.add_format({"align": "left"}),
        "link": workbook.add_format({"font_color": "blue", "underline": True, "align": "center"}),
    }
    summary, qc, snvs, deletions, igv = (
        workbook.add_worksheet(name) for name in ("Summary", "QC", "SNVs", "eKLIPse", "IGV")
    )
    write_summary(summary, args, variants, formats, coverage)
    write_qc(qc, args, formats, coverage, contamination)
    write_snvs(snvs, variants, formats)
    write_deletions(deletions, args, formats)
    igv.insert_image(0, 0, args.igv_snapshot)
    workbook.close()


if __name__ == "__main__":
    main()
