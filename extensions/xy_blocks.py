from study_data import Study, arguments


from quantize_benchmark import rows, costs, pre, BITS, quantize
from check_anchor_dictionaries import bounds,regret,cost,ANG,POWERS,payload_roots
from extrema import reduce
import numpy as np
import io,zipfile,json,hashlib,csv,math,struct
from contextlib import ExitStack

def encode(x):
    blocks=[x[i:i+512] for i in range(0,len(x),512)]

    data=bytearray(struct.pack('<8s4I40x',b'DTANC001',1,len(x),len(blocks),2))
    for v in blocks:
        parts=[reduce(v[:,0]*math.cos(t)+v[:,1]*math.sin(t)) for t in ANG]
        cc=np.array([a for a,b in parts],dtype='<f8')
        block=bytearray(struct.pack('<8s5I',b'DTAN0001',len(v),2,32,3,5))
        block.extend(ANG.astype('<f8').tobytes());block.extend(cc.tobytes())
        for a,r in parts:
            block.extend(struct.pack('<I',len(r)));block.extend(r.astype('<f8').tobytes())
        data.extend(struct.pack('<I',len(block)));data.extend(block)
    return payload_roots(data),len(data)
def compare(y,ang):
    x,decoded,eps,V,size=quantize(y)
    tr=costs(x,ang)
    h,nb=encode(x)
    assert np.all(tr>0)
    d={'raw':64+16*len(x),'anchor_bytes':nb,'quant_bytes':size,
       'merge_rel':float(abs(h**POWERS/costs(x,ANG)-1).max())}
    rad=((2*eps)**(POWERS-1)*V/2)**(1/POWERS)
    rr=costs(decoded,ang)**(1/POWERS)
    for case,(lo,hi) in [('anc',bounds(h,ang)),('q14',(np.maximum(0,rr-rad)**POWERS,(rr+rad)**POWERS))]:
        d[case+'_miss']=int(((tr<lo)|(tr>hi)).sum())
        d[case+'_e']=float(cost(lo[:,:64],hi[:,:64]))
        d[case+'_b']=float(regret(lo[:,64:],hi[:,64:]))
        d[case+'_joint']=int(d[case+'_e']<=.05 and d[case+'_b']<=.01)
    return d
def run():
    assert BITS==14
    args=arguments()
    src,out=args.source,args.output
    with Study(src) as z:
        angles=np.array(json.loads(z.read(pre+'CONFIG_EXECUTED.json'))['QueryAngles'])
        result=[]
        for v in rows(z,'Code_and_Data/SOURCE_DATA_MAP.csv'):
            if v['Dataset']!='historical':continue
            key='Code_and_Data/'+v['NumericFile'];data=z.read(key)
            assert hashlib.sha256(data).hexdigest()==v['NumericSHA256']
            f=io.BytesIO(data);header=[f.readline() for _ in range(4)][2].decode('ascii').split('\t')
            assert all('Tower M'+k in header[i+49] for i,k in enumerate('xy'))
            y=np.loadtxt(f,usecols=(0,49,50))
            d=dict(id=v['RecordID'],group=v['Group'],dlc=key.split('/')[-1][:3])
            d.update(compare(y,angles));result.append(d)
            if len(result)%100==0:print(len(result),flush=True)
        assert len(result)==342
        with (out/'xy_blocks.csv').open('x',newline='',encoding='utf-8') as f:
            w=csv.DictWriter(f,fieldnames=result[0].keys());w.writeheader();w.writerows(result)
        for col in list(result[0])[3:]:
            vs=[r[col] for r in result];print(col,float(np.median(vs)),max(vs),sum(vs))
        print('ratios',*[np.median([r[k]/r['raw'] for r in result]) for k in ('anchor_bytes','quant_bytes')])
        print('smaller',sum(r['quant_bytes']<r['anchor_bytes'] for r in result))
if __name__=='__main__':run()
