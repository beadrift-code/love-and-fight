#!/usr/bin/env python3
"""
Unified 32-Color 'Dark Moon Abyss' Pixel Art Generator for Love and Fight.
Every single tile, character, portrait, monster, furniture piece, Tarkov multi-cell item,
parallax backdrop, and UI frame uses the exact same 32-color dark-fantasy palette
and #100c16 1px crisp pixel outline.
"""
import math
import os
import random
from PIL import Image, ImageDraw

BASE_DIR = "/Users/libenshi/Desktop/godot/love_and_fight/assets/sprites"

# ==============================================================================
# LOCKED 32-COLOR "DARK MOON ABYSS" PALETTE
# ==============================================================================
PAL = {
    "TRANSPARENT": (0, 0, 0, 0),
    "INK":      (16, 12, 22, 255),    # #100c16 Universal 1px dark outline
    "VOID_1":   (24, 19, 34, 255),    # #181322 Deepest cave/sky night
    "VOID_2":   (34, 27, 48, 255),    # #221b30 Mid night backdrop
    "VOID_3":   (46, 37, 64, 255),    # #2e2540 Far mountain / bg wall dark
    "STONE_D":  (56, 53, 74, 255),    # #38354a Gothic stone shadow
    "STONE_M":  (81, 78, 104, 255),   # #514e68 Gothic stone mid
    "STONE_L":  (114, 112, 140, 255), # #72708c Gothic stone light
    "STONE_H":  (156, 154, 181, 255), # #9c9ab5 Silver / steel highlight
    "DIRT_D":   (61, 40, 36, 255),    # #3d2824 Deep earth / dark oak shadow
    "DIRT_M":   (89, 59, 49, 255),    # #593b31 Rich soil / dark wood mid
    "DIRT_L":   (122, 84, 66, 255),   # #7a5442 Earth light / plank
    "WOOD_H":   (161, 116, 86, 255),  # #a17456 Warm wood / copper highlight
    "CRIM_D":   (79, 20, 36, 255),    # #4f1424 Dark blood / velvet shadow
    "CRIM_M":   (130, 29, 50, 255),   # #821d32 Crimson velvet mid
    "CRIM_L":   (186, 45, 66, 255),   # #ba2d42 Bright crimson / ruby
    "CRIM_H":   (232, 93, 104, 255),  # #e85d68 Rose / blush / blood glow
    "GLOW_D":   (30, 59, 82, 255),    # #1e3b52 Deep dungeon slate-teal
    "GLOW_M":   (45, 104, 133, 255),  # #2d6885 Fungal / mithril teal
    "GLOW_L":   (73, 166, 191, 255),  # #49a6bf Bioluminescent cyan
    "GLOW_H":   (140, 230, 235, 255), # #8ce6eb Bright soul-cyan specular
    "MYST_M":   (107, 63, 160, 255),  # #6b3fa0 Arcane violet mid
    "MYST_L":   (158, 104, 212, 255), # #9e68d4 Arcane lavender light
    "MYST_H":   (207, 168, 245, 255), # #cfa8f5 Starlight lilac
    "GOLD_D":   (110, 74, 30, 255),   # #6e4a1e Tarnished bronze
    "GOLD_M":   (168, 117, 44, 255),  # #a8752c Antique brass / gold mid
    "GOLD_L":   (219, 169, 72, 255),  # #dba948 Bright gold / torch flame
    "GOLD_H":   (250, 224, 120, 255), # #fae078 Candle core / coin shine
    "BONE_D":   (135, 125, 130, 255), # #877d82 Ash bone / hair shadow
    "BONE_M":   (184, 174, 178, 255), # #b8aeb2 Pale bone / silver hair mid
    "BONE_L":   (222, 213, 216, 255), # #ded5d8 Porcelain vampire skin / silver light
    "WHITE_H":  (247, 242, 245, 255), # #f7f2f5 Pure moonlit catchlight
    "MOSS_D":   (36, 66, 52, 255),    # #244234 Night moss shadow
    "MOSS_L":   (70, 120, 86, 255),   # #467856 Night moss highlight
}


def new_img(w: int, h: int, bg=(0, 0, 0, 0)) -> Image.Image:
    return Image.new("RGBA", (w, h), bg)


def px(img: Image.Image, x: int, y: int, col):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), PAL[col] if isinstance(col, str) else col)


def rect(img: Image.Image, x: int, y: int, w: int, h: int, col):
    c = PAL[col] if isinstance(col, str) else col
    for yy in range(max(0, y), min(img.height, y + h)):
        for xx in range(max(0, x), min(img.width, x + w)):
            img.putpixel((xx, yy), c)


def hline(img: Image.Image, x: int, y: int, length: int, col):
    rect(img, x, y, length, 1, col)


def vline(img: Image.Image, x: int, y: int, length: int, col):
    rect(img, x, y, 1, length, col)


