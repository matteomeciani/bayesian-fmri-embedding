#!/usr/bin/env bash
# =============================================================================
# download_all_subjects.sh
# Downloads ALL subjects from the TCP dataset (ds005237) via OpenNeuro S3.
#
# Filters per subject (only downloads what DCM pipeline requires):
#   - anat/ -> T1w structural images
#   - fmap/ -> Fieldmaps
#   - func/ -> Hammer task functional runs only (skips rest and stroop tasks)
# =============================================================================

set -euo pipefail

# ── Config ────────────────────────────────────────────────────────────────────
S3_BASE="s3://openneuro.org/ds005237"
AWS_FLAGS="--no-sign-request --only-show-errors"

repo_dir="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="${TNU_DATA_ROOT:-$repo_dir/data}"
if [[ "$OUT_DIR" != /* ]]; then OUT_DIR="$repo_dir/$OUT_DIR"; fi

echo "Data will be downloaded to: $OUT_DIR"

# ── Helpers ───────────────────────────────────────────────────────────────────
check_aws() {
    if ! command -v aws &>/dev/null; then
        echo "ERROR: AWS CLI not found. Install via 'pip install awscli' or your system manager."
        exit 1
    fi
}

s3_exists() {
    aws s3 ls "$1" --no-sign-request &>/dev/null
}

download_file() {
    local s3_path="$1"   
    local local_path="$2"
    local local_nii="${local_path%.gz}"   

    if [[ -f "$local_nii" ]]; then
        return 0
    fi

    if [[ "$local_path" == *.gz && -f "$local_path" ]]; then
        :
    else
        mkdir -p "$(dirname "$local_path")"
        if ! aws s3 cp "$s3_path" "$local_path" $AWS_FLAGS; then
            # BIDS fallback in case some subjects skip the '_run-01' structural label
            if [[ "$s3_path" == *_run-01_T1w* ]]; then
                local fallback_s3="${s3_path/_run-01_/_}"
                local fallback_local="${local_path/_run-01_/_}"
                aws s3 cp "$fallback_s3" "$fallback_local" $AWS_FLAGS || return 1
                local_path="$fallback_local"
            else
                return 1
            fi
        fi
    fi

    if [[ "$local_path" == *.nii.gz ]]; then
        gzip -d -f "$local_path"
    fi
}

sync_dir() {
    local s3_prefix="$1"
    local local_dir="$2"

    mkdir -p "$local_dir"
    aws s3 sync "$s3_prefix" "$local_dir" $AWS_FLAGS || return 1

    find "$local_dir" -name "*.nii.gz" | while read -r gz; do
        local nii="${gz%.gz}"
        if [[ ! -f "$nii" ]]; then
            gzip -d -f "$gz"
        else
            rm -f "$gz"   
        fi
    done
}

subject_complete() {
    local sub="$1"
    local task="task-hammerAP_run-01"
    
    local base="$OUT_DIR/$sub"
    if [[ -f "$base/func/${sub}_${task}_bold.nii" &&
          -f "$base/func/${sub}_${task}_bold.json" &&
          -f "$base/func/${sub}_${task}_events.tsv" ]] &&
       compgen -G "$base/anat/*_T1w.nii" >/dev/null &&
       compgen -G "$base/fmap/*dir-ap*epi.nii" >/dev/null &&
       compgen -G "$base/fmap/*dir-pa*epi.nii" >/dev/null &&
       compgen -G "$base/fmap/*dir-ap*epi.json" >/dev/null &&
       compgen -G "$base/fmap/*dir-pa*epi.json" >/dev/null; then
        return 0
    fi
    return 1
}

download_subject() {
    local sub="$1"
    local s3_sub="$S3_BASE/$sub"
    local anat_dir="$OUT_DIR/$sub/anat"
    local func_dir="$OUT_DIR/$sub/func"
    local task="task-hammerAP_run-01"

    download_file "$s3_sub/anat/${sub}_run-01_T1w.json"   "$anat_dir/${sub}_run-01_T1w.json" || return 1
    download_file "$s3_sub/anat/${sub}_run-01_T1w.nii.gz" "$anat_dir/${sub}_run-01_T1w.nii.gz" || return 1

    sync_dir "$s3_sub/fmap" "$OUT_DIR/$sub/fmap" || return 1

    download_file "$s3_sub/func/${sub}_${task}_bold.json"     "$func_dir/${sub}_${task}_bold.json" || return 1
    download_file "$s3_sub/func/${sub}_${task}_bold.nii.gz"   "$func_dir/${sub}_${task}_bold.nii.gz" || return 1
    download_file "$s3_sub/func/${sub}_${task}_events.json"   "$func_dir/${sub}_${task}_events.json" || return 1
    download_file "$s3_sub/func/${sub}_${task}_events.tsv"    "$func_dir/${sub}_${task}_events.tsv" || return 1
}

# ── Main Processing Loop ──────────────────────────────────────────────────────
check_aws
mkdir -p "$OUT_DIR"
echo "Target Directory: $OUT_DIR"

echo "Querying OpenNeuro S3 for complete subject registry..."
if [[ $# -gt 0 && "$1" != --all ]]; then
    ALL_SUBJECTS=("$@")
else
    registry=$(aws s3 ls "$S3_BASE/" --no-sign-request)
    ALL_SUBJECTS=()
    while read -r sub; do
        [[ -n "$sub" ]] && ALL_SUBJECTS+=("$sub")
    done < <(awk '$2 ~ /^sub-/ {sub(/\/$/,"",$2); print $2}' <<< "$registry")
fi

TOTAL=${#ALL_SUBJECTS[@]}
echo "Found $TOTAL subjects matching 'sub-*' in bucket."

COUNT=0; SKIPPED=0; NO_TASK=0; FAILED=0

for SUB in "${ALL_SUBJECTS[@]}"; do
    COUNT=$((COUNT + 1))
    
    # Simple one-line tracker to avoid spamming cluster logs with massive walls of text
    echo "[$COUNT/$TOTAL] Processing $SUB..."

    if subject_complete "$SUB"; then
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    S3_SUB="$S3_BASE/$SUB"
    BOLD_S3="$S3_SUB/func/${SUB}_task-hammerAP_run-01_bold.nii.gz"
    
    if ! s3_exists "$BOLD_S3"; then
        echo "  --> [Excluded] No Hammer task found for $SUB"
        NO_TASK=$((NO_TASK + 1))
        continue
    fi

    if ! download_subject "$SUB"; then
        echo "  --> [Error] Download failed for $SUB"
        FAILED=$((FAILED + 1))
        continue
    fi
done

echo -e "\n════════════════════════════════════════════════"
DOWNLOADED=$((COUNT - SKIPPED - NO_TASK - FAILED))
echo "Download Complete Summary:"
echo " - $DOWNLOADED new subjects successfully pulled"
echo " - $SKIPPED subjects already fully intact on disk"
echo " - $NO_TASK subjects excluded (missing Hammer task on S3)"
echo " - $FAILED subject pipelines failed to copy"
echo "════════════════════════════════════════════════"
(( FAILED == 0 ))
