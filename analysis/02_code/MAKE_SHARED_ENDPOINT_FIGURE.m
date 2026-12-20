function MAKE_SHARED_ENDPOINT_FIGURE
code=fileparts(mfilename('fullpath'));stage=fileparts(code);addpath(code);
out=fullfile(stage,'05_figures');data=fullfile(stage,'04_results','shared_endpoint_control');
S=load(fullfile(data,'shared_endpoint_control.mat'),'Metrics','Summary','P');
assert(numel(unique(S.Metrics.RecordID))==30);
M=S.Metrics;P=S.P;C=[0 .447 .698;.835 .369 0;.35 .35 .35;0 .62 .451];
font='Times New Roman';stem='FigS05_Shared_endpoint_control';
f=figure('Visible','off','Color','w','Units','centimeters','Position',[2 2 18 15],...
    'Renderer','painters','PaperUnits','centimeters','PaperSize',[18 15],'PaperPosition',[0 0 18 15]);
tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');xlim(ax,[0 10]);ylim(ax,[0 3.6]);axis(ax,'off');
v=P.FigureIllustration.Values(:);xx=linspace(3,9.6,numel(v))';vv=.52*(v-min(v))/(max(v)-min(v));
bases=[2.7 1.5 .3];labels={'Whole record','Disjoint reset','Shared endpoint'};
for k=1:3,text(ax,.04,bases(k)+.26,labels{k},'FontName',font,'FontSize',8.3,'HorizontalAlignment','left','VerticalAlignment','middle');end
plot(ax,xx,bases(1)+vv,'-o','Color',[.28 .31 .33],'LineWidth',1,'MarkerSize',3.2,'MarkerFaceColor','white');
for b=1:3
    lo=(b-1)*3+1;hi=b*3;
    plot(ax,xx(lo:hi),bases(2)+vv(lo:hi),'-o','Color',C(b,:),'LineWidth',1.3,'MarkerSize',3.2,'MarkerFaceColor','white');
    hs=max(1,lo-1);
    plot(ax,xx(hs:hi),bases(3)+vv(hs:hi),'-o','Color',C(b,:),'LineWidth',1.3,'MarkerSize',3.2,'MarkerFaceColor','white');
    if b>1,plot(ax,xx(hs),bases(3)+vv(hs),'o','Color',C(b,:),'MarkerSize',6,'LineWidth',.8);end
end
text(ax,6.3,2.39,'Adjacent edges omitted at joins','FontName',font,'FontSize',8,'Color',C(2,:),'HorizontalAlignment','center');
text(ax,6.3,1.17,'Each original edge retained once','FontName',font,'FontSize',8,'Color',C(4,:),'HorizontalAlignment','center');
text(ax,6.3,.04,'Reset: each block is finalized','FontName',font,'FontSize',8,'Color',[.38 .4 .42],'HorizontalAlignment','center');
title(ax,'a  Boundary operation (illustrative)','FontName',font,'FontSize',9,'FontWeight','normal');
D=M(M.WindowSamples==512&M.Exponent==5&M.Method=="disjoint_reset",:);
H=M(M.WindowSamples==512&M.Exponent==5&M.Method=="shared_endpoint_reset",:);
assert(isequal(D.RecordID,H.RecordID)&&height(D)==30);
ax=nexttile(tl);hold(ax,'on');
maxv=max([1;100*D.WorstRelativeError;100*H.WorstRelativeError]);
plot(ax,[0 maxv*1.05],[0 maxv*1.05],':','Color',[.6 .6 .6],'LineWidth',.8,'HandleVisibility','off');
ds=["historical","external","simulation","external_new_dtu"];
names={'Historical (23)','Measured (4)','OpenFAST (1)','DTU paired (2)'};markers={'o','s','^','d'};
for j=1:4
    ix=D.Dataset==ds(j);scatter(ax,100*D.WorstRelativeError(ix),100*H.WorstRelativeError(ix),...
        21,C(j,:),markers{j},'filled','DisplayName',names{j});
end
xlim(ax,[0 maxv*1.05]);ylim(ax,[0 maxv*1.05]);
xlabel(ax,'Disjoint worst anchor error (%)');ylabel(ax,'Shared endpoint worst error (%)');
title(ax,'b  Edge preservation at W = 512, m = 5','FontName',font,'FontSize',9,'FontWeight','normal');
legend(ax,'Location','northwest','FontSize',8,'FontName',font,'Box','off');
ax=nexttile(tl);hold(ax,'on');methods=["disjoint_reset","shared_endpoint_reset"];mn={'Disjoint','Shared endpoint'};ws=[128 512 2048];styles={'-o','--s'};peak=0;
for a=1:2
    for mi=1:2
        mm=[3 5];y=zeros(1,3);
        for k=1:3,z=M(M.WindowSamples==ws(k)&M.Exponent==mm(mi)&M.Method==methods(a),:);assert(height(z)==30);y(k)=100*median(z.WorstRelativeError);end
        plot(ax,ws,y,styles{mi},'Color',C(a,:),'LineWidth',1.2,'MarkerSize',4,...
            'DisplayName',sprintf('%s, m = %d',mn{a},mm(mi)));peak=max(peak,max(y));
    end
end
set(ax,'XScale','log');xticks(ax,ws);xlim(ax,[110 2400]);ylim(ax,[0 max(1,1.12*peak)]);
xlabel(ax,'New samples per block');ylabel(ax,'Median worst anchor error (%)');
title(ax,'c  Block length and premature finalization','FontName',font,'FontSize',9,'FontWeight','normal');
legend(ax,'Location','northeast','FontSize',8,'FontName',font,'Box','off');
ax=nexttile(tl);hold(ax,'on');
for a=1:2
    z=M(M.WindowSamples==512&M.Exponent==5&M.Method==methods(a),:);
    y=sort(100*z.ObservedRegret);stairs(ax,[0;y],[0;(1:numel(y))'/numel(y)],...
        'Color',C(a,:),'LineWidth',1.2,'DisplayName',mn{a});
end
xline(ax,1,':','1%','LabelVerticalAlignment','bottom','FontSize',8,'FontName',font,'HandleVisibility','off');
xlim(ax,[0 max(1.2,1.08*max(100*[D.ObservedRegret;H.ObservedRegret]))]);ylim(ax,[0 1.04]);yticks(ax,0:.25:1);
xlabel(ax,'Direct selection regret (%)');ylabel(ax,'Fraction of 30 histories');
title(ax,'d  Fixed-direction decisions at W = 512','FontName',font,'FontSize',9,'FontWeight','normal');
legend(ax,'Location','southeast','FontSize',8,'FontName',font,'Box','off');
for ax=findall(f,'Type','axes')',set(ax,'FontName',font,'FontSize',8.2,'LineWidth',.7,'Box','off');end
set(findall(f,'Type','text'),'FontName',font);
savefig(f,fullfile(out,[stem '.fig']));
exportgraphics(f,fullfile(out,[stem '.pdf']),'ContentType','vector');
print(f,fullfile(out,[stem '.svg']),'-dsvg');print(f,fullfile(out,[stem '.png']),'-dpng','-r300');close(f);
caption='Fig. S6. See Figure_Captions.docx.';
fid=fopen(fullfile(out,[stem '_caption.txt']),'w','n','UTF-8');fprintf(fid,'%s\n',caption);fclose(fid);
writetable(M,fullfile(out,[stem '_data.csv']));
writetable(S.Summary,fullfile(out,[stem '_summary.csv']));
writetable(table((1:numel(v))',v,'VariableNames',{'IllustrativeSample','IllustrativeValue'}),fullfile(out,[stem '_illustration.csv']));
end
