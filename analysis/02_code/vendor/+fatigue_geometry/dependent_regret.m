function dec=dependent_regret(env,queryTheta,gains,m,opts)
if nargin<5,opts=struct;end
queryTheta=queryTheta(:);gains=gains(:);n=numel(gains);
if n<1||numel(queryTheta)~=n||any(~isfinite([queryTheta;gains;m]))||any(gains<0)||m<1
    error('fatigue_geometry:Queries','Finite nonempty family, nonnegative gains and m>=1 required');
end
V=[cos(queryTheta),sin(queryTheta)];P=env.vertices;
hi=body_support(P,V);lo=zeros(n,1);
for k=1:numel(env.caps)
    pr=env.caps{k}*V.';lo=max(lo,max(0,max(min(pr,[],1),-max(pr,[],1))).');
end
g=env.guardUnits*eps(max([1;env.anchorUpper;lo;hi]));
loGuard=max(0,lo-g);hiGuard=hi+g; bounds=zeros(n,1);rawBounds=zeros(n,1);boxBounds=zeros(n,1);
statuses=strings(n,1);witnesses=cell(n,1);maxClipStripViolation=0;
zeroA=env.anchorDirections(env.anchorUpper==0,:);spanDim=2;spanVector=[];
if ~isempty(zeroA)
    z=zeroA(1,:);spanVector=[-z(2),z(1)];spanDim=1;
    if any(zeroA(:,1)*z(2)-zeroA(:,2)*z(1)~=0),spanDim=0;end
end
for s=1:n
    other=true(n,1);other(s)=false;comp=max([0;gains(other).*hiGuard(other)]);
    boxBounds(s)=loss(gains(s)*loGuard(s),comp,m);
    compRaw=max([0;gains(other).*hi(other)]);
    if ~any(other)||compRaw==0
        statuses(s)="no_positive_competitor";witnesses{s}=P;continue;
    end
    if gains(s)==0||hi(s)==0||spanDim==0
        bounds(s)=1;rawBounds(s)=1;statuses(s)="selected_identically_zero";witnesses{s}=P;continue;
    end
    cross=V(other,1)*V(s,2)-V(other,2)*V(s,1);active=gains(other)>0;
    if ~any(cross(active)~=0)
        coeff=abs((V*V(s,:).')/(V(s,:)*V(s,:).'));
        c=max([0;gains(other).*coeff(other)]);
        bounds(s)=loss(gains(s),c,m);rawBounds(s)=bounds(s);
        statuses(s)="proportional_query_ratio";witnesses{s}=P;continue;
    end
    if lo(s)>0
        Ps=clipstrip(P,V(s,:),lo(s),env.geometryTolerance);
        if isempty(Ps)
            bounds(s)=boxBounds(s);rawBounds(s)=boxBounds(s);statuses(s)="box_fallback_empty_clip";continue;
        end
        c=max([0;gains(other).*body_support(Ps,V(other,:))]);rawBounds(s)=loss(gains(s)*lo(s),c,m);witnesses{s}=Ps;
        maxClipStripViolation=max(maxClipStripViolation,max([0;abs(Ps*V(s,:).')-lo(s)]));
        if loGuard(s)>0
            Pg=clipstrip(P,V(s,:),loGuard(s),env.geometryTolerance);
            if isempty(Pg),bounds(s)=boxBounds(s);statuses(s)="box_fallback_guard_clip";continue;end
            cg=max([0;gains(other).*(body_support(Pg,V(other,:))+g)]);
            bounds(s)=min(boxBounds(s),loss(gains(s)*loGuard(s),cg,m));statuses(s)="positive_lower_guarded_prototype";
        else
            bounds(s)=boxBounds(s);statuses(s)="box_fallback_tiny_positive_lower";
        end
        continue;
    end
    if spanDim==1
        r=gains.*abs(V*spanVector.');c=max([0;r(other)]);rawBounds(s)=loss(r(s),c,m);bounds(s)=rawBounds(s);
        statuses(s)="rank_one_ratio";witnesses{s}=P;continue;
    end
    cross=V(other,1)*V(s,2)-V(other,2)*V(s,1);active=gains(other)>0;
    if any(cross(active)~=0)
        bounds(s)=1;rawBounds(s)=1;statuses(s)="zero_lower_nonparallel";witnesses{s}=clipstrip(P,V(s,:),0,env.geometryTolerance);
    else
        c=max([0;gains(other)]);bounds(s)=loss(gains(s),c,m);rawBounds(s)=bounds(s);statuses(s)="proportional_query_ratio";witnesses{s}=P;
    end
end
[~,chosen]=min(bounds);
dec=struct('bounds',bounds,'rawBounds',rawBounds,'boxBounds',boxBounds,'chosen',chosen, ...
    'lowerRaw',lo,'upperRaw',hi,'statuses',statuses,'witnesses',{witnesses}, ...
    'maxClipStripViolation',maxClipStripViolation,'machineCertified',false, ...
    'sharpnessClass','anchor-consistent seminorms; numerical guards can be conservative');
dec.strictViolations=NaN;dec.guardedViolations=NaN;
if isfield(opts,'referenceRoots')
    r=gains.*opts.referenceRoots(:);best=max(r);obs=zeros(n,1);if best>0,obs=max(0,1-(r/best).^m);end
    dec.observedRegrets=obs;dec.strictViolations=sum(obs>bounds);dec.guardedViolations=sum(obs>bounds+1e-8);
end
end
function P=clipstrip(P,v,t,tol),P=clip_halfplane(P,v,t,tol);P=clip_halfplane(P,-v,t,tol);end
function r=loss(s,c,m),if c>0,r=max(0,1-(s/c)^m);else,r=0;end,end
