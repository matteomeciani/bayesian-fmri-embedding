function verify_outputs(subject_id)
% VERIFY_OUTPUTS  Post-preprocessing sanity check (Harrison 2019: "look at your data").
%
%   verify_outputs('sub-NDARINVAG023WG3')

dirs = get_subject_dirs(subject_id);
struct_dir = dirs.preproc_anat;
func_dir   = dirs.preproc_func;

fprintf('\n=== Output verification: %s ===\n', subject_id);

if ~exist(fullfile(dirs.preproc, 'topup_done.flag'), 'file')
    warning('topup_done.flag missing — distortion correction may not have run');
else
    fprintf('  [OK] topup distortion correction\n');
end

rp_file = spm_select('FPList', func_dir, '^rp_a.*\.txt$');
if ~isempty(rp_file)
    rp = load(deblank(rp_file));
    fprintf('Motion: %d volumes\n', size(rp, 1));
    fprintf('  Translation range (mm):  X=%.2f  Y=%.2f  Z=%.2f\n', ...
    max(rp(:,1))-min(rp(:,1)), max(rp(:,2))-min(rp(:,2)), max(rp(:,3))-min(rp(:,3)));
    fprintf('  Rotation range (deg):    pitch=%.2f  roll=%.2f  yaw=%.2f\n', ...
        (max(rp(:,4))-min(rp(:,4)))*180/pi, ...
        (max(rp(:,5))-min(rp(:,5)))*180/pi, ...
        (max(rp(:,6))-min(rp(:,6)))*180/pi);
    max_trans = max(max(abs(rp(:,1:3))));
    max_rot   = max(max(abs(rp(:,4:6))))*180/pi;
    fprintf('  Max abs translation: %.2f mm  |  Max abs rotation: %.2f deg\n', ...
        max_trans, max_rot);
    if max_trans > 2 || max_rot > 2
        warning('Motion exceeds 2 mm / 2 deg threshold — consider exclusion.');
    end
else
    warning('rp_*.txt not found in %s', func_dir);
end

expected = { ...
    fullfile(struct_dir, 'c1*.nii'),  'gray matter segmentation'; ...
    fullfile(struct_dir, 'c2*.nii'),  'white matter segmentation'; ...
    fullfile(struct_dir, 'y_*.nii'),  'forward deformation field'; ...
    fullfile(struct_dir, 'wm*.nii'),  'normalized bias-corrected T1'; ...
    fullfile(func_dir,   'mean*.nii'),'mean functional'; ...
    fullfile(func_dir,   's6w*.nii'), 'smoothed normalized BOLD'; ...
};
for k = 1:size(expected, 1)
    if isempty(dir(expected{k,1}))
        warning('Missing: %s (%s)', expected{k,1}, expected{k,2});
    else
        fprintf('  [OK] %s\n', expected{k,2});
    end
end
fprintf('=== Done ===\n');

end
