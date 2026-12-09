"""Registered pixel frames for weapon travel, flying objects and combat conditions."""
import math

from PIL import Image, ImageDraw

from .canvas import SPRITES

# One drawing pixel occupies two world pixels, as on the hunter and his equipment.
OUTPUT = SPRITES.parent / "vfx"
PIVOT = 32
INK = "#332c3b"
STEEL = ("#525263", "#81919e", "#b7cdd1", "#f0ece0")
ROSE = ("#624352", "#986574", "#d09ba1", "#ffe4cd")
BRONZE = ("#59454b", "#987257", "#d0a375", "#ffe0a1")
STONE = ("#504955", "#766674", "#a1938a", "#d3bb9e")
EMBER = ("#9d5245", "#d48651", "#f7c26d", "#fff1bc")
MINT = ("#22505a", "#338292", "#76d9c9", "#e8fff0")
GARNET = ("#632e50", "#b44d70", "#fa8b99", "#fff1cc")
FIRE = ("#734039", "#cc673c", "#ffb75f", "#fff2b9")
FRAMES = 6


def export(name, image):
    image.resize((image.width * 2, image.height * 2), Image.Resampling.NEAREST).save(OUTPUT / name)


def polar(radius, angle):
    return round(PIVOT + radius * math.cos(angle)), round(PIVOT + radius * math.sin(angle))


def ribbon(draw, radius, start, end, width, color):
    outer, inner = [], []
    for step in range(25):
        u = step / 24
        angle = start + (end - start) * u
        belly = math.sin(math.pi * u) ** 0.80
        outer.append(polar(radius, angle))
        inner.append(polar(radius - width * belly, angle))
    draw.polygon(outer + list(reversed(inner)), fill=color)


def sweep(draw, frame, palette, weight):
    # The first key touches the aim line. The tail breaks into separate slivers on recovery.
    head = (0.03, 0.47, 0.84, 1.12, 1.26, 1.30)[frame]
    tail = (-1.26, -1.1, -0.77, -0.36, 0.30, 0.88)[frame]
    span = head - tail
    width = (0.88, 1.0, 0.92, 0.75, 0.53, 0.3)[frame] * weight
    ribbon(draw, 26, tail, head, width, palette[1 if frame < 4 else 0])
    ribbon(draw, 26, tail + span * 0.25, head, max(1, width * 0.60), palette[2 if frame < 4 else 1])
    if frame < 4:
        ribbon(draw, 26, head - span * 0.38, head, max(1, width * 0.28), palette[3])
        ribbon(draw, 22, tail - 0.09, tail + span * 0.38, 1, palette[0])
    if weight > 4 and 0 < frame < 5:
        ribbon(draw, 20, tail + span * 0.22, head - span * 0.10, 1.6, palette[1])
    if frame in (3, 4, 5):
        draw.point(polar(25, tail - 0.21), fill=palette[1])


def thrust(draw, frame):
    head = (24, 26, 27, 27, 26, 25)[frame]
    tail = (5, 4, 7, 12, 18, 22)[frame]
    y = PIVOT
    draw.polygon([(32+tail,y+1),(32+head-5,y-1),(32+head,y),(32+head-4,y+1)], fill=STEEL[1])
    draw.line((32+head-5,y,32+head,y), fill=STEEL[3 if frame < 4 else 2])
    if frame < 4:
        draw.line([(37+frame,y-3),(43+frame,y-2)], fill=STEEL[1])
        draw.line([(40+frame,y+3),(47+frame,y+2)], fill=STEEL[2])


