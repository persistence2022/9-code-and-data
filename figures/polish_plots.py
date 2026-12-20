





from pathlib import Path
import csv
import hashlib
import re
import sys
import string
import numpy as np
import pymupdf as fitz




KEYS = {
 "02":[(69,34,214,79),(696,177,785,248),(98,327,184,347),(120,521,200,541)],
 "03":[(479,33,599,52),(698,207,800,262),(518,342,764,365)],
 "04":[(132,32,320,70),(494,32,586,106),(75,341,245,394),(473,341,539,393)],
 "05":[(67,34,232,106),(471,34,635,106),(66,395,201,449),(471,326,565,380)],
 "06":[(261,34,379,106),(674,34,791,106),(123,326,326,349),(700,487,796,544)],
 "07":[(179,202,378,224),(590,202,781,224),(70,442,210,498),(559,306,695,358),
       (116,575,336,596),(516,575,740,596)],
 "08":[(74,35,221,104),(471,34,635,74),(297,414,378,468),(612,349,734,401)],
 "09":[(72,219,202,258),(720,34,794,71),(72,345,157,418),(699,346,786,453)],
 "10":[(161,30,301,85),(468,32,602,85),(110,531,351,569),(675,476,788,553)],
 "11":[(76,233,152,269),(282,182,359,269),(632,34,789,109),(224,351,386,423),(472,422,656,476)],
 "12":[(719,35,798,86),(213,345,395,385),(567,361,800,388)],
 "S01":[(261,181,382,235),(677,32,790,88),(677,318,791,376)],
 "S02":[(65,327,222,401),(708,325,790,384)],
 "S03":[(77,35,252,92),(513,231,759,255),(76,483,209,555),(671,513,795,555)],
 "S04":[(274,34,382,72),(686,218,791,258),(84,515,365,557),(658,352,791,408)],
 "S05":[],
 "S06":[(474,34,590,104),(260,329,382,398),(667,510,794,551)]
}
GRID=b'0.8824 0.9098 0.9255 RG'
GROUP=re.compile(rb'(?m)^q\n(?:(?!^(?:q|Q)$)[^\n]*\n)*?Q\n')
ORIGIN=re.compile(rb'^q\n1 0\.0 0\.0 1 ([\d.]+) ([\d.]+) cm\n0\.0 0\.0 (\d+) (\d+) re\nW\nn\n')
LETTER=re.compile(rb'(/F\d+ 14\.667 Tf\nq\n0\.1412 0\.2157 0\.2745 rg\n6 0 0 6 )([\d.]+)( [\d.]+ cm\nBT\n)')
def shift(group, dx, dy):
    return b'q\n'+('1 0 0 1 %.9f %.9f cm\n'%(8*dx,8*dy)).encode()+group[2:]
def ordered_six(c):


    groups=list(GROUP.finditer(c))
    ix=[i for i,h in enumerate(groups) if b'BT\n' in h[0] and
        b'6 0 0 6 ' in h[0] and re.search(rb'6 0 0 6 [\d.]+ 345\.01\d+ cm',h[0])]
    assert len(ix)==2,ix
    changes={}
    for j in ix:
        for offset in (0,3):
            assert b'BT\n' in groups[j+offset][0]
            assert b'BT\n' not in groups[j+offset+1][0]+groups[j+offset+2][0]
            color=b'0 0.6 0.5333 RG' if not offset else b'0.4078 0.4588 0.5098 RG'
            assert color in groups[j+offset+1][0]
            for k in range(3):
                g=groups[j+offset+k]
                changes[g.start()]=shift(g[0],0,(1 if not offset else -1)*10.963415)
    return GROUP.sub(lambda m:changes.get(m.start(),m[0]),c)

def ink(p):
    pix=p.get_pixmap(matrix=fitz.Matrix(4,4),colorspace=fitz.csGRAY)
    y,x=np.where(np.frombuffer(pix.samples,dtype='u1').reshape(pix.height,pix.width)<215)
    return np.array([min(x),min(y),max(x)+1,max(y)+1])/4

def all_text(page):
    return ''.join(sorted(c for c in page.get_text() if not c.isspace()))

