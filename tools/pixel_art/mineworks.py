"""Mine fittings on the same half-resolution brush as the tile atlas."""
from PIL import Image
from .canvas import Canvas, SPRITES, strip, save, gem, flame, plank, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, WINE, ROSE, ICE

if "." in __package__:
    from ..build_hunter_art import wooden_chest
else:
    from build_hunter_art import wooden_chest

CHESTS=("normal","special","high","locked_safe","locked_vault","puzzle_vault","boss_room")
EXITS=("lockpick_hatch","noisy_holdout","no_bag_hatch","abyss_altar","paid_cart","power_gate","power_switch")


def chest(kind,state):
    if kind=="normal":
        return wooden_chest(state)
    c=Canvas(16,16)
    main,trim,shine={
        "special":("#476468","#899a8d","#bcc8ab"),"high":("#7b5d4a",BRASS,GOLD),
        "locked_safe":("#464353","#777784","#b1ab9c"),"locked_vault":("#43585c","#7e9690","#abc0ad"),
        "puzzle_vault":("#52475f","#9684a3","#ccafc8"),"boss_room":("#593b48","#945362","#e5a18a")
    }[kind]
    tall=kind in ("locked_safe","high","locked_vault")
    y=2 if tall else 5
    c.box(INK,(1,y,14,15)); c.box(main,(2,y+1,13,13))
    c.line(trim,(2,y+1),(13,y+1),(13,13))
    c.line(INK,(1,14),(14,14)); c.dot(trim,(2,15),(13,15))
    if tall:
        c.box(INK,(3,4,12,12))
        if state==0:
            c.box(main,(4,5,11,11),trim)
            if kind=="locked_safe":
                c.oval(trim,(6,6,10,10),INK); c.dot(shine,(8,7)); c.line(shine,(4,9),(5,9))
            elif kind=="high":
                c.line(shine,(5,7),(7,5),(10,5)); gem(c,8,9,2,BRASS)
            else: c.line(shine,(5,6),(10,6),(10,10)); c.line(trim,(5,9),(7,9),(7,7))
        else:
            c.poly(main,(11,4),(15,2),(15,11),(11,13),edge=trim); c.line(shine,(12,5),(14,4))
            c.line(MID,(3,11),(10,11))
        c.dot(shine,(2,3),(13,3),(2,12))
    else:
        c.box(main,(1,9,14,14),INK); c.line(trim,(2,10),(13,10))
        if kind=="special":
            for x in (3,11): c.box(trim,(x,6,x+1,13))
        else:
            for x in (2,12):
                c.poly(trim,(x-1,13),(x,7),(x+1,5),(x+2,7),(x+1,13),edge=INK)
        if state==0:
            c.poly(main,(0,8),(2,5),(5,4),(11,4),(14,6),(15,9),(13,10),(2,10),edge=INK)
            c.line(shine,(2,7),(4,5),(10,5))
            if kind=="special": c.box(trim,(6,7,9,10),INK); c.dot(shine,(7,8))
            else: gem(c,8,8,3,trim,shine)
        else:
            c.poly(main,(1,7),(2,2),(12,1),(14,3),(14,7),(11,8),(2,8),edge=trim)
            c.box(INK,(2,7,13,10)); c.line(trim,(2,10),(13,10))
        if kind=="boss_room": c.line(shine,(1,7),(0,4),(0,2)); c.line(shine,(14,6),(15,3),(15,1))
    if state==1:
        c.dot(GOLD,(5,9),(6,9),(9,8)); c.dot(ICE,(7,8))
    return c.im


