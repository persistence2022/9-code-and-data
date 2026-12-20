function env=norm_envelope(theta,roots,queryTheta,opts)
if nargin<4, opts=struct; end
theta=theta(:); roots=roots(:); queryTheta=queryTheta(:);
if numel(theta)~=numel(roots)||numel(theta)<2||any(~isfinite([theta;roots;queryTheta]))||any(roots<0)
    error('fatigue_geometry:Inputs','Finite angles and nonnegative roots at >=2 anchors required');
end
geomTol=getopt(opts,'geometryTolerance',256*eps);
guardUnits=getopt(opts,'guardUnits',256);
A=[cos(theta),sin(theta)]; V=[cos(queryTheta),sin(queryTheta)];
if isfield(opts,'anchorDirections')
    A=opts.anchorDirections;
    if ~isequal(size(A),[numel(roots),2])||any(~isfinite(A(:)))||any(abs(sqrt(sum(A.^2,2))-1)>1e-12)
        error('fatigue_geometry:AnchorDirections','anchorDirections must be finite unit n-by-2 rows');
    end
end
if isfield(opts,'queryDirections')
    V=opts.queryDirections;
    if ~isequal(size(V),[numel(queryTheta),2])||any(~isfinite(V(:)))
        error('fatigue_geometry:QueryDirections','queryDirections must be finite q-by-2 rows');
    end
end
ell=getopt(opts,'anchorLower',roots); u=getopt(opts,'anchorUpper',roots); ell=ell(:);u=u(:);
if numel(ell)~=numel(roots)||numel(u)~=numel(roots)||any(~isfinite([ell;u]))||any(ell<0)||any(u<ell)
    error('fatigue_geometry:AnchorIntervals','Require 0<=anchorLower<=anchorUpper');
end
detA=A(:,1)*A(:,2).'-A(:,2)*A(:,1).'; [dmax,ix]=max(abs(detA(:))); [i,j]=ind2sub(size(detA),ix);
if dmax<=1e-12, error('fatigue_geometry:Rank','Anchor directions do not span R^2 reliably'); end
B=A([i j],:); C=[u(i),u(j);u(i),-u(j);-u(i),-u(j);-u(i),u(j)];
P=canonical_vertices((B\C.').');
for k=1:numel(roots)
    P=clip_halfplane(P,A(k,:),u(k),geomTol);
    P=clip_halfplane(P,-A(k,:),u(k),geomTol);
end
if isempty(P), error('fatigue_geometry:EmptyBody','Unexpected empty upper-strip intersection'); end
scale=max([1;u;abs(P(:))]); validationTol=max(4096*eps(scale),1e-10*scale);
anchorH=body_support(P,A); upperViolation=max([0;anchorH-u]); lowerViolation=max([0;ell-anchorH]);
caps=cell(numel(roots),1); capContactResidual=0;
for k=1:numel(roots)
    caps{k}=clip_halfplane(P,-A(k,:),-ell(k),geomTol);
    if isempty(caps{k})
        error('fatigue_geometry:InconsistentAnchors','Anchor %d has empty lower-support cap; no constraints were dropped',k);
    end
    capContactResidual=max(capContactResidual,max(0,ell(k)-max(caps{k}*A(k,:).')));
end
if max([upperViolation,lowerViolation,capContactResidual])>validationTol
    error('fatigue_geometry:InconsistentAnchors','Anchor residual exceeds declared numerical tolerance; no silent fit performed');
end
hi=body_support(P,V);lo=zeros(numel(queryTheta),1);
for k=1:numel(caps)
    pr=caps{k}*V.'; lo=max(lo,max(0,max(min(pr,[],1),-max(pr,[],1))).');
end
if any(lo>hi+validationTol), error('fatigue_geometry:Bounds','Computed lower exceeds upper'); end
g=guardUnits*eps(max([1;u;lo;hi]));
env=struct('lowerRaw',lo,'upperRaw',hi,'lower',max(0,lo-g),'upper',hi+g, ...
    'vertices',P,'caps',{caps},'anchorDirections',A,'anchorRoots',roots, ...
    'anchorLower',ell,'anchorUpper',u,'queryDirections',V,'queryTheta',queryTheta, ...
    'geometryTolerance',geomTol,'guardUnits',guardUnits,'outwardGuard',g, ...
    'anchorCount',numel(roots),'allAnchorConstraintsRetained',true, ...
    'maxUpperStripViolation',upperViolation,'maxLowerContactViolation',lowerViolation, ...
    'maxCapContactResidual',capContactResidual,'strictConsistency',max([upperViolation,lowerViolation,capContactResidual])==0, ...
    'guardedConsistency',max([upperViolation,lowerViolation,capContactResidual])<=validationTol, ...
    'validationTolerance',validationTol,'machineCertified',false, ...
    'sharpnessClass','anchor-consistent seminorms, not rainflow-realizable histories');
env.strictViolations=NaN;env.guardedViolations=NaN;
if isfield(opts,'referenceRoots')
    truth=opts.referenceRoots(:);
    if numel(truth)~=numel(lo), error('fatigue_geometry:Reference','referenceRoots size mismatch'); end
    env.strictViolations=sum(truth<env.lower|truth>env.upper);
    vt=max(2048*eps(max([1;abs(truth);env.upper])),1e-8*max([1;abs(truth);env.upper]));
    env.guardedViolations=sum(truth<env.lower-vt|truth>env.upper+vt);
end
end
function v=getopt(s,k,d), if isfield(s,k),v=s.(k);else,v=d;end,end
