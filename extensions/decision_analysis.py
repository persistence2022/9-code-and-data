from pathlib import Path
import csv, io, math, statistics as st, sys, zipfile
from collections import Counter, defaultdict
from study_data import Study, arguments
prefix='Code_and_Data/analysis/04_results/formal/'
def rows(z,name):
    with z.open(prefix+name) as fh:
        yield from csv.DictReader(io.TextIOWrapper(fh,encoding='utf-8-sig'))
def calc(q):
    lo,hi,truth=([float(e[a]) for e in q] for a in ['LowerJ','UpperJ','TruthJ'])
    assert min(truth)>0 and all(l<=v<=h for l,v,h in zip(lo,truth,hi))
    b=[max(0,1-l/max(hi[:j]+hi[j+1:])) for j,l in enumerate(lo)]
    r=[1-v/max(truth) for v in truth]
    return b,r,truth,max((h-l)/(h+l) for l,h in zip(lo,hi))
def common(x):
    return min(max(i,j) for i,j in zip(*x))
def first(v): return v.index(min(v))
def rec(z,record,meta):
    q={3:[],5:[]}
    for v in rows(z,'records/'+record+'/query_metrics.csv'):
        if (v['K'],v['WindowSamples'],v['Method'])==('32','512','anchor_residual'):
            q[int(v['Exponent'])].append(v)
    d={'id':record,'dataset':meta[3]['Dataset'],'group':meta[3]['Group']}
    for label,sl in [('cand16',slice(64,80)),('future64',slice(0,64))]:
        bounds=[]; regret=[]; errors=[]; choice=[]; best=[]
        for m in [3,5]:
            assert len(q[m])==80
            expected=[(i+math.sqrt(2)/10)*math.pi/64 for i in range(64)]+[(i+math.sqrt(3)/10)*math.pi/16 for i in range(16)]
            assert max(abs(t-float(v['Theta'])) for t,v in zip(expected,q[m]))<1e-12
            b,r,j,e=calc(q[m][sl])
            bounds.append(b);regret.append(r);errors.append(e)
            choice.append(first(b));best.append(first(r))
            d[f'{label}_chosen_m{m}']=first(b)+1
            if label=='cand16':
                assert abs(min(b)-float(meta[m]['RegretBound']))<1e-11
                assert first(b)+1==int(meta[m]['ChosenDirection'])
                peak80=max(float(i['TruthJ']) for i in q[m])
                d[f'shortfall_vs80_m{m}']=1-j[first(b)]/peak80
                d[f'oracle16_vs80_m{m}']=1-max(j)/peak80
            else:
                assert abs(e-float(meta[m]['WorstCertifiedError']))<1e-11
        d[label+'_max_cert_error']=max(errors)
        d[label+'_max_separate_b']=max(map(min,bounds))
        d[label+'_different_choices']=int(choice[0]!=choice[1])
        d[label+'_different_truth_optima']=int(best[0]!=best[1])
        d[label+'_best_shared_b']=common(bounds)
        d[label+'_oracle_shared_r']=common(regret)
        d[label+'_max_actual_r']=max(r[i] for r,i in zip(regret,choice))
    for tag in ('shortfall_vs80','oracle16_vs80'):
        d[tag]=max(d[tag+'_m3'],d[tag+'_m5'])
    return d
def report(res):
    for k,part in [('ALL',res)]+[(d,[i for i in res if i['dataset']==d]) for d in sorted(set(i['dataset'] for i in res))]:
        print('\n',k,len(part))
        for var in [i for i in part[0] if i.startswith(('future','cand','shortfall','oracle')) and not '_chosen_' in i]:
            v=[i[var] for i in part]
            if 'different' in var:print(var,sum(v));continue
            target=.05 if 'error' in var else .01
            print(var,'pass',sum(i<=target for i in v),'max',round(max(v),9),'median',round(st.median(v),9))
    for t in [.001,.0025,.005,.0075,.009,.01]:
        print('threshold',t,'separate16',sum(v['cand16_max_separate_b']<=t for v in res),'separate64',sum(v['future64_max_separate_b']<=t for v in res))
    for key in ('cand16_oracle_shared_r','cand16_best_shared_b','shortfall_vs80','cand16_max_separate_b'):
        print(key,max(res,key=lambda i:i[key])['id'])
if __name__=='__main__':
    args=arguments()
    here=args.output
    with Study(args.source) as z:
        lut=defaultdict(dict)
        for v in rows(z,'all_metrics.csv'):
            if (v['K'],v['WindowSamples'],v['Method'])==('32','512','anchor_residual'):
                lut[v['RecordID']][int(v['Exponent'])]=v
        assert len(lut)==417
        out=[rec(z,record,meta) for record,meta in sorted(lut.items())]
    report(out)
    with (here/'decision_analysis.csv').open('x',newline='',encoding='utf-8-sig') as f:
        writer=csv.DictWriter(f,fieldnames=out[0].keys());writer.writeheader();writer.writerows(out)
