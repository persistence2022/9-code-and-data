function external_prepare_dtu
root=fileparts(fileparts(mfilename('fullpath')));
project=fileparts(root);
source=fullfile(root,'00_data','external_source');
dest=fullfile(root,'00_data','external_numeric');if ~isfolder(dest),mkdir(dest);end
freeze=struct('selected',struct('name',{'DLC31_wsp04_wdir000_wavedir000_MSL_s34001_startup.hdf5','DLC41_wsp04_wdir000_wavedir000_MSL_s34001_shutdown.hdf5'},'archive_name',{'DLC31','DLC41'}));
identifiers=["moment_x_Gbal_twr_n015","moment_y_Gbal_twr_n015"];
records=cell(numel(freeze.selected),1);manifest=cell(numel(freeze.selected),1);
clockStart=tic;
for k=1:numel(freeze.selected)
    item=freeze.selected(k);file=fullfile(source,item.name);
    assert(isfile(file),'DTU HDF5 input missing.');
    names=string(h5read(file,'/attribute_names'));names=names(:);
    units=string(h5read(file,'/attribute_units'));units=units(:);
    descriptions=string(h5read(file,'/attribute_descriptions'));descriptions=descriptions(:);
    idx=zeros(1,2);unitFactors=zeros(1,2);
    for j=1:2
        ix=find(contains(lower(descriptions),lower(identifiers(j))));assert(isscalar(ix),'Nonunique or missing selected channel.');
        idx(j)=ix;
        unit=erase(strtrim(units(ix)),["[","]"," "]);
        if unit=="Nm",unitFactors(j)=1;elseif unit=="kNm",unitFactors(j)=1000;
        else,error('Moment units are not a supported source unit.');end
    end
    info=h5info(file);
    json_write(fullfile(root,'diagnostics',['external_hdf5_structure_' erase(item.name,'.hdf5') '.json']),info);
    blocks=double(h5readatt(file,'/','no_blocks'));time=[];values=[];blockQC=cell(blocks,1);
    for b=0:blocks-1
        group=sprintf('/block%04d',b);g=h5info(file,group);di=h5info(file,[group '/data']);
        dims=di.Dataspace.Size;assert(dims(1)==numel(names));n=dims(2);
        datasets=string({g.Datasets.Name});attributes=string({g.Attributes.Name});
        if any(datasets=="time"),t=double(h5read(file,[group '/time']));t=t(:);else,t=(0:n-1)';end
        if any(attributes=="time_step"),t=t*double(h5readatt(file,group,'time_step'));end
        if any(attributes=="time_start"),t=t+double(h5readatt(file,group,'time_start'));end
        if any(datasets=="gains"),gains=double(h5read(file,[group '/gains']));else,gains=ones(numel(names),1);end
        if any(datasets=="offsets"),offsets=double(h5read(file,[group '/offsets']));else,offsets=zeros(numel(names),1);end
        V=zeros(n,2);rawMissing=zeros(1,2);inverseError=zeros(1,2);classes=strings(1,2);
        for j=1:2
            raw=h5read(file,[group '/data'],[idx(j),1],[1,n]);raw=raw(:);classes(j)=class(raw);
            val=double(raw);
            if isinteger(raw),missing=raw==intmax(class(raw));else,missing=~isfinite(val);end
            rawMissing(j)=nnz(missing);val(missing)=NaN;
            decoded=val*gains(idx(j))+offsets(idx(j));
            V(:,j)=decoded*unitFactors(j);
            if gains(idx(j))~=0,inverseError(j)=max(abs((decoded-offsets(idx(j)))/gains(idx(j))-val),[],'omitnan');end
        end
        assert(size(V,1)==numel(t));time=[time;t];values=[values;V];
        blockQC{b+1}=struct('Block',group,'RawClass',classes,'Samples',n,'Gains',gains(idx)',...
            'Offsets',offsets(idx)','MissingSentinels',rawMissing,'InverseDecodeMaxIntegerError',inverseError);
    end
    assert(all(isfinite([time;values(:)])),'Nonfinite source values.');
    delta=diff(time);assert(all(delta>0),'Non-increasing time.');
    dt=median(delta);gridDeviation=max(abs(delta-dt));
    assert(gridDeviation<=max(1e-10,1e-8*dt),'The time grid exceeds the uniformity tolerance.');
    dlc=extractBetween(string(item.archive_name),4,5);
    id=char("DTU_DLC"+dlc+"_S34001");
    numericFile=fullfile(dest,[id '.csv']);
    f=fopen(numericFile,'w');fprintf(f,'Time,Mx_Nm,My_Nm\n');fprintf(f,'%.17g,%.17g,%.17g\n',[time,values]');fclose(f);
    roundTrip=readmatrix(numericFile);roundTripError=max(abs(roundTrip-[time values]),[],'all');
    assert(roundTripError<=1e-12*max(1,max(abs(values),[],'all')),'CSV roundtrip mismatch.');
    statNames=strtrim(erase(string(h5read(file,'/Statistic/statistic_names')),char(0)));
    statTypes=["min","mean","max"];storedStats=zeros(3,2);
    for s=1:3
        si=find(statNames==statTypes(s));assert(isscalar(si));
        for j=1:2,storedStats(s,j)=double(h5read(file,'/Statistic/statistic_data',[si,idx(j)],[1,1]))*unitFactors(j);end
    end
    actualStats=[min(values);mean(values);max(values)];
    allGains=cell2mat(cellfun(@(c)c.Gains,blockQC,'UniformOutput',false));
    stepNm=max(abs(allGains),[],1).*unitFactors;
    statDifference=abs(actualStats-storedStats);
    statTolerance=1.01*stepNm+1e-9*max(1,max(abs(values),[],1));
    statsWithinQuantization=all(statDifference<=statTolerance,'all');
    q=struct('RecordID',id,'SourceName',item.name,'SelectedIndicesOneBased',idx,'Names',strtrim(names(idx)),...
        'Descriptions',strtrim(descriptions(idx)),'SourceUnits',strtrim(units(idx)),'OutputUnits','Nm','UnitFactors',unitFactors,...
        'Samples',numel(time),'TimeStart',time(1),...
        'TimeEnd',time(end),'Duration',time(end)-time(1),'DT',dt,'MaximumTimeStepDeviation',gridDeviation,...
        'Finite',true,'RepeatedTimeCount',nnz(diff(time)==0),'RepeatedAdjacentPairCount',nnz(all(diff(values)==0,2)),...
        'DuplicatePairedRows',size(values,1)-size(unique(values,'rows'),1),'BlockDecode',vertcat(blockQC{:}),...
        'MaxSourceQuantizationStepNm',stepNm,'StoredMinMeanMaxNm',storedStats,'DecodedMinMeanMaxNm',actualStats,...
        'MinMeanMaxDifferenceNm',statDifference,'MinMeanMaxToleranceNm',statTolerance,...
        'MinMeanMaxWithinQuantization',statsWithinQuantization,...
        'SourceSHA256',sha256(file),'NumericFileSHA256',sha256(numericFile),'CSVAbsoluteRoundTripError',roundTripError,...
        'CSVRelativePath',strrep(erase(numericFile,[project filesep]),filesep,'/'),...
        'UnitInterpretation','Global horizontal moment components at the tower base at z = -15 m.',...
        'NoFilterOrResample',true,'PerformanceAnalysisPerformed',false);
    records{k}=q;
    manifest{k}=struct('RecordID',id,'Dataset','external_new_dtu','Group','DTU_IEA15MW_S34001_paired_operations',...
        'SourceRelativePath',q.CSVRelativePath,'NumericFileSHA256',q.NumericFileSHA256,...
        'SourceSHA256',q.SourceSHA256,'Samples',q.Samples,'SourceFormat','external3','Duration',q.Duration,...
        'DT',q.DT,'DLC',dlc,'Split','new_source_numerical_validation',...
        'DataPath',q.CSVRelativePath,'File',[id '.csv'],'OriginalRecordID',item.name,...
        'AnalysisRole','reanalysis_exposed','Units','Nm','Channels','moment_x_gbal_twr_n015|moment_y_gbal_twr_n015');
end
records=vertcat(records{:});
if all([records.MinMeanMaxWithinQuantization]),qcStatus='SOURCE_QC_PASS';else,qcStatus='SOURCE_QC_REQUIRES_STATISTIC_RECONCILIATION';end
receipt=struct('Date',char(datetime('now','Format','yyyy-MM-dd')),'MATLABVersion',version,'RuntimeSeconds',toc(clockStart),...
    'Status',qcStatus,'Records',records,'NoPerformanceAnalysis',true,...
    'Independence','Paired operations share the same reference model and seed.',...
    'Quantization','Quantized GTSDF source decoded using stored gains and offsets. The decoded signal defines the reference for archive errors.',...
    'SourceWindLabelDiscrepancy','The input name contains wsp04. The source documentation specifies a nominal cut-in speed of 3 m/s.');
json_write(fullfile(root,'diagnostics','external_QC_receipt.json'),receipt);
writetable(struct2table(vertcat(manifest{:})),fullfile(root,'00_data','external_manifest_portable.csv'));
manifestTable=struct2table(vertcat(manifest{:}));
disp(receipt.Status);disp(manifestTable(:,{'RecordID','Samples','Duration','DT'}));
end
function h=sha256(path)
md=java.security.MessageDigest.getInstance('SHA-256');f=fopen(path,'rb');cleaner=onCleanup(@()fclose(f));
while ~feof(f),md.update(fread(f,2^20,'*uint8'));end
h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[]));
end
function json_write(path,s)
f=fopen(path,'w','n','UTF-8');cleaner=onCleanup(@()fclose(f));fprintf(f,'%s',jsonencode(s,PrettyPrint=true));
end
