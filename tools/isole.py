#!/usr/bin/env python3
"""Isole in 3D: dal disegno del tabellone ricava le altezze del terreno, ridipinge il suolo senza case e alberi disegnati
e decide dove appoggiare case, giungla, palme, rocce, teschi, cartelli.
Coordinate: "u" = pixel del tabellone largo 1984 (x 2.5005 = pixel di dati.gd, x 0.0125 = metri nel 3D).
Uso: python3 tools/isole.py && python3 tools/isole_modelli.py   (serve /tmp/terra.npy da prepara_grafica.py)"""
import numpy as np, cv2, os, json, re, math
B = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); R = B + '/assets/img/'
W, H = 1984, 1403; U = 4961 / W
orig = '/tmp/tabellone_orig.jpg'
if not os.path.exists(orig): __import__('shutil').copy(R + 'tabellone.jpg', orig)     # il disegno intero, prima di togliere i cartelli dal mare
grande = cv2.imread(orig); img = cv2.resize(grande, (W, H), interpolation=cv2.INTER_AREA)
rng = np.random.default_rng(7); yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
sm = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
sf = lambda a, s: cv2.GaussianBlur(a.astype(np.float32), (0, 0), s)
def rumore(c, ott=5, seme=1):
    g = np.random.default_rng(seme); o = np.zeros((H, W), np.float32); a = 1; t = 0
    for k in range(ott):
        n = g.random((max(4, int(H / c) + 3), max(4, int(W / c) + 3))).astype(np.float32)
        o += a * cv2.resize(n, (W, H), interpolation=cv2.INTER_CUBIC); t += a; a *= .5; c = max(2, c / 2)
    return o / t
ox, oy = [(rumore(46, 4, k) - .5) for k in (51, 52)]
def poli(p, s=0, onda=0):              # onda: bordo frastagliato, come disegnato a mano
    m = np.zeros((H, W), np.uint8); cv2.fillPoly(m, [np.array(p, np.int32)], 1)
    if onda: m = cv2.remap(m.astype(np.float32), xx + ox * onda, yy + oy * onda, cv2.INTER_LINEAR)
    return sf(m, s) if s else m.astype(np.float32)
def curva(p):                          # spezzata -> curva morbida (Catmull-Rom)
    q = [np.array(a, float) for a in [p[0]] + list(p) + [p[-1]]]; o = []
    for i in range(1, len(q) - 2):
        a, b, c_, d_ = q[i-1:i+3]
        for t in np.linspace(0, 1, 10, endpoint=False): o.append(.5 * (2*b + (c_-a)*t + (2*a-5*b+4*c_-d_)*t*t + (3*b-a-3*c_+d_)*t**3))
    return [tuple(x) for x in o] + [p[-1]]
def linea(p, w, s=0):
    m = np.zeros((H, W), np.uint8); cv2.polylines(m, [np.array(p, np.int32)], False, 1, int(w), cv2.LINE_AA)
    return sf(m, s) if s else m.astype(np.float32)

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'isole_dati.py')).read())

STRADE = [(curva(p), w) for p, w in STRADE]
terra = cv2.resize(np.load('/tmp/terra.npy').astype(np.uint8), (W, H), interpolation=cv2.INTER_LINEAR)
terra = (sf(terra, 2) > .5).astype(np.uint8)
for m, w in PONTILI_VIA: cv2.polylines(terra, [np.array(m, np.int32)], False, 0, w)        # i moli non sono terra: hanno il loro modello
for x, y, n in CARTELLI: 
    if n[1] == 'm': cv2.circle(terra, (x, y), 26, 0, -1); cv2.line(terra, (x, y), n[2], 0, 40)
