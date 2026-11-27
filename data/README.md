# Data inputs

The project uses the emotional face-matching task from the Transdiagnostic Connectome Project, OpenNeuro ds005237. Keep raw inputs locally. With the AWS CLI installed, `bash download_tcp.sh sub-NDARINVAG023WG3` retrieves a single example from the public bucket. `--all` enumerates the full dataset and checks for task availability.

![Regional activation estimated from the task scans](../assets/report-03-activation.png)

| Location relative to this folder | Format and required fields |
| --- | --- |
| `sub-<ID>/anat/` | Uncompressed T1w NIfTI, with subject prefix and optional `_run-01` |
| `sub-<ID>/func/` | `<subject>_task-hammerAP_run-01_bold.nii`, its JSON sidecar with acquisition timing, and matching events TSV |
| Events | `onset`, `duration`, `trial_type`, `stimLeft`, `cueStartTime`, `cueEndTime` |
| `sub-<ID>/fmap/` | `<subject>_dir-ap_epi` and `<subject>_dir-pa_epi`, each with NIfTI and JSON. JSON supplies phase-encoding direction and readout timing. |
| `demos.tsv` | Historical filename for a **comma-separated** file. Row 1 is NDA metadata, row 2 contains column names. Required for scoring: `src_subject_id` and `cluster_filtered_k5`. |
| `participant_scores.csv` | One header row, `participant_id` plus 83 numeric scores. This ID joins to `src_subject_id`. |
| `../docs/participants.tsv` | Optional historical mapping used by `cluster_assignment`. Tab-separated header with `participant_id`, `cluster_k6` and `cluster_filtered_k5`. |

In the filename examples, `<subject>` includes the `sub-` prefix. The scan downloader retrieves imaging inputs. Obtain the matching phenotype exports through the dataset provider and the historical assignment table from the project team if reproducing their clinical comparisons. Preserve an original copy of the demographics table before using the assignment helper. [Dataset](https://openneuro.org/datasets/ds005237) · [Clinical workflow](../code/utils/plotting/README.md) · [License scope](../THIRD_PARTY.md)
