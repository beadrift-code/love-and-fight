"""Native 48 × 48 side-view residents and market workers.

Feet, garments, head and working arm are painted separately. Each gesture moves
the complete face and collar together, with the hem lagging the leading foot.
"""
from .canvas import Canvas
from .world_profiles import VENDORS, head

INK = "#241f30"
GOLD = "#d3a76e"
CREAM = "#eed8ae"
# Shadow, midtone and light for the clothing, hair and complexion.
CLOTH = {
    "vivian": ("#472940","#973f56","#c47078"), "arachne": ("#37283e","#75516f","#aa7895"),
    "luna": ("#31515f","#599caa","#a5ded5"), "ignis": ("#46313d","#77504d","#b1785a"),
    "celine": ("#39354c","#655f79","#aaa3b5"), "smith": ("#553e40","#935c42","#bd875b"),
    "alchemy": ("#283e42","#4c6a62","#849389"), "furniture": ("#563c47","#946774","#c79796"),
}
HAIR = {
    "vivian": ("#6f6177","#b2a2b0","#eee1d6"), "arachne": ("#3b293f","#694758","#a46b80"),
    "luna": ("#3a697d","#65aabc","#c0e8df"), "ignis": ("#6c353f","#ae554a","#e19464"),
    "celine": ("#544c62","#8a8094","#c5b9c6"), "smith": ("#51424a","#92725d","#c7a284"),
    "alchemy": ("#4d4348","#807267","#b49d83"), "furniture": ("#593844","#965448","#d69268"),
}
SKIN = {
    "vivian": ("#aa7c83","#dec2b6","#f7e1cc"), "arachne": ("#80515c","#b57865","#e4ad86"),
    "luna": ("#648e9c","#9cc9c6","#d8e9d3"), "ignis": ("#975e58","#c88b6b","#efba88"),
    "celine": ("#937f96","#c0afbc","#eadbce"), "smith": ("#89564d","#c68d70","#e8b98f"),
    "alchemy": ("#a28177","#d2b7a1","#edcfad"), "furniture": ("#995e58","#d09677","#f0be90"),
}
EYES = {"vivian":"#b74764","arachne":"#bc8460","luna":"#407c92","ignis":"#cc8640",
        "celine":"#8b819a","smith":"#765645","alchemy":"#597a6d","furniture":"#806053"}


def boots(c, kind, stride):
    for front,x in enumerate((19-stride,27+stride)):
        lift = int(stride != 0 and ((stride > 0) != bool(front))) * 2
        bottom = 46-lift
        c.poly("#43404e" if front else "#37323f",(x-3,34),(x+2,34),(x+2,39),
               (x+1,bottom-3),(x+4,bottom-2),(x+5,bottom),(x-3,bottom),(x-4,bottom-2),edge=INK)
        c.line("#98725e" if front else "#69585a",(x-2,bottom-4),(x+1,bottom-4))
        c.line("#b08b70" if front else "#786463",(x+1,bottom-2),(x+4,bottom-1))
        if kind in ("smith","furniture","ignis"):
            c.line("#73707a" if front else "#514b5a",(x-2,35),(x+1,35),(x,38))


def back(c, kind, sway):
    dark,mid,lit=HAIR[kind]
    if kind == "arachne":
        # Each chitin joint changes direction. Leave open wedges between the three pairs.
        for rear,points in enumerate((
            [(23,23),(17,17),(9,12),(4,16),(1,23)], [(22,25),(15,22),(7,21),(2,26),(1,31)],
            [(22,28),(14,27),(8,30),(5,38)], [(28,23),(34,17),(39,16),(44,22),(46,27)],
            [(28,27),(35,23),(42,25),(45,32)])):
            points=[(x+sway if i==len(points)-1 else x,y) for i,(x,y) in enumerate(points)]
            c.line(INK,*points,width=3); c.line("#775466",*points,width=1)
            c.dot("#bd8292" if rear<3 else "#977285",points[2])
    elif kind == "ignis":
        tip=3+sway
        c.poly("#713d44",(23,30),(18,37),(13,39),(8,37),(5,33),(tip,25),(tip+4,28),
               (7,32),(11,34),(15,34),(20,29),edge=INK)
        c.line("#c57753",(tip+2,28),(7,33),(11,36),(14,36))
        c.line("#ded095",(tip+1,27),(tip+2,29))
    if kind in ("vivian","arachne","luna","ignis","celine"):
        end=30 if kind=="celine" else 28
        c.poly(dark,(16,9),(23,6),(29,9),(29,17),(26,22),(24+sway,end-1),(21+sway,end+2),
               (20+sway,end-2),(16+sway,end),(15+sway,end-5),(11+sway,end-3),(14,19),(12,17),edge=INK)
        c.poly(mid,(16,14),(18,13),(19,19),(17+sway,25),(14+sway,27),(16,20))
        c.line(lit,(16,17),(17,19),(15+sway,24))
        if kind=="vivian":
            c.line("#d7c5c4",(21,18),(20,22),(22,24),(21+sway,27),(19+sway,28))


