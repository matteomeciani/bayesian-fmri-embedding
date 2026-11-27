function visualize_glm(subject_id)
% VISUALIZE_GLM  Headless QC figures for the first-level GLM.
%
%   visualize_glm('sub-NDARINVAG023WG3')
%
% Reads existing GLM outputs (does NOT re-run the GLM) and writes six PNGs
% to results/<subject_id>/glm/qc/:
%
%   01_design_matrix.png        — full design matrix (all regressors)
%   02_regressor_correlation.png — pairwise correlation of task regressors
%   03_contrast_face_gt_shape.png — spmT_0002 axial slice montage
%   04_contrast_effects_F.png   — spmF_0001 axial slice montage
%   05_roi_peak_check.png       — distance from each DCM ROI to nearest peak
%   06_roi_anatomy_check.png    — T-map overlay on MNI T1 for each DCM ROI,
%                                 with VOI sphere and peak marker
%
% Also prints a text summary of ROI peak distances to stdout (visible in
% SLURM logs). Voxels within 15 mm of the expected coordinate are OK;
% 15–20 mm are warnings; > 20 mm or no suprathreshold voxel is a failure.
%
% Safe to run headless (no display required).
%
% See also: verify_glm, run_glm, visualize_preproc

dirs = get_subject_dirs(subject_id);
cfg  = project_config();

glm_flag = fullfile(dirs.glm, 'glm_done.flag');
if ~exist(glm_flag, 'file')
    fprintf('GLM not complete for %s — running run_glm first...\n', subject_id);
    run_glm(subject_id);
end

qc_dir = fullfile(dirs.glm, 'qc');
if ~exist(qc_dir, 'dir'), mkdir(qc_dir); end

fprintf('\n=== GLM visualisation: %s ===\n', subject_id);
fprintf('Writing PNGs to: %s\n', qc_dir);

% Keep figures invisible for headless runs; restore on exit
old_vis = get(0, 'DefaultFigureVisible');
cleanup = onCleanup(@() set(0, 'DefaultFigureVisible', old_vis)); %#ok<NASGU>
set(0, 'DefaultFigureVisible', 'off');

% Load SPM.mat once
spm_file = fullfile(dirs.glm, 'SPM.mat');
tmp = load(spm_file, 'SPM');
SPM = tmp.SPM;

%--------------------------------------------------------------------------
% Figure 1: Design matrix
%--------------------------------------------------------------------------
% SPM.xX.X is [n_scans × n_regressors], already convolved with HRF.
% We column-normalise for display (each column scaled to [-1, 1]).
try
    X      = SPM.xX.X;
    n_cols = size(X, 2);
    col_labels = SPM.xX.name;

    X_disp = X ./ max(abs(X) + eps);   % scale each column to [-1,1]

    fh = figure('Position', [0 0 900 600]);
    imagesc(X_disp);
    colormap(gray);
    colorbar;
    set(gca, 'XTick', 1:n_cols, 'XTickLabel', col_labels, ...
             'XTickLabelRotation', 45, 'FontSize', 7);
    ylabel('Scan');
    title(sprintf('Design matrix — %s', subject_id), 'Interpreter', 'none');
    out = fullfile(qc_dir, '01_design_matrix.png');
    print(fh, out, '-dpng', '-r150');
    close(fh);
    fprintf('  [OK] 01_design_matrix.png\n');
catch ME
    fprintf('  [SKIP] design matrix: %s\n', ME.message);
end

%--------------------------------------------------------------------------
% Figure 2: Regressor correlation matrix (task regressors only: cols 1-3)
%--------------------------------------------------------------------------
try
    X_task  = SPM.xX.X(:, 1:3);   % face, shape, cue
    labels3 = SPM.xX.name(1:3);
    R       = corrcoef(X_task);

    fh = figure('Position', [0 0 400 350]);
    imagesc(R, [-1 1]);
    colormap(redblue_cm(256));
    colorbar;
    set(gca, 'XTick', 1:3, 'XTickLabel', labels3, 'XTickLabelRotation', 30, ...
             'YTick', 1:3, 'YTickLabel', labels3, 'FontSize', 9);
    title(sprintf('Regressor correlations — %s', subject_id), 'Interpreter', 'none');
    for i = 1:3
        for j = 1:3
            col = 'black';
            if abs(R(i,j)) > 0.5, col = 'white'; end
            text(j, i, sprintf('%.2f', R(i,j)), ...
                 'HorizontalAlignment', 'center', 'FontSize', 8, 'Color', col);
        end
    end
    out = fullfile(qc_dir, '02_regressor_correlation.png');
    print(fh, out, '-dpng', '-r150');
    close(fh);
    fprintf('  [OK] 02_regressor_correlation.png\n');
