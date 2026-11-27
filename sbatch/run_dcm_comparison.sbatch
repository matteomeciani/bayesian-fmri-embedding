#!/usr/bin/env bash
# DCM model-comparison: invert all 4 comparison architectures per subject.
#
# Usage modes:
#
#   Array job — one SLURM task per subject (recommended for large cohorts):
#     sbatch --array=0-218%50 run_dcm_comparison.sbatch
#     sbatch --array=0-218%50 run_dcm_comparison.sbatch sbatch/subjects.txt
#
#   Single-job — one MATLAB process loops over all subjects in a file:
#     sbatch --export=ALL,SUBJECTS_FILE=mylist.txt run_dcm_comparison.sbatch
#
#   Single-subject test:
#     sbatch run_dcm_comparison.sbatch sub-NDARINVAG023WG3
#
# SUBJECTS_FILE defaults to subjects.txt (219 subjects with voi_done.flag).

#SBATCH --job-name=dcm_comp
#SBATCH --time=04:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem-per-cpu=24G
#SBATCH --output=logs/dcm_comp_%A_%a.out
#SBATCH --open-mode=append

set -euo pipefail

REPO_ROOT="${SLURM_SUBMIT_DIR:-$PWD}"
: "${SPM_PATH:?Set SPM_PATH to your SPM installation}"


cd "$REPO_ROOT"
mkdir -p logs

module load "${MATLAB_MODULE:-matlab}"

SUBJECTS_FILE="${SUBJECTS_FILE:-sbatch/subjects.txt}"
EXPLICIT_SUBJECT="${1:-}"   # optional positional arg: single subject ID or file

if [ -n "${SLURM_ARRAY_TASK_ID:-}" ]; then
    # Array job: one subject per task
    LIST_FILE="${EXPLICIT_SUBJECT:-$SUBJECTS_FILE}"
    SUBJECT=$(sed -n "$((SLURM_ARRAY_TASK_ID + 1))p" "$LIST_FILE")
    if [ -z "$SUBJECT" ]; then
        echo "ERROR: no subject at line $((SLURM_ARRAY_TASK_ID + 1)) in $LIST_FILE"
        exit 1
    fi
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting DCM comparison (task $SLURM_ARRAY_TASK_ID): $SUBJECT"
    matlab -nodisplay -nosplash -batch \
        "addpath(getenv('SPM_PATH')); addpath(genpath('code')); run_dcm_comparison('$SUBJECT');"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done: $SUBJECT"

elif [ -n "$EXPLICIT_SUBJECT" ]; then
    # Single subject or explicit file passed as positional argument
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting DCM comparison: $EXPLICIT_SUBJECT"
    matlab -nodisplay -nosplash -batch \
        "addpath(getenv('SPM_PATH')); addpath(genpath('code')); run_dcm_comparison('$EXPLICIT_SUBJECT');"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done: $EXPLICIT_SUBJECT"

else
    # Single-job mode: MATLAB loops over all subjects in SUBJECTS_FILE
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting DCM comparison (all subjects in $SUBJECTS_FILE)"
    matlab -nodisplay -nosplash -batch \
        "addpath(getenv('SPM_PATH')); addpath(genpath('code')); run_dcm_comparison('$SUBJECTS_FILE');"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done."
fi
