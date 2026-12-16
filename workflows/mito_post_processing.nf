/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { softwareVersionsToYAML } from '../subworkflows/nf-core/utils_nfcore_pipeline'
include { SAMTOOLS_VIEW          } from '../modules/nf-core/samtools/view/main'
include { SAMTOOLS_FLAGSTAT      } from '../modules/nf-core/samtools/flagstat/main'
include { GATK4_MARKDUPLICATES   } from '../modules/nf-core/gatk4/markduplicates/main'
include { BCFTOOLS_VIEW          } from '../modules/nf-core/bcftools/view/main'
include { GATK4_DEPTHOFCOVERAGE  } from '../modules/local/gatk4/depthofcoverage/main'
include { HAPLOCHECKER           } from '../modules/local/haplochecker/main'
include { EKLIPSE                } from '../modules/local/eklipse/main'
include { IGV_SNAPSHOT           } from '../modules/local/igv_snapshot/main'
include { ANNOVAR_TABLEANNOVAR   } from '../modules/local/annovar/tableannovar/main'
include { MITO_REPORT            } from '../modules/local/mito_report/main'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow MITO_POST_PROCESSING {

    take:
    ch_samplesheet // channel: [ meta(id, labId, runName), cram, crai, vcf, tbi ]

    main:

    ch_versions = Channel.empty()

    // Value channels: every sample uses the same reference files
    def mito_fasta     = file(params.mito_fasta)
    def mito_fasta_fai = file(params.mito_fasta_fai)

    //
    // MODULE: Extract the chrM reads
    //
    SAMTOOLS_VIEW (
        ch_samplesheet.map { meta, cram, crai, _vcf, _tbi -> [meta, cram, crai] },
        [[:], file(params.reference_fasta), file(params.reference_fasta_fai)],
        [[:], []],
        [[:], []],
        'bai'
    )
    ch_bam = SAMTOOLS_VIEW.out.bam.join(SAMTOOLS_VIEW.out.bai)

    //
    // MODULES: Quality control
    //
    SAMTOOLS_FLAGSTAT ( ch_bam )

    GATK4_DEPTHOFCOVERAGE ( ch_bam, mito_fasta, mito_fasta_fai, file(params.mito_dict) )

    // Only its metrics are used
    GATK4_MARKDUPLICATES ( SAMTOOLS_VIEW.out.bam, [], [] )

    //
    // MODULE: Haplogroup and contamination
    //
    HAPLOCHECKER ( ch_bam, mito_fasta, mito_fasta_fai )

    //
    // MODULE: Large deletions
    //
    EKLIPSE ( ch_bam )

    //
    // MODULE: Picture of the alignments for the report
    //
    IGV_SNAPSHOT ( ch_bam, file(params.igv_genome) )

    //
    // MODULES: Extract the chrM variants and annotate them
    //
    BCFTOOLS_VIEW (
        ch_samplesheet.map { meta, _cram, _crai, vcf, tbi -> [meta, vcf, tbi] },
        [],
        [],
        []
    )

    ANNOVAR_TABLEANNOVAR ( BCFTOOLS_VIEW.out.vcf, file(params.annovar_db) )

    //
    // MODULE: Report, one workbook per sample
    //
    ch_report = SAMTOOLS_FLAGSTAT.out.flagstat
        .join(GATK4_DEPTHOFCOVERAGE.out.summary)
        .join(GATK4_MARKDUPLICATES.out.metrics)
        .join(HAPLOCHECKER.out.contamination)
        .join(HAPLOCHECKER.out.haplogrep)
        .join(HAPLOCHECKER.out.hsd)
        .join(ANNOVAR_TABLEANNOVAR.out.vcf)
        .join(EKLIPSE.out.deletions)
        .join(EKLIPSE.out.genes)
        .join(EKLIPSE.out.plot)
        .join(IGV_SNAPSHOT.out.png)

    MITO_REPORT (
        ch_report,
        file(params.mlc_scores),
        file(params.mitomap_disease),
        file(params.mitomap_polymorphisms),
        file(params.gnomad_mito),
        file(params.clinvar_mito),
        file(params.inhouse_db_low),
        file(params.inhouse_db_high)
    )

    //
    // Collate and save software versions
    //
    topic_versions = channel.topic("versions")
        .distinct()
        .branch { entry ->
            versions_file: entry instanceof Path
            versions_tuple: true
        }

    def topic_versions_string = topic_versions.versions_tuple
        .map { process, tool, version ->
            [ process[process.lastIndexOf(':')+1..-1], "  ${tool}: ${version}" ]
        }
        .groupTuple(by:0)
        .map { process, tool_versions ->
            tool_versions.unique().sort()
            "${process}:\n${tool_versions.join('\n')}"
        }
    ch_collated_versions = softwareVersionsToYAML(ch_versions.mix(topic_versions.versions_file))
        .mix(topic_versions_string)
        .collectFile(
            storeDir: "${params.outdir}/pipeline_info",
            name:  'mito-post-processing_software_'  + 'versions.yml',
            sort: true,
            newLine: true
        )


    emit:
    versions = ch_versions   // channel: [ path(versions.yml) ]
}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
