import math,random,json,pathlib,statistics as st
# --- economy under test ---
import sys
TOYS=[
 dict(tier=1,value=120,hp=60,chunks=25,squeezes=1,play=10),
 dict(tier=2,value=330,hp=190,chunks=37,squeezes=1,play=25),
 dict(tier=3,value=900,hp=600,chunks=53,squeezes=2,play=65),
 dict(tier=4,value=2400,hp=1800,chunks=80,squeezes=2,play=170),
 dict(tier=5,value=6300,hp=5400,chunks=106,squeezes=3,play=450),
 dict(tier=6,value=16500,hp=16000,chunks=137,squeezes=3,play=1150),
 dict(tier=7,value=42000,hp=48000,chunks=175,squeezes=4,play=2900),
]
UP={
 'hammer':dict(base=30,g=1.9,max=16),
 'claw':dict(base=45,g=1.9,max=6),
 'bag':dict(base=35,g=1.8,max=10),
 'buyer':dict(base=80,g=2.1,max=10)}
UNLOCK=[0,75,900,4000,42000,150000,320000] # next rarity, once the claw machine is at stage 3
STAGE=[[30,45],[360,540],[1600,2400],[5600,8400],[60000,90000],[192000,288000],[240000,360000]] # stages 2 and 3
STAGE_VALUE=[1,1.05,1.1] # what toys from that stage are worth; rarities already passed are at stage 3
BONUS=[[.005],[.005],[.01],[.01],[.02],[.025],[.04]] # first win per shelf; the sim does not count it
# traits and sizes: (one in, value, health on the breaking power). Same numbers as Economy.luau
TRAITS=dict(poisonous=(60,1.5,1.1),zombified=(70,1.6,1.15),frozen=(85,1.8,1.2),candied=(100,2,1.2),fiery=(120,2.3,1.3),electric=(160,2.75,1.4),
 shadow=(220,3.25,1.5),golden=(300,5,1.6),emerald=(450,6,1.8),diamond=(800,9,2),rainbow=(1500,13,2.25),galaxy=(3000,22,2.5))
SIZES=dict(small=(15,1.2,.65),large=(20,1.5,1.15),tiny=(50,1.75,.4),huge=(80,2.5,1.3),colossal=(500,5,1.6))
# hardness of each voxel kind, averaged over every toy of a shelf (shared/Breaking)
MATERIALS=dict(Plastic=1,Trim=1,Metal=1.8,Rubber=1.4,Neon=.85,Glass=.6)
def hardness():
  by={}
  for f in sorted(pathlib.Path(__file__).resolve().parent.parent.glob('src/shared/Toys/*.json')):
    t=json.loads(f.read_text()); s=n=0
    for b in t['blocks']:
      kind=t['palette'][b[6]-1]['kind']
      if kind!='Gem': v=b[3]*b[4]*b[5]; s+=v*MATERIALS.get(kind,1); n+=v
    by.setdefault(t['rarity'],[]).append(s/n)
  return [sum(by[r])/len(by[r]) for r in ('Common','Uncommon','Rare','Epic','Legendary','Mythic','Divine')]
HARD=hardness()
PIT=13       # toys in the machine, each with its own roll
FRESH=2      # plain toys swapped for new ones after a win, besides the one won
AIM=.75      # how often the player goes for the best toy in the machine instead of any
VARIANTS='--plain' not in sys.argv
def roll(r):
  v=h=1
  x=r.random()
  for n,a,b in TRAITS.values():
    x-=1/n
    if x<0: v*=a; h*=b; break
  x=r.random()
  for n,a,b in SIZES.values():
    x-=1/n
    if x<0: v*=a; h*=b; break
  return v,h
