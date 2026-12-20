function receipt = format_figure_text(figureDirectory)
code=fileparts(mfilename('fullpath'));if nargin<1,figureDirectory=fullfile(code,'Figures');end;figdir=figureDirectory;
pairs={'{\it C}_{b,c,m}(\alpha,\beta)','{\it C}_{w,m}(\alpha,\beta)';
'{\it R}_{b,c}: ordered indices','{\it R}_w: ordered indices';
'{\it C}_{b,m}({\it a}_k)','{\it C}_{w,m}({\it a}_k)';
'{\it r}_{b,k}: ordered scalars','{\it R}_{w,k}: ordered scalars';
'\Sigma_b {\it C}_{b,m} + RF_m({\it r}_1 || ... || {\it r}_B)','\Sigma_w {\it C}_{w,m}({\it v}) + {\it J}_m({\it r}_1 || ... || {\it r}_W)';
'{\it J}_m({\it sX})=|{\it s}|^m {\it J}_m({\it X})','{\it J}_m({\it sx})=|{\it s}|^m {\it J}_m({\it x})';
'{\it J}_m({\it v}), [{\it L}_m,{\it U}_m]','{\it J}_m({\it Xv}), [{\it L}_m,{\it U}_m]';
'W_1','{\it X}^{(1)}';
'W_2','{\it X}^{(2)}';
'W_3','{\it X}^{(3)}';
'{\it x}_1','{\it X}_{i,1}';
'{\it x}_2','{\it X}_{i,2}';
'W = 128','{\it n}_{\rm w} = 128';
'W = 512','{\it n}_{\rm w} = 512';
'W = 2048','{\it n}_{\rm w} = 2048';
'All-pair events','All pair events';
'Fixed-anchor state','Fixed anchor state';
'Scale covariance / round-trip','Scale covariance / round trip';
'Shared paired-point pool','Shared paired point pool';
'Source-matched evaluation','Source matched evaluation';
'A: lines; B: markers','A: lines. B: markers';
'Unavoidable worst-case regret (%)','Unavoidable worst case regret (%)';
'a  Two full-rank loading histories','a  Two full rank loading histories';
'b  Identical whole-record information','b  Identical whole record information';
'Sum = 398.3; pair sum = 398.3','Sum = 398.3. pair sum = 398.3';
'Local-cone bytes / raw bytes','Local cone bytes / raw bytes';
'Local-cone query time / raw time','Local cone query time / raw time';
'Solid: local cone; dashed: Cartesian','Solid: local cone. dashed: Cartesian';
'warm-up + 5 paired repeats','warm up + 5 paired repeats';
'Tower-base moment (MN m)','Tower base moment (MN m)';
'Median build and write-check time (s)','Median build and write check time (s)';
'Worst future-direction error','Worst future direction error';
'Original-grid certificate (%)','Original grid certificate (%)';
'b  Eight-phase sensitivity, m = 5','b  Eight phase sensitivity, m = 5';
'Direction-independent bound','Direction independent bound';
'Relative scale-restoration error','Relative scale restoration error';
'Anchor: 0; uniform: 39','Anchor: 0. uniform: 39';
'Interval-rule regret (%)','Interval rule regret (%)';
'Point-rule regret (%)','Point rule regret (%)';
'Small symbols: groups; filled diamonds: means','Small symbols: groups. filled diamonds: means';
'Within-group point-service pass (%)','Within group point service pass (%)';
'c  Parent-level conjunction','c  Conjunction across each parent';
'd  Short-segment metadata cost','d  Metadata cost in short segments';
'Local-cone / raw query time','Local cone / raw query time';
'Shared-point reset','Shared point reset';
'Original-pair trace, high precision','Original pair trace, high precision';
'Relative error against high-precision raw RF','Relative error against high precision raw RF';
'Shared-endpoint worst error (%)','Shared endpoint worst error (%)';
'd  Fixed-direction decisions at {\it n}_{\rm w} = 512','d  Fixed direction decisions at {\it n}_{\rm w} = 512';
'\Sigma_w {\it C}_{w,m}({\it v}) + {\it J}_m({\it r}_1 || ... || {\it r}_W)','\Sigma_w {\it C}_{w,m}({\it v}) + {\it J}_m({\it r}_1 || ... || {\it r}_{N_{\rm b}})';
'Solid: local cone. dashed: Cartesian','Solid: local cone. Dashed: Cartesian';
'Sum = 398.3. pair sum = 398.3','Sum = 398.3. Pair sum = 398.3';
'Anchor: 0. uniform: 39','Anchor: 0. Uniform: 39';
'Small symbols: groups. filled diamonds: means','Small symbols: groups. Filled diamonds: means';
'{\it r}_{N_{\rm b}}','{\it r}_{{\it N}_{\rm b}}';
'Absolute cost discrepancy / characteristic cost','Absolute discrepancy / characteristic cost';
'Absolute discrepancy / characteristic cost','Absolute error / characteristic cost';
'{\it n}_{\rm w} = 128','{\it W} = 128';
'{\it n}_{\rm w} = 512','{\it W} = 512';
'{\it n}_{\rm w} = 2048','{\it W} = 2048'};M=struct('Before',pairs(:,1),'After',pairs(:,2));L=dir(fullfile(figdir,'*.fig'));R=cell(numel(L),1);total=0;
for k=1:numel(L)
 base=fullfile(L(k).folder,erase(L(k).name,'.fig'));f=openfig([base '.fig'],'invisible');clean=onCleanup(@()close(f));drawnow;
 [before,hb]=numericData(f);fb=fonts(f);ub=get(f,'Units');pb=get(f,'Position');assert(isempty(findall(f,'Type','image')));
 changes=struct('Property',{},'Before',{},'After',{});
 for property={'String','DisplayName'},prop=property{1};objects=findall(f,'-property',prop);
  for j=1:numel(objects)
   old=get(objects(j),prop);v=replaceText(old,M);
   if ~isequal(old,v),set(objects(j),prop,v);changes(end+1)=struct('Property',prop,'Before',{old},'After',{v});end
  end
 end
 drawnow;[after,ha]=numericData(f);assert(isequaln(before,after)&&strcmp(hb,ha),'Numeric data changed');assert(isequal(fb,fonts(f)),'Fonts changed');assert(isequal(pb,get(f,'Position'))&&strcmp(ub,get(f,'Units')),'Canvas changed');
 set(f,'Units','centimeters');dim=get(f,'Position');set(f,'Units',ub);
 if ~isempty(changes)
  savefig(f,[base '.fig']);set(f,'PaperUnits','centimeters','PaperSize',dim(3:4),'PaperPosition',[0 0 dim(3:4)],'PaperPositionMode','manual');
  print(f,[base '.svg'],'-dsvg','-painters');exportgraphics(f,[base '.pdf'],'ContentType','vector');print(f,[base '.png'],'-dpng','-r300');
 end
 R{k}=struct('Figure',L(k).name,'Changes',changes,'ChangedProperties',numel(changes),'NumericalDataSHA256Before',hb,'NumericalDataSHA256After',ha,'NumericalDataExactEquality',true,'FontsUnchanged',true,'NativeCanvasMillimetres',10*dim(3:4),'ImageObjects',0);
 total=total+numel(changes);clear clean;