catch ME
    fprintf('  [SKIP] regressor correlation: %s\n', ME.message);
end

%--------------------------------------------------------------------------
% Figure 3: spmT_0002 — face > shape  (T-map, axial slices)
%--------------------------------------------------------------------------
t_file = fullfile(dirs.glm, 'spmT_0002.nii');
if exist(t_file, 'file')
    try
        out = fullfile(qc_dir, '03_contrast_face_gt_shape.png');
        plot_nifti_slices(t_file, 'face > shape', subject_id, ...
                          [0 8], out);   % threshold: T > 3 (approx p<0.001)
        fprintf('  [OK] 03_contrast_face_gt_shape.png\n');
    catch ME
        fprintf('  [SKIP] face>shape T-map: %s\n', ME.message);
    end
else
    fprintf('  [SKIP] spmT_0002.nii not found\n');
end

%--------------------------------------------------------------------------
% Figure 4: spmF_0001 — effects_of_interest  (F-map, axial slices)
%--------------------------------------------------------------------------
f_file = fullfile(dirs.glm, 'spmF_0001.nii');
if exist(f_file, 'file')
    try
        out = fullfile(qc_dir, '04_contrast_effects_F.png');
        plot_nifti_slices(f_file, 'effects of interest (F)', subject_id, ...
                          [0 30], out);
        fprintf('  [OK] 04_contrast_effects_F.png\n');
    catch ME
        fprintf('  [SKIP] effects_of_interest F-map: %s\n', ME.message);
    end
else
    fprintf('  [SKIP] spmF_0001.nii not found\n');
end

%--------------------------------------------------------------------------
% Figure 5: ROI peak check — distance from each ROI to nearest T-map peak
%--------------------------------------------------------------------------
t_file = fullfile(dirs.glm, 'spmT_0002.nii');
if exist(t_file, 'file')
    try
        out = fullfile(qc_dir, '05_roi_peak_check.png');
        roi_peak_check(t_file, cfg, subject_id, qc_dir, out);
        fprintf('  [OK] 05_roi_peak_check.png\n');
    catch ME
        fprintf('  [SKIP] ROI peak check: %s\n', ME.message);
    end
else
    fprintf('  [SKIP] 05_roi_peak_check.png — spmT_0002.nii not found\n');
end

%--------------------------------------------------------------------------
% Figure 6: ROI anatomy check — T-map overlay on MNI T1 for DCM ROIs
%--------------------------------------------------------------------------
t_file = fullfile(dirs.glm, 'spmT_0002.nii');
if exist(t_file, 'file')
    try
        out = fullfile(qc_dir, '06_roi_anatomy_check.png');
        roi_anatomy_check(t_file, cfg, subject_id, out);
        fprintf('  [OK] 06_roi_anatomy_check.png\n');
    catch ME
        fprintf('  [SKIP] ROI anatomy check: %s\n', ME.message);
    end

    % Figure 7: ROI anatomy check — face hierarchy (OFA / FFA / Amyg)
    try
        out = fullfile(qc_dir, '07_roi_anatomy_check_hierarchy.png');
        hierarchy_rois = {'R_OFA', 'L_OFA', 'R_FFA', 'L_FFA', 'R_Amyg', 'L_Amyg'};
        roi_anatomy_check(t_file, cfg, subject_id, out, hierarchy_rois);
        fprintf('  [OK] 07_roi_anatomy_check_hierarchy.png\n');
    catch ME
        fprintf('  [SKIP] ROI anatomy check hierarchy: %s\n', ME.message);
    end
else
    fprintf('  [SKIP] 06/07_roi_anatomy_check.png — spmT_0002.nii not found\n');
end

fprintf('=== Done: %s ===\n', qc_dir);

end


% =========================================================================
function plot_nifti_slices(nii_file, contrast_name, subject_id, clim, out_file)
% Load a NIfTI stat map and render a montage of 12 axial slices as PNG.

V   = spm_vol(nii_file);
vol = spm_read_vols(V);
vol(~isfinite(vol)) = 0;

