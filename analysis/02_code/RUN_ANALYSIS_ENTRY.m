function RUN_ANALYSIS_ENTRY(mode,varargin)
if nargin<1,mode='smoke';end
RUN_ANALYSIS(mode,varargin{:});
end
