#!/usr/bin/env python3
"""Modelli delle isole (dopo isole.py): terreno, scatola di navigazione, forti, moli, teschi dei covi, capanne, giungla, cartelli
e le case del kit KayKit Medieval Hexagon Pack (CC0, https://github.com/KayKit-Game-Assets/KayKit-Medieval-Hexagon-Pack-1.0).
Uso: KIT=<cartella Assets/gltf del kit> python3 tools/isole_modelli.py"""
import sys, os, math, random, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv = [sys.argv[0], 'niente']
import bpy, bmesh, numpy as np, cv2
from mathutils import Vector
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'modelli.py')).read().split('# ====')[0]
exec(src.replace('__file__', repr(os.path.abspath(__file__))))
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'isole_dati.py')).read())
COL.update({'pietra': (.30, .19, .09), 'pietra2': (.44, .30, .15), 'mattone': (.36, .15, .06), 'asse': (.50, .30, .085), 'asse2': (.36, .20, .06), 'palo': (.17, .09, .035), 'paglia': (.60, .38, .09), 'paglia2': (.42, .25, .06),
            'teschio': (.44, .305, .155), 'ombra': (.035, .018, .01), 'occhio': (.9, .02, .03), 'giungla': (.115, .165, .008), 'giungla2': (.235, .285, .012), 'ferro2': (.10, .10, .11), 'giallo': (.86, .60, .02), 'noce': (.16, .055, .022)})
W, H = 1984, 1403; S = .0125
z = np.load('/tmp/isole_z.npy'); terra = np.load('/tmp/isole_terra.npy')
P = lambda x, y, h=0.: ((x - W / 2) * S, -(y - H / 2) * S, h)        # u -> Blender (Y verso l'alto del tabellone)
def liscia(ob, ang=40):
    for p in ob.data.polygons: p.use_smooth = True
    try: ob.data.set_sharp_from_angle(angle=math.radians(ang))
    except Exception: pass

# ------------------------------------------------------------ terreno (solo terra, con il bordo che scende sotto il mare)
nuovo(); st = 4
mk = cv2.dilate(terra, np.ones((9, 9), np.uint8))
nx, ny = W // st + 1, H // st + 1; idx = -np.ones((ny, nx), int); vv = []; uv = []
for j in range(ny):
    for i in range(nx):
        x, y = min(i * st, W - 1), min(j * st, H - 1)
        if mk[y, x]: idx[j, i] = len(vv); vv.append(P(x, y, float(z[y, x]))); uv.append((x / W, 1 - y / H))
