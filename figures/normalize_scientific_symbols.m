function receipt=normalize_scientific_symbols(figureDirectory,receiptDirectory,exportRenderings)
if nargin<2,receiptDirectory=fullfile(figureDirectory,'verification');end
if nargin<3,exportRenderings=true;end
if ~isfolder(receiptDirectory),mkdir(receiptDirectory);end
files=dir(fullfile(figureDirectory,'*.fig'));rows=cell(numel(files),1);
for k=1:numel(files)
 name=files(k).name;path=fullfile(files(k).folder,name);
 f=openfig(path,'invisible');guard=onCleanup(@()close(f));drawnow;
 before=dataArrays(f);beforeStyle=scientificStyles(f);changes={};
 for property={'String','DisplayName','XTickLabel','YTickLabel','ZTickLabel'}
  prop=property{1};objects=findall(f,'-property',prop);
  for j=1:numel(objects)
   old=get(objects(j),prop);new=normalizeText(old,name);
   if ~isequal(old,new)
    set(objects(j),prop,new);panel='';ax=ancestor(objects(j),'axes');
    if ~isempty(ax),panel=char(string(ax.Title.String));end
    changes{end+1}=struct('Class',class(objects(j)),'Panel',panel,'Property',prop,'Before',{old},'After',{new});
   end
  end
 end
 drawnow;after=dataArrays(f);afterStyle=scientificStyles(f);
 assert(isequaln(before,after),'Scientific arrays changed in %s',name);
 assert(isequaln(beforeStyle,afterStyle),'Colors, line styles or widths changed in %s',name);
 assert(isempty(findall(f,'Type','image')),'Unexpected raster image object in %s',name);
 for prop={'String','DisplayName','XTickLabel','YTickLabel','ZTickLabel'}
  objects=findall(f,'-property',prop{1});
  for j=1:numel(objects),assert(~any(contains(string(get(objects(j),prop{1})),'\\')),'Doubled TeX escape in %s',name);end
 end
 savefig(f,path);stem=fullfile(figureDirectory,erase(name,'.fig'));
 if exportRenderings
  set(f,'Units','centimeters');canvas=f.Position(3:4);
  set(f,'PaperUnits','centimeters','PaperSize',canvas,'PaperPosition',[0 0 canvas],'PaperPositionMode','manual');
  print(f,[stem '.svg'],'-dsvg','-painters');
  svg=fileread([stem '.svg']);svg=strrep(svg,'font-family:''Dialog''','font-family:''Times New Roman''');
  h=fopen([stem '.svg'],'w','n','UTF-8');fprintf(h,'%s',svg);fclose(h);
  print(f,[stem '.emf'],'-dmeta','-painters');
  exportgraphics(f,[stem '.pdf'],'ContentType','vector','BackgroundColor','white');
  print(f,[stem '.png'],'-dpng','-r180');
 end
 rows{k}=struct('Figure',name,'Changes',{changes},'AllNumericalArraysUnchanged',true, ...
  'ColorsLineWidthsLineStylesMarkersUnchanged',true,'DataSHA256Before',hashtext(jsonencode(before)), ...
  'DataSHA256After',hashtext(jsonencode(after)),'RasterImageObjects',0);
 fprintf('Scientific symbols %s (%d properties)\n',name,numel(changes));clear guard;
end
receipt=struct('Status','PASS','MATLAB',version,'Platform',computer,'Figures',{rows}, ...
 'ScientificDataChanged',false,'ScientificAlgorithmsChanged',false);
end

function out=normalizeText(in,name)
out=in;
if ischar(in)
 out=regexprep(out,'(?<=[0-9])%',' %');
 if strcmp(name,'Fig_02.fig')
  if strcmp(out,'A'),out='{\bf\it A}';elseif strcmp(out,'B'),out='{\bf\it B}';end
  if startsWith(out,'A:')||startsWith(out,'A,'),out=['{\bf\it A}' out(2:end)];end
  if startsWith(out,'B:')||startsWith(out,'B,'),out=['{\bf\it B}' out(2:end)];end
  out=strrep(out,': x_',': {\it x}_');
  out=strrep(out,'{\it q}','{\bf\it q}');
 end
 if strcmp(name,'Fig_07.fig')
  out=strrep(out,'{\it M}_x','{\it M}_{\it x}');
  out=strrep(out,'{\it M}_y','{\it M}_{\it y}');
 end
 if strcmp(name,'Fig_S04.fig')
  out=strrep(out,'Direct root / (||X||_F ||v||_2)', ...
   'Direct root / (||{\bf\it X}||_F ||{\bf\it v}||_2)');
 end
elseif iscell(in)
 for j=1:numel(in),out{j}=normalizeText(in{j},name);end
elseif isstring(in)
 for j=1:numel(in),out(j)=string(normalizeText(char(in(j)),name));end
end
end

function values=dataArrays(f)
properties={'XData','YData','ZData','CData','AlphaData','SizeData','Vertices','Faces','FaceVertexCData', ...
 'YNegativeDelta','YPositiveDelta','XNegativeDelta','XPositiveDelta'};
objects=findall(f);values={};
for j=1:numel(objects)
 if isempty(ancestor(objects(j),'axes'))&&~isa(objects(j),'matlab.graphics.axis.Axes'),continue;end
 for k=1:numel(properties)
  prop=properties{k};if ~isprop(objects(j),prop),continue;end
  v=get(objects(j),prop);if isnumeric(v)||islogical(v),values{end+1}=v;end
 end
end
end

function values=scientificStyles(f)
properties={'LineWidth','LineStyle','Marker','MarkerSize','Color','FaceColor','EdgeColor','MarkerFaceColor','MarkerEdgeColor'};
objects=findall(f);values={};
for j=1:numel(objects)
 if isempty(ancestor(objects(j),'axes'))&&~isa(objects(j),'matlab.graphics.axis.Axes'),continue;end
 if strcmp(objects(j).Type,'text'),continue;end
 for k=1:numel(properties)
  if isprop(objects(j),properties{k}),values{end+1}=get(objects(j),properties{k});end
 end
end
end

function out=hashtext(t)
md=java.security.MessageDigest.getInstance('SHA-256');md.update(unicode2native(t,'UTF-8'));
out=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
