function receipts=apply_visual_system(inputDirectory,outputDirectory,pattern)
if nargin<3,pattern='*.fig';end
if ~isfolder(outputDirectory),mkdir(outputDirectory);end
files=dir(fullfile(inputDirectory,pattern));receipts=cell(numel(files),1);
C.blue=[0 119 187]/255;C.orange=[238 119 51]/255;C.teal=[0 153 136]/255;
C.magenta=[238 51 119]/255;C.ink=[36 55 70]/255;C.gray=[104 117 130]/255;
C.exact=[170 51 119]/255;
for k=1:numel(files)
 f=openfig(fullfile(files(k).folder,files(k).name),'invisible');cl=onCleanup(@()close(f));drawnow;
 before=dataArrays(f);name=files(k).name;oldgeometry=geometry(f);
 applied=isstruct(f.UserData)&&isfield(f.UserData,'UnifiedVisualSystem')&&f.UserData.UnifiedVisualSystem;
 if ~applied
  recolor(f,[0 .447 .698],C.blue);recolor(f,[.835 .369 0],C.orange);
  recolor(f,[0 .62 .451],C.teal);recolor(f,[.80 .475 .655],C.magenta);
  recolor(f,[.68 .84 .93],.80*[1 1 1]+.20*C.blue);
  recolor(f,[.98 .88 .82],.84*[1 1 1]+.16*C.orange);
  cm=colormap(f);if size(cm,1)>8&&max(abs(cm(end,:)-[0 .447 .698]))<.02
   colormap(f,linspace(1,0,size(cm,1))'.*[1 1 1]+linspace(0,1,size(cm,1))'.*C.blue);
  end
 end
 axesList=findall(f,'Type','axes');
 for a=1:numel(axesList)
  ax=axesList(a);panel=char(string(ax.Title.String));
  set(ax,'FontName','Times New Roman','FontSize',9,'LineWidth',.65,'XColor',C.ink,'YColor',C.ink, ...
   'TickDir','out','Box','off','GridColor',C.gray,'GridAlpha',.14,'MinorGridAlpha',.07);
  if isprop(ax,'GridLineWidth'),ax.GridLineWidth=.35;end
  for t=[ax.XLabel ax.YLabel ax.ZLabel],set(t,'FontName','Times New Roman','FontSize',9.5,'Color',C.ink);end
  set(ax.YLabel,'Rotation',90,'HorizontalAlignment','center','VerticalAlignment','bottom','PositionMode','auto');
  if ~isempty(regexp(panel,'^\([a-d]\)$','once'))
   set(ax.Title,'FontName','Times New Roman','FontSize',10.5,'FontWeight','bold','Color',C.ink, ...
    'Units','normalized','Position',[0 1.018 0],'HorizontalAlignment','left','VerticalAlignment','bottom');
  end
  if ~applied
   if strcmp(name,'Fig_08.fig')&&strcmp(panel,'(b)')
    tt=findall(ax,'Type','text');ll=findall(ax,'Type','line');
    for z=1:numel(tt)
     if ~any(strcmp(char(string(tt(z).String)),{'4','8','16','32'}))||~strcmp(tt(z).Units,'data'),continue;end
     pos=tt(z).Position;best=inf;selected=[];
     for q=1:numel(ll)
      if isempty(ll(q).XData)||~isnumeric(ll(q).Color),continue;end
      ds=abs(log10(ll(q).XData/pos(1)))+abs(log10(ll(q).YData/pos(2)));dist=min(ds);
      if dist<best,best=dist;selected=ll(q).Color;end
     end
     if ~isempty(selected)
      if max(abs(selected-C.teal))<.01,pos(2)=pos(2)*1.10;
      elseif max(abs(selected-C.orange))<.01,pos(2)=pos(2)*.88;
      else,pos(2)=pos(2)*.96;end
      tt(z).Position=pos;
     end
    end
   end
   if (strcmp(name,'Fig_03.fig')&&strcmp(panel,'(d)'))||(strcmp(name,'Fig_S04.fig')&&strcmp(panel,'(d)'))
    recolor(ax,C.blue,C.exact);
   end
   if strcmp(name,'Fig_04.fig')&&strcmp(panel,'(a)'),recolor(ax,C.teal,C.exact);end
   if strcmp(name,'Fig_11.fig')&&strcmp(panel,'(d)')
    recolor(ax,C.blue,C.teal);recolor(ax,C.orange,C.magenta);
    recolor(ax,.80*[1 1 1]+.20*C.blue,.76*[1 1 1]+.24*C.teal);
    recolor(ax,.84*[1 1 1]+.16*C.orange,.90*[1 1 1]+.10*C.magenta);
   end
   if strcmp(name,'Fig_S06.fig')&&strcmp(panel,'(c)')
    ll=findall(ax,'Type','line');
    for j=1:numel(ll)
     if contains(ll(j).DisplayName,'= 3'),ll(j).Color=C.blue;else,ll(j).Color=C.orange;end
     if contains(ll(j).DisplayName,'Shared'),ll(j).LineStyle='--';ll(j).Marker='s';else,ll(j).LineStyle='-';ll(j).Marker='o';end
    end
   end
   if (strcmp(name,'Fig_S03.fig')||strcmp(name,'Fig_S06.fig'))&&strcmp(panel,'(d)')
    ob=findall(ax);for j=1:numel(ob)
     if isprop(ob(j),'DisplayName')&&isprop(ob(j),'Color')
      s=lower(string(ob(j).DisplayName));
      if contains(s,'disjoint'),ob(j).Color=C.ink;ob(j).LineStyle='-';end
      if contains(s,'shared'),ob(j).Color=C.gray;ob(j).LineStyle='--';end
     end
    end
   end
  end
  if (strcmp(name,'Fig_12.fig')&&strcmp(panel,'(a)'))||strcmp(name,'Fig_S05.fig')
   rr=findall(ax,'Type','rectangle');tt=findall(ax,'Type','text');
   for q=1:numel(rr)
    center=rr(q).Position(1:2)+rr(q).Position(3:4)/2;found=false;
    for z=1:numel(tt)
     if ~strcmp(tt(z).Units,'data')||max(abs(tt(z).Position(1:2)-center))>.01,continue;end
     st=char(string(tt(z).String));
     if isempty(regexp(st,'^[0-9.]+(/[0-9.]+)?$','once')),continue;end
     nums=split(string(st),'/');
     if numel(nums)==2,fraction=str2double(nums(1))/str2double(nums(2));else,fraction=str2double(nums(1))/100;end
     assert(fraction>=0&&fraction<=1,'Invalid fraction: %s = %g',st,fraction);rr(q).FaceColor=(1-fraction)*[1 1 1]+fraction*C.blue;
     rgb=rr(q).FaceColor;lin=rgb/12.92;hi=rgb>.04045;
     lin(hi)=((rgb(hi)+.055)/1.055).^2.4;L=sum(lin.*[.2126 .7152 .0722]);
     blackContrast=(L+.05)/.05;whiteContrast=1.05/(L+.05);
     if whiteContrast>blackContrast,tt(z).Color=[1 1 1];else,tt(z).Color=[0 0 0];end
     tt(z).Tag='HeatmapValue';
     found=true;break;
    end
    assert(found,'A cell has no numeric annotation');rr(q).EdgeColor=[.82 .87 .90];rr(q).LineWidth=.4;
   end
  end
  if strcmp(name,'Fig_12.fig')&&strcmp(panel,'(c)')
   bb=findall(ax,'Type','bar');for q=1:numel(bb)
    s=string(bb(q).DisplayName);
    if s=="Both pass",bb(q).FaceColor=C.teal;elseif s=="Both fail",bb(q).FaceColor=C.magenta;
    elseif s=="Regret fails",bb(q).FaceColor=C.orange;else,bb(q).FaceColor=[.73 .80 .85];end
   end
  end
  if strcmp(name,'Fig_10.fig')
   if strcmp(panel,'(a)'),ax.YLabel.String='Normalized bound slack (%)';ax.YLim=[0 140];end
   if strcmp(panel,'(c)'),ax.YLabel.String='Root / record maximum root';end
  end
  if strcmp(name,'Fig_S04.fig')&&strcmp(panel,'(c)'),ax.YLabel.String='Relative error against reference';end
 end
 objects=findall(f);
 for j=1:numel(objects)
  o=objects(j);type=o.Type;
  if strcmp(type,'text')
   o.FontName='Times New Roman';
   if ~strcmp(o.Tag,'HeatmapValue')&&isnumeric(o.Color)&&max(o.Color)-min(o.Color)<.015&&mean(o.Color)<.8,o.Color=C.ink;end
  end
  if any(strcmp(type,{'line','stair','stairs','errorbar'}))
   o.LineWidth=1.45;
   if isprop(o,'Color')&&isnumeric(o.Color)
    col=o.Color;
    if max(abs(col-[.82 .85 .87]))<.025||max(abs(col-[.82 .86 .88]))<.025
     o.Color=[.82 .86 .88];o.LineWidth=.65;
    elseif max(col)-min(col)<.025||max(abs(col-C.gray))<.005||max(abs(col-C.ink))<.005
     if mean(col)<.12||max(abs(col-C.ink))<.005,o.Color=C.ink;else,o.Color=C.gray;end
     if mean(col)>.7,o.Color=[.82 .86 .88];o.LineWidth=.65;
     elseif any(strcmp(o.LineStyle,{':','--'})),o.LineWidth=.8;end
    elseif ~strcmp(o.LineStyle,'-'),o.LineWidth=1.1;end
   end
   if strcmp(name,'Fig_07.fig')&&strcmp(type,'line')&&numel(o.XData)>200,o.LineWidth=1.0;end
   if any(strcmp(name,{'Fig_S03.fig','Fig_S06.fig'}))&&isprop(o,'DisplayName')&&contains(lower(string(o.DisplayName)),'shared')&&strcmp(o.LineStyle,'--')&&max(abs(o.Color-C.gray))<.005,o.LineWidth=1.1;end
  elseif strcmp(type,'scatter')
   o.LineWidth=.9;
   if size(o.CData,2)==3
    ix=max(o.CData,[],2)-min(o.CData,[],2)<.025 & mean(o.CData,2)<.75;
    o.CData(ix,:)=repmat(C.gray,sum(ix),1);
   end
  elseif strcmp(type,'bar')
   o.EdgeColor='none';o.LineWidth=.5;
   if isnumeric(o.FaceColor)&&max(o.FaceColor)-min(o.FaceColor)<.025&&mean(o.FaceColor)<.75,o.FaceColor=C.gray;end
  elseif strcmp(type,'patch')
   o.LineWidth=.5;
  elseif strcmp(type,'constantline')
   o.LineWidth=.8;o.Color=C.gray;
  end
 end
 layouts=findall(f,'Type','tiledlayout');
 for j=1:numel(layouts),layouts(j).Padding='compact';layouts(j).TileSpacing='tight';end
 legends=findall(f,'Type','legend');
 for j=1:numel(legends)
  lg=legends(j);set(lg,'FontName','Times New Roman','FontSize',8,'Box','off','TextColor',C.ink,'ItemTokenSize',[17 10]);
  labels=string(lg.String);
  if strcmp(name,'Fig_10.fig')
   if any(contains(labels,'Root triangle inequality')),lg.Location='north';lg.NumColumns=1;end
   if any(contains(labels,'Full error rainflow root')),lg.Location='northoutside';lg.NumColumns=2;end
  end
  if strcmp(name,'Fig_12.fig')&&any(contains(labels,'Both pass'))
   p=lg.Position;p(2)=.007;lg.Position=p;
  end
 end
 set(f,'Units','centimeters');p=f.Position;
 if strcmp(name,'Fig_10.fig'),p(4)=14.5;f.Position=p;end
 if strcmp(name,'Fig_12.fig'),p(4)=17.8;f.Position=p;end
 if strcmp(name,'Fig_S05.fig'),p(4)=12.4;f.Position=p;end
 drawnow;
 labelRows={};
 for j=1:numel(axesList)
  ax=axesList(j);if isempty(ax.YLabel.String),continue;end
  set(ax.YLabel,'Rotation',90,'PositionMode','auto');drawnow;
  ax.YLabel.Units='normalized';pos=ax.YLabel.Position;
  labelRows{end+1}=struct('Panel',char(string(ax.Title.String)),'String',ax.YLabel.String,'Rotation',ax.YLabel.Rotation,'Position',pos);
 end
 drawnow;after=dataArrays(f);assert(isequaln(before,after),'Scientific arrays changed: %s',name);
 assert(isempty(findall(f,'Type','image')),'Raster axes found');
 if isempty(f.UserData),f.UserData=struct;end;f.UserData.UnifiedVisualSystem=true;
 p=f.Position;set(f,'PaperUnits','centimeters','PaperSize',p(3:4),'PaperPosition',[0 0 p(3:4)],'PaperPositionMode','manual');
 stem=fullfile(outputDirectory,erase(name,'.fig'));savefig(f,[stem '.fig']);
 print(f,[stem '.svg'],'-dsvg','-painters');
 s=fileread([stem '.svg']);s=strrep(s,'font-family:''Dialog''','font-family:''Times New Roman''');
 h=fopen([stem '.svg'],'w','n','UTF-8');fprintf(h,'%s',s);fclose(h);
 print(f,[stem '.emf'],'-dmeta','-painters');exportgraphics(f,[stem '.pdf'],'ContentType','vector','BackgroundColor','white');print(f,[stem '.png'],'-dpng','-r180');
 receipts{k}=struct('Figure',name,'DataUnchanged',true,'BeforeGeometry',{oldgeometry},'AfterGeometry',{geometry(f)},'YLabels',{labelRows});
 fprintf('Unified %s\n',name);clear cl;
