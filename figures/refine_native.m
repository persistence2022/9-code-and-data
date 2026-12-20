function result=refine_native(inputDirectory,outputDirectory,pattern)
if nargin<3,pattern='*.fig';end
if ~isfolder(outputDirectory),mkdir(outputDirectory);end
files=dir(fullfile(inputDirectory,pattern));receipts=cell(numel(files),1);
removeStrings={'Same tail','A: lines. B: markers','Sum = 398.3. Pair sum = 398.3', ...
 'Solid: local cone. Dashed: Cartesian','warm up + 5 paired repeats', ...
 'Zero lower bound: certificate = 1','Zero values: downward triangles', ...
 'Small symbols: groups. Filled diamonds: means','Adaptive versus uniform: 16 higher / 6 equal / 1 lower', ...
 'Lower point regret','Disagreements / 72 records','Both exponents: 5% error and 1% regret', ...
 'Characteristic cost: maximum of 32 directions','Reported failing rows only', ...
 'Reset: each block is finalized','Each original edge retained once','Adjacent edges omitted at joins'};
for k=1:numel(files)
 f=openfig(fullfile(files(k).folder,files(k).name),'invisible');clean=onCleanup(@()close(f));drawnow;
 before=dataArrays(f);axesList=findall(f,'Type','axes');removed={};
 allText=findall(f,'Type','text');
 for j=1:numel(allText)
  t=allText(j);s=string(t.String);
  if any(contains(s,removeStrings)),removed{end+1}=t.String;delete(t);end
 end
 for j=1:numel(axesList)
  ax=axesList(j);old=char(string(ax.Title.String));token=regexp(old,'^\(?([a-d])\)?(?:\s|$)','tokens','once');
  set(ax,'FontName','Times New Roman','FontSize',9,'LineWidth',.65,'TickDir','out');
  for label=[ax.XLabel ax.YLabel ax.ZLabel],set(label,'FontName','Times New Roman','FontSize',9.5);end
  if ~isempty(token)
   title(ax,['(' token{1} ')'],'FontName','Times New Roman','FontSize',10,'FontWeight','bold','Interpreter','none');
   set(ax.Title,'Units','normalized','Position',[0 1.025 0],'HorizontalAlignment','left','VerticalAlignment','bottom');
  else
   ax.Title.String='';
  end
 end
 colorsApplied=isstruct(f.UserData)&&isfield(f.UserData,'PublicationColorScheme')&&f.UserData.PublicationColorScheme;
 for j=1:numel(axesList)
  ax=axesList(j);panel=char(string(ax.Title.String));
  if colorsApplied,continue;end
  if (strcmp(files(k).name,'Fig_04.fig')&&strcmp(panel,'(b)')) || (strcmp(files(k).name,'Fig_10.fig')&&strcmp(panel,'(d)'))
   recolor(ax,[0 .62 .451],[.35 .35 .35]);recolor(ax,[.80 .475 .655],[0 .62 .451]);
  elseif strcmp(files(k).name,'Fig_06.fig')&&any(strcmp(panel,{'(a)','(b)'}))
   recolor(ax,[.80 .475 .655],[.35 .35 .35]);
  end
  if strcmp(files(k).name,'Fig_03.fig')&&strcmp(panel,'(d)')
   recolor(ax,[.835 .369 0],[.35 .35 .35]);
  elseif strcmp(files(k).name,'Fig_S04.fig')&&strcmp(panel,'(d)')
   recolor(ax,[0 .447 .698],[.35 .35 .35]);recolor(ax,[.835 .369 0],[0 .447 .698]);
  end
  if strcmp(files(k).name,'Fig_06.fig')&&strcmp(panel,'(d)')
   refs=findall(ax,'Type','constantline');
   for h=1:numel(refs),refs(h).LabelVerticalAlignment='bottom';end
  end
 end
 for j=1:numel(axesList)
  ax=axesList(j);panel=char(string(ax.Title.String));
  useMethods=(strcmp(files(k).name,'Fig_05.fig')&&any(strcmp(panel,{'(a)','(b)','(c)'}))) || ...
   (strcmp(files(k).name,'Fig_08.fig')&&any(strcmp(panel,{'(b)','(c)'}))) || ...
   (strcmp(files(k).name,'Fig_S02.fig')&&any(strcmp(panel,{'(c)','(d)'})));
  if useMethods
   objects=findall(ax);colors=[0 .447 .698;.835 .369 0;0 .62 .451];markers={'d','o','^'};
   for h=1:numel(objects)
    if ~isprop(objects(h),'Marker'),continue;end
    value=[];
    if isprop(objects(h),'Color'),value=objects(h).Color;elseif isprop(objects(h),'CData'),value=objects(h).CData;end
    if ~isnumeric(value)||~isequal(size(value),[1 3]),continue;end
    for q=1:3,if max(abs(value-colors(q,:)))<.012,objects(h).Marker=markers{q};end;end
   end
  end
  useSources=(strcmp(files(k).name,'Fig_04.fig')&&strcmp(panel,'(b)')) || ...
   (strcmp(files(k).name,'Fig_06.fig')&&any(strcmp(panel,{'(a)','(b)'}))) || ...
   (strcmp(files(k).name,'Fig_S01.fig')&&any(strcmp(panel,{'(b)','(d)'})));
  if useSources
   objects=findall(ax);colors=[0 .447 .698;.835 .369 0;.35 .35 .35;0 .62 .451];markers={'o','s','^','d'};
   for h=1:numel(objects)
    if ~isprop(objects(h),'Marker'),continue;end
    value=[];
    if isprop(objects(h),'Color'),value=objects(h).Color;elseif isprop(objects(h),'CData'),value=objects(h).CData;end
    if ~isnumeric(value)||~isequal(size(value),[1 3]),continue;end
    for q=1:4,if max(abs(value-colors(q,:)))<.012,objects(h).Marker=markers{q};end;end
   end
  end
 end
 if isempty(f.UserData),f.UserData=struct;end
 if isstruct(f.UserData),f.UserData.PublicationColorScheme=true;end
 layouts=findall(f,'Type','tiledlayout');for q=1:numel(layouts),layouts(q).Padding='compact';layouts(q).TileSpacing='compact';layouts(q).Title.String='';end
 legends=findall(f,'Type','legend');legendRows=cell(numel(legends),1);
 for j=1:numel(legends)
  lg=legends(j);set(lg,'FontName','Times New Roman','FontSize',8,'Box','off');
  if strcmp(files(k).name,'Fig_03.fig')&&any(contains(string(lg.String),'Projected history'))
   lg.NumColumns=1;lg.Location='southoutside';
  end
  if strcmp(files(k).name,'Fig_02.fig')&&any(contains(string(lg.String),'m'))
   lg.NumColumns=1;lg.Location='southeast';
  end
  if strcmp(files(k).name,'Fig_08.fig')&&strcmp(lg.Location,'southeast')
   lg.Location='east';
  end
  legendRows{j}=struct('Labels',{lg.String},'Location',lg.Location,'Position',lg.Position);
 end
 texts=findall(f,'Type','text');for j=1:numel(texts),texts(j).FontName='Times New Roman';end
 lines=findall(f,'Type','line');
 for j=1:numel(lines)
  if strcmp(lines(j).LineStyle,':'),lines(j).LineWidth=.8;else,lines(j).LineWidth=1.15;end
 end
 errors=findall(f,'Type','errorbar');for j=1:numel(errors),errors(j).LineWidth=1.15;end
 drawnow;
 after=dataArrays(f);assert(isequaln(before,after),'Scientific data changed in %s',files(k).name);
 assert(isempty(findall(f,'Type','image')));
 stem=fullfile(outputDirectory,erase(files(k).name,'.fig'));
 set(f,'Units','centimeters');p=f.Position;set(f,'PaperUnits','centimeters','PaperSize',p(3:4),'PaperPosition',[0 0 p(3:4)],'PaperPositionMode','manual');
 savefig(f,[stem '.fig']);print(f,[stem '.svg'],'-dsvg','-painters');
 svgText=fileread([stem '.svg']);svgText=strrep(svgText,'font-family:''Dialog''','font-family:''Times New Roman''');
 svgFile=fopen([stem '.svg'],'w','n','UTF-8');fprintf(svgFile,'%s',svgText);fclose(svgFile);
 print(f,[stem '.emf'],'-dmeta','-painters');
 exportgraphics(f,[stem '.pdf'],'ContentType','vector','BackgroundColor','white');print(f,[stem '.png'],'-dpng','-r180');
 receipts{k}=struct('Figure',files(k).name,'RemovedAnnotations',{removed},'DataPreserved',true,'Legends',{legendRows});
 fprintf('Exported %s\n',files(k).name);clear clean;
