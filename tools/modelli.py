#!/usr/bin/env python3
"""Modelli 3D del gioco costruiti con Blender (pip install bpy): galeone, forziere, moneta, barile, provviste,
palma, gabbiano, palla di cannone. Uso: python3 tools/modelli.py  -> assets/3d/*.glb
In Godot il davanti è -Z: qui si modella con la prua verso +Y (l'esportatore glTF la porta a -Z)."""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', '3d')
random.seed(4)

def nuovo():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MAT.clear()
MAT = {}
COL = {'legno': (0.24, 0.115, 0.05), 'legno2': (0.40, 0.22, 0.10), 'scuro': (0.035, 0.02, 0.015), 'colore': (0.6, 0.05, 0.05), 'vela': (0.80, 0.72, 0.55),
       'oro': (0.83, 0.52, 0.10), 'ferro': (0.14, 0.14, 0.16), 'vetro': (0.95, 0.62, 0.18), 'corda': (0.45, 0.34, 0.2), 'foglia': (0.12, 0.23, 0.022),
       'tronco': (0.36, 0.24, 0.13), 'bianco': (0.88, 0.88, 0.86), 'carne': (0.62, 0.16, 0.08), 'arancio': (0.85, 0.33, 0.04), 'osso': (0.85, 0.78, 0.62), 'grigio': (0.35, 0.37, 0.4)}
METALLO = {'oro': (0.75, 0.32), 'ferro': (0.6, 0.45)}
def mat(n):
    if n in MAT: return MAT[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*COL[n], 1)
    me, ro = METALLO.get(n, (0.0, 0.8)); b.inputs['Metallic'].default_value = me; b.inputs['Roughness'].default_value = ro
    m.use_backface_culling = n not in ('vela', 'colore', 'foglia', 'bianco')
    MAT[n] = m; return m

