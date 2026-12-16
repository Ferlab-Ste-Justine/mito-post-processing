process EKLIPSE {
    tag "$meta.id"
    label 'process_single'

    // The image's Circos is under /root, which only root can read: the docker profile runs this
    // process as root (see nextflow.config).
    container 'docker.io/alexdl/eklipse:1.8'

    input:
    tuple val(meta), path(bam), path(bai)

    output:
    tuple val(meta), path("eKLIPse_deletions.csv"), emit: deletions
    tuple val(meta), path("eKLIPse_genes.csv")    , emit: genes
    tuple val(meta), path("eKLIPse_${prefix}.png"), emit: plot
    path "versions.yml"                           , emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    prefix = task.ext.prefix ?: "${meta.id}"
    // --nocolor must come last: eKLIPse misreads the options that follow it
    """
    # When run as root, give the files back to the owner of the work folder
    trap 'chown -hR --reference=. . 2> /dev/null || true' EXIT

    printf '%s\\t%s\\n' "\$PWD/$bam" "$prefix" > eklipse.in
    mkdir tmp out

    python /eKLIPse/eKLIPse.py \\
        -in eklipse.in \\
        -ref /eKLIPse/data/NC_012920.1.gb \\
        -thread $task.cpus \\
        -tmp tmp \\
        -out out \\
        $args \\
        --nocolor

    mv out/eKLIPse_*/eKLIPse_* .

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        eklipse: \$(sed -n 's/.*\\[v\\([0-9]*\\)-\\([0-9]*\\)\\].*/\\1.\\2/p' /eKLIPse/eKLIPse.py)
    END_VERSIONS
    """

    stub:
    prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch eKLIPse_deletions.csv
    touch eKLIPse_genes.csv
    touch eKLIPse_${prefix}.png

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        eklipse: 1.8
    END_VERSIONS
    """
}
