function s = read_anchor(path)
fid=fopen(path,'r','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));assert(strcmp(char(fread(fid,8,'*char')'),'DTAN0001'));
h=fread(fid,3,'uint32=>double')';assert(numel(h)==3);n=h(1);M=h(2);K=h(3);m=fread(fid,M,'uint32=>double')';angles=fread(fid,K,'double');C=reshape(fread(fid,M*K,'double'),M,K)';R=cell(K,1);
for k=1:K,rn=fread(fid,1,'uint32=>double');assert(~isempty(rn));R{k}=fread(fid,rn,'double');assert(numel(R{k})==rn);end
assert(isempty(fread(fid,1,'uint8')),'Trailing bytes.');assert(n>=1&&M>=1&&K>=1&&all(isfinite(C),'all')&&all(isfinite(angles)));
s=struct('Format','DTAN0001','m',m,'OriginalN',n,'Angles',angles,'Closed',C,'Residuals',{R},'BuildSeconds',NaN);s.TotalBytes=dtbaseline.anchor_bytes(s);
end
