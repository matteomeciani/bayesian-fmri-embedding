# Model space and paths

`project_config()` defines the two network topologies and four patterns used for model averaging. A matrix entry at row i, column j enables influence from node j to node i.

![Mean posterior weights for the four configured factorial models](../../assets/factorial-weights.png)

| Setting | Default |
| --- | --- |
| `tr` / `n_slices` | 0.8 s / 72 |
| `dcm_n_starts` | 5 randomized plus 1 prior-mean start |
| `bma_models` | Null, forward, backward and full |
| `ge_param_types` | A and B requested. The null template contributes seven A entries and zero B entries. |

With `code` on the MATLAB path, use `cfg = project_config(); disp(cfg.dcm_uni_models)`. Set `TNU_DATA_ROOT`, `TNU_DERIV_ROOT`, `TNU_RESULTS_ROOT` or `TNU_DCM_ROOT` to override storage. Relative values resolve from the repository root. By default these point to `data/`, `derivatives/`, `results/` and the results root respectively. [Configuration](project_config.m) · [Fitting workflow](../README.md)