def bodice(c, kind, sway):
    s,m,l=CLOTH[kind]
    if kind=="luna":
        c.poly(s,(20,18),(25,18),(31,21),(33,25),(30,28),(29,31),(33,36),
               (36+sway,39),(34+sway,43),(30+sway,42),(27,46),(23,42),(19,45),
               (15,42),(12+sway,43),(10+sway,40),(13,35),(17,31),(17,26),(15,24),edge=INK)
        c.poly(m,(18,22),(22,19),(28,21),(30,24),(26,27),(25,32),(28,35),(30,40),
               (27,42),(23,39),(20,41),(17,40),(13+sway,41),(15,37),(21,31),(20,27))
        c.poly(l,(20,22),(23,21),(27,22),(26,24),(22,25),(20,24))
        c.line("#8fcac4",(15+sway,39),(19,34),(20,33))
        c.line("#b9e3ce",(25,34),(27,37),(27,39))
        c.poly("#577d91",(22,27),(25,25),(27,27),(25,31),(22,30))
        c.poly("#8fc6c7",(16,26),(19,24),(21,26),(19,29),(16,30))
        c.line("#c3e4d4",(23,26),(25,25),(26,27))
        c.line("#6ba9b3",(19,31),(17,34),(14,35))
        c.dot("#dbeac4",(24,27),(30,39),(16,38))
        return
    if kind in ("vivian","arachne","celine","alchemy"):
        # Gown widths and hemlines distinguish the three estate dresses and the travelling coat.
        wide = {"vivian":9,"arachne":5,"celine":6,"alchemy":4}[kind]
        far,left,right=16-wide+sway,19-wide+sway,29+wide+sway
        c.poly(s,(19,19),(25,17),(31,20),(32,24),(28,29),(29,33),(right-2,39),
               (right,43),(right-2,45),(27,44),(23,46),(16,44),(far,45),(far+2,41),
               (left,37),(18,31),(15,26),edge=INK)
        c.poly(m,(18,22),(21,20),(26,21),(30,20),(30,24),(27,28),(24,29),(19,27))
        c.poly(m,(22,31),(25,31),(28,35),(right-3,40),(right-2,43),(29,42),(23,43),
               (left,43),(left+5,39),(20,36))
        c.line(l,(left,42),(left+5,38),(21,34))
        c.line(s,(24,34),(22,38),(19,41))
        if kind=="vivian":
            c.poly("#6c364c",(18,29),(24,30),(27,28),(27,32),(24,33),(19,32))
            c.poly("#c49891",(24,21),(28,20),(27,24),(25,27),(23,24))
            c.line("#f0d6ba",(24,21),(25,23),(27,21))
            c.line("#e6c3a3",(19,31),(23,32),(26,30))
            c.poly("#653247",(20,33),(23,34),(18,39),(12,41),(13,38))
            c.line("#d58688",(left+1,42),(left+4,43),(17,42),(21,43))
            c.line("#ab626f",(26,36),(29,37),(31,41))
            c.poly("#502e42",(16,22),(18,20),(22,23),(22,27),(19,25),(16,24))
            c.line("#d2aea4",(19,21),(21,23),(24,24))
            c.line("#a56876",(20,25),(23,27),(21,29),(24,30))
            c.line("#dec0ac",(right-5,41),(right-4,42),(right-2,42))
            c.line("#9e5867",(left+4,40),(17,40),(19,39))
            c.dot(CREAM,(25,25),(23,31))
        elif kind=="arachne":
            # Taut silk stitches fan out from the waist.
            c.line("#b5a1ac",(18,23),(22,26),(26,23),(29,22))
            c.line("#bc907d",(17,29),(22,31),(26,29))
            for x,y in ((left+2,41),(20,43),(28,42)):
                c.line("#92788e",(23,32),(x,y))
            c.line("#a58d9c",(15,38),(19,39),(22,37),(26,38))
            c.line("#c9ac9d",(18,22),(19,24),(22,25),(25,22))
            c.line("#84637c",(22,26),(24,28),(26,25))
            c.dot(GOLD,(23,25),(23,31))
        elif kind=="celine":
            c.poly("#a59cae",(21,19),(26,19),(29,22),(27,27),(26,32),(29,42),(26,44),
                   (24,40),(20,44),(18,43),(21,33),(22,29),(19,25),edge="#61566c")
            c.line("#e0d6c8",(22,21),(24,24),(27,22))
            c.line("#c8bcc2",(23,32),(23,38),(20,42))
            c.line("#827c94",(left+1,43),(17,42),(19,43))
            c.line("#e3d3ba",(24,25),(24,30))
            c.line("#b8a3a1",(22,28),(26,28))
            c.line("#9b91a7",(15,34),(14,38),(12,41))
            c.dot(CREAM,(25,27))
        else:
            c.poly("#293e40",(16,20),(21,16),(26,19),(31,20),(29,24),(24,23),(18,27),(14,26),edge=INK)
            c.line("#829b86",(17,22),(21,19),(25,21))
            c.line("#8f7d65",(23,25),(25,30),(26,37),(26,42))
            c.box("#6a5649",(16,31,21,35),INK); c.dot(GOLD,(18,32))
        return
    broad=3 if kind=="smith" else 0
    c.poly(s,(17-broad,20),(21,17),(27,18),(31+broad,20),(33+broad,25),(29,29),
           (29,34),(32,37),(27,38),(23,35),(19,38),(14-broad,36),(16-broad,31),(13-broad,26),edge=INK)
    c.poly(m,(16-broad,21),(20,19),(26,20),(29,22),(28,28),(23,32),(16,29))
    if kind=="ignis":
        c.poly("#875650",(15,21),(20,18),(24,21),(30,19),(31,23),(26,24),(22,26),(18,24),edge=INK)
        c.line("#d39465",(16,21),(20,19),(23,21)); c.line("#a68d7d",(23,24),(27,22))
        c.line("#beb1a1",(17,27),(19,28)); c.line("#8e7976",(17,29),(19,30))
        c.poly("#5b4350",(18,32),(26,31),(29,34),(30,38),(27,37),(24,35),(20,38),(17,36))
        c.line(GOLD,(18,32),(23,33),(27,31))
        c.poly("#7f6358",(14,21),(17,19),(20,19),(23,23),(22,25),(17,24),(14,25),edge=INK)
        c.line("#cf9c68",(16,21),(18,20),(21,22)); c.dot(CREAM,(18,20))
        c.line("#9c7971",(16,27),(19,28),(22,26))
        c.line("#bb9277",(20,34),(23,35),(26,33))
    else:
        apron="#a06f49" if kind=="smith" else "#aa805f"
        c.poly(apron,(18,19),(20,19),(22,23),(26,22),(28,19),(30,20),(28,26),
               (30,34),(28,38),(23,37),(19,39),(14,37),(16,31),(16,25),edge="#49333a")
        c.poly("#835d48",(18,27),(25,26),(27,33),(25,36),(18,36))
        c.line("#d2a476",(18,24),(22,25),(25,24)); c.line("#574240",(15,30),(21,31),(28,29),width=2)
        c.box("#c59a62",(21,30,24,32)); c.dot("#51434a",(22,31))
        if kind=="furniture":
            c.box("#745644",(18,32,23,36),INK); c.line("#d6b98d",(19,28),(20,33))
            c.line("#bd8262",(23,29),(22,33))
        else:
            c.line("#c29369",(15,35),(18,36)); c.line("#4e4141",(26,25),(25,27))


