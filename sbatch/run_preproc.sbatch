#!/usr/bin/env bash
# Spatial preprocessing — one SLURM array task per subject.
#
# Submit all 219 subjects (20 running at a time):
#   sbatch --array=0-218%20 run_preproc.sbatch
#
# Smaller concurrency (e.g. 10 at a time):
#   sbatch --array=0-218%10 run_preproc.sbatch
#
# Single subject (for testing, index = line_number - 1):
#   sbatch --array=0 run_preproc.sbatch

#SBATCH --job-name=preproc
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem-per-cpu=4G
#SBATCH --output=logs/preproc_%A_%a.out

set -euo pipefail

SUBJECT=$(sed -n "$((SLURM_ARRAY_TASK_ID + 1))p" sbatch/subjects.txt)
REPO_ROOT="${SLURM_SUBMIT_DIR:-$PWD}"
: "${SPM_PATH:?Set SPM_PATH to your SPM installation}"


cd "$REPO_ROOT"
module load "${FSL_MODULE:-fsl}"
module load "${MATLAB_MODULE:-matlab}"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting preproc: $SUBJECT (task ${SLURM_ARRAY_TASK_ID})"

matlab -nodisplay -nosplash -batch "addpath(getenv('SPM_PATH')); spm('defaults','fmri'); spm_jobman('initcfg'); addpath(genpath('code')); run_preproc('$SUBJECT');"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done preproc: $SUBJECT"
