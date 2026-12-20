from pathlib import Path
from math import pi, sin, cos, sqrt
import argparse
import csv
import hashlib
import struct
import math
import numpy as np
import h5py

EXPECTED_SHA256 = {'steady': 'b0d9dc373362616abd2ad61dcab9681bd8eb5e1d4f0f430fc470cc389b4a36d5', 'unsteady': '9bfebdca5cd712ff739a3dec6ca1e859d666611b00e2b8c4b600bc11c67cfde3'}
K = 32
W = 512
A = np.arange(K) * pi / K
THETA = np.r_[(np.arange(64)+sqrt(2)/10)*pi/64,
              (np.arange(16)+sqrt(3)/10)*pi/16]
POW = np.array([[3.], [5.]])
NORMAL = np.column_stack((np.cos(A), np.sin(A)))
NEXT = np.vstack((NORMAL[1:], -NORMAL[:1]))
INVERSE = np.linalg.inv(np.stack((NORMAL, NEXT), axis=1))
BITS = 14
MAGIC = b"RFQ14BIT"
levels = (1<<BITS)-1

def reduce_open(x, finalize=True):
    keep = x[np.r_[True, x[1:]!=x[:-1]]]
    if len(keep) > 2:
        up = np.diff(keep) > 0
        keep = keep[np.r_[True, up[:-1]!=up[1:], True]]
    s = []
    c3 = c5 = 0.
    for v in keep.tolist():
        s.append(v)
        while len(s) >= 4:
            a, b, c, d = s[-4:]
            r = abs(b-c)
            if r > abs(b-a) or r > abs(d-c):
                break
            c3 += r**3
            c5 += r**5
            del s[-3:-1]
    if finalize:
        for a, b in zip(s,s[1:]):
            r = abs(a-b)
            c3 += r**3/2
            c5 += r**5/2
    return np.array([c3,c5]), np.asarray(s,dtype='<f8')

def project(x, t):
    return x[:,0]*cos(t)+x[:,1]*sin(t)

def direct(x, angles):
    return np.array([reduce_open(project(x,t))[0] for t in angles]).T

def anchors(x, origin, scale, dt):

    nb = (len(x)+W-1)//W
    payload = bytearray(struct.pack('<8s4I4d8x',b'EXTANC01',1,len(x),nb,2,*origin,scale,dt))
    for i in range(0,len(x),W):
        part = x[i:i+W]
        state = [reduce_open(project(part,t),False) for t in A]
        body = bytearray(struct.pack('<8s5I',b'EXTBLK01',len(part),2,K,3,5))
        body.extend(A.astype('<f8').tobytes())
        body.extend(np.array([b[0] for b in state],dtype='<f8').tobytes())
        for _, r in state:
            body.extend(struct.pack('<I',len(r)))
            body.extend(r.tobytes())
        payload.extend(struct.pack('<I',len(body)))
        payload.extend(body)
    off = 64
    totals = np.zeros((2,K))
    traces = [[] for _ in range(K)]
    for _ in range(nb):
        length,magic,n,d,k,m3,m5 = struct.unpack_from('<I8s5I', payload,off)
        assert (magic,d,k,m3,m5)==(b'EXTBLK01',2,K,3,5)
        end = off+4+length
        off += 32
        assert np.array_equal(np.frombuffer(payload,'<f8',K,off),A)
        off += 8*K
        totals += np.frombuffer(payload,'<f8',2*K,off).reshape(K,2).T
        off += 16*K
        for j in range(K):
            size, = struct.unpack_from('<I',payload,off)
            traces[j].append(np.frombuffer(payload,'<f8',size,off+4))
            off += 4+8*size
        assert off == end
    assert off == len(payload)
    for k, parts in enumerate(traces):
        totals[:,k] += reduce_open(np.concatenate(parts))[0]
    ref = direct(x,A)
    assert np.all(ref>0)
    discrepancy = np.max(np.abs(totals/ref-1))
    assert discrepancy < 1e-8
    roots = totals**(1/POW)
    scale = roots.max(axis=1,keepdims=True)
    roots = roots/scale
    rhs = np.stack([roots,np.roll(roots,-1,axis=1)],axis=-1)
    vertices = np.einsum("ijk,mik->mij",INVERSE,rhs)
    assert np.all(abs(vertices @ NORMAL.T) <= roots[:,None,:]+1e-10)
    p = vertices @ np.array([np.cos(THETA),np.sin(THETA)])
    q = np.concatenate([-p[:,-1:],p[:,:-1]],axis=1)
    upper = abs(p).max(axis=1)
    lower = np.maximum(0,np.maximum(np.minimum(p,q),-np.maximum(p,q)).max(axis=1))
    guard = 256*np.spacing(np.maximum(1, upper.max(axis=1,keepdims=True)))
    return (np.maximum(lower-guard,0)*scale)**POW, ((upper+guard)*scale)**POW, off, discrepancy

def nbytes(n): return (n*2*BITS+7)//8
def pack(q):
    return np.packbits(np.unpackbits(q.view('u1'),axis=1,bitorder='little').reshape(-1,16)[:,:BITS],bitorder='little').tobytes()
