function H = canonical_vertices(P)
P = unique(P,'rows');
if size(P,1)<=2, H=P; return; end
P=sortrows(P,[1 2]); n=size(P,1); lo=zeros(n,2); hi=lo; nl=0; nh=0;
for i=1:n
    while nl>=2 && cross2(lo(nl,:)-lo(nl-1,:),P(i,:)-lo(nl-1,:))<=0, nl=nl-1; end
    nl=nl+1; lo(nl,:)=P(i,:);
end
for i=n:-1:1
    while nh>=2 && cross2(hi(nh,:)-hi(nh-1,:),P(i,:)-hi(nh-1,:))<=0, nh=nh-1; end
    nh=nh+1; hi(nh,:)=P(i,:);
end
H=[lo(1:nl-1,:);hi(1:nh-1,:)];
end
function c=cross2(a,b), c=a(1)*b(2)-a(2)*b(1); end
