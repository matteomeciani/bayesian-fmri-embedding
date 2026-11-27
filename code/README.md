# From task fMRI to mixture components

The MATLAB pipeline turns uncompressed BIDS scans into regional signals, inverts competing directed networks and fits an unsupervised mixture to their posterior connectivity estimates.

![Face-task model architectures](../assets/report-02-architectures.png)

| Directory | Contract |
| --- | --- |
| [config](config/README.md) | Network adjacency masks, timing, ROI coordinates, input and output roots |
| [batches](batches/README.md) | Construct SPM jobs and DCM structs for one participant |
| [pipeline](pipeline/README.md) | Run stages, select the best inversion and aggregate completed fits |
| [utils](utils/README.md) | Resolve files, decode events and check stage outputs |
| [utils/plotting](utils/plotting/README.md) | Join clinical tables, compare clusters and export figures |

## Fit from scans

Install MATLAB, Statistics and Machine Learning Toolbox, SPM12 and FSL 6 with `topup` on PATH. Set `FSLDIR` to the FSL installation and `SPM_PATH` to the SPM directory. The original analysis used SPM12. Local checkpoint verification used MATLAB R2025b and SPM25. From the repository root, obtain one subject with the AWS CLI, then run MATLAB.

```sh
bash download_tcp.sh sub-NDARINVAG023WG3
```

```matlab
addpath(getenv('SPM_PATH'))
addpath(genpath('code'))
sid = 'sub-NDARINVAG023WG3';
run_preproc(sid)
run_glm(sid)
run_voi(sid)
run_dcm_comparison(sid)
run_dcm_unilateral_factorial(sid)
```

Repeat subject stages for the analysis cohort. Once there are at least three complete comparison fits, call `run_bms_comparison(get_all_subjects('voi'))`. After factorial fitting, call `run_bma()`, then `run_clustering()`. The optional group activation check `run_2ndlevel({'face_gt_shape'})` uses completed first-level GLMs. Run `bash download_tcp.sh --all` only when you intend to retrieve the full task cohort.

The team supplied the stage orchestration and network definitions. SPM, FSL and MATLAB supply the numerical backends. [Input formats](../data/README.md) · [Credits](../THIRD_PARTY.md) · [SLURM execution](../sbatch/README.md)
