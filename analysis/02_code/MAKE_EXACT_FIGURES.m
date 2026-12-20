function output = MAKE_EXACT_FIGURES(which)
if nargin<1,which=[2 3 4 101];end
here=fileparts(mfilename('fullpath'));addpath(here);output=dtplot.exact_figures(which);
end
