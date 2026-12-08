"""Short single-purpose effects in the format used by the game's SpriteFrames loader."""
import json
import math
from .canvas import Canvas, SPRITES, strip, INK, BRASS, GOLD, ICE, PARCH, ROSE, SILVER


def build():
    path=SPRITES.parent / "vfx"
    for key in ("impact","parry","pickup","lift"):
        frames=[]
        for i in range(5):
            c=Canvas(28,28); x,y=14,14
            hi=ICE if key=="parry" else GOLD
            if key=="parry":
                points=[(x-3+i,y-7-i),(x+1+i,y-4),(x+3+i,y),(x+i,y+4),(x-3+i,y+7+i)]
                c.line(SILVER if i>2 else hi,*points,width=1 if i>1 else 2)
                c.dot(PARCH,(x+5+i,y-3),(x+4+i,y+4))
            elif key=="lift":
                for j in range(3):
                    base=23-i*3-j*4
                    c.line(ICE if j==0 else BRASS,(x-4+j,base+2),(x,base-1),(x+4-j,base+2))
            else:
                radius=3+i*2
                for n in range(5 if key=="impact" else 4):
                    a=n*math.tau/(5 if key=="impact" else 4)-0.75
                    start=max(1,radius-4+i//2)
                    c.line(BRASS if i>=3 else hi,(x+round(math.cos(a)*start),y+round(math.sin(a)*start)),(x+round(math.cos(a)*radius),y+round(math.sin(a)*radius)),width=2 if i==1 else 1)
                if i<2:
                    c.line(PARCH,(12,14),(16,14));c.line(PARCH,(14,12),(14,16))
            frames.append(c.im)
        target="hunter-"+key
        strip(frames).resize((420,84),0).save(path / (target+".png"))
        meta={"meta":{"pixelfx":{"fps":24,"frameSize":[84,84],"pivot":[42,42]}},"frames":[{"frame":{"x":i*84,"y":0,"w":84,"h":84}} for i in range(len(frames))]}
        (path/(target+".json")).write_text(json.dumps(meta,separators=(",",":"))+"\n")