end
receipt=struct('Status','PASS','MATLAB',version,'Platform',computer,'ChangedProperties',total,'Figures',{vertcat(R{:})},'OriginalFilesModified',false);
fprintf('Native figures PASS: %d changes across %d figures\n',total,numel(L));
end
function out=replaceText(in,M)
out=in;if ischar(in)
 for z=1:numel(M),out=strrep(out,M(z).Before,M(z).After);end
elseif iscell(in),for z=1:numel(in),out{z}=replaceText(in{z},M);end
elseif isstring(in),for z=1:numel(in),out(z)=string(replaceText(char(in(z)),M));end
end
end
function [rows,h]=numericData(f)
props={'XData','YData','ZData','CData','AlphaData','SizeData','Vertices','Faces','FaceVertexCData','FaceColor','EdgeColor','Color','MarkerFaceColor','MarkerEdgeColor'};
objects=findall(f);rows=struct('Class',{},'Property',{},'ValueClass',{},'Size',{},'SHA256',{});
for j=1:numel(objects)
 o=objects(j);if isempty(ancestor(o,'axes')),continue;end
 for k=1:numel(props)
  if ~isprop(o,props{k}),continue;end
  v=get(o,props{k});if ~(isnumeric(v)||islogical(v)),continue;end
  if islogical(v),bytes=uint8(v(:));else,bytes=typecast(full(v(:)),'uint8');end
  rows(end+1)=struct('Class',class(o),'Property',props{k},'ValueClass',class(v),'Size',size(v),'SHA256',hashbytes(bytes));
 end
end
h=hashbytes(unicode2native(jsonencode(rows),'UTF-8'));
end
function out=fonts(f)
o=findall(f,'-property','FontName');out=cell(numel(o),1);
for k=1:numel(o),sz=NaN;if isprop(o(k),'FontSize'),sz=get(o(k),'FontSize');end;out{k}=sprintf('%s|%s|%.17g',class(o(k)),get(o(k),'FontName'),sz);end
out=sort(out);
end
function h=hashfile(p)
fid=fopen(p,'rb');assert(fid>=0);c=onCleanup(@()fclose(fid));h=hashbytes(fread(fid,inf,'*uint8'));
end
function h=hashbytes(b)
md=java.security.MessageDigest.getInstance('SHA-256');if ~isempty(b),md.update(uint8(b));end
h=lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
function savejson(p,x)
fid=fopen(p,'w','n','UTF-8');assert(fid>=0);c=onCleanup(@()fclose(fid));fprintf(fid,'%s\n',jsonencode(x,'PrettyPrint',true));
end
