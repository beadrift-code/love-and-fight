"""Paint the mine search containers and the rooms around them."""
from PIL import Image
from .canvas import Canvas, SPRITES

OUT = SPRITES / "furniture"
INK = "#211d2b"
METAL = "#a08b72"
PALETTES = [
    ("#49313b", "#835d4c", "#c29871", "#bba783"),
    ("#43323b", "#846245", "#bb9364", "#a79a80"),
    ("#45313d", "#78504e", "#af8068", "#d5a574"),
    ("#314548", "#52706a", "#9bb18b", "#bce0a6"),
    ("#323846", "#58616b", "#a6a4a5", "#bcac86"),
    ("#49323f", "#81606e", "#be91a0", "#dec392"),
    ("#303b43", "#54676b", "#93a9a0", "#95d4c5"),
]
# Form, width, height. Frames are drawn on a world-aligned floor baseline.
FORMS = [
    ("bag",11,10),("cabinet",13,18),("chest",13,7),("tin",8,6),("cabinet",16,14),
    ("cart",19,11),("sack",11,12),("chest",18,10),("bag",9,12),("cabinet",16,11),
    ("cabinet",17,19),("drawers",14,15),("cabinet",17,16),("niche",13,13),("bag",16,11),
    ("glass",14,18),("tin",11,7),("glass",16,15),("tray",16,6),("chest",17,10),
    ("tin",18,8),("cabinet",17,19),("drawers",19,14),("chest",16,7),("cabinet",18,18),
    ("chest",12,9),("cabinet",16,18),("niche",14,17),("tin",16,10),("coffin",20,10),
    ("bag",10,9),("niche",14,11),("nest",17,6),("roots",17,13),("niche",16,10),
]


def plain(c, bounds, p):
    l,t,r,b = bounds
    shade, mid, pale, accent = p
    c.box(mid,bounds,edge=INK)
    c.line(pale,(l+1,t+1),(r-1,t+1))
    c.line(shade,(l+1,b-1),(r-1,b-1))
    c.line(shade,(r-1,t+2),(r-1,b-1))


def flecks(c, bounds, seed, color):
    l,t,r,b = bounds
    for i in range(5):
        x = l+1+(seed*7+i*5) % max(1,r-l-1)
        y = t+2+(seed*11+i*3) % max(1,b-t-3)
        c.dot(color,(x,y))


