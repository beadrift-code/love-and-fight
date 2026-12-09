"""Full-size pixel masters for the seven named mine treasures."""
from math import cos, pi, sin

from .canvas import Canvas, INK

UMBER, BRONZE, BRASS, GOLD, LIGHT = "#4c3540", "#83533c", "#bc8347", "#edbc68", "#ffebae"
NAVY, BLUE, TEAL, ICE = "#273447", "#3e5a72", "#588898", "#b9d5cb"
IRON, SILVER, IVORY = "#575563", "#9c9daa", "#e6dbc0"
WINE, RUBY, ROSE = "#622f48", "#ae485a", "#ef8a87"


def orbit(c, cx, cy, ax, ay, angle, start, end, color):
    points = []
    for i in range(85):
        t = start + (end - start) * i / 84
        x, y = ax*cos(t), ay*sin(t)
        points.append((round(cx+x*cos(angle)-y*sin(angle)), round(cy+x*sin(angle)+y*cos(angle))))
    c.line(color, *points)


def pearl(c, x, y, r, shade, middle, glint):
    c.oval(shade, (x-r, y-r, x+r, y+r), INK)
    c.oval(middle, (x-r+1, y-r+1, x+r-1, y+r-1))
    c.line(glint, (x-r+1, y), (x-r+3, y-r+2))
    c.dot(IVORY, (x-r+2, y-r+2))


def pedestal(c, cx, y, width):
    half = width // 2
    c.poly(UMBER, (cx-half,y+2),(cx-8,y-2),(cx+7,y-3),(cx+half,y),(cx+half,y+4),(cx-1,y+9),(cx-half,y+6), edge=INK)
    c.poly(BRONZE,(cx-half+2,y+2),(cx-7,y-1),(cx+7,y-2),(cx+half-1,y),(cx-2,y+5))
    c.line(GOLD,(cx-half+3,y+3),(cx-2,y+6),(cx+half-2,y+1))
    c.line(IRON,(cx-half+2,y+6),(cx-2,y+8))
    c.line(BRASS,(cx-7,y+1),(cx,y+2),(cx+9,y))


def royal_orrery(c):
    pedestal(c, 31, 51, 42)
    c.poly(BRASS,(24,50),(28,44),(29,33),(33,31),(35,43),(40,48),(34,52),(27,53),edge=INK)
    c.line(LIGHT,(28,48),(31,44),(31,36))
    c.oval(BRONZE,(21,46,41,52),INK)
    c.line(GOLD,(23,48),(29,50),(37,48))
    # The brass meridian cradles the tilted planetary trains.
    for tilt in (-0.63,0.36):
        orbit(c,30,28,24,11,tilt,pi,2*pi,BRONZE)
        orbit(c,30,27,24,11,tilt,pi,2*pi,GOLD)
    c.line(INK,(18,48),(40,7),width=3)
    c.line(GOLD,(19,47),(39,8))
    c.line(BRASS,(11,18),(31,28),(51,35))
    pearl(c,29,27,8,BRONZE,GOLD,LIGHT)
    c.line(BRASS,(25,29),(29,32),(34,30))
    c.dot(BRONZE,(32,31),(33,28),(29,33))
    for tilt in (-0.63,0.36):
        orbit(c,30,28,24,11,tilt,0,pi,BRONZE)
        orbit(c,30,27,24,11,tilt,0,pi,GOLD)
    pearl(c,12,20,4,NAVY,TEAL,ICE)
    pearl(c,49,32,4,WINE,RUBY,ROSE)
    pearl(c,42,12,3,IRON,SILVER,IVORY)
    c.oval(BLUE,(7,31,11,35),INK)
    c.dot(ICE,(8,32))
    c.line(LIGHT,(38,8),(40,6)); c.dot(LIGHT,(39,5))
    c.line(BRASS,(15,39),(13,45),(19,49))


