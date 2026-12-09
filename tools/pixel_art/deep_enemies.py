"""Right-facing actors. Boots share the last row; the shield port and casting hands face right."""
from .canvas import INK

REST, WALK_A, WALK_B, WALK_C, PREPARE, STRIKE, HURT, CHANNEL, COIL, LOCK, FOLLOW, SETTLE = range(12)


def limb(c, joint, bend, end, mid, light, width):
    c.line(INK, joint, bend, end, width=width)
    c.line(mid, joint, bend, end, width=width-2)
    c.line(light, bend, end)


def knife(c, grip, tip):
    x,y=grip
    tx,ty=tip
    middle=((x+tx)//2, (y+ty)//2)
    c.poly("#a999bb", grip, (middle[0],middle[1]-1), tip, (middle[0]+1,middle[1]+2), edge="#625773")
    c.line("#f1e8dc", (x+1,y-1), tip)
    c.line("#bb8e88", (x-1,y-1),(x+1,y+1))


def assassin(c, f):
    floor=c.h-1
    hiding=f==CHANNEL
    throwing=f in (PREPARE,COIL,LOCK)
    out=f in (STRIKE,FOLLOW)
    x=15 + (2 if out else -2 if throwing else 0)
    y=12 + (4 if hiding else 2 if throwing or f==HURT else int(f in (WALK_A,WALK_C)))
    far=(x-8 if out or hiding else x-4, floor-1)
    lead=(x+8 if out else x+5+(f==WALK_B)*2, floor-1)
    limb(c,(x-2,y+4),(x-6,y+7),far,"#434250","#737187",4)
    limb(c,(x+2,y+4),(x+5,y+6),lead,"#514c64","#ae9da9",4)
    for bx,by in [far,lead]: c.line("#867780",(bx-1,by+1),(bx+2,by+1))
    # The torn scarf changes the outside contour. Blink folds it into a low, closed wedge.
    tail=1 if hiding or out else x-9
    hem=y+5 if hiding else y+8
    c.poly("#45384f",(x-2,y-5),(x+2,y),(x+3,y+5),(x-2,hem),
           (x-5,hem-1),(tail,hem),(tail+4,hem-4),(tail+1,hem-4),edge=INK)
    c.poly("#715675",(x-3,y-3),(x-1,y-1),(x-6,hem-3),(tail+2,hem-1),(tail+6,hem-5))
    c.line("#aa84ad",(tail+3,hem-1),(x-5,hem-4),(x-2,y))
    c.poly("#59455e",(x-3,y-2),(x+2,y-4),(x+5,y-1),(x+3,y+5),(x-3,y+5),edge=INK)
    c.line("#bd968e",(x-3,y+4),(x+3,y+2))
    head=x+2 if hiding or out else x
    c.poly("#55435c",(head-5,y-4),(head-3,y-8),(head+1,y-10),(head+4,y-7),
           (head+6,y-4),(head+3,y-2),(head-2,y-1),edge=INK)
    c.line("#b397b2",(head-3,y-7),(head+1,y-9),(head+4,y-6))
    c.poly("#282434",(head,y-6),(head+5,y-5),(head+3,y-2),(head,y-3))
    c.line("#ecb4bb",(head+2,y-5),(head+4,y-5))
    if hiding:
        grip=(x+2,y+3); tip=(x-8,y+6)
        c.line("#9882a5",(head-2,y-2),(head-7,y+1),(tail,y+1),width=2)
    elif throwing:
        grip=(x-3,y-4 if f==PREPARE else y-6)
        tip=(max(0,x-12),max(0,grip[1]-(2 if f==LOCK else 5)))
    elif out:
        grip=(x+(10 if f==STRIKE else 8),y+1)
        tip=(c.w-2,y+(0 if f==STRIKE else 3))
    else:
        grip=(x+5,y+2); tip=(x+8,y-5)
    limb(c,(x+1,y-2),(x+3,y+2) if not throwing else (x-6,y-1),grip,"#685369","#c0a9bc",4)
    # On release the thrown knife is a real projectile. The off-hand stays armed.
    if not out: knife(c,grip,tip)
    else: c.line("#c2a79e",grip,(grip[0]+2,grip[1]))
    knife(c,(x-2,y+5),(x-7,y+(8 if hiding else 10)))


def shieldbearer(c, f):
    floor=c.h-1
    brace=f in (PREPARE, COIL, LOCK)
    recoil=f in (STRIKE, FOLLOW)
    x=15-(2 if recoil else 0)
    y=14+(2 if brace else int(f in (WALK_A,HURT)))
    for s in (-1,1):
        toe=(x+s*(7 if brace or recoil else 4+(f==WALK_B)*2),floor-1)
        limb(c,(x+s*2,y+4),(x+s*5,y+6),toe,"#495162","#8898a0",5)
        c.box("#707985",(toe[0]-2,floor-2,toe[0]+2,floor),INK)
    c.poly("#59606d",(x-6,y-5),(x-2,y-7),(x+3,y-6),(x+6,y-3),(x+4,y+4),
           (x+2,y+7),(x-3,y+6),(x-6,y+2),edge=INK)
    c.poly("#87949d",(x-6,y-4),(x-4,y-6),(x,y-6),(x-2,y-2),(x-6,y))
    c.line("#c4b185",(x-4,y+2),(x+1,y+4),(x+4,y+2))
    c.poly("#556174",(x-4,y-7),(x-4,y-10),(x-1,y-13),(x+3,y-12),(x+5,y-8),
           (x+3,y-5),(x,y-4),edge=INK)
    c.line("#acb8b7",(x-3,y-10),(x,y-12),(x+2,y-11))
    c.line("#edc990",(x,y-8),(x+4,y-9))
    # Riveted black-iron mantlet. Upright and planted for a shot; carried on a slope at rest.
    sx=23-(2 if recoil else 0)
    top=4 if brace else 7+int(f==HURT)
    base=floor if brace else floor-3
    rake=0 if brace else 3
    c.poly("#4d5969",(sx-5,top+3),(sx-1,top),(sx+4,top+1),(sx+6,top+3),
           (sx+5-rake,base-3),(sx-rake,base),(sx-5-rake,base-3),edge=INK)
    c.poly("#747f8d",(sx-4,top+4),(sx-1,top+1),(sx+1,top+2),(sx-rake-1,base-2),
           (sx-rake-4,base-4))
    c.line("#c2b684",(sx-4,top+4),(sx-1,top+1),(sx+4,top+2))
    c.line("#929a9d",(sx+4,top+4),(sx+4-rake,base-4),(sx-rake,base-1))
    for yy in (top+5,base-4):
        c.dot("#e2ca93",(sx-3,yy),(sx+3-rake,yy))
    cy=14
    gap={PREPARE:1,COIL:2,LOCK:3,STRIKE:3,FOLLOW:2}.get(f,0)
    c.box("#363643",(sx-2,cy-3,sx+5,cy+3),INK)
    if gap:
        c.box("#996647",(sx-1,cy-gap,sx+4,cy+gap))
        c.box("#f4c277",(sx,cy-gap+1,sx+4,cy+gap-1))
        c.line("#fff0bd",(sx+1,cy),(sx+5+(f==LOCK),cy))
    else:
        c.line("#ac916e",(sx-1,cy-1),(sx+4,cy-1),width=2)
    c.line("#9ba9ac",(sx-2,cy-3),(sx+3,cy-3))


def warlock(c, f):
    w,h=c.w,c.h
    opening=f in (PREPARE, COIL, LOCK)
    release=f in (STRIKE, FOLLOW)
    x=w//2-2
    y=14-int(opening)+(f in (WALK_A,WALK_C,HURT))
    # An asymmetric split robe hangs free of the ground even in the open-book pose.
    c.poly("#70374f",(x-4,y-4),(x+2,y-5),(x+5,y-2),(x+3,y+5),(x+5,h-4),
           (x+1,h-6),(x-2,h-2),(x-4,h-8),(x-9,h-4),(x-6,y+3),edge=INK)
    c.poly("#a45168",(x-3,y-3),(x,y-1),(x-2,y+6),(x-7,h-6),(x-4,y+4))
    c.line("#d0918d",(x-4,y+1),(x-2,y+4),(x+1,y+2))
    c.line("#cc8b81",(x,y+5),(x-1,h-7))
    c.poly("#7f405b",(x-4,y-9),(x-1,y-12),(x+3,y-10),(x+5,y-7),(x+3,y-4),(x-2,y-4),edge=INK)
    c.line("#cc8392",(x-3,y-9),(x-1,y-11),(x+3,y-9))
    c.poly("#332938",(x-1,y-8),(x+4,y-8),(x+3,y-5),(x,y-5))
    c.dot("#ffd69d",(x+1,y-7),(x+3,y-7))
    spine=(x+5,y+(2 if opening else 0 if release else 4))
    if opening or release:
        half={PREPARE:6,COIL:8,LOCK:10,STRIKE:10,FOLLOW:7}[f]
        wing=-4 if f==PREPARE else (-3 if f==LOCK else -2)
        for side in (-1,1):
            wrist=(spine[0]+side*(half-1),spine[1]+wing)
            limb(c,(x+side*3,y-2),(x+side*7,y),wrist,"#934b62","#dfa5a1",4)
            bx,by=spine
            c.poly("#6f354b",(bx,by-1),(wrist[0],by+wing-2),(wrist[0]+side,by+wing+2),(bx,by+3),edge=INK)
            c.poly("#f1d6a0",(bx,by),(wrist[0],by+wing-2),(wrist[0],by+wing),(bx,by+2))
            c.line("#b27b69",(bx+side*2,by),(wrist[0]-side,by+wing))
        c.dot("#fff0cc",spine)
    else:
        bx,by=spine
        c.poly("#ac695e",(bx-4,by-3),(bx+2,by-4),(bx+4,by+1),(bx-1,by+3),edge=INK)
        c.line("#e3c693",(bx-3,by-2),(bx+2,by-3),(bx+3,by-1))
