function RUN_SHARED_ENDPOINT_CONTROL(mode)
if nargin<1,mode='all';end
code=fileparts(mfilename('fullpath'));stage=fileparts(code);project=fileparts(stage);
addpath(code);rng(20261017,'twister');
out=fullfile(stage,'04_results','shared_endpoint_control');
if ~isfolder(out),mkdir(out);end
pp=fullfile(stage,'01_protocol','shared_endpoint_control.json');
P=jsondecode(fileread(pp));psha=dtstudy.hash(pp);

assert(license('test','Signal_Toolbox'),'Signal Processing Toolbox required');
deps={'RUN_SHARED_ENDPOINT_CONTROL.m','+dtstudy/truth.m','+dtstudy/read_record.m',...
    '+dtstudy/hash.m','+dtstudy/json.m','+dtarchive/reduce4.m'};
files=struct('Path',{},'SHA256',{});
for i=1:numel(deps),files(i)=struct('Path',deps{i},'SHA256',dtstudy.hash(fullfile(code,deps{i})));end
sig=dtstudy.hash(jsonencode(struct('Protocol',psha,'Dependencies',files)),false);
if ismember(mode,{'all','tests'})
    unit=unit_checks(P);unit.RunSignature=sig;unit.MATLAB=version;
    dtstudy.json(fullfile(out,'UNIT_RECEIPT.json'),unit);
    if strcmp(mode,'tests'),return;end
end
u=jsondecode(fileread(fullfile(out,'UNIT_RECEIPT.json')));
assert(strcmp(u.Status,'PASS')&&strcmp(u.RunSignature,sig),'Current unit check required');
T=load_sources(stage);ids=string(P.RecordIDs);[ok,ix]=ismember(ids,T.RecordID);
assert(all(ok)&&numel(ids)==30);T=T(ix,:);
assert(sum(T.Dataset=="historical")==23&&sum(T.Dataset=="external")==4&&...
    sum(T.Dataset=="simulation")==1&&sum(T.Dataset=="external_new_dtu")==2);
for i=1:height(T)
    assert(strcmp(T.NumericFileSHA256(i),P.Sources(i).NumericFileSHA256));
    assert(strcmp(T.SourceRelativePath(i),P.Sources(i).SourceRelativePath));
    assert(T.AnalysisRole(i)=="reanalysis_exposed");
end
if ismember(mode,{'all','smoke'})
    smokeDir=fullfile(out,'smoke');if ~isfolder(smokeDir),mkdir(smokeDir);end
    A=analyze_record(T(1,:),P,512,project,stage);
    assert(height(A.Metrics)==6&&height(A.QueryMetrics)==96);
    write_record(A,smokeDir,sig);
    dtstudy.json(fullfile(out,'SMOKE_RECEIPT.json'),struct('Status','PASS',...
        'RunSignature',sig,'RecordID',char(T.RecordID(1)),'Samples',A.QC.N,...
        'WindowSamples',512,'Methods',3,'FixedDirections',16,...
        'MaximumCompositionScaledError',max(A.Verification.CompositionScaledError),...
        'FormalOriginScaleMatched',A.FormalOriginScaleMatched));
    if strcmp(mode,'smoke'),return;end
