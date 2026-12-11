"""Native 48 × 48 world sprites for the estate residents and market workers."""
from .canvas import Canvas
from .world_profiles import head

INK = "#241f30"
GOLD = "#d3a76e"
CLOTH = {
    "smith": ("#553e40","#935c42","#bd875b"),
    "alchemy": ("#283e42","#4c6a62","#849389"),
    "furniture": ("#563c47","#946774","#c79796"),
}
SKIN = {
    "smith": ("#89564d","#c68d70","#e8b98f"),
    "alchemy": ("#a28177","#d2b7a1","#edcfad"),
    "furniture": ("#995e58","#d09677","#f0be90"),
}
EYES = {"smith":"#765645","alchemy":"#597a6d","furniture":"#806053"}


def boots(c, kind, stride):
    for front,x in enumerate((19-stride,27+stride)):
        lift = int(stride != 0 and ((stride > 0) != bool(front))) * 2
        bottom = 46-lift
        c.poly("#43404e" if front else "#37323f",(x-3,34),(x+2,34),(x+2,39),
               (x+1,bottom-3),(x+4,bottom-2),(x+5,bottom),(x-3,bottom),(x-4,bottom-2),edge=INK)
        c.line("#98725e" if front else "#69585a",(x-2,bottom-4),(x+1,bottom-4))
        c.line("#b08b70" if front else "#786463",(x+1,bottom-2),(x+4,bottom-1))
        if kind in ("smith","furniture"):
            c.line("#73707a" if front else "#514b5a",(x-2,35),(x+1,35),(x,38))


def worker_face(c, kind):
    s,m,l=SKIN[kind]
    c.poly(s,(19,7),(24,5),(30,6),(33,9),(33,12),(35,15),(33,16),(32,19),
           (28,21),(23,20),(20,17),(17,15),(17,10),edge=INK)
    c.poly(m,(20,8),(26,7),(31,8),(32,10),(31,13),(34,15),(31,16),(31,18),
           (28,20),(24,18),(22,15),(19,14))
    c.poly(l,(23,8),(28,7),(31,9),(30,11),(27,12),(23,13),(21,11))
    c.poly(l,(27,14),(30,13),(32,15),(29,16),(27,18),(25,17))
    c.line("#79535a",(25,11),(28,10),(31,10))
    c.line("#f0ddc5",(26,12),(30,12))
    c.box("#493742",(28,11,29,13))
    c.dot(EYES[kind],(29,13))
    c.dot("#f8e8c7",(29,11))
    c.line(s,(30,17),(32,17)); c.dot(l,(29,19))
    c.line(m,(20,13),(21,15)); c.dot(s,(21,14))


def front_arm(c, kind, frame):
    sleeve,mid,lit=CLOTH[kind]
    skin,tone,light=SKIN[kind]
    shoulder=(27,22)
    if kind=="smith":
        hand=((35,29),(35,23),(32,16),(39,30))[frame]
        elbow=((28,29),(31,27),(28,24),(31,29))[frame]
    elif kind=="alchemy":
        hand=((32,31),(34,28),(32,24),(34,27))[frame]
        elbow=(26,29)
    else:
        hand=((33,31),(35,28),(37,24),(34,29))[frame]
        elbow=(27,29)
    hx,hy=hand; ex,ey=elbow
    c.line(INK,shoulder,elbow,hand,width=6)
    c.line(mid,shoulder,elbow,width=5)
    c.line(lit,(shoulder[0]-1,shoulder[1]),(shoulder[0]-2,shoulder[1]+2),(ex-1,ey-1))
    c.line(skin,elbow,hand,width=3)
    if kind == "alchemy":
        c.line(sleeve,elbow,(hx-2,hy+1),width=4)
        c.line(lit,(hx-3,hy-1),(hx-2,hy+1))
    else:
        c.line(tone,(ex+1,ey-1),(hx,hy),width=2)
    if kind=="smith":
        x,y=hx,hy
        c.line("#453441",(x-2,y+3),(x+4,y-8),width=3); c.line("#b18762",(x,y+1),(x+3,y-7))
        c.poly("#6d7480",(x,y-8),(x+2,y-11),(x+7,y-9),(x+8,y-7),(x+5,y-4),(x+2,y-6),edge=INK)
        c.line("#c1c6bc",(x+2,y-10),(x+6,y-8))
    elif kind=="alchemy":
        x,y=hx+3,hy+1
        c.poly("#507773",(x-1,y-5),(x+2,y-5),(x+2,y-2),(x+5,y+2),(x+4,y+5),
               (x,y+6),(x-3,y+4),(x-3,y+1),(x-1,y-2),edge=INK)
        c.line("#95c8a2",(x-2,y+2),(x+3,y+2),(x+3,y+3))
        c.dot("#dff0c1",(x-1,y+1),(x,y-3)); c.line(GOLD,(x-1,y-5),(x+2,y-5))
    elif kind=="furniture":
        x,y=hx,hy
        c.line("#48363a",(x-3,y+3),(x+7,y-6),width=3)
        c.line("#c2906c",(x-2,y+2),(x+3,y-3))
        c.poly("#9caaad",(x+2,y-4),(x+7,y-8),(x+9,y-7),(x+5,y-3),edge=INK)
        c.line("#e2d7b9",(x+6,y-7),(x+8,y-7))
    c.poly(tone,(hx-2,hy-1),(hx,hy-2),(hx+2,hy-1),(hx+2,hy+1),(hx,hy+2),(hx-2,hy+1),edge=skin)
    c.line(light,(hx-1,hy-1),(hx+1,hy-1))


