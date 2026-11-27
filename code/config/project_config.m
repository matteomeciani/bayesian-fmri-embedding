function cfg = project_config()
% PROJECT_CONFIG  Central configuration for the TN final project pipeline.

base = fileparts(fileparts(fileparts(mfilename('fullpath'))));
cfg.data_root = resolve_root('TNU_DATA_ROOT', fullfile(base, 'data'), base);
cfg.deriv_root = resolve_root('TNU_DERIV_ROOT', fullfile(base, 'derivatives'), base);
cfg.results_root = resolve_root('TNU_RESULTS_ROOT', fullfile(base, 'results'), base);
cfg.dcm_root = resolve_root('TNU_DCM_ROOT', cfg.results_root, base);

% FSL binary root directory. Set FSLDIR in your environment (e.g. via module load fsl/6.0.5).
cfg.fsl_dir = getenv('FSLDIR');

% Preprocessing
cfg.tr             = 0.8;         % seconds (TCP, multiband-8)
cfg.n_slices       = 72;          % slices per volume (multiband-8, 9 temporal groups)
cfg.smoothing_fwhm = [6 6 6];     % mm — matched-filter for amygdala (Sladky 2022)
cfg.normalise_vox  = [2 2 2];     % mm isotropic MNI output

% GLM
cfg.glm_hpf    = 128;            % high-pass filter cutoff (s)
cfg.glm_fmri_t  = 9;             % microtime resolution = n slice groups (72 slices / MB-8)
cfg.glm_fmri_t0 = 5;             % microtime onset = fmri_t/2, matches STC reference = TR/2

% VOI
cfg.voi_radius          = 8;    % mm sphere radius for VOI extraction
cfg.peak_search_radius  = 10;   % mm search radius for per-subject peak localisation

% ROI coordinates (MNI, group peaks)
% -------------------------------------------------------------------------
% Textbook / placeholder coordinates (kept for reference)
%
%   R_dlPFC  [44 36 24]      Sladky 2022 / Hariri lab DLPFC
%   R_FFA    [42 -50 -20]    Kanwisher canonical FFA
%   R_OFA    [42 -78 -10]    Pitcher 2011 OFA
%   R_Amyg   [22 -4 -18]     SPM Anatomy toolbox CMA centroid
%   R_OFC    [4 48 -18]      medial OFC (Sladky 2022)
%   V1       [0 -90 0]       canonical calcarine seed
%
% -------------------------------------------------------------------------
% Refined coordinates — (from group analysis, used to start search to localise per-subject peaks)
%
%   R_dlPFC  [48 42 6]       T=8.51   identical to first run (still VLPFC)
%   L_dlPFC  [-48 26 26]     T=5.66   canonical dlPFC z-level (not in DCM)
%   R_FFA    [36 -44 -16]    T=11.26  identical to first run
%   L_FFA    [-36 -50 -16]   T=12.05  NEW — strongest peak in contrast
%   R_OFA    [42 -78 -10]    no right-hemi peak survived; placeholder kept
%   L_OFA    [-38 -84 -6]    T=10.39  NEW
%   R_Amyg   [38 2 -20]      T=5.95   confirms first-run lateral shift (~2 mm)
%   L_Amyg   [-30 2 -14]     T=6.23   NEW
%   R_OFC    [40 22 -22]     T=3.91   SWITCHED medial → lateral OFC
%   V1       [0 -90 0]       canonical seed; localise from face_plus_shape
%
cfg.rois = struct( ...
    'name',  {'R_dlPFC',    'R_FFA',        'L_FFA',        ...
              'R_OFA',      'L_OFA',        ...
              'R_Amyg',     'L_Amyg',       'R_OFC',        'V1'}, ...
    'coord', {[48 42 6],    [36 -44 -16],   [-36 -50 -16],  ...
              [42 -78 -10], [-38 -84 -6],   ...
              [38 2 -20],   [-30 2 -14],    [40 22 -22],    [0 -90 0]});


