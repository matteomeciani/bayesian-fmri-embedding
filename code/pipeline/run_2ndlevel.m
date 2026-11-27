function run_2ndlevel(contrasts, run_mode)
% RUN_2NDLEVEL  Group-level sanity check: one-sample t-test per contrast.
%
%   run_2ndlevel()                          % all canonical contrasts, headless
%   run_2ndlevel({'face_gt_shape'})         % only this contrast
%   run_2ndlevel({'face_gt_shape'}, 2)      % open SPM Batch editor
%
% Pools first-level contrast images (con_000X.nii) from every subject that
% has glm_done.flag set, runs a one-sample t-test per requested contrast,
% and prints a peak-coordinate table that you can eyeball against the
% expected task regions:
%
%   face_gt_shape  →  amygdala, FFA, OFA, dlPFC, OFC  (cfg.rois)
%   shape_gt_face  →  early visual / lateral occipital cortex
%
%
% Threshold used for the peak table: p < 0.001 uncorrected at the voxel
% level, k = 10 voxel cluster extent (matches what we'll report alongside
% DCM region selection).  Change THRESH below if you want FWE-corrected.

if nargin < 1 || isempty(contrasts)
    contrasts = {'face_gt_shape', 'shape_gt_face'};
end
if ischar(contrasts), contrasts = {contrasts}; end
if nargin < 2, run_mode = 1; end

%--------------------------------------------------------------------------
% Paths
%--------------------------------------------------------------------------
code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'batches'), ...
        fullfile(code_root, 'utils'), ...
        fullfile(code_root, 'config'));

cfg       = project_config();
group_dir = fullfile(cfg.results_root, 'group', '2ndlevel');
if ~exist(group_dir, 'dir'), mkdir(group_dir); end

%--------------------------------------------------------------------------
% Map contrast names, first-level image filenames
%
% Names must match batch_glm.m: F-contrast 1 = effects_of_interest,
% T-contrast 2 = face > shape, T-contrast 3 = shape > face.
%--------------------------------------------------------------------------
con_lookup = struct( ...
    'effects_of_interest', struct('file', 'ess_0001.nii', 'type', 'F'), ...
    'face_gt_shape',       struct('file', 'con_0002.nii', 'type', 'T'), ...
    'shape_gt_face',       struct('file', 'con_0003.nii', 'type', 'T'));

%--------------------------------------------------------------------------
% Discover subjects with completed GLM
%--------------------------------------------------------------------------
subject_ids = get_all_subjects('glm');
if isempty(subject_ids)
    error('No subjects have glm_done.flag. Run run_glm first.');
end
fprintf('\n=== Second-level analysis on %d subjects ===\n', numel(subject_ids));

%--------------------------------------------------------------------------
% Threshold for the peak-coordinate report
%--------------------------------------------------------------------------
THRESH.p    = 0.001;        % voxel-level p, uncorrected
THRESH.k    = 10;           % cluster extent (voxels)
THRESH.desc = 'none';       % 'none' | 'FWE' | 'FDR'

spm_jobman('initcfg');
spm('defaults', 'FMRI');

%--------------------------------------------------------------------------
% Run one 2nd-level analysis per requested contrast
%--------------------------------------------------------------------------
for c = 1:numel(contrasts)
    cname = contrasts{c};
    if ~isfield(con_lookup, cname)
        warning('Unknown contrast ''%s'' — skipping.', cname);
        continue;
    end
    info    = con_lookup.(cname);
    out_dir = fullfile(group_dir, cname);
    done    = fullfile(out_dir, '2ndlevel_done.flag');

    if exist(done, 'file')
        fprintf('  [skip] %s already done.  Delete %s to re-run.\n', cname, done);
        continue;
    end

    % Collect contrast images across subjects ------------------------------
    con_files = cell(numel(subject_ids), 1);
    missing   = {};
    for s = 1:numel(subject_ids)
        sid = subject_ids{s};
        dirs = get_subject_dirs(sid);
        f = fullfile(dirs.glm, info.file);
        if exist(f, 'file')
            con_files{s} = f;
        else
            missing{end+1} = sid;
        end
    end
    con_files = con_files(~cellfun(@isempty, con_files));

    if ~isempty(missing)
        warning('%d subjects missing %s (%s): %s', numel(missing), ...
                info.file, cname, strjoin(missing, ', '));
    end
    if numel(con_files) < 2
        warning('Skipping %s: only %d subjects have %s.', cname, numel(con_files), info.file);
        continue;
    end

    fprintf('\n--- %s : %d subjects, %s ---\n', cname, numel(con_files), info.file);

    % Build and run batch --------------------------------------------------
    if exist(out_dir, 'dir')
        % Clean previous SPM.mat so factorial_design doesn't refuse to overwrite
        delete(fullfile(out_dir, 'SPM.mat'));
    end

    matlabbatch = batch_2ndlevel(con_files, out_dir, cname);

    if run_mode == 2
        spm_jobman('interactive', matlabbatch);
        fprintf('Interactive mode: when batch finishes, mark done with:\n');
        fprintf('  fid = fopen(''%s'', ''w''); fclose(fid);\n', done);
        continue;
    end

    spm_jobman('run', matlabbatch);

    % Sentinel flag --------------------------------------------------------
    fid = fopen(done, 'w'); fclose(fid);

    % Peak-coordinate report ----------------------------------------------
    report_peaks(out_dir, cname, THRESH);
