process ANNOVAR_TABLEANNOVAR {
    tag "$meta.id"
    label 'process_single'

    // Private image: ANNOVAR's licence doesn't allow redistribution. Log in to ghcr.io to pull it.
    container 'ghcr.io/ferlab-ste-justine/annovar:2025Mar02'

    input:
    tuple val(meta), path(vcf)
    path  db

    output:
    tuple val(meta), path("*_multianno.vcf"), emit: vcf
    tuple val(meta), path("*_multianno.txt"), emit: txt
    path "versions.yml"                     , emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    table_annovar.pl \\
        $vcf \\
        $db \\
        -out $prefix \\
        -remove \\
        -vcfinput \\
        $args

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        annovar: "\$(annotate_variation.pl 2>&1 | sed -n 's/.*Version: \$Date: \\([0-9-]*\\).*/\\1/p')"
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.GRCh37_MT_multianno.vcf
    touch ${prefix}.GRCh37_MT_multianno.txt

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        annovar: "2025-03-02"
    END_VERSIONS
    """
}
