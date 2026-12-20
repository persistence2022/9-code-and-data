function [closed,residual,info] = query_exact(s,v)
validateattributes(v,{'double'},{'real','finite','numel',2});v=v(:);m=s.m;
info=struct('StateIndex',0,'UsedGuard',false,'Boundary',false,'NearBoundary',false,'CancellationGuard',false);
if all(v==0),closed=zeros(1,numel(m));residual=0;return;end
reverse=v(2)<0 || (v(2)==0 && v(1)<0);if reverse,v=-v;end
theta=mod(atan2(v(2),v(1)),pi);E=numel(s.Angles);
delta=abs(s.Angles-theta);delta=min(delta,pi-delta);[near,nearest]=min(delta);
info.NearBoundary=near<=s.GuardAngleTolerance;
if s.KeepRawGuard && info.NearBoundary
 X=reconstruct(s);[closed,residual]=dtbaseline.reduce4(X*v,m);if reverse,residual=-residual;end;info.UsedGuard=true;info.Boundary=near==0;return;
end
boundary=find(theta==s.Angles,1);
if ~isempty(boundary),row=E+boundary;info.Boundary=true;else,row=find(s.Angles<theta,1,'last');if isempty(row),row=E;end;end
info.StateIndex=row;closed=zeros(1,numel(m));offset=0;cancel=false;
for h=1:numel(m)
 b=0:m(h);terms=s.Coefficients(row,offset+(1:m(h)+1)).*(v(1).^(m(h)-b)).*(v(2).^b);
 closed(h)=sum(terms);offset=offset+m(h)+1;
 cancel=cancel || closed(h)<0 || (~all(terms==0) && abs(closed(h))<1e-3*sum(abs(terms)));
end
residual=s.Points(s.Residuals{row},:)*v;
if s.KeepRawGuard && cancel
 X=reconstruct(s);[closed,residual]=dtbaseline.reduce4(X*v,m);info.UsedGuard=true;info.CancellationGuard=true;
end
if reverse,residual=-residual;end
end
function X=reconstruct(s)
X=zeros(s.OriginalN,2);X(s.PointOriginalIndices,:)=s.Points;
X(s.GuardMissingIndices,:)=s.GuardMissingPoints;
end