% Pick 12 evenly-spaced axial slices across the volume
nz      = size(vol, 3);
z_idx   = round(linspace(max(1, round(nz*0.2)), min(nz, round(nz*0.85)), 12));
n_slices = numel(z_idx);

% Layout: 3 rows × 4 cols
n_rows = 3;
n_cols = 4;

fh = figure('Position', [0 0 1000 650]);
for k = 1:n_slices
    ax = subplot(n_rows, n_cols, k);
    slice = rot90(squeeze(vol(:, :, z_idx(k))));
    imagesc(slice, clim);
    colormap(hot);
    axis image off;
    title(sprintf('z=%d', z_idx(k)), 'FontSize', 7);
end

colorbar('Position', [0.92 0.1 0.02 0.8]);
sgtitle(sprintf('%s — %s', contrast_name, subject_id), ...
        'Interpreter', 'none', 'FontSize', 10);

print(fh, out_file, '-dpng', '-r150');
close(fh);

end


% =========================================================================
function roi_peak_check(t_file, cfg, subject_id, qc_dir, out_file)
% For each ROI, find the max-T voxel within a 20 mm search sphere around
% the LITERATURE coordinate. Report distance to both literature and
% data-driven group coordinates.

T_THRESH  = 3.1;   % approx p<0.001 unc
SEARCH_MM = 20;    % search radius around literature coordinate
WARN_MM   = 15;    % distance threshold for warning

V   = spm_vol(t_file);
vol = spm_read_vols(V);
vol(~isfinite(vol)) = 0;

[xi, yi, zi] = ndgrid(1:size(vol,1), 1:size(vol,2), 1:size(vol,3));
vox_ijk = [xi(:), yi(:), zi(:), ones(numel(xi),1)]';
vox_mni = (V.mat * vox_ijk)';
T_vals  = vol(:);

n_rois  = numel(cfg.rois);
results = struct('name',{}, 'coord_lit',{}, 'coord_grp',{}, ...
                 'peak_mni',{}, 'dist_lit',{}, 'dist_grp',{}, ...
                 'T_peak',{}, 'status',{});

fprintf('\n=== ROI peak check: %s  (literature vs subject, T>%.1f, search %dmm) ===\n', ...
        subject_id, T_THRESH, SEARCH_MM);
fprintf('  %-12s  %-16s  %-16s  %-16s  %8s  %8s  %6s  %s\n', ...
        'ROI','Literature','Group (n=219)','Subject peak','Dist-lit','Dist-grp','T-peak','Status');
fprintf('  %s\n', repmat('-',1,100));

for r = 1:n_rois
    name      = cfg.rois(r).name;
    coord_lit = cfg.rois(r).coord_lit(:)';
    coord_grp = cfg.rois(r).coord(:)';

    dists_lit  = sqrt(sum((vox_mni(:,1:3) - coord_lit).^2, 2));
    candidates = (dists_lit <= SEARCH_MM) & (T_vals >= T_THRESH);

    if ~any(candidates)
        peak_mni = [NaN NaN NaN];
        dist_lit = NaN; dist_grp = NaN; T_peak = NaN;
        status   = 'FAIL';
    else
        cand_idx       = find(candidates);
        [T_peak, best] = max(T_vals(cand_idx));
        best_vox       = cand_idx(best);
        peak_mni       = vox_mni(best_vox, 1:3);
        dist_lit       = dists_lit(best_vox);
        dist_grp       = sqrt(sum((peak_mni - coord_grp).^2));
        status         = 'OK';
        if dist_lit > WARN_MM, status = 'WARN'; end
    end

    results(r).name      = name;
    results(r).coord_lit = coord_lit;
    results(r).coord_grp = coord_grp;
    results(r).peak_mni  = peak_mni;
    results(r).dist_lit  = dist_lit;
    results(r).dist_grp  = dist_grp;
    results(r).T_peak    = T_peak;
    results(r).status    = status;

    if isnan(dist_lit)
        fprintf('  %-12s  [%3d %3d %3d]    [%3d %3d %3d]    %-16s  %8s  %8s  %6s  %s\n', ...
                name, coord_lit, coord_grp, 'no peak','-','-','-', status);
    else
        fprintf('  %-12s  [%3d %3d %3d]    [%3d %3d %3d]    [%3d %3d %3d]  %8.1f  %8.1f  %6.2f  %s\n', ...
                name, coord_lit, coord_grp, round(peak_mni), dist_lit, dist_grp, T_peak, status);
    end
end