def ground(draw, frame):
    # Each chip leaves the contact point, rises, then comes back to the floor.
    for side in (-1, 1):
        distance = (5, 10, 16, 21, 24, 26)[frame]
        x = PIVOT + side * distance
        draw.line([(x-side*5,32),(x,31)], fill=STONE[2 if frame < 4 else 1])
        for n, (speed, lift) in enumerate(((0.9, 8), (0.57, 5), (0.32, 10))):
            t = frame / 5
            cx = round(PIVOT + side * (2 + speed * distance))
            cy = round(30 - lift * math.sin(t * math.pi) + (n % 2))
            if frame < 5:
                draw.polygon([(cx-2,cy),(cx,cy-2),(cx+2,cy),(cx,cy+1)], fill=STONE[0])
                draw.line((cx-1,cy-1,cx,cy-1), fill=BRONZE[2] if n == 1 else STONE[2])
    if frame < 2:
        draw.line((29,30,35,30), fill=BRONZE[3])


def spin(draw, frame):
    for turn in (0, math.pi):
        angle = turn + frame * 0.67
        ribbon(draw, 25, angle-1.53+frame*0.12, angle, 3-frame*0.35, GARNET[1])
        draw.polygon([polar(25,angle-0.34),polar(26,angle+0.15),polar(20,angle-0.08),polar(22,angle-0.31)],fill=GARNET[2])
        ribbon(draw, 26, angle-0.73, angle+0.15, 1.5, GARNET[3 if frame < 4 else 2])


def line_cut(draw, frame):
    start = (0, 1, 4, 8, 15, 20)[frame]
    end = (25, 26, 26, 26, 25, 24)[frame]
    draw.polygon([(32+start,33),(39+frame,31),(32+end,32),(44+frame,34)],fill=GARNET[1])
    draw.line((32+start,32,32+end,32), fill=GARNET[3 if frame < 3 else 2])
    if frame < 3:
        x = 49+frame
        glint(draw,x,32,3-frame,GARNET[3])
    for i in range(3):
        if i <= frame <= i+2:
            x,y=39+i*6+frame, 32+(-1 if i%2 else 1)*(2+frame-i)
            draw.line((x-3,y+1,x,y-1),fill=GARNET[2 if frame < 4 else 1])


