function cluster_assignment(data_path, results_path, output_dir, filtered_results_path)
%% cluster_assignment  Assign GMM cluster labels and write them to demos.tsv
%
% USAGE
%   cluster_assignment(data_path, results_path, output_dir)
%   cluster_assignment(data_path, results_path, output_dir, filtered_results_path)
%
% INPUTS
%   data_path             – folder containing demos.tsv  (e.g. project-8/data)
%   results_path          – unused; accepted for API consistency
%   output_dir            – directory for any outputs (created if absent)
%   filtered_results_path – unused; accepted for API consistency
%
% DESCRIPTION
%   Reads cluster assignments from docs/participants.tsv (tab-separated,
%   single header row; columns participant_id, cluster_k6, cluster_filtered_k5).
%   Strips any existing cluster columns from demos.tsv, then appends:
%     cluster_k6          – K=6 AIC-optimal assignments
%     cluster_filtered_k5 – K=5 BIC-optimal assignments (filtered subjects)
%
%   Subject ID mapping:
%     demos.tsv       subjectkey: NDAR_INVxxxxxxx
%     participants.tsv participant_id: sub-NDARINVxxxxxxx
%   Conversion: remove underscore, prepend 'sub-'.

%% Validate inputs
if nargin < 3
    error('cluster_assignment requires at least three arguments.');
end

%% Paths
demos_path        = fullfile(data_path, 'demos.tsv');
participants_path = fullfile(data_path, '..', 'docs', 'participants.tsv');

if ~isempty(output_dir) && ~exist(output_dir, 'dir')
    mkdir(output_dir);
end

if ~exist(participants_path, 'file')
    error('participants.tsv not found at: %s', participants_path);
end

%% --- Read cluster assignments from participants.tsv ---
% Tab-separated, single header row, columns include:
%   participant_id  (sub-NDARINVxxxxxxx)
%   cluster_k6
%   cluster_filtered_k5

pt_opts                   = detectImportOptions(participants_path, 'FileType', 'delimitedtext', 'Delimiter', '\t');
pt_opts.DataLines         = [2 Inf];
pt_opts.VariableNamesLine = 1;
PT                        = readtable(participants_path, pt_opts);

% Build lookup maps: sub-NDARINVxxxxxxx → cluster value
ids_pt = PT.participant_id;
if ~iscell(ids_pt), ids_pt = cellstr(ids_pt); end

has_k6 = ismember('cluster_k6',          PT.Properties.VariableNames);
has_k5 = ismember('cluster_filtered_k5', PT.Properties.VariableNames);

if ~has_k6 || ~has_k5
    error('participants.tsv is missing cluster_k6 or cluster_filtered_k5 columns.');
end

vals_k6 = PT.cluster_k6;
vals_k5 = PT.cluster_filtered_k5;

K6 = max(vals_k6(~isnan(vals_k6)));
K5 = max(vals_k5(~isnan(vals_k5)));

fprintf('Cluster sizes from participants.tsv:\n');
fprintf('  K=6 assignments:\n');
for k = 1:K6
    fprintf('    Cluster %d: %d subjects\n', k, sum(vals_k6 == k));
end


fprintf('  K=5 (filtered) assignments:\n');

for k = 1:K5
    fprintf('    Cluster %d: %d subjects\n', k, sum(vals_k5 == k));
end


%% --- Read demos.tsv ---
% demos.tsv is comma-separated with a 2-row header:
%   Line 1: NDA metadata row ("demos,1,,,...")
%   Line 2: column names ("subjectkey,src_subject_id,...")
%   Lines 3+: data


fid       = fopen(demos_path, 'r');
raw_lines = {};
tline     = fgetl(fid);
while ischar(tline)
    raw_lines{end+1} = tline; %#ok<AGROW>
    tline = fgetl(fid);
end
fclose(fid);

metadata_line = raw_lines{1};    % NDA metadata row — preserve unchanged
header_line   = raw_lines{2};    % column names
data_lines    = raw_lines(3:end);
n_rows        = numel(data_lines);

%% --- Strip any existing cluster columns ---
CLUSTER_COLS = {'cluster_k6', 'cluster_filtered_k5'};

header_fields = strsplit(header_line, ',');
strip_idx     = find(ismember(header_fields, CLUSTER_COLS));
n_strip       = numel(strip_idx);

header_fields(strip_idx) = [];
clean_header = strjoin(header_fields, ',');

if n_strip > 0
    strip_pat  = ['(,[^,]*){' num2str(n_strip) '}$'];
    data_lines = regexprep(data_lines, strip_pat, '');
end

%% --- Match demos subjects to participants.tsv and build cluster columns ---
% Convert demos format  NDAR_INVxxxxxxx  →  sub-NDARINVxxxxxxx

col6 = nan(n_rows, 1);
col5 = nan(n_rows, 1);

for i = 1:n_rows
    parts      = strsplit(data_lines{i}, ',');
    subj_demos = strtrim(parts{1});                          % NDAR_INVxxxxxxx
    subj_pt    = ['sub-' strrep(subj_demos, '_', '')];      % sub-NDARINVxxxxxxx

    idx = find(strcmp(ids_pt, subj_pt), 1);
    if ~isempty(idx)
        if ~isnan(vals_k6(idx)), col6(i) = vals_k6(idx); end
        if ~isnan(vals_k5(idx)), col5(i) = vals_k5(idx); end
    end
end

fprintf('\nMatched  cluster_k6:          %d / %d rows\n', sum(~isnan(col6)), n_rows);
fprintf('Matched  cluster_filtered_k5: %d / %d rows\n', sum(~isnan(col5)), n_rows);

%% --- Write updated demos.tsv ---
fid = fopen(demos_path, 'w');

% Row 1: NDA metadata (unchanged)
fprintf(fid, '%s\n', metadata_line);

% Row 2: column names with two cluster columns appended
fprintf(fid, '%s,cluster_k6,cluster_filtered_k5\n', clean_header);

% Data rows
for i = 1:n_rows
    v6 = ''; if ~isnan(col6(i)), v6 = num2str(col6(i)); end
    v5 = ''; if ~isnan(col5(i)), v5 = num2str(col5(i)); end
    fprintf(fid, '%s,%s,%s\n', data_lines{i}, v6, v5);
end
fclose(fid);


fprintf('Wrote demos.tsv with updated cluster columns.\n');
fprintf('Run cluster_visualization next.\n');

end  % function cluster_assignment
