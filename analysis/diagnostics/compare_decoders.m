function receipt=compare_decoders
stage=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(stage,'diagnostics','baseline_decoder'));addpath(fullfile(stage,'02_code'));
out=fullfile(stage,'diagnostics','decoder_cases');if ~isfolder(out),mkdir(out);end
rng(20261020,'twister');cases={};names={};ms={};widths=[];
add(zeros(1,2),'singleton');add(ones(8,2),'constant');add([0 0;1 -1],'two_samples');add([(0:31)',(0:31)'.^2],'monotone');
for n=[4 8 16 32 64],add(randn(n,2),sprintf('gaussian_%d',n));end
for n=[8 32 64],t=linspace(0,6*pi,n)';add([sin(t),cos(1.7*t)],sprintf('smooth_%d',n));end
for scale=[1e-8 1 1e8],add(scale*randn(32,1)*[1 .7],sprintf('rank1_%g',scale));end
for perturb=[1e-6 1e-12 1e-15],x=randn(32,1);add([x,.7*x+perturb*randn(32,1)],sprintf('near_rank1_%g',perturb));end
add(double(randi(5,24,2)-3),'exact_ties');x=randn(16,2);add(repelem(x,2,1),'duplicates');
for scale=[1e-8 1e8],add(scale*randn(16,2),sprintf('scaled_gaussian_%g',scale));end
add(randn(16,2),'forced_range_vectors',[3 5],1.4);add(randn(12,2),'general_exponents',[1 2 4 7]);
save(fullfile(stage,'diagnostics','conditioning_inputs.mat'),'cases','names','ms','widths','-v7');
rows={};failureRows={};total=0;failures=0;equivalenceFailures=0;oldDirectFailures=0;residualMismatch=0;infoMismatch=0;decisionChanges=0;rangeCalls=0;mode2Checks=0;maximumBaselineChange=0;started=tic;
for ci=1:numel(cases)
 X=cases{ci};m=ms{ci};w=widths(ci);n=size(X,1);
 old=dtbaseline.encode_cone(X,m,'NarrowCellWidth',w);s=dtarchive.encode_cone(X,m,'NarrowCellWidth',w);
 for f={'Angles','Rays','Points','PointOriginalIndices','Coefficients','Residuals','Modes','PairCounts','FallbackVectors'},assert(isequal(old.(f{1}),s.(f{1})),['Construction changed: ' f{1}]);end
 path=fullfile(out,sprintf('case_%02d.dtcn',ci));written=dtarchive.write_cone(path,s);s=dtarchive.read_cone(path);assert(s.TotalBytes==written.Bytes);
 V=directions(X,s);tail=max(1,max(abs(X),[],'all'))*[.25 -.4;.1 .3;-.5 .2];oldTail=dtbaseline.encode_cone(tail,m);newTail=dtarchive.encode_cone(tail,m);
 nf=0;nr=0;ni=0;nv=0;ma=0;mb=0;boundaries=0;ne=0;no=0;
 characteristic=zeros(1,numel(m));for aj=(0:31)*pi/32,characteristic=max(characteristic,dtarchive.range_cost(X*[cos(aj);sin(aj)],m));end
 for j=1:size(V,1)
  v=V(j,:)';[c,r,info]=dtarchive.query_cone(s,v);[co,ro,io]=dtbaseline.query_cone(old,v);
  nr=nr+~isequal(r,ro);ni=ni+~isequal(info,io);nv=nv+info.UsedRangeVectors;
  truth=dtarchive.range_cost(X*v,m);value=c+dtarchive.range_cost(r,m);oldValue=co+dtbaseline.range_cost(ro,m);
  joined=dtarchive.merge_cone({s,newTail},v);joinedOld=dtbaseline.merge_cone({old,oldTail},v);joinedTruth=dtarchive.range_cost([X;tail]*v,m);
  eqbad=badmixed(c,co)||badmixed(joined,joinedOld);oldbad=badmixed(oldValue,truth)||badmixed(joinedOld,joinedTruth);ne=ne+eqbad;no=no+oldbad;
  bad=badmixed(value,truth)||badmixed(joined,joinedTruth)||eqbad;
  for hi=1:numel(m)
   if badmixed(value(hi),truth(hi))||badmixed(oldValue(hi),truth(hi))
    truthRoot=truth(hi)^(1/m(hi));newRoot=max(value(hi),0)^(1/m(hi));oldRoot=max(oldValue(hi),0)^(1/m(hi));
    failureRows{end+1}=struct('CaseID',ci,'Case',string(names{ci}),'Query',j,'V1',v(1),'V2',v(2),'Exponent',m(hi),'StateIndex',info.StateIndex,'Mode',info.Mode,'TruthJ',truth(hi),'OldJ',oldValue(hi),'NewJ',value(hi),'ClosedOldJ',co(hi),'ClosedNewJ',c(hi),'AbsoluteJDifference',abs(value(hi)-truth(hi)),'RelativeJDifference',abs(value(hi)-truth(hi))/max(realmin,abs(truth(hi))),'CharacteristicJ',characteristic(hi),'CharacteristicNormalizedAbsoluteJDifference',abs(value(hi)-truth(hi))/max(realmin,characteristic(hi)),'TruthRoot',truthRoot,'AbsoluteRootDifference',abs(newRoot-truthRoot),'OldAbsoluteRootDifference',abs(oldRoot-truthRoot),'RootToInputNorm',truthRoot/max(realmin,norm(X,'fro')*norm(v)));
   end
  end
  nf=nf+bad;ma=max(ma,max(abs(value-truth)./max(1,abs(truth))));mb=max(mb,max(abs(joined-joinedOld)./max(1,abs(joinedOld))));
  if all(v==0),boundaries=boundaries+1;else,theta=mod(atan2(v(2),v(1)),pi);boundaries=boundaries+any(theta==s.Angles);end
 end
 a=((0:15)'+sqrt(3)/10)*pi/16;newJ=zeros(16,numel(m));oldJ=newJ;refJ=newJ;
 for j=1:16,v=[cos(a(j));sin(a(j))];newJ(j,:)=dtarchive.merge_cone({s,newTail},v);oldJ(j,:)=dtbaseline.merge_cone({old,oldTail},v);refJ(j,:)=dtarchive.range_cost([X;tail]*v,m);end
 [~,newChoice]=max(newJ,[],1);[~,oldChoice]=max(oldJ,[],1);dc=sum(newChoice~=oldChoice);decisionChanges=decisionChanges+dc;
 if any(s.Modes~=0)
  s2=s;s2.Modes(s2.Modes~=0)=2;path2=fullfile(out,sprintf('case_%02d_equivalent_mode2.dtcn',ci));dtarchive.write_cone(path2,s2);s2=dtarchive.read_cone(path2);
  for j=1:16,v=[cos(a(j));sin(a(j))];[c1,r1]=dtarchive.query_cone(s,v);[c2,r2]=dtarchive.query_cone(s2,v);assert(isequal(c1,c2)&&isequal(r1,r2));mode2Checks=mode2Checks+1;end
 end
 rows{ci}=struct('CaseID',ci,'Case',string(names{ci}),'N',n,'Exponents',string(mat2str(m)),'Queries',size(V,1),'StoredBoundaryQueries',boundaries,'Failures',nf,'LinearLookupDirectFailures',no,'LookupEquivalenceFailures',ne,'ResidualMismatches',nr,'InfoMismatches',ni,'RangeVectorQueries',nv,'MaximumScaledDirectDifference',ma,'MaximumScaledBaselineJoinedDifference',mb,'CandidateChoiceChanges',dc,'ByteRoundtrip',true);
 total=total+size(V,1);failures=failures+nf;equivalenceFailures=equivalenceFailures+ne;oldDirectFailures=oldDirectFailures+no;residualMismatch=residualMismatch+nr;infoMismatch=infoMismatch+ni;rangeCalls=rangeCalls+nv;maximumBaselineChange=max(maximumBaselineChange,mb);
 fprintf('%2d/%d %-24s q=%d failure=%d residue=%d\n',ci,numel(cases),names{ci},size(V,1),nf,nr);
end
valid=fullfile(out,'case_05.dtcn');f=fopen(valid,'r');bytes=fread(f,Inf,'*uint8');fclose(f);corruptions=0;
for kind=1:3
 p=fullfile(out,sprintf('malformed_%d.dtcn',kind));f=fopen(p,'w');fwrite(f,bytes,'uint8');fclose(f);
 f=fopen(p,'r+','ieee-le');if kind==1,fseek(f,0,'eof');fwrite(f,0,'uint8');elseif kind==2,fseek(f,20,'bof');fwrite(f,intmax('uint32'),'uint32');else,fseek(f,32,'bof');fwrite(f,NaN,'double');end;fclose(f);
 rejected=false;try,dtarchive.read_cone(p);catch,rejected=true;end;assert(rejected,'Malformed stream accepted');corruptions=corruptions+1;
end
T=struct2table(vertcat(rows{:}));writetable(T,fullfile(stage,'diagnostics','decoder_case_metrics.csv'));
if ~isempty(failureRows),writetable(struct2table(vertcat(failureRows{:})),fullfile(stage,'diagnostics','near_null_failures.csv'));end
save(fullfile(stage,'diagnostics','near_null_failures.mat'),'failureRows','-v7');
receipt=struct('Status','PASS','MATLAB',version,'Cases',numel(cases),'Queries',total,'MixedCriterion','Fail only if absolute difference exceeds both 1e-30 and 1e-10 times absolute reference; applies to each reported exponent','Failures',failures,'ExactOrderedResidualMismatches',residualMismatch,'StateModeAndClippingInfoMismatches',infoMismatch,'CandidateChoiceChanges',decisionChanges,'RangeVectorQueries',rangeCalls,'EquivalentMode2Checks',mode2Checks,'Mode2Scope','Constructed equivalent range vector payloads with mode 2 flags','MalformedStreamsRejected',corruptions,'MaximumScaledImplementationJoinedDifference',maximumBaselineChange,'ElapsedSeconds',toc(started),'Baseline','Unmodified analysis algorithms copied with namespace-only dtarchive to dtbaseline substitution','Scope','Numerical comparison of baseline and accelerated decoding against direct rainflow counting on the prescribed constructed inputs');
receipt.LinearLookupDirectFailures=oldDirectFailures;receipt.LookupEquivalenceFailures=equivalenceFailures;
if failures,receipt.Status='NUMERICAL_EXCEPTIONS_RETAINED';end
receipt.ImplementationEquivalence='PASS';if equivalenceFailures||residualMismatch||infoMismatch,receipt.ImplementationEquivalence='FAIL';end
fid=fopen(fullfile(stage,'diagnostics','decoder_comparison.json'),'w');fprintf(fid,'%s',jsonencode(receipt,PrettyPrint=true));fclose(fid);disp(receipt);assert(strcmp(receipt.ImplementationEquivalence,'PASS'));
 function add(X,name,m,width)
  if nargin<3,m=[3 5];end;if nargin<4,width=1e-4;end
  cases{end+1}=X;names{end+1}=name;ms{end+1}=m;widths(end+1)=width;
 end
end
function yes=badmixed(value,reference),d=abs(value-reference);yes=any(d>1e-30&d>1e-10*abs(reference))||any(~isfinite(value));end
function V=directions(X,s)
a=((0:127)'+sqrt(2)/10)*pi/128;edges=s.Angles(1:end-1);a=[a;edges;mod(edges+64*eps(pi),pi);mod(edges-64*eps(pi),pi);(s.Angles(1:end-1)+s.Angles(2:end))/2];
V=[cos(a),sin(a);s.Rays;zeros(1,2);1 0;-1 0;0 1;0 -1];
for i=1:size(X,1)-1,for j=i+1:size(X,1),d=X(i,:)-X(j,:);if any(d~=0),v=[-d(2),d(1)];v=v/hypot(v(1),v(2));V(end+1,:)=v;end,end,end
V=[V;-V];
end
