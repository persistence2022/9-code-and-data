function RUN_SCALE_MECHANISM
code=fileparts(mfilename('fullpath'));stage=fileparts(code);addpath(code);addpath(fullfile(code,'vendor'));
out=fullfile(stage,'04_results','scale_mechanism');if ~isfolder(out),mkdir(out);end
X=[0 0;2 1;-1 3;1 -2;0 0];K=32;mset=[3 5];theta=(0:K-1)'*pi/K;query=(0:63)'*pi/64+pi/256;
A=[cos(theta),sin(theta)];V=[cos(query),sin(query)];scales=10.^(-16:16);selectedScale=1e-14;
protocol=struct('AnalysisID','SCALE_MECHANISM','Role','exploratory mechanism illustration on a fixed synthetic path already used in analysis diagnostics', ...
    'Path',X,'AnchorCount',K,'QueryCount',numel(query),'Scales',scales,'Exponents',mset, ...
    'SelectedScale',selectedScale,'SelectionReason','fixed 1e-14 scale isolates the loss of positive lower bounds under unscaled geometry', ...
    'Comparison','Unchanged vendor geometry versus maximum-upper-support normalization adapter; identical unit directions and anchor roots', ...
    'PrimaryMetric','Maximum absolute scale-restoration discrepancy of lower and upper roots divided by maximum baseline upper root', ...
    'Certificate','Maximum (U^m-L^m)/(U^m+L^m) over all 64 queries; positive upper with zero lower equals one', ...
    'DataInterpretation','Dimensionless deterministic five-point history; scale changes numerical amplitude only', ...
    'TimingClaim',false);
deps={which('dtstudy.directional_envelope'),which('fatigue_geometry.norm_envelope'),which('dtstudy.truth'),which('dtarchive.rf_open'),[mfilename('fullpath') '.m']};
hashes=struct('Path',{},'SHA256',{});for k=1:numel(deps),if ~isempty(deps{k}),hashes(end+1)=struct('Path',deps{k},'SHA256',dtstudy.hash(deps{k}));end,end
protocol.CodeDependencies=hashes;protocol.InputSHA256=dtstudy.hash(jsonencode(struct('X',X,'A',A,'V',V,'scales',scales,'m',mset)),false);
dtstudy.json(fullfile(stage,'01_protocol','SCALE_MECHANISM_PROTOCOL.json'),protocol);
[ja,ra]=dtstudy.truth(X*A',mset);[jq,rq]=dtstudy.truth(X*V',mset);
rows=struct([]);profiles=struct([]);base=cell(2,2);selected=cell(2,2);maxRawCov=0;
for mi=1:2
 m=mset(mi);opts=struct('anchorDirections',A,'queryDirections',V);
 base{mi,1}=fatigue_geometry.norm_envelope(theta,ra(:,mi),query,opts);base{mi,2}=dtstudy.directional_envelope(theta,ra(:,mi),query,opts);
 for si=1:numel(scales)
  s=scales(si);[jraw,rraw]=dtstudy.truth((s*X)*V',mset);
  rawcov=max(abs(rraw(:,mi)/s-rq(:,mi)))/max(rq(:,mi));maxRawCov=max(maxRawCov,rawcov);
  for method=1:2
   if method==1,e=fatigue_geometry.norm_envelope(theta,s*ra(:,mi),query,opts);methodname="Unnormalized geometry";else,e=dtstudy.directional_envelope(theta,s*ra(:,mi),query,opts);methodname="Normalized geometry";end
   lo=e.lower/s;hi=e.upper/s;ratio=zeros(size(lo));positive=hi>0;ratio(positive)=(lo(positive)./hi(positive)).^m;cert=zeros(size(lo));cert(positive)=(1-ratio(positive))./(1+ratio(positive));
   delta=max(abs([lo-base{mi,method}.lower;hi-base{mi,method}.upper]));cov=delta/max(base{mi,method}.upper);
   containment=sum(rraw(:,mi)/s<lo|rraw(:,mi)/s>hi);tol=1e-11*max(rq(:,mi));guarded=sum(rraw(:,mi)/s<lo-tol|rraw(:,mi)/s>hi+tol);
   rows=[rows;struct('Exponent',m,'Scale',s,'Log10Scale',log10(s),'Method',methodname,'WorstCertificate',max(cert),'WorstFutureCertificate',max(cert(1:48)),'CovarianceError',cov,'ZeroLowerQueries',sum(e.lower==0),'NormalizedOutwardGuard',e.outwardGuard/s,'MaxNormalizedWidth',max(hi-lo),'StrictRootViolations',containment,'GuardedRootViolations',guarded,'RawRootScaleError',rawcov)];
   if s==selectedScale
    selected{mi,method}=e;
    for q=1:numel(query),profiles=[profiles;struct('Exponent',m,'Scale',s,'Method',methodname,'Theta',query(q),'TruthRoot',rq(q,mi),'LowerRestored',lo(q),'UpperRestored',hi(q),'Certificate',cert(q))];end
   end
  end
 end
end
Metrics=struct2table(rows);Profiles=struct2table(profiles);assert(all(Metrics.GuardedRootViolations==0));
assert(max(Metrics.CovarianceError(Metrics.Method=="Normalized geometry"))<1e-11);assert(maxRawCov<1e-11);
Path=table((1:size(X,1))',X(:,1),X(:,2),'VariableNames',{'Sample','X1','X2'});
Roots=table(query,rq(:,1),rq(:,2),'VariableNames',{'Theta','Rho3','Rho5'});Anchors=table(theta,ra(:,1),ra(:,2),'VariableNames',{'Theta','Rho3','Rho5'});
writetable(Metrics,fullfile(out,'scale_metrics.csv'));writetable(Profiles,fullfile(out,'scale_profiles.csv'));writetable(Path,fullfile(out,'fixed_path.csv'));writetable(Roots,fullfile(out,'query_roots.csv'));writetable(Anchors,fullfile(out,'anchor_roots.csv'));
save(fullfile(out,'scale_mechanism.mat'),'Metrics','Profiles','Path','Roots','Anchors','protocol','base','selected','X','A','V','theta','query','ra','rq','-v7');
receipt=struct('Status','PASS','Runtime',version,'Platform',computer,'Methods',2,'Exponents',mset,'Scales',numel(scales),'MetricRows',height(Metrics),'BoundQueryChecks',height(Metrics)*numel(query),'MaxNormalizedCovarianceError',max(Metrics.CovarianceError(Metrics.Method=="Normalized geometry")),'MaxUnnormalizedCovarianceError',max(Metrics.CovarianceError(Metrics.Method=="Unnormalized geometry")),'RawRootScaleError',maxRawCov,'StrictRootViolations',sum(Metrics.StrictRootViolations),'GuardedRootViolations',sum(Metrics.GuardedRootViolations),'AnalysisRole',protocol.Role,'InputSHA256',protocol.InputSHA256,'CodeDependencies',hashes);
dtstudy.json(fullfile(out,'RUN_RECEIPT.json'),receipt);disp(receipt);
MAKE_SCALE_MECHANISM_FIGURE;
end
