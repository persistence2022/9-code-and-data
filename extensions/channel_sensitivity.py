from study_data import Study, arguments


from quantize_benchmark import rows, costs, pre
from check_anchor_dictionaries import bounds,regret,cost,ANG,POWERS
import numpy as np
import io,zipfile,json,hashlib,csv
from contextlib import ExitStack
def run():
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
            for i,k in enumerate('xyz'):
                assert 'Tower M'+k in header[49+i] and '87.5m' in header[49+i]
            xyz=np.loadtxt(f,usecols=(49,50,51))
            d=dict(id=v['RecordID'],group=v['Group'],dlc=key.split('/')[-1][:3])
            for name,y in [('yz',xyz[:,1:]),('xy',xyz[:,:2])]:
                x=(y-y[0])/max(1.,abs(y[0]).max())
                roots=costs(x,ANG)**(1/POWERS)
                L,U=bounds(roots,angles)
                d[name+'_cost']=cost(L[:,:64],U[:,:64])
                d[name+'_regret']=float(regret(L[:,64:],U[:,64:]))
                d[name+'_joint']=int(d[name+'_regret']<=.01 and d[name+'_cost']<=.05)
                d[name+'_anisotropy5']=roots[1].max()/roots[1].min()
                if name=='xy':
                    ref=costs(x,angles)
                    d['xy_miss']=int(np.count_nonzero((ref<L)|(ref>U)))
            result.append(d)
            if len(result)%100==0:print(len(result),flush=True)
        assert len(result)==342
        with (out/'channels.csv').open('x',newline='',encoding='utf-8-sig') as f:
            w=csv.DictWriter(f,fieldnames=result[0].keys());w.writeheader();w.writerows(result)
        for name in ('yz','xy'):
            for k in ('cost','regret','joint','anisotropy5'):
                v=[r[name+'_'+k] for r in result]
                print(name,k,np.median(v),max(v),sum(u<=.01 for u in v) if k=='regret' else sum(u<=.05 for u in v) if k=='cost' else sum(v) if k=='joint' else '')
        print('misses',sum(r['xy_miss'] for r in result))
if __name__=='__main__':run()
