function matlabbatch = batch_prepro_single(data_dir, run_mode)
% BATCH_PREPRO_SINGLE  Spatial preprocessing pipeline for ds005237 (TCP).
%
%   matlabbatch = batch_prepro_single(data_dir, run_mode)
%
% Inputs:
%   data_dir : Path to subject folder (must contain anat/ and func/)
%   run_mode : 0 -> just build & return the matlabbatch struct [default]
%              1 -> run directly
%              2 -> open Batch editor interactively for inspection
%
% Pipeline (6 spatial steps + 1 structural-MNI write; verification in run_preproc):
%   1. Slice-timing correction (multiband, reference time = TR/2 = 400 ms)
%   2. Realign (Estimate & Reslice, header-only)
%   3. Segment T1 (unified segmentation -> deformation field + bias-corr T1)
%   4. Coregister mean functional -> bias-corrected T1
%   5. Normalise: Write functionals -> MNI (single resampling step)
%   6. Smooth functionals (6 mm FWHM, matches Sladky 2022)
%   7. Normalise: Write bias-corrected T1 -> MNI (for visualization)
%   8. Distortion correction: applied by run_topup() before this batch runs, using FSL topup with AP/PA fieldmaps.


if nargin < 2
    run_mode = 0;
end

cfg = project_config();

% --- Check SPM on path -------------------------------------------------
if isempty(which('spm'))
    error(['SPM is not on the MATLAB path. ' ...
           'Run: addpath(''/path/to/spm''); spm fmri']);
end

% --- Check directories ---------------------------------------------------
if ~exist(data_dir, 'dir')
    error('Could not find specified data folder: %s', data_dir);
end
struct_dir = fullfile(data_dir, 'anat');
if ~exist(struct_dir, 'dir')
    error('Could not find anat/ subfolder in %s', data_dir);
end
func_dir = fullfile(data_dir, 'func');
if ~exist(func_dir, 'dir')
    error('Could not find func/ subfolder in %s', data_dir);
end

% --- Find TPMs -----------------------------------------------------------
tpm_dir = fullfile(fileparts(which('spm')), 'tpm');
if ~exist(fullfile(tpm_dir, 'TPM.nii'), 'file')
    error('Could not find TPM.nii in %s. Is SPM installed correctly?', tpm_dir);
end

% --- Parse data ----------------------------------------------------------
func_file = spm_select('ExtFPList', func_dir, '^sub-.*_task-hammerAP_run-01_bold\.nii$', Inf);
if isempty(func_file)
    error(['Could not find functional NIfTI in %s. ' ...
           'Did you unzip the .nii.gz file?'], func_dir);
end

anat_file = spm_select('FPList', struct_dir, '^sub-.*_T1w\.nii$');
if isempty(anat_file)
    error(['Could not find anatomical NIfTI in %s. ' ...
           'Did you unzip the .nii.gz file?'], anat_file);
end


% --- Read slice timing from BIDS JSON sidecar ----------------------------
json_file = spm_select('FPList', func_dir, '^sub-.*_task-hammerAP_run-01_bold\.json$');
if isempty(json_file)
    error(['Could not find functional JSON sidecar in %s. ' ...
           'Required for slice-timing correction.'], func_dir);
end
json_txt   = fileread(strtrim(json_file(1,:)));
json_data  = jsondecode(json_txt);
if ~isfield(json_data, 'SliceTiming') || isempty(json_data.SliceTiming)
    error('JSON sidecar does not contain a SliceTiming field: %s', json_file);
end
slice_times_s  = json_data.SliceTiming(:)';     % seconds, row vector
slice_times_ms = slice_times_s * 1000;          % ms (SPM convention)
n_slices       = numel(slice_times_ms);
TR_s           = json_data.RepetitionTime;      % 0.8 s
ref_time_ms    = (TR_s / 2) * 1000;             % 400 ms

% Sanity-check that the JSON matches expectations
assert(abs(TR_s - cfg.tr) < 1e-6, 'Unexpected TR: %g s (expected %g)', TR_s, cfg.tr);
assert(n_slices == cfg.n_slices, 'Unexpected number of slices: %d (expected %d)', n_slices, cfg.n_slices);

matlabbatch = {};


%--------------------------------------------------------------------------
% 1. SLICE-TIMING CORRECTION (multiband; times-based interface)
%--------------------------------------------------------------------------
matlabbatch{1}.spm.temporal.st.scans{1} = cellstr(func_file);
matlabbatch{1}.spm.temporal.st.nslices  = n_slices;
matlabbatch{1}.spm.temporal.st.tr       = TR_s;
matlabbatch{1}.spm.temporal.st.ta       = 0;                  % ignored when so is in ms
matlabbatch{1}.spm.temporal.st.so       = slice_times_ms;     % ms, spatial order
matlabbatch{1}.spm.temporal.st.refslice = ref_time_ms;        % 400 ms = TR/2
matlabbatch{1}.spm.temporal.st.prefix   = 'a';


