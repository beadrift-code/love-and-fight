"""Bestiary filmstrips. Rows are boss phases. The first eight columns retain their original pose indices."""
from .canvas import Canvas, save, strip, gem, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, WALNUT, OAK, WINE, ROSE
from .mineworks import chest
from . import deep_enemies
from PIL import Image

SIZES = {"bat":(24,14), "slime":(17,15), "mimic":(19,16), "spore_bomber":(18,16),
         "cave_spider":(24,14), "mini_spider_queen":(34,20), "mini_fungal_colossus":(36,29),
         "lava_golem":(30,24), "goblin_bomber":(23,22), "skeleton":(25,24),
         "sniper_skeleton":(28,24), "shadow_assassin":(35,25), "abyss_shieldbearer":(35,29),
         "crimson_warlock":(34,30), "mini_crimson_duke":(34,30), "boss_warden":(38,34)}
BOSSES=("mini_spider_queen","mini_fungal_colossus","mini_crimson_duke","boss_warden")
COIL, LOCK, FOLLOW, SETTLE = range(8, 12)
PREPARE = (4, COIL, LOCK)
RELEASE = (5, FOLLOW)


def bat(c,f):
    cx=12; y=6+(f==2)
    span=[10,8,6,9,3,11,5,7,5,3,10,7][f]; top=[0,2,6,4,1,5,4,0,0,0,3,1][f]
    for side in [-1,1]:
        def at(x,h): return (cx+side*x,h)
        if f in PREPARE:
            # The outer fingers point up like two sickles; a dark notch separates them from the ears.
            high=0 if f==LOCK else 1
            c.poly("#764359",at(1,8),at(5,5),at(8,high+1),at(10,high),at(8,7),
                   at(6,6),at(6,10),at(3,8),edge=INK)
            c.line("#dc929b",at(2,7),at(6,4),at(9,high+1))
            if f==LOCK: c.line("#efd7bc",at(7,3),at(9,1))
            continue
        c.poly("#764657",at(1,y),at(4,top+2),at(span-2,top),at(span,top+1),at(span-1,top+5),
               at(span-3,top+3),at(span-5,top+6),at(4,y+3),at(1,y+4),edge=INK)
        c.line("#c17b7a",at(2,y),at(4,top+2),at(span-2,top+1))
        c.line("#995268",at(4,top+2),at(span-4,top+5))
    c.poly(MID,(9,y),(10,y-4),(12,y-1),(15,y-3),(15,y+2),(13,y+5),(11,y+4),edge=INK)
    c.line(SILVER,(10,y),(11,y-1));c.dot(GOLD,(14,y),(15,y));c.dot(PARCH,(14,y+2))
    if f in (COIL, LOCK):
        c.line(ROSE,(10,2),(11,4),(12,7),(14,8))
        if f == LOCK: c.line(PARCH,(14,6),(16,6))


