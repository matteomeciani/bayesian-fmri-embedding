# Clinical score analysis

The program joins clinical records by source ID and tests each score across the five supplied clusters. It records an F statistic, unadjusted p, Benjamini–Hochberg adjusted p, eta squared and valid sample size per score.

![Historical and sensitivity analyses compared](../../../assets/clinical-sensitivity.png)

| Run on the same 213 matched participants | Significant at q < 0.05 | Minimum q |
| --- | ---: | ---: |
| Historical numeric values | 9 of 83 | 0.00822 |
| Exclude values 999 and 9999 | 0 of 83 | 0.12890 |

Prepare the [local clinical tables](../../../data/README.md), then run the following from the repository root after adding `code` and its subdirectories to the MATLAB path.

```matlab
score_anova('data','results/clinical-historical')
score_anova('data','results/clinical-sensitivity',[999 9999])
```

Use distinct output folders. If a demographics file lacks cluster columns, `cluster_assignment('data',[],'results/clinical')` uses the local `docs/participants.tsv` mapping and rewrites the working demographics table. `cluster_visualization('data',[],'results/clinical')` plots demographic distributions. The historical assignments differ from a fresh prediction for one participant. [Verification](../../../docs/verification.md) · [Original team interpretation](../../../docs/report.pdf)
