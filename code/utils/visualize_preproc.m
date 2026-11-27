function visualize_preproc(subject_id)
% VISUALIZE_PREPROC  Per-stage visual QC of the spatial preprocessing pipeline.
%
%   visualize_preproc('sub-NDARINVAG023WG3')
%
% Reads existing derivatives (does NOT re-run preproc) and writes one PNG per
% preprocessing stage to derivatives/<subject_id>/preproc/qc/:
%   00_topup_distortion.png  raw vs corrected BOLD + field map (amygdala/OFC slices)
%   01_slice_timing.png      raw vs slice-time-corrected voxel timeseries
%   02_realignment_motion.png  6 motion parameters from rp_a*.txt
%   03_segmentation.png      GM/WM tissue contours on the bias-corrected T1
%   04_coregistration.png    mean functional aligned to the T1
%   05_normalization.png     normalized T1/functional vs MNI template
%   06_smoothing.png         normalized vs 6 mm-smoothed functional slice
%
% Stages whose inputs are missing are skipped with a warning, so a
% partially-processed subject still yields whatever panels are possible.

if isempty(which('spm'))
    error(['SPM is not on the MATLAB path. ' ...
           'Run: addpath(''/path/to/spm''); spm fmri']);
end
spm('defaults', 'fmri');

dirs       = get_subject_dirs(subject_id);
struct_dir = dirs.preproc_anat;
func_dir   = dirs.preproc_func;
qc_dir     = fullfile(dirs.preproc, 'qc');
if ~exist(qc_dir, 'dir'), mkdir(qc_dir); end

fprintf('\n=== Preproc visualization: %s ===\n', subject_id);
fprintf('Writing PNGs to %s\n', qc_dir);

% Render headless: keep figures invisible and restore the default on exit.
old_vis = get(0, 'DefaultFigureVisible');
cleanup = onCleanup(@() set(0, 'DefaultFigureVisible', old_vis)); %#ok<NASGU>
set(0, 'DefaultFigureVisible', 'off');

%--------------------------------------------------------------------------
% 0. Topup distortion correction
%    Raw BOLD from BIDS source vs corrected BOLD in preproc/func/,
%    plus the estimated field map in Hz — two axial levels (amygdala, OFC).
%--------------------------------------------------------------------------
try
    raw_bold = find_one(dirs.data_func,    '^sub-.*_task-hammerAP_run-01_bold\.nii$');
    dc_bold  = find_one(dirs.preproc_func, '^sub-.*_task-hammerAP_run-01_bold\.nii$');
    fmap_hz  = find_one(dirs.preproc_topup, '^topup_result_field_hz\.nii$');
    if isempty(raw_bold) || isempty(dc_bold) || isempty(fmap_hz)
        error('need raw bold (BIDS), corrected bold (preproc), and topup field map');
    end

    Vr = spm_vol(raw_bold); Yr = spm_read_vols(Vr(1));
    Vd = spm_vol(dc_bold);  Yd = spm_read_vols(Vd(1));
    Vf = spm_vol(fmap_hz);  Yf = spm_read_vols(Vf(1));

    nz = size(Yr, 3);
    z1 = round(nz * 0.38);   % amygdala level (~40% from inferior)
    z2 = round(nz * 0.33);   % OFC level (more inferior)

    clim_b = [0, prctile(Yr(:), 99)];
    clim_f = [-max(abs(Yf(:))), max(abs(Yf(:)))];

    fig = figure('Visible', 'off', 'Position', [100 100 1400 750]);
    panels = { ...
        rot90(Yr(:,:,z1)), clim_b, 'gray', sprintf('raw  z=%d (amygdala)', z1); ...
        rot90(Yd(:,:,z1)), clim_b, 'gray', sprintf('corrected  z=%d', z1); ...
        rot90(Yf(:,:,z1)), clim_f, 'jet',  sprintf('field Hz  z=%d', z1); ...
        rot90(Yr(:,:,z2)), clim_b, 'gray', sprintf('raw  z=%d (OFC)', z2); ...
        rot90(Yd(:,:,z2)), clim_b, 'gray', sprintf('corrected  z=%d', z2); ...
        rot90(Yf(:,:,z2)), clim_f, 'jet',  sprintf('field Hz  z=%d', z2); ...
    };
    for p = 1:6
        ax = subplot(2, 3, p);
        imagesc(panels{p,1}, panels{p,2}); axis image off;
        colormap(ax, panels{p,3});
        title(panels{p,4});
        if mod(p, 3) == 0, colorbar; end
    end
    sgtitle(sprintf('Topup distortion correction — %s', subject_id), 'FontSize', 11);
    save_fig(fig, fullfile(qc_dir, '00_topup_distortion.png'));
    fprintf('  [OK] 00_topup_distortion.png\n');