ff = [(idx[j, i], idx[j+1, i], idx[j+1, i+1], idx[j, i+1]) for j in range(ny - 1) for i in range(nx - 1) if min(idx[j, i], idx[j+1, i], idx[j+1, i+1], idx[j, i+1]) >= 0]
me = bpy.data.meshes.new('terreno'); me.from_pydata(vv, [], [tuple(int(a) for a in f) for f in ff]); lay = me.uv_layers.new(name='UVMap')
for l in me.loops: lay.data[l.index].uv = uv[l.vertex_index]
ob = bpy.data.objects.new('terreno', me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
mo = ob.modifiers.new('d', 'DECIMATE'); mo.ratio = .28; mo.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d'); liscia(ob, 60); esporta('terreno')

# ------------------------------------------------------------ scatola di navigazione: coperchio col disegno, fianchi di noce
nuovo(); vv, ff, uv, mi = [], [], [], []
ALTO, BASSO = .525, -.05
for q in SCATOLA:
    n = len(q); o = len(vv)
    vv += [P(x, y, ALTO) for x, y in q] + [P(x, y, ALTO - .035) for x, y in q] + [P(x, y, BASSO) for x, y in q]
    ff.append(tuple(o + i for i in reversed(range(n)))); mi.append(0)
    for i in range(n): k = (i + 1) % n; ff += [(o+i, o+k, o+n+k, o+n+i), (o+n+i, o+n+k, o+2*n+k, o+2*n+i)]; mi += [1, 2]
me = bpy.data.meshes.new('scatola'); me.from_pydata(vv, [], ff); [me.materials.append(mat(a)) for a in ('disegno', 'ferro', 'noce')] if not COL.update({'disegno': (1, 1, 1)}) else 0
lay = me.uv_layers.new(name='UVMap')
for i, p in enumerate(me.polygons):
    p.material_index = mi[i]
    for l in p.loop_indices: c = me.vertices[me.loops[l].vertex_index].co; lay.data[l].uv = (c.x / S / W + .5, c.y / S / H + .5)
bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
for f in bm.faces:
    if f.material_index == 0 and f.normal.z < 0: f.normal_flip()
bm.to_mesh(me); ob = bpy.data.objects.new('scatola', me); bpy.context.scene.collection.objects.link(ob); esporta('scatola')

# ------------------------------------------------------------ forti: camminamento, parapetto merlato, bastioni, cannoni
def lungo(p, passo):
    for (x0, y0), (x1, y1) in zip(p, p[1:]):
        L = math.hypot(x1 - x0, y1 - y0); n = max(1, round(L / passo))
        for i in range(n): yield x0 + (x1 - x0) * (i + .5) / n, y0 + (y1 - y0) * (i + .5) / n, math.atan2(-(y1 - y0), x1 - x0), L / n
from mathutils import Matrix
nuovo(); p = Pezzo('forti')
def cannone(x, y, a, h):
    c = Vector(P(x, y, h)); d = Vector((math.cos(a), math.sin(a), 0)); n = Vector((-d.y, d.x, 0))
    p.tubo(c - d * .08 + Vector((0, 0, .045)), c + d * .12 + Vector((0, 0, .06)), .026, .018, 'ferro2', 7); p.box(c + Vector((0, 0, .018)), (.12, .07, .035), 'palo', Matrix.Rotation(a, 3, 'Z'))
for linea, w, q, bast in MURA:
    for (x0, y0), (x1, y1) in zip(linea, linea[1:]):
        L = math.hypot(x1 - x0, y1 - y0); a = math.atan2(-(y1 - y0), x1 - x0); R = Matrix.Rotation(a, 3, 'Z'); cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        p.box(P(cx, cy, q / 2 - .06), ((L + w * .5) * S, w * S, q + .12), 'pietra', R); p.box(P(cx, cy, q + .008), ((L + w * .5) * S, w * .93 * S, .016), 'pietra2', R)
        p.box(P(cx, cy, q - .045), ((L + w * .6) * S, (w + 1.6) * S, .022), 'mattone', R)
    if w > 9:
        for x, y, a, l in lungo(linea, 7.5):
            for s_ in (-1, 1):
                nxx, nyy = -math.sin(a) * s_, -math.cos(a) * s_
                p.box(P(x + nxx * (w / 2 - 1.6), y + nyy * (w / 2 - 1.6), q + .035), (l * S * .56, 2.6 * S, .07), 'pietra', Matrix.Rotation(a, 3, 'Z'))
    for x, y, r in bast:
        b = Vector(P(x, y, 0)); p.tubo(b + Vector((0, 0, -.08)), b + Vector((0, 0, q + .03)), r * S * 1.12, r * S, 'pietra', 16); p.tubo(b + Vector((0, 0, q + .025)), b + Vector((0, 0, q + .045)), r * S * .95, r * S * .95, 'pietra2', 16)
        p.tubo(b + Vector((0, 0, q - .04)), b + Vector((0, 0, q - .015)), r * S * 1.05, r * S * 1.05, 'mattone', 16)
        n = max(7, int(r * .62)); 
        for i in range(n):
            a = 2 * math.pi * i / n; p.box(b + Vector((math.cos(a) * (r - 1.6) * S, math.sin(a) * (r - 1.6) * S, q + .07)), (2.8 * S, 2 * math.pi * r * S / n * .55, .075), 'pietra', Matrix.Rotation(a, 3, 'Z'))
        if r > 15:
            v = Vector((b.x + .3, b.y + 0, 0)); a0 = math.atan2(b.y - 0, b.x - 0)
            for da in (-.7, 0, .7): cannone(x + math.cos(a0 + da) * r * .52, y - math.sin(a0 + da) * r * .52, a0 + da, q + .045)
p.oggetto(); esporta('forti')

# ------------------------------------------------------------ moli di legno
nuovo(); p = Pezzo('moli'); random.seed(3)
for linea, w, q in MOLI:
    for x, y, a, l in lungo(linea, 3.4):
        R = Matrix.Rotation(a + random.uniform(-.03, .03), 3, 'Z'); p.box(P(x, y, q + random.uniform(-.004, .004)), (l * S * .86, w * S * random.uniform(.95, 1.05), .018), random.choice(['asse', 'asse', 'asse2']), R)
    for (x0, y0), (x1, y1) in zip(linea, linea[1:]):
        L = math.hypot(x1 - x0, y1 - y0); a = math.atan2(-(y1 - y0), x1 - x0); R = Matrix.Rotation(a, 3, 'Z')
        for s_ in (-.4, .4): p.box(P((x0 + x1) / 2 - math.sin(a) * w * s_, (y0 + y1) / 2 - math.cos(a) * w * s_, q - .022), (L * S, .022, .026), 'palo', R)
    for x, y, a, l in lungo(linea, 15):
        for s_ in (-.5, .5): c = Vector(P(x - math.sin(a) * w * s_, y - math.cos(a) * w * s_, 0)); p.tubo(c + Vector((0, 0, -.12)), c + Vector((0, 0, q + random.uniform(.03, .07))), .018, .015, 'palo', 6)
c = Vector(P(856, 1068, 0)); p.tubo(c + Vector((0, 0, .125)), c + Vector((0, 0, .16)), .19, .19, 'asse', 8); [p.tubo(c + Vector((math.cos(a) * .16, math.sin(a) * .16, -.1)), c + Vector((math.cos(a) * .16, math.sin(a) * .16, .22)), .016, .014, 'palo', 5) for a in [i * math.pi / 4 for i in range(8)]]
p.oggetto(); esporta('moli')

# ------------------------------------------------------------ teschio di roccia dei covi (raggio 1, sdraiato verso chi guarda)
from skimage import measure
N = 72; g = np.linspace(-1.35, 1.35, N); X, Y, Z = np.meshgrid(g, g, g, indexing='ij')
def ell(c, r): return (np.sqrt(((X - c[0]) / r[0])**2 + ((Y - c[1]) / r[1])**2 + ((Z - c[2]) / r[2])**2) - 1) * min(r)
def unione(a, b, k=.12): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def meno(a, b, k=.06): h = np.clip(.5 - .5 * (a + b) / k, 0, 1); return a * (1 - h) - b * h + k * h * (1 - h)
# faccia verso -Y e in su: testa come una collina, mento nella sabbia
s_ = ell((0, .22, .18), (.80, .78, .82)); s_ = unione(s_, ell((0, -.42, .02), (.52, .42, .44)), .22)
for q in (-1, 1): s_ = unione(s_, ell((q * .50, -.40, .16), (.26, .24, .17)), .12); s_ = unione(s_, ell((q * .30, -.46, .60), (.30, .16, .10)), .10)
for q in (-1, 1): s_ = meno(s_, ell((q * .29, -.66, .38), (.215, .34, .185)), .05)
s_ = meno(s_, ell((0, -.86, .10), (.095, .22, .15)), .04)
for i in range(-2, 3): s_ = meno(s_, ell((i * .135, -.86 + abs(i) * .03, -.17), (.018, .12, .13)), .02)
s_ += .030 * np.sin(X * 9 + np.sin(Z * 7) * 1.4) * np.sin(Y * 8 + Z * 5) + .016 * np.sin(Z * 26 + X * 6 + np.sin(Y * 9) * 2)
s_ = np.maximum(s_, -(Z + .42)); s_[0], s_[-1], s_[:, 0], s_[:, -1], s_[:, :, 0], s_[:, :, -1] = [1] * 6
v, f, _, _ = measure.marching_cubes(s_, 0); v = v / (N - 1) * 2.7 - 1.35
nuovo(); p = Pezzo('teschio'); p.agg([tuple(a) for a in v], [tuple(int(k) for k in reversed(a)) for a in f], 'teschio', True)
ob = p.oggetto(); bpy.context.view_layer.objects.active = ob; mo = ob.modifiers.new('d', 'DECIMATE'); mo.ratio = 2600 / len(f); bpy.ops.object.modifier_apply(modifier='d')
bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
ob.data.materials.append(mat('ombra')); 
for fa in bm.faces:
    c = fa.calc_center_median()
    if any(((c.x - q * .29) / .20)**2 + ((c.y + .60) / .33)**2 + ((c.z - .38) / .17)**2 < 1.05 for q in (-1, 1)) or (abs(c.x) < .085 and c.y > -.84 and c.y < -.6 and abs(c.z - .10) < .13): fa.material_index = 1
bm.to_mesh(ob.data); liscia(ob, 50)
q = Pezzo('occhi'); [q.sfera((k * .29, -.50, .37), .105, 'occhio', 8) for k in (-1, 1)]; q.oggetto(); esporta('teschio')

# ------------------------------------------------------------ capanna di paglia, giungla
nuovo(); p = Pezzo('capanna'); p.tubo((0, 0, -.05), (0, 0, .30), .36, .36, 'asse2', 12); p.box((0, -.355, .14), (.17, .03, .26), 'scuro')
for r0, r1, a, b, m in ((.54, .33, .24, .47, 'paglia2'), (.40, .17, .41, .64, 'paglia'), (.22, .015, .58, .82, 'paglia')):
    n = 14; vv = [(math.cos(2*math.pi*i/n) * r0 * (1 + .05 * (-1)**i), math.sin(2*math.pi*i/n) * r0 * (1 + .05 * (-1)**i), a - .02 * (i % 2)) for i in range(n)] + [(math.cos(2*math.pi*i/n) * r1, math.sin(2*math.pi*i/n) * r1, b) for i in range(n)]
    p.agg(vv, [(i, (i+1) % n, n + (i+1) % n, n + i) for i in range(n)] + [tuple(reversed(range(n))), tuple(range(n, 2*n))], m)
p.oggetto(); esporta('capanna')
for nome, sd, palle in (('chioma_a', 1, [(0, 0, .42, .5), (.36, .12, .30, .34), (-.30, .24, .28, .36), (.02, -.36, .26, .34)]), ('chioma_b', 5, [(0, 0, .55, .42), (.26, -.2, .34, .36), (-.28, -.06, .32, .38), (.06, .32, .30, .34)])):
    nuovo(); bm = bmesh.new(); random.seed(sd)
    for x, y, h, r in palle:
        b2 = bmesh.new(); bmesh.ops.create_icosphere(b2, subdivisions=1, radius=r)
        for v_ in b2.verts: v_.co *= random.uniform(.84, 1.14); v_.co.z *= .82; v_.co += Vector((x, y, h))
        m2 = bpy.data.meshes.new('x'); b2.to_mesh(m2); bm.from_mesh(m2)
    me = bpy.data.meshes.new(nome); bm.to_mesh(me); [me.materials.append(mat(a)) for a in ('giungla', 'giungla2')]
    for f_ in me.polygons: f_.material_index = 1 if f_.normal.z > .45 and random.random() < .8 else 0
    ob = bpy.data.objects.new(nome, me); bpy.context.scene.collection.objects.link(ob); esporta(nome)

# ------------------------------------------------------------ cartelli col prezzo dei porti: il disco viene dal disegno
orig = cv2.imread('/tmp/tabellone_orig.jpg'); k = orig.shape[1] / W
for n, (cx, cy) in {'3': (927, 1048), '5': (312, 623), '7': (1238, 148)}.items():
    nuovo(); p = Pezzo('cartello' + n)
    p.tubo((0, 0, -.12), (0, 0, .56), .030, .026, 'ferro2', 7)
    u_ = Vector((0, -math.sin(.75), math.cos(.75))); nn = Vector((0, -math.cos(.75), 0)) + Vector((0, 0, math.sin(.75))); c = Vector((0, -.01, .74))
    p.tubo(c - nn * .02, c + nn * .022, .33, .33, 'ferro2', 24); p.oggetto()
    im = orig[int((cy - 18) * k):int((cy + 18) * k), int((cx - 18) * k):int((cx + 18) * k)]; im = cv2.resize(im, (256, 256), interpolation=cv2.INTER_CUBIC); cv2.imwrite('/tmp/c%s.png' % n, im)
    m = bpy.data.materials.new('disco'); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value = .6
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load('/tmp/c%s.png' % n); nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    a = [2 * math.pi * i / 24 for i in range(24)]; me = bpy.data.meshes.new('disco'); me.from_pydata([tuple(c + nn * .0235 + (Vector((1, 0, 0)) * math.cos(q) + u_.cross(Vector((1,0,0))).cross(Vector((1,0,0))) * -0 + Vector((0, math.sin(.75), math.cos(.75))) * math.sin(q)) * .303) for q in a], [], [tuple(range(24))])
    lay = me.uv_layers.new(name='UVMap'); [setattr(lay.data[l.index], 'uv', (.5 + .5 * math.cos(a[l.vertex_index]), .5 + .5 * math.sin(a[l.vertex_index]))) for l in me.loops]; me.materials.append(m)
    ob = bpy.data.objects.new('disco', me); bpy.context.scene.collection.objects.link(ob); esporta('cartello' + n)

# ------------------------------------------------------------ kit KayKit (CC0): una mesh sola, alleggerita, senza texture dentro (kit.png a parte)
KIT = os.environ.get('KIT', '/home/claude/kit/kk/addons/kaykit_medieval_hexagon_pack/Assets/gltf/')
for nome, f, tri in (('casa_a', 'buildings/red/building_home_A_red', 420), ('casa_b', 'buildings/red/building_home_B_red', 520), ('casa_ga', 'buildings/yellow/building_home_A_yellow', 420), ('casa_gb', 'buildings/yellow/building_home_B_yellow', 520), ('chiesa', 'buildings/red/building_church_red', 1000),
        ('taverna', 'buildings/red/building_tavern_red', 1100), ('mercato', 'buildings/yellow/building_market_yellow', 1300), ('pozzo', 'buildings/yellow/building_well_yellow', 420), ('roccia_a', 'decoration/nature/rock_single_C', 99), ('roccia_b', 'decoration/nature/rock_single_E', 99), ('barile2', 'decoration/props/barrel', 120), ('cassa', 'decoration/props/crate_A_big', 90)):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=KIT + f + '.gltf')
    ms = [o for o in bpy.data.objects if o.type == 'MESH']
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    if len(ms) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); n = sum(len(q.vertices) - 2 for q in ob.data.polygons)
    if n > tri: mo = ob.modifiers.new('d', 'DECIMATE'); mo.ratio = tri / n; bpy.ops.object.modifier_apply(modifier='d')
    tx = [i for i in bpy.data.images if i.size[0] > 1]
    if nome == 'casa_a': tx[0].scale(512, 512); tx[0].filepath_raw = os.path.join(OUT, 'kit.png'); tx[0].file_format = 'PNG'; tx[0].save()
    ob.data.materials.clear(); m = bpy.data.materials.new('kit'); ob.data.materials.append(m); ob.name = nome; esporta(nome)
