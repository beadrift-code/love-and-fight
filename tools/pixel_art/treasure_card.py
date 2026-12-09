"""Native-pixel gilt mount and transmitted light for a museum discovery."""
from math import cos, sin, pi, sqrt
from .canvas import Canvas, SPRITES

INK, SHADOW, COPPER, GOLD, LIGHT = "#21151f", "#55313a", "#986545", "#ce9a63", "#f9d996"
WINE, VELVET, RUBY, ROSE = "#3b2231", "#29202c", "#a54253", "#ec9190"


def bevel(c, x0, y0, x1, y1, cut, fill, edge=None):
    c.poly(fill, (x0+cut,y0),(x1-cut,y0),(x1,y0+cut),(x1,y1-cut),
           (x1-cut,y1),(x0+cut,y1),(x0,y1-cut),(x0,y0+cut),edge=edge)


def cut_ruby(c, x, y, radius):
    r = radius
    c.poly(SHADOW,(x,y-r-2),(x+r+2,y),(x,y+r+2),(x-r-2,y),edge=GOLD)
    c.poly(RUBY,(x,y-r),(x+r,y),(x,y+r),(x-r,y),edge=INK)
    c.poly(ROSE,(x-r+1,y),(x,y-r+1),(x-1,y+1))
    c.poly("#712c43",(x+1,y+1),(x+r-1,y),(x,y+r-1))
    c.dot("#ffe5bd",(x-1,y-1))


def face():
    c = Canvas(154,206)
    bevel(c,4,11,151,196,9,INK)
    bevel(c,2,9,149,194,9,SHADOW,INK)
    bevel(c,3,8,150,193,9,GOLD)
    bevel(c,5,10,148,191,8,INK,COPPER)
    bevel(c,7,12,146,189,7,VELVET,GOLD)
    bevel(c,10,15,143,186,6,"#30212d",SHADOW)
    # A silk-lined lancet arch, inlaid with an engraved celestial dial.
    center = (76,86)
    arch = [(16,131),(16,69),(21,56),(30,44),(50,33),(66,29),(76,23),
            (86,29),(102,33),(122,44),(131,56),(136,69),(136,131)]
    c.poly("#492a39",*arch,edge=COPPER)
    c.line("#795147",*((x, y+2) for x,y in arch[1:-1]))
    for r,color in [(54,"#492a39"),(48,"#502c3c"),(41,"#572d3b"),(33,"#5c303d"),(24,"#613340")]:
        c.oval(color,(center[0]-r,center[1]-r,center[0]+r,center[1]+r))
    for rad,col in [(44,"#6d4246"),(42,"#5e3940"),(33,"#6a3d42")]:
        c.d.ellipse((76-rad,86-rad,76+rad,86+rad),outline=col)
    for i in range(64):
        a = i*pi/32
        outer = 47 if i%4==0 else 45
        c.line("#815349" if i%4==0 else "#684248",
               (round(76+43*cos(a)),round(86+43*sin(a))),
               (round(76+outer*cos(a)),round(86+outer*sin(a))))
    for side in (-1,1):
        def mirror(points):
            return tuple((76+side*x,y) for x,y in points)
        for y in (44,116):
            c.line(COPPER,*mirror([(63,y-3),(60,y),(60,y+4)]))
            c.dot(LIGHT,*mirror([(62,y-2)]))
        # Gilded wing clasps hang from the crown and grip the bottom corners.
        for dx,dy in [(0,0),(5,2),(11,4)]:
            c.poly(COPPER,*mirror([(9+dx,14+dy),(15+dx,12+dy),(26+dx,13+dy),
                                    (22+dx,16+dy),(15+dx,17+dy)]),edge=SHADOW)
            c.line(GOLD,*mirror([(12+dx,14+dy),(16+dx,13+dy),(22+dx,13+dy)]))
        c.line(GOLD,*mirror([(68,29),(68,21),(63,16),(52,16)]))
        c.line(LIGHT,*mirror([(68,25),(68,21),(64,17)]))
        c.line(COPPER,*mirror([(63,183),(68,178),(68,165)]))
        c.line(GOLD,*mirror([(47,183),(60,183),(66,177)]))
        c.line(GOLD,*mirror([(62,137),(55,137),(53,139),(32,139)]))
    # Footer and top ribbon leave live text and artwork free of baked lettering.
    bevel(c,12,133,140,176,4,"#30222c",SHADOW)
    c.line(COPPER,(18,135),(48,135)); c.line(COPPER,(105,135),(134,135))
    c.line(SHADOW,(24,158),(128,158)); c.line(COPPER,(55,158),(98,158))
    c.poly(WINE,(42,18),(69,18),(76,15),(83,18),(110,18),(106,25),(110,31),(44,31),(47,25),edge=COPPER)
    c.line(GOLD,(49,31),(104,31))
    for x,y in [(12,20),(140,20),(12,181),(140,181)]:
        c.oval(COPPER,(x-1,y-1,x+1,y+1));c.dot(LIGHT,(x-1,y-1))
    c.poly("#86583f",(55,10),(65,9),(70,4),(76,0),(83,5),(88,10),(98,11),
           (85,14),(76,18),(66,14),edge=INK)
    c.line(LIGHT,(60,10),(67,10),(72,5))
    cut_ruby(c,76,9,6)
    c.line(GOLD,(48,185),(66,185),(76,193),(86,185),(104,185))
    c.line(COPPER,(57,190),(66,190),(76,201),(86,190),(95,190))
    cut_ruby(c,76,193,7)
    return c.im


def build():
    dest = SPRITES / "ui"
    face().save(dest / "ui_treasure_folio.png")
    glow = Canvas(128,128)
    for y in range(128):
        for x in range(128):
            r = sqrt(((x-63.5)/64)**2+((y-63.5)/64)**2)
            if r >= 1:
                continue
            light = 1-r
            glow.dot((255, round(70+130*light**2), round(93+42*light),
                      round(235*light**1.7)), (x,y))
    glow.im.save(dest / "ui_treasure_glow.png")


if __name__ == "__main__":
    build()
