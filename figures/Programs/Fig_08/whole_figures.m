function whole_figures(stage)
if nargin<1,stage=fileparts(fileparts(fileparts(mfilename('fullpath'))));end
T=readtable(fullfile(stage,'04_results','formal','all_metrics.csv'),'TextType','string');
assert(numel(unique(T.RecordID))==417);
out=fullfile(stage,'05_figures');if ~isfolder(out),mkdir(out);end
set(groot,'defaultAxesFontName','Times New Roman','defaultTextFontName','Times New Roman','defaultAxesFontSize',9,'defaultTextFontSize',9,'defaultAxesLineWidth',.65,'defaultLineLineWidth',1.25,'defaultAxesBox','off','defaultFigureColor','w');
C=[0 .447 .698;.835 .369 0;0 .62 .451;.8 .475 .655;.32 .32 .32];
methods=["anchor_residual","wave_uniform","wave_adaptive"];names={'Anchor residual','Uniform vertices','Adaptive vertices'};ks=[4 8 16 32];
P=T(T.WindowSamples==512,:);H=P(P.Dataset=="historical",:);B=P(P.Dataset=="external",:);
f=canvas(180,142);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
for panel=1:2
 ax=nexttile(tl);hold(ax,'on');if panel==1,D=H;ttl='Historical records (342)';else,D=B;ttl='Measured windows (72)';end
 for j=1:3
  for mi=1:2,m=[3 5];y=zeros(1,4);for k=1:4,z=D(D.Method==methods(j)&D.K==ks(k)&D.Exponent==m(mi),:);y(k)=100*mean(z.JointPass);end
   ls='-';mk='o';if mi==2,ls='--';mk='s';end
   plot(ax,ks,y,[ls mk],'Color',C(j,:),'MarkerSize',3.8,'DisplayName',sprintf('%s, {\\it m}=%d',names{j},m(mi)));
  end
 end
 axis(ax,[3 33 -3 103]);xticks(ax,ks);xlabel(ax,'Directional anchors {\it K}');ylabel(ax,'Joint certificate pass (%)');label(ax,char('a'+panel-1),ttl);if panel==1,legend(ax,'Location','northwest','FontSize',7,'Box','off');end
