function receipt = RUN_EXACT_STUDY(cfg)
if nargin<1,cfg=struct;end
code=fileparts(mfilename('fullpath'));stage=fileparts(code);project=fileparts(stage);
if isfield(cfg,'ProjectRoot'),project=cfg.ProjectRoot;end
if isfield(cfg,'StageRoot'),stage=cfg.StageRoot;end
cfg=default(cfg,'Resume',true);cfg=default(cfg,'RunSynthetic',true);cfg=default(cfg,'RunRecords',true);cfg=default(cfg,'AdditionalManifest',fullfile(stage,'00_data','external_manifest_portable.csv'));cfg=default(cfg,'MaxRecords',Inf);cfg=default(cfg,'OutputDir',fullfile(stage,'04_results','exact'));
addpath(code);out=cfg.OutputDir;if ~exist(out,'dir'),mkdir(out);end
protocol=fullfile(stage,'01_protocol','core_exact_reanalysis_protocol.json');
assert(isfile(protocol),'The exact analysis protocol is required.');
sources=dir(fullfile(code,'+dtarchive','*.m'));sourceHashes=cell(numel(sources)+2,2);
for k=1:numel(sources),sourceHashes(k,:)={sources(k).name,hashfile(fullfile(sources(k).folder,sources(k).name))};end
sourceHashes(end-1,:)={'RUN_EXACT_STUDY.m',hashfile([mfilename('fullpath') '.m'])};sourceHashes(end,:)={'core_exact_reanalysis_protocol.json',hashfile(protocol)};
codekey=hashtext(jsonencode(sourceHashes));started=tic;summaryRows={};metricTables={};decisionTables={};resumed=0;processed=0;
if cfg.RunRecords
 manifest=fullfile(project,'selection','03_pilot','selected_records.csv');T=readmanifest(manifest);
 if strlength(string(cfg.AdditionalManifest))>0
  U=readmanifest(cfg.AdditionalManifest);
  if ismember('SourceRelativePath',U.Properties.VariableNames),U.DataPath=U.SourceRelativePath;end
  for j=1:numel(T.Properties.VariableNames)
   name=T.Properties.VariableNames{j};
   if ~ismember(name,U.Properties.VariableNames)
    if isstring(T.(name)),U.(name)=repmat("",height(U),1);else,U.(name)=nan(height(U),1);end
   elseif isstring(T.(name)),U.(name)=string(U.(name));
   elseif isnumeric(T.(name)) && isstring(U.(name)),U.(name)=str2double(U.(name));end
  end
  T=[T;U(:,T.Properties.VariableNames)];
 end
 T=T(1:min(height(T),cfg.MaxRecords),:);T.AnalysisRole=repmat("reanalysis_exposed",height(T),1);
 assert(numel(unique(T.RecordID))==height(T),'Record IDs must be unique.');writetable(T,fullfile(out,'selected_records.csv'));
 for r=1:height(T)
  row=T(r,:);row.DataPath=string(fullfile(project,row.DataPath));datahash=hashfile(char(row.DataPath));assert(strcmpi(datahash,char(row.NumericFileSHA256)),'Input hash mismatch.');
  [t,Y]=loadprefix(row,64);origin=Y(1,:);scale=max(1,max(abs(origin)));X=(Y-origin)/scale;
  assert(all(isfinite(X),'all')&&all(diff(t)>0));
  for N=[8 16 32]
   metadata=table2struct(row);metadata=rmfield(metadata,'DataPath');metadatahash=hashtext(jsonencode(metadata));
   cachekey=hashtext(jsonencode({codekey,datahash,metadatahash,N}));folder=fullfile(out,'cache',[char(row.RecordID) '_n' num2str(N) '_' cachekey(1:16)]);
   if ~exist(folder,'dir'),mkdir(folder);end
   cachefile=fullfile(folder,'result.mat');receiptfile=fullfile(folder,'cache_receipt.json');
   if cfg.Resume && validcache(receiptfile,cachekey,codekey,datahash,metadatahash)
    q=load(cachefile,'S','Metrics','Decisions');S=q.S;Metrics=q.Metrics;Decisions=q.Decisions;resumed=resumed+1;
   else
    [S,Metrics,Decisions,artifacts]=recordcase(row,t,X,origin,scale,N,folder);
    save(cachefile,'S','Metrics','Decisions');artifacts=[artifacts;{cachefile}];A=cell(numel(artifacts),1);
    for j=1:numel(artifacts),[~,b,e]=fileparts(artifacts{j});fi=dir(artifacts{j});A{j}=struct('RelativePath',[b e],'Bytes',fi.bytes,'SHA256',hashfile(artifacts{j}));end
    writejson(receiptfile,struct('ReceiptFormat',2,'CacheKey',cachekey,'CodeKey',codekey,'InputSHA256',datahash,'MetadataSHA256',metadatahash,'Artifacts',{A},'Status','PASS'));processed=processed+1;
   end
   summaryRows{end+1}=S;metricTables{end+1}=Metrics;decisionTables{end+1}=Decisions;
  end
  fprintf('Exact prefixes completed %d/%d: %s\n',r,height(T),row.RecordID);
 end
 S=struct2table([summaryRows{:}]);M=vertcat(metricTables{:});D=vertcat(decisionTables{:});
 writetable(S,fullfile(out,'exact_record_summary.csv'));writetable(M,fullfile(out,'exact_query_metrics.csv'));writetable(D,fullfile(out,'exact_decisions.csv'));
