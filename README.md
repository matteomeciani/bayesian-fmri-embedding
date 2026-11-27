# Bayesian fMRI embedding

Dynamic causal models turn face-task fMRI from 219 participants into seven connectivity features per person for unsupervised clustering.

![Four brain regions from the group's face versus shape contrast, with a summary of the fitted cohort](assets/social-preview.png)

## Results at a glance

| Question | Result | Evidence |
| --- | --- | --- |
| Which network had the highest estimated frequency? | The emotion-modulated right OFA–FFA–amygdala network, 0.453. Its protected exceedance probability was 0.8035. | [Group statistics](results/model-comparison.csv) |
| What reached the clustering model? | A 219 × 7 matrix of intrinsic connections, including three self-connections. | [Checkpoint and feature names](results/README.md) |
| How many components fit? | BIC selected 5. AIC selected 12, the upper limit tested. Mean silhouette at 5 was 0.1750. | [Reload the fitted mixture](scripts/verify_results.py) |
| Did the clusters differ on clinical scores? | 9 of 83 scores passed FDR in the historical analysis. Omitting values 999 and 9999 reduced that count to 0. | [Historical](results/score_anova_results.csv) · [Sensitivity](results/score_anova_sensitivity.csv) |

The five-component fit captures variation in connectivity, but several clusters overlap. The clinical results depend on the treatment of extreme questionnaire values. These findings do not establish diagnostic subtypes.

## Run the fitted model

Clone the repository and replay the included checkpoint with Python 3 and NumPy.

```sh
git clone https://github.com/matteomeciani/bayesian-fmri-embedding.git
cd bayesian-fmri-embedding
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r requirements.txt
python scripts/verify_results.py
```

The script evaluates a diagonal Gaussian mixture in log space, assigns all 219 embeddings to components and recomputes the K=5 likelihood criteria and silhouette. Expected cluster sizes are **72, 82, 42, 11 and 12**. The [MATLAB pipeline guide](code/README.md) covers fitting from raw scans. The [release guide](scripts/README.md) covers reconstructing the embedding from individual fitted parameters.

## 1. From scans to regional signals

The face-matching task contrasts emotional faces with shapes. FSL corrects susceptibility distortion. SPM aligns and normalizes each scan, fits a first-level general linear model and extracts one representative time series per region. The figure shows the group localization check in a 28-person subset. The colored overlay is the group statistic and the circles mark the search neighborhoods.

![Group activation around the right amygdala, orbitofrontal cortex, fusiform face area and occipital face area](assets/report-03-activation.png)

| Quantity | Value |
| --- | ---: |
| Task cohort / group localization subset | 219 / 28 |
| Repetition time / spatial smoothing | 0.8 s / 6 mm FWHM |
| Individual peak search / extraction sphere radii | 10 mm / 8 mm |

[Preprocessing decisions](docs/pipeline_decisions.md) · [Project report, Fig. 3](docs/report.pdf)

## 2. Specify and invert the networks

A bilinear dynamic causal model represents regional neural activity as a state vector $x$. The equation $\dot{x}=(A+\sum_j u_j B_j)x+Cu$ separates baseline coupling $A$, emotion-dependent changes $B_j$ and driving inputs $C$. A hemodynamic model maps the latent activity to measured BOLD signals. The project specifies the network masks, constructs timed inputs from stimulus events and chooses initial parameters. SPM performs variational inversion.

<img src="assets/report-02-architectures.png" alt="Two network topologies, each fitted with and without emotion modulation" width="370">

| Implementation choice | Value |
| --- | --- |
| Nodes per architecture | 3 |
| Unilateral network | Right occipital face area (OFA), fusiform face area (FFA), amygdala |
| Alternative network | Primary visual cortex (V1), right amygdala, right orbitofrontal cortex (OFC) |
| Search over initial parameters | 5 seeded perturbations plus the prior mean. Retain the highest finite free energy. |

[Network builder](code/batches/batch_dcm.m) · [Inversion loop](code/pipeline/run_dcm_models.m)

## 3. Compare model evidence

Each participant contributes one row of log evidences $F$ across four models. Random-effects Bayesian model selection estimates how common each model is in the cohort. Cross-network comparisons use different observed regional signals, which limits their interpretation. The modulation comparison within each network uses the same signals.

![Expected frequency by network and modulation choice](assets/bms-rfx-expr.png)

| Group checkpoint, 219 people | Expected frequency | Protected exceedance probability |
| --- | ---: | ---: |
| Unilateral, modulated | 0.453 | 0.80346 |
| Unilateral, unmodulated | 0.013 | < 0.00001 |
| OFC, modulated | 0.400 | 0.19654 |
| OFC, unmodulated | 0.134 | < 0.00001 |

The archive contains individual comparison fits for 218 participants. Their free energies match the corresponding group rows exactly. Repeating BMS on those rows gives 0.784 for the leading model. [Verification details](docs/verification.md)

## 4. Turn fitted networks into features

For each participant the pipeline computes $w_m=\exp(F_m-\max F)/\sum_k\exp(F_k-\max F)$ over four modulation patterns. It averages posterior parameter estimates using those weights, then flattens the free entries into one row per participant. The first template is the null model, whose B mask is empty. As a result, all seven saved feature names start with `A_`, despite the configuration requesting A and B.

![Mean posterior model weights across the four modulation patterns](assets/factorial-weights.png)

| Modulation pattern | Mean participant weight |
| --- | ---: |
| None | 0.013 |
| Forward | 0.045 |
| Backward | 0.175 |
| Forward and backward | 0.767 |

[Feature extraction](code/pipeline/run_bma.m) · [Array layout](results/README.md)

## 5. Fit a mixture and test separation

The clustering stage fits diagonal Gaussian mixtures to the seven features. For each component count it runs expectation-maximization from 50 starting points. BIC and AIC penalize model size differently. The PCA projection below displays the fitted assignments in two dimensions. Fitting and silhouette evaluation use all seven.

![Five mixture components projected onto the first two principal components, with three overlapping near the center](assets/gmm-k5-pca.png)

| Choice or diagnostic | Value |
| --- | ---: |
| Components evaluated | 1 to 12 |
| Covariance regularization | 0.0001 |
| Minimum BIC | −544.474 at K=5 |
| Minimum AIC | −992.108 at K=12 |
| Mean silhouette at K=5, squared Euclidean distance | 0.175023 |

[Mixture fitting](code/pipeline/run_clustering.m) · [Model selection figure](assets/gmm-model-selection.png) · [Silhouette by cluster](assets/gmm-silhouette.png)

## 6. Check clinical associations

The clinical stage joins supplied cluster assignments to questionnaire scores, fits one ANOVA per score and adjusts the 83 p-values using Benjamini–Hochberg. There were 213 matched participants with a cluster assignment. Fourteen had at least one value of 999 or 9999. The family-support score, for example, contained values from 1 to 7 and also 999.

![Counts of clinical scores passing FDR before and after excluding two extreme values](assets/clinical-sensitivity.png)

| Treatment of scores | Scores with q < 0.05 | Smallest q |
| --- | ---: | ---: |
| Historical scoring, numeric values retained | 9 / 83 | 0.00822 |
| Sensitivity check, 999 and 9999 omitted | 0 / 83 | 0.12890 |

The historical and sensitivity runs use the same archived clinical labels. One of 219 labels differs from the stored mixture's prediction. Score-specific documentation is needed to confirm how to interpret the extreme values. [Clinical analysis](code/utils/plotting/README.md) · [Audit](docs/verification.md)

## What I built

I designed the forward/backward modulation configurations, implemented the unsupervised clustering workflow and assessed cluster validity. I also co-developed the preprocessing, GLM, regional extraction and group analysis. Vassili De Palma developed the comparison architectures, Bayesian selection and model averaging, and evaluated model fit. Riddhi Barbhaiya co-developed the GLM, regional extraction and group analysis, researched the theoretical motivation and interpreted the clusters. The team report records these contributions in section 7. [Report](docs/report.pdf)

The project code defines the model space, file layouts, restart logic, feature extraction and analysis workflow. SPM supplies the GLM and DCM routines, FSL supplies distortion correction, and MATLAB's Statistics and Machine Learning Toolbox supplies the mixture optimizer and statistical tests. TCP supplied the scans and phenotype data. The course supplied examples for an independent dataset. [Code map](code/README.md) · [Data contract](data/README.md) · [Credits and license scope](THIRD_PARTY.md)

## References

- Chopra et al. (2025), *The Transdiagnostic Connectome Project*. [Dataset and citation](https://openneuro.org/datasets/ds005237)
- Friston, Harrison and Penny (2003), *Dynamic causal modelling*. [Paper](https://doi.org/10.1016/S1053-8119(03)00202-7)
- Stephan et al. (2009), *Bayesian model selection for group studies*. [Paper](https://doi.org/10.1016/j.neuroimage.2009.03.025)
- Brodersen et al. (2014), *Dissecting psychiatric spectrum disorders by generative embedding*. Frässle et al. (2020), *Predicting individual clinical trajectories of depression with generative embedding*. [Full references in the team report](docs/report.pdf)
