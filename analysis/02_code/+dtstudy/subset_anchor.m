function out=subset_anchor(s,K)
ids=1:numel(s.Angles)/K:numel(s.Angles);assert(numel(ids)==K);
out=s;out.Angles=s.Angles(ids);out.Closed=s.Closed(ids,:);out.Residuals=s.Residuals(ids);out.TotalBytes=dtarchive.anchor_bytes(out);
end
