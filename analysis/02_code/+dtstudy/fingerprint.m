function [signature,files]=fingerprint(stage,cfg)
base=fullfile(stage,'02_code');listing=[dir(fullfile(base,'RUN_ANALYSIS.m'));dir(fullfile(base,'+dtarchive','*.m'));dir(fullfile(base,'+dtstudy','*.m'));dir(fullfile(base,'vendor','**','*.m'))];files=struct('Path',{},'SHA256',{});parts={jsonencode(cfg)};
for k=1:numel(listing)
 p=fullfile(listing(k).folder,listing(k).name);rel=erase(p,[stage filesep]);h=dtstudy.hash(p);files(end+1)=struct('Path',rel,'SHA256',h);parts{end+1}=[rel '|' h];
end
signature=dtstudy.hash(strjoin(parts,newline),false);
end
