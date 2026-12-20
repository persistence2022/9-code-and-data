function r=point_metrics(r,Jhat,Jtrue,nfuture)
Jhat=Jhat(:);Jtrue=Jtrue(:);assert(isequal(size(Jhat),size(Jtrue))&&all(isfinite(Jhat))&&all(Jhat>=0));
ids=(1:nfuture)';ci=(nfuture+1:numel(Jtrue))';
den=max(Jtrue,max(realmin,1e-10*max(Jtrue)));
r.WorstReconstructionError=max(abs(Jhat(ids)-Jtrue(ids))./den(ids));
[~,chosen]=max(Jhat(ci));r.ReconstructionChosenDirection=chosen;
best=max(Jtrue(ci));r.ReconstructionRegret=0;
if best>0,r.ReconstructionRegret=max(0,1-Jtrue(ci(chosen))/best);end
r.ObservedReconstructionPass=r.WorstReconstructionError<=.05&&r.ReconstructionRegret<=.01;
positive=ids(Jtrue(ids)>0);zero=ids(Jtrue(ids)==0);
r.WorstUnflooredPositiveReconstructionError=0;r.MaxAbsoluteReconstructionErrorAtZero=0;
if ~isempty(positive),r.WorstUnflooredPositiveReconstructionError=max(abs(Jhat(positive)-Jtrue(positive))./Jtrue(positive));end
if ~isempty(zero),r.MaxAbsoluteReconstructionErrorAtZero=max(abs(Jhat(zero)));end
end