def circle_fill(img: Image.Image, cx: int, cy: int, r: float, col):
    c = PAL[col] if isinstance(col, str) else col
    ir = int(math.ceil(r))
    for yy in range(cy - ir, cy + ir + 1):
        for xx in range(cx - ir, cx + ir + 1):
            if (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r:
                px(img, xx, yy, c)


def add_outline(img: Image.Image, outline_col="INK") -> Image.Image:
    """Adds a crisp 1px pixel-art outline around all opaque pixels inside img."""
    oc = PAL[outline_col] if isinstance(outline_col, str) else outline_col
    out = img.copy()
    src = img.load()
    dst = out.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        dst[x, y] = oc
                        break
    return out


# ==============================================================================
# 1. TILESET ATLAS (16x8 tiles of 16x16 = 256x128)
# ==============================================================================
# Tile indices (col, row):
# Row 0 (Terrain solids):
#  (0,0) GRASS_TOP      (1,0) DIRT           (2,0) CAVERN_STONE   (3,0) MOSS_COBBLE
#  (4,0) MANOR_BRICK    (5,0) DUNGEON_BRICK  (6,0) FUNGAL_ROCK    (7,0) ABYSS_OBSIDIAN
#  (8,0) WOOD_PLATFORM  (9,0) BEDROCK        (10,0) SPIKE_TRAP    (11,0) WOOD_BEAM
# Row 1 (Ores embedded in rock):
#  (0,1) ORE_COPPER     (1,1) ORE_IRON       (2,1) ORE_MITHRIL    (3,1) ORE_GOLD
#  (4,1) ORE_BLOODSTONE (5,1) TORCH_TILE     (6,1) LANTERN_TILE   (7,1) ROPE_TILE
# Row 2 (Background Walls - darker moodier versions for interiors & caves):
#  (0,2) BG_MANOR_STONE (1,2) BG_CRIMSON_VELVET (2,2) BG_DARK_TIMBER (3,2) BG_CAVE_EARTH
#  (4,2) BG_CAVE_ROCK   (5,2) BG_DUNGEON_WALL   (6,2) BG_ALCH_WALL   (7,2) BG_ASTRAL_WALL
# Row 3 (Mining Cracks 0..3 & Decor):
#  (0,3) CRACK_1        (1,3) CRACK_2        (2,3) CRACK_3        (3,3) CRACK_4

def make_rock_base(rng: random.Random, dark: str, mid: str, light: str, hi: str = None) -> Image.Image:
    t = new_img(16, 16, PAL[mid])
    # Organic Terraria-style clustered stone facets
    for _ in range(5):
        cx, cy = rng.randint(1, 13), rng.randint(1, 13)
        rw, rh = rng.randint(3, 5), rng.randint(2, 4)
        rect(t, cx, cy, rw, rh, light)
        hline(t, cx, cy + rh, rw, dark)
        vline(t, cx + rw, cy, rh, dark)
    for _ in range(14):
        px(t, rng.randint(0, 15), rng.randint(0, 15), dark)
    if hi:
        for _ in range(5):
            px(t, rng.randint(1, 14), rng.randint(1, 14), hi)
    # Subtle 1px mortar/edge shading so tiles read crisply while tiling cleanly
    for x in range(16):
        if x % 3 == 0:
            px(t, x, 15, dark)
        if x % 4 == 1:
            px(t, x, 0, light)
    return t


def make_brick_tile(rng: random.Random, mortar: str, dark: str, mid: str, light: str, hi: str) -> Image.Image:
    t = new_img(16, 16, PAL[mid])
    # Two rows of cut gothic bricks (8px tall each), staggered joints
    hline(t, 0, 0, 16, light)
    hline(t, 0, 7, 16, mortar)
    hline(t, 0, 8, 16, light)
    hline(t, 0, 15, 16, mortar)
    vline(t, 7, 0, 7, mortar)
    vline(t, 15, 0, 7, mortar)
    vline(t, 3, 8, 7, mortar)
    vline(t, 11, 8, 7, mortar)
    # Brick bevels & texture speckles
    vline(t, 0, 1, 6, hi)
    vline(t, 8, 1, 6, hi)
    vline(t, 4, 9, 6, hi)
    vline(t, 12, 9, 6, hi)
    hline(t, 1, 6, 6, dark)
    hline(t, 9, 6, 6, dark)
    hline(t, 5, 14, 6, dark)
    for _ in range(10):
        x, y = rng.randint(0, 15), rng.randint(0, 15)
        if y not in (7, 15):
            px(t, x, y, rng.choice([dark, light]))
    return t


def stamp_ore(base: Image.Image, rng: random.Random, ore_d: str, ore_l: str, ore_h: str) -> Image.Image:
    t = base.copy()
    clusters = [(3, 4), (10, 5), (6, 11), (11, 11)]
    for cx, cy in clusters:
        rect(t, cx, cy, 3, 2, ore_l)
        px(t, cx - 1, cy + 1, ore_d)
        px(t, cx + 1, cy + 2, ore_d)
        px(t, cx + 2, cy + 1, ore_d)
        px(t, cx, cy, ore_h)
        px(t, cx - 1, cy, "INK")
        px(t, cx + 3, cy + 1, "INK")
    return t


def build_tileset():
    atlas = new_img(256, 128)
    rng = random.Random(42077)

    def put_tile(col: int, row: int, tile: Image.Image):
        atlas.paste(tile, (col * 16, row * 16))

    # (1,0) DIRT
    dirt = make_rock_base(rng, "DIRT_D", "DIRT_M", "DIRT_L", "WOOD_H")
    put_tile(1, 0, dirt)

    # (0,0) GRASS_TOP (Moonlit dark moss turf over rich dirt)
    grass = dirt.copy()
    rect(grass, 0, 0, 16, 4, "MOSS_D")
    hline(grass, 0, 0, 16, "INK")
    hline(grass, 0, 1, 16, "MOSS_L")
    for x in range(16):
        drip = 3 + ((x * 7 + 3) % 3)
        vline(grass, x, 2, drip, "MOSS_D")
        if x % 3 == 0:
            px(grass, x, 1, "GLOW_L")  # Tiny moon-dew glint
        if x % 2 == 1:
            px(grass, x, 2, "MOSS_L")
    put_tile(0, 0, grass)

    # (2,0) CAVERN_STONE
    stone = make_rock_base(rng, "VOID_3", "STONE_D", "STONE_M", "STONE_L")
    put_tile(2, 0, stone)

    # (3,0) MOSS_COBBLE
    moss_cob = make_brick_tile(rng, "VOID_2", "STONE_D", "STONE_M", "STONE_L", "MOSS_L")
    for x in (2, 3, 9, 10, 13):
        px(moss_cob, x, 7, "MOSS_D")
        px(moss_cob, x, 6, "MOSS_L")
    put_tile(3, 0, moss_cob)

    # (4,0) MANOR_BRICK (Crisp Gothic Manor stone cut brick)
    manor_brick = make_brick_tile(rng, "INK", "STONE_D", "STONE_M", "STONE_L", "STONE_H")
    put_tile(4, 0, manor_brick)

    # (5,0) DUNGEON_BRICK (Hard sealed Layer 2 cyan-slate brick)
    dung_brick = make_brick_tile(rng, "INK", "VOID_2", "GLOW_D", "GLOW_M", "GLOW_L")
    put_tile(5, 0, dung_brick)

    # (6,0) FUNGAL_ROCK (Bioluminescent Layer 2 cavern stone)
    fungal = make_rock_base(rng, "VOID_2", "GLOW_D", "STONE_D", "GLOW_M")
    for vx, vy in [(2, 3), (3, 4), (4, 4), (10, 9), (11, 10), (12, 10), (7, 13)]:
        px(fungal, vx, vy, "GLOW_L")
    px(fungal, 3, 3, "GLOW_H")
    px(fungal, 11, 9, "GLOW_H")
    put_tile(6, 0, fungal)

    # (7,0) ABYSS_OBSIDIAN (Layer 3 dark volcanic crimson-veined rock)
    abyss = make_rock_base(rng, "INK", "VOID_1", "VOID_3", "CRIM_D")
    for vx, vy in [(3, 5), (4, 6), (5, 6), (11, 3), (12, 4), (9, 12), (10, 13)]:
        px(abyss, vx, vy, "CRIM_L")
    px(abyss, 4, 5, "CRIM_H")
    px(abyss, 10, 12, "GOLD_L")
    put_tile(7, 0, abyss)

    # (8,0) WOOD_PLATFORM (Jump-through 16x16 platform, top 5px solid look + carved brackets)
    plat = new_img(16, 16)
    hline(plat, 0, 0, 16, "INK")
    hline(plat, 0, 1, 16, "WOOD_H")
    hline(plat, 0, 2, 16, "DIRT_L")
    hline(plat, 0, 3, 16, "DIRT_M")
    hline(plat, 0, 4, 16, "INK")
    for bx in (2, 13):
        vline(plat, bx, 5, 3, "STONE_M")
        px(plat, bx, 1, "GOLD_L")  # Brass rivet
        px(plat, bx, 8, "INK")
    vline(plat, 7, 1, 3, "DIRT_D")
    put_tile(8, 0, plat)

    # (9,0) BEDROCK (Unbreakable abyss border)
    bed = make_rock_base(rng, "INK", "VOID_1", "VOID_2", "STONE_D")
    for x in range(0, 16, 4):
        px(bed, x, x, "INK")
        px(bed, 15 - x, x, "INK")
    put_tile(9, 0, bed)

    # (10,0) SPIKE_TRAP (Iron dungeon floor spikes)
    spk = new_img(16, 16)
    rect(spk, 0, 13, 16, 3, "STONE_D")
    hline(spk, 0, 12, 16, "INK")
    hline(spk, 0, 15, 16, "INK")
    for sx in (2, 6, 10, 14):
        vline(spk, sx, 4, 9, "STONE_L")
        vline(spk, sx - 1, 7, 6, "STONE_M")
        vline(spk, sx + 1, 7, 6, "STONE_D")
        px(spk, sx, 3, "WHITE_H")
        px(spk, sx - 1, 6, "INK")
        px(spk, sx + 1, 6, "INK")
    put_tile(10, 0, spk)

    # (11,0) WOOD_BEAM (Support pillar)
    beam = new_img(16, 16)
    rect(beam, 3, 0, 10, 16, "DIRT_M")
    vline(beam, 3, 0, 16, "INK")
    vline(beam, 12, 0, 16, "INK")
    vline(beam, 4, 0, 16, "WOOD_H")
    vline(beam, 5, 0, 16, "DIRT_L")
    vline(beam, 11, 0, 16, "DIRT_D")
    hline(beam, 3, 7, 10, "STONE_D")
    px(beam, 5, 7, "GOLD_L")
    px(beam, 10, 7, "GOLD_L")
    put_tile(11, 0, beam)

    # Row 1: Ores & Placeable tiles
    put_tile(0, 1, stamp_ore(stone, rng, "DIRT_M", "WOOD_H", "GOLD_L"))      # ORE_COPPER
    put_tile(1, 1, stamp_ore(stone, rng, "STONE_D", "STONE_H", "WHITE_H"))   # ORE_IRON
    put_tile(2, 1, stamp_ore(fungal, rng, "GLOW_M", "GLOW_L", "GLOW_H"))     # ORE_MITHRIL
    put_tile(3, 1, stamp_ore(stone, rng, "GOLD_D", "GOLD_L", "GOLD_H"))      # ORE_GOLD
    put_tile(4, 1, stamp_ore(abyss, rng, "CRIM_M", "CRIM_L", "CRIM_H"))      # ORE_BLOODSTONE

    # (5,1) TORCH_TILE
    torch = new_img(16, 16)
    vline(torch, 7, 7, 7, "DIRT_L")
    vline(torch, 8, 7, 7, "DIRT_D")
    rect(torch, 6, 6, 4, 2, "STONE_M")
    rect(torch, 6, 3, 4, 3, "CRIM_L")
    rect(torch, 7, 2, 2, 3, "GOLD_L")
    px(torch, 7, 1, "GOLD_H")
    px(torch, 7, 3, "WHITE_H")
    torch = add_outline(torch)
    put_tile(5, 1, torch)

    # (6,1) LANTERN_TILE
    lant = new_img(16, 16)
    vline(lant, 7, 0, 3, "STONE_M")
    rect(lant, 5, 3, 6, 2, "STONE_D")
    rect(lant, 5, 5, 6, 6, "GOLD_L")
    rect(lant, 6, 6, 4, 4, "GOLD_H")
    rect(lant, 5, 11, 6, 2, "STONE_D")
    lant = add_outline(lant)
    put_tile(6, 1, lant)

    # (7,1) ROPE_TILE (Climbable vertical mine rope)
    rope = new_img(16, 16)
    for ry in range(0, 16, 2):
        px(rope, 7, ry, "WOOD_H")
        px(rope, 8, ry, "DIRT_L")
        px(rope, 7, ry + 1, "DIRT_L")
        px(rope, 8, ry + 1, "DIRT_M")
    rope = add_outline(rope)
    put_tile(7, 1, rope)

    # Row 2: Background Walls (subdued contrast so foreground sprites pop 100%)
    bg_manor = make_brick_tile(rng, "VOID_1", "VOID_2", "VOID_3", "STONE_D", "STONE_M")
    put_tile(0, 2, bg_manor)

    # (1,2) BG_CRIMSON_VELVET (Vivian's Gothic Crimson wallpaper + dark wainscoting)
    bg_crim = new_img(16, 16, PAL["CRIM_D"])
    for y in range(0, 16, 4):
        for x in range((y // 2) % 4, 16, 4):
            px(bg_crim, x, y, "CRIM_M")
            px(bg_crim, (x + 1) % 16, (y + 1) % 16, "VOID_2")
    vline(bg_crim, 0, 0, 16, "VOID_2")
    hline(bg_crim, 0, 15, 16, "VOID_1")
    put_tile(1, 2, bg_crim)

    # (2,2) BG_DARK_TIMBER
    bg_wood = new_img(16, 16, PAL["DIRT_D"])
    for x in (0, 4, 8, 12):
        vline(bg_wood, x, 0, 16, "VOID_1")
        vline(bg_wood, x + 1, 0, 16, "DIRT_M")
    put_tile(2, 2, bg_wood)

    # (3,2) BG_CAVE_EARTH & (4,2) BG_CAVE_ROCK & (5,2) BG_DUNGEON_WALL
    put_tile(3, 2, make_rock_base(rng, "VOID_1", "VOID_2", "DIRT_D"))
    put_tile(4, 2, make_rock_base(rng, "INK", "VOID_1", "VOID_2", "VOID_3"))
    put_tile(5, 2, make_brick_tile(rng, "INK", "VOID_1", "VOID_2", "GLOW_D", "VOID_3"))
    put_tile(6, 2, make_brick_tile(rng, "VOID_1", "VOID_2", "MOSS_D", "GLOW_D", "GLOW_M"))
    put_tile(7, 2, make_brick_tile(rng, "VOID_1", "VOID_2", "VOID_3", "MYST_M", "MYST_L"))

    # Row 3: Mining Cracks 1..4
    for stage in range(4):
        cr = new_img(16, 16)
        pts = [(7, 7), (8, 8), (6, 8), (8, 6)]
        if stage >= 1:
            pts += [(5, 6), (9, 9), (6, 10), (10, 5), (4, 9)]
        if stage >= 2:
            pts += [(3, 4), (11, 11), (4, 12), (12, 4), (7, 3), (8, 12)]
        if stage >= 3:
            pts += [(2, 3), (13, 12), (2, 13), (13, 3), (7, 1), (9, 14), (1, 8), (14, 7)]
        for x, y in pts:
            px(cr, x, y, "INK")
            if stage >= 2 and (x + y) % 2 == 0:
                px(cr, min(15, x + 1), y, "WHITE_H")
        put_tile(stage, 3, cr)

    atlas.save(f"{BASE_DIR}/tiles/tileset_atlas.png")


# ==============================================================================
# 2. PARALLAX BACKGROUNDS (640x360)
# ==============================================================================
def build_backgrounds():
    # Daytime Surface: Dark-Fantasy Dusk/Moonlit Gothic Valley (640x360)
    sky = new_img(640, 360, PAL["VOID_1"])
    # Banded pixel sky gradient
    bands = [
        (0, 75, "VOID_1"),
        (75, 145, "VOID_2"),
        (145, 220, "VOID_3"),
        (220, 290, "STONE_D"),
        (290, 360, "VOID_2"),
    ]
    for y0, y1, col in bands:
        rect(sky, 0, y0, 640, y1 - y0, col)
        # Dither seam
        if y0 > 0:
            prev_col = bands[bands.index((y0, y1, col)) - 1][2]
            for x in range(0, 640, 2):
                px(sky, x + (y0 % 2), y0, prev_col)
                px(sky, x + 1 - (y0 % 2), y0 - 1, col)

    # Stars
    rng = random.Random(901)
    for _ in range(95):
        sx, sy = rng.randint(4, 635), rng.randint(4, 175)
        c = rng.choice(["STONE_L", "MYST_H", "WHITE_H"])
        px(sky, sx, sy, c)
        if rng.random() < 0.22:
            px(sky, sx - 1, sy, "STONE_M")
            px(sky, sx + 1, sy, "STONE_M")
            px(sky, sx, sy - 1, "STONE_M")
            px(sky, sx, sy + 1, "STONE_M")

    # Giant Pale Blood-Tinged Full/Crescent Moon
    mcx, mcy, mr = 495, 76, 34
    circle_fill(sky, mcx, mcy, mr + 4, "VOID_3")
    circle_fill(sky, mcx, mcy, mr, "BONE_L")
    circle_fill(sky, mcx - 4, mcy - 4, mr - 6, "WHITE_H")
    # Moon craters
    circle_fill(sky, mcx + 10, mcy + 6, 7, "BONE_M")
    circle_fill(sky, mcx - 8, mcy + 12, 5, "BONE_M")
    circle_fill(sky, mcx + 6, mcy - 12, 4, "BONE_D")

    # Distant Gothic Cathedral Spires & Jagged Mountain Silhouette
    for x in range(640):
        m_h = int(28 * math.sin(x * 0.014) + 16 * math.cos(x * 0.037) + 210)
        vline(sky, x, m_h, 360 - m_h, "VOID_2")
        if m_h < 205:
            px(sky, x, m_h, "STONE_D")
    # Distant Castle Spire Silhouette on left-center ridge
    spire_x = 180
    for dx in range(-28, 29):
        sh = 165 + abs(dx) * 2
        vline(sky, spire_x + dx, sh, 260 - sh, "VOID_1")
    rect(sky, spire_x - 16, 178, 32, 60, "VOID_1")
    for tx in (spire_x - 14, spire_x, spire_x + 14):
        for h in range(22):
            hline(sky, tx - (22 - h) // 4, 178 - h, max(1, ((22 - h) // 4) * 2 + 1), "VOID_1")
        rect(sky, tx - 1, 186, 2, 4, "GOLD_L")  # Distant lit gothic window!

    # Foreground misty pine forest treeline
    for px_x in range(0, 640, 14):
        th = rng.randint(24, 48)
        base_y = 278
        for y in range(th):
            hw = (y // 3) + 1
            hline(sky, px_x - hw, base_y - th + y, hw * 2 + 1, "INK" if y > th // 2 else "VOID_1")

    sky.save(f"{BASE_DIR}/backgrounds/bg_day_sky.png")

    # Underground Cavern Parallax (640x360)
    cave = new_img(640, 360, PAL["VOID_1"])
    for y in range(0, 360, 4):
        col = "VOID_1" if y < 180 else "INK"
        rect(cave, 0, y, 640, 4, col)
    # Distant subterranean arches & stalactite columns
    for col_x in range(30, 640, 76):
        w = rng.randint(14, 26)
        rect(cave, col_x, 0, w, 360, "VOID_2")
        vline(cave, col_x, 0, 360, "VOID_3")
        vline(cave, col_x + w - 1, 0, 360, "INK")
        # Glowing distant crystal cluster
        gy = rng.randint(70, 290)
        rect(cave, col_x + 4, gy, 3, 6, "GLOW_M")
        px(cave, col_x + 5, gy, "GLOW_L")
    cave.save(f"{BASE_DIR}/backgrounds/bg_cave_parallax.png")


# ==============================================================================
# 3. CHARACTERS (32x48 Side-Scroller Sheets, Facing Right by default)
# ==============================================================================
def draw_humanoid_32x48(
    hat_style: str,
    hair_col: tuple,
    coat_cols: tuple,
    accent_col: str,
    step_phase: int = 0,
    jump_state: int = 0,
    female: bool = False,
    bat_wings: bool = False,
    heart_emote: bool = False,
) -> Image.Image:
    """Draws a crisp 32x48 Terraria/Castlevania dark-fantasy side-scroller character."""
    spr = new_img(32, 48)
    bob = -1 if step_phase in (1, 3) else 0
    if jump_state == 1:
        bob = -2
    elif jump_state == 2:
        bob = 0

    cx = 16
    head_y = 11 + bob
    cloak_d, cloak_m, cloak_l = coat_cols
    hd, hm, hl = hair_col

    # Optional cute vampire bat wings behind back
    if bat_wings:
        wy = 24 + bob
        flap = -1 if step_phase in (1, 2) else 0
        for dx, dy in [(-6, 0), (-7, -1), (-8, -2), (-9, -3), (-10, -3), (-11, -2),
                       (-7, 0), (-8, 0), (-9, 0), (-10, 1), (-8, 2)]:
            px(spr, cx + dx, wy + dy + flap, "CRIM_D" if dx < -8 else "VOID_3")
        px(spr, cx - 10, wy - 4 + flap, "CRIM_L")

    # Dynamic flowing back cloak / hair
    cape_shift = -2 if (step_phase in (1, 2) or jump_state != 0) else 0
    if not female:
        for dy in range(18):
            y = 22 + bob + dy
            w = 5 + dy // 3
            sx = cx - 4 + (cape_shift if dy > 6 else cape_shift // 2)
            hline(spr, sx - w // 2, y, w, cloak_d)
            if dy > 14 and (sx + dy) % 2 == 0:
                px(spr, sx - w // 2, y, "TRANSPARENT")  # Tattered hunter cloak hem
    else:
        # Flowing back silver hair cascading to waist
        for dy in range(16):
            hline(spr, cx - 7 + (cape_shift if dy > 8 else 0), head_y + 4 + dy, 5, hd)
            hline(spr, cx - 6 + (cape_shift if dy > 8 else 0), head_y + 4 + dy, 3, hm)

    # Legs / Boots / Gothic Bustle Dress
    leg_y = 34 + bob
    if female:
        for dy in range(11):
            sw = 4 + (dy * 5) // 10
            y = 32 + bob + dy
            hline(spr, cx - sw, y, sw * 2 + 1, cloak_m)
            hline(spr, cx - sw + 2, y, sw + 1, cloak_l)
            vline(spr, cx - sw, y, 1, cloak_d)
            # Center black corset apron panel
            hline(spr, cx - 1, y, 3, "VOID_2")
        # White ruffled petticoat lace hem
        for lx in range(cx - 8, cx + 9):
            px(spr, lx, 43 + bob, "WHITE_H" if lx % 2 == 0 else accent_col)
        # Dainty heeled boots
        loff = -1 if step_phase == 1 else (1 if step_phase == 3 else 0)
        rect(spr, cx - 3 + loff, 44, 2, 3, "VOID_2")
        rect(spr, cx + 1 - loff, 44, 2, 3, "VOID_2")
    else:
        l_off = [-2, -4, 0, 3][step_phase % 4] if jump_state == 0 else (-3 if jump_state == 1 else 2)
        r_off = [2, 4, 0, -2][step_phase % 4] if jump_state == 0 else (3 if jump_state == 1 else -1)
        # Back leg & cuffed boot
        rect(spr, cx + l_off - 1, leg_y, 3, 7, "VOID_3")
        rect(spr, cx + l_off - 1, leg_y + 6, 4, 2, "DIRT_L")
        rect(spr, cx + l_off - 1, leg_y + 8, 4, 3, "DIRT_D")
        # Front leg & cuffed boot
        rect(spr, cx + r_off - 1, leg_y, 3, 7, "STONE_D")
        rect(spr, cx + r_off - 1, leg_y + 6, 4, 2, "WOOD_H")
        rect(spr, cx + r_off - 1, leg_y + 8, 5, 3, "DIRT_M")
        px(spr, cx + r_off + 3, leg_y + 9, "WOOD_H")

    # Torso / Tailored Coat or Corset
    tw = 7 if female else 9
    tx = cx - tw // 2
    rect(spr, tx, 22 + bob, tw, 12, cloak_m)
    rect(spr, tx + 2, 22 + bob, tw - 3, 11, cloak_l)
    vline(spr, tx, 22 + bob, 12, cloak_d)
    # Shoulder Mantel / Collar
    hline(spr, tx - 1, 22 + bob, tw + 2, cloak_l if not female else "WHITE_H")
    hline(spr, tx - 1, 23 + bob, tw + 2, cloak_m if not female else cloak_l)
    # Belt & Brass Buckle
    hline(spr, tx, 30 + bob, tw, "DIRT_D")
    rect(spr, cx + 1, 30 + bob, 2, 2, "GOLD_L")
    # Cravat / Ruby Brooch
    rect(spr, cx + 1, 23 + bob, 2, 4, accent_col)
    px(spr, cx + 1, 23 + bob, "WHITE_H")

    # Rounded Terraria-style Head (10x10 with soft corners!)
    rect(spr, cx - 4, head_y + 1, 9, 9, "BONE_L")
    hline(spr, cx - 3, head_y, 7, "BONE_L")
    hline(spr, cx - 3, head_y + 10, 7, "BONE_M")
    vline(spr, cx - 4, head_y + 2, 7, "BONE_M")

    # Expressive 2px tall eyes facing right
    eye_c = "CRIM_L" if bat_wings else "INK"
    vline(spr, cx + 1, head_y + 5, 2, eye_c)
    vline(spr, cx + 4, head_y + 5, 2, eye_c)
    px(spr, cx + 1, head_y + 4, "WHITE_H")
    if female:
        px(spr, cx, head_y + 7, "CRIM_H")

    # Layered Hair & Forehead Fringe Bangs (eliminates bare blocky forehead!)
    hline(spr, cx - 4, head_y - 1, 9, hl)
    rect(spr, cx - 5, head_y, 10, 3, hm)
    hline(spr, cx - 4, head_y, 8, hl)
    # Cute bangs tufts across forehead
    px(spr, cx - 1, head_y + 3, hm)
    px(spr, cx + 2, head_y + 3, hl)
    px(spr, cx + 4, head_y + 3, hm)
    vline(spr, cx - 5, head_y + 1, 8, hm)
    vline(spr, cx - 6, head_y + 2, 7, hd)

    if female:
        # Foreground silver ringlet curl + crimson rose ribbon
        for ry in range(11):
            px(spr, cx - 3 - (ry % 2), head_y + 6 + ry, hl if ry % 3 != 2 else hm)
            px(spr, cx - 2 - (ry % 2), head_y + 6 + ry, "WHITE_H" if ry % 4 == 0 else hl)
        rect(spr, cx - 5, head_y, 3, 3, "CRIM_L")
        px(spr, cx - 4, head_y, "CRIM_H")

    # Hat / Headgear
    if hat_style == "hunter":
        # Iconic Bloodborne/Gothic Hunter Wide-Brim Tricorn Hat
        hline(spr, cx - 8, head_y + 1, 17, "INK")
        hline(spr, cx - 8, head_y, 17, "VOID_2")
        hline(spr, cx - 6, head_y - 1, 13, "CRIM_M")
        px(spr, cx + 2, head_y - 1, "GOLD_L")
        rect(spr, cx - 5, head_y - 4, 10, 3, "VOID_2")
        hline(spr, cx - 3, head_y - 5, 6, "STONE_D")
        hline(spr, cx - 2, head_y - 5, 4, "STONE_M")
    elif hat_style == "smith":
        rect(spr, cx - 5, head_y - 2, 10, 4, "STONE_M")
        hline(spr, cx - 4, head_y - 2, 8, "STONE_H")
        rect(spr, cx, head_y + 7, 6, 6, "WOOD_H")
        rect(spr, cx + 1, head_y + 8, 4, 6, "DIRT_L")
    elif hat_style == "alchemist":
        rect(spr, cx - 6, head_y - 3, 12, 5, "MYST_M")
        hline(spr, cx - 4, head_y - 4, 8, "MYST_L")
        vline(spr, cx - 6, head_y + 1, 9, "VOID_3")
        rect(spr, cx + 1, head_y + 4, 4, 2, "GLOW_H")

    # Front Arm & Gloved Hand
    arm_swing = [-1, 1, 0, -1][step_phase % 4]
    rect(spr, cx - 1 + arm_swing, 24 + bob, 3, 6, cloak_l)
    rect(spr, cx + arm_swing, 30 + bob, 2, 2, "BONE_L" if female else "DIRT_L")

    spr = add_outline(spr)

    if heart_emote:
        hx, hy = 24, 4
        for dx, dy in [(-2, 0), (-1, -1), (0, 0), (1, -1), (2, 0), (-2, 1), (-1, 1), (0, 1), (1, 1), (2, 1), (-1, 2), (0, 2), (1, 2), (0, 3)]:
            px(spr, hx + dx, hy + dy, "CRIM_L")
        px(spr, hx - 1, hy, "CRIM_H")

    return spr


def build_characters():
    # Player Sheet: 8 frames of 32x48 (Idle0, Idle1, Run0..3, Jump, Fall)
    p_sheet = new_img(32 * 8, 48)
    coat = ("VOID_2", "STONE_D", "STONE_M")
    hair = ("DIRT_D", "DIRT_M", "DIRT_L")
    frames = [
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=0),
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=2),
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=0),
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=1),
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=2),
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=3),
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=1, jump_state=1),
        draw_humanoid_32x48("hunter", hair, coat, "CRIM_L", step_phase=3, jump_state=2),
    ]
    for i, fr in enumerate(frames):
        p_sheet.paste(fr, (i * 32, 0))
    p_sheet.save(f"{BASE_DIR}/characters/player_sheet.png")

    # Monster Girl 1: Vivian (Nightborn Vampire Noblewoman) - 4 frames (Idle0, Idle1, Walk, Happy Heart)
    v_sheet = new_img(32 * 4, 48)
    v_hair = ("BONE_D", "BONE_M", "WHITE_H")
    v_dress = ("CRIM_D", "CRIM_M", "CRIM_L")
    v_frames = [
        draw_humanoid_32x48("none", v_hair, v_dress, "GOLD_L", step_phase=0, female=True, bat_wings=True),
        draw_humanoid_32x48("none", v_hair, v_dress, "GOLD_L", step_phase=2, female=True, bat_wings=True),
        draw_humanoid_32x48("none", v_hair, v_dress, "GOLD_L", step_phase=1, female=True, bat_wings=True),
        draw_humanoid_32x48("none", v_hair, v_dress, "GOLD_L", step_phase=0, female=True, bat_wings=True, heart_emote=True),
    ]
    for i, fr in enumerate(v_frames):
        v_sheet.paste(fr, (i * 32, 0))
    v_sheet.save(f"{BASE_DIR}/characters/girl_vivian_sheet.png")

    # 4 Additional Monster Girls (Minimalist Distinct Silhouettes & Palettes)
    for gname, ghair, gdress, gacc, wings in [
        ("girl_arachne_sheet", ("VOID_2", "MYST_M", "MYST_H"), ("VOID_2", "MYST_M", "STONE_M"), "GLOW_H", False),
        ("girl_luna_sheet", ("GLOW_D", "GLOW_L", "GLOW_H"), ("GLOW_D", "GLOW_M", "GLOW_L"), "WHITE_H", False),
        ("girl_ignis_sheet", ("CRIM_D", "CRIM_L", "GOLD_H"), ("VOID_2", "CRIM_M", "GOLD_L"), "GOLD_H", True),
        ("girl_celine_sheet", ("STONE_D", "STONE_H", "WHITE_H"), ("VOID_2", "GLOW_D", "MYST_L"), "GLOW_H", False),
    ]:
        gs = new_img(32 * 4, 48)
        for fi, (sp, ht) in enumerate([(0, False), (2, False), (1, False), (0, True)]):
            gs.paste(draw_humanoid_32x48("none", ghair, gdress, gacc, step_phase=sp, female=True, bat_wings=wings, heart_emote=ht), (fi * 32, 0))
        gs.save(f"{BASE_DIR}/characters/{gname}.png")

    # Shopkeeper NPCs (2 frames each = 64x48)
    for name, hat, hc, cc, acc, fem in [
        ("npc_smith", "smith", ("DIRT_D", "DIRT_M", "WOOD_H"), ("DIRT_D", "DIRT_M", "DIRT_L"), "GOLD_L", False),
        ("npc_carpenter", "none", ("VOID_2", "MYST_M", "MYST_L"), ("VOID_2", "CRIM_D", "STONE_M"), "GOLD_H", True),
        ("npc_alchemist", "alchemist", ("VOID_1", "VOID_2", "STONE_D"), ("VOID_2", "GLOW_D", "GLOW_M"), "GLOW_H", False),
    ]:
        ns = new_img(64, 48)
        ns.paste(draw_humanoid_32x48(hat, hc, cc, acc, step_phase=0, female=fem), (0, 0))
        ns.paste(draw_humanoid_32x48(hat, hc, cc, acc, step_phase=2, female=fem), (32, 0))
        ns.save(f"{BASE_DIR}/characters/{name}.png")


# ==============================================================================
# 4. HIGH-DETAIL 128x160 PIXEL PORTRAIT FOR VIVIAN (4 EXPRESSIONS = 512x160)
# ==============================================================================
def draw_vivian_portrait_frame(expr: int) -> Image.Image:
    """
    expr: 0 = Elegant Normal, 1 = Happy Fanged Smile, 2 = Shy Blush, 3 = Pouty/Displeased
    128x160 pixel bust portrait in locked 32-color Dark-Fantasy palette with balanced anime proportions.
    """
    p = new_img(128, 160, PAL["VOID_1"])

    # Ornate Gothic Arch Portrait Backing
    rect(p, 4, 4, 120, 152, "VOID_2")
    circle_fill(p, 64, 66, 50, "CRIM_D")
    circle_fill(p, 64, 66, 43, "VOID_3")
    for y in range(14, 146, 8):
        for x in range(14 + (y % 16) // 2, 114, 8):
            px(p, x, y, "CRIM_D")

    # Back Flowing Silver-Lavender Hair
    for y in range(24, 154):
        hw = int(35 + 7 * math.sin((y - 24) * 0.05))
        hline(p, 64 - hw, y, hw * 2, "BONE_D")
        hline(p, 64 - hw + 5, y, hw * 2 - 10, "BONE_M")

    # Victorian Off-Shoulder Décolletage, Neck & Gown (drawn cleanly behind chin!)
    # Porcelain shoulders & upper chest (y 103..122)
    for y in range(103, 122):
        sw = 10 + (y - 103) * 2
        sw = min(sw, 34)
        hline(p, 64 - sw, y, sw * 2, "BONE_L")
        px(p, 64 - sw, y, "INK")
        px(p, 64 + sw - 1, y, "INK")
    # Graceful short neck (x 58..69, y 92..106)
    rect(p, 58, 92, 12, 14, "BONE_L")
    vline(p, 57, 93, 12, "INK")
    vline(p, 70, 93, 12, "INK")
    # Soft chin cast shadow on upper neck
    for sy in range(94, 99):
        hline(p, 59, sy, 10, "BONE_M")
    # Subtle collarbone highlights
    hline(p, 50, 111, 8, "WHITE_H")
    hline(p, 70, 111, 8, "WHITE_H")
    hline(p, 52, 112, 6, "BONE_M")
    hline(p, 70, 112, 6, "BONE_M")

    # Crimson Velvet Choker & Ruby Drop Gem (at y=101..104)
    rect(p, 57, 101, 14, 4, "INK")
    rect(p, 58, 102, 12, 2, "CRIM_M")
    circle_fill(p, 64, 105, 4, "GOLD_L")
    circle_fill(p, 64, 105, 2, "CRIM_L")
    px(p, 63, 104, "CRIM_H")

    # Victorian Gothic Corset Gown & Lace Trim (y 114..156)
    for y in range(114, 156):
        dw = min(52, 32 + (y - 114))
        hline(p, 64 - dw, y, dw * 2, "CRIM_D")
        hline(p, 64 - dw + 4, y, dw * 2 - 8, "CRIM_M")
        cw = max(9, 17 - (y - 114) // 4)
        hline(p, 64 - cw, y, cw * 2, "VOID_1")
        vline(p, 64 - cw, y, 1, "GOLD_M")
        vline(p, 64 + cw - 1, y, 1, "GOLD_M")
        if (y - 114) % 6 == 3 and y > 122:
            hline(p, 64 - cw + 3, y, (cw - 3) * 2, "GOLD_L")
    # White Ruffled Lace Bust Trim & Crimson Puff Sleeves
    for lx in range(36, 93, 4):
        circle_fill(p, lx, 115, 3, "WHITE_H")
        px(p, lx, 117, "BONE_M")
    for side in (-1, 1):
        circle_fill(p, 64 + side * 36, 127, 13, "CRIM_M")
        circle_fill(p, 64 + side * 35, 124, 9, "CRIM_L")
        px(p, 64 + side * 33, 121, "CRIM_H")

    # Crown of Silver Hair (drawn BEFORE face so it never cuts off her forehead!)
    circle_fill(p, 64, 44, 30, "BONE_M")
    circle_fill(p, 62, 40, 26, "BONE_L")

    # Pointed Vampire Ears
    for side in (-1, 1):
        ex = 64 + side * 25
        for i in range(8):
            vline(p, ex + side * i, 65 - i // 2, 8 - i, "BONE_L")
            px(p, ex + side * i, 64 - i // 2, "INK")
            px(p, ex + side * i, 73 - i, "BONE_M")

    # Balanced Anime Face Oval (y 40..95, height = 55px, width = 50px)
    for y in range(40, 96):
        dy = y - 40
        if dy < 30:
            fw = 25
        else:
            t = (dy - 30) / 25.0
            fw = max(2, int(round(25 * (1.0 - (t ** 1.65)))))
        hline(p, 64 - fw, y, fw * 2, "BONE_L")
        px(p, 64 - fw, y, "INK")
        px(p, 64 + fw - 1, y, "INK")
        px(p, 64 - fw + 1, y, "BONE_M")
        px(p, 64 + fw - 2, y, "BONE_M")
        if 12 < dy < 36:
            hline(p, 64 - fw + 3, y, 5, "WHITE_H")
    hline(p, 62, 95, 4, "INK")

    # Soft Cheek Blush (y 75..79)
    if expr in (1, 2):
        for side in (-1, 1):
            bx = 64 + side * 14
            for dx in range(-5, 6):
                for dy in range(-2, 3):
                    if dx * dx + dy * dy * 3 <= 24 and ((dx + dy) % 2 == 0 or expr == 2):
                        px(p, bx + dx, 76 + dy, "CRIM_H")
            if expr == 2:
                px(p, bx - 2, 76, "CRIM_L")
                px(p, bx + 1, 76, "CRIM_L")
    else:
        for side in (-1, 1):
            px(p, 64 + side * 15, 76, "CRIM_H")
            px(p, 64 + side * 16, 77, "CRIM_H")

    # Large Expressive Crimson Vampire Eyes (y 63..73)
    for side in (-1, 1):
        ex = 64 + side * 12
        ey = 67
        rect(p, ex - 6, ey - 4, 12, 9, "WHITE_H")
        # Thick upper gothic eyelash arch + winged outer tip
        hline(p, ex - 5, ey - 5, 10, "INK")
        hline(p, ex - 6, ey - 4, 12, "INK")
        px(p, ex + side * 7, ey - 5, "INK")
        px(p, ex + side * 6, ey - 3, "INK")
        hline(p, ex - 3, ey + 5, 6, "BONE_D")  # Subtle lower lid

        shift_x = 1 if expr == 2 else 0
        rect(p, ex - 4 + shift_x, ey - 3, 8, 8, "CRIM_D")
        rect(p, ex - 3 + shift_x, ey - 1, 6, 6, "CRIM_L")
        hline(p, ex - 2 + shift_x, ey + 3, 4, "CRIM_H")
        rect(p, ex - 1 + shift_x, ey - 1, 2, 3, "INK")  # Pupil
        rect(p, ex - 3 + shift_x, ey - 3, 2, 2, "WHITE_H")  # Specular catchlight
        px(p, ex + 2 + shift_x, ey + 2, "WHITE_H")

        # Eyebrows (y 58)
        by = 58
        if expr == 0:
            hline(p, ex - 5, by, 10, "BONE_D")
            hline(p, ex - 4, by - 1, 8, "INK")
        elif expr == 1:
            hline(p, ex - 4, by - 2, 8, "INK")
            px(p, ex - 5, by - 1, "INK")
            px(p, ex + 4, by - 1, "INK")
        elif expr == 2:
            for i in range(9):
                yy = by - (i // 3 if side == -1 else (8 - i) // 3)
                px(p, ex - 4 + i, yy, "INK")
        elif expr == 3:
            for i in range(9):
                yy = by - ((8 - i) // 3 if side == -1 else i // 3)
                px(p, ex - 4 + i, yy + 1, "INK")

    # Delicate Anime Nose (y 77..78)
    px(p, 64, 77, "BONE_D")
    px(p, 63, 78, "BONE_M")

    # Mouth & Cute Vampire Fang (y 84..88 — cleanly above chin y=95!)
    my = 85
    if expr == 0:
        hline(p, 61, my, 6, "CRIM_M")
        px(p, 60, my - 1, "CRIM_M")
        px(p, 67, my - 1, "CRIM_M")
        px(p, 66, my + 1, "WHITE_H")
    elif expr == 1:
        rect(p, 60, my - 1, 8, 4, "CRIM_D")
        rect(p, 61, my + 1, 6, 2, "CRIM_H")
        hline(p, 60, my - 1, 8, "INK")
        px(p, 61, my, "WHITE_H")
        px(p, 66, my, "WHITE_H")
    elif expr == 2:
        for dx, dy in [(-2, 0), (-1, 1), (0, 0), (1, 0), (2, 1), (3, 0)]:
            px(p, 63 + dx, my + dy, "CRIM_M")
    elif expr == 3:
        hline(p, 61, my, 6, "CRIM_M")
        px(p, 60, my + 1, "CRIM_M")
        px(p, 67, my + 1, "CRIM_M")

    # Layered Silver Forehead Fringe Bangs & Side Face-Framing Locks (drawn over forehead y 36..58)
    rect(p, 38, 34, 52, 11, "BONE_M")
    rect(p, 40, 35, 48, 8, "BONE_L")
    for bx, bw, bh in [(38, 9, 23), (47, 8, 13), (54, 7, 16), (61, 7, 15), (68, 7, 13), (75, 7, 15), (81, 9, 23)]:
        for dy in range(bh):
            w = max(1, bw - (dy * bw) // (bh + 2))
            sx = bx + (bw - w) // 2
            hline(p, sx, 41 + dy, w, "BONE_M" if dy > bh - 5 else "BONE_L")
            px(p, sx, 41 + dy, "BONE_D")
            if w > 1:
                px(p, sx + w - 1, 41 + dy, "BONE_D")
            if dy == bh - 1:
                hline(p, sx, 41 + dy, w, "INK")
                hline(p, sx, 42 + dy, w, "BONE_M")  # Soft fringe shadow onto forehead!
    # Angelic Hair Specular Halo Band
    for hx in range(44, 85, 2):
        hy = 34 + abs(hx - 64) // 6
        px(p, hx, hy, "WHITE_H")
        px(p, hx, hy + 1, "WHITE_H")

    # Foreground Gothic Twin-Drill Side Ringlets framing cheeks & shoulders
    for side in (-1, 1):
        rx = 64 + side * 34
        for seg in range(6):
            sy = 54 + seg * 15
            sw = max(5, 11 - seg)
            circle_fill(p, rx, sy, sw, "INK")
            circle_fill(p, rx, sy, sw - 1, "BONE_D")
            circle_fill(p, rx - side, sy - 1, sw - 2, "BONE_M")
            circle_fill(p, rx - side * 2, sy - 2, max(2, sw - 4), "BONE_L")
            px(p, rx - side * 3, sy - 3, "WHITE_H")

    # Gothic Crimson Rose & Bat-Ribbon Hair Clips
    for side in (-1, 1):
        rx = 64 + side * 27
        ry = 39
        circle_fill(p, rx, ry, 7, "INK")
        circle_fill(p, rx, ry, 5, "CRIM_M")
        circle_fill(p, rx - side, ry - 1, 3, "CRIM_L")
        px(p, rx - side, ry - 1, "CRIM_H")
        vline(p, rx + side * 2, ry + 5, 10, "CRIM_M")
        vline(p, rx + side * 3, ry + 6, 9, "CRIM_D")

    # Ornate Gold & Dark-Iron Portrait Frame Border
    rect(p, 0, 0, 128, 2, "INK")
    rect(p, 0, 158, 128, 2, "INK")
    rect(p, 0, 0, 2, 160, "INK")
    rect(p, 126, 0, 2, 160, "INK")
    hline(p, 2, 2, 124, "GOLD_M")
    hline(p, 2, 157, 124, "GOLD_D")
    vline(p, 2, 2, 156, "GOLD_M")
    vline(p, 125, 2, 156, "GOLD_D")
    for cx, cy in [(5, 5), (122, 5), (5, 154), (122, 154)]:
        circle_fill(p, cx, cy, 3, "GOLD_L")
        px(p, cx, cy, "CRIM_L")

    return p


def build_portraits():
    sheet = new_img(128 * 4, 160)
    for i in range(4):
        sheet.paste(draw_vivian_portrait_frame(i), (i * 128, 0))
    sheet.save(f"{BASE_DIR}/portraits/vivian_portraits.png")


# ==============================================================================
# 5. UNDERGROUND MONSTERS & ABYSS GUARDIAN
# ==============================================================================
def build_monsters():
    # 1) mob_bat.png (32x32 x 4 frames)
    bat = new_img(128, 32)
    for f in range(4):
        im = new_img(32, 32)
        wing_y = [10, 6, 12, 17][f]
        # Body
        circle_fill(im, 16, 16, 5, "VOID_3")
        circle_fill(im, 17, 15, 3, "CRIM_D")
        # Ears
        vline(im, 14, 9, 3, "VOID_3")
        vline(im, 18, 9, 3, "VOID_3")
        # Glowing eyes & fang
        px(im, 17, 15, "CRIM_H")
        px(im, 19, 15, "CRIM_H")
        px(im, 18, 18, "WHITE_H")
        # Wings
        for side in (-1, 1):
            for i in range(1, 10):
                wy = int(15 + (wing_y - 15) * (i / 9.0))
                vline(im, 16 + side * (3 + i), min(wy, 15), abs(15 - wy) + 5 - i // 3, "CRIM_M" if i % 3 else "VOID_2")
                px(im, 16 + side * (3 + i), wy, "CRIM_L")
        bat.paste(add_outline(im), (f * 32, 0))
    bat.save(f"{BASE_DIR}/monsters/mob_bat.png")

    # 2) mob_slime.png (32x32 x 4 frames - Glowing Fungal Spore Slime)
    slime = new_img(128, 32)
    for f in range(4):
        im = new_img(32, 32)
        rx = [9, 11, 9, 8][f]
        ry = [8, 6, 8, 10][f]
        cy = 28 - ry
        for y in range(cy - ry, 29):
            dy = (y - cy) / max(1.0, float(ry))
            hw = int(rx * math.sqrt(max(0.0, 1.0 - dy * dy * 0.85)))
            hline(im, 16 - hw, y, hw * 2, "GLOW_D")
            if hw > 2:
                hline(im, 16 - hw + 2, y, hw * 2 - 4, "GLOW_M")
            if hw > 4 and y < cy + 2:
                hline(im, 16 - hw + 4, y, hw - 1, "GLOW_L")
        # Floating little skull core inside jelly
        rect(im, 14, cy - 2, 5, 4, "BONE_L")
        px(im, 15, cy, "INK")
        px(im, 17, cy, "INK")
        rect(im, 12, cy - ry + 3, 2, 2, "GLOW_H")  # Specular shine
        slime.paste(add_outline(im), (f * 32, 0))
    slime.save(f"{BASE_DIR}/monsters/mob_slime.png")

    # 3) mob_skeleton.png (32x48 x 4 frames - Dungeon Bone Halberdier)
    skel = new_img(128, 48)
    for f in range(4):
        im = new_img(32, 48)
        bob = -1 if f % 2 else 0
        # Tattered crimson cape
        rect(im, 8, 18 + bob, 6, 17, "CRIM_D")
        # Ribcage & Spine
        vline(im, 15, 18 + bob, 14, "BONE_M")
        for ry in (20, 23, 26):
            hline(im, 13, ry + bob, 6, "BONE_L")
        # Legs walking
        loff = [-2, 1, 2, -1][f]
        vline(im, 14 + loff, 33, 12, "BONE_M")
        vline(im, 17 - loff, 33, 12, "BONE_L")
        # Skull + Horned Iron Helm
        rect(im, 12, 10 + bob, 8, 7, "BONE_L")
        rect(im, 11, 8 + bob, 10, 4, "STONE_M")
        hline(im, 12, 8 + bob, 8, "STONE_H")
        px(im, 16, 13 + bob, "GLOW_H")
        px(im, 18, 13 + bob, "GLOW_H")
        # Halberd / Bone Spear held forward
        vline(im, 22, 6 + bob, 38, "DIRT_L")
        rect(im, 22, 7 + bob, 5, 7, "STONE_L")
        vline(im, 26, 8 + bob, 5, "WHITE_H")
        skel.paste(add_outline(im), (f * 32, 0))
    skel.save(f"{BASE_DIR}/monsters/mob_skeleton.png")

    # 4) mob_mimic.png (32x32 x 4 frames - frame 0 dormant chest, 1..3 snapping fangs!)
    mimic = new_img(128, 32)
    for f in range(4):
        im = new_img(32, 32)
        open_gap = [0, 4, 7, 3][f]
        # Lower chest box
        rect(im, 6, 18, 20, 11, "DIRT_M")
        rect(im, 7, 19, 18, 9, "DIRT_L")
        vline(im, 8, 18, 11, "GOLD_M")
        vline(im, 22, 18, 11, "GOLD_M")
        if open_gap > 0:
            rect(im, 8, 18 - open_gap, 16, open_gap + 2, "CRIM_D")
            # Fangs & Tongue
            for tx in range(9, 23, 3):
                vline(im, tx, 18 - open_gap, 2, "WHITE_H")
                vline(im, tx + 1, 17, 2, "WHITE_H")
            rect(im, 15, 18 - open_gap // 2, 6, 2, "CRIM_H")
        # Upper lid
        lid_y = 11 - open_gap
        rect(im, 6, lid_y, 20, 7, "DIRT_L")
        hline(im, 7, lid_y + 1, 18, "WOOD_H")
        vline(im, 8, lid_y, 7, "GOLD_L")
        vline(im, 22, lid_y, 7, "GOLD_L")
        rect(im, 14, lid_y + 5, 4, 3, "GOLD_H")
        if open_gap > 0:
            px(im, 12, lid_y + 3, "CRIM_H")
            px(im, 19, lid_y + 3, "CRIM_H")
        mimic.paste(add_outline(im), (f * 32, 0))
    mimic.save(f"{BASE_DIR}/monsters/mob_mimic.png")

    # 5) boss_warden.png (64x64 x 4 frames - Abyss Altar Warden Boss)
    boss = new_img(256, 64)
    for f in range(4):
        im = new_img(64, 64)
        bob = [-1, -2, 0, 1][f]
        # Flowing Abyssal Cloak
        for y in range(20 + bob, 58):
            w = 12 + (y - 20) // 2
            hline(im, 28 - w // 2, y, w, "CRIM_D" if y % 3 else "VOID_2")
        # Armored Legs
        loff = [-2, 0, 2, 0][f]
        rect(im, 24 + loff, 44, 5, 16, "STONE_D")
        rect(im, 33 - loff, 44, 5, 16, "STONE_M")
        # Heavy Plate Cuirass & Pauldrons
        rect(im, 22, 22 + bob, 18, 22, "STONE_D")
        rect(im, 24, 24 + bob, 14, 18, "STONE_M")
        circle_fill(im, 20, 24 + bob, 6, "STONE_L")
        circle_fill(im, 42, 24 + bob, 6, "STONE_L")
        # Glowing Crimson Abyss Core in chest
        circle_fill(im, 31, 31 + bob, 4, "CRIM_L")
        circle_fill(im, 31, 31 + bob, 2, "GOLD_H")
        # Horned Crown Helm
        rect(im, 26, 11 + bob, 11, 11, "STONE_M")
        hline(im, 28, 16 + bob, 7, "INK")
        px(im, 30, 16 + bob, "CRIM_H")
        px(im, 34, 16 + bob, "CRIM_H")
        for i in range(7):
            px(im, 25 - i, 13 + bob - i, "GOLD_L")
            px(im, 37 + i, 13 + bob - i, "GOLD_L")
        # Blazing Blood-Rune Greatsword
        sy = 10 + bob + (2 if f == 2 else 0)
        rect(im, 47, sy, 4, 34, "CRIM_L")
        vline(im, 48, sy, 32, "CRIM_H")
        vline(im, 50, sy + 2, 30, "GOLD_H")
        hline(im, 43, sy + 34, 12, "GOLD_L")
        vline(im, 48, sy + 35, 7, "DIRT_M")
        boss.paste(add_outline(im), (f * 64, 0))
    boss.save(f"{BASE_DIR}/monsters/boss_warden.png")


# ==============================================================================
# 6. GOTHIC FURNITURE & HOMESTEAD PROPS (Exact 16x16 Grid Multiples)
# ==============================================================================
def build_furniture_and_props():
    # 1) furn_coffin_bed.png (48x32 = 3x2 tiles) - Crimson Velvet Coffin Bed
    im = new_img(48, 32)
    rect(im, 2, 16, 44, 13, "DIRT_D")
    rect(im, 3, 17, 42, 10, "DIRT_M")
    # Velvet mattress & ruffled pillow
    rect(im, 4, 13, 40, 5, "CRIM_M")
    hline(im, 5, 13, 38, "CRIM_L")
    rect(im, 6, 10, 10, 5, "CRIM_L")
    hline(im, 7, 10, 8, "CRIM_H")
    # Gothic headboard with gold cross/bat finial
    rect(im, 2, 4, 6, 26, "DIRT_M")
    vline(im, 3, 5, 24, "WOOD_H")
    rect(im, 42, 11, 4, 19, "DIRT_M")
    px(im, 5, 2, "GOLD_L")
    vline(im, 5, 3, 3, "GOLD_L")
    for gx in range(10, 40, 8):
        px(im, gx, 21, "GOLD_L")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_coffin_bed.png")

    # 2) furn_oak_bed.png (48x32 = 3x2 tiles) - Manor Oak Bed
    im = new_img(48, 32)
    rect(im, 2, 18, 44, 11, "DIRT_M")
    rect(im, 4, 14, 40, 5, "STONE_M")
    hline(im, 5, 14, 38, "STONE_L")
    rect(im, 6, 11, 9, 4, "BONE_L")
    rect(im, 2, 6, 5, 24, "DIRT_L")
    rect(im, 42, 12, 4, 18, "DIRT_L")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_oak_bed.png")

    # 3) furn_candelabra.png (16x32 = 1x2 tiles) - Silver Branch Candelabra
    im = new_img(16, 32)
    hline(im, 4, 29, 8, "STONE_L")
    hline(im, 5, 28, 6, "STONE_H")
    vline(im, 7, 12, 17, "STONE_L")
    vline(im, 8, 12, 17, "STONE_M")
    hline(im, 3, 14, 10, "STONE_L")
    for cx, cy in [(3, 9), (7, 7), (12, 9)]:
        vline(im, cx, cy, 5, "BONE_L")
        px(im, cx, cy - 2, "GOLD_L")
        px(im, cx, cy - 1, "GOLD_H")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_candelabra.png")

    # 4) furn_chandelier.png (32x32 = 2x2 tiles) - Brass & Crystal Chandelier
    im = new_img(32, 32)
    vline(im, 15, 0, 12, "GOLD_M")
    vline(im, 16, 0, 12, "GOLD_L")
    hline(im, 5, 13, 22, "GOLD_L")
    hline(im, 7, 15, 18, "GOLD_M")
    for cx in (5, 10, 21, 26):
        vline(im, cx, 9, 4, "BONE_L")
        px(im, cx, 7, "GOLD_L")
        px(im, cx, 8, "GOLD_H")
        px(im, cx, 16, "GLOW_H")  # Crystal prism drop
    circle_fill(im, 15, 17, 3, "CRIM_L")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_chandelier.png")

    # 5) furn_vanity_mirror.png (32x48 = 2x3 tiles) - Gothic Magic Mirror
    im = new_img(32, 48)
    rect(im, 4, 32, 24, 14, "DIRT_M")
    hline(im, 3, 31, 26, "WOOD_H")
    rect(im, 7, 7, 18, 24, "GOLD_M")
    rect(im, 9, 9, 14, 20, "GLOW_D")
    rect(im, 10, 10, 12, 18, "MYST_M")
    # Diagonal mirror reflection gleam
    for i in range(8):
        px(im, 11 + i, 12 + i, "MYST_H")
        px(im, 12 + i, 12 + i, "WHITE_H")
    px(im, 15, 4, "CRIM_L")
    px(im, 16, 4, "CRIM_H")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_vanity_mirror.png")

    # 6) furn_velvet_drape.png (32x48 = 2x3 tiles) - Crimson Royal Window Drape
    im = new_img(32, 48)
    # Moonlit Gothic Arch Window behind curtains
    rect(im, 7, 6, 18, 32, "VOID_1")
    rect(im, 9, 8, 14, 28, "GLOW_D")
    vline(im, 15, 8, 28, "STONE_D")
    hline(im, 9, 20, 14, "STONE_D")
    circle_fill(im, 19, 13, 2, "GOLD_H")
    # Velvet Drapes left & right + Gold rod
    hline(im, 2, 3, 28, "GOLD_L")
    for side_x in (3, 22):
        rect(im, side_x, 4, 7, 40, "CRIM_M")
        vline(im, side_x + 2, 4, 40, "CRIM_L")
        vline(im, side_x + 5, 4, 40, "CRIM_D")
        hline(im, side_x, 26, 7, "GOLD_L")  # Gold tassel tie
    rect(im, 4, 4, 24, 5, "CRIM_L")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_velvet_drape.png")

    # 7) furn_bookshelf.png (32x48 = 2x3 tiles) - Tall Grimoire Bookshelf
    im = new_img(32, 48)
    rect(im, 3, 3, 26, 44, "DIRT_D")
    rect(im, 4, 4, 24, 42, "DIRT_M")
    for sy in (14, 25, 36, 45):
        hline(im, 4, sy, 24, "WOOD_H")
    rng = random.Random(311)
    book_cols = ["CRIM_M", "CRIM_L", "GLOW_M", "MYST_M", "GOLD_M", "MOSS_L"]
    for shelf_y in (6, 17, 28):
        x = 6
        while x < 25:
            bw = rng.randint(2, 3)
            bh = rng.randint(6, 8)
            rect(im, x, shelf_y + (8 - bh), bw, bh, rng.choice(book_cols))
            px(im, x, shelf_y + (8 - bh) + 1, "GOLD_L")
            x += bw + 1
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_bookshelf.png")

    # 8) furn_cauldron.png (32x32 = 2x2 tiles) - Bubbling Cyan Alchemy Cauldron
    im = new_img(32, 32)
    circle_fill(im, 16, 20, 10, "STONE_D")
    circle_fill(im, 15, 19, 8, "STONE_M")
    rect(im, 7, 11, 18, 3, "STONE_L")
    rect(im, 9, 10, 14, 2, "GLOW_L")
    px(im, 12, 8, "GLOW_H")
    px(im, 18, 7, "GLOW_H")
    px(im, 15, 5, "GLOW_L")
    # Glowing embers underneath
    rect(im, 11, 28, 10, 3, "CRIM_L")
    hline(im, 13, 29, 6, "GOLD_H")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_cauldron.png")

    # 9) furn_fireplace.png (48x48 = 3x3 tiles) - Obsidian Hearth Fireplace
    im = new_img(48, 48)
    rect(im, 16, 2, 16, 14, "STONE_D")
    rect(im, 4, 16, 40, 30, "STONE_M")
    hline(im, 2, 15, 44, "WOOD_H")
    hline(im, 2, 16, 44, "DIRT_L")
    rect(im, 12, 24, 24, 22, "VOID_1")
    circle_fill(im, 24, 39, 8, "CRIM_L")
    circle_fill(im, 24, 41, 5, "GOLD_L")
    circle_fill(im, 24, 42, 3, "GOLD_H")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_fireplace.png")

    # 10) furn_rose_vase.png (16x16 = 1x1 tile) - Blood-Rose Vase
    im = new_img(16, 16)
    rect(im, 5, 9, 6, 6, "BONE_L")
    vline(im, 6, 9, 5, "WHITE_H")
    vline(im, 7, 5, 4, "MOSS_L")
    circle_fill(im, 7, 4, 2, "CRIM_L")
    px(im, 7, 3, "CRIM_H")
    circle_fill(im, 10, 5, 2, "CRIM_M")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_rose_vase.png")

    # 11) furn_dining_table.png (48x32 = 3x2 tiles) - Banquet Table w/ Goblets
    im = new_img(48, 32)
    rect(im, 2, 14, 44, 4, "DIRT_L")
    hline(im, 2, 14, 44, "WOOD_H")
    rect(im, 6, 17, 36, 5, "CRIM_M")  # Velvet table runner
    hline(im, 6, 21, 36, "GOLD_L")
    rect(im, 6, 18, 4, 13, "DIRT_M")
    rect(im, 38, 18, 4, 13, "DIRT_M")
    # Golden wine goblets
    for gx in (14, 31):
        rect(im, gx, 9, 3, 3, "GOLD_L")
        px(im, gx + 1, 9, "CRIM_L")
        vline(im, gx + 1, 12, 2, "GOLD_M")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_dining_table.png")

    # 12) furn_gargoyle.png (16x32 = 1x2 tiles) - Gargoyle Pedestal
    im = new_img(16, 32)
    rect(im, 3, 20, 10, 11, "STONE_D")
    rect(im, 4, 21, 8, 9, "STONE_M")
    circle_fill(im, 8, 13, 5, "STONE_M")
    vline(im, 3, 8, 8, "STONE_L")
    vline(im, 12, 8, 8, "STONE_L")
    px(im, 7, 12, "CRIM_H")
    px(im, 9, 12, "CRIM_H")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_gargoyle.png")

    # 13) furn_stash_chest.png (32x32 = 2x2 tiles) - Manor Vault Stash
    im = new_img(32, 32)
    rect(im, 3, 12, 26, 18, "STONE_D")
    rect(im, 5, 14, 22, 14, "DIRT_M")
    rect(im, 3, 9, 26, 5, "STONE_M")
    hline(im, 4, 9, 24, "STONE_H")
    for vx in (6, 24):
        vline(im, vx, 9, 21, "GOLD_M")
        vline(im, vx + 1, 9, 21, "GOLD_L")
    rect(im, 13, 15, 6, 6, "GOLD_L")
    rect(im, 15, 17, 2, 3, "INK")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_stash_chest.png")

    # 13b) Extra Minimalist Theme Furniture (Spider Hammock, Jelly Bed, Gold Hoard Bed, Soul Lantern, Spider Loom)
    for nm, b1, b2, acc in [
        ("furn_silk_hammock", "VOID_3", "MYST_M", "MYST_H"),
        ("furn_jelly_bed", "GLOW_D", "GLOW_L", "GLOW_H"),
        ("furn_gold_hoard_bed", "GOLD_D", "GOLD_L", "GOLD_H"),
    ]:
        im = new_img(48, 32)
        rect(im, 3, 17, 42, 12, b1)
        rect(im, 5, 13, 38, 6, b2)
        hline(im, 6, 13, 36, acc)
        rect(im, 3, 8, 5, 21, b1)
        rect(im, 40, 10, 5, 19, b1)
        add_outline(im).save(f"{BASE_DIR}/furniture/{nm}.png")

    im = new_img(16, 32)  # furn_soul_lantern
    vline(im, 7, 8, 22, "STONE_L")
    rect(im, 4, 5, 8, 8, "GLOW_M")
    rect(im, 6, 7, 4, 4, "GLOW_H")
    hline(im, 4, 29, 8, "STONE_M")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_soul_lantern.png")

    im = new_img(32, 32)  # furn_spider_loom
    rect(im, 4, 6, 24, 24, "DIRT_M")
    rect(im, 7, 9, 18, 16, "VOID_2")
    for x in range(8, 24, 3):
        vline(im, x, 9, 16, "MYST_L")
    hline(im, 7, 16, 18, "MYST_H")
    add_outline(im).save(f"{BASE_DIR}/furniture/furn_spider_loom.png")

    # Explosive Powder Barrel (20x24) & Manor Forge Workbench (32x32)
    bar = new_img(20, 24)
    rect(bar, 4, 4, 12, 18, "CRIM_M")
    rect(bar, 6, 4, 8, 18, "CRIM_L")
    hline(bar, 4, 8, 12, "STONE_M")
    hline(bar, 4, 16, 12, "STONE_M")
    px(bar, 10, 12, "GOLD_H")
    add_outline(bar).save(f"{BASE_DIR}/furniture/prop_barrel.png")

    wb = new_img(32, 32)
    rect(wb, 3, 14, 26, 4, "WOOD_H")
    rect(wb, 5, 18, 4, 12, "DIRT_M")
    rect(wb, 23, 18, 4, 12, "DIRT_M")
    # Iron anvil & glowing forge rune on tabletop
    rect(wb, 8, 9, 10, 5, "STONE_L")
    hline(wb, 7, 9, 12, "STONE_H")
    rect(wb, 21, 9, 5, 5, "GLOW_L")
    px(wb, 23, 11, "WHITE_H")
    add_outline(wb).save(f"{BASE_DIR}/furniture/prop_workbench.png")

    # 14) Market Stalls / Carriage / Elevator / Abyss Altar / Raid Chests
    for idx, (nm, roof_c1, roof_c2, icon_c) in enumerate([
        ("prop_shop_smith", "CRIM_D", "STONE_M", "STONE_H"),
        ("prop_shop_furn", "CRIM_M", "CRIM_L", "GOLD_L"),
        ("prop_shop_alch", "GLOW_D", "MYST_M", "GLOW_H"),
    ]):
        st = new_img(80, 56)
        # Wooden counter & pillars
        vline(st, 6, 18, 37, "DIRT_M")
        vline(st, 7, 18, 37, "WOOD_H")
        vline(st, 72, 18, 37, "DIRT_M")
        vline(st, 73, 18, 37, "WOOD_H")
        rect(st, 4, 38, 72, 17, "DIRT_D")
        rect(st, 6, 40, 68, 13, "DIRT_M")
        hline(st, 3, 37, 74, "WOOD_H")
        # Striped Gothic Awning
        for sx in range(2, 76, 6):
            c = roof_c1 if (sx // 6) % 2 == 0 else roof_c2
            rect(st, sx, 6, 6, 14, c)
            rect(st, sx + 1, 20, 4, 3, c)
        hline(st, 2, 6, 74, "GOLD_M")
        # Hanging Signboard + Lantern
        rect(st, 30, 22, 20, 11, "VOID_2")
        hline(st, 30, 22, 20, "GOLD_L")
        circle_fill(st, 40, 27, 3, icon_c)
        rect(st, 13, 23, 4, 6, "GOLD_H")
        add_outline(st).save(f"{BASE_DIR}/furniture/{nm}.png")

    # Dark-Moon Visitor Carriage (96x64)
    car = new_img(96, 64)
    # Cabin
    rect(car, 20, 12, 52, 34, "VOID_2")
    rect(car, 22, 14, 48, 30, "CRIM_D")
    hline(car, 18, 11, 56, "GOLD_L")
    # Curtained carriage window
    rect(car, 36, 18, 20, 14, "GOLD_M")
    rect(car, 38, 20, 16, 10, "GOLD_H")
    rect(car, 38, 20, 4, 10, "CRIM_L")
    rect(car, 50, 20, 4, 10, "CRIM_L")
    # Coach Lantern
    rect(car, 74, 20, 5, 8, "GOLD_H")
    # Ornate Spoked Wheels
    for wx, wr in [(28, 12), (66, 14)]:
        circle_fill(car, wx, 62 - wr, wr, "DIRT_M")
        circle_fill(car, wx, 62 - wr, wr - 3, "VOID_1")
        hline(car, wx - wr + 2, 62 - wr, (wr - 2) * 2, "GOLD_M")
        vline(car, wx, 62 - wr * 2 + 2, (wr - 2) * 2, "GOLD_M")
        circle_fill(car, wx, 62 - wr, 3, "GOLD_L")
    add_outline(car).save(f"{BASE_DIR}/furniture/prop_carriage.png")

    # Iron Extraction Elevator Cage (48x64)
    elev = new_img(48, 64)
    vline(elev, 23, 0, 10, "STONE_L")
    vline(elev, 24, 0, 10, "STONE_M")
    circle_fill(elev, 24, 10, 5, "GOLD_M")
    rect(elev, 6, 12, 36, 5, "STONE_M")
    hline(elev, 6, 12, 36, "STONE_H")
    rect(elev, 6, 56, 36, 7, "STONE_D")
    hline(elev, 6, 56, 36, "STONE_L")
    for bx in (7, 15, 32, 40):
        vline(elev, bx, 17, 39, "STONE_M")
    # Hanging beacon lantern inside cage
    rect(elev, 22, 20, 5, 7, "GOLD_H")
    add_outline(elev).save(f"{BASE_DIR}/furniture/prop_elevator_cage.png")

    # Abyss Portal Altar (48x48)
    alt = new_img(48, 48)
    rect(alt, 4, 40, 40, 7, "STONE_D")
    rect(alt, 8, 35, 32, 5, "STONE_M")
    vline(alt, 10, 12, 23, "STONE_M")
    vline(alt, 11, 12, 23, "CRIM_M")
    vline(alt, 37, 12, 23, "STONE_M")
    vline(alt, 36, 12, 23, "CRIM_M")
    hline(alt, 8, 10, 32, "STONE_L")
    circle_fill(alt, 24, 23, 10, "MYST_M")
    circle_fill(alt, 24, 23, 7, "CRIM_L")
    circle_fill(alt, 24, 23, 3, "WHITE_H")
    add_outline(alt).save(f"{BASE_DIR}/furniture/prop_abyss_altar.png")

    # Raid Loot Chests (32x24 x 3: Wood, Gold Dungeon, Crimson Abyss)
    chests = new_img(96, 24)
    for idx, (c_d, c_l, trim) in enumerate([
        ("DIRT_D", "DIRT_L", "STONE_L"),
        ("GLOW_D", "GLOW_M", "GOLD_L"),
        ("CRIM_D", "CRIM_M", "GOLD_H"),
    ]):
        ch = new_img(32, 24)
        rect(ch, 4, 7, 24, 15, c_d)
        rect(ch, 5, 8, 22, 13, c_l)
        hline(ch, 4, 12, 24, "INK")
        vline(ch, 8, 7, 15, trim)
        vline(ch, 23, 7, 15, trim)
        rect(ch, 14, 11, 4, 4, trim)
        chests.paste(add_outline(ch), (idx * 32, 0))
    chests.save(f"{BASE_DIR}/furniture/prop_loot_chests.png")


# ==============================================================================
# 7. TARKOV MULTI-CELL ITEM ICONS (Exact w*16 x h*16 pixel icons)
# ==============================================================================
def draw_diagonal_blade(im: Image.Image, blade_c1: str, blade_c2: str, hilt_c: str, long_blade=False):
    w, h = im.size
    # Vertical blade for 1x2 or 1x3 Tarkov slot!
    cx = w // 2
    top_y = 2
    guard_y = h - 10
    bw = 3 if not long_blade else 4
    rect(im, cx - bw // 2, top_y + 2, bw, guard_y - top_y - 2, blade_c1)
    vline(im, cx - bw // 2, top_y + 3, guard_y - top_y - 3, blade_c2)
    px(im, cx, top_y, blade_c2)
    px(im, cx, top_y + 1, blade_c2)
    hline(im, cx - 5, guard_y, 11, hilt_c)
    vline(im, cx, guard_y + 1, 5, "DIRT_M")
    circle_fill(im, cx, guard_y + 6, 2, hilt_c)


def draw_pickaxe(im: Image.Image, head_c1: str, head_c2: str):
    w, h = im.size
    cx = w // 2
    vline(im, cx, 6, h - 9, "DIRT_L")
    vline(im, cx + 1, 6, h - 9, "DIRT_M")
    # Curved pickaxe head at top
    hline(im, 2, 6, w - 4, head_c1)
    hline(im, 3, 5, w - 6, head_c2)
    px(im, 1, 8, head_c2)
    px(im, 2, 7, head_c1)
    px(im, w - 2, 8, head_c2)
    px(im, w - 3, 7, head_c1)


def build_items():
    items_dir = f"{BASE_DIR}/items"

    # 1) Pickaxes (1x2 = 16x32)
    for nm, c1, c2 in [
        ("pick_copper", "DIRT_L", "WOOD_H"),
        ("pick_iron", "STONE_M", "STONE_H"),
        ("pick_mithril", "GLOW_M", "GLOW_H"),
    ]:
        im = new_img(16, 32)
        draw_pickaxe(im, c1, c2)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    # 2) Melee & Magic Weapons
    im = new_img(16, 32)  # 1x2 Shortsword
    draw_diagonal_blade(im, "STONE_L", "WHITE_H", "GOLD_M", False)
    add_outline(im).save(f"{items_dir}/wpn_shortsword.png")

    im = new_img(16, 48)  # 1x3 Crimson Moonbeam Greatsword
    draw_diagonal_blade(im, "CRIM_L", "CRIM_H", "GOLD_L", True)
    px(im, 8, 35, "GLOW_H")
    add_outline(im).save(f"{items_dir}/wpn_bloodsword.png")

    im = new_img(16, 48)  # 1x3 Astral Bouncing Staff
    vline(im, 7, 10, 35, "DIRT_L")
    vline(im, 8, 10, 35, "WOOD_H")
    circle_fill(im, 8, 8, 5, "GOLD_L")
    circle_fill(im, 8, 8, 3, "MYST_L")
    px(im, 7, 7, "GLOW_H")
    add_outline(im).save(f"{items_dir}/wpn_astral_staff.png")

    # 3) Ranged Weapons (Horizontal Tarkov multi-cell: 2x1=32x16, 3x1=48x16)
    im = new_img(32, 16)  # 2x1 Repeating Crossbow
    rect(im, 4, 7, 22, 3, "DIRT_L")
    rect(im, 4, 9, 6, 4, "DIRT_M")
    vline(im, 23, 2, 12, "STONE_L")
    vline(im, 24, 3, 10, "STONE_H")
    hline(im, 14, 6, 14, "GOLD_L")
    add_outline(im).save(f"{items_dir}/wpn_crossbow.png")

    im = new_img(48, 16)  # 3x1 Brass Flintlock Musket
    rect(im, 3, 8, 13, 5, "DIRT_M")
    hline(im, 4, 8, 12, "WOOD_H")
    rect(im, 14, 6, 30, 3, "STONE_L")
    hline(im, 14, 6, 30, "STONE_H")
    rect(im, 16, 9, 14, 2, "DIRT_L")
    rect(im, 17, 4, 4, 3, "GOLD_L")
    vline(im, 43, 5, 5, "GOLD_L")
    add_outline(im).save(f"{items_dir}/wpn_musket.png")

    # 4) Armors (2x2 = 32x32)
    for nm, c1, c2, trim in [
        ("arm_hunter_coat", "DIRT_D", "DIRT_M", "GOLD_M"),
        ("arm_inquisitor_plate", "STONE_D", "STONE_L", "GOLD_L"),
    ]:
        im = new_img(32, 32)
        rect(im, 8, 6, 16, 21, c1)
        rect(im, 10, 7, 12, 18, c2)
        rect(im, 4, 7, 5, 10, c2)
        rect(im, 23, 7, 5, 10, c2)
        vline(im, 15, 7, 18, trim)
        hline(im, 9, 19, 14, trim)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    # 5) 1x1 Raid Tools, Potions & Ores (16x16)
    # Torch
    im = new_img(16, 16)
    vline(im, 7, 7, 7, "DIRT_L")
    vline(im, 8, 7, 7, "DIRT_M")
    circle_fill(im, 8, 5, 3, "CRIM_L")
    circle_fill(im, 8, 5, 2, "GOLD_H")
    add_outline(im).save(f"{items_dir}/item_torch.png")

    # Platform Bundle (1x1)
    im = new_img(16, 16)
    for py in (4, 8, 11):
        rect(im, 2, py, 12, 3, "DIRT_L")
        hline(im, 2, py, 12, "WOOD_H")
    vline(im, 6, 3, 12, "GOLD_M")
    vline(im, 10, 3, 12, "GOLD_M")
    add_outline(im).save(f"{items_dir}/item_platform.png")

    # Climbing Rope, Medical Items, Keycards & Accessories (1x1 = 16x16)
    im = new_img(16, 16)  # item_rope
    circle_fill(im, 8, 8, 5, "DIRT_L")
    circle_fill(im, 8, 8, 3, "WOOD_H")
    circle_fill(im, 8, 8, 1, "VOID_1")
    add_outline(im).save(f"{items_dir}/item_rope.png")

    for nm, c1, c2, cross in [
        ("med_bandage", "BONE_L", "WHITE_H", "CRIM_L"),
        ("med_splint", "DIRT_L", "WOOD_H", "BONE_L"),
        ("med_antidote", "MOSS_D", "MOSS_L", "GLOW_H"),
        ("pot_crimson_elixir", "CRIM_D", "CRIM_L", "GOLD_H"),
    ]:
        im = new_img(16, 16)
        rect(im, 3, 4, 10, 9, c1)
        rect(im, 4, 5, 8, 7, c2)
        hline(im, 6, 8, 4, cross)
        vline(im, 8, 6, 5, cross)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    for nm, c1, c2 in [
        ("key_dungeon_gold", "GOLD_M", "GOLD_H"),
        ("key_crimson_red", "CRIM_M", "CRIM_H"),
    ]:
        im = new_img(16, 16)
        rect(im, 3, 4, 10, 8, c1)
        hline(im, 4, 5, 8, c2)
        rect(im, 5, 8, 3, 2, "WHITE_H")
        add_outline(im).save(f"{items_dir}/{nm}.png")

    for nm, c1, c2 in [
        ("acc_hermes_boots", "GLOW_M", "GLOW_H"),
        ("acc_cobalt_shield", "STONE_M", "GLOW_L"),
        ("acc_lucky_charm", "GOLD_M", "GOLD_H"),
        ("acc_miner_band", "MYST_M", "MYST_H"),
    ]:
        im = new_img(16, 16)
        circle_fill(im, 8, 8, 5, c1)
        circle_fill(im, 7, 7, 3, c2)
        px(im, 6, 6, "WHITE_H")
        add_outline(im).save(f"{items_dir}/{nm}.png")

    # Lockpick Tool (1x1)
    im = new_img(16, 16)
    rect(im, 3, 10, 4, 4, "GOLD_L")
    px(im, 4, 11, "VOID_1")
    for i in range(7):
        px(im, 6 + i, 10 - i, "STONE_H")
        px(im, 7 + i, 10 - i, "GLOW_H")
    px(im, 13, 4, "GOLD_H")
    px(im, 14, 5, "GOLD_H")
    add_outline(im).save(f"{items_dir}/item_lockpick.png")

    # Bomb (1x1)
    im = new_img(16, 16)
    circle_fill(im, 8, 10, 4, "VOID_3")
    circle_fill(im, 7, 9, 2, "STONE_M")
    px(im, 9, 5, "DIRT_L")
    px(im, 10, 4, "GOLD_L")
    px(im, 11, 3, "GOLD_H")
    add_outline(im).save(f"{items_dir}/item_bomb.png")

    # Potions (1x1)
    for nm, liq1, liq2 in [
        ("pot_heal", "CRIM_M", "CRIM_H"),
        ("pot_feather", "GLOW_M", "GLOW_H"),
    ]:
        im = new_img(16, 16)
        rect(im, 6, 2, 4, 3, "WOOD_H")
        circle_fill(im, 8, 10, 4, liq1)
        circle_fill(im, 7, 9, 2, liq2)
        px(im, 6, 8, "WHITE_H")
        add_outline(im).save(f"{items_dir}/{nm}.png")

    # Ores & Gems (1x1)
    for nm, c1, c2, ch in [
        ("ore_copper", "DIRT_M", "WOOD_H", "GOLD_L"),
        ("ore_iron", "STONE_D", "STONE_L", "WHITE_H"),
        ("ore_mithril", "GLOW_D", "GLOW_L", "GLOW_H"),
        ("ore_gold", "GOLD_D", "GOLD_L", "GOLD_H"),
        ("ore_bloodstone", "CRIM_D", "CRIM_L", "CRIM_H"),
        ("relic_abyss_core", "MYST_M", "CRIM_L", "WHITE_H"),
        ("gift_silk_amber", "GOLD_M", "GOLD_H", "MYST_H"),
    ]:
        im = new_img(16, 16)
        circle_fill(im, 8, 9, 5, c1)
        circle_fill(im, 7, 8, 3, c2)
        px(im, 6, 6, ch)
        px(im, 7, 6, ch)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    # 6) Multi-Cell High-Value Tarkov Relics & Monster-Girl Gifts!
    # 1x2 Vintage Blood-Wine (Vivian's Favorite Gift!)
    im = new_img(16, 32)
    rect(im, 6, 3, 4, 7, "CRIM_D")
    hline(im, 6, 3, 4, "GOLD_L")
    rect(im, 4, 10, 8, 18, "VOID_2")
    rect(im, 5, 11, 6, 16, "CRIM_M")
    rect(im, 5, 15, 6, 7, "BONE_L")  # Vintage wine label
    px(im, 8, 18, "CRIM_L")
    vline(im, 5, 11, 4, "CRIM_H")
    add_outline(im).save(f"{items_dir}/gift_blood_wine.png")

    # 1x2 Golden Chalice
    im = new_img(16, 32)
    rect(im, 4, 4, 8, 10, "GOLD_M")
    rect(im, 5, 5, 6, 8, "GOLD_L")
    px(im, 6, 6, "GOLD_H")
    px(im, 8, 9, "CRIM_L")
    vline(im, 7, 14, 9, "GOLD_M")
    vline(im, 8, 14, 9, "GOLD_L")
    rect(im, 4, 23, 8, 4, "GOLD_L")
    add_outline(im).save(f"{items_dir}/relic_chalice.png")

    # 2x2 Cursed Abyssal Idol (32x32)
    im = new_img(32, 32)
    rect(im, 7, 24, 18, 5, "GOLD_D")
    circle_fill(im, 16, 15, 9, "GOLD_M")
    circle_fill(im, 15, 14, 7, "GOLD_L")
    px(im, 13, 13, "CRIM_L")
    px(im, 18, 13, "CRIM_L")
    px(im, 16, 9, "GLOW_H")
    add_outline(im).save(f"{items_dir}/relic_idol.png")

    # 2x3 Forgotten Vampire Portrait Painting (32x48 - Big Tarkov High-Value Loot!)
    im = new_img(32, 48)
    rect(im, 2, 2, 28, 44, "GOLD_M")
    rect(im, 4, 4, 24, 40, "GOLD_L")
    rect(im, 6, 6, 20, 36, "VOID_2")
    circle_fill(im, 16, 18, 5, "BONE_L")
    rect(im, 10, 24, 12, 16, "CRIM_M")
    circle_fill(im, 21, 11, 2, "GOLD_H")
    add_outline(im).save(f"{items_dir}/relic_painting.png")

    # 7) New Minimalist Gear Icons: Ammo (1x1), Helmets (2x2), Rigs (2x2), Backpacks (2x2), T6 Heart of Moon (2x2)
    for nm, c1, c2 in [
        ("ammo_lead", "DIRT_L", "STONE_H"),
        ("ammo_silver_ap", "GLOW_M", "GLOW_H"),
        ("ammo_abyss_tungsten", "GOLD_M", "CRIM_H"),
    ]:
        im = new_img(16, 16)
        rect(im, 3, 5, 10, 9, "VOID_3")
        for bx in (5, 8, 11):
            vline(im, bx, 6, 7, c1)
            px(im, bx, 5, c2)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    for nm, c1, c2, trim in [
        ("helm_leather", "DIRT_D", "DIRT_L", "GOLD_M"),
        ("helm_iron_sallet", "STONE_D", "STONE_L", "GLOW_H"),
        ("helm_abyss_crown", "VOID_2", "CRIM_M", "GOLD_H"),
    ]:
        im = new_img(32, 32)
        circle_fill(im, 16, 16, 9, c1)
        circle_fill(im, 16, 14, 7, c2)
        rect(im, 8, 17, 16, 7, c1)
        hline(im, 10, 18, 12, trim)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    for nm, c1, c2, acc in [
        ("rig_scout", "DIRT_D", "DIRT_M", "GOLD_M"),
        ("rig_hunter", "STONE_D", "GLOW_D", "GLOW_L"),
    ]:
        im = new_img(32, 32)
        rect(im, 7, 5, 18, 22, c1)
        rect(im, 9, 12, 6, 11, c2)
        rect(im, 17, 12, 6, 11, c2)
        hline(im, 9, 13, 14, acc)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    for nm, c1, c2, acc in [
        ("bag_delver", "DIRT_M", "DIRT_L", "GOLD_M"),
        ("bag_darkmoon", "VOID_3", "MYST_M", "GOLD_L"),
    ]:
        im = new_img(32, 32)
        rect(im, 6, 7, 20, 20, c1)
        rect(im, 8, 9, 16, 15, c2)
        rect(im, 11, 4, 10, 4, c1)
        rect(im, 13, 15, 6, 5, acc)
        add_outline(im).save(f"{items_dir}/{nm}.png")

    im = new_img(32, 32)  # T6 Secret Red: relic_heart_of_moon
    circle_fill(im, 16, 16, 11, "CRIM_D")
    circle_fill(im, 16, 16, 8, "CRIM_L")
    circle_fill(im, 15, 14, 5, "CRIM_H")
    circle_fill(im, 13, 12, 2, "WHITE_H")
    add_outline(im).save(f"{items_dir}/relic_heart_of_moon.png")

    # 2x2 Furniture Delivery Crate Icon (for carrying furniture in Tarkov grid if desired)
    im = new_img(32, 32)
    rect(im, 3, 3, 26, 26, "DIRT_M")
    rect(im, 5, 5, 22, 22, "DIRT_L")
    for i in range(20):
        px(im, 6 + i, 6 + i, "WOOD_H")
    rect(im, 3, 3, 26, 3, "WOOD_H")
    circle_fill(im, 16, 16, 4, "CRIM_L")
    add_outline(im).save(f"{items_dir}/item_furn_crate.png")


# ==============================================================================
# 8. GOTHIC UI 9-SLICE FRAMES & HUD ICONS
# ==============================================================================
def make_9slice(w: int, h: int, bg_col: str, border_outer: str, border_inner: str, corner_gem: str) -> Image.Image:
    im = new_img(w, h, PAL[bg_col])
    rect(im, 0, 0, w, 1, "INK")
    rect(im, 0, h - 1, w, 1, "INK")
    rect(im, 0, 0, 1, h, "INK")
    rect(im, w - 1, 0, 1, h, "INK")
    hline(im, 1, 1, w - 2, border_outer)
    hline(im, 1, h - 2, w - 2, border_inner)
    vline(im, 1, 1, h - 2, border_outer)
    vline(im, w - 2, 1, h - 2, border_inner)
    hline(im, 3, 3, w - 6, border_inner)
    hline(im, 3, h - 4, w - 6, "INK")
    for cx, cy in [(2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3)]:
        px(im, cx, cy, corner_gem)
    return im


def build_ui():
    ui_dir = f"{BASE_DIR}/ui"
    make_9slice(24, 24, "VOID_1", "STONE_L", "STONE_D", "GOLD_L").save(f"{ui_dir}/ui_panel_gothic.png")
    make_9slice(24, 24, "VOID_2", "CRIM_L", "CRIM_D", "GOLD_H").save(f"{ui_dir}/ui_panel_crimson.png")
    make_9slice(18, 18, "VOID_2", "STONE_M", "VOID_1", "STONE_L").save(f"{ui_dir}/ui_slot_cell.png")

    make_9slice(20, 20, "VOID_3", "STONE_L", "STONE_D", "GOLD_M").save(f"{ui_dir}/ui_btn_normal.png")
    make_9slice(20, 20, "CRIM_D", "GOLD_L", "CRIM_M", "GOLD_H").save(f"{ui_dir}/ui_btn_hover.png")
    make_9slice(20, 20, "VOID_1", "CRIM_M", "VOID_2", "GOLD_M").save(f"{ui_dir}/ui_btn_pressed.png")
    make_9slice(20, 20, "VOID_1", "STONE_D", "VOID_2", "STONE_D").save(f"{ui_dir}/ui_btn_disabled.png")

    # Heart icon (16x16)
    ht = new_img(16, 16)
    circle_fill(ht, 5, 6, 3, "CRIM_L")
    circle_fill(ht, 10, 6, 3, "CRIM_L")
    for y in range(7, 14):
        w = 13 - (y - 7) * 2
        if w > 0:
            hline(ht, 8 - w // 2, y, w, "CRIM_L")
    px(ht, 4, 5, "CRIM_H")
    px(ht, 5, 5, "WHITE_H")
    add_outline(ht).save(f"{ui_dir}/ui_heart_icon.png")

    # Coin icon (16x16)
    cn = new_img(16, 16)
    circle_fill(cn, 8, 8, 5, "GOLD_M")
    circle_fill(cn, 8, 8, 4, "GOLD_L")
    vline(cn, 8, 5, 6, "GOLD_H")
    px(cn, 6, 6, "WHITE_H")
    add_outline(cn).save(f"{ui_dir}/ui_coin_icon.png")


def build_preview_sheet():
    """Creates a scaled 2x contact sheet in the brain scratch folder for visual inspection."""
    sheet = new_img(760, 460, PAL["VOID_1"])
    bg = Image.open(f"{BASE_DIR}/backgrounds/bg_day_sky.png")
    sheet.paste(bg.resize((320, 180), Image.NEAREST), (8, 8))

    tiles = Image.open(f"{BASE_DIR}/tiles/tileset_atlas.png")
    sheet.paste(tiles.resize((384, 192), Image.NEAREST), (340, 8))

    vp = Image.open(f"{BASE_DIR}/portraits/vivian_portraits.png")
    sheet.paste(vp, (8, 200))

    ps = Image.open(f"{BASE_DIR}/characters/player_sheet.png")
    sheet.paste(ps.resize((ps.width * 2, ps.height * 2), Image.NEAREST), (8, 366))

    vs = Image.open(f"{BASE_DIR}/characters/girl_vivian_sheet.png")
    sheet.paste(vs.resize((vs.width * 2, vs.height * 2), Image.NEAREST), (530, 206))

    bw = Image.open(f"{BASE_DIR}/monsters/boss_warden.png")
    sheet.paste(bw, (500, 310))

    cb = Image.open(f"{BASE_DIR}/furniture/furn_coffin_bed.png")
    sheet.paste(cb.resize((96, 64), Image.NEAREST), (500, 382))

    vm = Image.open(f"{BASE_DIR}/furniture/furn_vanity_mirror.png")
    sheet.paste(vm.resize((64, 96), Image.NEAREST), (610, 360))

    rp = Image.open(f"{BASE_DIR}/items/relic_painting.png")
    sheet.paste(rp.resize((64, 96), Image.NEAREST), (684, 360))

    out_dir = "/Users/libenshi/.gemini/antigravity/brain/23532dc0-96c2-4b82-97c3-0ea38812bb01/scratch"
    os.makedirs(out_dir, exist_ok=True)
    sheet.save(f"{out_dir}/asset_contact_sheet.png")


if __name__ == "__main__":
    build_tileset()
    build_backgrounds()
    build_characters()
    build_portraits()
    build_monsters()
    build_furniture_and_props()
    build_items()
    build_ui()
    build_preview_sheet()
    print("Unified 32-color Dark Moon Abyss asset suite generated cleanly!")
