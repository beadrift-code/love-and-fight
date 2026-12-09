"""Furniture catalogue, matching footprint-sized sprites and side-view architectural fittings."""
import json
from pathlib import Path
from PIL import Image, ImageDraw

from .canvas import *

# A cell occupies eight master pixels; the doubled exports occupy sixteen world pixels.
SIZES = {
    (3,2): "coffin_bed oak_bed silk_hammock jelly_bed gold_hoard_bed prayer_cot dining_table crystal_cushion",
    (1,2): "candelabra soul_lantern gargoyle amber_lamp obsidian_brazier relic_chalice",
    (2,2): "chandelier cauldron spider_loom glow_lantern treasure_chest_decor star_altar moon_chandelier silk_chandelier slime_fountain relic_heart relic_idol",
    (2,3): "vanity_mirror velvet_drape bookshelf wine_cabinet silk_canopy alchemy_shelf lava_drape astral_orrery relic_painting",
    (3,3): "fireplace blood_organ dragon_throne",
    (3,1): "crimson_rug silk_carpet",
    (1,1): "rose_vase",
}


def stall(kind):
    c=Canvas(40,28); a={"smith":"#6d5261","furn":"#92715b","alch":"#536b76"}[kind]
    for x in (3,35):plank(c,x,6,3,22)
    c.poly(a,(0,9),(4,2),(31,1),(39,7),(39,10),(32,10),(29,8),(24,10),(18,8),(12,10),(8,8),(3,10),edge=INK)
    for x in (6,16,26):c.line(BRASS,(x,3),(x-2,7))
    plank(c,1,21,38,4);plank(c,3,25,34,3)
    for x in (8,15,27): 
        if kind=="alch": c.oval("#729487",(x,17,x+4,20),INK);c.dot(GOLD,(x+2,16))
        elif kind=="furn": c.box(OAK,(x,17,x+4,20),INK);c.line(PARCH,(x,17),(x+2,17))
        else: c.line(SILVER,(x,19),(x+4,16),width=2);c.dot(BRASS,(x,20))
    return c.im


def carriage():
    c=Canvas(48,32)
    for x in (10,37):
        c.oval(WALNUT,(x-5,21,x+5,31),INK);c.oval(IRON,(x-3,23,x+3,29),BRASS)
        c.line(WALNUT,(x-3,26),(x+3,26));c.line(WALNUT,(x,23),(x,29));c.dot(GOLD,(x,26))
    c.poly("#79574b",(1,21),(3,10),(7,5),(14,2),(32,2),(39,5),(44,12),(45,22),(40,25),(9,24),edge=INK)
    c.poly(WINE,(2,13),(4,6),(11,2),(30,1),(38,4),(42,9),(36,8),(30,6),(10,7),(6,12),edge=INK)
    for x in (9,19,31): c.box(WALNUT,(x,9,x+7,19),INK);c.box("#b28a80",(x+1,10,x+5,15));c.line(BRASS,(x+3,10),(x+3,15))
    plank(c,3,21,40,3);c.line(BRASS,(42,12),(46,12),(46,15));flame(c,45,20)
    return c.im


def roof():
    c=Canvas(150,29)
    # Slate courses on a mansard roof, with an iron finial over the dormer.
    c.box("#6b5456",(23,4,30,22),INK); c.box("#a08376",(22,3,31,5),INK)
    base=[(0,26),(8,22),(15,12),(19,10),(131,10),(135,13),(143,23),(149,25),(149,27),(0,28)]
    c.poly("#4d4757",*base,edge=INK)
    for y,left in ((13,16),(16,14),(19,11),(22,8),(25,3)):
        c.line("#706574",(left,y),(149-left,y))
        for x in range(left+2+(y%2)*3,146-left,8):
            c.line("#3a3545",(x,y+1),(x-1,y+2))
    c.line("#aa8980",(18,10),(131,10))
    c.poly("#5b4653",(58,23),(75,5),(92,23),edge=INK)
    c.line("#ba9990",(57,23),(75,4),(93,23),width=2)
    c.line("#423845",(61,23),(75,8),(88,22))
    c.oval("#352f42",(70,12,80,22),BRASS); c.line("#af9393",(73,18),(77,18));c.line("#af9393",(75,15),(75,20))
    c.line(INK,(75,0),(75,5));c.dot(GOLD,(75,1))
    for x in (7,141): c.line(INK,(x,19),(x,25));c.dot(BRASS,(x,18))
    c.line(BRASS,(1,26),(148,26)); c.line(WALNUT,(2,27),(147,27))
    return c.im


