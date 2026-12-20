function RUN_ANALYSIS(mode,varargin)
if nargin<1,mode='smoke';end
p=inputParser;p.addParameter('Workers',0);p.addParameter('MaxRecords',Inf);p.addParameter('OnlyNew',false);p.parse(varargin{:});opts=p.Results;
code=fileparts(mfilename('fullpath'));stage=fileparts(code);project=fileparts(stage);addpath(code,fullfile(code,'vendor'));rng(20261017,'twister');
if strcmp(mode,'exact'),RUN_EXACT_STUDY;return;end
if strcmp(mode,'figures'),MAKE_ANALYSIS_FIGURES;return;end
T=readtable(fullfile(stage,'00_data','manifest_existing.csv'),'TextType','string');
ext=fullfile(stage,'00_data','external_manifest_portable.csv');
if isfile(ext)
 E=readtable(ext,'TextType','string','Delimiter',',','NumHeaderLines',0,'ReadVariableNames',true,'VariableNamingRule','preserve');
 assert(height(E)==2&&all(ismember(["DTU_DLC31_S34001";"DTU_DLC41_S34001"],E.RecordID)),'External manifest schema or row count changed');E=harmonize(E,T);T=[T;E];
end
cfg=struct('AnchorCounts',[4 8 16 32],'PrimaryWindow',512,'WindowSamples',[128 512 2048],'FutureCount',64,'QueryAngles',[((0:63)'+sqrt(2)/10)*pi/64;((0:15)'+sqrt(3)/10)*pi/16],'ImplementationTolerance',1e-9,'Resume',true,'OutputName','formal','WorkerCount',opts.Workers);
screen=jsondecode(fileread(fullfile(stage,'01_protocol','EXPECTED_INPUT_SCREEN.json')));cfg.ExpectedGapRecordIDs=screen.ExcludedRecordIDs;
selected=readtable(fullfile(project,'selection','03_pilot','selected_records.csv'),'TextType','string');cfg.SensitivityRecordIDs=cellstr(selected.RecordID);
if isfile(ext),cfg.SensitivityRecordIDs=[cfg.SensitivityRecordIDs;cellstr(E.RecordID)];end
assert(~opts.OnlyNew,'dtstudy:ExposedSources','analysis sources have already been evaluated; OnlyNew is unavailable for this reanalysis.');
if strcmp(mode,'smoke')
 ids=[find(T.Dataset=="historical",1);find(T.Dataset=="external",1);find(T.Dataset=="simulation",1)];T=T(ids,:);cfg.OutputName='smoke';cfg.AnchorCounts=[4 16];cfg.WindowSamples=512;cfg.SensitivityRecordIDs={};
elseif ~strcmp(mode,'formal'),error('Unknown mode');end
if height(T)>opts.MaxRecords,T=T(1:opts.MaxRecords,:);end
cfg.RecordIDs=cellstr(T.RecordID);cfg.Mode=mode;
[signature,files]=dtstudy.fingerprint(stage,cfg);out=fullfile(stage,'04_results',cfg.OutputName);if ~isfolder(out),mkdir(out);end
environment=struct('MATLABVersion',version,'Platform',computer,'SignalLicense',logical(license('test','Signal_Toolbox')),'ParallelLicense',logical(license('test','Distrib_Computing_Toolbox')),'ActualRainflow',which('rainflow'),'WorkersRequested',opts.Workers,'ActualWorkers',0,'StartedUTC',char(datetime('now','TimeZone','UTC')));
assert(environment.SignalLicense,'Signal Processing Toolbox required');
dtstudy.json(fullfile(out,'CONFIG_EXECUTED.json'),cfg);dtstudy.json(fullfile(out,'CODE_FINGERPRINT.json'),struct('Signature',signature,'Files',files));
statuses=cell(height(T),1);start=tic;
if opts.Workers>0&&environment.ParallelLicense
 pool=gcp('nocreate');if isempty(pool),pool=parpool('local',opts.Workers);end;environment.ActualWorkers=pool.NumWorkers;
 parfor i=1:height(T),statuses{i}=dtstudy.process_record(T(i,:),cfg,stage,project,signature);end
else
 for i=1:height(T)
  statuses{i}=dtstudy.process_record(T(i,:),cfg,stage,project,signature);fprintf('%d/%d %s %s %.3fs\n',i,height(T),T.RecordID(i),statuses{i}.Status,statuses{i}.Seconds);
 end
end
status=struct2table(vertcat(statuses{:}));writetable(status,fullfile(out,'RUN_STATUS.csv'));environment.ElapsedSeconds=toc(start);dtstudy.json(fullfile(out,'ENVIRONMENT.json'),environment);
Metrics=table();for i=1:height(T),f=fullfile(out,'records',T.RecordID(i),'metrics.csv');if isfile(f)&&status.Status(i)=="PASS",Metrics=[Metrics;readtable(f,'TextType','string')];end,end
writetable(Metrics,fullfile(out,'all_metrics.csv'));
excluded=status.Status=="QC_EXCLUDED";failed=~(status.Status=="PASS"|excluded);state='PASS';if any(excluded),state='PASS_WITH_PRESPECIFIED_QC_EXCLUSIONS';end;if any(failed),state='FAILED';end
if strcmp(mode,'formal')&&isinf(opts.MaxRecords)&&~opts.OnlyNew
 assert(isequal(sort(status.RecordID(excluded)),sort(string(cfg.ExpectedGapRecordIDs))),'dtstudy:ChangedScreen','Source screen differs from the registered gap exclusions');
end
dtstudy.json(fullfile(out,'RUN_RECEIPT.json'),struct('Status',state,'RecordsRequested',height(T),'RecordsPassed',sum(status.Status=="PASS"),'RecordsQCExcluded',sum(excluded),'MetricRows',height(Metrics),'Signature',signature,'ElapsedSeconds',environment.ElapsedSeconds,'QCExcludedRecordIDs',{cellstr(status.RecordID(excluded))},'UnresolvedFailures',{cellstr(status.RecordID(failed))}));
assert(~any(failed),'One or more records failed; see retained failure records');
end
function E=harmonize(E,T)
for k=1:numel(T.Properties.VariableNames)
 v=T.Properties.VariableNames{k};if ~ismember(v,E.Properties.VariableNames)
  if isstring(T.(v)),E.(v)=repmat("not_applicable",height(E),1);else,E.(v)=nan(height(E),1);end
 end
 if isstring(T.(v)),E.(v)=string(E.(v));else,E.(v)=double(E.(v));end
end
E=E(:,T.Properties.VariableNames);
end
