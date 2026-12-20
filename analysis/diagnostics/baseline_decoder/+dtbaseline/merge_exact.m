function [J,info] = merge_exact(states,v)
if ~iscell(states),states=num2cell(states);end
assert(~isempty(states));m=states{1}.m;C=zeros(1,numel(m));R=cell(numel(states),1);guard=0;boundary=0;near=0;
for k=1:numel(states)
 assert(isequal(states{k}.m,m),'Exponent dictionaries differ.');
 [c,R{k},i]=dtbaseline.query_exact(states{k},v);C=C+c;guard=guard+i.UsedGuard;boundary=boundary+i.Boundary;near=near+i.NearBoundary;
end
r=vertcat(R{:});J=C+dtbaseline.range_cost(r,m);
info=struct('Windows',numel(states),'RetainedScalarSamples',numel(r),'GuardWindows',guard,'BoundaryWindows',boundary,'NearBoundaryWindows',near,'ClosedJ',C);
end