def unpack(buf,off,n):
    bits=np.unpackbits(np.frombuffer(buf,dtype='u1',count=nbytes(n),offset=off),bitorder='little',count=2*n*BITS).reshape(-1,BITS)
    bits=np.pad(bits,((0,0),(0,16-BITS)))
    return np.packbits(bits,axis=1,bitorder='little').view('<u2').reshape(n,2)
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


def evaluate(y, record, details):
    x, decoded, eps, variation, nq = quantize(y)
    origin = y[0,1:]
    dt = float(np.median(np.diff(y[:,0])))
    lo, hi, na, gap = anchors(x,origin,max(1.,abs(origin).max()),dt)
    ref, qref = direct(x,THETA), direct(decoded,THETA)
    assert np.all(ref>0)
    radial = ((2*eps)**(POW-1)*variation/2)**(1/POW)
    qlo = np.maximum(qref**(1/POW)-radial,0)**POW
    qhi = (qref**(1/POW)+radial)**POW
    raw = 64+16*len(x)
    record.update(raw_bytes=raw,anchor_merge_max_relative=gap,
                  quant14_max_direct_error=float(abs(qref[:,:64]/ref[:,:64]-1).max()))
    for label, L, U, size in [('anchor',lo,hi,na),('quant14',qlo,qhi,nq)]:
        harmonic = 2*L*U/(L+U)
        bounds = np.array([np.maximum(0,1-L[:,i]/np.delete(U[:,64:],i-64,axis=1).max(axis=1))
                           for i in range(64,80)]).T
        estimates = np.max(abs(harmonic[:,:64]/ref[:,:64]-1),axis=1)
        c = np.max(((U-L)/(U+L))[:,:64],axis=1)
        b = np.min(bounds,axis=1)
        j = np.argmin(bounds,axis=1)
        regret = 1-ref[np.arange(2),64+j]/ref[:,64:].max(axis=1)
        misses = np.count_nonzero((L>ref)|(U<ref),axis=1)
        for i, m in enumerate((3,5)):
            details.append(dict(series=record['series'],turbine=record['turbine'],
                                method=label,power=m,cost_bound=c[i],regret_bound=b[i],
                                harmonic_error=estimates[i],choice_zero_based=j[i],
                                observed_regret=regret[i],containment_misses=misses[i]))
        for key,value in [('bytes',size),('ratio',size/raw),('cost_bound',c.max()),
                          ('regret_bound',b.max()),('joint',int(c.max()<=.05 and b.max()<=.01)),
                          ('misses',misses.sum()),('observed_regret',regret.max())]:
            record[label+'_'+key]=value

def screen(group, times, rec):
    if 'NS' not in group or 'EW' not in group:
        rec['screen']='missing NS or EW'
        return
    a, b = group['NS'][:], group['EW'][:]
    assert len(a)==len(b)==len(times)
    good = np.isfinite(a)&np.isfinite(b)
    any_valid = np.flatnonzero(np.isfinite(a)|np.isfinite(b))
    rec.update(nominal=len(a),invalid_rows=' '.join(map(str,np.flatnonzero(~good))),
               strict_screen=int(good.all()))
    if not len(any_valid):
        rec['screen']='no data'
        return
    start, last = any_valid[0], any_valid[-1]
    y = np.column_stack((times,a,b))[start:last+1]
    dt = np.diff(y[:,0])
    rec.update(n=len(y),trim_left=start,trim_right=len(times)-1-last)
    if len(y)<2 or not np.all(np.isfinite(y)) or np.min(dt)<=0 or np.max(dt)>=3.01*np.median(dt):
        rec['screen']='ineligible grid or values'
        return
    assert abs(np.median(dt)-.004)<1e-8
    rec.update(screen='included',dt_s=np.median(dt),span_s=y[-1,0]-y[0,0])
    return y

def write_csv(path, rows):
    with path.open('x',encoding='utf-8',newline='') as f:
        writer=csv.DictWriter(f,fieldnames=list(dict.fromkeys(k for r in rows for k in r)))
        writer.writeheader()
        writer.writerows(rows)

def main():
    p=argparse.ArgumentParser(description="Evaluate rainflow costs using the supplied load histories.")
    p.add_argument('cache',type=Path)
    p.add_argument('output',type=Path)
    args=p.parse_args()
    args.output.mkdir(exist_ok=True,parents=True)
    summary, details = [], []
    for series in ('steady','unsteady'):
        path=args.cache/(series+'_1.nc')
        with path.open('rb') as f:
            sha=hashlib.file_digest(f,'sha256').hexdigest()
        if sha != EXPECTED_SHA256[series]:
            raise ValueError("Input checksum mismatch for "+series)
        with h5py.File(path) as src:
            times=src['Time'][::10]
            for turbine in ['WT1','WT2','WT3']:
                rec=dict(series=series,member_sha256=sha,turbine=turbine)
                y=screen(src['WTsData/'+turbine+'/Tower'],times,rec)
                if y is not None:
                    evaluate(y,rec,details)
                summary.append(rec)
                print(rec,flush=True)
    write_csv(args.output/'summary.csv',summary)
    write_csv(args.output/'by_power.csv',details)

if __name__=='__main__':
    main()