catch ME
    warning(ME.identifier, 'Skipped topup panel: %s', ME.message);
end

%--------------------------------------------------------------------------
% 1. Slice-timing correction (temporal effect)
%--------------------------------------------------------------------------
try
    raw_file  = find_one(func_dir, '^sub-.*_task-hammerAP_run-01_bold\.nii$');
    stc_file  = find_one(func_dir, '^asub-.*_task-hammerAP_run-01_bold\.nii$');
    mean_file = find_one(func_dir, '^mean.*\.nii$');
    if isempty(raw_file) || isempty(stc_file)
        error('need raw sub-*_bold.nii and asub-*_bold.nii');
    end

    % Brain mask — prefer realigned mean functional, fall back to first volume
    if ~isempty(mean_file)
        mu = spm_read_vols(spm_vol(mean_file));
    else
        Vtmp = spm_vol(raw_file);
        mu   = spm_read_vols(Vtmp(1));
    end
    mask = mu > 0.3 * mean(mu(mu > 0));

    % In-brain voxel indices sorted by slice — highlights STC phase shifts
    Vr       = spm_vol(raw_file);
    in_brain = find(mask);
    [~, ~, zidx] = ind2sub(Vr(1).dim, in_brain);
    [~, ord]     = sort(zidx);
    in_brain     = in_brain(ord);

    % Load full 4D volume by volume.
    % spm_read_vols(4D) fails when realignment has written per-volume .mat
    % headers into asub-*; reading each volume independently avoids the check.
    T = min(numel(Vr), numel(spm_vol(stc_file)));
    Yr = zeros([Vr(1).dim T], 'single');
    Va = spm_vol(stc_file);
    Ya = zeros([Va(1).dim T], 'single');
    for t = 1:T
        Yr(:,:,:,t) = single(spm_read_vols(Vr(t)));
        Ya(:,:,:,t) = single(spm_read_vols(Va(t)));
    end

    % Extract in-brain voxels and z-score each timeseries
    Cr = reshape(Yr, [], T); Cr = Cr(in_brain, :);
    Ca = reshape(Ya, [], T); Ca = Ca(in_brain, :);
    Cr = bsxfun(@rdivide, bsxfun(@minus, Cr, mean(Cr,2)), std(Cr,0,2) + eps('single'));
    Ca = bsxfun(@rdivide, bsxfun(@minus, Ca, mean(Ca,2)), std(Ca,0,2) + eps('single'));

    n_vox = size(Cr, 1);
    clim  = 2;
    cmap  = carpet_cmap();

    fig = figure('Visible', 'off', 'Position', [100 100 1400 800]);

    ax1 = subplot(2, 1, 1);
    imagesc(1:T, 1:n_vox, Cr, [-clim clim]);
    colormap(ax1, cmap); axis tight; hold on;
    gs = mean(Cr, 1);
    gs_sc = (gs - min(gs)) / (max(gs) - min(gs) + 1e-6) * (n_vox * 0.1) + 1;
    plot(1:T, gs_sc, 'k', 'LineWidth', 0.8);
    ylabel('voxels (by slice)'); title('Raw BOLD');
    set(ax1, 'XTickLabel', [], 'TickDir', 'out');

    ax2 = subplot(2, 1, 2);
    imagesc(1:T, 1:n_vox, Ca, [-clim clim]);
    colormap(ax2, cmap); axis tight; hold on;
    gs = mean(Ca, 1);
    gs_sc = (gs - min(gs)) / (max(gs) - min(gs) + 1e-6) * (n_vox * 0.1) + 1;
    plot(1:T, gs_sc, 'k', 'LineWidth', 0.8);
    ylabel('voxels (by slice)'); xlabel('volume');
    title('Slice-time corrected (a*)');
    set(ax2, 'TickDir', 'out');
    cb = colorbar(ax2, 'Location', 'eastoutside');
    ylabel(cb, 'z-score');

    sgtitle(sprintf('Carpet plot (slice-timing correction) — %s', subject_id), 'FontSize', 11);
    save_fig(fig, fullfile(qc_dir, '01_slice_timing.png'));
    fprintf('  [OK] 01_slice_timing.png\n');
