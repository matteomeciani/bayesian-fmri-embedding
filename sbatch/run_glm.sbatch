#!/usr/bin/env bash
# First-level GLM — single subject.
#
# Submit:
#   sbatch run_glm.sbatch

#SBATCH --job-name=glm
#SBATCH --time=00:30:00
#SBATCH --cpus-per-task=1
#SBATCH --mem-per-cpu=16G
#SBATCH --output=logs/output.out
#SBATCH --open-mode=append

set -euo pipefail

SUBJECT="sub-NDARINVAG023WG3"
REPO_ROOT="${SLURM_SUBMIT_DIR:-$PWD}"
: "${SPM_PATH:?Set SPM_PATH to your SPM installation}"


cd "$REPO_ROOT"
module load "${MATLAB_MODULE:-matlab}"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting GLM: $SUBJECT"

matlab -nodisplay -nosplash -batch "addpath(getenv('SPM_PATH')); addpath(genpath('code')); run_glm('$SUBJECT');"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done GLM: $SUBJECT"
