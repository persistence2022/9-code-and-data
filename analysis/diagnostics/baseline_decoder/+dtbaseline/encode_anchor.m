function state = encode_anchor(X,angles,m)
if nargin<3,m=[3 5];end
validateattributes(X,{'double'},{'real','finite','2d','ncols',2,'nonempty'});
validateattributes(angles,{'double'},{'real','finite','vector','nonempty'});
angles=angles(:);m=m(:)';started=tic;K=numel(angles);C=zeros(K,numel(m));R=cell(K,1);
Y=X*[cos(angles),sin(angles)]';
for k=1:K,[C(k,:),R{k}]=dtbaseline.reduce4(Y(:,k),m);end
state=struct('Format','DTAN0001','m',m,'OriginalN',size(X,1),'Angles',angles,'Closed',C,'Residuals',{R},'BuildSeconds',toc(started));
state.TotalBytes=dtbaseline.anchor_bytes(state);
end
