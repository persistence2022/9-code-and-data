function [J,info]=merge_cone(states,v)
if ~iscell(states),states=num2cell(states);end;assert(~isempty(states));m=states{1}.m;C=zeros(1,numel(m));R=cell(numel(states),1);fallback=0;clips=0;
validateattributes(v,{'double'},{'real','finite','numel',2});original=v(:);positive=original;
for k=1:numel(states),assert(isequal(states{k}.m,m));end
if all(original==0)
 J=C;info=struct('Windows',numel(states),'RetainedScalarSamples',numel(states),'RangeVectorWindows',0,'ClippedBarycentricWindows',0,'ClosedJ',C);return;
end
if positive(2)<0||(positive(2)==0&&positive(1)<0),positive=-positive;end
theta=mod(atan2(positive(2),positive(1)),pi);
for k=1:numel(states)
 [c,R{k},~,mode,clipped]=dtarchive.query_cone_kernel(states{k},original,positive,theta);
 C=C+c;fallback=fallback+(mode~=0);clips=clips+clipped;
end
r=vertcat(R{:});J=C+dtarchive.range_cost(r,m);info=struct('Windows',numel(states),'RetainedScalarSamples',numel(r),'RangeVectorWindows',fallback,'ClippedBarycentricWindows',clips,'ClosedJ',C);
end
