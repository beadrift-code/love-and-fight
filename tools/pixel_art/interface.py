"""Shared nine-slice skins and low-intensity candlelight, sampled without filtering."""
from PIL import Image
from . import counter_skin, treasure_card
from .canvas import Canvas, SPRITES, save, GOLD, BRASS

def build():
    inventory_art()
    counter_skin.build()
    treasure_card.build()
    for name,fill,edge,glint in [
        ("panel_gothic","#262333","#706777","#968775"),
        ("btn_normal","#393444","#6a626f","#8c8290"),
        ("btn_hover","#48404c","#ae916f","#e9c68d"),
        ("btn_pressed","#4a3940","#c09a6d","#edc586"),
        ("btn_disabled","#292733","#484551","#615a64"),
    ]:
        c=Canvas(24,24)
        c.box("#1c1925",(0,0,23,23));c.box(fill,(1,1,22,22),edge)
        c.line(glint,(2,1),(5,1));c.dot(glint,(1,2));c.line("#302a36",(2,21),(21,21))
        c.im.save(SPRITES / "ui" / f"ui_{name}.png")
    c=Canvas(40,40)
    for y in range(40):
        for x in range(40):
            value=max(0,1-(((x-19.5)/20)**2+((y-20)/20)**2))**2
            if value: c.dot((236,164,93,int(value*42)//4*4),(x,y))
    save(c.im,"furniture/candle_glow.png")


# These are drawn at the interface's native scale. Every dot becomes two screen
# pixels at the regular 1280x720 window; keep pictograms legible in a 16px slot.
INVENTORY_MARKS = {
    "bag":       "...mmm../..m...m./..mmmmm./.mlllllm/.mlmmmlm/.mmmmmmm/.mmlmlmm/..mmmmm.",
    "rig":       ".m....m./.lm..ml./..lmmm../llllllll/mlmllmlm/mmmmmmlm/.mm..mm.",
    "safe":      "..mmm.../.mm.mm../.m...m../llllllll/lmmmmmlm/lmmlmmlm/lmm.mmlm/.mmmmmm.",
    "stash":     "..llllll../.lmmlmmlm./.mmmmmmmm./llllllllll/lmmlmmlmml/lmmlmmlmml/.mmmmmmmm.",
    "primary":   ".......ll/......lml/.....lmm/....lmm/.m.lmm/..lmm/..mlm/.lm..m/mm",
    "secondary": "....l...../.....lm.../...m..lm../....m..lm./.m...mmlm./..lmmmml../..mml..m../.mm......m",
    "pickaxe":   "....llll../..llmmmlm./.lm...m.lm/....mm...m/...lm/..lm/.lm/mm",
    "helmet":    "...lll.../..lmmml../.lmmmmlm./.mmmmmmm./lllllllll/.mm...mm./..m....m.",
    "armor":     ".ml...lm./llllmllll/mmmlllmmm/..mmmml../..mmlmm../..mmmmm../..lmmml..",
    "legs":      ".llllll./.mmmlmm./.mmm.mm./.lm..lm./.lm..lm./.mm..mm./lll..lll",
    "charm":     "l.....l/.m...m./..l.l../...l.../..mll../.mlmlm./..mmm../...m...",
    "scale":     "...ll.../..l..l../..mmmm../..llll../.lmmmml./lmmmmmlm/llllllll",
    "coin":      "..llll../.lmmmlm./lmmlmmlm/lmllmmlm/lmmlmmlm/.lmmmlm./..llll..",
    "lantern":   "...mm.../..m..m../..llll../.mmmmmm./..m..m../..mllm../..mllm../.llllll.",
    "search":    "..llll../.lm..ml./.m....m./.m....m./.lm..ml./..lllm../......lm/.......lm",
    "sealed":    "...llll../..lmmmml./.....mml./....llm../...lm..../...m...../........./...ll....",
    "bleed":     "....l..../...llm.../...lmm.../..lmmml../.lmlmml../.lmmmml../..mmmm...",
    "fracture":  ".ll...mm./.ll..mlm./..lm.ml../...lmm.../...mm..../..lmml.../.mlm.ll../.mm..ll..",
    "poison":    "...lll.../..lmmml../.lmmmmml./.mm.mm.m./.mmmmmmm./..mmmmm../...mlm...",
}


def inventory_art():
    marks=Canvas(12*len(INVENTORY_MARKS),12)
    for i,pattern in enumerate(INVENTORY_MARKS.values()):
        rows=pattern.split("/")
        x=i*12+(12-max(map(len,rows)))//2
        y=(12-len(rows))//2
        for yy,row in enumerate(rows):
            for xx,mark in enumerate(row):
                if mark in "lm": marks.dot("#ffffff" if mark=="l" else "#b4a9b5",(x+xx,y+yy))
    marks.im.save(SPRITES/"ui/ui_inventory_marks.png")
    c=Canvas(20,20)
    c.box("#17151f",(1,0,18,19)); c.box("#17151f",(0,1,19,18))
    c.box("#645a67",(1,1,18,18)); c.box("#282532",(2,2,17,17))
    c.line("#776a70",(4,1),(15,1)); c.line("#39333f",(3,17),(16,17))
    for x in (2,17):
        c.dot("#caa479",(x,2)); c.dot("#6f5d60",(x,16))
    c.im.save(SPRITES/"ui/ui_inventory_frame.png")
    c=Canvas(78,84,"#221f2d")
    # A shallow stone niche gives the paper doll a fixed ground line.
    c.poly("#2c2736",(8,76),(8,26),(13,19),(29,10),(39,5),(49,10),(65,19),(70,26),(70,76))
    c.line("#413847",(8,73),(8,26),(14,19),(39,5),(64,19),(70,26),(70,73))
    c.line("#4a3f4b",(12,66),(12,28),(16,22),(39,9),(62,22),(66,28),(66,66))
    c.line("#332d3b",(15,68),(15,31),(20,23),(39,13),(58,23),(63,31),(63,68))
    for x in (9,67):
        for y in (32,52,69): c.line("#51424a",(x,y),(x+2,y))
    c.box("#332b38",(4,74,73,78)); c.line("#776358",(10,74),(66,74))
    c.line("#493e46",(6,78),(71,78)); c.box("#292432",(1,80,76,83))
    c.im.save(SPRITES/"ui/ui_hunter_niche.png")
