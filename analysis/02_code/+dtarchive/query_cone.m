function [closed,residual,info]=query_cone(s,v)
validateattributes(v,{'double'},{'real','finite','numel',2});v=v(:);orig=v;m=s.m;
info=struct('StateIndex',0,'UsedRangeVectors',false,'Mode',0,'ClippedBarycentric',false);
if all(v==0),closed=zeros(1,numel(m));residual=0;return;end
if v(2)<0||(v(2)==0&&v(1)<0),v=-v;end
theta=mod(atan2(v(2),v(1)),pi);
[closed,residual,k,mode,clipped]=dtarchive.query_cone_kernel(s,orig,v,theta);
info.StateIndex=k;info.Mode=mode;info.UsedRangeVectors=mode~=0;info.ClippedBarycentric=clipped;
end
