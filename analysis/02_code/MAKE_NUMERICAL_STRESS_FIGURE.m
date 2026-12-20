function receipt=MAKE_NUMERICAL_STRESS_FIGURE
stage=fileparts(fileparts(mfilename('fullpath')));folder=fullfile(stage,'05_figures','FigS06');if ~isfolder(folder),mkdir(folder);end
P=readtable(fullfile(stage,'diagnostics','near_null_failures.csv'),'TextType','string');H=readtable(fullfile(stage,'diagnostics','decimal_diagnosis.csv'),'TextType','string');T=readtable(fullfile(stage,'04_results','exact','lookup_comparison.csv'),'TextType','string');
writetable(P,fullfile(folder,'panels_a_b_stress_failures.csv'));writetable(H,fullfile(folder,'panel_c_high_precision.csv'));writetable(T,fullfile(folder,'panel_d_matched_timing.csv'));
set(groot,'defaultAxesFontName','Times New Roman','defaultTextFontName','Times New Roman','defaultAxesFontSize',8.5,'defaultLineLineWidth',1.1,'defaultAxesLineWidth',.65);
col=[0 114 178;213 94 0;0 158 115;204 121 167]/255;
f=figure('Visible','off','Color','w','Units','centimeters','Position',[1 1 18 15],'PaperUnits','centimeters','PaperSize',[18 15],'PaperPosition',[0 0 18 15],'Renderer','painters');tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');ids=[15 16];labels={'Rank one, scale 10^8','Near rank one, perturbation 10^{-6}'};
for j=1:2,z=P.CaseID==ids(j);scatter(ax,P.RootToInputNorm(z),P.RelativeJDifference(z),12,col(j,:),'filled','DisplayName',labels{j});end
ax.XScale='log';ax.YScale='log';yline(ax,1e-10,'--','Color',[.4 .4 .4],'HandleVisibility','off');xlabel(ax,'Direct root / (||X||_F ||v||_2)');ylabel(ax,'Absolute relative cost discrepancy');title(ax,'a  Relative error near null directions','FontSize',9);legend(ax,'Location','northeast','FontSize',7.2,'Box','off');text(ax,.03,.04,'Reported failing rows only','Units','normalized','FontSize',7.4);clean(ax);
ax=nexttile(tl);hold(ax,'on');for j=1:2,z=P.CaseID==ids(j);scatter(ax,P.RootToInputNorm(z),P.CharacteristicNormalizedAbsoluteJDifference(z),12,col(j,:),'filled');end
ax.XScale='log';ax.YScale='log';xlabel(ax,'Direct root / (||X||_F ||v||_2)');ylabel(ax,'Absolute error / characteristic cost');title(ax,'b  Absolute error retains its scale','FontSize',9);text(ax,.03,.96,'Characteristic cost: maximum of 32 directions','Units','normalized','VerticalAlignment','top','FontSize',7.2);clean(ax);
ax=nexttile(tl);hold(ax,'on');methods=["matlab_direct","high_precision_original_pair_trace","high_precision_rounded_range_vectors","matlab_archive"];names={'Direct double','Original pair trace, high precision','Stored ranges, high precision','Archive double'};marks={'o','s','^','d'};
for j=1:numel(methods)
 y=zeros(3,1);for k=1:3,z=H.DiagnosticCase==k&H.Exponent==3&H.Method==methods(j);assert(nnz(z)==1);y(k)=abs(double(H.RelativeDifference(z)));end
 plot(ax,(1:3)+(j-2.5)*.12,max(y,1e-18),marks{j},'Color',col(j,:),'MarkerSize',4,'DisplayName',names{j});
end
ax.YScale='log';ylim(ax,[3e-19 10]);xticks(ax,1:3);xticklabels(ax,{'Worst relative','Largest absolute','Near rank one'});xtickangle(ax,15);xlim(ax,[.5 3.5]);ylabel(ax,'Relative error against high precision raw RF');title(ax,'c  Error sources in three selected cases','FontSize',9);legend(ax,'Location','southoutside','NumColumns',2,'Box','off','FontSize',7);clean(ax);
ax=nexttile(tl);hold(ax,'on');ns=[8 16 32];ratios={T.LinearMedianSeconds./T.RawMedianSeconds,T.BinaryMedianSeconds./T.RawMedianSeconds};
for j=1:2,y=zeros(1,3);lo=y;hi=y;for k=1:3,q=prctile(ratios{j}(T.ChunkSamples==ns(k)),[25 50 75]);y(k)=q(2);lo(k)=q(2)-q(1);hi(k)=q(3)-q(2);end;errorbar(ax,ns,y,lo,hi,['-' marks{j}],'Color',col(j,:),'MarkerSize',4,'CapSize',4);end
yline(ax,1,'--','Color',[.4 .4 .4]);xticks(ax,ns);xlabel(ax,'Samples per block');ylabel(ax,'Warm query time / direct raw time');title(ax,'d  Baseline and accelerated query cost','FontSize',9);legend(ax,{'Baseline cone','Accelerated cone','Raw reference'},'Location','northeast','Box','off','FontSize',7.5);clean(ax);
axs=findall(f,'Type','axes');for ai=1:numel(axs),axs(ai).Title.FontWeight='bold';end
name='FigS06_Numerical_Conditioning';savefig(f,fullfile(folder,[name '.fig']));print(f,fullfile(folder,[name '.svg']),'-dsvg');exportgraphics(f,fullfile(folder,[name '.pdf']),'ContentType','vector','BackgroundColor','white');print(f,fullfile(folder,[name '.png']),'-dpng','-r300');assert(isempty(findall(f,'Type','image')));objects=numel(findall(f));close(f);g=openfig(fullfile(folder,[name '.fig']),'new','invisible');assert(numel(findall(g))==objects);close(g);
caption='Fig. S4. See Figure_Captions.docx.';
fid=fopen(fullfile(folder,'caption.txt'),'w','n','UTF-8');fprintf(fid,'%s',caption);fclose(fid);
receipt=struct('Figure',name,'MATLAB',version,'NativeEditableSource',[name '.fig'],'VectorExports',{{[name '.svg'],[name '.pdf']}},'PNGRole','preview','NativeReopenVerified',true,'RasterObjects',0,'Sources',{{'diagnostics/near_null_failures.csv','diagnostics/decimal_diagnosis.csv','04_results/exact/lookup_comparison.csv'}},'WidthMillimeters',180);
fid=fopen(fullfile(folder,'figure_evidence.json'),'w');fprintf(fid,'%s',jsonencode(receipt,PrettyPrint=true));fclose(fid);
end
function clean(ax),ax.Box='off';ax.TickDir='out';ax.YGrid='on';ax.GridAlpha=.12;ax.XMinorGrid='off';ax.YMinorGrid='off';end
