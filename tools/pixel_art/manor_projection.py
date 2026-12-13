"""Orthographically rasterize rigid furniture on the manor's ground grid.

The local XY plane uses floor units (one tile along X projects 21 px right).
Z is screen-pixel height. Frame crops retain their projected ground-center pivot.
"""

import json
import math
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageColor

from .canvas import SPRITES

DATA = SPRITES.parents[1] / "scripts/data"
GRID = json.loads((DATA / "manor_projection.json").read_text())
X_STEP = GRID["tile_width"] / 2
Y_STEP = GRID["tile_height"] / 2
CELL = 128
PIVOT = (64, 90)
TAU = 2 * math.pi
PALETTE = {
    "oak": "#9b613b",
    "walnut": "#644038",
    "wood": "#764733",
    "inlay": "#b9804d",
    "gold": "#c39957",
    "brass": "#a77b46",
    "ivory": "#edcf9c",
    "iron": "#555063",
    "stone": "#75667a",
    "slate": "#413745",
    "glass": "#49848b",
    "wine": "#a63b58",
    "silk": "#92719b",
    "amber": "#eeb46b",
    "ember": "#ed8053",
    "jade": "#73ab9d",
    "aqua": "#94dac9",
    "cream": "#c9b891",
    "leather": "#824e45",
    "rose": "#e79fa4",
    "plum": "#735077",
    "night": "#535778",
    "violet": "#aaa0d5",
    "silver": "#a6a5b2",
    "moss": "#6c8464",
    "dark": "#372c38",
    "blue": "#687c99",
    "bone": "#bca898",
    "ice": "#7be5ff",
    "ice_light": "#ebfeff",
    "blue_ice": "#3b89cf",
    "deep_ice": "#213e71",
    "gilt": "#ffcc68",
    "ruby": "#f74368",
}


# Four measured corners of a single painted surface, in the half-size reference.
# Only the material within the plane is used. Its outline comes from the model.
PATCHES = {
    "tabletop": ((14, 113), (93, 136), (263, 83), (183, 58)),
    "carving": ((102, 145), (102, 162), (222, 120), (222, 105)),
    "seatback": ((386, 63), (386, 135), (432, 129), (432, 64)),
    "seatpad": ((346, 154), (401, 167), (431, 153), (382, 142)),
    "cabinet": ((590, 51), (589, 225), (674, 241), (675, 67)),
    "cabside": ((684, 68), (683, 233), (701, 221), (701, 56)),
    "bedquilt": ((61, 418), (140, 441), (196, 411), (115, 391)),
    "bedboard": ((53, 437), (53, 465), (130, 483), (130, 450)),
    "tester": ((47, 308), (136, 329), (207, 298), (130, 279)),
    "rug": ((273, 403), (357, 448), (498, 379), (417, 339)),
}


@lru_cache(None)
def patch(name):
    art = Image.open(Path(__file__).parent / "masters/manor_furniture.png").convert("RGB")
    corners = tuple(value * 2 for p in PATCHES[name] for value in p)
    return art.transform((96, 96), Image.Transform.QUAD, corners, Image.Resampling.BILINEAR)


@lru_cache(None)
def shade(material, level):
    rgb = ImageColor.getrgb(PALETTE[material])
    return tuple(min(255, max(0, round(c * level / 100))) for c in rgb) + (255,)


class Model:
    def __init__(self, width, depth):
        self.width = width
        self.depth = depth
        self.faces = []
        self.surface = 0

    def face(self, vertices, material):
        self.faces.append((vertices, material))

    def box(self, x0, y0, z0, x1, y1, z1, material):
        a, b, c, d = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
        e, f, g, h = [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        for quad in [(a, b, f, e), (b, c, g, f), (c, d, h, g), (d, a, e, h), (e, f, g, h)]:
            self.face(quad, material)

    def vessel(self, cx, cy, rx, ry, rings, segments=16):
        """Stack elliptical rings. Each ring names the material on its lower band."""
        prev = None
        for z, radius, color in rings:
            ring = [
                (
                    cx + rx * radius * math.cos(TAU * i / segments),
                    cy + ry * radius * math.sin(TAU * i / segments),
                    z,
                )
                for i in range(segments)
            ]
            if prev:
                for i in range(segments):
                    j = (i + 1) % segments
                    self.face((prev[i], prev[j], ring[j], ring[i]), color)
            prev = ring
        self.face(prev, rings[-1][2])

    def rod(self, a, b, radius, color):
        # Orthogonal cylinder around a segment in physical model space.
        def physical(p):
            return (p[0] * self.width * X_STEP, p[1] * self.depth * X_STEP, p[2])

        def norm(v):
            n = math.sqrt(sum(c * c for c in v))
            return tuple(c / n for c in v)

        def cross(u, v):
            return (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])

        pa, pb = physical(a), physical(b)
        axis = norm(tuple(y - x for x, y in zip(pa, pb)))
        u = norm(cross(axis, (0, 0, 1) if abs(axis[2]) < 0.95 else (1, 0, 0)))
        v = cross(axis, u)
        rings = []
        for p in [pa, pb]:
            circle = []
            for i in range(6):
                t = TAU * i / 6
                x, y, z = [p[j] + radius * (u[j] * math.cos(t) + v[j] * math.sin(t)) for j in range(3)]
                circle.append((x / (self.width * X_STEP), y / (self.depth * X_STEP), z))
            rings.append(circle)
        for i in range(6):
            j = (i + 1) % 6
            self.face((rings[0][i], rings[0][j], rings[1][j], rings[1][i]), color)
        self.face(rings[1], color)


