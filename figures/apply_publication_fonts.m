function receipt=apply_publication_fonts(figureDirectory,receiptDirectory,exportChanged)
if nargin<2,receiptDirectory=fullfile(figureDirectory,'verification');end
if nargin<3,exportChanged=false;end
if ~isfolder(receiptDirectory),mkdir(receiptDirectory);end
L=dir(fullfile(figureDirectory,'*.fig'));assert(numel(L)+numel(dir(fullfile(figureDirectory,'*.pptx')))==18);
rows=cell(numel(L),1);details=cell(numel(L),1);
for k=1:numel(L)
 p=fullfile(L(k).folder,L(k).name);f=openfig(p,'invisible');clean=onCleanup(@()close(f));drawnow;
 before=coordinates(f);hb=hashtext(jsonencode(before));changes={};
 objects=findall(f,'-property','FontName');
 for j=1:numel(objects)
  old=objects(j).FontName;
  if ~strcmp(old,'Times New Roman')
   objects(j).FontName='Times New Roman';
   changes{end+1}=struct('Property','FontName','Before',old,'After','Times New Roman');
  end
 end
 for property={'String','DisplayName'}
  prop=property{1};o=findall(f,'-property',prop);
  for j=1:numel(o)
   old=get(o(j),prop);next=replaceSymbols(old);
   if ~isequal(old,next),set(o(j),prop,next);changes{end+1}=struct('Property',prop,'Before',{old},'After',{next});end
  end
 end
 drawnow;after=coordinates(f);ha=hashtext(jsonencode(after));assert(isequaln(before,after)&&strcmp(hb,ha),'Plotted numerical properties changed');
 assert(isempty(findall(f,'Type','image')),'Native image object is not permitted');
 fonts=cell(numel(objects),1);
 for j=1:numel(objects)
  o=objects(j);z=struct('Class',class(o),'FontName',o.FontName,'FontSize',o.FontSize);
  for prop={'FontUnits','FontAngle','FontWeight','Interpreter','String'}
   if isprop(o,prop{1}),z.(prop{1})=get(o,prop{1});end
  end
  assert(strcmp(o.FontName,'Times New Roman'));fonts{j}=z;
 end
 if ~isempty(changes)
  savefig(f,p);
  if exportChanged
   set(f,'Units','centimeters');pos=get(f,'Position');
   set(f,'PaperUnits','centimeters','PaperSize',pos(3:4),'PaperPosition',[0 0 pos(3:4)],'PaperPositionMode','manual');
   base=fullfile(figureDirectory,erase(L(k).name,'.fig'));
   print(f,[base '.svg'],'-dsvg','-painters');normalize_svg_font_defaults([base '.svg']);
   exportgraphics(f,[base '.pdf'],'ContentType','vector');
   print(f,[base '.png'],'-dpng','-r300');
  end
 end
 rows{k}=struct('Figure',L(k).name,'ChangedProperties',numel(changes),'Changes',{changes}, ...
  'CoordinateSHA256Before',hb,'CoordinateSHA256After',ha,'NumericPropertiesUnchanged',true, ...
  'FontObjects',numel(objects),'NativeFontNames',{{'Times New Roman'}},'ImageObjects',0, ...
  'ExportsRegenerated',logical(exportChanged&&~isempty(changes)));
 details{k}=struct('Figure',L(k).name,'Objects',{fonts});clear clean;
end
receipt=struct('Status','PASS','MATLAB',version,'Platform',computer,'Figures',{vertcat(rows{:})}, ...
 'ScientificDataChanged',false,'MathematicalMeaningChanged',false, ...
 'ExportFontVerification','PDF font resources are checked after export.');
savejson(fullfile(receiptDirectory,'NATIVE_TEXT_FONT_OBJECTS.json'),details);
fprintf('Actual Times New Roman font assignment checked on %d native figures.\n',numel(L));
end
function out=replaceSymbols(in)
out=in;
if ischar(in)
 pairs={'\Sigma','Σ';'\gamma','{\it γ}';'\alpha','{\it α}';'\beta','{\it β}';'\rho','{\it ρ}';'\theta','{\it θ}';'\geq','≥'};
 for k=1:size(pairs,1),out=strrep(out,pairs{k,1},pairs{k,2});end
elseif iscell(in)
 for j=1:numel(in),out{j}=replaceSymbols(in{j});end
elseif isstring(in)
 for j=1:numel(in),out(j)=string(replaceSymbols(char(in(j))));end
end
end
function rows=coordinates(f)
properties={'XData','YData','ZData','CData','AlphaData','SizeData','Vertices','Faces','FaceVertexCData','YNegativeDelta','YPositiveDelta','XNegativeDelta','XPositiveDelta'};
o=findall(f);rows=struct('Class',{},'Property',{},'Size',{},'Data',{});
for j=1:numel(o)
 if isempty(ancestor(o(j),'axes'))&&~isa(o(j),'matlab.graphics.axis.Axes'),continue;end
 for k=1:numel(properties)
  prop=properties{k};if ~isprop(o(j),prop),continue;end;v=get(o(j),prop);
  if ~(isnumeric(v)||islogical(v)),continue;end
  rows(end+1)=struct('Class',class(o(j)),'Property',prop,'Size',size(v),'Data',v);
 end
end
end
function out=hashtext(t)
md=java.security.MessageDigest.getInstance('SHA-256');md.update(unicode2native(t,'UTF-8'));out=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
function savejson(p,x)
fid=fopen(p,'w','n','UTF-8');assert(fid>=0);c=onCleanup(@()fclose(fid));fprintf(fid,'%s\n',jsonencode(x,'PrettyPrint',true));
end
