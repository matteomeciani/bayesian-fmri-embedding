function onsets = parse_emotion_onsets(subject_id)
% PARSE_EMOTION_ONSETS  Extract AN and FE onset times from the events TSV.
%
%   onsets = parse_emotion_onsets('sub-NDARINVAG023WG3')
%
% The events TSV uses trial_type = 'face' for all face trials (emotional and
% scrambled).  Emotion identity is encoded in the stimulus filename column
% stimLeft:  e.g. '09F_AN_O.jpg' = angry, '26M_FE_O.jpg' = fearful.
% Scrambled controls match patterns like FAZ_*, FFZ_*, MAZ_*, etc.
%
% Returns a struct with fields:
%   all_faces_onsets    — onset times (s) for AN + FE trials combined
%   all_faces_durations — matching durations
%   AN_onsets           — onset times for angry-face trials only
%   AN_durations
%   FE_onsets           — onset times for fearful-face trials only
%   FE_durations
%
% These are used to build the DCM U (input) matrix for the model-comparison
% architectures (bilateral, unilateral, ofc_emsplit).

dirs = get_subject_dirs(subject_id);

events_file = spm_select('FPList', dirs.data_func, ...
    '^sub-.*_task-hammerAP_run-01_events\.tsv$');
if isempty(events_file)
    error('parse_emotion_onsets: events TSV not found in %s.', dirs.data_func);
end

opts = detectImportOptions(strtrim(events_file), 'FileType', 'text', 'Delimiter', '\t');
opts.VariableNamingRule = 'preserve';
events = readtable(strtrim(events_file), opts);

face_rows = strcmp(events.trial_type, 'face');

% Identify emotion from the stimulus filename in the stimLeft column.
% Real emotional faces: contain the pattern  _AN_  or  _FE_
% Scrambled controls:   e.g. FAZ_*, FFZ_*, MAZ_*, MFZ_*, MAX_*, FAX_*, FFX_*
% (they never contain _AN_ or _FE_).

stim_names = events.stimLeft;

an_mask = face_rows & ~cellfun(@isempty, regexp(stim_names, '_AN_', 'once'));
fe_mask = face_rows & ~cellfun(@isempty, regexp(stim_names, '_FE_', 'once'));

if ~any(an_mask)
    warning('parse_emotion_onsets: no AN trials found for %s.', subject_id);
end
if ~any(fe_mask)
    warning('parse_emotion_onsets: no FE trials found for %s.', subject_id);
end

all_mask = an_mask | fe_mask;

onsets.all_faces_onsets    = events.onset(all_mask);
onsets.all_faces_durations = events.duration(all_mask);
onsets.AN_onsets           = events.onset(an_mask);
onsets.AN_durations        = events.duration(an_mask);
onsets.FE_onsets           = events.onset(fe_mask);
onsets.FE_durations        = events.duration(fe_mask);

end
