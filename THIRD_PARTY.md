# Authorship and license scope

The original was ETH Zürich Translational Neuromodeling project 8, spring 2026. The report credits Riddhi Barbhaiya, Vassili De Palma and Matteo Meciani. The local source checkout at `de6e3ed` has no project license. The remote ETH GitLab project was inaccessible during this audit. Confirm publication permission for team code and figures before making the repository public. [Report, section 7](docs/report.pdf)

The MIT grant in [LICENSE](LICENSE) covers Matteo Meciani's own original code only. Examples supported by the source history are `run_clustering.m`, `run_2ndlevel.m`, `batch_2ndlevel.m` and `get_all_subjects.m`. The new Python checkpoint verifier is also within scope. The shared DCM builder and inversion loop preserve team code. Coauthors' portions, course material, the report, figures, externally supplied data and software are outside this grant.

| Source | Role and terms |
| --- | --- |
| ETH/TNU SRPBS examples | Course reference scripts for preprocessing (Jakob Heinzle), GLM and DCM (Imre Kertesz), and VOI extraction (Stefan Fraessle). No license file accompanied the local example bundle. The standalone examples, atlas and example data are excluded. Treat related SPM batch adaptations as outside the MIT grant pending clarification. |
| SPM12 | External implementation of GLM, DCM inversion and random-effects Bayesian model selection. GPL-2.0-or-later. [Upstream license](https://raw.githubusercontent.com/spm/spm12/main/LICENCE.txt) |
| FSL | External `topup`, `applytopup` and supporting tools. FSL publishes noncommercial terms with component-specific exceptions. [Upstream license](https://fsl.fmrib.ox.ac.uk/fsl/docs/license.html) |
| MATLAB and Statistics and Machine Learning Toolbox | External MathWorks products. A licensed installation is required for the MATLAB fitting workflow. [MathWorks licensing](https://www.mathworks.com/company/aboutus/policies_statements/software_license_agreement.html) |
| Transdiagnostic Connectome Project | External scans and phenotypes. The OpenNeuro dataset declares CC0. Obtain inputs from the data provider. [Dataset declaration](https://raw.githubusercontent.com/OpenNeuroDatasets/ds005237/main/dataset_description.json) |
| NumPy / AWS CLI | External dependencies for checkpoint replay and dataset download respectively. [NumPy license](https://github.com/numpy/numpy/blob/main/LICENSE.txt) · [AWS CLI license](https://raw.githubusercontent.com/aws/aws-cli/develop/LICENSE.txt) |

Report figure 3 includes the SPM canonical anatomical template. Report-associated graphics retain their original authorship. The parameter release contains project-fitted connectivity estimates and free energies. It excludes observed BOLD, questionnaire responses and participant identifiers.
