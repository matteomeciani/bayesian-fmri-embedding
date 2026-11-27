function score_anova(data_path, output_dir, missing_codes)
%% score_anova  One-way ANOVA to identify scores that distinguish clusters
%
% USAGE
%   score_anova(data_path, output_dir)
%
% INPUTS
%   data_path  – folder containing participant_scores.csv and demos.tsv
%                (e.g. project-8/data)
%   output_dir – where to save results (created if absent)
%
% OUTPUTS  (all written to output_dir)
%   score_anova_results.csv  – all scores ranked by eta², with F, p, p_fdr
%   posthoc_results.csv      – pairwise Tukey comparisons for FDR-significant scores
%   profile_bars.png         – mean ± SEM z-scores per cluster for top scores
%
% DESCRIPTION
%   For each score column in participant_scores.csv, fits a one-way ANOVA
%   across cluster groups (cluster_filtered_k5 from demos.tsv).  Computes:
%     eta²  = SS_between / SS_total  (effect size, 0–1)
%     F     = MS_between / MS_within (test statistic)
%     p     = uncorrected p-value
%     p_fdr = Benjamini–Hochberg FDR-corrected p-value
%   Post-hoc Tukey HSD tests are run on all FDR-significant scores (p_fdr<0.05)
%   to identify which specific cluster pairs differ.

%% ── 0. Setup ─────────────────────────────────────────────────────────────────
if nargin < 2
    error('score_anova requires two arguments: data_path and output_dir.');
end
if ~exist(output_dir, 'dir'), mkdir(output_dir); end

scores_path = fullfile(data_path, 'participant_scores.csv');
demos_path  = fullfile(data_path, 'demos.tsv');

%% ── 1. Load participant_scores.csv ───────────────────────────────────────────
fprintf('Loading participant_scores.csv ...\n');
S = readtable(scores_path, 'Delimiter', ',');
% First column is participant_id (e.g. PCM001)

%% ── 2. Load demos.tsv and extract cluster assignments ────────────────────────
% demos.tsv: comma-separated, 2-row header (NDA metadata row + column names)
fprintf('Loading demos.tsv ...\n');
opts = detectImportOptions(demos_path, 'FileType', 'delimitedtext', ...
    'Delimiter', ',');
opts.DataLines         = [3 Inf];
opts.VariableNamesLine = 2;
opts.ExtraColumnsRule  = 'ignore';
D = readtable(demos_path, opts);

% Keep only subject ID and cluster assignment
D = D(:, {'src_subject_id', 'cluster_filtered_k5'});
D.cluster_filtered_k5 = double(D.cluster_filtered_k5);

%% ── 3. Merge on participant_id ↔ src_subject_id ─────────────────────────────
T = innerjoin(S, D, 'LeftKeys', 'participant_id', ...
                     'RightKeys', 'src_subject_id');

% Drop subjects without a cluster assignment
T = T(~isnan(T.cluster_filtered_k5), :);
fprintf('Subjects with cluster assignment: %d\n', height(T));

