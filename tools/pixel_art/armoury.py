"""Shapes that identify each weapon at the hunter's scale. All hands meet (5,11)."""
from .canvas import INK, MID, IRON, SILVER, BRASS, GOLD, OAK, WALNUT, PARCH, WINE, ROSE, ICE

BONE="#c7ad8c"
VIOLET="#9d81ad"


def bow(c,kind,tier,identity,colors,released=False,draw_ratio=1.0):
    shade,metal,light=colors
    long=kind=="longbow"
    top=0 if long else 2
    tip=12 if long else 10
    outer=[(tip,top),(tip-2,top+3),(7,7),(5,11),(7,15),(tip-2,19-top),(tip,22-top)]
    if tier==2: outer=[(tip+3,top+1),(tip,top),(tip-3,4),(5,10),(5,12),(tip-2,19),(tip+2,21-top)]
    if tier>=4: outer=[(tip+2,top),(tip-2,2),(tip,4),(8,7),(5,11),(8,15),(tip,18),(tip-2,20),(tip+2,22-top)]
    bone=identity.endswith("_bone") or (long and tier==5 and not identity)
    ghost=identity.endswith("_void")
    if bone: shade,metal,light=WALNUT,BONE,PARCH
    if ghost: shade,metal,light="#453b62","#9176a0","#cbcad9"
    if tier==1 and not bone: shade,metal,light=WALNUT,OAK,"#be9471"
    if not long and tier==3: shade,metal,light="#473c54","#8c749a","#c6b4c9"
    if not long and tier==4: shade,metal,light="#513044","#a54d63","#df9490"
    if not long and tier==5: shade,metal,light="#3b525d","#7599a0","#b8ded5"
    if long and tier==6: shade,metal,light="#3e425b","#7b809b","#cccfce"
    relaxed_x = (outer[0][0] + outer[-1][0]) // 2
    nock_x = relaxed_x if released else round(relaxed_x + (1 - relaxed_x) * draw_ratio)
    nock = (nock_x, 11)
    c.line(SILVER if not ghost else VIOLET,outer[0],nock,outer[-1])
    c.line(INK,*outer,width=3); c.line(metal,*outer,width=2)
    c.line(light,outer[1],outer[2]); c.line(shade,outer[-3],outer[-2])
    if bone:
        for x,y,d in ((tip,top+2,1),(8,7,1),(8,15,-1),(tip,20-top,-1)):
            c.poly(metal,(x-2,y),(x+4,y-2*d),(x+1,y+d),edge=shade); c.dot(light,(x,y))
    elif ghost:
        for y,d in ((5,1),(17,-1)):
            c.poly(metal,(8,y),(14,y-3*d),(17,y-2*d),(13,y),(11,y+2*d),edge=shade); c.dot(light,(15,y-2*d))
        c.dot(ICE,(3,6),(4,16))
    elif tier>=3:
        for y,d in ((6,1),(16,-1)):
            c.poly(shade,(7,y),(12,y-3*d),(14,y-3*d),(12,y+d),(8,y+2*d),edge=INK)
            c.line(light,(9,y),(12,y-2*d))
        if tier==3: c.line(SILVER,(11,3),(5,10),(11,7))
        if tier==5:
            for px,py in ((10,5),(11,17)): c.oval(ICE,(px-1,py-2,px+2,py+1),shade)
            c.dot(PARCH,(15,4),(14,18))
        if tier==6:
            c.poly(shade,(7,7),(7,3),(3,0),(8,1),(11,4),edge=INK)
            c.poly(shade,(7,15),(11,18),(8,21),(4,22),(7,18),edge=INK)
            c.line(light,(6,1),(9,3)); c.dot(PARCH,(7,20))
    c.line(WALNUT,(5,9),(5,13),width=2); c.dot(BRASS,(5,10),(5,12))
    if not released:
        tip_x = nock_x + 22 - relaxed_x
        c.line(BRASS, nock, (tip_x-1,11))
        c.poly(light, (tip_x-4,9), (tip_x,11), (tip_x-4,13))


