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
        ribbon(draw, 25, angle-1.53+frame*0.12, angle, 3-frame*0.35, ROSE[1])
        ribbon(draw, 25, angle-0.73, angle, 1.5, ROSE[3 if frame < 4 else 2])


def line_cut(draw, frame):
    start = (0, 1, 4, 8, 15, 20)[frame]
    end = (25, 26, 26, 26, 25, 24)[frame]
    draw.line((32+start,33,32+end,32), fill=ROSE[1])
    draw.line((32+start+2,32,32+end,32), fill=ROSE[3 if frame < 3 else 2])
    if frame < 3:
        x = 49+frame
        draw.line((x-2,31,x+2,31), fill=ROSE[3])
        draw.line((x,29,x,33), fill=ROSE[3])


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
    for side in (-1,1):
        y=32+side*(4+frame)
        draw.line([(x-3,y+side*4),(x,y),(x+1,y-side*3)],fill=STEEL[2 if frame < 4 else 1])
        if frame < 3:
            draw.line((x+2,y-side,x+3,y-side*2), fill=STEEL[3])


def rising_edge(draw, frame):
    tip = (0, -0.46, -0.90, -1.20, -1.38, -1.47)[frame]
    heel = (1.12, 1.04, 0.68, 0.24, -0.36, -0.97)[frame]
    ribbon(draw, 26, heel, tip, (4,5,4,3,2,1)[frame], STEEL[1])
    ribbon(draw, 26, heel * 0.40 + tip * 0.60, tip, 2, BRONZE[3 if frame < 4 else 2])
    if frame < 4:
        ribbon(draw, 21, heel + 0.13, (heel+tip)*0.5, 2, BRONZE[1])


def air_stab(draw, frame):
    thrust(draw, frame)
    if frame < 5:
        x = 46 + frame
        draw.line((x-5,35,x,34), fill=STEEL[1])
        draw.line((x+1,29,x+7,29), fill=BRONZE[2 if frame < 3 else 1])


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


def motions():
    # Row order matches WeaponVfx.Art.
    renderers = (
        lambda d,f: sweep(d,f,STEEL,3), lambda d,f: sweep(d,f,ROSE,3.5),
        lambda d,f: sweep(d,f,BRONZE,6), thrust, ground, spin, line_cut,
        lambda d,f: muzzle(d,f,False), lambda d,f: muzzle(d,f,True), guard,
        lambda d,f: sweep(d,f,STONE,4.5), rising_edge, air_stab, slipstream, cushion, landing, hook_contact,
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
    elif kind in ("crescent","cinder"):
        colors=ROSE if kind=="crescent" else EMBER
        d.polygon([(13,0),(17,3),(18,6),(16,10),(12,12),(15,8),(15,4)],fill=colors[1])
        d.line([(14,1),(17,4),(17,7),(15,10)],fill=colors[3])
        d.point((12,2+frame),fill=colors[2])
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
        d.polygon([(11,2),(16,3),(18,6),(16,10),(11,11),(9,7)],outline="#aa96bc")
        d.line([(11,4),(15,5),(16,7),(13,9),(11,7),(13,6)],fill="#e3dae5")
        d.line((12,6,6-frame,8),fill="#918199")
    elif kind=="spore":
        d.polygon([(10,6),(12,3),(16,3),(18,6),(16,9),(12,10)],fill="#4a694e",outline=INK)
        d.line((12,5,15,4),fill="#b4df99")
        d.point((16,7),fill="#8aaf74")
        d.point((7-frame,5+frame%2),fill="#7baa72")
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
    names = ("round","arrow","bolt","pellet","spell","crescent","web","spore","bomb","cinder","dart","bone","knife","rivet")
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
