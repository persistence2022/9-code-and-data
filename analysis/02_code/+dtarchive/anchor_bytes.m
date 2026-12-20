function bytes = anchor_bytes(s)
bytes=20+4*numel(s.m)+8*numel(s.Angles)+8*numel(s.Closed)+4*numel(s.Residuals)+8*sum(cellfun(@numel,s.Residuals));
end
