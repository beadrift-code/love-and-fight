"""Manor furnishing models in local footprint coordinates; heights in native pixels."""

import json
import math
from PIL import Image
from .manor_projection import CELL, DATA, SPRITES, X_STEP, TAU, Model, render


def top_decal(m, x0, y0, x1, y1, z, material):
    m.face([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], "@" + material)


def front_decal(m, x0, x1, y, bottom, top, material):
    m.face([(x0, y, top), (x1, y, top), (x1, y, bottom), (x0, y, bottom)], "@" + material)


def framed_panel(m, x0, x1, y, z0, z1, fill):
    m.box(x0, y, z0, x1, y + 0.025, z1, "gold")
    m.box(x0 + 0.025, y + 0.025, z0 + 1.2, x1 - 0.025, y + 0.035, z1 - 1.2, fill)


def feet(m, top, material="walnut"):
    for x in (0.09, 0.91):
        for y in (0.10, 0.90):
            m.vessel(
                x,
                y,
                0.055,
                0.07,
                [
                    (0, 0.9, "wood"),
                    (2, 1, "gold"),
                    (4, 0.78, material),
                    (top - 3, 0.70, material),
                    (top - 1, 1.05, material),
                    (top, 1.05, "brass"),
                ],
                8,
            )


def slab(m, z, surface):
    m.box(0.03, 0.03, z - 4, 0.97, 0.97, z - 1, "walnut")
    m.box(0, 0, z - 1, 1, 1, z, "gold")
    m.box(0, 0, z, 1, 1, z + 0.7, surface)


def table(m, name):
    feet(m, 21)
    m.box(0.055, 0.07, 17, 0.945, 0.93, 22, "wood")
    slab(m, 23.3, "oak")
    top_decal(m, 0.017, 0.017, 0.983, 0.983, 24.03, "tabletop")
    for y in (0.065, 0.935):
        front_decal(m, 0.08, 0.92, y, 17, 21, "carving")
    m.surface = 24.06
    for y in [0.14, 0.37, 0.60, 0.83]:
        m.box(0.04, y, 24.04, 0.96, y + 0.009, 24.06, "inlay")
    for y in [0.10, 0.90]:
        m.box(0.06, y, 6, 0.94, y + 0.05, 8, "walnut")
    if name == "workbench":
        for x in (0.08, 0.88):
            m.box(x, 0.04, 24, x + 0.05, 0.12, 44, "walnut")
        m.box(0.08, 0.06, 38, 0.93, 0.13, 43, "oak")
        for x, length in ((0.26, 7), (0.50, 10), (0.72, 8)):
            m.rod((x, 0.17, 40), (x, 0.17, 40-length), 1.1, "silver")
            m.box(x-0.035, 0.14, 40-length, x+0.035, 0.21, 43-length, "leather")
            for dx in (-0.045, 0.045):
                m.rod((x, 0.17, 40), (x+dx, 0.17, 42), 0.8, "iron")
        m.box(0.14, 0.44, 24, 0.37, 0.73, 27, "iron")
        for y in (0.44, 0.66):
            m.box(0.14, y, 27, 0.37, y+0.06, 31, "silver")
        m.rod((0.25, 0.68, 27), (0.25, 0.85, 27), 1.1, "iron")
        m.rod((0.25, 0.85, 24), (0.25, 0.85, 30), 0.8, "brass")
        m.rod((0.56, 0.34, 25), (0.81, 0.63, 25), 1.2, "walnut")
        m.rod((0.49, 0.41, 26), (0.62, 0.27, 26), 2.2, "iron")
        m.box(0.09, 0.94, 17, 0.88, 0.98, 20, "inlay")


def chair(m, name):
    throne = name == "dragon_throne"
    fabric = "leather" if throne else "wine"
    feet(m, 17)
    slab(m, 16, fabric)
    m.box(0.08, 0.15, 17, 0.92, 0.88, 19, fabric)
    m.box(0.04, 0.05, 16, 0.96, 0.16, 44, "walnut")
    framed_panel(m, 0.10, 0.90, 0.16, 20, 42, fabric)
    front_decal(m, 0.105, 0.895, 0.20, 21, 42, "seatback")
    top_decal(m, 0.09, 0.16, 0.91, 0.87, 19.05, "seatpad")
    for x, h in ((0.08, 44), (0.50, 49), (0.92, 44)):
        m.vessel(x, 0.10, 0.055, 0.08, [(h - 3, 1, "wood"), (h, 1, "gold"), (h + 3, 0, "gold")], 6)
    for x in (0.08, 0.92):
        m.box(x - 0.05, 0.12, 26, x + 0.05, 0.82, 28, "gold")
        m.box(x - 0.035, 0.74, 17, x + 0.035, 0.81, 26, "walnut")
    for z in [26, 34, 39]:
        m.vessel(0.50, 0.21, 0.035, 0.05, [(z, 0.5, "gold"), (z + 1, 1, "gold")], 6)