else
 S=table;M=table;D=table;
end
if cfg.RunSynthetic,C=complexity(out);writetable(C,fullfile(out,'synthetic_complexity.csv'));else,C=table;end
receipt=struct('Status','PASS','MATLABVersion',version,'CodeKey',codekey,'CodeAndProtocolHashes',{sourceHashes},'Configuration',cfg,'RecordWindowCases',height(S),'QueryMetricRows',height(M),'DecisionRows',height(D),'SyntheticCases',height(C),'NewlyComputedCases',processed,'VerifiedCacheCases',resumed,'ElapsedSeconds',toc(started),'Scope','Reanalysis of previously evaluated fixed prefixes and prescribed synthetic seeds. Numerical discrepancies and computational costs are evaluated on these inputs. Event core and optional raw guard are reported separately.');
receipt.ConeMixedFailureRows=0;if ~isempty(S),receipt.ConeMixedFailureRows=sum(S.ConeMixedFailureRows);end
receipt.SyntheticConeMixedFailureRows=0;if ~isempty(C),receipt.SyntheticConeMixedFailureRows=sum(C.ConeMixedFailureRows);end
if receipt.ConeMixedFailureRows+receipt.SyntheticConeMixedFailureRows>0,receipt.Status='NUMERICAL_EXCEPTIONS_RETAINED';end
writejson(fullfile(out,'EXACT_STUDY_RECEIPT.json'),receipt);disp(receipt);
end
function [S,Metrics,Decisions,artifacts]=recordcase(row,t,X,origin,scale,N,folder)
m=[3 5];n=size(X,1);starts=1:N:n;stops=min(starts+N-1,n);W=numel(starts);states=cell(W,1);build=tic;
for k=1:W,states{k}=dtarchive.encode_exact(X(starts(k):stops(k),:),m);end
buildSeconds=toc(build);coneStates=cell(W,1);build=tic;
for k=1:W,coneStates{k}=dtarchive.encode_cone(X(starts(k):stops(k),:),m);end
coneBuildSeconds=toc(build);meta=[origin scale t(1) median(diff(t))];
corepath=fullfile(folder,'core_record.dtrec');guardpath=fullfile(folder,'guard_record.dtrec');conepath=fullfile(folder,'cone_record.dtrec');rawpath=fullfile(folder,'raw_record.dtraw');zippath=fullfile(folder,'raw_record.zip');
corebytes=pack(corepath,states,false,n,meta,folder);guardbytes=pack(guardpath,states,true,n,meta,folder);conebytes=pack(conepath,coneStates,false,n,meta,folder,'cone');rawbytes=writeraw(rawpath,X,meta);
zip(zippath,{'raw_record.dtraw'},folder);q=dir(zippath);zipbytes=q.bytes;
decode=tic;core=unpack(corepath,folder);coreDecode=toc(decode);decode=tic;guard=unpack(guardpath,folder);guardDecode=toc(decode);decode=tic;cone=unpack(conepath,folder);coneDecode=toc(decode);
Xread=readraw(rawpath);assert(isequal(Xread,X));
a=[((0:63)'+sqrt(2)/10)*pi/64;((0:15)'+sqrt(3)/10)*pi/16];V=[cos(a),sin(a)];
truth=zeros(80,2);coreJ=truth;guardJ=truth;coneJ=truth;resetJ=truth;sharedResetJ=truth;guardCalls=0;boundaryCalls=0;retained=0;vectorWindows=0;barycentricClips=0;
tt=tic;for j=1:80,truth(j,:)=dtarchive.range_cost(Xread*V(j,:)',m);end;directSeconds=toc(tt);
tt=tic;for j=1:80,[coreJ(j,:),ii]=dtarchive.merge_exact(core,V(j,:));retained=retained+ii.RetainedScalarSamples;boundaryCalls=boundaryCalls+ii.NearBoundaryWindows;end;coreQuery=toc(tt);
tt=tic;for j=1:80,[guardJ(j,:),ii]=dtarchive.merge_exact(guard,V(j,:));guardCalls=guardCalls+ii.GuardWindows;end;guardQuery=toc(tt);
tt=tic;for j=1:80,[coneJ(j,:),ii]=dtarchive.merge_cone(cone,V(j,:));vectorWindows=vectorWindows+ii.RangeVectorWindows;barycentricClips=barycentricClips+ii.ClippedBarycentricWindows;end;coneQuery=toc(tt);
tt=tic;
for j=1:80
 for k=1:W
  resetJ(j,:)=resetJ(j,:)+dtarchive.range_cost(X(starts(k):stops(k),:)*V(j,:)',m);
  sharedResetJ(j,:)=sharedResetJ(j,:)+dtarchive.range_cost(X(max(1,starts(k)-1):stops(k),:)*V(j,:)',m);
 end
end
ablationSeconds=toc(tt);maxTruth=max(truth,[],1);den=max(1,maxTruth);ce=max(abs(coreJ-truth)./den,[],'all');ge=max(abs(guardJ-truth)./den,[],'all');coe=max(abs(coneJ-truth)./den,[],'all');assert(ce<1e-9&&ge<1e-9&&coe<1e-9,'Exact representation failed declared numerical tolerance.');
events=0;patterns=0;pointunion=0;closedpairs=0;activechanges=0;
for k=1:W
 s=states{k};events=events+numel(s.Angles);pointunion=pointunion+size(s.Points,1);closedpairs=closedpairs+sum(double(s.PairCounts));keys=cellfun(@(x)sprintf('%u,',x),s.Residuals,'UniformOutput',false);patterns=patterns+numel(unique(keys));
 E=numel(s.Angles);for j=1:E,jj=mod(j,E)+1;activechanges=activechanges+~strcmp(s.DiagnosticTopologyKeys{j},s.DiagnosticTopologyKeys{jj});end
end
S=struct('RecordID',row.RecordID,'Dataset',row.Dataset,'Group',row.Group,'ClipSamples',n,'ChunkSamples',N,'Chunks',W,'FirstTime',t(1),'LastTime',t(end),'Origin1',origin(1),'Origin2',origin(2),'CommonScale',scale,'EventsTotal',events,'ChangingReductionTopologyBoundaries',activechanges,'DistinctResidualPatternsPerChunkSum',patterns,'CorePointsPerChunkSum',pointunion,'ClosedPairsAcrossAllStates',closedpairs,'CoreBytes',corebytes,'GuardBytes',guardbytes,'GuardAdditionalBytes',guardbytes-corebytes,'RawBytes',rawbytes,'RawZIPBytes',zipbytes,'BuildSeconds',buildSeconds,'CoreDecodeSeconds',coreDecode,'GuardDecodeSeconds',guardDecode,'CoreQuerySeconds',coreQuery,'GuardQuerySeconds',guardQuery,'DirectQuerySeconds',directSeconds,'ResetAblationSeconds',ablationSeconds,'CoreMaximumScaledJError',ce,'GuardMaximumScaledJError',ge,'CoreNegativeJCount',sum(coreJ<0,'all'),'GuardNegativeJCount',sum(guardJ<0,'all'),'GuardCalls',guardCalls,'NearBoundaryCalls',boundaryCalls,'QueriedResidualSamplesSum',retained);
S.ConeOriginalEventCount=sum(cellfun(@(s)s.OriginalEventCount,coneStates));S.ConeEffectiveEventCount=sum(cellfun(@(s)s.EffectiveEventCount,coneStates));S.ConeCorePointsPerChunkSum=sum(cellfun(@(s)size(s.Points,1),coneStates));S.ConeBytes=conebytes;S.ConeToRawByteRatio=conebytes/rawbytes;S.ConeBuildSeconds=coneBuildSeconds;S.ConeDecodeSeconds=coneDecode;S.ConeQuerySeconds=coneQuery;S.ConeMaximumScaledJError=coe;S.ConeNegativeJCount=sum(coneJ<0,'all');S.ConeRangeVectorWindows=vectorWindows;S.ConeClippedBarycentricWindows=barycentricClips;S.ConeNegativeEndpointClips=sum(cellfun(@(s)s.NegativeEndpointClips,coneStates));S.ConeMaximumEndpointCorrection=max(cellfun(@(s)s.MaximumEndpointCorrection,coneStates));
S.AnalysisRole=row.AnalysisRole;S.CoreMixedFailureRows=sum(mixedfailure(coreJ,truth),'all');S.GuardMixedFailureRows=sum(mixedfailure(guardJ,truth),'all');S.ConeMixedFailureRows=sum(mixedfailure(coneJ,truth),'all');
rr=cell(160,1);di=cell(2,1);idx=0;
for h=1:2
 for j=1:80
  idx=idx+1;domain="future";qi=j;if j>64,domain="candidate";qi=j-64;end
  near=truth(j,h)<=1e-10*maxTruth(h);rden=max(truth(j,h),1e-10*maxTruth(h));if rden==0,rden=1;end
  rr{idx}=struct('RecordID',row.RecordID,'Dataset',row.Dataset,'Group',row.Group,'ChunkSamples',N,'Domain',domain,'Query',qi,'AngleRad',a(j),'Exponent',m(h),'DirectJ',truth(j,h),'CoreJ',coreJ(j,h),'GuardJ',guardJ(j,h),'ResetJ',resetJ(j,h),'SharedEndpointResetJ',sharedResetJ(j,h),'NearZero',near,'CoreRelativeJError',(coreJ(j,h)-truth(j,h))/rden,'GuardRelativeJError',(guardJ(j,h)-truth(j,h))/rden,'ResetRelativeJError',(resetJ(j,h)-truth(j,h))/rden,'SharedResetRelativeJError',(sharedResetJ(j,h)-truth(j,h))/rden,'CoreRelativeRootError',(max(0,coreJ(j,h))^(1/m(h))-truth(j,h)^(1/m(h)))/max(realmin,rden^(1/m(h))));
  rr{idx}.ConeJ=coneJ(j,h);rr{idx}.ConeRelativeJError=(coneJ(j,h)-truth(j,h))/rden;rr{idx}.ConeRelativeRootError=(max(0,coneJ(j,h))^(1/m(h))-truth(j,h)^(1/m(h)))/max(realmin,rden^(1/m(h)));
  rr{idx}.AnalysisRole=row.AnalysisRole;rr{idx}.RelativeErrorDenominator=rden;rr{idx}.ConeAbsoluteJError=abs(coneJ(j,h)-truth(j,h));rr{idx}.ConeUnflooredRelativeJError=(coneJ(j,h)-truth(j,h))/max(realmin,truth(j,h));rr{idx}.ConeMixedFailure=mixedfailure(coneJ(j,h),truth(j,h));rr{idx}.ConeAbsoluteRootError=abs(max(0,coneJ(j,h))^(1/m(h))-truth(j,h)^(1/m(h)));
 end
 tr=truth(65:80,h);[best,it]=max(tr);[~,ic]=max(coreJ(65:80,h));[~,ig]=max(guardJ(65:80,h));[~,ico]=max(coneJ(65:80,h));[~,ir]=max(resetJ(65:80,h));[~,is]=max(sharedResetJ(65:80,h));
 di{h}=struct('RecordID',row.RecordID,'Dataset',row.Dataset,'Group',row.Group,'ChunkSamples',N,'Exponent',m(h),'TrueSelected',it,'CoreSelected',ic,'GuardSelected',ig,'ResetSelected',ir,'SharedResetSelected',is,'CoreDirectRegret',regret(tr,ic,best),'GuardDirectRegret',regret(tr,ig,best),'ResetDirectRegret',regret(tr,ir,best),'SharedResetDirectRegret',regret(tr,is,best));
 di{h}.ConeSelected=ico;di{h}.ConeDirectRegret=regret(tr,ico,best);
end
Metrics=struct2table([rr{:}]);Decisions=struct2table([di{:}]);artifacts={corepath;guardpath;conepath;rawpath;zippath};
end
function C=complexity(out)
rng(20261018,'twister');folder=fullfile(out,'synthetic');if ~exist(folder,'dir'),mkdir(folder);end
rows={};q=0;
for N=[4 8 16 32 64]
 for type=1:3
  for repetition=1:3
   if type==1,a=linspace(0,4*pi,N)';phi=2*pi*rand;X=[sin(a+phi),.7*cos(1.3*a+phi)];kind="smooth_periodic";
   elseif type==2,X=randn(N,2);kind="independent_gaussian";
   else,X=randn(N,1)*[1 .5];kind="collinear_random";end
   writematrix(X,fullfile(folder,sprintf('%s_n%d_r%d_input.csv',kind,N,repetition)));
   s=dtarchive.encode_exact(X,[3 5]);path=fullfile(folder,sprintf('%s_n%d_r%d.dtex',kind,N,repetition));r=dtarchive.write_exact(path,s,'IncludeRawGuard',false);sr=dtarchive.read_exact(path);
   cs=dtarchive.encode_cone(X,[3 5]);cp=fullfile(folder,sprintf('%s_n%d_r%d.dtcn',kind,N,repetition));cr=dtarchive.write_cone(cp,cs);csr=dtarchive.read_cone(cp);
   cpRec=fullfile(folder,sprintf('%s_n%d_r%d_cone.dtrec',kind,N,repetition));coreRec=fullfile(folder,sprintf('%s_n%d_r%d_core.dtrec',kind,N,repetition));rawRec=fullfile(folder,sprintf('%s_n%d_r%d_raw.dtraw',kind,N,repetition));rawZip=fullfile(folder,sprintf('%s_n%d_r%d_raw.zip',kind,N,repetition));
   coreContainerBytes=pack(coreRec,{s},false,N,[0 0 1 0 1],folder);coneContainerBytes=pack(cpRec,{cs},false,N,[0 0 1 0 1],folder,'cone');rawContainerBytes=writeraw(rawRec,X,[0 0 1 0 1]);[~,rawName,rawExt]=fileparts(rawRec);zip(rawZip,{[rawName rawExt]},folder);zi=dir(rawZip);
   rr=unpack(coreRec,folder);sr=rr{1};rr=unpack(cpRec,folder);csr=rr{1};assert(isequal(readraw(rawRec),X));
   a=((0:63)'+sqrt(2)/10)*pi/64;truths=zeros(numel(a),2);values=truths;coneValues=truths;
   tt=tic;for j=1:numel(a),v=[cos(a(j));sin(a(j))];truths(j,:)=dtarchive.range_cost(X*v,[3 5]);end;directseconds=toc(tt);
   tt=tic;for j=1:numel(a),v=[cos(a(j));sin(a(j))];[c,res]=dtarchive.query_exact(sr,v);values(j,:)=c+dtarchive.range_cost(res,[3 5]);end;queryseconds=toc(tt);
   tt=tic;rangeVectorCalls=0;for j=1:numel(a),v=[cos(a(j));sin(a(j))];[c,res,ci]=dtarchive.query_cone(csr,v);coneValues(j,:)=c+dtarchive.range_cost(res,[3 5]);rangeVectorCalls=rangeVectorCalls+ci.UsedRangeVectors;end;conequeryseconds=toc(tt);
   err=max(abs(values-truths)./max(1,truths),[],'all');coerr=max(abs(coneValues-truths)./max(1,truths),[],'all');assert(err<1e-9&&coerr<1e-9);keys=cellfun(@(x)sprintf('%u,',x),s.Residuals,'UniformOutput',false);near=truths<=1e-10*max(truths,[],1);den=max(truths,1e-10*max(truths,[],1));den(den==0)=1;
   Q=array2table([a truths values coneValues],'VariableNames',{'AngleRad','DirectJ3','DirectJ5','CoreJ3','CoreJ5','ConeJ3','ConeJ5'});writetable(Q,fullfile(folder,sprintf('%s_n%d_r%d_queries.csv',kind,N,repetition)));
   q=q+1;rows{q}=struct('Type',kind,'N',N,'Repetition',repetition,'Events',numel(s.Angles),'CorePoints',size(s.Points,1),'DistinctResidualPatterns',numel(unique(keys)),'CoreBytes',r.Bytes,'GuardAdditionalBytes',s.GuardRawBytes,'RawPairedCoordinateBytes',16*N,'CoreContainerBytes',coreContainerBytes,'RawContainerBytes',rawContainerBytes,'RawZIPBytes',zi.bytes,'BuildSeconds',s.BuildSeconds,'CoreQuerySeconds',queryseconds,'DirectQuerySeconds',directseconds,'MaximumScaledJError',err,'MaximumFlooredRelativeJError',max(abs(values-truths)./den,[],'all'),'NegativeJCount',sum(values<0,'all'),'NearZeroQueryExponentRows',sum(near,'all'));
   rows{q}.ConeOriginalEvents=cs.OriginalEventCount;rows{q}.ConeEffectiveEvents=cs.EffectiveEventCount;rows{q}.ConeBytes=cr.Bytes;rows{q}.ConeContainerBytes=coneContainerBytes;rows{q}.ConeBuildSeconds=cs.BuildSeconds;rows{q}.ConeQuerySeconds=conequeryseconds;rows{q}.ConeMaximumScaledJError=coerr;rows{q}.ConeMaximumFlooredRelativeJError=max(abs(coneValues-truths)./den,[],'all');rows{q}.ConeRangeVectorCalls=rangeVectorCalls;
   rows{q}.ConeMixedFailureRows=sum(mixedfailure(coneValues,truths),'all');rows{q}.AnalysisRole="reanalysis_exposed";
  end
 end
end
C=struct2table([rows{:}]);
end
function bytes=pack(path,states,guard,n,meta,folder,method)
if nargin<7,method='exact';end
fid=fopen(path,'w','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));fwrite(fid,'DTREC001','char');fwrite(fid,[1 n numel(states) 2],'uint32');fwrite(fid,meta,'double');
for k=1:numel(states)
 p=[tempname(folder) '.dtex'];if strcmp(method,'cone'),dtarchive.write_cone(p,states{k});else,dtarchive.write_exact(p,states{k},'IncludeRawGuard',guard);end;f=fopen(p,'r');b=fread(f,Inf,'*uint8');fclose(f);delete(p);fwrite(fid,numel(b),'uint32');fwrite(fid,b,'uint8');
end
bytes=ftell(fid);if strcmp(method,'cone'),expected=64+4*numel(states)+sum(cellfun(@(s)dtarchive.cone_bytes(s),states));else,expected=64+4*numel(states)+sum(cellfun(@(s)dtarchive.exact_bytes(s,guard),states));end;assert(bytes==expected);
end
function states=unpack(path,folder)
fid=fopen(path,'r','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));assert(strcmp(char(fread(fid,8,'*char')'),'DTREC001'));h=fread(fid,4,'uint32=>double');assert(h(1)==1&&h(4)==2);fread(fid,5,'double');states=cell(h(3),1);
for k=1:h(3),N=fread(fid,1,'uint32=>double');b=fread(fid,N,'*uint8');assert(numel(b)==N);p=[tempname(folder) '.dtex'];f=fopen(p,'w');fwrite(f,b,'uint8');fclose(f);if strcmp(char(b(1:8)'),'DTCN0001'),states{k}=dtarchive.read_cone(p);else,states{k}=dtarchive.read_exact(p);end;delete(p);end
assert(isempty(fread(fid,1,'uint8')));assert(sum(cellfun(@(s)s.OriginalN,states))==h(2));
end
function bytes=writeraw(path,X,meta)
fid=fopen(path,'w','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));fwrite(fid,'DTRAW001','char');fwrite(fid,[1 size(X,1) 1 2],'uint32');fwrite(fid,meta,'double');fwrite(fid,X','double');bytes=ftell(fid);assert(bytes==64+16*size(X,1));
end
function X=readraw(path)
fid=fopen(path,'r','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));assert(strcmp(char(fread(fid,8,'*char')'),'DTRAW001'));h=fread(fid,4,'uint32=>double');fread(fid,5,'double');X=reshape(fread(fid,2*h(2),'double'),2,h(2))';assert(isempty(fread(fid,1,'uint8')));
end
function [t,Y]=loadprefix(row,n)
if row.SourceFormat=="original55"
 fid=fopen(row.DataPath,'r');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));for j=1:4,fgetl(fid);end;A=fscanf(fid,'%f',[55 n])';assert(size(A,1)==n);t=A(:,1);Y=A(:,[51 52]);
else
 A=readmatrix(row.DataPath);assert(size(A,1)>=n);t=A(1:n,1);Y=A(1:n,2:3);
end
end
function T=readmanifest(path)
fid=fopen(path,'r','n','UTF-8');assert(fid>=0);line=fgetl(fid);fclose(fid);line(line==char(65279))=[];names=strsplit(line,',');
required={'RecordID','Dataset','Group','DataPath','NumericFileSHA256','SourceFormat'};assert(all(ismember(required,names)),'Manifest header/schema mismatch.');
opts=delimitedTextImportOptions('NumVariables',numel(names));opts.DataLines=[2 Inf];opts.Delimiter=',';opts.VariableNames=names;opts.VariableTypes=repmat("string",1,numel(names));opts.Encoding='UTF-8';
T=readtable(path,opts);assert(height(T)>=1&&all(strlength(T.RecordID)>0)&&all(strlength(T.DataPath)>0),'Empty manifest record/path.');
end
function okay=validcache(path,key,codekey,datahash,metadatahash)
okay=false;if ~exist(path,'file'),return;end
try
 r=jsondecode(fileread(path));if r.ReceiptFormat~=2||~strcmp(r.Status,'PASS')||~strcmp(r.CacheKey,key)||~strcmp(r.CodeKey,codekey)||~strcmp(r.InputSHA256,datahash)||~strcmp(r.MetadataSHA256,metadatahash),return;end
 expected={'core_record.dtrec','guard_record.dtrec','cone_record.dtrec','raw_record.dtraw','raw_record.zip','result.mat'};
 if numel(r.Artifacts)~=6||~isequal(sort(string({r.Artifacts.RelativePath})),sort(string(expected))),return;end
 folder=fileparts(path);
 for k=1:numel(r.Artifacts),a=r.Artifacts(k);p=fullfile(folder,a.RelativePath);f=dir(p);if numel(f)~=1||f.bytes~=a.Bytes||~strcmp(hashfile(p),a.SHA256),return;end;end
 q=load(fullfile(folder,'result.mat'),'S','Metrics','Decisions');if ~isfield(q,'S')||~isfield(q,'Metrics')||~isfield(q,'Decisions')||height(q.Metrics)~=160||height(q.Decisions)~=2||~strcmp(q.S.AnalysisRole,'reanalysis_exposed'),return;end
 okay=true;
catch
 okay=false;
end
end
function bad=mixedfailure(value,reference),d=abs(value-reference);bad=(d>1e-30&d>1e-10*abs(reference))|~isfinite(value);end
function r=regret(t,i,b),if b==0,r=0;else,r=max(0,1-t(i)/b);end;end
function s=default(s,key,value),if ~isfield(s,key),s.(key)=value;end;end
function h=hashfile(path)
fid=fopen(path,'rb');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));md=java.security.MessageDigest.getInstance('SHA-256');while ~feof(fid),b=fread(fid,1048576,'*uint8');if ~isempty(b),md.update(typecast(b,'int8'));end;end;h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
function h=hashtext(value),md=java.security.MessageDigest.getInstance('SHA-256');md.update(typecast(unicode2native(value,'UTF-8'),'int8'));h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));end
function writejson(path,value),fid=fopen(path,'w');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));fprintf(fid,'%s',jsonencode(value,PrettyPrint=true));end
