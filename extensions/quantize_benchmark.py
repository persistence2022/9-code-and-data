import io,sys,zipfile,csv,struct,hashlib,statistics,math
from pathlib import Path
import numpy as np
from contextlib import ExitStack
from study_data import Study, arguments
if __name__ == "__main__":
    args = arguments(quant=True)
    src, out, BITS = args.source, args.output, args.bits
else:
    BITS = 14
MAGIC=f"RFQ{BITS}BIT".encode("ascii")
levels=(1<<BITS)-1
def nbytes(n): return (n*2*BITS+7)//8
def pack(q):
    return np.packbits(np.unpackbits(q.view('u1'),axis=1,bitorder='little').reshape(-1,16)[:,:BITS],bitorder='little').tobytes()
def unpack(buf,off,n):
    bits=np.unpackbits(np.frombuffer(buf,dtype='u1',count=nbytes(n),offset=off),bitorder='little',count=2*n*BITS).reshape(-1,BITS)
    bits=np.pad(bits,((0,0),(0,16-BITS)))
    return np.packbits(bits,axis=1,bitorder='little').view('<u2').reshape(n,2)
pre='Code_and_Data/analysis/04_results/formal/'
def rows(z,key):
    with z.open(key) as f:yield from csv.DictReader(io.TextIOWrapper(f,encoding='utf-8-sig'))
def scalar(x):

    x=x[np.r_[True,x[1:]!=x[:-1]]]
    if len(x)<2:return (0.,0.)
    up=x[1:]>x[:-1]
    a=x[np.r_[True,up[1:]!=up[:-1],True]].tolist()
    stack=[]; c3=c5=0.
    for v in a:
        stack.append(v)
        while len(stack)>=4:
            b,c=stack[-3],stack[-2]
            r=abs(b-c)
            if r>abs(stack[-4]-b) or r>abs(c-v):break
            rr=r*r; c3+=rr*r;c5+=rr*rr*r
            del stack[-3:-1]
    for u,v in zip(stack,stack[1:]):
        r=abs(u-v);rr=r*r;c3+=rr*r*.5;c5+=rr*rr*r*.5
    return c3,c5
def costs(x,theta):
    return np.array([scalar(x[:,0]*math.cos(t)+x[:,1]*math.sin(t)) for t in theta]).T
def read(v,lookup):
    key='Code_and_Data/'+v['NumericFile']
    data=lookup.read(key)
    assert hashlib.sha256(data).hexdigest().lower()==v['NumericSHA256'].lower(),key
    if v['SourceFormat']=='original55':
        f=io.BytesIO(data)
        for _ in range(4):f.readline()
        y=np.loadtxt(f,usecols=(0,50,51))
    else:y=np.loadtxt(io.BytesIO(data),skiprows=1,delimiter=',',usecols=(0,1,2))
    dt=np.diff(y[:,0])
    assert len(y)==int(v['Samples']) and np.isfinite(y).all() and dt.min()>0 and dt.max()<3.01*np.median(dt)
    return y
def quantize(y):
    origin=y[0,1:]; scale=max(1.,abs(origin).max());x=(y[:,1:]-origin)/scale

    blob=bytearray(struct.pack('<8sQddddI12x',MAGIC,len(x),*origin,scale,np.median(np.diff(y[:,0])),512))
    for i in range(0,len(x),512):
        a=x[i:i+512];mn=a.min(0);h=(a.max(0)-mn)/levels
        q=np.rint((a-mn)/np.where(h==0.,1.,h)).clip(0,levels).astype('<u2')
        e=a-(mn+q*h)
        eps=np.linalg.norm(e,axis=1).max()
        V=np.linalg.norm(np.diff(e,axis=0),axis=1).sum()+np.linalg.norm(e[0])+np.linalg.norm(e[-1])
        blob.extend(struct.pack('<II6d',52+nbytes(len(a)),len(a),*mn,*h,eps,V))
        blob.extend(pack(q))
        assert np.array_equal(q,unpack(blob,len(blob)-nbytes(len(a)),len(a)))
    assert len(blob)==64+nbytes(len(x))+56*math.ceil(len(x)/512)
    magic,N,_,_,_,_,W=struct.unpack_from('<8sQddddI12x',blob)
    assert magic==MAGIC and N==len(x) and W==512
    off=64; eps=V=0.;decoded=[]
    while off<len(blob):
        size,n,ax,ay,hx,hy,ei,vi=struct.unpack_from('<II6d',blob,off)
        q=unpack(blob,off+56,n)
        decoded.append(q*[hx,hy]+[ax,ay])
        eps=max(eps,ei);V+=vi;off+=4+size
    assert off==len(blob)
    return x,np.vstack(decoded),eps,V,len(blob)