def guard(c,tier,colors):
    shade,metal,light=colors
    if tier==1:
        c.oval(INK,(2,4,16,18)); c.oval(IRON,(3,5,15,17)); c.oval(OAK,(4,6,14,16),WALNUT)
        for x in (6,9,12): c.line(WALNUT,(x,7),(x,15))
        c.line(SILVER,(4,8),(6,6),(9,5)); c.oval(BRASS,(7,9,11,13),INK); c.dot(GOLD,(9,10))
    elif tier in (4,5):
        if tier==4: shade,metal,light="#343a49","#68737d","#a6b1b0"
        c.poly(metal,(2,2),(6,1),(16,2),(17,4),(16,19),(13,21),(3,20),(2,16),edge=INK)
        c.poly(shade,(4,4),(8,3),(14,4),(14,17),(10,19),(5,17),edge=light)
        c.line(metal,(6,6),(6,15)); c.line(metal,(13,5),(13,15))
        c.poly(BRASS,(7,8),(10,5),(12,8),(12,12),(10,15),(8,12),edge=INK)
        c.line(GOLD,(8,8),(10,6),(11,8)); c.line(metal,(10,9),(10,12))
        c.line(BRASS,(4,16),(9,18),(14,17))
        for x in (4,15): c.dot(light,(x,5),(x,14)); c.dot(GOLD,(x,18))
    else:
        c.poly(metal,(3,4),(8,5),(11,2),(16,4),(17,10),(14,16),(9,21),(4,16),(2,10),edge=INK)
        c.poly(shade,(4,6),(10,7),(15,5),(14,12),(9,18),(5,13),edge=light)
        c.line(BRASS,(10,7),(9,16))
        if tier==6:
            for dx in (0,9):
                c.poly(shade,(3+dx,7),(2+dx,1),(5+dx,4),(7+dx,6),edge=INK)
                c.dot(light,(3+dx,3))
            for y in (7,12): c.line(ROSE,(5,y),(9,y+3),(14,y-1))
            c.dot(PARCH,(10,10))


def crosspiece(c,kind,tier,identity,colors):
    shade,metal,light=colors
    if kind=="crossbow":
        spread=[4,2,3,1,2,0][tier-1]
        c.line(SILVER,(12,spread),(6,9),(12,18-spread))
        c.poly(OAK,(1,11),(7,8),(17,8),(20,9),(19,11),(10,12),(6,15),(6,12),(1,14),edge=INK)
        c.line(INK,(12,spread),(16,6),(17,10),(15,14),(12,18-spread),width=3)
        c.line(metal,(12,spread),(16,6),(16,11),(12,18-spread),width=2)
        if tier in (2,3): c.oval(BRASS,(7,10,12,15),INK); c.dot(GOLD,(9,12))
        if tier>=4: c.poly(shade,(5,8),(8,4),(14,5),(13,8),edge=INK); c.line(light,(8,6),(12,6))
        c.line(light,(9,8),(21,8))
        return
    long=kind=="matchlock"
    end=23 if identity.endswith("carbine") else (28 if long else 18)
    mortar=identity.endswith("mortar")
    top=7 if long else (3 if mortar else 5)
    c.poly(OAK,(0,12),(5,9),(12,8),(end-2,9),(end-2,11),(11,12),(8,15),(6,14),(7,12),(1,15),edge=INK)
    c.line(BRASS,(2,12),(6,10),(10,10))
    c.box(metal,(7,top,end,10),INK); c.line(light,(10,top+1),(end-2,top+1))
    if long:
        c.box(shade,(end-2,top-1,end,10),INK); c.dot(light,(end-1,top))
        if tier<4: c.line(BRASS,(7,9),(9,6),(10,5))
        if tier==2: c.poly(shade,(6,9),(9,5),(11,4),(11,7),(10,9),edge=INK); c.dot(light,(10,6))
        if tier==6: c.poly(shade,(14,7),(16,3),(18,4),(20,1),(22,4),(23,7),edge=INK); c.line(ROSE,(17,5),(20,3))
        if tier==3 and not identity: c.line(BRASS,(12,8),(25,8)); c.poly(OAK,(1,11),(0,9),(5,9),(6,11))
        if tier>=4: c.line(BRASS,(9,8),(10,5),(15,5)); c.dot(light,(14,4))
        if tier>=5: c.poly(shade,(17,8),(20,4),(25,6),(26,8),edge=INK); c.line(light,(20,5),(23,6))
    else:
        if tier==2 or mortar: c.poly(metal,(11,top+2),(end-1,top-2),(end,top-1),(end,11),(13,10),edge=INK)
        if tier==3:
            c.oval(shade,(9,8,16,14),INK); c.line(BRASS,(11,12),(14,12))
        if tier==6:
            c.poly(shade,(6,9),(4,5),(6,2),(8,3),(9,7),edge=INK)
            c.line(ROSE,(6,3),(7,5))
        if tier==4 and not mortar: c.box(shade,(8,10,end,12),INK); c.line(light,(10,11),(end-2,11))
        if tier>=5: c.poly(shade,(10,7),(11,3),(14,5),(17,2),(18,7),(16,10),edge=INK); c.dot(GOLD,(16,5))
        c.line(light,(end-1,top),(end-1,top+2)); c.line(BRASS,(7,9),(8,6))


