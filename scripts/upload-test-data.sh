#!/usr/bin/env bash
# Copy the test dataset (data-test/, built by make-test-data.sh) to the S3 path CI downloads it from.
#
# Usage: [AWS_PROFILE=name] scripts/upload-test-data.sh [--dryrun] [--overwrite] [folder]
#
#   --dryrun     show what would be copied, and copy nothing
#   --overwrite  copy even if the destination already has files, such as after an interrupted upload
#   folder       dataset to copy (default: data-test)
#
# Needs the AWS CLI and a profile that can write to the bucket.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
action=$root/.github/actions/copy-test-data/action.yml

dryrun=
overwrite=
folder=$root/data-test
for arg in "$@"; do
    case $arg in
        --dryrun) dryrun=--dryrun ;;
        --overwrite) overwrite=1 ;;
        -*) echo "ERROR: unknown option $arg" >&2; exit 1 ;;
        *) folder=${arg%/} ;;
    esac
done

# The path is only written in the action CI uses. The endpoint is set here because a profile can
# point to another S3 service: the files would go to a bucket CI doesn't read.
destination=$(grep -oE 's3://[^"]+' "$action")
region=$(sed -n 's/.*AWS_DEFAULT_REGION: *//p' "$action")
s3=(--endpoint-url "https://s3.$region.amazonaws.com" --region "$region")
bucket=${destination#s3://}
prefix=${bucket#*/}/
bucket=${bucket%%/*}

# "size path" of each file, sorted. The query gives "None" when there is nothing.
local_files() { (cd "$folder" && find . -type f -printf '%s %P\n' | LC_ALL=C sort -k2); }
remote_files() {
    aws s3api list-objects-v2 "${s3[@]}" --bucket "$bucket" --prefix "$prefix" \
        --query 'Contents[].[Size,Key]' --output text |
        awk -F'\t' -v skip="${#prefix}" '$1 != "None" { print $1, substr($2, skip + 1) }' | LC_ALL=C sort -k2
}

[[ -f $folder/samplesheet.csv ]] || { echo "ERROR: no test dataset in $folder/ (see scripts/make-test-data.sh)" >&2; exit 1; }

# A dataset in use doesn't change: older commits still read it
existing=$(remote_files)
if [[ -n $existing && -z $overwrite ]]; then
    echo "ERROR: $destination already has $(wc -l <<< "$existing") files." >&2
    echo "For a new dataset, change the version (V1, V2...) in .github/actions/copy-test-data/action.yml and CLAUDE.md." >&2
    echo "To finish or replace this one, add --overwrite." >&2
    exit 1
fi

echo "Copying $folder/ to $destination"
aws s3 cp "$folder" "$destination" --recursive --no-progress "${s3[@]}" $dryrun
[[ -z $dryrun ]] || exit 0

if ! diff <(local_files) <(remote_files); then
    echo "ERROR: the files above differ between $folder/ (<) and $destination (>)" >&2
    exit 1
fi
echo "Done: $(local_files | wc -l) files, same names and sizes on both sides."
