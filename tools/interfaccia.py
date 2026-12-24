#!/usr/bin/env python3
"""Texture dell'interfaccia e dei dadi: pergamena, legno, pulsanti, assi del tavolo, facce dei dadi, logo.
Uso: python3 tools/interfaccia.py <cartella con le immagini estratte dal PDF del modulo>"""
import numpy as np, cv2, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets'); OUT = R + '/img/'
PI = sys.argv[1]
rng = np.random.default_rng(7)
def rum(h, w, s, ax=1.0):
    a = rng.normal(0, 1, (h, w)).astype(np.float32); a = cv2.GaussianBlur(a, (0, 0), s * ax, sigmaY=s); return a / (a.std() + 1e-6)
def nove(nome, w, h, col, tono, bordo_irr, scuro, filo=None, venature=False, raggio=18):
    """Riquadro da ingrandire a nove parti, con bordo irregolare e ombra."""
    M = 10; W, H = w + 2 * M, h + 2 * M
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    dx = np.minimum(xx - M, W - 1 - M - xx); dy = np.minimum(yy - M, H - 1 - M - yy)
    d = np.where((dx < raggio) & (dy < raggio), raggio - np.hypot(raggio - dx, raggio - dy), np.minimum(dx, dy))
    d = d + rum(H, W, 2.5) * bordo_irr
    a = np.clip(d + 0.5, 0, 1)
    g = rum(H, W, 9) * 0.5 + rum(H, W, 3) * 0.3 + rum(H, W, 1) * 0.25
    if venature: g = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), 26, sigmaY=0.8); g = g / g.std() * 1.1 + rum(H, W, 1) * .2
    c = np.array(col, np.float32)[None, None] * (1 + g[..., None] * tono)
    c *= (1 - scuro * np.exp(-np.clip(d, 0, None) / 7))[..., None]
    if filo is not None:
        f = np.exp(-((d - 7) / 1.6) ** 2)[..., None]; c = c * (1 - f) + np.array(filo, np.float32) * f * (1 + g[..., None] * .06)
        c *= (1 + 0.22 * np.exp(-((d - 5.2) / 1.0) ** 2) * (yy < H / 2) - 0.25 * np.exp(-((d - 9) / 1.0) ** 2))[..., None]
    om = cv2.GaussianBlur(a, (0, 0), 4) * 0.55
    al = a + (1 - a) * om; rgb = c * (a / np.maximum(al, 1e-4))[..., None]
    Image.fromarray(np.clip(np.dstack([rgb, al * 255]), 0, 255).astype(np.uint8), 'RGBA').save(OUT + nome + '.png')
nove('ui_pergamena', 236, 236, (231, 207, 158), .035, 1.5, .42)
nove('ui_legno', 236, 236, (74, 41, 21), .16, .25, .35, (196, 146, 58), True, 14)
nove('ui_bottone', 172, 76, (112, 56, 25), .13, .3, .35, (222, 170, 72), True, 14)
nove('ui_bottone_su', 172, 76, (146, 76, 33), .13, .3, .30, (255, 208, 100), True, 14)
nove('ui_bottone_giu', 172, 76, (74, 36, 17), .13, .3, .45, (255, 208, 100), True, 14)
nove('ui_bottone_no', 172, 76, (92, 82, 72), .08, .3, .35, (132, 120, 102), True, 14)
# assi del tavolo
H = W = 1024; t = np.zeros((H, W, 3), np.float32)
for i in range(8):
    y0, y1 = i * 128, (i + 1) * 128
    v = cv2.GaussianBlur(rng.normal(0, 1, (128, W)).astype(np.float32), (0, 0), 40, sigmaY=1.0); v /= v.std()
    k = np.array([84, 48, 26], np.float32) * rng.uniform(.78, 1.12)
    t[y0:y1] = k * (1 + .13 * v[..., None] + .05 * rum(128, W, 1)[..., None]); t[y0:y0+3] *= .3; t[y1-3:y1] *= .55
    for x in (rng.integers(80, 500), rng.integers(560, 980)):
        t[y0:y1, x:x+3] *= .35
        for dx in (-22, 24):
            for yy in (30, 98): cv2.circle(t, (int(x + dx), y0 + yy), 5, (26, 20, 16), -1)
Image.fromarray(np.clip(t, 0, 255).astype(np.uint8)).save(OUT + 'assi.jpg', quality=86)
# dadi: atlante 6 x 2 (dado azione 1-6, dado da combattimento 2 4 6 8 10 stella con i simboli della deriva)
S = 256; at = Image.new('RGB', (S * 6, S * 2)); fnt = ImageFont.truetype(R + '/font/PirataOne-Regular.ttf', 190)
def faccia(col):
    g = rum(S, S, 6) * 3 + rum(S, S, 1) * 1.5; yy, xx = np.mgrid[0:S, 0:S]
    d = np.minimum(np.minimum(xx, S - 1 - xx), np.minimum(yy, S - 1 - yy))
    c = np.array(col, np.float32) + g[..., None]; c *= (1 - .38 * np.exp(-d / 9.0))[..., None]
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8))
PIP = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, 1), (-1, 1), (1, -1)], 5: [(-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)], 6: [(-1, -1), (1, 1), (-1, 1), (1, -1), (-1, 0), (1, 0)]}
def stella(d, c, r, col, n=8, q=.45, rot=0):
    d.polygon([(c[0] + (r if i % 2 == 0 else r * q) * np.sin(np.pi * i / n + rot), c[1] - (r if i % 2 == 0 else r * q) * np.cos(np.pi * i / n + rot)) for i in range(2 * n)], fill=col)
