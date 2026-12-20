function bytes=write_raw(path,X,meta)
fid=fopen(path,'w','ieee-le');assert(fid>=0);c=onCleanup(@()fclose(fid));dtstudy.header(fid,size(X,1),1,meta.origin,meta.scale,meta.t0,meta.dt,'DTRAW001');fwrite(fid,X','double');clear c
d=dir(path);bytes=d.bytes;assert(bytes==64+16*size(X,1));
fid=fopen(path,'r','ieee-le');c=onCleanup(@()fclose(fid));fseek(fid,64,'bof');Y=reshape(fread(fid,inf,'double'),2,[])';assert(isequal(X,Y));
end
