"""Grey Crow hunter, painted at the in-game 40 × 48 frame size.

The costume is registered to the original hip, shoulder and grip coordinates.
The lit side faces right. The rig mirrors the completed layers together.
"""
from functools import lru_cache
from PIL import Image, ImageDraw
from .canvas import Canvas, SPRITES

INK = "#211e2b"
SLATE = "#363644"
WOOL = "#505260"
SEAM = "#85858a"
LINING = "#733747"
ROSE = "#b26262"
LEATHER = "#63413d"
OCHRE = "#b2825b"
BRASS = "#d4aa70"
LIGHT = "#f2d59d"


@lru_cache(maxsize=1)
def lord_profile():
    # The prologue shows the lord in profile holding his torch. Mask the folded hat
    # and face independently so an open helmet and an unequipped head share his likeness.
    with Image.open(SPRITES / "cutscenes/prologue_03_ignite_torch.png") as sheet:
        painting = sheet.convert("RGBA")
    parts = []
    for shape,size,ramp,thresholds in (
        ([(238,70),(232,51),(233,45),(243,52),(255,59),(266,77),(275,72),
          (286,65),(296,64),(307,70),(314,86),(329,102),(335,114),(324,115),
          (310,112),(296,110),(276,103),(256,99),(242,98),(248,88)],
         (33,12), ("#302a37","#433841","#57454a","#70554f","#8e6b57","#b88b63","#e3bc83"),
         (18,32,49,68,95,135)),
        ([(249,111),(255,102),(265,99),(274,102),(285,106),(298,110),
          (309,113),(308,120),(305,124),(305,130),(301,133),(299,141),
          (294,147),(287,149),(277,145),(270,141),(265,136),(260,131),(254,129)],
         (19,15), ("#352d37","#574048","#83574e","#a97760","#cc9577","#e9b78c","#ffe0ae"),
         (32,52,79,105,139,181)),
    ):
        alpha = Image.new("L",painting.size)
        ImageDraw.Draw(alpha).polygon(shape,fill=255)
        cut = painting.copy()
        cut.putalpha(alpha)
        cut = cut.crop(alpha.getbbox()).resize(size,Image.Resampling.BOX)
        values = cut.convert("L")
        graded = Image.new("RGB",size)
        brush = ImageDraw.Draw(graded)
        for y in range(size[1]):
            for x in range(size[0]):
                level = sum(values.getpixel((x,y)) >= edge for edge in thresholds)
                brush.point((x,y),fill=ramp[level])
        graded.putalpha(cut.getchannel("A").point(lambda v: 255 if v >= 126 else 0))
        parts.append(graded)
    return parts


def face(c, fitted=False, pose=0):
    c.poly("#845751", (19,15),(27,15),(27,20),(29,22),(23,24),(18,21))
    if not fitted:
        c.poly("#382d38", (9,10),(11,5),(17,2),(25,2),(30,5),(31,9),(28,12),
               (23,14),(20,17),(17,20),(15,18),(12,20),(13,16),(9,17))
        c.poly("#765144",(11,8),(15,5),(21,3),(26,4),(29,7),(24,6),(20,9),
               (17,11),(16,15),(13,17),(14,12),(10,13))
        c.line("#ad7b53",(14,7),(18,4),(22,4))
    c.paste(lord_profile()[1],(13,7))
    if not fitted:
        c.poly("#573d3e",(11,12),(15,9),(21,8),(20,11),(17,13),(17,16),
               (14,19),(14,16),(12,17))
        c.line("#9a694c",(14,13),(16,11),(18,10))
    # A two-pixel pupil beneath a dark upper lid keeps the gaze at half zoom.
    c.poly("#e1ad85",(23,15),(26,15),(30,16),(28,17),(26,18),(23,17))
    c.line("#694447",(23,12),(26,11),(29,12))
    c.line("#f7d7a4",(23,14),(28,14),width=2)
    c.box("#403641",(26,13,27,15))
    c.dot("#b2c6b2",(27,13))
    if pose in (10,17,20,24): c.line("#624449",(24,12),(25,13),(28,13))
    c.line("#f2bf91",(28,15),(30,16))
    c.line("#986858",(27,18),(29,18))
    c.line("#d9a37d",(25,20),(27,20))
    c.dot(BRASS,(17,17))


