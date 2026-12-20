function J = range_cost(x,m)
if nargin<2,m=[3 5];end
x=x(:);m=m(:)';J=zeros(1,numel(m));
if numel(x)<2 || all(x==x(1)),return;end
if numel(x)==2,J=0.5*abs(diff(x)).^m;return;end
r=rainflow(x);
for k=1:numel(m),J(k)=sum(r(:,1).*r(:,2).^m(k));end
end
