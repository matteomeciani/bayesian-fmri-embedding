# Report and reproducibility notes

The original report records the hypotheses, figures and division of work. The verification notes connect its numerical claims to the archived fits.

![Group-level random-effects model frequencies](../assets/bms-rfx-expr.png)

| Document | What to look for |
| --- | --- |
| [Team report](report.pdf) | Figures 1–12, Table 1 and section 7 on authorship |
| [Verification](verification.md) | Matched original/portfolio outputs, incomplete comparison archive and phenotype sensitivity |
| [Pipeline decisions](pipeline_decisions.md) | Acquisition timing, region extraction and feature selection |
| [SLURM guide](../sbatch/README.md) | Run the stages on a scheduler |

For a local reproduction with the small included checkpoint, install the root requirements and run `python scripts/verify_results.py` from the repository root. [Results schema](../results/README.md) · [Project credits](../THIRD_PARTY.md)
