"""Render the original stereo cues with Python 3 and NumPy. No samples."""
import numpy as np, wave
from pathlib import Path
out=Path(__file__).resolve().parents[1]/'Assets'/'Sounds'
out.mkdir(exist_ok=True)
sr=48000
rng=np.random.default_rng(23)
def cue(duration):
 global mix
 mix=np.zeros((int(sr*duration),2))
def add(start,f,pan=.0):
 i=round(start*sr)
 t=np.arange(len(mix)-i)/sr
 mix[i:]+=f(t)[:,None]*np.sqrt([.5-pan*.5,.5+pan*.5])
def tone(start,hz,vol,decay=.24,pan=0):
 def render(t):
  env=(1-np.exp(-900*t))
  return vol*env*sum(g*np.exp(-t/(decay*d))*np.sin(2*np.pi*hz*r*t) for r,g,d in [(1,1,1),(2.002,.28,.6),(3.96,.085,.32),(5.41,.066,.24),(8.35,.024,.13)])
 add(start,render,pan)
def tick(start,hz,vol,pan=0):
 def click(t):
  n=rng.normal(size=t.size)
  return vol*(1-np.exp(-5000*t))*(.29*np.exp(-t*530)*(n+np.roll(n,1)) + sum(g*np.exp(-t/d)*np.sin(2*np.pi*r*hz*t) for r,g,d in [(1,.6,.009),(1.502,.34,.012),(2.8,.27,.006),(6.23,.2,.009)]))
 add(start,click,pan)
def latch(start,weight):
 tick(start,540,weight*.55,-.16)
 tick(start+.024,254,weight,.14)
 tone(start+.026,124,weight*.61,.038)
 tick(start+.051,980,weight*.23)
def write(name,peak):
 for dt,gain in [(.017,.072),(.029,.056),(.043,.047),(.061,.038),(.092,.028),(.115,.02)]:
  s=int(sr*dt)
  mix[s:]+=gain*mix[:-s,::-1]
 mix[-4800:]*=np.linspace(1,0,4800)[:,None]
 with wave.open(str(out/(name+'.wav')),'wb') as w:
  w.setparams((2,2,sr,0,'NONE',''))
  w.writeframes((mix*32767*peak/np.max(np.abs(mix))).astype('<i2').tobytes())
cue(2.38)
latch(0,.68)
for j in range(16):
 t=.055+1.32*np.arccos(1-2*(j+.5)/16)/np.pi
 tick(t,810+rng.normal()*33,.18+.063*(j%2),-.26+.4*j/16)
 tick(t+.015,1450,.055)
tone(.14,329.628,.29,.26,-.12)
tone(.49,493.883,.29,.3,.16)
tone(.87,659.255,.25,.31,-.18)
tick(1.376,471,.36)
tone(1.37,987.767,.15,.23,.18)
tone(1.375,493.883,.23,.31,-.07)
write('wind',.39)
cue(1.14)
latch(0,.79)
tone(.015,493.883,.27,.16,.12)
tick(.108,582,.28)
tone(.141,329.628,.36,.209,-.14)
tone(.142,164.814,.17,.19)
write('rest',.34)
cue(.24)
tick(0,633,.43);tick(.012,389,.4)
write('select',.16)
cue(.83)
tick(0,614,.46);tone(.01,659.255,.19,.13,-.14);tone(.108,987.767,.18,.16,.14)
write('extend',.26)
cue(2)
for i,h in enumerate([659.255,493.883,739.989,987.767]):
 tone(.22*i,h,.29,.33,-.14+.09*i)
write('bell',.31)
