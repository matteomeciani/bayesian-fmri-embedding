function cluster_visualization(data_path, ~, output_dir)
%% cluster_visualization  Visualize GMM cluster assignments vs clinical/demographic variables
%
% USAGE
%   cluster_visualization(data_path, results_path, output_dir)
%
% INPUTS
%   data_path    – folder containing demos.tsv
%                  (read directly from <data_path>/demos.tsv)
%   ~            – unused; accepted for API consistency with cluster_assignment

%   output_dir   – directory where figure files (.fig + .png) will be saved
%                  (created automatically if it does not exist)
%
% DESCRIPTION
%   Visualizes GMM cluster assignments against clinical and demographic
%   variables from phenotype/demos.tsv.
%
%   Requires cluster_assignment to have been run first so that demos.tsv
%   contains the cluster_k6 and cluster_filtered_k5 columns.

%% Validate inputs
if nargin < 3
    error('cluster_visualization requires three arguments: data_path, <unused>, output_dir');
end

%% Paths
demos_path = fullfile(data_path, 'demos.tsv');
if ~exist(output_dir, 'dir'), mkdir(output_dir); end

%% Read demos.tsv
% demos.tsv is comma-separated with a 2-row header:
%   Line 1: NDA metadata row  ("demos,1,,,...")
%   Line 2: column names
%   Lines 3+: data
opts                   = detectImportOptions(demos_path, 'FileType', 'delimitedtext', 'Delimiter', ',');
opts.DataLines         = [3 Inf];
opts.VariableNamesLine = 2;
opts.ExtraColumnsRule  = 'ignore';
T                      = readtable(demos_path, opts);

% Replace 999 sentinel with NaN in continuous columns
for col = {'Age', 'interview_age', 'grade_completed'}
    c = col{1};
    if ismember(c, T.Properties.VariableNames) && isnumeric(T.(c))
        T.(c)(T.(c) == 999) = NaN;
    end
end

K   = 5;
kcol = 'cluster_filtered_k5';
pal  = lines(K);

%% ---- Categorical variables: normalised stacked bar -------------------------
cat_vars   = {'Primary_Dx',  'Group',  'sex',   'Active_Psychosis',  'meds_yes_no',  'psych_meds'};
cat_labels = {'Primary Dx',  'Group',  'Sex',   'Active Psychosis',  'Medications',  'Psych Meds'};

