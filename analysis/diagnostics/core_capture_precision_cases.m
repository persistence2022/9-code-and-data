function core_capture_precision_cases
stage=fileparts(fileparts(mfilename('fullpath')));addpath(fullfile(stage,'02_code'));
load(fullfile(stage,'diagnostics','conditioning_inputs.mat'),'cases');
load(fullfile(stage,'diagnostics','near_null_failures.mat'),'failureRows');
A=[failureRows{:}];ix15=find([A.CaseID]==15);ix16=find([A.CaseID]==16);
[~,j]=max([A(ix15).RelativeJDifference]);chosen=ix15(j);
[~,j]=max([A(ix15).AbsoluteJDifference]);chosen(end+1)=ix15(j);
[~,j]=max([A(ix16).RelativeJDifference]);chosen(end+1)=ix16(j);
rows=cell(5,1);
for q=1:5
 if q<=3,f=A(chosen(q));X=cases{f.CaseID};v=[f.V1;f.V2];cid=f.CaseID;label='selected_failure';
 else,cid=[7 16];cid=cid(q-3);X=cases{cid};v=[cos(.37);sin(.37)];label='non_null_control';end
 s=dtarchive.read_cone(fullfile(stage,'diagnostics','decoder_cases',sprintf('case_%02d.dtcn',cid)));
 [closed,res,info]=dtarchive.query_cone(s,v);k=info.StateIndex;
 edges=[0;pi/2];for i=1:size(X,1)-1,for j=i+1:size(X,1),d=X(i,:)-X(j,:);if any(d~=0),u=[-d(2),d(1)];u=u/hypot(u(1),u(2));if u(2)<0||(u(2)==0&&u(1)<0),u=-u;end;edges(end+1)=mod(atan2(u(2),u(1)),pi);end,end,end
 edges=[unique(edges,'sorted');pi];ei=find(edges==s.Angles(k),1);mid=edges(ei)+(edges(ei+1)-edges(ei))/2;vv=[cos(mid);sin(mid)];[~,~,~,pairs]=dtarchive.reduce4(X*vv,[3 5]);
 if ~isempty(pairs),D=X(pairs(:,1),:)-X(pairs(:,2),:);flip=D*vv<0;pairs(flip,:)=pairs(flip,[2 1]);pairs=sortrows(pairs,[1 2]);end
 D=X(pairs(:,1),:)-X(pairs(:,2),:);if info.Mode~=0,assert(isequal(D,s.FallbackVectors{k}),'Stored trace reconstruction mismatch');end
 rp=s.Points(s.Residuals{k},:);J=dtarchive.range_cost(X*v,[3 5]);VJ=closed+dtarchive.range_cost(res,[3 5]);
 characteristic=zeros(1,2);for a=(0:31)*pi/32,characteristic=max(characteristic,dtarchive.range_cost(X*[cos(a);sin(a)],[3 5]));end
 rows{q}=struct('Selection',label,'CaseID',cid,'StateIndex',k,'Mode',info.Mode,'X',hexarray(X),'V',hexarray(v),'ProjectedDouble',hexarray(X*v),'Pairs',double(pairs),'ResidualPointIDs',double(s.PointOriginalIndices(s.Residuals{k})),'RangeVectors',hexarray(D),'ProjectedRangesDouble',hexarray(D*v),'ProjectedResidualDouble',hexarray(res),'Rays',hexarray(s.Rays(k:k+1,:)),'Coefficients',hexarray(s.Coefficients(k,:)),'DirectJ',hexarray(J),'ArchivedJ',hexarray(VJ),'ClosedJ',hexarray(closed),'CharacteristicJ',hexarray(characteristic));
 if q<=3,rows{q}.Failure=f;end
end
save(fullfile(stage,'diagnostics','precision_selected_inputs.mat'),'rows','-v7');
fid=fopen(fullfile(stage,'diagnostics','precision_selected_inputs.json'),'w');fprintf(fid,'%s',jsonencode(rows,PrettyPrint=true));fclose(fid);
fprintf('Saved %d exact binary64 diagnostic cases.\n',numel(rows));
end
function s=hexarray(x),s=struct('Shape',size(x),'ColumnMajorHex',{cellstr(num2hex(x(:)))});end
