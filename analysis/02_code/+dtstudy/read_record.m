function [t,Y,qc]=read_record(row,projectRoot)
file=fullfile(projectRoot,char(row.SourceRelativePath));actual=dtstudy.hash(file);
assert(strcmp(actual,char(row.NumericFileSHA256)),'dtstudy:SourceChanged','Source hash differs');
if row.SourceFormat=="original55"
 fid=fopen(file,'r');assert(fid>=0);c=onCleanup(@()fclose(fid));for k=1:4,fgetl(fid);end
 v=fscanf(fid,'%f');assert(mod(numel(v),55)==0);A=reshape(v,55,[])';clear c;t=A(:,1);Y=A(:,[51 52]);
else
 A=readmatrix(file);t=A(:,1);Y=A(:,2:3);
end
assert(size(Y,1)==row.Samples&&all(isfinite([t Y]),'all')&&all(diff(t)>0),'dtstudy:InputQC','Finiteness, shape or monotonic time failed');
d=diff(t);mid=median(d);assert(max(d)<3.01*mid,'dtstudy:Gap','A gap requires explicit segmentation, not silent concatenation');
qc=struct('RecordID',char(row.RecordID),'SourceSHA256',actual,'N',numel(t),'Duration',t(end)-t(1),'MedianDT',mid,'MinDT',min(d),'MaxDT',max(d),'Nonfinite',0,'NonincreasingTime',0,'ChannelsConstant',[all(Y(:,1)==Y(1,1)),all(Y(:,2)==Y(1,2))],'Rank',rank(Y-mean(Y,1)),'Min',min(Y,[],1),'Max',max(Y,[],1),'RMS',sqrt(mean((Y-mean(Y,1)).^2,1)),'RepeatedPairedRows',sum(all(diff(Y)==0,2)),'Interpretation','QC describes numerical inputs; no automatic physical-outlier deletion');
qc.IrregularStepCount=sum(abs(d-mid)>1e-6*mid);qc.MaxStepRatio=max(d)/mid;
qc.ObservationScope='Fatigue of the observed ordered amplitude sequence; unobserved loads are not imputed. The raw comparator preserves normalized paired amplitudes and median DT, not the complete irregular timestamp vector or bitwise original units.';
end