def blade(c,kind,tier,colors):
    shade,metal,light=colors
    if kind=="sword":
        length=[18,22,24,24,25,28][tier-1]
        deep=4 if tier in (2,5,6) else 2
        c.poly(metal,(7,10),(10,10-deep),(length-4,9-deep//2),(length,9),(length-4,11+deep//2),(10,11+deep),(7,12),edge=INK)
        c.line(light,(9,10),(12,10-deep+1),(length-4,9-deep//2+1),(length-1,9))
        c.line(shade,(11,11),(length-4,10)); c.line(BRASS,(6,7),(8,9),(8,12),(7,15),width=2)
    else:
        length=[17,22,25,24,26,28][tier-1] if kind=="blade" else [14,17,15,18,18,19][tier-1]
        hook=[7,5,6,5,3,2][tier-1] if kind=="blade" else (6 if tier>=3 else 9)
        c.poly(metal,(7,10),(length-7,9),(length-3,8),(length,hook),(length-1,10),(length-4,13),(12,14),(8,12),edge=INK)
        c.line(light,(9,11),(length-6,10),(length-2,8),(length-1,hook+1))
        if kind=="dagger" and tier>=3: c.poly(shade,(9,12),(14,12),(11,16),(11,13),edge=INK)
        c.line(BRASS,(7,8),(8,10),(8,12),(6,14))
    if tier>=4: c.dot(PARCH,(8,10)); c.line(BRASS,(3,11),(4,11))


def weighted(c,kind,tier,colors):
    shade,metal,light=colors
    if kind=="axe":
        r=3 if tier==1 else (5 if tier==2 else 7)
        c.poly(metal,(16,8),(20,8),(22,7-r),(25,8-r),(26,10),(24,13+r),(20,13+r),(17,13),(16,11),edge=INK)
        c.line(light,(20,12+r),(23,11+r),(25,10),(24,8-r))
        if tier==6:
            c.poly(shade,(18,7),(17,2),(15,1),(14,2),(15,6),(14,8),(11,7),(12,11),(17,12),edge=INK)
            c.line(light,(15,2),(16,5)); c.dot(ROSE,(20,10))
        if tier==2: c.poly(metal,(17,10),(15,5),(12,4),(11,7),(14,13),(17,12),edge=INK); c.line(light,(12,6),(14,9))
    elif kind=="spear":
        c.poly(metal,(18,10),(23,7),(29,9),(24,12),(18,12),edge=INK); c.line(light,(20,10),(27,9))
        if tier==2: c.poly(metal,(18,11),(21,12),(23,15),(21,17),(17,15),(16,12),edge=INK); c.dot(light,(20,15))
        if tier>=4: c.line(WINE,(18,11),(16,16),(11,17),width=2)
        if tier==6:
            c.poly(metal,(17,11),(19,5),(22,3),(21,7),(22,8),edge=INK)
            c.poly(metal,(19,11),(24,13),(22,16),(21,13),edge=INK); c.dot(GOLD,(20,7))
    elif kind=="mace" and tier in (1,4):
        c.poly(OAK if tier==1 else metal,(13,9),(18,6),(23,5),(25,8),(24,13),(17,15),(14,12),edge=INK)
        c.line(light,(16,9),(21,7),(23,7))
        if tier==4:
            c.box(metal,(18,4,24,15),INK); c.line(light,(19,5),(23,5))
            c.box(shade,(15,8,17,12),INK); c.line(BRASS,(22,6),(22,13))
        for x,y in ((16,7),(21,6),(22,13)): c.line(SILVER,(x,y),(x+1,y-2 if y<10 else y+2))
    else:
        fx,fy=(23,13) if kind=="flail" else (20,10)
        if kind=="flail":
            c.box((0,0,0,0),(13,7,29,13))
            for x,y in ((13,10),(15,11),(17,12),(19,12)): c.oval(SILVER,(x-1,y-1,x+1,y+1),MID)
            if tier==3:
                c.line(SILVER,(14,10),(16,6),(20,5)); c.oval(metal,(18,2,24,8),INK); c.dot(light,(20,4))
        r=3 if tier==1 else (6 if tier==6 else 5)
        c.poly(metal,(fx-r,fy),(fx-3,fy-2),(fx-3,fy-r),(fx,fy-3),(fx+3,fy-r),(fx+3,fy-2),(fx+r,fy),(fx+3,fy+2),(fx+2,fy+r),(fx,fy+3),(fx-2,fy+r),(fx-3,fy+2),edge=INK)
        c.line(light,(fx-2,fy),(fx-1,fy-2),(fx+1,fy-2))
