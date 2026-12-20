function S = continuation_and_pairing(inputFile,destination)
if ~isfolder(destination), mkdir(destination); end
exponents = [1 1.5 2 3 5 7];
tails = (0:256)'/64;
gapRows = zeros(numel(tails)*numel(exponents),6);
A = [0;1;-2;0];
for i=1:numel(tails)
    t = tails(i);
    a = cost([A;t],exponents);
    b = cost([flipud(A);t],exponents);
    u = min(1,t);
    theory = ((2+u).^exponents-2.^exponents-u.^exponents)/2;
    ix = (i-1)*numel(exponents)+(1:numel(exponents));
    gapRows(ix,:) = [repmat(t,numel(ix),1),exponents',a',b',(a-b)',theory'];
    assert(all(abs(a-b-theory) <= 32*eps(max(a,b))));
    assert(a(1)==b(1));
    if t>0, assert(all(a(2:end)>b(2:end))); end
end
G = array2table(gapRows,'VariableNames',{'Tail','Exponent','CostA','CostB','Difference','Formula'});
writetable(G,fullfile(destination,'continuation.csv'));
T = readtable(inputFile,'TextType','string');
T = T(T.WindowSamples==512 & T.Method~="root_reset_ablation",:);
assert(height(T)==417*3*4*2 && all(T.CertificateEligible));
assert(isequal(sort(unique(T.K)),[4;8;16;32]));
U = paired(T,"wave_uniform");
V = paired(T,"wave_adaptive");
H = paired(T,"anchor_residual");
keys = {'RecordID','Dataset','Group','K'};
assert(isequal(U(:,keys),V(:,keys),H(:,keys)));
assert(all(U.Bytes==V.Bytes & V.Bytes<=H.Bytes));
R = H(:,keys);
R.VertexBytes = V.Bytes;
R.AnchorBytes = H.Bytes;
R.Adaptive = V.Point;
R.Uniform = U.Point;
R.AnchorPoint = H.Point;
R.AnchorInterval = H.Interval;
R.AnchorCostBound = H.Cost;
R.AnchorRegretBound = H.Regret;
R.AnchorCertified = H.Certified;
writetable(R,fullfile(destination,'matched_histories.csv'));
strata = unique(R(:,{'Dataset','K'}),'rows');
C = zeros(height(strata),6);
F = zeros(height(strata),10);
for i=1:height(strata)
    t = R(R.Dataset==strata.Dataset(i) & R.K==strata.K(i),:);
    v = t.Adaptive;
    u = t.Uniform;
    C(i,:) = [height(t),sum(v & u),sum(v & ~u),sum(~v & u),sum(~v & ~u),mean(double(v)-double(u))];
    f = t.AnchorInterval;
    F(i,:) = [height(t),breakdown(t),sum(f),breakdown(t(f,:))];
end
C = [strata,array2table(C,'VariableNames',{'Histories','Both','AdaptiveOnly','UniformOnly','Neither','Difference'})];
F = [strata,array2table(F,'VariableNames',{'Histories','Certified','CostOnlyFails','RegretOnlyFails','BothFail',...
    'IntervalPass','PassCertified','PassCostOnlyFails','PassRegretOnlyFails','PassBothFail'})];
assert(all(F.Certified==F.PassCertified));
writetable(C,fullfile(destination,'vertex_pairs.csv'));
writetable(F,fullfile(destination,'anchor_constraints.csv'));
t = R(R.Dataset=="historical",:);
groups = unique(t(:,{'K','Group'}),'rows');
assert(height(groups)==4*23);
groups.Histories = zeros(height(groups),1);
groups.Difference = zeros(height(groups),1);
for i=1:height(groups)
    z = t(t.Group==groups.Group(i) & t.K==groups.K(i),:);
    groups.Histories(i) = height(z);
    groups.Difference(i) = mean(double(z.Adaptive)-double(z.Uniform));
end
groups.EqualGroupMean = zeros(height(groups),1);
groups.MeanOmittingGroup = zeros(height(groups),1);
for i=1:height(groups)
    eligible = groups.K==groups.K(i);
    groups.EqualGroupMean(i) = mean(groups.Difference(eligible));
    eligible(i) = false;
    groups.MeanOmittingGroup(i) = mean(groups.Difference(eligible));
end
writetable(groups,fullfile(destination,'historical_groups.csv'));
S = struct('ContinuedCases',height(G),'MatchedHistoryBudgets',height(R),'HistoricalGroupBudgets',height(groups));
end

function j = cost(x,m)
c = rainflow(x);
j = sum(c(:,1).*(c(:,2).^m),1);
[closed,residual] = dtarchive.reduce4(x,m);
j2 = closed + 0.5*sum(abs(diff(residual)).^m,1);
assert(all(abs(j-j2)<=16*eps(max(j,j2))));
end

function t = paired(T,method)
keys = {'RecordID','Dataset','Group','K','Bytes'};
a = sortrows(T(T.Method==method & T.Exponent==3,:),keys);
b = sortrows(T(T.Method==method & T.Exponent==5,:),keys);
assert(isequal(a(:,keys),b(:,keys)) && height(unique(a(:,{'RecordID','K'}),'rows'))==417*4);
t = a(:,keys);
t.Point = max(a.WorstReconstructionError,b.WorstReconstructionError)<=0.05 & max(a.ReconstructionRegret,b.ReconstructionRegret)<=0.01;
t.Interval = max(a.WorstObservedError,b.WorstObservedError)<=0.05 & max(a.ObservedRegret,b.ObservedRegret)<=0.01;
t.Cost = max(a.WorstCertifiedError,b.WorstCertifiedError)<=0.05;
t.Regret = max(a.RegretBound,b.RegretBound)<=0.01;
t.Certified = t.Cost & t.Regret;
assert(all(t.Point == (a.ObservedReconstructionPass & b.ObservedReconstructionPass)));
assert(all(t.Interval == (a.ObservedPass & b.ObservedPass)));
assert(all(t.Certified == (a.JointPass & b.JointPass)));
end

function q = breakdown(t)
a = t.AnchorCostBound;
b = t.AnchorRegretBound;
q = [sum(a & b),sum(~a & b),sum(a & ~b),sum(~a & ~b)];
assert(sum(q)==height(t));
end