def founder_watch(c):
    # The chain walks away from the closed winding crown into the open lid.
    for x,y in [(24,8),(29,5),(35,5),(41,7),(47,9),(52,8),(55,4)]:
        c.oval(BRASS,(x-3,y-2,x+3,y+2),INK)
        c.box((0,0,0,0),(x-1,y,x+1,y))
        c.dot(LIGHT,(x-1,y-1))
    c.oval(GOLD,(18,7,29,17),INK); c.oval((0,0,0,0),(21,10,26,14))
    c.box(BRASS,(20,14,27,19),INK)
    for x in (21,23,25): c.line(LIGHT,(x,15),(x,17))
    c.oval(BRONZE,(37,21,60,51),INK); c.oval(GOLD,(39,21,58,48),INK)
    c.oval(BRASS,(41,24,56,46)); c.oval(BRONZE,(43,26,54,44))
    c.line(GOLD,(45,32),(48,30),(53,31)); c.line(GOLD,(44,35),(51,34)); c.line(BRASS,(45,39),(50,38))
    c.oval(BRONZE,(4,17,46,59),INK); c.oval(GOLD,(4,16,45,56),INK)
    c.oval(BRONZE,(7,19,43,54),INK); c.oval(IVORY,(9,20,41,52),UMBER)
    cx,cy=25,36
    for j in range(60):
        a=2*pi*j/60
        x,y=round(cx+14*cos(a)),round(cy+14*sin(a))
        c.dot(IRON,(x,y))
        if j%5==0: c.line(UMBER,(x,y),(round(cx+11*cos(a)),round(cy+11*sin(a))))
    c.line(NAVY,(25,36),(20,29),width=2); c.line(INK,(25,36),(32,25))
    c.oval(IVORY,(21,40,29,48),BRONZE); c.line(IRON,(25,44),(27,42)); c.dot(RUBY,(25,36))
    c.line(LIGHT,(8,27),(12,22),(17,19))
    c.line(GOLD,(14,54),(21,56),(30,55))
    c.box(BRASS,(42,31,46,39),INK); c.line(LIGHT,(44,32),(44,37))


def rift_goblet(c):
    pedestal(c,31,53,29)
    c.poly(BRONZE,(23,52),(28,47),(28,35),(26,32),(36,32),(34,37),(35,47),(40,51),(34,54),(28,55),edge=INK)
    c.line(GOLD,(29,47),(30,37)); pearl(c,31,38,4,BRONZE,BRASS,LIGHT)
    for mirror in (False,True):
        def hand(points):
            return tuple((62-x if mirror else x,y) for x,y in points)
        c.poly(BRASS,*hand([(20,18),(15,17),(7,11),(8,19),(12,26),(17,29),(21,29),(21,25),(16,25),(13,21),(17,23),(21,23)]),edge=INK)
        c.line(LIGHT,*hand([(9,14),(12,18),(18,21)]))
    c.poly(BRONZE,(12,13),(50,13),(47,23),(43,30),(37,34),(32,36),(26,35),(19,31),(16,24),edge=INK)
    c.poly(GOLD,(15,16),(24,19),(29,19),(24,31),(20,28),(17,23))
    c.poly(BRASS,(29,19),(47,16),(45,23),(42,28),(35,32),(27,33))
    c.line(LIGHT,(17,20),(19,25),(22,27)); c.line(BRASS,(24,32),(30,34),(38,31))
    c.oval(GOLD,(11,8,51,20),INK); c.oval(WINE,(14,11,48,17),BRONZE)
    c.line(ROSE,(16,14),(25,12),(35,12)); c.line(LIGHT,(13,15),(19,18),(30,19),(45,17))
    c.poly(GOLD,(30,18),(38,24),(36,30),(30,34),(24,29),(23,24),edge=UMBER)
    c.poly(RUBY,(30,20),(35,24),(34,28),(30,31),(26,28),(25,24),edge=WINE)
    c.poly(ROSE,(27,24),(30,21),(32,23),(29,25)); c.dot(IVORY,(28,23))
    for x,y in [(19,20),(41,20),(22,29),(39,28)]: c.dot(LIGHT,(x,y))


