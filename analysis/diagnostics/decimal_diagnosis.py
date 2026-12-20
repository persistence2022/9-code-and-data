




from pathlib import Path
from decimal import Decimal as D, localcontext
import csv, json, platform, struct, hashlib

HERE = Path(__file__).resolve().parent

def matrix(a):
    flat = [D.from_float(struct.unpack('>d', bytes.fromhex(x))[0]) for x in a['ColumnMajorHex']]
    nr, nc = a['Shape']
    return [[flat[i + j*nr] for j in range(nc)] for i in range(nr)]

def dot(x, v):
    return sum((a*b for a,b in zip(x,v)), D(0))

def project(x, v):
    return [dot(row,v) for row in x]

def rf(x,m):
                                                                 
    unique=[]
    for z in x:
        if not unique or z != unique[-1]: unique.append(z)
    if len(unique)<2: return D(0)
    tp=[unique[0]] + [unique[i] for i in range(1,len(unique)-1)
        if (unique[i]-unique[i-1])*(unique[i+1]-unique[i])<0] + [unique[-1]]
    stack=[]; total=D(0)
    for z in tp:
        stack.append(z)
        while len(stack)>=3:
            older=abs(stack[-2]-stack[-3]); newer=abs(stack[-1]-stack[-2])
            if older>newer: break
            if len(stack)==3:
                total+=D('.5')*older**m
                del stack[0]
            else:
                total+=older**m
                del stack[-3:-1]
    return total+sum((D('.5')*abs(b-a)**m for a,b in zip(stack,stack[1:])),D(0))

def analyze(precision):
  rows=[]
  with localcontext() as ctx:
    ctx.prec=precision
    for ci,c in enumerate(json.loads((HERE/'precision_selected_inputs.json').read_text()),1):
      X=matrix(c['X']); v=[r[0] for r in matrix(c['V'])]
      projected=project(X,v); pd=[r[0] for r in matrix(c['ProjectedDouble'])]
      pairs=c['Pairs']; pairs=([pairs] if pairs and isinstance(pairs[0],(int,float)) else pairs)
      trueD=[[a-b for a,b in zip(X[int(i)-1],X[int(j)-1])] for i,j in pairs]
      storedD=matrix(c['RangeVectors']); doubleDp=[r[0] for r in matrix(c['ProjectedRangesDouble'])]
      ids=c['ResidualPointIDs']; ids=ids if isinstance(ids,list) else [ids]
      rpoints=[X[int(i)-1] for i in ids]; resid=project(rpoints,v)
      residDouble=[r[0] for r in matrix(c['ProjectedResidualDouble'])]
      norm=(sum((z*z for row in X for z in row),D(0))*sum((z*z for z in v),D(0))).sqrt()
      for h,m in enumerate([3,5]):
        truth=rf(projected,m); char=matrix(c['CharacteristicJ'])[0][h]
        exactTrace=sum((abs(dot(d,v))**m for d in trueD),D(0))+rf(resid,m)
        rangeState=sum((abs(dot(d,v))**m for d in storedD),D(0))+rf(resid,m)
        doubleProjections=sum((abs(z)**m for z in doubleDp),D(0))+rf(residDouble,m)
        values={'high_precision_raw':truth,'high_precision_rf_of_matlab_projected_samples':rf(pd,m),
          'high_precision_original_pair_trace':exactTrace,'high_precision_rounded_range_vectors':rangeState,
          'high_precision_rf_of_matlab_range_and_residual_projections':doubleProjections,
          'matlab_direct':matrix(c['DirectJ'])[0][h],'matlab_archive':matrix(c['ArchivedJ'])[0][h]}
        if c['Mode']==0:
            rays=matrix(c['Rays']); left,right=rays; positive=v
            if positive[1]<0 or positive[1]==0 and positive[0]<0: positive=[-z for z in positive]
            determinant=left[0]*right[1]-left[1]*right[0]
            alpha=(positive[0]*right[1]-positive[1]*right[0])/determinant
            beta=(left[0]*positive[1]-left[1]*positive[0])/determinant
            coeff=matrix(c['Coefficients'])[0]; off=0 if h==0 else 4
            pol=sum((coeff[off+b]*max(D(0),alpha)**(m-b)*max(D(0),beta)**b for b in range(m+1)),D(0))
            values['high_precision_stored_polynomial']=pol+rf(resid,m)
        for method,value in values.items():
            root=lambda z:ctx.power(max(D(0),z),D(1)/m)
            rows.append(dict(DiagnosticCase=ci,SourceCase=c['CaseID'],Selection=c['Selection'],Mode=c['Mode'],Exponent=m,Method=method,
              Value=str(value),HighPrecisionReference=str(truth),RelativeDifference=str((value-truth)/truth) if truth else '',
              AbsoluteDifference=str(abs(value-truth)),CharacteristicNormalizedAbsoluteDifference=str(abs(value-truth)/char) if char else '',
              AbsoluteRootDifference=str(abs(root(value)-root(truth))),ReferenceRootToInputNorm=str(root(truth)/norm) if norm else '',
              PrecisionDigits=precision))
  return rows

if __name__=='__main__':
    a=analyze(100); b=analyze(160)
                                                                    
    with localcontext() as ctx:
        ctx.prec=180
        discrepancy=max(abs(D(x['Value'])-D(y['Value']))/max(abs(D(y['Value'])),D('1e-300')) for x,y in zip(a,b))
    assert discrepancy<D('1e-85'),str(discrepancy)
    with (HERE/'decimal_diagnosis.csv').open('w',newline='',encoding='utf-8') as f:
        w=csv.DictWriter(f,fieldnames=list(b[0]));w.writeheader();w.writerows(b)
    receipt=dict(Status='DIAGNOSTIC_COMPLETED_EXCEPTIONS_RETAINED',Runtime=platform.python_version(),
      Software='Python standard-library Decimal; independent three-point RF',PrecisionDigits=[100,160],
      MaximumRelativePrecisionChange=str(discrepancy),Cases=5,SelectedFailureCases=3,NonNullControls=2,
      DataEncoding='Original MATLAB binary64 values exported as IEEE-754 big-endian hex; Decimal.from_float exact conversion',
      Scope='Independent high precision Python Decimal evaluation of the stored binary64 input values',
      Methods='Projection rounding, rounded endpoint subtraction, selected trace and stored basis are separated using the fixed production tolerances.')
    receipt['NonNullControlMaximumRelativeDirectDifference']=str(max(abs(D(r['RelativeDifference'])) for r in b if r['Selection']=='non_null_control' and r['Method']=='matlab_direct'))
    receipt['InputSHA256']=hashlib.sha256((HERE/'precision_selected_inputs.json').read_bytes()).hexdigest()
    receipt['PythonCodeSHA256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    (HERE/'decimal_diagnosis_receipt.json').write_text(json.dumps(receipt,indent=2),encoding='utf-8')
    print(json.dumps(receipt,indent=2))
    for r in b:
        if r['Exponent']==3 and r['Method'] in ['matlab_direct','matlab_archive','high_precision_original_pair_trace','high_precision_rounded_range_vectors']:
            print(r['DiagnosticCase'],r['Mode'],r['Method'],float(r['RelativeDifference']),r['ReferenceRootToInputNorm'])