catch ME
    fprintf('  [ERROR] 01_slice_timing.png: %s (%s)\n', ME.message, ME.identifier);
end

%--------------------------------------------------------------------------
% 2. Realignment (motion parameters)
%--------------------------------------------------------------------------
try
    rp_file = find_one(func_dir, '^rp_a.*\.txt$');
    if isempty(rp_file), error('rp_a*.txt not found'); end
    rp = load(rp_file);
    n  = size(rp, 1);
    rot_deg = rp(:,4:6) * 180/pi;

    fig = figure('Visible', 'off', 'Position', [100 100 1100 700]);
    subplot(2,1,1);
    plot(1:n, rp(:,1:3), 'LineWidth', 0.9); hold on;
    plot([1 n], [ 2  2], 'k--'); plot([1 n], [-2 -2], 'k--');
    legend({'x', 'y', 'z'}, 'Location', 'best', 'Box', 'off');
    ylabel('translation (mm)'); xlim([1 n]); box off;
    title('Realignment: translations');

    subplot(2,1,2);
    plot(1:n, rot_deg, 'LineWidth', 0.9); hold on;
    plot([1 n], [ 2  2], 'k--'); plot([1 n], [-2 -2], 'k--');
    legend({'pitch', 'roll', 'yaw'}, 'Location', 'best', 'Box', 'off');
    ylabel('rotation (deg)'); xlabel('volume'); xlim([1 n]); box off;
    title('Realignment: rotations');

    max_trans = max(abs(rp(:,1:3)), [], 'all');
    max_rot   = max(abs(rot_deg),   [], 'all');
    sgtitle(sprintf('Motion — %s  (max %.2f mm, %.2f deg%s)', subject_id, ...
        max_trans, max_rot, ternary(max_trans > 2 || max_rot > 2, ' — EXCEEDS 2/2', '')), ...
        'FontSize', 11);
    save_fig(fig, fullfile(qc_dir, '02_realignment_motion.png'));
    fprintf('  [OK] 02_realignment_motion.png\n');
catch ME
    warning(ME.identifier, 'Skipped realignment panel: %s', ME.message);
end

%--------------------------------------------------------------------------
% 3. Segmentation (tissue contours on the bias-corrected T1)
%--------------------------------------------------------------------------
try
    mT1 = find_one(struct_dir, '^m.*_T1w\.nii$');
    c1  = find_one(struct_dir, '^c1.*\.nii$');
    c2  = find_one(struct_dir, '^c2.*\.nii$');
    if isempty(mT1), error('bias-corrected m*_T1w.nii not found'); end

    spm_check_registration(mT1);
    add_contour(1, c1, [1 0 0]);   % GM in red
    add_contour(1, c2, [0 0.6 1]); % WM in blue
    save_graphics(fullfile(qc_dir, '03_segmentation.png'), ...
        sprintf('Segmentation (GM red, WM blue) — %s', subject_id));
    fprintf('  [OK] 03_segmentation.png\n');
catch ME
    warning(ME.identifier, 'Skipped segmentation panel: %s', ME.message);
end

%--------------------------------------------------------------------------
% 4. Coregistration (mean functional aligned to the T1)
%--------------------------------------------------------------------------
try
    mT1      = find_one(struct_dir, '^m.*_T1w\.nii$');
    meanfunc = find_one(func_dir, '^mean.*\.nii$');
    c1       = find_one(struct_dir, '^c1.*\.nii$');
    if isempty(mT1) || isempty(meanfunc)
        error('need bias-corrected m*_T1w.nii and mean*.nii');
    end

    spm_check_registration(char({mT1; meanfunc}));
    add_contour(2, c1, [1 0 0]);   % GM boundary on the mean functional
    save_graphics(fullfile(qc_dir, '04_coregistration.png'), ...
        sprintf('Coregistration: T1 (top) / mean func + GM contour (bottom) — %s', subject_id));
    fprintf('  [OK] 04_coregistration.png\n');
catch ME
    warning(ME.identifier, 'Skipped coregistration panel: %s', ME.message);
end

