function receipt = write_exact(path,s,varargin)
p=inputParser;p.addParameter('IncludeRawGuard',s.KeepRawGuard,@(x)islogical(x)&&isscalar(x));p.parse(varargin{:});
guard=p.Results.IncludeRawGuard && s.KeepRawGuard;G=0;if guard,G=numel(s.GuardMissingIndices);end
fid=fopen(path,'w','ieee-le');assert(fid>=0,'Cannot open output payload.');cleanup=onCleanup(@()fclose(fid));
fwrite(fid,'DTEX0001','char');fwrite(fid,[s.OriginalN numel(s.m) numel(s.Angles) size(s.Points,1) guard G],'uint32');
fwrite(fid,s.GuardAngleTolerance,'double');fwrite(fid,s.m,'uint32');fwrite(fid,s.Angles,'double');fwrite(fid,s.EventNormals','double');
fwrite(fid,s.PointOriginalIndices,'uint32');fwrite(fid,s.Points','double');fwrite(fid,s.Coefficients','double');fwrite(fid,s.PairCounts,'uint32');
for k=1:numel(s.Residuals),fwrite(fid,numel(s.Residuals{k}),'uint32');fwrite(fid,s.Residuals{k},'uint32');end
if guard,fwrite(fid,s.GuardMissingIndices,'uint32');fwrite(fid,s.GuardMissingPoints','double');end
bytes=ftell(fid);assert(bytes==dtbaseline.exact_bytes(s,guard));clear cleanup;
receipt=struct('Path',char(path),'Bytes',bytes,'CoreStateBytes',dtbaseline.exact_bytes(s,false),'GuardRawBytes',bytes-dtbaseline.exact_bytes(s,false),'IncludesRawGuard',guard);
end
