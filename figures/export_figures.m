function result=export_figures(outputDirectory)
root=fileparts(mfilename('fullpath'));
if nargin<1 || isempty(outputDirectory),outputDirectory=fullfile(pwd,'publication_figures');end
if ~isfolder(outputDirectory),mkdir(outputDirectory);end
F=fullfile(root,'Figures');data=fullfile(root,'Data');
if ~isfolder(F)
    src=fileparts(root);collection=fileparts(src);
    F=fullfile(fileparts(collection),'Figures');data=fullfile(src,'Data');
    if ~isfolder(F)
        F={fullfile(collection,'Main_Manuscript'),fullfile(collection,'Supplementary_Information')};
    end
end
if ~iscell(F),F={F};end
assert(isfolder(data),'Figure data directory not found.')
[ok,b]=fileattrib(outputDirectory);assert(ok);
n=0;m=0;
for i=1:numel(F)
 in=F{i};[ok,a]=fileattrib(in);assert(ok,'Native figure directory not found.');
 assert(~strcmpi(a.Name,b.Name),'The output directory must differ from the source directory.');
 L=dir(fullfile(in,'Fig_*.fig'));
 if ~isempty(L),publication_panels(in,outputDirectory,data,"*","all");end
 n=n+numel(L);
 P=dir(fullfile(in,'Fig_01.pptx'));
 for k=1:numel(P)
  rootName=erase(P(k).name,'.pptx');
  for suffix={'.pptx','.pdf','.emf','.svg'}
    name=[rootName suffix{1}];
    copyfile(fullfile(in,name),fullfile(outputDirectory,name));
  end
 end
 m=m+numel(P);
end
assert(n==17&&m==1,'The numbered figure collection is incomplete.');
result=struct('MATLAB',version,'NativeFigures',n+m,'MATLABFigures',n,'PowerPointFigures',m,'OutputDirectory',outputDirectory);
end