def exit_frame(kind,stage):
    c=Canvas(24,32); lit=[BRASS,GOLD,"#c7ede1"][stage]
    if kind == "paid_cart":
        c.line(SILVER,(0,30),(23,30)); c.line(WALNUT,(1,31),(22,31))
        shift = stage
        for x in (6,16):
            c.oval(MID,(x+shift-3,23,x+shift+2,29),INK)
            c.dot(lit,(x+shift,26))
        c.poly("#606373",(1+shift,14),(19+shift,14),(17+shift,24),(5+shift,24),edge=INK)
        c.line(SILVER,(2+shift,15),(18+shift,15))
        c.line(BRASS,(4+shift,18),(18+shift,18)); c.line(IRON,(6+shift,22),(15+shift,22))
        c.box(BRASS,(12+shift,10,16+shift,15),INK); c.dot(lit,(14+shift,12))
        c.line(OAK,(1,13),(1,5),width=2); c.box(lit,(0,3,3,6),INK)
        return c.im
    if kind == "power_switch":
        c.box(MID,(6,11,17,27),INK); c.box(BRASS,(7,13,16,24),WALNUT)
        c.oval(INK,(9,18,14,22)); end=(17,14) if stage else (6,7)
        c.line(SILVER,(12,20),end,width=2); c.oval(WINE,(end[0]-2,end[1]-2,end[0]+2,end[1]+1),INK)
        c.box(ICE if stage else BRASS,(9,24,13,25)); c.line(IRON,(8,27),(8,30),(3,30))
        return c.im
    if kind == "power_gate":
        c.box(MID,(2,5,21,31),INK); c.box(INK,(5,9,18,29))
        for x in (6,10,14,18):
            c.box(IRON,(x,9,x+1,27-stage*7),INK)
        c.box(WALNUT,(1,5,22,9),BRASS); c.dot(lit,(4,7),(19,7))
        c.line(ICE,(9,7),(12,6),(11,8),(14,7))
        return c.im
    if kind=="abyss_altar":
        c.poly(MID,(1,29),(5,26),(18,26),(22,30),(22,31),(1,31),edge=INK)
        for x,s in [(4,1),(19,-1)]:
            c.poly("#534555",(x-2,26),(x+s,21),(x,14),(x-2*s,8),(x+2*s,4),(x+4*s,3),(x+s,9),(x+3*s,17),(x+2*s,25),edge=INK)
            c.line("#9c8093",(x,23),(x+s,18),(x,14))
        if stage:
            c.oval("#4e465e",(7,8,17,25),ICE if stage==2 else "#917a94")
        gem(c,12,17-stage,4+stage,"#857993",lit); c.line(BRASS,(6,28),(18,28))
        return c.im
    if kind=="no_bag_hatch":
        c.poly(MID,(1,29),(5,24),(17,23),(22,28),(21,31),(1,31),edge=INK)
        c.poly(INK,(5,28),(8,25),(16,25),(18,28))
        for y in (22,25,28): c.line(BRASS,(9,y),(14,y))
        c.line(IRON,(8,19),(8,28),width=2); c.line(SILVER,(15,18),(15,27),width=2)
        c.line(WALNUT,(4,24),(4,10),width=3); c.box(lit,(2,8,6,12),INK); c.dot(PARCH,(4,10))
        if stage: c.line(ICE,(10,19),(12,17),(14,19))
        return c.im
    wide=kind=="noisy_holdout"
    for x in (2,20):
        c.box(IRON if wide else WALNUT,(x,5,x+2,30),INK)
        c.line(SILVER if wide else OAK,(x+1,6),(x+1,28))
    c.poly(MID if wide else OAK,(0,6),(2,3),(20,2),(23,4),(23,7),(0,8),edge=INK)
    c.line(BRASS,(2,5),(19,4)); c.oval(IRON,(9,0,15,6),INK); c.dot(lit,(12,3))
    c.line(SILVER,(11,6),(11,10)); c.line(IRON,(13,6),(13,10))
    bottom=29-stage; top=10-stage
    c.box(INK,(4,top,19,bottom)); c.box(MID,(5,top+1,18,bottom-2))
    if wide:
        for x in (6,10,14,17): c.line(IRON,(x,top+2),(x,bottom-3))
        c.line(BRASS,(5,18-stage),(17,16-stage))
    else:
        for y in range(top+3,bottom-2,4): plank(c,5,y,12,3)
        if stage<2: c.line(IRON,(5,24-stage),(17,14-stage),width=2); c.box(lit,(10,18,13,21),INK)
        else: c.box(INK,(8,top+3,15,bottom-3))
    c.box(IRON,(3,bottom-1,20,bottom),INK)
    c.box(INK,(17,7,21,12)); c.box(lit,(18,8,20,10)); c.dot(PARCH,(18,8))
    return c.im


def pillar(i,state):
    c=Canvas(12,16); a=[BRASS,WINE,"#776781"][i]; hi=[GOLD,ROSE,"#c5b3d6"][i] if state else "#aaa3a0"
    c.poly(MID,(1,15),(2,13),(3,12),(3,6),(2,5),(3,2),(6,0),(9,2),(10,5),(8,7),(8,12),(10,14),(10,15),edge=INK)
    c.line(IRON,(4,8),(4,12)); c.line(a,(3,13),(8,13))
    if i==0: c.oval(hi,(4,3,8,7)); c.oval(MID,(6,2,9,5))
    elif i==1: c.poly(hi,(6,2),(8,5),(7,7),(5,7),(4,5))
    else: c.line(hi,(4,5),(8,5)); c.line(hi,(6,3),(6,7)); c.dot(hi,(8,3))
    if state: c.dot(ICE,(2,6),(9,8),(6,11))
    return c.im


def gate(i):
    c=Canvas(8,24); accent=[BRASS,WINE,"#8a759a","#657e89"][i]
    c.box(MID,(0,0,7,23),INK)
    for x in (1,3,6): c.line(IRON,(x,1),(x,22))
    for y in (1,9,17,22): c.line(INK,(0,y),(7,y)); c.dot(SILVER,(1,y),(6,y))
    c.box(accent,(2,10,6,15),INK); c.dot(GOLD,(4,12)); c.dot(INK,(4,13))
    return c.im


