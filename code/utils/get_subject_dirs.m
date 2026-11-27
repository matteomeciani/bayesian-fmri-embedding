function dirs = get_subject_dirs(subject_id)
% GET_SUBJECT_DIRS  Single source of truth for all subject-level paths.
%
%   dirs = get_subject_dirs('sub-NDARINVAG023WG3')

cfg = project_config();

dirs.data         = fullfile(cfg.data_root, subject_id);
dirs.data_anat    = fullfile(dirs.data, 'anat');
dirs.data_func    = fullfile(dirs.data, 'func');
dirs.data_fmap    = fullfile(dirs.data, 'fmap');

dirs.deriv        = fullfile(cfg.deriv_root, subject_id);
dirs.preproc       = fullfile(dirs.deriv, 'preproc');
dirs.preproc_anat  = fullfile(dirs.preproc, 'anat');
dirs.preproc_func  = fullfile(dirs.preproc, 'func');
dirs.preproc_topup = fullfile(dirs.preproc, 'topup');

dirs.results      = fullfile(cfg.results_root, subject_id);
dirs.glm          = fullfile(dirs.results, 'glm');
dirs.voi          = fullfile(dirs.results, 'voi');
dirs.dcm          = fullfile(cfg.dcm_root, subject_id, 'dcm');

end
