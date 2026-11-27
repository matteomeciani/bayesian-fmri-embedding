function matlabbatch = batch_2ndlevel(con_files, out_dir, contrast_name)
% BATCH_2NDLEVEL  Build SPM12 second-level (group) matlabbatch.
%
%   matlabbatch = batch_2ndlevel(con_files, out_dir, contrast_name)
%
% Use this as a sanity check that the canonical task regions activate 
% at the group level before trusting the per-subject GLM that feeds 
% DCM (face > shape: amygdala, FFA, OFA, dlPFC, OFC; shape > face: 
% early visual / lateral occipital cortex).
%
% Inputs
%   con_files     — Nx1 cellstr of subject contrast images
%                   (e.g. results/sub-XXX/glm/con_0002.nii), already in MNI
%                   space and smoothed (6 mm FWHM) by run_preproc.
%   out_dir       — output directory (will be created if missing)
%   contrast_name — short label written into the contrast manager
%
% Builds three jobs:
%   1. Factorial design specification (one-sample t-test)
%   2. Model estimation (classical ReML)
%   3. Contrast manager: positive + negative t-contrasts on the group mean
%
% Group inference is reported in run_2ndlevel using p < 0.001 uncorrected
% at the voxel level and FWE-corrected at the cluster level (k_E from
% spm_uc_RF), which is the standard 'sanity-check' threshold.

if ~iscell(con_files), con_files = cellstr(con_files); end
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

%--------------------------------------------------------------------------
% Job 1 — Factorial design: one-sample t-test
%--------------------------------------------------------------------------
matlabbatch{1}.spm.stats.factorial_design.dir = cellstr(out_dir);

matlabbatch{1}.spm.stats.factorial_design.des.t1.scans = con_files;

matlabbatch{1}.spm.stats.factorial_design.cov                 = struct('c', {}, 'cname', {}, 'iCFI', {}, 'iCC', {});
matlabbatch{1}.spm.stats.factorial_design.multi_cov           = struct('files', {}, 'iCFI', {}, 'iCC', {});

matlabbatch{1}.spm.stats.factorial_design.masking.tm.tm_none  = 1;     % no threshold masking
matlabbatch{1}.spm.stats.factorial_design.masking.im          = 1;     % implicit mask on
matlabbatch{1}.spm.stats.factorial_design.masking.em          = {''};  % no explicit mask

matlabbatch{1}.spm.stats.factorial_design.globalc.g_omit      = 1;     % no global calc
matlabbatch{1}.spm.stats.factorial_design.globalm.gmsca.gmsca_no = 1;  % no global scaling
matlabbatch{1}.spm.stats.factorial_design.globalm.glonorm     = 1;     % no normalisation

%--------------------------------------------------------------------------
% Job 2 — Model estimation
%--------------------------------------------------------------------------
matlabbatch{2}.spm.stats.fmri_est.spmmat           = cellstr(fullfile(out_dir, 'SPM.mat'));
matlabbatch{2}.spm.stats.fmri_est.write_residuals  = 0;
matlabbatch{2}.spm.stats.fmri_est.method.Classical = 1;

%--------------------------------------------------------------------------
% Job 3 — Contrast manager
%
% Design has a single regressor: the group mean of the input contrast.
% Two t-contrasts cover both directions of the input (e.g. for con_0002
% these test face>shape and shape>face at the group level).
%--------------------------------------------------------------------------
matlabbatch{3}.spm.stats.con.spmmat = cellstr(fullfile(out_dir, 'SPM.mat'));

matlabbatch{3}.spm.stats.con.consess{1}.tcon.name    = sprintf('%s_pos', contrast_name);
matlabbatch{3}.spm.stats.con.consess{1}.tcon.weights = 1;
matlabbatch{3}.spm.stats.con.consess{1}.tcon.sessrep = 'none';

matlabbatch{3}.spm.stats.con.consess{2}.tcon.name    = sprintf('%s_neg', contrast_name);
matlabbatch{3}.spm.stats.con.consess{2}.tcon.weights = -1;
matlabbatch{3}.spm.stats.con.consess{2}.tcon.sessrep = 'none';

matlabbatch{3}.spm.stats.con.delete = 1;  % overwrite any existing contrasts

end