cluster_vec = T.cluster_filtered_k5;
cluster_ids = unique(cluster_vec);
n_clusters  = numel(cluster_ids);
fprintf('Clusters found: %s\n', num2str(cluster_ids(:)'));

%% ── 4. Identify score columns ────────────────────────────────────────────────
non_score = {'participant_id', 'src_subject_id', 'cluster_filtered_k5'};
all_cols  = T.Properties.VariableNames;
score_cols = all_cols(~ismember(all_cols, non_score));
n_scores   = numel(score_cols);
fprintf('Score columns to test: %d\n\n', n_scores);

if nargin >= 3 && ~isempty(missing_codes)
    T{:, score_cols} = standardizeMissing(T{:, score_cols}, missing_codes);
end

%% ── 5. Z-score each score column (used later for plotting) ───────────────────
T_z = T;
for i = 1:n_scores
    col  = score_cols{i};
    vals = T.(col);
    mu   = mean(vals, 'omitnan');
    sd   = std(vals, 0, 'omitnan');
    if sd > 0
        T_z.(col) = (vals - mu) / sd;
    else
        T_z.(col) = zeros(size(vals));
    end
end

%% ── 6. One-way ANOVA loop ────────────────────────────────────────────────────
fprintf('Running ANOVA for %d scores...\n', n_scores);

score_name = cell(n_scores, 1);
F_stat     = nan(n_scores, 1);
p_val      = nan(n_scores, 1);
eta2       = nan(n_scores, 1);
n_valid    = nan(n_scores, 1);

for i = 1:n_scores
    col   = score_cols{i};
    vals  = T.(col);
    valid = ~isnan(vals) & ~isnan(cluster_vec);
    x     = vals(valid);
    g     = cluster_vec(valid);

    score_name{i} = col;

    % Need at least 2 groups and 10 observations to run ANOVA
    if numel(unique(g)) < 2 || numel(x) < 10
        continue;
    end

    n_valid(i) = numel(x);

    % One-way ANOVA (suppress figure output)
    [p, tbl] = anova1(x, g, 'off');

    % ANOVA table rows: 1=header, 2=Groups(between), 3=Error(within), 4=Total
    ss_between = tbl{2, 2};
    ss_total   = tbl{4, 2};
    f          = tbl{2, 5};

    p_val(i)  = p;
    F_stat(i) = f;
    eta2(i)   = ss_between / ss_total;
end

%% ── 7. FDR correction (Benjamini–Hochberg) ───────────────────────────────────
% Work only on rows where ANOVA was run (non-NaN p-values)
valid_mask = ~isnan(p_val);
n_tests    = sum(valid_mask);

p_fdr    = nan(n_scores, 1);
raw_p    = p_val(valid_mask);
[p_sort, sort_idx] = sort(raw_p);

% BH adjusted p-value: padj(i) = min_{k>=i}( p(k) * n / k )
bh_adj = p_sort .* n_tests ./ (1:n_tests)';
% Enforce monotonicity from the right
for k = n_tests-1:-1:1
    bh_adj(k) = min(bh_adj(k), bh_adj(k+1));
end
bh_adj = min(bh_adj, 1);

% Map back to original order
p_fdr_valid             = nan(n_tests, 1);
p_fdr_valid(sort_idx)   = bh_adj;
p_fdr(valid_mask)       = p_fdr_valid;

%% ── 8. Assemble and save results table ───────────────────────────────────────
results = table(score_name, F_stat, p_val, p_fdr, eta2, n_valid, ...
    'VariableNames', {'score', 'F', 'p', 'p_fdr', 'eta2', 'n_valid'});

% Sort by eta² descending
results = sortrows(results, 'eta2', 'descend');

csv_path = fullfile(output_dir, 'score_anova_results.csv');
writetable(results, csv_path);
fprintf('Saved score_anova_results.csv (%d scores)\n', height(results));

% Print top 15 to console
fprintf('\n── Top 15 discriminating scores (by eta²) ──────────────────────────\n');
fprintf('%-35s  %6s  %8s  %8s  %6s\n', 'Score', 'F', 'p', 'p_fdr', 'eta2');
fprintf('%s\n', repmat('-', 1, 70));
top_n = min(15, height(results));
for i = 1:top_n
    r = results(i, :);
    sig = '';
    if ~isnan(r.p_fdr) && r.p_fdr < 0.05, sig = ' *'; end
    fprintf('%-35s  %6.2f  %8.4f  %8.4f  %6.3f%s\n', ...
        r.score{1}, r.F, r.p, r.p_fdr, r.eta2, sig);
end
fprintf('(* = FDR significant at p_fdr < 0.05)\n\n');

%% ── 9. Post-hoc Tukey HSD for FDR-significant scores ────────────────────────
sig_scores = results(~isnan(results.p_fdr) & results.p_fdr < 0.05, :);
fprintf('Running post-hoc Tukey HSD for %d FDR-significant scores...\n', ...
    height(sig_scores));

posthoc_rows = {};
for i = 1:height(sig_scores)
    col   = sig_scores.score{i};
    vals  = T.(col);
    valid = ~isnan(vals) & ~isnan(cluster_vec);
    x     = vals(valid);
    g     = cluster_vec(valid);

    [~, ~, stats] = anova1(x, g, 'off');
    [comp, ~, ~, ~] = multcompare(stats, 'Display', 'off');

    % comp columns: [group1_idx, group2_idx, lower_CI, mean_diff, upper_CI, p]
    for j = 1:size(comp, 1)
        g1   = cluster_ids(comp(j, 1));
        g2   = cluster_ids(comp(j, 2));
        diff = comp(j, 4);
        p_ph = comp(j, 6);
        posthoc_rows{end+1} = {col, g1, g2, diff, p_ph}; %#ok<AGROW>
    end
end

if ~isempty(posthoc_rows)
    posthoc = cell2table(vertcat(posthoc_rows{:}), ...
        'VariableNames', {'score', 'cluster_A', 'cluster_B', 'mean_diff', 'p_tukey'});
    posthoc_path = fullfile(output_dir, 'posthoc_results.csv');
    writetable(posthoc, posthoc_path);
    fprintf('Saved posthoc_results.csv\n\n');
end

%% ── 10. Profile bar plot ─────────────────────────────────────────────────────
% Show the top N scores by eta² (FDR-significant only, up to 20)
sig_for_plot = sig_scores(1:min(20, height(sig_scores)), :);
n_plot       = height(sig_for_plot);

if n_plot == 0
    fprintf('No FDR-significant scores to plot.\n');
    return;
end

% Compute mean z-scored values per cluster for each score
means = nan(n_plot, n_clusters);

for i = 1:n_plot
    col = sig_for_plot.score{i};
    for j = 1:n_clusters
        cl   = cluster_ids(j);
        mask = cluster_vec == cl & ~isnan(T_z.(col));
        v    = T_z.(col)(mask);
        means(i, j) = mean(v);
    end
end

% Short display labels (strip long prefixes for readability)
SHORT = containers.Map( ...
    {'dass_depr_sc','dass_anx_sc','dass_stress_sc','qvtot','pss_totalscore', ...
     'poms_depression','poms_tension','poms_anger','poms_fatigue','poms_confusion', ...
     'poms_vigour','poms_total_mood_disturbance','staiy_state','staiy_trait','asi', ...
     'shaps_total','teps_ap','teps_cp', ...
     'bis_total','bis_fi','bis_fii','bis_fiii','bissc_total', ...
     'bas_drive','bas_fs','bas_rr','pum_tot_sum_score','rrs_total', ...
     'sblame_2_10_s','acceptance_2_10_s','ruminate_2_10_s', ...
     'positive_refocus_2_10_s','refocus_plan_2_10_s', ...
     'positive_reappraisal_2_10_s','perspective_2_10_s', ...
     'catastrophe_2_10_s','other_blame_2_10_s', ...
     'ctqscore_ea','ctqscore_en','ctqscore_pa','ctqscore_pn','ctqscore_sa', ...
     'rsri_tot_avg_score','rsri_soc_sch_score','rsri_fear_ill_score', ...
     'mspss_total','mspss_fam','mspss_fri','mspss_so', ...
     'ecrr_anxiety_score','ecrr_avoidance_score', ...
     'bapq_total_ave','bapq_aloof_ave','bapq_prag_lang_ave','bapq_rigid_subscale_ave', ...
     'neo2_score_ne','neo2_score_ex','neo2_score_op','neo2_score_ag','neo2_score_co', ...
     'tci_ha_sum','tci_ns_sum','tci_rd_sum','tci_p_sum','tci_sd_sum','tci_c_sum','tci_st_sum', ...
     'dospert_risktake_score','dospert_riskperc_score', ...
     'rt_ethical_sum','rt_financial_sum','rt_health_sum','rt_recreational_sum','rt_social_sum', ...
     'rp_ethical_sum','rp_financial_sum','rp_health_sum','rp_recreational_sum','rp_social_sum', ...
     'ftnd_score_total','vocabshp','vocabtscore','iqshp'}, ...
    {'DASS-Dep','DASS-Anx','DASS-Str','QIDS','PSS', ...
     'POMS-Dep','POMS-Ten','POMS-Ang','POMS-Fat','POMS-Con', ...
     'POMS-Vig','POMS-TMD','STAI-S','STAI-T','ASI', ...
     'SHAPS','TEPS-Ant','TEPS-Con', ...
     'BIS-Tot','BIS-Att','BIS-Mot','BIS-NP','BISBAS-BI', ...
     'BAS-Drv','BAS-Fun','BAS-RR','PUM','RRS', ...
     'CERQ-SBl','CERQ-Acc','CERQ-Rum', ...
     'CERQ-PRf','CERQ-RPl', ...
     'CERQ-PRe','CERQ-Per', ...
     'CERQ-Cat','CERQ-OBl', ...
     'CTQ-EA','CTQ-EN','CTQ-PA','CTQ-PN','CTQ-SA', ...
     'RSRI-Tot','RSRI-Soc','RSRI-Fear', ...
     'MSPSS-Tot','MSPSS-Fam','MSPSS-Fr','MSPSS-SO', ...
     'ECR-Anx','ECR-Av', ...
     'BAPQ-Tot','BAPQ-Al','BAPQ-PL','BAPQ-Rig', ...
     'NEO-N','NEO-E','NEO-O','NEO-A','NEO-C', ...
     'TCI-HA','TCI-NS','TCI-RD','TCI-P','TCI-SD','TCI-C','TCI-ST', ...
     'DOSP-RT','DOSP-RP', ...
     'RT-Eth','RT-Fin','RT-Hlt','RT-Rec','RT-Soc', ...
     'RP-Eth','RP-Fin','RP-Hlt','RP-Rec','RP-Soc', ...
     'FTND','Ship-V','Ship-T','Ship-IQ'});

% Build y-axis labels: "SHORT-NAME (η²=0.10)"
ylabels = cell(n_plot, 1);
for i = 1:n_plot
    col = sig_for_plot.score{i};
    if SHORT.isKey(col)
        shortname = SHORT(col);
    else
        shortname = strrep(col, '_', ' ');
    end
    ylabels{i} = sprintf('%s  (eta2=%.2f)', shortname, sig_for_plot.eta2(i));
end

% Scores ranked highest eta² first — flip so highest is at top of chart
ylabels   = flipud(ylabels);
means_plt = flipud(means);

% Cluster colours (consistent across both plots)
cmap = lines(n_clusters);

%% ── 10a. Profile bar plot (no error bars) ────────────────────────────────────
bar_height  = 0.8;
group_width = bar_height / n_clusters;
y_positions = 1:n_plot;

fig_h = max(400, n_plot * 32 + 120);
fig   = figure('Position', [100 100 700 fig_h], 'Visible', 'off');
ax    = axes(fig);
hold(ax, 'on');

bar_handles = gobjects(n_clusters, 1);
for j = 1:n_clusters
    offset   = (j - (n_clusters + 1) / 2) * group_width;
    y_offset = y_positions + offset;
    b = barh(ax, y_offset, means_plt(:, j), group_width * 0.9, ...
        'FaceColor', cmap(j, :), 'EdgeColor', 'none', 'FaceAlpha', 0.88);
    bar_handles(j) = b;
end

xline(ax, 0, 'Color', [0.5 0.5 0.5], 'LineWidth', 0.8, 'LineStyle', '--');
set(ax, 'YTick', y_positions, 'YTickLabel', ylabels, ...
    'FontSize', 9, 'TickLabelInterpreter', 'none');
ylim(ax, [0.5, n_plot + 0.5]);
xlabel(ax, 'Mean Z-score', 'FontSize', 10);
title(ax, sprintf('Discriminating Scores by Cluster  (top %d FDR-significant, ranked by η²)', n_plot), ...
    'FontSize', 11);
box(ax, 'off');

legend_labels = arrayfun(@(c) sprintf('Cluster %d  (n=%d)', c, sum(cluster_vec == c)), ...
    cluster_ids, 'UniformOutput', false);
legend(ax, bar_handles, legend_labels, 'Location', 'southeast', 'FontSize', 8);

exportgraphics(fig, fullfile(output_dir, 'profile_bars.png'), 'Resolution', 150);
close(fig);
fprintf('Saved profile_bars.png\n');

%% ── 10b. Tukey significance matrix ──────────────────────────────────────────
if ~exist('posthoc', 'var') || isempty(posthoc)
    fprintf('No post-hoc results to plot.\n');
else
    % All pairwise cluster combinations
    pairs     = nchoosek(cluster_ids, 2);   % n_pairs x 2
    n_pairs   = size(pairs, 1);
    pair_labels = arrayfun(@(i) sprintf('%d vs %d', pairs(i,1), pairs(i,2)), ...
        (1:n_pairs)', 'UniformOutput', false);

    % Build significance matrix: rows = scores (eta² order), cols = pairs
    % sig_matrix(r,c) = p_tukey for that score x pair combination
    sig_matrix  = ones(n_plot, n_pairs);   % default 1 = not significant
    scores_flip = flipud(sig_for_plot.score);   % match ylabels order

    % Short display labels for the matrix y-axis (no eta² annotation)
    tukey_ylabels = cell(n_plot, 1);
    for i = 1:n_plot
        c = scores_flip{i};
        if SHORT.isKey(c)
            tukey_ylabels{i} = SHORT(c);
        else
            tukey_ylabels{i} = strrep(c, '_', ' ');
        end
    end

    for r = 1:n_plot
        col = scores_flip{r};
        sub = posthoc(strcmp(posthoc.score, col), :);
        for c = 1:n_pairs
            pa = pairs(c, 1);  pb = pairs(c, 2);
            idx = (sub.cluster_A == pa & sub.cluster_B == pb) | ...
                  (sub.cluster_A == pb & sub.cluster_B == pa);
            if any(idx)
                sig_matrix(r, c) = sub.p_tukey(find(idx, 1));
            end
        end
    end

    % Tile colours by significance level
    tile_colors = [0.75 0.75 0.75;   % n.s.       grey
                   0.95 0.77 0.25;   % p < 0.05   yellow
                   0.90 0.49 0.13;   % p < 0.01   orange
                   0.75 0.22 0.17];  % p < 0.001  red

    fig2_h = max(300, n_plot * 36 + 120);
    fig2   = figure('Position', [100 100 560 fig2_h], 'Visible', 'off');
    ax2    = axes(fig2);
    hold(ax2, 'on');

    for r = 1:n_plot
        for c = 1:n_pairs
            p = sig_matrix(r, c);
            if     p < 0.001, tc = tile_colors(4,:);
            elseif p < 0.01,  tc = tile_colors(3,:);
            elseif p < 0.05,  tc = tile_colors(2,:);
            else,              tc = tile_colors(1,:);
            end
            rectangle(ax2, 'Position', [c-0.5, r-0.5, 1, 1], ...
                'FaceColor', tc, 'EdgeColor', 'white', 'LineWidth', 1.2);
            if p < 0.05
                text(ax2, c, r, sprintf('%.3f', p), ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
                    'FontSize', 7, 'Color', 'white', 'FontWeight', 'bold');
            else
                text(ax2, c, r, 'n.s.', ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
                    'FontSize', 6.5, 'Color', [0.55 0.55 0.55]);
            end
        end
    end

    set(ax2, 'XTick', 1:n_pairs, 'XTickLabel', pair_labels, ...
        'YTick', 1:n_plot, 'YTickLabel', tukey_ylabels, ...
        'FontSize', 9, 'TickLabelInterpreter', 'none', ...
        'XAxisLocation', 'top');
    xtickangle(ax2, 40);
    xlim(ax2, [0.5, n_pairs + 0.5]);
    ylim(ax2, [0.5, n_plot + 0.5]);
    title(ax2, 'Tukey HSD Post-hoc Significance  (cluster pairs × scores)', ...
        'FontSize', 11);
    box(ax2, 'off');

    % Legend
    lh(1) = patch(ax2, NaN, NaN, tile_colors(4,:), 'EdgeColor','none');
    lh(2) = patch(ax2, NaN, NaN, tile_colors(3,:), 'EdgeColor','none');
    lh(3) = patch(ax2, NaN, NaN, tile_colors(2,:), 'EdgeColor','none');
    lh(4) = patch(ax2, NaN, NaN, tile_colors(1,:), 'EdgeColor','none');
    legend(ax2, lh, {'p < 0.001','p < 0.01','p < 0.05','n.s.'}, ...
        'Location', 'southoutside', 'Orientation', 'horizontal', 'FontSize', 8);

    exportgraphics(fig2, fullfile(output_dir, 'tukey_matrix.png'), 'Resolution', 150);
    close(fig2);
    fprintf('Saved tukey_matrix.png\n');
end

fprintf('\nDone. Outputs written to: %s\n', output_dir);

end  % function score_anova