def worker_face(c, kind):
    s,m,l=SKIN[kind]
    c.poly(s,(19,7),(24,5),(30,6),(33,9),(33,12),(35,15),(33,16),(32,19),
           (28,21),(23,20),(20,17),(17,15),(17,10),edge=INK)
    c.poly(m,(20,8),(26,7),(31,8),(32,10),(31,13),(34,15),(31,16),(31,18),
           (28,20),(24,18),(22,15),(19,14))
    c.poly(l,(23,8),(28,7),(31,9),(30,11),(27,12),(23,13),(21,11))
    c.poly(l,(27,14),(30,13),(32,15),(29,16),(27,18),(25,17))
    c.line("#79535a" if kind!="luna" else "#507583",(25,11),(28,10),(31,10))
    c.line("#f0ddc5" if kind!="luna" else "#e7efda",(26,12),(30,12))
    c.box("#493742" if kind!="luna" else "#395e70",(28,11,29,13))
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
    elif kind=="furniture":
        hand=((33,31),(35,28),(37,24),(34,29))[frame]
        elbow=(27,29)
    else:
        hand=((28,33),(28,32),(30,30),(24,28),(37,27))[frame]
        elbow=((25,28),(25,29),(26,28),(28,26),(29,29))[frame]
    hx,hy=hand; ex,ey=elbow
    c.line(INK,shoulder,elbow,hand,width=6)
    c.line(mid,shoulder,elbow,width=5)
    c.line(lit,(shoulder[0]-1,shoulder[1]),(shoulder[0]-2,shoulder[1]+2),(ex-1,ey-1))
    c.line(skin,elbow,hand,width=3)
    if kind in ("vivian","celine","arachne","luna","alchemy"):
        c.line(sleeve,elbow,(hx-2,hy+1),width=4)
        c.line(lit,(hx-3,hy-1),(hx-2,hy+1))
        if kind=="vivian":
            c.line("#d6b1ac",(ex-1,ey-1),(ex,ey+1),(ex+1,ey+1))
        elif kind=="arachne":
            c.dot("#c7ab95",(ex,ey-1),(hx-2,hy+1))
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