def rug(m, fabric):
    def border(inset, z, color):
        m.box(inset, inset, z, 1 - inset, 1 - inset, z + 0.12, color)

    border(0, 0, "walnut")
    border(0.018, 0.15, "gold")
    border(0.045, 0.30, fabric)
    border(0.095, 0.45, "inlay")
    border(0.115, 0.60, fabric)
    for x, y, r in [
        (0.5, 0.5, 0.20),
        (0.20, 0.22, 0.05),
        (0.8, 0.22, 0.05),
        (0.2, 0.78, 0.05),
        (0.8, 0.78, 0.05),
    ]:
        for scale, color, z in [
            (1, "gold", 0.80),
            (0.79, "plum", 0.83),
            (0.48, "ivory", 0.86),
            (0.28, fabric, 0.89),
        ]:
            a = r * scale
            m.face([(x - a, y, z), (x, y - a, z), (x + a, y, z), (x, y + a, z)], color)

    if fabric == "wine":
        top_decal(m, 0.025, 0.025, 0.975, 0.975, 0.95, "rug")


def bed(m, name):
    style = {
        "coffin_bed": "wine",
        "oak_bed": "cream",
        "silk_hammock": "silk",
        "jelly_bed": "aqua",
        "gold_hoard_bed": "amber",
        "prayer_cot": "night",
    }[name]
    if name == "silk_hammock":
        for y in (0.03, 0.97):
            m.box(0.35, y - 0.025, 0, 0.65, y + 0.025, 2, "wood")
            m.rod((0.50, y, 1), (0.50, y, 32), 1.7, "walnut")
        for i in range(10):

            def edge(t):
                sag = math.sin(math.pi * t)
                return [(0.5 + s * 0.46 * sag, 0.04 + 0.92 * t, 31 - 17 * sag) for s in [-1, 1]]

            a, b = edge(i / 10), edge((i + 1) / 10)
            m.face([a[0], a[1], b[1], b[0]], "plum" if i % 3 == 0 else style)
        return
    feet(m, 10)
    slab(m, 10, "walnut")
    m.box(0.035, 0.045, 11, 0.965, 0.965, 15, "cream")
    m.box(0.055, 0.25, 15, 0.945, 0.955, 17, style)
    for y in (0.28, 0.32, 0.85, 0.88):
        m.box(0.055, y, 17, 0.945, y + 0.019, 17.15, "gold" if name != "oak_bed" else "ivory")
    m.box(0.10, 0.075, 15, 0.9, 0.25, 19, "ivory")
    m.box(0.01, 0.01, 9, 0.99, 0.08, 28, "walnut")
    framed_panel(m, 0.07, 0.93, 0.08, 15, 26, style)
    if name == "coffin_bed":
        for x in (0.008, 0.992):
            for y in (0.04, 0.96):
                end = 0.19 if y < 0.5 else 0.81
                for j in range(3):
                    a = y + (end - y) * j / 3
                    b = y + (end - y) * (j + 1) / 3
                    m.face(
                        [
                            (x, a, 49),
                            (x, b, 49),
                            (x, b + (y - b) * 0.65, 24),
                            (x, a + (y - a) * 0.65, 24),
                        ],
                        "wine" if j != 1 else "leather",
                    )
                    m.face(
                        [
                            (x, a + (y - a) * 0.65, 23),
                            (x, b + (y - b) * 0.65, 23),
                            (x, b, 13),
                            (x, a, 12),
                        ],
                        "wine",
                    )
                m.rod((x, y, 24), (x, y + (end - y) * 0.42, 24), 0.8, "gold")
        top_decal(m, 0.06, 0.34, 0.94, 0.84, 17.08, "bedquilt")
        front_decal(m, 0.05, 0.95, 0.97, 4, 11, "bedboard")
        for x in (0.035, 0.965):
            for y in (0.04, 0.96):
                m.rod((x, y, 12), (x, y, 53), 1.2, "brass")
                m.vessel(x, y, 0.055, 0.035, [(51, 0.8, "brass"), (54, 1, "gold"), (57, 0, "gold")], 8)
        m.box(0, 0, 49, 1, 1, 51, "walnut")
        m.box(0.035, 0.035, 51, 0.965, 0.965, 52, style)
        top_decal(m, 0.035, 0.035, 0.965, 0.965, 52.07, "tester")
        for x in (0.025, 0.975):
            m.face([(x, 0, 49), (x, 0.28, 45), (x, 0.50, 47), (x, 0.72, 45), (x, 1, 49)], style)
    if name == "gold_hoard_bed":
        for x in (0.12, 0.33, 0.6, 0.85):
            m.vessel(x, 0.92, 0.075, 0.045, [(15, 1, "brass"), (18, 0.8, "gold")], 8)
    if name == "prayer_cot":
        m.rod((0.5, 0.10, 19), (0.5, 0.10, 26), 0.8, "ivory")
        m.rod((0.38, 0.10, 23), (0.62, 0.10, 23), 0.8, "ivory")