% Literature coordinates (textbook / canonical sources) for each ROI.
% Used by visualize_glm roi_peak_check to compare individual GLM peaks
% against published references rather than data-driven group coordinates.
% Sources: Sladky 2022, Kanwisher 1997, Pitcher 2011, SPM Anatomy toolbox
cfg.rois(1).coord_lit = [44 36 24];    % R_dlPFC  — Sladky 2022 / Hariri lab
cfg.rois(2).coord_lit = [42 -50 -20];  % R_FFA    — Kanwisher 1997 canonical
cfg.rois(3).coord_lit = [-42 -50 -20]; % L_FFA    — mirror of Kanwisher
cfg.rois(4).coord_lit = [42 -78 -10];  % R_OFA    — Pitcher 2011
cfg.rois(5).coord_lit = [-42 -78 -10]; % L_OFA    — mirror of Pitcher
cfg.rois(6).coord_lit = [22 -4 -18];   % R_Amyg   — SPM Anatomy toolbox CMA centroid
cfg.rois(7).coord_lit = [-22 -4 -18];  % L_Amyg   — mirror of CMA centroid
cfg.rois(8).coord_lit = [4 48 -18];    % R_OFC    — medial OFC, Sladky 2022
cfg.rois(9).coord_lit = [0 -90 0];     % V1       — canonical calcarine seed

% DCM model ROI names (order defines node indices in batch_dcm)
%   1: V1       — early visual / face-processing entry point
%   2: R_Amyg   — subcortical affective evaluation
%   3: R_OFC    — regulatory hub (downregulates amygdala; Sladky 2022)
cfg.dcm_roi_names = {'V1', 'R_Amyg', 'R_OFC'};

% Contrast index used to localise V1 (face_plus_shape, contrast 4 in batch_glm)
cfg.voi_v1_contrast = 4;

% DCM, hemodynamic & model-space parameters
cfg.dcm_te = 0.028;   % echo time (s); ~28 ms for TCP (check JSON sidecar)


% Number of random starting values for multi-start VBL inversion.
% One additional start at the prior mean (SPM default) is always appended,
% so the total number of inversions per subject per model is n_starts + 1.
cfg.dcm_n_starts = 5;

% Generative embedding
% Parameter types included in the embedding vector (edit before run_bma):
%   'A'  — intrinsic (endogenous) connectivity parameters
%   'B'  — modulatory (condition-specific) parameters  ← primary interest
%   'C'  — driving input parameters
cfg.ge_param_types = {'A', 'B'};  % default: A + B; exclude C (less interpretable)

% Clustering
cfg.clust_k_range  = 2:6;   % range of k values to evaluate
cfg.clust_n_boot   = 100;   % bootstrap resamples for stability assessment

% =========================================================================
% Model-comparison architectures (run_dcm_comparison / run_bms_comparison)
% =========================================================================
% Four architectures are compared:
%   M1 unilateral_mod     — 3-node right-hemisphere, modulated (AN+FE)
%   M2 unilateral_unmod   — same network, no modulation
%   M3 ofc_mod            — current 3-node V1/Amy/OFC, modulated (AN+FE)
%   M4 ofc_unmod          — same network, no modulation
%
% All matrices follow the DCM convention: A(i,j)=1  =>  j drives i.
% U input order for modulated models: [all_faces, AN, FE]  (3 columns)
% U input order for unmodulated models: [all_faces]         (1 column)


% ---- Unilateral right hemisphere (M1/M2) -----------------------------
% Node order: [R_OFA=1, R_FFA=2, R_Amyg=3]
cfg.dcm_unilateral_roi_names = {'R_OFA','R_FFA','R_Amyg'};


cfg.dcm_unilateral_a = [...
    1  1  0; ...   % rOFA: self + rFFA(back)
    1  1  1; ...   % rFFA: rOFA(fwd) + self + rAmy(back)
    0  1  1];      % rAmy: rFFA(fwd) + self