%--------------------------------------------------------------------------
% 5. Normalization (normalized T1/functional vs MNI template)
%--------------------------------------------------------------------------
try
    tmpl = fullfile(spm('Dir'), 'canonical', 'avg152T1.nii');
    if ~exist(tmpl, 'file')
        tmpl = fullfile(spm('Dir'), 'canonical', 'single_subj_T1.nii');
    end
    wmT1  = find_one(struct_dir, '^wm.*_T1w\.nii$');
    wfunc = find_one(func_dir, '^wa.*_bold\.nii$');
    imgs = {};
    if exist(tmpl, 'file'), imgs{end+1,1} = tmpl; end
    if ~isempty(wmT1),  imgs{end+1,1} = wmT1; end
    if ~isempty(wfunc), imgs{end+1,1} = [wfunc ',1']; end
    if numel(imgs) < 2, error('need MNI template plus normalized wm*_T1w.nii / wa*_bold.nii'); end

    spm_check_registration(char(imgs));
    save_graphics(fullfile(qc_dir, '05_normalization.png'), ...
        sprintf('Normalization vs MNI template (top) — %s', subject_id));
    fprintf('  [OK] 05_normalization.png\n');
catch ME
    warning(ME.identifier, 'Skipped normalization panel: %s', ME.message);
end

%--------------------------------------------------------------------------
% 6. Smoothing (normalized vs 6 mm-smoothed functional)
%--------------------------------------------------------------------------
try
    wfunc = find_one(func_dir, '^wa.*_bold\.nii$');
    sfunc = find_one(func_dir, '^s6wa.*_bold\.nii$');
    if isempty(wfunc) || isempty(sfunc)
        error('need normalized wa*_bold.nii and smoothed s6wa*_bold.nii');
    end

    Vw = spm_vol(wfunc); Yw = spm_read_vols(Vw(1));
    Vs = spm_vol(sfunc); Ys = spm_read_vols(Vs(1));
    z  = round(size(Yw, 3) / 2);
    sl_w = rot90(Yw(:,:,z));
    sl_s = rot90(Ys(:,:,z));
    clim = [0 max(sl_w(:))];

    fig = figure('Visible', 'off', 'Position', [100 100 1100 550]);
    subplot(1,2,1);
    imagesc(sl_w, clim); axis image off; colormap(gray);
    title('normalized (w)');
    subplot(1,2,2);
    imagesc(sl_s, clim); axis image off; colormap(gray);
    title('smoothed (s6w, 6 mm FWHM)');
    sgtitle(sprintf('Smoothing, axial slice z=%d — %s', z, subject_id), 'FontSize', 11);
    save_fig(fig, fullfile(qc_dir, '06_smoothing.png'));
    fprintf('  [OK] 06_smoothing.png\n');
catch ME
    warning(ME.identifier, 'Skipped smoothing panel: %s', ME.message);
end

fprintf('=== Done ===\n');

end

%==========================================================================
% Local helpers
%==========================================================================
function p = find_one(d, pat)
% First file in directory d matching regex pat (deblanked), or '' if none.
f = spm_select('FPList', d, pat);
if isempty(f), p = ''; else, p = strtrim(f(1,:)); end
end

function cmap = carpet_cmap()
% Blue-white-red diverging colormap (standard for carpet / grayplot).
n   = 128;
bwr = [linspace(0.17,1,n)', linspace(0.51,1,n)', linspace(0.73,1,n)'; ...
       linspace(1,0.70,n)', linspace(1,0.09,n)', linspace(1,0.12,n)'];
cmap = bwr;
end

function add_contour(handle, fname, rgb)
% Overlay a tissue contour on an spm_orthviews image; ignore if unavailable.
if isempty(fname), return; end
try
    spm_orthviews('contour', 'display', handle, fname, [], rgb);
catch
    try, spm_orthviews('AddColouredImage', handle, fname, rgb); end %#ok<TRYNC>
    spm_orthviews('Redraw');
end
end

function save_graphics(png, ttl)
% Print the SPM 'Graphics' window to PNG.
F = spm_figure('FindWin', 'Graphics');
if isempty(F), error('SPM Graphics window not found'); end
set(F, 'Visible', 'off');
if nargin > 1
    ax = axes('Parent', F, 'Position', [0 0.96 1 0.04], 'Visible', 'off');
    text(ax, 0.5, 0.5, ttl, 'HorizontalAlignment', 'center', ...
        'FontSize', 11, 'Interpreter', 'none');
end
print(F, png, '-dpng', '-r150');
end

function save_fig(fig, png)
print(fig, png, '-dpng', '-r150');
close(fig);
end

function out = ternary(cond, a, b)
if cond, out = a; else, out = b; end
end
