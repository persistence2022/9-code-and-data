function h=body_support(P,V)
if isempty(P), error('fatigue_geometry:EmptyBody','Empty body has no finite support function'); end
h=max(0,max(P*V.',[],1)).';
end
