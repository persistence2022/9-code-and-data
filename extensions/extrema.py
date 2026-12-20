from study_data import Study, arguments


from quantize_benchmark import costs,pre,rows,scalar
from check_anchor_dictionaries import bounds,regret,cost,ANG,POWERS
import numpy as np
import csv,json,struct,zipfile,math
def turn(x):
    idx=np.flatnonzero(np.r_[True,np.diff(x)!=0])
    if len(idx)<2:return np.unique([0,len(x)-1])
    up=np.diff(x[idx])>0
    return np.unique(np.r_[idx[np.r_[True,up[:-1]!=up[1:],True]],len(x)-1])
def reduce(x):
    s=[];cc=np.zeros(2)
    for d in x[turn(x)].tolist():
        if s and d==s[-1]:continue
        s.append(d)
        while len(s)>=4:
            a,b,c,v=s[-4:];r=abs(b-c)
            if r>abs(b-a) or r>abs(v-c):break
            cc+=[r**3,r**5];del s[-3:-1]
    return cc,np.array(s)
def fixed_values(x,theta):
    result=[];extrema=[];size=64;resbytes=64
    for theta0 in theta:
        y=x[:,0]*math.cos(theta0)+x[:,1]*math.sin(theta0)
        a=[];b=[];values=np.zeros(2)
        for i in range(0,len(x),512):
            piece=y[i:i+512];a.append(piece[turn(piece)])
            cc,res=reduce(piece);values+=cc;b.append(res)
            size+=4+a[-1].nbytes
            resbytes+=20+res.nbytes
        result.append(values+scalar(np.concatenate(b)))
        extrema.append(scalar(np.concatenate(a)))
    return np.array(result).T,np.array(extrema).T,size+8*len(theta),resbytes+8*len(theta)
def evaluate(z,rid,theta):
    x=np.frombuffer(z.read(pre+'records/'+rid+'/raw.bin'),dtype='<f8',offset=64).reshape(-1,2)
    truth=costs(x,theta)
    assert np.all(truth>0)
    blocks=[x[i:i+512] for i in range(0,len(x),512)]
    a,b,n1,n2=fixed_values(x,theta)
    raw=64+16*len(x)
    row=dict(id=rid,N=len(x),spve_rel=np.max(abs(b/truth-1)),residue_rel=np.max(abs(a/truth-1)),spve_ratio=n1/raw,residue_ratio=n2/raw)
    for name in ('axis','minmax'):
        samples=[];size=64
        for v in blocks:
            ids=np.unique(np.r_[turn(v[:,0]),turn(v[:,1])]) if name=='axis' else np.unique(np.r_[0,len(v)-1,v.argmin(0),v.argmax(0)])
            samples.append(v[ids]);size+=4+16*len(ids)
        p=costs(np.vstack(samples),theta)
        err=np.max(abs(p[:,:64]/truth[:,:64]-1))
        regret0=max(1-u[np.argmax(t)]/max(u) for u,t in zip(truth[:,64:],p[:,64:]))
        row[name+'_ratio']=size/raw;row[name+'_err']=err;row[name+'_regret']=regret0
        row[name+'_pass']=int(err<=.05 and regret0<=.01)

    n=len(x);i=n//4;j=3*n//4
    ac=[];direct=[]
    for t in ANG:
        y=x[:,0]*math.cos(t)+x[:,1]*math.sin(t)
        cc,r=reduce(y[i:j])
        ac.append(cc+scalar(np.concatenate((y[:i],r,y[j:]))))
        direct.append(scalar(y))
    row['two_sided_rel']=float(np.max(abs(np.array(ac)/np.array(direct)-1)))
    lo,hi=bounds(np.array(ac).T**(1/POWERS),theta)
    row['two_sided_miss']=int(((lo>truth)|(truth>hi)).sum())
    row['two_sided_cost']=cost(lo[:,:64],hi[:,:64]);row['two_sided_regret']=float(regret(lo[:,64:],hi[:,64:]))
    return row
def main():
    args=arguments()
    src,out=args.source,args.output
    with Study(src) as z:
        theta=np.array(json.loads(z.read(pre+'CONFIG_EXECUTED.json'))['QueryAngles'])
        ids=sorted({r['RecordID'] for r in rows(z,pre+'all_metrics.csv') if r['WindowSamples']=='128'})
        assert len(ids)==30
        ans=[evaluate(z,rid,theta) for rid in ids]
    with (out/'extrema.csv').open('x',newline='',encoding='utf-8') as g:
        wr=csv.DictWriter(g,fieldnames=ans[0].keys());wr.writeheader();wr.writerows(ans)
    for key in list(ans[0])[1:]:
        v=[r[key] for r in ans];print(key,np.median(v),max(v),sum(v))
if __name__=='__main__':main()