end
smoke=jsondecode(fileread(fullfile(out,'SMOKE_RECEIPT.json')));
assert(strcmp(smoke.Status,'PASS')&&strcmp(smoke.RunSignature,sig),'Current smoke required');
assert(ismember(mode,{'all','formal'}),'Mode must be all, tests, smoke or formal');
started=tic;allM=cell(height(T),1);allQ=allM;allV=allM;sourceRows=allM;
recordsDir=fullfile(out,'records');if ~isfolder(recordsDir),mkdir(recordsDir);end
reused=0;
for i=1:height(T)
    dest=fullfile(recordsDir,T.RecordID(i));if ~isfolder(dest),mkdir(dest);end
    matfile=fullfile(dest,'result.mat');done=fullfile(dest,'COMPLETE.json');valid=false;
    if isfile(done)&&isfile(matfile)
        old=jsondecode(fileread(done));
        valid=strcmp(old.RunSignature,sig)&&strcmp(old.InputSHA256,T.NumericFileSHA256(i))&&...
            strcmp(old.ResultSHA256,dtstudy.hash(matfile))&&...
            strcmp(T.NumericFileSHA256(i),dtstudy.hash(fullfile(project,T.SourceRelativePath(i))));
    end
    if valid,s=load(matfile,'A');A=s.A;reused=reused+1;
    else,A=analyze_record(T(i,:),P,P.WindowSamples,project,stage);write_record(A,dest,sig);
    end
    allM{i}=A.Metrics;allQ{i}=A.QueryMetrics;allV{i}=A.Verification;
    sourceRows{i}=struct('RecordID',T.RecordID(i),'Dataset',T.Dataset(i),'Group',T.Group(i),...
        'SourceSHA256',T.NumericFileSHA256(i),'Samples',A.QC.N,'Duration',A.QC.Duration,...
        'FormalOriginScaleMatched',A.FormalOriginScaleMatched,'FormalResultSHA256',A.FormalResultSHA256);
    fprintf('%2d/%d %s N=%d composition max %.3g\n',i,height(T),T.RecordID(i),A.QC.N,max(A.Verification.CompositionScaledError));
end
Metrics=vertcat(allM{:});QueryMetrics=vertcat(allQ{:});Verification=vertcat(allV{:});
Sources=struct2table(vertcat(sourceRows{:}));
assert(height(Metrics)==540&&height(QueryMetrics)==8640&&height(Verification)==180);
assert(all(Verification.SharedAllEdgesExactlyOnce)&&all(Verification.DisjointEdgeCountCorrect));
assert(all(Verification.CompositionScaledError<=P.DiagnosticThresholds.CompositionScaledAbsolute));
assert(all(Verification.BlockFinalizationScaledError<=P.DiagnosticThresholds.CompositionScaledAbsolute));
writetable(Metrics,fullfile(out,'record_metrics.csv'));
writetable(QueryMetrics,fullfile(out,'directional_values.csv'));
writetable(Verification,fullfile(out,'composition_consistency.csv'));
writetable(Sources,fullfile(out,'source_manifest.csv'));
Summary=summarize(Metrics);
writetable(Summary,fullfile(out,'summary.csv'));
save(fullfile(out,'shared_endpoint_control.mat'),'Metrics','QueryMetrics','Verification','Sources','Summary','P','psha','sig','-v7.3');
outputs={'record_metrics.csv','directional_values.csv','composition_consistency.csv','source_manifest.csv','summary.csv','shared_endpoint_control.mat'};
hashes=struct('File',{},'SHA256',{});
for i=1:numel(outputs),hashes(i)=struct('File',outputs{i},'SHA256',dtstudy.hash(fullfile(out,outputs{i})));end
receipt=struct('Status','PASS','AnalysisID',P.AnalysisID,'MATLAB',version,'Platform',computer,...
    'ProtocolSHA256',psha,'RunSignature',sig,'RecordCount',height(T),'MetricRows',height(Metrics),...
    'DirectionalRows',height(QueryMetrics),'ImplementationRows',height(Verification),...
    'SourceCounts',P.SourceCounts,'ReusedRecords',reused,'ElapsedSeconds',toc(started),...
    'MaximumCompositionScaledError',max(Verification.CompositionScaledError),...
    'MaximumBlockFinalizationScaledError',max(Verification.BlockFinalizationScaledError),...
    'SharedEdgeCoverageFailures',sum(~Verification.SharedAllEdgesExactlyOnce),...
    'NewHoldout',false,'NoGeometricEnvelopeUsed',true,...
    'DecisionScope','Maximum J among the same 16 unit-gain fixed anchor directions',...
    'TimingScope','Total elapsed time for this comparison',...
    'Outputs',hashes);
