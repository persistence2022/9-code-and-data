function status=process_record(row,cfg,stage,projectRoot,signature)
rid=char(row.RecordID);dest=fullfile(stage,'04_results',cfg.OutputName,'records',rid);if ~isfolder(dest),mkdir(dest);end
done=fullfile(dest,'COMPLETE.json');file=fullfile(dest,'result.mat');status=struct('RecordID',rid,'Status','FAILED','Reused',false,'Seconds',NaN,'Message','');started=tic;
metadataSignature=dtstudy.hash(jsonencode(table2struct(row)),false);
try
 if isfile(done)&&isfile(file)&&cfg.Resume
  valid=false;
  try
  old=jsondecode(fileread(done));valid=isfield(old,'MetadataSignature')&&isfield(old,'Status')&&strcmp(old.Status,'PASS')&&strcmp(old.MetadataSignature,metadataSignature)&&strcmp(old.Signature,signature)&&strcmp(old.InputSHA256,char(row.NumericFileSHA256))&&strcmp(old.InputSHA256,dtstudy.hash(fullfile(projectRoot,char(row.SourceRelativePath))))&&strcmp(old.ResultSHA256,dtstudy.hash(file));
  if valid
   required={'metrics.csv','query_metrics.csv','QC.json','raw.bin','raw.zip'};ws=cfg.PrimaryWindow;if ismember(rid,cfg.SensitivityRecordIDs),ws=cfg.WindowSamples;end
   for ww=ws,for kk=cfg.AnchorCounts
    required=[required,{sprintf('anchor_W%d_K%d.bin',ww,kk),sprintf('root_reset_W%d_K%d.bin',ww,kk)}];
    if ww==cfg.PrimaryWindow
     for mm={'uniform','adaptive'},nm=sprintf('%s_W%d_K%d.bin',mm{1},ww,kk);required=[required,{nm,[nm '.summary.mat']}];end
    end
   end,end
   valid=isfield(old,'Files')&&all(ismember(required,{old.Files.Name}));
  end
  if valid
   for k=1:numel(old.Files),f=fullfile(dest,old.Files(k).Name);if ~isfile(f)||~strcmp(dtstudy.hash(f),old.Files(k).SHA256),valid=false;break;end,end
  end
  catch cacheError
   valid=false;dtstudy.json(fullfile(dest,'CACHE_INVALID.json'),struct('Reason',cacheError.message,'Action','Recompute after source and configuration checks'));
  end
  if valid,status.Status='PASS';status.Reused=true;status.Seconds=toc(started);return;end
 end
 [t,Y,QC]=dtstudy.read_record(row,projectRoot);n=numel(t);origin=Y(1,:);scale=max(1,max(abs(origin)));X=(Y-origin)/scale;
 meta=struct('origin',origin,'scale',scale,'t0',t(1),'dt',median(diff(t)));m=[3 5];theta=cfg.QueryAngles(:);V=[cos(theta),sin(theta)];
 timing=tic;[Jtrue,rhoTrue]=dtstudy.truth(X*V',m);truthSeconds=toc(timing);
 raw=fullfile(dest,'raw.bin');timing=tic;rawBytes=dtstudy.write_raw(raw,X,meta);rawWriteSeconds=toc(timing);zipfile=fullfile(dest,'raw.zip');zip(zipfile,{'raw.bin'},dest);zz=dir(zipfile);rawZIPBytes=zz.bytes;
 QC.Normalization='first observed sample origin and scale, shared by every chunk';QC.SourceUnits=char(row.Units);QC.SourceColumns=char(row.Channels);
 dtstudy.json(fullfile(dest,'QC.json'),QC);
 rows={};queries={};rr=0;qq=0;Mdetails={};
 Kmax=max(cfg.AnchorCounts);angles=(0:Kmax-1)'*pi/Kmax;
 windows=cfg.WindowSamples;
 if ~ismember(rid,cfg.SensitivityRecordIDs),windows=cfg.PrimaryWindow;end
 for win=windows
  starts=1:win:n;tc=cell(numel(starts),1);xc=tc;full=tc;timing=tic;
  for j=1:numel(starts),ids=starts(j):min(n,starts(j)+win-1);tc{j}=t(ids);xc{j}=X(ids,:);full{j}=dtarchive.encode_anchor(xc{j},angles,m);end
  sharedBuild=toc(timing);
  byteMatrix=zeros(numel(starts),numel(cfg.AnchorCounts));
  for ki=1:numel(cfg.AnchorCounts)
   K=cfg.AnchorCounts(ki);for j=1:numel(starts),s=dtstudy.subset_anchor(full{j},K);byteMatrix(j,ki)=dtarchive.anchor_bytes(s);end
  end
  knotCounts=zeros(size(byteMatrix));orders=cell(numel(starts),1);timing=tic;
  for j=1:numel(starts)
   for ki=1:numel(cfg.AnchorCounts),knotCounts(j,ki)=max(1,min(size(xc{j},1),floor((byteMatrix(j,ki)-24)/16)));end
   orders{j}=dtstudy.greedy_nodes(tc{j},xc{j},max(knotCounts(j,:)));
  end
  adaptiveSharedBuild=toc(timing);
  for ki=1:numel(cfg.AnchorCounts)
   K=cfg.AnchorCounts(ki);states=cellfun(@(s)dtstudy.subset_anchor(s,K),full,'UniformOutput',false);ang=states{1}.Angles;
   timing=tic;[decoded,bytes]=dtstudy.pack_anchor(fullfile(dest,sprintf('anchor_W%d_K%d.bin',win,K)),states,meta);ioSeconds=toc(timing);
   timing=tic;[joined,info]=dtarchive.merge_anchor(decoded);mergeSeconds=toc(timing);
   [directAnchor,~]=dtstudy.truth(X*[cos(ang),sin(ang)]',m);anchorError=max(abs(joined-directAnchor)./max(1,abs(directAnchor)),[],'all');
   assert(anchorError<=cfg.ImplementationTolerance,'dtstudy:AnchorMismatch','Preserved residue composition failed');
   [reset,resetBytes]=dtstudy.pack_reset(fullfile(dest,sprintf('root_reset_W%d_K%d.bin',win,K)),states,meta);
   envs=cell(2,1);timing=tic;
   for mi=1:2,envs{mi}=dtstudy.directional_envelope(ang,joined(:,mi).^(1/m(mi)),theta);end
   geometryBothSeconds=toc(timing);
   for mi=1:2
    env=envs{mi};
    [r,detail]=dtstudy.evaluate(Jtrue(:,mi),env.lower,env.upper,m(mi),cfg.FutureCount);
    assert(~r.FalseCertification&&r.GuardedBoundViolations==0,'dtstudy:BoundViolation','Anchor geometry containment or certification failed');
    r=base(r,'anchor_residual',bytes,sharedBuild,ioSeconds,mergeSeconds+geometryBothSeconds);r.AnchorMergeError=anchorError;r.ResidualSamples=sum(info.RetainedScalarSamples);r.Nodes=NaN;r.RootBound=NaN;r.WorstReconstructionError=r.WorstObservedError;
    r=dtstudy.point_metrics(r,detail.EstimateJ,Jtrue(:,mi),cfg.FutureCount);
    rr=rr+1;rows{rr}=r;qq=qq+1;queries{qq}=querytable(r,detail,Jtrue(:,mi),detail.EstimateJ);Mdetails{end+1}=struct('Method','anchor_residual','K',K,'Window',win,'Exponent',m(mi),'Detail',detail);
    bad=dtstudy.directional_envelope(ang,reset(:,mi).^(1/m(mi)),theta);[b,bd]=dtstudy.evaluate(Jtrue(:,mi),bad.lower,bad.upper,m(mi),cfg.FutureCount);
    b=base(b,'root_reset_ablation',resetBytes,sharedBuild,0,NaN);b.AnchorMergeError=max(abs(reset(:,mi)-directAnchor(:,mi))./max(1,abs(directAnchor(:,mi))));b.ResidualSamples=0;b.Nodes=NaN;b.RootBound=NaN;b.WorstReconstructionError=b.WorstObservedError;
    b.CertificateEligible=false;b=dtstudy.point_metrics(b,bd.EstimateJ,Jtrue(:,mi),cfg.FutureCount);rr=rr+1;rows{rr}=b;qq=qq+1;queries{qq}=querytable(b,bd,Jtrue(:,mi),bd.EstimateJ);
   end
   if win~=cfg.PrimaryWindow,continue;end
   for method=["uniform","adaptive"]
    timing=tic;[Z,delta,wbytes,winfo]=dtstudy.pack_wave(fullfile(dest,sprintf('%s_W%d_K%d.bin',method,win,K)),tc,xc,orders,knotCounts(:,ki),char(method),meta,m);wbuild=toc(timing);
    assert(wbytes<=bytes,'dtstudy:Budget','Matched waveform exceeds anchor budget');
    timing=tic;[Jhat,rhat]=dtstudy.truth(Z*V',m);qtime=toc(timing);
    for mi=1:2
     [r,detail]=dtstudy.evaluate(Jtrue(:,mi),max(0,rhat(:,mi)-delta(mi)),rhat(:,mi)+delta(mi),m(mi),cfg.FutureCount);
     assert(~r.FalseCertification&&r.GuardedBoundViolations==0,'dtstudy:WaveBound','Waveform variation bound failed');
     addition=0;if method=="adaptive",addition=adaptiveSharedBuild;end
     r=base(r,['wave_' char(method)],wbytes,wbuild+addition,0,qtime);r.AnchorMergeError=NaN;r.ResidualSamples=NaN;r.Nodes=winfo.Nodes;r.RootBound=delta(mi);
     r=dtstudy.point_metrics(r,Jhat(:,mi),Jtrue(:,mi),cfg.FutureCount);
     rr=rr+1;rows{rr}=r;qq=qq+1;queries{qq}=querytable(r,detail,Jtrue(:,mi),Jhat(:,mi));
    end
   end
  end
 end
 Metrics=struct2table(vertcat(rows{:}));QueryMetrics=vertcat(queries{:});Record=row;Config=cfg;WholeSeconds=toc(started);
 save(file,'Metrics','QueryMetrics','QC','meta','Record','Config','Jtrue','rhoTrue','Mdetails','WholeSeconds','-v7');writetable(Metrics,fullfile(dest,'metrics.csv'));writetable(QueryMetrics,fullfile(dest,'query_metrics.csv'));
 listed=dir(dest);files=struct('Name',{},'SHA256',{});for i=1:numel(listed),if listed(i).isdir||ismember(listed(i).name,{'COMPLETE.json','result.mat','FAILURE.json'}),continue;end;files(end+1)=struct('Name',listed(i).name,'SHA256',dtstudy.hash(fullfile(dest,listed(i).name)));end
 dtstudy.json(done,struct('Signature',signature,'MetadataSignature',metadataSignature,'InputSHA256',char(row.NumericFileSHA256),'ResultSHA256',dtstudy.hash(file),'Files',files,'Seconds',WholeSeconds,'Status','PASS'));
 status.Status='PASS';status.Seconds=WholeSeconds;
catch e
 status.Message=getReport(e,'extended','hyperlinks','off');status.Seconds=toc(started);
 if strcmp(e.identifier,'dtstudy:Gap')
  status.Status='QC_EXCLUDED';dtstudy.json(fullfile(dest,'EXCLUDED.json'),struct('Status','QC_EXCLUDED','Reason',e.message,'Identifier',e.identifier,'RecordID',rid,'InputSHA256',char(row.NumericFileSHA256),'Signature',signature));
 else
  dtstudy.json(fullfile(dest,'FAILURE.json'),status);
 end
end
 function r=base(r,method,bytes,build,io,query)
  r.RecordID=string(rid);r.Dataset=row.Dataset;r.Group=row.Group;r.AnalysisRole=row.AnalysisRole;r.Method=string(method);r.K=K;r.WindowSamples=win;r.Samples=n;r.Duration=t(end)-t(1);r.Bytes=bytes;r.RawBytes=rawBytes;r.RawZIPBytes=rawZIPBytes;r.ByteRatio=bytes/rawBytes;r.BuildSeconds=build;r.IOSeconds=io;r.QuerySeconds=query;r.DirectTruthSeconds=truthSeconds;r.RawWriteSeconds=rawWriteSeconds;r.CertificateEligible=true;r.SharedBuildAcrossK=true;
 end
 function q=querytable(r,d,tr,reconstruction)
  nn=numel(tr);q=table(repmat(r.RecordID,nn,1),repmat(r.Method,nn,1),repmat(r.K,nn,1),repmat(r.WindowSamples,nn,1),repmat(r.Exponent,nn,1),theta,tr,d.LowerJ,d.UpperJ,d.EstimateJ,d.Certificates,repmat(r.CertificateEligible,nn,1),'VariableNames',{'RecordID','Method','K','WindowSamples','Exponent','Theta','TruthJ','LowerJ','UpperJ','EstimateJ','Certificate','CertificateEligible'});
  q.ReconstructionJ=reconstruction;
 end
end
