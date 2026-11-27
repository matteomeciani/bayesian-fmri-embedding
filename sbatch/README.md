# Subject-parallel fitting with SLURM

Each array task reads one subject ID and runs one MATLAB stage. Fitting is independent across participants. Group selection and clustering consume the completed outputs.

![Network models fitted independently per subject](../assets/report-02-architectures.png)

| Job | Subject selection | Requested time |
| --- | --- | ---: |
| `run_preproc.sbatch` | Zero-based array index | 2 h |
| `run_glm_array.sbatch` | One-based array index | 1 h |
| `run_dcm_comparison.sbatch` | Zero-based array, single subject or file | 4 h |
| `run_dcm_uni_factorial.sbatch` | Same modes, three additional fits | 4 h |

Submit from the repository root. Export `SPM_PATH` to an installed SPM directory. Set `MATLAB_MODULE` and `FSL_MODULE` if your cluster's module names differ from `matlab` and `fsl`. Create `logs/` before submission because SLURM opens the output file before the script starts. Put one subject ID per line in `sbatch/subjects.txt`. For a three-person cohort with completed VOIs:

```sh
mkdir -p logs
sbatch --array=0-2 sbatch/run_dcm_comparison.sbatch
sbatch --array=0-2 sbatch/run_dcm_uni_factorial.sbatch
```

Use separate results roots for independent runs. The full unilateral fit from the comparison is reused during BMA. `run_glm.sbatch` and QC wrappers support smaller jobs. [Stage order](../code/README.md) · [Storage configuration](../code/config/README.md)
