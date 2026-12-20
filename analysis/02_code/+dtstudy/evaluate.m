function [r,detail]=evaluate(Jtrue,L,U,m,nfuture)
Jtrue=Jtrue(:);L=L(:);U=U(:);
assert(isequal(size(Jtrue),size(L),size(U))&&all(isfinite([Jtrue;L;U]))&&all(Jtrue>=0),'dtstudy:IntervalInputs','Finite matching nonnegative truth and finite root intervals required');
assert(isscalar(m)&&isfinite(m)&&m>=1&&isscalar(nfuture)&&nfuture>=1&&nfuture<numel(Jtrue),'dtstudy:EvaluationInputs','Invalid exponent or query partition');
intervalTol=128*eps(max([realmin;abs(L);abs(U)]));
assert(all(L>=-intervalTol)&&all(U>=-intervalTol)&&all(L<=U+intervalTol),'dtstudy:IntervalOrder','Root interval is negative or reversed beyond roundoff tolerance');
corrections=sum(L<0|U<L);L=max(0,L);U=max(L,U);
lo=L.^m;hi=U.^m;assert(all(isfinite([lo;hi])),'dtstudy:PowerOverflow','Range-power interval overflow');
est=zeros(size(lo));cert=ones(size(lo));pos=lo>0;
ratio=lo(pos)./hi(pos);est(pos)=lo(pos).*(2./(1+ratio));cert(pos)=(1-ratio)./(1+ratio);
allzero=hi==0;cert(allzero)=0;
ids=(1:nfuture)';ci=(nfuture+1:numel(Jtrue))';den=max(Jtrue,1e-10*max(Jtrue));den=max(den,realmin);
best=max(Jtrue(ci));ub=hi(ci);lb=lo(ci);bounds=zeros(size(ci));
for k=1:numel(ci),other=max(ub(setdiff(1:numel(ci),k)));if other>0,bounds(k)=max(0,1-lb(k)/other);end,end
[b,chosen]=min(bounds);obs=0;if best>0,obs=max(0,1-Jtrue(ci(chosen))/best);end
guard=1e-9*max([1;Jtrue]);
r=struct('Exponent',m,'WorstObservedError',max(abs(est(ids)-Jtrue(ids))./den(ids)),'WorstCertifiedError',max(cert(ids)),'RegretBound',b,'ObservedRegret',obs,'ChosenDirection',chosen,'NearZeroDirections',sum(Jtrue(ids)<=1e-10*max(Jtrue)),'StrictBoundViolations',sum(Jtrue<lo|Jtrue>hi),'GuardedBoundViolations',sum(Jtrue<lo-guard|Jtrue>hi+guard),'JointPass',max(cert(ids))<=.05&&b<=.01,'ObservedPass',max(abs(est(ids)-Jtrue(ids))./den(ids))<=.05&&obs<=.01);
r.FalseCertification=r.JointPass&&~r.ObservedPass;
r.ZeroLowerDirections=sum(lo(ids)==0&hi(ids)>0);r.AllZeroDirections=sum(allzero(ids));r.IntervalRoundoffCorrections=corrections;
positive=ids(Jtrue(ids)>0);zero=ids(Jtrue(ids)==0);r.WorstUnflooredPositiveObservedError=0;r.MaxAbsoluteObservedErrorAtZero=0;
if ~isempty(positive),r.WorstUnflooredPositiveObservedError=max(abs(est(positive)-Jtrue(positive))./Jtrue(positive));end
if ~isempty(zero),r.MaxAbsoluteObservedErrorAtZero=max(abs(est(zero)));end
detail=struct('LowerJ',lo,'UpperJ',hi,'EstimateJ',est,'Certificates',cert,'RegretBounds',bounds,'Chosen',chosen);
end
