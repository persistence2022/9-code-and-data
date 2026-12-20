function MAKE_FIG01(outputDirectory)
here=fileparts(mfilename('fullpath'));
if nargin<1 || isempty(outputDirectory),outputDirectory=fullfile(here,'output');end
addpath(here);
dtplot.workflow(outputDirectory);
end