% Text report
fid = fopen(fullfile(qc_dir, '05_roi_peak_check.txt'), 'w');
fprintf(fid, 'ROI peak check — %s\n', subject_id);
fprintf(fid, 'Contrast: face>shape  T>%.1f  search=%dmm from literature coord\n\n', T_THRESH, SEARCH_MM);
fprintf(fid, '%-12s  %-16s  %-16s  %-16s  %8s  %8s  %6s  %s\n', ...
        'ROI','Literature','Group (n=219)','Subject peak','Dist-lit','Dist-grp','T-peak','Status');
for r = 1:n_rois
    re = results(r);
    if isnan(re.dist_lit)
        fprintf(fid, '%-12s  [%3d %3d %3d]  [%3d %3d %3d]  %-16s  %8s  %8s  %6s  %s\n', ...
                re.name, re.coord_lit, re.coord_grp, 'no peak','-','-','-', re.status);
    else
        fprintf(fid, '%-12s  [%3d %3d %3d]  [%3d %3d %3d]  [%3d %3d %3d]  %8.1f  %8.1f  %6.2f  %s\n', ...
                re.name, re.coord_lit, re.coord_grp, round(re.peak_mni), ...
                re.dist_lit, re.dist_grp, re.T_peak, re.status);
    end
end
fclose(fid);

% PNG figure
color_map = struct('OK',[0.2 0.7 0.3],'WARN',[0.95 0.7 0.1],'FAIL',[0.85 0.2 0.2]);
fh  = figure('Position', [0 0 900 40 + n_rois*45]);
axes('Position', [0 0 1 1]); axis([0 1 0 1]); axis off; hold on;
row_h = 1 / (n_rois + 1);

text(0.02, 1-0.4*row_h, 'ROI',           'FontWeight','bold','FontSize',8);
text(0.14, 1-0.4*row_h, 'Literature',    'FontWeight','bold','FontSize',8);
text(0.32, 1-0.4*row_h, 'Group (n=219)',  'FontWeight','bold','FontSize',8);
text(0.50, 1-0.4*row_h, 'Subject peak',  'FontWeight','bold','FontSize',8);
text(0.68, 1-0.4*row_h, 'Dist-lit (mm)', 'FontWeight','bold','FontSize',8);
text(0.80, 1-0.4*row_h, 'Dist-grp (mm)', 'FontWeight','bold','FontSize',8);
text(0.92, 1-0.4*row_h, 'T-peak',        'FontWeight','bold','FontSize',8);

for r = 1:n_rois
    re  = results(r);
    y   = 1 - (r+0.5)*row_h;
    rectangle('Position',[0, y-0.35*row_h, 1, 0.8*row_h], ...
              'FaceColor', color_map.(re.status), 'EdgeColor','none');

    if isnan(re.dist_lit)
        pk_str='no peak'; dl_str='-'; dg_str='-'; t_str='-';
    else
        pk_str = sprintf('[%d %d %d]', round(re.peak_mni));
        dl_str = sprintf('%.1f', re.dist_lit);
        dg_str = sprintf('%.1f', re.dist_grp);
        t_str  = sprintf('%.2f', re.T_peak);
    end
    text(0.02, y, re.name,                                      'FontSize',8);
    text(0.14, y, sprintf('[%d %d %d]', re.coord_lit),          'FontSize',8);
    text(0.32, y, sprintf('[%d %d %d]', re.coord_grp),          'FontSize',8);
    text(0.50, y, pk_str,                                        'FontSize',8);
    text(0.68, y, dl_str,                                        'FontSize',8);
    text(0.80, y, dg_str,                                        'FontSize',8);
    text(0.92, y, t_str,                                         'FontSize',8);
end

title(sprintf('ROI peak check — %s  (T>%.1f, search %dmm from literature)', ...
              subject_id, T_THRESH, SEARCH_MM), 'Interpreter','none','FontSize',9);
print(fh, out_file, '-dpng', '-r150');
close(fh);

end


