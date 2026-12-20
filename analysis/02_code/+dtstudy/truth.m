function [J,rho]=truth(X,m)
J=zeros(size(X,2),numel(m));
for k=1:size(X,2)
 x=X(:,k);
 if numel(x)<2||all(x==x(1)),continue;end
 if numel(x)==2,J(k,:)=.5*abs(diff(x)).^m;continue;end
 r=rainflow(x);J(k,:)=sum(r(:,1).*r(:,2).^m,1);
end
rho=J.^(1./m);
end
