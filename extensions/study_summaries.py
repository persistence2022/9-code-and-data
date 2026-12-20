from study_data import Study, arguments


from quantize_benchmark import pre, rows
import numpy as np
import csv,zipfile,io,statistics as st
from collections import defaultdict
args=arguments()
src,out=args.source,args.output
with Study(src) as z:
    data=list(rows(z,pre+'all_metrics.csv'))
    result=[]
    for w in [128,512,2048]:
        for k in [4,8,16,32]:
            d=defaultdict(list)
            for i in data:
                if i['K']==str(k) and i['WindowSamples']==str(w) and i['Method']=='anchor_residual':
                    d[i['RecordID']].append(i)
            assert all(len(p)==2 for p in d.values())
            result.append(dict(W=w,K=k,n=len(d),
                 median_bytes_ratio=st.median(float(v[0]['ByteRatio']) for v in d.values()),
                 median_time_ratio=st.median(float(v[0]['QuerySeconds'])/float(v[0]['DirectTruthSeconds']) for v in d.values()),
                 regret_pass=sum(max(float(r['RegretBound']) for r in v)<=.01 for v in d.values()),
                 joint_pass=sum(all(int(r['JointPass']) for r in v) for v in d.values())))
    with (out/'anchor_summary.csv').open('x',encoding='utf-8-sig',newline='') as g:
        writer=csv.DictWriter(g,fieldnames=result[0].keys());writer.writeheader();writer.writerows(result)
    print('K=32',result[7])
    counts=miss=0
    agg=defaultdict(list);passed=defaultdict(dict);group={}
    for r in data:
        if r['Method']!='root_reset_ablation' and r['WindowSamples']=='512' and r['K']=='32':
            agg[(r['RecordID'],r['Method'])].append(r)
    hist=defaultdict(list)
    for (rid,method),v in agg.items():
        assert len(v)==2
        if v[0]['Dataset']=='historical' and method.startswith('wave'):
            passed[rid][method]=int(all(int(i['ObservedReconstructionPass']) for i in v))
            group[rid]=v[0]['Group']
    for rid,p in passed.items():
        hist[group[rid]].append(p['wave_adaptive']-p['wave_uniform'])
    print('paired',len(passed),sum(p['wave_adaptive'] for p in passed.values()),sum(p['wave_uniform'] for p in passed.values()))
    delta=[st.mean(s) for s in hist.values()]
    loo=[st.mean(delta[:i]+delta[i+1:]) for i in range(len(delta))]
    print('group difference',st.mean(delta),min(loo),max(loo))
    for rid in sorted({t[0] for t in agg}):
        for r in rows(z,pre+'records/'+rid+'/query_metrics.csv'):
            if r['WindowSamples']=='512' and r['CertificateEligible']=='1':
                counts+=1
                miss+=int(not (float(r['LowerJ'])<=float(r['TruthJ'])<=float(r['UpperJ'])))
    print('eligible',counts,'miss',miss);assert (counts,miss)==(800640,0)
    e=defaultdict(lambda:defaultdict(list))
    for r in rows(z,'Code_and_Data/analysis/04_results/shared_endpoint_control/directional_values.csv'):
        if r['WindowSamples']=='512' and r['Exponent']=='5':
            e[r['Method']][r['RecordID']].append(float(r['AbsoluteRelativeErrorFloored']))
    for method,parts in e.items():print(method,len(parts),st.median(max(v) for v in parts.values()))
    measurements=[]
    with Study(src) as pub:
        for r in rows(z,'Code_and_Data/SOURCE_DATA_MAP.csv'):
            if r['Dataset']!='external':continue
            d=np.loadtxt(io.BytesIO(pub.read('Code_and_Data/'+r['NumericFile'])),delimiter=',',skiprows=1,usecols=(0,1,2))
            dt=np.diff(d[:,0])
            rel=dt/np.median(dt)
            complete=rel.max()<3.01
            vv=agg.get((r['RecordID'],'anchor_residual'),[])
            assert bool(vv)==complete
            measurements.append(dict(id=r['RecordID'],N=len(d),start=d[0,0],end=d[-1,0],
                  duration=d[-1,0]-d[0,0],max_step_ratio=rel.max(),repeat_share=np.all(np.diff(d[:,1:],axis=0)==0,axis=1).mean(),
                  nseg=int(1+sum(rel>=3.01)),eligible=int(complete),joint=int(all(int(v['JointPass']) for v in vv)) if complete else ''))
    with (out/'windows.csv').open('x',encoding='utf-8-sig',newline='') as g:
        writer=csv.DictWriter(g,fieldnames=measurements[0].keys());writer.writeheader();writer.writerows(measurements)
    for t in (2.5,3.01):
        a=[v for v in measurements if v['max_step_ratio']<t]
        print('max step <',t,len(a),sum(v['joint'] for v in a),st.median(v['duration'] for v in a),st.median(v['repeat_share'] for v in a))
    a=[v for v in measurements if not v['eligible']]
    print('gaps',len(a),sum(v['nseg'] for v in a),sum(v['N'] for v in a))
