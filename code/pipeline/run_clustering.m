function varargout = run_clustering(bma_mat, out_dir, sd_threshold)
% RUN_CLUSTERING  Build generative embedding from BMA output and fit GMM.
%
%   run_clustering()
%   run_clustering(bma_mat)
%   run_clustering(bma_mat, out_dir)
%   run_clustering(bma_mat, out_dir, sd_threshold)
%
% Arguments:
%   bma_mat      — path to GE_unilateral.mat from run_bma
%                  (default: results/group/bma/GE_unilateral.mat)
%   out_dir      — output directory (default: results/gmm/bma_filtered)
%   sd_threshold — drop parameters with SD < threshold before clustering
%                  (default: [] = no parameter filtering)
%
% Steps:
%   1. Load BMA embedding (GE.X)
%   2. Optionally drop parameters with SD < sd_threshold
%   3. Fit GMM for K = 1..K_MAX, select by BIC
%   4. Save results and plots
%
% Outputs:
%   X          — [N x P] embedding used for clustering
%   GMMs       — {K_MAX x 1} fitted gmdistribution objects
%   BIC, AIC   — [K_MAX x 1] information criteria
%   K_opt_BIC  — optimal K by BIC
%
% Saved to out_dir:
%   clustering_results.mat
%   gmm_*.png
%
% See also: run_bma

K_MAX  = 12;
N_REPS = 50;

code_root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(code_root, 'config'), fullfile(code_root, 'utils'));
cfg = project_config();

if nargin < 1 || isempty(bma_mat)
    bma_mat = fullfile(cfg.results_root, 'group', 'bma', 'GE_unilateral.mat');
end
if nargin < 2 || isempty(out_dir)
    out_dir = fullfile(cfg.results_root, 'gmm', 'bma_filtered');
end
if nargin < 3
    sd_threshold = [];
end

if ~exist(out_dir, 'dir'), mkdir(out_dir); end

fprintf('=== GMM Clustering ===\n');
fprintf('  input:        %s\n', bma_mat);
fprintf('  out_dir:      %s\n', out_dir);
if ~isempty(sd_threshold)
    fprintf('  param SD thr: %.3f\n\n', sd_threshold);
else
    fprintf('  param SD thr: none\n\n');
end

%--------------------------------------------------------------------------
% 1. Load BMA embedding
%--------------------------------------------------------------------------
ge = load(bma_mat, 'GE');
GE = ge.GE;

valid    = all(isfinite(GE.X), 2);
X        = GE.X(valid, :);
subjects = GE.subjects(valid);
fprintf('Loaded: %d subjects, %d parameters.\n', size(X,1), size(X,2));

%--------------------------------------------------------------------------
% 2. Parameter filtering (optional)
%--------------------------------------------------------------------------
kept_indices = 1:size(X, 2);
if ~isempty(sd_threshold)
    param_sd     = std(X, 0, 1);
    keep_param   = param_sd > sd_threshold;
    kept_indices = find(keep_param);
    X            = X(:, keep_param);
    fprintf('Parameters kept (SD > %.3f): %d / %d\n', ...
            sd_threshold, numel(kept_indices), numel(keep_param));

    fig = figure('Visible', 'off');
    bar(param_sd, 'FaceColor', [0.3 0.6 0.9]); hold on;
    yline(sd_threshold, 'r--', sprintf('threshold = %.3f', sd_threshold));
    xlabel('Parameter index'); ylabel('SD');
    title('Parameter SD — kept indices highlighted');
    saveas(fig, fullfile(out_dir, 'gmm_param_sd.png')); close(fig);
end
fprintf('Clustering on: %d subjects x %d parameters.\n', size(X,1), size(X,2));

%--------------------------------------------------------------------------
% 3. Fit GMM for K = 1..K_MAX
%--------------------------------------------------------------------------
fprintf('\nFitting GMM (K=1..%d, %d reps)...\n', K_MAX, N_REPS);
rng(42, 'twister');
BIC  = nan(K_MAX, 1);
AIC  = nan(K_MAX, 1);
GMMs = cell(K_MAX, 1);

