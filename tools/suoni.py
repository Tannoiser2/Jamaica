#!/usr/bin/env python3
"""Sintetizza gli effetti sonori (WAV mono 22050 Hz in assets/audio)."""
import numpy as np, wave, os
from scipy.signal import butter, sosfilt
SR = 22050; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio'); r = np.random.default_rng(3)
T = lambda d: np.arange(int(SR * d)) / SR
def f(x, a, b=None): return sosfilt(butter(2, a if b is None else [a, b], 'low' if b is None else 'band', fs=SR, output='sos'), x)
def rum(d): return r.standard_normal(int(SR * d))
def eco(x, d=.6, mix=.3):
    n = int(SR * d); ir = r.standard_normal(n) * np.exp(-np.arange(n) / (SR * d / 5)); y = np.convolve(x, f(ir, 3000))
    return np.concatenate([x, np.zeros(len(y) - len(x))]) + mix * y / (np.abs(y).max() + 1e-9) * np.abs(x).max()
def salva(n, x, p=.85):
    x = np.asarray(x) / (np.abs(x).max() + 1e-9) * p; k = min(200, len(x)//4); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(f'{OUT}/{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
    print(n, round(len(x) / SR, 2))
def misto(d, *l):
    y = np.zeros(int(SR * d))
    for t0, x in l: i = int(t0 * SR); x = x[:max(0, len(y) - i)]; y[i:i+len(x)] += x
    return y
t = T(1.2); boom = np.sin(2*np.pi*(70*t - 22*t*t)) * np.exp(-t/.22) * 1.3 + f(rum(1.2), 900) * np.exp(-t/.16) * 1.6 + f(rum(1.2), 220) * np.exp(-t/.5) * 2
salva('cannone', np.tanh(eco(boom, 1.0, .35) * 1.6))
def tin(fr, d=.35, dec=.08): t = T(d); return sum(a * np.sin(2*np.pi*fr*m*t) * np.exp(-t/(dec/m**.4)) for m, a in ((1, 1), (2.76, .6), (5.4, .35)))
salva('moneta', misto(.9, *[(.055*i + r.uniform(0, .02), tin(r.uniform(2300, 3300)) * r.uniform(.5, 1)) for i in range(8)]), .5)
def legno(fr, d=.16): t = T(d); return np.sin(2*np.pi*fr*t) * np.exp(-t/.025) + f(rum(d), 400, 3000) * np.exp(-t/.012) * .8
salva('dadi', misto(.95, *[(x, legno(r.uniform(420, 760)) * a) for x, a in ((0, 1), (.09, .8), (.2, .9), (.28, .6), (.4, .7), (.47, .4), (.6, .5), (.66, .3), (.74, .25))]), .7)
salva('barile', misto(.6, (0, legno(150, .3) * 1.3), (.13, legno(120, .3)), (.27, legno(170, .3) * .6)), .8)
salva('cibo', misto(.5, (0, legno(260, .2)), (.10, f(rum(.18), 200, 1200) * np.exp(-T(.18)/.05)), (.2, legno(220, .2) * .7)), .65)
t = T(1.1); salva('tuffo', f(rum(1.1), 300, 2600) * np.exp(-((t - .10) / .10)**2) + f(rum(1.1), 500, 4200) * np.exp(-t/.28) * .5 + np.sin(2*np.pi*(160*t - 60*t*t)) * np.exp(-t/.08), .7)
def campana(fr, d=2.0): t = T(d); return sum(a * np.sin(2*np.pi*fr*m*t + p) * np.exp(-t/q) for m, a, q, p in ((.5,.4,1.2,0),(1,1,.8,1),(1.19,.6,.6,2),(1.5,.4,.5,0),(2,.7,.4,1),(2.74,.4,.25,2),(4.1,.25,.12,0)))
salva('campana', misto(2.4, (0, campana(880)), (.32, campana(880) * .8)), .55)
nota = lambda fr, d: sum(a * np.sin(2*np.pi*fr*m*T(d)) for m, a in ((1,1),(2,.5),(3,.3),(4,.15))) * np.minimum(1, T(d)/.015) * np.exp(-T(d)/(d*.6))
S = lambda n: 440 * 2 ** ((n - 69) / 12)
salva('tesoro', eco(misto(1.5, *[(i*.085, nota(S(n), .6)) for i, n in enumerate([74, 78, 81, 86, 90, 93])]), .7, .3), .55)
salva('vittoria', eco(misto(3.4, *[(a, nota(S(n), d) + nota(S(n - 5), d) * .6 + nota(S(n - 12), d) * .6) for a, n, d in ((0, 74, .3), (.2, 74, .3), (.4, 76, .3), (.6, 77, .5), (1.0, 74, .3), (1.2, 77, .3), (1.4, 79, .4), (1.8, 81, .9), (2.4, 86, 1.0))]), .8, .3), .6)
salva('sconfitta', eco(misto(1.4, (0, nota(S(62), .5)), (.35, nota(S(58), .5)), (.7, nota(S(53), .7))), .5, .3), .5)
t = T(2.2); v = rum(2.2); env = np.exp(-((t - .9) / .55)**2); salva('vento', f(v, 250, 900) * env + f(v, 900, 1800) * env**2 * .5 + misto(2.2, (.5, f(rum(1.3), 120) * np.exp(-T(1.3)/.4) * 2.5)), .7)
t = T(.22); salva('carta', f(rum(.22), 1500, 7000) * np.exp(-((t - .06) / .04)**2) + legno(300, .22) * .25, .4)
g = lambda d, a, b: np.sin(2*np.pi*np.cumsum(np.interp(T(d), [0, d*.25, d], [a, b, a*.8]))/SR) * np.sin(np.pi * T(d)/d) ** .6
def gab(d, a, b): x = g(d, a, b); return x + .5 * np.sin(3 * np.arcsin(np.clip(x, -1, 1))) + f(rum(d), 1500, 4000)[:len(x)] * .1 * np.abs(x)
salva('gabbiano', eco(misto(1.7, (0, gab(.42, 950, 1500)), (.5, gab(.3, 1000, 1550) * .8), (.86, gab(.28, 1000, 1500) * .7), (1.18, gab(.26, 950, 1400) * .5)), .5, .25), .4)
d = 12.0; t = T(d); m = np.zeros(len(t))
for per, fa in ((6, 0), (4, 2.1), (12, 4)): m += (.5 + .5 * np.sin(2*np.pi*t/per + fa)) ** 2.5
x = f(rum(d), 700) * (.35 + m) + f(rum(d), 900, 4500) * m * .28; c = int(1.0 * SR); w = np.linspace(0, 1, c); x[:c] = x[:c] * w + x[-c:] * (1 - w); salva('mare', x[:-c], .5)