def casework(m, name):
    m.box(0.04, 0.07, 0, 0.96, 0.94, 4, "walnut")
    m.box(0.055, 0.06, 4, 0.945, 0.92, 48, "wood")
    m.box(0.075, 0.92, 7, 0.925, 0.94, 46, "dark")
    slab(m, 49, "inlay")
    top_decal(m, 0.035, 0.035, 0.965, 0.965, 49.75, "tabletop")
    for x in (0.035, 0.94):
        m.box(x, 0.905, 3, x + 0.025, 0.975, 48, "brass")
    if name in ("wine_cabinet", "bookshelf", "alchemy_shelf"):
        for j in range(3):
            z = 9 + j * 12
            m.box(0.09, 0.88, z - 2, 0.91, 0.975, z, "inlay")
            for i in range(5):
                x = 0.17 + i * 0.16
                color = ["wine", "moss", "night", "amber", "plum"][(i + 2 * j) % 5]
                if name == "bookshelf":
                    m.box(x - 0.06, 0.91, z, x + 0.055, 0.95, z + 7 + (i + j) % 3, color)
                    m.box(x - 0.06, 0.953, z + 2, x + 0.055, 0.96, z + 3, "gold")
                else:
                    m.vessel(
                        x,
                        0.953,
                        0.045,
                        0.032,
                        [
                            (z, 0.9, color),
                            (z + 4, 1, color),
                            (z + 6, 0.45, color),
                            (z + 8, 0.38, color),
                            (z + 9, 0.55, "gold"),
                        ],
                        8,
                    )
        if name == "wine_cabinet":
            front_decal(m, 0.05, 0.95, 0.99, 3, 47.8, "cabinet")
        for x in (0.045, 0.955):
            m.face([(x, 0.94, 47), (x, 0.06, 47), (x, 0.06, 4), (x, 0.94, 4)], "@cabside")
    elif name == "blood_organ":
        for i in range(11):
            z = 22 + abs(i - 5) * 4
            m.vessel(
                0.12 + i * 0.076,
                0.94,
                0.034,
                0.04,
                [(12, 1, "brass"), (z, 1, "silver"), (z + 1, 0.85, "dark")],
                8,
            )
        m.box(0.12, 0.82, 9, 0.88, 1, 13, "ivory")
        for i in range(10):
            m.box(0.13 + i * 0.075, 0.88, 13, 0.15 + i * 0.075, 0.97, 14, "dark")
    elif name == "fireplace":
        framed_panel(m, 0.12, 0.88, 0.946, 4, 34, "slate")
        for i in range(5):
            m.vessel(
                0.28 + i * 0.11,
                0.996,
                0.055,
                0.02,
                [(5, 1, "ember"), (10, 0.8, "amber"), (16 + (i % 2) * 4, 0, "ivory")],
                6,
            )


