"""Estate stores, relief tool and the three elevator destination windows."""
from random import Random
from PIL import Image
from .canvas import Canvas, SPRITES, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, WINE, ROSE, ICE


def case_face(kind):
    c = Canvas(48, 48)
    shade, body, light = {
        "ammo": ("#39483f", "#596c51", "#96a57a"),
        "medical": (WINE, "#a55559", "#db8f7b"),
        "parts": (WALNUT, OAK, BRASS),
        "curios": ("#393147", "#64516a", "#b3989e")}[kind]
    if kind == "medical":
        c.box(INK, (15, 8, 33, 18))
        c.box(BRASS, (17, 9, 31, 11))
        c.box((0,0,0,0), (19, 12, 29, 16))
    c.poly(shade, (3,18), (12,12), (43,12), (46,17), (45,36), (37,41), (4,38), edge=INK)
    c.poly(body, (4,20), (37,23), (37,39), (4,36), edge=INK)
    c.poly(light, (4,18), (12,13), (42,14), (37,21), edge=INK)
    c.line(shade, (5,24), (36,27), (44,21))
    c.line(BRASS, (6,36), (35,38), (43,34))
    for x in (7,32):
        c.line(GOLD, (x,21), (x,34))
        c.dot(INK, (x,23), (x,33))
    if kind == "ammo":
        for x in (14,20,26):
            c.poly(BRASS, (x,34), (x,27), (x+1,24), (x+3,27), (x+3,34), edge=INK)
            c.line(GOLD, (x+1,28), (x+1,32))
    elif kind == "medical":
        c.box(PARCH, (18,24,23,35))
        c.box(PARCH, (15,27,26,31))
        c.line("#faf0ca", (19,24), (22,24))
    elif kind == "parts":
        c.poly(ICE, (11,20),(14,10),(17,7),(20,17),(18,20), edge=INK)
        c.poly("#8893ac", (18,20),(23,9),(27,8),(27,16),(23,21), edge=INK)
        c.oval(IRON,(16,24,28,35),INK)
        c.oval(GOLD,(18,25,26,33),BRASS)
        c.oval(shade,(20,27,24,31))
    else:
        c.poly("#3c5262", (8,18),(14,14),(38,15),(34,19), edge=BRASS)
        c.line(ICE,(14,17),(19,15))
        c.poly(WINE, (15,28),(21,23),(27,29),(21,35),edge=GOLD)
        c.poly(ROSE, (17,28),(21,25),(23,28),(21,31))
        c.dot(PARCH,(20,26))
    return c.im


def relief_pick():
    c = Canvas(48,48)
    c.line(INK,(8,43),(32,10),width=6)
    c.line(OAK,(8,42),(32,10),width=3)
    c.line(BRASS,(13,34),(29,13))
    c.poly(MID,(8,9),(16,5),(27,6),(34,10),(40,17),(43,27),(36,20),(29,15),(22,11),edge=INK)
    c.line(SILVER,(10,8),(18,6),(27,8),(34,12))
    c.line("#ac7352",(26,11),(31,13),(33,16))
    c.line(PARCH,(24,15),(29,18),width=2)
    return c.im


def destination(name, index):
    c = Canvas(152,55)
    rng = Random(312 + index)
    bg, ridge, rock, glint = [
        ("#29383d","#394e4d","#1e3035","#a9bb91"),
        ("#272941","#40435d","#242437","#ababc9"),
        ("#382735","#583444","#2b1f2d","#e99b8b")][index]
    c.box(bg,(0,0,151,54))
    for x in range(-8,160,12):
        h=rng.randrange(6,22)
        c.poly(ridge,(x,0),(x+16,0),(x+9,h),(x+6,h-6))
    for _ in range(54):
        x,y = rng.randrange(152),rng.randrange(5,50)
        c.line(ridge,(x,y),(x+rng.randrange(1,4),y-1))
    if name == "shallow":
        c.oval("#a7b49b",(86,6,98,18))
        c.oval(bg,(83,4,94,16))
        for x in (13,34,117,136):
            c.poly(rock,(x,45),(x+4,16),(x+12,44))
        for x,y,w in ((36,25,4),(83,22,4),(102,32,3)):
            c.box(WALNUT,(x,y,x+w,47))
            c.line(BRASS,(x+1,y),(x+1,45))
        c.poly(OAK,(29,23),(58,12),(95,18),(95,22),(59,16),(29,27),edge=INK)
        c.line(BRASS,(40,40),(58,17),(83,37),width=2)
        c.line(IRON,(65,17),(65,31))
        c.box(GOLD,(63,31,67,36),BRASS)
        c.box("#f6d6a3",(64,32,66,34))
        c.line(MID,(90,42),(128,37))
    elif name == "crypt":
        for x in (12,44,88,122):
            c.box(rock,(x,10,x+16,47),MID)
            c.box(ridge,(x-2,12,x+18,16),MID)
            c.box(ridge,(x-2,39,x+18,44),MID)
            for y in (20,27,34):
                c.line(MID,(x+1,y),(x+14,y))
        c.poly(rock,(54,45),(54,20),(65,10),(78,10),(89,20),(89,46),edge="#85819b")
        c.poly("#141827",(60,44),(60,23),(67,16),(75,16),(82,23),(82,45))
        for x in (48,92):
            c.line(BRASS,(x,34),(x,23))
            c.poly(ICE,(x-3,24),(x-1,17),(x+2,14),(x+3,22))
        for n in range(3): c.box(MID,(55-n*5,43+n*3,90+n*5,44+n*3))
    else:
        c.oval("#84515c",(63,2,84,22),WINE)
        c.oval(bg,(60,0,79,18))
        for x,h in ((10,33),(27,23),(117,24),(139,31)):
            c.poly(WINE,(x-8,48),(x,h-12),(x+5,h),(x+7,46),edge=rock)
            c.line(ROSE,(x-3,h+3),(x,h-9))
        for x in (50,90):
            c.box(MID,(x,12,x+9,45),INK)
            c.poly(IRON,(x-2,13),(x+4,5),(x+10,13),edge=INK)
            c.line(WINE,(x+3,17),(x+3,41),width=3)
        c.poly(rock,(61,45),(65,30),(69,26),(68,19),(73,21),(77,18),(81,27),(86,32),(89,45),edge=MID)
        c.line(ROSE,(72,26),(77,25))
        c.line(BRASS,(83,42),(94,19))
    c.poly(rock,(0,42),(18,39),(41,47),(72,45),(103,47),(130,39),(151,43),(151,54),(0,54))
    c.line(glint,(8,43),(15,42),(22,44))
    c.line(ridge,(110,47),(127,43),(141,45))
    return c.im


def build():
    items = SPRITES / "items"
    sprites = {"case_"+kind: case_face(kind) for kind in ("ammo","medical","parts","curios")}
    sprites["pick_relief_iron"] = relief_pick()
    for name, image in sprites.items():
        image.resize((32,32),Image.Resampling.NEAREST).save(items/(name+".png"))
        image.resize((96,96),Image.Resampling.NEAREST).save(items/"inspection"/(name+".png"))
    for index, name in enumerate(("shallow","crypt","abyss")):
        destination(name,index).save(SPRITES/"ui"/("lift_"+name+".png"))


if __name__ == "__main__":
    build()
