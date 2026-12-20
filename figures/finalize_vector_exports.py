from pathlib import Path
from collections import Counter
import argparse, hashlib, json, struct
from pypdf import PdfReader, PdfWriter, Transformation
import pypdfium2 as pdfium

def sha(data):return hashlib.sha256(data).hexdigest()

def fonts_and_images(resources,fonts,images):
    if not resources:return
    res=resources.get_object()
    for obj in res.get('/XObject',{}).values():
        ob=obj.get_object()
        if ob.get('/Subtype')=='/Image':images.append(str(ob.get('/Name','Image')))
        if ob.get('/Subtype')=='/Form':fonts_and_images(ob.get('/Resources'),fonts,images)
    for obj in res.get('/Font',{}).values():
        ob=obj.get_object();found=False
        for ff in [ob]+[v.get_object() for v in ob.get('/DescendantFonts',[])]:
            desc=ff.get('/FontDescriptor')
            if desc:
                dd=desc.get_object();found=found or any(k in dd for k in ['/FontFile','/FontFile2','/FontFile3'])
        fonts.append({'font':str(ob.get('/BaseFont','')),'embedded':found})

def finalize_pdf(path,dim,renderdir):
    before=path.read_bytes();page=PdfReader(path).pages[0]
    original=[float(page.mediabox.width),float(page.mediabox.height)]
    target=[v*72/25.4 for v in dim]
    assert all(original[i]<=target[i]+.01 for i in [0,1]),(path,original,target)
    dx,dy=[(target[i]-original[i])/2 for i in [0,1]]
    old_text=page.extract_text()
    if abs(dx)>.001 or abs(dy)>.001:
        writer=PdfWriter();writer.add_blank_page(*target).merge_transformed_page(page,Transformation().translate(dx,dy))
        writer.add_metadata({'/Creator':'MATLAB R2024b vector graphics with unscaled canvas centering'})
        with path.open('wb') as f:writer.write(f)
    page=PdfReader(path).pages[0];fonts=[];images=[]
    fonts_and_images(page.get('/Resources'),fonts,images)
    assert old_text==page.extract_text()
    assert not images and fonts and all(x['embedded'] for x in fonts),(path,fonts,images)
    pdf=pdfium.PdfDocument(path)
    try:pdf[0].render(scale=2.5).to_pil().convert('RGB').save(renderdir/(path.stem+'.png'))
    finally:pdf.close()
    return {'original_points':original,'final_points':[float(page.mediabox.width),float(page.mediabox.height)],'translation_points':[dx,dy],'content_scaled':False,'text_unchanged':True,'fonts':fonts,'images':images,'sha256':sha(path.read_bytes()),'before_sha256':sha(before)}

def finalize_emf(path,dim,backupdir):
    raw=path.read_bytes();header_size=struct.unpack_from('<I',raw,4)[0]
    assert struct.unpack_from('<I',raw,0)[0]==1 and header_size>=88
    bounds=struct.unpack_from('<4i',raw,8)
    oldframe=struct.unpack_from('<4i',raw,24)
    olddevice=struct.unpack_from('<4i',raw,72)
    new=bytearray(raw)
    struct.pack_into('<4i',new,24,0,0,round(dim[0]*100),round(dim[1]*100))
    device_pixels=olddevice[:2]
    device_mm=[round(v*25.4/96) for v in device_pixels]
    struct.pack_into('<2i',new,80,*device_mm)
    if header_size>=108:struct.pack_into('<2i',new,100,*[round(v*25.4/96*1000) for v in device_pixels])
    assert bytes(new[header_size:])==raw[header_size:]
    pos=0;types=Counter();bitmap_payloads=[];pattern_brushes=[]
    while pos+8<=len(new):
        kind,size=struct.unpack_from('<II',new,pos)
        assert size>=8 and pos+size<=len(new),(path,pos,kind,size)
        types[kind]+=1
        if kind==76 and size>=100:
            bmi,nbmi,bits,nbits=struct.unpack_from('<4I',new,pos+84)
            if nbmi or nbits:bitmap_payloads.append({'record':kind,'bytes':nbits})
        elif kind in [93,94]:
            offbmi,cbmi,offbits,cbbits=struct.unpack_from('<4I',new,pos+16)
            width,height=struct.unpack_from('<2i',new,pos+offbmi+4)
            pattern_brushes.append({'record':kind,'width':width,'height':height,'pattern_bytes':cbbits})
            assert width<=8 and height<=8,(path,width,height)
        elif kind in [77,78,79,80,81,114,116]:bitmap_payloads.append({'record':kind,'record_bytes':size})
        pos+=size
        if kind==14:break
    assert pos==len(new) and not bitmap_payloads
    if not (backupdir/path.name).exists():(backupdir/path.name).write_bytes(raw)
    path.write_bytes(new)
    return {'old_frame_0_01_mm':list(oldframe),'frame_0_01_mm':list(struct.unpack_from('<4i',new,24)),'bounds':list(bounds),'old_device':list(olddevice),'device':list(struct.unpack_from('<4i',new,72)),'drawing_records_sha256':sha(raw[header_size:]),'drawing_records_byte_identical':True,'record_count':sum(types.values()),'bitmap_payloads':bitmap_payloads,'native_dither_brushes':pattern_brushes,'sha256':sha(new),'before_sha256':sha(raw)}

def main():
    a=argparse.ArgumentParser()
    a.add_argument('--figures',type=Path,required=True)
    a.add_argument('--canvas',type=Path,required=True)
    a.add_argument('--review',type=Path,required=True)
    a.add_argument('--only',nargs='*')
    args=a.parse_args()
    args.review.mkdir(parents=True,exist_ok=True)
    renders=args.review/'pdf_renders';renders.mkdir(exist_ok=True)
    backup=args.review/'original_emf_headers';backup.mkdir(exist_ok=True)
    canvas=json.loads(args.canvas.read_text(encoding='utf-8'))
    ids=args.only or [p.stem for p in sorted(args.figures.glob('*.pdf')) if p.stem!='Fig_01']
    records=[]
    receipt=args.review/'VECTOR_EXPORT_FINALIZATION.json'
    if args.only and receipt.exists():
        for item in json.loads(receipt.read_text(encoding='utf-8')).get('figures',[]):
            if item['figure'] in ids:continue
            ident=item['figure']
            assert item['pdf']['sha256']==sha((args.figures/(ident+'.pdf')).read_bytes()),('stale PDF receipt',ident)
            assert item['emf']['sha256']==sha((args.figures/(ident+'.emf')).read_bytes()),('stale EMF receipt',ident)
            records.append(item)
    for ident in ids:
        dim=canvas[ident]
        records.append({'figure':ident,'canvas_mm':dim,'pdf':finalize_pdf(args.figures/(ident+'.pdf'),dim,renders),'emf':finalize_emf(args.figures/(ident+'.emf'),dim,backup)})
        print('Finalized',ident)
    records.sort(key=lambda x:x['figure'])
    receipt.write_text(json.dumps({'status':'PASS','figures':records},indent=2),encoding='utf-8')
    print('PASS',len(records),'vector figure exports. GDI renders are verified separately.')

if __name__=='__main__':main()
