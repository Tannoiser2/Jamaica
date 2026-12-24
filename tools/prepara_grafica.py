#!/usr/bin/env python3
"""Ricava la grafica del gioco dal modulo di Tabletop Simulator.
Uso: python3 -I tools/prepara_grafica.py <cartella Mods/Images del modulo> <cartella assets/img>"""
import sys, glob, os
import numpy as np, cv2
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
SRC, OUT = sys.argv[1], sys.argv[2]
def trova(k): return [x for x in sorted(glob.glob(SRC + '/*')) if k in x][0]
def salva(im, nome, q=88):
    if im.mode == 'RGBA': im.save(f'{OUT}/{nome}.png')
    else: im.convert('RGB').save(f'{OUT}/{nome}.jpg', quality=q)
    print(nome, im.size)

# ---- tabellone: via i dischetti con il forziere stampati (nel gioco ci sono i forzieri 3D)
tab = cv2.imread(trova('94np6Eh'))
FORZIERI = [(4440,1887),(4322,3108),(3800,3330),(1975,2950),(910,3330),(425,2625),(190,520),(1320,475),(2700,430)]
m = np.zeros(tab.shape[:2], np.uint8)
for x, y in FORZIERI: cv2.circle(m, (x, y), 62, 255, -1)
for x, y in FORZIERI:
    r = 150; x0, y0, x1, y1 = max(0,x-r), max(0,y-r), min(tab.shape[1],x+r), min(tab.shape[0],y+r)
    pez, mm = tab[y0:y1, x0:x1].copy(), m[y0:y1, x0:x1]
    rip = cv2.inpaint(pez, mm, 9, cv2.INPAINT_TELEA)
    sf = cv2.GaussianBlur(rip, (0,0), 9); gr = np.random.default_rng(1).normal(0, 5, rip.shape[:2])[..., None]
    a = cv2.GaussianBlur(mm, (0,0), 4)[..., None] / 255.0
    tab[y0:y1, x0:x1] = np.clip(rip * (1 - a) + (sf + gr) * a, 0, 255).astype(np.uint8)
t = cv2.resize(tab, (4096, 2896), interpolation=cv2.INTER_AREA)
cv2.imwrite(f'{OUT}/tabellone.jpg', t, [cv2.IMWRITE_JPEG_QUALITY, 88])

# ---- maschera dell'acqua e rilievo della terra (512 x 362)
s = cv2.resize(tab, (1024, 724), interpolation=cv2.INTER_AREA)
hsv = cv2.cvtColor(s, cv2.COLOR_BGR2HSV); b, g, r = [s[..., i].astype(int) for i in range(3)]
acqua = ((b > r + 8) & (hsv[..., 0] > 70) & (hsv[..., 0] < 135)) | ((b > 150) & (g > 150) & (b >= r - 12))
acqua = acqua.astype(np.uint8)
acqua = cv2.morphologyEx(acqua, cv2.MORPH_CLOSE, np.ones((13, 13), np.uint8))
acqua = cv2.morphologyEx(acqua, cv2.MORPH_OPEN, np.ones((9, 9), np.uint8))
# solo il mare collegato al bordo interno (via i tetti blu, la scatola di navigazione, la cornice)
n, lab, st, _ = cv2.connectedComponentsWithStats(acqua, connectivity=4)
tieni = np.zeros_like(acqua)
for i in range(1, n):
    if st[i, cv2.CC_STAT_AREA] > 6000: tieni[lab == i] = 1
bordo = int(38 / 4961 * 1024 * 2.2)
tieni[:bordo] = 0; tieni[-bordo:] = 0; tieni[:, :bordo] = 0; tieni[:, -bordo:] = 0
terra = 1 - tieni
n, lab, st, _ = cv2.connectedComponentsWithStats(terra, connectivity=4)
for i in range(1, n):
    if st[i, cv2.CC_STAT_AREA] < 500: terra[lab == i] = 0
