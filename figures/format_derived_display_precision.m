function receipt=format_derived_display_precision(figureDirectory,dataDirectory,receiptDirectory,exportRenderings)
if nargin<3,receiptDirectory=fullfile(figureDirectory,'verification');end
if nargin<4,exportRenderings=true;end
if ~isfolder(receiptDirectory),mkdir(receiptDirectory);end
decision=readtable(fullfile(dataDirectory,'Fig_02','panels_c_d_decision.csv'));
projection=readtable(fullfile(dataDirectory,'Fig_03','panel_b_projection.csv'));
design=[projection.X1 projection.X2];direction=design\projection.ProjectedValue;
assert(abs(norm(direction)-1)<1e-12);
assert(max(abs(design*direction-projection.ProjectedValue))<1e-12);
thetaDegrees=atan2d(direction(2),direction(1));
heat=readtable(fullfile(dataDirectory,'Fig_S05','FigS03_All_source_certificates_data.csv'),TextType='string');
datasets=["historical","external","simulation","external_new_dtu"];counts=[4 8 16 32];
files=dir(fullfile(figureDirectory,'*.fig'));rows=cell(numel(files),1);
for k=1:numel(files)
 name=files(k).name;path=fullfile(files(k).folder,name);
 f=openfig(path,'invisible');guard=onCleanup(@()close(f));drawnow;
 before=dataArrays(f);beforeStyle=scientificStyles(f);changes={};
 objects=findall(f,'Type','text');
 for j=1:numel(objects)
  obj=objects(j);old=obj.String;if ~ischar(old),continue;end
  new=old;source='';ax=ancestor(obj,'axes');panel='';
  if ~isempty(ax),panel=char(string(ax.Title.String));end
  if strcmp(name,'Fig_02.fig')&&strcmp(panel,'(d)')&&~isempty(regexp(old,'^\d+\.\d+\s*%$','once'))
   index=find(decision.Exponent==obj.Position(1));assert(isscalar(index));
   new=sprintf('%.4f %%',decision.LowerBoundPercent(index));source='Fig_02/panels_c_d_decision.csv:LowerBoundPercent';
  elseif strcmp(name,'Fig_03.fig')&&strcmp(panel,'(b)')&&contains(old,'degrees')&&contains(old,'=')
   new=sprintf('{\\it \\theta} = %.4f degrees',thetaDegrees);source='Fig_03/panel_b_projection.csv:least squares recovery of generating unit direction';
  elseif strcmp(name,'Fig_S05.fig')&&~isempty(regexp(old,'^\d+(\.\d+)?$','once'))&&strcmp(obj.Units,'data')
   p=obj.Position;column=round(p(1));row=round(p(2));
   if column>=1&&column<=4&&row>=1&&row<=6&&max(abs(p(1:2)-[column row]))<1e-10
    panelIndex=find(strcmp(panel,{'(a)','(b)','(c)','(d)'}));assert(isscalar(panelIndex));
    index=find(heat.Dataset==datasets(panelIndex)&heat.MethodExponentRow==row&heat.K==counts(column));assert(isscalar(index));
    new=sprintf('%.4f',heat.JointPassPercent(index));source=sprintf('Fig_S05/FigS03_All_source_certificates_data.csv:row %d',index);
   end
  end
  if ~strcmp(old,new)
   obj.String=new;changes{end+1}=struct('Panel',panel,'Before',old,'After',new,'Source',source);
  end
 end
 drawnow;after=dataArrays(f);afterStyle=scientificStyles(f);
 assert(isequaln(before,after),'Scientific arrays changed in %s',name);
 assert(isequaln(beforeStyle,afterStyle),'Scientific visual encoding changed in %s',name);
 assert(isempty(findall(f,'Type','image')),'Unexpected raster image object in %s',name);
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
 rows{k}=struct('Figure',name,'Changes',{changes},'AllNumericalArraysUnchanged',true,...
  'ColorsLineWidthsLineStylesMarkersUnchanged',true,'DataSHA256Before',hashtext(jsonencode(before)),...
  'DataSHA256After',hashtext(jsonencode(after)),'RasterImageObjects',0);
 fprintf('Derived display precision %s (%d labels)\n',name,numel(changes));clear guard;
end
receipt=struct('Status','PASS','MATLAB',version,'Platform',computer,'Figures',{rows},...
 'ProjectionAngleDegrees',thetaDegrees,'RecoveredUnitDirection',direction,...
 'MaximumProjectionResidual',max(abs(design*direction-projection.ProjectedValue)),...
 'ScientificDataChanged',false,'ScientificAlgorithmsChanged',false);
end

function values=dataArrays(f)
properties={'XData','YData','ZData','CData','AlphaData','SizeData','Vertices','Faces','FaceVertexCData',...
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
