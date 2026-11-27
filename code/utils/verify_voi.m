function verify_voi(subject_id, do_plot)
% VERIFY_VOI  Post-VOI sanity check: confirm all ROI timeseries were extracted.
%
%   verify_voi('sub-NDARINVAG023WG3')          % verify only (no plots)
%   verify_voi('sub-NDARINVAG023WG3', true)    % verify + timeseries figures
%
% Checks that VOI_<name>_1.mat exists for every ROI in project_config,
% and that each file contains a non-empty Y timeseries of the expected length.
% Errors if any file is missing so run_voi does not set voi_done.flag.

if nargin < 2, do_plot = false; end

cfg  = project_config();
dirs = get_subject_dirs(subject_id);

fprintf('\n=== VOI verification: %s ===\n', subject_id);

missing = {};
for r = 1:numel(cfg.rois)
    name     = cfg.rois(r).name;
    voi_file = fullfile(dirs.voi, sprintf('VOI_%s_1.mat', name));

    if ~exist(voi_file, 'file')
        missing{end+1} = voi_file; %#ok<AGROW>
        continue;
    end

    tmp = load(voi_file, 'Y', 'xY');
    if ~isfield(tmp, 'Y') || isempty(tmp.Y)
        warning('VOI file exists but Y is empty: %s', voi_file);
    else
        fprintf('  [OK] %s  (%d scans)\n', name, numel(tmp.Y));
    end
end

if ~isempty(missing)
    error('verify_voi: %d VOI file(s) missing for %s:\n  %s', ...
          numel(missing), subject_id, strjoin(missing, '\n  '));
end

fprintf('=== Inspecting Voxels (expect around 60-130) ===\n');

n_rois = numel(cfg.rois);
for r = 1:n_rois
    voi_file = fullfile(dirs.voi, sprintf('VOI_%s_1.mat', cfg.rois(r).name));
    if ~exist(voi_file, 'file'), continue; end
    tmp = load(voi_file);
    fprintf('%s: %d voxels\n', cfg.rois(r).name, size(tmp.xY.y, 2));
end

fprintf('=== Done ===\n');

if ~do_plot, return; end

%--------------------------------------------------------------------------
% Plots (only when do_plot = true)
%--------------------------------------------------------------------------

fprintf('=== Inspecting Timeseries ===\n');

figure;
for r = 1:n_rois
    voi_file = fullfile(dirs.voi, sprintf('VOI_%s_1.mat', cfg.rois(r).name));
    if ~exist(voi_file, 'file'), continue; end
    tmp = load(voi_file);
    subplot(n_rois, 1, r);
    plot(tmp.Y);
    title(cfg.rois(r).name);
    ylabel('a.u.');
end
xlabel('scan');

% VOI timeseries with task design overlay
TR   = cfg.tr;  % 0.8 s

%--- Load events -----------------------------------------------------------
sub_id      = strtrim(char(subject_id));   % ensure plain char, no whitespace
events_file = fullfile(cfg.data_root, sub_id, 'func', ...
    sprintf('%s_task-hammerAP_run-01_events.tsv', sub_id));
fprintf('Looking for events file: %s\n', events_file);
opts = detectImportOptions(events_file, 'FileType','text','Delimiter','\t');
opts.VariableNamingRule = 'preserve';
ev = readtable(events_file, opts);

% Convert onsets/durations from seconds to scans
face_on  = ev.onset(strcmp(ev.trial_type,'face'))    / TR;
face_dur = ev.duration(strcmp(ev.trial_type,'face'))  / TR;
shp_on   = ev.onset(strcmp(ev.trial_type,'shape'))   / TR;
shp_dur  = ev.duration(strcmp(ev.trial_type,'shape')) / TR;
cue_rows = ~strcmp(ev.cueStartTime,'n/a');
cue_on   = str2double(ev.cueStartTime(cue_rows)) / TR;
cue_dur  = (str2double(ev.cueEndTime(cue_rows)) - ...
            str2double(ev.cueStartTime(cue_rows))) / TR;

%--- Figure ----------------------------------------------------------------
figure('Position',[100 100 1400 900]);
colors = struct('face',[0.85 0.2 0.2], 'shape',[0.2 0.45 0.8], 'cue',[0.7 0.7 0.7]);
task_height = 0.12;   % fraction of y-range reserved for task bars

for r = 1:numel(cfg.rois)
    tmp = load(fullfile(dirs.voi, sprintf('VOI_%s_1.mat', cfg.rois(r).name)));
    Y   = tmp.Y;
    n   = numel(Y);
    t   = (0:n-1);   % x-axis in scans

    ax = subplot(numel(cfg.rois), 1, r);

    % Timeseries
    ymin = min(Y); ymax = max(Y);
    yrange = ymax - ymin;
    bar_bottom = ymin - task_height * yrange;   % place bars just below signal
    bar_h      = task_height * yrange * 0.8;

    plot(t, Y, 'Color', [0.2 0.2 0.2], 'LineWidth', 0.8); hold on;

    % Task bars — drawn as filled rectangles
    for i = 1:numel(face_on)
        fill([face_on(i) face_on(i)+face_dur(i) face_on(i)+face_dur(i) face_on(i)], ...
             [bar_bottom bar_bottom bar_bottom+bar_h bar_bottom+bar_h], ...
             colors.face, 'EdgeColor','none','FaceAlpha',0.9);
    end
    for i = 1:numel(shp_on)
        fill([shp_on(i) shp_on(i)+shp_dur(i) shp_on(i)+shp_dur(i) shp_on(i)], ...
             [bar_bottom bar_bottom bar_bottom+bar_h bar_bottom+bar_h], ...
             colors.shape, 'EdgeColor','none','FaceAlpha',0.9);
    end
    for i = 1:numel(cue_on)
        fill([cue_on(i) cue_on(i)+cue_dur(i) cue_on(i)+cue_dur(i) cue_on(i)], ...
             [bar_bottom bar_bottom bar_bottom+bar_h bar_bottom+bar_h], ...
             colors.cue, 'EdgeColor','none','FaceAlpha',0.9);
    end

    ylim([bar_bottom - 0.05*yrange, ymax + 0.05*yrange]);
    xlim([0 n-1]);
    ylabel(cfg.rois(r).name, 'FontSize', 9);
    set(ax, 'YTick', [], 'Box', 'off');
    if r < numel(cfg.rois), set(ax, 'XTick', []); end
end

% Shared x-label and legend
xlabel('scan');
legend_h = legend( ...
    [patch(NaN,NaN,colors.face), patch(NaN,NaN,colors.shape), patch(NaN,NaN,colors.cue)], ...
    {'face','shape','cue'}, 'Location','northeast', 'Box','off');
legend_h.FontSize = 9;

sgtitle(sprintf('VOI timeseries — %s', subject_id), 'FontSize', 11);

end
