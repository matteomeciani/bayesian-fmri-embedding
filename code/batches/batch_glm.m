function matlabbatch = batch_glm(subject_id)
% BATCH_GLM  Build SPM12 first-level GLM matlabbatch for the TCP Hammer task.
%
%   matlabbatch = batch_glm('sub-NDARINVAG023WG3')
%
% Three conditions modelled:
%   face  — emotional face-matching trials (target for DCM)
%   shape — geometric shape-matching trials (perceptual control)
%   cue   — brief instruction screens every 5 trials
%
% Design matrix column order (10 columns total):
%   [1] face  [2] shape  [3] cue  [4-9] motion parameters  [10] intercept

cfg  = project_config();
dirs = get_subject_dirs(subject_id);

%--------------------------------------------------------------------------
% Locate preprocessed inputs
%--------------------------------------------------------------------------

% 4-D smoothed + normalised BOLD: expand to individual volumes for SPM
preproc_paths = cellstr(spm_select('ExtFPList', dirs.preproc_func, ...
    '^s6wa.*_task-hammerAP_run-01_bold\.nii$', Inf));
if isempty(preproc_paths) || isempty(preproc_paths{1})
    error(['No preprocessed BOLD found in %s.\n' ...
           'Run run_preproc(''%s'') first.'], dirs.preproc_func, subject_id);
end

% Motion parameters (6 columns: x y z mm, pitch roll yaw rad)
movement_reg = spm_select('FPList', dirs.preproc_func, ...
    '^rp_a.*_task-hammerAP_run-01_bold\.txt$');
if isempty(movement_reg)
    error('Motion parameter file rp_a*.txt not found in %s.', dirs.preproc_func);
end

% BIDS events file — prefer the copy in preproc/func/, fall back to raw data/
events_file = spm_select('FPList', dirs.preproc_func, ...
    '^sub-.*_task-hammerAP_run-01_events\.tsv$');
if isempty(events_file)
    events_file = spm_select('FPList', dirs.data_func, ...
        '^sub-.*_task-hammerAP_run-01_events\.tsv$');
end
if isempty(events_file)
    error('Events TSV not found in %s or %s.', dirs.preproc_func, dirs.data_func);
end

%--------------------------------------------------------------------------
% Read experimental conditions from BIDS events file
%--------------------------------------------------------------------------

opts = detectImportOptions(strtrim(events_file), 'FileType', 'text', 'Delimiter', '\t');
opts.VariableNamingRule = 'preserve';
events = readtable(strtrim(events_file), opts);

% Condition 1 — face: match a target emotional face to one of two probes
face_idx       = strcmp(events.trial_type, 'face');
face_onsets    = events.onset(face_idx);
face_durations = events.duration(face_idx);

% Condition 2 — shape: match a geometric shape (control condition)
shape_idx       = strcmp(events.trial_type, 'shape');
shape_onsets    = events.onset(shape_idx);
shape_durations = events.duration(shape_idx);

% Condition 3 — cue: rule instruction screen before each block of 5 trials
cue_rows      = ~strcmp(events.cueStartTime, 'n/a');
cue_onsets    = str2double(events.cueStartTime(cue_rows));
cue_ends      = str2double(events.cueEndTime(cue_rows));
cue_durations = cue_ends - cue_onsets;

%--------------------------------------------------------------------------
% GLM output directory
%--------------------------------------------------------------------------

if ~exist(dirs.glm, 'dir'), mkdir(dirs.glm); end

%--------------------------------------------------------------------------
% Batch 1 — Model specification (fmri_spec)
%--------------------------------------------------------------------------

matlabbatch{1}.spm.stats.fmri_spec.dir = cellstr(dirs.glm);

% Timing
matlabbatch{1}.spm.stats.fmri_spec.timing.units  = 'secs';
matlabbatch{1}.spm.stats.fmri_spec.timing.RT      = cfg.tr;           
matlabbatch{1}.spm.stats.fmri_spec.timing.fmri_t  = cfg.glm_fmri_t;   
matlabbatch{1}.spm.stats.fmri_spec.timing.fmri_t0 = cfg.glm_fmri_t0;  

% Scans
matlabbatch{1}.spm.stats.fmri_spec.sess.scans = preproc_paths;

% --- Condition 1: face ---
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(1).name     = 'face';
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(1).onset    = face_onsets;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(1).duration = face_durations;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(1).tmod     = 0;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(1).pmod     = struct('name', {}, 'param', {}, 'poly', {});
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(1).orth     = 1;

