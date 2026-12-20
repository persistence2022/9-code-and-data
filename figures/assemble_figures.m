function result=assemble_figures(project)
root=fileparts(mfilename('fullpath'));mapping=jsondecode(fileread(fullfile(root,'FIGURE_DATA_MAPPING.json')));out=fullfile(project,'publication_figures');mkdir(out);
for k=1:numel(mapping)
 [~,~,ext]=fileparts(mapping(k).RelativeSource);
 if strcmpi(ext,'.pptx')
  for suffix={'.pptx','.pdf','.emf','.svg'}
   copyfile(fullfile(root,'Figures',[mapping(k).Name suffix{1}]),fullfile(out,[mapping(k).Name suffix{1}]));
  end
 else
  copyfile(fullfile(project,'analysis',mapping(k).RelativeSource),fullfile(out,[mapping(k).Name '.fig']));
 end
end
format_figure_text(out);format_figure_symbols(out);apply_publication_fonts(out);
L=dir(fullfile(out,'*.fig'));
refine_native(out,out);
compact_native(out,out);
apply_visual_system(out,out);
normalize_scientific_symbols(out,out);
format_derived_display_precision(out,fullfile(root,'Data'),out,false);
publication_panels(out,out,fullfile(root,'Data'),"*","all");
result=struct('Figures',numel(mapping),'MATLABFigures',numel(L),'PowerPointFigures',1,'Directory',out,'MATLAB',version);
end