end
result=receipts;
end
function values=dataArrays(f)
properties={'XData','YData','ZData','SizeData','Vertices','Faces','YNegativeDelta','YPositiveDelta','XNegativeDelta','XPositiveDelta'};
objects=findall(f);values={};
for j=1:numel(objects)
 for k=1:numel(properties)
  prop=properties{k};if ~isprop(objects(j),prop),continue;end
  v=get(objects(j),prop);if isnumeric(v)||islogical(v),values{end+1}=v;end
 end
end
end
function recolor(ax,oldColor,newColor)
objects=findall(ax);
for j=1:numel(objects)
 for name={'Color','FaceColor','EdgeColor','MarkerFaceColor','MarkerEdgeColor'}
  if ~isprop(objects(j),name{1}),continue;end
  value=objects(j).(name{1});
  if isnumeric(value)&&isequal(size(value),[1 3])&&max(abs(value-oldColor))<.012,objects(j).(name{1})=newColor;end
 end
 if isprop(objects(j),'CData')&&any(strcmp(objects(j).Type,{'scatter','bar'}))
  value=objects(j).CData;
  if size(value,2)==3
   rows=max(abs(value-oldColor),[],2)<.012;value(rows,:)=repmat(newColor,sum(rows),1);objects(j).CData=value;
  end
 end
end
end
