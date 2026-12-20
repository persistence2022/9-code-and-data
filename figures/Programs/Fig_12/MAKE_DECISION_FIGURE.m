function MAKE_DECISION_FIGURE
code=fileparts(mfilename('fullpath'));stage=fileparts(code);addpath(code);
input=fullfile(stage,'04_results','formal','all_metrics.csv');
summaryPath=fullfile(stage,'04_results','formal','summary_both_exponents.csv');
out=fullfile(stage,'05_figures');result=fullfile(stage,'04_results','decision_analysis');
if ~isfolder(result),mkdir(result);end
T=readtable(input,'TextType','string');assert(height(T)==14304);
methods=["anchor_residual","wave_uniform","wave_adaptive"];
methodNames=["Anchor","Uniform","Adaptive"];
datasets=["historical","external","simulation","external_new_dtu"];
datasetNames=["Historical","Measured","OpenFAST","DTU paired"];
P=T(T.WindowSamples==512&ismember(T.Method,methods),:);
assert(numel(unique(P.RecordID))==417&&all(P.CertificateEligible));
assert(all(ismember(P.ChosenDirection,1:16))&&all(ismember(P.ReconstructionChosenDirection,1:16)));
keys=unique(P(:,{'RecordID','Dataset','Group','Method','K'}),'rows');
rr=cell(height(keys),1);
for i=1:height(keys)
 k=keys(i,:);z=P(P.RecordID==k.RecordID&P.Method==k.Method&P.K==k.K,:);
 assert(height(z)==2&&isequal(sort(z.Exponent),[3;5]));
 assert(numel(unique(z.Bytes))==1&&numel(unique(z.RawBytes))==1);
 r=table2struct(k);r.PointPass=all(z.ObservedReconstructionPass);
 r.IntervalObservedPass=all(z.ObservedPass);r.CertifiedPass=all(z.JointPass);
 r.PointError=max(z.WorstReconstructionError);r.PointRegret=max(z.ReconstructionRegret);
 r.IntervalRegret=max(z.ObservedRegret);r.CandidateDisagreement=any(z.ChosenDirection~=z.ReconstructionChosenDirection);
 r.ByteRatio=z.ByteRatio(1);r.Bytes=z.Bytes(1);r.RawBytes=z.RawBytes(1);
 r.PointErrorPass=r.PointError<=.05;r.PointRegretPass=r.PointRegret<=.01;
 assert(r.PointPass==(r.PointErrorPass&&r.PointRegretPass));
 rr{i}=r;
end
R=struct2table(vertcat(rr{:}));writetable(R,fullfile(result,'record_services.csv'));
S=readtable(summaryPath,'TextType','string');checks=0;
for i=1:height(S)
 if ~ismember(S.Method(i),methods),continue;end
 z=R(R.Dataset==S.Dataset(i)&R.Method==S.Method(i)&R.K==S.K(i),:);
 assert(height(z)==S.Records(i)&&sum(z.PointPass)==S.BothPointObserved(i)&&sum(z.IntervalObservedPass)==S.BothIntervalObserved(i)&&sum(z.CertifiedPass)==S.BothCertified(i));checks=checks+1;
end
rows={};a=0;
for d=1:4,for m=1:3
 z=R(R.Dataset==datasets(d)&R.Method==methods(m)&R.K==32,:);a=a+1;
 rows{a}=table(datasets(d),methods(m),height(z),sum(z.PointPass),sum(z.IntervalObservedPass),sum(z.CertifiedPass),...
  'VariableNames',{'Dataset','Method','Records','PointPass','IntervalObservedPass','CertifiedPass'});
end,end
A=vertcat(rows{:});writetable(A,fullfile(result,'panel_a_service_counts.csv'));
B=R(R.Dataset=="external"&R.K==32,:);writetable(B,fullfile(result,'panel_b_measured_decisions.csv'));
rows={};a=0;
for k=[16 32],for m=1:3
 z=R(R.Dataset=="historical"&R.Method==methods(m)&R.K==k,:);a=a+1;
 n=[sum(z.PointErrorPass&z.PointRegretPass),sum(~z.PointErrorPass&z.PointRegretPass),sum(z.PointErrorPass&~z.PointRegretPass),sum(~z.PointErrorPass&~z.PointRegretPass)];
 rows{a}=table(methods(m),k,height(z),n(1),n(2),n(3),n(4),'VariableNames',{'Method','K','Records','BothPass','ErrorFailOnly','RegretFailOnly','BothFail'});
