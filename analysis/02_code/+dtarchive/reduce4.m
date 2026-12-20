function [closed,residual,residualIndices,closedPairs] = reduce4(x,m)
if nargin<2,m=[3 5];end
validateattributes(x,{'double'},{'real','finite','vector','nonempty'});
validateattributes(m,{'double'},{'real','finite','vector','>=',1});
x=x(:);m=m(:)';ix=find([true;diff(x)~=0]);y=x(ix);
if numel(ix)>2
 d=diff(y);keep=[true;(d(1:end-1)>0 & d(2:end)<0) | (d(1:end-1)<0 & d(2:end)>0);true];
 ix=ix(keep);y=y(keep);
end
s=zeros(numel(y),1);ind=zeros(numel(y),1,'uint32');pairs=zeros(floor(numel(y)/2),2,'uint32');
n=0;np=0;closed=zeros(1,numel(m));
for k=1:numel(y)
 n=n+1;s(n)=y(k);ind(n)=ix(k);
 while n>=4
  r=abs(s(n-2)-s(n-1));
  if r<=abs(s(n-3)-s(n-2)) && r<=abs(s(n-1)-s(n))
   closed=closed+r.^m;np=np+1;pairs(np,:)=[ind(n-2),ind(n-1)];
   s(n-2)=s(n);ind(n-2)=ind(n);n=n-2;
  else
   break
  end
 end
end
residual=s(1:n);residualIndices=ind(1:n);closedPairs=pairs(1:np,:);
end
