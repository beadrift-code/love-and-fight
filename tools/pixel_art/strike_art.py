"""Registered combat keys for held charges, finishing strokes and confirmed contacts."""
import math
from PIL import Image, ImageDraw

from .combat_motion import BRONZE, FIRE, GARNET, MINT, STEEL, STONE, export, glint, polar, ribbon

SILK = ("#554868", "#84769e", "#c4b4dd", "#f4e7f6")
SPORE = ("#34544b", "#60967b", "#add589", "#ecf6b6")
OATH = ("#645375", "#a68eb7", "#e4b86c", "#fff0bb")


def sheet(name, cell, keys, rows):
    page = Image.new("RGBA", (cell * keys, cell * len(rows)))
    for row, paint in enumerate(rows):
        for key in range(keys):
            tile = Image.new("RGBA", (cell, cell))
            paint(ImageDraw.Draw(tile), key)
            page.paste(tile, (cell * key, cell * row))
    export(name, page)


def pt(x, y, radius, angle):
    return round(x + radius * math.cos(angle)), round(y + radius * math.sin(angle))


def chip(d, x, y, side, palette, size=2):
    d.polygon([(x-size,y),(x,y-size),(x+size,y-1),(x+side,y+size)], fill=palette[1])
    d.line([(x-size,y),(x,y-size),(x+1,y-size)], fill=palette[2])


