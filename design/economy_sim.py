import random,json,statistics as st
# --- economy under test ---
import sys
TOYS=[
 dict(tier=1,value=40,hp=60,chunks=25,carry=1),
 dict(tier=2,value=110,hp=190,chunks=37,carry=1),
 dict(tier=3,value=300,hp=600,chunks=53,carry=2),
 dict(tier=4,value=800,hp=1800,chunks=80,carry=2),
 dict(tier=5,value=2100,hp=5400,chunks=106,carry=3),
 dict(tier=6,value=5500,hp=16000,chunks=137,carry=3),
 dict(tier=7,value=14000,hp=48000,chunks=175,carry=4),
]
UP={
 'hammer':dict(base=30,g=1.9,max=16),
 'claw':dict(base=45,g=1.9,max=6),
 'bag':dict(base=35,g=1.8,max=10),
 'buyer':dict(base=80,g=2.1,max=10)}
UNLOCK=[0,150,1800,8000,28000,100000,320000]
BONUS=[[.005],[.005],[.01],[.01],[.02],[.025],[.04]] # first win per shelf; the sim does not count it
# traits: (one in, value). sizes: (one in, value, health). Same numbers as Economy.luau
TRAITS=dict(poisonous=(60,1.25),zombified=(70,1.3),frozen=(85,1.4),candied=(100,1.5),fiery=(120,1.75),electric=(160,2),
 shadow=(220,2.5),golden=(300,3.5),emerald=(450,5),diamond=(800,8),rainbow=(1500,12),galaxy=(3000,20))
SIZES=dict(small=(15,1,.65),large=(20,1.2,1.15),tiny=(50,1.3,.4),huge=(80,1.8,1.3),colossal=(500,4,1.6))
SHELF=4      # toys on show, each with its own roll
AIM=.75      # how often the player gets the best toy on the shelf instead of a random one
VARIANTS='--plain' not in sys.argv
def roll(r):
  v=h=1
  x=r.random()
  for n,a in TRAITS.values():
    x-=1/n
    if x<0: v*=a; break
  x=r.random()
  for n,a,b in SIZES.values():
    x-=1/n
    if x<0: v*=a; h=b; break
  return v,h
def prize(r):
  if not VARIANTS: return 1,1
  shelf=[roll(r) for _ in range(SHELF)]
  return max(shelf,key=lambda t:(t[0],-t[1])) if r.random()<AIM else shelf[0]
VR=random.Random(99)
_all=[prize(VR) for _ in range(200000)]
MEAN=(sum(v for v,_ in _all)/len(_all),sum(h for _,h in _all)/len(_all)) # for judging what to buy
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
def cycle(t,u,sd,r,mean=False):
  T=9+2.2*(2+t['carry'])       # aim + beats
  q=grab(t,u['claw'],sd,r)
  if q==0: return T+2, t['value']*SLIP*buyer(u['buyer']),q
  v,h=MEAN if mean else prize(r)
  hits=-(-t['hp']*h//P(u['hammer'])); T+=3+hits*SWING*1.25
  trips=-(-t['chunks']//bag(u['bag'])); T+=trips*7+t['chunks']*.12
  return T,t['value']*v*MULT[q]*buyer(u['buyer']),q
def ev(ti,u,sd,seed=1):
  r=random.Random(seed);A=[cycle(TOYS[ti],u,sd,r,True) for _ in range(150)]
  return sum(a[1] for a in A)/sum(a[0] for a in A)
def cost(k,l):
  c=round(UP[k]['base']*UP[k]['g']**l/5)*5
  return c*2 if c>=500 else c # the 2026-12-22 retune
def play(sd,seed,log=False,maxT=12*3600):
  r=random.Random(seed);u=dict(hammer=0,claw=0,bag=0,buyer=0);tier=0;c=0;T=0;ev_=[];n=0;spent=0;cache=CACHE.setdefault(sd,{})
  def E(ti,u):
    k=(ti,tuple(u.values()))
    if k not in cache: cache[k]=ev(ti,u,sd)
    return cache[k]
  while T<maxT:
    best=max(range(tier+1),key=lambda i:E(i,u))
    dt,g,q=cycle(TOYS[best],u,sd,r);T+=dt+3;c+=g;n+=1
    while True:
      cur=max(E(i,u) for i in range(tier+1));o=[]
      for k in UP:
        if u[k]<UP[k]['max']:
          v=dict(u);v[k]+=1;gain=max(E(i,v) for i in range(tier+1))-cur
          o.append((cost(k,u[k])/max(gain,1e-6),k,cost(k,u[k])))
      if tier<6: o.append((UNLOCK[tier+1]/max(.35*cur,1e-6),'tier',UNLOCK[tier+1]))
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
  print('traits and sizes',('on: average value x%.2f, health x%.2f'%MEAN) if VARIANTS else 'off')
  for name,sd in [('casual',.13),('average',.08),('sharp',.045)]:
    R=[play(sd,s) for s in range(8)]
    med=lambda f:round(st.median(f(x) for x in R),1)
    tt=lambda x,k:next((t for t,e in x[1] if e==k),999)
    print(name,'first',med(lambda x:x[1][0][0]),*['T%d %s'%(i,med(lambda x:tt(x,'TIER%d'%i))) for i in (2,3,4,5,6,7)],'done',med(lambda x:x[0]/60),'grabs',med(lambda x:x[2]),'maxgap',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:]))))
    rr=random.Random(5);g=[grab(TOYS[0],0,sd,rr) for _ in range(9999)];g3=[grab(TOYS[6],6,sd,rr) for _ in range(9999)]
    print('   T1 claw0 slip/win/clean/perfect',[round(g.count(i)/9999,2) for i in range(4)],' T7 claw6',[round(g3.count(i)/9999,2) for i in range(4)])
  print([ (round(t,1),e) for t,e in play(.08,3)[1]])
