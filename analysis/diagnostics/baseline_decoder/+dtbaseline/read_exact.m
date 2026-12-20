function s = read_exact(path)
fid=fopen(path,'r','ieee-le');assert(fid>=0,'Cannot open archive.');cleanup=onCleanup(@()fclose(fid));
assert(strcmp(char(fread(fid,8,'*char')'),'DTEX0001'),'Unknown exact-archive magic.');
h=fread(fid,6,'uint32=>double')';assert(numel(h)==6);n=h(1);M=h(2);E=h(3);P=h(4);guard=logical(h(5));G=h(6);
tol=fread(fid,1,'double');m=fread(fid,M,'uint32=>double')';angles=fread(fid,E,'double');normals=reshape(fread(fid,2*E,'double'),2,E)';
original=fread(fid,P,'*uint32');points=reshape(fread(fid,2*P,'double'),2,P)';C=reshape(fread(fid,2*E*sum(m+1),'double'),sum(m+1),2*E)';pairs=fread(fid,2*E,'*uint32');R=cell(2*E,1);
for k=1:2*E,rn=fread(fid,1,'uint32=>double');assert(~isempty(rn));R{k}=fread(fid,rn,'*uint32');assert(numel(R{k})==rn && all(R{k}>=1 & R{k}<=P));end
missing=fread(fid,G,'*uint32');missingPoints=reshape(fread(fid,2*G,'double'),2,G)';assert(isempty(fread(fid,1,'uint8')),'Trailing bytes.');
assert(n>=1&&M>=1&&E>=1&&P>=1&&G<=n&&numel(original)==P&&numel(m)==M);
assert(all(diff(angles)>0)&&angles(1)==0&&all(angles>=0&angles<pi));
assert(all(isfinite(points),'all')&&all(isfinite(C),'all')&&all(m>=1&mod(m,1)==0));
assert(all(original>=1&original<=n)&&all(missing>=1&missing<=n)&&numel(unique([original;missing]))==P+G);
if guard,assert(P+G==n);else,assert(G==0);end
s=struct('Format','DTEX0001','m',m,'OriginalN',n,'Angles',angles,'EventNormals',normals,'Points',points,...
 'PointOriginalIndices',original,'Coefficients',C,'Residuals',{R},'PairCounts',pairs,'KeepRawGuard',guard,...
 'GuardMissingIndices',missing,'GuardMissingPoints',missingPoints,'BuildSeconds',NaN,'GuardAngleTolerance',tol);
s.CoreStateBytes=dtbaseline.exact_bytes(s,false);s.TotalBytes=dtbaseline.exact_bytes(s,true);s.GuardRawBytes=s.TotalBytes-s.CoreStateBytes;s.RawPairedBytes=32+16*n;
end
