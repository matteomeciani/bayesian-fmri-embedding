function verify_glm(subjects)
% VERIFY_GLM  Post-GLM sanity check: confirm expected outputs are present.
%
%   verify_glm()                             % all GLM-complete subjects
%   verify_glm('sub-NDARINVAG023WG3')        % single subject
%   verify_glm(get_all_subjects('glm'))      % explicit list
%
% Checks that SPM.mat, beta images, contrast images and the done flag
% are present in results/<subject_id>/glm/ for each subject.
% Prints a pass/fail summary at the end.

if nargin < 1 || isempty(subjects)
    subjects = get_all_subjects('glm');
end
if ischar(subjects) || isstring(subjects), subjects = cellstr(subjects); end

n_pass = 0;
n_fail = 0;
failed = {};

for s = 1:numel(subjects)
    sid  = subjects{s};
    ok   = check_subject(sid);
    if ok
        n_pass = n_pass + 1;
    else
        n_fail = n_fail + 1;
        failed{end+1} = sid; %#ok<AGROW>
    end
end

if numel(subjects) > 1
    fprintf('\n=== GLM verification summary: %d/%d passed ===\n', ...
            n_pass, numel(subjects));
    if ~isempty(failed)
        fprintf('Failed subjects:\n');
        fprintf('  %s\n', failed{:});
    end
end

end


% =========================================================================
function ok = check_subject(subject_id)

dirs = get_subject_dirs(subject_id);

expected = { ...
    fullfile(dirs.glm, 'SPM.mat'),       'SPM.mat'; ...
    fullfile(dirs.glm, 'beta_0001.nii'), 'beta_0001.nii'; ...
    fullfile(dirs.glm, 'ess_0001.nii'),  'ess_0001.nii (effects_of_interest)'; ...
    fullfile(dirs.glm, 'con_0002.nii'),  'con_0002.nii (face > shape)'; ...
    fullfile(dirs.glm, 'glm_done.flag'), 'glm_done.flag'; ...
};

missing = {};
for k = 1:size(expected, 1)
    if ~exist(expected{k,1}, 'file')
        missing{end+1} = expected{k,2}; %#ok<AGROW>
    end
end

ok = isempty(missing);

if ok
    fprintf('  [OK] %s\n', subject_id);
else
    fprintf('  [FAIL] %s — missing: %s\n', subject_id, strjoin(missing, ', '));
end

end