def cut(d, f, rose=False):
    c = GARNET if rose else MINT
    # The blade bites in one frame. The cut then parts into two offset pieces.
    extent = (5,14,19,17,12,7)[f]
    gap = (0,0,1,2,4,7)[f]
    for side in (-1,1):
        x,y = 24+side*gap,24-side*gap
        end = (x+side*extent, y-side*(extent//2))
        d.polygon([(x,y+side*2),end,(x+side*(extent//2),y-side*(extent//3)),(x,y-side)],fill=c[1])
        d.line([(x,y),end],fill=c[3 if f < 3 else 2])
    if rose:
        for i in range(4):
            a = i*math.pi/2-0.35+f*0.12
            x,y = pt(24,24,3+f*3+i%2,a)
            d.polygon([(x-2,y),(x-1,y-3),(x+2,y-2),(x+1,y)],fill=c[2 if f < 4 else 1])
    elif 0 < f < 5:
        for i in range(3):
            x,y = pt(24,24,6+f*2+i, -1.20+i*0.87)
            d.point((x,y),fill=c[2])
    if f < 2: glint(d,24,24,3-f,c[3])


def fangs(d, f):
    for side in (-1,1):
        x = 25+(f if side > 0 else -f)
        y = 24+side*(1+f)
        length = (6,13,17,14,9,5)[f]
        d.polygon([(x-length,y+side*3),(x-3,y-1),(x+3,y),(x-4,y+side*2)],fill=SILK[1])
        d.line((x-length+2,y+side*2,x+2,y),fill=SILK[3 if f < 3 else 2])
    if f < 3: d.line((27,20-f,31+f,18-f),fill=GARNET[2])


def pierce(d, f, palette=MINT, fletched=False):
    # Hoops read edge-on at the entry wound while the point exits along the actual velocity.
    for i in range(2):
        x = 21+f+i*5
        h = (3,7,10,9,7,4)[f] - i
        d.arc((x-3,24-h,x+3,24+h),65,284,fill=palette[2-i] if f > 2 else palette[3-i])
    nose = min(46, 29+f*4)
    if f < 5:
        d.polygon([(22+f,24),(nose-3,22),(nose,24),(nose-4,25)],fill=palette[2])
        d.line((26+f,24,nose,24),fill=palette[3])
    if fletched:
        for side in (-1,1):
            x,y = 19-f*2,24+side*(2+f)
            d.line([(x-3,y+side*2),(x,y),(x+3,y)],fill=palette[2])


def cleave(d, f):
    # Split wedge. The two faces kick apart across the blade instead of tracing a second swing.
    for side in (-1,1):
        x,y = 24+side*(1+f*2),24-side*(1+f)
        span = (4,8,10,8,5,3)[f]
        pts = [(x-3,y+span),(x,y+1),(x-1,y-2),(x+4,y-span)]
        d.line(pts,fill=FIRE[1],width=3 if f < 4 else 1)
        d.line(pts[1:],fill=FIRE[3 if f < 3 else 2])
        if f < 5: chip(d,x+side*3,y+side*(4+f),side,BRONZE)
    if f < 2: glint(d,24,24,3,FIRE[3])


def bell(d, f, shield=False):
    c = STEEL if shield else BRONZE
    # The first key is a blunt core, followed by two broken compression rings.
    r = (3,7,12,15,17,19)[f]
    for j in range(2):
        rr = max(1,r-4*j)
        for a in (10,144,236):
            d.arc((24-rr,24-rr,24+rr,24+rr),a,a+(58 if shield else 76),
                  fill=c[3-j if f < 3 else 2-j],width=2 if f in (1,2) and j==0 else 1)
    if f < 2: d.polygon([(19,23),(24,19),(29,23),(26,27),(22,28)],fill=c[3])
    for i in range(5):
        if f < 5 or i%2:
            a = -1.12+i*0.58
            x,y = pt(24,24,r+i%2,a)
            if shield: d.line([(x-2,y),(x+1,y-1)],fill=c[2])
            else: chip(d,x,y,1,BRONZE,1 if f > 3 else 2)


def links(d, f):
    bell(d,f,True)
    for i in range(3):
        x,y=pt(24,24,4+f*3,2.1+i*0.78)
        d.line([(x-2,y),(x-1,y-2),(x+2,y-1),(x+1,y+1),(x-2,y)],fill=BRONZE[3 if f < 3 else 1])


def web(d, f):
    radius=(4,8,12,14,16,18)[f]
    for i in range(6):
        a = i*math.tau/6+0.21
        inner = pt(24,24,radius*.48,a)
        outer = pt(24,24,radius,a)
        end = pt(24,24,radius*.48,a+math.tau/6)
        if f < 4:
            d.line([outer,inner,pt(24,24,radius*.34,a+.52),end],fill=SILK[2])
        else: d.line([outer,pt(24,24,radius-3,a+0.09)],fill=SILK[1])
        d.point(outer,fill=SILK[3 if f < 4 else 2])


def bloom(d, f, husk=False):
    radius=(3,7,10,13,16,18)[f]
    for i in range(6):
        a = i*math.tau/6-0.22
        x,y = pt(24,24,radius,a)
        if husk:
            inner = pt(24,24,radius-3,a)
            tip = pt(24,24,radius+2,a+0.15)
            far = pt(24,24,radius,a+0.48)
            d.polygon([inner,tip,far],fill=SPORE[1]); d.line([tip,far],fill=SPORE[3 if f < 3 else 2])
        else:
            y-=f
            d.ellipse((x-2,y-1,x+2,y+1),fill=SPORE[1])
            d.line((x-1,y-2,x+1,y-2),fill=SPORE[3 if f < 4 else 2])
        if 1 <= f < 5: d.point(pt(24,22,radius+4,a+.32),fill=SPORE[2])
    if f < 3: glint(d,24,24,3-f,SPORE[3])


def oath(d, f, lightning=False):
    if lightning:
        c = OATH
        span = (6,12,16,15,11,6)[f]
        for side in (-1,1):
            x,y = 24+side*f,24+side
            line = [(x,y),(x+side*5,y-3),(x+side*3,y+2),(x+side*span,y-4)]
            d.line(line,fill=c[1],width=3 if f < 3 else 1)
            d.line(line,fill=c[3 if f < 3 else 2])
        if f < 3: glint(d,24,24,4-f,c[3])
    else:
        pierce(d,f,OATH)
        for side in (-1,1):
            x,y=26+f,24+side*(3+f*2)
            d.line([(x-3,y),(x,y-side*2),(x+3,y)],fill=OATH[1 if f > 3 else 2])


def focus(d, f, family):
    # Five native keys. A closed shape marks full charge and stays steady while held.
    c = (GARNET,MINT,BRONZE,STEEL,OATH)[family]
    gap = (10,8,6,4,3)[f]
    if family == 0:
        for i in range(3):
            a = i*math.tau/3+f*.37
            x,y = pt(12,12,gap,a)
            d.line([(x-2,y+1),(x,y-1),(x+2,y)],fill=c[2])
    elif family == 1:
        for side in (-1,1):
            x=12+side*gap
            d.line([(x-side*2,9),(x+side,12),(x-side*2,15)],fill=c[2])
    elif family == 2:
        for i in range(4):
            x,y=pt(12,12,gap,i*math.pi/2+.79)
            chip(d,x,y,1,c)
    elif family == 3:
        for side in (-1,1):
            d.line([(12-gap,12+side*4),(12-gap+3,12+side*2),(12-gap,12)],fill=c[2])
            d.point((12+gap,12+side*2),fill=c[2])
    else:
        for i in range(4):
            x,y=pt(12,12,gap,i*math.pi/2)
            d.line([(x-1,y),(x+1,y)],fill=c[2])
    if f == 4: glint(d,12,12,2,c[3])


def finish(d, f, family):
    # First key crosses the aim line. Peaks occur while the damaging phase is still active.
    a=(0.04,.40,.78,1.05,1.25,1.33)[f]
    span=(1.48,1.70,1.62,1.20,.70,.28)[f]
    if family in (0,1,4):
        c=(MINT,GARNET,FIRE)[{0:0,1:1,4:2}[family]]
        ribbon(d,26,a-span,a,(6,8,7,5,3,1)[f],c[1])
        ribbon(d,27,a-span*.78,a,3 if f < 4 else 1,c[3 if f < 3 else 2])
        for i in range(3):
            ang=a-span*(i+1)/4
            if family == 4: d.polygon([polar(25,ang),polar(26,ang+.12),polar(15+i,ang-.18)],fill=c[2])
            elif family == 1: d.polygon([polar(22,ang),polar(16,ang-.15),polar(19,ang+.11)],fill=c[2])
            else: ribbon(d,18+i,ang-.29,ang+.18,2,c[2])
    elif family in (2,6):
        for i in range(3 if family==2 else 1):
            ang=i*math.tau/3+f*.72
            c=SILK if family==2 else BRONZE
            ribbon(d,25,ang-1.63+f*.10,ang,4-f*.5,c[1])
            ribbon(d,26,ang-.65,ang+.12,2,c[3 if f<3 else 2])
            if family==2: d.polygon([polar(25,ang-.3),polar(26,ang+.2),polar(19,ang-.05)],fill=c[2])
            else:
                for n in range(3):
                    x,y=polar(24,ang-.28*n)
                    d.ellipse((x-2,y-1,x+2,y+1),outline=c[2])
    elif family==3:
        tip=(55,58,58,57,55,52)[f]
        d.polygon([(34+f*3,32),(tip-7,28),(tip,32),(tip-7,35)],fill=MINT[1])
        d.line([(37+f*2,32),(tip,32)],fill=MINT[3 if f<3 else 2])
        for n in range(2):
            x=39+n*7+f
            d.arc((x-2,26+n,x+2,38-n),70,282,fill=MINT[2])
    else:
        c=BRONZE if family==5 else STEEL
        nose=47+min(f*2,10)
        for n in range(2):
            h=8+f-n*3
            x=nose-n*6
            d.line([(x-5,32-h),(x,29),(x,35),(x-5,32+h)],fill=c[3-n if f<3 else 2-n],width=2 if f<3 else 1)
        if family==5 and f<5:
            for n in range(3): chip(d,nose-7+n*3,23-n-f,1,BRONZE)


def rose_break(d, f):
    for i in range(4):
        angle = i*math.pi/2-.40
        base = pt(24,24,2+f*2,angle)
        tip = pt(24,24,(6,12,18,20,20,19)[f],angle)
        petal = pt(24,24,5+f*2,angle+.46)
        d.polygon([base,petal,tip],fill=GARNET[1])
        d.line([petal,tip],fill=GARNET[3 if f<3 else 2])
        if f > 0:
            x,y=pt(24,24,5+f*3,angle-.4)
            d.polygon([(x-2,y),(x,y-2),(x+2,y-1),(x+1,y+1)],fill=GARNET[2])
    if f<2: glint(d,24,24,3,GARNET[3])


def release(d, f, row):
    if row in (1,2):
        c = GARNET if row == 1 else SILK
        # Long, narrow keys for the draw. The tip separates before the petals drift away.
        p=(37,48,58,60,59,54)[f]
        tail=(26,24,23,34,43,49)[f]
        tilt=1 if row==1 else -1
        d.polygon([(tail,33),(p-6,29+tilt),(p,30+tilt),(p-10,33),(tail,34)],fill=c[1])
        d.line([(tail+2,32),(p,30+tilt)],fill=c[3 if f<4 else 2])
        for i in range(3):
            x,y=30+7*i+f,30-i*2-f
            if row==1:
                d.polygon([(x-2,y),(x-1,y-2),(x+2,y-2),(x+1,y)],fill=c[2 if f<4 else 1])
            else:
                d.polygon([(x-4,y+2),(x+3,y-1),(x,y+2)],fill=c[2])
    elif row==3:
        finish(d,f,3)
        for i in range(3):
            x=30-f+i*7
            d.arc((x-2,25+i,x+2,38-i),70,270,fill=MINT[2 if f<4 else 1])
    elif row==4:
        finish(d,f,4)
        for n in range(3):
            x,y=polar(21+n*2,-.9+n*.3+f*.17)
            chip(d,x,y,1,FIRE,2)
    elif row==5:
        lift=(6,12,15,11,6,2)[f]
        for side in (-1,1):
            for i in range(3):
                x=32+side*(3+f*3+i*2)
                y=32-lift*(3-i)//3
                chip(d,x,y,side,BRONZE,2+(i%2))
                d.line([(x,y+2),(x-side,y+4)],fill=BRONZE[1])
        for i in range(2):
            wide=5+f*4+i*2
            d.arc((32-wide,29+i*2,32+wide,35+i*2),5,175,fill=BRONZE[3-i] if f<4 else BRONZE[1])


def matter(d, f, kind):
    # A single object at actual cave scale. Its moving highlights survive the lightmap.
    if kind == 0:  # Silk wound around an empty shuttle, with a loose trailing strand.
        b = f % 3
        d.line([(1,8+b),(4,12-b),(7,10)],fill=SILK[1])
        d.polygon([(5,10),(8,7-b),(13,6),(17,9),(14,13+b),(9,14)],fill=SILK[0])
        d.line([(5,10),(9,8-b),(15,8),(12,12+b),(7,11),(10,8)],fill=SILK[2])
        d.line([(9,8-b),(13,6),(16,8)],fill=SILK[3])
    elif kind == 1:  # A pulsing cap with visible gills and detached pollen.
        for x,y,r in [(12,10,4),(7,12,2),(4-f%2,6+f%3,1),(8,4,1)]:
            d.ellipse((x-r,y-r,x+r,y+r),fill=SPORE[0])
            d.pieslice((x-r,y-r,x+r,y+r),175,365,fill=SPORE[2])
            d.line((x,y,x+1,y+r),fill=SPORE[1])
            d.point((x-1,y-r+1),fill=SPORE[3])
    elif kind == 2:  # A rose thorn with a hooked calyx, not a round magic bullet.
        d.polygon([(2,15),(7,9),(6,5),(11,8),(18,6+f%2),(14,12),(8,14)],fill=GARNET[1])
        d.polygon([(6,13),(11,9),(17,7),(13,11)],fill=GARNET[2])
        d.line([(11,9),(17,7)],fill=GARNET[3])
        d.point((3+f,6-f%2),fill=GARNET[2])
    elif kind == 3:  # Engraved blade; hollow diamond cut in its pommel.
        d.polygon([(4,10),(12,7),(18,10),(11,12)],fill=OATH[1])
        d.line([(7,10),(13,8),(18,10)],fill=OATH[3])
        d.line([(4,6+f%2),(7,10),(4,14-f%2),(2,10),(4,6+f%2)],fill=OATH[2])
    elif kind == 4:
        d.polygon([(2,5+f),(8,7),(15,5),(11,10),(8,12),(10,12),(5,15),(6,10)],fill=SILK[0])
        d.line([(6,12),(9,8),(14,6)],fill=SILK[2])
    elif kind == 5:
        for i in range(3): chip(d,6+i*4,12-(i+f)%3,1,STONE,2)
    elif kind == 6:
        d.line([(2,12),(16,8)],fill=BRONZE[3],width=2)
        d.polygon([(12,7),(18,7),(14,11)],fill=STEEL[2])
    elif kind == 7:  # Tumbles end over end; the paired knuckles separate it from a dart.
        angle=(-.60,.15,.90,1.95)[f]
        a,b=pt(10,10,5,angle),pt(10,10,5,angle+math.pi)
        d.line([a,b],fill=STONE[0],width=4)
        d.line([a,b],fill="#d3c8a8",width=2)
        for end in (a,b):
            for side in (-1,1):
                x,y=pt(*end,2,angle+side*math.pi/2)
                d.ellipse((x-2,y-2,x+1,y+1),fill="#88766d")
                d.line((x-1,y-1,x+1,y-1),fill="#f8eaca")
    elif kind == 8:  # A plate of clinker turning over a bright, exposed seam.
        h=(6,4,5,3)[f]
        d.polygon([(2,13),(5,9),(7,10),(10,h),(14,h+1),(17,12),(14,15),(5,15)],fill=FIRE[0])
        d.polygon([(4,13),(8,10),(9,12),(12,h+1),(14,8),(12,13)],fill=FIRE[2])
        d.line([(9,12),(12,h+1),(14,8)],fill=FIRE[3])
        d.polygon([(2,7-f%3),(4,5-f%3),(5,7-f%3)],fill=FIRE[1])
    elif kind == 9:
        d.polygon([(1,13),(6,8),(9,9),(18,7),(13,11),(7,12),(3,14)],fill="#735a81")
        d.line([(7,10),(12,9),(18,7)],fill="#eadce7",width=2)
        d.polygon([(1,7+f%2),(3,5+f%2),(7,6),(3,8)],fill="#ac87af")
    elif kind == 10:
        d.polygon([(2,8),(8,8),(10,6),(14,6),(18,9),(18,11),(14,14),(10,14),(8,12),(2,12)],fill=STEEL[0])
        d.line([(3,9),(9,9),(11,7),(14,7),(17,9)],fill=BRONZE[3])
        d.line([(11,8),(10,10),(12,13)],fill=STEEL[2],width=2)
        d.point((5+f,11),fill=BRONZE[2])
    elif kind == 11:
        angle=f*math.pi/2
        d.ellipse((5,5,15,15),fill=GARNET[0],outline=GARNET[2])
        d.polygon([(8,10),(10,6),(12,10),(10,14)],fill=GARNET[3])
        for i in range(2):
            a=angle+i*math.pi
            d.polygon([pt(10,10,9,a),pt(10,10,7,a+.72),pt(10,10,5,a+.98),pt(10,10,6,a+.24)],fill=GARNET[2])
    elif kind == 12:
        # Cast-iron shell, brass collar and the single live wick.
        d.ellipse((5,7,15,16),fill=STONE[0],outline=BRONZE[0])
        d.arc((6,8,14,15),195,289,fill=STEEL[2],width=2)
        d.rectangle((8,6,12,7),fill=BRONZE[2])
        d.line([(10,6),(11,3),(13,3)],fill=BRONZE[1])
        glint(d,13+f%2,3-f%2,2 if f%2 else 1,FIRE[3])
    elif kind == 13:
        for x,y,r in [(10,12,4),(5,11-f%3,2),(15,10+f%2,2)]:
            d.ellipse((x-r,y-r,x+r,y+r//2+1),fill="#507989")
            d.arc((x-r,y-r,x+r,y+r),200,306,fill="#a2dfd2",width=2)
    elif kind == 14:
        for x,y in [(4,8),(8,7),(13,8)]:
            d.polygon([(x,y),(x+3,y),(x+1,y+4+f%2)],fill="#ffe7b2")
        d.line([(3,7),(8,5),(15,7),(17,9)],fill=BRONZE[1],width=2)
        d.line([(6,14),(12,15-f%2),(15,13)],fill=BRONZE[2])


def deep_contact(d, f, kind):
    if kind == "knife":
        # Two pieces of the same dark edge part along the direction of travel.
        for side in (-1,1):
            x,y=24+side*(2+f*2),24-side*f
            d.polygon([(x-side*5,y+side*3),(x+side*3,y-side*3),(x+side*7,y-side*3),(x,y+side)],fill=SILK[1])
            d.line([(x-side*3,y+side*2),(x+side*5,y-side*3)],fill=SILK[3 if f<3 else 2])
    elif kind == "rivet":
        for side in (-1,1):
            x,y=24-f*2,24+side*(2+f*2)
            d.polygon([(x-3,y),(x,y-2),(x+3,y),(x+1,y+3)],fill=STEEL[1])
            d.line([(x-2,y),(x,y-2),(x+2,y-1)],fill=BRONZE[3 if f<3 else 2])
        x=25+f*2
        d.line([(x-4,18-f),(x,22),(x,26),(x-4,30+f)],fill=BRONZE[3 if f<3 else 2],width=2)
    elif kind == "hex":
        for i in range(3):
            a=i*math.tau/3+f*.24
            r=3+f*3
            d.polygon([pt(24,24,r+3,a),pt(24,24,r+1,a+.55),pt(24,24,r-2,a+.73),pt(24,24,r-1,a+.1)],fill=GARNET[2])
        if f<3: glint(d,24,24,4-f,GARNET[3])
    else:
        for side in (-1,1):
            x,y=24+side*(8-f),28-f*2
            d.polygon([(x-side*2,y+4),(x+side*3,y),(x+side*4,y-5),(x,y-4),(x-side*2,y)],fill="#579e87")
            d.line([(x-side,y+1),(x+side*2,y-3)],fill="#d9efb8")
        if f<4: glint(d,24,24-f,3-f//2,"#dcf8ca")


def build():
    sheet("strike_contacts.png",48,6,(
        cut, lambda d,f:cut(d,f,True), fangs, pierce, cleave, bell, links, lambda d,f:bell(d,f,True),
        lambda d,f:pierce(d,f,BRONZE,True), lambda d,f:pierce(d,f,FIRE), web, bloom,
        rose_break, oath, lambda d,f:oath(d,f,True), lambda d,f:bloom(d,f,True),
        *(lambda d,f,name=name: deep_contact(d,f,name) for name in ("knife","rivet","hex","mend")),
    ))
    sheet("weapon_focus.png",24,5,[lambda d,f,k=k:focus(d,f,k) for k in range(5)])
    sheet("finishing_strokes.png",64,6,[lambda d,f,k=k:finish(d,f,k) for k in range(8)])
    sheet("charged_strokes.png",64,6,[lambda d,f,k=k:release(d,f,k) for k in range(1,6)])
    sheet("enemy_matter.png",20,4,[lambda d,f,k=k:matter(d,f,k) for k in range(15)])
