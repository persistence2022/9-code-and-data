function receipt = write_anchor(path,s)
fid=fopen(path,'w','ieee-le');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));
fwrite(fid,'DTAN0001','char');fwrite(fid,[s.OriginalN numel(s.m) numel(s.Angles)],'uint32');fwrite(fid,s.m,'uint32');fwrite(fid,s.Angles,'double');fwrite(fid,s.Closed','double');
for k=1:numel(s.Residuals),fwrite(fid,numel(s.Residuals{k}),'uint32');fwrite(fid,s.Residuals{k},'double');end
bytes=ftell(fid);assert(bytes==dtbaseline.anchor_bytes(s));clear cleanup;receipt=struct('Path',char(path),'Bytes',bytes);
end
