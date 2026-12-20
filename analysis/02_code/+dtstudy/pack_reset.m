function [reset,bytes]=pack_reset(path,states,meta)
fid=fopen(path,'w','ieee-le');assert(fid>=0);c=onCleanup(@()fclose(fid));n=sum(cellfun(@(s)s.OriginalN,states));dtstudy.header(fid,n,numel(states),meta.origin,meta.scale,meta.t0,meta.dt,'DTROT001');
for j=1:numel(states)
 s=states{j};K=numel(s.Angles);J=s.Closed;
 for k=1:K,J(k,:)=J(k,:)+dtarchive.range_cost(s.Residuals{k},s.m);end
 fwrite(fid,16+24*K,'uint32');fwrite(fid,[s.OriginalN K s.m],'uint32');fwrite(fid,s.Angles,'double');fwrite(fid,J','double');
end
clear c;d=dir(path);bytes=d.bytes;fid=fopen(path,'r','ieee-le');c=onCleanup(@()fclose(fid));fseek(fid,64,'bof');reset=zeros(size(states{1}.Closed));
for j=1:numel(states)
 len=fread(fid,1,'uint32');h=fread(fid,4,'uint32');a=fread(fid,h(2),'double');J=reshape(fread(fid,2*h(2),'double'),2,[])';assert(len==16+24*h(2)&&isequal(a,states{j}.Angles));reset=reset+J;
end
assert(isempty(fread(fid,1,'*uint8')));
end
