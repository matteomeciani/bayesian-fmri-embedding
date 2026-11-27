function run_topup(subject_id)
% RUN_TOPUP  FSL topup distortion correction, applied before the SPM pipeline.
%
%   run_topup('sub-NDARINVAG023WG3')
%
%   Reads AP/PA spin-echo fieldmaps from the BIDS fmap/ directory, estimates
%   the B0 displacement field with topup, and applies the correction to the
%   functional BOLD already copied to preproc/func/. The corrected file
%   overwrites the copy in-place so batch_prepro_single receives clean data.
%
%   Writes preproc/topup_done.flag on success. Re-run by deleting that flag.
%
%   Requires FSL 6.x. Set the FSLDIR environment variable before calling
%   from the shell that launches MATLAB.

cfg  = project_config();
dirs = get_subject_dirs(subject_id);

flag = fullfile(dirs.preproc, 'topup_done.flag');
if exist(flag, 'file')
    fprintf('topup already done: %s\n', subject_id);
    return;
end

fprintf('[%s] Running topup: %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'), subject_id);

% --- Locate FSL binaries ---------------------------------------------------
bin = fsl_bin_dir(cfg);

% --- Locate fieldmaps (read from BIDS source, never modified) -------------
ap_nii  = find_one(dirs.data_fmap, ['^' subject_id '_dir-ap_epi\.nii$']);
pa_nii  = find_one(dirs.data_fmap, ['^' subject_id '_dir-pa_epi\.nii$']);
ap_json = find_one(dirs.data_fmap, ['^' subject_id '_dir-ap_epi\.json$']);
pa_json = find_one(dirs.data_fmap, ['^' subject_id '_dir-pa_epi\.json$']);

for f = {ap_nii, pa_nii, ap_json, pa_json}
    if isempty(f{1})
        error('run_topup: missing fieldmap file in %s', dirs.data_fmap);
    end
end

% --- Locate BOLD in preprocessing working directory -----------------------
bold_nii = find_one(dirs.preproc_func, ['^' subject_id '_task-hammerAP_run-01_bold\.nii$']);
if isempty(bold_nii)
    error('run_topup: BOLD not found in %s — run run_preproc copy step first', dirs.preproc_func);
end

% --- Working directory for topup intermediates ----------------------------
if ~exist(dirs.preproc_topup, 'dir'), mkdir(dirs.preproc_topup); end

% --- Build acqparams.txt --------------------------------------------------
ap_info = jsondecode(fileread(ap_json));
pa_info = jsondecode(fileread(pa_json));

n_ap = numel(spm_vol(ap_nii));
n_pa = numel(spm_vol(pa_nii));

ap_vec = pe_dir_to_vec(ap_info.PhaseEncodingDirection);
pa_vec = pe_dir_to_vec(pa_info.PhaseEncodingDirection);

acqparams = fullfile(dirs.preproc_topup, 'acqparams.txt');
fid = fopen(acqparams, 'w');
for v = 1:n_ap
    fprintf(fid, '%d %d %d %.7f\n', ap_vec(1), ap_vec(2), ap_vec(3), ap_info.TotalReadoutTime);
end
for v = 1:n_pa
    fprintf(fid, '%d %d %d %.7f\n', pa_vec(1), pa_vec(2), pa_vec(3), pa_info.TotalReadoutTime);
end
fclose(fid);

% --- Merge AP + PA fieldmaps into a single 4D file -----------------------
merged = fullfile(dirs.preproc_topup, 'AP_PA_fieldmaps');
run_fsl(bin, sprintf('fslmerge -t "%s" "%s" "%s"', merged, ap_nii, pa_nii));

% --- Estimate displacement field with topup -------------------------------
topup_result = fullfile(dirs.preproc_topup, 'topup_result');
run_fsl(bin, sprintf( ...
    'topup --imain="%s" --datain="%s" --config=b02b0.cnf --out="%s" --fout="%s_field_hz"', ...
    merged, acqparams, topup_result, topup_result));

% --- Apply correction to the BOLD (in-place in preproc/func/) ------------
% --inindex=1: BOLD is acquired AP, which is row 1 of acqparams.txt.
% --method=jac: Jacobian modulation conserves signal intensity.
% Output path has no extension — FSL appends .nii when FSLOUTPUTTYPE=NIFTI.
[bold_dir, bold_stem] = fileparts(bold_nii);
bold_out = fullfile(bold_dir, bold_stem);
run_fsl(bin, sprintf( ...
    'applytopup --imain="%s" --inindex=1 --datain="%s" --topup="%s" --out="%s" --method=jac', ...
    bold_nii, acqparams, topup_result, bold_out));

% --- Sentinel flag --------------------------------------------------------
fid = fopen(flag, 'w'); fclose(fid);
fprintf('[%s] topup done: %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'), subject_id);

end

%==========================================================================
% Local helpers
%==========================================================================

function p = find_one(d, pat)
f = spm_select('FPList', d, pat);
if isempty(f), p = ''; else, p = strtrim(f(1,:)); end
end

function vec = pe_dir_to_vec(pe_dir)
switch pe_dir
    case 'i',  vec = [ 1  0  0];
    case 'i-', vec = [-1  0  0];
    case 'j',  vec = [ 0  1  0];
    case 'j-', vec = [ 0 -1  0];
    case 'k',  vec = [ 0  0  1];
    case 'k-', vec = [ 0  0 -1];
    otherwise, error('run_topup: unknown PhaseEncodingDirection: %s', pe_dir);
end
end

function bin = fsl_bin_dir(cfg)
% Return the directory containing FSL binaries.
% Priority: (1) FSLDIR/bin from project_config, (2) shell PATH discovery.
if ~isempty(cfg.fsl_dir)
    candidate = fullfile(cfg.fsl_dir, 'bin');
    if exist(fullfile(candidate, 'topup'), 'file')
        bin = candidate;
        return;
    end
end
[status, out] = system('bash -l -c "which topup 2>/dev/null"');
if status == 0 && ~isempty(strtrim(out))
    bin = fileparts(strtrim(out));
    return;
end
error(['run_topup: FSL topup binary not found. ' ...
       'Set FSLDIR in your shell before launching MATLAB ' ...
       '(e.g. module load fsl/6.0.5).']);
end

function run_fsl(bin, cmd)
% Run an FSL command; output type forced to uncompressed NIfTI for SPM.
full_cmd = sprintf('FSLOUTPUTTYPE=NIFTI "%s"/%s', bin, cmd);
[status, out] = system(full_cmd);
if status ~= 0
    error('run_topup: FSL command failed.\nCommand: %s\nOutput:\n%s', cmd, out);
end
end
