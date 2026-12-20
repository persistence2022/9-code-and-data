
from pathlib import Path
from fractions import Fraction as F
from itertools import product
from math import gcd,atan2,comb,sqrt
import hashlib,json,random,sys,time,argparse
ap=argparse.ArgumentParser();ap.add_argument('--output',type=Path,default=Path(__file__).resolve().parent/'results');args=ap.parse_args()
V=args.output.resolve();V.mkdir(parents=True,exist_ok=True);rng=random.Random(20261017011)
started=time.perf_counter()
def rev(x):
 y=[];idx=[]
 for i,a in enumerate(x):
  if not y or a!=y[-1]:y.append(a);idx.append(i)
 take=[i for i in range(len(y))if i==0 or i==len(y)-1 or (y[i]-y[i-1])*(y[i+1]-y[i])<0]
 return [y[i]for i in take],[idx[i]for i in take]
def cost2(x,m):
                                                                       
                                                                         
 y,_=rev(x);st=[];out=0
 for a in y:
  st.append(a)
  while len(st)>2:
   old=abs(st[-2]-st[-3]);new=abs(st[-1]-st[-2])
   if new<old:break
   if len(st)==3:out+=old**m;del st[0]
   else:out+=2*old**m;del st[-3:-1]
 return out+sum(abs(a-b)**m for a,b in zip(st,st[1:]))
def reduce4(x):
 y,ii=rev(x);st=[];pairs=[]
 for a,i in zip(y,ii):
  st.append((a,i))
  while len(st)>=4:
   a,b,c,d=[p[0]for p in st[-4:]]
   if abs(b-c)<=abs(b-a) and abs(b-c)<=abs(d-c):pairs.append((st[-3][1],st[-2][1]));del st[-3:-1]
   else:break
 return pairs,[p[1]for p in st]
def project(X,v):return [a*v[0]+b*v[1]for a,b in X]
def closed2(x,pairs,m):return 2*sum(abs(x[i]-x[j])**m for i,j in pairs)
checks={};examples=[]
for m in [3,5]:
 a=F(cost2([0,1,-2,0,2],m),2);b=F(cost2([0,-2,1,0,2],m),2);c=F(71,20)**m
 examples.append({'m':m,'A':str(a),'B':str(b),'C':str(c),'minimax_regret_percent':float(100*min(1-c/a,1-b/c))})
assert examples[0]['A']=='46' and examples[1]['B']=='529'
contexts=[()]+list(product([-2,0,2],repeat=1))+list(product([-2,0,2],repeat=2))
count=0;tvcount=0
for n in range(1,6):
 for x in product([-1,0,1],repeat=n):
  pairs,ids=reduce4(x);r=tuple(x[i]for i in ids)
  assert cost2(x,1)==sum(abs(a-b)for a,b in zip(x,x[1:]));tvcount+=1
  for pre in contexts:
   for post in contexts:
    for m in [1,3,5]:
     assert cost2(pre+x+post,m)==closed2(x,pairs,m)+cost2(pre+r+post,m)
     assert cost2(pre+x+post,m)==cost2(tuple(reversed(pre+x+post)),m)
     count+=1
checks['finite_prefix_suffix_and_reversal']={'exact_integer_checks':count,'histories':tvcount,'prefix_suffix_choices_each':len(contexts),'m':[1,3,5],'failures':0}
checks['exact_examples']=examples
assert cost2([0,1,0],3)==2 and cost2([0,-1,0],3)==2 and cost2([0,1,0,0,-1,0],3)==10
for m in [3,5]:
 assert F(cost2([0,3,1,2,0],m),2)==3**m+1
 assert F(cost2([0,3,1],m)+cost2([1,2,0],m),2)==F(3**m+2*2**m+1,2)
checks['error_block_and_shared_endpoint_counterexamples']={'status':'PASS','separate_J3':[1,1],'joined_J3':5,'whole_vs_shared_m3':[28,22],'whole_vs_shared_m5':[244,154]}
convex=0
for _ in range(250):
 x=[F(rng.randrange(-6,7),3)for i in range(9)];y=[F(rng.randrange(-6,7),3)for i in range(9)];t=F(rng.randrange(1,10),10)
 for m in [1,2,3,5]:
  z=[t*a+(1-t)*b for a,b in zip(x,y)]
  assert cost2(z,m)<=t*cost2(x,m)+(1-t)*cost2(y,m);convex+=1
