"""Linear theatrical editions: python trailer.py [22|62] [en|zh] > rgb24."""
from reel import *
from functools import lru_cache
SUBS=[[14.94,17.12,"终于舍得开门了？","Took you long enough."],[17.51,20.37,"怎么样，灰鸦家的小领主……","Well, my little lord of House Graycrow…"],[20.49,23.76,"收留一只吸血鬼，应该不算太为难你吧？","Surely you have room for one little vampire?"],[24.22,26.76,"薇薇安下井后的第三天","Vivian’s third day in the mine"],[44.8,47.96,"……你会来接我的，对吧？","You’ll come back for me… won’t you?"]]
# EDL. Times are on exact 30 Hz frame boundaries. No filmed UI.
SHOTS=[(0,44.44),(62,7.144),(120,24.36),(155,26.015),(180,27.74),(210,29.49),
       (240,31.49),(270,33.41),(300,34.87),(326,37.075),(344,49.54),(364,52.135)]
@lru_cache(None)
def text_layer(label,lang,chapter):
 plate=Image.new('RGBA',(1280,155));d=D(plate)
 for i in range(155):d.line((0,i,1280,i),fill=(2,1,8,int(188*(i/155)**1.65)))
 f=font(2,34) if lang=='en' else ImageFont.truetype(str(A/'fonts/fusion_pixel_12.ttf'),36)
 box=f.getbbox(label)
 if box[2]-box[0]>1110:f=font(2 if lang=='en' else 1,30)
 if chapter:
  w=round(f.getlength(label)/2)
  for s in [-1,1]:
   x=640+s*(w+25)
   d.line((x,94,x+s*61,94),fill='#d4ac73')
   d.polygon([(x,90),(x+4,94),(x,98),(x-4,94)],fill='#ffe5af')
 center(d,641,97,label,f,'#100914',3,'#100914')
 center(d,640,94,label,f,'#ffdf9c' if chapter else '#fff7e9',2,'#150e18')
 return plate
def frame_cut(i,short,lang):
 if short:
  start,source=next((a,b) for a,b in reversed(SHOTS) if a<=i)
  k=round(source*F)+i-start
  cues=[[.125,2.93,*SUBS[-1][2:]]]
 else:k=i;cues=SUBS
 t=k/F
 if t>=55.92 and lang=='en':
  return frame(t,'en').resize((1280,720),R)
 # Read the original packed layers before the game applies its dynamic UI and subtitles.
 im=Image.open(W/'raw'/('%04d.webp'%k)).convert('RGB').resize((1280,720),R)
 clock=i/F
 if short and i<4:D(im,'RGBA').rectangle((0,0,1279,719),(5,3,18,round(64*fade(3,0,i))))
 for a,b,zh,en in cues:
  if a<=clock<b:
   p=min(smooth(a,a+.127,clock),smooth(b,b-.132,clock))
   words=text_layer(zh if lang=='zh' else en,lang,a==24.22)
   patch=im.crop((0,525,1280,680))
   top=patch.copy();paste(top,words,(0,0))
   im.paste(Image.blend(patch,top,p),(0,525))
 return im
if __name__=='__main__':
 length=int(sys.argv[1]);language=sys.argv[2]
 assert length in (22,62) and language in ('en','zh')
 for i in range(length*F):sys.stdout.buffer.write(frame_cut(i,length==22,language).tobytes())
