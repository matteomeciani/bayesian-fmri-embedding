# Replay the analysis from fitted parameters

The NumPy verifier rebuilds cluster assignments and diagnostics from the included checkpoint. The optional release also lets it reconstruct every embedding coefficient from the component DCM fits.

![Posterior weight contributed by each factorial model](../assets/factorial-weights.png)

| Command, from the repository root | Inputs | Expected output |
| --- | --- | --- |
| `python scripts/verify_results.py` | Included `results/mixture.npz` | K=5 by BIC, silhouette 0.175023 |
| `bash scripts/download_models.sh OWNER/REPO` | Published GitHub release v1.0.0 and GitHub CLI | SHA-256 verified `release-assets/dcm-posteriors.npz` |
| `python scripts/verify_results.py --posteriors release-assets/dcm-posteriors.npz` | Local release file and included mixture | Agreement on all 1,533 embedding coefficients |

Install the Python dependency with `python -m pip install -r requirements.txt`. The downloader stages the requested file in a temporary directory and verifies its digest before replacing the local copy. The local handoff already contains the optional file. The remote download becomes available after the owner creates the release. [Release schema](../results/README.md) · [MATLAB fitting code](../code/README.md)