%--------------------------------------------------------------------------
% 2. REALIGN (Estimate & Reslice, header-only)
%--------------------------------------------------------------------------
matlabbatch{2}.spm.spatial.realign.estwrite.data{1}                 = cfg_dep('Slice Timing: Slice Timing Corr. Images (Sess 1)', ...
    substruct('.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('()',{1}, '.','files'));
matlabbatch{2}.spm.spatial.realign.estwrite.eoptions.quality        = 0.95;
matlabbatch{2}.spm.spatial.realign.estwrite.eoptions.sep            = 3;   % SPM default 
matlabbatch{2}.spm.spatial.realign.estwrite.eoptions.fwhm           = 5;   % SPM default
matlabbatch{2}.spm.spatial.realign.estwrite.eoptions.rtm            = 1;     
matlabbatch{2}.spm.spatial.realign.estwrite.eoptions.interp         = 2;     
matlabbatch{2}.spm.spatial.realign.estwrite.eoptions.wrap           = [0 0 0];
matlabbatch{2}.spm.spatial.realign.estwrite.eoptions.weight         = '';
matlabbatch{2}.spm.spatial.realign.estwrite.roptions.which          = [0 1]; 
matlabbatch{2}.spm.spatial.realign.estwrite.roptions.interp         = 4;     
matlabbatch{2}.spm.spatial.realign.estwrite.roptions.wrap           = [0 0 0];
matlabbatch{2}.spm.spatial.realign.estwrite.roptions.mask           = 1;
matlabbatch{2}.spm.spatial.realign.estwrite.roptions.prefix         = 'r';   


%--------------------------------------------------------------------------
% 3. Normalisation (anat -> standard): unified segmentation of T1
%--------------------------------------------------------------------------
matlabbatch{3}.spm.spatial.preproc.channel.vols     = cellstr(anat_file);
matlabbatch{3}.spm.spatial.preproc.channel.biasreg  = 0.0001;
matlabbatch{3}.spm.spatial.preproc.channel.biasfwhm = 60;
matlabbatch{3}.spm.spatial.preproc.channel.write    = [1 1];

for t = 1:6
    matlabbatch{3}.spm.spatial.preproc.tissue(t).tpm    = {fullfile(tpm_dir, sprintf('TPM.nii,%d', t))};
    matlabbatch{3}.spm.spatial.preproc.tissue(t).warped = [0 0];
end
matlabbatch{3}.spm.spatial.preproc.tissue(1).ngaus  = 1; matlabbatch{3}.spm.spatial.preproc.tissue(1).native = [1 0];
matlabbatch{3}.spm.spatial.preproc.tissue(2).ngaus  = 1; matlabbatch{3}.spm.spatial.preproc.tissue(2).native = [1 0];
matlabbatch{3}.spm.spatial.preproc.tissue(3).ngaus  = 2; matlabbatch{3}.spm.spatial.preproc.tissue(3).native = [1 0];
matlabbatch{3}.spm.spatial.preproc.tissue(4).ngaus  = 3; matlabbatch{3}.spm.spatial.preproc.tissue(4).native = [1 0];
matlabbatch{3}.spm.spatial.preproc.tissue(5).ngaus  = 4; matlabbatch{3}.spm.spatial.preproc.tissue(5).native = [1 0];
matlabbatch{3}.spm.spatial.preproc.tissue(6).ngaus  = 2; matlabbatch{3}.spm.spatial.preproc.tissue(6).native = [0 0];

matlabbatch{3}.spm.spatial.preproc.warp.mrf         = 1;
matlabbatch{3}.spm.spatial.preproc.warp.cleanup     = 1;
matlabbatch{3}.spm.spatial.preproc.warp.reg         = [0 0.001 0.5 0.05 0.2];
matlabbatch{3}.spm.spatial.preproc.warp.affreg      = 'mni';
matlabbatch{3}.spm.spatial.preproc.warp.fwhm        = 0;
matlabbatch{3}.spm.spatial.preproc.warp.samp        = 3;
matlabbatch{3}.spm.spatial.preproc.warp.write       = [1 1];

%--------------------------------------------------------------------------
% 4. Coregistration (mean functional -> anat [bias corrected])
%--------------------------------------------------------------------------
matlabbatch{4}.spm.spatial.coreg.estimate.ref(1)    = cfg_dep('Segment: Bias Corrected (1)', ...
    substruct('.','val', '{}',{3}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('.','channel', '()',{1}, '.','biascorr', '()',{':'}));
matlabbatch{4}.spm.spatial.coreg.estimate.source(1) = cfg_dep('Realign: Estimate & Reslice: Mean Image', ...
    substruct('.','val', '{}',{2}, '.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('.','rmean'));
matlabbatch{4}.spm.spatial.coreg.estimate.other(1)  = cfg_dep('Realign: Estimate & Reslice: Realigned Images (Sess 1)', ...
    substruct('.','val', '{}',{2}, '.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('.','sess', '()',{1}, '.','cfiles'));
matlabbatch{4}.spm.spatial.coreg.estimate.eoptions.cost_fun = 'nmi';
matlabbatch{4}.spm.spatial.coreg.estimate.eoptions.sep      = [4 2];
matlabbatch{4}.spm.spatial.coreg.estimate.eoptions.tol      = [0.02 0.02 0.02 0.001 0.001 0.001 ...
                                                               0.01 0.01 0.01 0.001 0.001 0.001];
matlabbatch{4}.spm.spatial.coreg.estimate.eoptions.fwhm     = [7 7];

%--------------------------------------------------------------------------
% 5. Write functionals to standard space
%--------------------------------------------------------------------------
matlabbatch{5}.spm.spatial.normalise.write.subj.def(1)      = cfg_dep('Segment: Forward Deformations', ...
    substruct('.','val', '{}',{3}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('.','fordef', '()',{':'}));
matlabbatch{5}.spm.spatial.normalise.write.subj.resample(1) = cfg_dep('Coregister: Estimate: Coregistered Images', ...
    substruct('.','val', '{}',{4}, '.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('.','cfiles'));
matlabbatch{5}.spm.spatial.normalise.write.woptions.bb      = [-78 -112 -70; 78 76 85];
matlabbatch{5}.spm.spatial.normalise.write.woptions.vox     = cfg.normalise_vox;
matlabbatch{5}.spm.spatial.normalise.write.woptions.interp  = 4;
matlabbatch{5}.spm.spatial.normalise.write.woptions.prefix  = 'w';

%--------------------------------------------------------------------------
% 6. Smooth functionals
%--------------------------------------------------------------------------
matlabbatch{6}.spm.spatial.smooth.data(1) = cfg_dep('Normalise: Write: Normalised Images (Subj 1)', ...
    substruct('.','val', '{}',{5}, '.','val', '{}',{1}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('()',{1}, '.','files'));
matlabbatch{6}.spm.spatial.smooth.fwhm   = cfg.smoothing_fwhm;
matlabbatch{6}.spm.spatial.smooth.dtype  = 0;
matlabbatch{6}.spm.spatial.smooth.im     = 0;
matlabbatch{6}.spm.spatial.smooth.prefix = 's6';

%--------------------------------------------------------------------------
% 7. Write [bias corrected] structural to standard space
%--------------------------------------------------------------------------
matlabbatch{7}.spm.spatial.normalise.write.subj.def(1)      = cfg_dep('Segment: Forward Deformations', ...
    substruct('.','val', '{}',{3}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('.','fordef', '()',{':'}));
matlabbatch{7}.spm.spatial.normalise.write.subj.resample(1) = cfg_dep('Segment: Bias Corrected (1)', ...
    substruct('.','val', '{}',{3}, '.','val', '{}',{1}, '.','val', '{}',{1}), ...
    substruct('.','channel', '()',{1}, '.','biascorr', '()',{':'}));
matlabbatch{7}.spm.spatial.normalise.write.woptions.bb      = [-78 -112 -70; 78 76 85];
matlabbatch{7}.spm.spatial.normalise.write.woptions.vox     = [1 1 1];
matlabbatch{7}.spm.spatial.normalise.write.woptions.interp  = 4;
matlabbatch{7}.spm.spatial.normalise.write.woptions.prefix  = 'w';

%--------------------------------------------------------------------------
% Save batch for reproducibility, then optionally run
%--------------------------------------------------------------------------
batch_save_path = fullfile(data_dir, 'preproc_batch.mat');
save(batch_save_path, 'matlabbatch');
fprintf('Saved batch to %s\n', batch_save_path);

%--------------------------------------------------------------------------
% Run (interactive or scripted)
%--------------------------------------------------------------------------
if run_mode == 2
    spm_jobman('initcfg');
    spm_jobman('interactive', matlabbatch);
elseif run_mode == 1
    spm_jobman('initcfg');
    spm_jobman('run', matlabbatch);
end

end 