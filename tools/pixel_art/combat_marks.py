"""Original 16 px screen-space symbols for hits, conditions and mine objectives."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


def make_atlas():
    atlas = Image.new("RGBA", (128, 80))
    cell = Image.new("RGBA", (16, 16))
    pen = ImageDraw.Draw(cell)
    index = 0

    def stamp():
        nonlocal index
        edge = Image.new("RGBA", cell.size, "#1b1520")
        edge.putalpha(cell.getchannel("A").filter(ImageFilter.MaxFilter(3)))
        edge.alpha_composite(cell)
        atlas.paste(edge, (index % 8 * 16, index // 8 * 16))
        cell.paste((0, 0, 0, 0), (0, 0, 16, 16))
        index += 1

    def line(points, color, width=1):
        pen.line(points, fill=color, width=width)

    def poly(points, color):
        pen.polygon(points, fill=color)

    steel, ice, silver = "#638c99", "#a4ced1", "#e0ece2"
    gold, cream, bronze = "#eab96e", "#fff1ba", "#ad7549"
    rose, blush, darkred = "#cf7380", "#ffc5af", "#a44a5c"
    violet, lilac = "#aa89b1", "#e5c8e4"
    green, mint = "#80ad88", "#d3e6bd"
    bone, chalk = "#c9ae93", "#f8e2bd"

    # Intact shield and offset halves share their bevel and kite-shaped point.
    poly([(2,2),(5,2),(7,1),(9,1),(11,2),(13,2),(13,8),(12,10),(8,14),(7,14),(3,10),(2,8)], "#527581")
    poly([(3,3),(7,3),(7,12),(4,9),(3,7)], "#709aa4")
    line([(2,2),(5,2),(7,1),(9,1),(11,2),(13,2)], "#d5e5dc")
    line([(3,4),(3,7),(4,9),(7,12)], "#a7ccd0")
    line([(8,3),(8,12)], "#365562")
    line([(9,4),(9,9)], "#81a8ae")
    pen.point((13,3), fill="#93b7bf")
    stamp()
    poly([(1,2),(4,2),(6,1),(8,1),(6,5),(7,6),(4,9),(5,10),(3,10),(1,7)], steel)
    line([(1,2),(4,2),(6,1),(8,1)], silver)
    line([(2,4),(2,7),(4,9)], ice)
    line([(6,4),(5,5)], "#c9e4de")
    poly([(12,4),(14,4),(14,9),(12,12),(9,14),(7,12),(9,9),(8,8)], "#466874")
    line([(12,4),(14,4)], "#cce0d8")
    line([(11,6),(9,8),(10,9),(8,12)], ice)
    line([(13,9),(12,11),(10,13)], "#7099a4")
    stamp()
    # Opening, bleed, critical star and the execution blade.
    poly([(1,7),(7,1),(8,1),(12,5),(11,6),(8,4),(7,4),(3,8),(2,8)], gold)
    line([(1,7),(7,1),(8,1)], "#ffe5a4")
    poly([(14,7),(14,8),(8,14),(7,14),(3,10),(4,9),(7,11),(8,11),(12,7)], "#ce8d46")
    line([(8,13),(13,8)], "#f0bd70")
    poly([(6,8),(8,6),(9,7),(7,9)], cream)
    stamp()
    poly([(7,1),(8,2),(8,4),(10,6),(12,9),(12,11),(10,13),(7,14),(4,13),(2,11),(2,9),(5,5)], darkred)
    poly([(7,3),(7,6),(9,8),(9,11),(6,12),(4,11),(4,9)], "#d47683")
    line([(5,9),(6,7)], "#f5b9ac")
    line([(10,10),(9,12),(7,13)], "#bc5e71")
    stamp()
    poly([(8,1),(10,6),(14,8),(10,9),(7,14),(6,10),(1,8),(6,6)], gold)
    poly([(8,4),(9,7),(11,8),(8,9),(7,11),(7,8),(5,8),(7,7)], cream)
    stamp()
    poly([(9,2),(14,1),(13,5),(7,11),(5,9)], rose)
    line([(7,8),(12,3)], blush)
    line([(3,8),(8,13)], gold, 2)
    line([(5,11),(2,14)], bone, 2)
    stamp()
    # Pin, launch, powder and hunt mark.
    line([(12,3),(3,12)], ice, 3)
    line([(9,2),(13,6)], silver, 2)
    line([(3,12),(2,13)], silver)
    line([(10,9),(10,14),(14,14)], "#9e8892", 2)
    stamp()
    poly([(2,8),(7,2),(9,2),(14,8),(10,7),(8,5),(5,8)], ice)
    line([(4,11),(8,7),(12,10)], steel, 2)
    line([(6,14),(8,12)], silver)
    stamp()
    pen.ellipse((2,6,12,14), fill="#bc825b")
    pen.rectangle((6,4,9,6), fill=bone)
    line([(8,4),(9,2),(11,2)], bronze)
    line([(12,1),(13,2)], cream)
    pen.rectangle((4,8,6,9), fill=chalk)
    stamp()
    pen.ellipse((3,3,12,12), outline=green, width=2)
    for x,y in [(7,1),(7,12),(1,7),(12,7)]:
        pen.rectangle((x,y,x+2,y+2),fill=mint)
    pen.rectangle((7,7,8,8), fill=mint)
    stamp()
    # Stun, flame, poison vial, splint, slowing web.
    pen.ellipse((1,6,14,12), outline=violet)
    for x,y in [(2,6),(10,2),(11,10)]:
        line([(x,y+1),(x+3,y+1)], lilac)
        line([(x+1,y),(x+1,y+3)], lilac)
    stamp()
    poly([(3,12),(2,9),(5,5),(5,8),(9,1),(10,7),(12,5),(13,10),(11,14),(6,14)], "#c66b4e")
    poly([(5,12),(8,7),(8,10),(10,8),(10,12),(8,14)], gold)
    stamp()
    pen.rectangle((5,1,10,3),fill=bone)
    line([(6,4),(6,6),(3,9),(3,12),(5,14),(11,14),(13,12),(13,9),(9,6),(9,4)], mint, 2)
    poly([(5,9),(10,9),(12,11),(10,13),(5,13),(4,11)], green)
    pen.point((7,10), fill=mint)
    stamp()
    line([(4,12),(10,2)], bone, 3)
    line([(7,13),(13,3)], "#ab8467", 2)
    for x,y in [(8,4),(5,9)]:
        line([(x-1,y),(x+3,y+2)], chalk, 2)
    stamp()
    for x,y in [(1,5),(7,1),(14,4),(13,13),(3,14)]:
        line([(8,8),(x,y)], lilac)
    line([(3,6),(7,4),(12,6),(11,11),(5,12),(3,6)], violet)
    stamp()
    # Parry deflection, phoenix wings, ward and healing.
    line([(2,12),(10,4)], ice, 3)
    line([(4,14),(1,11)], bone, 2)
    poly([(10,1),(11,4),(14,5),(11,6),(10,9),(9,6),(7,5),(9,4)], cream)
    stamp()
    poly([(1,2),(5,5),(7,8),(8,5),(10,5),(9,8),(14,2),(13,7),(10,10),(13,9),(10,12),(8,11),(6,14),(6,11),(3,10),(2,7),(5,8)], "#d99757")
    line([(2,3),(5,6)], cream)
    line([(13,4),(11,7)], gold)
    pen.point((9,5),fill=cream)
    stamp()
    poly([(3,4),(7,2),(12,4),(12,9),(8,14),(4,10)], violet)
    line([(4,4),(7,3),(11,4)], lilac)
    line([(8,5),(8,10)], cream)
    line([(6,7),(10,7)], cream)
    stamp()
    poly([(6,2),(9,2),(9,6),(13,6),(13,9),(9,9),(9,13),(6,13),(6,9),(2,9),(2,6),(6,6)], green)
    line([(6,2),(9,2)], mint)
    line([(2,6),(6,6)], mint)
    stamp()
    # Jam, a seated cartridge, an empty magazine and feather.
    line([(3,12),(8,4)], bone, 3)
    line([(10,2),(9,6),(13,6),(11,11)], rose, 2)
    stamp()
    poly([(5,13),(5,5),(7,1),(9,5),(9,13)], gold)
    line([(6,6),(6,11)], cream)
    line([(4,13),(10,13)], bone, 2)
    line([(11,7),(12,9),(14,6)], mint)
    stamp()
    line([(4,2),(10,2),(11,12),(5,13),(4,2)], bone, 2)
    line([(2,13),(13,2)], rose, 2)
    stamp()
    poly([(3,12),(4,7),(8,3),(14,1),(13,5),(11,7),(12,7),(8,11),(5,12)], ice)
    line([(2,14),(11,5)], silver)
    stamp()
    # Two distinct destructible boss objectives, explosion and hemorrhage.
    poly([(1,8),(4,4),(8,2),(11,3),(14,7),(14,9),(2,9)], green)
    line([(3,8),(7,7),(12,8)], mint)
    poly([(6,10),(9,10),(10,13),(6,14)], bone)
    pen.point((7,4),fill=mint)
    stamp()
    poly([(3,2),(7,4),(12,2),(12,7),(9,10),(9,12),(12,13),(12,14),(4,14),(4,13),(6,12),(6,9),(3,7)], violet)
    line([(4,5),(6,6)], lilac)
    line([(9,6),(11,5)], lilac)
    stamp()
    poly([(1,9),(4,7),(2,3),(7,5),(9,1),(10,6),(14,4),(12,9),(14,12),(9,11),(6,14),(6,11)], "#cf8155")
    poly([(5,8),(8,7),(9,5),(10,8),(12,8),(9,10),(7,11)], cream)
    stamp()
    for x,y in [(1,4),(7,1),(9,8)]:
        poly([(x,y+3),(x+2,y),(x+4,y+3),(x+4,y+5),(x+2,y+6),(x,y+5)], rose)
        pen.point((x+1,y+3),fill=blush)
    stamp()
    # Motion follow-up, grappling hook, rapid weapon swap and fall.
    for x,y in [(1,4),(6,4)]:
        line([(x,y),(x+4,y+4),(x,y+8)], ice, 2)
    line([(10,7),(14,7)], silver)
    stamp()
    line([(9,1),(11,3),(8,6),(8,10),(6,13),(3,13),(1,10),(2,7)], ice, 2)
    line([(1,8),(4,10)], silver, 2)
    stamp()
    line([(2,5),(12,5),(9,2)], gold, 2)
    line([(13,10),(3,10),(6,13)], ice, 2)
    stamp()
    line([(7,1),(7,9)], bone, 2)
    line([(3,6),(7,10),(11,6)], chalk, 2)
    line([(2,13),(6,12),(9,14),(14,12)], rose, 2)
    stamp()
    # Trap / ambush.
    line([(1,6),(4,10),(7,7),(10,10),(14,5)], bone, 2)
    line([(2,11),(4,13),(11,13),(13,10)], rose, 2)
    stamp()
    # A pair of eyes in the dark signals an approaching patrol.
    poly([(1,5),(4,5),(7,7),(6,10),(3,9)], lilac)
    poly([(8,7),(11,5),(14,5),(12,9),(9,10)], lilac)
    line([(4,6),(5,8)], "#68485e")
    line([(11,6),(10,8)], "#68485e")
    stamp()
    # A braced boot touches a pair of soft, outward-spreading impact lines.
    poly([(5,1),(9,1),(8,6),(12,7),(13,9),(4,9),(4,7)], green)
    line([(6,2),(6,5)], mint)
    line([(4,9),(12,9)], chalk)
    line([(1,10),(4,12),(11,12),(14,10)], mint)
    line([(6,14),(9,14)], green)
    stamp()
    # A cartridge over a closed box distinguishes missing storage from an empty magazine.
    poly([(4,1),(6,3),(6,8),(2,8),(2,3)], gold)
    line([(3,4),(3,7)], cream)
    line([(2,9),(7,9)], bronze, 2)
    line([(1,10),(1,13),(12,13),(12,11)], ice, 2)
    line([(9,3),(14,8)], rose, 2)
    line([(14,3),(9,8)], blush, 2)
    stamp()
    return atlas


def make_badges(atlas):
    """Give frequently stacked conditions their own readable, one-pixel strokes."""
    badges = Image.new("RGBA", (80, atlas.height // 16 * 10))
    # Coordinates describe the lit face of each glyph. A single dark pixel rims it.
    marks = {
        3: ("#d07182", "#ffd1bc", [(5,1),(7,4),(8,6),(7,8),(4,8),(2,6),(3,4)], [(4,5),(4,6),(5,7)]),
        9: ("#b78c68", "#ffe2a3", [(1,4),(4,3),(5,1),(6,3),(8,4),(6,6),(5,8),(4,6)], [(3,4),(5,3),(6,4)]),
        10: ("#cc994c", "#fff0ac", [(5,1),(8,2),(6,4),(8,4),(3,8),(4,5),(2,5)], [(4,4),(6,2)]),
        11: ("#dd8056", "#ffe6a3", [(5,1),(6,4),(8,3),(8,6),(6,8),(3,8),(1,6),(3,4),(3,6)], [(4,7),(5,5),(6,7)]),
        12: ("#7da67d", "#dff3b9", [(3,2),(6,2),(8,4),(8,6),(6,6),(6,8),(3,8),(3,6),(1,6),(1,4)], [(2,4),(3,4)]),
        13: ("#bd9e89", "#ffdfb7", [(2,2),(4,2),(4,3),(6,4),(5,5),(7,6),(8,6),(8,8),(6,8),(5,6),(3,5),(4,4),(2,4)], [(2,2),(3,3)]),
        14: ("#83acbf", "#def2e9", [(4,1),(5,1),(5,3),(7,2),(8,3),(6,5),(8,6),(7,7),(5,6),(5,8),(4,8),(4,6),(2,7),(1,6),(3,5),(1,3),(2,2),(4,3)], [(4,3),(4,6)]),
        17: ("#7698a1", "#e0eee0", [(1,2),(4,1),(8,2),(8,5),(6,7),(4,8),(1,5)], [(2,3),(4,2),(6,3)]),
        18: ("#9bc09b", "#edf3cf", [(4,1),(6,1),(6,3),(8,3),(8,6),(6,6),(6,8),(4,8),(4,6),(1,6),(1,3),(4,3)], [(2,4),(5,4),(5,2)]),
    }
    for i in range((atlas.width // 16) * (atlas.height // 16)):
        x, y = i % 8, i // 8
        cell = atlas.crop((16*x,16*y,16*x+16,16*y+16)).resize((10,10), Image.Resampling.NEAREST)
        if i in marks:
            face, light, outline, accent = marks[i]
            cell = Image.new("RGBA", (10,10))
            pen = ImageDraw.Draw(cell)
            pen.polygon(outline, fill=face)
            pen.line(accent, fill=light)
            if i == 12:
                pen.point([(3,5),(6,5)], fill="#312935")
            rim = Image.new("RGBA", cell.size, "#201924")
            rim.putalpha(cell.getchannel("A").filter(ImageFilter.MaxFilter(3)))
            rim.alpha_composite(cell)
            cell = rim
        badges.paste(cell, (10*x,10*y))
    return badges


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    atlas = make_atlas()
    atlas.save(root / "assets/vfx/combat_marks.png")
    make_badges(atlas).save(root / "assets/vfx/combat_badges.png")
