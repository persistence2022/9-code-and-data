function [J,info] = merge_anchor(states)
if ~iscell(states),states=num2cell(states);end
assert(~isempty(states));m=states{1}.m;angles=states{1}.Angles;K=numel(angles);C=zeros(K,numel(m));J=C;retained=zeros(K,1);
for k=1:numel(states)
 assert(isequal(states{k}.m,m)&&isequal(states{k}.Angles,angles),'Anchor/exponent dictionaries differ.');C=C+states{k}.Closed;
end
for a=1:K
 R=cell(numel(states),1);for k=1:numel(states),R{k}=states{k}.Residuals{a};end
 r=vertcat(R{:});J(a,:)=C(a,:)+dtbaseline.range_cost(r,m);retained(a)=numel(r);
end
info=struct('Angles',angles,'Windows',numel(states),'RetainedScalarSamples',retained,'ClosedJ',C);
end
