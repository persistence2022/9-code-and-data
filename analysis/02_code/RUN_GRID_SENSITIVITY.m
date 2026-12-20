function RUN_GRID_SENSITIVITY
code=fileparts(mfilename('fullpath'));stage=fileparts(code);project=fileparts(stage);
addpath(code,fullfile(code,'vendor'));out=fullfile(stage,'04_results','grid_sensitivity');
if ~isfolder(out),mkdir(out);end
formal=fullfile(stage,'04_results','formal');cfg=jsondecode(fileread(fullfile(formal,'CONFIG_EXECUTED.json')));
T=readtable(fullfile(formal,'all_metrics.csv'),'TextType','string');
eligible=unique(T.RecordID(T.WindowSamples==128&T.Method=="anchor_residual"&T.CertificateEligible));
ids=string(cfg.SensitivityRecordIDs);ids=ids(ismember(ids,eligible));assert(numel(ids)==30);
G=256;Ks=[16 32];phases=0:7;m=[3 5];grid=(0:G-1)'*pi/G;
sources=struct('RecordID',{},'FormalResultSHA256',{},'NumericSourceSHA256',{});datasets=strings(numel(ids),1);
for i=1:numel(ids)
 file=fullfile(formal,'records',ids(i),'result.mat');s=load(file,'Record');datasets(i)=s.Record.Dataset;
 sources(i)=struct('RecordID',char(ids(i)),'FormalResultSHA256',dtstudy.hash(file),'NumericSourceSHA256',char(s.Record.NumericFileSHA256));
