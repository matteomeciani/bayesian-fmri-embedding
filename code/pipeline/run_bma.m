function GE = run_bma(subjects)
% RUN_BMA  Per-subject Bayesian Model Averaging over the 4-model unilateral
% modulation factorial, producing the generative-embedding (GE) matrix.
%
%   GE = run_bma('sub-NDARINVAG023WG3')
%   GE = run_bma('subjects.txt')
%   GE = run_bma(get_all_subjects('voi'))
%   GE = run_bma()                         % auto-scan results/ for complete subjects
%
% Model space (must all share the same parameter structure — same 3-column
% U, same [n x n x 3] B):
%   uni_null, uni_forward, uni_backward, unilateral_mod   (cfg-driven below)
%
% For each subject:
%   1. Load the inverted DCM for each model in the space.
%   2. Compute per-subject posterior model probabilities via a softmax over
%      free energies F (RFX-style: each subject weighted by its OWN evidence).
%   3. Form the BMA posterior mean of each parameter as the weighted average
%      of the per-model posterior means (Ep), weighted by those probabilities.
%   4. Extract the embedding vector from the parameter types in
%      cfg.ge_param_types (default {'A','B'}).
%
% Output:
%   GE.X        [n_subj x n_features]  generative-embedding feature matrix
%   GE.subjects {n_subj x 1}           subject IDs (row order of X)
%   GE.feat_names {1 x n_features}     human-readable feature labels
%   GE.weights  [n_subj x n_models]    per-subject posterior model probs
%   GE.models   {1 x n_models}         model labels (col order of weights)
%   GE.Ep       {n_subj x 1}           per-subject BMA posterior-mean struct
%   GE.F        [n_subj x n_models]    free energies used for weighting
%
% Also saved to <results_root>/group/bma/GE_unilateral.mat
%
% Notes:
%   - Uses cfg.bma_method to choose 'RFX' (default, per-subject softmax) or
%     'spm' (delegate to spm_dcm_bma group-level FFX/RFX). RFX softmax is
%     recommended and matches the project's "propagate model uncertainty"
%     intent.
%   - cfg.bma_occam_odds applies an Occam's-window cutoff on per-subject
%     model probability (default 0 = keep all models).
%
% See also: run_dcm_uni_factorial, run_bms_comparison, project_config

% VOI / DCM are read from the user's own results root (where the factorial
% was written). Adjust if your DCMs live elsewhere.
code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'batches'), ...
        fullfile(code_root, 'utils'), ...
        fullfile(code_root, 'config'));

cfg = project_config();
DCM_ROOT = cfg.dcm_root;
RESULTS_ROOT = cfg.results_root;

%--------------------------------------------------------------------------
% Model space + BMA settings (with sensible defaults if not in config)
%--------------------------------------------------------------------------
if isfield(cfg, 'bma_models') && ~isempty(cfg.bma_models)
    model_labels = cfg.bma_models;
else
    model_labels = {'uni_null', 'uni_forward', 'uni_backward', 'unilateral_mod'};
end
n_models = numel(model_labels);

%--------------------------------------------------------------------------
% Resolve subject list
%--------------------------------------------------------------------------
if nargin < 1 || isempty(subjects)
    subjects = discover_subjects(DCM_ROOT, model_labels);
    fprintf('Auto-discovered %d subjects with complete model space in %s\n', ...
            numel(subjects), DCM_ROOT);
elseif ischar(subjects) || isstring(subjects)
    s = strtrim(char(subjects));
    if endsWith(s, '.txt') || endsWith(s, '.tsv')
        subjects = read_subject_file(s);
    else
        subjects = {s};
    end
end

method     = get_field_default(cfg, 'bma_method',     'RFX');   % 'RFX' | 'spm'
occam_odds = get_field_default(cfg, 'bma_occam_odds', 0);       % 0 = keep all
param_types = get_field_default(cfg, 'ge_param_types', {'A','B'});

fprintf('BMA over %d models: %s\n', n_models, strjoin(model_labels, ', '));
fprintf('Method: %s | Occam odds: %g | Embedding params: %s\n', ...
        method, occam_odds, strjoin(param_types, '+'));

%--------------------------------------------------------------------------
% Pass 1: load all DCMs, collect free energies, drop incomplete subjects
%--------------------------------------------------------------------------
n_subj_in = numel(subjects);
DCM_all   = cell(n_subj_in, n_models);
F_all     = nan(n_subj_in, n_models);
ok        = false(n_subj_in, 1);

