from PIL import Image,ImageDraw,ImageOps,ImageChops,ImageFont,ImageFilter,ImageEnhance
from pathlib import Path
from functools import lru_cache
import os,sys,json,subprocess,math,random,io
from math import sin,cos,pi,exp,hypot,tau,sqrt
P=Path(__file__).resolve().parents[2]
W=Path(os.environ["W"]).resolve()
W.mkdir(exist_ok=True,parents=True)
A=P/'assets'
ff=os.getenv('FF','ffmpeg')
R=Image.Resampling.NEAREST
@lru_cache(None)
def art(path):
 return Image.open(A/path).convert("RGBA")
def spr(name):return art('sprites/'+name+'.png')
def rgb(h):return tuple(bytes.fromhex(h.replace('#','')[:6]))
def q(v):return min(1,max(0,v))
def fade(a,b,t):return q((t-a)/(b-a))
def smooth(a,b,t):
 x=fade(a,b,t);return x*x*(3-2*x)
def mix(a,b,u):return a+(b-a)*u
def pt(p):return (round(p[0]),round(p[1]))
def paste(dst,im,xy):
 if dst.mode=='RGBA':dst.alpha_composite(im,pt(xy))
 else:dst.paste(im,pt(xy),im)
def mid(dst,im,x,y,ax=.5,ay=.5):
 paste(dst,im,(x-im.width*ax,y-im.height*ay))
def scale(im,k,sm=R):
 return im.resize((round(im.width*k),round(im.height*k)),sm)
@lru_cache(None)
def radial(r):
 k=2*r+1; im=Image.new('L',(k,k))
 im.putdata([round(255*max(0,1-hypot(x-r,y-r)/r)**2) for y in range(k) for x in range(k)])
 return im
def glow(im,x,y,r,color,power=1):
 r=int(r);l=round(x)-r;t=round(y)-r
 if l>=im.width or t>=im.height or l+2*r<0 or t+2*r<0 or power<=0:return
 mask=radial(r).point(lambda v:v*power)
 over=Image.new("RGB",mask.size,color)
 patch=im.crop((l,t,l+mask.width,t+mask.height))
 im.paste(ImageChops.screen(patch,over),(l,t),mask)
def star(im,x,y,k,c,s=1):
 x,y=pt((x,y));k=round(k)
 if k<1:return
 d=ImageDraw.Draw(im)
 d.line((x-k,y,x+k,y),c,width=s)
 d.line((x,y-k,x,y+k),c,width=s)
 if k>3:d.rectangle((x-1,y-1,x+1,y+1),c)
 d.point((x,y),'#fffef0')
def particle(im,x,y,age,seed,palette=('#ffbf61','#fff5bf','#ffd687'),n=18,energy=80,g=135,life=.42,big=1,dir=-pi/2,spread=pi):
 if age<0 or age>1.4*life:return
 rng=random.Random(seed)
 d=ImageDraw.Draw(im)
 for i in range(n):
  a=dir+rng.uniform(-spread,spread);vel=rng.uniform(.33,1.6)*energy
  col=rng.choice(palette)
  l=life*rng.uniform(.55,1.4)
  if age>l:continue
  span=min(age,l*rng.uniform(.03,.14))
  def position(t):
   u=(1-exp(-t*3))/3
   return pt((x+cos(a)*u*vel,y+sin(a)*u*vel+g*t*t))
  d.line([position(age-span),position(age)],fill=col,width=big if age<.4*l else 1)
def shadow(im,x,y,w,h=3,strength=130):
 d=ImageDraw.Draw(im,"RGBA")
 d.ellipse((round(x-w),round(y-h),round(x+w),round(y+h)),fill=(13,8,23,strength))
@lru_cache(None)
def sheet(s):
 return json.load(open(A/'vfx'/(s+'.json')))['frames']
@lru_cache(900)
def fxframe(s,idx,z,flip):
 t=sheet(s)[idx]['frame']
 a=art('vfx/'+s+'.png').crop(rect(t['x'],t['y'],t['w'],t['h']))
 if flip:a=ImageOps.mirror(a)
 return scale(a,z) if z!=1 else a
def fx(im,s,age,dur,x,y,z=1,flip=False):
 if 0<=age<dur:mid(im,fxframe(s,int(age/dur*len(sheet(s))),z,flip),x,y)
def flame(im,x,y,t,k=1):
 glow(im,x,y,round(k*38),'#ff9941',.53+sin(t*16)*.05+.05*cos(t*31))
 fx(im,'torch',t%1.74,1.74,x,y,k*.68)
def dull(im,k):return ImageEnhance.Brightness(im).enhance(k)
def shake(t,stops):
 u=v=0
 for start,g in stops:
  age=t-start
  if -.01<=age<.35:
   force=g*exp(-max(0,age)*13);u+=force*cos(age*92);v+=force*sin(age*123+.8)
 return round(u),round(v)
def worlddots(img,t,n,seed,speed,col,alpha=175):
 d=ImageDraw.Draw(img,'RGBA');r=random.Random(seed)
 for i in range(n):
  x=(r.random()*img.width+sin(t*(i%5+1)*.6)*3-speed*2)%img.width;y=(r.random()*img.height-(5+i%8)*t)%img.height
  d.point(pt((x,y)),(*rgb(col),round(alpha*(.6+.4*sin(i+t*4)))))
def rect(x,y,w,h):return round(x),round(y),round(x+w),round(y+h)