% =========================================================================
function roi_anatomy_check(t_file, cfg, subject_id, out_file, roi_names)
% For each ROI, render an axial slice showing:
%   - Background : SPM canonical MNI T1 (single_subj_T1.nii)
%   - Green mask : Neuromorphometrics anatomical atlas region
%   - Hot overlay: face>shape T-map (T > 3.1), alpha-blended
%   - Cyan circle : 8 mm VOI sphere projected onto the axial plane
%   - Cyan cross  : expected ROI centre (project_config coordinate)
%   - White cross : peak T-map voxel within 20 mm search sphere
%
% roi_names (optional): cell array of ROI names from cfg.rois to display.
%   Default: cfg.dcm_roi_names (V1/R_Amyg/R_OFC).
%   Use {'R_OFA','L_OFA','R_FFA','L_FFA','R_Amyg','L_Amyg'} for hierarchy.
%
% Neuromorphometrics label IDs used:
%   V1     — 108 (R Calcarine), 109 (L Calcarine)
%   R_Amyg — 31  (Right Amygdala),  L_Amyg — 32 (Left Amygdala)
%   R_FFA  — 56  (R Fusiform Gyrus), L_FFA  — 55 (L Fusiform Gyrus)
%   R_OFA  — {}  (no reliable Neuromorphometrics label)
%   L_OFA  — {}
%   R_OFC  — 104 (R AOrG), 136 (R LOrG), 164 (R OrIFG), 178 (R POrG)

if nargin < 5 || isempty(roi_names)
    roi_names = cfg.dcm_roi_names;
end

T_THRESH  = 3.1;
WIN_MM    = 40;    % half-width of display window (mm)
STEP_MM   = 1;     % grid resolution for display (mm)
SEARCH_MM = 20;    % peak-search radius (mm)

% Atlas label IDs per ROI (Neuromorphometrics)
atlas_labels = struct( ...
    'V1',     {{108, 109}}, ...
    'R_Amyg', {{31}}, ...
    'L_Amyg', {{32}}, ...
    'R_FFA',  {{56}}, ...
    'L_FFA',  {{55}}, ...
    'R_OFA',  {{}}, ...
    'L_OFA',  {{}}, ...
    'R_OFC',  {{104, 136, 164, 178}});

% SPM canonical T1 — always present in a working SPM12 installation
t1_file = fullfile(spm('dir'), 'canonical', 'single_subj_T1.nii');
if ~exist(t1_file, 'file')
    error('SPM canonical T1 not found: %s', t1_file);
end
atlas_file = fullfile(spm('dir'), 'tpm', 'labels_Neuromorphometrics.nii');
use_atlas  = exist(atlas_file, 'file');

V_t1 = spm_vol(t1_file);
V_t  = spm_vol(t_file);
if use_atlas
    V_atl = spm_vol(atlas_file);
end

% Pre-load T-map volume for peak search
tmap_vol = spm_read_vols(V_t);
tmap_vol(~isfinite(tmap_vol)) = 0;

% Build MNI voxel grid for peak search
[xi,yi,zi] = ndgrid(1:size(tmap_vol,1), 1:size(tmap_vol,2), 1:size(tmap_vol,3));
vox_ijk  = [xi(:), yi(:), zi(:), ones(numel(xi),1)]';
vox_mni  = (V_t.mat * vox_ijk)';   % [n_voxels x 3]
t_flat   = tmap_vol(:);

n_dcm = numel(roi_names);
fh    = figure('Position', [0 0 n_dcm*320 380]);

