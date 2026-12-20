function counts = dictionary_effects(resultDirectory,destination)
formal = fullfile(resultDirectory,'formal');
M = readtable(fullfile(formal,'all_metrics.csv'),'TextType','string');
M = sortrows(M(M.Method=="anchor_residual" & M.WindowSamples==512,:),{'RecordID','K','Exponent'});
P = jsondecode(fileread(fullfile(formal,'CONFIG_EXECUTED.json')));
ids = unique(M.RecordID);
assert(numel(ids)==417 && height(M)==numel(ids)*8);
D = M(:,{'RecordID','Dataset','Group','K','Exponent'});
A = zeros(height(M),8);
first = 1;
for i=1:numel(ids)
    file = fullfile(formal,'records',ids(i),'query_metrics.csv');
    if i==1
        opts = detectImportOptions(file,'TextType','string');
        opts = setvartype(opts,{'RecordID','Method'},'string');
    end
    q = readtable(file,opts);
    q = q(q.Method=="anchor_residual" & q.WindowSamples==512,:);
    assert(height(q)==640 && all(q.RecordID==ids(i)));
    for k=[4,8,16,32]
        for m=[3,5]
            z = q(q.K==k & q.Exponent==m,:);
            assert(isequal(height(z),80) && max(abs(z.Theta-P.QueryAngles(:)))<1e-13);
            assert(M.K(first)==k && M.Exponent(first)==m && M.RecordID(first)==ids(i));
            A(first,:) = [services(z(1:64,:)),services(z(65:80,:))];
            assert(abs(A(first,1)-M.WorstCertifiedError(first))<1e-12);
            assert(abs(A(first,6)-M.RegretBound(first))<1e-12);
            first = first+1;
        end
    end
end
names = {'Cost64','Regret64','Selected64','Realized64','Cost16','Regret16','Selected16','Realized16'};
D = [D,array2table(A,'VariableNames',names)];
writetable(D,fullfile(destination,'same_directions.csv'));
L = joined(D,{'RecordID','Dataset','Group','K'},{'Cost64','Regret64','Cost16','Regret16'});
S = unique(L(:,{'Dataset','K'}),'rows');
counts = zeros(height(S),8);
for i=1:height(S)
    x = L(L.Dataset==S.Dataset(i) & L.K==S.K(i),:);
    counts(i,:) = [height(x),sum(x.Cost64<=.05),sum(x.Regret64<=.01),sum(x.Cost64<=.05 & x.Regret64<=.01),...
        sum(x.Cost16<=.05),sum(x.Regret16<=.01),sum(x.Cost16<=.05 & x.Regret16<=.01),sum(x.Cost64<=.05 & x.Regret16<=.01)];
end
counts = [S,array2table(counts,'VariableNames',{'Records','Cost64','Regret64','Joint64','Cost16','Regret16','Joint16','PrimaryJoint'})];
writetable(counts,fullfile(destination,'dictionary_counts.csv'));
p = readtable(fullfile(resultDirectory,'grid_sensitivity','phase_metrics.csv'),'TextType','string');
p = joined(p,{'RecordID','Dataset','K','Phase'},{'WorstCertifiedError','RegretBound'});
assert(height(p)==480);
p.CostPass = p.WorstCertifiedError<=.05;
p.RegretPass = p.RegretBound<=.01;
p.JointPass = p.CostPass & p.RegretPass;
writetable(p,fullfile(destination,'paired_phases.csv'));
end

function c = services(t)
l = t.LowerJ; u = t.UpperJ; truth = t.TruthJ;
assert(all(l>=0 & l<=truth & truth<=u));
err = zeros(size(l));
use = u>0;
ratio = l(use)./u(use);
err(use) = (1-ratio)./(1+ratio);
assert(max(abs(err-t.Certificate))<1e-12);
[largest,winner] = max(u);
u(winner) = 0;
competing = repmat(largest,size(l));
competing(winner) = max(u);
b = zeros(size(l));
use = competing>0;
b(use) = max(0,1-l(use)./competing(use));
[value,j] = min(b);
realized = 0;
if max(truth)>0, realized = 1-truth(j)/max(truth); end
assert(realized<=value+1e-12);
c = [max(err),value,j,realized];
end

function t = joined(p,keys,metrics)
a = sortrows(p(p.Exponent==3,:),keys);
b = sortrows(p(p.Exponent==5,:),keys);
assert(isequal(a(:,keys),b(:,keys)) && height(unique(a(:,keys),'rows'))==height(a));
t = [a(:,keys),array2table(max(a{:,metrics},b{:,metrics}),'VariableNames',metrics)];
end
