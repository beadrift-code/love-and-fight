"""Paint the twelve illustrated fantasy long arms in the catalogue's fourth plate."""
from pathlib import Path
from PIL import Image, ImageDraw

PLATE = Path(__file__).with_name("masters") / "inventory/weapons/page_4.png"
# Walnut, lit wood, metal shadow, steel, polished edge, enamel, silhouette.
FINISH = [
    ("#62483d","#aa7351","#594d4b","#8f7866","#c3a58a","#b2704f",0),
    ("#523d33","#9a6441","#434959","#78878d","#cbc8b3","#927151",1),
    ("#403539","#936448","#343c51","#687d86","#b7ced1","#7aadb2",2),
    ("#674944","#b78059","#485167","#97a8b0","#eef0df","#a5c7d3",3),
    ("#493245","#976348","#65504a","#ad8759","#f2d19c","#c8575b",4),
    ("#3c304b","#73507a","#383653","#776885","#d1c8e2","#ab83e8",5),
]
INK = "#262332"

def sprite(index):
    cannon = index >= 6
    tier = index % 6
    dark, wood, shade, steel, light, enamel, style = FINISH[tier]
    pic = Image.new("RGBA",(184,80))
    d = ImageDraw.Draw(pic)
    def face(vertices, fill, outline=INK):
        d.polygon(vertices, fill=fill, outline=outline, width=2)
    def line(vertices,color,width=1):
        d.line(vertices, fill=color,width=width)
    # The rear sweep and crest are the strongest identifying shapes at pack size.
    heel = [61,54,55,59,60,64][tier]
    x0 = 12 if cannon else 3
    start = 66 if cannon else 61
    end = [157,173,149,176,162,174][tier] if not cannon else [143,158,156,139,170,158][tier]
    top = [28,24,27,23,24,21][tier]-(5 if cannon else 0)
    bottom = top+(20+tier%3 if cannon else 9+tier%2)
    face([(x0,heel-15),(x0+16,heel-18),(39,36),(53,31),(start+17,30),
          (end-15,bottom-2),(end-17,bottom+4),(85,bottom+6),(66,40),(51,41),
          (42,49),(29,49),(x0+3,heel+3)],dark)
    face([(x0+3,heel-13),(20,heel-16),(42,37),(56,33),(71,33),(64,38),(47,40),
          (31,46),(x0+5,heel)],wood,None)
    for x,y in [(14,48),(22,43),(31,41),(40,38)]:
        line([(x+x0//2,y),(x+7+x0//2,y-3),(x+10+x0//2,y-3)],dark)
    line([(x0,heel-14),(x0+3,heel+1)],light,3)
    belly = 5 if cannon else 2
    flare = [2,9,3,5,6,8][tier] if cannon else (3 if tier in (3,5) else 1)
    face([(start-6,top-2),(start+16,top-3),(end-9,top),(end-3,top-flare),
          (end,top-flare+2),(end,bottom+flare),(end-4,bottom+flare+1),
          (end-11,bottom),(start+10,bottom+belly),(start-8,bottom+1)],shade)
    face([(start-5,top),(start+16,top-1),(end-8,top+1),(end-4,top-flare+2),
          (end-5,top+4),(start-3,top+4)],steel,None)
    line([(start,top),(start+17,top-1),(end-12,top+1)],light)
    line([(start+2,bottom-3),(end-10,bottom-3)],steel,2)
    for band in [start+3,start+14,end-15]:
        line([(band,top),(band-1,bottom)],INK,4)
        line([(band,top),(band-1,bottom-2)],light if tier>=3 else steel,2)
    face([(end-4,top-flare+1),(end,top-flare+2),(end,bottom+flare),
          (end-4,bottom+flare-1)],steel)
    line([(end-2,top-flare+3),(end-2,bottom+flare-2)],shade)
    # Lit grip medallion and inset ornaments echo each family's rank palette.
    d.arc((43,32,60,49),4,170,fill=light,width=2)
    face([(45,34),(53,29),(66,30),(70,35),(64,39),(52,38)],steel)
    d.ellipse((56,31,62,37),fill=dark,outline=light)
    line([(57,33),(60,32)],enamel)
    if style==0:
        for x,y in [(88,top+3),(108,bottom-3),(126,top+2),(82,bottom-2)]:
            line([(x,y),(x+4,y+1),(x+6,y)],wood,2)
        for x in (33,36,39): line([(x,42),(x+3,47)],"#c9b68d",2)
    else:
        motif_y=(top+bottom)//2
        for x in range(start+22,end-17,15):
            line([(x,motif_y+1),(x+4,motif_y-2),(x+8,motif_y+1),
                  (x+12,motif_y-2)],enamel if style>=3 else steel)
        if style>=3:
            for x in (start+20,end-20):
                face([(x-3,top+2),(x,top-5),(x+3,top+1),(x,top+4)],enamel)
                d.point((x,top-2),fill=light)
            line([(16,heel-10),(22,heel-14),(29,heel-13),(36,42)],light)
        if style==5:
            for x in [start+10,start+24,end-19]:
                face([(x-5,top),(x-7,top-9),(x+3,top-4),(x+8,top)],shade)
                line([(x-6,top-7),(x,top-2)],enamel)
    if cannon and tier in (2,3,5):
        for x in range(start+22,end-17,12):
            face([(x,top+6),(x+6,top+5),(x+4,bottom-3),(x-2,bottom-3)],steel)
            line([(x,top+7),(x+3,top+6)],light)
    return pic.crop(pic.getbbox())

def build():
    plate=Image.new("RGBA",(576,768))
    for i in range(12):
        im=sprite(i)
        plate.alpha_composite(im,((i%3)*192+(192-im.width)//2,(i//3)*192+(192-im.height)//2))
    plate.save(PLATE)

if __name__=="__main__":
    build()