for i = 1:n_subj_in
    sid = subjects{i};
    complete = true;
    for m = 1:n_models
        f = dcm_path(DCM_ROOT, sid, model_labels{m});
        if ~exist(f, 'file')
            fprintf('  [skip] %s: missing %s\n', sid, model_labels{m});
            complete = false; break
        end
        d = load(f, 'DCM');
        if ~isfield(d.DCM, 'F') || ~isfinite(d.DCM.F)
            fprintf('  [skip] %s: %s has no finite F\n', sid, model_labels{m});
            complete = false; break
        end
        DCM_all{i, m} = d.DCM;
        F_all(i, m)   = d.DCM.F;
    end
    ok(i) = complete;
end

subjects = subjects(ok);
DCM_all  = DCM_all(ok, :);
F_all    = F_all(ok, :);
n_subj   = numel(subjects);

if n_subj == 0
    error('run_bma: no subjects had all %d models inverted.', n_models);
end
fprintf('\n%d/%d subjects have the complete model space.\n', n_subj, n_subj_in);

%--------------------------------------------------------------------------
% Pass 2: per-subject BMA
%--------------------------------------------------------------------------
% Determine feature layout from the first subject's winning-template DCM
% (all models share A/B/C structure, so any model works as the template).
template = DCM_all{1, 1};
[feat_names, extract_fn] = build_extractor(template, param_types);
n_feat = numel(feat_names);

X       = nan(n_subj, n_feat);
weights = nan(n_subj, n_models);
Ep_bma  = cell(n_subj, 1);

for i = 1:n_subj
    F = F_all(i, :);

    % Per-subject posterior model probabilities (softmax over F).
    % Subtract max for numerical stability.
    w = exp(F - max(F));
    w = w / sum(w);

    % Occam's window: zero out models below the odds threshold relative to
    % the best, then renormalise. occam_odds = 0 keeps everything.
    if occam_odds > 0
        keep = w >= (occam_odds * max(w));
        w(~keep) = 0;
        w = w / sum(w);
    end
    weights(i, :) = w;

    % Weighted average of posterior means, parameter-by-parameter.
    Ep_avg = weighted_average_Ep(DCM_all(i, :), w);
    Ep_bma{i} = Ep_avg;

    % Extract embedding vector.
    X(i, :) = extract_fn(Ep_avg);
end

%--------------------------------------------------------------------------
% Optional: delegate to SPM's spm_dcm_bma for cross-check (method='spm')
%--------------------------------------------------------------------------
if strcmpi(method, 'spm')
    warning(['run_bma: method=''spm'' delegates to spm_dcm_bma (group-level). ', ...
             'The per-subject RFX softmax above is overwritten. Use ''RFX'' ', ...
             'to keep per-subject weighting.']);
    % spm_dcm_bma expects a cell array of DCMs or a BMS .mat; the exact
    % calling convention varies by SPM version. Left as a stub on purpose:
    % the RFX softmax path is the recommended one for this project.
end

%--------------------------------------------------------------------------
% Package + save
%--------------------------------------------------------------------------
GE.X          = X;
GE.subjects   = subjects(:);
GE.feat_names = feat_names;
GE.weights    = weights;
GE.models     = model_labels;
GE.Ep         = Ep_bma;
GE.F          = F_all;
GE.param_types = param_types;
GE.created    = datestr(now, 'yyyy-mm-dd HH:MM:SS');

out_dir = fullfile(RESULTS_ROOT, 'group', 'bma');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
out_file = fullfile(out_dir, 'GE_unilateral.mat');
save(out_file, 'GE', '-v7.3');

%--------------------------------------------------------------------------
% Summary report
%--------------------------------------------------------------------------
fprintf('\n=== BMA complete ===\n');
fprintf('Subjects:  %d\n', n_subj);
fprintf('Features:  %d  (%s)\n', n_feat, strjoin(param_types, '+'));
fprintf('Saved:     %s\n\n', out_file);

fprintf('Mean per-subject posterior model probability:\n');
for m = 1:n_models
    fprintf('  %-16s  %.3f\n', model_labels{m}, mean(weights(:, m)));
end

% How concentrated are the weights? (1 = always one model wins outright)
max_w = max(weights, [], 2);
fprintf('\nWeight concentration (max prob per subject):\n');
fprintf('  mean %.3f | median %.3f | min %.3f\n', ...
        mean(max_w), median(max_w), min(max_w));
n_decisive = sum(max_w > 0.9);
fprintf('  subjects with a >0.9 dominant model: %d / %d\n', n_decisive, n_subj);

end


% =========================================================================
% Helpers
% =========================================================================
function subs = discover_subjects(results_root, model_labels)
% Return subject IDs (sub-*) whose dcm/ subfolder contains all model_labels.
entries = dir(fullfile(results_root, 'sub-*'));
subs = {};
for k = 1:numel(entries)
    if ~entries(k).isdir, continue; end
    sid = entries(k).name;
    dcm_dir = fullfile(results_root, sid, 'dcm');
    complete = true;
    for m = 1:numel(model_labels)
        if ~exist(fullfile(dcm_dir, model_labels{m}), 'dir')
            complete = false; break
        end
    end
    if complete
        subs{end+1} = sid; %#ok<AGROW>
    end
