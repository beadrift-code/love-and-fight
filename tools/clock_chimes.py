"""Render the clockmaker's escapement, glass and bronze one-shots (no samples)."""
from array import array
from math import exp, sin, tau
from pathlib import Path
from random import Random
from wave import open as wav

RATE = 48000
OUTPUT = Path(__file__).resolve().parents[1] / 'assets/audio'


def chime(name, length, strikes):
    rng = Random(34)
    frames = [0.] * int(RATE * length)
    # A muted bronze bell and a smaller glass overtone cluster.
    for start, note, level, decay in strikes:
        offset = round(start * RATE)
        for ratio, amplitude, damping in [(0.5,.46,.92),(1,1,1),(1.002,.32,.76),(1.196,.22,.44),
                                         (2.003,.46,.76),(2.69,.22,.45),(3.98,.16,.29),(5.46,.09,.1)]:
            phase = rng.random()*tau
            for i in range(min(len(frames)-offset, int(decay*damping*RATE*6))):
                t=i/RATE
                frames[offset+i]+=level*amplitude*min(1,t*440)*exp(-t/(decay*damping))*sin(phase+tau*note*ratio*t)
        for i in range(1200):
            frames[offset+i]+=rng.uniform(-1,1)*level*.21*exp(-i/135)
    gain=26400/max(map(abs, frames))
    pcm=array('h',(round(v*gain*min(1,(len(frames)-i)/3600)) for i,v in enumerate(frames)))
    with wav(str(OUTPUT / ('sfx_clock_'+name+'.wav')), 'wb') as out:
        out.setparams((1,2,RATE,len(pcm),'NONE','NONE'))
        out.writeframes(pcm.tobytes())


if __name__=='__main__':
    chime('latch',.46,[(0,195,.82,.048),(.046,784,.48,.082),(.13,393,.4,.035)])
    chime('glass',1.12,[(0,587.33,.68,.22),(.093,880,.48,.28),(.191,1174.66,.35,.24)])
    chime('seal',2.45,[(0,146.83,1,.57),(.028,293.66,.68,.63),(.075,440,.59,.53),
                         (.145,587.33,.45,.44),(.235,739.99,.34,.39),(.338,1108.73,.26,.48),
                         (.49,1318.51,.23,.43),(.65,1760,.16,.39)])