% --- Condition 2: shape ---
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(2).name     = 'shape';
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(2).onset    = shape_onsets;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(2).duration = shape_durations;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(2).tmod     = 0;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(2).pmod     = struct('name', {}, 'param', {}, 'poly', {});
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(2).orth     = 1;

% --- Condition 3: cue ---
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(3).name     = 'cue';
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(3).onset    = cue_onsets;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(3).duration = cue_durations;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(3).tmod     = 0;
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(3).pmod     = struct('name', {}, 'param', {}, 'poly', {});
matlabbatch{1}.spm.stats.fmri_spec.sess.cond(3).orth     = 1;

matlabbatch{1}.spm.stats.fmri_spec.sess.multi     = {''};
matlabbatch{1}.spm.stats.fmri_spec.sess.regress   = struct('name', {}, 'val', {});
matlabbatch{1}.spm.stats.fmri_spec.sess.multi_reg = cellstr(movement_reg);
matlabbatch{1}.spm.stats.fmri_spec.sess.hpf       = cfg.glm_hpf;      

matlabbatch{1}.spm.stats.fmri_spec.fact    = struct('name', {}, 'levels', {});
matlabbatch{1}.spm.stats.fmri_spec.bases.hrf.derivs = [0 0]; 
matlabbatch{1}.spm.stats.fmri_spec.volt    = 1;       
matlabbatch{1}.spm.stats.fmri_spec.global  = 'None';  
matlabbatch{1}.spm.stats.fmri_spec.mthresh = 0.8;     
matlabbatch{1}.spm.stats.fmri_spec.mask    = {''};    
matlabbatch{1}.spm.stats.fmri_spec.cvi     = 'AR(1)'; 

%--------------------------------------------------------------------------
% Batch 2 — Model estimation (fmri_est)
%--------------------------------------------------------------------------

matlabbatch{2}.spm.stats.fmri_est.spmmat          = cellstr(fullfile(dirs.glm, 'SPM.mat'));
matlabbatch{2}.spm.stats.fmri_est.write_residuals  = 0;  
matlabbatch{2}.spm.stats.fmri_est.method.Classical = 1;  

%--------------------------------------------------------------------------
% Batch 3 — Contrasts (con)
%
% Column order: [face(1) shape(2) cue(3) mot1..mot6(4-9) intercept(10)]
%--------------------------------------------------------------------------

matlabbatch{3}.spm.stats.con.spmmat = cellstr(fullfile(dirs.glm, 'SPM.mat'));

% F-contrast: effects of interest (face + shape only; cue excluded).
% Used by run_voi / spm_regions to retain task signal in extracted timeseries.
matlabbatch{3}.spm.stats.con.consess{1}.fcon.name    = 'effects_of_interest';
matlabbatch{3}.spm.stats.con.consess{1}.fcon.weights = eye(2);
matlabbatch{3}.spm.stats.con.consess{1}.fcon.sessrep = 'none';

% T-contrast: face > shape — localise DCM ROIs (amygdala, FFA, dlPFC, OFC)
matlabbatch{3}.spm.stats.con.consess{2}.tcon.name    = 'face_gt_shape';
matlabbatch{3}.spm.stats.con.consess{2}.tcon.weights = [1 -1 0 0 0 0 0 0 0 0];
matlabbatch{3}.spm.stats.con.consess{2}.tcon.sessrep = 'none';

% T-contrast: shape > face — sanity check / control region localisation
matlabbatch{3}.spm.stats.con.consess{3}.tcon.name    = 'shape_gt_face';
matlabbatch{3}.spm.stats.con.consess{3}.tcon.weights = [-1 1 0 0 0 0 0 0 0 0];
matlabbatch{3}.spm.stats.con.consess{3}.tcon.sessrep = 'none';

% T-contrast: face + shape (conjunction) — used to localise V1 peak voxel.
% Matches Sladky 2022: "peak voxel in visual cortex from FACES + OBJECTS > 0".
% This is contrast index 4 (cfg.voi_v1_contrast) used by batch_voi peak-finding.
matlabbatch{3}.spm.stats.con.consess{4}.tcon.name    = 'face_plus_shape';
matlabbatch{3}.spm.stats.con.consess{4}.tcon.weights = [1 1 0 0 0 0 0 0 0 0];
matlabbatch{3}.spm.stats.con.consess{4}.tcon.sessrep = 'none';

matlabbatch{3}.spm.stats.con.delete = 1; % overwrite any existing contrasts

end