def search_point(index, state):
    c = Canvas(22,20)
    shade,mid,pale,accent = p = PALETTES[index//5]
    form,w,h = FORMS[index]
    l,r,b = (22-w)//2,(22-w)//2+w-1,19
    t = b-h+1
    if form in ("bag","sack"):
        neck = t+(3 if form=="sack" else 2)
        c.poly(mid,(l, b-3),(l+1,neck),(l+3,neck-2),(r-3,neck-2),(r-1,neck+1),(r,b-1),(l+2,b),edge=INK)
        c.line(pale,(l+1,b-4),(l+3,neck),(r-3,neck-1))
        c.line(shade,(l+2,b-2),(r-1,b-2))
        if form == "bag":
            c.line(pale,(l+3,neck),(l+3,t),(r-3,t),(r-3,neck))
            c.line(shade,(l+1,neck+2),(r-1,neck+2),(r-3,neck+5),(l+2,neck+5))
            c.dot(accent,((l+r)//2,neck+4))
        else:
            c.line(accent,(l+2,neck),(r-3,neck))
            c.line(pale,(l+4,neck+4),(l+3,b-3))
        if state: c.line(INK,(l+3,neck-1),(r-3,neck-1),width=2)
    elif form in ("cabinet","glass","drawers"):
        plain(c,(l,t,r,b-2),p)
        c.box(shade,(l+1,b-2,l+2,b),edge=INK)
        c.box(shade,(r-2,b-2,r-1,b),edge=INK)
        if form == "drawers":
            for y in range(t+2,b-2,4):
                c.box(shade,(l+2,y,r-2,y+2))
                c.line(mid,(l+2,y),(r-2,y))
                c.dot(accent,((l+r)//2,y+1))
            if state: plain(c,(l+2,t+4,r-2,t+7),(shade,pale,accent,accent))
        else:
            c.box(shade,(l+2,t+3,r-2,b-4))
            if form == "glass":
                c.line(pale,(l+2,t+3),(l+2,b-4))
                c.line(mid,(l+3,t+6),(r-2,t+6))
                c.line(mid,(l+3,b-6),(r-2,b-6))
                for x in range(l+3,r-1,3):
                    c.line(accent,(x,t+4),(x,t+5))
                    if state != 2: c.line(pale,(x,b-9),(x,b-7))
            else:
                c.line(mid,((l+r)//2,t+3),((l+r)//2,b-4))
                c.dot(accent,((l+r)//2-1,t+h//2),((l+r)//2+1,t+h//2))
            if state:
                c.box(INK,(l+3,t+4,r-3,b-5))
                c.poly(mid,(l+1,t+3),(l+4,t+5),(l+4,b-5),(l+1,b-3),edge=pale)
                if state == 1: c.line(accent,(l+6,b-7),(r-3,b-7))
    elif form in ("niche","nest","roots"):
        c.poly(shade,(l,b),(l+1,t+5),(l+4,t+2),((l+r)//2,t),(r-2,t+4),(r,b),edge=INK)
        c.poly(INK,(l+3,b-2),(l+4,t+5),((l+r)//2,t+3),(r-3,t+6),(r-2,b-2))
        c.line(pale,(l+1,t+5),(l+4,t+2),((l+r)//2,t),(r-2,t+4))
        if form == "nest":
            for x in range(l+2,r-1,3): c.line(mid,(x,b),(x+1,b-4),(x+3,b-5))
        if form == "roots":
            c.line(mid,(l,t+1),(l+4,t+6),(l+1,b))
            c.line(pale,(r,t-1),(r-4,t+3),(r-2,b))
        if state != 2:
            c.box(mid,(l+5,b-5,r-4,b-2),edge=shade)
            c.dot(accent,(l+6,b-4))
    else:
        lift = 2 if form=="cart" else 0
        bottom = b-lift
        if form == "coffin":
            points = [(l,t+3),(l+4,t),(r-4,t),(r,t+3),(r,b-2),(r-3,b),(l+2,b),(l,b-2)]
            c.poly(mid,*points,edge=INK)
            c.line(pale,(l+1,t+3),(l+4,t+1),(r-4,t+1),(r-1,t+3))
            c.line(accent,((l+r)//2-2,t+4),((l+r)//2+2,t+4))
            c.line(accent,((l+r)//2,t+2),((l+r)//2,b-2))
        else:
            plain(c,(l,t,r,bottom),p)
            c.line(shade,(l+1,t+3),(r-1,t+3))
            c.dot(accent,((l+r)//2,t+4))
        if form in ("tin","tray","cart"):
            c.line(accent,(l+1,t+1),(r-1,t+1))
            c.line(shade,(l+2,bottom-2),(r-2,bottom-2))
        if form == "cart":
            for x in (l+4,r-4):
                c.oval(shade,(x-2,b-4,x+2,b),edge=INK)
                c.dot(pale,(x,b-2))
        if state:
            c.box(INK,(l+2,t+1,r-2,t+4))
            c.line(pale,(l+1,t),(l+3,max(0,t-3)),(r-1,max(0,t-3)))
            if state == 1: c.line(accent,(l+4,t+3),(r-3,t+3))
    flecks(c,(l,t,r,b),index,shade if state==0 else mid)
    return c.im.resize((44,40),Image.Resampling.NEAREST)


def backdrop(theme):
    c = Canvas(56,32)
    shade,mid,pale,accent = PALETTES[theme]
    if theme == 6:
        c.poly(shade, (1,31), (3,20), (10,16), (15,7), (21,7), (25,10),
               (35,8), (43,12), (47,19), (52,22), (55,31))
        c.line(INK, (4,26), (17,20), (25,23), (35,16), (45,18), (49,24))
        c.line(mid, (5,29), (16,26), (20,28), (28,25), (34,28), (51,26))
    else:
        c.poly(shade,(2,31),(2,12),(8,8),(8,3),(42,3),(52,10),(53,31))
        for y in (8,14,20,26):
            c.line(INK,(5,y),(48,y))
            for x in range(8+(y%3)*2,47,8): c.line(mid,(x,y-4),(x,y))
    if theme in (0,1,2):
        c.line(mid,(3,30),(3,7),(10,3),(47,3),(52,9),(52,30),width=3)
        c.line(pale,(5,8),(10,4),(44,4))
    if theme==0:
        c.box("#5c4149",(5,23,19,29),edge=INK)
        c.box("#a88173",(6,23,17,25))
        c.line(pale,(5,21),(5,30))
        c.line(accent,(39,8),(47,8))
        for x in (40,45): c.box(mid,(x,9,x+2,14))
    elif theme==1:
        c.line(METAL,(5,29),(22,29),(33,31),(48,31))
        for x in (7,13,43,47): c.line(pale,(x,28),(x+3,31))
        c.line(pale,(45,4),(45,18),(48,18),(48,16))
        c.box(shade,(5,19,10,27),edge=pale)
    elif theme==2:
        c.box(INK,(7,10,17,21),edge=mid)
        c.line(pale,(7,21),(19,21))
        c.box(mid,(42,18,50,25),edge=INK)
        c.line(pale,(42,25),(42,30))
        c.line(pale,(49,25),(49,30))
        c.box("#7a4b48",(10,27,15,30))
    elif theme==3:
        c.line(pale,(5,17),(21,17),(21,14))
        c.line(pale,(5,24),(19,24))
        for i,x in enumerate((7,11,16,44,48)):
            t = 11 if x < 20 else 23
            c.box(("#68a087","#82708b")[i%2],(x,t+2,x+2,t+6),edge=INK)
            c.dot(accent,(x+1,t+2))
        c.line(pale,(39,10),(49,10),(49,21))
    elif theme==4:
        c.box(mid,(6,8,19,24),edge=INK)
        for x in (9,14): c.line(pale,(x,10),(x+3,21)); c.line(INK,(x,19),(x+3,21))
        c.box(shade,(41,20,50,30),edge=mid)
        c.line(accent,(41,23),(50,23))
    elif theme==5:
        for x in (10,46):
            c.line(pale,(x-4,28),(x-4,12),(x,8),(x+4,12),(x+4,28))
            c.box(mid,(x-2,23,x+2,25))
            c.line(accent,(x,22),(x,19))
            c.dot("#ffe4b1",(x,18))
        c.poly("#684252",(17,4),(40,4),(38,10),(34,12),(22,12),(18,9))
        c.line(pale,(20,6),(36,6))
    else:
        for x,y in [(4,13),(9,24),(16,9),(41,14),(47,22),(50,11)]:
            c.poly(mid,(x-3,y+4),(x,y-3),(x+3,y+2),(x+1,y+6))
            c.line(pale,(x,y-3),(x+1,y+4))
            c.dot(accent,(x+2,y+3))
        c.line(INK,(4,27),(12,26),(16,29),(19,31))
    return c.im.resize((112,64),Image.Resampling.NEAREST)


def build():
    atlas=Image.new("RGBA",(44*7,40*15))
    for i in range(35):
        for state in range(3):
            atlas.paste(search_point(i,state),(i%7*44,(i//7*3+state)*40))
    atlas.save(OUT/"mine_search_sites.png")
    maps=Image.new("RGBA",(112*7,64))
    for i in range(7): maps.paste(backdrop(i),(i*112,0))
    maps.save(OUT/"mine_site_backdrops.png")



if __name__ == "__main__":
    build()
