function workflow(outdir)
if nargin<1 || isempty(outdir),outdir=fullfile(fileparts(fileparts(mfilename('fullpath'))),'output');end
if ~isfolder(outdir),mkdir(outdir);end
dataDir=fullfile(outdir,'source');if ~isfolder(dataDir),mkdir(dataDir);end
X=[0 0;.8 .2;-.5 1.2;1.1 -.2;.2 .4;-.7 -.8;.9 .8;-.2 1.1;0 -.5;1.2 .1;-.4 -.7;.6 1;0 .2];
t=(0:size(X,1)-1)';win={1:4,5:8,9:13};retained=[1 3 4 5 7 8 9 11 13];
writetable(table(t,X(:,1),X(:,2),'VariableNames',{'OrderedSample','IllustrativeX1','IllustrativeX2'}),fullfile(dataDir,'Fig01_IllustrativeHistory.csv'));
events=[0;pi/2;pi];
for i=1:3,for j=i+1:4,d=X(i,:)-X(j,:);if any(d),events(end+1)=mod(atan2(d(1),-d(2)),pi);end,end,end
events=unique(events);
writetable(table(events,'VariableNames',{'AllPairAndHelperAnglesRad'}),fullfile(dataDir,'Fig01_IllustrativeEvents.csv'));
writetable(table(retained',t(retained),X(retained,1),X(retained,2),'VariableNames',{'SampleIndex','OrderedSample','IllustrativeX1','IllustrativeX2'}),fullfile(dataDir,'Fig01_IllustrativeVertices.csv'));
end
