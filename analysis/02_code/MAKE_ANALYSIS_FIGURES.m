function MAKE_ANALYSIS_FIGURES
code=fileparts(mfilename('fullpath'));addpath(code);stage=fileparts(code);
dtplot.whole_figures(stage);
if exist('dtplot.workflow','file'),dtplot.workflow;end
end
