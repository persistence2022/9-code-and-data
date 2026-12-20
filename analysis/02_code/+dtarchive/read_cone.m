function s=read_cone(path)
f=fopen(path,'r','ieee-le');assert(f>=0);c=onCleanup(@()fclose(f));fseek(f,0,'eof');fileBytes=ftell(f);fseek(f,0,'bof');assert(fileBytes>=40,'Truncated cone header');assert(strcmp(char(fread(f,8,'*char')'),'DTCN0001'));
h=fread(f,6,'uint32=>double')';assert(numel(h)==6);n=h(1);M=h(2);originalE=h(3);E=h(4);P=h(5);F=h(6);
assert(n>=1&&M>=1&&M<=fileBytes/4&&E>=2&&originalE>=E&&P>=1&&P<=n&&24*(E+1)+20*P+16*F<=fileBytes,'Invalid cone dimensions');
narrow=fread(f,1,'double');assert(isscalar(narrow)&&isfinite(narrow)&&narrow>0&&narrow<pi/2);m=fread(f,M,'uint32=>double')';assert(numel(m)==M&&all(m>=1));
minimumBytes=40+4*M+24*(E+1)+20*P+8*E*sum(m+1)+17*E+16*F;
assert(minimumBytes<=fileBytes,'Cone dimensions exceed file length');
angles=fread(f,E+1,'double');rays=reshape(fread(f,2*(E+1),'double'),2,E+1)';points=reshape(fread(f,2*P,'double'),2,P)';ix=fread(f,P,'*uint32');C=reshape(fread(f,E*sum(m+1),'double'),sum(m+1),E)';modes=fread(f,E,'*uint8');counts=fread(f,E,'*uint32');
nr=fread(f,E,'uint32=>double');assert(numel(nr)==E&&all(nr>=1)&all(nr<=n)&&4*sum(nr)<=fileBytes);R=cell(E,1);for k=1:E,R{k}=fread(f,nr(k),'*uint32');assert(numel(R{k})==nr(k)&&all(R{k}>=1&R{k}<=P));end
nf=fread(f,E,'uint32=>double');assert(numel(nf)==E&&sum(nf)==F);D=cell(E,1);for k=1:E,D{k}=reshape(fread(f,2*nf(k),'double'),2,nf(k))';assert(all(isfinite(D{k}),'all'));end
assert(isempty(fread(f,1,'*uint8')));assert(all(isfinite(angles))&&all(diff(angles)>0)&&angles(1)==0&&angles(end)==pi);assert(numel(modes)==E&&all(modes<=2));
assert(all(isfinite(rays),'all')&&all(isfinite(points),'all')&&all(isfinite(C),'all')&&all(C>=0,'all'));
assert(all(ix>=1&ix<=n)&&all(diff(double(ix))>0)&&all(double(counts)<=floor(n/2)));
assert(all(nf(modes==0)==0)&&all(nf(modes~=0)==double(counts(modes~=0))));
assert(max(abs(rays-[cos(angles),sin(angles)]),[],'all')<=1e-12,'Stored rays disagree with angular partition');
determinants=rays(1:end-1,1).*rays(2:end,2)-rays(1:end-1,2).*rays(2:end,1);assert(all(determinants(modes==0)>0),'Singular polynomial cone');
s=struct('Format','DTCN0001','m',m,'OriginalN',n,'OriginalEventCount',originalE,'Angles',angles,'Rays',rays,'Points',points,'PointOriginalIndices',ix,'Coefficients',C,'Residuals',{R},'PairCounts',counts,'Modes',modes,'FallbackVectors',{D},'NarrowCellWidth',narrow,'EffectiveEventCount',E);
s.TotalBytes=dtarchive.cone_bytes(s);s.RawPairedBytes=32+16*n;assert(ftell(f)==s.TotalBytes);
end
