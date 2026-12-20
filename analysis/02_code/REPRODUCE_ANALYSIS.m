function REPRODUCE_ANALYSIS(mode)
if nargin<1,mode='smoke';end
code=fileparts(mfilename('fullpath'));stage=fileparts(code);addpath(code,fullfile(code,'vendor'));
switch lower(mode)
 case {'smoke','formal'},RUN_ANALYSIS_ENTRY(mode);
 case 'exact',RUN_EXACT_STUDY(struct('AdditionalManifest',fullfile(stage,'00_data','external_manifest_portable.csv'),'Resume',true));
 case 'gaps',RUN_GAP_SENSITIVITY;
 case 'grid',RUN_GRID_SENSITIVITY;
 case 'mechanism',RUN_ERROR_CHAIN;
 case 'shared',RUN_SHARED_ENDPOINT_CONTROL;
 case 'scale',RUN_SCALE_MECHANISM;
 case 'decisions',MAKE_DECISION_FIGURE;
 case 'figures'
  dtplot.whole_figures(stage);dtplot.gap_figures;MAKE_EXACT_FIGURES;MAKE_FIG01;MAKE_GRID_SENSITIVITY_FIGURE;MAKE_ERROR_CHAIN_FIGURE;MAKE_SHARED_ENDPOINT_FIGURE;MAKE_NUMERICAL_STRESS_FIGURE;MAKE_SCALE_MECHANISM_FIGURE;MAKE_DECISION_FIGURE;
 otherwise,error('Use smoke, formal, exact, gaps, grid, mechanism, shared, scale, decisions or figures. See README.md for execution modes and reproduction instructions.');
end
end
