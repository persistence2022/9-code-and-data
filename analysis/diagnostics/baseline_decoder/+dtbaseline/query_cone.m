function [closed,residual,info]=query_cone(s,v)
validateattributes(v,{'double'},{'real','finite','numel',2});v=v(:);orig=v;m=s.m;E=numel(s.Modes);
info=struct('StateIndex',0,'UsedRangeVectors',false,'Mode',0,'ClippedBarycentric',false);
if all(v==0),closed=zeros(1,numel(m));residual=0;return;end
if v(2)<0||(v(2)==0&&v(1)<0),v=-v;end
theta=mod(atan2(v(2),v(1)),pi);k=find(s.Angles(1:end-1)<=theta,1,'last');if isempty(k),k=1;end;k=min(k,E);info.StateIndex=k;info.Mode=double(s.Modes(k));
closed=zeros(1,numel(m));
if s.Modes(k)~=0
 d=abs(s.FallbackVectors{k}*v);for h=1:numel(m),closed(h)=sum(d.^m(h));end;info.UsedRangeVectors=true;
else
 left=s.Rays(k,:);right=s.Rays(k+1,:);det=left(1)*right(2)-left(2)*right(1);
 alpha=(v(1)*right(2)-v(2)*right(1))/det;beta=(left(1)*v(2)-left(2)*v(1))/det;
 info.ClippedBarycentric=alpha<0||beta<0;alpha=max(0,alpha);beta=max(0,beta);
 off=0;for h=1:numel(m),b=0:m(h);terms=s.Coefficients(k,off+(1:m(h)+1)).*alpha.^(m(h)-b).*beta.^b;closed(h)=sum(terms);off=off+m(h)+1;end
end
residual=s.Points(s.Residuals{k},:)*orig;
end
