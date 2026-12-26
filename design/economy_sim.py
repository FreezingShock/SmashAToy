import math,random,json,pathlib,re,statistics as st
# --- economy under test ---
import sys
# upgrade prices and weapon damage are read from the game, so there is no second copy to keep
LUAU=(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Economy.luau').read_text()
TOYS=[dict(tier=i+1,value=float(v),hp=float(h),chunks=int(x)//8,play=float(f),unlock=float(u),stages=[float(c) for c in st_.split(',')])
  for i,(v,h,x,u,st_,f) in enumerate(re.findall(r'\{ value = (\d+), health = (\d+), voxels = (\d+), rarity = "\w+", unlockCost = (\d+), stageCost = \{ ([\d, ]+) \}, playCost = (\d+) \}',LUAU))]
assert len(TOYS)==7,'Economy.ToyTiers changed shape'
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
UP={k:prices(k) for k in ('bag','buyer','magnet','core','frenzy')}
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
AT=dict(magnet='bench',core='bench',frenzy='bench',bag='bags',buyer='buyer') if BUILDS else {}
STROLL=6 # seconds to walk to a button and watch it
CHARM_PAY,CHARM_FIND=[[float(x) for x in re.findall(r'[A-Z]\w+ = (\d+)',re.search(r'\b%s = \{(.*?)\}'%k,_c).group(1))] for k in ('coins','find')]
# what a point of each power is worth in coins, by eye: full for sales and toys, part of it for the rest
WORTH=dict(sales=1,secondToy=1,damage=.6,bigHit=.8,recharge=.3,frenzyValue=.3,frenzyFill=.2,gold=.3,traits=.35,sizes=.25,crew=.2,core=.25,ticketKeep=.3,ticketTime=.2,bag=.1,reach=.1,frenzyTime=.02)
_p=re.findall(r'\{ "\w+", "[^"]+", "(\w+)", ([\d.]+),',(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Charms.luau').read_text())
CHARM_POWER=[sum(WORTH[k]*float(v) for k,v in _p[i:i+4])/4 for i in range(0,28,4)] # an average charm of each row
def charmed(have): return 1+sum(n*p*(2 if n==4 else 1) for n,p in zip(have,CHARM_POWER))
UNLOCK=[t['unlock'] for t in TOYS] # next rarity, once the claw machine is at stage 3
STAGE=[t['stages'] for t in TOYS] # stages 2 and 3
POOL_SRC=re.search(r'Economy\.Pool = \{(.*?)\n\}',LUAU,re.S).group(1)
def pnum(name): return float(re.search(r'\b%s = ([\d.]+)'%name,POOL_SRC).group(1))
def rowsof(name): return [[float(x) for x in r.split(',') if x.strip()] for r in re.findall(r'\{([\d., ]+)\}',re.search(r'\b%s = \{(.*?\}),?\s*\n\t\}'%name,POOL_SRC,re.S).group(1))]
SHAPE,PAY=rowsof('shape'),rowsof('pay')
TOPF,TOPS=float(re.search(r'first = ([\d.]+)',POOL_SRC).group(1)),[float(x) for x in re.search(r'stages = \{([^}]*)\}',POOL_SRC).group(1).split(',')]
TOPLOW=[float(x) for x in re.search(r'topLow = \{([^}]*)\}',POOL_SRC).group(1).split(',')]
BEYOND,EASE,STAY,PITY=(pnum(k) for k in ('beyond','ease','stay','pity'))
CHASE=.25   # how often the player goes for the toy they never won instead of the best one
def odds(t,s,golden=False): # shared/Pool, by rarity 0..6, stage 1..3
  p=[0.0]*7
  if t==6: p[4]=TOPLOW[s-1]
  else:
    for i,off in enumerate((-2,-1,1,2)):
      if 0<=t+off<6: p[t+off]=SHAPE[s-1][i]
    for r in range(t+3,6): p[r]=BEYOND/10**(r-t-3)
  p[6]=TOPS[s-1] if t==6 else TOPF*(TOPS[0]/TOPF)**((t*3+s-1)/18)
  rest=5 if t==6 else t
  p[rest]=100-sum(v for i,v in enumerate(p) if i!=rest)
  if golden:
    floor=min(t,5)
    for r in range(floor): p[r]=0
    if t==6: p[6]*=2
    elif t==0:  # nothing is below Common: golden doubles everything above it
      for r in range(1,7): p[r]*=2
    high=sum(v for i,v in enumerate(p) if i>t or (t==6 and i==6)); low=sum(p)-high
    for r in range(t+1 if t<6 else 6): p[r]*=(100-high)/low
  return p
def fee_of(t,s):
  v=sum(p*TOYS[r]['play'] for r,p in enumerate(odds(t,s)))/100
  step=max(5,10**(math.floor(math.log10(v))-1)); return math.floor(v/step+.5)*step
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
CAPACITY,SELL,PULL,CORE=(values(k) for k in ('capacity','sellMultiplier','pull','coreValue'))
WIDE=one('wide'); reach=lambda step:1+(WIDE-1)*step/20 # by the machine's step, 0 to 20 (Claw.reachOf)
bag=lambda l:CAPACITY[l]/8 # in chunks of 8 voxels
buyer=lambda l:SELL[l]
AIM_PERFECT,AIM_GOOD=.32,.7 # studs off the toy's centre, for the first machine
STUDS=4      # how many studs off a player aims, for each second of `sd`
MULT={1:1.0,2:1.10,3:1.25}
# the dice between the pick and the grab: chances, what they do and what they cost are read from Economy.Drift
_d=re.search(r'Economy\.Drift = \{(.*?)\n\}',LUAU,re.S).group(1)
def dnum(name): return float(re.search(r'\n\t%s = ([\d.]+)'%name,_d).group(1))
def dpair(name): return [float(x) for x in re.search(r'\n\t%s = \{ ([\d., ]+) \}'%name,_d).group(1).split(',')]
DRIFT={k:dnum(k) for k in ('step','goldValue','sweetValue','chipValue','floor')}; DRIFT['cards']=int(dnum('start'))
RARE=[(i,float(f),float(t)) for i,f,t in re.findall(r'id = "(\w+)", from = (\d+), to = (\d+)',_d)]
def dprices(name): return [price(int(t),float(m)) if float(m) else 0 for t,m in re.findall(r'\{ (\d), ([\d.]+) \}',re.search(r'\n\t%s = (\{ \{.*?\} \})'%name,_d).group(1))]
UP['kind'],UP['dice']=dprices('price')[1:],dprices('slotPrice') # the next kind of dice, and one more die
if BUILDS: AT['kind']=AT['dice']='bench'
def dice(kind): # the chance of each face of one die, as shared/Drift.chances works it out
  luck=kind/len(UP['kind'])
  mix=lambda n:dpair(n)[0]+(dpair(n)[1]-dpair(n)[0])*luck
  bad,chips=mix('bad'),float(re.search(r'"chip", ([\d.]+)',_d).group(1)); out={w:bad*(1-chips)/3 for w in ('up','left','right')}
  out.update(chip=bad*chips,gold=mix('gold'),pull=mix('pull'),star=dnum('star'))
  out.update({i:1/(f*(t/f)**luck) for i,f,t in RARE})
  out['none']=1-sum(out.values()); return out
FACES={}
RANK={i:n for n,(i,_,_) in enumerate(RARE)}
HUGE=('rankup','jackpot','mythic','bigbang','vault','divine') # too rare to judge a purchase by a few hundred plays
# a trait for all is worth its average value, against what a random toy has anyway; a twin adds a random toy
GROW,BEST=SIZES['large'][1:],SIZES['colossal'][1:]
_tr=sorted(TRAITS.values(),key=lambda e:e[0])[-5:]; BESTT=[sum(e[k] for e in _tr)/5 for k in (1,2)] # the five rarest
DRIFTS='--still' not in sys.argv
CELLS=[(x,z) for z in (-2.5,-.25) for x in (-4.4,-2.2,0,2.2,4.4)]+[(0,2.05),(2.2,2.05),(4.4,2.05)] # Config.Claw.Cells
RAILS=(4.9,3) # Config.Claw.Range
def drift(t,u,r,off):
  # returns how far off a toy the claw lands, whether it is still the toy aimed at, and what the dice multiply the pay by
  D=DRIFT; i=r.randrange(len(CELLS)); a=r.random()*math.tau; gold,more,trait=1,0,False; kept=True
  x,z=CELLS[i][0]+math.cos(a)*off,CELLS[i][1]+math.sin(a)*off
  px,pz=x,z; stars,trait_first=0,r.random()<.5
  near=lambda:min(range(len(CELLS)),key=lambda j:math.dist(CELLS[j],(x,z)))
  key=u['kind']; f=FACES.get(key) or FACES.setdefault(key,dice(key)); rare=[]
  rolls=r.choices(list(f),f.values(),k=D['cards']+u['dice'])
  for face in rolls:
    if face in ('up','down','left','right'):
      dx,dz={'up':(0,-1),'down':(0,1),'left':(-1,0),'right':(1,0)}[face]
      x,z=max(-RAILS[0],min(RAILS[0],x+dx*D['step'])),max(-RAILS[1],min(RAILS[1],z+dz*D['step']))
    elif face=='gold': gold+=D['goldValue']
    elif face=='sweet': gold+=D['sweetValue']
    elif face=='chip': gold-=D['chipValue']
    elif face in RANK: rare.append(face)
    elif face=='pull':
      far=math.dist((x,z),(px,pz)); part=1 if far<=D['step']*1.1 else D['step']/far
      x,z=x+(px-x)*part,z+(pz-z)*part
    elif face=='star':
      stars+=1
      if stars==4: kept=False
      elif stars in (3,5):
        if (stars==3)==trait_first: trait=True
        else: more=1
  j=near()
  return math.dist(CELLS[j],(x,z)),kept and j==i,max(gold,D['floor']),more,trait,sorted(rare,key=RANK.get)
CACHE={}
def grab(t,u,sd,r):
  # the grade, whether it is the toy aimed at, what gold multiplies by, toys more, whether all had a trait, the rare rolls
  wide=reach(t['step']); off,kept,gold,more,trait,rare=abs(r.gauss(0,sd*STUDS)),True,1,0,False,[]
  if DRIFTS: off,kept,gold,more,trait,rare=drift(t,u,r,off)
  return (3 if off<=AIM_PERFECT*wide else 2 if off<=AIM_GOOD*wide else 1),kept,gold,more,trait,rare
COUNT=[10,10,10,9,8,8,8]
def new_toy(r,t,s,golden=False):
  rar=r.choices(range(7),odds(t,s,golden))[0]; v,h=roll(r) if VARIANTS else (1,1)
  return dict(r=rar,i=r.randrange(COUNT[rar]),v=v,h=h,age=0)
def wanted(r,t,got):
  for rar in range(min(t,5)+1):
    miss=[i for i in range(COUNT[rar]) if (rar,i) not in got]
    if miss:
      v,h=roll(r) if VARIANTS else (1,1); return dict(r=rar,i=r.choice(miss),v=v,h=h,age=0,w=True)
def hp(rar,t): return TOYS[rar]['hp'] if rar<=t else min(TOYS[rar]['hp'],TOYS[t]['hp']*EASE**(rar-t))
def special(rare,rar,v,h,r,even): # what the rare rolls turn the toy into, and multiply its pay by
  times=1
  for i in rare:
    if even and i in HUGE: continue
    if i=='rankup': rar=min(rar+1,6)
    elif i=='jackpot': times*=10
    elif i=='vault': times*=100
    elif i=='mythic': times*=3 if rar>=5 else 1; rar=max(rar,5)
    elif i=='divine': times*=3; rar=6
    if i in ('grow','divine'): v*=GROW[0]; h*=GROW[1]
    elif i=='bigbang': v*=BEST[0]*BESTT[0]; h*=BEST[1]*BESTT[1]
    if i in ('enchant','divine'): v,h=max(v,TRAIT[0]),max(h,TRAIT[1])
  return rar,v,h,times
def lucky(u,rar): # the average of the hugest rolls, for judging a purchase
  f=FACES[u['kind']]; n=DRIFT['cards']+u['dice']; V=lambda i:TOYS[i]['value']/TOYS[rar]['value']
  worth=dict(rankup=V(min(rar+1,6)),jackpot=10,mythic=V(max(rar,5))*(3 if rar>=5 else 1),bigbang=BEST[0]*BESTT[0],vault=100,divine=V(6)*3*GROW[0]*TRAIT[0])
  return 1+n*sum(f[i]*(worth[i]-1) for i in HUGE)
# the smash meter (Config.Frenzy): a whole toy fills PerToy of Full, a full one starts Seconds of faster hits,
# about twice as fast. --no-frenzy leaves it out
CONFIG=(pathlib.Path(__file__).resolve().parent.parent/'src/shared/Config.luau').read_text()
_f=re.search(r'Config\.Frenzy = \{(.*?)\n\}',CONFIG,re.S).group(1)
FSEC,FFULL,FPER=(float(re.search(r'\b%s = ([\d.]+)'%k,_f).group(1)) for k in ('Seconds','Full','PerToy'))
FRENZIES=0 if '--no-frenzy' in sys.argv else .65*FPER/FFULL # a toy; the meter stands still during one
def swings(hp_,u):
  T=-(-hp_//(u['dps']*SWING))*SWING*1.25
  return T-min(FRENZIES*FSEC*(1+.06*u['frenzy']),T*.4) if FRENZIES else T
# the rarities past Divine, on a Divine machine: (value, one in, best, rebirths). `--no-beyond` leaves them out
PAST=[] if '--no-beyond' in sys.argv else [tuple(float(x) for x in m) for m in re.findall(r'value = (\d+), health = \d+, voxels = \d+, rebirths = (\d+), oneIn = (\d+), best = (\d+)',LUAU)]
FIND=2.5 # about three new toys enter the claw a win, and the player goes for the rarest: wins of one, beside its chance
def past(r,number): # the value of the one a spot holds, or None
  x=r.random()
  for v,gate,one,best in PAST:
    if number<gate: break
    x-=FIND/max(best,one/2**number)
    if x<0: return v
def cycle(t,u,sd,r,pit,s,got=frozenset(),dry=0,even=False):
  T=WALK['claw']+7+(3.7 if DRIFTS else 0)+1+8 # walk, aim, cards, drop and grab, reveal
  q,kept,gold,more,trait,rare=grab(dict(step=t*3+s-1),u,sd,r)
  isg=dry>=PITY
  if isg: pit[:]=[new_toy(r,t,s,True) for _ in range(PIT)]
  nw=wanted(r,t,got)
  if nw and not any(x.get('w') and (x['r'],x['i']) not in got for x in pit): pit[r.randrange(PIT)]=nw
  aim=max(range(PIT),key=lambda i:(TOYS[pit[i]['r']]['value']*pit[i]['v'],-pit[i]['h']))
  ws=[j for j,x in enumerate(pit) if x.get('w') and (x['r'],x['i']) not in got]
  if ws and pit[aim]['r']<=t and r.random()<CHASE: aim=ws[0]
  if pit[aim]['r']>t: kept=kept and r.random()<.64+.24*u['kind']/len(UP['kind']) # rarer toys stand on the hard spots
  i=aim if kept and r.random()<AIM else r.randrange(PIT)
  won=dict(pit[i]); rar,v,h=won['r'],won['v'],won['h']
  if trait: v,h=max(v,TRAIT[0]),max(h,TRAIT[1])
  rar,v,h,times=special(rare,rar,v,h,r,even); won['r']=rar; gold*=times*(lucky(u,rar) if even and DRIFTS else 1)
  v+=more*ANY[0]*.8
  T+=WALK['pad']+swings(hp(rar,t)*HARD[rar]*h,u)
  T+=WALK['parts']+-(-TOYS[rar]['chunks']//bag(u['bag']))*10+TOYS[rar]['chunks']*.15/PULL[u['magnet']]**.5
  pay=TOYS[rar]['value']*v*PAY[t][s-1]*MULT[q]*gold*buyer(u['buyer'])*(1-SHARE+SHARE*CORE_BONUS*CORE[u['core']])
  pit[i]=new_toy(r,t,s)
  for j,x in enumerate(pit):
    if x['r']>t and j!=i:
      x['age']+=1
      if x['age']>=STAY: pit[j]=new_toy(r,t,s)
  for _ in range(FRESH):
    plain=[j for j,x in enumerate(pit) if j!=i and x['r']<=t and x['v']==1 and not x.get('w')]
    if plain: pit[r.choice(plain)]=new_toy(r,t,s)
  return T*HUMAN,pay,won,isg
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
EVN=120 if '--quick' in sys.argv else 400
def ev(ti,u,sd,stage=1,seed=1):
  r=random.Random(seed); pit=[new_toy(r,ti,stage) for _ in range(PIT)]; T=G=0
  for _ in range(EVN): dt,g,_,_=cycle(ti,u,sd,r,pit,stage,even=True); T+=dt; G+=g-fee_of(ti,stage)
  return G/T
# workers: one in each smash zone built, at level 1 and plain (shared/WorkerPay). --no-workers leaves them out
_w=re.search(r'Config\.Workers = \{(.*?)\n\}',CONFIG,re.S).group(1)
WPAY,WGOLD,WGOLDPAY=(float(re.search(r'\b%s = ([\d.]+)'%k,_w).group(1)) for k in ('Pay','Gold','GoldPay'))
WTOYS=60/(8+(14+9)/5) # toys a minute: the claw's trip and about 6 s of hits, and the strolls between
def crew(t,stood):
  if '--no-workers' in sys.argv: return 0
  return sum('zone%d'%i in stood for i in range(1,5))*INCOME[t]*WPAY*(1+WGOLD*(WGOLDPAY-1))*WTOYS
# Toy Drop (a capsule every few toys smashed) and Toy Cannon (a fuse a frenzy): free plays, so more toys, and their
# paths are bought for a share of the claw's (shared/Drop, shared/Cannon). --claw-only leaves both out
_dr=re.search(r'Economy\.Drop = \{(.*?)\n\}',LUAU,re.S).group(1); _n=re.search(r'Economy\.Cannon = \{(.*?)\n\}',LUAU,re.S).group(1)
EVERY_DROP,DSHARE=(float(re.search(r'\b%s = ([\d.]+)'%k,_dr).group(1)) for k in ('every','priceShare'))
CSHARE,CBUILD,CNEEDS=(float(re.search(r'\b%s = ([\d.]+)'%k,_n).group(1)) for k in ('priceShare','build','needs'))
CLAW_ONLY='--claw-only' in sys.argv
def best_of(r,t,s,n,aim,star=0):
  toys=[new_toy(r,t,s) for _ in range(n)]
  w=max(toys,key=lambda x:TOYS[x['r']]['value']*x['v']) if r.random()<aim else r.choice(toys)
  if star and r.random()<star: w['v'],w['h']=max(w['v'],TRAIT[0]),max(w['h'],TRAIT[1])
  return w
def free_play(kind,t,s,u,r):
  if kind=='drop': w,T,extra=best_of(r,t,s,7,.35,2/7),12,1.1+.1*(s-1)/2 # the gold pegs it touches
  else: w,T,extra=best_of(r,t,s,23,.25,.2),25,1.05 # 23 toys on the shelves, and the gold ring now and then
  rar,v,h=w['r'],w['v'],w['h']
  T+=WALK['pad']+swings(hp(rar,t)*HARD[rar]*h,u)+WALK['parts']+-(-TOYS[rar]['chunks']//bag(u['bag']))*10+TOYS[rar]['chunks']*.15/PULL[u['magnet']]**.5
  pay=TOYS[rar]['value']*v*PAY[t][s-1]*extra*buyer(u['buyer'])*(1-SHARE+SHARE*CORE_BONUS*CORE[u['core']])
  return T*HUMAN,pay,rar
def cannon_cost(tier,stage): # what the cannon pays to come up to the claw's (tier, stage), 0-based tier
  return CBUILD if (tier,stage)==(4,1) else CSHARE*(TOYS[tier]['unlock'] if stage==1 else STAGE[tier][stage-2])
# one-time coins for the collection book (Economy.CodexRewards): half of a set, and all of it
_r=re.search(r'Economy\.CodexRewards = \{(.*?)\n\}',LUAU,re.S).group(1)
CODEX={n:(float(a),float(b)) for n,a,b in re.findall(r'(\w+) = \{ (\d+), (\d+) \}',_r)}

# rebirths (--rebirths): goals, Stars and the tree are read from Prestige.luau. Only the perks that change
# the time or the coins of a run a lot are played out; the others make real runs a little shorter.
# the Arcade's looks (shared/ArcadeStages), `--looks`: eleven parts, one stage at a time, bought when a step is
# at most a third of the purse. Counts the sales, damage and gear steps; the collection's and the crew's are not.
LOOKS='--looks' in sys.argv
_a=LUAU.split('Economy.Arcade = {')[1].split('\n}')[0]
LCOST=[price(int(t),float(m)) for t,m in re.findall(r'Economy\.price\((\d), ([\d.]+)\)',_a)]
LGIVE={k:float(v) for k,v in re.findall(r'(\w+) = ([\d.]+)',_a.split('gives = {')[1])}
LPARTS=['sales']*7+['damage','gear','toys','crew']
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
def play(sd,seed,log=False,maxT=24*3600,goal=None,perks={},number=0,kept=[],snaps=None):
  snaps={} if snaps is None else snaps
  P=lambda k:perks.get(k,0); sale=1+SALE*number+P('sales'); run=0; off=1-P('clawCost')
  # what the tree does to the gear, as the cycle sees it
  def lift(u):
    v=dict(u); v['dps']=u['dps']*(1+P('damage')+LGIVE['damage']*look('damage')); return v
  look=lambda k:sum(looks//11+(i<looks%11) for i,g in enumerate(LPARTS) if g==k) if looks else 0
  r=random.Random(seed);u=dict(bag=0,buyer=0,magnet=start('upgrades'),core=0,frenzy=0,kind=0,dice=0);w=[max(start('weapons'),kept[0] if kept else 0)];u['dps']=dps(w);first=None;tier=int(P('startTier'));stage=1;c=start('coins');T=0;ev_=[];n=0;bonus=0;got=[0]*7;tickets=0 if BEFORE else START;pit=[new_toy(r,tier,stage) for _ in range(PIT)];got=set();dry=0;first_won=[0]*7;cache=CACHE.setdefault(sd,{});earned=[[0,0] for _ in TOYS]
  def E(ti,u,s=None):
    s=s or stage
    k=(ti,s,tuple(v if k!='dps' else float('%.2g'%v) for k,v in u.items() if k!='frenzy'))
    if k not in cache: cache[k]=ev(ti,u,sd,s)
    return cache[k]
  keep,ready=0,0
  charms=[0]*7;br=random.Random(seed+2000);cr=random.Random(seed+1000) # its own dice, so the rest of a run rolls the same with or without charms
  stood={'pad','sell'};looks=0;lsum=[0]
  claimed=set();capsules=2.0;fuses=0.0;cannon=None;drop=(0,1)
  def book():
    out=0
    for rar in range(7):
      have=sum(1 for x in got if x[0]==rar);name=TOYNAMES[rar]
      for i,need in enumerate(((COUNT[rar]+1)//2,COUNT[rar])):
        if have>=need and (name,i) not in claimed: claimed.add((name,i));out+=CODEX[name][i]
    for name,have,all_ in (('tools',len(w),len(TOOLS)),('machines',tier+1,7)):
      for i,need in enumerate(((all_+1)//2,all_)):
        if have>=need and (name,i) not in claimed: claimed.add((name,i));out+=CODEX[name][i]
    return out
  def snap(T):
    snaps.setdefault((tier,stage),(dict(u),T))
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
    while LOOKS and looks<44 and c*.34>=LCOST[looks//11]:
      p=LCOST[looks//11];c-=p;looks+=1;lsum[0]+=p
      if looks%11==1: ev_.append((T/60,'look%d'%(looks//11+2)))
      if looks%11==0: ev_.append((T/60,'allLook%d'%(looks//11+1)))
    fee=fee_of(tier,stage)
    if tickets>=1: tickets-=1; fee=0
    elif c<fee: fee=0 # broke players play Common I for free
    dt,g,won,isg=cycle(tier,lift(u),sd,r,pit,stage,got,dry);T+=dt;n+=1;best=won['r']
    # it counts for the coins only: how much more it is worth than what the machine gave
    rarer=past(br,number) if tier==6 else None
    if rarer: g*=rarer/TOYS[best]['value']; ev_.append((T/60,'past%d'%rarer))
    if not BEFORE: tickets+=dt/EVERY+(r.random()<CHANCE[best])
    dry=0 if isg or best>tier or best==6 else dry+1
    if not first_won[best]: first_won[best]=T/60; ev_.append((T/60,'won%d'%(best+1)))
    boost=(1+bonus)*sale*(1+LGIVE['sales']*look('sales'))*charmed(charms)
    paid=g*boost-fee;c+=paid;run+=paid+fee;earned[tier][0]+=dt/60;earned[tier][1]+=paid
    if not CLAW_ONLY:
      capsules+=1/EVERY_DROP
      if cannon: fuses+=FRENZIES
      for kind in ('drop','cannon'):
        have=capsules if kind=='drop' else fuses
        if have>=1 and (kind=='drop' and 'drop' in stood or kind=='cannon' and cannon):
          at=drop if kind=='drop' else cannon
          dt2,g2,rar2=free_play(kind,at[0],at[1],lift(u),r);T+=dt2;c+=g2*boost;run+=g2*boost;earned[tier][0]+=dt2/60;earned[tier][1]+=g2*boost;dt+=dt2
          if kind=='drop': capsules-=1-1/EVERY_DROP;fuses+=FRENZIES if cannon else 0
          else: fuses-=1-FRENZIES;capsules+=1/EVERY_DROP
    pay_=crew(tier,stood)*(1+P('damage'))*dt/60;c+=pay_*boost;run+=pay_*boost;earned[tier][1]+=pay_*boost
    one=book();c+=one;run+=one;snap(T)
    if (best,won['i']) not in got: got.add((best,won['i']));bonus+=BONUS[best][0]
    if charms[best]<4 and cr.random()<CHARM:
      charms[best]+=1;c+=CHARM_FIND[best];run+=CHARM_FIND[best]
      if charms[best]==4: c+=CHARM_PAY[best];run+=CHARM_PAY[best];ev_.append((T/60,'charms%d'%(best+1)))
    if goal and tier==6 and run>=goal: return T,ev_,n,earned,w
    c,T=build(c,T)
    if not CLAW_ONLY:
      step=lambda at:(at[0],at[1]+1) if at[1]<3 else (at[0]+1,1)
      if 'drop' in stood:
        while step(drop)<=(tier,stage):
          nx=step(drop);p=DSHARE*(TOYS[nx[0]]['unlock'] if nx[1]==1 else STAGE[nx[0]][nx[1]-2])
          if c*.5<p: break
          c-=p;drop=nx;ev_.append((T/60,'drop%d.%d'%(nx[0]+1,nx[1])))
      if tier+1>=CNEEDS:
        while cannon is None or step(cannon)<=(tier,stage):
          nx=(4,1) if cannon is None else step(cannon);p=cannon_cost(*nx)
          if c*.5<p: break
          c-=p;cannon=nx;ev_.append((T/60,'cannon%d.%d'%(nx[0]+1,nx[1])))
    while True:
      cur=max(E(tier,u),1);o=[]
      gain=lambda v:E(tier,v)-cur
      for k in UP:
        if u[k]<len(UP[k]) and (k not in AT or AT[k] in stood):
          v=dict(u);v[k]+=1;v['dps']=dps(w,v['frenzy']);p=UP[k][u[k]]*(1-LGIVE['gear']*look('gear'))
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
        if goal or LOOKS and looks<44 and T<maxT: break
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
def looked(who): # what the looks cost in play
  name,sd=who; R=[play(sd,s) for s in range(6)]
  at=lambda k:round(st.median(next((t for t,e in x[1] if e==k),999) for x in R))
  rate=[sum(x[3][i][1] for x in R)/max(sum(x[3][i][0] for x in R),.01) for i in range(7)]
  return '\n'.join(['%s Divine machine %s; coins a minute by rarity %s'%(name,at('TIER7'),[round(x) for x in rate])]+
    ['   stage %d, %d a part: %.1f minutes at %s, %.1f at Divine; first %s, all eleven %s'%(i+2,p,p/rate[t],TOYNAMES[t],p/rate[6],at('look%d'%(i+2)),at('allLook%d'%(i+2))) for i,(p,t) in enumerate(zip(LCOST,(3,4,5,6)))])
TOYNAMES=('Common','Uncommon','Rare','Epic','Legendary','Mythic','Divine')
def SEEDS_(): return 4 if '--quick' in sys.argv else 12
def report(who):
  name,sd=who
  R=[play(sd,s) for s in range(SEEDS_())]
  won=lambda k:round(st.median(next((t for t,e in x[1] if e=='won%d'%k),999) for x in R),1)
  wins=['first won: '+', '.join('%s %s'%(n,won(i+1)) for i,n in enumerate(('Common','Uncommon','Rare','Epic','Legendary','Mythic','Divine')))]
  R=[(x[0],[e for e in x[1] if not e[1].startswith('won')],*x[2:]) for x in R] # a win is not something bought
  med=lambda f:round(st.median(f(x) for x in R),1)
  tt=lambda x,k:next((t for t,e in x[1] if e==k),999)
  out=[' '.join(map(str,[name,'longest wait before Divine',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:]) if b[0]<=tt(x,'TIER7'))),'first buy',med(lambda x:x[1][0][0]),*['T%d %s'%(i,med(lambda x:tt(x,'TIER%d'%i))) for i in range(2,8)],
    'toys',med(lambda x:x[2]),'charm rows full',med(lambda x:sum(e.startswith('charms') for _,e in x[1])),'a weapon at the top',med(lambda x:tt(x,'TOPWEAPON')),'last button',med(lambda x:max([t for t,e in x[1] if e.startswith('build')] or [0])),'first five minutes',med(lambda x:sum(not e.startswith('build') for t,e in x[1] if t<=5)),'everything',med(lambda x:x[0]/60),'longest wait',med(lambda x:max(b[0]-a[0] for a,b in zip(x[1],x[1][1:])))]))]
  out.append('   coins a minute by rarity '+str([round(sum(x[3][i][1] for x in R)/max(sum(x[3][i][0] for x in R),.01)) for i in range(7)]))
  rr=random.Random(5);n=3000
  for t,k,m in ((0,0,0),(6,0,0),(6,len(UP['kind']),4)):
    d=[grab(dict(step=t*3),dict(kind=k,dice=m),sd,rr) for _ in range(n)]
    out.append('   T%d dice%d of kind %d lands on the toy aimed at %.0f%%, win/clean/mint %s'%(t+1,m+DRIFT['cards'],k+1,100*sum(e[1] for e in d)/n,[round(sum(e[0]==i for e in d)/n,2) for i in (1,2,3)]))
  return '\n'.join(out+['   '+w for w in wins])
NAMES=TOYNAMES+('Astral','Primal','Abyssal','Eternal','Paradox','Infinite','Cosmic','Singularity')
def level_row(kind,t,s,u,n=4000,seed=7):
  r=random.Random(seed);sales=[];rars=[];T=0
  if kind=='claw':
    pit=[new_toy(r,t,s) for _ in range(PIT)]
    for _ in range(n):
      dt,g,won,_=cycle(t,u,.08,r,pit,s,even=True);T+=dt;sales.append(g);rars.append(won['r'])
  else:
    for _ in range(n):
      dt,g,rar=free_play(kind,t,s,u,r);T+=dt;sales.append(g);rars.append(rar)
  fee=fee_of(t,s) if kind=='claw' else 0
  mean=sum(sales)/n;med=st.median(sales)
  pool=odds(t,s);avg=sum(p*(i+1) for i,p in enumerate(pool))/100
  return dict(odds=pool,pool_rarity=avg,got_rarity=sum(rars)/n+1,mean=mean,median=med,fee=fee,sec=T/n,profit=mean-fee,minute=(mean-fee)*60/(T/n),lose=100*sum(x<fee for x in sales)/n)
def levels(sd=.08,seeds=1):
  snaps={}
  play(sd,3,snaps=snaps)
  out=[]
  for t in range(7):
    for s in (1,2,3):
      u,at=snaps.get((t,s)) or snaps[min((k for k in snaps if k>(t,s)),default=max(snaps))]
      for kind in ('claw','drop','cannon'):
        if kind=='cannon' and t<4: continue
        row=level_row(kind,t,s,u);row.update(kind=kind,t=t,s=s,at=at/60,
          cost=TOYS[t]['unlock'] if s==1 else STAGE[t][s-2])
        if kind=='drop': row['cost']*=DSHARE
        if kind=='cannon': row['cost']=cannon_cost(t,s)
        out.append(row)
  return out
def show_levels():
  print('%-7s %-13s %11s %8s %5s %5s %9s %9s %7s %5s %9s %10s %6s'%('machine','level','price','reached','pool','got','avg sale','typical','play','sec','profit','a minute','loses'))
  for x in levels():
    print('%-7s %-13s %11d %7.1fm %5.2f %5.2f %9d %9d %7d %5.0f %9d %10d %5.0f%%'%(x['kind'],NAMES[x['t']]+' '+'I'*x['s'],x['cost'],x['at'],x['pool_rarity'],x['got_rarity'],x['mean'],x['median'],x['fee'],x['sec'],x['profit'],x['minute'],x['lose']))
if __name__=='__main__':
  if '--levels' in sys.argv: show_levels(); sys.exit()
  from multiprocessing import Pool
  print('traits and sizes',('on: average value x%.2f, health x%.2f'%MEAN) if VARIANTS else 'off')
  with Pool(3) as pool:
    if LOOKS:
      for text in pool.map(looked,[('casual',.13),('average',.08),('sharp',.045)]): print(text)
    elif '--rebirths' in sys.argv:
      for text in pool.map(runs,[('casual',.13),('average',.08),('sharp',.045)]): print(text)
    else:
     for text in pool.map(report,[('casual',.13),('average',.08),('sharp',.045)]): print(text)
  if KEEPERS:
    for i,t in enumerate(TOYS[2:],2): # with the gear a player has about then
      u=dict(bag=i,buyer=i,magnet=i,core=i,frenzy=0,kind=i,dice=min(i,4),dps=dps([i*3]*min(i+2,len(TOOLS))))
      T,g=keeper(t,u); print('T%d coins a minute: Keeper %.0f, winning %.0f'%(i+1,g/T*60,ev(i,u,.08,2)*60))
  if '--log' in sys.argv: print([(round(t,1),e) for t,e in play(.08,3)[1]])