def device(kind,active):
    c=Canvas(16,16)
    if kind=="barrel":
        c.oval(OAK,(2,1,13,15),INK); c.box(OAK,(2,4,13,12),INK)
        for x in (4,7,11): c.line(WALNUT,(x,3),(x,13))
        for y in (4,11): c.line(IRON,(2,y),(13,y),width=2)
        c.line(ROSE,(6,7),(9,9)); c.line(ROSE,(9,7),(6,9))
    else:
        c.poly(MID,(1,15),(3,12),(6,11),(9,11),(13,13),(14,15),edge=INK)
        if kind=="fungal_core":
            for x,y in [(4,9),(8,5),(12,10)]:
                c.line(BRASS,(x,y),(x,13)); c.poly("#587e77",(x-3,y),(x-2,y-2),(x,y-4),(x+2,y-2),(x+3,y),edge=INK); c.dot(ICE,(x-1,y-2))
        elif kind=="shadow_totem":
            c.poly(WINE,(5,12),(2,6),(1,1),(4,3),(7,7),(9,7),(12,2),(14,1),(13,7),(10,11),(10,13),edge=INK)
            gem(c,8,9,3,ROSE,PARCH)
        else:
            color=ICE if active else "#a58bad"
            gem(c,8,6,5,color,PARCH)
            c.line(BRASS,(3,7),(5,10),(8,12),(11,10),(13,7))
    return c.im


def cave_details(zone):
    frames=[]
    for n in range(3):
        c=Canvas(20,13)
        if zone==0:
            for x in (3,8,12): c.line("#493a3c",(x,12),(x+n+3,8+n)); c.dot("#6b5048",(x+2,10))
        elif zone==1:
            for x,y in [(4,8),(8+n,5),(14,9)]:
                c.line("#485457",(x,y),(x,12)); c.poly("#486365",(x-3,y),(x-2,y-2),(x,y-3),(x+3,y),edge="#323943"); c.dot("#79938a",(x-1,y-2))
        else:
            for x,y in ((3,7),(9,3+n),(14,6)):
                c.poly("#514253",(x-1,12),(x,y),(x+2,y-2),(x+3,10),(x+2,12),edge="#302d3d"); c.dot("#765664",(x+1,y))
        frames.append(c.im)
    return strip(frames)


def build_survey_marks():
    # Draw at the actual map size. Each silhouette must survive over stone or fog.
    hatch, cart, vent, gate, altar, switch, closed, opened = frames = [Canvas(11, 11) for _ in range(8)]
    hatch.poly("#a7dac1", (1,9),(1,4),(4,1),(7,1),(9,3),(9,9), edge=INK)
    hatch.box(INK,(4,4,7,9)); hatch.line("#d5f1d8",(2,8),(2,4),(4,2),(7,2))
    hatch.line("#8fae97",(1,9),(9,9))
    cart.poly(BRASS,(0,2),(10,2),(8,7),(3,7), edge=INK)
    cart.line(GOLD,(1,3),(9,3)); cart.dot(PARCH,(3,8),(7,8)); cart.line(INK,(1,9),(9,9))
    vent.box("#4f6474",(1,1,9,9),INK)
    for x in (3,6):
        vent.line("#c1dcde",(x,3),(x+1,3)); vent.line("#c1dcde",(x,5),(x+1,5)); vent.line("#c1dcde",(x,7),(x+1,7))
    gate.poly("#8ce9e4",(5,0),(9,0),(7,4),(10,4),(3,10),(4,6),(1,6), edge=INK)
    gate.line("#d4fff0",(6,2),(4,5),(7,5),(4,8))
    altar.poly("#af82ca",(5,0),(9,4),(5,8),(1,4), edge=INK)
    altar.line("#efd4ef",(3,4),(5,2),(6,3)); altar.box("#ad98be",(1,8,9,9),INK)
    switch.box(BRASS,(1,6,9,9),INK); switch.line(INK,(4,7),(8,2),width=3)
    switch.line(PARCH,(4,7),(8,2)); switch.box(ROSE,(6,0,9,3),INK)
    closed.box(BRASS,(2,4,8,8),INK); closed.line(GOLD,(3,5),(7,5)); closed.dot(PARCH,(5,6))
    opened.poly(BRASS,(2,5),(3,2),(8,2),(7,5),edge=INK)
    opened.line(PARCH,(4,3),(7,3)); opened.box("#977956",(2,6,8,8),INK); opened.dot(GOLD,(5,7))
    strip([frame.im for frame in frames]).save(SPRITES / "ui" / "mine_survey_marks.png")


def build():
    build_survey_marks()
    atlas=Image.new("RGBA",(16*len(CHESTS),48))
    for y in range(3): atlas.paste(strip([chest(k,y) for k in CHESTS]),(0,16*y))
    save(atlas,"furniture/mine_containers.png")
    for k in EXITS: save(strip([exit_frame(k,i) for i in range(3)]),f"furniture/exit_{k}.png")
    signs=Image.new("RGBA",(36,32))
    for y in range(2): signs.paste(strip([pillar(i,y) for i in range(3)]),(0,y*16))
    save(signs,"furniture/rune_posts.png")
    save(strip([gate(i) for i in range(4)]),"furniture/vault_gates.png")
    for k in ("barrel","fungal_core","crystal_target","shadow_totem"):
        save(strip([device(k,False),device(k,True)]),f"furniture/mechanism_{k}.png")
    for zone in range(3): save(cave_details(zone),f"furniture/mine_details_{zone}.png")
