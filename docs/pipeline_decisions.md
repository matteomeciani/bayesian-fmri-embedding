# Imaging and modeling choices

| Stage | Decision in the implementation | Reason or consequence |
| --- | --- | --- |
| Distortion correction | Apply FSL topup using paired AP/PA spin-echo images before the spatial batch | Correct EPI distortion in the working copy of the BOLD data |
| Slice timing and realignment | Use the acquisition sidecar, TR 0.8 s and 9 microtime bins. Estimate motion and a mean image. | Align timing and supply motion regressors for the GLM |
| Spatial processing | Segment T1, coregister, normalize functional images to 2 mm and smooth at 6 mm FWHM | Bring scans into a common anatomical space |
| GLM | Face, shape and cue regressors plus six motion terms | Estimate task contrasts and an effects-of-interest F contrast |
| Regional extraction | Search within 10 mm of the configured seed and extract the first eigenvariate in an 8 mm sphere | Accommodate individual variation in peak location |
| DCM | Fit a deterministic bilinear model with one neural state per node | Separate directed baseline coupling, modulatory changes and driving inputs |
| Embedding | Use per-person softmax evidence weights and the first model's parameter mask | The historical null template selects seven A features |
| Clustering | Evaluate diagonal mixtures for K=1 to 12 with 50 replicates per K and ridge 0.0001 | Compare penalized likelihoods and check separation in the original feature space |

The configuration includes nine ROI seeds for QC and extraction. Five distinct regions appear across the two candidate three-node networks. The report's 28-person localization figure is a subset of the 219-person task analysis. [Builders](../code/batches/README.md) · [Source report](report.pdf)
