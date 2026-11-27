function results = run_bms_comparison(subject_ids)
% RUN_BMS_COMPARISON  Group-level BMS across the 4 DCM comparison architectures.
%
%   results = run_bms_comparison()
%   results = run_bms_comparison({'sub-A','sub-B',...})
%
% Loads the log model evidence (DCM.F) for each subject × model family
% from the subfolders created by run_dcm_comparison, then runs:
%
%   (a) Full 4-way RFX BMS across all architectures.
%   (b) Two pairwise BMS tests (modulation vs. no modulation):
%         unilateral_mod vs. unilateral_unmod
%         ofc_mod vs. ofc_unmod
%
% Results and figures are saved to results/group/model_comparison/.
%
% IMPORTANT: the 4 architectures differ in which timeseries are fitted
% (unilateral/ofc fit 3 nodes each, but to different regions).  The free
% energy does NOT normalise by data size, so cross-family comparisons are
% indicative.  The within-family pairwise tests (mod vs. unmod) are the
% cleanest comparisons because data size is identical.
%
% Outputs (struct fields):
%   results.lme            — [n_subjects × 4] log model evidences
%   results.subject_ids    — cell array of included subject IDs
%   results.model_labels   — {'unilateral_mod','unilateral_unmod','ofc_mod','ofc_unmod'}
%   results.bms_4way       — spm_BMS output for all 4 models
%   results.bms_unilateral — spm_BMS output for unilateral_mod vs unilateral_unmod
%   results.bms_ofc        — spm_BMS output for ofc_mod vs ofc_unmod
%
% Saved to: results/group/model_comparison/bms_comparison_results.mat
% Figures:  results/group/model_comparison/figures/

%--------------------------------------------------------------------------
% Setup
%--------------------------------------------------------------------------
code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'utils'), fullfile(code_root, 'config'));

cfg = project_config();

results_root = cfg.results_root;
group_dir    = fullfile(results_root, 'group', 'model_comparison');
fig_dir      = fullfile(group_dir, 'figures');
if ~exist(group_dir, 'dir'), mkdir(group_dir); end
if ~exist(fig_dir,   'dir'), mkdir(fig_dir);   end

model_labels = {cfg.dcm_comp_models.label};   % 1×4 cell
n_models     = numel(model_labels);

%--------------------------------------------------------------------------
% Collect subject list
%--------------------------------------------------------------------------
if nargin < 1 || isempty(subject_ids)
    subject_ids = get_all_subjects('voi');
end
if ischar(subject_ids) || isstring(subject_ids)
    subject_ids = cellstr(subject_ids);
end
fprintf('Collecting LMEs for %d subjects × %d models...\n', ...
        numel(subject_ids), n_models);

%--------------------------------------------------------------------------
% Build [n_subjects × n_models] LME matrix
%--------------------------------------------------------------------------
lme_raw     = nan(numel(subject_ids), n_models);
valid_flags = true(numel(subject_ids), 1);

for k = 1:numel(subject_ids)
    sid  = subject_ids{k};
    dirs = get_subject_dirs(sid);

    for m = 1:n_models
        label    = model_labels{m};
        dcm_file = fullfile(dirs.dcm, label, sprintf('DCM_%s.mat', sid));

        if ~exist(dcm_file, 'file')
            fprintf('  MISSING: %s  [%s]\n', sid, label);
            valid_flags(k) = false;
            break
        end

        tmp = load(dcm_file, 'DCM');
        F   = tmp.DCM.F;

        if ~isfinite(F)
            fprintf('  NON-FINITE F: %s  [%s]  F=%g\n', sid, label, F);
            valid_flags(k) = false;
            break
        end

        lme_raw(k, m) = F;
    end
end

% Keep only subjects with all 4 models available and finite
lme         = lme_raw(valid_flags, :);
included    = subject_ids(valid_flags);
n_included  = sum(valid_flags);
n_excluded  = numel(subject_ids) - n_included;

fprintf('Included: %d subjects  |  Excluded: %d (missing or non-finite F)\n', ...
        n_included, n_excluded);

if n_included < 3
    error('run_bms_comparison: too few subjects (%d) for BMS.', n_included);
end

%--------------------------------------------------------------------------
% (a) Full 4-way RFX BMS
%--------------------------------------------------------------------------
fprintf('\n--- 4-way BMS (all architectures) ---\n');
[alpha4, exp_r4, xp4, pxp4, bor4] = spm_BMS(lme);
bms_4way = pack_bms(alpha4, exp_r4, xp4, pxp4, bor4, model_labels, lme, included);
print_bms_summary(bms_4way, '4-way');

%--------------------------------------------------------------------------
% (b) Pairwise BMS: modulation tests within each architecture family
%--------------------------------------------------------------------------
% M1 vs M2 — unilateral
fprintf('\n--- Pairwise BMS: unilateral (mod vs. unmod) ---\n');
idx_uni = [1 2];
[a,e,x,p,b] = spm_BMS(lme(:, idx_uni));
bms_unilateral = pack_bms(a,e,x,p,b, model_labels(idx_uni), lme(:,idx_uni), included);
print_bms_summary(bms_unilateral, 'unilateral mod vs. unmod');

