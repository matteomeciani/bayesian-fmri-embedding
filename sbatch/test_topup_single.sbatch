#!/usr/bin/env bash
# Smoke-test: topup + full preprocessing + QC visualization on one subject.
#
#   sbatch test_topup_single.sbatch                   # default subject
#   sbatch test_topup_single.sbatch sub-NDARINVAG023WG3
#
# Output PNGs (including 00_topup_distortion.png) are written to:
#   ${TNU_DERIV_ROOT:-derivatives}/<subject>/preproc/qc/

#SBATCH --job-name=topup_test
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem-per-cpu=8G
#SBATCH --output=logs/topup_test_%j.out
#SBATCH --open-mode=truncate

set -euo pipefail

SUBJECT="${1:-sub-NDARINVAG023WG3}"
REPO_ROOT="${SLURM_SUBMIT_DIR:-$PWD}"
: "${SPM_PATH:?Set SPM_PATH to your SPM installation}"


cd "$REPO_ROOT"
mkdir -p logs

module load "${MATLAB_MODULE:-matlab}"
module load "${FSL_MODULE:-fsl}"          # sets FSLDIR — picked up by project_config.m

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting topup test: $SUBJECT"
echo "  Data:        ${TNU_DATA_ROOT:-data}/$SUBJECT"
echo "  Derivatives: ${TNU_DERIV_ROOT:-derivatives}/$SUBJECT"
echo "  FSLDIR:      ${FSLDIR:-}"

matlab -nodisplay -nosplash -batch \
    "addpath(getenv('SPM_PATH')); \
     spm('defaults','fmri'); \
     spm_jobman('initcfg'); \
     addpath(genpath('code')); \
     run_preproc('$SUBJECT'); visualize_preproc('$SUBJECT');"

QC_DIR="${TNU_DERIV_ROOT:-derivatives}/$SUBJECT/preproc/qc"
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done: $SUBJECT"
echo "  QC figures: $QC_DIR"
ls -1 "$QC_DIR"/*.png 2>/dev/null || echo "  (no PNGs found — check log for errors)"
