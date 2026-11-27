function run_voi(subjects, force)
% RUN_VOI  Stage 3: VOI (volume of interest) timeseries extraction.
%
%   run_voi('sub-NDARINVAG023WG3')                    % single subject
%   run_voi(get_all_subjects('glm'))                  % batch over all GLM-complete
%   run_voi('sub-NDARINVAG023WG3', true)              % force re-run (wipe flag)
%   run_voi(get_all_subjects('glm'), true)            % batch + force
%
% Extracts BOLD timeseries for each project ROI using SPM's spm_regions
% (VOI) tool, filtered by the effects_of_interest F-contrast.
%
% Prerequisites:
%   - run_preproc complete (preproc_done.flag)
%   - run_glm complete (glm_done.flag, SPM.mat, contrast 1 present)


if nargin < 2, force = false; end
if ischar(subjects) || isstring(subjects), subjects = cellstr(subjects); end

%--------------------------------------------------------------------------
% Paths + SPM init (once per call, not per subject)
%--------------------------------------------------------------------------
code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'batches'), ...
        fullfile(code_root, 'utils'), ...
        fullfile(code_root, 'config'));

spm_jobman('initcfg');

%--------------------------------------------------------------------------
% Loop over subjects
%--------------------------------------------------------------------------
n = numel(subjects);
for k = 1:n
    sid = subjects{k};
    fprintf('\n--- VOI %d/%d: %s ---\n', k, n, sid);
    try
        process_subject(sid, force);
    catch ME
        warning('VOI extraction failed for %s: %s', sid, ME.message);
    end
end

if n > 1
    fprintf('\nVOI batch complete: %d subjects processed.\n', n);
end

end


% =========================================================================
function process_subject(subject_id, force)

dirs = get_subject_dirs(subject_id);

%--------------------------------------------------------------------------
% Guard: GLM must be complete
%--------------------------------------------------------------------------
glm_flag = fullfile(dirs.glm, 'glm_done.flag');
if ~exist(glm_flag, 'file')
    error('GLM not complete for %s. Run run_glm(''%s'') first.', subject_id, subject_id);
end

%--------------------------------------------------------------------------
% Guard: skip / patch / force depending on flag and missing files
%--------------------------------------------------------------------------
cfg      = project_config();
voi_flag = fullfile(dirs.voi, 'voi_done.flag');

if exist(voi_flag, 'file')
    if force
        delete(voi_flag);
        fprintf('VOI: clearing existing flag and re-running %s.\n', subject_id);
    else
        % Check for any VOI files that are missing (e.g. a new ROI was added)
        missing_idx = [];
        for r = 1:numel(cfg.rois)
            f = fullfile(dirs.voi, sprintf('VOI_%s_1.mat', cfg.rois(r).name));
            if ~exist(f, 'file')
                missing_idx(end+1) = r; %#ok<AGROW>
            end
        end

        if isempty(missing_idx)
            fprintf('VOI already done: %s\nDelete %s (or pass force=true) to re-run.\n', ...
                    subject_id, voi_flag);
            return;
        end

        % Patch: extract only the missing ROIs
        missing_names = strjoin({cfg.rois(missing_idx).name}, ', ');
        fprintf('VOI: patching %d missing ROI(s) for %s: %s\n', ...
                numel(missing_idx), subject_id, missing_names);
        delete(voi_flag);   % clear flag; re-set below after successful patch
        matlabbatch = batch_voi(subject_id, missing_idx);
        spm_jobman('run', matlabbatch);
        for r = missing_idx
            src = fullfile(dirs.glm, sprintf('VOI_%s_1.mat', cfg.rois(r).name));
            if exist(src, 'file'), movefile(src, dirs.voi); end
        end
        try, delete(fullfile(dirs.glm, 'VOI*')); catch, end
        verify_voi(subject_id);
        fid = fopen(voi_flag, 'w'); fclose(fid);
        fprintf('VOI patch complete: %s\n', subject_id);
        return;
    end
end

%--------------------------------------------------------------------------
% Wipe stale VOI_*.mat when forcing (coords may have changed)
%--------------------------------------------------------------------------
if force && exist(dirs.voi, 'dir')
    stale = dir(fullfile(dirs.voi, 'VOI_*.mat'));
    if ~isempty(stale)
        fprintf('VOI: deleting %d stale VOI_*.mat files for %s.\n', ...
                numel(stale), subject_id);
        delete(fullfile(dirs.voi, 'VOI_*.mat'));
    end
end

%--------------------------------------------------------------------------
% Build and run batch
%--------------------------------------------------------------------------
fprintf('Extracting VOIs: %s\n', subject_id);

if ~exist(dirs.voi, 'dir'), mkdir(dirs.voi); end

matlabbatch = batch_voi(subject_id);
spm_jobman('run', matlabbatch);

% Move VOI_*.mat from GLM dir to voi dir (SPM writes next to SPM.mat)
movefile(fullfile(dirs.glm, 'VOI_*.mat'), dirs.voi);
% Delete residual VOI files SPM writes alongside SPM.mat (eigenimages etc.)
delete(fullfile(dirs.glm, 'VOI*'));

%--------------------------------------------------------------------------
% Verify and write sentinel flag
%--------------------------------------------------------------------------
verify_voi(subject_id);

fid = fopen(voi_flag, 'w'); fclose(fid);
fprintf('VOI extraction complete: %s\n', subject_id);

end