checks['convexity_arithmetic']={'exact_rational_inequalities':convex,'failures':0,'scope':'Finite checks corroborate but do not replace the stated convexity theorem and proof.'}
boundary=0;cells=0
for trial in range(120):
 X=[(rng.randrange(-3,4),rng.randrange(-3,4))for _ in range(8)]
 if trial%6==0:X=[(x,2*x)for x,y in X]
 rays={(1,0),(0,1)}
 for i in range(len(X)):
  for j in range(i):
   a=X[i][0]-X[j][0];b=X[i][1]-X[j][1]
   if not (a or b):continue
   u=(-b,a);g=gcd(*u);u=(u[0]//g,u[1]//g)
   if u[1]<0 or (u[1]==0 and u[0]<0):u=(-u[0],-u[1])
   rays.add(u)
 rays=sorted(rays,key=lambda p:atan2(p[1],p[0]))+[(-1,0)]
 pre=[(rng.randrange(-3,4),rng.randrange(-3,4))for _ in range(3)]
 post=[(rng.randrange(-3,4),rng.randrange(-3,4))for _ in range(3)]
 for left,right in zip(rays,rays[1:]):
  mid=(left[0]+right[0],left[1]+right[1]);p,ids=reduce4(project(X,mid));R=[X[i]for i in ids];cells+=1
  for v in [left,right]:
   x=project(X,v)
   for m in [1,3,5]:
    assert cost2(project(pre+X+post,v),m)==closed2(x,p,m)+cost2(project(pre+R+post,v),m);boundary+=1
checks['adjacent_cell_boundary_continuation']={'constructed_histories':120,'open_cells':cells,'exact_integer_boundary_checks':boundary,'failures':0,'scope':'Each fixed interior trace is continued at both exact rational-ray boundaries, with fixed finite paired prefixes and suffixes. Includes collinear inputs and ties.'}
positive=0
for _ in range(500):
 ac=[F(rng.randrange(0,9),3)for _ in range(5)];bc=[F(rng.randrange(0,9),3)for _ in range(5)]
 alpha=F(rng.randrange(0,9),4);beta=F(rng.randrange(0,9),4)
 for m in range(1,6):
  g=[comb(m,j)*sum(a**(m-j)*b**j for a,b in zip(ac,bc))for j in range(m+1)]
  assert all(c>=0 for c in g)
  assert sum((a*alpha+b*beta)**m for a,b in zip(ac,bc))==sum(g[j]*alpha**(m-j)*beta**j for j in range(m+1));positive+=1
checks['nonnegative_local_expansion']={'exact_rational_identities':positive,'failures':0}
anchors=[(F(1),F(0)),(F(3,5),F(4,5)),(F(0),F(1)),(F(-3,5),F(4,5))]
def dot(a,b):return a[0]*b[0]+a[1]*b[1]
sharp=0
for trial in range(100):
 H=[(F(rng.randrange(-4,5)),F(rng.randrange(-4,5)))for _ in range(5)]
 if trial%5==0:H=[(x,2*x)for x,y in H]
 if trial%10==0:H=[(F(0),F(0))]
 roots=[max(abs(dot(a,z))for z in H)for a in anchors]
 lines=[(a,r)for a,r in zip(anchors,roots)]+[((-a[0],-a[1]),r)for a,r in zip(anchors,roots)]
 vertices=set()
 for i,(a,r)in enumerate(lines):
  for b,s in lines[:i]:
   det=a[0]*b[1]-a[1]*b[0]
   if not det:continue
   z=((r*b[1]-a[1]*s)/det,(a[0]*s-r*b[0])/det)
   if all(dot(c,z)<=t for c,t in lines):vertices.add(z)
 assert vertices
 for _ in range(16):
  v=(F(rng.randrange(-4,5)),F(rng.randrange(-4,5)));chosen=[]
  for a,r in zip(anchors,roots):
   face=[z for z in vertices if dot(a,z)==r];assert face
   zl=min(face,key=lambda z:dot(v,z));zu=max(face,key=lambda z:dot(v,z));l=dot(v,zl);u=dot(v,zu)
   if l<=0<=u and u!=l:z=((u*zl[0]-l*zu[0])/(u-l),(u*zl[1]-l*zu[1])/(u-l))
   else:z=min(face,key=lambda z:abs(dot(v,z)))
   chosen.append(z)
  lower=max(abs(dot(v,z))for z in chosen);upper=max(dot(v,z)for z in vertices);truth=max(abs(dot(v,z))for z in H)
  assert lower<=truth<=upper
  assert all(max(abs(dot(a,z))for z in chosen)==r for a,r in zip(anchors,roots))
  assert all(max(dot(a,z)for z in vertices)==r for a,r in zip(anchors,roots));sharp+=1
checks['support_envelope_attainment']={'exact_rational_query_checks':sharp,'compatible_bodies':100,'unit_anchors':4,'includes_zero_and_rank_one':True,'failures':0,'scope':'Pointwise attainment over compatible seminorm support bodies, without identifying all attaining bodies as finite rainflow histories.'}
interval=0
for l in range(1,20):
 for u in range(l,25):
  h=F(2*l*u,l+u);e=F(u-l,u+l)
  assert h/F(l)-1==1-h/F(u)==e
  for j in range(101):
   truth=F(l)+F(j,100)*(u-l);assert abs(h-truth)/truth<=e;interval+=1
checks['harmonic_minimax']={'exact_rational_interval_checks':interval,'failures':0}
regret=0
for _ in range(300):
 lo=[F(rng.randrange(0,10),3)for _ in range(5)];hi=[a+F(rng.randrange(0,10),3)for a in lo]
 truth=[a+F(rng.randrange(0,11),10)*(b-a)for a,b in zip(lo,hi)]
 for j in range(5):
  comp=max(hi[:j]+hi[j+1:]);bound=max(F(0),1-lo[j]/comp)if comp else F(0)
  obs=max(F(0),1-truth[j]/max(truth))if max(truth)else F(0)
  assert obs<=bound;regret+=1
checks['candidate_regret']={'exact_rational_checks':regret,'failures':0}
wave=0
for _ in range(400):
 x=[rng.uniform(-2,2)for _ in range(12)];y=[rng.uniform(-2,2)for _ in x];e=[a-b for a,b in zip(x,y)]
 ep=max(map(abs,e));tv=sum(abs(a-b)for a,b in zip(e,e[1:]))
 for m in [1,1.5,3,5]:
  J=cost2(e,m)/2;delta=((2*ep)**(m-1)*tv/2)**(1/m)
  assert J<=delta**m+1e-10
  assert abs((cost2(x,m)/2)**(1/m)-(cost2(y,m)/2)**(1/m))<=delta+1e-10;wave+=1
checks['complete_error_bound']={'checks':wave,'exponents':[1,1.5,3,5],'failures':0}
out={'checks':checks}
(V/'mathematical_identities.json').write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(out,ensure_ascii=False))
