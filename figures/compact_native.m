function result=compact_native(inputDirectory,outputDirectory,pattern,exportRenderings)
if nargin<3,pattern='*.fig';end
if nargin<4,exportRenderings=true;end
if ~isfolder(outputDirectory),mkdir(outputDirectory);end
files=dir(fullfile(inputDirectory,pattern));receipts=cell(numel(files),1);
for k=1:numel(files)
 f=openfig(fullfile(files(k).folder,files(k).name),'invisible');clean=onCleanup(@()close(f));drawnow;
 set(f,'Units','centimeters');canvas=f.Position(3:4);
 before=dataArrays(f);beforeStyle=styleArrays(f);beforeGeometry=geometry(f);
 layouts=findall(f,'Type','tiledlayout');
 for q=1:numel(layouts)
  layouts(q).Padding='compact';layouts(q).TileSpacing='tight';
 end
 axesList=findall(f,'Type','axes');
 if strcmp(files(k).name,'Fig_03.fig')
  ax=panelAxis(axesList,'(b)');
  legends=findall(f,'Type','legend');
  for j=1:numel(legends)
   if any(contains(string(legends(j).String),'Projected history'))
    legends(j).Location='southeast';legends(j).NumColumns=1;
   end
  end
  tt=findall(ax,'Type','text');
  for j=1:numel(tt)
   if contains(string(tt(j).String),'49.25')||contains(string(tt(j).String),'theta')
    set(tt(j),'Units','normalized','Position',[.025 .035 0], ...
     'HorizontalAlignment','left','VerticalAlignment','bottom');
   end
  end
 end
 if strcmp(files(k).name,'Fig_12.fig')
  for j=1:numel(axesList)
   ax=axesList(j);set(ax,'Units','normalized');
   if isempty(ax.UserData),ax.UserData=struct;end
   if ~isstruct(ax.UserData),error('Unexpected axes user data');end
   if ~isfield(ax.UserData,'CompactLayoutBaselinePosition')
    ax.UserData.CompactLayoutBaselinePosition=ax.Position;
   end
   base=ax.UserData.CompactLayoutBaselinePosition;p=base;
   label=char(string(ax.Title.String));
   switch label
    case '(a)',p(3)=base(3)+.025;p(2)=base(2)-.015;p(4)=base(4)+.015;
    case '(b)',p(1)=base(1)-.035;p(3)=base(3)+.035;p(2)=base(2)-.015;p(4)=base(4)+.015;
    case '(c)',p(3)=base(3)+.025;p(4)=base(4)+.035;
    case '(d)',p(1)=base(1)-.035;p(3)=base(3)+.035;p(4)=base(4)+.035;
   end
   ax.Position=p;
  end
 end
 drawnow;
 after=dataArrays(f);afterStyle=styleArrays(f);
 assert(isequaln(before,after),'Scientific arrays changed in %s',files(k).name);
 assert(isequaln(beforeStyle,afterStyle),'Scientific styles changed in %s',files(k).name);
 assert(isequal(canvas,f.Position(3:4)),'Figure canvas changed');
 assert(isempty(findall(f,'Type','image')));
 set(f,'PaperUnits','centimeters','PaperSize',canvas,'PaperPosition',[0 0 canvas],'PaperPositionMode','manual');
 stem=fullfile(outputDirectory,erase(files(k).name,'.fig'));
 savefig(f,[stem '.fig']);
 if exportRenderings
 print(f,[stem '.svg'],'-dsvg','-painters');
 svgText=fileread([stem '.svg']);svgText=strrep(svgText,'font-family:''Dialog''','font-family:''Times New Roman''');
 svgFile=fopen([stem '.svg'],'w','n','UTF-8');fprintf(svgFile,'%s',svgText);fclose(svgFile);
 print(f,[stem '.emf'],'-dmeta','-painters');
 exportgraphics(f,[stem '.pdf'],'ContentType','vector','BackgroundColor','white');
 print(f,[stem '.png'],'-dpng','-r180');
 end
 receipts{k}=struct('Figure',files(k).name,'CanvasCentimeters',canvas,'DataUnchanged',true, ...
  'EncodingAndTypographyUnchanged',true,'BeforeGeometry',{beforeGeometry},'AfterGeometry',{geometry(f)});
 fprintf('Compacted %s\n',files(k).name);clear clean;
end
result=receipts;
end

function ax=panelAxis(list,label)
ax=[];for j=1:numel(list),if strcmp(char(string(list(j).Title.String)),label),ax=list(j);return;end;end
assert(~isempty(ax),'Panel not found');
end

function values=dataArrays(f)
properties={'XData','YData','ZData','CData','SizeData','Vertices','Faces','YNegativeDelta','YPositiveDelta','XNegativeDelta','XPositiveDelta'};
objects=findall(f);values={};
for j=1:numel(objects)
 for k=1:numel(properties)
  prop=properties{k};if ~isprop(objects(j),prop),continue;end
  v=get(objects(j),prop);if isnumeric(v)||islogical(v),values{end+1}=v;end
 end
end
end

function values=styleArrays(f)
properties={'FontName','FontSize','FontWeight','FontAngle','LineWidth','LineStyle','Marker','MarkerSize','Color','FaceColor','EdgeColor','MarkerFaceColor','MarkerEdgeColor'};
objects=findall(f);values={};
for j=1:numel(objects)
 for k=1:numel(properties)
  prop=properties{k};if ~isprop(objects(j),prop),continue;end
  values{end+1}=get(objects(j),prop);
 end
end
end

function values=geometry(f)
axesList=findall(f,'Type','axes');values=cell(numel(axesList),1);
for j=1:numel(axesList)
 ax=axesList(j);set(ax,'Units','normalized');
 values{j}=struct('Panel',char(string(ax.Title.String)),'Position',ax.Position,'TightInset',ax.TightInset,'Parent',class(ax.Parent));
end
end
