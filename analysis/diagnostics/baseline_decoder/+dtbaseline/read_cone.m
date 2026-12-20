function s=read_cone(path)
f=fopen(path,'r','ieee-le');assert(f>=0);c=onCleanup(@()fclose(f));assert(strcmp(char(fread(f,8,'*char')'),'DTCN0001'));
h=fread(f,6,'uint32=>double')';assert(numel(h)==6);n=h(1);M=h(2);originalE=h(3);E=h(4);P=h(5);F=h(6);narrow=fread(f,1,'double');m=fread(f,M,'uint32=>double')';
angles=fread(f,E+1,'double');rays=reshape(fread(f,2*(E+1),'double'),2,E+1)';points=reshape(fread(f,2*P,'double'),2,P)';ix=fread(f,P,'*uint32');C=reshape(fread(f,E*sum(m+1),'double'),sum(m+1),E)';modes=fread(f,E,'*uint8');counts=fread(f,E,'*uint32');
nr=fread(f,E,'uint32=>double');assert(numel(nr)==E);R=cell(E,1);for k=1:E,R{k}=fread(f,nr(k),'*uint32');assert(numel(R{k})==nr(k)&&all(R{k}>=1&R{k}<=P));end
nf=fread(f,E,'uint32=>double');assert(sum(nf)==F);D=cell(E,1);for k=1:E,D{k}=reshape(fread(f,2*nf(k),'double'),2,nf(k))';end
assert(isempty(fread(f,1,'*uint8')));assert(all(diff(angles)>0)&&angles(1)==0&&angles(end)==pi);assert(all(modes<=2));
s=struct('Format','DTCN0001','m',m,'OriginalN',n,'OriginalEventCount',originalE,'Angles',angles,'Rays',rays,'Points',points,'PointOriginalIndices',ix,'Coefficients',C,'Residuals',{R},'PairCounts',counts,'Modes',modes,'FallbackVectors',{D},'NarrowCellWidth',narrow,'EffectiveEventCount',E);
s.TotalBytes=dtbaseline.cone_bytes(s);s.RawPairedBytes=32+16*n;assert(ftell(f)==s.TotalBytes);
end
