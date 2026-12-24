#!/usr/bin/env python3
"""Sceglie dove piantare le palme (spiagge del tabellone lontane da caselle e segnali): assets/palme.json"""
import cv2, numpy as np, json, re, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
im = cv2.imread(R + '/assets/img/tabellone.jpg'); im = cv2.resize(im, (1240, 877), interpolation=cv2.INTER_AREA); K = 4961 / 1240
ril = cv2.resize(cv2.imread(R + '/assets/img/rilievo.png'), (1240, 877)); terra = (ril[..., 1] < 100).astype(np.uint8)
hs = cv2.cvtColor(im, cv2.COLOR_BGR2HSV).astype(int); m = (hs[..., 0] > 18) & (hs[..., 0] < 60) & (hs[..., 2] > 150) & (terra > 0)
d = cv2.distanceTransform(terra, cv2.DIST_L2, 5); m &= (d > 7) & (d < 40)
caselle = [(int(a), int(b)) for a, b in re.findall(r'^\t\[(\d+), (\d+), "', open(R + '/scripts/dati.gd').read(), re.M)]
no = [(3465,1100,260),(2600,1700,1150),(4200,2060,150),(4050,2180,150),(2310,2650,260),(2930,2650,200),(1300,3060,170),(1010,2150,220),(790,1230,170),(770,1560,200),(570,430,170),(1910,860,190),(3080,380,170)]
r = np.random.default_rng(5); ys, xs = np.where(m); o = r.permutation(len(ys)); out = []
for i in o:
    x, y = xs[i] * K, ys[i] * K
    if min(x, y, 4961 - x, 3508 - y) < 170: continue
    if any((x-a)**2 + (y-b)**2 < 230**2 for a, b in caselle) or any((x-a)**2 + (y-b)**2 < q*q for a, b, q in no): continue
    if any((x-a)**2 + (y-b)**2 < 135**2 for a, b, *_ in out): continue
    out.append([int(x), int(y), round(float(r.uniform(.75, 1.2)), 2), round(float(r.uniform(0, 6.28)), 2)])
    if len(out) >= 48: break
json.dump(out, open(R + '/assets/palme.json', 'w')); print(len(out), 'palme')