def hat(c, frame=0):
    dip=2 if frame in (2,6,12,14,18,25) else (1 if frame in (4,7,19,26) else 0)
    c.poly("#354550",(4,7),(3,4+dip),(2,2+dip),(6,3+dip),(9,6),(8,4),(14,8),(11,10),edge=INK)
    c.line("#88b2aa",(4,4+dip),(6,6+dip),(10,8))
    c.paste(lord_profile()[0],(3,1))
    c.line("#9b7660",(8,7),(12,8),(17,8))
    c.line("#ce9c68",(25,8),(29,10),(33,11))
    c.box("#755541",(10,7,13,9)); c.dot(LIGHT,(11,7),(12,8))


def shirt(c, fitted=False, pose=0):
    c.poly("#28333e",(15,18),(20,17),(25,18),(28,20),(29,25),(27,30),(29,35),
           (23,36),(18,35),(14,36),(12,32),(13,26),(11,23),edge=INK)
    c.poly("#46515d",(15,22),(19,20),(23,22),(26,21),(27,26),(24,31),(19,32),(15,30))
    c.line("#708184",(16,24),(18,22),(19,22))
    c.line("#343d48",(21,25),(19,28),(22,30))
    c.line("#899188",(23,25),(24,24),(26,23))
    c.poly(LEATHER,(14,31),(19,32),(26,31),(27,33),(19,34),(14,33))
    c.box(OCHRE,(21,31,24,33)); c.line(SLATE,(22,32),(23,32))
    if not fitted:
        face(c,pose=pose)
    scarf(c)


def scarf(c):
    c.poly("#284855",(14,19),(20,18),(24,20),(28,19),(27,22),(23,24),(19,23),
           (16,26),(13,24),(16,21),edge="#282e3a")
    c.poly("#4c7e85",(15,20),(19,19),(23,21),(27,20),(25,22),(21,23),(18,21))
    c.line("#9bc2b3",(16,20),(19,20),(22,21))
    c.line("#6e9e9c",(24,22),(26,21))
    c.line("#557c81",(16,22),(14,24))


def greatcoat(c, frame):
    # The back vent lags the planted heel on the stride and the follow-through.
    reach = 4 if frame in (2,6,12,14,18,22,25) else (2 if frame in (4,7,11,19,23,26) else 0)
    tip = 4 - reach
    tail_y = 34 if frame in (12,14,18,25) else (37 if reach else 40)
    c.poly("#332d3b",(15,18),(19,20),(23,21),(28,19),(30,23),(28,28),(27,32),
           (32,38),(28,39),(23,35),(20,34),(17,39),(14,42),(12,38),
           (tip,tail_y+1),(tip+2,tail_y-3),(8,31),(10,24),edge=INK)
    c.poly(LINING,(15,27),(19,28),(17,35),(13,40),(12,36),(tip+1,tail_y),
           (8,33),(11,30))
    c.line(ROSE,(tip+2,tail_y-1),(8,34),(12,32))
    c.poly("#414350",(12,22),(17,20),(21,23),(19,30),(16,34),(13,37),(13,33),
           (8,35),(10,30))
    c.poly("#656876",(15,21),(18,21),(20,24),(18,27),(16,31),(12,33),(14,28))
    c.line("#818085",(15,23),(17,22),(18,23))
    c.poly("#3e404e",(23,24),(27,20),(29,23),(26,29),(26,32),(30,37),(27,36),
           (24,33),(21,32))
    c.line("#8d7874",(27,24),(24,29),(24,32))
    c.line("#29303b",(11,27),(12,26),(15,26))
    c.line("#625959",(12,28),(14,28))
    c.poly("#493540",(10,21),(14,17),(18,17),(20,21),(17,24),(15,21),(11,22),edge=INK)
    c.line("#a17065",(11,21),(14,19),(16,18))
    # The short shoulder cape, split lapel and old brass clasp echo the torch scene.
    c.poly("#424551",(8,25),(11,21),(15,19),(18,20),(19,23),(17,25),
           (15,24),(12,26),(8,26),edge=INK)
    c.line("#89868a",(10,24),(12,22),(15,20),(17,21))
    c.line("#6d6065",(11,25),(14,24))
    scarf(c)
    c.poly("#785445",(12,24),(13,22),(23,27),(26,28),(25,30),(21,28))
    c.line("#be9169",(13,23),(18,26))
    c.poly("#af8960",(19,24),(21,25),(24,23),(23,26),(21,28),(20,26),(18,25))
    c.dot("#f0c88d",(21,25))
    c.poly("#3e353c",(11,31),(16,30),(21,32),(26,30),(27,32),(20,34),(11,33))
    c.box(BRASS,(20,31,23,33)); c.line("#62483d",(21,32),(22,32))
    # A caged copper lamp hangs at the rear hip, clear of the hand and face.
    c.line("#6c5144",(11,30),(9,31),(9,33))
    c.poly("#3a343b",(7,32),(11,32),(12,34),(11,38),(7,38),(6,35),edge=INK)
    c.line("#b48e61",(7,33),(10,33)); c.box("#d99156",(8,34,10,36))
    c.line("#f5cf88",(8,34),(8,35)); c.dot("#826649",(10,37))


