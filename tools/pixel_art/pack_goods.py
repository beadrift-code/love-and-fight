"""Inspection art for corked mine supplies, boxed ammunition and estate keys."""
from PIL import Image, ImageChops, ImageFilter

from .canvas import Canvas, save, INK, MID, IRON, SILVER, PARCH, BRASS, GOLD, OAK, WALNUT, WINE, ROSE, ICE


def flask(kind, dark, liquid, gleam):
    c = Canvas(28, 34)
    if kind == "wine":
        outline = [(10,3),(16,3),(16,12),(21,16),(21,30),(19,32),(8,32),(7,29),(7,16),(11,12)]
    elif kind == "antidote":
        outline = [(9,5),(17,5),(17,12),(22,16),(22,29),(19,31),(7,31),(5,28),(5,17),(10,12)]
    elif kind == "feather":
        outline = [(11,4),(16,4),(17,14),(21,17),(23,25),(20,30),(14,32),(7,30),(4,26),(6,19),(11,13)]
    else:
        outline = [(10,5),(17,5),(17,11),(22,15),(25,21),(25,26),(21,31),(17,32),(9,32),(4,28),(2,23),(3,18),(9,12)]
    c.poly("#737081", *outline, edge=INK)
    glass = c.im.getchannel("A")
    fluid = Canvas(28,34)
    fluid.poly(dark, (0,19),(8,17),(15,19),(24,16),(27,17),(27,33),(0,33))
    fluid.poly(liquid, (2,20),(7,18),(14,20),(22,18),(19,26),(15,29),(8,29),(5,26))
    fluid.line(gleam, (5,20),(8,19),(12,20))
    # Keep an unbroken outline around the glass, including the dark liquid.
    fluid.im.putalpha(ImageChops.multiply(fluid.im.getchannel("A"), glass.filter(ImageFilter.MinFilter(3))))
    c.paste(fluid.im, (0,0))
    c.box(OAK, (10,2,17,6), INK)
    c.line(GOLD, (11,3),(15,3))
    c.box(BRASS, (9,6,18,8), INK)
    c.line(PARCH, (10,6),(15,6))
    c.line("#d5d2cf", (11,10),(11,12),(7,16))
    if kind == "wine":
        c.box("#baa591",(9,20,19,27), INK)
        c.poly(WINE,(14,21),(17,23),(14,26),(12,23))
    elif kind == "feather":
        c.poly(PARCH,(11,26),(12,21),(20,16),(18,22),(15,23),(13,26))
        c.line("#65788c",(10,28),(18,19))
    elif kind == "antidote":
        c.box("#d0c8a6",(9,20,19,26), INK)
        c.line("#527068",(12,23),(16,23),width=2)
    elif kind == "elixir":
        c.poly(GOLD,(14,19),(18,23),(14,28),(10,23),edge=BRASS)
        c.dot(PARCH,(14,22))
    else:
        c.line("#edbcad",(6,22),(6,25),(8,27))
        c.dot(PARCH,(5,18),(7,17))
    return c.im


def ammo_box(case, trim, metal, marks):
    c = Canvas(32,28)
    c.poly(case,(2,8),(20,4),(29,8),(29,19),(12,24),(2,19),edge=INK)
    c.poly("#302c39",(3,10),(13,14),(28,10),(28,19),(12,23),(3,18))
    c.poly(case,(3,11),(12,15),(12,22),(3,18),edge=INK)
    c.poly(trim,(13,15),(28,11),(28,18),(13,22),edge=INK)
    c.poly(case,(2,8),(3,3),(20,0),(28,4),(27,8),(13,12),edge=INK)
    c.line(trim,(4,4),(20,1),(25,4))
    c.poly(INK,(3,9),(19,5),(28,8),(12,13))
    for x,y in [(6,9),(10,8),(14,7),(18,6)]:
        c.line(BRASS,(x,y),(x+4,y+2),width=2)
        c.dot(metal,(x,y-1),(x+1,y))
        c.dot(GOLD,(x+4,y+2))
    c.line(trim,(2,9),(12,14),(29,9))
    c.line("#b7a595",(4,16),(7,17))
    for i in range(marks):
        c.line(PARCH,(17+3*i,16-i),(17+3*i,18-i))
    return c.im


def key_art(kind):
    c = Canvas(16,16)
    if kind == "lab":
        c.poly("#638579",(1,5),(10,2),(14,10),(5,14),edge=INK)
        c.line(ICE,(3,6),(9,4))
        c.poly("#d6cb94",(7,8),(10,6),(12,8),(11,9),(8,10))
        c.line(PARCH,(9,10),(10,11))
    else:
        metal = {"mine": BRASS, "web": "#9693b2", "cellar": SILVER}[kind]
        c.line(INK,(5,6),(13,13),width=3)
        c.line(metal,(6,6),(13,13),width=2)
        c.line(metal,(11,11),(9,13))
        c.oval(metal,(1,1,8,8),INK)
        c.oval(INK,(3,3,6,6))
        if kind == "mine": c.line(GOLD,(2,3),(4,2),(6,2))
        if kind == "web":
            c.line(PARCH,(1,2),(8,7)); c.line(ICE,(2,7),(7,2))
        if kind == "cellar":
            c.poly(ROSE,(4,1),(7,4),(4,7),(2,4),edge=WINE)
    return c.im


def build():
    art = {
        "pot_heal": flask("heal", "#783849", "#bc5763", "#e28a80"),
        "pot_crimson_elixir": flask("elixir", "#522d45", "#a24c62", ROSE),
        "pot_feather": flask("feather", "#435268", "#779fb3", ICE),
        "med_antidote": flask("antidote", "#365957", "#619383", "#a6cfaa"),
        "gift_blood_wine": flask("wine", "#422338", "#80364b", ROSE),
        "ammo_lead": ammo_box(WALNUT, "#967451", SILVER, 1),
        "ammo_silver_ap": ammo_box("#49576c", "#71818d", PARCH, 2),
        "ammo_abyss_tungsten": ammo_box("#51405c", "#8d626e", ICE, 3),
    }
    icons = {}
    for item_id, master in art.items():
        cropped = master.crop(master.getbbox())
        save(cropped, f"items/inspection/{item_id}.png")
        icon = cropped.copy()
        icon.thumbnail((15,15), Image.Resampling.NEAREST)
        tile = Canvas(16,16)
        tile.paste(icon, ((16-icon.width)//2,(16-icon.height)//2))
        save(tile.im, f"items/{item_id}.png")
        icons[item_id] = tile.im
    for item_id, kind in {"key_miner_foreman":"mine", "key_spider_sanctum":"web",
                          "key_fungal_lab":"lab", "key_blood_cellar":"cellar"}.items():
        save(key_art(kind), f"items/{item_id}.png")
    return icons