def glassware(m, name):
    if name == "rose_vase":
        m.vessel(
            0.5,
            0.5,
            0.46,
            0.45,
            [(0, 0.56, "ivory"), (3, 1, "cream"), (7, 0.80, "ivory"), (10, 0.42, "ivory")],
        )
        for x, h in [(0.20, 17), (0.55, 20), (0.80, 16)]:
            m.rod((0.5, 0.5, 9), (x, 0.5, h), 0.5, "moss")
            m.vessel(
                x, 0.5, 0.19, 0.23, [(h - 2, 0.4, "wine"), (h, 1, "rose"), (h + 1, 0.5, "wine")], 7
            )
    else:
        m.vessel(
            0.5,
            0.5,
            0.48,
            0.48,
            [
                (0, 0.85, "gold"),
                (1, 1, "brass"),
                (2, 0.25, "gold"),
                (6, 0.21, "gold"),
                (7, 0.54, "brass"),
                (10, 1, "gold"),
                (13, 1, "brass"),
                (13.2, 0.79, "wine"),
            ],
            12,
        )


def lights(m, name):
    hanging = "chandelier" in name or name == "glow_lantern"
    color = {
        "soul_lantern": "aqua",
        "glow_lantern": "aqua",
        "moon_chandelier": "violet",
        "silk_chandelier": "rose",
        "amber_lamp": "amber",
    }.get(name, "amber")
    z = 8 if hanging else 0
    m.vessel(
        0.5,
        0.5,
        0.26,
        0.26,
        [(z, 1, "brass"), (z + 2, 0.7, "gold"), (z + 3, 0.23, "brass"), (z + 14, 0.22, "gold")],
    )
    if hanging:
        m.rod((0.5, 0.5, 12), (0.5, 0.5, 27), 0.7, "brass")
        m.vessel(0.5, 0.5, 0.20, 0.20, [(26, 0.3, "brass"), (28, 1, "gold")])
    count = 5 if hanging else (3 if name == "candelabra" else 1)
    for i in range(count):
        t = TAU * i / count
        x = 0.5 + (0.37 * math.cos(t) if count > 1 else 0)
        y = 0.5 + (0.37 * math.sin(t) if count > 1 else 0)
        if count > 1:
            m.rod((0.5, 0.5, 10), (x, y, 14), 0.9, "brass")
        m.vessel(
            x,
            y,
            0.095 if count > 1 else 0.30,
            0.095 if count > 1 else 0.30,
            [
                (13, 0.9, "brass"),
                (14, 1, "gold"),
                (15, 0.6, "cream"),
                (19, 0.6, color),
                (21, 0.3, "ivory"),
                (22, 0, color),
            ],
            8,
        )


def framed(m, name):
    style = {
        "velvet_drape": "wine",
        "silk_canopy": "plum",
        "lava_drape": "leather",
        "vanity_mirror": "glass",
        "relic_painting": "night",
    }[name]
    if name == "vanity_mirror":
        feet(m, 10)
    m.box(0.01, 0.38, 4, 0.99, 0.62, 40, "walnut")
    framed_panel(m, 0.035, 0.965, 0.62, 5, 39, style)
    if name in ("relic_painting", "vanity_mirror"):
        if name == "relic_painting":
            m.face(
                [
                    (0.08, 0.67, 9),
                    (0.29, 0.67, 23),
                    (0.48, 0.67, 14),
                    (0.70, 0.67, 24),
                    (0.92, 0.67, 11),
                ],
                "moss",
            )
            m.face([(0.55, 0.68, 21), (0.70, 0.68, 27), (0.78, 0.68, 22)], "cream")
        else:
            for x in (0.22, 0.32):
                m.rod((x, 0.69, 13), (x + 0.28, 0.69, 32), 0.7, "aqua")
    else:
        for i in range(7):
            x = 0.06 + i * 0.14
            m.face(
                [(x, 0.66, 37), (x + 0.11, 0.66, 37), (x + 0.11, 0.88, 5 + i % 2 * 3), (x, 0.66, 5)],
                style,
            )
        m.box(0, 0.30, 39, 1, 0.7, 41, "gold")