def evaluate(v,lookup,z,metrics):
    rid=v['RecordID']
    x,decoded,eps,V,size=quantize(read(v,lookup))
    source=[i for i in rows(z,pre+'records/'+rid+'/query_metrics.csv') if (i['K'],i['WindowSamples'],i['Method'])==('32','512','anchor_residual')]
    theta=np.array([float(i['Theta']) for i in source if i['Exponent']=='3'])
    jt=np.array([[float(i['TruthJ']) for i in source if i['Exponent']==str(m)] for m in [3,5]])
    assert jt.shape==(2,80) and (jt>0.).all()
    ref=costs(x,theta);qj=costs(decoded,theta)
    discrepancy=np.max(abs(ref-jt)/jt)
    assert discrepancy<1e-7,(rid,discrepancy)
    d=dict(id=rid,dataset=v['Dataset'],N=len(x),anchor_bytes=int(metrics[rid]['Bytes']),bits=BITS,quant_bytes=size,
           raw_bytes=int(metrics[rid]['RawBytes']),max_rel_diff_recount=discrepancy,eps=eps,V=V)
    assert d['raw_bytes']==64+16*len(x)
    d['quant_ratio']=size/d['raw_bytes']
    d['cheaper_or_equal']=int(size<=d['anchor_bytes'])
    for t,m in enumerate([3,5]):
        radius=((2*eps)**(m-1)*V/2.)**(1/m)
        rho=qj[t]**(1/m)
        L=np.maximum(0,rho-radius)**m; U=(rho+radius)**m
        d['miss'+str(m)]=int(np.count_nonzero((L>ref[t])|(U<ref[t])))
        d['csv_miss'+str(m)]=int(np.count_nonzero((L>jt[t])|(U<jt[t])))
        d['point_error'+str(m)]=max(abs(qj[t,:64]/ref[t,:64]-1))
        d['cert_error'+str(m)]=max(((U-L)/(U+L))[:64])
        bounds=np.array([max(0,1-L[i]/np.max(np.delete(U[64:],i-64))) for i in range(64,80)])
        d['regret_bound'+str(m)]=bounds.min()
        d['regret'+str(m)]=1-ref[t,64+bounds.argmin()]/max(ref[t,64:])
    d['joint']=int(all(d['cert_error'+m]<=.05 and d['regret_bound'+m]<=.01 for m in ('3','5')))
    return d
def run():
    with Study(src) as z:
        lookup=z
        metrics={v['RecordID']:v for v in rows(z,pre+'all_metrics.csv') if (v['K'],v['WindowSamples'],v['Method'],v['Exponent'])==('32','512','anchor_residual','3')}
        records=[v for v in rows(z,'Code_and_Data/SOURCE_DATA_MAP.csv') if v['RecordID'] in metrics]
        assert len(records)==len(metrics)==417
        records.sort(key=lambda v:(v['Dataset'],v['RecordID']))
        result=[]
        with (out/f'quant{BITS}.csv').open('x',encoding='utf-8-sig',newline='') as f:
            for k,v in enumerate(records):
                row=evaluate(v,lookup,z,metrics)
                if k==0:writer=csv.DictWriter(f,fieldnames=row.keys());writer.writeheader()
                writer.writerow(row);result.append(row)
                if k%50==0:f.flush();print(k+1,row['id'],row['joint'],flush=True)
        for ds in ['all']+sorted(set(i['dataset'] for i in result)):
            a=[v for v in result if ds=='all' or v['dataset']==ds]
            print(ds,len(a),'cheaper',sum(i['cheaper_or_equal'] for i in a),'joint',sum(i['joint'] for i in a),
                  'both',sum(i['joint']*i['cheaper_or_equal'] for i in a),'median ratio',statistics.median(i['quant_ratio'] for i in a),
                  'max recount error',max(i['max_rel_diff_recount'] for i in a),
                  'misses',sum(i['miss3']+i['miss5'] for i in a),'vs CSV',sum(i['csv_miss3']+i['csv_miss5'] for i in a))
if __name__=='__main__':run()