for k = 1:K_MAX
    try
        opts    = statset('Display', 'off', 'MaxIter', 1000, 'TolFun', 1e-6);
        gm      = fitgmdist(X, k, 'CovarianceType', 'diagonal', ...
                            'Replicates', N_REPS, 'RegularizationValue', 1e-4, ...
                            'Options', opts);
        BIC(k)  = gm.BIC;
        AIC(k)  = gm.AIC;
        GMMs{k} = gm;
        fprintf('  K=%d  BIC=%.1f  AIC=%.1f\n', k, BIC(k), AIC(k));
    catch ME
        warning('run_clustering: GMM failed for K=%d: %s', k, ME.message);
    end
end

[~, K_opt_BIC] = min(BIC);
[~, K_opt_AIC] = min(AIC);
fprintf('\nOptimal K — BIC: %d  AIC: %d\n', K_opt_BIC, K_opt_AIC);

%--------------------------------------------------------------------------
% 4. Plots
%--------------------------------------------------------------------------
fig = figure('Visible', 'off');
plot(1:K_MAX, BIC, 'b-o', 'LineWidth', 1.5); hold on;
plot(1:K_MAX, AIC, 'r-s', 'LineWidth', 1.5);
xline(K_opt_BIC, 'b--', sprintf('K_{BIC}=%d', K_opt_BIC));
xlabel('K'); ylabel('Information criterion');
legend('BIC', 'AIC'); title('GMM model selection'); grid on;
saveas(fig, fullfile(out_dir, 'gmm_model_selection.png')); close(fig);

gm_opt = GMMs{K_opt_BIC};
if ~isempty(gm_opt)
    labels = gm_opt.cluster(X);

    fig = figure('Visible', 'off');
    imagesc(gm_opt.mu); colorbar;
    xticks(1:size(X,2)); xticklabels(kept_indices);
    xlabel('Parameter (original index)'); ylabel('Cluster');
    title(sprintf('Cluster means (K=%d)', K_opt_BIC));
    saveas(fig, fullfile(out_dir, sprintf('gmm_K%d_cluster_means.png', K_opt_BIC))); close(fig);

    [~, score] = pca(X);
    fig = figure('Visible', 'off');
    gscatter(score(:,1), score(:,2), labels);
    xlabel('PC1'); ylabel('PC2');
    title(sprintf('GMM clusters in PCA space (K=%d)', K_opt_BIC));
    saveas(fig, fullfile(out_dir, sprintf('gmm_K%d_pca.png', K_opt_BIC))); close(fig);

    sil = silhouette(X, labels);
    fprintf('Mean silhouette (K=%d): %.3f\n', K_opt_BIC, mean(sil));

    fig = figure('Visible', 'off');
    silhouette(X, labels);
    title(sprintf('Silhouette (K=%d, mean=%.3f)', K_opt_BIC, mean(sil)));
    saveas(fig, fullfile(out_dir, 'gmm_silhouette.png')); close(fig);
end

%--------------------------------------------------------------------------
% 5. Save
%--------------------------------------------------------------------------
save(fullfile(out_dir, 'clustering_results.mat'), ...
     'X', 'subjects', 'kept_indices', 'sd_threshold', ...
     'GMMs', 'BIC', 'AIC', 'K_opt_BIC', 'K_opt_AIC', '-v7.3');
fprintf('\nSaved: %s\n', fullfile(out_dir, 'clustering_results.mat'));

if nargout >= 1, varargout{1} = X;            end
if nargout >= 2, varargout{2} = GMMs;         end
if nargout >= 3, varargout{3} = BIC;          end
if nargout >= 4, varargout{4} = AIC;          end
if nargout >= 5, varargout{5} = K_opt_BIC;    end
if nargout >= 6, varargout{6} = kept_indices; end

end
