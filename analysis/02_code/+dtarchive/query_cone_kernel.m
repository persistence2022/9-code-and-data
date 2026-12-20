function [closed,residual,k,mode,clipped]=query_cone_kernel(s,original,positive,theta)
E=numel(s.Modes);lo=1;hi=E;
while lo<hi
 middle=floor((lo+hi+1)/2);
 if s.Angles(middle)<=theta,lo=middle;else,hi=middle-1;end
end
k=lo;mode=double(s.Modes(k));clipped=false;m=s.m;
if mode~=0
 d=abs(s.FallbackVectors{k}*positive);
 if numel(m)==2&&m(1)==3&&m(2)==5
  d2=d.*d;d3=d2.*d;closed=[sum(d3),sum(d3.*d2)];
 else
  closed=zeros(1,numel(m));for h=1:numel(m),closed(h)=sum(d.^m(h));end
 end
else
 left=s.Rays(k,:);right=s.Rays(k+1,:);determinant=left(1)*right(2)-left(2)*right(1);
 alpha=(positive(1)*right(2)-positive(2)*right(1))/determinant;
 beta=(left(1)*positive(2)-left(2)*positive(1))/determinant;
 clipped=alpha<0||beta<0;alpha=max(0,alpha);beta=max(0,beta);
 c=s.Coefficients(k,:);
 if numel(m)==2&&m(1)==3&&m(2)==5
  a2=alpha*alpha;b2=beta*beta;a3=a2*alpha;b3=b2*beta;
  a4=a2*a2;b4=b2*b2;
  closed=[c(1)*a3+c(2)*a2*beta+c(3)*alpha*b2+c(4)*b3, ...
   c(5)*a4*alpha+c(6)*a4*beta+c(7)*a3*b2+c(8)*a2*b3+c(9)*alpha*b4+c(10)*b4*beta];
 else
  closed=zeros(1,numel(m));off=0;
  for h=1:numel(m)
   b=0:m(h);closed(h)=sum(c(off+(1:m(h)+1)).*alpha.^(m(h)-b).*beta.^b);off=off+m(h)+1;
  end
 end
end
residual=s.Points(s.Residuals{k},:)*original;
end
