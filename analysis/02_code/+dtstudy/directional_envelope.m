function env=directional_envelope(theta,roots,queryTheta,opts)
if nargin<4,opts=struct;end
u=roots;
if isfield(opts,'anchorUpper'),u=opts.anchorUpper;end
if isempty(u)||any(~isfinite(u(:)))||any(u(:)<0)
    env=fatigue_geometry.norm_envelope(theta,roots,queryTheta,opts);return;
end
scale=max(u(:));divisor=scale;if divisor==0,divisor=1;end
normalized=opts;
names={'anchorLower','anchorUpper','referenceRoots'};
for k=1:numel(names)
    if isfield(normalized,names{k}),normalized.(names{k})=normalized.(names{k})/divisor;end
end
env=fatigue_geometry.norm_envelope(theta,roots/divisor,queryTheta,normalized);
fields={'lowerRaw','upperRaw','lower','upper','vertices','anchorRoots', ...
    'anchorLower','anchorUpper','outwardGuard','maxUpperStripViolation', ...
    'maxLowerContactViolation','maxCapContactResidual','validationTolerance'};
for k=1:numel(fields),env.(fields{k})=env.(fields{k})*scale;end
for k=1:numel(env.caps),env.caps{k}=env.caps{k}*scale;end
env.anchorRoots=roots(:);
env.normalizationScale=scale;
env.normalizationMethod='maximum upper anchor support; all load-valued geometry restored';
env.exactZeroAnchors=scale==0;
if scale==0 && isfield(opts,'referenceRoots')
    truth=opts.referenceRoots(:);
    env.strictViolations=sum(truth~=0);env.guardedViolations=env.strictViolations;
end
end
