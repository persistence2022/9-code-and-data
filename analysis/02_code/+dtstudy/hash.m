function h=hash(input,isfile)
if nargin<2,isfile=true;end
if isfile
 fid=fopen(input,'rb');assert(fid>=0);c=onCleanup(@()fclose(fid));bytes=fread(fid,inf,'*uint8');
else,bytes=uint8(unicode2native(char(input),'UTF-8'));end
md=java.security.MessageDigest.getInstance('SHA-256');md.update(bytes);h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
