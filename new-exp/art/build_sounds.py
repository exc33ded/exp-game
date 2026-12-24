"""Every arena sound, synthesised so there is nothing to license.   python build_sounds.py"""
import os, wave
import numpy as np
SR = 22050; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "sounds"); os.makedirs(OUT, exist_ok=True); rng = np.random.default_rng(4)
T = lambda d: np.arange(int(SR*d))/SR
def noise(d, lo, hi):  # band-passed noise
    n = int(SR*d); f = np.fft.rfft(rng.normal(size=n)); q = np.fft.rfftfreq(n, 1/SR); f *= np.exp(-(np.log((q+1)/np.sqrt(lo*hi))/np.log(hi/lo+1e-9)*1.7)**2); x = np.fft.irfft(f, n); return x/np.abs(x).max()
def env(d, a, k): t = T(d); return np.minimum(1, t/a)*np.exp(-t*k)
def tone(d, f0, f1=None, k=8, a=.004, h=(1,)): t = T(d); f = np.linspace(f0, f1 or f0, t.size); p = 2*np.pi*np.cumsum(f)/SR; return sum(w*np.sin(p*(i+1)) for i, w in enumerate(h))*env(d, a, k)
def swell(d, lo, hi, c, w): t = T(d); return noise(d, lo, hi)*np.exp(-((t-c)/w)**2)
def mix(*xs): n = max(map(len, xs)); return sum(np.pad(x, (0, n-len(x))) for x in xs)
bell = lambda d, f, k: mix(*[tone(d, f*r, k=k*(1+.5*i), h=(1/(1+i),)) for i, r in enumerate((.5, 1, 1.19, 1.5, 2.0, 2.74, 3.76))])
S = dict(
    jump=mix(swell(.2, 300, 1400, .05, .05)*.5, tone(.12, 160, 240, 22)*.25), land=mix(noise(.18, 80, 500)*env(.18, .002, 26), tone(.12, 95, 55, 28)*.8), dash=swell(.32, 500, 3500, .08, .08), roll=mix(noise(.5, 90, 700)*env(.5, .03, 7)*(.6+.4*np.sin(T(.5)*38)), tone(.2, 80, 60, 16)*.4),
    throw=swell(.3, 700, 4000, .12, .07), catch=mix(tone(.3, 900, 880, 16, h=(1, .5, .7)), noise(.05, 1000, 5000)*env(.05, .001, 60)), splash=mix(noise(.8, 300, 3500)*env(.8, .02, 6), noise(.5, 80, 400)*env(.5, .01, 10)*.6),
    swing=swell(.24, 900, 5000, .07, .045), swing_big=swell(.38, 300, 2600, .13, .08), hit=mix(noise(.14, 200, 2500)*env(.14, .001, 34), tone(.12, 190, 80, 26)), parry=mix(bell(.7, 1500, 7)*.6, noise(.05, 2000, 8000)*env(.05, .001, 60)), guard=mix(tone(.16, 210, 150, 26, h=(1, .6, .3)), noise(.1, 200, 1500)*env(.1, .001, 40)),
    hurt=mix(noise(.16, 150, 1200)*env(.16, .002, 24), tone(.2, 240, 130, 16, h=(1, .5))*.7), rewind=(mix(swell(.9, 400, 5000, .7, .35), tone(.9, 300, 900, -1.5, .2)*.12)), glint=mix(tone(.4, 1318, k=10), np.pad(tone(.4, 1976, k=9), (int(SR*.06), 0)))*.6, card=mix(noise(.2, 800, 6000)*env(.2, .01, 20)*.5, np.pad(tone(.7, 660, k=5, h=(1, .4)), (int(SR*.08), 0)), np.pad(tone(.7, 990, k=5, h=(1, .3)), (int(SR*.18), 0))),
    bell=bell(2.6, 520, 1.6), grab=mix(noise(.09, 200, 1500)*env(.09, .001, 45), tone(.08, 130, 100, 30)*.6), defeat=mix(noise(.5, 100, 900)*env(.5, .005, 8), tone(.5, 220, 70, 7, h=(1, .4))), slam=mix(noise(.45, 60, 500)*env(.45, .001, 10), tone(.4, 75, 38, 9)*1.4), spit=mix(swell(.2, 300, 2500, .04, .04), tone(.14, 400, 150, 22)*.5),
    glint_eye=tone(.28, 1700, 2300, 12)*.35, sword=mix(tone(.5, 2400, 2700, 9, h=(1, .5, .5))*.3, swell(.3, 2500, 8000, .1, .08)*.6), step=noise(.08, 100, 900)*env(.08, .002, 50)*.5)
S["break"] = mix(noise(.6, 200, 3000)*env(.6, .001, 9), tone(.4, 120, 50, 10, h=(1, .7, .4)))
for n, x in S.items():
    x = x/np.abs(x).max()*(.35 if n in ("step", "glint_eye", "jump") else .7); x[-200:] *= np.linspace(1, 0, 200)
    with wave.open(os.path.join(OUT, n+".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype("<i2").tobytes())
print(len(S), "sounds")
