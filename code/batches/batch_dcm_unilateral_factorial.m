function DCM = batch_dcm_unilateral_factorial(subject_id, model_idx, voi_dir)
if nargin < 3, voi_dir = []; end
cfg = project_config();
DCM = batch_dcm(subject_id, 'unilateral', true, voi_dir, cfg.dcm_uni_models(model_idx).b);
end