for n in range(1, 7):
    f = faccia((236, 220, 184)); d = ImageDraw.Draw(f)
    for x, y in PIP[n]: d.ellipse([S/2 + x*62 - 25, S/2 + y*62 - 25, S/2 + x*62 + 25, S/2 + y*62 + 25], fill=(48, 24, 14))
    at.paste(f, ((n - 1) * S, 0)); f.resize((128, 128), Image.LANCZOS).save(OUT + f'dado_{n}.png')
for i, n in enumerate([2, 4, 6, 8, 10, 0]):
    f = faccia((226, 200, 150)); d = ImageDraw.Draw(f)
    if n == 0: stella(d, (S/2, S/2), 102, (170, 30, 16), 8, .5); stella(d, (S/2, S/2), 66, (238, 150, 30), 8, .5, .2); stella(d, (S/2, S/2), 34, (255, 226, 120), 8, .5)
    else:
        d.text((S/2, S/2 - 18), str(n), font=fnt, fill=(48, 24, 14), anchor='mm'); y = S - 42
        if n <= 4: d.ellipse([S/2 - 15, y - 15, S/2 + 15, y + 15], fill=(166, 112, 18))
        elif n <= 8: d.rectangle([S/2 - 14, y - 14, S/2 + 14, y + 14], fill=(28, 92, 150))
        else:
            d.ellipse([S/2 - 17, y - 19, S/2 + 17, y + 10], fill=(60, 30, 20)); d.rectangle([S/2 - 9, y + 6, S/2 + 9, y + 17], fill=(60, 30, 20))
            for sx in (-7, 7): d.ellipse([S/2 + sx - 5, y - 9, S/2 + sx + 5, y + 2], fill=(226, 200, 150))
    at.paste(f, (i * S, S)); f.resize((128, 128), Image.LANCZOS).save(OUT + f'lotta_{n}.png')
at.save(OUT + 'dadi.jpg', quality=90)
# sole e luna (dal tabellone), frecce delle carte, teschio
tab = Image.open(OUT + 'tabellone.jpg'); K = 4096 / 4961
def tondo(cx, cy, r, nome, im=tab, k=K, lato=128):
    b = im.crop((int((cx-r)*k), int((cy-r)*k), int((cx+r)*k), int((cy+r)*k))).resize((lato*2, lato*2), Image.LANCZOS)
    m = Image.new('L', (lato*2,)*2, 0); ImageDraw.Draw(m).ellipse([3, 3, lato*2-4, lato*2-4], fill=255); b.putalpha(m); b.resize((lato, lato), Image.LANCZOS).save(OUT + nome + '.png')
tondo(1721, 1297, 82, 'sole'); tondo(2485, 1449, 82, 'luna')
def freccia(nome, img, box, tinta):
    a = cv2.cvtColor(np.array(Image.open(OUT + img).convert('RGB').crop(box)), cv2.COLOR_RGB2BGR); hs = cv2.cvtColor(a, cv2.COLOR_BGR2HSV)
    bianco = ((hs[..., 1] < 70) & (hs[..., 2] > 175)).astype(np.uint8)
    m = np.zeros(a.shape[:2], np.uint8); cs, _ = cv2.findContours(cv2.morphologyEx(bianco, cv2.MORPH_CLOSE, np.ones((5, 5))), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    c = max(cs, key=cv2.contourArea); cv2.drawContours(m, [c], -1, 255, -1); x, y, w, h = cv2.boundingRect(c); l = max(w, h) + 6
    im = Image.fromarray(np.dstack([cv2.cvtColor(a, cv2.COLOR_BGR2RGB), cv2.GaussianBlur(m, (0, 0), .8)])[y:y+h, x:x+w]); q = Image.new('RGBA', (l, l)); q.paste(im, ((l - w)//2, (l - h)//2)); q.resize((128, 128), Image.LANCZOS).save(OUT + nome + '.png'); print(nome, w, h)
freccia('avanti', 'carta_5.jpg', (10, 5, 135, 110), 0); freccia('indietro', 'carta_7.jpg', (10, 5, 135, 110), 0)
# logo e copertina
b = Image.open(PI + '/a-003.png').convert('RGB'); b.putalpha(Image.open(PI + '/a-004.png').convert('L')); b = b.crop(b.getbbox()); b.resize((b.size[0]*2, b.size[1]*2), Image.LANCZOS).save(OUT + 'logo.png')
p = Image.open(PI + '/a-011.png').convert('RGB'); p.save(OUT + 'pirata.jpg', quality=90)
cop = p.resize((1080, 970), Image.LANCZOS).crop((40, 0, 1040, 970)); q = Image.new('RGB', (1000, 1000)); q.paste(cop.resize((1000, 1000), Image.LANCZOS))
g = np.array(q).astype(np.float32); yy = np.linspace(0, 1, 1000)[:, None, None]; g *= 1 - .55 * np.clip((yy - .62) / .38, 0, 1); q = Image.fromarray(g.astype(np.uint8))
l = b.resize((900, int(900 * b.size[1] / b.size[0])), Image.LANCZOS); om = Image.new('RGBA', l.size, (0, 0, 0, 0)); om.putalpha(l.split()[3].filter(ImageFilter.GaussianBlur(9))); q.paste(om, (56, 690), om); q.paste(l, (50, 680), l)
os.makedirs(R + '/../ludoteca', exist_ok=True); q.resize((600, 600), Image.LANCZOS).save(R + '/../ludoteca/copertina.webp', quality=88)
os.makedirs(R + '/../web/img', exist_ok=True); Image.open(OUT + 'bussola.png').resize((192, 192), Image.LANCZOS).save(R + '/../web/img/icona.png')