for x, y in NUMERI: cv2.circle(terra, (x, y), 24, 0, -1)                                   # i punti di Port Royal restano leggibili
for p in SCATOLA: cv2.fillPoly(terra, [np.array(p, np.int32)], 1)
terra = cv2.morphologyEx(terra, cv2.MORPH_OPEN, np.ones((9, 9), np.uint8))
terra = cv2.dilate(terra, np.ones((5, 5), np.uint8))
cor = np.zeros_like(terra); cor[37:1369, 37:1948] = 1; terra &= cor
d = cv2.distanceTransform(terra, cv2.DIST_L2, 5)
hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV).astype(int); h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]

scat = np.clip(sum(poli(p) for p in SCATOLA), 0, 1)
citta = np.clip(sum(poli(p, 4, 26) for p, _ in CITTA), 0, 1); rosa = np.zeros((H, W), np.uint8); cv2.circle(rosa, ROSA, 86, 1, -1); rosa = rosa.astype(np.float32)
libero = (1 - cv2.dilate(np.clip(scat + rosa, 0, 1), np.ones((9, 9)))) * terra
def zona(m, s):                       # sfuma una classe ignorando scatola e mare
    return sf(m * libero, s) / (sf(libero, s) + 1e-3)
bosco = zona((h > 24) & (h < 60) & (s > 150) & (v < 215) & (v > 25), 9)
bosco = np.maximum(bosco, np.clip(sum(poli(p, 6, 80) for p in GIUNGLA), 0, 1)) * (1 - citta)
bosco *= sm((bosco - .30) / .3)
spiaggia = zona((h > 18) & (h < 36) & (v > 200) & (s < 175), 5) * (1 - citta)
for p in NON_BOSCO: bosco *= 1 - poli(p, 6)

# ------------------------------------------------------------ altezze (metri)
z = .07 * sm(d / 5) + .05 * sm(d / 26)
n1, n2, n3 = rumore(90, 5, 3), rumore(28, 4, 5), rumore(11, 3, 8)
cresta = 1 - np.abs(2 * rumore(60, 5, 11) - 1) * 1.6
mont = np.zeros((H, W), np.float32)
for x0, y0, x1, y1, h0, h1, w in CRESTE:
    dx, dy = x1 - x0, y1 - y0; t = np.clip(((xx - x0) * dx + (yy - y0) * dy) / (dx * dx + dy * dy + 1e-3), 0, 1)
    q = np.hypot(xx - x0 - t * dx, yy - y0 - t * dy) * (1 + .5 * (n2 - .5))
    p = (h0 + (h1 - h0) * t) * np.clip(1 - q / w, 0, 1) ** 1.25
    mont = np.maximum(mont, p) + .22 * np.minimum(mont, p)
mont *= .62 + .62 * np.clip(cresta, 0, 1)
z += mont * sm(d / 7) + bosco * sm(d / 14) * (.10 + .16 * n1)
for p, q in CITTA:                      # le città stanno su un terrazzo piano
    a = poli(p, 4, 14); z = z * (1 - a) + q * a
for x, y, r, q in PIANI:
    a = sm(1.35 - np.hypot(xx - x, yy - y) / r); z = z * (1 - a) + np.minimum(z, q) * a
for p, w in STRADE:                     # i sentieri dei contrabbandieri scavano un gradino
    a = linea(p, w + 3, 2.2); z = z * (1 - a) + sf(z, 8) * a * .96
a = sf(rosa, 3); z = z * (1 - a) + .27 * a
sotto = sf(cv2.dilate(scat, np.ones((13, 13))), 5); z = z * (1 - sotto) + np.minimum(z, .30) * sotto
ruv = np.clip(mont * 2.2, 0, 1) * (1 - citta)
z += ruv * ((n3 - .5) * .16 + (n2 - .5) * .14) * sm(d / 6) * (1 - rosa)
z = np.where(terra > 0, np.maximum(sf(z, .8), .012 + .05 * sm(d / 4)), -.12 * sm(cv2.distanceTransform(1 - terra, cv2.DIST_L2, 5) / 5))
np.save('/tmp/isole_z.npy', z.astype(np.float32)); np.save('/tmp/isole_terra.npy', terra)
print('cima', z.max())

