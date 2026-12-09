"""Inventory silhouettes and engraved inspection sprites for the smith's loose parts."""
from math import cos, pi, sin
from PIL import Image
from .canvas import Canvas, SPRITES, INK, IRON, MID, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, ICE, ROSE, WINE, gem

PARTS = ("lead_pommel", "silver_wrap", "blood_groove", "venom_oil", "crescent_guard", "shadow_string",
         "amethyst_lens", "twin_pulley", "brass_shroud", "silver_bore", "rotary_mag", "walnut_stock")


def gearwheel(c, x, y, r):
    points = []
    for n in range(32):
        a = pi * n / 16
        radius = r if n % 4 in (1, 2) else r - 2
        points.append((round(x + cos(a)*radius), round(y + sin(a)*radius)))
    c.poly(BRASS, *points, edge=INK)
    c.oval(OAK, (x-r+3,y-r+3,x+r-3,y+r-3), GOLD)
    for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
        c.line(INK,(x+dx*3,y+dy*3),(x+dx*(r-4),y+dy*(r-4)),width=2)
    c.oval(IRON,(x-2,y-2,x+2,y+2),INK)
    c.dot(PARCH,(x-1,y-1))


def barrel(c, x, y, length, width, color):
    c.poly(color,(x,y),(x+length,y-length),(x+length+width,y-length+width),
           (x+width,y+width),edge=INK)
    c.line(PARCH,(x+1,y),(x+length,y-length+1))
    c.line(MID,(x+width-1,y+width-1),(x+length+width-1,y-length+width-1),width=2)
    c.oval(IRON,(x-1,y-1,x+width+1,y+width+1),INK)
    c.oval(INK,(x+2,y+2,x+width-1,y+width-1))
    c.dot(GOLD,(x+1,y+1))


