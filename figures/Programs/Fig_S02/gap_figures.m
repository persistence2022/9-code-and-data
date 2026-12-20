function gap_figures
stage=fileparts(fileparts(fileparts(mfilename('fullpath'))));out=fullfile(stage,'05_figures');
T=readtable(fullfile(stage,'04_results','gap_sensitivity','all_metrics.csv'),'TextType','string');G=readtable(fullfile(stage,'00_data','gap_segments','segment_mapping.csv'),'TextType','string');
set(groot,'defaultAxesFontName','Times New Roman','defaultTextFontName','Times New Roman','defaultAxesFontSize',9,'defaultTextFontSize',9,'defaultAxesLineWidth',.65,'defaultLineLineWidth',1.25,'defaultAxesBox','off');
C=[0 .447 .698;.835 .369 0;0 .62 .451];f=figure('Visible','off','Color','w','Units','centimeters','Position',[2 2 18 14.2],'Renderer','painters');tl=tiledlayout(f,2,2,'Padding','compact','TileSpacing','compact');
[grp,parents]=findgroups(G.ParentRecordID);counts=splitapply(@numel,G.Samples,grp);ax=nexttile(tl);bar(ax,counts,'FaceColor',C(1,:));ylim(ax,[0 14]);xlabel(ax,'Parent measured window');ylabel(ax,'Observed segments');title(ax,'a  Retained parent linkage','FontWeight','normal','FontSize',10);xticks(ax,[1 5 10 15 20 23]);
ax=nexttile(tl);x=sort(G.End-G.Start);stairs(ax,x,(1:numel(x))/numel(x),'Color',C(1,:),'LineWidth',1.2);xlabel(ax,'Segment duration (s)');ylabel(ax,'Fraction of 101 observed segments');title(ax,'b  Time available between gaps','FontWeight','normal','FontSize',10);
ax=nexttile(tl);hold(ax,'on');methods=["anchor_residual","wave_uniform","wave_adaptive"];names={'Anchor residual','Uniform vertices','Adaptive vertices'};ks=[4 8 16 32];stat=table();
for j=1:3,y=zeros(1,4);for k=1:4
 z=T(T.Method==methods(j)&T.K==ks(k),:);z.Parent=extractBefore(z.RecordID,'_SEG');[g,ids]=findgroups(z.Parent);passed=splitapply(@all,z.JointPass,g);y(k)=100*mean(passed);stat=[stat;table(methods(j),ks(k),sum(passed),numel(passed),'VariableNames',{'Method','K','ParentsAllSegmentsCertified','ParentCount'})];
end;plot(ax,ks,y,'-o','Color',C(j,:),'MarkerSize',4,'DisplayName',names{j});end;xticks(ax,ks);ylim(ax,[-2 102]);xlabel(ax,'Directional anchors {\it K}');ylabel(ax,'All segments and both {\it m} certified (%)');title(ax,'c  Conjunction across each parent','FontWeight','normal','FontSize',10);legend(ax,'FontSize',7,'Box','off','Location','northwest');
ax=nexttile(tl);hold(ax,'on');for j=1:3,z=T(T.Method==methods(j)&T.K==32&T.Exponent==5,:);scatter(ax,z.Duration,z.ByteRatio,14,C(j,:),'filled','MarkerFaceAlpha',.55);end;set(ax,'XScale','log','YScale','log');yline(ax,1,':');xlabel(ax,'Segment duration (s)');ylabel(ax,'Archive / raw paired bytes');title(ax,'d  Metadata cost in short segments','FontWeight','normal','FontSize',10);
base=fullfile(out,'FigS04_Gap_segmentation');set(findall(f,'-property','FontName'),'FontName','Times New Roman');savefig(f,[base '.fig']);print(f,[base '.svg'],'-dsvg','-painters');exportgraphics(f,[base '.pdf'],'ContentType','vector');exportgraphics(f,[base '.png'],'Resolution',220);close(f);writetable(T,[base '_data.csv']);writetable(stat,[base '_parent_summary.csv']);
cap='Fig. S2. See Figure_Captions.docx.';
fid=fopen([base '_caption.txt'],'w','n','UTF-8');fprintf(fid,'%s',cap);fclose(fid);dtstudy.json([base '_evidence.json'],struct('Role','Supplementary','Hypotheses',{{'P2','H3'}},'Source','04_results/gap_sensitivity','Status','generated','Program','02_code/+dtplot/gap_figures.m'));
fprintf('Saved FigS04_Gap_segmentation\n');
end