class Pezzo:
    """Accumula facce con materiali diversi in un'unica mesh."""
    def __init__(s, nome): s.nome, s.v, s.f, s.m, s.nomi, s.liscio = nome, [], [], [], [], []
    def agg(s, vv, ff, m, liscio=False):
        o = len(s.v); s.v += [tuple(x) for x in vv]
        if m not in s.nomi: s.nomi.append(m)
        i = s.nomi.index(m)
        for f in ff: s.f.append([a + o for a in f]); s.m.append(i); s.liscio.append(liscio)
    def box(s, c, d, m, rot=None):
        x, y, z = [a / 2 for a in d]
        vv = [Vector(p) for p in [(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]]
        if rot: vv = [rot @ p for p in vv]
        s.agg([p + Vector(c) for p in vv], [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)], m)
    def tubo(s, a, b, r0, r1, m, n=8, tappi=True):
        a, b = Vector(a), Vector(b); d = (b - a).normalized()
        u = d.orthogonal().normalized(); w = d.cross(u)
        vv = []
        for p, r in ((a, r0), (b, r1)):
            for i in range(n):
                t = 2 * math.pi * i / n; vv.append(p + (u * math.cos(t) + w * math.sin(t)) * r)
        s.agg(vv, [(i, (i+1) % n, n + (i+1) % n, n + i) for i in range(n)], m, True)
        if tappi: s.agg(vv, [tuple(reversed(range(n))), tuple(range(n, 2*n))], m)
    def griglia(s, fn, nu, nv, m, liscio=True):
        vv = [fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
        s.agg(vv, [(j*(nu+1)+i, j*(nu+1)+i+1, (j+1)*(nu+1)+i+1, (j+1)*(nu+1)+i) for j in range(nv) for i in range(nu)], m, liscio)
    def sfera(s, c, r, m, n=10, sch=(1,1,1)):
        c = Vector(c)
        s.griglia(lambda u, v: c + Vector((sch[0]*r*math.sin(math.pi*v)*math.cos(2*math.pi*u), sch[1]*r*math.sin(math.pi*v)*math.sin(2*math.pi*u), -sch[2]*r*math.cos(math.pi*v))), n, n//2+1, m)
    def oggetto(s, genitore=None, orig=(0,0,0)):
        me = bpy.data.meshes.new(s.nome); o0 = Vector(orig)
        me.from_pydata([tuple(Vector(p) - o0) for p in s.v], [], s.f)
        for n in s.nomi: me.materials.append(mat(n))
        for i, p in enumerate(me.polygons): p.material_index = s.m[i]; p.use_smooth = s.liscio[i]
        me.validate(); me.update()
        ob = bpy.data.objects.new(s.nome, me); bpy.context.scene.collection.objects.link(ob); ob.location = orig
        if genitore: ob.parent = genitore
        return ob
def esporta(n):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, n + '.glb'), export_format='GLB', export_apply=True, export_yup=True, export_animations=False)
    print(n, os.path.getsize(os.path.join(OUT, n + '.glb')) // 1024, 'KB', sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'), 'facce')

# ============================================================ galeone (lungo circa 2.6 unità, tozzo come nel gioco)
def galeone():
    nuovo(); p = Pezzo('galeone')
    L0, L1 = -1.15, 1.05        # poppa, prua
    def largh(t):               # mezza larghezza al ponte (t 0 poppa .. 1 prua)
        return 0.43 * (0.80 + 0.20 * math.sin(math.pi * min(1, t * 1.5))) * (1 - max(0, (t - 0.55) / 0.45) ** 2.6)
    def bordo(t):               # altezza della murata: alta a poppa, risale a prua
        return 0.42 + 0.42 * max(0, (0.42 - t) / 0.42) ** 1.25 + 0.20 * max(0, (t - 0.62) / 0.38) ** 1.7
    def scafo(sx):
        def fn(u, v):
            t = u; y = L0 + (L1 - L0) * t + (0.16 * v if t > 0.98 else 0.10 * v * max(0, t - .7) / .3)
            z0, z1 = -0.16 + 0.10 * max(0, t - 0.75) / 0.25, bordo(t)
            z = z0 + (z1 - z0) * v
            pancia = math.sin(math.pi * min(1, 0.18 + v * 0.62)) ** 0.7
            w = largh(t) * (pancia * 1.08 if v < 0.75 else 1.0 * (1.06 - 0.12 * (v - .75) / .25))
            return Vector((sx * max(0.004, w), y, z))
        return fn
    N, M = 26, 10
    for sx in (-1, 1):
        fn = scafo(sx)
        for j in range(M):      # fasce di legno, colore del pirata e filetti d'oro
            m = 'scuro' if j < 2 else ('colore' if j in (6, 7) else ('oro' if j == 8 else ('legno2' if j == 5 else 'legno')))
            g = lambda u, v, j=j: fn(u, (j + v) / M)
            if sx > 0: p.griglia(g, N, 1, m)
            else: p.griglia(lambda u, v, g=g: g(1 - u, v), N, 1, m)
    # specchio di poppa con finestre illuminate
    f = scafo(1)
    vv = [f(0, j / M) for j in range(M + 1)] + [Vector((-q.x, q.y, q.z)) for q in reversed([f(0, j / M) for j in range(M + 1)])]
    p.agg(vv, [tuple(reversed(range(len(vv))))], 'legno2')
    for i in range(4): p.box((-0.225 + i * 0.15, L0 - 0.012, 0.50), (0.095, 0.03, 0.13), 'vetro')
    p.box((0, L0 - 0.015, 0.60), (0.72, 0.05, 0.03), 'oro'); p.box((0, L0 - 0.015, 0.40), (0.76, 0.05, 0.03), 'oro')
    p.sfera((0, L0 - 0.02, 0.72), 0.065, 'osso', 8, (1, 0.6, 1))
    for sx in (-1, 1): p.sfera((sx * 0.025, L0 - 0.058, 0.735), 0.017, 'scuro', 6)
    # ponti
    def ponte(t0, t1, dz, m):
        def fn(u, v):
            t = t0 + (t1 - t0) * v; w = largh(t) * 0.96
            return Vector((-w + 2 * w * u, L0 + (L1 - L0) * t + 0.02, bordo(t) - dz))
        p.griglia(fn, 2, 10, m, False)
    ponte(0.36, 0.72, 0.10, 'legno2')
    zp, zc = 0.70, 0.58
    def piano(t0, t1, z, m):
        def fn(u, v):
            t = t0 + (t1 - t0) * v; w = largh(t) * 0.97
            return Vector((-w + 2 * w * u, L0 + (L1 - L0) * t, z))
        p.griglia(fn, 2, 6, m, False)
        for t in (t0, t1):      # paratie
            w = largh(t) * 0.95; y = L0 + (L1 - L0) * t
            p.agg([(-w, y, 0.25), (w, y, 0.25), (w, y, z), (-w, y, z)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'legno')
    piano(0.0, 0.20, zp, 'legno2'); piano(0.20, 0.36, zc, 'legno2'); piano(0.72, 0.97, 0.50, 'legno2')
    p.box((0, L0 + 0.36 * 2.2 + 0.012, 0.42), (0.13, 0.02, 0.2), 'scuro')
    # portelli e cannoni
    for sx in (-1, 1):
        for i in range(5):
            t = 0.30 + i * 0.105; q = scafo(sx)(t, 0.47)
            p.box((q.x, q.y, q.z), (0.05, 0.095, 0.085), 'scuro'); p.box((q.x + sx * 0.02, q.y, q.z + 0.06), (0.07, 0.10, 0.018), 'colore')
            p.tubo((q.x, q.y, q.z), (q.x + sx * 0.10, q.y, q.z), 0.027, 0.022, 'ferro', 7)
    # bompresso, polena
    p.tubo((0, L1 - 0.10, 0.52), (0, L1 + 0.60, 0.90), 0.034, 0.018, 'legno2', 7)
    p.sfera((0, L1 + 0.16, 0.50), 0.06, 'oro', 8, (0.8, 1.4, 0.9))
    # alberi e vele gonfie
    def vela(y, z0, z1, w0, w1, gonfio, m):
        def fn(u, v):
            w = w0 + (w1 - w0) * v; x = (u - 0.5) * w
            g = math.sin(math.pi * u) ** 0.7 * math.sin(math.pi * (0.12 + 0.80 * (1 - v))) * gonfio
            return Vector((x, y + g + 0.02, z0 + (z1 - z0) * v - 0.05 * math.sin(math.pi * u) * (1 - v) * -1))
        p.griglia(fn, 8, 6, m)
        p.tubo((-w1/2 - .05, y, z1), (w1/2 + .05, y, z1), 0.017, 0.017, 'legno', 6)
    def bandiera(y, z, l, m):
        def fn(u, v): return Vector((0.045 * math.sin(u * 5.5) * u, y - 0.02 - l * u, z + (v - 0.5) * 0.17 * (1 - 0.35 * u)))
        p.griglia(fn, 8, 2, m)
    for y, h, w, base in ((-0.02, 2.15, 0.98, 0.32), (0.62, 1.80, 0.80, 0.50), (-0.72, 1.62, 0.62, 0.70)):
        p.tubo((0, y, base - 0.1), (0, y, h), 0.042, 0.018, 'legno2', 8)
        if y > -0.5:
            p.tubo((0, y, base + (h - base) * 0.60), (0, y, base + (h - base) * 0.65), 0.075, 0.095, 'legno', 10)
            vela(y + 0.05, base + 0.24, base + (h - base) * 0.60, w * 1.08, w * 0.95, 0.24, 'vela')
            vela(y + 0.05, base + (h - base) * 0.67, base + (h - base) * 0.94, w * 0.80, w * 0.60, 0.17, 'colore')
        else:
            vela(y + 0.05, base + 0.45, h - 0.12, w * 0.85, w * 0.65, 0.14, 'colore')
        bandiera(y, h - 0.03, 0.34 if y == -0.02 else 0.24, 'colore')
    # fiocco triangolare fra trinchetto e bompresso, sartie
    p.agg([(0, L1 + 0.52, 0.90), (0, 0.70, 1.62), (0.10, 0.82, 0.86)], [(0, 1, 2), (2, 1, 0)], 'vela')
    for y, h in ((-0.02, 1.45), (0.62, 1.28), (-0.72, 1.35)):
        t = (y - L0) / (L1 - L0)
        for sx in (-1, 1):
            for dy in (-0.10, 0.10): p.tubo((sx * largh(t) * 0.98, y + dy - 0.04, bordo(t)), (0, y, h), 0.007, 0.007, 'corda', 4, False)
    # lanterna di poppa
    p.tubo((0, L0, 0.80), (0, L0 - 0.07, 1.0), 0.012, 0.012, 'ferro', 5); p.sfera((0, L0 - 0.07, 1.03), 0.045, 'vetro', 8)
    p.oggetto(); esporta('galeone')

def forziere():
    nuovo(); b = Pezzo('cassa')
    b.box((0, 0, 0.22), (0.9, 0.56, 0.44), 'legno')
    for x in (-0.42, 0, 0.42): b.box((x, 0, 0.22), (0.09, 0.60, 0.46), 'ferro')
    b.box((0, 0, 0.03), (0.94, 0.60, 0.06), 'ferro'); b.box((0, 0, 0.445), (0.82, 0.48, 0.02), 'oro')
    for i in range(38): b.tubo((random.uniform(-.36,.36), random.uniform(-.19,.19), 0.45 + random.random()*0.05), (random.uniform(-.36,.36)*.98, 0, 0.5) if False else Vector((0,0,0)), 0,0,'oro',3) if False else b.sfera((random.uniform(-.36,.36), random.uniform(-.19,.19), 0.455 + random.random()*0.05), 0.05, 'oro', 6, (1, 1, 0.45))
    b.oggetto()
    c = Pezzo('coperchio'); n = 8
    def arco(r, x0, x1, m):
        vv = [Vector((x, r * math.cos(math.pi * i / n), 0.44 + 0.75 * r * math.sin(math.pi * i / n))) for x in (x0, x1) for i in range(n + 1)]
        ff = [(i, i + 1, n + 2 + i, n + 1 + i) for i in range(n)] + [tuple(reversed(range(n + 1))), tuple(range(n + 1, 2 * n + 2))]
        c.agg(vv, ff, m)
    arco(0.285, -0.45, 0.45, 'legno')
    for x in (-0.42, 0, 0.42): arco(0.305, x - 0.045, x + 0.045, 'ferro')
    c.box((0, -0.30, 0.44), (0.15, 0.05, 0.17), 'oro')
    c.oggetto(orig=(0, 0.28, 0.44)); esporta('forziere')

def segnalini():
    nuovo(); p = Pezzo('moneta'); p.tubo((0,0,-.05),(0,0,.05),.38,.38,'oro',20); p.tubo((0,0,-.06),(0,0,.06),.27,.27,'oro',16)
    p.oggetto(); esporta('moneta')
    nuovo(); p = Pezzo('barile'); r = [.24,.30,.33,.30,.24]
    for i in range(4): p.tubo((0,0,-.38+i*.19),(0,0,-.19+i*.19), r[i], r[i+1], 'legno2', 14, i in (0,3))
    for z,q in ((-.30,.29),(-.10,.335),(.10,.335),(.30,.29)): p.tubo((0,0,z-.025),(0,0,z+.025),q,q,'ferro',14)
    p.box((0,-.325,0),(.2,.03,.2),'scuro'); p.sfera((0,-.34,.02),.065,'osso',8,(1,.4,1)); p.oggetto(); esporta('barile')
    nuovo(); p = Pezzo('cibo')   # prosciutto con l'osso e un'arancia
    p.sfera((0,0,0),.30,'carne',12,(1.25,.85,.85)); p.tubo((.30,0,0),(.62,0,.02),.05,.05,'osso',8); p.sfera((.64,0,.06),.075,'osso',8); p.sfera((.64,0,-.03),.075,'osso',8)
    p.tubo((-.30,0,0),(-.375,0,0),.20,.13,'bianco',14); p.sfera((-.18,-.30,-.14),.15,'arancio',10); p.oggetto(); esporta('cibo')
    nuovo(); p = Pezzo('palla'); p.sfera((0,0,0),.1,'scuro',10); p.oggetto(); esporta('palla')

def palma():
    nuovo(); p = Pezzo('palma'); q = [Vector((0.30*(i/7)**2, 0, i/7*1.0)) for i in range(8)]
    for i in range(7): p.tubo(q[i], q[i+1], .065-.004*i, .055-.004*i, 'tronco', 7, False)
    c = q[-1]
    for k in range(8):
        a = 2*math.pi*k/8 + random.uniform(-.2,.2); l = random.uniform(.55,.72); d = Vector((math.cos(a), math.sin(a), 0)); lat = Vector((-d.y, d.x, 0))
        def fn(u, v, d=d, lat=lat, l=l):
            return c + d*l*v + Vector((0,0,.20*math.sin(math.pi*v*.75)-.42*v*v)) + lat*(u-.5)*.26*math.sin(math.pi*(.1+.86*v)) - Vector((0,0,abs(u-.5)*.13))
        p.griglia(fn, 2, 5, 'foglia', False)
    for k in range(3): p.sfera(c + Vector((.07*math.cos(k*2.1), .07*math.sin(k*2.1), -.05)), .05, 'legno', 6)
    p.oggetto(); esporta('palma')

def gabbiano():
    nuovo(); p = Pezzo('corpo'); p.sfera((0,0,0),.09,'bianco',8,(.8,2.4,.8)); p.sfera((0,.22,.05),.06,'bianco',8); p.tubo((0,.27,.05),(0,.35,.035),.02,.004,'arancio',5)
    p.agg([(0,-.18,0),(.09,-.34,.01),(-.09,-.34,.01)],[(0,1,2),(2,1,0)],'bianco'); p.oggetto()
    for sx, n in ((-1,'ala_s'),(1,'ala_d')):
        a = Pezzo(n)
        a.agg([(0,.09,.03),(sx*.32,.12,.10),(sx*.32,-.04,.10),(0,-.09,.03)],[(0,1,2,3),(3,2,1,0)],'bianco')
        a.agg([(sx*.32,.12,.10),(sx*.62,.0,.06),(sx*.32,-.04,.10)],[(0,1,2),(2,1,0)],'grigio')
        a.oggetto()
    esporta('gabbiano')
for f in (galeone, forziere, segnalini, palma, gabbiano): f()
