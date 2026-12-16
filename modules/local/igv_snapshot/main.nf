process IGV_SNAPSHOT {
    tag "$meta.id"
    label 'process_single'

    // CQGC's image (IGV and xvfb). Its java is only executable by root: the docker profile runs
    // this process as root, and clears the image's entrypoint (see nextflow.config).
    container 'ghcr.io/ferlab-ste-justine/lucigvsnapshot:2.10.0'

    input:
    tuple val(meta), path(bam), path(bai)
    path  genome // GenBank file: IGV reads the sequence and the genes from it

    output:
    tuple val(meta), path("*.png"), emit: png
    path "versions.yml"           , emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def prefix = task.ext.prefix ?: "${meta.id}"
    def avail_mem = task.memory ? (task.memory.mega*0.8).intValue() : 3072
    // IGV loads its default genome before it runs the batch file. Without a local one it downloads
    // it, and with no network it waits forever on an error dialog.
    """
    # When run as root, give the files back to the owner of the work folder
    trap 'chown -hR --reference=. . 2> /dev/null || true' EXIT

    export HOME="\$PWD/home"
    export _JAVA_OPTIONS="-Duser.home=\$HOME"
    mkdir -p "\$HOME/igv" "\$HOME/.igv"
    echo "DEFAULT_GENOME_KEY=\$PWD/$genome" > "\$HOME/igv/prefs.properties"
    echo "-Xmx${avail_mem}m" > "\$HOME/.igv/java_arguments"

    cat <<-END_BATCH > igv_batch.txt
    new
    genome \$PWD/$genome
    load \$PWD/$bam
    snapshotDirectory \$PWD
    maxPanelHeight -1
    snapshot ${prefix}.png
    exit
    END_BATCH

    make_IGV_snapshots.py igv_batch.txt

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        igv: \$(sed -n 's/.*IGV Version \\([0-9.]*\\).*/\\1/p' "\$HOME/igv/igv.log" | head -n 1)
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    """
    touch ${prefix}.png

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        igv: 2.10.0
    END_VERSIONS
    """
}
