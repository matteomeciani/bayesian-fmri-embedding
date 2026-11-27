function run_dcm_models(subjects, factorial)
SHARED_VOI_ROOT = getenv('SHARED_VOI_ROOT');

if nargin < 1 || isempty(subjects)
    % Auto-detect subjects_$USER.txt in the repo root
    repo_root   = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    username    = getenv('USER');
    subj_file   = fullfile(repo_root, sprintf('subjects_%s.txt', username));
    if exist(subj_file, 'file')
        fid      = fopen(subj_file, 'r');
        subjects = strtrim(splitlines(fread(fid, '*char')'));
        fclose(fid);
        subjects = subjects(~cellfun(@isempty, subjects));
        fprintf('Loaded %d subjects from %s\n', numel(subjects), subj_file);
    else
        error('No subjects given and %s not found.\nProvide subject IDs or create the file.', subj_file);
    end
elseif ischar(subjects) || isstring(subjects)
    s = strtrim(char(subjects));
    if endsWith(s, '.txt') || endsWith(s, '.tsv')
        fid = fopen(s, 'r');
        if fid == -1, error('run_dcm_comparison: cannot open subject list: %s', s); end
        subjects = strtrim(splitlines(fread(fid, '*char')'));
        fclose(fid);
        subjects = subjects(~cellfun(@isempty, subjects));
    else
        subjects = {s};
    end
end

code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'batches'), fullfile(code_root, 'utils'), fullfile(code_root, 'config'));

spm('defaults', 'fmri');
spm_jobman('initcfg');

cfg = project_config();

n = numel(subjects);
for k = 1:n
    sid = subjects{k};
    fprintf('\n=== DCM %d/%d: %s ===\n', k, n, sid);
    process_subject(sid, cfg, SHARED_VOI_ROOT, factorial);
end

if n > 1
    fprintf('\nDCM batch complete: %d subjects processed.\n', n);
end

end


% =========================================================================
function process_subject(subject_id, cfg, shared_voi_root, factorial)

dirs = get_subject_dirs(subject_id);

% Override VOI path to shared results directory
if nargin >= 3 && ~isempty(shared_voi_root)
    dirs.voi = fullfile(shared_voi_root, subject_id, 'voi');
end

voi_flag = fullfile(dirs.voi, 'voi_done.flag');
if ~exist(voi_flag, 'file')
    error('VOI extraction not complete for %s. Run run_voi first.', subject_id);
end

if factorial
    indices = cfg.dcm_uni_to_run;
else
    indices = 1:numel(cfg.dcm_comp_models);
end

for m = indices
    if factorial
        label = cfg.dcm_uni_models(m).name;
    else
        label = cfg.dcm_comp_models(m).label;
    end

    out_dir  = fullfile(dirs.dcm, label);
    out_file = fullfile(out_dir, sprintf('DCM_%s.mat', subject_id));
    done_flag = fullfile(out_dir, 'dcm_done.flag');

    if exist(done_flag, 'file') && exist(out_file, 'file')
        fprintf('  [%s] already done — skip (delete %s to re-run)\n', label, done_flag);
        continue
    end

    fprintf('  [%s] inverting...\n', label);
    if ~exist(out_dir, 'dir'), mkdir(out_dir); end

    try
        % Build DCM specification (VOI read from shared_voi_root)
        if factorial
            DCM = batch_dcm_unilateral_factorial(subject_id, m, dirs.voi);
            seed_offset = 100 + m;
        else
            model = cfg.dcm_comp_models(m);
            DCM = batch_dcm(subject_id, model.arch, model.modulated, dirs.voi);
            seed_offset = m;
        end
        DCM = invert_multistart(DCM, cfg, seed_offset);

        save(out_file, 'DCM', '-v7.3');
        fid = fopen(done_flag, 'w'); fclose(fid);
        fprintf('  [%s] done. F = %.2f  -> %s\n', label, DCM.F, out_file);

    catch ME
        warning('  [%s] FAILED: %s', label, ME.message);
    end
end

end


% =========================================================================
function best_DCM = invert_multistart(DCM, cfg, seed_offset)
% Invert a DCM with multi-start VBL; return the solution with highest F.

[pE, pC] = spm_dcm_fmri_priors(DCM.a, DCM.b, DCM.c, DCM.d, DCM.options);
p0 = spm_vec(pE);
L  = spm_sqrtm(pC);

n_starts = cfg.dcm_n_starts + 1;   % random + 1 default (prior mean)
rng(42 + seed_offset, 'twister');
Z = L * randn(numel(p0), n_starts - 1);

warning('off', 'MATLAB:singularMatrix');
warning('off', 'MATLAB:nearlySingularMatrix');
warning('off', 'MATLAB:illConditionedMatrix');

best_F   = -Inf;
best_DCM = [];

for s = 1:n_starts
    DCM_s = DCM;

    if s == n_starts
        DCM_s.M.P = spm_unvec(p0, pE);
        label = 'default';
    else
        DCM_s.M.P = spm_unvec(p0 + Z(:, s), pE);
        label = sprintf('rand%d', s);
    end

    try
        DCM_s = spm_dcm_estimate(DCM_s);
    catch ME
        fprintf('    start %d/%d (%s): failed (%s)\n', s, n_starts, label, ME.message);
        continue
    end

    if ~isfinite(DCM_s.F)
        fprintf('    start %d/%d (%s): F non-finite\n', s, n_starts, label);
        continue
    end

    fprintf('    start %d/%d (%s): F = %.2f\n', s, n_starts, label, DCM_s.F);

    if DCM_s.F > best_F
        best_F   = DCM_s.F;
        best_DCM = DCM_s;
    end
end

warning('on', 'MATLAB:singularMatrix');
warning('on', 'MATLAB:nearlySingularMatrix');
warning('on', 'MATLAB:illConditionedMatrix');

if isempty(best_DCM)
    error('invert_multistart: all %d starts failed.', n_starts);
end

fprintf('    best F = %.2f (across %d starts)\n', best_F, n_starts);

end
