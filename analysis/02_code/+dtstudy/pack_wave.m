function [Z,delta,bytes,info]=pack_wave(path,tc,xc,orders,counts,mode,meta,m)
fid=fopen(path,'w','ieee-le');assert(fid>=0);c=onCleanup(@()fclose(fid));n=sum(cellfun(@numel,tc));
dtstudy.header(fid,n,numel(tc),meta.origin,meta.scale,meta.t0,meta.dt,'DTWAV002');ep=0;tv=0;nodes=0;sourceIndices=cell(size(tc));
for k=1:numel(tc)
 t=tc{k};X=xc{k};N=numel(t);K=counts(k);
 if strcmp(mode,'adaptive'),ids=sort(orders{k}(1:K));else,ids=unique(round(linspace(1,N,K)))';end
 if N==1,ids=1;A=X;else,A=interp1(t(ids),X(ids,:),t,'linear');end
 E=X-A;epsilon=max(sqrt(sum(E.^2,2)));variation=sum(sqrt(sum(diff(E).^2,2)));
 assert(max(abs(E([1,end],:)),[],'all')<1e-12*max(1,max(abs(X),[],'all')));
 variation=variation+norm(E(1,:))+norm(E(end,:));
 fwrite(fid,24+16*numel(ids),'uint32');fwrite(fid,[N numel(ids)],'uint32');fwrite(fid,[epsilon variation],'double');fwrite(fid,X(ids,:)','double');sourceIndices{k}=ids;
 ep=max(ep,epsilon);tv=tv+variation;nodes=nodes+numel(ids);
end
clear c;d=dir(path);bytes=d.bytes;
fid=fopen(path,'r','ieee-le');c=onCleanup(@()fclose(fid));fseek(fid,64,'bof');parts=cell(size(tc));epRead=0;tvRead=0;
for k=1:numel(tc)
 len=fread(fid,1,'uint32');nk=fread(fid,2,'uint32');ev=fread(fid,2,'double');V=reshape(fread(fid,2*nk(2),'double'),2,[])';
 assert(len==24+16*nk(2)&&isequal(V,xc{k}(sourceIndices{k},:))&&nk(1)==size(xc{k},1));parts{k}=V;epRead=max(epRead,ev(1));tvRead=tvRead+ev(2);
end
assert(isempty(fread(fid,1,'*uint8')));Z=vertcat(parts{:});assert(ep==epRead&&tv==tvRead);
delta=((2*ep).^(m-1)*tv/2).^(1./m);
info=struct('Nodes',nodes,'MaxError',ep,'ErrorVariation',tv,'RootBound',delta,'Mode',mode,'SourceIndices',{sourceIndices});
save([path '.summary.mat'],'sourceIndices','-v7');
end
