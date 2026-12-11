"""Bake the game's map artwork from original 8-pixel tile masters."""

from pathlib import Path
from PIL import Image, ImageDraw

if __package__:
    from .build_hunter_art import wooden_chest
else:
    from build_hunter_art import wooden_chest

SPRITES = Path(__file__).resolve().parents[1] / "assets/sprites"
ROCK = ("12221100", "22232211", "21122222", "10111221", "11222211", "22233210", "22122211", "11101221")
DIRT = ("22211222", "21122232", "12222222", "23211211", "22221122", "11222221", "22232112", "21122222")
BRICK = ("33322220", "22222210", "11112110", "00000000", "22203332", "21102222", "11101111", "00000000")
# Shadow, dark, body, light, accent. Ores use their host rock plus mineral seams.
PALETTES = {
    1: ("332332", "583c36", "775444", "9c7354", "a6a475"),
    2: ("392c35", "644941", "805e4e", "9b765b", "b3956c"),
    3: ("343143", "494657", "605c6b", "797584", "938d98"),
    4: ("343c42", "52594f", "6b7164", "8b8c70", "a0a07c"),
    5: ("393344", "665964", "80737b", "a09696", "b9afa3"),
    6: ("29343f", "3a4a59", "506375", "788795", "97a7a6"),
    7: ("263b48", "36505a", "4a6a70", "608583", "8ed4be"),
    8: ("2b2438", "403346", "554355", "755465", "c47683"),
    10: ("262332", "393646", "494655", "575361", "706c78"),
    21: ("352e39", "554551", "786568", "9f8778", "bca18a"),
}
ORES = {
    13: ("995d42", "dd9a65", "ffcd88"),
    14: ("716578", "ac9ca2", "dbcdbe"),
    15: ("286978", "58b4b8", "b3e8d6"),
    16: ("996735", "d9a34b", "ffe194"),
    17: ("77314d", "bb516a", "f99b97"),
}
PROPS = {
    9: ("33333333", "22222122", "11111111", ".1....1.", "........", "........", "........", "........"),
    11: ("........", "........", "..4...4.", "..3..33.", ".33..32.", ".32.332.", "22222222", "11111111"),
    12: ("..2321..", "..2321..", "..2321..", "..1211..", "..3221..", "..2321..", "..2321..", "..2321.."),
    18: ("....4...", "...34...", "...432..", "...33...", "...11...", "...21...", "...21...", "...11..."),
    19: ("...11...", "..2222..", "..1331..", "..3443..", "..3443..", "..1331..", "..2222..", "........"),
    20: ("...21...", "...12...", "...32...", "...21...", "...12...", "...32...", "...21...", "...12..."),
    22: ("3......3", ".2....2.", ".22112..", "..222..1", "..22222.", "121.2...", ".2...2..", "2.....2."),
    23: ("33333333", "22221222", "11111111", ".0..00..", "........", "........", "........", "........"),
}
PROP_COLORS = ("272433", "4d3a3d", "885f48", "bd956c", "ffe39a")
BACK = [
    ("282630", "38323d", "48414a", "514950", "665b60"),
    ("302431", "402934", "51313d", "593943", "69434e"),
    ("28252d", "392e34", "49383c", "564342", "68504a"),
    ("26242e", "342c36", "433841", "4a3d43", "604e50"),
    ("242531", "302e3a", "3b3946", "45424d", "504d58"),
    ("242832", "303442", "3a4250", "474f5b", "545d65"),
    ("243039", "2b3c42", "364b4c", "415653", "52685e"),
    ("2b2837", "353040", "413b50", "4b445b", "62546f"),
]
BASE_ATLAS = {
    **{t: (t - 1, 0) for t in range(1, 13)},
    **{t: (t - 13, 1) for t in range(13, 21)},
    21: (12, 0),
    22: (13, 0),
    23: (14, 0),
}


def color(value):
    return tuple(bytes.fromhex(value)) + (255,)


def motif(rows, palette):
    im = Image.new("RGBA", (8, 8))
    im.putdata([color(palette[int(n)]) if n != "." else (0, 0, 0, 0) for row in rows for n in row])
    return im


def master(t, variant):
    if t in PROPS:
        pal = PROP_COLORS
        if t in (11, 22):
            pal = PALETTES[3]
        elif t == 23:
            pal = ("313042", "474959", "646575", "9998a5", "b3b0b9")
        if t in (18, 19):
            pal = ("432c36", "644641", "c87849", "f0ae55", "fff0a4")
        return motif(PROPS[t], pal), pal
    host = {13: 3, 14: 3, 15: 7, 16: 3, 17: 8}.get(t, t)
    pal = PALETTES[host]
    rows = DIRT if host in (1, 2) else BRICK if host in (4, 5, 6, 21) else ROCK
    im = motif(rows, pal)
    # Shift whole pixel clusters, maintaining the alignment of coursed masonry.
    if host not in (4, 5, 6, 21):
        from PIL import ImageChops

        im = ImageChops.offset(im, variant * 3, variant * 2)
    d = ImageDraw.Draw(im)
    if t in ORES:
        shade, body, spark = map(color, ORES[t])
        for x, y in (
            ((1, 2), (4, 4), (2, 6))
            if variant == 0
            else ((1, 5), (4, 2), (6, 4))
            if variant == 1
            else ((2, 1), (5, 3), (3, 6))
        ):
            d.line((x, y + 1, x + 1, y + 1), fill=shade)
            d.line((x, y, x + 1, y), fill=body)
            d.point((x, y), fill=spark)
    elif t in (7, 8):
        d.line((1 + variant, 2, 3 + variant, 4), fill=color(pal[3]))
        d.point((2 + variant, 3), fill=color(pal[4]))
    elif t == 21:
        d.line([(3, 0), (4, 2), (2, 5), (3, 7)], fill=color(pal[0]))
    return im, pal


