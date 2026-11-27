# Inspect the fitted models

The small checkpoint contains fitted project parameters for the 219-person task cohort. From the repository root run `python scripts/verify_results.py` to classify the embeddings and recompute the selected mixture's fit and separation.

![BIC and AIC across 12 component counts](../assets/gmm-model-selection.png)

| Artifact | Contents |
| --- | --- |
| `mixture.npz` | `embedding` (219 × 7), `features` (7), `means` and `variances` (5 × 7), `mixing_weights` (5), `bic` and `aic` (12 each) |
| `model-comparison.csv` | Four model frequencies and protected exceedance probabilities from the complete group checkpoint |
| `score_anova_results.csv` / `score_anova_sensitivity.csv` | 83 aggregate results under each scoring convention |
| `posthoc_results.csv` | 90 historical Tukey comparisons, ten per FDR-significant score |
| `posteriors.sha256` | Digest of the optional parameter archive |

The axes of each connection matrix are target region by source region. Free A entries follow MATLAB column-major order. In [the release](../scripts/README.md), `factorial_<model>_A` has shape (219, 3, 3), B has an additional input axis, C is node by input, and F is one scalar per fit. The four factorial groups share row order. Five comparison groups have 218 rows, including the legacy `v1_amyg_ofc` fit outside the four-model test. `comparison_rows` maps them to the 219 rows of `group_log_evidence` using zero-based indices. No participant key is needed for numerical replay.

[Verification](../docs/verification.md) · [Model definitions](../code/config/README.md)
