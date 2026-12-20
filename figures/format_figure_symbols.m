function receipt=format_figure_symbols(figureDirectory,receiptDirectory)
if nargin<2,receiptDirectory=fullfile(figureDirectory,'verification');end
if ~isfolder(receiptDirectory),mkdir(receiptDirectory);end
L=dir(fullfile(figureDirectory,'*.fig'));assert(numel(L)+numel(dir(fullfile(figureDirectory,'*.pptx')))==18);rows=cell(numel(L),1);dump=cell(numel(L),1);
for k=1:numel(L)
 p=fullfile(L(k).folder,L(k).name);f=openfig(p,'invisible');cleanup=onCleanup(@()close(f));drawnow;
 before=coordinates(f);hb=hashtext(jsonencode(before));changes={};
 for property={'String','DisplayName'}
  prop=property{1};o=findall(f,'-property',prop);
  for j=1:numel(o)
   old=get(o(j),prop);next=fixText(old,L(k).name);
   if ~isequal(old,next),set(o(j),prop,next);changes{end+1}=struct('Property',prop,'Before',{old},'After',{next});end
  end
 end
 if strcmp(L(k).name,'Fig_09.fig')
  a=findall(f,'Type','axes');a=a(arrayfun(@(x)startsWith(string(x.Title.String),'a '),a));assert(numel(a)==1);
  markers=findall(a,'Type','line','Marker','.');
  for j=1:numel(markers)
   assert(numel(markers(j).XData)==32);
   set(markers(j),'Marker','o','MarkerSize',3,'MarkerFaceColor','white','LineWidth',.7);
   changes{end+1}=struct('Property','Anchor marker appearance','Before','dot 4 pt','After','open circle 3 pt');
  end
 end
 drawnow;after=coordinates(f);ha=hashtext(jsonencode(after));assert(isequaln(before,after)&&strcmp(hb,ha),'Plotted values changed');
 assert(isempty(findall(f,'Type','image')),'Raster object in native figure');
 if ~isempty(changes),savefig(f,p);end
 axes=findall(f,'Type','axes');panels=cell(numel(axes),1);
 for j=1:numel(axes)
  ax=axes(j);panels{j}=struct('Title',{ax.Title.String},'XLabel',{ax.XLabel.String},'YLabel',{ax.YLabel.String},'XScale',ax.XScale,'YScale',ax.YScale,'XLim',ax.XLim,'YLim',ax.YLim,'Objects',{coordinates(ax)});
 end
 strings={};for property={'String','DisplayName'},o=findall(f,'-property',property{1});for j=1:numel(o),strings{end+1}=get(o(j),property{1});end,end
 dump{k}=struct('Figure',L(k).name,'Axes',{panels},'Strings',{strings});
 rows{k}=struct('Figure',L(k).name,'ChangedProperties',numel(changes),'Changes',{changes},'CoordinateSHA256Before',hb,'CoordinateSHA256After',ha,'AllPlottedNumericArraysUnchanged',true,'AxesObjects',numel(axes),'ImageObjects',0);
 clear cleanup;
end
receipt=struct('Status','PASS','MATLAB',version,'Platform',computer,'Figures',{vertcat(rows{:})},'ScientificDataChanged',false,'ScientificAlgorithmsChanged',false);
savejson(fullfile(receiptDirectory,'NATIVE_PANEL_DATA.json'),dump);
fprintf('Reviewed %d editable native figures; coordinates preserved.\n',numel(L));
end
function out=fixText(in,name)
out=in;if ischar(in)
 if strcmp(name,'Fig_04.fig'),out=strrep(out,'N = ','{\it W} = ');end
 if strcmp(name,'Fig_S03.fig'),out=strrep(out,'Mean directional','Median directional');end
 out=strrep(out,'Su{\it m} =','Sum =');out=strrep(out,'su{\it m} =','sum =');
 for token={'m','K'}
  variable=token{1};[starts,ends]=regexp(out,['(?<![A-Za-z])' variable '\s*=\s*']);
  replacement=['{\it ' variable '} = '];
  for j=numel(starts):-1:1,out=[out(1:starts(j)-1) replacement out(ends(j)+1:end)];end
 end
elseif iscell(in),for j=1:numel(in),out{j}=fixText(in{j},name);end
elseif isstring(in),for j=1:numel(in),out(j)=string(fixText(char(in(j)),name));end
end
end
function rows=coordinates(f)
properties={'XData','YData','ZData','CData','AlphaData','SizeData','Vertices','Faces','FaceVertexCData','YNegativeDelta','YPositiveDelta','XNegativeDelta','XPositiveDelta'};
o=findall(f);rows=struct('Class',{},'DisplayName',{},'Property',{},'Size',{},'Data',{});
for j=1:numel(o)
 if isempty(ancestor(o(j),'axes'))&&~isa(o(j),'matlab.graphics.axis.Axes'),continue;end
 for k=1:numel(properties)
  prop=properties{k};if ~isprop(o(j),prop),continue;end;v=get(o(j),prop);if ~(isnumeric(v)||islogical(v)),continue;end
  rows(end+1)=struct('Class',class(o(j)),'DisplayName','','Property',prop,'Size',size(v),'Data',v);
 end
end
end
function out=hashtext(t)
md=java.security.MessageDigest.getInstance('SHA-256');md.update(unicode2native(t,'UTF-8'));out=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
function savejson(p,x)
fid=fopen(p,'w','n','UTF-8');assert(fid>=0);c=onCleanup(@()fclose(fid));fprintf(fid,'%s\n',jsonencode(x,'PrettyPrint',true));
end
