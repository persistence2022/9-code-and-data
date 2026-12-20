function output=exact_figures(which)
if nargin<1,which=[2 3 4 101];end
code=fileparts(fileparts(mfilename('fullpath')));stage=fileparts(code);project=fileparts(stage);addpath(code);
set(groot,'defaultAxesFontName','Times New Roman','defaultTextFontName','Times New Roman','defaultAxesFontSize',8.5,'defaultLineLineWidth',1.1,'defaultAxesLineWidth',0.65);
col=[0 114 178;213 94 0;0 158 115;204 121 167;230 159 0;86 180 233]/255;output=struct;
if any(which==2),output.Fig02=fig02(stage,project,col);end
if any(which==3),output.Fig03=fig03(stage,col);end
if any(which==4),output.Fig04=fig04(stage,col);end
if any(which==101),output.FigS01=figs01(stage,col);end
end
function out=fig02(stage,project,col)
folder=makefolder(stage,'Fig02');p=fullfile(project,'selection','03_pilot','FULLRANK_COUNTEREXAMPLE.json');e=jsondecode(fileread(p));A=e.A;B=e.B;tail=e.CommonAppendedSample(:)';m=[3 5];th=(0:63)'*pi/64;RA=zeros(64,2);RB=RA;
for j=1:64,v=[cos(th(j));sin(th(j))];RA(j,:)=dtarchive.range_cost(A*v,m).^(1./m);RB(j,:)=dtarchive.range_cost(B*v,m).^(1./m);end
writetable(array2table([(0:4)' [A;tail] [B;tail]],'VariableNames',{'Index','A_x1','A_x2','B_x1','B_x2'}),fullfile(folder,'panel_a_histories.csv'));
writetable(array2table([th RA RB],'VariableNames',{'AngleRad','A_Root3','A_Root5','B_Root3','B_Root5'}),fullfile(folder,'panel_b_angular_roots.csv'));
ca=e.ContinuedCandidateObjectivesA;cb=e.ContinuedCandidateObjectivesB;rat=[ca(1,:)./ca(2,:);cb(1,:)./cb(2,:)];lb=e.SameArchiveDeterministicMinimaxRegretLowerBound(:)*100;
writetable(array2table([m' rat' lb],'VariableNames',{'Exponent','A_CandidateCostRatio','B_CandidateCostRatio','LowerBoundPercent'}),fullfile(folder,'panels_c_d_decision.csv'));
f=newfig(180,145);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');patch(ax,[3 4 4 3],[-2.3 -2.3 2.3 2.3],[.92 .95 .94],'EdgeColor','none','HandleVisibility','off');
plot(ax,0:4,[A(:,1);tail(1)],'-o','Color',col(1,:),'MarkerSize',3,'DisplayName','A: x_1');plot(ax,0:4,[B(:,1);tail(1)],'-s','Color',col(2,:),'MarkerSize',3,'DisplayName','B: x_1');
plot(ax,0:4,[A(:,2);tail(2)],'--o','Color',col(1,:),'MarkerSize',3,'DisplayName','A: x_2');plot(ax,0:4,[B(:,2);tail(2)],'--s','Color',col(2,:),'MarkerSize',3,'DisplayName','B: x_2');
text(ax,3.05,1.9,'Same tail','FontSize',8,'Color',[.2 .35 .3]);xlim(ax,[0 4]);ylim(ax,[-2.3 2.3]);xticks(ax,0:4);xlabel(ax,'Sample index');ylabel(ax,'Paired coordinate');ptitle(ax,'a','Two full-rank loading histories');legend(ax,'Location','northwest','NumColumns',2,'Box','off','FontSize',7.8);clean(ax);
ax=nexttile(tl);hold(ax,'on');plot(ax,th*180/pi,RA(:,1),'-','Color',col(1,:),'DisplayName','A, {\it m} = 3');plot(ax,th*180/pi,RA(:,2),'--','Color',col(1,:),'DisplayName','A, {\it m} = 5');sel=1:4:64;plot(ax,th(sel)*180/pi,RB(sel,1),'o','Color',col(2,:),'MarkerSize',3,'DisplayName','B, {\it m} = 3');plot(ax,th(sel)*180/pi,RB(sel,2),'s','Color',col(2,:),'MarkerSize',3,'DisplayName','B, {\it m} = 5');
xlim(ax,[0 180]);xticks(ax,0:45:180);xlabel(ax,'Query angle (degrees)');ylabel(ax,'Initial rainflow root, \rho_{\it m}');ptitle(ax,'b','Identical whole-record information');legend(ax,'Location','southwest','NumColumns',2,'Box','off','FontSize',7.6);text(ax,.03,.96,'A: lines. B: markers','Units','normalized','VerticalAlignment','top','FontSize',8);clean(ax);
ax=nexttile(tl);hold(ax,'on');plot(ax,m,rat(1,:),'-o','Color',col(1,:),'MarkerSize',5);plot(ax,m,rat(2,:),'-s','Color',col(2,:),'MarkerSize',5);yline(ax,1,'--','Color',[.35 .35 .35],'HandleVisibility','off');xlim(ax,[2.7 5.7]);ylim(ax,[.78 1.17]);xticks(ax,m);xlabel(ax,'Range exponent, {\it m}');ylabel(ax,'Continued {\it J}_{\it m}({\it q}_1) / {\it J}_{\it m}({\it q}_2)');ptitle(ax,'c','Common continuation reverses the choice');text(ax,3.05,1.14,'{\it q}_1 preferred','FontSize',8,'Color',col(1,:));text(ax,3.05,.80,'{\it q}_2 preferred','FontSize',8,'Color',col(2,:));text(ax,5.1,rat(1,2),'A','FontSize',8.5,'Color',col(1,:));text(ax,5.1,rat(2,2),'B','FontSize',8.5,'Color',col(2,:));clean(ax);
ax=nexttile(tl);bar(ax,m,lb,.48,'FaceColor',col(4,:));hold(ax,'on');yline(ax,1,'--','Color',[.3 .3 .3]);text(ax,4,1.2,'1% criterion','HorizontalAlignment','center','FontSize',8,'Color',[.3 .3 .3]);
for j=1:2,text(ax,m(j),lb(j)+.23,sprintf('%.4f %%',lb(j)),'HorizontalAlignment','center','FontSize',9);end
xlim(ax,[2.3 5.7]);ylim(ax,[0 7.2]);xticks(ax,m);xlabel(ax,'Range exponent, {\it m}');ylabel(ax,'Unavoidable worst case regret (%)');ptitle(ax,'d','A deterministic information lower bound');clean(ax);
caption='Fig. 2. See Figure_Captions.docx.';
out=exportfigure(f,folder,'Fig02_Information_Ambiguity',caption,{'P1'},struct('MaxInitialRootDifference',max(abs(RA-RB),[],'all'),'RegretLowerBoundsPercent',lb),{p});
end
function out=fig03(stage,col)
folder=makefolder(stage,'Fig03');base=fullfile(stage,'04_results','exact','synthetic');xp=fullfile(base,'independent_gaussian_n16_r1_input.csv');sp=fullfile(base,'independent_gaussian_n16_r1.dtcn');X=readmatrix(xp);s=dtarchive.read_cone(sp);[~,k]=max(s.PairCounts);theta=mean(s.Angles(k:k+1));v=[cos(theta);sin(theta)];[closed,res,info]=dtarchive.query_cone(s,v);[directClosed,~,ri,pairs]=dtarchive.reduce4(X*v,[3 5]);a=allangles(X);E=numel(s.Modes);
Ang=table([a;s.Angles(1:end-1)]*180/pi,[repmat("Pair and helper boundaries",numel(a),1);repmat("Coalesced boundaries",E,1)],'VariableNames',{'AngleDegrees','Kind'});writetable(Ang,fullfile(folder,'panel_a_direction_events.csv'));
writetable(table((1:size(X,1))',X(:,1),X(:,2),X*v,ismember((1:size(X,1))',double(ri)),'VariableNames',{'Sample','X1','X2','ProjectedValue','RetainedResidual'}),fullfile(folder,'panel_b_projection.csv'));writematrix(double(pairs),fullfile(folder,'panel_b_closed_pairs.csv'));
left=s.Rays(k,:);right=s.Rays(k+1,:);detv=det([left;right]);alpha=(v(1)*right(2)-v(2)*right(1))/detv;beta=(left(1)*v(2)-left(2)*v(1))/detv;terms=s.Coefficients(k,5:10).*alpha.^(5-(0:5)).*beta.^(0:5);assert(info.Mode==0&&all(terms>=0));
writetable(table((0:5)',terms','VariableNames',{'PowerOfBeta','NonnegativeJ5Term'}),fullfile(folder,'panel_c_nonnegative_terms.csv'));
P=readtable(fullfile(stage,'diagnostics','decoder_case_metrics.csv'),'TextType','string');groups={5:9,[19 20],13:15,16:18,21:22,[1:4 10:12 23:24]};rates=zeros(6,2);counts=zeros(6,2);queries=zeros(6,1);
for typ=1:6,z=P(ismember(P.CaseID,groups{typ}),:);counts(typ,:)=[sum(z.LinearLookupDirectFailures),sum(z.Failures)];queries(typ)=sum(z.Queries);end
rates=100*counts./queries;writetable(array2table([(1:6)' counts queries rates],'VariableNames',{'CaseType','LinearLookupFailures','BinaryLookupFailures','Queries','LinearLookupFailurePercent','BinaryLookupFailurePercent'}),fullfile(folder,'panel_d_mixed_tolerance.csv'));
f=newfig(180,150);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');plot(ax,[a a]'*180/pi,repmat([.82 1.06]',1,numel(a)),'Color',[.65 .68 .70],'LineWidth',.5);
for j=1:E,patch(ax,s.Angles([j j+1 j+1 j])*180/pi,[.16 .16 .5 .5],col(1,:)*(0.65+.3*mod(j,2)),'EdgeColor','white','LineWidth',.3);end
plot(ax,s.Angles(k:k+1)*180/pi,[.11 .11],'-','Color',col(2,:),'LineWidth',3);xlim(ax,[0 180]);ylim(ax,[0 1.3]);yticks(ax,[.33 .94]);yticklabels(ax,{sprintf('%d trace cells',E),sprintf('%d boundaries',numel(a))});xticks(ax,0:45:180);xlabel(ax,'Projective direction (degrees)');ptitle(ax,'a','Exact trace equality removes events');ax.YAxis.TickLength=[0 0];ax.Box='off';
ax=nexttile(tl);hold(ax,'on');y=X*v;plot(ax,1:numel(y),y,'-o','Color',[.65 .65 .65],'MarkerSize',2,'DisplayName','Projected history');plot(ax,double(ri),y(ri),'o','Color',col(1,:),'MarkerFaceColor','white','MarkerSize',5,'DisplayName','Ordered residual');
for j=1:size(pairs,1),ids=double(pairs(j,:));if j==1,plot(ax,ids,y(ids),'-','Color',col(2,:),'LineWidth',2,'DisplayName','Closed pairs');else,plot(ax,ids,y(ids),'-','Color',col(2,:),'LineWidth',2,'HandleVisibility','off');end;end
xlabel(ax,'Original sample index');ylabel(ax,'Projected coordinate');ptitle(ax,'b','Closed pairs and ordered residual');legend(ax,'Location','southoutside','NumColumns',3,'Box','off','FontSize',7.2);text(ax,.02,.96,sprintf('\\theta = %.4f degrees',theta*180/pi),'Units','normalized','VerticalAlignment','top','FontSize',8);clean(ax);
ax=nexttile(tl);bar(ax,0:5,terms,.65,'FaceColor',col(1,:));xlabel(ax,'Local basis power, {\it j}');ylabel(ax,'Contribution to {\it C}_5');xticks(ax,0:5);ptitle(ax,'c','Positive local terms avoid cancellation');text(ax,.03,.99,sprintf('Sum = %.4g; pair sum = %.4g',sum(terms),directClosed(2)),'Units','normalized','VerticalAlignment','top','FontSize',8);clean(ax);
ax=nexttile(tl);bb=bar(ax,1:6,rates,'grouped');bb(1).FaceColor=col(2,:);bb(2).FaceColor=col(1,:);xticks(ax,1:6);xticklabels(ax,{'Gaussian','Ties','Rank 1','Near rank 1','Scaled','Other'});xtickangle(ax,25);ylabel(ax,'Queries failing mixed tolerance (%)');ptitle(ax,'d','Directional projection conditioning');legend(ax,{'Baseline cone','Accelerated cone'},'Location','northeast','Box','off','FontSize',7.4);ylim(ax,[0 max(10,max(rates,[],'all')*1.2)]);clean(ax);
caption='Fig. 3. See Figure_Captions.docx.';
out=exportfigure(f,folder,'Fig03_Directional_States',caption,{'P2'},struct('IllustrativeInput',xp,'OriginalEventBoundaries',numel(a),'EffectiveCells',E,'SelectedCell',k,'MixedToleranceFailureCounts',sum(counts,1),'QueriesPerMethod',sum(queries)),{xp,sp,fullfile(stage,'diagnostics','decoder_case_metrics.csv')});
end
function out=fig04(stage,col)
folder=makefolder(stage,'Fig04');base=fullfile(stage,'04_results','exact');S=readtable(fullfile(base,'exact_record_summary.csv'),'TextType','string');C=readtable(fullfile(base,'synthetic_complexity.csv'),'TextType','string');
timing=fullfile(base,'lookup_comparison.csv');if isfile(timing),T=readtable(timing,'TextType','string');[tf,ix]=ismember(S.RecordID+"_"+string(S.ChunkSamples),T.RecordID+"_"+string(T.ChunkSamples));assert(all(tf));ratio=T.BinaryMedianSeconds(ix)./T.RawMedianSeconds(ix);timingLabel='warm up + 5 paired repeats';else,ratio=S.ConeQuerySeconds./S.DirectQuerySeconds;timingLabel='single run; startup included';end
R=[S.CoreBytes S.GuardBytes S.ConeBytes S.RawZIPBytes]./S.RawBytes;writetable(table(S.RecordID,S.Dataset,S.ChunkSamples,R(:,1),R(:,2),R(:,3),R(:,4),ratio,'VariableNames',{'RecordID','Dataset','ChunkSamples','CartesianToRaw','GuardedToRaw','ConeToRaw','RawZIPToRaw','ConeQueryTimeToRaw'}),fullfile(folder,'panels_a_b_cost_ratios.csv'));
writetable(S(:,{'RecordID','Dataset','ChunkSamples','ConeOriginalEventCount','ConeEffectiveEventCount','ConeCorePointsPerChunkSum'}),fullfile(folder,'panel_d_state_counts.csv'));writetable(C,fullfile(folder,'panel_c_synthetic_costs.csv'));
f=newfig(180,150);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');ns=[8 16 32];colors=[col(2,:);col(3,:);col(1,:);.25 .25 .25];names={'Cartesian','Guarded','Local cone','Raw ZIP'};marks={'o','s','d','^'};
for j=1:4,med=zeros(1,3);lo=med;hi=med;for k=1:3,q=R(S.ChunkSamples==ns(k),j);p=prctile(q,[25 50 75]);lo(k)=p(2)-p(1);med(k)=p(2);hi(k)=p(3)-p(2);end;errorbar(ax,ns,med,lo,hi,['-' marks{j}],'Color',colors(j,:),'MarkerSize',4,'DisplayName',names{j},'CapSize',4);end
yline(ax,1,'--','HandleVisibility','off','Color',[.5 .5 .5]);ax.XScale='log';ax.YScale='log';xticks(ax,ns);xlim(ax,[6 40]);xlabel(ax,'Samples per block');ylabel(ax,'Actual archive / raw bytes');ylim(ax,[1 1000]);ptitle(ax,'a','Storage on 32 record prefixes');legend(ax,'Location','northwest','Box','off','FontSize',7.6);clean(ax);
ax=nexttile(tl);hold(ax,'on');groups=["historical","external","simulation","external_new_dtu"];labels={'Historical','Measured windows','OpenFAST','DTU operations'};mk={'o','^','s','d'};
for j=1:4,z=S.Dataset==groups(j);scatter(ax,S.ConeToRawByteRatio(z),ratio(z),18,col(j,:),mk{j},'DisplayName',labels{j});end
xline(ax,1,'--','HandleVisibility','off','Color',[.4 .4 .4]);yline(ax,1,'--','HandleVisibility','off','Color',[.4 .4 .4]);ax.YScale='log';xlim(ax,[0 14]);xlabel(ax,'Local cone bytes / raw bytes');ylabel(ax,'Local cone query time / raw time');ylim(ax,[min(.8,min(ratio)*.85) max(1.1,max(ratio)*1.16)]);ptitle(ax,'b','Matched service, measured query cost');legend(ax,'Location','northwest','Box','off','FontSize',7.4);text(ax,.04,.04,timingLabel,'Units','normalized','FontSize',7.4);clean(ax);
ax=nexttile(tl);hold(ax,'on');kinds=["smooth_periodic","independent_gaussian","collinear_random"];labels={'Smooth','Gaussian','Collinear'};ns2=[4 8 16 32 64];
for j=1:3,old=zeros(1,5);new=old;for k=1:5,z=C.Type==kinds(j)&C.N==ns2(k);old(k)=median(C.BuildSeconds(z));new(k)=median(C.ConeBuildSeconds(z));end;plot(ax,ns2,old,'--','Color',col(j,:),'HandleVisibility','off');plot(ax,ns2,new,'-o','Color',col(j,:),'MarkerSize',3,'DisplayName',labels{j});end
ax.XScale='log';ax.YScale='log';xticks(ax,ns2);xlabel(ax,'Samples in synthetic block');ylabel(ax,'Median construction time (s)');ptitle(ax,'c','Construction cost across signal classes');legend(ax,'Location','northwest','Box','off','FontSize',7.5);text(ax,.03,.04,'Solid: local cone. Dashed: Cartesian','Units','normalized','FontSize',7.3);clean(ax);
ax=nexttile(tl);hold(ax,'on');for j=1:3,z=S.ChunkSamples==ns(j);scatter(ax,S.ConeOriginalEventCount(z),S.ConeEffectiveEventCount(z),18,col(j,:),mk{j},'DisplayName',sprintf('{\\it W} = %d',ns(j)));end
xl=[min(S.ConeOriginalEventCount)*.9 max(S.ConeOriginalEventCount)*1.07];plot(ax,xl,xl,'--','Color',[.5 .5 .5],'HandleVisibility','off');xlim(ax,xl);ylim(ax,[min(S.ConeEffectiveEventCount)*.8 max(S.ConeOriginalEventCount)*1.05]);ax.XScale='log';ax.YScale='log';xlabel(ax,'Event boundaries, summed over blocks');ylabel(ax,'Retained trace cells, summed');ptitle(ax,'d','Partition size after trace coalescing');legend(ax,'Location','northwest','Box','off','FontSize',7.8);clean(ax);
larger=sum(S.ConeBytes>S.RawBytes);slower=sum(ratio>1);caption='Fig. 4. See Figure_Captions.docx.';
sourcefiles={fullfile(base,'exact_record_summary.csv'),fullfile(base,'synthetic_complexity.csv')};if isfile(timing),sourcefiles{end+1}=timing;end
out=exportfigure(f,folder,'Fig04_Exact_State_Cost',caption,{'P2','H3'},struct('RecordWindowCases',height(S),'ConeByteRatio',[min(S.ConeToRawByteRatio) median(S.ConeToRawByteRatio) max(S.ConeToRawByteRatio)],'ConeLargerThanRawCases',larger,'ConeSlowerThanRawCases',slower,'TimingSource',timingLabel),sourcefiles);
end
function out=figs01(stage,col)
folder=makefolder(stage,'FigS01');base=fullfile(stage,'04_results','exact');C=readtable(fullfile(base,'synthetic_complexity.csv'),'TextType','string');M=readtable(fullfile(base,'exact_query_metrics.csv'),'TextType','string');D=readtable(fullfile(base,'exact_decisions.csv'),'TextType','string');
writetable(C,fullfile(folder,'panels_a_b_synthetic_cost.csv'));writetable(M(:,{'RecordID','Dataset','ChunkSamples','Domain','Exponent','ResetRelativeJError','SharedResetRelativeJError'}),fullfile(folder,'panel_c_reset_errors.csv'));writetable(D,fullfile(folder,'panel_d_candidate_decisions.csv'));
f=newfig(180,145);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');kinds=["smooth_periodic","independent_gaussian","collinear_random"];labels={'Smooth','Gaussian','Collinear'};ns=[4 8 16 32 64];
ax=nexttile(tl);hold(ax,'on');for j=1:3,old=zeros(1,5);new=old;for k=1:5,z=C.Type==kinds(j)&C.N==ns(k);old(k)=median(C.CoreContainerBytes(z)./C.RawContainerBytes(z));new(k)=median(C.ConeContainerBytes(z)./C.RawContainerBytes(z));end;plot(ax,ns,old,'--','Color',col(j,:),'HandleVisibility','off');plot(ax,ns,new,'-o','Color',col(j,:),'MarkerSize',3,'DisplayName',labels{j});end
yline(ax,1,':','Color',[.4 .4 .4],'HandleVisibility','off');ax.XScale='log';ax.YScale='log';xticks(ax,ns);xlabel(ax,'Samples in synthetic block');ylabel(ax,'Actual container / raw bytes');ptitle(ax,'a','Synthetic storage by signal class');legend(ax,'Location','northwest','Box','off','FontSize',7.5);text(ax,.03,.04,'Solid: local cone. Dashed: Cartesian','Units','normalized','FontSize',7.2);clean(ax);
ax=nexttile(tl);hold(ax,'on');allr=[];for j=1:3,r=zeros(1,5);for k=1:5,z=C.Type==kinds(j)&C.N==ns(k);r(k)=median(C.ConeQuerySeconds(z)./C.DirectQuerySeconds(z));end;allr=[allr r];plot(ax,ns,r,'-o','Color',col(j,:),'MarkerSize',3,'DisplayName',labels{j});end;yline(ax,1,':','Color',[.4 .4 .4],'HandleVisibility','off');ax.XScale='log';ax.YScale='log';xticks(ax,ns);xlabel(ax,'Samples in synthetic block');ylabel(ax,'Local cone / raw query time');ylim(ax,[min(.8,min(allr)*.8) max(1.2,max(allr)*1.2)]);ptitle(ax,'b','Synthetic query cost, single execution');clean(ax);
ax=nexttile(tl);hold(ax,'on');ns2=[8 16 32];for h=1:2,mm=[3 5];z=M.Domain=="future"&M.Exponent==mm(h);old=zeros(1,3);shared=old;for k=1:3,zz=z&M.ChunkSamples==ns2(k);old(k)=-100*median(M.ResetRelativeJError(zz));shared(k)=-100*median(M.SharedResetRelativeJError(zz));end;plot(ax,ns2,old,'-o','Color',col(h,:),'MarkerSize',4,'DisplayName',sprintf('{\\it m} = %d, disjoint',mm(h)));plot(ax,ns2,shared,'--s','Color',col(h,:),'MarkerSize',3,'DisplayName',sprintf('{\\it m} = %d, shared point',mm(h)));end
xticks(ax,ns2);xlabel(ax,'Samples per block');ylabel(ax,'Median directional {\it J}_{\it m} loss (%)');ptitle(ax,'c','Retaining a join point is insufficient');legend(ax,'Location','southoutside','NumColumns',2,'Box','off','FontSize',7.2);clean(ax);
ax=nexttile(tl);hold(ax,'on');vals=[100*D.ResetDirectRegret,100*D.SharedResetDirectRegret];styles={'-','--'};resetNames={'Disjoint reset','Shared point reset'};for j=1:2,[yy,xx]=cdfplain(vals(:,j));plot(ax,xx,yy,'LineStyle',styles{j},'Color',col(j,:),'DisplayName',resetNames{j});end
xlabel(ax,'Direct candidate regret (%)');ylabel(ax,'Fraction of diagnostic cases');ptitle(ax,'d','Candidate effects of premature closure');legend(ax,'Location','southeast','Box','off','FontSize',7.5);clean(ax);
caption='Fig. S3. See Figure_Captions.docx.';
out=exportfigure(f,folder,'FigS01_Cost_And_Boundaries',caption,{'P1','H3'},struct('SyntheticByteSavingsCases',sum(C.ConeContainerBytes<C.RawContainerBytes),'ResetSelectionChanges',sum(D.ResetSelected~=D.TrueSelected),'SharedPointResetSelectionChanges',sum(D.SharedResetSelected~=D.TrueSelected),'MaximumDiagnosticRegret',max(D.ResetDirectRegret)),{fullfile(base,'synthetic_complexity.csv'),fullfile(base,'exact_query_metrics.csv'),fullfile(base,'exact_decisions.csv')});
end
function f=newfig(w,h),f=figure('Visible','off','Color','w','Units','centimeters','Position',[1 1 w/10 h/10],'PaperUnits','centimeters','PaperSize',[w/10 h/10],'PaperPosition',[0 0 w/10 h/10],'Renderer','painters');end
function folder=makefolder(stage,name),folder=fullfile(stage,'05_figures',name);if ~exist(folder,'dir'),mkdir(folder);end;end
function clean(ax),ax.Box='off';ax.TickDir='out';ax.XGrid='off';ax.YGrid='on';ax.XMinorGrid='off';ax.YMinorGrid='off';ax.XMinorTick='off';ax.YMinorTick='off';ax.GridAlpha=.12;end
function ptitle(ax,panel,t),title(ax,[panel '  ' t],'FontSize',9,'FontWeight','bold','Interpreter','none');end
function a=allangles(X)
a=[0;pi/2];for i=1:size(X,1)-1,for j=i+1:size(X,1),d=X(i,:)-X(j,:);if any(d~=0),a(end+1,1)=mod(atan2(d(1),-d(2)),pi);end,end,end;a=unique(a);
end
function [p,x]=cdfplain(v),x=sort(v(:));p=(1:numel(x))'/numel(x);end
function out=exportfigure(f,folder,name,caption,hypotheses,findings,sources)
drawnow;set(findall(f,'Type','axes'),'FontName','Times New Roman');
types={'axes','line','patch','scatter','bar','text','image'};audit=struct('Figure',name,'NativeFormat','MATLAB FIG','SVGExport','MATLAB vector export','PDFExport','MATLAB exportgraphics vector with embedded fonts; FINALIZE_EXACT_PDF.py sets the 180 mm canvas without scaling','WidthMillimeters',180);
for k=1:numel(types),audit.([upper(types{k}(1)) types{k}(2:end) 'Objects'])=numel(findall(f,'Type',types{k}));end
assert(audit.ImageObjects==0,'Quantitative figure unexpectedly contains a raster image.');
lg=findall(f,'Type','legend');audit.LegendStrings={};for k=1:numel(lg),ss=string(lg(k).String);assert(~any(~cellfun('isempty',regexp(cellstr(ss),'^data[0-9]+$','once'))),'Unlabelled MATLAB legend entry.');audit.LegendStrings=[audit.LegendStrings;cellstr(ss(:))];end
savefig(f,fullfile(folder,[name '.fig']));print(f,fullfile(folder,[name '.svg']),'-dsvg');exportgraphics(f,fullfile(folder,[name '.pdf']),'ContentType','vector','BackgroundColor','white');print(f,fullfile(folder,[name '.png']),'-dpng','-r300');close(f);
g=openfig(fullfile(folder,[name '.fig']),'new','invisible');
for k=1:numel(types),field=[upper(types{k}(1)) types{k}(2:end) 'Objects'];assert(numel(findall(g,'Type',types{k}))==audit.(field),'Saved FIG object count differs after reopening.');end
audit.NativeReopenVerified=true;close(g);
fid=fopen(fullfile(folder,'caption.txt'),'w','n','UTF-8');fprintf(fid,'%s',caption);fclose(fid);
out=struct('Figure',name,'Folder',folder,'Hypotheses',{hypotheses},'Findings',findings,'Sources',{sources},'NativeSource',[name '.fig'],'EditableVectors',[name '.svg'],'Software',version,'RasterRole','PNG is a preview. FIG, SVG and PDF contain vector objects.');fid=fopen(fullfile(folder,'figure_evidence.json'),'w');fprintf(fid,'%s',jsonencode(out,PrettyPrint=true));fclose(fid);
end
