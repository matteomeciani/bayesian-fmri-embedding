function verify_2ndlevel(contrast_name)
% VERIFY_2NDLEVEL  Confirm outputs of run_2ndlevel are present.
%
%   verify_2ndlevel('face_gt_shape')
%   verify_2ndlevel()                       % checks all three canonical contrasts
%
% Mirrors verify_glm / verify_voi. Checks the group/2ndlevel/<contrast>/
% directory for SPM.mat, the two group t-maps, peak table, and sentinel flag.

if nargin < 1 || isempty(contrast_name)
    names = {'face_gt_shape', 'shape_gt_face'};
    for i = 1:numel(names), verify_2ndlevel(names{i}); end
    return;
end

cfg       = project_config();
code_root = fileparts(fileparts(mfilename('fullpath')));
out_dir   = fullfile(cfg.results_root, 'group', '2ndlevel', contrast_name);

fprintf('\n=== 2nd-level verification: %s ===\n', contrast_name);

expected = { ...
    fullfile(out_dir, 'SPM.mat'),                                'SPM.mat'; ...
    fullfile(out_dir, 'mask.nii'),                               'group mask'; ...
    fullfile(out_dir, 'beta_0001.nii'),                          'group mean beta'; ...
    fullfile(out_dir, 'con_0001.nii'),                           'positive contrast image'; ...
    fullfile(out_dir, 'spmT_0001.nii'),                          'positive t-map'; ...
    fullfile(out_dir, 'spmT_0002.nii'),                          'negative t-map'; ...
    fullfile(out_dir, sprintf('group_table_%s.txt', contrast_name)), 'peak coordinate table'; ...
    fullfile(out_dir, '2ndlevel_done.flag'),                     'sentinel flag'; ...
};

for k = 1:size(expected, 1)
    if exist(expected{k,1}, 'file')
        fprintf('  [OK] %s\n', expected{k,2});
    else
        warning('Missing: %s (%s)', expected{k,1}, expected{k,2});
    end
end

fprintf('=== Done ===\n');

end
