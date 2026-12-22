import random,json,statistics as st
# --- economy under test ---
TOYS=[ # tier,value(coins, all parts),hp,chunks,extra carry beats
 dict(tier=1,value=40,hp=60,chunks=24,carry=1),
 dict(tier=2,value=110,hp=190,chunks=36,carry=1),
 dict(tier=3,value=300,hp=600,chunks=54,carry=2),
 dict(tier=4,value=800,hp=1800,chunks=80,carry=2)]
UP={
 'hammer':dict(base=30,g=1.9,max=10),
 'claw':dict(base=45,g=1.9,max=6),
 'bag':dict(base=35,g=1.8,max=6),
 'buyer':dict(base=80,g=2.1,max=6)}
UNLOCK=[0,150,900,4000]
BONUS=[[.02,.02],[.03,.03],[.05,.05],[.08,.12]] # per toy on each shelf, first win only
P=lambda l:10*1.45**l
SWING=.55
bag=lambda l:20+12*l
buyer=lambda l:1+.10*l
perfect=lambda l:.060+.006*l
good=lambda l:.150+.015*l
MULT={0:0,1:1.0,2:1.10,3:1.25}
CACHE={}
SLIP=.15
def grab(t,claw,sd,r):
  n=2+t['carry']; pts=0
  for _ in range(n):
    e=abs(r.gauss(0,sd)); pts+=2 if e<=perfect(claw) else 1 if e<=good(claw) else 0
  f=pts/(2*n)
  return 0 if f<.34 else 3 if f==1 else 2 if f>=.67 else 1
def cycle(t,u,sd,r):
  T=9+2.2*(2+t['carry'])       # aim + beats
  q=grab(t,u['claw'],sd,r)
  if q==0: return T+2, t['value']*SLIP*buyer(u['buyer']),q
  hits=-(-t['hp']//P(u['hammer'])); T+=3+hits*SWING*1.25
  trips=-(-t['chunks']//bag(u['bag'])); T+=trips*7+t['chunks']*.12
  return T,t['value']*MULT[q]*buyer(u['buyer']),q
def ev(ti,u,sd,seed=1):
  r=random.Random(seed);A=[cycle(TOYS[ti],u,sd,r) for _ in range(400)]
  return sum(a[1] for a in A)/sum(a[0] for a in A)
def cost(k,l): return round(UP[k]['base']*UP[k]['g']**l/5)*5
def play(sd,seed,log=False,maxT=4*3600):
  r=random.Random(seed);u=dict(hammer=0,claw=0,bag=0,buyer=0);tier=0;c=0;T=0;ev_=[];n=0;spent=0;won={};cache=CACHE.setdefault(sd,{})
  def E(ti,u):
    k=(ti,tuple(u.values()))
    if k not in cache: cache[k]=ev(ti,u,sd)
    return cache[k]
  while T<maxT:
    best=max(range(tier+1),key=lambda i:E(i,u))
    dt,g,q=cycle(TOYS[best],u,sd,r);T+=dt+3;n+=1
    if q: i=r.randrange(2);won[(best,i)]=BONUS[best][i]
    c+=g*(1+sum(won.values()))
    while True:
      cur=max(E(i,u) for i in range(tier+1));o=[]
      for k in UP:
        if u[k]<UP[k]['max']:
          v=dict(u);v[k]+=1;gain=max(E(i,v) for i in range(tier+1))-cur
          o.append((cost(k,u[k])/max(gain,1e-6),k,cost(k,u[k])))
      if tier<3: o.append((UNLOCK[tier+1]/max(.35*cur,1e-6),'tier',UNLOCK[tier+1]))
      if not o: return T,ev_,n
      _,k,p=min(o)
      if c<p: 
        aff=[x for x in o if x[2]<=c and x[2]<p*.35]
        if not aff: break
        _,k,p=min(aff)
      c-=p
      if k=='tier': tier+=1;ev_.append((T/60,'TIER%d'%(tier+1)))
      else: u[k]+=1;ev_.append((T/60,k+str(u[k])))
  return T,ev_,n
if __name__=='__main__':
  for name,sd in [('casual',.13),('average',.08),('sharp',.045)]:
    R=[play(sd,s) for s in range(30)]
    med=lambda f:round(st.median(f(x) for x in R),1)
    tt=lambda x,k:next((t for t,e in x[1] if e==k),999)
    print(name,'first',med(lambda x:x[1][0][0]),*['T%d %s'%(i,med(lambda x:tt(x,'TIER%d'%i))) for i in (2,3,4)],'done',med(lambda x:x[0]/60),'grabs',med(lambda x:x[2]),'maxgap',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:]))))
    rr=random.Random(5);g=[grab(TOYS[0],0,sd,rr) for _ in range(9999)];g3=[grab(TOYS[3],6,sd,rr) for _ in range(9999)]
    print('   T1 claw0 slip/win/clean/perfect',[round(g.count(i)/9999,2) for i in range(4)],' T4 claw6',[round(g3.count(i)/9999,2) for i in range(4)])
  print([ (round(t,1),e) for t,e in play(.08,3)[1]])
