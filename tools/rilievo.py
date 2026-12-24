#!/usr/bin/env python3
"""Rilievo del tabellone per la vista 3D: assets/img/rilievo.png (R = altezza della terra, G = acqua, B = spiaggia).
Uso: python3 tools/rilievo.py (dopo prepara_grafica.py, che lascia /tmp/terra.npy)"""
import numpy as np, cv2, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'img')
terra = np.load('/tmp/terra.npy').astype(np.uint8)
H, W = terra.shape                      # 724 x 1024
img = cv2.resize(cv2.imread(R + '/tabellone.jpg'), (W, H), interpolation=cv2.INTER_AREA)
hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV).astype(int); h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
dist = cv2.distanceTransform(terra, cv2.DIST_L2, 5)
yy, xx = np.mgrid[0:H, 0:W]
K = W / 4961
sm = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
base = 0.16 * sm(dist / 9)
verde = cv2.GaussianBlur(((h > 26) & (h < 60) & (s > 120) & (v < 210)).astype(np.float32), (0, 0), 5)
roccia = cv2.GaussianBlur(((h < 24) & (v < 150) & (s > 60)).astype(np.float32), (0, 0), 6)
tetti = cv2.GaussianBlur((((h < 9) | (h > 172)) & (s > 150) & (v > 90)).astype(np.float32), (0, 0), 1.6)
det = cv2.GaussianBlur(v.astype(np.float32) / 255, (0, 0), 1.2) - cv2.GaussianBlur(v.astype(np.float32) / 255, (0, 0), 7)
z = base + sm(dist / 16) * (0.20 * verde + 0.30 * roccia + 0.10 * tetti) + 0.10 * det * sm(dist / 7) * (roccia + verde)
# le rocce a teschio dei covi si alzano come scogli
for x, y, r, a in [(1360,190,230,.50),(400,590,230,.42),(4780,1900,210,.50),(4500,3230,260,.46),(3800,3080,300,.46),(1960,3260,250,.46),(880,3010,260,.42),(180,2620,210,.46),(2960,680,230,.40),(2640,3080,200,.36),(1520,2820,190,.26),(2400,95,280,.12)]:
    z += a * np.exp(-(((xx - x*K)**2 + (yy - y*K)**2) / (2 * (r*K*0.55)**2))) * sm(dist / 8)
# scatola di navigazione: un piano rialzato; rosa dei venti con lo spazio del dado da combattimento
q = np.zeros((H, W), np.uint8)
cv2.fillPoly(q, [np.array([(1615,1135),(2620,1335),(2650,1345),(3660,1530),(3560,2240),(2520,2030),(2500,2030),(1500,1860)], float).__mul__(K).astype(np.int32)], 255)
q = cv2.GaussianBlur(q, (0, 0), 1.0).astype(np.float32) / 255
z = z * (1 - q) + 0.42 * q
c = np.zeros((H, W), np.uint8); cv2.circle(c, (int(3465*K), int(1100*K)), int(205*K), 255, -1); c = cv2.GaussianBlur(c, (0,0), 2).astype(np.float32)/255
z = z * (1 - c) + 0.22 * c
# cornice del tabellone
b = int(100 * K); cor = np.ones((H, W), np.float32); cor[b:-b, b:-b] = 0
z = np.where(cor > 0, 0.05, z)
z = cv2.GaussianBlur(z.astype(np.float32), (0, 0), 0.9) * terra
z = np.where(q > 0.5, 0.42, z)
acqua = cv2.GaussianBlur((1 - terra).astype(np.float32), (0, 0), 1.2)
riva = np.exp(-cv2.distanceTransform(1 - terra, cv2.DIST_L2, 5) / 7.0) * (1 - terra)
print('altezza max', z.max())
out = np.dstack([np.clip(riva, 0, 1) * 255, acqua * 255, np.clip(z / 1.0, 0, 1) * 255]).astype(np.uint8)
cv2.imwrite(R + '/rilievo.png', cv2.resize(out, (1024, 724)))
cv2.imwrite('/tmp/z.jpg', (np.clip(z, 0, 1) * 255).astype(np.uint8))
