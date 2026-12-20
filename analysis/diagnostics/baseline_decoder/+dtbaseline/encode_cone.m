function s=encode_cone(X,m,varargin)
if nargin<2,m=[3 5];end
p=inputParser;p.addParameter('NarrowCellWidth',1e-4,@(v)isnumeric(v)&&isscalar(v)&&v>0&&v<pi/2);p.parse(varargin{:});
validateattributes(X,{'double'},{'real','finite','2d','ncols',2,'nonempty'});validateattributes(m,{'double'},{'real','finite','vector','integer','>=',1});
started=tic;n=size(X,1);m=m(:)';a=zeros(n*(n-1)/2+2,1);u=zeros(numel(a),2);a(1:2)=[0;pi/2];u(1:2,:)=[1 0;0 1];q=2;
for i=1:n-1,for j=i+1:n,d=X(i,:)-X(j,:);if any(d~=0),v=[-d(2),d(1)];v=v/hypot(v(1),v(2));if v(2)<0||(v(2)==0&&v(1)<0),v=-v;end;q=q+1;a(q)=mod(atan2(v(2),v(1)),pi);u(q,:)=v;end,end,end
[a,ix]=unique(a(1:q),'sorted');u=u(ix,:);u(a==0,:)=[1 0];u(a==pi/2,:)=[0 1];originalE=numel(a);edge=[a;pi];rays=[u;-1 0];
P=cell(originalE,1);R=cell(originalE,1);
for k=1:originalE
 th=edge(k)+(edge(k+1)-edge(k))/2;v=[cos(th);sin(th)];[~,~,R{k},pairs]=dtbaseline.reduce4(X*v,m);
 if ~isempty(pairs),D=X(pairs(:,1),:)-X(pairs(:,2),:);flip=D*v<0;pairs(flip,:)=pairs(flip,[2 1]);pairs=sortrows(pairs,[1 2]);end
 P{k}=pairs;
end
starts=1;ends=[];
for k=2:originalE
 if a(k)~=pi/2 && isequal(P{k},P{k-1}) && isequal(R{k},R{k-1})
  continue;
 end
 ends(end+1)=k-1;starts(end+1)=k;
end
ends(end+1)=originalE;E=numel(starts);edges=[edge(starts);pi];basis=[rays(starts,:);-1 0];
offset=[0 cumsum(m+1)];C=zeros(E,offset(end));res=R(starts);modes=zeros(E,1,'uint8');fallback=cell(E,1);pairCounts=zeros(E,1,'uint32');maxCorrection=0;negativeClips=0;
for k=1:E
 pairs=P{starts(k)};D=X(pairs(:,1),:)-X(pairs(:,2),:);pairCounts(k)=size(D,1);fallback{k}=zeros(0,2);
 if edges(k+1)-edges(k)<p.Results.NarrowCellWidth
  modes(k)=1;fallback{k}=D;continue;
 end
 z=D*basis(k:k+1,:)';tol=128*eps*max(sqrt(sum(D.^2,2)),realmin);
 if any(z < -tol,'all')
  modes(k)=2;fallback{k}=D;continue;
 end
 negativeClips=negativeClips+sum(z(:)<0);if ~isempty(z),maxCorrection=max(maxCorrection,max([0;-z(:)]));end;z=max(z,0);
 for h=1:numel(m),for b=0:m(h),C(k,offset(h)+b+1)=nchoosek(m(h),b)*sum(z(:,1).^(m(h)-b).*z(:,2).^b);end,end
end
assert(all(isfinite(C),'all'),'dtarchive:ConeOverflow','Local polynomial overflow. Use a common coordinate scale.');
used=unique(vertcat(res{:}));lookup=zeros(n,1,'uint32');lookup(used)=1:numel(used);for k=1:E,res{k}=lookup(res{k});end
s=struct('Format','DTCN0001','m',m,'OriginalN',n,'OriginalEventCount',originalE,'Angles',edges,'Rays',basis,'Points',X(used,:),'PointOriginalIndices',uint32(used),'Coefficients',C,'Residuals',{res},'PairCounts',pairCounts,'Modes',modes,'FallbackVectors',{fallback},'NarrowCellWidth',p.Results.NarrowCellWidth,'NegativeEndpointClips',negativeClips,'MaximumEndpointCorrection',maxCorrection,'BuildSeconds',toc(started));
s.TotalBytes=dtbaseline.cone_bytes(s);s.RawPairedBytes=32+16*n;s.EffectiveEventCount=E;
end
