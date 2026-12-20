function publication_panels(source,destination,dataFolder,choose,mode)
if nargin<4||isempty(choose),choose="*";end
if nargin<5,mode="all";end
if ~exist(destination,'dir'),mkdir(destination);end
names=dir(fullfile(source,'Fig_*.fig'));assert(~isempty(names),'No native figures found.')
for i=1:numel(names)
    [~,stem]=fileparts(names(i).name);
    if ~any(choose=="*")&&~any(string(stem)==string(choose)),continue;end
    f=openfig(fullfile(source,names(i).name),'invisible'); closeFigure=onCleanup(@()close(f));
    set(f,'Renderer','painters','Color','w','InvertHardcopy','off','NumberTitle','off','Name',stem,'Units','points');
    if ~isappdata(f,'PublicationPanels')
        compose(f,stem,dataFolder);
        setappdata(f,'PublicationPanels',true);
    end
    prepareAxes(f);
    file=fullfile(destination,stem);
    if mode~="preview",savefig(f,[file '.fig']);end
    if mode=="all"
        clear closeFigure
        f=openfig([file '.fig'],'invisible'); closeFigure=onCleanup(@()close(f));
        prepareAxes(f);
        exportgraphics(f,[file '.pdf'],'ContentType','vector','BackgroundColor','white');
        print(f,[file '.svg'],'-dsvg','-painters');
        svg=fileread([file '.svg']);
        svg=strrep(svg,'font-family:''Dialog''','font-family:''Times New Roman''');
        out=fopen([file '.svg'],'w','n','UTF-8');assert(out>=0);fwrite(out,unicode2native(svg,'UTF-8'),'uint8');fclose(out);
        if ispc,print(f,[file '.emf'],'-dmeta','-painters');end
        print(f,[file '.png'],'-dpng','-r300','-painters');
    elseif mode=="preview"
        print(f,[file '.png'],'-dpng','-r150','-painters');
    end
    fprintf('%s %s [%.1f x %.1f mm]\n',stem,mode,f.PaperSize*10);
    clear closeFigure
end
end

function prepareAxes(f)
for ax=reshape(findall(f,'type','axes'),1,[])
   set(ax,'XMinorTick','off','YMinorTick','off')
   if strcmp(ax.XScale,'log'),ax.XAxis.MinorTickValues=[];end
   if strcmp(ax.YScale,'log'),ax.YAxis.MinorTickValues=[];end
end
drawnow
end