def muzzle(draw, frame, air):
    if air:
        for side in (-1, 1):
            x = 35 + frame*3
            y = 32 + side*(1+frame//2)
            draw.line((x,y,x+max(1,8-frame),y+side), fill=STEEL[2 if frame < 3 else 1])
        return
    if frame < 3:
        end = (45, 55, 48)[frame]
        draw.polygon([(32,32),(38,30),(36,27),(44,30),(end,29),(end-5,32),
                      (end+1,33),(42,34),(44,37),(36,34)], fill=EMBER[0])
        draw.polygon([(32,32),(39,30),(end-3,31),(44,32),(end-2,33),(39,33)], fill=EMBER[2])
        draw.line((33,32,end-6,32), fill=EMBER[3])
    for i in range(3):
        x = 36 + frame*3+i*3
        y = 30-i*2-frame-(i%2)*2
        if frame >= 2:
            draw.line([(x-2,y+1),(x-1,y-1),(x+2,y-1)], fill=STONE[1 if frame < 5 else 0])
        elif i != 1:
            draw.line((x+6,y-1,x+8,y-2), fill=EMBER[2])


def guard(draw, frame):
    x=43+min(frame,3)
    if frame < 4:
        points=[(x-6,20),(x-2,22),(x+2,27),(x+2,36),(x-4,42)]
        draw.line(points, fill=MINT[1], width=3)
        draw.line(points[1:], fill=MINT[3 if frame < 2 else 2])
    for side in (-1,1):
        y=32+side*(4+frame)
        draw.line([(x-3,y+side*4),(x,y),(x+1,y-side*3)],fill=STEEL[2 if frame < 4 else 1])
        if frame < 3:
            draw.line((x+2,y-side,x+3,y-side*2), fill=STEEL[3])


def rising_edge(draw, frame):
    tip = (0, -0.46, -0.90, -1.20, -1.38, -1.47)[frame]
    heel = (1.12, 1.04, 0.68, 0.24, -0.36, -0.97)[frame]
    ribbon(draw, 26, heel, tip, (5,6,5,3,2,1)[frame], MINT[1])
    ribbon(draw, 26, heel * 0.40 + tip * 0.60, tip, 2, MINT[3 if frame < 4 else 2])
    if frame < 4:
        ribbon(draw, 21, heel + 0.13, (heel+tip)*0.5, 2, BRONZE[1])
    for i in range(3):
        if i <= frame < i+3:
            x,y=polar(18+i*2,(tip+heel)*0.5+i*0.23)
            draw.line((x-2,y+4,x,y),fill=BRONZE[3 if i == frame else 2])


def air_stab(draw, frame):
    thrust(draw, frame)
    if frame < 5:
        x = 46 + frame
        draw.line((x-5,35,x,34), fill=STEEL[1])
        draw.line((x+1,29,x+7,29), fill=BRONZE[2 if frame < 3 else 1])
        for side in (-1,1):
            draw.polygon([(x-7,32+side*4),(x-4,32+side*4),(x+3,32+side),(x-1,32+side*3)],
                         fill=MINT[2 if frame < 3 else 1])


def slipstream(draw, frame):
    # Paired tapered strokes behind the boots. The middle stays clear of the silhouette.
    for side in (-1, 1):
        x = 25 - frame * 2
        y = 32 + side * (6 + frame)
        draw.polygon([(x,y),(x-6,y+side),(max(2,x-12+frame),y+side*3),(x-6,y)], fill=STEEL[1])
        draw.line((x-4,y,x,y), fill=STEEL[3 if frame < 3 else 2])


def cushion(draw, frame):
    # Short divergent exhaust jets for the shot that brakes a fall.
    for side in (-1,1):
        x = 37 + frame * 3
        y = 32 + side * (4 + frame * 2)
        draw.line([(x-3,y-side*2),(x+2,y),(x,y+side*3)], fill=STONE[1], width=2)
        draw.line((x-3,y-side*2,x+1,y), fill=EMBER[3 if frame < 2 else 1])


def landing(draw, frame):
    ground(draw, frame)
    # The ground breaks across the damage radius on contact; only the chips travel afterwards.
    for side in (-1,1):
        x = PIVOT + side * 25
        y = PIVOT - min(3, frame)
        if frame < 4:
            draw.line([(x-side*8,y),(x-side*4,y-2),(x-side,y),(x,y-1)], fill=STONE[2])
            draw.line((x-side*3,y-2,x-side,y), fill=BRONZE[3 if frame < 2 else 2])
        if frame < 2:
            draw.line((PIVOT+side*5,32,PIVOT+side*13,31), fill=BRONZE[2])


def hook_contact(draw, frame):
    for side in (-1,1):
        x = 31 - frame * 2
        y = 32 + side * (3+frame)
        draw.line((x,y,x-4+frame//2,y+side*2),fill=BRONZE[3 if frame < 2 else 1])
    if frame < 3:
        draw.line((33,30,36+frame,28),fill=STEEL[3])


def glint(d, x, y, radius, color):
    d.line((x-radius,y,x+radius,y),fill=color)
    d.line((x,y-radius-1,x,y+radius+1),fill=color)


def saber(d, f):
    # A fine second edge briefly overtakes the cut, then separates into rose petals.
    sweep(d, f, GARNET, 4)
    angle = (0.02, 0.46, 0.85, 1.12, 1.24, 1.30)[f]
    for i in range(3):
        a = angle - 0.38 - i*0.22
        ribbon(d, 19+i, a-0.25, a+0.08, 1.4, GARNET[2 if f < 3 else 1])
        if 1 <= f <= 4:
            x,y = polar(14+i*3 + f, a-0.22)
            d.polygon([(x-2,y),(x,y-2),(x+1,y-2),(x,y+1)], fill=GARNET[2])
    if f in (0, 1): glint(d, *polar(25, angle), 1, GARNET[3])


def crescent_finish(d, f):
    sweep(d, f, MINT, 6.5)
    a = (0.0, 0.49, 0.86, 1.12, 1.26, 1.30)[f]
    ribbon(d, 21, a-1.05+f*0.11, a-0.11, max(1,3.8-f*0.6), MINT[2 if f < 3 else 1])
    for i in range(3):
        if i <= f <= i+2:
            glint(d, *polar(18+i*3, a-i*0.37-0.2), 2 if f == i else 1, MINT[3 if f < 3 else 2])


def axe(d, f):
    # A chipped, wedge-shaped fan: the point is on the cutting edge of the axe.
    a = (0.05, 0.44, 0.87, 1.13, 1.28, 1.34)[f]
    span = (1.40,1.52,1.32,1.06,0.66,0.26)[f]
    for i in range(4):
        rear, front = a-span+i*span/4, a-span+(i+1)*span/4
        d.polygon([polar(25,rear),polar(27,front),polar(17+i,front),polar(21,rear)],fill=FIRE[1 if f < 4 else 0])
        ribbon(d,26,rear+0.03,front,3 if f < 4 else 1,FIRE[2 if f < 4 else 1])
    ribbon(d,27,a-span*0.46,a,2.4,FIRE[3 if f < 3 else 2])
    for i in range(3):
        x,y = polar(19+i*3, a-0.33-i*0.37)
        if f+i < 7: d.line((x-2,y-2,x,y),fill=FIRE[2])


def hammer(d, f):
    # A blunt pressure front forms ahead of the head, with stone flakes in its wake.
    x = (47,50,53,55,56,57)[f]
    for i in range(2):
        h = 3+f+i*3
        d.line([(x-4*i-4,32-h),(x-4*i,29-h//3),(x-4*i+1,34),(x-4*i-4,32+h)],
               fill=BRONZE[3-i if f < 3 else 2-i],width=2 if f < 3 and not i else 1)
    if f < 4:
        d.polygon([(x-12,24),(x-3,28),(x,32),(x-9,32),(x-15,28)],fill=STONE[1])
        d.line((x-11,25,x-3,29),fill=BRONZE[2],width=2)
    for i,side in enumerate([-1,1,-1,1]):
        px,py = 42 + i*3+f, 32 + side*(4+f*2+i)
        if f < 5:
            d.polygon([(px-2,py),(px,py-2),(px+1,py),(px,py+1)],fill=STONE[1])
            d.point((px,py-1),fill=BRONZE[3])


def knife(d, f):
    for side in (-1,1):
        x = (52,55,57,56,54,51)[f] - (3 if side > 0 else 0)
        y = 32 + side*(1+f//2)
        root = x - (16,19,14,9,5,2)[f]
        d.polygon([(root,y+side*4),(x-4,y),(x,y),(root+3,y+side*2)],fill=GARNET[1])
        d.line((root+4,y+side*2,x,y),fill=GARNET[3 if f < 3 else 2])


def lance(d, f):
    thrust(d,f)
    for side in (-1,1):
        x = 36+f*3
        d.line([(x,32+side*3),(x+5,32+side*4),(x+10,32+side),(x+12,32-side)],
               fill=MINT[2 if f < 4 else 1])
    if f in (1,2): glint(d,57,32,2,MINT[3])


def chain(d, f, circle=False):
    # Leave the weight itself to the simulated chain. Only the moving links catch light.
    if circle:
        head = f*0.66
        ribbon(d,25,head-1.52+f*0.13,head,2 if f < 4 else 1,BRONZE[2])
        for i in range(4):
            x,y = polar(17+i*2, head-0.44+i*0.13)
            d.ellipse((x-2,y-1,x+1,y+1),outline=BRONZE[2 if i%2 else 1])
    else:
        nose = (55,57,58,56,52,45)[f]
        for i in range(3):
            x,y = nose-i*5, 32+(1 if i%2 else -1)*(2+f//2)
            d.line([(x-4,y+1),(x-2,y-1),(x,y-1)],fill=BRONZE[3 if i == 0 and f < 3 else 2])
        if f < 3: glint(d,nose-1,30,1,BRONZE[3])


def hammer_wave(d, f):
    r = (7,12,17,21,24,26)[f]
    for side in (-1,1):
        ribbon(d,r,-0.68+(side<0)*math.pi,0.68+(side<0)*math.pi,3-f*0.35,BRONZE[3 if f < 3 else 1])
    ground(d,f)


def bow_snap(d, f):
    for side in (-1,1):
        x,y = 31+f*3, 32+side*(7-f)
        d.line([(x-3,y+side*3),(x+1,y),(x-1,32+side*2)], fill=MINT[2 if f < 3 else 1])
        if 1 <= f <= 4: d.line((x+6,y-side,x+11,y-side*2),fill=STEEL[2])
    if f == 0: d.point((35,32),fill=MINT[3])


def scatter(d, f):
    if f < 3:
        length = (18,25,19)[f]
        for i, angle in enumerate((-0.40,0.02,0.38)):
            d.polygon([(33,32),polar(length-7,angle-0.19),polar(length,angle),polar(length-9,angle+0.17)],fill=FIRE[1])
            d.line([(34,32),polar(length-5,angle)],fill=FIRE[2+i%2],width=2)
        glint(d,37,32,2,FIRE[3])
    for i, side in enumerate((-1,1,-1,1)):
        x,y = 36+i*3+f*2,32+side*(2+f+i)
        if f >= 2:
            d.line([(x-3,y+1),(x-2,y-1),(x+1,y-2),(x+3,y)],fill=STONE[2 if f < 4 else 1],width=2 if f < 4 else 1)
        else: d.point((x+3,y),fill=FIRE[3])


def star_cast(d, f):
    r = (4,6,8,10,11,12)[f]
    for i in range(4):
        a = i*math.pi/2 + f*0.29
        x,y = polar(r,a)
        d.polygon([(x-2,y),(x,y-3),(x+1,y),(x,y+2)], fill=("#e5b6ff" if f < 4 else "#9b72b8"))
        ribbon(d,r,a-0.68,a-0.13,1.3,"#a079c1")
    if f < 3: glint(d,32,32,3-f,"#fff1cc")


def motions():
    # Row order matches WeaponVfx.Art.
    renderers = (
        lambda d,f: sweep(d,f,MINT,4), saber, axe, lance, ground, spin, line_cut,
        lambda d,f: muzzle(d,f,False), lambda d,f: muzzle(d,f,True), guard,
        hammer, rising_edge, air_stab, slipstream, cushion, landing, hook_contact,
        knife, chain, lambda d,f: chain(d,f,True), crescent_finish, bow_snap, scatter, hammer_wave, star_cast,
    )
    page = Image.new("RGBA", (FRAMES*64, len(renderers)*64))
    for row, render in enumerate(renderers):
        for frame in range(FRAMES):
            tile = Image.new("RGBA", (64,64))
            render(ImageDraw.Draw(tile), frame)
            page.paste(tile, (frame*64,row*64))
    export("weapon_motion.png", page)


# Flight art faces right. The leading point of each solid object is at the collision anchor (17, 6).
def missile(kind, frame):
    tile = Image.new("RGBA",(24,13))
    d = ImageDraw.Draw(tile)
    if kind in ("arrow","bolt","dart"):
        rear = {"arrow":1,"bolt":5,"dart":8}[kind]
        shaft = "#ad8361" if kind=="arrow" else "#85959c"
        d.line((rear,7,15,7),fill=INK)
        d.line((rear,6,15,6),fill=shaft)
        d.polygon([(13,4),(18,6),(13,8),(14,6)],fill=STEEL[3])
        d.line((13,7,15,7),fill=STEEL[1])
        tail = "#c9bfa4" if kind=="arrow" else "#739899" if kind=="bolt" else "#bc8b76"
        d.polygon([(rear,3),(rear+3,4),(rear+5,6),(rear+2,6)],fill=tail)
        d.line((rear,9,rear+4,7),fill=tail)
        if kind=="bolt": d.line((12,5,15,5),fill=STEEL[1])
    elif kind in ("round","pellet"):
        length=9 if kind=="round" else 5
        d.line((16-length,6,15,6),fill=BRONZE[1])
        d.rectangle((15,5,17,7),fill=INK)
        d.line((15,5,17,5),fill=STEEL[2])
        d.point((17,6),fill=BRONZE[3])
    elif kind == "crescent":
        d.polygon([(10,0),(15,1),(17,3),(18,6),(16,10),(10,12),(14,8),(15,5)],fill=GARNET[1])
        d.line([(12,0),(16,3),(17,6),(15,9),(12,11)],fill=GARNET[3])
        d.line([(7-frame,4),(9-frame,2),(11-frame,2)],fill=GARNET[2])
    elif kind == "cinder":
        # A slab races along the floor, throwing hot chips backwards off its leading edge.
        d.polygon([(2,8),(7,5),(9,6),(9,2),(13,4),(15,1+frame%2),(17,3),(18,6),(16,9),(7,9)],fill="#704444")
        d.line([(4,8),(9,7),(11,4),(12,6),(16,3),(17,6)],fill=FIRE[2],width=2)
        d.line([(11,6),(14,5),(15,3)],fill=FIRE[3])
        d.point((6-frame,3-frame%2),fill=FIRE[2])
        d.line((4,10,13,9),fill=FIRE[1])
    elif kind == "rune":
        d.polygon([(1,6),(7,5),(9,2),(11,5),(15,4),(18,6),(11,8),(9,10),(7,7)],fill="#655278")
        d.line([(2+frame,6),(8,6),(10,3),(10,6),(17,6)],fill="#ffe5a6",width=1)
        d.line([(8,8),(9,9),(12,7)],fill="#c9a5dc")
        d.point((4+frame,4),fill="#e4bb81")
    elif kind == "bone":
        d.polygon([(6,8),(7,5),(10,5),(15,3),(18,4),(16,7),(11,8),(9,10)], fill=INK)
        d.line([(7,7),(9,6),(11,6),(16,4)], fill="#d7c7a6", width=2)
        d.point((16,4), fill="#f0e4c8")
    elif kind == "knife":
        d.polygon([(5,7),(9,6),(9,4),(12,5),(18,4),(15,7),(10,8),(8,9)], fill=INK)
        d.line((11,6,17,4), fill="#d8c3d9")
        d.line((6,7,10,6), fill="#ac758d")
    elif kind == "rivet":
        d.line((7,6,13,6), fill="#8a7773")
        d.polygon([(12,4),(15,4),(18,6),(15,8),(12,8),(13,6)], fill=INK)
        d.line((13,5,16,5), fill="#d6ccaa")
        d.point((16,6), fill="#dbaa70")
    elif kind=="web":
        corners=[(round(13+5*math.cos(i*math.pi/3+frame*.18)),round(6+5*math.sin(i*math.pi/3+frame*.18))) for i in range(6)]
        d.polygon(corners,outline="#bfa3d3")
        for knot in corners[::2]: d.line([(13,6),knot],fill="#eed9ee")
        d.line([(12,6),(9,7),(6-frame,5+frame%2)],fill="#9d86ac")
    elif kind=="spore":
        d.polygon([(10,6),(12,3),(16,3),(18,6),(16,9),(12,10)],fill="#4a694e",outline=INK)
        d.line((12,5,15,4),fill="#b4df99")
        d.line((14,6,15+frame%2,6),fill="#e4f9ae")
        d.point((16,7),fill="#8aaf74")
        d.point((7-frame,5+frame%2),fill="#7baa72")
        d.point((7-frame//2,8+frame%2),fill="#a5d18c")
    elif kind=="bomb":
        d.ellipse((10,4,18,11),fill=INK)
        d.ellipse((11,5,17,10),fill="#746679")
        d.line((11,6,14,5),fill=STEEL[2])
        d.line([(12,4),(10,2),(8,2)],fill=BRONZE[2])
        d.point((7,1+frame%2),fill=EMBER[3])
    else:
        d.polygon([(10,6),(14,1),(18,5),(17,8),(13,11)],fill=INK)
        d.polygon([(11,6),(14,2),(17,5),(15,8),(13,9)],fill="#a18abd")
        d.line((13,6,15,4),fill="#f1dcef")
        d.point((8-frame,6+frame%2),fill="#a893b7")
    return tile


def projectiles():
    names = ("round","arrow","bolt","pellet","spell","crescent","web","spore","bomb","cinder","dart","bone","knife","rivet","rune")
    page = Image.new("RGBA",(24*4,13*len(names)))
    for row, kind in enumerate(names):
        for frame in range(4):
            page.paste(missile(kind,frame),(frame*24,row*13))
    export("projectile_flight.png",page)


def hardware():
    # Links, chain weight, guard, grapnel jaws and two follow-up cues.
    strip = Image.new("RGBA", (24*9, 24))
    for i in range(9):
        cell = Image.new("RGBA", (24,24))
        d = ImageDraw.Draw(cell)
        if i == 0:
            d.polygon([(9,12),(10,11),(14,11),(15,12),(14,13),(10,13)], fill=INK)
            d.line([(9,12),(10,11),(14,11)], fill=STEEL[2])
            d.line((11,12,13,12), fill=STEEL[0])
        elif i == 1:
            d.line((9,12,15,12), fill=STEEL[1], width=2)
            d.line((10,12,14,12), fill=STEEL[2])
        elif i == 2:
            d.polygon([(8,11),(9,9),(11,9),(12,7),(13,9),(15,10),(17,10),
                       (16,12),(16,14),(14,15),(14,17),(12,16),(10,16),(9,14),(7,14)], fill=INK)
            d.polygon([(9,11),(11,9),(14,10),(15,12),(13,15),(10,14)], fill=STEEL[1])
            d.line([(9,12),(10,10),(12,10)], fill=STEEL[3])
            d.line((11,13,14,12), fill=STEEL[0])
            d.point((13,11), fill=BRONZE[2])
        elif i < 5:
            palette = BRONZE if i == 3 else STEEL
            for sign in (-1, 1):
                rim = [(12,12+sign*8),(15,12+sign*6),(17,12+sign*3),(18,12+sign)]
                d.line(rim, fill=palette[0], width=2)
                d.line(rim[:3], fill=palette[2])
                if i == 3: d.line((16,12+sign*5,17,12+sign*3), fill=palette[3])
        elif i in (5, 6):
            # The rightmost tooth sits on (12,12), the gameplay attachment point.
            spread = 3 if i == 5 else 5
            d.line((4,12,12,12),fill=INK,width=3)
            for side in (-1,1):
                jaw = [(12,12),(9,12+side*spread),(6,12+side*spread),(5,12+side*(spread-2))]
                d.line(jaw, fill=INK, width=3)
                d.line(jaw, fill=STEEL[2])
                d.point(jaw[1], fill=STEEL[3])
            d.line((5,12,10,12),fill=BRONZE[2])
            d.point((12,12),fill=STEEL[3])
        elif i == 7:
            d.polygon([(12,6),(13,10),(17,12),(13,13),(12,17),(11,13),(7,12),(11,11)], fill=BRONZE[1])
            d.line((12,8,12,15), fill=BRONZE[3])
            d.line((9,12,15,12), fill=BRONZE[3])
            d.point((12,12), fill="#fff9ce")
        else:
            for x,y in ((5,9),(2,14)):
                d.line((x,y+1,x+8,y+1), fill=INK, width=2)
                d.line((x+1,y,x+8,y), fill=STEEL[2])
                d.line((x+6,y,x+8,y), fill=STEEL[3])
        strip.paste(cell, (i*24, 0))
    export("combat_hardware.png", strip)


def contact_sheet():
    # Sparks glance back off a block. Soft hits travel through, broken plates tumble.
    kinds = ("block", "partial", "flesh", "critical", "execute", "shatter")
    plate = ("#425361", "#748f99", "#a8d4d6", "#deeee3")
    blood = ("#4c3244", "#825060", "#c8767c", "#eed1b1")
    directions = {
        "block": ((-12,-8), (-8,7), (-3,-12), (3,-6)),
        "partial": ((-8,-6), (8,-7), (10,2)),
        "flesh": ((11,-4), (9,4), (4,-8)),
        "critical": ((13,-5), (9,6), (5,-10), (-5,6)),
        "execute": ((14,-5), (10,8), (6,-11), (-7,5)),
        "shatter": ((11,-6), (-10,-5), (3,-12), (-6,5)),
    }
    page = Image.new("RGBA", (32 * FRAMES, 32 * len(kinds)))
    for row, kind in enumerate(kinds):
        colors = plate if kind in ("block", "shatter") else BRONZE if kind == "partial" else blood
        for frame in range(FRAMES):
            cell = Image.new("RGBA", (32, 32))
            d = ImageDraw.Draw(cell)
            travel = (0.12, 0.35, 0.61, 0.80, 0.93, 1.0)[frame]
            if frame < 3:
                length = (5, 4, 2)[frame]
                if kind in ("execute", "critical"):
                    length += 4 if kind == "execute" else 2
                d.line((16-length, 16+length, 16+length, 16-length), fill=colors[2], width=2)
                d.line((15, 17, 17+length, 15-length), fill=colors[3])
                if kind in ("block", "shatter", "execute"):
                    d.line((14, 14, 18, 18), fill=colors[3])
            for index, (dx, dy) in enumerate(directions[kind]):
                x = 16 + round(dx * travel)
                y = 16 + round(dy * travel + (frame / 5) ** 2 * (5 if kind == "shatter" else 2))
                tone = colors[2 if frame < 4 else 1]
                if kind == "shatter" and frame in (1, 2, 3, 4):
                    d.polygon([(x-2,y), (x,y-2), (x+2,y-1), (x,y+2)], fill=colors[0])
                    d.line((x-1,y,x+1,y-1), fill=tone)
                else:
                    streak = 0.23 if frame in (1, 2, 3) else 0.07
                    d.line((x-round(dx*streak), y-round(dy*streak), x, y), fill=tone)
                    if kind == "block" and frame < 4:
                        d.point((x, y), fill=colors[3])
                if frame > 2 and index == 1 and kind in ("flesh", "execute"):
                    d.point((x+2,y+2), fill=colors[1])
            page.paste(cell, (frame*32, row*32))
    export("combat_contact.png", page)


def conditions():
    # A small number of high-contrast pixels survives at the normal half-scale mine camera.
    symbols = [
        ("#efc778", ["..###....","..##.##..",".##...##.","##..#..##",".#.##..#.","..##..##.","..#..##..","...###...","........."]),
        ("#a9cad1", ["......##.",".....###.","....###..","...###...","..###....",".##.##...",".#...#...",".....#...","........."]),
        ("#c5d9df", [".....###.","...###.#.","..###.#..","..##.#...","..#.#....","..##.....",".##......",".#.......","........."]),
        ("#e8ae70", ["....#.#..",".....#...","...###...","...#.#...","..#####..",".#######.",".######..","..####...","........."]),
        ("#99cba6", ["....#....","..##.##..",".#.....#.",".#..#..#.","#..###..#",".#..#..#.",".#.....#.","..##.##..","....#...."]),
        ("#e08b98", ["....#....","...##....","...###...","..####...","..#####..",".######..",".######..","..####...","........."]),
    ]
    page = Image.new("RGBA",(11*len(symbols),11))
    for i,(color,rows) in enumerate(symbols):
        tile = Image.new("RGBA",(11,11))
        d = ImageDraw.Draw(tile)
        points = [(x+1,y+1) for y,row in enumerate(rows) for x,ch in enumerate(row) if ch == "#"]
        for x,y in points:
            d.rectangle((x-1,y-1,x+1,y+1),fill=INK)
        for x,y in points:
            d.point((x,y),fill=color)
        page.paste(tile,(11*i,0))
    export("combat_conditions.png",page)


def build():
    motions()
    projectiles()
    contact_sheet()
    hardware()
    conditions()
