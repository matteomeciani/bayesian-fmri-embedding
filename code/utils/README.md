# Files, stimulus timing and quality control

The helpers resolve a participant's files across stages and convert stimulus filenames into angry and fearful event lists. QC functions inspect intermediate products independently of the group models.

![Group activation overlaid on anatomy, with regional seed and peak markers](../../assets/report-03-activation.png)

| Helper | Inspect |
| --- | --- |
| `get_subject_dirs(sid)` | BIDS input, corrected images, GLM, VOI and DCM locations |
| `get_all_subjects('glm')` | Subjects with a GLM completion flag |
| `parse_emotion_onsets(sid)` | Onset and duration vectors from face trials containing `_AN_` or `_FE_` in `stimLeft` |
| `verify_outputs`, `verify_glm`, `verify_voi` | Expected outputs for each completed stage |
| `visualize_preproc`, `visualize_glm` | Per-subject QC PNGs |

Start with `addpath(genpath('code'))`, then `dirs = get_subject_dirs(sid)` using a downloaded participant ID. Clinical interpretation has its own [guide](plotting/README.md). [Setup](../README.md) · [Data contract](../../data/README.md)