dtstudy.json(fullfile(out,'RUN_RECEIPT.json'),receipt);
fprintf('SHARED-ENDPOINT PASS: %d records, %d direct values, %.3f s\n',height(T),height(QueryMetrics),receipt.ElapsedSeconds);
MAKE_SHARED_ENDPOINT_FIGURE;
end
function T=load_sources(stage)
vars={'RecordID','Dataset','Group','SourceRelativePath','NumericFileSHA256','Samples','SourceFormat','Units','Channels','AnalysisRole'};
A=readtable(fullfile(stage,'00_data','manifest_existing.csv'),'TextType','string',...
    'Delimiter',',','NumHeaderLines',0,'ReadVariableNames',true,'VariableNamingRule','preserve');
B=readtable(fullfile(stage,'00_data','external_manifest_portable.csv'),'TextType','string',...
    'Delimiter',',','NumHeaderLines',0,'ReadVariableNames',true,'VariableNamingRule','preserve');
T=[A(:,vars);B(:,vars)];
end
function A=analyze_record(row,P,windows,project,stage)
[~,Y,QC]=dtstudy.read_record(row,project);
origin=Y(1,:);scale=max(1,max(abs(origin)));X=(Y-origin)/scale;
theta=P.AnchorAngles(:);m=P.Exponents(:)';Z=X*[cos(theta),sin(theta)]';
J0=dtstudy.truth(Z,m);assert(all(isfinite(J0),'all')&&all(J0>=0,'all'));
formal=fullfile(stage,'04_results','formal','records',row.RecordID,'result.mat');
matched=false;formalSHA="not_available";
if isfile(formal)
    F=load(formal,'meta','Record');
    assert(isequal(F.meta.origin,origin)&&F.meta.scale==scale,'Formal normalization differs');
    assert(strcmp(F.Record.NumericFileSHA256,row.NumericFileSHA256));
    matched=true;formalSHA=string(dtstudy.hash(formal));
end
M={};Q={};V={};im=0;iq=0;iv=0;
for W=windows(:)'
    C=control_values(Z,m,W);
    peak=max(max(J0,[],1),realmin);
    for mi=1:numel(m)
        iv=iv+1;V{iv}=struct('RecordID',row.RecordID,'Dataset',row.Dataset,'WindowSamples',W,...
            'Exponent',m(mi),'Samples',size(X,1),'Blocks',C.Blocks,...
            'DisjointEdges',C.DisjointEdges,'SharedEdges',C.SharedEdges,...
            'DisjointEdgeCountCorrect',C.DisjointEdgeCountCorrect,...
            'SharedAllEdgesExactlyOnce',C.SharedAllEdgesExactlyOnce,...
            'CompositionScaledError',max(abs([C.ComposedDisjoint(:,mi);C.ComposedShared(:,mi)]-[J0(:,mi);J0(:,mi)]))/peak(mi),...
            'BlockFinalizationScaledError',C.BlockFinalizationMaximumError(mi)/peak(mi));
    end
    methods=["whole_record","disjoint_reset","shared_endpoint_reset"];
    values={J0,C.Disjoint,C.Shared};
    for a=1:numel(methods)
        for mi=1:numel(m)
            jt=J0(:,mi);jh=values{a}(:,mi);
            d=direct_metrics(jt,jh,P.DiagnosticThresholds.TruthTieRelative);
            r=rmfield(d,{'SignedError','RelativeError','UnflooredRelativeError'});
            r.RecordID=row.RecordID;r.Dataset=row.Dataset;r.Group=row.Group;r.Method=methods(a);
            r.WindowSamples=W;r.Exponent=m(mi);r.K=numel(theta);r.Samples=size(X,1);r.Duration=QC.Duration;
            r.DirectJ5PercentPass=r.WorstRelativeError<=P.DiagnosticThresholds.JRelative;
            r.DirectRegret1PercentPass=r.ObservedRegret<=P.DiagnosticThresholds.Regret;
            r.DirectJointPass=r.DirectJ5PercentPass&&r.DirectRegret1PercentPass;
            im=im+1;M{im}=r;
            iq=iq+1;Q{iq}=table(repmat(row.RecordID,numel(theta),1),repmat(row.Dataset,numel(theta),1),...
                repmat(methods(a),numel(theta),1),repmat(W,numel(theta),1),repmat(m(mi),numel(theta),1),...
                (1:numel(theta))',theta,jt,jh,d.SignedError,d.RelativeError,d.UnflooredRelativeError,...
                'VariableNames',{'RecordID','Dataset','Method','WindowSamples','Exponent','AnchorIndex','Theta',...
                'TruthJ','ResetJ','SignedErrorJ','AbsoluteRelativeErrorFloored','UnflooredAbsoluteRelativeError'});
        end
    end
