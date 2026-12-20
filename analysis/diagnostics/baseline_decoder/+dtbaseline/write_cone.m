function receipt=write_cone(path,s)
E=numel(s.Modes);F=sum(cellfun(@(x)size(x,1),s.FallbackVectors));f=fopen(path,'w','ieee-le');assert(f>=0);c=onCleanup(@()fclose(f));
fwrite(f,'DTCN0001','char');fwrite(f,[s.OriginalN numel(s.m) s.OriginalEventCount E size(s.Points,1) F],'uint32');fwrite(f,s.NarrowCellWidth,'double');fwrite(f,s.m,'uint32');
fwrite(f,s.Angles,'double');fwrite(f,s.Rays','double');fwrite(f,s.Points','double');fwrite(f,s.PointOriginalIndices,'uint32');fwrite(f,s.Coefficients','double');fwrite(f,s.Modes,'uint8');fwrite(f,s.PairCounts,'uint32');
fwrite(f,cellfun(@numel,s.Residuals),'uint32');for k=1:E,fwrite(f,s.Residuals{k},'uint32');end
fwrite(f,cellfun(@(x)size(x,1),s.FallbackVectors),'uint32');for k=1:E,fwrite(f,s.FallbackVectors{k}','double');end
count=ftell(f);assert(count==dtbaseline.cone_bytes(s));receipt=struct('Path',path,'Bytes',count,'Format','DTCN0001','RawHistoryFallback',false);
end