end
assert(sum(datasets=="historical")==23&&sum(datasets=="external")==4&&sum(datasets=="simulation")==1&&sum(datasets=="external_new_dtu")==2);
representatives=[ids(find(datasets=="historical",1));ids(find(datasets=="external",1))];
deps={'RUN_GRID_SENSITIVITY.m','+dtstudy/read_record.m','+dtstudy/truth.m','+dtstudy/evaluate.m','+dtstudy/directional_envelope.m','vendor/+fatigue_geometry/norm_envelope.m','vendor/+fatigue_geometry/private/clip_halfplane.m','vendor/+fatigue_geometry/private/canonical_vertices.m','vendor/+fatigue_geometry/private/body_support.m'};
files=struct('File',{},'SHA256',{});for i=1:numel(deps),files(i)=struct('File',deps{i},'SHA256',dtstudy.hash(fullfile(code,deps{i})));end
protocol=struct('AnalysisID','GRID_SENSITIVITY','DesignStatus','Exploratory analysis after the complete comparison using previously evaluated records, including DTU.','Selection','Existing sensitivity IDs in their frozen metadata order, restricted to eligible formal WindowSamples=128 rows. Full records are used.','RecordIDs',ids,'Representatives',representatives,'GridCount',G,'K',Ks,'Phases',phases,'PhaseFormula','delta=r*pi/(8*K), r=0,...,7; each anchor belongs to the common uniform 256-direction grid.','Exponents',m,'QueryAngles',cfg.QueryAngles,'FutureCount',cfg.FutureCount,'Normalization','Exactly the formal common origin=first paired sample; scale=max(1,max(abs(origin))).','Reference','Direct MATLAB rainflow at all 256 grid directions; existing formal Jtrue at the fixed 64 future and 16 candidate directions.','Endpoint','Worst future-direction J relative certificate <=0.05 AND candidate-regret certificate <=0.01. Observed pass uses the same gates.','Anisotropy','max(rho)/max(min(rho),1e-10*max(rho)) on 256 directions; retain rho near-null count and J near-zero count separately.','PhaseSummary','Retain all phases and record fixed0, min, max, span, observed error, regret, winner changes and joint passes. Phase extrema describe variation across the fixed evaluated dictionary rotations.','CertificatePlot','A positive interval with zero lower bound has certificate one under the harmonic estimator. All valid certificates lie in [0,1]. Capped fields equal their uncapped values.','Representation','Direct fixed anchor roots isolate geometry and grid alignment. The calculations operate on source derived roots at all prescribed directions.','SourceFiles',sources,'CodeFiles',files,'FormalConfigSHA256',dtstudy.hash(fullfile(formal,'CONFIG_EXECUTED.json')));
protocolPath=fullfile(stage,'diagnostics','grid_sensitivity_protocol.json');
assert(~isfile(fullfile(out,'RUN_RECEIPT.json')),'Existing completed exploratory run: inspect before replacement.');
dtstudy.json(protocolPath,protocol);protocolSHA=dtstudy.hash(protocolPath);started=tic;
rows={};qrows={};gridrows={};records=cell(numel(ids),1);at=0;aq=0;ag=0;maxPhase0Diff=0;
for i=1:numel(ids)
 file=fullfile(formal,'records',ids(i),'result.mat');assert(strcmp(dtstudy.hash(file),sources(i).FormalResultSHA256));s=load(file,'Record','Jtrue','rhoTrue','meta','Config');
 [~,Y,QC]=dtstudy.read_record(s.Record,project);X=(Y-Y(1,:))/max(1,max(abs(Y(1,:))));assert(isequal(s.meta.origin,Y(1,:))&&s.meta.scale==max(1,max(abs(Y(1,:)))));
 assert(isequal(s.Config.QueryAngles(:),cfg.QueryAngles(:))&&isequal(size(s.Jtrue),[80 2]));
 timing=tic;[Jgrid,Rgrid]=dtstudy.truth(X*[cos(grid),sin(grid)]',m);referenceSeconds=toc(timing);
 records{i}=struct('RecordID',ids(i),'Dataset',datasets(i),'Jgrid',Jgrid,'Rgrid',Rgrid,'Jtrue',s.Jtrue,'QC',QC,'ReferenceSeconds',referenceSeconds);
 for mi=1:2
  rr=Rgrid(:,mi);maxr=max(rr);minr=min(rr);anis=maxr/max(minr,max(realmin,1e-10*maxr));nr=sum(rr<=1e-10*maxr);nj=sum(Jgrid(:,mi)<=1e-10*max(Jgrid(:,mi)));
  ag=ag+1;gridrows{ag}=table(repmat(ids(i),G,1),repmat(datasets(i),G,1),repmat(m(mi),G,1),grid,Jgrid(:,mi),rr,repmat(anis,G,1),'VariableNames',{'RecordID','Dataset','Exponent','Theta','J','Rho','Anisotropy'});
  for K=Ks
   for phase=phases
    ix=(0:K-1)'*(G/K)+phase*(G/(8*K))+1;assert(all(ix==floor(ix))&&all(ix<=G));ang=grid(ix);
    env=dtstudy.directional_envelope(ang,rr(ix),cfg.QueryAngles);
    [r,d]=dtstudy.evaluate(s.Jtrue(:,mi),env.lower,env.upper,m(mi),cfg.FutureCount);
    assert(r.GuardedBoundViolations==0&&~r.FalseCertification,'Observed guarded containment or certificate failed.');
    r.RecordID=ids(i);r.Dataset=datasets(i);r.K=K;r.Phase=phase;r.PhaseFraction=phase/8;r.OffsetRadians=phase*pi/(8*K);r.Samples=size(X,1);r.Anisotropy=anis;r.GridMinRho=minr;r.GridMaxRho=maxr;r.GridNearNullRho=nr;r.GridNearZeroJ=nj;r.CertificateEligible=true;r.CappedCertificate=min(r.WorstCertifiedError,1);r.Phase0FormalCertificateDifference=NaN;
    if phase==0
     f=T(T.RecordID==ids(i)&T.WindowSamples==128&T.Method=="anchor_residual"&T.K==K&T.Exponent==m(mi),:);assert(height(f)==1);
     if isinf(f.WorstCertifiedError)&&isinf(r.WorstCertifiedError),difference=0;else,difference=abs(f.WorstCertifiedError-r.WorstCertifiedError);end
     assert(difference<=1e-7,'Phase-zero direct anchors disagree with composed formal anchor geometry.');r.Phase0FormalCertificateDifference=difference;maxPhase0Diff=max(maxPhase0Diff,difference);
    end
    at=at+1;rows{at}=r;aq=aq+1;qrows{aq}=table(repmat(ids(i),80,1),repmat(datasets(i),80,1),repmat(K,80,1),repmat(phase,80,1),repmat(m(mi),80,1),cfg.QueryAngles(:),s.Jtrue(:,mi),d.LowerJ,d.UpperJ,d.EstimateJ,d.Certificates,'VariableNames',{'RecordID','Dataset','K','Phase','Exponent','Theta','TruthJ','LowerJ','UpperJ','EstimateJ','Certificate'});
   end
  end
 end
 fprintf('%2d/%d %s N=%d grid reference %.3f s\n',i,numel(ids),ids(i),size(X,1),referenceSeconds);
end
Metrics=struct2table(vertcat(rows{:}));QueryMetrics=vertcat(qrows{:});GridRoots=vertcat(gridrows{:});summary={};ns=0;
for i=1:numel(ids),for K=Ks,for exponent=m
 z=Metrics(Metrics.RecordID==ids(i)&Metrics.K==K&Metrics.Exponent==exponent,:);z=sortrows(z,'Phase');assert(height(z)==8&&isequal(z.Phase,(0:7)'));
 a=struct('RecordID',ids(i),'Dataset',datasets(i),'K',K,'Exponent',exponent,'Anisotropy',z.Anisotropy(1),'GridNearNullRho',z.GridNearNullRho(1),'GridNearZeroJ',z.GridNearZeroJ(1),'FixedCertificate',z.WorstCertifiedError(1),'MinCertificate',min(z.WorstCertifiedError),'MaxCertificate',max(z.WorstCertifiedError),'CappedCertificateSpan',max(z.CappedCertificate)-min(z.CappedCertificate),'InfinitePhases',sum(isinf(z.WorstCertifiedError)),'FixedObservedError',z.WorstObservedError(1),'MinObservedError',min(z.WorstObservedError),'MaxObservedError',max(z.WorstObservedError),'FixedRegretBound',z.RegretBound(1),'MinRegretBound',min(z.RegretBound),'MaxRegretBound',max(z.RegretBound),'FixedObservedRegret',z.ObservedRegret(1),'MinObservedRegret',min(z.ObservedRegret),'MaxObservedRegret',max(z.ObservedRegret),'ChosenCandidateCount',numel(unique(z.ChosenDirection)),'CandidateChangesFromFixed',sum(z.ChosenDirection~=z.ChosenDirection(1)),'CertifiedPhases',sum(z.JointPass),'ObservedPhases',sum(z.ObservedPass),'FixedJointPass',z.JointPass(1));
 ns=ns+1;summary{ns}=a;
end,end,end
Summary=struct2table(vertcat(summary{:}));writetable(Metrics,fullfile(out,'phase_metrics.csv'));writetable(QueryMetrics,fullfile(out,'query_metrics.csv'));writetable(GridRoots,fullfile(out,'directional_roots.csv'));writetable(Summary,fullfile(out,'record_phase_summary.csv'));
save(fullfile(out,'grid_sensitivity.mat'),'Metrics','QueryMetrics','GridRoots','Summary','records','protocol','protocolSHA','-v7.3');
elapsed=toc(started);receipt=struct('Status','PASS','AnalysisID',protocol.AnalysisID,'MATLAB',version,'Platform',computer,'ProtocolSHA256',protocolSHA,'RecordCount',numel(ids),'MetricRows',height(Metrics),'QueryChecks',height(QueryMetrics),'GridRootRows',height(GridRoots),'SummaryRows',height(Summary),'GuardedBoundViolations',sum(Metrics.GuardedBoundViolations),'FalseCertifications',sum(Metrics.FalseCertification),'MaximumPhase0FormalCertificateDifference',maxPhase0Diff,'ElapsedSeconds',elapsed,'TimingScope','Total runtime of the exploratory calculation, including all prescribed phases and directions','NewHoldout',false,'FormalFilesModified',false);
dtstudy.json(fullfile(out,'RUN_RECEIPT.json'),receipt);fprintf('GRID PASS: %d rows, %d query checks, %.3f s\n',height(Metrics),height(QueryMetrics),elapsed);
MAKE_GRID_SENSITIVITY_FIGURE;
end
