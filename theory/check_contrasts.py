import argparse
import csv
import json
import math
from collections import defaultdict
from fractions import Fraction
from itertools import product
from pathlib import Path

def rows(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        yield from csv.DictReader(stream)

def rainflow(history, m):
    y = []
    for a in history:
        if not y or a != y[-1]:
            y.append(a)
    turning = [a for k,a in enumerate(y)
               if k == 0 or k == len(y)-1 or (a-y[k-1])*(y[k+1]-a) < 0]
    stack = []
    total = 0
    for x in turning:
        stack.append(x)
        while len(stack) >= 3:
            r = abs(stack[-2]-stack[-3])
            if r > abs(stack[-1]-stack[-2]):
                break
            if len(stack) == 3:
                total += r**m
                del stack[0]
            else:
                total += 2*r**m
                del stack[-3:-1]
    return (total + sum(abs(x-y)**m for x,y in zip(stack,stack[1:])))/2

def close(a,b):
    assert math.isclose(float(a),float(b),rel_tol=1e-11,abs_tol=2e-12), (a,b)

def reversal(d):
    a = (0,1,-2,0)
    b = a[::-1]
    cases = set()
    for row in rows(d/"continuation.csv"):
        t = Fraction(row["Tail"])
        u = min(t,1)
        m = float(row["Exponent"])
        if m.is_integer():
            m = int(m)
        ja = rainflow(a+(t,),m)
        jb = rainflow(b+(t,),m)
        gap = ((2+u)**m-2**m-u**m)/2
        if isinstance(m,int):
            assert ja-jb == gap
        close(ja-jb,gap)
        assert (ja>jb) == (m>1 and t>0)
        for key, val in zip(("CostA","CostB","Difference","Formula"),(ja,jb,ja-jb,gap)):
            close(row[key],val)
        cases.add((t,m))
    assert cases == set(product([Fraction(k,64) for k in range(257)],[1,1.5,2,3,5,7]))
    chains = [v for n in range(4) for v in product((-1,0,1),repeat=n)]
    def variation(x):
        return sum(abs(a-b) for a,b in zip(x,x[1:]))
    count = 0
    for p,s in product(chains,repeat=2):
        for u in (a,b):
            joined = p+u+s
            separate = variation(p)+variation(u)+variation(s)
            bridges = (abs(p[-1]-u[0]) if p else 0)+(abs(u[-1]-s[0]) if s else 0)
            assert 2*rainflow(joined,1)==separate+bridges
            count += 1
    return len(cases),count

def certificate(lo,hi):
    return (hi-lo)/(hi+lo) if hi else 0.0

def bounds(lo,hi,truth):
    values = []
    for j,x in enumerate(lo):
        competing = max(hi[:j]+hi[j+1:])
        values.append(max(0.0,1-x/competing) if competing else 0.0)
    selected = values.index(min(values))
    regret = 1-truth[selected]/max(truth) if max(truth) else 0.0
    assert regret<=values[selected]+2e-12
    return values[selected],selected+1,regret

def analyze(r):
    formal = r/"formal"
    d = r/"contrasts"
    directions = json.loads((formal/"CONFIG_EXECUTED.json").read_text("utf-8-sig"))["QueryAngles"]
    assert len(directions)==80
    cross = {(v["RecordID"],v["K"],v["Exponent"]):v for v in rows(d/"same_directions.csv")}
    official = {(v["RecordID"],v["Method"],v["K"],v["WindowSamples"],v["Exponent"]):v
                for v in rows(formal/"all_metrics.csv")}
    assert len(official)==14304 and len(cross)==3336
    paired = {(v["RecordID"],v["K"]):v for v in rows(d/"matched_histories.csv")}
    true_flags = {k:dict.fromkeys(("Adaptive","Uniform","AnchorPoint","AnchorInterval","AnchorCostBound","AnchorRegretBound","AnchorCertified"),True) for k in paired}
    n = eligible = primary = 0
    methods = {"wave_adaptive":"Adaptive","wave_uniform":"Uniform","anchor_residual":"AnchorPoint"}
    for name in sorted({k[0] for k in official}):
        groups = defaultdict(list)
        for y in rows(formal/"records"/name/"query_metrics.csv"):
            assert name==y["RecordID"]
            groups[(name,y["Method"],y["K"],y["WindowSamples"],y["Exponent"])].append(y)
        for key,z in groups.items():
            n+=len(z)
            name,method,k,w,m = key
            r0 = official.pop(key)
            assert len(z)==80
            for a,b in zip(directions,z):
                close(a,b["Theta"])
            if method not in methods:
                continue
            assert all(int(x["CertificateEligible"]) for x in z)
            eligible+=80
            if w=="512":
                primary+=80
            truth,lo,hi,point,harmonic = [[float(x[col]) for x in z] for col in ("TruthJ","LowerJ","UpperJ","ReconstructionJ","EstimateJ")]
            errors = [certificate(l,h) for l,h in zip(lo,hi)]
            for t,l,h,e,y,row in zip(truth,lo,hi,errors,harmonic,z):
                assert 0<=l<=t<=h
                close(row["Certificate"],e)
                close(y,2*l*h/(l+h) if h else 0)
            reg,j,g = bounds(lo[64:],hi[64:],truth[64:])
            jpoint = point[64:].index(max(point[64:]))+64
            gpoint = 1-truth[jpoint]/max(truth[64:]) if max(truth[64:]) else 0
            den = [max(t,max(truth)*1e-10,2.2250738585072014e-308) for t in truth[:64]]
            ep,ei = [max(abs(t-y)/a for t,y,a in zip(truth,curve,den)) for curve in (point,harmonic)]
            for field,val in (("RegretBound",reg),("WorstCertifiedError",max(errors[:64])),("ObservedRegret",g),
                              ("WorstReconstructionError",ep),("ReconstructionRegret",gpoint),("WorstObservedError",ei)):
                close(r0[field],val)
            assert (ep<=.05 and gpoint<=.01)==bool(int(r0["ObservedReconstructionPass"]))
            if w!="512":
                continue
            bag = true_flags[name,k]
            bag[methods[method]] &= ep<=.05 and gpoint<=.01
            if method=="anchor_residual":
                bag["AnchorInterval"] &= ei<=.05 and g<=.01
                bag["AnchorCostBound"] &= max(errors[:64])<=.05
                bag["AnchorRegretBound"] &= reg<=.01
                bag["AnchorCertified"] &= max(errors[:64])<=.05 and reg<=.01
                row = cross.pop((name,k,m))
                for tail,sl in (("16",slice(64,None)),("64",slice(None,64))):
                    rb,jr,gr = bounds(lo[sl],hi[sl],truth[sl])
                    close(row["Cost"+tail],max(errors[sl]))
                    close(row["Regret"+tail],rb)
                    close(row["Realized"+tail],gr)
                    assert int(row["Selected"+tail])==jr
    assert (n,primary)==(1144320,800640) and not cross and not official
    for k,bag in true_flags.items():
        assert all(v==bool(int(paired[k][s])) for s,v in bag.items())
    for z in rows(d/"vertex_pairs.csv"):
        subset = [true_flags[k] for k,w in paired.items() if w["K"]==z["K"] and w["Dataset"]==z["Dataset"]]
        gap = sum(b["Adaptive"]-b["Uniform"] for b in subset)/len(subset)
        close(gap,z["Difference"])
        for key,a,b in (("Both",1,1),("AdaptiveOnly",1,0),("UniformOnly",0,1),("Neither",0,0)):
            assert sum(u["Adaptive"]==a and u["Uniform"]==b for u in subset)==int(z[key])
    groups = defaultdict(list)
    for key,record in paired.items():
        if record["Dataset"]=="historical":
            b = true_flags[key]
            groups[record["K"],record["Group"]].append(b["Adaptive"]-b["Uniform"])
    diffs = {k:sum(v)/len(v) for k,v in groups.items()}
    for z in rows(d/"historical_groups.csv"):
        full = [v for (k,g),v in diffs.items() if k==z["K"]]
        drop = [v for (k,g),v in diffs.items() if k==z["K"] and g!=z["Group"]]
        assert len(full)==23 and len(drop)==22
        close(z["Difference"],diffs[z["K"],z["Group"]])
        close(z["EqualGroupMean"],sum(full)/23)
        close(z["MeanOmittingGroup"],sum(drop)/22)
    return n,eligible,primary,len(true_flags)

if __name__=="__main__":
    options = argparse.ArgumentParser()
    options.add_argument("--results",type=Path,default=Path(__file__).resolve().parents[1]/"analysis"/"04_results")
    target = options.parse_args().results
    if not __debug__:
        raise RuntimeError("Run Python with assertions enabled.")
    print("Continuation cases and linear concatenations",reversal(target/"contrasts"))
    print("Total, eligible, primary eligible and matched records by budget",analyze(target))
