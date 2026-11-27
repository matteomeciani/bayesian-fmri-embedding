function matlabbatch = batch_voi(subject_id, roi_indices)
% BATCH_VOI  Build SPM VOI batch for one subject.
%
%   matlabbatch = batch_voi(subject_id)
%   matlabbatch = batch_voi(subject_id, roi_indices)
%
% For each ROI the sphere is centred on the per-subject peak voxel found
% within cfg.peak_search_radius mm (10mm = 1cm) of the group-level seed
% coordinate in cfg.rois(r).coord.  If no in-mask voxel is found within
% that search sphere the group coordinate is used as a fallback and a
% warning is printed (peak_found = false for that ROI).
%
% roi_indices is optional -- defaults to all ROIs.

cfg  = project_config();
PEAK_SEARCH_RADIUS_MM = cfg.peak_search_radius;
dirs = get_subject_dirs(subject_id);

if nargin < 2
    roi_indices = 1:numel(cfg.rois);
end

% Load SPM once (needed for voxel list and stat image path)
SPM_file = fullfile(dirs.glm, 'SPM.mat');
load(SPM_file, 'SPM'); 

matlabbatch = {};
for k = 1:numel(roi_indices)
    r = roi_indices(k);

    % ------------------------------------------------------------------
    % Find per-subject peak within PEAK_SEARCH_RADIUS_MM of seed coord
    % ------------------------------------------------------------------
    seed_coord = cfg.rois(r).coord;
    [peak_coord, peak_found] = find_sphere_peak(SPM, seed_coord, PEAK_SEARCH_RADIUS_MM);

    if ~peak_found
        warning('batch_voi: no in-mask voxel found within %g mm of [%g %g %g] for ROI "%s", subject %s. Falling back to seed coordinate.', ...
                PEAK_SEARCH_RADIUS_MM, seed_coord(1), seed_coord(2), seed_coord(3), ...
                cfg.rois(r).name, subject_id);
        peak_coord = seed_coord;

        % Write a per-ROI flag file so downstream checks can detect missing peaks
        if ~exist(dirs.voi, 'dir'), mkdir(dirs.voi); end
        flag_path = fullfile(dirs.voi, sprintf('no_peak_%s.flag', cfg.rois(r).name));
        fid = fopen(flag_path, 'w');
        fprintf(fid, 'No in-mask voxel found within %g mm of seed [%g %g %g] for ROI %s, subject %s.\n', ...
                PEAK_SEARCH_RADIUS_MM, seed_coord(1), seed_coord(2), seed_coord(3), ...
                cfg.rois(r).name, subject_id);
        fprintf(fid, 'Falling back to seed coordinate.\n');
        fclose(fid);
    else
        fprintf('  [peak] %s: seed [%g %g %g] -> peak [%g %g %g] (dist %.1f mm)\n', ...
                cfg.rois(r).name, seed_coord(1), seed_coord(2), seed_coord(3), ...
                peak_coord(1), peak_coord(2), peak_coord(3), ...
                norm(peak_coord - seed_coord));
    end

    % ------------------------------------------------------------------
    % Build VOI job centred on the per-subject peak
    % ------------------------------------------------------------------
    job = {};
    job.spm.util.voi.spmmat        = cellstr(SPM_file);
    job.spm.util.voi.adjust        = 1;       % contrast 1 = effects_of_interest F
    job.spm.util.voi.session       = 1;
    job.spm.util.voi.name          = cfg.rois(r).name;

    % Sphere centred on per-subject peak (already snapped to nearest voxel)
    job.spm.util.voi.roi{1}.sphere.centre     = peak_coord;
    job.spm.util.voi.roi{1}.sphere.radius     = cfg.voi_radius;   % 8 mm
    job.spm.util.voi.roi{1}.sphere.move.fixed = 1;   % don't move further

    % No SPM thresholding, keep all voxels in the sphere
    job.spm.util.voi.roi{2}.spm.contrast    = 1;
    job.spm.util.voi.roi{2}.spm.conjunction = 1;
    job.spm.util.voi.roi{2}.spm.threshdesc  = 'none';
    job.spm.util.voi.roi{2}.spm.thresh      = 1;
    job.spm.util.voi.roi{2}.spm.extent      = 0;
    job.spm.util.voi.roi{2}.spm.mask        = struct('contrast',{},'thresh',{},'mtype',{});

    % Intersection: all voxels in sphere (i1) that pass the trivial SPM mask (i2)
    job.spm.util.voi.expression = 'i1 & i2';

    matlabbatch{end+1} = job;
end
end


% =========================================================================
function [peak_coord, peak_found] = find_sphere_peak(SPM, seed_mni, radius_mm)
% FIND_SPHERE_PEAK  Return the voxel with the highest stat within a sphere.
%
%   [peak_coord, peak_found] = find_sphere_peak(SPM, seed_mni, radius_mm)
%
% Inputs:
%   SPM        - loaded SPM struct (from the subject's GLM directory)
%   seed_mni   - [1x3] or [3x1]  MNI seed coordinate in mm
%   radius_mm  - scalar search radius in mm (e.g. 10 for 1 cm)
%
% Outputs:
%   peak_coord - [1x3] MNI coordinate of the peak voxel (mm)
%   peak_found - logical; false when no in-mask voxel lies within the sphere
%
% Method: uses SPM.xVol.XYZ (the analysis-mask voxel list) and contrast 1's
% stat image so no full-volume read is needed.

peak_found = false;
peak_coord = seed_mni(:)';   % default: return seed as row vector

% ---- guard: stat image must exist ----------------------------------------
if isempty(SPM.xCon)
    warning('find_sphere_peak: SPM has no contrasts -- cannot locate peak.');
    return;
end
stat_file = fullfile(SPM.swd, SPM.xCon(1).Vspm.fname);
if ~exist(stat_file, 'file')
    warning('find_sphere_peak: stat image not found: %s', stat_file);
    return;
end

% ---- convert analysis-mask voxels to MNI mm ------------------------------
XYZ_vox  = SPM.xVol.XYZ;                          % [3 x N] voxel indices
M        = SPM.xVol.M;                            % 4x4 vox-to-MNI transform
XYZ_mni  = M(1:3,:) * [XYZ_vox; ones(1,size(XYZ_vox,2))];  % [3 x N]

% ---- find voxels within the search sphere --------------------------------
seed = seed_mni(:);                                % column vector for broadcasting
d2   = sum(bsxfun(@minus, XYZ_mni, seed).^2, 1);   % [1 x N] squared distances
in_sphere = d2 <= radius_mm^2;

if ~any(in_sphere)
    return;  
end

% ---- read stat values for candidate voxels only --------------------------
V    = spm_vol(stat_file);
vals = spm_get_data(V, XYZ_vox(:, in_sphere));  

% discard NaN / Inf (outside brain / no data)
valid = isfinite(vals);
if ~any(valid)
    return;
end

vals(~valid) = -Inf;
[~, idx_max] = max(vals);

% ---- convert winning voxel back to MNI mm --------------------------------
win_vox    = XYZ_vox(:, in_sphere);
win_vox    = win_vox(:, idx_max);
peak_coord = (M(1:3,:) * [win_vox; 1])';   % [1x3] row vector in MNI mm

peak_found = true;
end