for v = 1:numel(cat_vars)
    col = cat_vars{v};
    if ~ismember(col, T.Properties.VariableNames), continue; end
    if ~ismember(kcol, T.Properties.VariableNames), continue; end

    rows    = ~isnan(T.(kcol));
    vals    = T.(col)(rows);
    klabels = T.(kcol)(rows);

    % Recode 999 / empty strings to 'N/A'
    if iscell(vals)
        vals = strtrim(vals);
        vals(cellfun(@(x) strcmp(x,'999') || isempty(x), vals)) = {'N/A'};
    elseif isnumeric(vals)
        vals(vals == 999) = NaN;
    end

    % ── Primary_Dx: collapse into major diagnostic categories ────────────────
    if strcmp(col, 'Primary_Dx') && iscell(vals)
        dx_map = {
            % Raw value (lowercase for matching)    Category
            'mdd',                                  'MDD / Depression';
            'past mdd',                             'MDD / Depression';
            'past mdd (due to sud)',                'MDD / Depression';
            'depression nos',                       'MDD / Depression';
            'dysthymia',                            'MDD / Depression';
            'past dysthymia',                       'MDD / Depression';
            'pmdd',                                 'MDD / Depression';
            'mdd (w/ mild anxious distress, melancholic features)', 'MDD / Depression';
            'bp1',                                  'Bipolar';
            'bpi',                                  'Bipolar';
            'bpii',                                 'Bipolar';
            'bp2',                                  'Bipolar';
            'cyclothymia',                          'Bipolar';
            'gad',                                  'Anxiety';
            'past gad',                             'Anxiety';
            'social anxiety',                       'Anxiety';
            'anxiety nos',                          'Anxiety';
            'panic disorder',                       'Anxiety';
            'ocd',                                  'Anxiety';
            'past ocd',                             'Anxiety';
            'specific phobia',                      'Anxiety';
            'past agoraphobia with panic disorder', 'Anxiety';
            'ptsd',                                 'PTSD';
            'past ptsd',                            'PTSD';
            'sz',                                   'Psychosis';
            'sza',                                  'Psychosis';
            'sz (ruleout sza)',                     'Psychosis';
            'sz or sza',                            'Psychosis';
            'adhd',                                 'ADHD';
            'mild adhd',                            'ADHD';
            'past mild aud',                        'SUD';
            'moderate aud',                         'SUD';
            'past moderate aud',                    'SUD';
            'severe aud',                           'SUD';
            'past aud',                             'SUD';
            'mild cud',                             'SUD';
            'moderate cud',                         'SUD';
            'past severe cud',                      'SUD';
            'present polysub use (er)',              'SUD';
            'binge eating disorder',                'Other';
            'past unspec ed',                       'Other';
            'n/a',                                  'None';
        };
        recoded = vals;
        for d = 1:size(dx_map, 1)
            mask = strcmpi(recoded, dx_map{d,1});
            recoded(mask) = {dx_map{d,2}};
        end
        % Anything not matched stays as-is but gets collapsed to 'Other'
        known = [dx_map(:,2); {'None'}];
        unmatched = ~ismember(recoded, known);
        recoded(unmatched) = {'Other'};
        vals = recoded;
    end

    ucat  = unique(vals);
    n_cat = numel(ucat);
    mat   = zeros(K, n_cat);

    for k = 1:K
        mask = (klabels == k);
        sub  = vals(mask);
        for c2 = 1:n_cat
            if iscell(sub)
                mat(k,c2) = sum(strcmp(sub, ucat{c2}));
            else
                mat(k,c2) = sum(sub == ucat(c2), 'omitnan');
            end
        end
    end

    pct  = 100 * mat ./ (sum(mat, 2) + eps);

    % Fixed colours for Primary_Dx categories; random for others
    if strcmp(col, 'Primary_Dx')
        dx_colors = containers.Map(...
            {'MDD / Depression','Bipolar','Anxiety','PTSD','Psychosis','ADHD','SUD','Other','None'}, ...
            {[0.20 0.45 0.75], [0.90 0.55 0.15], [0.35 0.70 0.35], ...
             [0.75 0.25 0.25], [0.55 0.25 0.65], [0.95 0.80 0.20], ...
             [0.45 0.75 0.80], [0.65 0.65 0.65], [0.90 0.90 0.90]});
        cpal = zeros(n_cat, 3);
        for c2 = 1:n_cat
            if dx_colors.isKey(ucat{c2})
                cpal(c2,:) = dx_colors(ucat{c2});
            else
                cpal(c2,:) = [0.5 0.5 0.5];
            end
        end
    else
        cpal = lines(n_cat);
    end

    fig = figure('Visible', 'off', 'Position', [100 100 620 420]);
    ax  = axes(fig);
    b   = bar(ax, 1:K, pct, 'stacked', 'FaceColor', 'flat');
    for c2 = 1:n_cat, b(c2).CData = cpal(c2,:); end

    xlabel(ax, 'Cluster'); ylabel(ax, '% of cluster');
    title(ax, cat_labels{v}, 'FontWeight', 'bold');
    xticks(ax, 1:K); xlim(ax, [0.5 K+0.5]); ylim(ax, [0 105]);
    if iscell(ucat)
        legend(ax, ucat, 'Location', 'northeastoutside', 'FontSize', 7);
    else
        legend(ax, arrayfun(@num2str, ucat, 'UniformOutput', false), ...
               'Location', 'northeastoutside', 'FontSize', 7);
    end
    box(ax, 'off');

    fname = fullfile(output_dir, col);
    savefig(fig, [fname '.fig']);
    exportgraphics(fig, [fname '.png'], 'Resolution', 150);
    close(fig);
    fprintf('Saved: %s\n', col);
end

%% ---- Continuous variables: boxplot per cluster -----------------------------
cont_vars   = {'Age',         'grade_completed'};
cont_labels = {'Age (years)', 'Education (grade completed)'};

for v = 1:numel(cont_vars)
    col = cont_vars{v};
    if ~ismember(col, T.Properties.VariableNames), continue; end
    if ~ismember(kcol, T.Properties.VariableNames), continue; end

    rows  = ~isnan(T.(kcol));
    vals  = T.(col)(rows);
    klabs = T.(kcol)(rows);
    if isnumeric(vals), vals(vals == 999) = NaN; end

    valid = ~isnan(vals);

    fig = figure('Visible', 'off', 'Position', [100 100 520 380]);
    ax  = axes(fig);
    boxplot(ax, vals(valid), klabs(valid), ...
            'Colors', pal, 'Symbol', 'o', 'Widths', 0.5);
    xlabel(ax, 'Cluster'); ylabel(ax, cont_labels{v});
    title(ax, cont_labels{v}, 'FontWeight', 'bold');
    xticks(ax, 1:K);
    box(ax, 'off');

    fname = fullfile(output_dir, col);
    savefig(fig, [fname '.fig']);
    exportgraphics(fig, [fname '.png'], 'Resolution', 150);
    close(fig);
    fprintf('Saved: %s\n', col);
end

fprintf('\nAll figures saved to: %s\n', output_dir);

end  % function cluster_visualization
