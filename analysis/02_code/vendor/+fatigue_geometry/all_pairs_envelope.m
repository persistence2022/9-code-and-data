function out=all_pairs_envelope(theta,roots,queryTheta,opts)
if nargin<4,opts=struct;end
theta=theta(:);roots=roots(:);queryTheta=queryTheta(:);
if numel(theta)~=numel(roots)||numel(roots)<2||any(~isfinite([theta;roots;queryTheta]))||any(roots<0)
    error('fatigue_geometry:PairsInput','Finite spanning anchors with nonnegative roots required');
end
A=[cos(theta),sin(theta)];B=[cos(queryTheta),sin(queryTheta)];
if isfield(opts,'anchorDirections'),A=opts.anchorDirections;end
if isfield(opts,'queryDirections'),B=opts.queryDirections;end
threshold=1e-10;if isfield(opts,'pairThreshold'),threshold=opts.pairThreshold;end
guardUnits=256;if isfield(opts,'guardUnits'),guardUnits=opts.guardUnits;end
lo=zeros(size(B,1),1);hi=inf(size(lo));visited=0;skipped=0;
for i=1:numel(roots)-1
    for j=i+1:numel(roots)
        visited=visited+1;d=A(i,1)*A(j,2)-A(i,2)*A(j,1);
        if abs(d)<threshold||d==0,skipped=skipped+1;continue;end
        alpha=(B(:,1)*A(j,2)-B(:,2)*A(j,1))/d;
        beta=(A(i,1)*B(:,2)-A(i,2)*B(:,1))/d;
        x=abs(alpha)*roots(i);y=abs(beta)*roots(j);
        lo=max(lo,abs(x-y));hi=min(hi,x+y);
    end
end
if any(~isfinite(hi)),error('fatigue_geometry:PairsRank','No finite nondegenerate pair bound');end
g=guardUnits*eps(max([1;roots;lo;hi]));
out=struct('lowerRaw',lo,'upperRaw',hi,'lower',max(0,lo-g),'upper',hi+g, ...
    'pairsVisited',visited,'pairsSkipped',skipped,'pairThreshold',threshold,'outwardGuard',g, ...
    'machineCertified',false,'scope','All numerically nondegenerate pairs of the complete supplied anchor set');
end