def lantern(c, drop):
    x,y=9,29+drop
    c.line("#b29169",(x-4,y+5),(x-3,y+2),(x,y),(x+3,y+3),(x+3,y+5))
    c.poly("#514752",(x-5,y+6),(x-3,y+4),(x+2,y+4),(x+4,y+6),(x+3,y+12),
           (x,y+14),(x-4,y+12),edge=INK)
    c.poly("#71a3a0",(x-3,y+7),(x+2,y+6),(x+2,y+11),(x,y+12),(x-3,y+11))
    c.line("#e0dfac",(x-1,y+8),(x-1,y+10))
    c.line("#978572",(x-3,y+5),(x+2,y+5)); c.dot("#e9c88c",(x,y+13))


def figure(kind, frame):
    vendor = kind in VENDORS
    stride = 0 if vendor else (0,-1,2,0,0)[frame]
    bob = (0,1,0,0)[frame] if vendor else (0,1,0,1,0)[frame]
    sway = 0 if vendor else (0,0,-2,1,0)[frame]
    base=Canvas(48,48)
    if kind!="luna": boots(base,kind,stride)
    body=Canvas(48,48)
    back(body,kind,sway)
    bodice(body,kind,sway)
    likeness, head_at = head(kind)
    hx,hy = head_at
    if kind=="smith" and frame==2: hx,hy=hx-1,hy-1
    if (vendor and frame==3) or (not vendor and frame==4): hx+=1
    if kind=="alchemy" and frame==2: hy+=1
    body.paste(likeness,(hx,hy))
    if kind=="celine":
        body.line("#aaa3b5",(18,24),(15,27),(11,29),width=3)
        body.dot("#d2c2bb",(10,29),(11,29))
        lantern(body, int(frame==2))
    front_arm(body,kind,frame)
    base.paste(body.im,(0,bob))
    return base.im
