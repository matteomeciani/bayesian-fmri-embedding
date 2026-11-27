function DCM = batch_dcm_ofc_emsplit(subject_id, modulated, voi_dir)
if nargin < 2, modulated = true; end
if nargin < 3, voi_dir = []; end
DCM = batch_dcm(subject_id, 'ofc', modulated, voi_dir);
end
