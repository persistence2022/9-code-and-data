function [J,info]=merge_cone(states,v)
if ~iscell(states),states=num2cell(states);end;assert(~isempty(states));m=states{1}.m;C=zeros(1,numel(m));R=cell(numel(states),1);fallback=0;clips=0;
for k=1:numel(states),assert(isequal(states{k}.m,m));[c,R{k},z]=dtbaseline.query_cone(states{k},v);C=C+c;fallback=fallback+z.UsedRangeVectors;clips=clips+z.ClippedBarycentric;end
r=vertcat(R{:});J=C+dtbaseline.range_cost(r,m);info=struct('Windows',numel(states),'RetainedScalarSamples',numel(r),'RangeVectorWindows',fallback,'ClippedBarycentricWindows',clips,'ClosedJ',C);
end