def coffer(m, name):
    fabric = "night" if name == "homeward_musicbox" else "wood"
    m.box(0.05, 0.04, 0, 0.95, 0.96, 3, "walnut")
    h = 10 if name == "homeward_musicbox" else 16
    m.box(0.035, 0.035, 3, 0.965, 0.965, h, fabric)
    m.box(0, 0, h, 1, 1, h + 2, "brass")
    if name == "stash_chest":
        for i in range(8):
            y0, y1 = i/8, (i+1)/8
            a, b = [h+3+6*math.sin(math.pi*t) for t in (y0, y1)]
            m.face([(0,y0,a), (1,y0,a), (1,y1,b), (0,y1,b)], "oak" if i%2 else "wood")
            for x in (0, 1):
                m.face([(x,y0,h+2), (x,y1,h+2), (x,y1,b), (x,y0,a)], "walnut")
            for x in (0.16, 0.78):
                m.face([(x,y0,a+.3), (x+.06,y0,a+.3), (x+.06,y1,b+.3), (x,y1,b+.3)], "iron")
        for x in (0.16, 0.78):
            m.box(x, .01, 3, x+.06, .99, h+3, "iron")
            for z in (5, h-2):
                m.box(x+.012, .99, z, x+.048, 1, z+1, "gold")
        m.box(.44,.975,h-5,.56,1,h+4,"gold")
        m.box(.485,1,h-3,.515,1.01,h,"slate")
        return
    m.box(0.035, 0.035, h + 2, 0.965, 0.965, h + 5, fabric)
    for x in (0.15, 0.80):
        m.box(x, 0.02, 2, x + 0.05, 0.98, h + 5.2, "gold")
    m.box(0.45, 0.96, h - 4, 0.55, 1, h + 1, "gold")
    if name == "treasure_chest_decor":
        for i in range(5):
            m.vessel(0.20 + i * 0.14, 0.52, 0.07, 0.09, [(h + 5, 1, "brass"), (h + 6, 1, "gold")], 8)


def ring(m, center, radius, axis, color):
    points = []
    for i in range(24):
        t = TAU * i / 24
        a, b = radius * math.cos(t), radius * math.sin(t)
        x, y, z = center
        if axis == 0:
            p = (x + a, y + b, z)
        elif axis == 1:
            p = (x + a, y, z + b * m.depth * X_STEP)
        else:
            p = (x, y + a, z + b * m.width * X_STEP)
        points.append(p)
    for i in range(24):
        m.rod(points[i], points[(i + 1) % 24], 0.75, color)


def curios(m, name):
    accent = {
        "founder_watch": "ivory",
        "fossil_heart": "amber",
        "relic_heart": "wine",
        "relic_idol": "gold",
        "gargoyle": "stone",
        "last_chime": "silver",
        "oldmoon_astrolabe": "silver",
        "royal_orrery": "gold",
    }.get(name, "brass")
    m.box(0.04, 0.04, 0, 0.96, 0.96, 3, "walnut")
    m.box(0.10, 0.10, 3, 0.90, 0.90, 4, "gold")
    m.vessel(
        0.5,
        0.5,
        0.33,
        0.33,
        [(4, 1, "stone"), (7, 0.7, "stone"), (9, 0.48, "brass"), (12, 0.58, "gold")],
    )
    if name in ("royal_orrery", "astral_orrery", "oldmoon_astrolabe", "founder_watch"):
        ring(m, (0.5, 0.5, 23), 0.43, 1, accent)
        if name == "founder_watch":
            m.rod((0.5, 0.5, 23), (0.7, 0.5, 26), 1, "ivory")
            m.rod((0.5, 0.5, 23), (0.46, 0.5, 30), 1, "gold")
        else:
            ring(m, (0.5, 0.5, 23), 0.42, 2, "brass")
            ring(m, (0.5, 0.5, 23), 0.46, 0, "gold")
            m.vessel(0.5, 0.5, 0.20, 0.20, [(20, 0.4, "night"), (23, 1, "blue"), (27, 0.2, "gold")], 12)
    elif name == "last_chime":
        m.vessel(
            0.5,
            0.5,
            0.41,
            0.41,
            [
                (12, 1, "brass"),
                (14, 0.9, "gold"),
                (17, 0.67, accent),
                (25, 0.45, accent),
                (27, 0.12, "gold"),
            ],
        )
    elif name in ("gargoyle", "relic_idol"):
        m.vessel(
            0.5,
            0.5,
            0.28,
            0.28,
            [(12, 0.9, accent), (18, 0.65, accent), (23, 1, accent), (26, 0.4, accent)],
            7,
        )
        for x in [0.06, 0.94]:
            m.face([(0.5, 0.5, 17), (x, 0.40, 28), (x, 0.63, 18)], accent)
        m.vessel(0.5, 0.55, 0.20, 0.22, [(23, 0.5, accent), (27, 1, accent), (30, 0.65, accent)], 7)
    else:
        m.vessel(
            0.5,
            0.5,
            0.39,
            0.37,
            [
                (12, 0.08, accent),
                (20, 1, accent),
                (25, 0.85, accent),
                (30, 0.09, "rose" if name == "relic_heart" else "amber"),
            ],
            7,
        )