end,end
Ctab=vertcat(rows{:});writetable(Ctab,fullfile(result,'panel_c_task_outcomes.csv'));
groups=unique(R.Group(R.Dataset=="historical"));assert(numel(groups)==23);rows={};a=0;
for g=1:numel(groups),for m=1:3
 z=R(R.Dataset=="historical"&R.Method==methods(m)&R.Group==groups(g)&R.K==32,:);a=a+1;
 rows{a}=table(groups(g),methods(m),height(z),sum(z.PointPass),mean(z.PointPass),median(z.ByteRatio),...
  'VariableNames',{'Group','Method','Records','PointPass','PassFraction','MedianByteRatio'});
end,end
D=vertcat(rows{:});writetable(D,fullfile(result,'panel_d_group_cost.csv'));
du=D(D.Method=="wave_uniform",:);da=D(D.Method=="wave_adaptive",:);
assert(isequal(du.Group,da.Group)&&max(abs(du.MedianByteRatio-da.MedianByteRatio))==0);
delta=da.PassFraction-du.PassFraction;
assert(sum(delta>0)==16&&sum(delta==0)==6&&sum(delta<0)==1);
assert(all(R.CertifiedPass<=R.IntervalObservedPass));
font='Times New Roman';palette=[0 .447 .698;.835 .369 0;0 .62 .451];
set(groot,'defaultAxesFontName',font,'defaultTextFontName',font,'defaultAxesFontSize',8.5,'defaultTextFontSize',8.5,'defaultAxesLineWidth',.65,'defaultAxesBox','off');
f=figure('Visible','off','Units','centimeters','Position',[2 2 18 18.8],'Color','white','Renderer','painters');
ax=axes(f,'Position',[.185 .56 .295 .35]);hold(ax,'on');
serviceColor=[palette(3,:);palette(1,:);[.65 .3 .58]];
for i=1:height(A)
 values=[A.PointPass(i) A.IntervalObservedPass(i) A.CertifiedPass(i)];
 for j=1:3
  fraction=values(j)/A.Records(i);color=(1-fraction)*[.97 .98 .99]+fraction*serviceColor(j,:);
  rectangle(ax,'Position',[j-.48 i-.48 .96 .96],'FaceColor',color,'EdgeColor',[.88 .9 .92],'LineWidth',.4);
  tc=[.12 .15 .18];if fraction>.72,tc=[1 1 1];end
  text(ax,j,i,sprintf('%d/%d',values(j),A.Records(i)),'HorizontalAlignment','center','FontSize',8.5,'Color',tc);
 end
end
set(ax,'YDir','reverse','XLim',[.5 3.5],'YLim',[.5 12.5],'XTick',1:3,'XTickLabel',{'Point','Interval','Certified'},'XAxisLocation','top','YTick',1:12,'TickLength',[0 0]);
labs=strings(12,1);for d=1:4,for m=1:3,labs((d-1)*3+m)=datasetNames(d)+" / "+methodNames(m);end,end
yticklabels(ax,labs);for k=[3.5 6.5 9.5],yline(ax,k,'Color',[.25 .31 .38],'LineWidth',.8);end
title(ax,'a  Distinct services at {\it K} = 32','FontWeight','normal','FontSize',10,'Units','normalized','Position',[.5 1.11 0]);
text(ax,.5,-.095,'Both exponents: 5% error and 1% regret','Units','normalized','HorizontalAlignment','center','FontSize',8.5);
ax=axes(f,'Position',[.64 .56 .33 .35]);hold(ax,'on');
patch(ax,[0 85 85],[0 0 85],[.94 .97 .98],'EdgeColor','none','HandleVisibility','off');
plot(ax,[0 85],[0 85],':','Color',[.45 .45 .45],'HandleVisibility','off');
markers={'d','o','^'};
for m=3:-1:1
 z=B(B.Method==methods(m),:);scatter(ax,100*z.IntervalRegret,100*z.PointRegret,20,palette(m,:),markers{m},'LineWidth',.8,'DisplayName',char(methodNames(m)));
