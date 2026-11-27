#!/usr/bin/env bash
# Run run_preproc_viz('<sub-ID>') headless on SLURM.
#   sbatch run_preproc_viz.sbatch sub-NDARINVAG023WG3

#SBATCH --job-name=preproc_viz
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem-per-cpu=8G
#SBATCH --output=logs/output.out
#SBATCH --open-mode=append

set -euo pipefail

SUBJECT="${1:-sub-NDARINVBL128ZXR}"
REPO_ROOT="${SLURM_SUBMIT_DIR:-$PWD}"
: "${SPM_PATH:?Set SPM_PATH to your SPM installation}"


cd "$REPO_ROOT"
module load "${MATLAB_MODULE:-matlab}"
module load "${FSL_MODULE:-fsl}"          # sets FSLDIR — required by run_topup

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting preproc viz: $SUBJECT"

matlab -nodisplay -nosplash -batch "addpath(getenv('SPM_PATH')); spm('defaults','fmri'); spm_jobman('initcfg'); addpath(genpath('code')); visualize_preproc('$SUBJECT');"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done preproc viz: $SUBJECT"
