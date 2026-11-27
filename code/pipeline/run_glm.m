function run_glm(subject_id, run_mode)
% RUN_GLM  Stage 2: first-level GLM for the TCP Hammer task.
%
%   run_glm('sub-NDARINVAG023WG3')     % run headless
%   run_glm('sub-NDARINVAG023WG3', 2)  % open SPM Batch editor
%
%   Requires run_preproc to have completed first (checks preproc_done.flag).
%   Skips silently if glm_done.flag already exists — delete it to re-run.
%   Outputs (beta images, contrast images, SPM.mat) are written to:
%       results/<subject_id>/glm/

if nargin < 2, run_mode = 1; end

%--------------------------------------------------------------------------
% Paths
%--------------------------------------------------------------------------
code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'batches'), fullfile(code_root, 'utils'), fullfile(code_root, 'config'));

dirs = get_subject_dirs(subject_id);

%--------------------------------------------------------------------------
% Guard: preprocessing must be complete
%--------------------------------------------------------------------------
preproc_flag = fullfile(dirs.preproc, 'preproc_done.flag');
if ~exist(preproc_flag, 'file')
    error('Preprocessing not complete for %s.\nRun run_preproc(''%s'') first.', ...
          subject_id, subject_id);
end

%--------------------------------------------------------------------------
% Guard: skip if already done
%--------------------------------------------------------------------------
glm_flag = fullfile(dirs.glm, 'glm_done.flag');
if exist(glm_flag, 'file')
    fprintf('GLM already done: %s\nDelete %s to re-run.\n', subject_id, glm_flag);
    return;
end

%--------------------------------------------------------------------------
% Build and run batch
%--------------------------------------------------------------------------
fprintf('Running GLM: %s\n', subject_id);

matlabbatch = batch_glm(subject_id);

if run_mode == 2
    spm_jobman('initcfg');
    spm_jobman('interactive', matlabbatch);
    fprintf('Interactive mode: call the following once the batch completes:\n');
    fprintf('  fid = fopen(''%s'', ''w''); fclose(fid);\n', glm_flag);
elseif run_mode == 1
    spm_jobman('initcfg');
    spm_jobman('run', matlabbatch);

    % Write sentinel flag on success
    fid = fopen(glm_flag, 'w'); fclose(fid);
    fprintf('GLM complete: %s\n', subject_id);
end

end