def allowed(code):
    # Edges: N,E,S,W. An inside corner can only show with both bordering sides closed.
    for i, pair in enumerate((3, 6, 12, 9)):
        if code & (16 << i) and code & pair:
            return False
    return True


def framed(t, im, pal, code, variant):
    im = im.copy()
    d = ImageDraw.Draw(im)
    dark, light = color(pal[0]), color(pal[3])
    if t in (9, 23):
        if code & 8:
            d.line((0, 0, 0, 2), fill=light)
        if code & 2:
            d.line((7, 0, 7, 2), fill=dark)
        return im
    if code & 1:
        d.line((0, 0, 7, 0), fill=color("869a65") if t == 1 else light)
        if t == 1:
            for x in (0, 1, 4, 6):
                d.point((x, 1 + (x + variant) % 2), fill=color("546d51"))
        else:
            d.point((2 + variant, 1), fill=light)
    if code & 2:
        d.line((7, 0, 7, 7), fill=dark)
    if code & 4:
        d.line((0, 7, 7, 7), fill=dark)
    if code & 8:
        d.line((0, 0, 0, 7), fill=color(pal[2]) if t == 1 else light)
    for i, (x, y) in enumerate(((7, 0), (7, 7), (0, 7), (0, 0))):
        pair = (3, 6, 12, 9)[i]
        if code & pair == pair:
            d.point((x, y), fill=(0, 0, 0, 0))
        if code & (16 << i):
            d.point((x, y), fill=dark)
    return im


def build_tileset():
    codes = [c for c in range(256) if allowed(c)]
    atlas = Image.new("RGBA", (len(codes) * 8, (4 + (max(BASE_ATLAS) + 1) * 3) * 8))

    def put(x, y, im):
        atlas.paste(im, (x * 8, y * 8))

    for t, base in BASE_ATLAS.items():
        for v in range(3):
            im, pal = master(t, v)
            if v == 0:
                put(*base, framed(t, im, pal, 1, v) if t == 1 else im)
            if t not in PROPS or t in (9, 23):
                for column, code in enumerate(codes):
                    put(column, 4 + t * 3 + v, framed(t, im, pal, code, v))
    for i, pal in enumerate(BACK):
        tile = motif(BRICK if i in (0, 1, 5, 6, 7) else DIRT if i == 3 else ROCK, pal)
        if i == 2:
            tile = motif(("02210321",) * 8, pal)
        put(i, 2, tile)
    cracks = Image.new("RGBA", (8, 8))
    for stage, path in enumerate(
        [[(3, 3), (4, 4)], [(4, 4), (2, 6)], [(4, 4), (6, 2), (6, 1)], [(3, 3), (2, 2), (0, 2)]]
    ):
        ImageDraw.Draw(cracks).line(path, fill=color("211c2a"))
        put(stage, 3, cracks)
    atlas.resize((atlas.width * 2, atlas.height * 2), Image.Resampling.NEAREST).save(
        SPRITES / "tiles/tileset_atlas.png"
    )


def build_mine_chests():
    styles = [
        ("805240", "412f35", "ad8054", "e6bd7b"),
        ("526478", "293743", "92a8ad", "d7d8b5"),
        ("655261", "342b3b", "a18a76", "efd5a2"),
    ]
    sheet = Image.new("RGBA", (48, 48))
    for column, colors in enumerate(styles):
        wood, edge, metal, shine = map(color, colors)
        for state in range(3):
            if column == 0:
                sheet.paste(wooden_chest(state), (0, state * 16))
                continue
            chest = Image.new("RGBA", (16, 16))
            draw = ImageDraw.Draw(chest)
            draw.rounded_rectangle((1, 8, 14, 15), radius=1, fill=edge)
            draw.rectangle((2, 9, 13, 13), fill=wood)
            for x in (3, 12):
                draw.line((x, 9, x, 13), fill=metal)
            if state == 0:
                draw.polygon([(1, 9), (2, 6), (4, 5), (12, 5), (14, 7), (14, 9)], fill=edge)
                draw.line((3, 6, 12, 6), fill=metal)
                draw.line((2, 8, 13, 8), fill=wood)
                draw.rectangle((7, 9, 8, 11), fill=shine)
                draw.point((8, 10), fill=edge)
            else:
                draw.rectangle((2, 3, 13, 8), fill=edge)
                draw.rectangle((3, 4, 12, 6), fill=wood)
                draw.line((3, 3, 12, 3), fill=metal)
                draw.rectangle((2, 8, 13, 9), fill=color("241f2c"))
                if state == 1:
                    draw.line((5, 8, 8, 8), fill=shine)
                    draw.point((10, 7), fill=metal)
                draw.line((2, 10, 13, 10), fill=metal)
            sheet.paste(chest, (column * 16, state * 16))
    sheet.resize((96, 96), Image.Resampling.NEAREST).save(SPRITES / "furniture/prop_loot_chests.png")


if __name__ == "__main__":
    build_tileset()
    build_mine_chests()
