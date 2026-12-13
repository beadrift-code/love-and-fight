"""94-second soundtrack for The Unbolted Door. Times are absolute picture time in seconds.
Print three pre-bus stems at the film levels for Godot's Music and Signals buses.
"""
import os, audioop, subprocess
from pathlib import Path
from math import cos, pi
from bisect import bisect_right

P=Path(os.environ["P"])
ff=os.getenv("FF","ffmpeg")
src=P/'tools/opening/sources'
rate=44100
end=94
reserve=15
def frame(t):return round(t*rate)
def byte(t):return frame(t)*8
pcm=['-f','s32le','-ar',str(rate),'-ac','2']
def command(args,data=None):
 return subprocess.run([ff,'-nostdin','-v','error','-y']+args,input=data,check=True,stdout=subprocess.PIPE).stdout
def source(path,offset=0,length=end,flt='anull'):
 return command(['-ss',str(offset),'-i',str(path),'-t',str(length),'-map','0:a:0',
    '-af',f'aformat=sample_fmts=fltp:sample_rates=44100:channel_layouts=stereo,volume=-{reserve}dB,'+flt]+pcm+['-'])
def halfcos(x):
 if x<=0:return 0.
 if x>=1:return 1.
 return .5-.5*cos(pi*x)
def envelope(curve):
 xs,ys=zip(*curve)
 assert list(xs)==sorted(set(xs))
 def amp(t):
  i=bisect_right(xs,t)
  if i==0:return ys[0]
  if i>=len(xs):return ys[-1]
  return ys[i-1]+(ys[i]-ys[i-1])*halfcos((t-xs[i-1])/(xs[i]-xs[i-1]))
 return amp
def add(bus,clip,start,stop,curve,fade_in,fade_out):
 a=byte(start);length=byte(stop)-a
 assert len(clip)+8*2>=length,(start,stop,len(clip),length)
 assert 0<=a and a+length<=len(bus)
 db=envelope(curve)
 for n in range(0,length,8*32):
  k=min(length-n,8*32)
  t=start+(n+k*.5)/(8*rate)
  volume=10**(db(t)/20)
  w=halfcos((t-start)/fade_in)*halfcos((stop-t)/fade_out)
  offset=a+n
  bus[offset:offset+k]=audioop.add(bus[offset:offset+k],audioop.mul(clip[n:n+k],4,w*volume),4)
def printmaster(bus,name,extra):
 assert len(bus)==byte(end) and audioop.max(bus,4)<2147483600
 command(pcm+['-i','-','-af',f'volume={reserve+extra}dB,alimiter=limit=0.828:attack=6:release=160:level=false:latency=1,atrim=end_sample={frame(end)},asetpts=N/SR/TB','-c:a','pcm_s24le','-ar','44100',name],bytes(bus))
 assert len(command(['-i',name,'-map','0:a:0','-f','s24le','-']))==6*rate*end
score=bytearray(byte(end))
# I. When the Rooks Return. One semitone down. Violoncello on the shoulder,
# strings entering again just as the last line at the door falls away.
theme=source(P/'assets/audio/bgm_title.ogg',0,58,
 f'asetrate={round(rate*2**(-1/12))},aresample=44100:filter_size=64,highpass=f=35,equalizer=f=265:width_type=q:width=1.15:g=-1.2')
add(score,theme,0,54.49,[
 (0,1.9),(2.8,.65),(6.6,1.0),(8.48,2.7),(9.37,.3),(12.7,.95),
 (16.08,1.9),(17.96,-3.7),(20.12,-2.7),(22.42,-5.6),(24.6,-5.4),
 (25.21,-7.7),(30.51,-7.31),(32.93,-4.0),(33.94,-4.65),(35.43,-3.4),
 (38.98,-2.15),(43.33,-1.9),(47,-1.7),(50.42,-1.2),(52.13,-3.8),(53.28,-5.5)
 ],.023,1.43)

# Use a bowed pedal under the last beat of the empty cart and the doorway scene.
moon=src/'moon.flac'
# A sustained string line bridges the natural releases of the plucked notes. The treble
# voice is the exposed line after the orchestral cadence, now first heard inside the cart.
def pedal(begin,stop,db,transpose=-5):
 pitch=round(rate*2**(transpose/12))
 hold=source(moon,.17,4.7,f'asetrate={pitch},aresample=44100:filter_size=64,lowpass=f=610,highpass=f=46')
 add(score,hold,begin,stop,[(begin,db)],1.05,1.23)
pedal(.04,4.11,-3.25)
pedal(7.86,11.54,-2.4,0)
pedal(13.29,17.97,-.7)
pedal(30.83,35.34,-1.35)
thread=source(moon,41.76,11.5,'highpass=f=365,lowpass=f=4800')
add(score,thread,8.24,19.14,[(8.24,10.3),(10.11,13.55),(12.3,12.5),(15.26,14.65),(17.35,15.1),(19.1,12.6)],1.63,2.09)
# II. The Second Moon. Ominous piano on the warrant, full strings on the East Shaft.
intro=source(moon,3.77,13,'highpass=f=31')
add(score,intro,53.17,65.41,[
 (53.22,1.6),(54.02,3.1),(55.9,6.0),(57.24,4.0),(58.81,5.1),
 (61.18,6.05),(63.36,4.17),(64.62,2.23),(65.39,1.6)
 ],.87,.075)
arc=source(moon,31.795,11,'highpass=f=36,lowpass=f=12300,equalizer=f=155:width_type=q:width=1:g=-.9')
add(score,arc,65.19,75.14,[
 (65.33,-3.82),(66.22,-1.48),(68.41,-.37),(70.43,-1.6),(71.41,-2.24),
 (72.82,-3.06),(73.48,-5.32),(74.55,-3.4)
 ],.169,1.07)
# The sustained chamber under Vivian comes from the opening chord of this same piece.
held=source(moon,.12,5.04,'lowpass=f=3100')
add(score,held,72.94,77.76,[(73.24,1.75),(74.45,.78),(75.91,1.89),(76.92,.73)],.87,1.13)

# III. The sung answer starts only after Vivian finishes. The second refrain opens over the flame.
home=source(src/'home.flac',79.14,18.2,'highpass=f=32')
add(score,home,76.075,94,[
 (76.11,-5.54),(77.6,-4.58),(79.62,-4.24),(81.49,-3.74),
 (83.88,-4.42),(85.64,-3.84),(87.16,-3.16),(88.81,-2.56),
 (89.48,-3.18),(92.36,-2.76),(93.58,-1.36)
 ],.75,.525)
printmaster(score,'opening_music.wav',0)

mix=bytearray(len(score))
add(mix,source('effects.wav'),0,94,[
 (0,3.91),(3.11,3.96),(4.21,5.48),(6,6.26),(10,5.43),(20,6.18),(22.54,5.93),
 (25.04,4.82),(33.51,5.10),(34.19,.26),(35.08,5.63),(38,7.13),(46.00,7.0),(50.17,7.36),
 (53.9,5.52),(55.27,5.19),(59.1,6.37),(64.5,5.56),(68.9,6.75),
 (71.53,7.32),(73.14,5.81),(75.71,4.68),(79.98,7.3),(87.07,6.29),(89.52,5.2)
 ],.042,.87)
printmaster(mix,'opening_effects.wav',0)
mix=bytearray(len(score))
add(mix,source('speech.wav'),0,94,[(0,5.63),(33.8,5.53),(33.989,-5.50),(73,5.13)],.015,.015)
printmaster(mix,'opening_dialogue.wav',0.0)