% M3 vs M4 — OFC
fprintf('\n--- Pairwise BMS: OFC (mod vs. unmod) ---\n');
idx_ofc = [3 4];
[a,e,x,p,b] = spm_BMS(lme(:, idx_ofc));
bms_ofc = pack_bms(a,e,x,p,b, model_labels(idx_ofc), lme(:,idx_ofc), included);
print_bms_summary(bms_ofc, 'OFC mod vs. unmod');

%--------------------------------------------------------------------------
% Assemble results struct
%--------------------------------------------------------------------------
results.lme            = lme;
results.subject_ids    = included;
results.model_labels   = model_labels;
results.bms_4way       = bms_4way;
results.bms_unilateral = bms_unilateral;
results.bms_ofc        = bms_ofc;

save(fullfile(group_dir, 'bms_comparison_results.mat'), 'results', '-v7.3');
fprintf('\nSaved: %s\n', fullfile(group_dir, 'bms_comparison_results.mat'));

%--------------------------------------------------------------------------
% Figures
%--------------------------------------------------------------------------
plot_4way(bms_4way, model_labels, fig_dir);
plot_pairwise(bms_unilateral, bms_ofc, fig_dir);
plot_lme_heatmap(lme, included, model_labels, fig_dir);

fprintf('Figures saved to %s\n', fig_dir);

end


% =========================================================================
% Helper: pack spm_BMS outputs into a struct
% =========================================================================
function s = pack_bms(alpha, exp_r, xp, pxp, bor, names, lme, sids)
s.alpha       = alpha;
s.exp_r       = exp_r;
s.xp          = xp;
s.pxp         = pxp;
s.bor         = bor;
s.model_names = names;
s.lme         = lme;
s.subject_ids = sids;
[~, s.winner_xp]  = max(xp);
[~, s.winner_pxp] = max(pxp);
end


% =========================================================================
% Helper: print summary
% =========================================================================
function print_bms_summary(s, label)
fprintf('%s:\n', label);
for m = 1:numel(s.model_names)
    fprintf('  %-22s  xp=%.3f  pxp=%.3f  exp_r=%.3f\n', ...
            s.model_names{m}, s.xp(m), s.pxp(m), s.exp_r(m));
end
if s.bor > 0.05
    fprintf('  WARNING: BOR=%.3f > 0.05 — no reliable winner.\n', s.bor);
else
    fprintf('  BOR=%.3f  Winner (pxp): %s\n', s.bor, s.model_names{s.winner_pxp});
end
end


% =========================================================================
% Figure: 4-way protected exceedance probabilities
% =========================================================================
function plot_4way(bms, labels, fig_dir)
fig = figure('Visible','off','Color','w','Position',[100 100 600 420]);
bar(bms.pxp, 'FaceColor', [0.25 0.55 0.85]);
set(gca, 'XTick', 1:numel(labels), 'XTickLabel', labels, ...
         'XTickLabelRotation', 30, 'FontSize', 11);
ylabel('Protected exceedance probability', 'FontSize', 12);
title('4-way BMS: all architectures', 'FontSize', 13);
yline(1/numel(labels), '--k', 'chance', 'LabelHorizontalAlignment','left');
ylim([0 1]);
grid on; box off;
saveas(fig, fullfile(fig_dir, 'bms_4way_pxp.png'));
close(fig);
end


% =========================================================================
% Figure: pairwise modulation tests (2 panels)
% =========================================================================
function plot_pairwise(uni, ofc, fig_dir)
fig = figure('Visible','off','Color','w','Position',[100 100 600 320]);

pairs  = {uni, ofc};
titles = {'Unilateral','OFC'};
colors = [0.2 0.7 0.4; 0.85 0.35 0.2];   % mod=green, unmod=orange

for p = 1:2
    subplot(1,2,p);
    b = pairs{p};
    bar(b.pxp, 'FaceColor', 'flat', 'CData', colors);
    set(gca, 'XTick', 1:2, 'XTickLabel', {'mod','unmod'}, 'FontSize', 11);
    ylabel('pxp'); title(titles{p}, 'FontSize', 12);
    ylim([0 1]); yline(0.5, '--k'); grid on; box off;
    text(1, 0.95, sprintf('BOR=%.2f', b.bor), 'HorizontalAlignment','center', ...
         'FontSize', 9, 'Units','data');
end
sgtitle('Modulation tests (mod vs. unmod) by architecture', 'FontSize', 13);
saveas(fig, fullfile(fig_dir, 'bms_modulation_tests.png'));
close(fig);
end


% =========================================================================
% Figure: LME heatmap [subjects × models], mean-centred per subject
% =========================================================================
function plot_lme_heatmap(lme, sids, labels, fig_dir)
lme_c = lme - mean(lme, 2);   % mean-centre per subject
fig = figure('Visible','off','Color','w','Position',[100 100 700 max(300, 12*numel(sids))]);
imagesc(lme_c);
colormap(gca, parula(256)); colorbar;
set(gca, 'XTick', 1:numel(labels), 'XTickLabel', labels, ...
         'XTickLabelRotation', 30, 'FontSize', 9, ...
         'YTick', 1:numel(sids), 'YTickLabel', sids, 'FontSize', 7);
xlabel('Architecture'); ylabel('Subject');
title('Log model evidence (mean-centred per subject)', 'FontSize', 12);
saveas(fig, fullfile(fig_dir, 'lme_heatmap.png'));
close(fig);
end
