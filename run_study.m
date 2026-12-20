function result=run_study(mode,outputDirectory)
if nargin<1,mode='verify';end
root=fileparts(mfilename('fullpath'));
if nargin<2,outputDirectory=fullfile(root,'runs',char(datetime('now','Format','yyyyMMdd_HHmmssSSS')));end
assert(~isfolder(outputDirectory),'Choose a new output directory.');
if strcmp(mode,'contrasts')
 savedPath=path;restore=onCleanup(@()path(savedPath));
 addpath(fullfile(root,'analysis','02_code'));
 result=continuation_and_pairing(fullfile(root,'analysis','04_results','formal','all_metrics.csv'),fullfile(outputDirectory,'analysis','04_results','contrasts'));
 dictionary_effects(fullfile(root,'analysis','04_results'),fullfile(outputDirectory,'analysis','04_results','contrasts'));
 disp(result);return
end
mkdir(outputDirectory);stage=fullfile(outputDirectory,'analysis');mkdir(stage);
mkdir(fullfile(stage,'05_figures'));
for name={'00_data','01_protocol','02_code','diagnostics'},copyfile(fullfile(root,'analysis',name{1}),fullfile(stage,name{1}));end
if ismember(mode,{'dtu','diagnostics'})
 savedPath=path;restore=onCleanup(@()path(savedPath));
 diag=fullfile(stage,'diagnostics');
 addpath(fullfile(stage,'00_data'),fullfile(stage,'02_code'),fullfile(stage,'02_code','vendor'),diag);
 if strcmp(mode,'dtu')
  supplied=readtable(fullfile(root,'analysis','00_data','external_manifest_portable.csv'),'TextType','string','Delimiter',',','NumHeaderLines',0,'ReadVariableNames',true,'VariableNamingRule','preserve');
  assert(height(supplied)==2);
  for k=1:height(supplied)
   hdf=fullfile(stage,'00_data','external_source',supplied.OriginalRecordID(k));
   assert(strcmpi(dtstudy.hash(hdf),supplied.SourceSHA256(k)),'Check Git LFS and the original DTU data files.');
  end
  external_prepare_dtu;
  for k=1:height(supplied)
   assert(strcmpi(dtstudy.hash(fullfile(outputDirectory,supplied.SourceRelativePath(k))),supplied.NumericFileSHA256(k)),'DTU numerical input mismatch.');
  end
  result=struct('Mode',mode,'DecodedRecords',height(supplied),'OutputDirectory',outputDirectory);
 else
  theory_adapter_checks;
  compare_decoders;
  core_capture_precision_cases;
  result=struct('Mode',mode,'OutputDirectory',outputDirectory,'DecimalInputs',fullfile(diag,'precision_selected_inputs.json'));
 end
 disp(result);return
end
copyfile(fullfile(root,'selection'),fullfile(outputDirectory,'selection'));
T=readtable(fullfile(stage,'00_data','manifest_existing.csv'),'TextType','string');
E=readtable(fullfile(stage,'00_data','external_manifest_portable.csv'),'TextType','string','Delimiter',',','NumHeaderLines',0,'ReadVariableNames',true,'VariableNamingRule','preserve');
if ismember(mode,{'verify','smoke'})
 ids=[find(T.Dataset=="historical",1);find(T.Dataset=="external",1);find(T.Dataset=="simulation",1)];paths=T.SourceRelativePath(ids);
else
 paths=[T.SourceRelativePath;E.SourceRelativePath];
end
for k=1:numel(paths)
 dest=fullfile(outputDirectory,paths(k));if ~isfolder(fileparts(dest)),mkdir(fileparts(dest));end
 copyfile(fullfile(root,paths(k)),dest);
end
mkdir(fullfile(stage,'04_results'));
if ismember(mode,{'gaps','grid','mechanism','shared','scale','decisions','figures','query-times'})
 copyfile(fullfile(root,'analysis','04_results'),fullfile(stage,'04_results'));
end
savedPath=path;restore=onCleanup(@()path(savedPath));
addpath(fullfile(stage,'02_code'),fullfile(stage,'02_code','vendor'),fullfile(stage,'diagnostics'));
if strcmp(mode,'verify'),REPRODUCE_ANALYSIS('smoke');check_numerics;
elseif strcmp(mode,'query-times'),compare_query_times;
else,REPRODUCE_ANALYSIS(mode);end
if strcmp(mode,'figures'),addpath(fullfile(root,'figures'));figureResult=assemble_figures(outputDirectory);end
result=struct('Mode',mode,'MATLAB',version,'Platform',computer,'SignalProcessingToolbox',logical(license('test','Signal_Toolbox')),'OutputDirectory',outputDirectory);
if ismember(mode,{'verify','smoke'})
 A=readtable(fullfile(stage,'04_results','smoke','all_metrics.csv'),'TextType','string');B=readtable(fullfile(root,'analysis','04_results','smoke','all_metrics.csv'),'TextType','string');
 keys={'RecordID','Method','K','WindowSamples','Exponent'};A=sortrows(A,keys);B=sortrows(B,keys);assert(height(A)==48&&height(B)==48);
 names=A.Properties.VariableNames;checked={};
 for j=1:numel(names),name=names{j};if contains(name,'Seconds'),continue;end
  x=A.(name);y=B.(name);if isnumeric(x),assert(isequal(size(x),size(y))&&all((abs(x-y)<=1e-11*max(1,abs(y)))|(isnan(x)&isnan(y))|(x==y),'all'),['Metric differs: ' name]);else,assert(isequaln(x,y),['Metric differs: ' name]);end
  checked{end+1}=name;
 end
 result.MetricRows=height(A);result.MetricFields=checked;result.NumericalAgreement=true;
end
if strcmp(mode,'figures'),result.Figures=figureResult;end
disp(result);
end