end
end
function values=dataArrays(f)
properties={'XData','YData','ZData','Vertices','Faces','YNegativeDelta','YPositiveDelta','XNegativeDelta','XPositiveDelta'};
objects=findall(f);values={};
for j=1:numel(objects),for k=1:numel(properties)
 prop=properties{k};if ~isprop(objects(j),prop),continue;end
 v=get(objects(j),prop);if isnumeric(v)||islogical(v),values{end+1}=v;end
end;end
end
function recolor(parent,old,new)
objects=findall(parent);
for j=1:numel(objects)
 for field={'Color','FaceColor','EdgeColor','MarkerFaceColor','MarkerEdgeColor'}
  if ~isprop(objects(j),field{1}),continue;end
  val=objects(j).(field{1});if isnumeric(val)&&isequal(size(val),[1 3])&&max(abs(val-old))<.012,objects(j).(field{1})=new;end
 end
 if isprop(objects(j),'CData')&&any(strcmp(objects(j).Type,{'scatter','bar'}))
  val=objects(j).CData;if ismatrix(val)&&size(val,2)==3
   rows=max(abs(val-old),[],2)<.012;val(rows,:)=repmat(new,sum(rows),1);objects(j).CData=val;
  end
 end
end
end
function rows=geometry(f)
aa=findall(f,'Type','axes');rows=cell(numel(aa),1);
for j=1:numel(aa),aa(j).Units='normalized';rows{j}=struct('Panel',char(string(aa(j).Title.String)),'Position',aa(j).Position,'TightInset',aa(j).TightInset);end
end