def stock(r): return [roll(r) for _ in range(PIT)]
def prize(r,pit,kept=True): # kept: the arrows left the claw over the toy it was aimed at
  if not VARIANTS: return 1,1
  i=max(range(PIT),key=lambda i:(pit[i][0],-pit[i][1])) if kept and r.random()<AIM else r.randrange(PIT)
  won=pit[i]; pit[i]=roll(r)
  for _ in range(FRESH):
    plain=[j for j in range(PIT) if j!=i and pit[j]==(1,1)]
    if plain: pit[r.choice(plain)]=roll(r)
  return won
VR=random.Random(99); _pit=stock(VR)
_all=[prize(VR,_pit) for _ in range(100000)]
MEAN=(sum(v for v,_ in _all)/len(_all),sum(h for _,h in _all)/len(_all)) # for judging what to buy
_any=[roll(VR) for _ in range(100000)]
ANY=(sum(v for v,_ in _any)/1e5,sum(h for _,h in _any)/1e5) # a toy nobody chose
P=lambda l:10*1.45**l
# smash tools a player also buys, same numbers as Tools.luau: (cost, power, interval, cooldown), cheapest first
TOOLS=[(0,1,.55,0),(120,.55,.25,0),(350,2.4,.9,0),(600,.8,.25,0),(900,.6,.15,0),(1300,4.5,1,0),(1800,9,.5,6),(2500,12,.5,6),
 (3500,8,.5,5),(4500,1.6,.5,10),(6000,6,1.2,0),(7000,16,.5,10),(36000,30,.5,25),(60000,80,1,45)]
def speed(n): # damage a second in hammer swings: the best tool to spam, plus the big ones as they recharge
  own=TOOLS[:n+1]
  return (max(p/max(i,SWING) for _,p,i,c in own if not c)+.6*sum(p/c for _,p,i,c in own if c))*SWING
# seconds walking and in menus, which made the old sim far too kind: to the claw and paying, to the pad, to the parts
WALK=dict(claw=6,pad=4,parts=4)
HUMAN=1.25 # assumption: reading, missed pickups. Correct it once real timings are recorded
SWING=.55
bag=lambda l:[220,330,460,600,750,950,1200,1500,1900,2400,3000][l]/8 # Economy.luau capacities, in chunks of 8 voxels
buyer=lambda l:1+.10*l
perfect=lambda l:.060+.006*l
good=lambda l:.150+.015*l
DOTS=(.72,1.15) # seconds per circle
PATH=(.1,.2) # board units off the line
GAMES=True # False: rings only, as before 2026-12-22
AIM_PERFECT,AIM_GOOD=.32,.7 # studs off the toy's centre, before claw upgrades
STUDS=4      # how many studs off a player aims per second they press off the beat
MULT={1:1.0,2:1.10,3:1.25}
# arrow drift, between the drop and the grab. Same numbers as Economy.Drift
DRIFT=dict(cards=4,blank=.25,gold=.08,goldValue=.25,push=1,goldPush=1.8,tierGrow=.05,steady=.06,bracePerfect=.8,braceGood=.5,perfect=.08,good=.18)
DRIFTS='--still' not in sys.argv
CELLS=[(x,z) for z in (-2.5,-.25) for x in (-4.4,-2.2,0,2.2,4.4)]+[(0,2.05),(2.2,2.05),(4.4,2.05)] # Config.Claw.Cells
RAILS=(4.9,3) # Config.Claw.Range
def drift(t,claw,sd,r,off):
  # returns how far off a toy the claw lands, whether it is still the toy aimed at, and the gold arrows' multiplier
  D=DRIFT; grow=perfect(claw)/perfect(0); i=r.randrange(len(CELLS)); a=r.random()*math.tau; v=1
  x,z=CELLS[i][0]+math.cos(a)*off,CELLS[i][1]+math.sin(a)*off
  for _ in range(D['cards']):
    c=r.random()
    if c<D['blank']: continue
    s=D['push']*(1+D['tierGrow']*(t['tier']-1))*(1-D['steady']*claw)
    if c<D['blank']+D['gold']: s*=D['goldPush']; v+=D['goldValue']
    e=abs(r.gauss(0,sd)); s*=1-(D['bracePerfect'] if e<=D['perfect']*grow else D['braceGood'] if e<=D['good']*grow else 0)
    dx,dz=r.choice(((1,0),(-1,0),(0,1),(0,-1)))
    x,z=max(-RAILS[0],min(RAILS[0],x+dx*s)),max(-RAILS[1],min(RAILS[1],z+dz*s))
  j=min(range(len(CELLS)),key=lambda j:math.dist(CELLS[j],(x,z)))
  return math.dist(CELLS[j],(x,z)),j==i,v