end
ax=nexttile(tl);hold(ax,'on');
for j=1:3,y=zeros(1,4);for k=1:4,z=H(H.Method==methods(j)&H.K==ks(k)&H.Exponent==3,:);y(k)=median(z.ByteRatio);end;plot(ax,ks,y,'-o','Color',C(j,:),'MarkerSize',4,'DisplayName',names{j});end
yline(ax,1,':','Raw paired sequence','LabelHorizontalAlignment','left','FontSize',8,'FontName','Times New Roman','HandleVisibility','off');ylim(ax,[0 1.1]);xticks(ax,ks);xlabel(ax,'Directional anchors {\it K}');ylabel(ax,'Median archive / raw bytes');label(ax,'c','Actual matched payloads');legend(ax,'Location','west','FontSize',7,'Box','off');
ax=nexttile(tl);hold(ax,'on');
for j=1:3,z=H(H.Method==methods(j)&H.K==16&H.Exponent==5,:);ecdfline(ax,z.WorstReconstructionError,C(j,:),'-',names{j});end
xline(ax,.05,':','5%','LabelVerticalAlignment','bottom','FontSize',8,'FontName','Times New Roman','HandleVisibility','off');set(ax,'XScale','log');xlim(ax,[1e-5 2]);ylim(ax,[0 1]);xlabel(ax,'Worst directional point error in {\it J}_5');ylabel(ax,'Fraction of historical records');label(ax,'d','Retained signal information');
cap='Fig. 5. See Figure_Captions.docx.';
deliver(f,'Fig05_Certificates_and_storage',cap,P,{'P2','H3'},'Main');
cfg=jsondecode(fileread(fullfile(stage,'04_results','formal','CONFIG_EXECUTED.json')));
S=T(ismember(T.RecordID,string(cfg.SensitivityRecordIDs))&T.K==16&T.Exponent==5,:);
f=canvas(180,150);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');ds=["historical","external","external_new_dtu","simulation"];dn={'Historical selected (23)','Measured selected (4)','DTU paired (2)','OpenFAST (1)'};ws=[128 512 2048];
ax=nexttile(tl);hold(ax,'on');for j=1:4,y=zeros(1,3);for k=1:3,z=S(S.Dataset==ds(j)&S.WindowSamples==ws(k)&S.Method=="anchor_residual",:);y(k)=median(z.ByteRatio);end;plot(ax,ws,y,'-o','Color',C(j,:),'MarkerSize',4,'DisplayName',dn{j});end;set(ax,'XScale','log');xticks(ax,ws);xlabel(ax,'Samples per block');ylabel(ax,'Median archive / raw bytes');label(ax,'a','Segmentation cost');legend(ax,'FontSize',7,'Box','off','Location','northeast');
ax=nexttile(tl);hold(ax,'on');for j=1:4,y=zeros(1,3);for k=1:3,z=S(S.Dataset==ds(j)&S.WindowSamples==ws(k)&S.Method=="anchor_residual",:);y(k)=median(z.ResidualSamples./(z.K.*z.Samples));end;plot(ax,ws,y,'-s','Color',C(j,:),'MarkerSize',4);end;set(ax,'XScale','log');xticks(ax,ws);xlabel(ax,'Samples per block');ylabel(ax,'Retained residuals / ({\it K N})');label(ax,'b','Unresolved turning points');
ax=nexttile(tl);hold(ax,'on');y=zeros(3,2);for k=1:3;for j=1:2;me=["anchor_residual","root_reset_ablation"];z=S(S.WindowSamples==ws(k)&S.Method==me(j),:);y(k,j)=100*mean(z.GuardedBoundViolations>0);end,end;bb=bar(ax,y);bb(1).FaceColor=C(1,:);bb(2).FaceColor=C(2,:);xticks(ax,1:3);xticklabels(ax,string(ws));ylim(ax,[0 125]);yticks(ax,0:20:100);xlabel(ax,'Samples per block');ylabel(ax,'Records with bound violations (%)');label(ax,'c','Resetting unresolved residuals');legend(ax,{'Merged residuals','Reset ablation'},'FontSize',7,'Box','off','Location','northwest','Orientation','horizontal');
ax=nexttile(tl);hold(ax,'on');for k=1:3,z=S(S.WindowSamples==ws(k)&S.Method=="root_reset_ablation",:);ecdfline(ax,z.ObservedRegret,C(k,:),'-',sprintf('{\\it W} = %d',ws(k)));end;xline(ax,.01,':','1%','FontSize',8,'FontName','Times New Roman','HandleVisibility','off');xlabel(ax,'Selection regret after resetting');ylabel(ax,'Fraction of 30 eligible selected records');label(ax,'d','Consequences for candidate selection');legend(ax,'FontSize',7,'Box','off','Location','southeast');
cap='Fig. 6. See Figure_Captions.docx.';
deliver(f,'Fig06_Temporal_composition',cap,S,{'P1','P2','H3'},'Main');
f=canvas(180,152);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');ids=["DTU_DLC31_S34001","DTU_DLC41_S34001"];op={'Startup','Shutdown'};fd=table();
for k=1:2
 A=readmatrix(fullfile(stage,'00_data','external_numeric',ids(k)+".csv"));ax=nexttile(tl,k);hold(ax,'on');ii=1:20:size(A,1);plot(ax,A(ii,1)-A(1,1),A(ii,2)/1e6,'Color',C(1,:),'DisplayName','Global {\it M}_x');plot(ax,A(ii,1)-A(1,1),A(ii,3)/1e6,'Color',C(2,:),'DisplayName','Global {\it M}_y');xlabel(ax,'Elapsed time (s)');ylabel(ax,'Tower base moment (MN m)');label(ax,char('a'+k-1),op{k});if k==1,legend(ax,'FontSize',8,'Box','off');end
 Q=readtable(fullfile(stage,'04_results','formal','records',ids(k),'query_metrics.csv'),'TextType','string');Q=Q(Q.Method=="anchor_residual"&Q.K==32&Q.WindowSamples==512&Q.Exponent==5,:);Q=Q(1:64,:);fd=[fd;Q];den=max(Q.TruthJ);ang=Q.Theta*180/pi;
 ax=nexttile(tl,k+2);hold(ax,'on');fill(ax,[ang;flipud(ang)],[Q.LowerJ;flipud(Q.UpperJ)]/den,C(1,:),'FaceAlpha',.18,'EdgeColor','none','DisplayName','Directional interval');plot(ax,ang,Q.TruthJ/den,'-','Color',[.15 .15 .15],'DisplayName','Continuous reference');plot(ax,ang,Q.EstimateJ/den,'--','Color',C(1,:),'DisplayName','Interval estimate');xlim(ax,[0 180]);ylim(ax,[0 1.15]);xlabel(ax,'Future direction (degrees)');ylabel(ax,'{\it J}_5 / max {\it J}_5');label(ax,char('c'+k-1),[op{k} ' directional queries']);if k==1,legend(ax,'FontSize',7,'Box','off','Location','southwest');end
