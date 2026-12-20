function MAKE_GRID_SENSITIVITY_FIGURE
code=fileparts(mfilename('fullpath'));stage=fileparts(code);addpath(code);
out=fullfile(stage,'05_figures');data=fullfile(stage,'04_results','grid_sensitivity');
S=load(fullfile(data,'grid_sensitivity.mat'),'Metrics','GridRoots','Summary','protocol');Q=S.Summary;T=S.Metrics;G=S.GridRoots;
font='Times New Roman';C=[0 .447 .698;.835 .369 0;.35 .35 .35;0 .62 .451];
datasets=["historical","external","simulation","external_new_dtu"];reps=string(S.protocol.Representatives);
f=figure('Visible','off','Units','centimeters','Position',[2 2 18 15.0],'Renderer','painters','Color','white');
tl=tiledlayout(f,2,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(tl);hold(ax,'on');
for j=1:2
 z=G(G.RecordID==reps(j)&G.Exponent==5,:);x=z.Theta*180/pi;y=z.Rho/max(z.Rho);x=[x;180];y=[y;y(1)];
 plot(ax,x,y,'Color',C(j,:),'LineWidth',1.35,'DisplayName',char(reps(j)));
 ii=1:8:height(z);plot(ax,z.Theta(ii)*180/pi,z.Rho(ii)/max(z.Rho),'o','Color',C(j,:),'MarkerSize',3,'MarkerFaceColor','white','LineWidth',.7,'HandleVisibility','off');
end
xlim(ax,[0 180]);ylim(ax,[0 1.05]);xticks(ax,0:45:180);
xlabel(ax,'Projection direction (degrees)','FontName',font);ylabel(ax,'Root / maximum root','FontName',font);
title(ax,'a  Directional shapes, m = 5','FontName',font,'FontWeight','normal','FontSize',9);
legend(ax,'Location','southwest','Interpreter','none','FontName',font,'FontSize',8,'Box','off');
ax=nexttile(tl);hold(ax,'on');
for j=1:4
 for k=1:2
  kk=[16 32];z=Q(Q.Dataset==datasets(j)&Q.K==kk(k)&Q.Exponent==5,:);n=height(z);jitter=linspace(-.065,.065,n)';if n==1,jitter=0;end
  x=j+(k-1.5)*.22+jitter;y=max(100*z.CappedCertificateSpan,1e-4);marker={'o','s'};
  scatter(ax,x,y,18,C(j,:),marker{k},'filled','HandleVisibility','off');
 end
end
plot(ax,NaN,NaN,'ko','MarkerFaceColor','k','MarkerSize',3.6,'DisplayName','K = 16');plot(ax,NaN,NaN,'ks','MarkerFaceColor','k','MarkerSize',3.6,'DisplayName','K = 32');
set(ax,'YScale','log');xlim(ax,[.55 4.45]);xticks(ax,1:4);xticklabels(ax,{'Historical','Measured','OpenFAST','DTU'});
spans=max(100*Q.CappedCertificateSpan(Q.Exponent==5),1e-4);ylim(ax,[min(spans)*.65 max(spans)*1.5]);yticks(ax,[1e-4 .01 .1 .5 1 5 10 50 100]);
xlabel(ax,'Source (23 / 4 / 1 / 2 records)','FontName',font);ylabel(ax,'Certificate phase span (pp)','FontName',font);title(ax,'b  Eight phase sensitivity, m = 5','FontName',font,'FontWeight','normal','FontSize',9);
legend(ax,'Location','southwest','FontName',font,'FontSize',8,'Box','off','AutoUpdate','off');
ax=nexttile(tl);hold(ax,'on');
for j=1:4
 z=Q(Q.Dataset==datasets(j)&Q.K==32&Q.Exponent==5,:);
 for k=1:height(z)
  x=max(100*min(z.FixedCertificate(k),1),1e-4);lo=max(100*min(z.MinCertificate(k),1),1e-4);hi=max(100*min(z.MaxCertificate(k),1),1e-4);
  plot(ax,[x x],[lo hi],'-','Color',C(j,:),'LineWidth',.9);plot(ax,x,lo,'v','Color',C(j,:),'MarkerFaceColor','white','MarkerSize',3);plot(ax,x,hi,'^','Color',C(j,:),'MarkerFaceColor','white','MarkerSize',3);
  plot(ax,x,x,'o','Color',C(j,:),'MarkerFaceColor',C(j,:),'MarkerSize',2.5);
 end
end
plot(ax,[1e-4 120],[1e-4 120],':','Color',[.55 .55 .55],'LineWidth',.7);
xline(ax,5,'--','Color',[.35 .35 .35],'LineWidth',.6);yline(ax,5,'--','Color',[.35 .35 .35],'LineWidth',.6);
selected=Q(Q.K==32&Q.Exponent==5,:);plotmin=.7*max(100*min(selected.MinCertificate),1e-4);
set(ax,'XScale','log','YScale','log');xlim(ax,[plotmin 120]);ylim(ax,[plotmin 120]);xticks(ax,[1 2 5 10 20 50 100]);yticks(ax,[1 2 5 10 20 50 100]);
xlabel(ax,'Original grid certificate (%)','FontName',font);ylabel(ax,'Phase minimum to maximum (%)','FontName',font);title(ax,'c  Phase range at K = 32, m = 5','FontName',font,'FontWeight','normal','FontSize',9);
ax=nexttile(tl);hold(ax,'on');
for j=1:4
 z=Q(Q.Dataset==datasets(j)&Q.K==32&Q.Exponent==5,:);
 for k=1:height(z)
  plot(ax,[z.Anisotropy(k) z.Anisotropy(k)],[z.CertifiedPhases(k) z.ObservedPhases(k)],'-','Color',.55+.45*C(j,:),'LineWidth',.7,'HandleVisibility','off');
 end
 scatter(ax,z.Anisotropy,z.ObservedPhases,29,C(j,:),'d','MarkerFaceColor','white','LineWidth',.8,'HandleVisibility','off');
 scatter(ax,z.Anisotropy,z.CertifiedPhases,12,C(j,:),'o','filled','HandleVisibility','off');
end
plot(ax,NaN,NaN,'ko','MarkerFaceColor','k','MarkerSize',3.2,'DisplayName','Certified');plot(ax,NaN,NaN,'kd','MarkerFaceColor','white','MarkerSize',4,'DisplayName','Observed');
set(ax,'XScale','log');ylim(ax,[-.4 8.5]);yticks(ax,0:2:8);xlabel(ax,'Directional root anisotropy','FontName',font);ylabel(ax,'Phases passing joint gate (of 8)','FontName',font);
title(ax,'d  Shape and certification, K = 32','FontName',font,'FontWeight','normal','FontSize',9);legend(ax,'Location','northeast','FontName',font,'FontSize',8,'Box','off','AutoUpdate','off');
set(findall(f,'-property','FontName'),'FontName',font);set(findall(f,'-property','FontSize'),'FontSize',9);set(findall(f,'Type','axes'),'FontName',font,'FontSize',9,'LineWidth',.65,'TickDir','out','Box','off','Layer','top');
set(findall(f,'Type','text'),'FontName',font,'FontSize',9);set(f,'PaperUnits','centimeters','PaperSize',[18 15],'PaperPosition',[0 0 18 15]);drawnow;
name='Fig09_Angular_grid_sensitivity';base=fullfile(out,name);savefig(f,[base '.fig']);print(f,[base '.svg'],'-dsvg','-painters');exportgraphics(f,[base '.pdf'],'ContentType','vector','BackgroundColor','white');exportgraphics(f,[base '.png'],'Resolution',250);close(f);
native=openfig([base '.fig'],'invisible');objs=findall(native,'-property','FontName');fonts=unique(string(get(objs,'FontName')));sizes=unique(cell2mat(get(findall(native,'-property','FontSize'),'FontSize')));assert(numel(fonts)==1&&fonts=="Times New Roman"&&isequal(sizes,9));
audit=struct('NativeReopenVerified',true,'AxesObjects',numel(findall(native,'Type','axes')),'ImageObjects',numel(findall(native,'Type','image')),'TextObjects',numel(findall(native,'Type','text')),'LineObjects',numel(findall(native,'Type','line')),'ScatterObjects',numel(findall(native,'Type','scatter')),'Fonts',fonts,'FontSizes',sizes,'WidthCentimetres',native.Position(3));assert(audit.AxesObjects==4&&audit.ImageObjects==0);close(native);
writetable(Q,[base '_data.csv']);writetable(G,[base '_roots.csv']);writetable(T,[base '_phases.csv']);
caption='Fig. 9. See Figure_Captions.docx.';
fid=fopen([base '_caption.txt'],'w','n','UTF-8');assert(fid>=0);fprintf(fid,'%s',caption);fclose(fid);
evidence=struct('Name',name,'Role','Main','Hypotheses',{{'P2','H3'}},'Source','04_results/grid_sensitivity/grid_sensitivity.mat','Program','02_code/MAKE_GRID_SENSITIVITY_FIGURE.m','Driver','02_code/RUN_GRID_SENSITIVITY.m','Native','MATLAB FIG','Vector',{{'SVG','PDF'}},'WidthMillimetres',180,'Font','Times New Roman 9 pt','Caption',caption,'DesignStatus','exploratory comparison retaining all eight phases','Status','generated','ProgramSHA256',dtstudy.hash([mfilename('fullpath') '.m']));
dtstudy.json([base '_evidence.json'],evidence);fprintf('Saved %s\n',name);
end