CACHE={}
def grab(t,claw,sd,r):
  grow=perfect(claw)/perfect(0)
  off,kept,gold=abs(r.gauss(0,sd*STUDS)),True,1
  if DRIFTS: off,kept,gold=drift(t,claw,sd,r,off)
  pts=2 if off<=AIM_PERFECT*grow else 1 if off<=AIM_GOOD*grow else 0
  # one of three timing games, equally often (never twice running, which evens out the same)
  game=r.choice(('rings','dots','path')) if GAMES else 'rings'
  n=t['squeezes'] if game=='rings' else t['squeezes']*2+1
  for _ in range(n):
    if game=='rings': e,p,g=abs(r.gauss(0,sd)),perfect(claw),good(claw)
    # guesses until people have played them: seconds per circle, and units off the line per stretch
    elif game=='dots': e,p,g=r.gauss(.36+3.3*sd,1.7*sd),DOTS[0]*grow,DOTS[1]*grow
    else: e,p,g=abs(r.gauss(.03+.4*sd,.4*sd)),PATH[0]*grow,PATH[1]*grow
    pts+=2 if e<=p else 1 if e<=g else 0
  f=pts/(2*(1+n))
  return (3 if f==1 else 2 if f>=.6 else 1),kept,gold
def cycle(t,u,sd,r,pit=None,stage=1):
  T=WALK['claw']+7+(3.6 if DRIFTS else 0)+1.5+.8*(t['squeezes']-1)+8 # walk, aim, arrows, drop and squeezes, reveal
  q,kept,gold=grab(t,u['claw'],sd,r)
  v,h=prize(r,pit,kept) if pit else MEAN if kept else ANY
  hits=-(-t['hp']*HARD[t['tier']-1]*h//(P(u['hammer'])*speed(u.get('tools',0)))); T+=WALK['pad']+hits*SWING*1.25
  trips=-(-t['chunks']//bag(u['bag'])); T+=WALK['parts']+trips*10+t['chunks']*.15
  T*=HUMAN
  return T,t['value']*v*STAGE_VALUE[stage-1]*MULT[q]*gold*buyer(u['buyer'])-t['play'],q
def ev(ti,u,sd,stage=1,seed=1):
  r=random.Random(seed);A=[cycle(TOYS[ti],u,sd,r,stage=stage) for _ in range(150)]
  return sum(a[1] for a in A)/sum(a[0] for a in A)
def cost(k,l):
  c=round(UP[k]['base']*UP[k]['g']**l/5)*5
  c=c*2 if c>=500 else c # the 2026-12-22 retune
  return c if c<10000 else c*3 if c<100000 else c*2 # late prices, raised with the payouts
SHELF=[10,10,10,9,4,4,3]
def play(sd,seed,log=False,maxT=12*3600):
  r=random.Random(seed);u=dict(hammer=0,claw=0,bag=0,buyer=0,tools=0);tier=0;stage=1;c=0;T=0;ev_=[];n=0;bonus=0;got=[0]*7;pits=[stock(r) for _ in TOYS];cache=CACHE.setdefault(sd,{})
  def E(ti,u):
    s=3 if ti<tier else stage
    k=(ti,s,tuple(u.values()))
    if k not in cache: cache[k]=ev(ti,u,sd,s)
    return cache[k]
  while T<maxT:
    best=max((i for i in range(tier+1) if i==0 or c>=TOYS[i]['play']),key=lambda i:E(i,u))
    dt,g,q=cycle(TOYS[best],u,sd,r,pits[best],3 if best<tier else stage);T+=dt;n+=1
    # first win of each toy adds its sell bonus (ten a shelf at first, fewer higher up)
    paid=(g+TOYS[best]['play'])*(1+bonus)-TOYS[best]['play'];c+=paid
    if got[best]<SHELF[best] and r.random()<.7: got[best]+=1;bonus+=BONUS[best][0]
    if best==0 and c-paid<TOYS[0]['play']: c+=TOYS[0]['play'] # broke players play Common for free
    while True:
      cur=max(E(i,u) for i in range(tier+1));o=[]
      for k in UP:
        if u[k]<UP[k]['max']:
          v=dict(u);v[k]+=1;gain=max(E(i,v) for i in range(tier+1))-cur
          o.append((cost(k,u[k])/max(gain,1e-6),k,cost(k,u[k])))
      if u['tools']+1<len(TOOLS):
        v=dict(u);v['tools']+=1;gain=max(E(i,v) for i in range(tier+1))-cur;price=TOOLS[v['tools']][0]
        o.append((price/max(gain,cur*.01),'tools',price))
      # one path at the sign: two stages, then the next rarity. People want the rarity, so a stage is
      # judged by the whole way there; the last machine's stages only by their value.
      if stage<3 or tier<6:
        step=STAGE[tier][stage-1] if stage<3 else UNLOCK[tier+1]
        way=sum(STAGE[tier][stage-1:])+(UNLOCK[tier+1] if tier<6 else 0)
        o.append((way/max((.35 if tier<6 else .05*(3-stage))*cur,1e-6),'sign',step))
      if not o: return T,ev_,n
      _,k,p=min(o)
      if c<p: 
        aff=[x for x in o if x[2]<=c and x[2]<p*.35]
        if not aff: break
        _,k,p=min(aff)
      c-=p
      if k=='sign' and stage<3: stage+=1;ev_.append((T/60,'stage%d.%d'%(tier+1,stage)))
      elif k=='sign': tier+=1;stage=1;ev_.append((T/60,'TIER%d'%(tier+1)))
      else: u[k]+=1;ev_.append((T/60,k+str(u[k])))
  return T,ev_,n
if __name__=='__main__':
  print('traits and sizes',('on: average value x%.2f, health x%.2f'%MEAN) if VARIANTS else 'off')
  for name,sd in [('casual',.13),('average',.08),('sharp',.045)]:
    R=[play(sd,s) for s in range(8)]
    med=lambda f:round(st.median(f(x) for x in R),1)
    tt=lambda x,k:next((t for t,e in x[1] if e==k),999)
    print(name,'gap before T7',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:]) if b[0]<=tt(x,'TIER7'))),'first',med(lambda x:x[1][0][0]),*['T%d %s'%(i,med(lambda x:tt(x,'TIER%d'%i))) for i in (2,3,4,5,6,7)],'done',med(lambda x:x[0]/60),'grabs',med(lambda x:x[2]),'maxgap',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:]))))
    rr=random.Random(5);g=[grab(TOYS[0],0,sd,rr)[0] for _ in range(9999)];g3=[grab(TOYS[6],6,sd,rr)[0] for _ in range(9999)]
    if DRIFTS:
      for t,c in ((0,0),(6,0),(6,6)):
        d=[grab(TOYS[t],c,sd,rr)[1:] for _ in range(9999)]; print('   T%d claw%d lands on the toy aimed at %.0f%%, gold x%.3f'%(t+1,c,sum(k for k,_ in d)/99.99,sum(g for _,g in d)/9999))
    print('   T1 claw0 win/clean/mint',[round(g.count(i)/9999,2) for i in (1,2,3)],' T7 claw6',[round(g3.count(i)/9999,2) for i in (1,2,3)])
  print([ (round(t,1),e) for t,e in play(.08,3)[1]])