end
xlim(ax,[-2 85]);ylim(ax,[-.5 6]);xticks(ax,[0 20 40 60 80]);yticks(ax,0:2:6);
xline(ax,1,'--','Color',[.65 .65 .65],'HandleVisibility','off');yline(ax,1,'--','Color',[.65 .65 .65],'HandleVisibility','off');
xlabel(ax,'Interval rule regret (%)');ylabel(ax,'Point rule regret (%)');
title(ax,'b  Candidate selection, measured','FontWeight','normal','FontSize',10,'Units','normalized','Position',[.5 1.11 0]);
legend(ax,'Location','northeast','Box','off','FontSize',8.5);
text(ax,.035,.91,{'Disagreements / 72 records','Anchor: 0. Uniform: 39','Adaptive: 6'},'Units','normalized','VerticalAlignment','top','FontSize',8.5);
text(ax,.95,.20,'Lower point regret','Units','normalized','HorizontalAlignment','right','FontSize',8.5,'Color',[.3 .4 .47]);
ax=axes(f,'Position',[.185 .13 .295 .31]);hold(ax,'on');
N=100*[Ctab.BothPass Ctab.ErrorFailOnly Ctab.RegretFailOnly Ctab.BothFail]./Ctab.Records;
bb=barh(ax,1:6,N,'stacked','BarWidth',.73);catColor=[palette(3,:);.76 .83 .88;.66 .44 .68;.82 .38 .24];
for j=1:4,bb(j).FaceColor=catColor(j,:);bb(j).EdgeColor='none';end
set(ax,'YDir','reverse','YTick',1:6,'YTickLabel',{'Anchor, 16','Uniform, 16','Adaptive, 16','Anchor, 32','Uniform, 32','Adaptive, 32'},'XLim',[0 100],'YLim',[.4 6.6],'TickDir','out');
xticks(ax,0:25:100);xlabel(ax,'Historical records (%)');yline(ax,3.5,'Color',[.4 .4 .4],'LineWidth',.65);
for i=1:6
 text(ax,98,i,sprintf('%d / 342',Ctab.BothPass(i)),'HorizontalAlignment','right','FontSize',8.5,'Color',[.08 .17 .2]);
end
title(ax,'c  Joint error and regret outcomes','FontWeight','normal','FontSize',10,'Units','normalized','Position',[.5 1.11 0]);
lg=legend(ax,bb,{'Both pass','{\it J} error fails','Regret fails','Both fail'},'Box','off','FontSize',8.5,'NumColumns',2);lg.Position=[.11 .025 .42 .065];
ax=axes(f,'Position',[.64 .13 .33 .31]);hold(ax,'on');
for g=1:23
 z=D(D.Group==groups(g)&D.Method~="anchor_residual",:);
 plot(ax,100*z.MedianByteRatio,100*z.PassFraction,'-','Color',[.82 .85 .87],'LineWidth',.6,'HandleVisibility','off');
end
for m=1:3
 z=D(D.Method==methods(m),:);
 scatter(ax,100*z.MedianByteRatio,100*z.PassFraction,18,palette(m,:),markers{m},'LineWidth',.85,'DisplayName',char(methodNames(m)));
 scatter(ax,100*mean(z.MedianByteRatio),100*mean(z.PassFraction),65,palette(m,:),'d','filled','MarkerEdgeColor','white','LineWidth',1,'HandleVisibility','off');