np.save('/tmp/terra.npy', terra)
cv2.imwrite('/tmp/terra.png', terra * 255)
cv2.imwrite('/tmp/s.jpg', (s * (0.35 + 0.65 * terra[..., None])).astype(np.uint8))

# ---- carte azione (ruotate in orizzontale), dorsi, tesori
c = Image.open(trova('DEF038FC16F34126375')).convert('RGB'); w, h = c.size; cw, ch = w / 10, h / 7
for i in range(11):
    x, y = (i % 10) * cw, (i // 10) * ch
    k = c.crop((int(x)+4, int(y)+4, int(x+cw)-4, int(y+ch)-4)).rotate(90, expand=True).resize((1000, 474), Image.LANCZOS)
    salva(k, f'carta_{i}')
for k, n_ in [('955BF8969D','rackham'),('DEE42DBB4E','morgan'),('A7BA02E9DC','levasseur'),('2D949E1D50','bonny'),('B0299D4DC3','bellamy'),('E7A5916366','read')]:
    f = [x for x in glob.glob(SRC + '/*') if k in x]
    if not f: raise SystemExit('manca ' + k)
    d = Image.open(f[0]).convert('RGB').rotate(90, expand=True)
    salva(d.resize((760, 361), Image.LANCZOS).crop((13, 13, 747, 350)).resize((760, 349), Image.LANCZOS), f'dorso_{n_}')
c = Image.open(trova('kgF3J8I')).convert('RGB'); w, h = c.size; cw, ch = w / 10, h / 7
for i, n_ in enumerate(['stiva6','beth','mappa','sciabola','m2','m3','m4','p5','p3','p7']):
    salva(c.crop((int(i*cw)+4, 4, int((i+1)*cw)-4, int(ch)-4)).resize((400, 561), Image.LANCZOS), f'tesoro_{n_}')
salva(c.crop((int(9*cw)+4, int(6*ch)+4, w-4, h-4)).resize((400, 561), Image.LANCZOS), 'tesoro_dorso')
salva(Image.open(trova('hWE5aVu')).convert('RGB').resize((1800, 482), Image.LANCZOS), 'stiva')

# ---- segnalini ritagliati
def ritaglia(k, nome, lato=256, forma=None):
    im = Image.open(trova(k)).convert('RGBA'); a = np.array(im)
    ys, xs = np.where(a[..., 3] > 128); im = im.crop((xs.min(), ys.min(), xs.max()+1, ys.max()+1))
    q = Image.new('RGBA', (max(im.size),)*2); q.paste(im, ((q.size[0]-im.size[0])//2, (q.size[1]-im.size[1])//2))
    q = q.resize((lato, lato), Image.LANCZOS); salva(q, nome)
ritaglia('4400577AA', 'oro'); ritaglia('57NaBxN', 'bussola', 384)
def forma(k, nome, poli, box):
    im = Image.open(trova(k)).convert('RGB').crop(box).resize((1024, 1024), Image.LANCZOS)
    ma = np.zeros((1024, 1024), np.uint8); cv2.fillPoly(ma, [np.array(poli, np.int32)], 255); ma = cv2.GaussianBlur(ma, (0,0), 2)
    im = im.convert('RGBA'); im.putalpha(Image.fromarray(ma)); salva(im.resize((256, 256), Image.LANCZOS), nome)
L = 1024; k = int(L * 0.29); e = 6
im = Image.open(trova('47912AA')); W, H = im.size
forma('47912AA', 'cibo', [(e,e),(L-e,e),(L-e,L-e),(e,L-e)], (30, 60, 713, 743))
im = Image.open(trova('22ACAA')); W, H = im.size
forma('22ACAA', 'polvere', [(k,e),(L-k,e),(L-e,k),(L-e,L-k),(L-k,L-e),(k,L-e),(e,L-k),(e,k)], (6, 4, 763, 753))
