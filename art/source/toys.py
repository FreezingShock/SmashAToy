"""Original toy designs. Run: python toys.py <output folder>
Style: docs/reference/toy-style.md. Limits per rarity: voxlib.LIMITS.
Every toys_*.py module in this folder with an ALL list of toy functions is built too."""
import importlib, sys
from pathlib import Path
from voxlib import Vox

def biscuit_bot():
    v = Vox("biscuit_bot", "Biscuit Bot", "Common", 8, 11, 5)
    v.col("teal", "1FA7A0").col("cream", "FFE9C2").col("dark", "2B3142", "Rubber").col("orange", "FF8A3D")
    v.col("steel", "9AA7B8", "Metal").col("glow", "7DF3FF", "Glass").col("gem", "FF4FA3", "Gem")
    v.box(2,0,0,2,0,2,"dark",mx=True).box(2,1,1,2,1,2,"steel",mx=True)
    v.box(2,2,1,5,5,3,"teal").box(3,3,1,4,4,1,"cream").box(3,3,1,3,3,1,"orange").box(4,3,1,4,3,1,"glow")
    v.box(1,2,1,1,4,2,"teal",mx=True).box(1,1,1,1,1,2,"orange",mx=True)
    v.box(1,6,0,6,9,4,"cream").box(2,7,0,5,8,0,"dark").box(2,8,0,2,8,0,"glow",mx=True).box(3,7,0,4,7,0,"orange")
    v.box(0,7,1,0,8,2,"orange",mx=True).box(3,10,1,4,10,2,"steel")
    return v.box(3,3,2,4,4,2,"gem")

def sir_quackers():
    v = Vox("sir_quackers", "Sir Quackers", "Common", 6, 11, 8)
    v.col("yellow", "FFCF33").col("wing", "F7AE1B").col("beak", "FF7A2F", "Rubber").col("black", "262733", "Rubber")
    v.col("white", "FFFFFF").col("red", "E23D4E", "Trim").col("gem", "37D67A", "Gem")
    v.box(1,0,2,4,2,6,"yellow").box(2,3,3,3,3,6,"yellow").box(2,2,7,3,3,7,"yellow")
    v.box(0,0,3,0,2,5,"wing",mx=True)
    v.box(1,4,2,4,6,5,"yellow")
    v.box(1,4,0,4,4,1,"beak")
    v.box(1,5,2,1,6,2,"black",mx=True)
    v.box(0,7,1,5,7,6,"black").box(1,8,2,4,10,5,"black").box(1,8,2,4,8,5,"red")
    return v.box(2,1,4,3,2,4,"gem")

def taco_tumbler():
    v = Vox("taco_tumbler", "Taco Tumbler", "Uncommon", 14, 13, 8)
    v.col("mint", "5FD3A6").col("cream", "FFF3D9").col("red", "F0504B", "Trim").col("tire", "2A2C36", "Rubber").col("hub", "D7DEE8", "Metal")
    v.col("glass", "9BE3FF", "Glass").col("shell", "F6B73C").col("lettuce", "6CC644", "Trim").col("beef", "8A4B2A").col("lamp", "FFF07A", "Glass").col("gem", "4F8BFF", "Gem")
    for x in (1, 10):
        for z in (0, 6):
            v.box(x,0,z,x+2,2,z+1,"tire").box(x+1,1,z,x+1,1,z+1,"hub")
    v.box(0,2,1,13,2,6,"cream",only="").box(0,3,1,9,7,6,"mint").box(10,3,1,12,7,6,"mint").box(13,3,1,13,4,6,"mint")
    v.box(12,5,2,12,6,5,"glass").box(11,5,1,11,6,1,"glass").box(11,5,6,11,6,6,"glass")
    v.box(13,3,2,13,3,2,"lamp").box(13,3,5,13,3,5,"lamp")
    v.box(2,5,1,7,6,1,"tire").box(2,4,0,7,4,0,"hub")
    for x in range(1, 9): v.box(x,7,0,x,7,0,"red" if x % 4 in (1, 2) else "cream")
    # roof taco: two shells with filling between
    for x0, x1, y in ((3,8,8),(2,9,9),(2,9,10),(3,8,11),(4,7,12)):
        v.box(x0,y,2,x1,y,2,"shell").box(x0,y,5,x1,y,5,"shell")
        v.box(x0,y,3,x1,y,4,"beef")
    v.box(3,12,3,8,12,4,"lettuce",only="").box(4,12,3,4,12,3,"red").box(7,12,4,7,12,4,"red")
    return v.box(5,4,3,6,5,4,"gem")