end
A=struct('Record',row,'QC',QC,'Origin',origin,'Scale',scale,'Jtrue',J0,...
    'Metrics',struct2table(vertcat(M{:})),'QueryMetrics',vertcat(Q{:}),...
    'Verification',struct2table(vertcat(V{:})),'FormalOriginScaleMatched',matched,'FormalResultSHA256',formalSHA);
end
function C=control_values(Z,m,W)
N=size(Z,1);K=size(Z,2);starts=1:W:N;B=numel(starts);
D=zeros(K,numel(m));H=D;CD=D;CH=D;
RD=cell(B,K);RH=cell(B,K);edgeD=zeros(max(0,N-1),1);edgeH=edgeD;
blockerr=zeros(1,numel(m));
for b=1:B
    first=starts(b);last=min(N,first+W-1);firstShared=max(1,first-1);
    iz=first:last;ih=firstShared:last;
    if first<last,edgeD(first:last-1)=edgeD(first:last-1)+1;end
    if firstShared<last,edgeH(firstShared:last-1)=edgeH(firstShared:last-1)+1;end
    dj=dtstudy.truth(Z(iz,:),m);hj=dtstudy.truth(Z(ih,:),m);D=D+dj;H=H+hj;
    for k=1:K
        [c,r]=dtarchive.reduce4(Z(iz,k),m);CD(k,:)=CD(k,:)+c;RD{b,k}=r;
        blockerr=max(blockerr,abs(c+dtstudy.truth(r,m)-dj(k,:)));
        [c,r]=dtarchive.reduce4(Z(ih,k),m);CH(k,:)=CH(k,:)+c;RH{b,k}=r;
        blockerr=max(blockerr,abs(c+dtstudy.truth(r,m)-hj(k,:)));
    end
end
for k=1:K
    CD(k,:)=CD(k,:)+dtstudy.truth(vertcat(RD{:,k}),m);
    CH(k,:)=CH(k,:)+dtstudy.truth(vertcat(RH{:,k}),m);
end
C=struct('Disjoint',D,'Shared',H,'ComposedDisjoint',CD,'ComposedShared',CH,...
    'Blocks',B,'DisjointEdges',sum(edgeD),'SharedEdges',sum(edgeH),...
    'DisjointEdgeCountCorrect',sum(edgeD)==N-B&&all(edgeD<=1),...
    'SharedAllEdgesExactlyOnce',all(edgeH==1)&&sum(edgeH)==N-1,...
    'BlockFinalizationMaximumError',blockerr);
end
function d=direct_metrics(truth,estimated,tieRelative)
peak=max(truth);den=max(truth,max(realmin,1e-10*peak));err=estimated-truth;
relative=abs(err)./den;unfloored=zeros(size(truth));pos=truth>0;
unfloored(pos)=abs(err(pos))./truth(pos);unfloored(~pos&err~=0)=Inf;
[~,best]=max(truth);[~,chosen]=max(estimated);regret=0;
if peak>0,regret=max(0,1-truth(chosen)/peak);end
ties=truth>=peak-tieRelative*max(peak,realmin);
d=struct('WorstRelativeError',max(relative),'MedianRelativeError',median(relative),...
    'WorstUnderestimateRelative',max(max(0,-err)./den),'WorstOverestimateRelative',max(max(0,err)./den),...
    'WorstPeakNormalizedError',max(abs(err))/max(peak,realmin),...
    'WorstUnflooredRelativeError',max(unfloored),'NearZeroTruthDirections',sum(truth<=1e-10*peak),...
    'ReferenceWinner',best,'ChosenDirection',chosen,'RawWinnerChanged',chosen~=best,...
    'WinnerChangedOutsideTruthTie',~ties(chosen),'TruthTieCount',sum(ties),'ObservedRegret',regret,...
    'SignedError',err,'RelativeError',relative,'UnflooredRelativeError',unfloored);
