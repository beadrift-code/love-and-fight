"""22s cold open. Assemble isolated voices, orchestra and sharply timed diegetic cues."""
from layers import *
import audioop, wave
SR=44100
def read(s):
 with wave.open(str(W/(s+'.wav')),'rb') as f:
  assert f.getframerate()==SR and f.getsampwidth()==2 and f.getnchannels()==2
  return f.readframes(f.getnframes())
def at(t):return round(t*SR)*4
out=[bytearray(at(22)) for n in range(3)]
tracks=[read(s) for s in ['music','effects','dialogue']]
def put(start,src,stop,bus,vol=0,fadein=.012,fadeout=.036):
 raw=tracks[bus][at(src):at(stop)]
 pos=at(start);total=min(len(raw),len(out[0])-pos)
 for i in range(0,total,4*101):
  n=min(total-i,404)
  a=q(min((i+.5*n)/max(at(fadein),4),(total-i-.5*n)/max(at(fadeout),4)))
  wavelet=audioop.mul(raw[i:i+n],2,(10**(vol/20))*a)
  l=pos+i
  out[bus][l:l+n]=audioop.add(out[bus][l:l+n],wavelet,2)
# A single question carries across the cut to the moon. Leave the end exposed.
put(0,44.44,47.4,2,0,.08,.13)
put(.00,44.44,47.56,1,0,.03,.32)
put(2.99,8.07,9.93,1,-1,.01,.32)
# Downbeat in the castle, answering beats under the four boss cuts.
put(3.98,23.97,32.04,0,.1,.017,.40)
put(3.98,23.99,27.01,1,-.7,.06,.48)
for t,h in [(6.48,28.22),(7.48,29.97),(8.48,31.97),(9.48,33.89)]:
 put(t-.43,h-.43,h+.551,1,.0,.07,.06)
put(10,34.83,35.77,1,-1,.042,.06)
put(10.63,36.41,36.95,1,-1,.03,.07)
put(11.22,37.46,37.98,1,-1)
put(11.45,49.51,50.76,1,.0)
put(11.51,51.51,62,0,0,.26,1.21)
put(12.08,52.08,62,1,0,.04,.57)
paths=[]
for n,bus in enumerate(out):
 path=str(W/('short_%d.wav'%n))
 with wave.open(path,'wb') as w:w.setparams((2,2,SR,0,'NONE',''));w.writeframes(bus)
 paths+=['-i',path]
subprocess.run([ff,'-v','error','-y',*paths,'-filter_complex','amix=inputs=3:normalize=0,volume=1.12,alimiter=limit=0.88:level=false:latency=true',str(W/'teaser.wav')],check=True)