def fossil_heart(c):
    # A calcified anatomical specimen with two broken vessels and an amber matrix.
    c.poly(IRON,(20,24),(17,16),(11,12),(12,7),(17,6),(23,12),(25,20),edge=INK)
    c.oval(UMBER,(10,6,18,12),INK); c.line(SILVER,(12,8),(16,7))
    c.poly(WINE,(27,21),(25,13),(26,7),(32,4),(37,5),(40,11),(37,18),(33,21),edge=INK)
    c.poly(RUBY,(28,10),(31,7),(35,7),(37,10),(34,13),(32,11),(30,13),(30,18),(28,19))
    c.oval(IRON,(35,7,42,13),INK); c.dot(SILVER,(38,9))
    c.poly(IRON,(34,24),(39,13),(45,12),(48,16),(44,23),(41,27),edge=INK)
    c.oval(UMBER,(42,11,50,17),INK); c.line(SILVER,(44,13),(47,12))
    c.poly(UMBER,(13,23),(19,18),(24,18),(28,21),(34,17),(41,19),(48,24),(50,32),(46,41),(40,46),(35,54),(31,58),(27,55),(23,50),(17,45),(12,39),(9,32),edge=INK)
    c.poly(IRON,(12,26),(18,21),(22,21),(23,25),(18,28),(17,35),(13,38),(11,31))
    c.poly(WINE,(20,28),(24,24),(30,25),(34,21),(39,22),(38,28),(33,34),(30,43),(29,51),(24,47),(19,40),(18,34))
    c.poly(RUBY,(22,29),(25,26),(29,27),(27,32),(22,36),(21,40),(19,35))
    c.poly(IRON,(39,23),(45,25),(47,31),(43,37),(38,39),(39,35),(42,31))
    c.poly("#746375",(32,40),(37,37),(41,40),(37,47),(32,53),(30,53))
    c.line(BRASS,(32,20),(29,25),(30,29),(26,35),(26,41),(30,46),(31,51))
    c.line(GOLD,(29,29),(26,34),(26,37)); c.line(ROSE,(26,34),(22,34),(20,32))
    c.line(BRONZE,(28,41),(32,37),(36,36),(39,31),(43,29))
    c.line(SILVER,(13,26),(17,23),(20,23)); c.line(SILVER,(35,43),(34,46),(32,47))
    for x,y in [(16,30),(19,25),(41,26),(45,31),(24,44),(27,49),(35,40),(30,54)]:
        c.dot(SILVER,(x,y)); c.dot(INK,(x+1,y+2))


def oldmoon_astrolabe(c):
    c.oval(BRONZE,(25,1,37,14),INK); c.oval(GOLD,(26,2,36,12))
    c.oval((0,0,0,0),(28,4,34,10))
    c.poly(BRASS,(24,15),(28,9),(33,9),(38,15),(39,18),(23,18),edge=INK)
    c.oval(BRONZE,(5,13,57,61),INK); c.oval(GOLD,(5,11,57,58),INK)
    c.oval(UMBER,(8,14,54,55)); c.oval(BRASS,(9,14,53,54))
    c.oval(NAVY,(13,18,49,50),INK); c.oval(BLUE,(15,20,47,48))
    for i in range(60):
        a=2*pi*i/60
        outer=(round(31+22*cos(a)),round(34+19*sin(a)))
        inner=(round(31+(19 if i%5==0 else 21)*cos(a)),round(34+(16 if i%5==0 else 18)*sin(a)))
        c.line(UMBER if i%5==0 else GOLD,outer,inner)
    for ax,ay,tilt in [(16,8,-0.48),(12,12,0.0),(6,15,-0.25)]:
        orbit(c,31,34,ax,ay,tilt,0,2*pi,TEAL)
    for a,b in [((19,31),(24,26)),((24,26),(28,28)),((28,28),(32,23)),((35,42),(40,38)),((40,38),(44,39))]:
        c.line(SILVER,a,b); c.dot(IVORY,a,b)
    c.oval(IVORY,(33,23,41,32)); c.oval(BLUE,(36,22,42,29))
    c.line(INK,(14,47),(46,20),width=3); c.line(GOLD,(14,46),(46,20),width=2)
    c.poly(LIGHT,(42,21),(47,18),(46,24),(44,22)); c.box(BRONZE,(14,44,18,47),INK)
    c.oval(GOLD,(27,30,35,38),INK); c.oval(NAVY,(30,33,33,36),INK)
    c.oval((0,0,0,0),(30,33,32,35))
    c.line(LIGHT,(9,25),(12,20),(17,16),(22,14))
    c.line(BRASS,(23,58),(30,60),(39,58))


