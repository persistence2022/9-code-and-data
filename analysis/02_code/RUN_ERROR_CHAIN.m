function RUN_ERROR_CHAIN
code=fileparts(mfilename('fullpath'));stage=fileparts(code);project=fileparts(stage);
addpath(code,fullfile(code,'vendor'));out=fullfile(stage,'04_results','error_chain');if ~isfolder(out),mkdir(out);end
formal=fullfile(stage,'04_results','formal');C=jsondecode(fileread(fullfile(formal,'CONFIG_EXECUTED.json')));T=readtable(fullfile(formal,'all_metrics.csv'),'TextType','string');
eligible=unique(T.RecordID(T.WindowSamples==128&T.Method=="anchor_residual"));ids=string(C.SensitivityRecordIDs);ids=ids(ismember(ids,eligible));assert(numel(ids)==30);
design=struct('AnalysisID','ERROR_CHAIN','Role','Exploratory reanalysis of previously evaluated sources','RecordIDs',ids,'K',[16 32],'Window',512,'Methods',{{'uniform','adaptive'}},'Exponents',[3 5],'QueryAngles',C.QueryAngles,'Definition','Full observed sample error E=X-A, including every connecting edge in chronological order','Chain',{{'absolute root difference','rainflow root of projected full error','projected amplitude and total-variation bound','stored paired-amplitude and block-variation bound'}},'NumericalGuard','1e-9 times max(1, full-record maximum root) for each exponent','Interpretation','Diagnostic decomposition using the aligned original samples for every component except the radius decoded from the stored summaries');
protocol=fullfile(stage,'01_protocol','ERROR_CHAIN_DESIGN.json');dtstudy.json(protocol,design);
rows={};sources=struct('RecordID',{},'ResultSHA256',{},'InputSHA256',{});artifacts=struct('Path',{},'SHA256',{});rr=0;started=tic;violations=zeros(1,3);strict=zeros(1,3);maxNegative=zeros(1,3);interpError=0;interpRootError=0;maxBoundParameterDifference=0;
for i=1:numel(ids)
 folder=fullfile(formal,'records',ids(i));s=load(fullfile(folder,'result.mat'),'Record','Jtrue','rhoTrue','meta');[t,Y]=dtstudy.read_record(s.Record,project);X=(Y-s.meta.origin)/s.meta.scale;n=numel(t);V=[cos(C.QueryAngles(:)),sin(C.QueryAngles(:))];
 sources(end+1)=struct('RecordID',char(ids(i)),'ResultSHA256',dtstudy.hash(fullfile(folder,'result.mat')),'InputSHA256',char(s.Record.NumericFileSHA256));
 for K=[16 32]
  for method=["uniform","adaptive"]
   binary=sprintf('%s_W512_K%d.bin',method,K);audit=[binary '.summary.mat'];for nm={binary,audit},file=fullfile(folder,nm{1});hh=dtstudy.hash(file);artifacts(end+1)=struct('Path',file,'SHA256',hh);end
   a=load(fullfile(folder,audit),'sourceIndices');A=zeros(size(X));storedEpsilon=0;storedTV=0;parts=cell(numel(a.sourceIndices),1);starts=1:512:n;
   fid=fopen(fullfile(folder,binary),'r','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));fseek(fid,64,'bof');
   for b=1:numel(starts)
    ix=starts(b):min(n,starts(b)+511);local=a.sourceIndices{b};len=fread(fid,1,'uint32');nk=fread(fid,2,'uint32');storedEV=fread(fid,2,'double');vertices=reshape(fread(fid,2*nk(2),'double'),2,[])';assert(len==24+16*nk(2)&&nk(1)==numel(ix)&&isequal(vertices,X(ix(local),:)));if numel(ix)==1,A(ix,:)=vertices;else,A(ix,:)=interp1(t(ix(local)),vertices,t(ix),'linear');end
    e=X(ix,:)-A(ix,:);epCheck=max(sqrt(sum(e.^2,2)));tvCheck=sum(sqrt(sum(diff(e).^2,2)))+norm(e(1,:))+norm(e(end,:));maxBoundParameterDifference=max(maxBoundParameterDifference,max(abs(storedEV-[epCheck;tvCheck])));storedEpsilon=max(storedEpsilon,storedEV(1));storedTV=storedTV+storedEV(2);parts{b}=vertices;
   end
   assert(isempty(fread(fid,1,'*uint8')));clear cleanup;
   E=X-A;[Jh,rh]=dtstudy.truth(A*V',[3 5]);[Jv,rv]=dtstudy.truth(vertcat(parts{:})*V',[3 5]);[~,re]=dtstudy.truth(E*V',[3 5]);interpRootError=max(interpRootError,max(abs(rh-rv),[],'all'));
   interpError=max(interpError,max(abs(Jh-Jv)./max(1,abs(Jv)),[],'all'));
   ev=E*V';ep=max(abs(ev),[],1)';tv=sum(abs(diff(ev)),1)';
   for mi=1:2
    m=[3 5];m=m(mi);observed=abs(s.rhoTrue(:,mi)-rh(:,mi));directional=((2*ep).^(m-1).*tv/2).^(1/m);isotropic=((2*storedEpsilon)^(m-1)*storedTV/2)^(1/m);normRoot=max(s.rhoTrue(:,mi));guard=1e-9*max(1,normRoot);
    slack=[re(:,mi)-observed,directional-re(:,mi),isotropic-directional];strict=strict+sum(slack<0,1);maxNegative=max(maxNegative,max(max(0,-slack),[],1));violations=violations+sum(slack < -guard,1);
    formalRow=T(T.RecordID==ids(i)&T.Method=="wave_"+method&T.K==K&T.WindowSamples==512&T.Exponent==m,:);assert(height(formalRow)==1);assert(abs(formalRow.RootBound-isotropic)<=guard);
    nn=numel(ep);q=table(repmat(ids(i),nn,1),repmat(s.Record.Dataset,nn,1),repmat(s.Record.Group,nn,1),repmat(method,nn,1),repmat(K,nn,1),repmat(m,nn,1),C.QueryAngles(:),observed,re(:,mi),directional,repmat(isotropic,nn,1),repmat(normRoot,nn,1),s.rhoTrue(:,mi),rh(:,mi),'VariableNames',{'RecordID','Dataset','Group','Method','K','Exponent','Theta','ActualRootDifference','ErrorRoot','ProjectedTVBound','StoredPairedBound','RecordRootScale','TrueRoot','ReconstructedRoot'});
    q.TriangleSlack=(q.ErrorRoot-q.ActualRootDifference)/max(realmin,normRoot);q.VariationSlack=(q.ProjectedTVBound-q.ErrorRoot)/max(realmin,normRoot);q.DirectionSlack=(q.StoredPairedBound-q.ProjectedTVBound)/max(realmin,normRoot);q.TotalSlack=(q.StoredPairedBound-q.ActualRootDifference)/max(realmin,normRoot);
    rr=rr+1;rows{rr}=q;
   end
  end
 end
 fprintf('Error chain %d/30 %s\n',i,ids(i));
end
Q=vertcat(rows{:});writetable(Q,fullfile(out,'query_error_chain.csv'));assert(all(violations==0),'Full error-chain inequality failed');assert(interpError<1e-9,'Stored-vertex and sampled interpolation rainflow mismatch');
receipt=struct('Status','PASS','MATLAB',version,'Records',numel(ids),'ConfigurationExponentRows',rr,'DirectionalChecks',height(Q),'ChainInequalityChecks',3*height(Q),'Violations',violations,'StrictViolations',strict,'MaxNegativeSlackRootUnits',maxNegative,'MaxInterpolationVsVerticesScaledJError',interpError,'MaxInterpolationVsVerticesAbsoluteRootError',interpRootError,'MaxStoredVsRecomputedBoundParameterDifference',maxBoundParameterDifference,'FormalConfigSHA256',dtstudy.hash(fullfile(formal,'CONFIG_EXECUTED.json')),'FormalMetricsSHA256',dtstudy.hash(fullfile(formal,'all_metrics.csv')),'ElapsedSeconds',toc(started),'Sources',sources,'ArchiveArtifacts',artifacts,'CodeSHA256',dtstudy.hash(mfilename('fullpath')+".m"),'SourceStatus','Previously evaluated sources; diagnostic reanalysis');dtstudy.json(fullfile(out,'RUN_RECEIPT.json'),receipt);
MAKE_ERROR_CHAIN_FIGURE;
end