def basin(m, name):
    material = "iron" if name == "obsidian_brazier" else "stone"
    if name == "cauldron":
        material = "brass"
    m.vessel(
        0.5,
        0.5,
        0.48,
        0.48,
        [
            (0, 0.52, material),
            (3, 0.58, "brass"),
            (5, 0.67, material),
            (8, 1, material),
            (16, 0.93, material),
            (18, 1, "gold"),
            (19, 0.84, "aqua" if name != "obsidian_brazier" else "ember"),
        ],
    )
    if name == "slime_fountain":
        m.vessel(
            0.5,
            0.5,
            0.18,
            0.18,
            [(18, 1, "jade"), (24, 0.55, "aqua"), (31, 0.7, "aqua"), (34, 0, "ivory")],
        )
    if name == "obsidian_brazier":
        for x, h in [(0.33, 24), (0.57, 29), (0.67, 23)]:
            m.vessel(x, 0.5, 0.14, 0.18, [(18, 1, "ember"), (h, 0, "amber")], 7)


def loom(m):
    for x in (0.12, 0.88):
        m.box(x - 0.07, 0.04, 0, x + 0.07, 0.96, 2, "wood")
        m.rod((x, 0.26, 1), (x, 0.55, 32), 1.5, "oak")
    m.rod((0.08, 0.55, 32), (0.92, 0.55, 32), 2, "gold")
    m.rod((0.08, 0.9, 10), (0.92, 0.9, 10), 2, "walnut")
    for i in range(11):
        x = 0.17 + i * 0.064
        m.rod((x, 0.55, 31), (x, 0.88, 11), 0.5, "silk" if i % 2 else "ivory")
    m.face([(0.17, 0.88, 11), (0.83, 0.88, 11), (0.83, 0.78, 17), (0.17, 0.78, 17)], "plum")


def heirloom(stem):
    """The salon commissions use the same floor projection as normal furniture."""
    m = Model(1.45, 1.45) if stem == "lark_cage" else Model(1.85, 1.85)
    ice = stem == "glacier_tree"
    rim = "ivory" if ice else "gilt"
    m.vessel(.5, .5, .49, .49, [(0, .96, "slate"), (2, 1, rim), (4, .94, "wood"),
             (9, .94, "cream" if ice else "walnut"), (11, 1, rim),
             (12, .92, "glass" if ice else "wine")], 24)
    for i in range(12):
        a = TAU * i / 12
        x, y = .5 + .45 * math.cos(a), .5 + .45 * math.sin(a)
        m.vessel(x, y, .036, .036, [(4, .45, rim), (7, 1, "ivory"), (10, .35, rim)], 6)
    for i in range(8):
        a = TAU * i / 8
        x, y = .5 + .472 * math.cos(a), .5 + .472 * math.sin(a)
        m.vessel(x, y, .04, .04, [(3,.3,"gold"),(5,1,"gilt"),(8,.83,"blue_ice" if ice else "ruby"),(10,0,"gilt")], 6)
    if ice:
        m.vessel(.5, .5, .42, .42, [(12, 1, "gold"), (13, 1, "blue_ice")])
        ring(m, (.5,.5,13.5), .275, 0, "ice")
        ring(m, (.5,.5,13.5), .445, 0, "ivory")
        m.vessel(.5, .5, .13, .13, [(13, 1, "silver"), (26, .48, "blue_ice"), (55, .2, "ice")])
        for i in range(17):
            a = i * 2.4
            r = .42 - i * .018
            x, y, h = .5 + r * math.cos(a), .5 + r * math.sin(a), 31 + i * 1.56
            m.rod((.5, .5, h-11), (x, y, h), 1.3, "silver")
            m.vessel(x, y, .096, .09, [(h-3, .15, "deep_ice"), (h+1, 1, "deep_ice"),
                     (h+5, .8, "blue_ice"), (h+12, 0, "ice")], 5)
            m.rod((x-.02,y+.074,h+3), (x,y,h+12), .7, "ice_light")
            x1, y1 = x+.091*math.sin(a), y-.091*math.cos(a)
            m.vessel(x1,y1,.05,.05,[(h,.1,"deep_ice"),(h+4,1,"blue_ice"),(h+9,0,"ice_light")], 4)
            if i < 6:
                m.rod((x, y, h-11), (x, y, h), .52, "aqua")
    elif stem == "lark_cage":
        for i in range(12):
            a = TAU * i/12
            x, y = .4 * math.cos(a), .4 * math.sin(a)
            start = .5+x, .5+y, 48
            m.rod((.5+x, .5+y, 12), start, .65, "brass")
            m.rod(start, (.5+.7*x, .5+.7*y, 60), .85, "gold")
            m.rod((.5+.7*x, .5+.7*y, 60), (.5, .5, 66), .8, "gold")
        for h in [13, 17, 46, 49]:
            ring(m, (.5, .5, h), .41, 0, "gold")
        ring(m, (.5, .5, 70), .105, 1, "ivory")
        m.rod((.1, .5, 26), (.9, .5, 26), 1.1, "gold")
        m.vessel(.5, .5, .17, .12, [(27,.3,"wine"),(33,1,"ember"),(38,.3,"wine")], 9)
        m.vessel(.64,.5,.09,.10,[(34,.6,"wine"),(39,1,"ember"),(42,.2,"wine")], 8)
        m.rod((.65,.5,38),(.79,.5,39),1,"gilt")
        m.vessel(.505,.574,.135,.064,[(28,.1,"wine"),(34,1,"ruby"),(36,.5,"gilt")],6)
        m.rod((.22,.49,22),(.46,.49,34),1.8,"wine")
    else:
        m.box(.28, .3, 12, .72, .71, 30, "stone")
        framed_panel(m, .42, .58, .71, 12, 24, "amber")
        for x, y, h in [(.29,.30,36),(.71,.30,43),(.5,.48,53),(.28,.71,32),(.72,.71,28)]:
            m.vessel(x,y,.113,.113,[(12,1,"slate"),(h-2,.95,"stone"),(h,1.15,"gold"),
                     (h+2,1.21,"night"),(h+16,0,"plum")],8)
            m.rod((x,y,h+13),(x,y,h+18),.85,"gold")
            for a in range(4):
                dx, dy = .106 * math.cos(a*TAU/4), .106 * math.sin(a*TAU/4)
                m.rod((x+dx,y+dy,h-11),(x+dx,y+dy,h-5),.93,"amber")
        for i in range(4):
            a = (i+.5)*TAU/4
            x, y = .46*math.cos(a), .46*math.sin(a)
            m.rod((.5+x,.5+y,12),(.5+x,.5+y,56),.52,"glass")
            m.rod((.5+x,.5+y,56),(.5+.66*x,.5+.66*y,68),.6,"aqua")
            m.rod((.5+.66*x,.5+.66*y,68),(.5,.5,73),.73,"gold")
        m.vessel(.5,.5,.08,.08,[(71,.75,"gold"),(75,1,"violet"),(78,0,"gold")],8)
    return m


