"""Reload the fitted mixture and optionally rebuild its input from DCM posteriors."""
import argparse
from pathlib import Path

import numpy as np


ROOT = Path(__file__).resolve().parents[1]
MODELS = ("uni_null", "uni_forward", "uni_backward", "unilateral_mod")


def recover_embedding(archive):
    evidence = np.column_stack([archive[f"factorial_{m}_F"] for m in MODELS])
    weights = np.exp(evidence - evidence.max(axis=1, keepdims=True))
    weights /= weights.sum(axis=1, keepdims=True)
    matrices = np.stack([archive[f"factorial_{m}_A"] for m in MODELS], axis=1)
    averaged = (matrices * weights[:, :, None, None]).sum(axis=1)
    source, target = np.nonzero(archive["factorial_A_mask"].T)
    return averaged[:, target, source]


def evaluate(fit):
    x = fit["embedding"]
    means, variances = fit["means"], fit["variances"]
    residual = x[:, None, :] - means
    terms = np.log(2 * np.pi * variances) + residual**2 / variances
    log_joint = np.log(fit["mixing_weights"]) - 0.5 * terms.sum(axis=2)
    labels = log_joint.argmax(axis=1)
    log_likelihood = np.logaddexp.reduce(log_joint, axis=1).sum()
    k, dimensions = means.shape
    n_params = k * (2 * dimensions + 1) - 1
    bic = n_params * np.log(len(x)) - 2 * log_likelihood
    aic = 2 * n_params - 2 * log_likelihood

    # MATLAB silhouette uses squared Euclidean distance by default.
    distances = ((x[:, None, :] - x[None, :, :]) ** 2).sum(axis=2)
    counts = np.bincount(labels, minlength=k)
    means_to_clusters = np.column_stack([
        distances[:, labels == j].mean(axis=1) for j in range(k)
    ])
    rows = np.arange(len(x))
    within = means_to_clusters[rows, labels] * counts[labels] / (counts[labels] - 1)
    means_to_clusters[rows, labels] = np.inf
    nearest = means_to_clusters.min(axis=1)
    silhouette = np.mean((nearest - within) / np.maximum(nearest, within))

    np.testing.assert_allclose([bic, aic], [fit["bic"][k - 1], fit["aic"][k - 1]], atol=1e-6)
    np.testing.assert_array_equal(counts, [72, 82, 42, 11, 12])
    np.testing.assert_allclose(silhouette, 0.175022932, atol=1e-8)
    print(f"{len(x)} participants | {dimensions} A parameters | cluster sizes {counts.tolist()}")
    print(f"BIC selects K={fit['bic'].argmin() + 1} | AIC selects K={fit['aic'].argmin() + 1}")
    print(f"K={k} BIC {bic:.3f} | AIC {aic:.3f} | mean silhouette {silhouette:.6f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--posteriors", type=Path, help="Optional fitted-parameter release (.npz)")
    args = parser.parse_args()
    with np.load(ROOT / "results" / "mixture.npz", allow_pickle=False) as fit:
        if args.posteriors:
            with np.load(args.posteriors, allow_pickle=False) as archive:
                np.testing.assert_allclose(recover_embedding(archive), fit["embedding"], atol=1e-12, rtol=0)
                print("Factorial fits reproduce every embedding coefficient.")
        evaluate(fit)


if __name__ == "__main__":
    main()
