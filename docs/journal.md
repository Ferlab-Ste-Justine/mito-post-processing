# Ferlab-Ste-Justine/mito-post-processing: Journal

Notes on decisions and future work, most recent first.

## 2026-12-15: what the pipeline would need to add for Radiant

Not started. See the [integration proposal](pipeline_summary.md#integration-in-radiant-proposal) for the context.

1. **A VCF Radiant can read:** one ALT per line, because Radiant skips multi-allelic records, and VEP annotation, because it doesn't read ANNOVAR's. ANNOVAR can stay for the Excel.
2. **A deletions table and a QC/haplogroup file**, as TSV or JSON.