def draw(kind):
    c = Canvas(48,48)
    if kind == "lead_pommel":
        c.poly(OAK,(18,15),(22,5),(29,5),(32,10),(27,19),edge=INK)
        for y in (8,11,14): c.line(GOLD,(21,y),(28,y+2))
        c.poly(IRON,(11,22),(19,14),(30,15),(37,23),(35,35),(24,42),(12,35),edge=INK)
        c.poly(SILVER,(12,22),(19,16),(23,18),(21,29),(13,32))
        c.poly(MID,(23,30),(34,23),(34,33),(24,39))
        c.line(BRASS,(13,33),(22,37),(34,31),width=2)
        gem(c,24,24,3,OAK)
    elif kind == "silver_wrap":
        c.poly(WALNUT,(7,34),(12,26),(30,8),(37,8),(40,13),(17,37),(11,40),edge=INK)
        for n in range(7):
            x,y = 12+n*3,30-n*3
            c.line(MID,(x-2,y),(x+5,y+5),width=4)
            c.line(SILVER,(x-2,y-1),(x+5,y+3),width=2)
            c.dot(PARCH,(x,y))
        c.line(GOLD,(6,34),(14,41),width=3); c.line(BRASS,(30,6),(40,14),width=3)
    elif kind == "blood_groove":
        c.poly(IRON,(7,36),(16,22),(36,6),(42,4),(40,14),(22,33),(12,41),edge=INK)
        c.line(SILVER,(9,35),(19,21),(39,6))
        c.line(WINE,(11,36),(19,26),(25,23),(36,12),width=4)
        c.line(ROSE,(13,33),(19,27),(25,24),(32,17))
        for x,y in ((13,36),(35,13)): gem(c,x,y,2,ROSE)
        c.line(BRASS,(11,28),(22,37),width=2)
    elif kind == "venom_oil":
        c.poly(IRON,(18,15),(22,11),(30,12),(31,18),(36,24),(37,34),(31,40),(16,40),(11,35),(12,25),edge=INK)
        c.poly("#478376",(13,26),(19,24),(25,27),(34,23),(35,33),(30,38),(17,38),(13,34))
        c.line(ICE,(15,24),(18,21),(18,18)); c.line("#a4c775",(15,32),(18,35),(23,36))
        c.box(OAK,(20,7,30,13),INK); c.line(GOLD,(21,9),(29,9))
        gem(c,25,30,4,"#b5cc75")
    elif kind == "crescent_guard":
        c.poly(BRASS,(5,18),(10,28),(16,30),(21,27),(27,19),(34,13),(41,13),(44,19),
               (40,17),(36,18),(32,24),(27,32),(19,36),(11,33),(6,28),edge=INK)
        c.line(GOLD,(7,23),(13,30),(17,31),(23,28),(29,20),(35,15))
        c.poly(IRON,(18,25),(22,20),(31,27),(27,32),edge=INK); gem(c,24,26,3,ICE)
    elif kind == "shadow_string":
        for i in range(3):
            x,y=6+i*2,10+i*3
            c.oval(MID,(x,y,x+32,y+18),INK); c.oval("#9d9aa7",(x+2,y+2,x+29,y+15),SILVER)
            c.oval(INK,(x+4,y+4,x+27,y+13)); c.im.paste((0,0,0,0),(x+7,y+6,x+24,y+11))
        c.line(IRON,(27,30),(36,37),(42,33),width=2); c.line(GOLD,(11,14),(16,24),width=3)
    elif kind == "amethyst_lens":
        c.line(INK,(24,27),(39,41),width=6); c.line(BRASS,(25,27),(39,40),width=3)
        c.oval(BRASS,(5,6,34,34),INK); c.oval(GOLD,(7,7,31,31),OAK)
        c.oval("#57446e",(9,9,29,29),INK); c.poly("#a581ba",(10,18),(17,10),(24,12),(21,20),(15,25))
        c.line("#e0dbea",(12,16),(17,12),(21,12),width=2); c.dot(ICE,(24,23),(25,22))
        gem(c,36,38,2,OAK)
    elif kind == "twin_pulley":
        c.poly(IRON,(5,27),(20,10),(30,7),(40,11),(42,18),(27,38),(17,42),(7,37),edge=INK)
        gearwheel(c,30,16,10); gearwheel(c,16,31,11)
        c.line(SILVER,(9,23),(22,8)); c.line(GOLD,(21,38),(37,23))
    elif kind == "brass_shroud":
        barrel(c,7,28,21,10,BRASS)
        for n in range(4):
            x,y=14+n*4,24-n*4
            c.line(OAK,(x,y),(x+7,y+7),width=3); c.line(GOLD,(x-1,y),(x+4,y+5))
            c.dot(INK,(x+3,y+1))
    elif kind == "silver_bore":
        barrel(c,5,31,29,7,SILVER)
        for n in range(5):
            x,y=13+n*4,26-n*4
            c.line(MID,(x,y),(x+4,y+4),width=2)
        c.poly(BRASS,(25,11),(29,7),(38,16),(34,20),edge=INK)
        c.dot(PARCH,(30,10),(32,12))
    elif kind == "rotary_mag":
        c.poly(IRON,(8,12),(18,7),(31,8),(39,17),(40,29),(34,37),(21,42),(10,36),(6,26),edge=INK)
        for x in (13,18,23): c.line(SILVER,(x,12),(x-2,25))
        c.oval(BRASS,(13,14,40,40),INK); c.oval(OAK,(16,17,38,38),GOLD)
        for n in range(6):
            a=n*pi/3
            x,y=round(27+cos(a)*8),round(27+sin(a)*8)
            c.oval(INK,(x-3,y-3,x+2,y+2)); c.line(SILVER,(x-2,y-2),(x,y-2))
        gem(c,27,27,3,GOLD)
    elif kind == "walnut_stock":
        c.poly(OAK,(5,26),(18,25),(27,17),(34,10),(39,10),(42,14),(34,23),(27,27),
               (24,34),(14,36),(8,41),(5,39),edge=INK)
        c.line(BRASS,(8,28),(18,27),(30,18)); c.line(WALNUT,(11,34),(18,31),(24,30))
        c.poly(IRON,(4,25),(8,25),(10,39),(6,42),(4,40),edge=INK)
        c.poly(SILVER,(31,13),(36,8),(43,13),(38,18),edge=INK); c.dot(GOLD,(14,30),(28,23))
    return c.im


def build():
    directory = SPRITES / "items"
    for kind in PARTS:
        image = draw(kind)
        file = "mod_" + kind + ".png"
        image.resize((32,32), Image.Resampling.NEAREST).save(directory/file)
        image.resize((96,96), Image.Resampling.NEAREST).save(directory/"inspection"/file)


if __name__ == "__main__":
    build()
