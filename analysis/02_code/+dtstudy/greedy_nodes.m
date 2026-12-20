function order=greedy_nodes(t,X,maxK)
n=numel(t);if n==1,order=1;return;end
maxK=min(n,max(2,maxK));order=zeros(maxK,1);order(1:2)=[1;n];
left=zeros(2*maxK,1);right=left;where=left;scores=-inf(2*maxK,1);count=1;
left(1)=1;right(1)=n;[scores(1),where(1)]=score(1,n);
for k=3:maxK
 [best,j]=max(scores(1:count));
 if ~isfinite(best)
  missing=setdiff((1:n)',order(1:k-1),'stable');order(k:end)=missing(1:maxK-k+1);break
 end
 v=where(j);order(k)=v;a=left(j);b=right(j);scores(j)=-inf;
 for lr=[a v;v b]'
  count=count+1;left(count)=lr(1);right(count)=lr(2);[scores(count),where(count)]=score(lr(1),lr(2));
 end
end
 function [s,idx]=score(a,b)
  if b-a<2,s=-inf;idx=0;return;end
  ids=(a+1:b-1)';u=(t(ids)-t(a))/(t(b)-t(a));e=X(ids,:)-(X(a,:)+u.*(X(b,:)-X(a,:)));[s,j]=max(sum(e.^2,2));idx=ids(j);
 end
end
