function RUN_GAP_SENSITIVITY
code=fileparts(mfilename('fullpath'));stage=fileparts(code);project=fileparts(stage);[~,stageName]=fileparts(stage);addpath(code,fullfile(code,'vendor'));
M=readtable(fullfile(stage,'00_data','manifest_existing.csv'),'TextType','string');
Q=readtable(fullfile(stage,'04_results','formal','QC_all.csv'),'TextType','string');bad=Q.RecordID(Q.MaxStepRatio>=3.01);assert(height(Q)==440&&numel(bad)==23);
cfg=jsondecode(fileread(fullfile(stage,'04_results','formal','CONFIG_EXECUTED.json')));cfg.OutputName='gap_sensitivity';cfg.Mode='post_QC_segment_sensitivity';cfg.WindowSamples=512;cfg.SensitivityRecordIDs={};cfg.Resume=true;
root=fullfile(stage,'00_data','gap_segments');if ~isfolder(root),mkdir(root);end
segments=M([],:);mapping=table();
for k=1:numel(bad)
 row=M(M.RecordID==bad(k),:);assert(row.SourceFormat=="external3");source=fullfile(project,row.SourceRelativePath);assert(strcmp(dtstudy.hash(source),row.NumericFileSHA256));A=readmatrix(source);dt=diff(A(:,1));cut=find(dt>=3.01*median(dt));edges=[0;cut;size(A,1)];
 for j=1:numel(edges)-1
  ii=edges(j)+1:edges(j+1);id=bad(k)+"_SEG"+sprintf('%03d',j);file=fullfile(root,id+".csv");fid=fopen(file,'w');assert(fid>=0);fprintf(fid,'time_s,component_1_Nm,component_2_Nm\n');fprintf(fid,'%.17g,%.17g,%.17g\n',A(ii,:)');fclose(fid);assert(isequal(readmatrix(file),A(ii,:)));
  use=numel(ii)>=2;map=table(bad(k),id,numel(ii),A(ii(1),1),A(ii(end),1),use,'VariableNames',{'ParentRecordID','SegmentID','Samples','Start','End','Eligible'});mapping=[mapping;map];
  if ~use,continue;end
  r=row;r.RecordID=id;r.File=id+".csv";r.SourceRelativePath=string(fullfile(stageName,'00_data','gap_segments',id+".csv"));r.NumericFileSHA256=string(dtstudy.hash(file));r.Samples=numel(ii);r.Duration=A(ii(end),1)-A(ii(1),1);r.AnalysisRole="reanalysis_exposed_segments";segments=[segments;r];
 end
end
cfg.RecordIDs=cellstr(segments.RecordID);[signature,files]=dtstudy.fingerprint(stage,cfg);
freeze=struct('Status','post_QC_pre_segment_performance','ParentRecords',23,'Segments',height(segments),'Rule','split each original sequence at dt>=3.01*median(dt), retaining all sampled amplitudes; never join across gaps','Configuration',cfg,'Signature',signature,'DriverSHA256',dtstudy.hash([mfilename('fullpath') '.m']),'Files',files);
dtstudy.json(fullfile(stage,'01_protocol','GAP_SENSITIVITY_FREEZE.json'),freeze);writetable(segments,fullfile(root,'manifest.csv'));writetable(mapping,fullfile(root,'segment_mapping.csv'));
out=fullfile(stage,'04_results',cfg.OutputName);if ~isfolder(out),mkdir(out);end
ss=cell(height(segments),1);timing=tic;for k=1:height(segments),ss{k}=dtstudy.process_record(segments(k,:),cfg,stage,project,signature);fprintf('%d/%d %s %s\n',k,height(segments),segments.RecordID(k),ss{k}.Status);end
U=struct2table(vertcat(ss{:}));writetable(U,fullfile(out,'RUN_STATUS.csv'));T=table();for k=1:height(segments),p=fullfile(out,'records',segments.RecordID(k),'metrics.csv');if isfile(p)&&U.Status(k)=="PASS",T=[T;readtable(p,'TextType','string')];end,end;writetable(T,fullfile(out,'all_metrics.csv'));
dtstudy.json(fullfile(out,'RUN_RECEIPT.json'),struct('Status',all(U.Status=="PASS"),'ParentRecords',23,'RetainedSamples',sum(mapping.Samples),'SingletonSegments',sum(~mapping.Eligible),'SegmentsRequested',height(segments),'SegmentsPassed',sum(U.Status=="PASS"),'MetricRows',height(T),'ElapsedSeconds',toc(timing),'Interpretation','Associated observed segments of the same measured campaign, not new independent records or recovery of unobserved loads'));
assert(all(U.Status=="PASS"));
end
