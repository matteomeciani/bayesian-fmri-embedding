# Fitting and inference

The stage functions separate per-participant estimation from cohort inference. Each DCM fit has its own output and completion marker, so a completed architecture can be reused in the factorial stage.

![Five fitted mixture components in a PCA projection](../../assets/gmm-k5-pca.png)

| Entry point | Input | Output |
| --- | --- | --- |
| `run_preproc`, `run_glm`, `run_voi` | BIDS images and events | Aligned images, contrast maps and regional time series |
| `run_dcm_comparison` | Regional signals and events | Four fitted networks per participant |
| `run_dcm_unilateral_factorial` | Same unilateral signals | Three additional fits, with the full fit reused |
| `run_bms_comparison` | Participant × model log evidence | Group frequencies and exceedance probabilities |
| `run_bma` | Four compatible DCM fits per participant | Posterior weights and a named feature matrix |
| `run_clustering` | Participant × feature matrix | Twelve fitted mixtures, BIC, AIC and figures |

Use the [ordered commands](../README.md) for raw data. To refit only the last stage from your own MATLAB BMA output, call `run_clustering(bma_file,output_dir)`. The portable archive in the public tree can be replayed directly with [the Python verifier](../../scripts/README.md).

The project implements restart selection, weighting, feature layout and stage dependencies. SPM estimates DCMs and MATLAB fits the GMMs. [Results and limitations](../../docs/verification.md)