def make(stem):
    if stem in ("lark_cage", "glacier_tree", "glass_keep"):
        return heirloom(stem)
    beds = {"coffin_bed", "oak_bed", "silk_hammock", "jelly_bed", "gold_hoard_bed", "prayer_cot"}
    cases = {"wine_cabinet", "bookshelf", "alchemy_shelf", "fireplace", "blood_organ"}
    frames = {"vanity_mirror", "velvet_drape", "silk_canopy", "lava_drape", "relic_painting"}
    lamps = {
        "candelabra",
        "chandelier",
        "soul_lantern",
        "glow_lantern",
        "silk_chandelier",
        "moon_chandelier",
        "amber_lamp",
    }
    instruments = {
        "astral_orrery",
        "royal_orrery",
        "oldmoon_astrolabe",
        "founder_watch",
        "last_chime",
        "relic_idol",
        "gargoyle",
        "relic_heart",
        "fossil_heart",
    }
    if stem in beds:
        m = Model(1.6, 2.6)
        bed(m, stem)
    elif stem in ("crimson_rug", "silk_carpet"):
        m = Model(2.3, 1.5)
        rug(m, "wine" if stem == "crimson_rug" else "silk")
    elif stem == "gallery":
        m = Model(3.0,1.25)
        for tier in range(3):
            front = 1-tier/3
            height = 11+tier*11
            m.box(0,front-1/3,0,1,front,height,"walnut")
            m.box(0,front-1/3,height-1,1,front,height,"gold")
            m.box(.02,front-1/3+.012,height,.98,front-.012,height+.25,"wine")
            for x in (0.125, 0.375, 0.625, 0.875):
                m.box(x-.039,front-.01,height-4,x+.039,front+.012,height-2,"brass")
        for x in (.025, .965):
            m.vessel(x,.045,.025,.055,[(33,.8,"brass"),(35,1,"gold"),(37,0,"ivory")],8)
    elif stem in ("dining_table", "workbench", "star_altar"):
        m = Model(2.3, 1.5)
        if stem == "star_altar":
            m.vessel(
                0.5,
                0.5,
                0.5,
                0.5,
                [
                    (0, 0.50, "walnut"),
                    (3, 0.55, "gold"),
                    (6, 0.19, "wood"),
                    (20, 0.28, "wood"),
                    (22, 1, "gold"),
                    (24, 1, "night"),
                ],
            )
            ring(m, (0.5, 0.5, 24.7), 0.34, 0, "gold")
        else:
            table(m, stem)
    elif stem in ("chair", "dragon_throne", "crystal_cushion"):
        m = Model(0.76, 0.76) if stem == "chair" else Model(1.42, 0.9)
        if stem == "crystal_cushion":
            feet(m, 8)
            slab(m, 9, "jade")
            m.vessel(
                0.5, 0.5, 0.48, 0.48, [(10, 1, "jade"), (13, 0.94, "aqua"), (16, 0.65, "jade")], 14
            )
        else:
            chair(m, stem)
    elif stem in cases:
        m = Model(1.6, 0.9)
        casework(m, stem)
    elif stem in lamps:
        m = Model(0.72, 0.72)
        lights(m, stem)
    elif stem in ("cup", "rose_vase", "relic_chalice", "rift_goblet"):
        m = Model(0.26, 0.26)
        glassware(m, stem)
        if stem == "rift_goblet":
            m.vessel(0.5, 0.5, 0.30, 0.30, [(13.3, 1, "violet"), (15, 0.28, "aqua")], 6)
        elif stem == "relic_chalice":
            m.box(0.1, 0.1, 0, 0.9, 0.9, 1, "stone")
    elif stem in frames:
        m = Model(1.45, 0.22)
        framed(m, stem)
    elif stem in ("stash_chest", "treasure_chest_decor", "homeward_musicbox"):
        m = Model(0.44, 0.34) if stem == "homeward_musicbox" else Model(1.24, 0.83)
        coffer(m, stem)
    elif stem in instruments:
        m = Model(1.08, 0.85)
        curios(m, stem)
    elif stem in ("obsidian_brazier", "cauldron", "slime_fountain"):
        m = Model(1.05, 1.05)
        basin(m, stem)
    elif stem == "spider_loom":
        m = Model(1.25, 0.90)
        loom(m)
    else:
        raise ValueError(f"Missing furniture model: {stem}")
    return m


