"""Five original silhouettes and four portrait expressions for each resident."""
from pathlib import Path
from PIL import Image
from .canvas import Canvas, strip, save, gem, flame, INK, MID, GOLD, BRASS, PARCH, SILVER, WINE, ROSE, ICE

# Hair shadow/body/highlight, costume shadow/body/highlight, iris.
LOOK = {
    "vivian":  ("#706578","#b9aaba","#eee0dc","#533344","#913f52","#cb6d75","#ac4655"),
    "arachne": ("#352f4b","#635571","#ae98b2","#393241","#64516e","#a886a8","#bb7289"),
    "luna":    ("#3c6978","#77acb0","#bce1ca","#365b68","#638988","#aec9a6","#4c8c87"),
    "ignis":   ("#673c45","#b06451","#e59a67","#4d3942","#875245","#c9885d","#bc8a41"),
    "celine":  ("#65627c","#a3a5be","#e5e2db","#39354a","#605b77","#aaa0b2","#708ca2"),
}


def rose(c,x,y,s=3):
    c.oval("#613847",(x-s,y-s+1,x+s,y+s),INK)
    c.line("#c8747a",(x-s+1,y),(x-1,y-s+1),(x+1,y-s+1),(x+2,y))
    c.line("#954353",(x,y+1),(x+1,y),(x,y-1))


def braid(c,x,y,shade,body,light,n):
    for i in range(n):
        a=x+(i%2); b=y+i*3
        c.poly(body,(a-2,b),(a,b-2),(a+2,b),(a+1,b+3),(a-1,b+3),edge=shade)
        c.line(light,(a-1,b),(a,b-1))
    c.box(WINE,(a-1,b+2,a+1,b+3))


def resident(kind, frame):
    c=Canvas(24,24)
    hs,h,hl,cs,coat,cl,eye=LOOK[kind]
    skin={"vivian":"#edc3a5","arachne":"#bd8e76","luna":"#aed1c9","ignis":"#d69a75","celine":"#dcd1c7"}[kind]
    bob=1 if frame in (1,3) else 0
    c.line(INK,(9,18),(8 if frame==2 else 10,23),width=3)
    c.line(cs,(13,18),(15 if frame==2 else 13,22),width=3)
    if kind=="arachne":
        for y in (12,15,18):
            c.line(hs,(11,y),(6,y-3),(2,y+1),(1,y+4))
    if kind=="ignis":
        c.line(cs,(9,17),(5,20),(2,18),(1,15),width=3)
        c.dot(cl,(3,18),(4,19))
    if kind=="luna":
        c.oval(h,(6,19,18,23),hs); c.dot(hl,(9,21),(10,20),(16,21))
    c.poly(coat,(10,9+bob),(15,10+bob),(17,13+bob),(15,16),(19,21),(16,22),(6,21),(9,16),(8,13),edge=INK)
    c.line(cl,(10,12+bob),(10,15),(8,19))
    c.line(cs,(14,15),(13,17),(15,20),width=2)
    c.line(BRASS,(9,15+bob),(14,15+bob))
    c.poly(h,(7,6+bob),(8,3+bob),(11,2+bob),(15,2+bob),(17,4+bob),(17,8+bob),(15,11+bob),(9,10+bob),(7,12+bob),edge=hs)
    c.poly(skin,(12,5+bob),(16,5+bob),(16,7+bob),(18,8+bob),(16,9+bob),(14,10+bob),(12,9+bob))
    c.dot(INK,(15,7+bob)); c.line(hl,(9,4+bob),(12,3+bob),(14,3+bob))
    if kind=="vivian":
        braid(c,8,9+bob,hs,h,hl,3)
        c.line(hl,(14,10+bob),(14,13+bob)); rose(c,8,5+bob,2)
        c.line(PARCH,(10,11+bob),(12,12+bob),(14,11+bob))
    elif kind=="luna":
        c.oval(h,(6,bob,15,5+bob),hs); c.line(hl,(8,3+bob),(10,2+bob),(12,2+bob))
        gem(c,13,12+bob,2,"#78b7b1")
    elif kind=="arachne":
        c.oval(h,(5,1+bob,11,6+bob),hs)
        for x in (6,8,10): c.line(cl,(x,5+bob),(x+1,2+bob))
    elif kind=="ignis":
        for x in (9,15): c.poly(BRASS,(x,5+bob),(x-2,3+bob),(x-1,bob),(x+2,4+bob),edge=hs)
    else:
        c.poly(cs,(6,16),(7,8),(8,3+bob),(11,1+bob),(16,2+bob),(18,5+bob),(14,4+bob),(9,6+bob),(11,13+bob),(10,18),edge=INK)
        c.line(hl,(10,4+bob),(14,3+bob),(17,5+bob))
        c.line(BRASS,(17,14),(20,12),(21,15)); c.box(INK,(18,15,22,20)); c.box("#b0d4c2",(19,16,21,18))
    hand=(19,12+bob) if frame==4 else (15,15+bob)
    c.line(cs,(12,12+bob),(14,14+bob),hand,width=3)
    c.line(cl,(12,12+bob),(14,14+bob)); c.line(skin,(hand[0]-1,hand[1]),hand,width=2)
    return c.im


def build():
    source=Image.open(Path(__file__).parent / "masters/residents.png").convert("RGB")
    for row,kind in enumerate(LOOK):
        save(source.crop((0,row*80,256,(row+1)*80)), f"portraits/{kind}_portraits.png")
        save(strip([resident(kind, i) for i in range(5)]), f"characters/girl_{kind}_sheet.png")
