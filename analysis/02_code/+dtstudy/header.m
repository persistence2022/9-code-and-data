function header(fid,n,nchunks,origin,scale,t0,dt,magic)
assert(numel(magic)==8);fwrite(fid,magic,'char');fwrite(fid,[1 n nchunks 2],'uint32');fwrite(fid,[origin(:)' scale t0 dt],'double');
end