def build():
    catalog = json.loads((DATA / "furniture_art.json").read_text())
    ids = catalog["items"] + ["manor_chair", "manor_cup", "manor_gallery"] + catalog["commissions"]
    columns = 16
    sheet = Image.new("RGBA", (columns * CELL, math.ceil(len(ids) * 4 / columns) * CELL))
    entries = {}
    seats = {"manor_chair":19, "furn_dragon_throne":19, "furn_crystal_cushion":16}
    overlays = Image.new("RGBA",(4*CELL,len(seats)*CELL))
    for index, item in enumerate(ids):
        model = make(item.split("_", 1)[1])
        frames = []
        for turn in range(4):
            frame, pivot = render(model, turn)
            slot = index * 4 + turn
            x, y = slot % columns * CELL, slot // columns * CELL
            sheet.paste(frame, (x, y))
            if item in seats:
                mask, mask_pivot = render(model,turn,seats[item])
                assert mask_pivot == pivot and mask.size == frame.size
                overlays.paste(mask,(turn*CELL,list(seats).index(item)*CELL))

            frames.append([x, y, *frame.size, *pivot])
        entries[item] = {"size": [model.width, model.depth], "surface": model.surface, "frames": frames}
        if item in seats:
            entries[item]["seat_height"] = seats[item]
            entries[item]["overlay_y"] = list(seats).index(item)*CELL
    overlays.save(SPRITES/"furniture/manor_seat_fronts.png", optimize=True)
    # Trim unused rows/columns around the actual packed content.
    sheet.crop((0, 0, sheet.getbbox()[2], sheet.getbbox()[3])).save(
        SPRITES / "furniture/manor_isometric.png", optimize=True
    )
    (DATA / "manor_furniture_views.json").write_text(
        json.dumps(entries, indent=None, separators=(",", ":\u0020")).replace("},", "},\n") + "\n"
    )
