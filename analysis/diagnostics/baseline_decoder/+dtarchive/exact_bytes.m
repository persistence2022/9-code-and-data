function bytes = exact_bytes(s,includeGuard)
if nargin<2,includeGuard=s.KeepRawGuard;end
E=numel(s.Angles);P=size(s.Points,1);M=numel(s.m);G=0;
if includeGuard && s.KeepRawGuard,G=numel(s.GuardMissingIndices);end
bytes=40+4*M+24*E+20*P+8*numel(s.Coefficients)+4*numel(s.PairCounts)+4*numel(s.Residuals)+4*sum(cellfun(@numel,s.Residuals))+20*G;
end
