# Numerical verification and archive audit

The baseline was the original ETH team checkout at `de6e3ed` plus its local result files. The portfolio was tested against those same files using separate output directories. MATLAB R2025b, Statistics and Machine Learning Toolbox and locally installed SPM25 were available. The historical project describes SPM12.

| Check | Outcome |
| --- | --- |
| DCM specification | Eight complete MATLAB DCM structs matched field for field on fixed synthetic events and regional signals. These cover four comparison configurations and four factorial settings, including the reused full model. |
| Individual comparison archive | 218 subjects × 4 comparison fits matched their rows in the 219-subject group log-evidence matrix exactly. A fifth legacy fit per archived subject was outside the comparison. |
| Group model selection | The 219-subject checkpoint stores PXP 0.803457 for the unilateral modulated model. SPM on its saved evidences returned 0.803743 with seed 42, versus 0.804 in the report. SPM samples exceedance probabilities. The original and refactored pipelines gave identical seeded PXP on the 218 common individual fits (0.784 rounded). |
| Signal fit | Recomputed mean regional, mean-centered R² across the 218 available sets: unilateral modulated 0.2492, unilateral unmodulated 0.2145, OFC modulated 0.0745, OFC unmodulated 0.0533. The report gives 0.25, 0.22, 0.08 and 0.05 respectively. Individual signals for the missing comparison subject are unavailable in this archive. |
| BMA | Reloaded all 876 factorial fits. The original and refactored MATLAB workflows each reproduced the stored 219 × 7 matrix exactly after subject alignment. The null template explains the absence of B features. |
| Mixture fitting | All 12 BIC and AIC values matched the checkpoint on refit. K=5 yielded BIC −544.474237, AIC −795.265545 and mean silhouette 0.175022932. One K=12 replicate reached the iteration limit. The selected K=5 result was unaffected. |
| Clinical results | The archived 83-row ANOVA and 90-row Tukey tables matched the MATLAB replay. Of the historical 90 pairwise tests, 34 passed 0.05, all involving cluster 5. Two of its nine comparisons against cluster 4 missed that threshold. |
| Sensitivity | Treating 999 and 9999 as missing removed 90 entries across 38 scores in 14 participants. Significant scores fell from 9 to 0. Minimum adjusted p rose to 0.128899875. This tests a coding assumption, pending the score-specific dictionaries. |

The GMM assigned 72, 82, 42, 11 and 12 participants to clusters 1–5. One saved clinical assignment places a predicted cluster-1 participant in cluster 2. Joining historical labels to scores produced counts of 70, 80, 41, 11 and 11, before score-specific missingness. The headline sample of 219 and the clinical subgroup of 11 refer to different analysis sets.

## Archive and execution scope

The source contained MATLAB and shell code, 23 PNGs, eight MATLAB figure files with same-name PNGs, two aggregate CSVs, three group/clustering checkpoints and 1,966 individual DCM files. The comparison and factorial folders occupied about 320 MiB on disk. Individual models contain measured time series as well as fitted parameters. The largest single result file was the 1,004,135-byte BMA checkpoint. The portfolio retains the team report, aggregate results, seven fitted features per participant and a parameter-only release. Raw BIDS images, clinical source tables, subject identifiers, completion flags and OS metadata are excluded from the repository.

The BMS pipeline originally saved numerical output and then failed on an unavailable `RdBu` plotting function. The portfolio uses MATLAB's built-in `parula`; the same seeded comparison finished and wrote the figures. Subject and group roots now resolve against the repository, with explicit environment overrides. The SLURM launchers use the submission directory and configured SPM installation. The topup smoke job no longer deletes previous derivatives.

Raw TCP scans and FSL topup were unavailable locally, so the full imaging preprocessing and cohort-level inversion were not repeated. The extra seven-fit inversion parity simulation was stopped after the specification and checkpoint checks. Job scripts passed shell syntax checks. The scheduler and a live GitHub release were unavailable for end-to-end testing.

[Portable checkpoint replay](../scripts/README.md) · [Team report](report.pdf) · [License audit](../THIRD_PARTY.md)
