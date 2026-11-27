# Building a subject model

These builders translate event timing and regional signals into SPM jobs and a bilinear DCM. One architecture setting selects the right face circuit or the V1–amygdala–OFC circuit. The original entry points delegate to the shared builder.

<img src="../../assets/report-02-architectures.png" alt="Four architectures defined by topology and modulation" width="330">

| Field | Shape | Meaning |
| --- | --- | --- |
| `Y.y` | scans × 3 | One BOLD time series per node |
| `U.u` | microtime bins × inputs | Driving signal, with separate angry and fearful inputs in modulated and factorial models |
| `a` | 3 × 3 | Baseline mask, indexed as target by source |
| `b` | 3 × 3 × inputs | Modulation mask per input |
| `c` | 3 × inputs | Driving input to the entry node |

After GLM and VOI extraction, call `batch_dcm_unilateral(sid,true)` to inspect a struct before inversion. An unmodulated comparison uses one input. The factorial null retains three input columns with zero modulation masks for alignment across the four models. Preprocessing, GLM, VOI and second-level batch builders live alongside the DCM code. [Setup](../README.md) · [Network builder](batch_dcm.m) · [Course references](../../THIRD_PARTY.md)
