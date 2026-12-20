function state = encode_exact(X,m,varargin)
if nargin<2,m=[3 5];end
p=inputParser;p.addParameter('KeepRawGuard',true,@(x)islogical(x)&&isscalar(x));p.parse(varargin{:});
validateattributes(X,{'double'},{'real','finite','2d','ncols',2,'nonempty'});
validateattributes(m,{'double'},{'real','finite','vector','integer','>=',1});
started=tic;m=m(:)';n=size(X,1);angles=zeros(n*(n-1)/2+1,1);normals=zeros(numel(angles),2);normals(1,:)=[1 0];q=1;
for i=1:n-1
 for j=i+1:n
  d=X(i,:)-X(j,:);
  if any(d~=0)
   u=[-d(2),d(1)];u=u/hypot(u(1),u(2));
   if u(2)<0 || (u(2)==0 && u(1)<0),u=-u;end
   a=mod(atan2(u(2),u(1)),pi);
   q=q+1;angles(q)=a;normals(q,:)=u;
  end
 end
end
[angles,ia]=unique(angles(1:q),'sorted');normals=normals(ia,:);E=numel(angles);
edge=[angles;pi];mid=(edge(1:end-1)+edge(2:end))/2;
offset=[0 cumsum(m+1)];C=zeros(2*E,offset(end));R=cell(2*E,1);pairCounts=zeros(2*E,1,'uint32');topologyKeys=cell(2*E,1);
for k=1:2*E
 if k<=E,v=[cos(mid(k));sin(mid(k))];else,v=normals(k-E,:)';end
 [~,~,R{k},pairs]=dtbaseline.reduce4(X*v,m);pairCounts(k)=size(pairs,1);
 canonicalPairs=sortrows(sort(pairs,2));topologyKeys{k}=[sprintf('%u,',R{k}) '|' sprintf('%u,',canonicalPairs')];
 for j=1:size(pairs,1)
  d=X(pairs(j,1),:)-X(pairs(j,2),:);
  if d*v<0,d=-d;end
  for h=1:numel(m)
   for b=0:m(h)
    C(k,offset(h)+b+1)=C(k,offset(h)+b+1)+nchoosek(m(h),b)*d(1)^(m(h)-b)*d(2)^b;
   end
  end
 end
end
assert(all(isfinite(C),'all'),'dtarchive:Overflow','Polynomial coefficients overflowed. Scale the common physical coordinate system.');
used=unique(vertcat(R{:}));lookup=zeros(n,1,'uint32');lookup(used)=1:numel(used);
for k=1:numel(R),R{k}=lookup(R{k});end
state=struct('Format','DTEX0001','m',m,'OriginalN',n,'Angles',angles,'EventNormals',normals,...
 'Points',X(used,:),'PointOriginalIndices',uint32(used),'Coefficients',C,'Residuals',{R},...
 'PairCounts',pairCounts,'KeepRawGuard',p.Results.KeepRawGuard,'GuardMissingIndices',uint32([]),'GuardMissingPoints',zeros(0,2),...
 'BuildSeconds',toc(started),'GuardAngleTolerance',64*eps(pi),'DiagnosticTopologyKeys',{topologyKeys});
if p.Results.KeepRawGuard
 missing=setdiff(uint32((1:n)'),used);state.GuardMissingIndices=missing;state.GuardMissingPoints=X(missing,:);
end
state.CoreStateBytes=dtbaseline.exact_bytes(state,false);state.TotalBytes=dtbaseline.exact_bytes(state,true);
state.GuardRawBytes=state.TotalBytes-state.CoreStateBytes;
state.RawPairedBytes=32+16*n;
end