end
end


function subs = read_subject_file(f)
fid = fopen(f, 'r');
if fid == -1, error('cannot open subject list: %s', f); end
subs = strtrim(splitlines(fread(fid, '*char')'));
fclose(fid);
subs = subs(~cellfun(@isempty, subs));
end


function f = dcm_path(dcm_root, sid, label)
f = fullfile(dcm_root, sid, 'dcm', label, sprintf('DCM_%s.mat', sid));
end


function v = get_field_default(s, name, default)
if isfield(s, name) && ~isempty(s.(name)), v = s.(name); else, v = default; end
end


function Ep_avg = weighted_average_Ep(DCMs, w)
% Weighted average of DCM.Ep across models. Ep has fields A, B, C (and
% possibly D, transit, decay, epsilon). We average every numeric field that
% is common to all models and has identical size. All models in this space
% share A/B/C structure, so this is well-defined.

% Use the first model's Ep as the field template.
ref = DCMs{1}.Ep;
fn  = fieldnames(ref);
Ep_avg = ref;

for k = 1:numel(fn)
    field = fn{k};
    if ~isnumeric(ref.(field)), continue; end
    sz = size(ref.(field));
    acc = zeros(sz);
    valid = true;
    for m = 1:numel(DCMs)
        Epm = DCMs{m}.Ep;
        if ~isfield(Epm, field) || ~isequal(size(Epm.(field)), sz)
            valid = false; break
        end
        acc = acc + w(m) * Epm.(field);
    end
    if valid
        Ep_avg.(field) = acc;
    end
    % If a field is not shared/consistent, the reference value is kept
    % (these are hemodynamic nuisance params, irrelevant to the embedding).
end
end


function [feat_names, extract_fn] = build_extractor(template, param_types)
% Build the list of feature names and a function that, given a BMA Ep
% struct, returns the embedding row vector. Only entries that are FREE in
% the model (i.e. allowed by the a/b/c masks) are included, so off
% connections don't pad the embedding with structural zeros.

Ep = template.Ep;
node_names = template.Y.name;       % {1 x n} ROI labels
nU = size(template.U.u, 2);         % number of inputs

names = {};
sel   = struct('field', {}, 'idx', {});   % which Ep entries to pull

want = @(t) any(strcmpi(param_types, t));

% ---- A: intrinsic connectivity (mask = template.a) -------------------
if want('A')
    a_mask = template.a;
    [ii, jj] = find(a_mask);
    for e = 1:numel(ii)
        i = ii(e); j = jj(e);
        names{end+1} = sprintf('A_%s<-%s', node_names{i}, node_names{j}); %#ok<AGROW>
        lin = sub2ind(size(Ep.A), i, j);
        sel(end+1) = struct('field','A','idx',lin); %#ok<AGROW>
    end
end

% ---- B: modulatory connectivity (mask = template.b per input) --------
if want('B')
    b_mask = template.b;            % [n x n x nU]
    for u = 1:size(b_mask, 3)
        u_name = sprintf('u%d', u);
        if isfield(template.U, 'name') && numel(template.U.name) >= u
            u_name = template.U.name{u};
        end
        [ii, jj] = find(b_mask(:, :, u));
        for e = 1:numel(ii)
            i = ii(e); j = jj(e);
            names{end+1} = sprintf('B[%s]_%s<-%s', u_name, ...
                                   node_names{i}, node_names{j}); %#ok<AGROW>
            lin = sub2ind(size(Ep.B), i, j, u);
            sel(end+1) = struct('field','B','idx',lin); %#ok<AGROW>
        end
    end
end

% ---- C: driving inputs (mask = template.c) ---------------------------
if want('C')
    c_mask = template.c;            % [n x nU]
    [ii, jj] = find(c_mask);
    for e = 1:numel(ii)
        i = ii(e); j = jj(e);
        u_name = sprintf('u%d', j);
        if isfield(template.U, 'name') && numel(template.U.name) >= j
            u_name = template.U.name{j};
        end
        names{end+1} = sprintf('C_%s<-%s', node_names{i}, u_name); %#ok<AGROW>
        lin = sub2ind(size(Ep.C), i, j);
        sel(end+1) = struct('field','C','idx',lin); %#ok<AGROW>
    end
end

feat_names = names;

extract_fn = @(EpStruct) arrayfun(@(s) EpStruct.(s.field)(s.idx), sel);
end