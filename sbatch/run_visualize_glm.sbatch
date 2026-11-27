#!/usr/bin/env bash
# GLM QC figures — single subject (headless PNG output).
#
# Submit:
#   sbatch run_visualize_glm.sbatch

#SBATCH --job-name=viz_glm
#SBATCH --time=03:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem-per-cpu=8G
#SBATCH --output=logs/output.out
#SBATCH --open-mode=append

set -euo pipefail

SUBJECTS=(
    "sub-NDARINVAG023WG3"
    "sub-NDARINVAG388HJL"
    "sub-NDARINVAG900RVD"
    "sub-NDARINVAH529JMM"
    "sub-NDARINVAK834VNU"
)
REPO_ROOT="${SLURM_SUBMIT_DIR:-$PWD}"
: "${SPM_PATH:?Set SPM_PATH to your SPM installation}"


cd "$REPO_ROOT"
module load "${MATLAB_MODULE:-matlab}"

for SUBJECT in "${SUBJECTS[@]}"; do
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting GLM visualisation: $SUBJECT"
    matlab -nodisplay -nosplash -batch "addpath(getenv('SPM_PATH')); addpath(genpath('code')); visualize_glm('$SUBJECT');"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done — PNGs in results/$SUBJECT/glm/qc/"
done