end
xlim(ax,[26 41]);ylim(ax,[-5 110]);xticks(ax,[28 32 36 40]);yticks(ax,0:25:100);
xlabel(ax,'Group median archive / raw bytes (%)');ylabel(ax,'Within group point service pass (%)');
title(ax,'d  Matched cost across 23 groups','FontWeight','normal','FontSize',10,'Units','normalized','Position',[.5 1.11 0]);
text(ax,.5,-.18,{'Small symbols: groups. Filled diamonds: means','Adaptive versus uniform: 16 higher / 6 equal / 1 lower'},'Units','normalized','HorizontalAlignment','center','VerticalAlignment','top','FontSize',8.5);
set(findall(f,'Type','axes'),'TickDir','out','Layer','top');set(findall(f,'-property','FontName'),'FontName',font);drawnow;
native=struct('Axes',numel(findall(f,'Type','axes')),'EditableText',numel(findall(f,'Type','text')),'ScatterObjects',numel(findall(f,'Type','scatter')),'BarObjects',numel(findall(f,'Type','bar')),'RasterImageObjects',numel(findall(f,'Type','image')),'CanvasWidthMM',180,'CanvasHeightMM',188);
fontObjects=findall(f,'-property','FontSize');for h=fontObjects',if h.FontSize<8.5,h.FontSize=8.5;end,end
native.MinimumFontPoints=min(arrayfun(@(h)h.FontSize,fontObjects));assert(native.RasterImageObjects==0&&native.MinimumFontPoints>=8.5);
name='Fig12_Decision_and_guarantee';base=fullfile(out,name);
set(f,'PaperUnits','centimeters','PaperSize',[18 18.8],'PaperPosition',[0 0 18 18.8]);
savefig(f,[base '.fig']);print(f,[base '.svg'],'-dsvg','-painters');
print(f,[base '.pdf'],'-dpdf','-painters');print(f,[base '.png'],'-dpng','-r240');close(f);
caption='Fig. 12. See Figure_Captions.docx.';
fid=fopen([base '_caption.txt'],'w','n','UTF-8');fprintf(fid,'%s',caption);fclose(fid);
writetable(R,[base '_data.csv']);
receipt=struct('Status','PASS','AnalysisType','descriptive_derivation_of_previously_evaluated_records','RowsInput',height(T),'PrimaryUniqueRecords',417,'RecordMethodBudgetRows',height(R),'BothExponentAggregation',true,'SummaryComparisonsPassed',checks,'CandidateIndexSemantics','Both columns are local indices 1:16 in the same candidate list','NoFreshRainflowCalculation',true,'SourceSHA256',dtstudy.hash(input),'SummarySHA256',dtstudy.hash(summaryPath),'ProgramSHA256',dtstudy.hash([mfilename('fullpath') '.m']),'GeneratedWith',version,'HistoricalGroups',23,'AdaptiveVersusUniformGroups',[sum(delta>0),sum(delta==0),sum(delta<0)],'Native','MATLAB FIG','VectorFormats',{{'SVG','PDF'}},'EditableExport',true);
findings=struct('HistoricalK32PointPassAnchorUniformAdaptive',[49 31 242],'HistoricalK32IntervalPassAnchorUniformAdaptive',[49 1 4],'HistoricalK32CertifiedAnchorUniformAdaptive',[0 0 0],'MeasuredK32CandidateDisagreementsAnchorUniformAdaptive',[0 39 6],'MeasuredUniformPointRegretLowerEqualHigher',[36 33 3],'MeasuredAdaptivePointRegretLowerEqualHigher',[6 66 0],'HistoricalGroupAdaptiveVersusUniformHigherEqualLower',[16 6 1],'GroupAggregation','Descriptive equal weighting across metadata groups','PointRule','Maximum point J_m among the 16 candidates','IntervalRule','Minimum analytical regret bound among the same ordered 16 candidates','PairedExponents','Every pass requires m=3 and m=5; displayed regrets are their maximum');
dtstudy.json([base '_evidence.json'],struct('Name',name,'Role','Main','Hypotheses',{{'H3'}},'Source','04_results/formal/all_metrics.csv','Program','02_code/MAKE_DECISION_FIGURE.m','Native','MATLAB FIG','Vector',{{'SVG','PDF'}},'Caption',caption,'Findings',findings,'Status','generated'));
fprintf('PASS Fig12: %d input rows; %d record-method-budget rows; %d source-summary comparisons.\n',height(T),height(R),checks);
end
