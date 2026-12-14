"""Typeset the four title masks and render the two short stereo stems."""
import os, subprocess as sp
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[2]
out = root/'assets/cinema'
fonts = root/'assets/fonts'
ff = os.environ.get('FF','ffmpeg')
Q = 1
strings = {
    'zh': ('鸦巢','地底埋藏着财富，也埋藏着它的主人。'),
    'zh_tw': ('鴉巢','地底埋藏著財富，也埋藏著它的主人。'),
    'ja': ('鴉の巣','地下に眠るのは、財宝とその持ち主。'),
    'en': ("CROW'S NEST",'Treasure lies buried below.|So do its owners.'),
}

# Frame numbers relative to the black frame at 6s. Use the same clock for ink and keys.
cjk_keys = [27,33,38,44,49,55,61,66,80,86,91,97,103,108,115,122,129]
english_keys = [27,29,31,33,35,37,39,41,43,46,48,50,52,54,57,59,61,63,65,67,69,72,74,76,78,80,83,
                96,98,100,103,105,107,110,112,114,116,119,121,123,125,127,130,134]

def typeset(lang, name, line):
    schedule=iter(english_keys if lang=='en' else cjk_keys)
    timing=Image.new('L',(640,360))

    mask = Image.new('L',(640*Q,360*Q))
    d = ImageDraw.Draw(mask)
    face=ImageFont.truetype(str(fonts/'fusion_pixel_12.ttf'),12)
    def run(text,y,scale,tracking,typed=False):
        # Lay out at the native pixel grid before scaling by an integer.
        glyphs=Image.new('L',(640,24))
        pen=ImageDraw.Draw(glyphs)
        spans=[]
        x=0
        for c in text:
            pen.text((x,0),c,font=face,fill=255)
            left=x
            x+=round(face.getlength(c))+tracking
            if typed: spans.append((left,x,next(schedule)))
        origin=glyphs.getbbox()[0]
        glyphs=glyphs.crop(glyphs.getbbox())
        w,h=glyphs.width*scale,glyphs.height*scale
        assert w<=600
        for left,right,frame in spans:
            x0=(640-w)//2-origin*scale
            timing.paste(frame,(x0+scale*left,y-h//2,x0+scale*right,y-h//2+h))
        mask.paste(glyphs.resize((w,h),Image.Resampling.NEAREST),((640-w)//2,y-h//2))
    # The crow and the broken halo share the same foil as the title.
    def poly(coords,value=255):
        d.polygon([((320+x)*Q,(99+y)*Q) for x,y in coords],fill=value)
    def ring(r,a,b,w):
        d.arc(tuple(v*Q for v in (320-r,99-r,320+r,99+r)),a,b,fill=255,width=max(1,round(w*Q)))
    ring(25,148,394,1)
    ring(28,200,340,.5)
    poly([(-3,-26),(0,-32),(3,-26),(0,-22)])
    poly([(-22,18),(-15,9),(-11,0),(-5,-6),(-3,-12),(1,-15),(7,-15),(11,-12),(18,-10),(21,-6),(12,-8),(8,-7),(6,-3),(9,5),(6,11),(2,15),(-1,17),(0,22),(-3,22),(-4,17),(-7,17),(-7,21),(-9,21),(-10,16),(-17,23),(-14,16),(-24,24)])
    poly([(4,-11),(9,-12),(6,-9)],0)
    poly([(-17,14),(-9,2),(-2,-2),(0,0),(-9,4)],0)
    poly([(-10,11),(-4,5),(1,4),(-4,7)],0)
    poly([(-17,20),(12,20),(17,19),(3,22),(-10,22)])
    for sign in [-1,1]:
        def ornament(pts):poly([(sign*x,y) for x,y in pts])
        ornament([(32,0),(40,-1),(83,0),(40,1)])
        ornament([(29,0),(32,-2),(35,0),(32,2)])
    if lang=='en':
        run(name,198,5,1)
    else:
        run(name,192,7 if lang!='ja' else 6,2)
        run("CROW'S NEST",258,2,2)
    # Red carries the emblem and title. Green contains the independent epigraph.
    logo=mask
    mask=Image.new('L',logo.size)
    d=ImageDraw.Draw(mask)
    if lang=='en':
        first,second=line.split('|')
        run(first,159,2,1,True)
        run(second,201,2,1,True)
    else:
        run(line,180,2,1,True)
    for y in (123,237):
        d.line((252,y,310,y),fill=255)
        d.line((330,y,388,y),fill=255)
        d.polygon([(320,y-3),(323,y),(320,y+3),(317,y)],fill=255)
    assert next(schedule,None) is None
    Image.merge('RGB',(logo,mask,timing)).save(out/f'vow_{lang}.png')

for code,words in strings.items():
    typeset(code,*words)

rate=44100
N=round(13.2*rate)
tau=np.pi*2
rng=np.random.default_rng(8241)
def times(sec):return np.arange(round(sec*rate))/rate
def norm(x):return x/max(1e-9,np.mean(x*x)**.5)
def noise(t,freq,width):
    f=np.fft.rfftfreq(len(t),1/rate)
    raw=np.fft.rfft(rng.normal(size=len(t)))
    return norm(np.fft.irfft(raw*np.exp(-.5*((f-freq)/width)**2),n=len(t)))
def put(dst,signal,start,level,pan=0):
    i=round(start*rate)
    v=dst[i:i+len(signal)]
    v+=norm(signal[:len(v)])[:,None]*10**(level/20)*np.sqrt([1-pan,1+pan])
def mixfile(name,x):
    x*=np.interp(times(13.2),[0,.16,11.95,13.18],[0,1,1,0])[:,None]
    assert np.max(abs(x))<.96
    sp.run([ff,'-v','error','-y','-f','f32le','-ar',str(rate),'-ac','2','-i','-','-b:a','224k',str(out/(name+'.mp3'))],input=x.astype('<f4').tobytes(),check=True)
bed=np.zeros((N,2))
fx=np.zeros_like(bed)
t=times(13.2)
for j,f in enumerate([55,82.41,110.3,164.7,220,261.63,329.63]):
    wave=np.sin(tau*f*t+.19*np.sin(2.3*t+j)+j)*(.85+.15*np.sin(t*1.7+j))
    env=np.interp(t,[0,.77,2.58,5.8,7.15,11.7,13.18],[0,.24,1,.69,.53,.8,0] if j<5 else [0,0,0,1,.62,.22,0])
    put(bed,wave*env,0,[-27,-32,-32,-34,-41,-41,-45][j],(-1)**j*.32)
for k in [-1,1]:
    put(fx,noise(t,150,68)+.33*noise(t,620,187),0,-39,k*.8)
# Distant caws with a ragged, falling pitch and separate wall reflections.
for i,(start,dur,key) in enumerate([(.27,.54,527),(1.18,.39,558),(6.32,.58,490)]):
    v=times(dur);u=v/dur
    pitch=key*np.interp(u,[0,.17,.49,.87,1],[.78,1,.96,.74,.66])
    phase=np.cumsum(pitch+19*noise(v,45,30)+12*np.sin(v*174))*tau/rate
    call=(np.sin(phase)+.65*np.sin(phase*2)+.35*np.sin(phase*3)+.19*noise(v,1550,690))
    call*=np.sin(np.pi*u)**.65*(1+.32*np.sin(phase*.51))
    for delay,loss in [(0,0),(.18,10),(.37,17),(.61,23)]:
        put(fx,call,start+delay,[-29,-35,-34][i]-loss,(-.57 if i<2 else .53)*(-1 if delay else 1))
# Flint, ignition, an iron rail ringing down the shaft, then the wick goes out.
for start,freq,level,tail in [(.79,3400,-35,.016),(.88,2130,-34,.03),(.95,650,-29,.22),(1.04,78,-27,.6),(7.10,878,-39,1.36),(7.10,1316,-44,1.24),(5.06,420,-33,.23),(5.17,83,-30,.39)]:
    v=times(min(13.18-start,tail*5))
    sig=np.sin(tau*freq*v) if start==7.10 else noise(v,freq,freq*.38)
    put(fx,sig*(1-np.exp(-v*210))*np.exp(-v/tail),start,level)
for i in range(56):
    v=times(.054)
    put(fx,noise(v,2250,1020)*np.exp(-v*148),rng.uniform(1.02,5.33),rng.uniform(-64,-49),rng.uniform(-.65,.65))
for file,start,vol in [('sfx_lift_latch.wav',11.83,-37),('amb_mine_cave.wav',0,-44)]:
    src=np.frombuffer(sp.check_output([ff,'-v','error','-i',str(root/'assets/audio'/file),'-ac','1','-ar',str(rate),'-f','f32le','-']),dtype='<f4')
    for dt,loss,pan in ([(0,0,0),(.24,9,.63),(.52,16,-.62)] if start else [(0,0,0)]):
        put(fx,src,start+dt,vol-loss,pan)
mixfile('vow_score',bed)
# Each strike has an escapement click, a resonant body and a softer spring return.
def key_track(lang,frames):
    track=fx.copy()
    letters=strings[lang][1].replace('|','')
    assert len(letters)==len(frames)
    for c,frame in zip(letters,frames):
        if c==' ': continue
        start=6+frame/30
        v=times(.135)
        tune=rng.uniform(.9,1.10)
        impact=noise(v,2600,1400)*np.exp(-v*275)
        body=(np.sin(tau*355*tune*v)+.52*np.sin(tau*795*tune*v))*np.exp(-v*94)
        ring=np.sin(tau*1620*tune*v)*np.exp(-v*41)
        hit=(impact+.73*body+.13*ring)*(1-np.exp(-v*4200))
        offset=round(rate*rng.uniform(.018,.032))
        hit[offset:]+=noise(v,1290,630)[:-offset]*np.exp(-v[:-offset]*164)*.33
        db=(-37 if lang=='en' else -34)+rng.uniform(-1.7,1.3)
        if c in '。，、.': db+=1.6
        pan=rng.uniform(-.14,.14)
        put(track,hit,start,db,pan)
        put(track,hit,start+.113,db-19,-pan)
    return track

mixfile('vow_echoes',key_track('zh',cjk_keys))
mixfile('vow_echoes_en',key_track('en',english_keys))