def turn_xy(x, y, turn):
    return ((x, y), (-y, x), (-x, -y), (y, -x))[turn]


def render(model, turn, seat_height=None):
    image = Image.new("RGBA", (CELL, CELL))
    pixels = image.load()
    depths = [-math.inf] * (CELL * CELL)
    for vertices, material in model.faces:
        texture = patch(material[1:]) if material.startswith("@") else None
        texels = texture.load() if texture else None
        points = []
        for vertex_index, (u, v, z) in enumerate(vertices):
            x, y = turn_xy((u - 0.5) * model.width, (v - 0.5) * model.depth, turn)
            points.append(
                (
                    PIVOT[0] + (x - y) * X_STEP,
                    PIVOT[1] + (x + y) * Y_STEP - z,
                    (x + y) * X_STEP + z,
                    u * model.width * X_STEP,
                    v * model.depth * X_STEP,
                    z,
                    int(vertex_index in (1, 2)),
                    int(vertex_index in (2, 3)),
                )
            )
        # Light the actual face in view space; all four angles share the same window light.
        a, b, c = points[:3]
        e = tuple(b[i] - a[i] for i in range(3))
        f = tuple(c[i] - a[i] for i in range(3))
        det = e[0] * f[1] - e[1] * f[0]
        if abs(det) < 1e-8:
            continue
        dzdx = (e[2] * f[1] - e[1] * f[2]) / det
        dzdy = (e[0] * f[2] - e[2] * f[0]) / det
        light = round(88 + (13 * dzdx + 18 * dzdy) / math.sqrt(1 + dzdx * dzdx + dzdy * dzdy))
        for i in range(1, len(points) - 1):
            tri = (a, points[i], points[i + 1])
            p, q, r = tri
            dx1, dy1 = q[0] - p[0], q[1] - p[1]
            dx2, dy2 = r[0] - p[0], r[1] - p[1]
            area = dx1 * dy2 - dx2 * dy1
            if abs(area) < 1e-8:
                continue
            x0, x1 = math.floor(min(t[0] for t in tri)), math.ceil(max(t[0] for t in tri))
            y0, y1 = math.floor(min(t[1] for t in tri)), math.ceil(max(t[1] for t in tri))
            if x0 < 0 or y0 < 0 or x1 > CELL or y1 > CELL:
                raise ValueError(f"Furniture outside baking frame: {tri}")
            for py in range(y0, y1):
                sy = py + 0.5 - p[1]
                for px in range(x0, x1):
                    sx = px + 0.5 - p[0]
                    u = (sx * dy2 - sy * dx2) / area
                    v = (sy * dx1 - sx * dy1) / area
                    if min(u, v, 1 - u - v) < -1e-7:
                        continue
                    depth = p[2] + u * (q[2] - p[2]) + v * (r[2] - p[2])
                    ix = py * CELL + px
                    if depth + 1e-6 < depths[ix]:
                        continue
                    depths[ix] = depth
                    if texels is not None:
                        coords = [
                            min(95, max(0, int(96 * (p[k] + u * (q[k] - p[k]) + v * (r[k] - p[k])))))
                            for k in (6, 7)
                        ]
                        rgb = texels[tuple(coords)]
                        pixels[px, py] = tuple(
                            min(255, int(value * (0.58 + light * 0.0053))) for value in rgb
                        ) + (255,)
                        continue
                    x, y, z = [p[k] + u * (q[k] - p[k]) + v * (r[k] - p[k]) for k in (3, 4, 5)]
                    detail = 0
                    if material in ("oak", "wood", "walnut", "inlay"):
                        grain = math.sin(x * 0.17 + y * 0.045 + z * 0.12)
                        detail = round(3 * grain) + (
                            3 if int(y * 1.4 + grain * 1.3 + z * 0.5) % 7 == 0 else 0
                        )
                    elif material in ("wine", "silk", "plum", "night"):
                        detail = 3 if (int(x * 0.8) + int(y * 0.8) + int(z * 0.8)) % 4 == 0 else 0
                    elif material in ("ice", "ice_light", "blue_ice", "deep_ice"):
                        detail = round(14 * math.sin(x * .77 - y * .41 + z * .65))
                        if int(x * 1.8 - y * .37 + z * .63) % 11 < 2:
                            detail += 36
                    elif material in ("gold", "brass", "silver", "glass"):
                        detail = 8 if int(x - y + z * 0.6) % 13 < 3 else 0
                    pixels[px, py] = shade(material, light + detail)
    box = image.getbbox()
    if not box:
        raise ValueError("Empty furniture frame")
    if seat_height is not None:
        # Remove geometry behind the seated torso plane, and below its hip.
        for py in range(box[1], box[3]):
            for px in range(box[0], box[2]):
                depth = depths[py*CELL+px]
                if not math.isfinite(depth):
                    continue
                horizontal = (depth + py + .5 - PIVOT[1]) / (1 + Y_STEP / X_STEP)
                if horizontal <= 1 or depth-horizontal < seat_height+0.5:
                    pixels[px,py] = (0,0,0,0)
    return image.crop(box), [PIVOT[0] - box[0], PIVOT[1] - box[1]]
