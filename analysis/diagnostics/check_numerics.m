function check_numerics
here=fileparts(mfilename('fullpath'));stage=fileparts(here);project=fileparts(stage);code=fullfile(stage,'02_code');addpath(code,fullfile(code,'vendor'));
checks={};
[r,d]=dtstudy.evaluate([1;2;3;4],zeros(4,1),2*ones(4,1),3,2);
assert(r.WorstCertifiedError==1&&all(d.Certificates==1)&&all(d.EstimateJ==0));checks{end+1}='zero_lower_positive_upper_certificate_is_one';
[r,d]=dtstudy.evaluate(zeros(4,1),zeros(4,1),zeros(4,1),3,2);assert(r.JointPass&&all(d.Certificates==0));checks{end+1}='identically_zero_interval_is_exact';
for scale=10.^(-12:4:12)
 lo=scale*[0;.1;1;2];hi=scale*[1;2;3;4];tr=(lo+hi)/2;
 [r,d]=dtstudy.evaluate(tr,lo.^(1/3),hi.^(1/3),3,2);
 expected=(hi-lo)./(hi+lo);assert(max(abs(d.Certificates-expected))<2e-14);
 assert(all(abs(d.EstimateJ-tr)./tr<=d.Certificates+2e-14));
end
checks{end+1}='harmonic_formula_and_relative_bound_across_scales';
rejected=false;try,dtstudy.evaluate(ones(4,1),2*ones(4,1),ones(4,1),3,2);catch e,rejected=strcmp(e.identifier,'dtstudy:IntervalOrder');end;assert(rejected);checks{end+1}='reversed_interval_rejected';
[r,~]=dtstudy.evaluate([1;2;3;4],zeros(4,1),2*ones(4,1),3,2);r=dtstudy.point_metrics(r,[1;2;3;4],[1;2;3;4],2);assert(~r.ObservedPass&&r.ObservedReconstructionPass&&r.ReconstructionChosenDirection==2);checks{end+1}='point_reconstruction_and_interval_service_separated';
M=readtable(fullfile(stage,'00_data','manifest_existing.csv'),'TextType','string');row=M(1,:);row.RecordID="CACHE_SYNTHETIC";row.Dataset="verification";row.Group="cache_group_a";row.AnalysisRole="synthetic_implementation_check";row.SourceFormat="external3";
t=(0:299)'/100;Y=[sin(2.3*t)+.2*cos(5*t),cos(1.7*t)+.1*sin(9*t)];source=fullfile(here,'cache_fixture.csv');fid=fopen(source,'w');fprintf(fid,'time,x,y\n');fprintf(fid,'%.17g,%.17g,%.17g\n',[t Y]');fclose(fid);
row.SourceRelativePath=string(fullfile('analysis','diagnostics','cache_fixture.csv'));row.NumericFileSHA256=string(dtstudy.hash(source));row.Samples=numel(t);row.Duration=t(end);row.Units="arbitrary_test_units";
cfg=struct('AnchorCounts',[4 8],'PrimaryWindow',128,'WindowSamples',128,'FutureCount',8,'QueryAngles',((0:11)'+.17)*pi/12,'ImplementationTolerance',1e-9,'Resume',true,'OutputName','cache_verification','SensitivityRecordIDs',{{}},'RecordIDs',{{'CACHE_SYNTHETIC'}});
[signature,files]=dtstudy.fingerprint(stage,cfg);dest=fullfile(stage,'04_results',cfg.OutputName,char(row.RecordID));
dest=fullfile(stage,'04_results',cfg.OutputName,'records',char(row.RecordID));done=fullfile(dest,'COMPLETE.json');
cfg.Resume=false;a=dtstudy.process_record(row,cfg,stage,project,signature);assert(strcmp(a.Status,'PASS')&&~a.Reused);cfg.Resume=true;
base=readtable(fullfile(dest,'query_metrics.csv'));
b=dtstudy.process_record(row,cfg,stage,project,signature);assert(b.Reused);checks{end+1}='valid_cache_hit';
fid=fopen(fullfile(dest,'metrics.csv'),'a');fprintf(fid,'\n');fclose(fid);c=dtstudy.process_record(row,cfg,stage,project,signature);assert(strcmp(c.Status,'PASS')&&~c.Reused);assert(isequaln(base,readtable(fullfile(dest,'query_metrics.csv'))));checks{end+1}='artifact_hash_damage_recomputed_identically';
q=jsondecode(fileread(done));q.Files=q.Files([]);dtstudy.json(done,q);c=dtstudy.process_record(row,cfg,stage,project,signature);assert(strcmp(c.Status,'PASS')&&~c.Reused);checks{end+1}='incomplete_artifact_inventory_rejected';
fid=fopen(done,'w');fprintf(fid,'{');fclose(fid);c=dtstudy.process_record(row,cfg,stage,project,signature);assert(strcmp(c.Status,'PASS')&&~c.Reused);checks{end+1}='malformed_completion_metadata_recomputed';
row.Group="cache_group_b";c=dtstudy.process_record(row,cfg,stage,project,signature);assert(strcmp(c.Status,'PASS')&&~c.Reused);s=load(fullfile(dest,'result.mat'),'Record');assert(s.Record.Group==row.Group);checks{end+1}='source_semantic_metadata_invalidates_cache';
original=fileread(source);fid=fopen(source,'a');fprintf(fid,'\n');fclose(fid);c=dtstudy.process_record(row,cfg,stage,project,signature);assert(strcmp(c.Status,'FAILED')&&contains(c.Message,'Source hash differs'));checks{end+1}='changed_source_cannot_return_cached_pass';
fid=fopen(source,'w');fprintf(fid,'%s',original);fclose(fid);assert(strcmp(dtstudy.hash(source),row.NumericFileSHA256));c=dtstudy.process_record(row,cfg,stage,project,signature);assert(strcmp(c.Status,'PASS')&&c.Reused);checks{end+1}='source_restoration_recovers_valid_cache';
receipt=struct('Status','PASS','MATLAB',version,'Platform',computer,'Checks',{checks},'CheckCount',numel(checks),'NumericalQueryTableEqualityAfterArtifactRepair',true,'Signature',signature,'CodeFiles',files,'Scope','Analytical interval rules, synthetic candidate decisions and cache checks covering source data, configuration, artifacts and metadata');
dtstudy.json(fullfile(here,'numerical_checks.json'),receipt);fprintf('NUMERICAL CHECKS PASS: %d checks\n',numel(checks));
end