end

fprintf('\n=== Group analysis complete. Results in %s ===\n', group_dir);

end


% =========================================================================
function report_peaks(out_dir, cname, THRESH)
% Write a simple peak-coordinate table at THRESH so we can eyeball whether
% the canonical regions activate at the group level.

spm_mat = fullfile(out_dir, 'SPM.mat');
if ~exist(spm_mat, 'file')
    warning('SPM.mat not found in %s; skipping report.', out_dir);
    return;
end

% Configure SPM results for contrast #1 (positive group mean)
xSPM = struct();
xSPM.swd       = out_dir;
xSPM.Ic        = 1;                 % positive contrast
xSPM.n         = 1;
xSPM.Im        = [];
xSPM.pm        = [];
xSPM.Ex        = [];
xSPM.title     = sprintf('%s (group mean > 0)', cname);
xSPM.u         = THRESH.p;
xSPM.k         = THRESH.k;
xSPM.thresDesc = THRESH.desc;

try
    [~, xSPM] = spm_getSPM(xSPM);
    TabDat    = spm_list('Table', xSPM);

    % Detect column positions from the header (varies by SPM12 build)
    hdr_row     = TabDat.hdr(2, :);            % second header row carries short labels
    col_t       = find(strcmpi(hdr_row, 'T'),         1);
    col_equivz  = find(strcmpi(hdr_row, '(Z)'),       1);   % equivalent Z
    col_p_unc   = find(strcmpi(hdr_row, 'p_unc') | ...
                       strcmpi(hdr_row, 'p (unc)'),   1);
    col_xyz     = size(TabDat.dat, 2);          % XYZ is always last column

    out_txt = fullfile(out_dir, sprintf('group_table_%s.txt', cname));
    fid = fopen(out_txt, 'w');
    fprintf(fid, 'Group second-level peaks for: %s\n', cname);
    fprintf(fid, 'Threshold: p<%.3g %s, k>=%d voxels\n', THRESH.p, THRESH.desc, THRESH.k);
    fprintf(fid, 'N peaks: %d\n\n', size(TabDat.dat, 1));
    fprintf(fid, '%-8s %-8s %-8s %-10s %-10s %-10s\n', 'X', 'Y', 'Z', 'T', 'Z_equiv', 'p_unc');
    for i = 1:size(TabDat.dat, 1)
        xyz = TabDat.dat{i, col_xyz};
        if isempty(xyz), continue; end  % skip cluster rows without a peak
        t   = safeget(TabDat.dat, i, col_t);
        z   = safeget(TabDat.dat, i, col_equivz);
        p   = safeget(TabDat.dat, i, col_p_unc);
        fprintf(fid, '%-8.1f %-8.1f %-8.1f %-10.3f %-10.3f %-10.3g\n', ...
                xyz(1), xyz(2), xyz(3), t, z, p);
    end
    fclose(fid);
    fprintf('  Peak table written to %s\n', out_txt);
catch ME
    warning('Could not generate peak table for %s: %s', cname, ME.message);
end

end

% =========================================================================
function v = safeget(C, i, j)
if isempty(j) || j > size(C, 2) || isempty(C{i, j})
    v = NaN;
else
    v = C{i, j};
end

end
