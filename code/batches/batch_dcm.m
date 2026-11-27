function DCM = batch_dcm(subject_id, arch, modulated, voi_dir, b_emo)
cfg = project_config();
roi_names = cfg.(['dcm_' arch '_roi_names']);
if nargin < 5, b_emo = cfg.(['dcm_' arch '_b_emo']); end
dirs = get_subject_dirs(subject_id);
if ~isempty(voi_dir), dirs.voi = voi_dir; end

n_nodes = numel(roi_names);   % 3

%--------------------------------------------------------------------------
% Load VOI timeseries
%--------------------------------------------------------------------------
Y_data = [];
xY_all = cell(1, n_nodes);

for i = 1:n_nodes
    roi_name = roi_names{i};
    voi_file = fullfile(dirs.voi, sprintf('VOI_%s_1.mat', roi_name));
    for attempt = 1:3
        if exist(voi_file, 'file'), break; end
        pause(10);
    end
    if ~exist(voi_file, 'file')
        error('batch_dcm: VOI not found: %s\nRun run_voi(''%s'') first.', ...
              voi_file, subject_id);
    end
    tmp = load(voi_file, 'Y', 'xY');
    if isempty(Y_data)
        Y_data = zeros(numel(tmp.Y), n_nodes);
    end
    Y_data(:, i) = tmp.Y;
    xY_all{i}    = tmp.xY;
end

n_scans = size(Y_data, 1);

%--------------------------------------------------------------------------
% Build Y
%--------------------------------------------------------------------------
DCM.Y.y    = Y_data;
DCM.Y.dt   = cfg.tr;
DCM.Y.X0   = xY_all{1}.X0;
DCM.Y.name = roi_names;

%--------------------------------------------------------------------------
% Build U
%--------------------------------------------------------------------------
spm_file = fullfile(dirs.glm, 'SPM.mat');
if ~exist(spm_file, 'file')
    error('batch_dcm: SPM.mat not found at %s.', spm_file);
end
tmp = load(spm_file, 'SPM');
SPM = tmp.SPM;

dt_micro = SPM.xBF.dt;
n_bins   = size(SPM.Sess(1).U(1).u, 1);

em = parse_emotion_onsets(subject_id);

ons2u = @(ons, dur) onsets_to_boxcar(ons, dur, dt_micro, n_bins);

all_faces_u = ons2u(em.all_faces_onsets, em.all_faces_durations);

if modulated
    an_u = ons2u(em.AN_onsets, em.AN_durations);
    fe_u = ons2u(em.FE_onsets, em.FE_durations);
    DCM.U.u    = [all_faces_u, an_u, fe_u];
    DCM.U.name = {'all_faces', 'AN', 'FE'};
else
    DCM.U.u    = all_faces_u;
    DCM.U.name = {'all_faces'};
end
DCM.U.dt = dt_micro;

%--------------------------------------------------------------------------
% A, B, C, D matrices
%--------------------------------------------------------------------------
DCM.a = cfg.(['dcm_' arch '_a']);

n_inputs = size(DCM.U.u, 2);

if modulated
    b_zero = zeros(n_nodes, n_nodes);
    DCM.b  = cat(3, b_zero, b_emo, b_emo);
else
    DCM.b = zeros(n_nodes, n_nodes, 1);
end

c_drive = cfg.(['dcm_' arch '_c']);                       % [3 x 1]
DCM.c   = [c_drive, zeros(n_nodes, n_inputs - 1)];    % [3 x n_inputs]
DCM.d = zeros(n_nodes, n_nodes, 0);

%--------------------------------------------------------------------------
% Dimensions, timing, options
%--------------------------------------------------------------------------
DCM.n      = n_nodes;
DCM.v      = n_scans;
DCM.TE     = cfg.dcm_te;
DCM.delays = repmat(cfg.tr / 2, 1, n_nodes);

DCM.options.nonlinear  = 0;
DCM.options.two_state  = 0;
DCM.options.stochastic = 0;
DCM.options.centre     = 0;
DCM.options.maxnodes   = 8;

DCM.M.nograph = 1;

end


% -------------------------------------------------------------------------
function u = onsets_to_boxcar(onsets, durations, dt, n_bins)
u = zeros(n_bins, 1);
for k = 1:numel(onsets)
    bin_start = max(1, round(onsets(k) / dt) + 1);
    bin_end   = min(n_bins, round((onsets(k) + durations(k)) / dt));
    if bin_start <= bin_end
        u(bin_start:bin_end) = 1;
    end
end
end