# la rosa dei venti ha una macchia in basso a sinistra: si copia lo spicchio opposto, il cerchio è simmetrico
def rosa_pulita(g):
    k = g.shape[1] / W; r = int(90 * k); cx, cy = int(ROSA[0] * k), int(ROSA[1] * k); q = g[cy-r:cy+r, cx-r:cx+r].copy(); op = q[::-1, ::-1]
    a, b = np.mgrid[-r:r, -r:r][::-1] / k; rr = np.hypot(a, b); an = np.degrees(np.arctan2(b, a))
    m = sf_(((rr > 57) & (an > 35) & (an < 175)).astype(np.float32), 2 * k)[..., None]; g = g.copy(); g[cy-r:cy+r, cx-r:cx+r] = (q * (1 - m) + op * m).astype(np.uint8); return g
sf_ = lambda a, s: cv2.GaussianBlur(a, (0, 0), s)
rgrande = rosa_pulita(grande)
# ------------------------------------------------------------ suolo ridipinto
c = lambda *a: np.array(a[::-1], np.float32)
def dip(col, a): 
    global t; a = a[..., None]; t = t * (1 - a) + col * a
gy, gx = np.gradient(sf(z, 1.2) / .0125); pend = np.hypot(gx, gy)
t = np.ones((H, W, 3), np.float32) * c(178, 124, 40)
t *= (.80 + .42 * rumore(60, 5, 21))[..., None]; dip(c(118, 80, 32), sm((rumore(45, 4, 22) - .52) / .2) * .5)
sab = np.maximum(sm(spiaggia * 1.7), sm(1 - d / 15) * .95) * (1 - citta)
dip(c(238, 218, 130) * (.90 + .16 * n1 + .05 * (n3 - .5))[..., None], np.clip(sab, 0, 1))
dip(c(188, 160, 92), np.clip(sab, 0, 1) * sm((n2 - .56) / .16) * .35)
dip(c(98, 116, 18) * (.70 + .7 * n2)[..., None], sm(bosco * 1.5) * .95)
erba = sm((rumore(38, 4, 31) - .5) / .13) * (1 - sab) * (1 - citta) * .55; dip(c(140, 138, 24) * (.8 + .4 * n2)[..., None], np.clip(erba, 0, 1))
# città: terra battuta e lastre
lastre = np.zeros((H, W), np.float32); pt = rng.random((9000, 2)) * [W, H]
sub = cv2.Subdiv2D((0, 0, W, H)); [sub.insert((float(a), float(b))) for a, b in pt]; fac, _ = sub.getVoronoiFacetList([])
for f in fac: cv2.polylines(lastre, [f.astype(np.int32)], True, 1, 1, cv2.LINE_AA)
dip(c(150, 106, 62) * (.86 + .3 * n2)[..., None] * (1 - .16 * lastre)[..., None], citta)
# roccia sui pendii, con le venature del disegno
stri = rumore(9, 3, 41); lung = cv2.resize(rng.random((H // 16, W // 3)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC)
rocc = np.clip(np.maximum(sm((pend - .62) / .55), sm((mont - .16) / .22) * .75 * (1 - .75 * sm(bosco * 1.6))) * (1 - citta), 0, 1)
rocc = np.maximum(rocc, sm((pend - .8) / .4) * citta)
vena = .55 * lung + .45 * stri
rk = c(104, 70, 38) * (1 - vena[..., None]) + c(206, 168, 104) * vena[..., None]
dip(rk * (.88 + .3 * sm(z / 1.1))[..., None], rocc * .96)
for p, w in STRADE: dip(c(222, 188, 98) * (.92 + .16 * n2)[..., None], linea(p, w, .9) * .92)
# ombre morbide nelle conche e luce sulle creste
ao = np.clip((z - sf(z, 9)) * 1.5, -.30, .22); t *= (1 + ao)[..., None]
t *= (1 + np.clip((-gx * .5 - gy * .6) * .16, -.16, .14))[..., None]
# scatola e rosa dei venti restano quelle del tabellone
a = sf(rosa, .7)[..., None]; t = t * (1 - a) + img * a
t = np.clip(t, 0, 255)
G = cv2.resize(t.astype(np.uint8), (3072, 2172), interpolation=cv2.INTER_CUBIC).astype(np.float32)
det = cv2.resize(np.random.default_rng(2).random((2172 // 2, 3072 // 2)).astype(np.float32), (3072, 2172), interpolation=cv2.INTER_CUBIC); det = det + cv2.resize(np.random.default_rng(3).random((543, 768)).astype(np.float32), (3072, 2172), interpolation=cv2.INTER_CUBIC)
mr = cv2.resize(rosa, (3072, 2172)); G *= (1 + (det - 1) * .13 * (1 - mr))[..., None]
ro = cv2.resize(rgrande, (3072, 2172), interpolation=cv2.INTER_AREA); G = np.where(mr[..., None] > .5, ro, G)
cv2.imwrite(R + 'suolo.jpg', np.clip(G, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 86])

# ------------------------------------------------------------ mare: via cartelli, pontili e disegni che ora sono modelli
k = grande.shape[1] / W; m = np.zeros((H, W), np.uint8)
for x, y, n in CARTELLI:
    cv2.circle(m, (x, y), 24, 255, -1); cv2.line(m, (x, y), n[2], 255, 14)
    if n[1] == 'm': cv2.circle(m, n[2], 26, 255, -1); cv2.line(m, n[2], n[3], 255, 16); cv2.circle(m, n[3], 22, 255, -1)
for p, w in PONTILI_VIA: cv2.polylines(m, [np.array(p, np.int32)], False, 255, w + 8)
for x, y, r in SCOGLI_VIA: cv2.circle(m, (x, y), r, 255, -1)
bordo = cv2.dilate(terra, np.ones((3, 3), np.uint8)) * 255
fuori = np.where(cv2.erode(terra, np.ones((9, 9), np.uint8)) > 0, 0, m).astype(np.uint8)
nuovo = cv2.inpaint(img, fuori.astype(np.uint8), 5, cv2.INPAINT_TELEA)
liscio = cv2.GaussianBlur(nuovo, (0, 0), 5); a = sf(fuori / 255., 2)[..., None]; nuovo = np.where(fuori[..., None] > 0, liscio, nuovo)
A = np.clip(sf(cv2.dilate(fuori, np.ones((3, 3))) / 255., 1.5), 0, 1); A = cv2.resize(A, (grande.shape[1], grande.shape[0]))[..., None]
N = cv2.resize(nuovo, (grande.shape[1], grande.shape[0]), interpolation=cv2.INTER_CUBIC)
cv2.imwrite(R + 'tabellone.jpg', (grande * (1 - A) + N * A).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 88])

# ------------------------------------------------------------ rilievo.png per il gioco: R = altezza/ZMAX, G = mare, B = vicinanza alla riva
ZMAX = 2.0
zq = z.copy(); zq[scat > .5] = .525
acqua = sf(1 - terra, 1.5); dm = cv2.distanceTransform(1 - terra, cv2.DIST_L2, 5); riva = np.exp(-dm / 13) * (1 - terra)
q = np.dstack([riva * 255, acqua * 255, np.clip(zq / ZMAX, 0, 1) * 255]).astype(np.uint8)
cv2.imwrite(R + 'rilievo.png', cv2.resize(q, (1024, 724), interpolation=cv2.INTER_AREA))

# ------------------------------------------------------------ dove appoggiare le cose
caselle = [(int(a) / U, int(b) / U) for a, b in re.findall(r'^\t\[(\d+), (\d+), "', open(B + '/scripts/dati.gd').read(), re.M)]
Z = lambda x, y: float(z[int(np.clip(y, 0, H - 1)), int(np.clip(x, 0, W - 1))])
cose = {}
def metti(tipo, x, y, rot, sc, dz=0., alt=None): cose.setdefault(tipo, []).append([round(x * U), round(y * U), round((Z(x, y) if alt is None else alt) + dz, 3), round(rot, 3), round(sc, 3)])
occ = np.zeros((H, W), np.uint8)
for x, y, w, g, tipo, *q in CASE:
    lo = {'capanna': 1.0, 'casa_a': .86, 'casa_b': 1.1, 'casa_ga': .86, 'casa_gb': 1.1, 'chiesa': 1.16, 'taverna': 1.33, 'pozzo': .76, 'mercato': 1.8}[tipo]
    metti(tipo, x, y, math.radians(-g), w * .0125 / lo, -.012, q[0] if q else None); cv2.circle(occ, (x, y), int(w * .62), 1, -1)
for x, y, r, g in TESCHI: metti('teschio', x, y, math.radians(g), r * .0125, -.05); cv2.circle(occ, (x, y), int(r * .92), 1, -1)
for x, y, n in CARTELLI: metti('cartello' + n[0], x, y, 0, 1, 0, .02 if n[1] == 'm' else max(.02, Z(*n[2]))); cv2.circle(occ, (x, y), 24, 1, -1); cose['cartello' + n[0]][-1][:2] = [round(n[2][0] * U), round(n[2][1] * U)]; cv2.circle(occ, n[2], 20, 1, -1)
for p, w in STRADE: cv2.polylines(occ, [np.array(p, np.int32)], False, 1, w + 6)
for p, w, *_ in MURA + MOLI: cv2.polylines(occ, [np.array(p, np.int32)], False, 1, w + 12)
for x, y, r, _ in PIANI: cv2.circle(occ, (x, y), int(r), 1, -1)
occ |= cv2.dilate(np.clip(scat + (np.hypot(xx - ROSA[0], yy - ROSA[1]) < 96), 0, 1).astype(np.uint8), np.ones((15, 15), np.uint8))
def semina(peso, passo, tipi, s0, s1, dz, maxn=9999):
    ok = (peso > rng.random((H, W)) * .9 + .1) & (occ == 0) & (terra > 0) & (d > 6)
    ys, xs = np.where(ok); o = rng.permutation(len(ys)); g = np.zeros((H, W), np.uint8); n = 0
    for i in o:
        x, y = int(xs[i]), int(ys[i])
        if g[y, x] or n >= maxn: continue
        if min(((x - a) ** 2 + (y - b) ** 2 for a, b in caselle)) < 34 ** 2: continue
        cv2.circle(g, (x, y), passo, 1, -1); n += 1
        metti(tipi[int(rng.integers(len(tipi)))], x, y, float(rng.uniform(0, 6.28)), float(rng.uniform(s0, s1)), dz)
    print(tipi, n)
semina(bosco * 1.3 * (pend < 1.6), 17, ['chioma_a', 'chioma_b'], .22, .38, -.03)
semina(np.maximum(bosco * .55, sab * .30) * (1 - citta) * (d > 9) * (pend < .8), 47, ['palma'], .36, .56, -.02)
semina(np.clip(rocc * .5 + sab * .05, 0, 1) * (1 - citta), 34, ['roccia_a', 'roccia_b'], .5, 1.2, -.02, 90)
semina(citta * .5, 26, ['barile2', 'cassa'], .40, .55, 0, 46)
for x, y, sc in SCOGLI: metti('roccia_a', x, y, x * .7, sc, -.05, 0.)
json.dump(cose, open(B + '/assets/isole.json', 'w'), separators=(',', ':')); print({k: len(v) for k, v in cose.items()})