end
cap='Fig. 7. See Figure_Captions.docx.';
deliver(f,'Fig07_DTU_operations',cap,fd,{'P2','H3'},'Main');
f=canvas(180,144);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');for j=2:3,z=H(H.Method==methods(j)&H.K==16&H.Exponent==5,:);ecdfline(ax,z.WorstReconstructionError,C(j,:),'-',[names{j} ' empirical']);ecdfline(ax,z.WorstCertifiedError,C(j,:),'--',[names{j} ' certificate']);end;set(ax,'XScale','log');xlim(ax,[1e-5 2]);xticks(ax,[1e-5 1e-3 1e-1 1]);ylim(ax,[0 1.4]);yticks(ax,0:.2:1);xlabel(ax,'Worst future direction error');ylabel(ax,'Fraction of historical records');label(ax,'a','Reconstruction and certification');legend(ax,'FontSize',7,'Box','off','Location','northwest','NumColumns',1);text(ax,.97,.08,'Zero lower bound: certificate = 1','Units','normalized','HorizontalAlignment','right','FontSize',7);
ax=nexttile(tl);hold(ax,'on');for j=1:3,x=zeros(1,4);y=x;for k=1:4,z=H(H.Method==methods(j)&H.K==ks(k)&H.Exponent==3,:);x(k)=median(z.Bytes)/1024;y(k)=median(z.QuerySeconds)*1e3;end;plot(ax,x,y,'-o','Color',C(j,:),'MarkerSize',4,'DisplayName',names{j});for k=1:4,text(ax,x(k),y(k),sprintf('  %d',ks(k)),'FontSize',7);end,end
z=H(H.Method=="anchor_residual"&H.K==4&H.Exponent==3,:);scatter(ax,median(z.RawBytes)/1024,median(z.DirectTruthSeconds)*1e3,30,C(5,:),'d','filled','DisplayName','Raw direct');set(ax,'XScale','log','YScale','log');xl=xlim(ax);yl=ylim(ax);xlim(ax,[xl(1)/1.35 xl(2)*1.4]);ylim(ax,[yl(1)/1.5 yl(2)*1.7]);xlabel(ax,'Median payload (KiB)');ylabel(ax,'Median query time for both {\it m} (ms)');label(ax,'b','Storage and query cost');legend(ax,'FontSize',7,'Box','off','Location','northwest');
ax=nexttile(tl);hold(ax,'on');for j=1:3;y=zeros(1,4);for k=1:4,z=H(H.Method==methods(j)&H.K==ks(k)&H.Exponent==3,:);y(k)=median(z.BuildSeconds+z.IOSeconds);end;plot(ax,ks,y,'-s','Color',C(j,:),'MarkerSize',4,'DisplayName',names{j});end;xticks(ax,ks);xlabel(ax,'Directional anchors {\it K}');ylabel(ax,'Median build and write check time (s)');label(ax,'c','Encoder work');legend(ax,'FontSize',7,'Box','off','Location','southeast');
ax=nexttile(tl);hold(ax,'on');for j=1:3,z=P(P.Method=="anchor_residual"&P.K==4&P.Exponent==3&P.Dataset==ds(j),:);ecdfline(ax,z.RawZIPBytes./z.RawBytes,C(j,:),'-',dn{j});end;xlabel(ax,'ZIP / raw paired payload');ylabel(ax,'Fraction within source');label(ax,'d','Lossless ZIP of normalized payload');ylim(ax,[0 1.35]);yticks(ax,0:.2:1);legend(ax,{'Historical (342)','Measured (72)','DTU paired (2)'},'FontSize',7,'Box','off','Location','northwest');
cap='Fig. 8. See Figure_Captions.docx.';
deliver(f,'Fig08_Information_and_cost',cap,P,{'H3'},'Main');
QC=readtable(fullfile(stage,'04_results','formal','QC_all.csv'),'TextType','string');
f=canvas(180,138);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');for j=1:3,z=QC(QC.Dataset==ds(j),:);ecdfline(ax,z.Duration,C(j,:),'-',dn{j});end;xlabel(ax,'Observed record span (s)');ylabel(ax,'Fraction within source');label(ax,'a','Time span');legend(ax,{'Historical (342)','Measured (95)','DTU paired (2)'},'FontSize',7,'Box','off','Location','southeast');
ax=nexttile(tl);hold(ax,'on');for j=1:3,z=QC(QC.Dataset==ds(j),:);scatter(ax,z.N,z.MaxStepRatio,13,C(j,:),'filled','MarkerFaceAlpha',.5);end;set(ax,'XScale','log');ylim(ax,[0 11]);xlabel(ax,'Observed paired samples');ylabel(ax,'Maximum / median time step');label(ax,'b','Observed sampling');
ax=nexttile(tl);hh=QC(QC.Dataset=="historical",:);[g,gn]=findgroups(hh.Group);nn=splitapply(@numel,hh.N,g);bar(ax,nn,'FaceColor',C(1,:));xlabel(ax,'Historical metadata group');ylabel(ax,'Records');label(ax,'c','Known grouping');xticks(ax,[1 5 10 15 20 23]);
ax=nexttile(tl);hold(ax,'on');for j=1:3,z=QC(QC.Dataset==ds(j),:);scatter(ax,z.Duration,z.RepeatedPairedRows./z.N,14,C(j,:),'filled','MarkerFaceAlpha',.6);end;xlabel(ax,'Observed record span (s)');ylabel(ax,'Repeated consecutive pairs / {\it N}');label(ax,'d','Repeated observed pairs');
cap='Fig. S1. See Figure_Captions.docx.';deliver(f,'FigS02_Data_quality',cap,QC,{'P2','H3'},'Supplementary');
f=canvas(180,146);tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');datasets=["historical","external","simulation","external_new_dtu"];dnames={'Historical 342','Measured 72','OpenFAST 1','DTU paired 2'};HT=table();
for j=1:4
 ax=nexttile(tl);mat=zeros(6,4);for a=1:3,for b=1:2,m=[3 5];for k=1:4,z=P(P.Dataset==datasets(j)&P.Method==methods(a)&P.Exponent==m(b)&P.K==ks(k),:);mat((a-1)*2+b,k)=100*mean(z.JointPass);end,end,end
 hold(ax,'on');for a=1:6,for k=1:4,r=mat(a,k)/100;col=(1-r)*[1 1 1]+r*C(1,:);rectangle(ax,'Position',[k-.5 a-.5 1 1],'FaceColor',col,'EdgeColor',[.8 .85 .88],'LineWidth',.4);end,end;xlim(ax,[.5 4.5]);ylim(ax,[.5 6.5]);set(ax,'YDir','reverse');xticks(ax,1:4);xticklabels(ax,string(ks));yticks(ax,1:6);yticklabels(ax,{'Anchor {\it m}=3','Anchor {\it m}=5','Uniform {\it m}=3','Uniform {\it m}=5','Adaptive {\it m}=3','Adaptive {\it m}=5'});xlabel(ax,'Directional anchors {\it K}');label(ax,char('a'+j-1),dnames{j});
 for a=1:6,for k=1:4,col=[.12 .12 .12];if mat(a,k)>65,col=[1 1 1];end;text(ax,k,a,sprintf('%.4f',mat(a,k)),'HorizontalAlignment','center','Color',col,'FontSize',8);end,end
 for a=1:6,HT=[HT;table(repmat(datasets(j),4,1),repmat(a,4,1),ks',mat(a,:)','VariableNames',{'Dataset','MethodExponentRow','K','JointPassPercent'})];end
