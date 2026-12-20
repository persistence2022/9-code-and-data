function receipt=compare_query_times
stage=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(stage,'diagnostics','baseline_decoder'));addpath(fullfile(stage,'02_code'));
out=fullfile(stage,'04_results','exact');F=dir(fullfile(out,'cache','*','cone_record.dtrec'));assert(numel(F)==96);
a=[((0:63)'+sqrt(2)/10)*pi/64;((0:15)'+sqrt(3)/10)*pi/16];V=[cos(a),sin(a)];rows=cell(numel(F),1);alltimes=[];started=tic;
for i=1:numel(F)
 p=fullfile(F(i).folder,F(i).name);states=unpack(p,stage);raw=fullfile(F(i).folder,'raw_record.dtraw');f=fopen(raw,'r','ieee-le');fseek(f,64,'bof');X=reshape(fread(f,Inf,'double'),2,[])';fclose(f);
 Jold=zeros(80,2);Jnew=Jold;Jraw=Jold;
 for j=1:80,v=V(j,:)';Jold(j,:)=dtbaseline.merge_cone(states,v);Jnew(j,:)=dtarchive.merge_cone(states,v);Jraw(j,:)=dtarchive.range_cost(X*v,[3 5]);end
 d=abs(Jnew-Jold);assert(~any(d>1e-30&d>1e-10*abs(Jold),'all'));
 [~,oldChoice]=max(Jold(65:80,:),[],1);[~,newChoice]=max(Jnew(65:80,:),[],1);assert(isequal(oldChoice,newChoice));
 times=zeros(5,3);
 for rep=1:5
  order=mod((0:2)+rep+i-2,3)+1;
  for method=order
   tt=tic;
   if method==1,for j=1:80,dtbaseline.merge_cone(states,V(j,:)');end
   elseif method==2,for j=1:80,dtarchive.merge_cone(states,V(j,:)');end
   else,for j=1:80,dtarchive.range_cost(X*V(j,:)',[3 5]);end,end
   times(rep,method)=toc(tt);
  end
 end
 q=load(fullfile(F(i).folder,'result.mat'),'S');s=q.S;
 rows{i}=struct('RecordID',s.RecordID,'Dataset',s.Dataset,'ChunkSamples',s.ChunkSamples,'Queries',80,'Repeats',5,'LinearMedianSeconds',median(times(:,1)),'BinaryMedianSeconds',median(times(:,2)),'RawMedianSeconds',median(times(:,3)),'BinaryToLinearTimeRatio',median(times(:,2))/median(times(:,1)),'BinaryToRawTimeRatio',median(times(:,2))/median(times(:,3)),'MaximumScaledLookupDifference',max(abs(Jnew-Jold)./max(1,abs(Jold)),[],'all'),'CandidateChoiceChanges',sum(oldChoice~=newChoice),'ConeBytes',s.ConeBytes,'RawBytes',s.RawBytes);
 for rep=1:5,alltimes=[alltimes; i rep times(rep,:)];end
 fprintf('Paired warmed timing %d/%d\n',i,numel(F));
end
T=struct2table(vertcat(rows{:}));writetable(T,fullfile(out,'lookup_comparison.csv'));writetable(array2table(alltimes,'VariableNames',{'CaseIndex','Repetition','OldSeconds','NewSeconds','RawSeconds'}),fullfile(out,'query_time_repetitions.csv'));
receipt=struct('Status','PASS','MATLAB',version,'Cases',height(T),'QueriesPerCase',80,'TimedRepeats',5,'MedianBinaryToLinearTimeRatio',median(T.BinaryToLinearTimeRatio),'MedianBinaryToRawTimeRatio',median(T.BinaryToRawTimeRatio),'CandidateChoiceChanges',sum(T.CandidateChoiceChanges),'ElapsedSeconds',toc(started),'Scope','The same decoded states, raw binary64 data and 80 directions are evaluated with method order rotated by case and repetition. The baseline uses the same analysis namespace copy. Warm query timings exclude loading and encoding.');
f=fopen(fullfile(stage,'diagnostics','compare_query_times_receipt.json'),'w');fprintf(f,'%s',jsonencode(receipt,PrettyPrint=true));fclose(f);disp(receipt);
end
function states=unpack(path,stage)
f=fopen(path,'r','ieee-le');c=onCleanup(@()fclose(f));magic=char(fread(f,8,'*char')');assert(strcmp(magic,'DTREC001'));h=fread(f,4,'uint32=>double');fread(f,5,'double');states=cell(h(3),1);
for k=1:h(3),n=fread(f,1,'uint32=>double');b=fread(f,n,'*uint8');p=[tempname(fullfile(stage,'diagnostics')) '.dtcn'];g=fopen(p,'w');fwrite(g,b,'uint8');fclose(g);states{k}=dtarchive.read_cone(p);delete(p);end
end
