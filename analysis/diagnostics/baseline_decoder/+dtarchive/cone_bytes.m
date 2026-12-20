function b=cone_bytes(s)
E=numel(s.Modes);M=numel(s.m);P=size(s.Points,1);F=sum(cellfun(@(x)size(x,1),s.FallbackVectors));R=sum(cellfun(@numel,s.Residuals));
b=40+4*M+24*(E+1)+20*P+8*numel(s.Coefficients)+13*E+4*R+16*F;
end
