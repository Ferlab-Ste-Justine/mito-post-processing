process HAPLOCHECKER {
    tag "$meta.id"
    label 'process_single'

    container 'docker.io/gatkworkflows/mtdnaserver:1.2'

    input:
    tuple val(meta), path(bam), path(bai)
    path  fasta
    path  fai

    output:
    // haplochecker names its files, and the samples inside them, after the BAM
    tuple val(meta), path("${bam.baseName}.contamination.txt"), emit: contamination
    tuple val(meta), path("${bam.baseName}.haplogrep.txt")    , emit: haplogrep
    tuple val(meta), path("${bam.baseName}.hsd.txt")          , emit: hsd
    path "versions.yml"                                       , emit: versions, topic: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def avail_mem = task.memory ? (task.memory.mega*0.8).intValue() : 3072
    // Neither tool has a version option: 1.2 is the mtDNA-Server image's, and Haplogrep prints its
    // own in its log
    """
    java -Xmx${avail_mem}M -jar /usr/mtdnaserver/mitolib.jar haplochecker \\
        --in $bam \\
        --ref $fasta \\
        --out . \\
        $args \\
        | tee haplochecker.log

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mtdnaserver: 1.2
        haplogrep: \$(sed -n 's/.*Haplogrep 2 (\\([0-9.]*\\)).*/\\1/p' haplochecker.log | head -n 1)
    END_VERSIONS
    """

    stub:
    """
    touch ${bam.baseName}.contamination.txt
    touch ${bam.baseName}.haplogrep.txt
    touch ${bam.baseName}.hsd.txt

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mtdnaserver: 1.2
        haplogrep: 2.1.2
    END_VERSIONS
    """
}
