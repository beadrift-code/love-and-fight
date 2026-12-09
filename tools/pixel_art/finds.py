"""Loot and keepsakes, with silhouettes visible in a one-cell inventory slot."""
from . import inventory_art, mine_collectibles, museum
from .canvas import Canvas, save, gem, flame, plank, INK, MID, SILVER, PARCH, GOLD, BRASS, OAK, WINE, ROSE, ICE


def draw(kind, body, light):
    c=Canvas(14,16)
    if kind in ("bottle","wine","potion"):
        x=6 if kind=="wine" else 5
        c.poly(body,(x,3),(x+2,3),(x+2,6),(10,8),(11,13),(9,14),(4,14),(2,12),(3,8),(x,6),edge=INK)
        c.line(SILVER,(x,4),(x+2,4)); c.box(OAK,(x,1,x+2,3),INK)
        c.line(light,(4,9),(4,11)); c.line(PARCH,(6,10),(9,10))
    elif kind=="ore":
        for x,y,s in [(5,10,4),(9,9,4),(7,6,3),(4,12,2)]:
            c.poly(body,(x-s,y),(x-1,y-s),(x+2,y-s+1),(x+s,y),(x+1,y+s-1),(x-2,y+s-1),edge=INK)
            c.line(light,(x-s+1,y),(x-1,y-s+1),(x+1,y-s+1))
    elif kind in ("heart","gem","charm","eye","core"):
        if kind in ("eye","charm"): c.line(BRASS,(3,2),(4,5),(7,7),(10,4),(11,2))
        if kind=="heart":
            c.poly(body,(1,6),(3,3),(5,3),(7,5),(9,3),(11,3),(13,6),(12,10),(7,14),(2,10),edge=INK); c.line(light,(3,7),(3,5),(5,5))
        elif kind=="eye":
            c.poly(PARCH,(1,9),(4,6),(9,6),(13,9),(10,12),(4,12),edge=INK); c.oval(body,(5,7,9,11)); c.dot(INK,(7,9))
        else:
            gem(c,7,9,6 if kind=="core" else 5,body,light)
            c.line(light,(7,6),(8,9),(6,11))
    elif kind in ("key","lockpick"):
        if kind=="key": c.oval(body,(2,2,8,8),INK); c.oval(INK,(4,4,6,6))
        c.line(INK,(4,5),(12,13),width=3); c.line(light,(5,6),(11,12))
        for x,y in [(9,10),(11,12)]: c.line(body,(x,y),(x-2,y+2))
    elif kind=="card":
        c.poly(body,(1,6),(10,3),(13,10),(4,13),edge=INK)
        c.line(light,(3,7),(9,5)); c.line(GOLD,(7,10),(10,9))
    elif kind in ("ammo","splint"):
        for x,y in [(4,5),(8,3)]:
            c.poly(body,(x,y),(x+2,y+2),(x+3,y+9),(x,y+10),(x-1,y+3),edge=INK)
            c.line(light,(x,y+2),(x+1,y+6)); c.line(BRASS,(x,y+8),(x+2,y+8))
        if kind=="splint": c.line(PARCH,(2,8),(11,7),width=2)
    elif kind in ("bandage","rope","ring","gear"):
        for i in range(3 if kind in ("bandage","rope") else 1):
            c.oval(body,(2+i,4-i,11+i,13-i),INK)
            c.oval(INK,(5+i,7-i,8+i,10-i)); c.line(light,(3+i,6-i),(5+i,5-i))
        if kind=="bandage": c.line(body,(8,11),(11,14),(13,14),width=2)
        if kind=="ring": gem(c,8,5,3,ICE,PARCH)
        if kind=="gear":
            for x,y in ((6,2),(10,4),(12,8),(9,12),(5,13),(2,8)): c.box(BRASS,(x,y,x+1,y+1))
    elif kind=="torch":
        c.line(INK,(4,14),(8,6),width=3); c.line(OAK,(5,13),(8,6)); flame(c,9,7,"#db924e")
    elif kind=="platform":
        for y in (6,10): plank(c,1,y,12,3)
        c.line(BRASS,(2,12),(10,7))
    elif kind=="bomb":
        c.oval(MID,(2,6,12,15),INK); c.line(SILVER,(4,9),(6,8)); c.line(BRASS,(7,6),(8,3),(11,3)); c.dot(GOLD,(11,2))
    elif kind=="chalice":
        c.poly(body,(1,3),(12,3),(11,7),(8,10),(7,11),(8,13),(11,14),(3,14),(6,12),(6,10),(2,7),edge=INK)
        c.line(light,(3,4),(10,4)); c.line(light,(4,5),(5,7)); c.dot(ROSE,(7,6))
    elif kind=="painting":
        c.box(OAK,(1,2,12,14),INK); c.box(BRASS,(2,3,11,13)); c.box(MID,(3,4,10,12))
        c.oval(PARCH,(6,5,8,7)); c.poly(WINE,(4,12),(7,8),(10,12))
    elif kind=="idol":
        c.oval(body,(4,2,10,8),INK); c.line(light,(5,4),(7,3))
        c.poly(body,(5,8),(9,8),(11,12),(12,14),(2,14),(4,10),edge=INK)
        c.dot(INK,(6,5),(9,5)); c.dot(light,(7,10))
    elif kind=="crate":
        plank(c,1,4,12,10); c.line(BRASS,(2,5),(11,12),width=2); c.line(OAK,(11,5),(2,12))
    elif kind=="boot":
        c.poly(body,(4,2),(11,3),(9,10),(12,11),(13,13),(10,14),(2,13),(3,9),edge=INK)
        c.line(light,(5,4),(9,4)); c.line(BRASS,(4,8),(8,9))
    elif kind=="cloak":
        c.poly(body,(6,2),(9,3),(10,8),(13,14),(2,14),(4,8),edge=INK)
        c.line(light,(6,5),(4,12)); c.line(BRASS,(6,6),(9,6))
    elif kind=="glove":
        c.poly(body,(3,14),(4,9),(2,6),(3,5),(5,7),(5,2),(7,3),(8,1),(10,3),(11,3),(12,5),(10,10),(8,14),edge=INK)
        c.line(light,(5,11),(8,12))
    elif kind=="shield":
        c.poly(body,(2,3),(7,2),(12,4),(11,10),(7,14),(3,10),edge=INK)
        c.line(light,(4,5),(7,4),(10,5)); c.line(BRASS,(7,5),(7,11))
    return c.im


def build():
    # Generic merchandise art is still used by older shop entries and the furniture crate.
    save(draw("crate", OAK, BRASS), "items/item_furn_crate.png")
    for kind in ("boot", "bottle", "charm", "cloak", "gear", "shield", "gem", "ring", "glove", "eye"):
        material = "#75637f" if kind in ("cloak", "eye", "gem") else "#677f85"
        save(draw(kind, material, PARCH), f"items/ico_acc_{kind}.png")
    inventory_art.build()
    mine_collectibles.build()
    museum.build()