cfg.dcm_unilateral_b_emo = [...
    0  1  0; ...
    1  0  1; ...
    0  1  0];

cfg.dcm_unilateral_c = [1; 0; 0];   % all_faces -> R_OFA


% ---- OFC model with split emotion inputs (M3/M4) ----------------------
% Node order: [V1=1, R_Amyg=2, R_OFC=3]
cfg.dcm_ofc_roi_names = {'V1','R_Amyg','R_OFC'};

%          V1  Amyg  OFC
cfg.dcm_ofc_a = [1  0  0; ...   % V1:   self
                 1  1  1; ...   % Amyg: V1(fwd) + self + OFC(top-down)
                 0  1  1];      % OFC:  Amyg(fwd) + self

cfg.dcm_ofc_c = [1; 0; 0];     % all_faces -> V1 only

%          V1  Amyg  OFC
cfg.dcm_ofc_b_emo = [0  0  0; ...
                     1  0  1; ...   % V1->Amyg, OFC->Amyg modulated by emotion
                     0  1  0];


% ---- Unilateral architecture — factorial modulation expansion (to run BMA) --------
% A and C fixed (cfg.dcm_unilateral_a, cfg.dcm_unilateral_c).
% U input order = [all_faces, AN, FE] (3 columns) — same as unilateral_mod.
% B_AN and B_FE share the same modulation pattern within each model.
%
% Eligible B entries (off-diagonal A=1 in cfg.dcm_unilateral_a):
%   forward:  (2,1) rOFA->rFFA,  (3,2) rFFA->rAmy
%   backward: (1,2) rFFA->rOFA,  (2,3) rAmy->rFFA
%
%   M1 uni_null     — emotion does not modulate any connection
%   M2 uni_forward  — emotion modulates feedforward only (OFA->FFA, FFA->Amy)
%   M3 uni_backward — emotion modulates feedback only (FFA->OFA, Amy->FFA)
%   M4 uni_full     — emotion modulates all 4 (== existing unilateral_mod;
%                     NOT re-inverted, reused from run_dcm_comparison)

cfg.dcm_uni_models(1).name = 'uni_null';
cfg.dcm_uni_models(1).b    = zeros(3, 3);

cfg.dcm_uni_models(2).name = 'uni_forward';
cfg.dcm_uni_models(2).b    = [0 0 0; 1 0 0; 0 1 0];

cfg.dcm_uni_models(3).name = 'uni_backward';
cfg.dcm_uni_models(3).b    = [0 1 0; 0 0 1; 0 0 0];

cfg.dcm_uni_models(4).name = 'uni_full';   % == unilateral_mod (alias only)
cfg.dcm_uni_models(4).b    = [0 1 0; 1 0 1; 0 1 0];

cfg.dcm_uni_n_models = numel(cfg.dcm_uni_models);

% Which models run_dcm_uni_factorial.m should invert (model 4 reused from run_dcm_comparison).
% Model 4 (Full) already exists as unilateral_mod and is reused at the
% BMS / BMA step, so it is excluded here.
cfg.dcm_uni_to_run = 1:3;



% ---- Folder names for run_dcm_comparison output ----------------------
cfg.dcm_comp_models = struct( ...
    'label',    {'unilateral_mod','unilateral_unmod', ...
                 'ofc_mod','ofc_unmod'}, ...
    'arch',     {'unilateral','unilateral', ...
                 'ofc','ofc'}, ...
    'modulated',{true, false, true, false} ...
);

cfg.bma_models     = {'uni_null','uni_forward','uni_backward','unilateral_mod'};
cfg.bma_method     = 'RFX';     % per-subject softmax weighting
cfg.bma_occam_odds = 0;         % 0 = keep all models; 0.05 = Frässle-style window

end

function path = resolve_root(variable, fallback, base)
path = getenv(variable);
if isempty(path)
    path = fallback;
elseif ~startsWith(path, filesep) && isempty(regexp(path, '^[A-Za-z]:[/\\\\]', 'once'))
    path = fullfile(base, path);
end
end
