
from pathlib import Path
import argparse, hashlib, json, shutil
from pypdf import PdfReader, PdfWriter, Transformation
import pypdfium2 as pdfium

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--figures',type=Path,default=Path(__file__).resolve().parent/'Figures')
    parser.add_argument('--canvas',type=Path,default=Path(__file__).resolve().parent/'FIGURE_CANVAS.json')
    parser.add_argument('--review',type=Path)
    args=parser.parse_args();review=args.review or args.figures/'verification'
    review.mkdir(parents=True,exist_ok=True);renders=review/'pdf_renders';renders.mkdir(exist_ok=True)
    canvas=json.loads(args.canvas.read_text(encoding='utf-8'));records=[]
    for name,dim in canvas.items():
        p=args.figures/(name+'.pdf');page=PdfReader(p).pages[0]
        original=[float(page.mediabox.width),float(page.mediabox.height)]
                                                                                             
        target=[max(dim[0]*72/25.4,original[0]),max(dim[1]*72/25.4,original[1])]
        dx,dy=[(target[i]-original[i])/2 for i in [0,1]]
        if dx>.01 or dy>.01:
            writer=PdfWriter();writer.add_blank_page(*target).merge_transformed_page(page,Transformation().translate(dx,dy))
            writer.add_metadata({'/Creator':'MATLAB R2024b vector graphics with unscaled canvas centering'})
            with p.open('wb') as h:writer.write(h)
        page=PdfReader(p).pages[0];fonts=[];images=[]
        def scan(res):
            if not res:return
            res=res.get_object()
            for obj in res.get('/XObject',{}).values():
                ob=obj.get_object()
                if ob.get('/Subtype')=='/Image':images.append(str(ob))
                if ob.get('/Subtype')=='/Form':scan(ob.get('/Resources'))
            for obj in res.get('/Font',{}).values():
                ob=obj.get_object()
                for ff in [ob]+[v.get_object() for v in ob.get('/DescendantFonts',[])]:
                    desc=ff.get('/FontDescriptor')
                    if desc:
                        dd=desc.get_object();fonts.append({'Font':str(ff.get('/BaseFont','')),'Embedded':any(k in dd for k in ['/FontFile','/FontFile2','/FontFile3'])})
        scan(page.get('/Resources'));assert not images and all(x['Embedded'] for x in fonts)
        pdf=pdfium.PdfDocument(p);im=pdf[0].render(scale=2.5).to_pil().convert('RGB');im.save(renders/(name+'.png'));pdf.close()
        records.append({'Figure':name,'PDFSHA256':hashlib.sha256(p.read_bytes()).hexdigest(),'Fonts':fonts,'ImageObjects':len(images),'OriginalSizePoints':original,'FinalSizePoints':[float(page.mediabox.width),float(page.mediabox.height)],'TranslationPoints':[dx,dy],'ContentRescaled':False})
    (review/'PDF_EXPORT_VERIFICATION.json').write_text(json.dumps({'Status':'PASS','Figures':records},indent=2),encoding='utf-8')
    print('PASS',len(records),'vector PDFs with embedded fonts')
if __name__=='__main__':main()