def _vendor_clothes(c, kind):
    # Each trade has its own outline before the tools and head are placed.
    if kind == "smith":
        c.poly("#333343", (12,23),(16,18),(23,17),(29,18),(34,21),(36,26),
               (34,30),(29,32),(31,39),(17,40),(13,37),(15,29),(11,26),edge=INK)
        c.poly("#55576a", (13,23),(17,19),(21,19),(23,23),(20,28),(16,28))
        c.line("#9296a3", (14,23),(17,21),(20,21))
        c.poly("#714b47", (20,19),(23,19),(27,22),(29,19),(31,21),(29,26),
               (30,36),(29,40),(17,41),(17,37),(19,27),edge="#45303a")
        c.poly("#9c6850", (20,25),(26,25),(27,28),(26,35),(21,38),(18,39),(19,33))
        c.line("#d7a07a", (20,24),(23,26),(26,26))
        c.line("#4b3741", (16,31),(22,32),(29,30),width=2)
        c.box("#a57758", (21,31,24,34),edge="#57414a")
        c.dot("#e9c18a", (22,31),(24,29))
        c.line("#c78b64", (18,38),(20,39),(24,39))
    elif kind == "alchemy":
        c.poly("#263441", (15,22),(20,17),(25,18),(30,20),(33,23),(31,28),
               (28,32),(29,37),(33,43),(28,46),(23,44),(17,46),(13,44),(16,36),(16,29),(12,26),edge=INK)
        c.poly("#496c6b", (15,23),(19,19),(22,20),(25,24),(23,28),(21,34),(20,41),
               (16,43),(17,35),(18,28))
        c.poly("#416163", (27,21),(30,22),(30,25),(27,29),(26,35),(30,43),(26,44),(24,38),(24,30))
        c.line("#8ab6a3", (16,23),(19,20),(22,21))
        c.line("#577d82", (20,31),(19,38),(17,41))
        c.poly("#675267", (19,19),(22,19),(26,21),(30,19),(30,22),(26,24),(22,23))
        c.dot("#e0ba81", (23,23),(26,27),(26,29))
        c.line("#7d5b56", (17,32),(22,34),(28,32),width=2)
        c.box("#4c7475", (19,33,21,37),edge="#354858")
        c.dot("#b9dfb8", (20,34))
        c.line("#7e748a", (26,39),(28,42),(29,42))
    else:
        c.poly("#4b354a", (13,23),(17,19),(24,18),(29,19),(32,22),(34,26),
               (31,30),(28,30),(30,37),(25,39),(21,37),(16,39),(14,36),(16,30),(13,27),edge=INK)
        c.poly("#885e78", (15,23),(19,20),(22,20),(23,23),(21,28),(17,29),(15,26))
        c.line("#c08b9a", (16,23),(18,21),(21,21))
        c.poly("#a37360", (21,21),(24,23),(26,21),(29,22),(26,26),(27,33),
               (26,37),(21,35),(17,37),(18,31),(20,28),edge="#5e4150")
        c.line("#d0a17f", (21,23),(21,28),(19,31))
        c.line("#573b4b", (17,31),(21,32),(27,31),width=2)
        c.dot("#efd297", (22,32),(25,28),(25,26))
        c.box("#87595c", (16,33,21,36),edge="#573d4c")
        c.line("#b3826b", (17,33),(20,33))
        c.line("#d2b191", (19,33),(20,28))


def figure(kind, frame):
    # The matching portrait supplies the vendor's face and hair.
    base = Canvas(48,48)
    boots(base, kind, 0)
    body = Canvas(48,48)
    _vendor_clothes(body, kind)
    likeness, (hx, hy) = head(kind)
    if kind == "smith" and frame == 2:
        hx, hy = hx - 1, hy - 1
    elif kind == "alchemy" and frame == 2:
        hy += 1
    elif frame == 3:
        hx += 1
    body.paste(likeness, (hx, hy))
    front_arm(body, kind, frame)
    base.paste(body.im, (0, int(frame == 1)))
    return base.im