def spider(c,f,queen,phase):
    w,h=c.w,c.h; x=w//2; y=h-7-(2 if f in (4,7) else 3 if f==COIL else -1 if f==LOCK else int(f==2))
    a="#665268" if not queen else "#91627a"
    for s in [-1,1]:
        for i in range(3):
            stride=(2 if f in (1,3,5) else 0)*(1 if i%2 else -1)
            bend=(x+s*(4+i*2), y-4+i+stride)
            if f in (COIL, LOCK):
                bend = (x+s*(5+i*2), y-6+i-(2 if queen and phase else 0))
            foot=(max(0,min(w-1,x+s*(w//2-2-i))), min(h-1,y+4+i+stride))
            c.line(INK,(x+s*2,y),bend,foot,width=2); c.line(a,bend,(foot[0],foot[1]-1))
    c.oval(a,(x-7,y-5,x+4,y+3),INK)
    c.poly("#887e98",(x-5,y-3),(x-1,y-4),(x+1,y-3),(x-2,y-1))
    c.oval("#493f53",(x+1,y-1,x+8,y+4),INK)
    for ex in (4,6): c.dot("#f4a47c",(x+ex,y),(x+ex+1,y+2))
    c.line(PARCH,(x+7,y+2),(x+8,y+4),(x+7,y+5))
    if f in PREPARE + RELEASE or (queen and phase):
        for offset in (0,2):
            reach=x+(10 if f==4 else (15 if queen else 11))-offset
            tip_y=y-(6 if f==4 else 0)+offset
            c.line(INK,(x+4,y+1),(reach-2,tip_y-1),(reach,tip_y+1),width=3)
            c.line(PARCH,(x+5,y),(reach-2,tip_y-1),(reach,tip_y+1))
    if f in (COIL, LOCK, FOLLOW):
        # A single forward spinneret opens on the ground spider. The queen fans hers around the abdomen.
        if queen and phase:
            for dx, dy in ((-8,-3),(-4,-6),(4,-6),(8,-3),(-6,2),(6,2)):
                c.line("#a185a5",(x+dx,y+dy),(x+dx+(1 if dx>0 else -1),y+dy-2))
                if f == LOCK: c.dot("#e1d3d2",(x+dx,y+dy-2))
        else:
            c.line("#c1a3ba",(x+5,y+1),(x+8,y),(x+10,y+1))
            if f == LOCK: c.dot(PARCH,(x+9,y))
    if queen:
        if phase:
            c.poly("#b1788a",(x-11,y-4),(x-13,y-8),(x-8,y-7),(x-6,y-9),(x-4,y-6),edge=INK)
            c.line(ROSE,(x-11,y-7),(x-8,y-5))
        for i in (-5,-2,1):
            c.poly(BRASS,(x+i-1,y-4),(x+i-2,y-9-phase*2),(x+i+2,y-5),edge=WALNUT)
        gem(c,x-2,y-3,2,"#cf84a2")


def mimic(c,f):
    closed=chest("normal",0)
    if f==0:
        c.paste(closed,(1,0))
        return
    # Same hardware and planks when moving. The hinge stays at the left while the
    # opposite corner exposes progressively more of the mouth.
    lip=[0,8,4,7,10,1,9,5,11,12,3,8][f]
    base=12 if f in (2,5,FOLLOW) else 13
    for x,dx in ((4,-1),(12,3)):
        c.line(WINE,(x,base-2),(x+dx,base+1),(x+dx+1,15),width=2)
        c.dot(PARCH,(x+dx+1,15))
    c.poly("#572f43",(2,base-4),(14,lip),(16,lip+1),(15,base),(3,base),edge=INK)
    c.line(ROSE,(4,base-1),(10,base-3),(15,base-2))
    c.paste(closed.crop((0,11,16,16)),(1,base-1))
    c.poly(OAK,(1,base-4),(2,base-6),(11,lip-2),(14,lip-2),(16,lip),(15,lip+1),(5,base-4),edge=INK)
    c.line(BRASS,(3,base-5),(11,lip-1),(14,lip-1))
    c.dot(GOLD,(12,lip),(13,lip))
    for x in (6,10,14):
        y=round((base-4)+(lip+1-(base-4))*(x-3)/12)
        c.line(PARCH,(x,y+1),(x,y+2 if f in (2,5) else y+1))
        if f in (2,5): c.dot(PARCH,(x-1,base-2))
    if f==5:
        c.line(WINE,(8,9),(12,8),(16,6),(18,7),width=3)
        c.line(ROSE,(10,8),(15,6),(18,7)); c.dot(PARCH,(15,1))
    elif f in PREPARE:
        c.line(ROSE,(10,11),(14,10),(16,10))
        if f==LOCK: c.line(PARCH,(13,10),(15,10))


def spore(c,f):
    # An insect under a bell-shaped fruiting body. The gill skirt opens in two fuse stages.
    top=[5,4,3,5,2,3,6,0,4,5,2,5][f]; rim=[9,9,8,10,9,8,10,9,10,11,8,9][f]
    width=8 if f==7 else (7 if f in (2,4) else 6); x=8
    for px,sgn in ((5,-1),(11,1)):
        c.line(INK,(px,rim+1),(px+sgn*2,12),(px+sgn*4,14),width=2)
        c.line("#888074",(px+sgn*2,12),(px+sgn*4,14))
    c.oval("#62546a",(4,rim-1,14,14),INK)
    c.line("#ada19d",(6,rim+2),(8,rim+3),(11,rim+2))
    c.dot(GOLD,(12,11),(14,11))
    for px,py in ((4,14),(6,15),(11,14),(13,15)): c.dot("#baa59e",(px,py))
    cap="#c27986" if f==7 else ("#99617d" if f==4 else "#775576")
    c.poly(cap,(x-width,rim),(x-width+1,top+3),(x-3,top+1),(x-2,top),(x+2,top),(x+4,top+2),(x+width-1,top+3),(x+width,rim),(x+3,rim+1),(x-3,rim+1),edge=INK)
    c.line("#c891a6",(x-width+2,top+3),(x-2,top+1),(x+1,top+1))
    gill="#f2cf96" if f==7 else ("#dfacaa" if f==4 else "#ab91a6")
    for px in range(x-width+2,x+width,3): c.line(gill,(px,rim-1),(px+1,rim))
    c.dot("#e4beac",(6,top+3),(10,top+2),(12,top+4))
    if f==7:
        for px,py in ((1,2),(3,0),(15,1),(17,4)): c.dot(GOLD,(px,py))


def slime(c,f):
    x=c.w//2; y=c.h-1; hop=[0,1,3,1,-1,2,0,1,-2,-4,3,0][f]
    if f in PREPARE:
        high={4:6,COIL:5,LOCK:4}[f]
        c.poly("#527e7b",(0,y-1),(0,y-3),(3,y-high),(7,y-high-1),(12,y-high),
               (16,y-3),(16,y-1),(12,y),(3,y),edge=INK)
        c.line("#a5daca",(2,y-3),(4,y-high+1),(8,y-high))
        c.line("#84b9a4",(3,y-1),(12,y-1),(15,y-2))
        c.dot(PARCH,(8,y-3),(13,y-2))
        c.dot(INK,(11,y-3),(14,y-3))
        return
    c.poly("#557d78",(1,y-2),(2,y-7-hop),(5,y-10-hop),(x+3,y-11-hop),(c.w-3,y-8-hop),(c.w-1,y-4),(c.w-2,y-1),(x+1,y),(3,y-1),edge=INK)
    c.poly("#7cb0a5",(3,y-6-hop),(5,y-9-hop),(x+2,y-10-hop),(x+4,y-9-hop),(x,y-8-hop))
    c.line("#c0dcb6",(4,y-8-hop),(7,y-10-hop))
    c.dot(INK,(x+2,y-6),(x+5,y-6)); c.dot(PARCH,(x+3,y-7))


def shell(c,phase):
    x,h=c.w//2,c.h-1
    for side in (-1,1):
        c.poly("#56665f",(x+side*3,h-6),(x+side*12,h-6),(x+side*14,h-2),(x+side*13,h),(x+side*3,h-1),edge=INK)
    c.poly("#4e585e",(x-16,h-6),(x-14,h-10),(x-9,h-15),(x-2,h-18),(x+5,h-17),(x+12,h-13),(x+16,h-7),(x+12,h-5),(x+5,h-6),(x,h-4),(x-6,h-6),(x-12,h-5),edge=INK)
    c.poly("#7f9588",(x-13,h-9),(x-8,h-14),(x-2,h-16),(x+3,h-15),(x-2,h-12),(x-7,h-10))
    for dx in (-10,-5,1,6,10): c.line("#b1c6a3",(x+dx,h-8),(x+dx+2,h-6))
    if phase:
        for dx,dy in ((-7,10),(5,12),(9,8)): gem(c,x+dx,h-dy,2,"#6caa90","#daebbe")


def giant(c,f,kind,phase):
    x=c.w//2; h=c.h-1; y=h-13+(f in [1,3,6]); s=1 if f in [0,3] else -1
    mushroom=kind=="mini_fungal_colossus"
    if mushroom and f==7:
        shell(c,phase)
        return
    if f in RELEASE: y+=2
    if f == COIL: y-=1
    if f == LOCK: y += 1 if mushroom else -1
    rock,light,vein=("#515866","#8a9c91","#b3daba") if mushroom else ("#494350","#777181","#f0a16c")
    for a in (-1,1):
        c.line(INK,(x+a*4,y+6),(x+a*(5+s),h-2),(x+a*7,h-1),width=5)
        c.line(rock,(x+a*4,y+6),(x+a*(5+s),h-2),width=3)
        elbow=(x+a*10,y-5 if f in PREPARE else y)
        fist=(x+a*(12 if f in PREPARE + RELEASE else 11), y-9 if f in PREPARE else (h-1 if f in RELEASE else y+6))
        if f in (COIL,LOCK):
            if mushroom:
                fist = (x+a*(11 if f==COIL else 8), y+4)
            else:
                fist = (x+a*(9 if f==COIL else 5), y-(10 if f==COIL else 13))
        elif f==SETTLE: fist=(x+a*12, h-5)
        c.line(INK,(x+a*5,y-2),elbow,fist,width=6)
        c.line(rock,(x+a*5,y-3),elbow,(fist[0],fist[1]-1),width=4)
        c.oval(rock,(fist[0]-3,fist[1]-3,fist[0]+2,fist[1]+1),INK)
        c.line(vein if f in PREPARE + RELEASE else light,(fist[0]-2,fist[1]-2),(fist[0],fist[1]-2))
        c.line(light,(x+a*8,y-2),(x+a*10,y-1))
    c.poly(rock,(x-6,y-4),(x,y-8),(x+7,y-4),(x+6,y+5),(x+2,y+8),(x-5,y+6),edge=INK)
    c.line(light,(x-5,y-3),(x-1,y-5),(x+2,y-5),width=2)
    c.line(vein,(x+2,y-2),(x,y+1),(x+3,y+1),(x+2,y+4))
    if mushroom:
        c.poly("#697477",(x-11,y-5),(x-8,y-10),(x-3,y-13),(x+5,y-13),(x+9,y-10),(x+12,y-6),(x+8,y-5),(x-3,y-4),edge=INK)
        c.line("#a3c0a1",(x-8,y-9),(x-4,y-11),(x+2,y-12),width=2)
        for k in (-6,-1,4,7): c.dot(vein,(x+k,y-8-abs(k)%3))
        if f in (COIL,LOCK,5):
            for dx in (-7,0,7):
                c.line("#526853",(x+dx-1,y-10),(x+dx,y-13),(x+dx+2,y-11),width=2)
                c.dot("#d6e2a2",(x+dx,y-(14 if f==LOCK else 12)))
        if phase: gem(c,x-9,y-2,3,"#84c9b0",PARCH);gem(c,x+10,y-4,3,"#84c9b0",PARCH)
    else:
        c.poly(rock,(x-3,y-6),(x-2,y-10),(x+3,y-10),(x+5,y-7),(x+4,y-4),edge=INK)
        c.line(vein,(x+1,y-7),(x+4,y-8))


def humanoid(c,f,kind,phase):
    x=c.w//2; floor=c.h-1; y=floor-13+(f in [1,3,6]); reach=3 if f==5 else (-2 if f==4 else 0)
    boss=kind in BOSSES; y-=3 if boss else 0
    if f in (COIL,LOCK):
        x -= 2 if kind in ("mini_crimson_duke","shadow_assassin","skeleton","goblin_bomber") else 1
        y += 2 if f==LOCK and kind!="boss_warden" else 1
    elif f==FOLLOW:
        x+=2
        y+=1
    if kind=="sniper_skeleton" and f in (4,5): y+=2 if f==4 else 1
    if kind=="goblin_bomber" and f==4: y+=1
    clothes={"skeleton":("#595360","#898491"),"goblin_bomber":("#6d6153","#aa9a6c"),
             "sniper_skeleton":("#455565","#8493a1"),"shadow_assassin":("#48394e","#917395"),
             "abyss_shieldbearer":("#444b5a","#87919c"),"crimson_warlock":("#65384b","#bd6d79"),
             "mini_crimson_duke":("#773e53","#cd8083"),"boss_warden":("#414859","#9096a8")}
    coat,hi=clothes[kind]; bone="#d5c8aa"
    for side in [-1,1]:
        stride = (4 if side == 1 else 1) if f in PREPARE + RELEASE else (2 if (f+(side==1))%4<2 else 0)
        c.line(INK,(x+side*2,y+6),(x+side*(2+stride),floor-2),(x+side*(3+stride)+1,floor),width=3)
        c.line(IRON if kind!="skeleton" else bone,(x+side*2,y+6),(x+side*(2+stride),floor-3))
    cloak=kind in ["crimson_warlock","shadow_assassin","mini_crimson_duke","boss_warden"]
    if cloak:
        hem=4 if f in PREPARE + RELEASE or phase else 1
        c.poly(coat,(x-3,y-3),(x+3,y),(x+5,floor-3),(x+1,floor-5),(x-4,floor-1),(x-4,floor-4),(x-7-hem,floor-2),edge=INK)
        c.line(hi,(x-3,y),(x-5,y+6),(x-6-hem,floor-4))
    c.poly(coat,(x-4,y-2),(x,y-4),(x+4,y-2),(x+4,y+4),(x+2,y+7),(x-4,y+6),edge=INK)
    c.line(hi,(x-3,y-2),(x,y-3),(x+2,y-2));c.line(BRASS,(x-3,y+4),(x+3,y+4))
    if kind in ["skeleton","sniper_skeleton","goblin_bomber"]:
        head=bone if kind!="goblin_bomber" else "#aaa475"
        c.oval(head,(x-3,y-9,x+4,y-3),INK)
        c.dot(INK,(x+1,y-6),(x+3,y-6),(x+1,y-3))
        if kind=="goblin_bomber":
            c.poly(head,(x-2,y-6),(x-6,y-8),(x-4,y-4),edge=INK)
            c.oval(WALNUT,(x-9,y-3,x-3,y+4),INK);c.dot(GOLD,(x-7,y-4))
        if kind=="sniper_skeleton": c.line(hi,(x-4,y-8),(x+1,y-9),(x+4,y-8),width=2)
        if kind=="skeleton":
            for step in (0,2): c.line(bone,(x-2,y+step),(x,y+step+1),(x+2,y+step))
    else:
        c.poly(coat,(x-4,y-4),(x-3,y-9),(x,y-11),(x+4,y-9),(x+5,y-5),(x+2,y-3),edge=INK)
        c.line(hi,(x-3,y-8),(x,y-10),(x+2,y-9));c.line(GOLD,(x+1,y-6),(x+4,y-7))
    if kind=="mini_crimson_duke" and phase:
        for side in (-1,1):
            c.poly("#833f58",(x+side*2,y),(x+side*8,y-5),(x+side*13,y-6),(x+side*9,y),(x+side*13,y+6),(x+side*5,y+4),edge=INK)
            c.line(ROSE,(x+side*4,y),(x+side*10,y-4))
    if kind=="boss_warden" and phase>=1:
        for side in (-1,1):
            c.poly(MID,(x+side*2,y-2),(x+side*6,y-6),(x+side*10,y-6),(x+side*8,y),(x+side*4,y+2),edge=INK)
            c.line("#b2a9ad",(x+side*4,y-3),(x+side*8,y-5))
    if kind=="boss_warden" and phase==2:
        for side in (-1,1):
            c.poly("#704555",(x+side*4,y),(x+side*10,y-4),(x+side*15,y-12),(x+side*14,y-4),(x+side*11,y-2),(x+side*12,y+1),(x+side*6,y+5),edge=INK)
            c.line(ROSE,(x+side*6,y),(x+side*12,y-6))
        c.line(PARCH,(x-2,y-6),(x,y-4),(x+4,y-6))
    if boss:
        for side in (-1,1):
            c.poly(BRASS,(x+side*2,y-9),(x+side*6,y-13-phase*2),(x+side*5,y-8),edge=WALNUT)
        gem(c,x,y,2,WINE)
    hx=x+4+reach; hy=y+1-(2 if f==4 else 0)
    if kind in ("skeleton","boss_warden","mini_crimson_duke","shadow_assassin"):
        if kind == "boss_warden" and f == 7:
            hand = (x+5,y-6); end = (x+8,max(0,y-19))
            c.line("#deb772",(x+9,2),(x+7,5),(x+10,5),(x+8,7))
        elif f in (COIL,LOCK):
            if kind in ("mini_crimson_duke","shadow_assassin"):
                hand=(x+1,y+3); end=(x-10,y+(5 if f==LOCK else 1))
            elif kind=="boss_warden":
                hand=(x+1,y-5); end=(x+(1 if f==LOCK else -6),max(0,y-18))
            else:
                hand=(x-2,y-4); end=(x-7 if f==COIL else x-11,y-8)
        elif f==4:
            hand=(x+1,y-3); end=(x-7,y-12)
        elif f==FOLLOW:
            hand=(x+6,y+2); end=(c.w-2,y+4)
        elif f==5:
            hand=(x+7,y+1); end=(c.w-1,y+1)
        else:
            hand=(hx,hy); end=(x+9,y-10)
        hx,hy=hand; tx,ty=end
        c.line(INK,(hx-1,hy+1),end,width=3)
        c.line(SILVER,hand,end,width=2)
        c.line(PARCH,(tx,ty),(tx-1,ty+1)); c.line(BRASS,(hx-1,hy-1),(hx+1,hy+1))
        if boss: c.dot(ROSE,(tx,ty+1))
        if f==LOCK:
            c.line("#f4d8b5",(tx-1,ty),(tx+1,ty))
            if kind=="boss_warden": c.line(ROSE,(hx+1,hy-1),(tx+1,ty+3))
    elif kind=="crimson_warlock":
        if f in (COIL, LOCK):
            hx, hy = x+4, y-(5 if f==LOCK else 2)
        else:
            hy-=3 if f in (4,5) else 0
        c.poly(WINE,(hx-3,hy-1),(hx,hy),(hx+3,hy-2),(hx+6,hy-2),(hx+4,hy+3),(hx,hy+4),(hx-4,hy+2),edge=INK)
        c.line(PARCH,(hx-3,hy-1),(hx,hy+1),(hx+4,hy-1))
        if f in PREPARE + RELEASE: gem(c,hx+1,hy-(5 if f==5 else 3),3 if f in (5,LOCK) else 2,WINE,PARCH if f==LOCK else ROSE)
    elif kind=="sniper_skeleton":
        hx=x+3; hy=y-3 if f==4 else (y-4 if f==5 else y+2)
        tx=c.w-1 if f==4 else c.w-3
        ty=hy if f==4 else (hy-4 if f==5 else hy+4)
        if f in (COIL,LOCK,FOLLOW):
            hx,hy=x+2,y-3
            tx,ty=c.w-1,hy+(2 if f==COIL else (-2 if f==FOLLOW else 0))
        c.line(INK,(hx-5,hy+1),(tx,ty),width=4); c.line(OAK,(hx-5,hy),(tx,ty),width=2)
        c.line(SILVER,(tx-5,ty-4),(tx-1,ty),(tx-5,ty+3))
        c.line(MID,(tx-5,ty-3),(hx,hy),(tx-5,ty+3)); c.dot(ROSE,(tx,ty))
    elif kind=="goblin_bomber":
        if f in PREPARE: hx,hy=x-(7 if f==LOCK else 5),y-(9 if f==COIL else 7)
        if f==5: hx,hy=x+8,y-3
        if f not in RELEASE:
            c.oval("#675969",(hx-2,hy-3,hx+3,hy+2),INK); c.line(BRASS,(hx,hy-3),(hx+1,hy-5))
            c.dot(GOLD,(hx+1,hy-5))
    elif kind=="abyss_shieldbearer":
        hx=x+2 if f in PREPARE else x+7 if f in RELEASE else x+6
        hy=y+3 if f==6 else y-2 if f==LOCK else y
        c.poly(IRON,(hx-2,hy-7),(hx+3,hy-9),(hx+6,hy-8),(hx+7,hy-4),(hx+6,hy+7),(hx+2,hy+10),(hx-2,hy+7),edge=INK)
        c.poly(MID,(hx,hy-6),(hx+3,hy-7),(hx+5,hy-5),(hx+4,hy+5),(hx+2,hy+7),(hx,hy+5),edge=SILVER)
        c.line(BRASS,(hx+2,hy-5),(hx+2,hy+5)); c.dot(GOLD,(hx+2,hy))
        if f in PREPARE + RELEASE:
            c.line(INK,(hx+2,hy),(hx+7,hy),width=3)
            c.line(PARCH if f==LOCK else SILVER,(hx+3,hy-1),(hx+7,hy-1))
    c.line(hi,(x,y-1),(hx-2,hy+2),(hx,hy),width=2)



def build():
    for kind,(w,h) in SIZES.items():
        rows=3 if kind=="boss_warden" else (2 if kind in BOSSES else 1)
        sheet=Image.new("RGBA",(w*12,h*rows))
        for phase in range(rows):
            cells=[]
            for f in range(12):
                c=Canvas(w,h)
                if kind=="bat": bat(c,f)
                elif kind in ("cave_spider","mini_spider_queen"): spider(c,f,kind in BOSSES,phase)
                elif kind=="mimic": mimic(c,f)
                elif kind=="spore_bomber": spore(c,f)
                elif kind=="slime": slime(c,f)
                elif kind in ("lava_golem","mini_fungal_colossus"): giant(c,f,kind,phase)
                elif kind=="shadow_assassin": deep_enemies.assassin(c,f)
                elif kind=="abyss_shieldbearer": deep_enemies.shieldbearer(c,f)
                elif kind=="crimson_warlock": deep_enemies.warlock(c,f)
                else: humanoid(c,f,kind,phase)
                cells.append(c.im)
            sheet.paste(strip(cells),(0,h*phase))
        name=kind if kind.startswith(("mini_","boss_")) else "mob_"+kind
        save(sheet,f"monsters/{name}.png")