def dozer_dino():
    v = Vox("dozer_dino", "Dozer Dino", "Uncommon", 8, 15, 14)
    v.col("green", "57B84A").col("belly", "D9F29B").col("spike", "FF7043", "Trim").col("hat", "FFC526").col("black", "24262F", "Rubber")
    v.col("white", "FFFFFF").col("steel", "AEB9C7", "Metal").col("gem", "C04DFF", "Gem")
    v.box(1,0,3,2,1,7,"green",mx=True).box(1,0,3,2,0,3,"white",mx=True)
    v.box(1,2,4,6,7,8,"green").box(2,2,4,5,6,4,"belly")
    v.box(2,2,9,5,4,10,"green").box(2,1,10,5,3,11,"green").box(3,0,11,4,1,13,"green")
    v.box(0,4,4,0,5,5,"green",mx=True).box(0,4,3,0,4,3,"white",mx=True)
    v.box(1,8,2,6,11,7,"green").box(1,8,0,6,9,1,"green").box(1,8,0,6,8,3,"belly")
    for x in (1,3,4,6): v.box(x,8,0,x,8,0,"white")
    v.box(2,9,0,2,9,0,"black",mx=True).box(2,10,2,2,11,2,"white",mx=True).box(2,10,2,2,10,2,"black",mx=True)
    v.box(0,12,1,7,12,8,"hat").box(1,13,2,6,13,7,"hat").box(2,14,3,5,14,6,"hat").box(3,13,2,4,14,7,"steel")
    for y, z in ((7,9),(5,9),(5,11),(3,12)): v.box(3,y,z,4,y,z,"spike")
    v.box(3,5,10,4,5,10,"spike").box(3,2,12,4,2,12,"spike")
    return v.box(3,4,6,4,5,6,"gem")

def moonpop_rocket():
    v = Vox("moonpop_rocket", "Moonpop Rocket", "Rare", 10, 16, 10)
    v.col("white", "F4F6FF").col("pink", "FF5C93").col("navy", "2C3A78").col("steel", "9AA7B8", "Metal").col("glass", "86E8FF", "Glass")
    v.col("flame", "FFB52E", "Glass").col("moon", "FFE27A", "Trim").col("gem", "38F0C0", "Gem")
    c = 5
    v.cyl("y",c,c,0,0,1.6,"flame").cyl("y",c,c,1,1,2.3,"steel").cyl("y",c,c,2,3,3.0,"navy").cyl("y",c,c,4,9,3.3,"white")
    v.cyl("y",c,c,6,6,3.3,"pink").cyl("y",c,c,10,11,3.0,"pink").cyl("y",c,c,12,13,2.3,"pink").cyl("y",c,c,14,14,1.0,"pink")
    v.box(4,15,4,5,15,5,"moon")
    for y0, y1, a in ((0,3,0),(1,5,1)):
        v.box(a,y0,4,a,y1,5,"pink",only="").box(9-a,y0,4,9-a,y1,5,"pink",only="")
        v.box(4,y0,a,5,y1,a,"pink",only="").box(4,y0,9-a,5,y1,9-a,"pink",only="")
    v.box(3,7,1,6,9,2,"steel",only=None).box(4,7,1,5,9,1,"glass").box(5,9,1,5,9,1,"white")
    return v.box(4,7,4,5,8,5,"gem")

def spore_cottage():
    v = Vox("spore_cottage", "Spore Cottage", "Rare", 12, 14, 12)
    v.col("stem", "FBE7CF").col("cap", "D9435F").col("spot", "FFF6EE", "Trim").col("grass", "6DBE52", "Trim").col("wood", "8C5A3B").col("glass", "FFD97A", "Glass")
    v.col("gill", "E9B99A").col("stone", "A3A8B5", "Metal").col("leaf", "3E9B57", "Trim").col("gem", "FF9D2E", "Gem")
    c = 6
    v.cyl("y",c,c,0,0,5.3,"grass").cyl("y",c,c,1,6,2.9,"stem")
    v.cyl("y",c,c,7,7,4.4,"gill").ell(c,7.4,c,5.6,5.6,5.6,"cap",clip=(8,13))
    for cx, cy, cz, r in ((6,11.5,1.6,1.7),(1.5,9.5,4,1.4),(10.5,9.5,4,1.4),(1.5,9,8.5,1.4),(10.6,9,8,1.5),(6,9.5,11,1.7),(6,13.4,6,1.6)):
        v.ell(cx,cy,cz,r,r,r,"spot",only="cap")
    v.box(5,1,3,6,4,3,"wood").box(6,2,3,6,2,3,"glass").box(5,0,1,6,0,2,"stone")
    v.box(2,3,5,2,4,6,"wood").box(2,3,5,2,3,5,"glass").box(9,3,5,9,4,6,"wood").box(9,3,6,9,3,6,"glass")
    v.box(8,10,8,9,13,9,"stone").box(1,1,3,2,2,3,"leaf",only="").box(9,1,3,10,1,3,"leaf",only="").box(2,1,4,2,2,4,"leaf",only="")
    return v.box(5,3,5,6,4,6,"gem")

