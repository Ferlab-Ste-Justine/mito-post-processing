process IGV_SNAPSHOT {
    tag "$meta.id"
    label 'process_single'

    // IGV 2.10.0, the CQGC's version, and a virtual display (Xvfb). Built in
    // Ferlab-Ste-Justine/nextflow-docker-images from the official release.
    container 'docker.io/ferlabcrsj/lucigvsnapshot:2.10.0'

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

    # Same display as the CQGC's script
    xvfb-run --auto-servernum --server-args="-screen 0 1920x1080x8" igv.sh -b igv_batch.txt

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