for r = 1:n_dcm
    name    = roi_names{r};
    roi_idx = find(strcmp({cfg.rois.name}, name), 1);
    if isempty(roi_idx)
        continue
    end
    exp_mni = cfg.rois(roi_idx).coord(:)';   % [1 x 3]

    % --- Find peak T within search sphere ---
    dists      = sqrt(sum((vox_mni(:,1:3) - exp_mni).^2, 2));
    candidates = (dists <= SEARCH_MM) & (t_flat >= T_THRESH);
    if any(candidates)
        cand_idx       = find(candidates);
        [~, best]      = max(t_flat(cand_idx));
        peak_mni       = vox_mni(cand_idx(best), 1:3);
    else
        peak_mni = nan(1,3);
    end

    % --- Build MNI display grid (axial slice at peak z if found, else exp_mni z) ---
    disp_z  = exp_mni(3);
    if ~any(isnan(peak_mni)), disp_z = peak_mni(3); end
    x_range = exp_mni(1) + (-WIN_MM : STEP_MM : WIN_MM);
    y_range = exp_mni(2) + (-WIN_MM : STEP_MM : WIN_MM);
    [xx, yy] = meshgrid(x_range, y_range);
    zz = disp_z * ones(size(xx));

    xyz_h = [xx(:)'; yy(:)'; zz(:)'; ones(1,numel(xx))];

    % Sample T1
    ijk_t1  = V_t1.mat \ xyz_h;
    t1_vals = spm_sample_vol(V_t1, ijk_t1(1,:)', ijk_t1(2,:)', ijk_t1(3,:)', 1);
    t1_img  = reshape(t1_vals, size(xx));
    t1_img(~isfinite(t1_img)) = 0;
    t1_norm = t1_img / (max(t1_img(:)) + eps);

    % Sample T-map
    ijk_t  = V_t.mat \ xyz_h;
    t_vals = spm_sample_vol(V_t, ijk_t(1,:)', ijk_t(2,:)', ijk_t(3,:)', 1);
    t_img  = reshape(t_vals, size(xx));
    t_img(~isfinite(t_img) | t_img < T_THRESH) = 0;

    % --- Sample atlas on same grid ---
    atl_img = zeros(size(xx));
    if use_atlas && isfield(atlas_labels, name)
        label_ids = atlas_labels.(name);
        ijk_atl   = V_atl.mat \ xyz_h;
        atl_vals  = spm_sample_vol(V_atl, ijk_atl(1,:)', ijk_atl(2,:)', ijk_atl(3,:)', 0);
        atl_raw   = reshape(round(atl_vals), size(xx));
        for lid = label_ids
            atl_img = atl_img | (atl_raw == lid{1});
        end
    end

    % --- Build RGB: gray T1 + green atlas + hot T-map alpha blend ---
    t1_rgb  = repmat(t1_norm, [1 1 3]);
    rgb_out = t1_rgb;

    % Layer 1: green atlas mask (semi-transparent)
    if any(atl_img(:))
        green     = cat(3, zeros(size(xx)), ones(size(xx))*0.8, zeros(size(xx)));
        atl_mask3 = repmat(atl_img, [1 1 3]);
        alpha_atl = 0.35;
        blend_atl = (1-alpha_atl)*rgb_out + alpha_atl*green;
        rgb_out(atl_mask3) = blend_atl(atl_mask3);
    end

    % Layer 2: hot T-map overlay
    if any(t_img(:) > 0)
        hot_cm  = hot(256);
        t_sc    = min(t_img / (T_THRESH + 10), 1);
        t_idx   = max(1, ceil(t_sc * 256));
        t_rgb   = reshape(hot_cm(t_idx(:), :), [size(xx) 3]);
        mask3   = repmat(t_img > 0, [1 1 3]);
        alpha   = 0.65;
        blend   = (1-alpha)*rgb_out + alpha*t_rgb;
        rgb_out(mask3) = blend(mask3);
    end

    % --- Plot ---
    ax = subplot(1, n_dcm, r);
    image(x_range, y_range, rgb_out);
    set(ax, 'YDir', 'normal');
    axis equal tight; hold on;

    % VOI sphere circle (8 mm radius projected onto axial plane)
    theta = linspace(0, 2*pi, 120);
    plot(exp_mni(1) + cfg.voi_radius*cos(theta), ...
         exp_mni(2) + cfg.voi_radius*sin(theta), ...
         'c-', 'LineWidth', 1.5);

    % Expected centre
    plot(exp_mni(1), exp_mni(2), 'c+', 'MarkerSize', 12, 'LineWidth', 2);

    % Peak marker (always shown when found; slice is already at peak z)
    if ~any(isnan(peak_mni))
        plot(peak_mni(1), peak_mni(2), 'w+', 'MarkerSize', 12, 'LineWidth', 2);
    end

    xlabel('x (mm)'); ylabel('y (mm)');
    title(sprintf('%s  z=%d mm', name, round(disp_z)), ...
          'FontSize', 9, 'Interpreter', 'none');
end

% Legend patches (drawn outside axes, just in text)
sgtitle(sprintf('ROI anatomy check — %s  |  \\color[rgb]{0 1 1}+ expected  \\color{white}+ peak  \\color[rgb]{0 1 1}circle = 8mm sphere', ...
                subject_id), 'Interpreter', 'tex', 'FontSize', 9);

print(fh, out_file, '-dpng', '-r150');
close(fh);

end


% =========================================================================
function cm = redblue_cm(n)
% Simple red-white-blue colormap for correlation matrices.
r = [linspace(0,1,n/2), ones(1,n/2)];
g = [linspace(0,1,n/2), linspace(1,0,n/2)];
b = [ones(1,n/2),        linspace(1,0,n/2)];
cm = [r(:), g(:), b(:)];
end
