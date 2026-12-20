function [decoded,bytes]=pack_anchor(path,states,meta)
temp=[path '.chunk'];decoded=cell(size(states));fid=fopen(path,'w','ieee-le');assert(fid>=0);c=onCleanup(@()fclose(fid));
n=sum(cellfun(@(s)s.OriginalN,states));dtstudy.header(fid,n,numel(states),meta.origin,meta.scale,meta.t0,meta.dt,'DTANC001');
for k=1:numel(states)
 dtarchive.write_anchor(temp,states{k});f=fopen(temp,'rb');raw=fread(f,inf,'*uint8');fclose(f);fwrite(fid,numel(raw),'uint32');fwrite(fid,raw,'uint8');
end
clear c;delete(temp);d=dir(path);bytes=d.bytes;
fid=fopen(path,'r','ieee-le');c=onCleanup(@()fclose(fid));fseek(fid,64,'bof');
for k=1:numel(states)
 len=fread(fid,1,'uint32');raw=fread(fid,len,'*uint8');f=fopen(temp,'wb');fwrite(f,raw,'uint8');fclose(f);decoded{k}=dtarchive.read_anchor(temp);
 assert(isequal(decoded{k}.Closed,states{k}.Closed)&&isequal(decoded{k}.Residuals,states{k}.Residuals));
end
assert(isempty(fread(fid,1,'*uint8')));clear c;delete(temp);
end