def last_chime(c):
    c.oval(BRASS,(25,3,39,18),INK); c.oval((0,0,0,0),(28,6,36,14)); c.line(LIGHT,(27,8),(29,5),(33,4))
    c.oval(BRONZE,(24,11,40,19),INK)
    c.poly(IRON,(11,43),(15,39),(18,33),(20,24),(23,18),(28,15),(36,15),(41,19),(44,26),(45,33),(49,40),(54,44),(52,49),(41,52),(26,53),(13,50),edge=INK)
    c.poly("#797783",(14,43),(20,33),(23,24),(28,19),(30,19),(27,29),(24,36),(22,43))
    c.poly(NAVY,(34,18),(40,21),(42,28),(43,35),(48,42),(38,45),(34,39),(35,30))
    c.line(GOLD,(22,23),(28,20),(35,20),(41,23))
    c.line(BRASS,(18,36),(24,39),(38,39),(45,36))
    c.line(GOLD,(19,35),(25,37),(37,37),(43,35))
    # Engraved waning moon and the diagonal fissure in the skirt.
    c.oval(IVORY,(27,24,36,34)); c.oval(IRON,(31,23,38,31))
    c.line(UMBER,(40,32),(38,35),(40,38),(37,42),(39,45))
    c.oval(GOLD,(9,41,55,53),INK); c.oval(NAVY,(12,45,52,51),UMBER)
    c.line(LIGHT,(12,44),(21,42),(37,42)); c.line(BRONZE,(38,43),(49,43),(53,46))
    c.line(SILVER,(31,46),(31,52),width=2); pearl(c,31,54,4,WINE,RUBY,ROSE)


def homeward_musicbox(c):
    # Raised lid, seven lit windows, a miniature ferry and exposed pin cylinder.
    c.poly(UMBER,(5,13),(34,6),(51,11),(49,28),(24,35),(8,29),edge=INK)
    c.poly(BRONZE,(7,14),(33,8),(48,12),(46,25),(24,32),(10,27),edge=INK)
    c.poly(NAVY,(11,16),(34,11),(44,14),(43,23),(24,28),(13,25),edge=INK)
    for x,y in [(14,21),(18,20),(22,19),(27,18),(31,17),(36,16),(40,16)]:
        c.box(BRASS,(x,y,x+1,y+2)); c.dot(LIGHT,(x,y))
    c.line(GOLD,(9,15),(32,10)); c.line(BRASS,(12,28),(24,30),(45,24))
    c.poly(UMBER,(4,37),(32,28),(53,34),(52,48),(23,57),(5,49),edge=INK)
    c.poly(BRONZE,(5,37),(32,29),(51,34),(23,44),edge=INK)
    c.poly(NAVY,(10,37),(31,31),(45,34),(23,41))
    c.poly("#755146",(6,40),(22,46),(22,54),(7,48))
    c.poly("#66423d",(25,45),(50,37),(50,47),(25,54))
    c.line(GOLD,(5,38),(23,44),(52,35)); c.line(BRASS,(6,48),(23,55),(51,47))
    c.line(BRASS,(8,43),(16,46)); c.line(UMBER,(29,48),(45,42))
    c.box(GOLD,(34,43,38,47),INK); c.dot(LIGHT,(35,44))
    c.line(BRONZE,(52,40),(55,38),(58,40),(58,34),width=2)
    c.oval(BRASS,(55,31,61,35),INK); c.dot(LIGHT,(57,32))
    c.poly(SILVER,(12,32),(20,34),(35,29),(33,33),(22,38),(15,36),edge=INK)
    c.line(IVORY,(16,33),(21,35),(32,31))
    c.box(IVORY,(20,28,28,32),INK); c.box(TEAL,(22,29,24,30)); c.box(TEAL,(26,29,27,30))
    c.line(BRASS,(27,28),(27,18)); c.poly(RUBY,(28,18),(36,19),(32,21),(28,22),edge=WINE)
    c.line(LIGHT,(28,19),(31,19))
    for x,y in [(37,33),(40,34),(42,33)]: c.line(GOLD,(x,y),(x+2,y))


MASTERS = {draw.__name__: draw for draw in (royal_orrery, founder_watch, rift_goblet,
           fossil_heart, oldmoon_astrolabe, last_chime, homeward_musicbox)}


def draw_master(name):
    canvas = Canvas(64, 64)
    MASTERS[name](canvas)
    return canvas.im.crop(canvas.im.getbbox())