end
cap='Fig. S5. See Figure_Captions.docx.';deliver(f,'FigS03_All_source_certificates',cap,HT,{'H3'},'Supplementary');
function f=canvas(w,h),f=figure('Visible','off','Units','centimeters','Position',[2 2 w/10 h/10],'Renderer','painters');end
function label(ax,l,s),title(ax,[l '  ' s],'FontWeight','normal','FontSize',10);ax.TickDir='out';ax.Layer='top';end
function ecdfline(ax,x,c,ls,name)
 x=sort(x(isfinite(x)));if isempty(x),return;end;x=max(x,1e-16);stairs(ax,x,(1:numel(x))/numel(x),'Color',c,'LineStyle',ls,'LineWidth',1.2,'DisplayName',name);
end
function deliver(f,name,caption,data,hyp,role)
 base=fullfile(out,name);set(findall(f,'-property','FontName'),'FontName','Times New Roman');drawnow;savefig(f,[base '.fig']);print(f,[base '.svg'],'-dsvg','-painters');exportgraphics(f,[base '.pdf'],'ContentType','vector');exportgraphics(f,[base '.png'],'Resolution',220);writetable(data,[base '_data.csv']);fid=fopen([base '_caption.txt'],'w','n','UTF-8');fprintf(fid,'%s',caption);fclose(fid);
 ledger=struct('Name',name,'Role',role,'Hypotheses',{hyp},'Source',fullfile('04_results','formal','all_metrics.csv'),'AdditionalSource','Fig07 time curves: 00_data/external_numeric/DTU_DLC31_S34001.csv and DTU_DLC41_S34001.csv; QC panel: 04_results/formal/QC_all.csv','Program','02_code/+dtplot/whole_figures.m','Native','MATLAB FIG','Vector',{{'SVG','PDF'}},'Caption',caption,'Status','generated');dtstudy.json([base '_evidence.json'],ledger);close(f);fprintf('Saved %s\n',name);
end
end
