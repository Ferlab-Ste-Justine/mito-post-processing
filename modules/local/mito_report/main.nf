process MITO_REPORT {
    tag "$meta.id"
    label 'process_single'

    container 'community.wave.seqera.io/library/xlsxwriter:3.2.0--26efd28b4b559f86'

    input:
    tuple val(meta),
        path(flagstat),
        path(coverage),
        path(duplicates),
        path(contamination),
        path(haplogrep),
        path(hsd),
        path(variants),
        path(deletions),
        path(genes),
        path(deletions_plot),
        path(igv_snapshot)
    path mlc_scores
    path mitomap_disease
    path mitomap_polymorphisms
    path gnomad_mito
    path clinvar_mito
    path inhouse_db_low
    path inhouse_db_high

    output:
    tuple val(meta), path("*.xlsx"), emit: xlsx
    path "versions.yml"            , emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    mito_report.py \\
        --sample '${meta.id}' \\
        --lab-id '${meta.labId}' \\
        --run-name '${meta.runName}' \\
        --flagstat $flagstat \\
        --coverage $coverage \\
        --duplicates $duplicates \\
        --contamination $contamination \\
        --haplogrep $haplogrep \\
        --hsd $hsd \\
        --variants $variants \\
        --deletions $deletions \\
        --genes $genes \\
        --deletions-plot $deletions_plot \\
        --igv-snapshot $igv_snapshot \\
        --mlc $mlc_scores \\
        --mitomap-disease $mitomap_disease \\
        --mitomap-polymorphisms $mitomap_polymorphisms \\
        --gnomad $gnomad_mito \\
        --clinvar $clinvar_mito \\
        --inhouse-low $inhouse_db_low \\
        --inhouse-high $inhouse_db_high \\
        --output ${prefix}.xlsx \\
        $args

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python3 --version | sed 's/Python //')
        xlsxwriter: \$(python3 -c 'import xlsxwriter; print(xlsxwriter.__version__)')
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.xlsx

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python3 --version | sed 's/Python //')
        xlsxwriter: \$(python3 -c 'import xlsxwriter; print(xlsxwriter.__version__)')
    END_VERSIONS
    """
}