def dj_inkwell():
    v = Vox("dj_inkwell", "DJ Inkwell", "Epic", 14, 15, 10)
    v.col("purple", "7B4BE0").col("light", "B79CFF", "Rubber").col("black", "1F2030", "Rubber").col("white", "FFFFFF").col("neon", "35F2D0", "Glass")
    v.col("pink", "FF4FB0").col("steel", "B4BECC", "Metal").col("deck", "343A55").col("gem", "FFE14D", "Gem")
    # desk at the front, octopus behind
    v.box(2,0,0,11,2,3,"deck").box(1,3,0,12,3,3,"steel")
    for i, x in enumerate(range(3, 11)):
        v.box(x,1,0,x,1 + i % 2,0,"neon" if i % 2 else "pink")
    v.box(2,4,1,4,4,2,"black",mx=True).box(3,4,1,3,4,1,"pink",mx=True).box(6,4,1,7,4,2,"neon")
    v.box(4,0,5,9,5,7,"purple").box(3,6,4,10,11,8,"purple").box(4,12,5,9,13,7,"purple")
    v.box(0,0,5,3,0,6,"purple",mx=True).box(0,1,5,0,2,6,"purple",mx=True).box(2,0,7,3,1,9,"purple",mx=True).box(0,2,5,0,2,6,"light",mx=True)
    v.box(2,6,3,2,6,6,"purple",mx=True).box(2,5,2,3,5,3,"purple",mx=True).box(2,6,2,2,6,3,"purple",mx=True).box(3,4,2,3,4,2,"light",mx=True)
    v.box(4,8,4,5,10,4,"white",mx=True).box(5,8,4,5,9,4,"black",mx=True).box(6,7,4,7,7,4,"pink")
    v.box(2,8,6,2,11,8,"black",mx=True).box(1,8,6,1,10,8,"neon",mx=True).box(2,12,7,3,13,7,"steel",mx=True).box(4,14,7,9,14,7,"steel")
    return v.box(6,9,6,7,10,7,"gem")

def geode_dragon():
    v = Vox("geode_dragon", "Geode Dragon", "Legendary", 14, 16, 14)
    v.col("rock", "3B4266").col("rock2", "596293").col("gold", "FFC23A", "Metal").col("crystal", "57E6FF", "Glass").col("crystal2", "C77DFF", "Glass").col("eye", "FFF04D", "Glass")
    v.col("white", "FFFFFF").col("wing", "7A3FF0", "Rubber").col("gem", "FF3D81", "Gem")
    v.box(3,0,3,5,1,5,"rock",mx=True).box(3,0,2,5,0,2,"gold",mx=True).box(3,0,7,5,2,9,"rock",mx=True).box(3,0,6,5,0,6,"gold",mx=True)
    v.box(4,2,4,9,7,9,"rock").box(3,3,5,10,6,8,"rock")
    for y in range(2, 8): v.box(5,y,3,8,y,3,"gold" if y % 2 else "rock2")
    v.box(5,2,10,8,4,11,"rock").box(6,2,12,7,3,12,"rock").box(6,3,13,7,5,13,"crystal")
    v.box(5,8,3,8,9,5,"rock").box(6,8,3,7,9,3,"rock2")
    v.box(4,10,2,9,13,6,"rock").box(5,10,0,8,11,1,"rock2").box(5,10,0,8,10,3,"gold")
    v.box(5,9,0,5,9,0,"white",mx=True).box(4,12,2,5,12,2,"eye",mx=True).box(5,11,0,5,11,0,"rock",mx=True)
    v.box(4,14,4,4,14,5,"gold",mx=True).box(3,15,5,4,15,5,"gold",mx=True).box(6,14,3,7,15,4,"crystal").box(6,14,5,7,14,5,"crystal2")
    # wings
    v.box(2,6,8,3,7,8,"rock",mx=True).box(1,7,8,2,9,8,"rock",mx=True).box(0,9,8,1,13,8,"rock",mx=True)
    v.box(1,5,9,3,9,9,"wing",mx=True).box(2,10,8,3,11,8,"wing",mx=True).box(0,6,9,0,11,9,"wing",mx=True).box(0,14,8,0,15,8,"gold",mx=True)
    v.box(0,8,9,1,9,9,"wing",mx=True)
    # crystal back
    v.box(6,7,7,7,10,8,"crystal").box(5,7,8,5,9,9,"crystal2").box(8,7,9,8,9,9,"crystal").box(6,6,10,7,7,10,"crystal2")
    return v.box(6,4,6,7,6,7,"gem")

ALL = [biscuit_bot, sir_quackers, taco_tumbler, dozer_dino, moonpop_rocket, spore_cottage, dj_inkwell, geode_dragon]

for path in sorted(Path(__file__).parent.glob("toys_*.py")):
    ALL += importlib.import_module(path.stem).ALL

if __name__ == "__main__":
    bad = 0
    only = set(sys.argv[2:])
    for f in ALL:
        if only and f.__name__ not in only:
            continue
        try:
            v = f(); d = v.save(sys.argv[1])
            print(f"{d['id']:18}{d['rarity']:10} grid {d['grid']} voxels {(v.g>0).sum():5} blocks {len(d['blocks']):4} biggest drop {v.biggest_drop():4.0%}")
        except AssertionError as e:
            bad += 1; print(e)
    sys.exit(bad)