def tree(variant):
    c=Canvas(37,48); shadow="#484453"; mid="#5d5962"; color="#766b6b"; rim="#928078"
    c.line("#4a3c42",(16,47),(18,36),(18,21),width=4)
    for x,y,stem in ((6,22,31),(29,17,31),(9,13,26),(25,9,22),(15,6,20)):
        c.line("#59474b",(18,stem),(x,y+1),width=2)
    for j,(x,y,w) in enumerate(((14,7,9),(22,10,12),(8,13,11),(26,17,10),(13,18,14),(7,22,9),(23,22,10))):
        y+=variant*(j%3-1)
        c.poly(shadow,(x-w//2-2,y),(x-w//2,y-4),(x-1,y-6),(x+4,y-5),(x+w//2+2,y),(x+w//2,y+4),(x+1,y+6),(x-w//2,y+4))
        c.poly(mid,(x-w//2-1,y),(x-w//2,y-3),(x-1,y-5),(x+4,y-3),(x+5,y),(x+1,y+2),(x-3,y+1))
        c.line(color,(x-w//2,y-2),(x-2,y-4),(x+1,y-4))
        c.dot(rim,(x-3,y-4),(x+1,y-3))
    c.line("#846752",(17,43),(19,37),(19,31)); c.line(WALNUT,(13,47),(17,45),(21,47))
    return c.im


def finish_room_sprite(item, world):
    """Place the marks that would otherwise vanish in an eight-pixel-wide furnishing."""
    d = ImageDraw.Draw(world)
    if item == "furn_rose_vase":
        d.line(((3,5),(3,3),(2,2)), fill="#57765a")
        d.line(((3,4),(5,2)), fill="#81a27b")
        for x,y in ((2,2),(5,1)):
            d.rectangle((x-1,y,x+1,y+1), fill="#96374f")
            d.point((x,y), fill="#eb8890")
        d.line((2,5,4,5), fill="#f0d9bd")
        d.point((3,6), fill="#a1adc0")
    elif item == "furn_soul_lantern":
        d.line((4,5,4,9), fill="#76d6b9")
        d.line((3,7,3,9), fill="#c8f1cf")
        d.point((4,8), fill="#e6ffe4")
        d.line((2,10,5,10), fill="#aa8b87")
    elif item == "furn_amber_lamp":
        d.line((2,5,4,3), fill="#c59766")
        d.point((5,9), fill="#ffe4a0")
    elif item == "furn_candelabra":
        for x,y in ((1,5),(4,3),(6,5)):
            d.line((x,y,x,y+2), fill="#f9d38a")
            d.point((x,y), fill="#fff0ba")
        d.point((4,11), fill="#deb67c")
    elif item == "furn_obsidian_brazier":
        d.line((4,5,3,8), fill="#ffb855")
        d.point((4,7), fill="#ffe49a")
    elif item == "furn_relic_chalice":
        d.line((1,4,5,4), fill="#ddb374")
        d.point((3,7), fill="#ab4c59")
    elif item == "furn_gargoyle":
        d.point((5,4), fill="#ccab89")
        d.line((1,3,2,5), fill="#977f8e")
    elif item in ("furn_bookshelf", "furn_wine_cabinet", "furn_alchemy_shelf"):
        x0,y0,x1,y1 = world.getbbox()
        for row,y in enumerate((y0+(y1-y0)*2//5, y0+(y1-y0)*2//3)):
            for j,color in enumerate(("#a47768", "#81a6a0", "#c4a46f")):
                x=x0+2+j*max(2,(x1-x0-4)//3)
                if item=="furn_bookshelf":
                    d.line((x,y+1,x,y-1+j%2), fill=color)
                else:
                    d.point((x,y), fill=color if row else "#c1bbab")
                    d.point((x,y+1), fill="#b36c7d" if item=="furn_wine_cabinet" else color)


def build_furniture():
    manifest = json.loads((Path(__file__).resolve().parents[2] / "scripts/data/furniture_art.json").read_text())
    master = Image.open(Path(__file__).parent / "masters/furniture.png").convert("RGBA")
    save(master, "furniture/market_catalogue.png")
    sizes = {"furn_" + name: (w * 8, h * 8) for (w, h), names in SIZES.items() for name in names.split()}
    sizes.update(furn_stash_chest=(24, 16), prop_workbench=(24, 16))
    cell = manifest["cell"]
    columns = manifest["columns"]
    for i, item in enumerate(manifest["items"]):
        x, y = i % columns * cell, i // columns * cell
        swatch = master.crop((x, y, x + cell, y + cell))
        swatch = swatch.crop(swatch.getbbox())
        w, h = sizes[item]
        # In side view, low beds occupy their floor span; long ceiling chains start at the beam.
        factor = min(w / swatch.width, h / swatch.height)
        flat = item in ("furn_coffin_bed", "furn_oak_bed", "furn_prayer_cot", "furn_gold_hoard_bed")
        width = w if flat else max(1, round(swatch.width * factor))
        height = max(1, round(swatch.height * factor))
        small = swatch.resize((width, height), Image.Resampling.NEAREST)
        world = Image.new("RGBA", (w, h))
        ceiling = item.endswith("chandelier") or item == "furn_glow_lantern"
        world.paste(small, ((w - width) // 2, 0 if ceiling else h - height))
        finish_room_sprite(item, world)
        save(world, "furniture/" + item + ".png")


def build():
    build_furniture()
    for kind in ("smith","furn","alch"):save(stall(kind),f"furniture/prop_shop_{kind}.png")
    save(carriage(),"furniture/prop_carriage.png")
    save(roof(),"furniture/manor_roof.png")
    save(strip([tree(i) for i in range(2)]),"furniture/estate_trees.png")
