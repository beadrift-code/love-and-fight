"""Native-pixel nine-slice materials and maker's seals for the two estate counters."""
import random
from PIL import Image, ImageDraw
from .canvas import SPRITES


def material(fill, grain, outer, inner, glint, paper=False, wood=False):
    edge = 48
    im = Image.new("RGBA", (edge, edge))
    d = ImageDraw.Draw(im)
    d.rectangle((2, 0, 45, 47), fill=outer)
    d.rectangle((0, 2, 47, 45), fill=outer)
    d.rectangle((1, 1, 46, 46), fill=inner)
    d.rectangle((2, 2, 45, 45), fill=fill)
    rng = random.Random(487)
    for _ in range(45 if paper else 60):
        x, y = rng.randrange(4, 43), rng.randrange(4, 44)
        length = rng.randrange(3, 10) if wood else rng.randrange(1, 4)
        d.line((x, y, min(44,x+length), y), fill=rng.choice(grain))
    d.line((3, 2, 44, 2), fill=glint)
    d.line((3, 44, 45, 44), fill=inner)
    if paper:
        d.line((4, 5, 4, 41), fill=grain[0])
        d.line((44, 5, 44, 42), fill=grain[0])
        d.line((7, 43, 40, 43), fill=grain[0])
    else:
        for x, sx in ((3, 1), (44, -1)):
            for y, sy in ((3, 1), (44, -1)):
                d.line((x, y+4*sy, x, y, x+4*sx, y), fill=inner)
                d.point((x+sx, y+sy), fill=glint)
    return im


def seal(hall):
    im = Image.new("RGBA", (32, 36))
    d = ImageDraw.Draw(im)
    shade, mid, light = ("#53232a","#8c393b","#c26750") if hall else ("#233831","#3c6553","#6d8b65")
    for x, dy in ((7,0),(17,2)):
        d.polygon([(x,18),(x+8,18),(x+7,32+dy),(x+4,29+dy),(x,33+dy)], fill=shade)
        d.line((x+2,23,x+1,29+dy),fill=light)
    contour=[(4,7),(9,3),(14,3),(17,2),(23,4),(28,7),(28,11),(30,14),(28,21),(24,25),(20,26),(15,28),(9,26),(4,23),(2,18),(3,13)]
    d.polygon([(x,y+1) for x,y in contour],fill="#34221e")
    d.polygon(contour,fill=mid,outline=shade)
    d.ellipse((5,5,26,25),outline=light,width=2)
    d.ellipse((7,7,25,24),outline=shade)
    ink="#f1c781"
    if hall:
        d.polygon([(7,19),(12,17),(15,12),(17,10),(18,8),(21,8),(22,10),(25,11),(21,12),(20,17),(17,20),(13,21),(15,18),(9,21)],fill=ink)
        d.line((12,18,17,14),fill="#956d4e")
        d.point((20,10),fill=shade)
    else:
        d.ellipse((9,8,19,18),outline=ink,width=2)
        d.line((18,17,23,22),fill=ink,width=3)
        d.line((12,12,14,10),fill="#fff0b2")
    return im


def build():
    atlas = Image.new("RGBA",(48*6,48))
    for i, args in enumerate([
        ("#443127",["#48352a","#402e25"],"#21191a","#795641","#9e7451",False,True),
        ("#dcc398",["#d6bc91","#e1c99f"],"#583e33","#b08e62","#f4dfb5",True,False),
        ("#462930",["#492c34","#43262d"],"#22191e","#865d48","#c29163"),
        ("#2c413a",["#30453d","#293d36"],"#192320","#67705a","#ac9770"),
        ("#c59a5c",["#cba266","#c1985a"],"#49362c","#916b48","#f0cf89"),
        ("#23262a",["#27292d","#24282c"],"#19181c","#57504a","#8d7861")]):
        atlas.paste(material(*args),(i*48,0))
    atlas.save(SPRITES/"ui/ui_counter_materials.png")
    seals = Image.new("RGBA",(64,36))
    seals.paste(seal(True),(0,0))
    seals.paste(seal(False),(32,0))
    seals.save(SPRITES/"ui/ui_counter_seals.png")


if __name__ == "__main__":
    build()
