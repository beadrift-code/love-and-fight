"""Footprint-sized furniture, merchants and side-view architectural fittings."""
import math

from .canvas import *
from .companions import rose

# A cell occupies eight master pixels; the doubled exports occupy sixteen world pixels.
SIZES = {
    (3,2): "coffin_bed oak_bed silk_hammock jelly_bed gold_hoard_bed prayer_cot dining_table crystal_cushion",
    (1,2): "candelabra soul_lantern gargoyle amber_lamp obsidian_brazier relic_chalice",
    (2,2): "chandelier cauldron spider_loom glow_lantern treasure_chest_decor star_altar moon_chandelier silk_chandelier slime_fountain relic_heart relic_idol",
    (2,3): "vanity_mirror velvet_drape bookshelf wine_cabinet silk_canopy alchemy_shelf lava_drape astral_orrery relic_painting",
    (3,3): "fireplace blood_organ dragon_throne",
    (3,1): "crimson_rug silk_carpet",
    (1,1): "rose_vase",
}


def furniture(name,w,h):
    c=Canvas(w,h); x=w//2; floor=h-1
    tone=WINE if name in ("coffin_bed","crimson_rug","velvet_drape","wine_cabinet","blood_organ") else (
        "#779699" if name in ("jelly_bed","crystal_cushion","glow_lantern","alchemy_shelf","slime_fountain") else
        "#87728e" if name in ("silk_hammock","silk_canopy","silk_carpet","silk_chandelier","astral_orrery") else "#947751")
    if name.endswith(("_bed","_cot","_hammock","_cushion")):
        c.box(WALNUT,(1,h-7,w-2,h-3),INK)
        for a in (2,w-4): c.box(OAK,(a,h-5,a+1,h-1),INK)
        c.poly(tone,(1,h-7),(3,3),(5,2),(7,6),(w-3,7),(w-1,9),(w-3,h-4),(2,h-4),edge=INK)
        c.line(PARCH,(4,5),(7,5),(10,7),width=2);c.line(BRASS,(10,8),(w-3,9))
        c.line(SILVER,(11,9),(11,h-5));c.dot(GOLD,(13,10),(16,11),(19,10))
        if name=="coffin_bed": c.line(BRASS,(1,7),(5,1),(10,1),(14,5))
        elif name=="silk_hammock": c.line(SILVER,(0,1),(4,8),(13,12),(21,7),(23,1))
        elif name=="gold_hoard_bed":
            for a,b in [(15,6),(18,5),(20,7),(13,7)]: c.line(GOLD,(a,b),(a+2,b))
        elif name=="prayer_cot": c.line(PARCH,(3,1),(3,7));c.line(PARCH,(1,3),(5,3))
        elif name in ("jelly_bed","crystal_cushion"): c.line(ICE,(7,7),(13,6),(17,8))
    elif name in ("bookshelf","wine_cabinet","alchemy_shelf","blood_organ"):
        c.box(WALNUT,(1,2,w-2,floor),INK);plank(c,0,0,w,4)
        for yy in (10,18):
            plank(c,1,yy,w-2,3)
            for i,co in enumerate((tone,BRASS,"#5c7077",WINE)):
                xx=3+i*max(2,(w-5)//4)
                if name in ("wine_cabinet","alchemy_shelf"):
                    c.box(co,(xx,yy-4,xx+2,yy-1),INK);c.dot(GOLD,(xx+1,yy-5));c.dot(PARCH,(xx+1,yy-3))
                elif name=="blood_organ":
                    c.box(IRON,(xx,3+i,xx+2,yy),INK);c.line(SILVER,(xx+1,4+i),(xx+1,yy-1))
                else:
                    c.box(co,(xx,yy-5+i%2,xx+1,yy-1));c.dot(PARCH,(xx,yy-2))
        if name=="blood_organ": c.line(PARCH,(4,20),(w-5,20));c.line(INK,(4,21),(w-5,21))
    elif name in ("silk_carpet","crimson_rug"):
        c.poly(tone,(1,4),(w-4,3),(w-1,6),(2,7),edge=INK)
        c.line(BRASS,(3,5),(w-5,4))
        for a in range(3,w-2,4): c.dot(PARCH,(a,6))
    elif name in ("velvet_drape","silk_canopy","lava_drape"):
        plank(c,0,1,w,3)
        for s in (-1,1):
            c.poly(tone,(x+s,3),(x+s*7,3),(x+s*5,13),(x+s*7,22),(x+s*3,20),(x+s*3,14),edge=INK)
            c.line(BRASS,(x+s*4,13),(x+s*6,13));c.line(ROSE if name=="velvet_drape" else SILVER,(x+s*5,4),(x+s*4,10))
        if name=="lava_drape": gem(c,x,9,4,BRASS)
    elif name in ("chandelier","silk_chandelier","moon_chandelier","glow_lantern"):
        c.line(IRON,(x,0),(x,7));c.line(BRASS,(2,7),(4,10),(x,12),(w-4,10),(w-2,7))
        for xx in (3,x,w-4):
            if name in ("chandelier","moon_chandelier"): flame(c,xx,7)
            else: gem(c,xx,10,3,tone,ICE)
        if name=="moon_chandelier": c.oval(PARCH,(x-2,8,x+2,12));c.oval(WALNUT,(x,7,x+3,10))
    elif name in ("soul_lantern","amber_lamp","candelabra","obsidian_brazier"):
        c.box(IRON,(1,h-2,w-2,floor),INK);c.line(BRASS,(x,h-2),(x,6),width=2)
        if name=="candelabra":
            c.line(BRASS,(0,6),(2,8),(5,8),(7,5))
            for xx,yy in [(1,6),(4,4),(7,6)]: c.line(PARCH,(xx,yy),(xx,yy-2));flame(c,xx,yy-2)
        elif name=="obsidian_brazier":
            c.poly(MID,(0,7),(7,7),(5,11),(2,11),edge=INK);flame(c,x,7,ROSE,GOLD)
        else:
            c.oval(tone,(1,2,7,9),INK);c.line(ICE if name=="soul_lantern" else GOLD,(3,4),(3,7),width=2)
            c.line(BRASS,(1,9),(6,9))
    elif name in ("rose_vase","relic_chalice","relic_idol","relic_heart","treasure_chest_decor"):
        if name=="rose_vase":
            c.oval("#c8bcaa",(2,4,6,7),INK);c.line("#789474",(3,5),(4,1));rose(c,4,2,2)
        elif name=="treasure_chest_decor":
            c.box(OAK,(1,7,w-2,h-2),INK);c.poly(BRASS,(1,7),(3,4),(11,4),(14,7),edge=INK)
            c.line(GOLD,(3,6),(11,6));gem(c,x,10,2,GOLD)
        else:
            plank(c,1,h-4,w-2,4)
            if name=="relic_chalice":
                c.poly(BRASS,(0,3),(7,3),(6,7),(4,9),(4,11),(6,12),(1,12),(3,10),(2,8),edge=INK)
                c.line(GOLD,(1,4),(5,4))
            elif name=="relic_heart": gem(c,x,6,5,"#ba5866",PARCH)
            else:
                c.poly(BRASS,(3,4),(5,5),(6,1),(8,4),(11,1),(12,7),(9,12),(4,11),edge=INK)
                c.dot(GOLD,(6,6),(10,6));c.line(GOLD,(5,9),(9,10))
    elif name in ("dining_table","star_altar","spider_loom"):
        for a in (2,w-4):c.line(WALNUT,(a,8),(a-1,h-1),width=3)
        plank(c,0,7,w,4)
        if name=="dining_table":
            c.poly(PARCH,(5,7),(14,7),(13,11),(9,13),(6,11)); c.dot(WINE,(9,9),(12,9))
            c.box(BRASS,(16,4,18,6));rose(c,17,3,2)
        elif name=="star_altar": c.oval("#66657e",(2,5,13,8),BRASS);gem(c,8,4,2,ICE)
        else:
            c.line(OAK,(2,2),(3,12));c.line(OAK,(13,2),(12,12))
            for a in (4,6,8,10): c.line(SILVER,(a,4),(a+2,9))
    elif name in ("vanity_mirror","relic_painting","astral_orrery"):
        plank(c,2,h-4,w-4,4)
        if name=="astral_orrery":
            c.oval(MID,(0,2,w-1,17),BRASS);c.d.arc((2,5,13,12),10,330,fill=GOLD);gem(c,x,9,3,"#7c9da1")
            c.line(IRON,(4,16),(10,3))
        else:
            c.poly(BRASS,(1,6),(x,1),(w-2,6),(w-2,18),(x,21),(1,18),edge=INK)
            c.box("#7e8798" if name=="vanity_mirror" else WINE,(3,7,w-4,17))
            if name=="vanity_mirror": c.line("#c0c5c6",(4,14),(10,8),width=2)
            else: c.oval(BRASS,(6,8,9,12));c.poly(MID,(4,16),(6,12),(10,12),(12,16))
    elif name in ("fireplace","dragon_throne","gargoyle"):
        c.poly(MID,(0,floor),(1,h//2),(w//4,h//2-1),(w//4,4),(x,1),(w-3,4),(w-3,h//2),(w-1,h//2+2),(w-1,floor),edge=INK)
        c.line(IRON,(1,h//2+1),(x,h//2-1),(w-2,h//2))
        if name=="fireplace":
            c.oval(INK,(5,9,18,24));c.box(INK,(5,17,18,23))
            for xx,yy in [(9,21),(12,19),(15,21)]:flame(c,xx,yy,ROSE,GOLD)
        elif name=="dragon_throne":
            c.poly(WINE,(6,6),(12,3),(17,5),(16,16),(8,17),edge=INK);gem(c,x,8,3,BRASS)
            plank(c,4,17,16,4)
        else: c.poly(IRON,(0,3),(3,6),(6,3),(6,11),(2,10),edge=INK);c.dot(GOLD,(4,7))
    elif name in ("cauldron","slime_fountain"):
        c.oval(IRON,(1,5,14,14),INK); c.oval("#83a99d",(2,4,13,8),INK);c.line(ICE,(4,6),(9,6))
        for a in (3,12): c.line(WALNUT,(a,13),(a-1,15))
        if name=="slime_fountain": c.line(ICE,(5,5),(7,1),(9,0),(10,2));c.dot(PARCH,(12,2))
    else:
        raise ValueError(name)
    return c.im


def merchant(kind,f):
    c=Canvas(16,24);y=f
    outfit,hair,trim={"smith":("#6e5351","#9e867a","#d2a073"),"carpenter":("#7e6852","#a46e59","#d0ab74"),"alchemist":("#56546c","#5c4650","#9ba7b3")}[kind]
    for x in (6,10): c.box(INK,(x-1,17,x+1,23));c.line(OAK,(x,19),(x,22))
    c.poly(outfit,(4,9+y),(11,8+y),(13,12+y),(12,18),(3,18),edge=INK)
    c.poly(trim,(6,11+y),(9,10+y),(10,17),(6,17),edge=WALNUT)
    c.oval("#d0a486",(5,3+y,12,10+y),INK);c.dot(INK,(11,6+y))
    c.line(hair,(5,5+y),(7,2+y),(12,3+y),width=2)
    if kind=="smith":
        c.poly(hair,(6,7+y),(9,8+y),(12,7+y),(11,12+y),(8,11+y),edge=WALNUT);c.box(IRON,(11,12,15,14),INK)
    elif kind=="alchemist":
        c.poly(outfit,(2,5+y),(5,4+y),(9,y),(11,4+y),(14,5+y),edge=INK);gem(c,13,14,2,ICE)
    else:
        c.line(trim,(4,7),(3,11),(4,15),width=2);c.line(SILVER,(11,15),(14,11))
    return c.im


def stall(kind):
    c=Canvas(40,28); a={"smith":"#6d5261","furn":"#92715b","alch":"#536b76"}[kind]
    for x in (3,35):plank(c,x,6,3,22)
    c.poly(a,(0,9),(4,2),(31,1),(39,7),(39,10),(32,10),(29,8),(24,10),(18,8),(12,10),(8,8),(3,10),edge=INK)
    for x in (6,16,26):c.line(BRASS,(x,3),(x-2,7))
    plank(c,1,21,38,4);plank(c,3,25,34,3)
    for x in (8,15,27): 
        if kind=="alch": c.oval("#729487",(x,17,x+4,20),INK);c.dot(GOLD,(x+2,16))
        elif kind=="furn": c.box(OAK,(x,17,x+4,20),INK);c.line(PARCH,(x,17),(x+2,17))
        else: c.line(SILVER,(x,19),(x+4,16),width=2);c.dot(BRASS,(x,20))
    return c.im


def carriage():
    c=Canvas(48,32)
    for x in (10,37):
        c.oval(WALNUT,(x-5,21,x+5,31),INK);c.oval(IRON,(x-3,23,x+3,29),BRASS)
        c.line(WALNUT,(x-3,26),(x+3,26));c.line(WALNUT,(x,23),(x,29));c.dot(GOLD,(x,26))
    c.poly("#79574b",(1,21),(3,10),(7,5),(14,2),(32,2),(39,5),(44,12),(45,22),(40,25),(9,24),edge=INK)
    c.poly(WINE,(2,13),(4,6),(11,2),(30,1),(38,4),(42,9),(36,8),(30,6),(10,7),(6,12),edge=INK)
    for x in (9,19,31): c.box(WALNUT,(x,9,x+7,19),INK);c.box("#b28a80",(x+1,10,x+5,15));c.line(BRASS,(x+3,10),(x+3,15))
    plank(c,3,21,40,3);c.line(BRASS,(42,12),(46,12),(46,15));flame(c,45,20)
    return c.im


def roof():
    c=Canvas(150,29)
    # Slate courses on a mansard roof, with an iron finial over the dormer.
    c.box("#6b5456",(23,4,30,22),INK); c.box("#a08376",(22,3,31,5),INK)
    base=[(0,26),(8,22),(15,12),(19,10),(131,10),(135,13),(143,23),(149,25),(149,27),(0,28)]
    c.poly("#4d4757",*base,edge=INK)
    for y,left in ((13,16),(16,14),(19,11),(22,8),(25,3)):
        c.line("#706574",(left,y),(149-left,y))
        for x in range(left+2+(y%2)*3,146-left,8):
            c.line("#3a3545",(x,y+1),(x-1,y+2))
    c.line("#aa8980",(18,10),(131,10))
    c.poly("#5b4653",(58,23),(75,5),(92,23),edge=INK)
    c.line("#ba9990",(57,23),(75,4),(93,23),width=2)
    c.line("#423845",(61,23),(75,8),(88,22))
    c.oval("#352f42",(70,12,80,22),BRASS); c.line("#af9393",(73,18),(77,18));c.line("#af9393",(75,15),(75,20))
    c.line(INK,(75,0),(75,5));c.dot(GOLD,(75,1))
    for x in (7,141): c.line(INK,(x,19),(x,25));c.dot(BRASS,(x,18))
    c.line(BRASS,(1,26),(148,26)); c.line(WALNUT,(2,27),(147,27))
    return c.im


def tree(variant):
    c=Canvas(37,48); shadow="#484453"; mid="#5d5962"; color="#766b6b"; rim="#928078"
    c.line("#4a3c42",(16,47),(18,36),(18,21),width=4)
    for x,y,stem in ((6,22,31),(29,17,31),(9,13,26),(25,9,22),(15,6,20)):
        c.line("#59474b",(18,stem),(x,y+1),width=2)
    for j,(x,y,w) in enumerate(((14,7,9),(22,10,12),(8,13,11),(26,17,10),(13,18,14),(7,22,9),(23,22,10))):
        y+=variant*(j%3-1)
        c.poly(shadow,(x-w//2-2,y),(x-w//2,y-4),(x-1,y-6),(x+4,y-5),(x+w//2+2,y),(x+w//2,y+4),(x+1,y+6),(x-w//2,y+4))
        c.poly(mid,(x-w//2-1,y),(x-w//2,y-3),(x-1,y-5),(x+4,y-3),(x+5,y),(x+1,y+2),(x-3,y+1))
        c.line(color,(x-w//2,y-2),(x-2,y-4),(x+1,y-4))
        c.dot(rim,(x-3,y-4),(x+1,y-3))
    c.line("#846752",(17,43),(19,37),(19,31)); c.line(WALNUT,(13,47),(17,45),(21,47))
    return c.im


def estate_station(stash):
    c=Canvas(24,16)
    if stash:
        c.poly(OAK,(1,7),(3,4),(6,3),(18,3),(22,6),(22,14),(20,15),(2,15),edge=INK)
        for x in (4,17): c.box(IRON,(x,5,x+2,13),INK); c.dot(SILVER,(x+1,6),(x+1,12))
        c.line(BRASS,(3,5),(19,5)); c.line(INK,(2,9),(21,9));gem(c,12,9,3,BRASS,GOLD)
    else:
        plank(c,0,7,24,4)
        for x in (2,18):plank(c,x,10,3,6)
        plank(c,3,13,16,2)
        c.poly(IRON,(2,3),(13,3),(12,5),(9,6),(10,7),(4,7),(6,5),edge=INK);c.line(SILVER,(3,3),(12,3))
        c.oval(WALNUT,(16,1,21,6),INK);c.line(BRASS,(17,3),(20,4));c.dot(GOLD,(18,2))
    return c.im


def build():
    for (tw,th),names in SIZES.items():
        for name in names.split():save(furniture(name,tw*8,th*8),f"furniture/furn_{name}.png")
    for kind in ("smith","carpenter","alchemist"): save(strip([merchant(kind,i) for i in range(2)]),f"characters/npc_{kind}.png")
    for kind in ("smith","furn","alch"):save(stall(kind),f"furniture/prop_shop_{kind}.png")
    save(carriage(),"furniture/prop_carriage.png")
    save(roof(),"furniture/manor_roof.png")
    save(strip([tree(i) for i in range(2)]),"furniture/estate_trees.png")
    save(estate_station(True),"furniture/furn_stash_chest.png")
    save(estate_station(False),"furniture/prop_workbench.png")
