import math,random,json,pathlib,re,statistics as st
# --- economy under test ---
import sys
TOYS=[
 dict(tier=1,value=120,hp=75,chunks=25,play=10),
 dict(tier=2,value=420,hp=190,chunks=37,play=25),
 dict(tier=3,value=1100,hp=600,chunks=53,play=65),
 dict(tier=4,value=3100,hp=1800,chunks=80,play=170),
 dict(tier=5,value=8400,hp=5400,chunks=106,play=450),
 dict(tier=6,value=22000,hp=16000,chunks=137,play=1150),
 dict(tier=7,value=60000,hp=48000,chunks=175,play=2900),
]
# upgrade prices and weapon damage are read from the game, so there is no second copy to keep
LUAU=(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Economy.luau').read_text()
INCOME=[float(x) for x in re.search(r'Economy\.Income = \{(.*?)\}',LUAU).group(1).split(',')]
def price(tier,minutes):
  coins=INCOME[tier-1]*minutes; step=max(5,10**(math.floor(math.log10(coins))-1))
  return math.floor(coins/step+.5)*step
def prices(name):
  body=re.search(r'%s = \{\s*price = \{(.*?\})\s*,?\s*\},?\n'%name,LUAU,re.S).group(1)
  return [price(int(t),float(m)) for t,m in re.findall(r'\{ (\d), ([\d.]+) \}',body)]
def start(name): return int(re.search(r'Economy\.Start = \{.*?\b%s = (?:\{ \w+ = )?(\d+)'%name,LUAU,re.S).group(1))
def values(name): return [float(x) for x in re.search(r'\b%s = \{([^}]*)\}'%name,LUAU).group(1).split(',')]
def one(name): return float(re.search(r'\b%s = ([\d.]+)'%name,LUAU).group(1))
UP={k:prices(k) for k in ('claw','bag','buyer','magnet','core','frenzy')}
WEAPON,DAMAGE=prices(r'Economy\.Weapon'),values('damage')
CATCH,BIG,RECHARGE=one('catchUp'),one('bigHit'),one('recharge')
# the Core's share and bonus, and claw tickets. --before leaves out the bonus and every ticket
BEFORE='--before' in sys.argv
SHARE,CORE_BONUS=one('CoreShare'),1 if BEFORE else one('CoreBonus')
TICKETS=re.search(r'Economy\.Tickets = \{(.*?)\n\}',LUAU,re.S).group(1)
def ticket(name): return float(re.search(r'\b%s = (\d+)'%name,TICKETS).group(1))
CHANCE=[float(x) for x in re.search(r'chance = \{([^}]*)\}',TICKETS).group(1).split(',')]
START,EVERY=ticket('start'),ticket('premium' if '--premium' in sys.argv else 'every')
# charms: one Core in so many holds one of its row's four. Finding one pays, a full row pays once and doubles its powers. --no-charms leaves them out
_c=re.search(r'Economy\.Charms = \{(.*?)\n\}',LUAU,re.S).group(1)
CHARM=0 if '--no-charms' in sys.argv else 1/float(re.search(r'chance = 1 / (\d+)',_c).group(1))
# the build buttons (docs/areas/tycoon.md): prices, what each waits for, and the gear bought at each. The Toy
# Cannon is not in this sim, nor is what comes after it. --no-builds starts with a finished Arcade
_b=re.search(r'Economy\.Builds = \{(.*?)\n\}',LUAU,re.S).group(1)
BUILD={k:float(v) for k,v in re.findall(r'\b([a-z]\w*) = (\d+)',_b)}
BUILD.update({k:price(int(t),float(m)) for k,t,m in re.findall(r'\b([a-z]\w*) = Economy\.price\((\d), ([\d.]+)\)',_b)})
_l=(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Builds.luau').read_text()
AFTER={i:re.findall(r'"(\w+)"',a) for i,a in re.findall(r'\{ id = "(\w+)".*?after = \{(.*?)\}',_l)}
BUILDS=[] if '--no-builds' in sys.argv else [i for i in AFTER if i in BUILD and i!='rebirth']
AT=dict(claw='bench',magnet='bench',core='bench',frenzy='bench',bag='bags',buyer='buyer') if BUILDS else {}
STROLL=6 # seconds to walk to a button and watch it
CHARM_PAY,CHARM_FIND=[[float(x) for x in re.findall(r'[A-Z]\w+ = (\d+)',re.search(r'\b%s = \{(.*?)\}'%k,_c).group(1))] for k in ('coins','find')]
# what a point of each power is worth in coins, by eye: full for sales and toys, part of it for the rest
WORTH=dict(sales=1,secondToy=1,damage=.6,bigHit=.8,recharge=.3,frenzyValue=.3,frenzyFill=.2,gold=.3,traits=.35,sizes=.25,crew=.2,core=.25,ticketKeep=.3,ticketTime=.2,bag=.1,reach=.1,frenzyTime=.02)
_p=re.findall(r'\{ "\w+", "[^"]+", "(\w+)", ([\d.]+),',(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Charms.luau').read_text())
CHARM_POWER=[sum(WORTH[k]*float(v) for k,v in _p[i:i+4])/4 for i in range(0,28,4)] # an average charm of each row
def charmed(have): return 1+sum(n*p*(2 if n==4 else 1) for n,p in zip(have,CHARM_POWER))
UNLOCK=[0,300,650,3500,52000,220000,600000] # next rarity, once the claw machine is at stage 3
STAGE=[[30,45],[250,400],[1300,2000],[4800,7200],[75000,110000],[280000,420000],[450000,670000]] # stages 2 and 3
STAGE_VALUE=[1,1.05,1.1] # what toys from that stage are worth; rarities already passed are at stage 3
BONUS=[[.005],[.005],[.01],[.01],[.01],[.0125],[.015]] # first win per shelf; the sim does not count it
# traits and sizes: (one in, value, health on the breaking power). Traits are read from Economy.luau; sizes are the same numbers
TRAITS={k:(float(n),float(v),float(h)) for k,n,v,h in re.findall(r'(\w+) = \{ oneIn = ([\d.]+), value = ([\d.]+), health = ([\d.]+) \}',re.search(r'Economy\.Traits = \{(.*?)\n\}',LUAU,re.S).group(1))}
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
_w=sum(1/n for n,_,_ in TRAITS.values()); TRAIT=[sum(e[k]/e[0] for e in TRAITS.values())/_w for k in (1,2)] # what a trait for all is worth, and its breaking power
# smash tools a player also buys, read from Tools.luau: (cost, power, interval, cooldown), cheapest first
TOOLS=[]
for body in re.split(r'\{ id = "',(LUAU_TOOLS:=(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Tools.luau').read_text()))[1:]:
  if body.startswith('fists'): continue # the sim starts with the hammer
  n={k:float(v) for k,v in re.findall(r'\b(cost|power|interval|cooldown|bites) = ([\d.]+)',body.split(' },')[0])}
  TOOLS.append((n['cost'],n['power']*n.get('bites',1),n['interval'],n['cooldown']))
TOOLS.sort()
def hit(i,l): # what weapon i does a second at level l; the big ones are only out of recharge now and then
  _,p,every,cool=TOOLS[i]; tier=l//4
  if cool: return .6*p*DAMAGE[l]/(cool*(1-RECHARGE*tier))
  return p*DAMAGE[l]*(1+BIG*tier)/max(every,SWING)
def dps(levels,frenzy=0): # the best weapon to spam, plus the big ones. A longer frenzy is a rough guess
  spam=max(hit(i,l) for i,l in enumerate(levels) if not TOOLS[i][3])
  return (spam+sum(hit(i,l) for i,l in enumerate(levels) if TOOLS[i][3]))*(1+.012*frenzy)
# seconds walking and in menus, which made the old sim far too kind: to the claw and paying, to the pad, to the parts
WALK=dict(claw=6,pad=4,parts=4)
HUMAN=1.25 # assumption: reading, missed pickups. Correct it once real timings are recorded
SWING=.55
CAPACITY,SELL,REACH,PULL,CORE=(values(k) for k in ('capacity','sellMultiplier','reach','pull','coreValue'))
bag=lambda l:CAPACITY[l]/8 # in chunks of 8 voxels
buyer=lambda l:SELL[l]
AIM_PERFECT,AIM_GOOD=.32,.7 # studs off the toy's centre, before claw upgrades
STUDS=4      # how many studs off a player aims, for each second of `sd`
MULT={1:1.0,2:1.10,3:1.25}
# the cards between the drop and the grab. Same numbers as Economy.Drift; the deck is read from the game
DRIFT=dict(cards=5,push=1,bigPush=2.4,goldPush=1.8,goldValue=.25,tierGrow=.05,steady=.06)
DECK={i:float(c) for i,c in re.findall(r'\{ id = "(\w+)", name = "[^"]*", chance = ([\d.]+) \}',(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Economy.luau').read_text().split('Economy.Drift = {')[1])}
# a trait for all is worth its average value, against what a random toy has anyway; a twin adds a random toy
DRIFTS='--still' not in sys.argv
CELLS=[(x,z) for z in (-2.5,-.25) for x in (-4.4,-2.2,0,2.2,4.4)]+[(0,2.05),(2.2,2.05),(4.4,2.05)] # Config.Claw.Cells
RAILS=(4.9,3) # Config.Claw.Range
def drift(t,claw,r,off):
  # returns how far off a toy the claw lands, whether it is still the toy aimed at, and what the cards multiply the pay by
  D=DRIFT; i=r.randrange(len(CELLS)); a=r.random()*math.tau; gold,more,trait=1,0,False; kept=True
  x,z=CELLS[i][0]+math.cos(a)*off,CELLS[i][1]+math.sin(a)*off
  near=lambda:min(range(len(CELLS)),key=lambda j:math.dist(CELLS[j],(x,z)))
  for k in r.choices(list(DECK),list(DECK.values()),k=D['cards']):
    if k in ('push','big','gold'):
      s=D['push']*(1+D['tierGrow']*(t['tier']-1))*(1-D['steady']*claw)*{'big':D['bigPush'],'gold':D['goldPush']}.get(k,1)
      if k=='gold': gold+=D['goldValue']
      dx,dz=r.choice(((1,0),(-1,0),(0,1),(0,-1)))
      x,z=max(-RAILS[0],min(RAILS[0],x+dx*s)),max(-RAILS[1],min(RAILS[1],z+dz*s))
    elif k=='magnet': x,z=CELLS[near()]
    elif k=='twister': x,z=r.uniform(-RAILS[0],RAILS[0]),r.uniform(-RAILS[1],RAILS[1])
    elif k=='scramble': kept=False
    elif k=='trait': trait=True
    elif k=='twin': more=1
  j=near()
  return math.dist(CELLS[j],(x,z)),kept and j==i,gold,more,trait
CACHE={}
def grab(t,claw,sd,r):
  # the grade, whether it is the toy aimed at, what gold multiplies by, toys more, whether all had a trait
  off,kept,gold,more,trait=abs(r.gauss(0,sd*STUDS)),True,1,0,False
  if DRIFTS: off,kept,gold,more,trait=drift(t,claw,r,off)
  return (3 if off<=AIM_PERFECT*REACH[claw] else 2 if off<=AIM_GOOD*REACH[claw] else 1),kept,gold,more,trait
def cycle(t,u,sd,r,pit=None,stage=1):
  T=WALK['claw']+7+(4.6 if DRIFTS else 0)+1+8 # walk, aim, cards, drop and grab, reveal
  q,kept,gold,more,trait=grab(t,u['claw'],sd,r)
  v,h=prize(r,pit,kept) if pit else MEAN if kept else ANY
  if trait: v,h=max(v,TRAIT[0]),max(h,TRAIT[1])
  v+=more*ANY[0]; h+=more*ANY[1]
  hits=-(-t['hp']*HARD[t['tier']-1]*h//(u['dps']*SWING)); T+=WALK['pad']+hits*SWING*1.25
  trips=-(-t['chunks']//bag(u['bag'])); T+=WALK['parts']+trips*10+t['chunks']*.15/PULL[u['magnet']]**.5
  T*=HUMAN
  return T,t['value']*v*STAGE_VALUE[stage-1]*MULT[q]*gold*buyer(u['buyer'])*(1-SHARE+SHARE*CORE_BONUS*CORE[u['core']])-t['play'],q
# Keepers (--keepers): the player buys each one when a third of the purse pays for it, and smashes the one on
# the pad every time it stands there again
KEEPERS='--keepers' in sys.argv
KEEP=LUAU.split('Economy.Keepers = {')[1].split('\n}')[0]
KSHARE,KWAIT=(float(re.search(r'\b%s = ([\d.]+)'%k,KEEP).group(1)) for k in ('share','rebuild'))
KCOST=[price(int(t),float(m)) for t,m in re.findall(r'Economy\.price\((\d), ([\d.]+)\)',KEEP)]
def keeper(t,u): # seconds and coins of smashing one, from the claw and back to it
  hits=-(-t['hp']//(u['dps']*SWING)); trips=-(-t['chunks']//bag(u['bag']))
  T=WALK['pad']+hits*SWING*1.25+WALK['parts']+trips*10+t['chunks']*.15/PULL[u['magnet']]**.5
  return T*HUMAN,t['value']*KSHARE*buyer(u['buyer'])
def ev(ti,u,sd,stage=1,seed=1):
  r=random.Random(seed);A=[cycle(TOYS[ti],u,sd,r,stage=stage) for _ in range(150)]
  return sum(a[1] for a in A)/sum(a[0] for a in A)
SHELF=[10,10,10,9,8,8,8]
# rebirths (--rebirths): goals, Stars and the tree are read from Prestige.luau. Only the perks that change
# the time or the coins of a run a lot are played out; the others make real runs a little shorter.
PRESTIGE=(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Prestige.luau').read_text()
GOALS=[float(x) for x in re.search(r'Prestige\.Goals = \{([^}]*)\}',PRESTIGE).group(1).split(',')]
GROWTH,SALE=(float(re.search(r'Prestige\.%s = ([\d.]+)'%k,PRESTIGE).group(1)) for k in ('Growth','SaleBonus'))
TREE=[dict(id=i,cost=int(c),start=re.findall(r'"(\w+)"',f),perk=p,amount=float(a)) for i,c,f,p,a in
  re.findall(r'\{ id = "(\w+)".*?cost = (\d+).*?from = \{(.*?)\}, perk = "(\w+)", amount = ([\d.]+)',PRESTIGE)]
def goal(n): return GOALS[n] if n<len(GOALS) else GOALS[-1]*GROWTH**(n+1-len(GOALS))
def after(n): # the perks owned after n rebirths, buying the cheapest open one each time
  own,stars,perks={},0,{}
  for k in range(n):
    stars+=3+2*k
    while True:
      o=[t for t in TREE if t['id'] not in own and all(f in own for f in t['start']) and t['cost']<=stars]
      if not o: break
      t=min(o,key=lambda t:t['cost']);own[t['id']]=1;stars-=t['cost'];perks[t['perk']]=t['amount']
  return perks
def rebirths(sd,seed,count=8): # minutes of each run up to its goal
  weapons,out=[],[]
  for n in range(count):
    p=after(n);kept=[int(l*p.get('keepWeapons',0)) for l in weapons]
    T,_,_,_,weapons=play(sd,seed+n,goal=goal(n),perks=p,number=n,kept=kept)
    out.append(T/60)
  return out
def play(sd,seed,log=False,maxT=12*3600,goal=None,perks={},number=0,kept=[]):
  P=lambda k:perks.get(k,0); sale=1+SALE*number+P('sales'); run=0; off=1-P('clawCost')
  # what the tree does to the gear, as the cycle sees it
  def lift(u):
    v=dict(u); v['dps']=u['dps']*(1+P('damage')); return v
  r=random.Random(seed);u=dict(claw=0,bag=0,buyer=0,magnet=start('upgrades'),core=0,frenzy=0);w=[max(start('weapons'),kept[0] if kept else 0)];u['dps']=dps(w);first=None;tier=int(P('startTier'));stage=1;c=start('coins');T=0;ev_=[];n=0;bonus=0;got=[0]*7;tickets=0 if BEFORE else START;pits=[stock(r) for _ in TOYS];cache=CACHE.setdefault(sd,{});earned=[[0,0] for _ in TOYS]
  def E(ti,u):
    s=3 if ti<tier else stage
    k=(ti,s,tuple(v if k!='dps' else float('%.2g'%v) for k,v in u.items() if k!='frenzy'))
    if k not in cache: cache[k]=ev(ti,u,sd,s)
    return cache[k]
  keep,ready=0,0
  charms=[0]*7;cr=random.Random(seed+1000) # its own dice, so the rest of a run rolls the same with or without charms
  stood={'pad','sell'}
  def build(c,T):
    for _ in range(3):
      open_=[i for i in BUILDS if i not in stood and all(a in stood for a in AFTER[i])][:3]
      for i in open_:
        p=min(BUILD[i],c) if i=='claw' else BUILD[i]
        # the guide's rule (shared/Goals): not with the coins the next play needs, and the claw's next step
        # first unless that costs over three times as much
        step=(STAGE[tier][stage-1] if stage<3 else UNLOCK[tier+1]) if stage<3 or tier<6 else 1e12
        if (i=='claw' or p<=step*.3) and c-p>=(0 if i=='claw' else TOYS[tier]['play']): c-=p;T+=STROLL;stood.add(i);ev_.append((T/60,'build '+i))
    return c,T
  c,T=build(c,T)
  while T<maxT:
    if KEEPERS:
      while keep<len(KCOST) and c*.34>=KCOST[keep]: c-=KCOST[keep];keep+=1;ev_.append((T/60,'keeper%d'%keep))
      if keep and T>=ready:
        dt,g=keeper(TOYS[tier],lift(u));T+=dt;ready=T+KWAIT;c+=g*(1+bonus)*sale;run+=g*(1+bonus)*sale
    best=max((i for i in range(tier+1) if i==0 or c>=TOYS[i]['play']),key=lambda i:E(i,u))
    dt,g,q=cycle(TOYS[best],lift(u),sd,r,pits[best],3 if best<tier else stage);T+=dt;n+=1
    # first win of each toy adds its sell bonus (ten a shelf at first, fewer higher up)
    fee=TOYS[best]['play']
    # a ticket is a free play, on the newest rarity only; more arrive with time and drop from Cores
    if best==tier and tickets>=1: tickets-=1; fee=0
    if not BEFORE: tickets+=dt/EVERY+(r.random()<CHANCE[best])
    paid=(g+TOYS[best]['play'])*(1+bonus)*sale*charmed(charms)-fee;c+=paid;run+=paid+fee;earned[tier][0]+=dt/60;earned[tier][1]+=paid
    if got[best]<SHELF[best] and r.random()<.7: got[best]+=1;bonus+=BONUS[best][0]
    if charms[best]<4 and cr.random()<CHARM:
      charms[best]+=1;c+=CHARM_FIND[best];run+=CHARM_FIND[best]
      if charms[best]==4: c+=CHARM_PAY[best];run+=CHARM_PAY[best];ev_.append((T/60,'charms%d'%(best+1)))
    if best==0 and c-paid<TOYS[0]['play']: c+=TOYS[0]['play'] # broke players play Common for free
    if goal and tier==6 and run>=goal: return T,ev_,n,earned,w
    c,T=build(c,T)
    while True:
      cur=max(E(i,u) for i in range(tier+1));o=[]
      gain=lambda v:max(E(i,v) for i in range(tier+1))-cur
      for k in UP:
        if u[k]<len(UP[k]) and (k not in AT or AT[k] in stood):
          v=dict(u);v[k]+=1;v['dps']=dps(w,v['frenzy']);p=UP[k][u[k]]
          # gear with a small effect is still bought once it is cheap for what the player makes
          o.append((p/max(gain(v),cur*(.006 if k in ('magnet','core','frenzy') else 1e-6)),k,p))
      # the weapon worth the most, and the next one to unlock; it comes at the best one's tier
      top=max(w); worth=gain(dict(u,dps=u['dps']*1.2))/.2 # what a stronger arm is worth just now
      for i,l in enumerate(w):
        if l<len(WEAPON):
          p=WEAPON[l]*(CATCH if l<top else 1);n2=w[:i]+[l+1]+w[i+1:];d=dps(n2,u['frenzy'])
          if d>u['dps']*1.002 or tier==6: o.append((p/max(worth*min(d/u['dps']-1,.5),cur*.002),'w%d'%i,p))
      if len(w)<len(TOOLS):
        n2=w+[max(top//4*4,kept[len(w)] if len(w)<len(kept) else 0)];p=TOOLS[len(w)][0]
        o.append((p/max(gain(dict(u,dps=dps(n2,u['frenzy']))),cur*.01),'tools',p))
      # one path at the sign: two stages, then the next rarity. People want the rarity, so a stage is
      # judged by the whole way there; the last machine's stages only by their value.
      if stage<3 or tier<6:
        step=(STAGE[tier][stage-1] if stage<3 else UNLOCK[tier+1])*off
        way=sum(STAGE[tier][stage-1:])+(UNLOCK[tier+1] if tier<6 else 0)
        o.append((way/max((.35 if tier<6 else .05*(3-stage))*cur,1e-6),'sign',step))
      if not o:
        if goal: break
        return T,ev_,n,earned
      _,k,p=min(o)
      if c<p: 
        aff=[x for x in o if x[2]<=c and x[2]<p*.35]
        if not aff: break
        _,k,p=min(aff)
      c-=p
      if k=='sign' and stage<3: stage+=1;ev_.append((T/60,'stage%d.%d'%(tier+1,stage)))
      elif k=='sign': tier+=1;stage=1;ev_.append((T/60,'TIER%d'%(tier+1)))
      elif k=='tools': w.append(max(max(w)//4*4,kept[len(w)] if len(w)<len(kept) else 0));ev_.append((T/60,'tool%d'%(len(w)-1)))
      elif k[0]=='w': w[int(k[1:])]+=1;ev_.append((T/60,k+':'+str(w[int(k[1:])])))
      else: u[k]+=1;ev_.append((T/60,k+str(u[k])))
      u['dps']=dps(w,u['frenzy'])
      if first is None and max(w)==len(WEAPON): first=T/60;ev_.append((first,'TOPWEAPON'))
  return (T,ev_,n,earned,w) if goal else (T,ev_,n,earned)
def runs(who):
  R=[rebirths(who[1],s*20) for s in range(4)]
  return who[0]+' minutes to each rebirth '+str([round(st.median(x)) for x in zip(*R)])
def report(who):
  name,sd=who
  R=[play(sd,s) for s in range(6)]
  med=lambda f:round(st.median(f(x) for x in R),1)
  tt=lambda x,k:next((t for t,e in x[1] if e==k),999)
  out=[' '.join(map(str,[name,'longest wait before Divine',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:]) if b[0]<=tt(x,'TIER7'))),'first buy',med(lambda x:x[1][0][0]),*['T%d %s'%(i,med(lambda x:tt(x,'TIER%d'%i))) for i in range(2,8)],
    'toys',med(lambda x:x[2]),'charm rows full',med(lambda x:sum(e.startswith('charms') for _,e in x[1])),'a weapon at the top',med(lambda x:tt(x,'TOPWEAPON')),'last button',med(lambda x:max([t for t,e in x[1] if e.startswith('build')] or [0])),'first five minutes',med(lambda x:sum(not e.startswith('build') for t,e in x[1] if t<=5)),'everything',med(lambda x:x[0]/60),'longest wait',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:])))]))]
  out.append('   coins a minute by rarity '+str([round(sum(x[3][i][1] for x in R)/max(sum(x[3][i][0] for x in R),.01)) for i in range(7)]))
  rr=random.Random(5);n=3000
  for t,c in ((0,0),(6,0),(6,len(UP['claw']))):
    d=[grab(TOYS[t],c,sd,rr) for _ in range(n)]
    out.append('   T%d claw%d lands on the toy aimed at %.0f%%, win/clean/mint %s'%(t+1,c,100*sum(e[1] for e in d)/n,[round(sum(e[0]==i for e in d)/n,2) for i in (1,2,3)]))
  return '\n'.join(out)
if __name__=='__main__':
  from multiprocessing import Pool
  print('traits and sizes',('on: average value x%.2f, health x%.2f'%MEAN) if VARIANTS else 'off')
  with Pool(3) as pool:
    if '--rebirths' in sys.argv:
      for text in pool.map(runs,[('casual',.13),('average',.08),('sharp',.045)]): print(text)
    else:
     for text in pool.map(report,[('casual',.13),('average',.08),('sharp',.045)]): print(text)
  if KEEPERS:
    for i,t in enumerate(TOYS[2:],2): # with the gear a player has about then
      u=dict(claw=i,bag=i,buyer=i,magnet=i,core=i,frenzy=0,dps=dps([i*3]*min(i+2,len(TOOLS))))
      T,g=keeper(t,u); print('T%d coins a minute: Keeper %.0f, winning %.0f'%(i+1,g/T*60,ev(i,u,.08,2)*60))
  if '--log' in sys.argv: print([(round(t,1),e) for t,e in play(.08,3)[1]])
