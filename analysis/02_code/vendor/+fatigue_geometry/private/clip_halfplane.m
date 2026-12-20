function W=clip_halfplane(V,a,b,geomTol)
if isempty(V), W=V; return; end
a=a(:); d=V*a-b; tol=geomTol*max([1;abs(b);abs(V*a)]);
inside=d<=tol;
if all(inside), W=V; return; end
if ~any(inside), W=zeros(0,2); return; end
n=size(V,1); W=zeros(2*n,2); nw=0;
for k=1:n
    j=mod(k-2,n)+1;
    if inside(j)~=inside(k)
        den=d(j)-d(k);
        if den==0, error('fatigue_geometry:Crossing','Degenerate half-plane crossing'); end
        f=min(1,max(0,d(j)/den)); nw=nw+1; W(nw,:)=V(j,:)+f*(V(k,:)-V(j,:));
    end
    if inside(k), nw=nw+1; W(nw,:)=V(k,:); end
end
W=canonical_vertices(W(1:nw,:));
end
