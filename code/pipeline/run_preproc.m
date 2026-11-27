function run_preproc(subject_id, run_mode)
% RUN_PREPROC  Stage 1: spatial preprocessing.
%
%   run_preproc('sub-NDARINVAG023WG3')       % run headless
%   run_preproc('sub-NDARINVAG023WG3', 2)    % open SPM Batch editor
%
% Copies raw BIDS data to derivatives/sub-X/preproc/, runs batch_prepro_single,
% then writes preproc_done.flag on success.

if nargin < 2, run_mode = 1; end

% -------------------------------------------------------------------------
% File paths set-up
% -------------------------------------------------------------------------
code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'batches'), fullfile(code_root, 'utils'), fullfile(code_root, 'config'));

dirs = get_subject_dirs(subject_id);
flag = fullfile(dirs.preproc, 'preproc_done.flag');

if exist(flag, 'file')
    fprintf('Already done: %s\nDelete %s to re-run.\n', subject_id, flag);
    return;
end

for d = {dirs.preproc, dirs.preproc_anat, dirs.preproc_func}
    if ~exist(d{1}, 'dir'), mkdir(d{1}); end
end

fprintf('Copying BIDS data to preproc working directory...\n');
copyfile(dirs.data_anat, dirs.preproc_anat);
copyfile(dirs.data_func,  dirs.preproc_func);

% -------------------------------------------------------------------------
% Distortion correction (topup) — must precede SPM pipeline
% -------------------------------------------------------------------------
run_topup(subject_id);

% -------------------------------------------------------------------------
% Preprocessing function call
% -------------------------------------------------------------------------
batch_prepro_single(dirs.preproc, run_mode);

if run_mode == 1
    fid = fopen(flag, 'w'); fclose(fid);
    fprintf('Preprocessing complete: %s\n', subject_id);
    verify_outputs(subject_id);
elseif run_mode == 2
    fprintf('Interactive mode: call verify_outputs(''%s'') after the batch completes.\n', subject_id);
end

end
