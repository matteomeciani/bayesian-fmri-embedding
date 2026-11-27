function subject_ids = get_all_subjects(stage)
% GET_ALL_SUBJECTS  Return all subject IDs at a given pipeline stage.
%
%   subject_ids = get_all_subjects()            % all with raw data downloaded (default)
%   subject_ids = get_all_subjects('data')      % same as above
%   subject_ids = get_all_subjects('preproc')   % all with preproc_done.flag
%   subject_ids = get_all_subjects('glm')       % all with glm_done.flag
%   subject_ids = get_all_subjects('voi')       % all with voi_done.flag
%   subject_ids = get_all_subjects('dcm')       % all with dcm_done.flag
%
% Default ('data') scans data/ for sub-* folders containing the expected
% BOLD file — i.e. every subject ready to enter the pipeline.
% Stage-specific modes scan for sentinel flags and are used by
% run_group_pipeline to discover subjects that have finished that stage.

if nargin < 1, stage = 'data'; end

cfg       = project_config();

% ── 'data': subjects with raw BOLD downloaded and ready ───────────────────
if strcmp(stage, 'data')
    data_dir    = cfg.data_root;
    subject_dirs = dir(fullfile(data_dir, 'sub-*'));
    subject_ids  = {};
    for k = 1:numel(subject_dirs)
        if ~subject_dirs(k).isdir, continue; end
        sid       = subject_dirs(k).name;
        bold_file = fullfile(data_dir, sid, 'func', ...
                        [sid '_task-hammerAP_run-01_bold.nii']);
        if exist(bold_file, 'file')
            subject_ids{end+1} = sid; %#ok<AGROW>
        end
    end
    fprintf('Found %d subjects with raw data ready.\n', numel(subject_ids));
    return;
end

% ── Stage flags ───────────────────────────────────────────────────────────
switch stage
    case 'preproc'
        flag_name   = 'preproc_done.flag';
        search_dir  = cfg.deriv_root;
        flag_subdir = 'preproc';
    case 'glm'
        flag_name   = 'glm_done.flag';
        search_dir  = cfg.results_root;
        flag_subdir = 'glm';
    case 'voi'
        flag_name   = 'voi_done.flag';
        search_dir  = cfg.results_root;
        flag_subdir = 'voi';
    case 'dcm'
        flag_name   = 'dcm_done.flag';
        search_dir  = cfg.dcm_root;
        flag_subdir = fullfile('dcm', '*');
    otherwise
        error('Unknown stage ''%s''. Use: data, preproc, glm, voi, dcm.', stage);
end

subject_dirs = dir(fullfile(search_dir, 'sub-*'));
subject_ids  = {};

for k = 1:numel(subject_dirs)
    if ~subject_dirs(k).isdir, continue; end
    flag_path = fullfile(search_dir, subject_dirs(k).name, flag_subdir, flag_name);
    if ~isempty(dir(flag_path))
        subject_ids{end+1} = subject_dirs(k).name; %#ok<AGROW>
    end
end

fprintf('Found %d subjects with %s complete.\n', numel(subject_ids), stage);

end