end
function U=unit_checks(P)
cases={[0],[0;1],[0;0],[0;3;1;2;0],[1;1;-2;2;-2;1],randn(17,1)};
windows=[1 2 3 8 32];m=P.Exponents(:)';checks=0;maxerr=0;maxblock=0;
for c=1:numel(cases)
    z=cases{c};truth=dtstudy.truth(z,m);peak=max(truth,realmin);
    for W=windows
        a=control_values(z,m,W);assert(a.SharedAllEdgesExactlyOnce&&a.DisjointEdgeCountCorrect);
        e=max(abs([a.ComposedDisjoint;a.ComposedShared]-truth)./peak,[],'all');
        assert(e<=P.DiagnosticThresholds.CompositionScaledAbsolute);
        maxerr=max(maxerr,e);maxblock=max(maxblock,max(a.BlockFinalizationMaximumError./peak));checks=checks+1;
    end
end
a=control_values([0;1],m,1);assert(all(a.Disjoint==0)&&all(a.Shared==.5));
b=control_values([0;3;1;2;0],m,3);whole=3.^m+1;
shared=.5*(3.^m+2*2.^m+1);
assert(all(abs(dtstudy.truth([0;3;1;2;0],m)-whole)<1e-12));
assert(all(abs(b.Shared-shared)<1e-12)&&all(b.Shared<whole));
U=struct('Status','PASS','SequenceWindowCases',checks,'AnalyticExamples',2,...
    'MaximumCompositionScaledError',maxerr,'MaximumBlockFinalizationScaledError',maxblock,...
    'EdgeOnlyExample','[0,1], W=1: disjoint=0, shared=whole=0.5 for m=3,5',...
    'PrematureClosureExample','[0,3,1,2,0], W=3: whole=3^m+1, shared=(3^m+2*2^m+1)/2',...
    'Scope','New partition/edge accounting and independent composition checks; existing rainflow implementation verification remains separately documented');
end
function write_record(A,dest,sig)
save(fullfile(dest,'result.mat'),'A','-v7.3');
writetable(A.Metrics,fullfile(dest,'record_metrics.csv'));
writetable(A.QueryMetrics,fullfile(dest,'directional_values.csv'));
writetable(A.Verification,fullfile(dest,'composition_consistency.csv'));
dtstudy.json(fullfile(dest,'COMPLETE.json'),struct('Status','PASS','RunSignature',sig,...
    'InputSHA256',char(A.Record.NumericFileSHA256),'ResultSHA256',dtstudy.hash(fullfile(dest,'result.mat'))));
end
function S=summarize(M)
rows={};i=0;datasets=["all";unique(M.Dataset,'stable')];
for ds=datasets',for method=["whole_record","disjoint_reset","shared_endpoint_reset"]
    for W=[128 512 2048],for m=[3 5]
        z=M(M.Method==method&M.WindowSamples==W&M.Exponent==m,:);
        if ds~="all",z=z(z.Dataset==ds,:);end
        i=i+1;rows{i}=struct('Dataset',ds,'Method',method,'WindowSamples',W,'Exponent',m,...
            'Records',height(z),'MedianWorstRelativeError',median(z.WorstRelativeError),...
            'MaximumWorstRelativeError',max(z.WorstRelativeError),...
            'MedianWorstUnderestimateRelative',median(z.WorstUnderestimateRelative),...
            'MedianWorstOverestimateRelative',median(z.WorstOverestimateRelative),...
            'DirectJ5PercentPasses',sum(z.DirectJ5PercentPass),...
            'RawWinnerChanges',sum(z.RawWinnerChanged),...
            'WinnerChangesOutsideTruthTie',sum(z.WinnerChangedOutsideTruthTie),...
            'PositiveRegrets',sum(z.ObservedRegret>1e-12),...
            'RegretsAboveOnePercent',sum(z.ObservedRegret>.01),...
            'MedianRegret',median(z.ObservedRegret),'MaximumRegret',max(z.ObservedRegret),...
            'DirectJointPasses',sum(z.DirectJointPass));
    end,end
end,end
S=struct2table(vertcat(rows{:}));
end
