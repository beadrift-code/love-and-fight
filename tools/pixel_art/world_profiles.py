"""World-scale side profiles cut from the corresponding estate portrait masters.

The cuts include the hair, headpiece and jaw. The coat, working arms and pose
are drawn separately. All coordinates are on the original first expression.
"""
from functools import lru_cache
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

ROOT = Path(__file__).parent / "masters"
RESIDENTS = ("vivian","arachne","luna","ignis","celine")
VENDORS = ("smith","alchemy","furniture")
# Native width, height, top-left in the world frame, portrait boundary.
CUTS = {
    "vivian": ((21,20),(14,2),[(5,21),(8,12),(14,6),(24,3),(33,1),(40,2),(46,2),(52,4),(58,9),
        (61,18),(60,27),(57,33),(55,37),(57,43),(53,46),(54,52),(50,54),(45,50),(44,44),(40,42),
        (36,43),(34,49),(29,51),(24,48),(23,44),(20,44),(16,50),(13,52),(11,49),(12,44),(15,40),(11,35),(6,32)]),
    "arachne": ((21,20),(14,2),[(5,27),(6,18),(9,10),(17,5),(25,2),(32,2),(38,1),(45,2),(51,1),
        (57,4),(60,10),(62,16),(62,21),(58,25),(58,32),(55,35),(56,40),(50,44),(43,45),(40,44),
        (36,48),(33,52),(28,52),(23,49),(22,46),(18,48),(16,47),(17,43),(16,39),(12,34),(9,33),(7,36),(5,34)]),
    "luna": ((24,21),(12,1),[(2,18),(7,13),(10,8),(17,4),(24,1),(34,1),(41,3),(49,6),(54,12),
        (57,17),(60,20),(63,24),(61,29),(63,34),(60,38),(61,43),(56,48),(48,50),(43,47),(40,48),
        (36,53),(30,53),(26,49),(22,48),(17,51),(12,50),(9,48),(5,48),(2,42),(3,35),(5,29),(5,26),(2,24)]),
    "ignis": ((23,22),(12,0),[(1,39),(4,27),(5,18),(9,11),(16,5),(22,4),(25,5),(29,2),(37,2),
        (41,3),(45,1),(50,2),(51,5),(56,3),(60,0),(61,0),(60,7),(58,11),(62,15),(62,23),
        (60,28),(63,34),(62,43),(58,49),(52,51),(48,48),(43,49),(38,47),(35,47),(33,52),(27,54),
        (22,49),(20,44),(18,45),(13,48),(11,45),(12,41),(8,35),(5,37),(3,42)]),
    "celine": ((22,22),(13,0),[(3,34),(6,28),(8,18),(10,10),(16,4),(21,1),(33,1),(39,3),(45,6),
        (49,13),(53,21),(56,27),(57,32),(60,36),(62,42),(62,48),(57,47),(53,45),(51,52),
        (46,50),(40,45),(37,44),(34,49),(30,52),(24,49),(22,46),(19,45),(17,48),(10,54),(9,49),(11,43),(8,41),(5,43)]),
    "smith": ((23,21),(12,1),[(13,10),(15,7),(20,4),(24,2),(29,2),(33,3),(37,5),(40,9),(40,12),
        (39,14),(41,17),(39,19),(41,23),(42,26),(41,31),(38,34),(31,36),(25,35),(21,33),
        (18,31),(16,27),(14,24),(13,20),(12,17)]),
    "alchemy": ((21,23),(13,0),[(4,27),(8,19),(10,13),(14,7),(20,3),(25,1),(30,1),(33,4),(36,8),
        (38,13),(37,15),(39,18),(37,19),(36,24),(34,28),(32,29),(32,34),(29,39),(28,42),
        (23,39),(20,34),(16,32),(10,34),(4,33),(2,31)]),
    "furniture": ((21,20),(14,2),[(5,14),(5,9),(9,5),(11,2),(16,1),(20,1),(23,2),(26,1),(32,3),
        (35,5),(37,10),(37,13),(39,18),(38,20),(37,24),(35,28),(31,30),(30,34),(27,36),
        (23,34),(19,33),(18,30),(15,28),(13,24),(11,21),(8,19)]),
}


@lru_cache(maxsize=None)
def head(kind):
    resident = kind in RESIDENTS
    row = RESIDENTS.index(kind) if resident else VENDORS.index(kind)
    file = "residents.png" if resident else "merchants.png"
    box = (0,row*80,64,(row+1)*80) if resident else (row*52,0,(row+1)*52,52)
    with Image.open(ROOT / file) as sheet:
        portrait = sheet.crop(box).convert("RGBA")
    size, at, boundary = CUTS[kind]
    mask=Image.new("L",portrait.size)
    ImageDraw.Draw(mask).polygon(boundary,fill=255)
    portrait.putalpha(mask)
    head=portrait.crop(mask.getbbox()).resize(size,Image.Resampling.BOX)
    if resident: head=ImageOps.mirror(head)
    alpha=head.getchannel("A").point(lambda a: 255 if a>=120 else 0)
    # Portraits already contain coloured shadows. Lift the midtones for a sprite
    # that will receive a second, live light pass from the forge or mine.
    rgb=ImageEnhance.Color(head.convert("RGB")).enhance(0.70 if kind=="smith" else 0.92)
    curve=((0,0),(28,31),(60,80),(110,141),(165,194),(215,231),(255,255))
    levels=[]
    for (start,a),(end,b) in zip(curve,curve[1:]):
        levels.extend(round(a+(b-a)*(v-start)/(end-start)) for v in range(start,end))
    levels.append(255)
    color=rgb.point(levels*3).quantize(colors=22,method=Image.Quantize.MEDIANCUT,kmeans=1,
                                       dither=Image.Dither.NONE).convert("RGBA")
    color.putalpha(alpha)
    full=(size[0]+2,size[1]+2)
    edge=Image.new("L",full)
    edge.paste(alpha,(1,1))
    outline=Image.new("RGBA",full,(44,35,49))
    outline.putalpha(edge.filter(ImageFilter.MaxFilter(3)))
    outline.alpha_composite(color,(1,1))
    return outline,(at[0]-1,at[1]-1)