def review(src,dst,proof,k):
    name='Fig_'+k+'.pdf'
    with fitz.open(src/name) as doc:
        assert doc.page_count==1
        p=doc[0]
        assert len(p.get_contents())==1
        orig=p.read_contents()
        x,y,w,h=map(float,ORIGIN.match(orig).groups())
        y=p.rect.height-y-h
        n=6 if k=='07' else 4
        assert len(LETTER.findall(orig))==n
        original_text=all_text(p)
        start=ink(p)
        old_width=p.rect.width
        old_height=p.rect.height
        orig_draws=p.get_drawings()


        protected=[]
        for u,v,r,t in KEYS[k]:
            protected.append('%.4f %.4f %.4f %.4f re\n'%(
                (u/1.6-x)*8,(v/1.6-y)*8,(r-u)*5,(t-v)*5))
        keep='-100 -100 5000 6000 re\n'+''.join(protected)+'W* n\n'
        stream=ordered_six(orig) if k=='06' else orig
        if k=='12':


            stream=LETTER.sub(lambda m:m[1]+('%.6f'%(float(m[2])+8*16.5)).encode()+m[3],stream,count=1)
        n_grid=stream.count(GRID)
        stream=GROUP.sub(lambda m:b'q\n'+keep.encode()+m[0][2:] if GRID in m[0] else m[0],stream)
        assert stream.count(b'W* n\n')==n_grid


        dx=(old_width-start[0]-start[2])/2
        dy=5.-start[1]
        height=round(start[3]-start[1]+10,3)
        p.set_mediabox(fitz.Rect(0,0,old_width,height))
        stream=b'q\n'+('1 0 0 1 %.8f %.8f cm\n'%(dx,height-old_height-dy)).encode()+stream+b'\nQ\n'
        doc.update_stream(p.get_contents()[0],stream)
        meta=doc.metadata
        meta.update(title='',subject='',keywords='',author='',creator='MATLAB vector graphics',producer='PyMuPDF')
        doc.set_metadata(meta)
        data=doc.tobytes(garbage=4,deflate=True,no_new_id=True)
    with fitz.open(stream=data,filetype='pdf') as final:
        q=final[0]
        assert all_text(q)==original_text,(name,len(all_text(q)),len(original_text))
        assert not q.get_images()
        assert all(final.extract_font(o[0])[3] for o in q.get_fonts())
        labels=[word[4] for word in q.get_text('words') if re.fullmatch(r'\([a-f]\)',word[4])]
        assert labels==['('+a+')' for a in string.ascii_lowercase[:n]]
        boxes=ink(q)
        assert min(boxes[0],old_width-boxes[2],boxes[1],height-boxes[3])>=4.5
        paths=q.get_drawings()
        assert len(paths)==len(orig_draws),(name,len(paths),len(orig_draws))
        moved=0
        for a,b in zip(orig_draws,paths):
            for prop in ['color','fill','width','dashes','type','closePath']:
                assert a[prop]==b[prop],(name,prop)
            assert len(a['items'])==len(b['items'])
            actual=np.array(b['rect'])-np.array(a['rect'])
            if not np.allclose(actual,[dx,dy,dx,dy],rtol=0,atol=.002):
                assert k=='06' and np.allclose(np.abs(actual-[dx,dy,dx,dy]),[0,10.963415,0,10.963415],rtol=0,atol=.002)
                moved+=1
        if proof:
            q.get_pixmap(matrix=fitz.Matrix(1.6,1.6)).save(str(proof/(Path(name).stem+'.png')))
        (dst/name).write_bytes(data)
        return dict(file=name,panels=n,grid_lines=n_grid,protected_regions=len(protected),
                    reordered_legend_paths=moved,vector_paths=len(paths),width_pt=round(old_width,3),
                    height_pt=height,sha256=hashlib.sha256(data).hexdigest())

if __name__=='__main__':
    src,dst=map(Path,sys.argv[1:3])
    proof=Path(sys.argv[3]) if len(sys.argv)>3 else None
    assert src.resolve()!=dst.resolve()
    dst.mkdir(exist_ok=True,parents=True)
    if proof: proof.mkdir(exist_ok=True,parents=True)
    rows=[]
    for k in KEYS:
        item=review(src,dst,proof,k)
        rows.append(item)
        print(item['file'],item['vector_paths'],item['height_pt'],flush=True)
    if proof:
        with (proof/'layout_checks.csv').open('w',encoding='utf-8',newline='') as f:
            w=csv.DictWriter(f,fieldnames=rows[0].keys())
            w.writeheader()
            w.writerows(rows)