function compose(f,stem,dataFolder)
c=colours();id=erase(stem,'Fig_');a=findall(f,'type','axes');
labels=arrayfun(@(x) string(x.Title.String),a);inset=a(labels=="");a=a(labels~="");labels=labels(labels~="");
[labels,idx]=sort(labels(:)); a=a(idx);assert(isequal(labels(:)',["(a)","(b)","(c)","(d)"]),'Panel order differs from the scientific source.')
evidence=series(f);
for j=1:4
   if ~isempty(a(j).Legend), delete(a(j).Legend);end
   a(j).Parent=f;
end
if ~isempty(inset),inset.Parent=f;end
delete(findall(f,'Type','tiledlayout'));
height=136;left=42;mid=291;right=498;edge=243;bottom=34;gap=44;top=18;
switch id
    case '02',height=133;
    case '03',height=141;left=63;edge=255;mid=293;bottom=38;
    case '04',height=138;bottom=36;
    case '05',height=132;bottom=38;left=38;
    case '06',height=133;left=38;edge=239;mid=285;
    case '07',height=183;left=43;mid=291;bottom=32;gap=42;
    case '08',height=135;bottom=37;gap=49;left=43;
    case '09',height=139;bottom=37;gap=48;
    case '10',height=142;left=48;bottom=36;gap=50;
    case '11',height=144;left=47;mid=297;bottom=37;gap=45;
    case '12',height=157;left=91;edge=257;mid=295;bottom=33;gap=59;top=22;
    case 'S01',height=128;left=40;mid=290;
    case 'S02',height=132;left=39;mid=288;bottom=35;
    case 'S03',height=136;bottom=37;
    case 'S04',height=142;left=48;edge=242;mid=299;bottom=38;gap=50;
    case 'S05',height=110;left=63;edge=249;mid=317;right=503;bottom=32;gap=44;top=19;
    case 'S06',height=134;bottom=35;left=38;
end
H=height*72/25.4;set(f,'Position',[25 25 180*72/25.4 H],'PaperUnits','centimeters',...
    'PaperPositionMode','manual','PaperSize',[18 height/10],'PaperPosition',[0 0 18 height/10]);
h=(H-bottom-top-gap)/2; y=h+bottom+gap;
pos=[left y edge-left h;mid y right-mid h;left bottom edge-left h;mid bottom right-mid h];
if strcmp(id,'07')
    h=(H-bottom-top-2*gap)/3;
    pos=repmat([left bottom edge-left h;mid bottom right-mid h],3,1);
    pos(:,2)=bottom+(h+gap)*[2 2 1 1 0 0]';
    for j=5:6,a(j)=axes(f);end
    labels(5:6)=["(e)","(f)"];
end
if strcmp(id,'12'),pos(3,1:3)=[57 bottom 189];pos(4,1:3)=[287 bottom 211];end
for j=1:numel(a)
  ax=a(j);set(ax,'Units','points','PositionConstraint','innerposition','Position',pos(j,:),...
     'FontName','Times New Roman','FontWeight','normal','FontSize',9,'LineWidth',0.65,'XColor',c.ink,'YColor',c.ink,...
     'TickDir','out','TickLength',[.017 .017],'XGrid','off','YGrid','on','XMinorGrid','off','YMinorGrid','off',...
     'GridColor',[.884 .908 .925],'GridAlpha',1,'GridLineStyle','-','XMinorTick','off','YMinorTick','off',...
     'Color','white','Layer','bottom','Box','off','NextPlot','add');
  if isprop(ax,'GridLineWidth'),ax.GridLineWidth=.45;end
  set([ax.XLabel ax.YLabel],'FontName','Times New Roman','FontSize',9.5,'FontWeight','normal','Color',c.ink,'PositionMode','auto');
  ax.YLabel.Rotation=90;ax.YLabel.HorizontalAlignment='center';
  ax.XLabel.Rotation=0;ax.XLabel.HorizontalAlignment='center';
  set(ax.Title,'String',char(labels(j)),'Interpreter','none','FontName','Times New Roman','Color',c.ink,...
      'FontWeight','bold','FontSize',11,'Units','normalized','HorizontalAlignment','left','VerticalAlignment','bottom','Position',[0 1.012 0]);
  for t=reshape(findall(ax,'Type','constantline'),1,[])
     set(t,'Color',c.ref,'LineWidth',.8,'LineStyle','--','FontName','Times New Roman','FontSize',8.25);
  end
  for t=reshape(findall(ax,'Type','text'),1,[]),t.FontName='Times New Roman';end
  for t=reshape(findall(ax,'Type','line'),1,[])
     if ~strcmp(t.LineStyle,'none')&&t.LineWidth>1&&t.LineWidth<1.7,t.LineWidth=1.35;end
  end
  for t=reshape(findall(ax,'Type','scatter'),1,[]),t.LineWidth=.9;end
end
drawnow;
switch id
 case {'02','03','04','05','06'}
  early(id,a,c,dataFolder);
 case {'07','08','09','10','11','12'}
  later(id,a,c,inset,dataFolder);
 otherwise
  supplement(id,a,c,dataFolder);
end
drawnow;
for j=1:numel(a)
    ax=a(j);
    ax.Units='normalized';
    ax.Title.Units='normalized';ax.Title.Position=[0 1.012 0];ax.XMinorTick='off';ax.YMinorTick='off';
    if strcmp(id,'12')&&j==1,ax.Title.Position=[-.10 1.012 0];end
    if ~isempty(ax.Legend),ax.Legend.Units='normalized';end
end
if ~isempty(inset),inset.Units='normalized';end
drawnow;
for k=1:size(evidence,1)
    obj=evidence{k,1}; prop=evidence{k,2}; val=evidence{k,3};
    assert(isvalid(obj)&&isequaln(obj.(prop),val),'A source series was changed.')
end
end

function S=series(f)
S=cell(0,3);
for ax=reshape(findall(f,'Type','axes'),1,[])
 for obj=reshape(allchild(ax),1,[])
    if ismember(obj.Type,{'line','stair','scatter','errorbar','bar','area','patch','surface','image','constantline'})
     for prop={'XData','YData','ZData','YNegativeDelta','YPositiveDelta','XNegativeDelta','XPositiveDelta','Value'}
        name=prop{1};
        if isprop(obj,name),S(end+1,:)={obj,name,obj.(name)};end
     end
    end
 end
end
end

function c=colours
c.ink=[36 55 70]/255;c.ref=[104 117 130]/255;c.blue=[0 119 187]/255;
c.teal=[0 153 136]/255;c.amber=[238 119 51]/255;c.purple=[170 51 119]/255;
c.pink=[238 51 119]/255;c.darkblue=[0 93 151]/255;c.darkamber=[168 67 12]/255;
c.darkteal=[0 108 98]/255;c.pale=[221 231 236]/255;
end

function L=key(ax,items,s,where,n,dx,dy,tok)
if nargin<5,n=1;end
if nargin<6,dx=0;end
if nargin<7,dy=0;end
if nargin<8,tok=15;end
set(items,'HandleVisibility','on');
L=legend(ax,items,s,'AutoUpdate','off','Box','off','Location','northeast','Interpreter','tex',...
     'FontName','Times New Roman','FontSize',8.25,'TextColor',[36 55 70]/255,'Orientation','vertical','NumColumns',n);
L.ItemTokenSize=[tok 9];L.Units='points';drawnow;
p=ax.Position;sz=L.Position(3:4);
if contains(where,'w'),x=p(1)+3;elseif contains(where,'e'),x=p(1)+p(3)-sz(1)-3;else,x=p(1)+.5*(p(3)-sz(1));end
if contains(where,'n'),y=p(2)+p(4)-sz(2)-3;elseif contains(where,'s'),y=p(2)+3;elseif contains(where,'t'),y=p(2)+p(4)+2;else,y=p(2)+.5*(p(4)-sz(2));end
L.Position=[x+dx y+dy sz];
end

function T=label(ax,x,y,str,h,col,sz)
if nargin<5,h='center';end
if nargin<6,col=[36 55 70]/255;end
if nargin<7,sz=8.25;end
T=text(ax,x,y,str,'FontName','Times New Roman','FontSize',sz,'Interpreter','tex','Color',col,...
    'HorizontalAlignment',h,'VerticalAlignment','middle','Clipping','off','Tag','ScientificLabel');
end

function T=note(ax,x,y,str,h,col,sz)
if nargin<5,h='center';end
if nargin<6,col=[36 55 70]/255;end
if nargin<7,sz=8.25;end
T=label(ax,0,0,str,h,col,sz);set(T,'Units','normalized','Position',[x y 0]);
end

function vertexStyle(ch)
set(ch(3),'LineWidth',1.35,'Marker','diamond','MarkerSize',6.3,'MarkerFaceColor','none');
set(ch(2),'LineWidth',1.35,'Marker','o','MarkerSize',9,'MarkerFaceColor','none');
set(ch(1),'LineWidth',1.1,'LineStyle','--','Marker','^','MarkerSize',4.7,'MarkerFaceColor','none');
end

function classes(ax,loc)
l=findall(ax,'Type','line');l=l(arrayfun(@(o) numel(o.XData)==5,l));
assert(numel(l)==6); mk={'^','s','o'};
for r=1:3
    set(l(2*r-1),'Marker',mk{r},'LineStyle','-','MarkerSize',4.4,'LineWidth',1.35,'MarkerFaceColor','white');
    set(l(2*r),'LineStyle','--','LineWidth',1.1);
end
cls={'Smooth','Gaussian','Collinear'};p=gobjects(3,1);
for i=1:3
    v=l(7-2*i);p(i)=plot(ax,nan,nan,'LineStyle','none','Color',v.Color,'Marker',v.Marker,'LineWidth',1.1,'MarkerSize',4.7);
end
p(4)=plot(ax,nan,nan,'-','Color',[36 55 70]/255,'LineWidth',1.35);
p(5)=plot(ax,nan,nan,'--','Color',[36 55 70]/255,'LineWidth',1.1);
key(ax,p,[cls {'Cone','Cartesian'}],loc,2,0,0,14);
end

function tail(ax,l,labels,lo,loc,scale)
if nargin<6,scale=1;end
for k=1:numel(l)
 set(l(k),'LineWidth',1.35);
 mk={'o','s','^'};sz=[6.7 4.3 3.6];
 at=find(l(k).XData>1e-12);set(l(k),'Marker',mk{k},'MarkerSize',sz(k),'MarkerFaceColor','none');
 if isprop(l(k),'MarkerIndices'),l(k).MarkerIndices=at;else
    set(l(k),'Marker','none');
    plot(ax,l(k).XData(at),l(k).YData(at),'LineStyle','none','Marker',mk{k},'MarkerSize',sz(k),'Color',l(k).Color,'LineWidth',.9);
 end
 plot(ax,[l(k).XData(end) .202*scale],[1 1],l(k).LineStyle,'Color',l(k).Color,'LineWidth',1.35);
end
set(ax,'YLim',[lo-.28 30.32]/30,'YTick',(lo:30)/30,'YTickLabel',string(lo:30),'XLim',[-.006 .202]*scale,...
    'XTick',[0 .05 .10 .15 .20]*scale,'XTickLabel',["0" "5" "10" "15" "20"]);
ax.YLabel.String='Cumulative count (upper tail)';
ax.XLabel.String='Selection regret (%)';
v=findall(ax,'Type','constantline');if ~isempty(v),v(1).Label='';end
label(ax,.013*scale,(lo+.14)/30,'1 %','left');
key(ax,l,labels,loc,1);
end

function early(id,a,c,dataFolder)
x=a(1);y=a(2);z=a(3);w=a(4);
u=x.Children;v=y.Children;r=z.Children;s=w.Children;
switch id
 case '02'
  set(x,'YTick',-2:2,'XLim',[-.09 4.09]);
  set(u([1 2]),'LineWidth',1.1);
  key(x,u(4:-1:1),{'{\bf\it A}, {\it x}_1','{\bf\it B}, {\it x}_1','{\bf\it A}, {\it x}_2','{\bf\it B}, {\it x}_2'},'nw',2);
  set(v(2),'MarkerSize',6,'MarkerFaceColor','none','LineWidth',.9);
  set(v(1),'MarkerSize',3.5,'MarkerFaceColor','none','LineWidth',.9);
  set(y,'XLim',[-4 180]);key(y,v(4:-1:1),{'{\bf\it A}, {\it m} = 3','{\bf\it A}, {\it m} = 5','{\bf\it B}, {\it m} = 3','{\bf\it B}, {\it m} = 5'},'se');
  set(r([2 4]),'Color',c.darkblue);set(r([1 3]),'Color',c.darkamber);
  set(r(1:4),'FontSize',8.5);z.YLim=[.76 1.17];r(3).Position=[3.25 .793 0];z.YTick=[.8 .9 1 1.1];
  s(3).Position=[4 1.3 0];s(3).String='1 %';set(s(1:3),'FontSize',8.5);
  w.YLabel.String='Minimum worst case regret (%)';
 case '03'
  x.YGrid='off';x.YLim=[-.03 1.21];u(1).LineWidth=2;
  label(x,mean(u(1).XData),.040,'Selected cell','center',c.darkamber);
  y.XLim=[0 16.5];
  v(1).String=strrep(v(1).String,'\theta',char(952));
  set(v(1),'Units','normalized','Position',[.018 .916 0],'HorizontalAlignment','left','VerticalAlignment','bottom','FontSize',8.25);
  y.YTick=-4:2:4;
  key(y,v([4 3 2]),{'Projection','Residual','Closed pairs'},'se',1,0,0,13);
  z.YTick=0:20:140;
  T=readtable(fullfile(dataFolder,'Fig_03','panel_d_mixed_tolerance.csv'));
  assert(isequal(T.LinearLookupFailures,T.BinaryLookupFailures)&&sum(T.Queries)==33102);
  pct=100*T.LinearLookupFailures./T.Queries;
  for l=1:2,assert(max(abs(pct(:)-s(l).YData(:)))<1e-10);end
  set(w,'YLim',[0 36],'YTick',0:10:30);
  for k=1:6
   if pct(k)>0,ss=sprintf('%.4f %%',pct(k));else,ss='0';end
   label(w,k,pct(k)+1.65,ss,'center',c.ink,8.15);
  end
  key(w,s([2 1]),{'Baseline cone','Accelerated cone'},'n',2);
 case '04'
  set(x,'YLim',[.74 1300],'YTick',[1 10 100 1000]);
  set(u(4),'Color',c.amber,'MarkerSize',9,'MarkerFaceColor','none','LineWidth',1.35);
  set(u(3),'Color',c.ink,'MarkerSize',4,'MarkerFaceColor','none','LineStyle','--','LineWidth',1.1);
  set(u(2),'Color',c.purple,'MarkerFaceColor','white','MarkerSize',5,'LineWidth',1.35);
  set(u(1),'Color',c.ref,'LineWidth',1.1);
  key(x,u([4 3 2 1]),{'Cartesian','Guarded','Local cone','Raw ZIP'},'n',2,0,1);
  key(y,v([4 3 2 1]),{'Historical','Measured','OpenFAST','DTU'},'nw',1,15,0,10);
  set(z,'XLim',[3.5 85]);classes(z,'nw');
  key(w,s([3 2 1]),{'{\it W} = 8','{\it W} = 16','{\it W} = 32'},'nw',1,0,0,12);
  w.XLabel.String='Event boundaries across blocks';w.YLabel.String='Trace cells across blocks';
 case '05'
  for k=1:2
    f=a(k); L=f.Children;
    set(f,'XLim',[2.8 33.5],'YLim',[-5 103],'YTick',0:20:100);
    if k==1,f.YLim=[-1.2 25];f.YTick=0:5:25;else,f.YLim=[-4 85];f.YTick=0:20:80;end
    assert(all(vertcat(L(1:4).YData)==0,'all'));
    set(L(5),'LineStyle','--','MarkerSize',4.2,'MarkerFaceColor','none','LineWidth',1.1);
    set(L(6),'LineStyle','-','MarkerSize',7,'MarkerFaceColor','none','LineWidth',1.35);
    set(L([4 3]),'MarkerSize',9.5,'MarkerFaceColor','none','LineWidth',1.1);
    set(L([2 1]),'MarkerSize',4,'MarkerFaceColor','none','LineWidth',1.1);
    key(f,L([6 5 4 2]),{'Anchors, {\it m} = 3','Anchors, {\it m} = 5','Uniform, {\it m} = 3, 5','Adaptive, {\it m} = 3, 5'},'nw');
  end
  methods={'Anchors','Uniform vertices','Adaptive vertices'};
  vertexStyle(r);key(z,r([3 2 1]),methods,'w',1,0,4);
  b=findall(z,'Type','constantline');b.Label='Raw sequence';b.LabelHorizontalAlignment='right';b.LabelVerticalAlignment='bottom';
  set(w,'XLim',[.010 1.12],'XTick',[.01 .03 .10 .30 1],'XTickLabel',{'0.01','0.03','0.1','0.3','1'},'YLim',[-.025 1.035]);
  t=findall(w,'Type','constantline');t.Label='';label(w,.052,.59,'5 %','left');
  key(w,s([3 2 1]),{'Anchors','Uniform','Adaptive'},'nw',1,0,0,13);
  w.YLabel.String='Cumulative fraction of records';w.XLabel.String='Worst relative error in {\it J}_5';
 case '06'
  for k=1:2
    f=a(k);set(f,'XLim',[106 2425]);
    key(f,flipud(f.Children),{'Historical (23)','Measured (4)','DTU (2)','OpenFAST (1)'},'ne');
  end
  z.YLabel.String='Histories with a violation (%)';
  set(z,'YLim',[0 128]);key(z,r([2 1]),{'Merged residuals','Reset'},'n',2);
  for k=1:3
    label(z,r(2).XEndPoints(k),6,'0/30');label(z,r(1).XEndPoints(k),r(1).YData(k)+5,sprintf('%d/30',round(.3*r(1).YData(k))));
  end
  set(s(3),'LineStyle','-');set(s(2),'LineStyle','--');set(s(1),'LineStyle',':');
  tail(w,s([3 2 1]),{'{\it W} = 128','{\it W} = 512','{\it W} = 2048'},27,'se');
end
end

function later(id,a,c,inset,dataFolder)
x=a(1);y=a(2);z=a(3);w=a(4);
u=x.Children;v=y.Children;r=z.Children;s=w.Children;
methods={'Anchors','Uniform','Adaptive'};
sources={'Historical','Measured','OpenFAST','DTU'};
switch id
 case '07'
  events=["DTU_DLC31_S34001","DTU_DLC41_S34001"];
  D=readtable(fullfile(dataFolder,'Fig_07','Fig07_DTU_operations_data.csv'),'TextType','string');
  for j=1:2
   ax=a(j);obj=ax.Children;
   set(ax,'YLim',[-188 104],'YTick',-150:50:100);
   set(obj(1:2),'LineWidth',1);
   key(ax,obj([2 1]),{'Global {\it M}_{\it x}','Global {\it M}_{\it y}'},'se',2);
   g=a(j+2);obj=g.Children;
   set(g,'XTick',0:45:180,'XLim',[-2 182],'YLim',[-.025 1.08]);g.YLabel.String='{\it J}_5 / max {\it J}_5';
   set(obj(1),'Marker','o','MarkerIndices',3:6:64,'MarkerFaceColor','white','MarkerSize',3.3,'LineWidth',1.1);
   set(obj(2),'LineWidth',1.35,'Color',c.ink);
   if j==1,loc='sw';else,loc='n';end
   key(g,obj([3 2 1]),{'Anchor bounds','Direct count','Harmonic estimate'},loc,1,0,0,14);
   d=D(D.RecordID==events(j)&D.Method=="anchor_residual"&D.K==32&D.WindowSamples==512&D.Exponent==5,:);
   assert(height(d)==64&&all(d.TruthJ>0)&all(d.LowerJ>0));
   ang=d.Theta*180/pi;
   assert(max(abs(obj(2).XData(:)-ang))<1e-9&&max(abs(obj(2).YData(:)-d.TruthJ/max(d.TruthJ)))<1e-10);
   assert(max(abs(obj(1).YData(:)-d.EstimateJ/max(d.TruthJ)))<1e-10);
   cert=(d.UpperJ-d.LowerJ)./(d.UpperJ+d.LowerJ);
   est=2*d.UpperJ.*d.LowerJ./(d.UpperJ+d.LowerJ);
   obs=abs(d.EstimateJ-d.TruthJ)./d.TruthJ;
   assert(max(abs(cert-d.Certificate))<1e-11&&max(abs(est./d.EstimateJ-1))<1e-11&&all(obs<=cert+1e-12));
   t=a(j+4);
   set(t,'XLim',[-2 182],'XTick',0:45:180,'YLim',[-.23 8.4],'YTick',[0 2 4 6 8]);
   t.XLabel.String='Future direction (degrees)';t.YLabel.String='Relative error in {\it J}_5 (%)';
   xy=reshape([ang ang nan(64,1)]',[],1);dy=reshape([100*obs 100*cert nan(64,1)]',[],1);
   plot(t,xy,dy,'-','Color',[.59 .67 .73],'LineWidth',.65,'HandleVisibility','off');
   ob=plot(t,ang,100*obs,'o','Color',c.blue,'MarkerSize',2.75,'MarkerFaceColor',c.blue,'LineWidth',.75);
   ub=plot(t,ang,100*cert,'^','Color',c.pink,'MarkerSize',3.25,'LineWidth',.85);
   yline(t,5,'--','LineWidth',.8,'Color',c.ref);label(t,178,5.47,'5 %','right');
   key(t,[ob ub],{'Observed error','Certified bound'},'n',2,0,1,10);
   fprintf('%s queries %d, errors > 5 percent %d, certificates > 5 percent %d, maxima %.8f %.8f percent\n',...
       events(j),height(d),nnz(obs>.05),nnz(cert>.05),100*max(obs),100*max(cert));
  end
 case '08'
  set(x,'XLim',[.010 1.22],'XTick',[.01 .03 .1 .3 1],'XTickLabel',{'0.01','0.03','0.1','0.3','1'},...
         'YLim',[-.02 1.045],'YTick',0:.2:1);x.XLabel.String='Worst relative error in {\it J}_5';x.YLabel.String='Cumulative fraction of records';
  set(u([1 3]),'LineWidth',1.1);set(u([2 4]),'LineWidth',1.35);
  key(x,u(4:-1:1),{'Uniform, point','Uniform, bound','Adaptive, point','Adaptive, bound'},'nw');
  set(y,'XLim',[6.6 255],'YLim',[.35 190],'XTick',[10 20 50 100 200],...
        'YTick',[.5 1 2 5 10 20 50 100],'YTickLabel',{'0.5','1','2','5','10','20','50','100'});
  y.YLabel.String='Median query time (ms)';
  for k=1:4
    for b=1:3
     tt=v(k+1+(b-1)*5);p=tt.Position;offset=[1.58 .624 .65];co=[c.darkteal;c.darkamber;c.darkblue];
     set(tt,'String',strtrim(tt.String),'Position',[p(1) p(2)*offset(b) 0],'FontSize',8.25,...
            'Color',co(b,:),'HorizontalAlignment','center','VerticalAlignment','middle');
    end
  end
  set(v(11),'MarkerFaceColor','none','MarkerSize',6.5);set(v(6),'MarkerSize',4.25,'MarkerFaceColor','none');
  key(y,v([16 11 6 1]),[methods {'Raw'}],'nw',2,0,0,12);
  key(z,r([3 2 1]),methods,'e');z.YLabel.String='Median build and readback time (s)';
  set(w,'YLim',[-.02 1.05]);w.YLabel.String='Cumulative fraction within source';
  set(s(1),'Marker','diamond','MarkerSize',4.5);
  key(w,s([3 2 1]),{'Historical (342)','Measured (72)','DTU (2)'},'n',1,24,-7,12);
 case '09'
  set(x,'XLim',[-4 180]);key(x,u([2 1]),{'H0001','BJORKO\_0093\_000'},'sw');
  set(y,'YTick',[1 2 5 10 20 50],'YTickLabel',{'1','2','5','10','20','50'});
  key(y,v([2 1]),{'{\it K} = 16','{\it K} = 32'},'ne');
  set(z,'XTick',[2 5 10 20 50 100],'YTick',[2 5 10 20 50 100]);
  co=[c.blue;c.amber;c.ref;c.teal];p=gobjects(4,1);
  for i=1:4,p(i)=plot(z,nan,nan,'-','Color',co(i,:),'LineWidth',1.45);end
  key(z,p,sources,'nw',1,0,0,12);
  for i=1:4,p(i)=plot(w,nan,nan,'-','Color',co(i,:),'LineWidth',1.45);end
  key(w,[s([2 1]);p],{'Certified','Observed','Historical','Measured','OpenFAST','DTU'},'ne',1,0,0,12);
  w.YLabel.String='Passing phases (out of 8)';
  set(w,'XTick',[1 2 5 10 20 50],'XTickLabel',{'1','2','5','10','20','50'},'XLim',[1 66]);
 case '10'
  terms={'Triangle inequality','Projected variation','Paired summaries'};
  set(x,'XLim',[-.12 3.12],'YLim',[0 143]);
  key(x,u(3:-1:1),terms,'n',1,0,0,14);
  set(y,'XLim',[.00002 1.35],'XTick',[.0001 .001 .01 .1 1],'YLim',[-.02 1.03]);
  y.YLabel.String='Cumulative fraction of queries';key(y,v(3:-1:1),terms,'nw');
  set(z,'XTick',0:45:180,'YLim',[0 .105]);z.YLabel.String='Root / record maximum root';
  key(z,r([4 3 2 1]),{'Root difference','Error root','Projected bound','Stored bound'},'s',2,0,5,13);
  t=findall(w,'Type','constantline');t.Label='';label(w,.15,.101,'5 %','left');
  key(w,s([4 3 2 1]),{'Historical (23)','Measured (4)','OpenFAST (1)','DTU (2)'},'se',1,0,17);
  w.XLabel.String='Worst relative point error in {\it J}_5';
 case '11'
  set(x,'XLim',[-3 183]);key(x,u([2 1]),{'{\it m} = 3','{\it m} = 5'},'sw');
  p=x.Position;inset.Units='points';inset.PositionConstraint='innerposition';
  set(inset,'Position',[p(1)+p(3)-74 p(2)+3 70 55],'XLim',[-2.4 3.25],'YLim',[-2.9 3.95],...
       'FontName','Times New Roman','XTick',[],'YTick',[],'XColor',c.ref,'YColor',c.ref,'LineWidth',.5,'Box','on','Color','white');
  o=inset.Children;
  set(o(1:4),'FontSize',8,'Color',c.ink,'HorizontalAlignment','left','VerticalAlignment','middle','FontName','Times New Roman');
  set(o(1),'String','4','Position',[1.49 -2 0]);set(o(2),'String','3','HorizontalAlignment','right','Position',[-1.51 3 0]);
  set(o(3),'String','2','Position',[2.50 1 0]);set(o(4),'String','1, 5','Position',[-.57 0 0],'HorizontalAlignment','right');
  uistack(inset,'top');
  names={'Unnormalized, {\it m} = 3','Normalized, {\it m} = 3','Unnormalized, {\it m} = 5','Normalized, {\it m} = 5'};
  set(y,'XLim',[-16.8 16.8],'YScale','log','YLim',[1.65 131],'YTick',[2 5 10 20 50 100],...
        'YTickLabel',{'2','5','10','20','50','100'});
  t=findall(y,'Type','constantline');t.Label='';label(y,15.9,5.95,'5 %','right');
  set(v([1 3]),'LineWidth',1.1);
  set(v(2),'MarkerSize',5.3,'MarkerFaceColor','none');set(v(4),'MarkerSize',3.1,'MarkerFaceColor','none');
  key(y,v(4:-1:1),names,'ne');
  q=findall(z,'Type','line');q=q(arrayfun(@(k) numel(k.XData)==33,q));
  set(z,'XLim',[-16.8 16.8],'YLim',[7e-20 1e4]);set(q([1 3]),'LineWidth',1.1);set(q([1 2]),'MarkerSize',5.4,'MarkerFaceColor','none');set(q([3 4]),'MarkerSize',2.7,'MarkerFaceColor','none');
  tt=findall(z,'Type','line','Marker','v');
  for t=reshape(tt,1,[]),t.MarkerSize=7.8;t.MarkerFaceColor='none';t.LineWidth=1.1;t.HandleVisibility='on';uistack(t,'top');end
  key(z,q(4:-1:1),names,'ne');
  w.YLabel.String='Restored root / peak direct root';w.YLim=[-.06 2.42];w.YTick=0:.5:2;
  key(w,s([3 2 1]),{'Normalized bounds','Unnormalized bounds','Direct count'},'w',1,0,12);
 case '12'
  x.YGrid='off';x.TickLength=[0 0];
  set(u(1:3),'LineStyle','-','LineWidth',.65,'Color',c.ref);
  set(y,'XLim',[-4 85],'YLim',[-.32 5.9]);
  v(1).SizeData=92;v(2).SizeData=34;v(3).SizeData=13;
  key(y,v([1 2 3]),methods,'ne',1,0,0,12);
  set(z,'YGrid','off','XGrid','off','XLim',[0 100]);r(7).LineStyle='-';
  key(z,r([11 10 9 8]),{'Both pass','Cost fails','Regret fails','Both fail'},'te',2,1,0,12);
  w.YLabel.String='Group point pass rate (%)';w.XLabel.String='Group median archive / raw bytes (%)';
  key(w,s([3 2 1]),methods,'te',3,0,2,11);
end
end

function supplement(id,a,c,dataFolder)
x=a(1);y=a(2);z=a(3);w=a(4);
u=x.Children;v=y.Children;r=z.Children;s=w.Children;
switch id
 case 'S01'
  sourceNames={'Historical (342)','Measured (95)','DTU (2)'};
  set(x,'XLim',[0 625],'YLim',[-.025 1.04]);x.YLabel.String='Cumulative fraction within source';
  set(u(1),'Marker','diamond','MarkerSize',6,'MarkerFaceColor','none','LineStyle','--');
  key(x,u([3 2 1]),sourceNames,'se');
  for k=1:3
    colors={c.blue,c.amber,c.teal};j=4-k;
    set([v(j) s(j)],'MarkerEdgeColor',colors{k},'MarkerFaceColor','none','LineWidth',.85,'MarkerEdgeAlpha',1,'MarkerFaceAlpha',1,'SizeData',19);
  end
  set(v(1),'SizeData',53);
  set(y,'XLim',[780 1.05e5]);key(y,v([3 2 1]),sourceNames,'ne',1,0,0,12);
  y.YTick=[1 2 3 4 5 6 7 8 9 10];
  z.YLim=[0 26];z.YTick=0:5:25;
  set(w,'XLim',[0 625],'YLim',[-.035 .62]);key(w,s([3 2 1]),sourceNames,'ne',1,0,0,12);
  set(s(1),'SizeData',70,'MarkerFaceColor','none');set(s(3),'SizeData',15);
 case 'S02'
  u(1).FaceColor=c.amber;v(1).Color=c.amber;
  set(y,'XScale','log','XLim',[.35 155],'XTick',[.5 1 2 5 10 20 50 100],...
           'XTickLabel',{'0.5','1','2','5','10','20','50','100'},'YLim',[-.025 1.035]);
  y.YLabel.String='Cumulative fraction of segments';
  A=readtable(fullfile(dataFolder,'Fig_S02','FigS04_Gap_segmentation_data.csv'),'TextType','string');
  m=["anchor_residual","wave_uniform","wave_adaptive"];K=[4 8 16 32];
  P=zeros(3,4);Q=P;mk={'diamond','o','^'};co=[c.blue;c.amber;c.teal];l=gobjects(4,1);
  for j=1:3
    for k=1:4
      V=A(A.Method==m(j)&A.K==K(k),:);assert(height(V)==202&&all(V.CertificateEligible==1));
      M=sortrows(V(V.Exponent==3,:),'RecordID');N=sortrows(V(V.Exponent==5,:),'RecordID');
      assert(isequal(M.RecordID,N.RecordID)&&numel(unique(M.RecordID))==101);
      good=logical(M.JointPass)&logical(N.JointPass);
      [g,parent]=findgroups(extractBefore(M.RecordID,'_SEG'));assert(length(parent)==23);
      P(j,k)=sum(good);Q(j,k)=sum(splitapply(@all,good,g));
    end
    assert(max(abs(100*Q(j,:)/23-r(4-j).YData))<1e-9);
    set(r(4-j),'Marker','none','Color',c.ref,'LineWidth',1.1,'LineStyle','--');
    l(j)=plot(z,K,100*P(j,:)/101,'Color',co(j,:),'Marker',mk{j},'MarkerSize',9-2*j,...
       'LineWidth',1.35,'MarkerFaceColor','none','Tag','SegmentFraction');
  end
  assert(~any(Q(:)),'Parent curves do not coincide. Draw each curve separately.')
  l(4)=r(1);uistack(r(1),'top');
  set(z,'XLim',[2.8 33.5],'YLim',[-2.5 55],'YTick',0:10:50);
  z.YLabel.String='Certified at both exponents (%)';
  key(z,l,{'Anchors','Uniform','Adaptive','Parents, all methods'},'nw');
  set(w,'XLim',[.34 155],'YLim',[.311 3.8],'YTick',[.4 .6 1 1.5 2 3],...
     'YTickLabel',{'0.4','0.6','1','1.5','2','3'},'XTick',[.5 1 2 5 10 20 50 100],'XTickLabel',{'0.5','1','2','5','10','20','50','100'});
  for j=1:3
   ss=[23 47 12];
   set(s(5-j),'MarkerEdgeColor',co(j,:),'SizeData',ss(j),'MarkerFaceColor','none','MarkerEdgeAlpha',1,'MarkerFaceAlpha',1);
  end
  key(w,s([4 3 2]),{'Anchors','Uniform','Adaptive'},'ne',1,0,0,12);
 case 'S03'
  set(x,'XLim',[3.5 85],'YLim',[.55 2000]);classes(x,'nw');
  set(y,'XLim',[3.5 85],'YLim',[.73 1.65]);
  set(v(1),'Marker','^');set(v(2),'Marker','square');set(v(3),'Marker','o');
  key(y,v([3 2 1]),{'Smooth','Gaussian','Collinear'},'s',3,0,0,12);
  set(z,'YLim',[10 106],'YTick',20:20:100);
  set(r([1 3]),'MarkerSize',3.8,'MarkerFaceColor','none','LineWidth',1.1);
  set(r([2 4]),'MarkerSize',7,'MarkerFaceColor','none','LineWidth',1.35);
  key(z,r([4 3 2 1]),{'Disjoint, {\it m} = 3','Shared, {\it m} = 3','Disjoint, {\it m} = 5','Shared, {\it m} = 5'},'sw');
  cover={'Disjoint','Shared endpoint'};
  set(w,'XLim',[-1.8 87],'YLim',[-.02 1.03]);w.YLabel.String='Cumulative fraction of cases';
  set(s(1),'Color',c.purple,'LineWidth',1.1);set(s(2),'LineWidth',1.35);
  key(w,s([2 1]),cover,'se');
 case 'S04'
  for j=1:2
    ax=a(j);obj=ax.Children;
    set(ax,'XLim',[1e-17 1.1e-5],'XTick',10.^(-16:3:-7));
    set(obj(1),'Marker','square','SizeData',26,'MarkerFaceColor','none','MarkerEdgeColor',c.amber,'MarkerEdgeAlpha',1);set(obj(2),'Marker','o','MarkerFaceAlpha',1);
    if j==1,loc='ne';else,loc='se';end
    key(ax,obj([2 1]),{'Rank one','Near rank one'},loc,1,0,0,12);
  end
  set(x,'YLim',[1e-11 2.5],'YTick',10.^(-10:2:0));set(y,'YLim',[1e-78 1e-22],'YTick',[1e-75 1e-60 1e-45 1e-30]);
  key(z,r(4:-1:1),{'Direct, binary64','Pair trace, 160 digits','Ranges, 160 digits','Archive, binary64'},'sw',2,0,15,10);
  set(w,'YLim',[.65 6.4],'YTick',1:6);
  key(w,s([3 2 1]),{'Baseline cone','Accelerated cone','Raw reference'},'ne');
 case 'S05'
  Q=readtable(fullfile(dataFolder,'Fig_S05','FigS03_All_source_certificates_data.csv'),'TextType','string');
  K=[4 8 16 32];sets=["historical","external","simulation","external_new_dtu"];totals=[342 72 1 2];
  for j=1:4
   ax=a(j);ax.YGrid='off';ax.TickLength=[0 0];
   rr=findall(ax,'Type','rectangle');assert(numel(rr)==24);
   tt=findall(ax,'Type','text','Tag','HeatmapValue');assert(numel(tt)==24);
   for m=1:24
       xy=rr(m).Position; ctr=round(xy(1:2)+xy(3:4)/2);
       pc=Q.JointPassPercent(Q.Dataset==sets(j)&Q.K==K(ctr(1))&Q.MethodExponentRow==ctr(2));
       assert(isscalar(pc)&&isfinite(pc)&&pc>=0&&pc<=100)
       n=round(totals(j)*pc/100); fraction=n/totals(j);
       assert(abs(100*fraction-pc)<1e-9);
       idtxt=arrayfun(@(t) max(abs(t.Position(1:2)-ctr))<.01,tt);
       assert(nnz(idtxt)==1 && strcmp(strtrim(tt(idtxt).String),sprintf('%.4f',100*fraction)));
       rgb=(1-fraction)*[1 1 1]+fraction*c.blue;rr(m).FaceColor=rgb;
       lin=rgb/12.92;hi=rgb>.04045;lin(hi)=((rgb(hi)+.055)/1.055).^2.4;
       lum=sum(lin.*[.2126 .7152 .0722]);
       if 1.05/(lum+.05)>(lum+.05)/.05,tt(idtxt).Color=[1 1 1];else,tt(idtxt).Color=[0 0 0];end
   end
   for k=1:3
      t=(k-1)/2;xx=1.91+.95*(k-1);
      rectangle(ax,'Position',[xx-.26 .025 .265 .32],'FaceColor',(1-t)+t*c.blue,...
          'EdgeColor',c.ref,'LineWidth',.4,'Clipping','off','HandleVisibility','off');
      label(ax,xx+.055,.18,sprintf('%g %%',100*t),'left',c.ink,8);
   end
  end
 case 'S06'
  G=readtable(fullfile(dataFolder,'Fig_S06','Fig_S06a_geometry.csv'));
  assert(height(G)==27&&isequal(G.Sample(:),repmat((1:9)',3,1)));
  for k=1:9
    [~,ix]=min(abs(u(k).XData(:)-(3+.825*(0:8))),[],2);
    row=double(k<9)+double(k<=7&~ismember(k,[3 6]));
    q=G(G.Row==row,:);
    assert(max(abs(u(k).XData(:)-q.PlotX(ix)))<1e-4&&max(abs(u(k).YData(:)-q.PlotY(ix)))<2e-4);
  end
  set(x,'XLim',[-1.3 10],'YGrid','off','XGrid','off','XTick',[],'YTick',[],'XColor','none','YColor','none');
  for k=10:12
   set(u(k),'HorizontalAlignment','right','FontSize',8.5,'Position',[2.6 u(k).Position(2) 0]);
  end
  set(y,'XLim',[-3 103.11],'YLim',[-3 103.11]);
  key(y,v([4 3 2 1]),{'Historical (23)','Measured (4)','OpenFAST (1)','DTU (2)'},'nw',1,0,0,12);
  set(z,'XLim',[106 2425],'YLim',[0 96],'YTick',0:20:90);
  set(r([1 2]),'MarkerSize',3.7,'LineWidth',1.1,'MarkerFaceColor','none');
  set(r([3 4]),'MarkerSize',7.4,'LineWidth',1.35,'MarkerFaceColor','none');
  key(z,r([4 2 3 1]),{'Disjoint, {\it m} = 3','Shared, {\it m} = 3','Disjoint, {\it m} = 5','Shared, {\it m} = 5'},'ne');
  set(s(1),'Color',c.purple);
  tail(w,s([2 1]),{'Disjoint','Shared endpoint'},28,'se',100);
end
end

