"""Five original silhouettes and four portrait expressions for each resident."""
from pathlib import Path
from PIL import Image
from .canvas import Canvas, strip, save, gem, INK, MID, GOLD, BRASS, PARCH, SILVER, WINE, ROSE, ICE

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
    c = Canvas(24, 24)
    hs, hair, rim, cs, cloth, seam, iris = LOOK[kind]
    skin, shadow, cheek = {
        "vivian":("#e9bdac","#af807b","#ffddc4"), "arachne":("#b98571","#845864","#dfaa85"),
        "luna":("#acd5cb","#719c9e","#d9edcf"), "ignis":("#cf916b","#995f56","#f3b985"),
        "celine":("#d9ccc8","#a197a3","#f4e6d8")}[kind]
    bob = int(frame in (1,3))
    step = (0,-2,2,0,0)[frame]
    for hip, foot, col in [(9,8-step,cs),(13,14+step,cloth)]:
        c.line(INK,(hip,17),(foot,21),(foot,23),(foot+2,23),width=3)
        c.line(col,(hip,17),(foot,21));c.line(seam,(foot,22),(foot+1,22))
    if kind=="arachne":
        for i in range(3):
            y=12+i*3
            c.line(cs,(10,y),(5-i,y-4),(2,y-2),(i%2,y+3),width=2)
            c.line(seam,(8,y-1),(5-i,y-3),(3,y-2))
    if kind=="ignis":
        c.line(hs,(10,17),(7,20),(3,20),(1,17),(2,14),width=3)
        c.line(hair,(8,19),(4,19),(2,17));c.dot(rim,(2,15),(5,19))
    if kind=="luna":
        c.oval(hair,(5,18,19,23),hs);c.line(rim,(7,20),(10,19),(13,19));c.dot(rim,(16,21),(17,20))
    # A rear sleeve and continuous dark back edge keep the active hand readable in silhouette.
    c.poly(cs,(8,10+bob),(10,11),(8,16),(6,18),(5,17),(6,14),edge=INK)
    hem = 18 if kind=="ignis" else 22
    flare = 3 if kind in ("vivian","celine") else 1
    c.poly(cloth,(9,9+bob),(14,10+bob),(16,12+bob),(15,16),(17+flare,hem-1),
           (15,hem),(11,hem-1),(7,hem),(5,hem-1),(8,16),(7,12+bob),edge=INK)
    c.poly(cs,(11,15),(13,15),(15,hem-2),(12,hem-1),(10,hem-2))
    c.line(seam,(9,12+bob),(10,14),(8,hem-3)); c.line(cloth,(15,17),(16,hem-2))
    if kind=="vivian":
        c.line(PARCH,(9,11+bob),(12,13+bob),(15,10+bob))
        c.line("#b17675",(8,hem-2),(10,hem-1),(13,hem-2),(16,hem-1))
        c.dot(GOLD,(11,15),(12,17)); rose(c,7,17+bob,1)
    elif kind=="arachne":
        for x in (8,11,14): c.line(seam,(11,11+bob),(x,15),(x-1,18))
        c.line("#caab95",(8,14+bob),(11,15+bob),(14,14+bob))
    elif kind=="luna":
        c.line(rim,(9,12+bob),(12,13+bob),(15,11+bob))
        gem(c,12,14+bob,2,"#578b92","#d8e8b9")
        for x in (8,11,15): c.dot(rim,(x,hem-2))
    elif kind=="ignis":
        c.line(BRASS,(8,11+bob),(13,14+bob),(16,13+bob),width=2)
        c.line(cs,(10,15),(15,15));c.dot(GOLD,(12,15),(14,13+bob))
        c.line("#b98764",(8,17),(11,18));c.line(INK,(12,18),(14,20))
    else:
        c.line(PARCH,(9,11+bob),(12,12+bob),(15,10+bob))
        c.line(SILVER,(10,13+bob),(9,17),(7,20));c.dot(GOLD,(13,14+bob),(13,16+bob))
    # Profile with brow, upper eyelid, iris, cheek and a distinct nose before the hair ornaments.
    c.poly(hair,(6,7+bob),(7,4+bob),(10,2+bob),(14,2+bob),(17,4+bob),(17,7+bob),
           (15,10+bob),(11,12+bob),(9,10+bob),(6,12+bob),edge=hs)
    c.poly(shadow,(10,5+bob),(16,4+bob),(17,7+bob),(19,8+bob),(17,9+bob),
           (16,11+bob),(13,11+bob),(10,9+bob))
    c.poly(skin,(12,5+bob),(16,5+bob),(16,7+bob),(18,8+bob),(16,9+bob),(15,10+bob),(12,9+bob))
    c.line(hs,(14,6+bob),(16,6+bob));c.dot(cheek,(14,7+bob),(17,8+bob))
    c.dot(iris,(15,7+bob));c.dot(cs,(16,7+bob));c.dot(shadow,(16,9+bob))
    c.line(hs,(8,4+bob),(11,3+bob),(16,4+bob),(13,5+bob),(11,7+bob))
    c.line(rim,(8,4+bob),(11,3+bob),(13,3+bob))
    if kind=="vivian":
        braid(c,8,8+bob,hs,hair,rim,3);rose(c,7,4+bob,2);c.dot("#f8cbab",(7,3+bob))
        c.line(rim,(13,4+bob),(11,6+bob),(11,8+bob))
    elif kind=="arachne":
        c.oval(hair,(4,1+bob,11,7+bob),hs)
        c.line(rim,(5,4+bob),(7,2+bob),(10,3+bob))
        c.line(BRASS,(6,6+bob),(9,4+bob),(12,3+bob));c.dot(PARCH,(9,4+bob));c.dot(GOLD,(11,9+bob))
    elif kind=="luna":
        c.oval(hair,(5,bob,15,6+bob),hs);c.line(rim,(7,3+bob),(10,1+bob),(13,2+bob))
        c.line("#91c6c3",(6,6+bob),(7,8+bob),(6,10+bob))
        c.dot("#e1edd3",(8,3+bob),(14,3+bob),(8,7+bob),(10,4+bob))
    elif kind=="ignis":
        for x in (8,14):
            c.poly(BRASS,(x,5+bob),(x-2,2+bob),(x-1,bob),(x,2+bob),(x+3,4+bob),edge=hs)
            c.dot(GOLD,(x-1,1+bob),(x,3+bob))
        c.line(hair,(9,8+bob),(7,11+bob),(8,14+bob)); c.dot(rim,(8,12+bob))
    else:
        c.poly(cs,(5,18),(6,8),(8,3+bob),(11,1+bob),(15,2+bob),(18,5+bob),
               (15,4+bob),(11,4+bob),(9,7+bob),(11,13+bob),(9,18),edge=INK)
        c.line(rim,(7,7+bob),(9,4+bob),(12,2+bob),(16,4+bob)); c.dot(GOLD,(13,3+bob))
        c.line(BRASS,(17,14),(20,12),(21,15));c.box(INK,(18,15,22,20));c.box("#8cb9ae",(19,16,21,18));c.dot(PARCH,(20,16))
    hand = (20,12+bob) if frame==4 else (15+int(frame==2),15+bob)
    c.line(cs,(12,12+bob),(14,14+bob),hand,width=3)
    c.line(seam,(12,12+bob),(14,14+bob));c.dot(shadow,(hand[0]-1,hand[1]+1))
    c.line(skin,(hand[0]-1,hand[1]),hand);c.dot(cheek,hand)
    return c.im


def build():
    source=Image.open(Path(__file__).parent / "masters/residents.png").convert("RGB")
    for row,kind in enumerate(LOOK):
        save(source.crop((0,row*80,256,(row+1)*80)), f"portraits/{kind}_portraits.png")
        save(strip([resident(kind, i) for i in range(5)]), f"characters/girl_{kind}_sheet.png")
