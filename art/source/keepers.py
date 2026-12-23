"""Keepers: the toys a player buys once and keeps, which rebuild after a smash. They live apart from the
toys that can be won:   python art/source/keepers.py src/shared/KeeperToys
The rarity here only sets the size limits; in the game a Keeper wears the player's newest rarity."""
import sys
from voxlib import Vox

def base(v): # a gold rim: the player's own
    v.plinth()
    v.palette[v.keys["rim"]-1]={"color":[255,214,74],"kind":"Neon"}
    return v

def pinata_pal():
    v=base(Vox("pinata_pal","Pinata Pal","Epic",18,20,18))
    v.use("pink","yellow","teal","orange","lilac","white","cream","red","ink","gold","sky","lime","gempink","neonpink")
    fringe=["pink","orange","yellow","teal","lilac"]
    # legs
    for z in (6,13):
        for y in range(1,6):
            v.box(4,y,z,6,y,z+2,fringe[(y//1)%5],mx=True)
        v.box(4,1,z,6,1,z+2,"gold",mx=True)
    # body in ruffled rows: every other row sticks out
    for y in range(5,12):
        out=(y%2==0)
        v.rbox(3 if out else 4,y,5 if out else 6,14 if out else 13,y,16 if out else 15,fringe[y%5],r=2)
    # saddle blanket + candy bag
    v.box(3,11,9,14,12,12,"red").box(3,8,9,3,11,12,"red",mx=True).box(3,8,9,3,8,12,"gold",mx=True)
    v.box(6,13,9,11,13,12,"gold")
    for x,z,c in ((6,9,"sky"),(8,10,"lime"),(10,9,"neonpink"),(7,12,"yellow"),(10,12,"white"),(9,11,"red")): v.put(x,14,z,c)
    # tail
    v.box(8,10,17,9,13,17,"pink").box(8,13,17,9,14,17,"yellow")
    # neck then head
    v.box(7,9,4,10,12,7,"teal").box(7,11,4,10,11,7,"yellow")
    v.rbox(4,12,1,13,18,8,"pink",r=2)
    for y,c in ((17,"yellow"),(18,"orange")): v.rbox(4,y,1,13,y,8,c,r=2)
    v.rbox(6,12,0,11,14,2,"cream",r=1)
    v.face(5,15,blush=False)
    v.box(8,13,0,9,13,0,"ink")
    # ears and rope loop
    v.box(4,19,4,5,19,5,"teal",mx=True); v.box(8,19,4,9,19,5,"gold")
    v.box(8,6,9,10,8,11,"gempink")
    return v.filling("yellow","sky","lime")

def gumball_golem():
    v=base(Vox("gumball_golem","Gumball Golem","Epic",18,20,16))
    v.use("red","crimson","gold","cream","steel","ink","white","glass","pink","yellow","lime","sky","orange","lilac","neonyellow","gemblue","navy")
    # feet, body
    v.rbox(4,1,4,7,3,11,"crimson",r=1,mx=True)
    v.rbox(4,3,3,13,10,12,"red",r=2)
    v.box(4,3,3,13,3,12,"gold",only="red").box(4,10,3,13,10,12,"gold",only="red")
    v.face(5,6)
    v.box(7,4,2,10,5,3,"steel").box(8,4,2,9,4,2,"ink")   # chute mouth
    v.put(8,4,1,"sky").put(9,4,1,"yellow")
    # globe
    v.box(6,11,5,11,11,10,"gold")
    v.ell(9,15,8,5.4,4.6,5.2,"glass",clip=(11,19))
    balls=["pink","yellow","lime","sky","orange","lilac","red"]
    n=0
    for y in range(12,17):
        for x in range(5,13):
            for z in range(4,12):
                if ((x-8.5)**2/21+(y-14.6)**2/15+(z-7.5)**2/20)<=1:
                    v.put(x,y,z,balls[(x//2+2*(y//2)+3*(z//2))%7])
    v.rbox(6,18,5,11,19,10,"red",r=1).box(8,19,7,9,19,8,"gold")
    # arms with big gumball fists
    for s,(c) in ((0,"sky"),(1,"yellow")):
        x=2 if s==0 else 15
        v.box(min(x+1,3) if s==0 else 14,8,7,3 if s==0 else 14,9,8,"steel")
        v.box(x,6,7,x,9,8,"steel")
        v.ell(2.2 if s==0 else 15.8,5,7,2.1,2.1,2.1,c)
    v.box(8,5,7,10,7,9,"gemblue")
    return v.filling("pink","sky","yellow")

def jester_box():
    v=base(Vox("jester_box","Jester in the Box","Epic",18,20,18))
    v.use("purple","navy","gold","red","lilac","white","cream","ink","sky","yellow","lime","neonpink","neoncyan","gemgreen","peach")
    # box
    v.rbox(3,1,4,14,7,15,"purple",r=.5)
    for y in (1,7): v.box(3,y,4,14,y,15,"gold",only="purple")
    for x in (3,14): v.box(x,1,4,x,7,4,"gold").box(x,1,15,x,7,15,"gold")
    # diamond on each side
    for y in range(2,7):
        w=2.6-abs(y-4)
        for x in range(4,14):
            if abs(x-8.5)<=w+.6: v.put(x,y,4,"neonpink" if abs(x-8.5)<=w-1 else "yellow")
        for z in range(5,15):
            if abs(z-9.5)<=w+.6: v.put(3,y,z,"yellow",mx=True)
    # crank
    v.box(15,4,9,16,5,10,"gold").box(17,4,9,17,7,10,"gold").box(16,7,9,17,8,10,"red")
    # open lid behind
    v.box(3,8,15,14,14,16,"purple").box(3,14,15,14,14,16,"gold").box(5,10,15,12,12,15,"lilac")
    # spring
    for y in range(8,12):
        v.cyl("y",9,9,y,y,2.4 if y%2==0 else 1.5,"yellow" if y%2==0 else "red")
    # head
    v.rbox(4,12,5,13,17,12,"peach",r=2)
    v.face(5,13,mouth="red")
    v.box(8,14,4,9,14,4,"red")
    # hat
    v.rbox(4,16,5,13,18,12,"purple",r=2,only=None); v.box(9,16,5,13,18,12,"lime",only="purple")
    v.box(4,16,4,13,16,5,"gold")
    v.box(2,17,8,3,18,9,"purple").box(0,15,8,1,18,9,"purple").box(0,13,8,1,14,9,"gold")
    v.box(14,17,8,15,18,9,"lime").box(16,15,8,17,18,9,"lime").box(16,13,8,17,14,9,"gold")
    v.box(8,19,8,9,19,9,"gold")
    v.box(8,3,9,10,5,11,"gemgreen")
    return v.filling("yellow","neoncyan","red")

def bop_bear():
    v=base(Vox("bop_bear","Bop Bag Bear","Epic",18,20,16))
    v.use("blue","sky","white","cream","red","crimson","gold","ink","yellow","navy","brown","tan","neoncyan","gemgold")
    # round weighted bottom, body widening
    v.ell(9,3.6,8,6.2,3.4,6,"navy",clip=(1,3))
    v.ell(9,4,8,6.4,3,6.2,"yellow",clip=(3,3))
    v.ell(9,7,8,5.8,5,5.6,"blue",clip=(4,11))
    v.ell(9,7,4.6,3.6,3.4,3.4,"cream",clip=(4,10),only="blue")
    # star badge on tummy
    for x,y in ((8,9),(9,9),(6,8),(7,8),(8,8),(9,8),(10,8),(11,8),(7,7),(8,7),(9,7),(10,7),(7,6),(8,6),(9,6),(10,6),(7,5),(10,5)): v.paint(x,y,"gold")
    # air valve
    v.box(8,5,14,9,6,14,"red")
    # head
    v.box(7,11,6,10,12,9,"blue")
    v.rbox(4,12,3,13,18,11,"blue",r=2.3)
    v.box(4,17,3,13,17,11,"red",only="blue").box(12,16,11,13,18,12,"red")
    v.rbox(6,12,2,11,13,4,"cream",r=.6).box(8,13,1,9,13,2,"ink")
    v.face(5,14)
    v.box(3,18,6,5,19,8,"blue",mx=True).box(4,18,6,4,18,6,"sky",mx=True)
    # gloves up in guard
    v.box(3,8,6,3,9,7,"blue",mx=True)
    v.rbox(0,8,2,3,11,5,"red",r=1.2,mx=True).box(0,8,6,3,8,6,"white",mx=True).box(1,8,5,2,9,6,"white",mx=True)
    v.box(3,10,2,3,11,3,"crimson",mx=True)
    v.box(8,4,7,9,6,9,"gemgold")
    return v.filling("sky","white","yellow")
ALL=[pinata_pal,gumball_golem,jester_box,bop_bear]

if __name__ == "__main__":
    for f in ALL:
        v = f(); d = v.save(sys.argv[1])
        print(f"{d['id']:16} grid {d['grid']} voxels {(v.g>0).sum():5} blocks {len(d['blocks']):4} biggest drop {v.biggest_drop():4.0%}")
