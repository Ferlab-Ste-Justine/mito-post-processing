#!/usr/bin/env bash
# Manual smoke-test runs: real `nextflow run` executions of the pipeline on the test dataset,
# with Docker. Unlike scripts/run-test-suite.sh, they check nothing but Nextflow's exit code:
# look at the results afterward (the Excel report, the IGV picture, pipeline_info/), which is
# why each run keeps its own --outdir rather than nf-test's temporary folders.
#
# Requires:
#   - Docker running, and logged in to Docker Hub (docker login) with an account that can pull
#     the private ferlabcrsj/annovar image
#   - data-test/ in the project folder: see CLAUDE.md's "Test dataset" section
#
# Existing output folders are left alone, so you can compare with a previous run; remove them
# yourself for a clean slate.
#
# Usage: scripts/run-smoke-tests.sh

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

require() {
    command -v "$1" >/dev/null 2>&1 || { echo "ERROR: '$1' not found on PATH." >&2; exit 1; }
}
require nextflow
require docker

if [ ! -f data-test/samplesheet.csv ]; then
    echo "ERROR: no test dataset in data-test/. Download it first: see CLAUDE.md's 'Test dataset' section." >&2
    exit 1
fi

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: Docker doesn't appear to be running." >&2
    exit 1
fi

step() { echo; echo "==> $1"; }

step "[1/3] debug + test profile -> ./results_debug"
nextflow run . -profile debug,test,docker --outdir ./results_debug

step "[2/3] test profile -> ./results_test"
nextflow run . -profile test,docker --outdir ./results_test

# The only run with the options the test profile leaves out: the chrM BAM, the chrM VCF and the
# duplicate-marked BAM are published, and the report's IGV links are filled in.
step "[3/3] --publish_all and --igv_link_cram_path -> ./results_publish_all"
nextflow run . -profile test,docker \
    --publish_all \
    --igv_link_cram_path '/data/{runName}/{sample}/{sample}.cram' \
    --outdir ./results_publish_all

echo
echo "Smoke runs complete. Inspect ./results_debug, ./results_test and ./results_publish_all."
