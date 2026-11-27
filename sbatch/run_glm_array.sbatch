#!/usr/bin/env bash
# First-level GLM — SLURM array job over all subjects in subjects.txt.
#
# Submit:
#   sbatch run_glm_array.sbatch
#
# Each array task processes one subject. Subjects already done (glm_done.flag
# present) are skipped silently by run_glm itself.

#SBATCH --job-name=glm_array
#SBATCH --array=1-219
#SBATCH --time=1:00:00
#SBATCH --cpus-per-task=1
#SBATCH --mem-per-cpu=8G
#SBATCH --output=logs/glm_%a.out
#SBATCH --open-mode=append

set -euo pipefail

REPO_ROOT="${SLURM_SUBMIT_DIR:-$PWD}"
: "${SPM_PATH:?Set SPM_PATH to your SPM installation}"


cd "$REPO_ROOT"

# Pick subject for this array task (1-indexed)
SUBJECT=$(sed -n "${SLURM_ARRAY_TASK_ID}p" sbatch/subjects.txt)

if [ -z "$SUBJECT" ]; then
    echo "No subject found for task ID $SLURM_ARRAY_TASK_ID"
    exit 1
fi

module load "${MATLAB_MODULE:-matlab}"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting GLM: $SUBJECT (task $SLURM_ARRAY_TASK_ID)"

matlab -nodisplay -nosplash -batch "addpath(getenv('SPM_PATH')); addpath(genpath('code')); run_glm('$SUBJECT');"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Done GLM: $SUBJECT"
