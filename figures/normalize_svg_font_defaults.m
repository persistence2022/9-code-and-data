function changed=normalize_svg_font_defaults(svgPath)
fid=fopen(svgPath,'r','n','UTF-8');assert(fid>=0);s=fscanf(fid,'%c');fclose(fid);
next=strrep(s,'font-family:''Dialog''','font-family:''Times New Roman''');
changed=~strcmp(s,next);
if changed
 fid=fopen(svgPath,'w','n','UTF-8');assert(fid>=0);fprintf(fid,'%s',next);fclose(fid);
end
end