def joint(point):
    return point[0]*2+1, point[1]*2


def legs(c, stride, gaiters=False):
    for near, joints in enumerate(stride):
        (hx,hy),(kx,ky),(ax,ay),(tx,ty) = map(joint,joints)
        shade = "#555461" if near else "#383a49"
        lit = "#85858b" if near else "#525565"
        c.poly(shade,(hx-3,hy-2),(hx+2,hy-2),(kx+3,ky-1),(kx+2,ky+2),
               (ax+1,ay+1),(ax-2,ay+1),(kx-2,ky+1),edge=INK)
        c.poly(lit,(hx,hy),(hx+1,hy),(kx+1,ky-1),(kx,ky+1),(kx-1,ky))
        c.line("#aaa197" if near else "#686776",(kx-1,ky-1),(kx+1,ky-1))
        c.poly("#695047" if near else "#4b3d40",(kx-2,ky+1),(kx+2,ky),(ax+2,ay-1),
               (tx,ty-2),(tx+2,ty-1),(tx+2,ty),(ax-2,ay+1),(ax-3,ay),edge=INK)
        c.line("#b18b65" if near else "#75625a",(ax,ay-1),(tx,ty-1),(tx+1,ty-1))
        if gaiters:
            c.line("#624b46",(kx-2,ky+1),(kx+2,ky+1),width=2)
            c.line("#c29c6e" if near else "#8d776b",(kx-1,ky+1),(kx+1,ky))
        c.dot("#d7ba87" if near else "#97816f",(ax,ay-2))


def rear_arm(pose, offset):
    dx,dy = offset
    elbow,hand = {
        11: ((7,14),(10,10)), 12: ((5,12),(2,10)), 13: ((6,9),(7,6)),
        14: ((6,10),(7,7)), 15: ((10,14),(15,13)), 16: ((5,12),(3,10)),
        17: ((5,13),(6,10)), 18: ((4,12),(1,9)), 19: ((6,14),(10,15)),
        20: ((5,9),(8,5)), 21: ((11,14),(16,11)), 22: ((4,11),(1,8)),
        23: ((12,12),(15,9)), 24: ((4,12),(4,7)), 25: ((4,11),(0,8)), 26: ((12,13),(15,15)),
    }.get(pose, ((7,14),(6,16) if pose in (2,6,10) else (13,15)))
    c = Canvas(40,48)
    sx,sy = 18+2*dx, 22+2*dy
    ex,ey = 2*(elbow[0]+dx), 2*(elbow[1]+dy)
    hx,hy = 2*(hand[0]+dx), 2*(hand[1]+dy)
    c.line(INK,(sx,sy),(ex,ey),(hx,hy),width=6)
    c.line("#474956",(sx,sy),(ex,ey),(hx,hy),width=4)
    c.line("#787680",(sx-1,sy-1),(ex-1,ey))
    c.line("#79574c",(ex,ey),(hx,hy),width=3)
    c.box("#a77863",(hx-1,hy-1,hx+2,hy+1)); c.line("#d5a07a",(hx,hy-1),(hx+2,hy))
    return c.im


def near_sleeve():
    c=Canvas(40,28)
    c.poly("#3a3948",(0,15),(2,12),(6,12),(9,13),(12,16),(15,16),(17,18),
           (15,20),(11,20),(8,19),(5,19),(2,18),edge=INK)
    c.poly("#5d6070",(2,15),(4,13),(7,13),(9,15),(7,17),(3,17))
    c.line("#918b8b",(3,14),(5,13),(7,14))
    c.line("#786054",(9,16),(12,17),(14,17),width=2)
    c.line("#b38a62",(10,16),(13,17))
    c.line("#4f3d41",(11,19),(15,19))
    return c.im


def hand():
    c=Canvas(40,28)
    c.poly("#926b5a",(1,15),(3,13),(5,13),(6,14),(8,14),(9,16),(8,18),
           (6,19),(3,18),(1,17),edge=INK)
    c.line("#dca785",(3,15),(5,14),(7,15),width=2)
    c.line("#f2caa0",(5,14),(6,14))
    c.line("#9a7764",(5,17),(7,17))
    c.dot("#c0c6be",(4,17))
    return c.im
