class_name Mondo3D
extends SubViewportContainer
## Il tabellone in 3D: isole in rilievo, mare in movimento, galeoni, forzieri sui covi, dadi sulla scatola di navigazione.
## Telecamera: trascinare sposta, rotella o pizzico avvicina, tasto destro o due dita ruotano e inclinano.
## Le navi non seguono mai la telecamera: stanno ferme sul mare con la loro rotta.

signal opzione_toccata(i: int)
signal nave_toccata(p: int)
signal casella_sopra(c: int)

const K := 0.005
const ALT := 2.0               # metri per unità di rilievo (ZMAX in tools/isole.py)
const TETTO := 0.525           # altezza della scatola di navigazione
const ROSA := 0.275            # altezza della rosa dei venti
const SCALA_NAVE := 0.60
## Punti di passaggio per non attraversare la terra fra due caselle vicine
const VIE := {"5-6": [], "6-7": [[4225, 2345]], "6-9": [[4640, 2420]], "19-20": [[1960, 2690]], "19-22": [[1730, 3060]], "21-28": [[760, 2330], [600, 2160]],
	"32-33": [[600, 990]], "32-35": [[190, 760]], "35-36": [[190, 260]], "38-39": [[1130, 400]], "34-41": [[1800, 620]], "44-45": [[2790, 330]], "45-46": [[3190, 185]], "49-0": [[4610, 640]]}

var m: Motore
var vp: SubViewport
var radice: Node3D
var cam: Camera3D
var sole: DirectionalLight3D
var env: Environment
var mat_tav: ShaderMaterial
var rilievo: Image
var mat_suolo: ShaderMaterial
var bersaglio := Vector3.ZERO
var dist := 26.0
var yaw := 0.0
var pitch := deg_to_rad(55)
var vel := 1.0
var navi := []                 # [{nodo, culla, modello, scia, c, muove, yaw}]
var forzieri := {}
var dadi := []
var dado_l: MeshInstance3D
var mazzo: MeshInstance3D
var evid := []                 # [{c, i, testo, col, nodo}]
var anello: MeshInstance3D
var attivo := -1
var gira_menu := false
var margini := Vector4(280, 60, 280, 250)   # sinistra, alto, destra, basso occupati dall'interfaccia
var tocco := ToccoMappa.new()
var _premuto := Vector2.ZERO
var _mosso := false
var _tasto := 0
var _t := 0.0
var _notte := 0.0
var _mare_y := 0.0
var _gabbiani := []
var _sfera: Texture2D
var _mat_punta: StandardMaterial3D
var _sopra := -1
var replay := {}
var replay_t := 0.0
var replay_vel := 1.0

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	add_child(vp)
	radice = Node3D.new()
	vp.add_child(radice)
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	_sfera = gt
	_ambiente()
	_tavola()
	_arredi()
	cam = Camera3D.new()
	cam.fov = 38
	cam.near = 0.2
	cam.far = 220
	radice.add_child(cam)
	resized.connect(func(): if not _mosso_cam: vista_iniziale())
	vista_iniziale()

# ============================================================== coordinate

func a3d(p: Vector2, h := 0.0) -> Vector3:
	return Vector3((p.x - Dati.W * 0.5) * K, h, (p.y - Dati.H * 0.5) * K)

func a2d(v: Vector3) -> Vector2:
	return Vector2(v.x / K + Dati.W * 0.5, v.z / K + Dati.H * 0.5)

func quota(p: Vector2) -> float:
	var x := clampi(int(p.x / Dati.W * rilievo.get_width()), 0, rilievo.get_width() - 1)
	var y := clampi(int(p.y / Dati.H * rilievo.get_height()), 0, rilievo.get_height() - 1)
	return rilievo.get_pixel(x, y).r * ALT

# ============================================================== scena

func _ambiente() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.032, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.92, 0.88)
	env.ambient_light_energy = 0.40
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.055, 0.032, 0.02)
	env.fog_density = 0.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 34.0
	env.fog_depth_end = 85.0
	env.fog_density = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	radice.add_child(we)
	sole = DirectionalLight3D.new()
	sole.light_color = Color(1.0, 0.95, 0.86)
	sole.light_energy = 0.40
	sole.rotation_degrees = Vector3(-50, -38, 0)
	sole.shadow_enabled = true
	sole.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sole.directional_shadow_max_distance = 48.0
	sole.shadow_opacity = 0.75
	radice.add_child(sole)

func _mat(col: Color, ruv := 0.8, met := 0.0) -> StandardMaterial3D:
	var x := StandardMaterial3D.new()
	x.albedo_color = col
	x.roughness = ruv
	x.metallic = met
	return x

func _mesh(me: Mesh, mt: Material, pos: Vector3, ombra := true) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = me
	n.material_override = mt
	n.position = pos
	if not ombra:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	radice.add_child(n)
	return n

func _tavola() -> void:
	rilievo = (load("res://assets/img/rilievo.png") as Texture2D).get_image()
	if rilievo.is_compressed():
		rilievo.decompress()
	rilievo.convert(Image.FORMAT_RGBA8)
	var nx := 150
	var ny := 106
	var V := PackedVector3Array()
	var U := PackedVector2Array()
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	V.resize((nx + 1) * (ny + 1))
	U.resize(V.size())
	N.resize(V.size())
	var rw := rilievo.get_width()
	var rh := rilievo.get_height()
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var mare := rilievo.get_pixel(clampi(int(u * rw), 0, rw - 1), clampi(int(v * rh), 0, rh - 1)).g
			var h := 0.05 if mini(i, nx - i) < 3 or mini(j, ny - j) < 3 else -0.14 * smoothstep(0.35, 0.0, mare)
			V[j * (nx + 1) + i] = a3d(Vector2(u * Dati.W, v * Dati.H), h)
			U[j * (nx + 1) + i] = Vector2(u, v)
	for j in ny + 1:
		for i in nx + 1:
			var a := V[j * (nx + 1) + maxi(i - 1, 0)]
			var b := V[j * (nx + 1) + mini(i + 1, nx)]
			var c := V[maxi(j - 1, 0) * (nx + 1) + i]
			var d := V[mini(j + 1, ny) * (nx + 1) + i]
			# rilievo addolcito nelle normali: il disegno ha già le sue ombre
			N[j * (nx + 1) + i] = Vector3(-(b.y - a.y) / (b.x - a.x) * 0.6, 1.0, -(d.y - c.y) / (d.z - c.z) * 0.6).normalized()
	for j in ny:
		for i in nx:
			var k := j * (nx + 1) + i
			I.append_array([k, k + 1, k + nx + 1, k + 1, k + nx + 2, k + nx + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_INDEX] = I
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mat_tav = ShaderMaterial.new()
	mat_tav.shader = load("res://assets/tavola.gdshader")
	mat_tav.set_shader_parameter("tab", Tema.img("tabellone"))
	mat_tav.set_shader_parameter("ril", Tema.img("rilievo"))
	_mesh(me, mat_tav, Vector3.ZERO)
	_isole()
	# bordo di legno e piano del tavolo
	var bw := Dati.W * K
	var bh := Dati.H * K
	var legno := _mat(Color(0.30, 0.16, 0.07), 0.7)
	for q in [[Vector3(bw + 0.7, 0.55, 0.35), Vector3(0, -0.14, bh * 0.5 + 0.17)], [Vector3(bw + 0.7, 0.55, 0.35), Vector3(0, -0.14, -bh * 0.5 - 0.17)],
			[Vector3(0.35, 0.55, bh), Vector3(bw * 0.5 + 0.17, -0.14, 0)], [Vector3(0.35, 0.55, bh), Vector3(-bw * 0.5 - 0.17, -0.14, 0)]]:
		var b := BoxMesh.new()
		b.size = q[0]
		_mesh(b, legno, q[1])
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var b := BoxMesh.new()
			b.size = Vector3(1.0, 0.62, 1.0)
			_mesh(b, _mat(Color(0.28, 0.28, 0.30), 0.45, 0.6), Vector3(sx * (bw * 0.5 + 0.02), -0.12, sz * (bh * 0.5 + 0.02)))
			var ch := SphereMesh.new()
			ch.radius = 0.16
			ch.height = 0.22
			_mesh(ch, _mat(Color(0.75, 0.56, 0.22), 0.35, 0.7), Vector3(sx * (bw * 0.5 + 0.1), 0.2, sz * (bh * 0.5 + 0.1)))
	var pm := PlaneMesh.new()
	pm.size = Vector2(150, 150)
	var mp := _mat(Color(0.80, 0.78, 0.76), 0.75)
	mp.albedo_texture = load("res://assets/img/assi.jpg")
	mp.uv1_scale = Vector3(11, 11, 1)
	_mesh(pm, mp, Vector3(0, -0.41, 0), false)

## Le isole modellate: terreno, scatola, forti, moli e tutto quello che ci sta sopra (assets/isole.json, da tools/isole.py).
func _isole() -> void:
	mat_suolo = ShaderMaterial.new()
	mat_suolo.shader = load("res://assets/suolo.gdshader")
	mat_suolo.set_shader_parameter("suolo", Tema.img("suolo"))
	var te := _modello("terreno")
	_vesti(te, mat_suolo)
	radice.add_child(te)
	var sc := _modello("scatola")
	var disegno := _mat(Color(0.92, 0.92, 0.92), 0.6)
	disegno.albedo_texture = Tema.img("tabellone")
	_prima_istanza(sc).set_surface_override_material(0, disegno)
	radice.add_child(sc)
	for n in ["forti", "moli"]:
		radice.add_child(_modello(n))
	var kit := _mat(Color(0.76, 0.69, 0.60), 0.9)
	kit.albedo_texture = load("res://assets/3d/kit.png")
	var scoglio := _mat(Color(0.40, 0.29, 0.17), 0.95)
	var cose: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/isole.json"))
	for tipo: String in cose:
		var tmp := _modello(tipo)
		var del_kit := not (tipo in ["teschio", "capanna", "chioma_a", "chioma_b", "palma"] or tipo.begins_with("cartello"))
		for x in tmp.find_children("*", "MeshInstance3D", true, false):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = x.mesh
			mm.instance_count = cose[tipo].size()
			for i in cose[tipo].size():
				var q: Array = cose[tipo][i]
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q[3]).scaled(Vector3.ONE * float(q[4])), a3d(Vector2(q[0], q[1]), q[2])))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			if del_kit:
				mi.material_override = scoglio if tipo.begins_with("roccia") else kit
			if tipo in ["roccia_a", "roccia_b", "cassa", "barile2"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif tipo in ["chioma_a", "chioma_b", "palma"] or del_kit:
				_verde.append(mi)
			radice.add_child(mi)
		tmp.free()

## Se il dispositivo fatica (sotto i 28 fotogrammi al secondo per qualche secondo) si alleggerisce da solo:
## prima le ombre di piante e case, poi tutte le ombre, infine un 3D un po' meno definito.
var _verde := []
var _leggero := 0
var _t_fps := 0.0
var _n_fps := 0
func _controlla_fluidita(d: float) -> void:
	if d > 0.4 or _leggero >= 3:      # scheda nascosta o caricamento: non conta
		return
	_t_fps += d
	_n_fps += 1
	if _t_fps < 4.0:
		return
	if _n_fps / _t_fps < 28.0:
		_leggero += 1
		match _leggero:
			1:
				for x in _verde:
					x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			2: sole.shadow_enabled = false
			3: cam.get_viewport().scaling_3d_scale = 0.7
	_t_fps = 0.0
	_n_fps = 0

func _prima_istanza(n: Node) -> MeshInstance3D:
	return n.find_children("*", "MeshInstance3D", true, false)[0]

func _vesti(n: Node, mt: Material) -> void:
	for x in n.find_children("*", "MeshInstance3D", true, false):
		x.material_override = mt

func _modello(n: String) -> Node3D:
	return (load("res://assets/3d/%s.glb" % n) as PackedScene).instantiate()

func _prima_mesh(n: Node) -> Mesh:
	if n is MeshInstance3D:
		return n.mesh
	for c in n.get_children():
		var x := _prima_mesh(c)
		if x:
			return x
	return null

func _arredi() -> void:
	# la banca, dietro al tabellone: dobloni, provviste, polvere
	var rr := RandomNumberGenerator.new()
	rr.seed = 9
	var z := -Dati.H * K * 0.5 - 1.7
	for q in [["moneta", -5.0, 46, 0.55], ["cibo", 0.0, 13, 0.75], ["barile", 5.0, 10, 0.95]]:
		for i in q[2]:
			var n := _modello(q[0])
			var liv := 0 if q[0] != "moneta" else (0 if i < 26 else (1 if i < 40 else 2))
			var r: float = (1.25 - liv * 0.42) * (sqrt(rr.randf()) if q[0] == "moneta" else sqrt((i + 0.5) / q[2]))
			var a: float = rr.randf() * TAU if q[0] == "moneta" else i * 2.4
			n.scale = Vector3.ONE * q[3]
			var alto: float = {"moneta": 0.11, "cibo": 0.40, "barile": 0.72}[q[0]]
			n.position = Vector3(q[1] + cos(a) * r * 1.4, -0.41 + alto * (0.55 + liv * 0.95), z + sin(a) * r * 0.55)
			n.rotation = Vector3(rr.randfn(0, 0.12), rr.randf() * TAU, rr.randfn(0, 0.12))
			radice.add_child(n)
	# dadi
	for i in 2:
		var d := MeshInstance3D.new()
		d.mesh = _mesh_dado(0)
		d.material_override = _mat_dadi()
		radice.add_child(d)
		dadi.append(d)
	dado_l = MeshInstance3D.new()
	dado_l.mesh = _mesh_dado(1)
	dado_l.material_override = _mat_dadi()
	radice.add_child(dado_l)
	_posa(dadi[0], 1, _posto_dado(0), 0.75)
	_posa(dadi[1], 1, _posto_dado(1), 0.75)
	_posa(dado_l, 5, _posto_lotta(), 0.2)
	# mazzo dei Tesori nella scatola
	mazzo = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.75, 0.3, 2.45)
	mazzo.mesh = bm
	mazzo.material_override = _mat(Color(0.86, 0.80, 0.68))
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.72, 2.41)
	var su := MeshInstance3D.new()
	su.mesh = pm
	var ms := _mat(Color(0.92, 0.92, 0.92))
	ms.albedo_texture = Tema.img("tesoro_dorso")
	su.material_override = ms
	su.position.y = 0.152
	mazzo.add_child(su)
	var pz := Vector2(3110, 1800)
	mazzo.position = a3d(pz, TETTO + 0.15)
	mazzo.rotation.y = -0.19
	radice.add_child(mazzo)
	# gabbiani
	for i in 4:
		var g := _modello("gabbiano")
		g.scale = Vector3.ONE * 0.75
		radice.add_child(g)
		_gabbiani.append({"n": g, "c": a3d(Vector2(rr.randf_range(900, 4000), rr.randf_range(700, 2900))), "r": rr.randf_range(2.5, 6.0), "f": rr.randf() * TAU, "v": rr.randf_range(0.16, 0.26) * (1 if i % 2 == 0 else -1),
			"h": rr.randf_range(2.4, 3.6), "s": g.find_child("ala_s", true, false), "d": g.find_child("ala_d", true, false)})
	# anello sotto la nave di turno
	anello = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 0.95
	tm.ring_segments = 8
	anello.mesh = tm
	var ma := _mat(Color(1.0, 0.82, 0.3))
	ma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	anello.material_override = ma
	anello.scale = Vector3(1, 0.25, 1)
	anello.visible = false
	anello.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	radice.add_child(anello)

# ============================================================== dadi

const _FACCE := [[Vector3(0, 1, 0), Vector3(0, 0, -1)], [Vector3(0, 0, 1), Vector3(0, 1, 0)], [Vector3(1, 0, 0), Vector3(0, 1, 0)],
	[Vector3(-1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(0, -1, 0), Vector3(0, 0, 1)]]
const LATO := 0.62

var _md: StandardMaterial3D
func _mat_dadi() -> StandardMaterial3D:
	if _md == null:
		_md = _mat(Color(0.93, 0.93, 0.93), 0.55)
		_md.albedo_texture = Tema.img("dadi")
	return _md

func _base_faccia(i: int) -> Basis:
	var n: Vector3 = _FACCE[i][0]
	var z: Vector3 = -_FACCE[i][1]
	return Basis(n.cross(z), n, z)

func _mesh_dado(riga: int) -> ArrayMesh:
	var st_ := SurfaceTool.new()
	st_.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := LATO * 0.5
	for i in 6:
		var b := _base_faccia(i)
		var u0 := i / 6.0
		var v0 := riga * 0.5
		var q := []
		for p in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			q.append([b.y * h + b.x * h * p[0] + b.z * h * p[1], Vector2(u0 + (p[0] + 1) / 12.0, v0 + (p[1] + 1) * 0.25)])
		for k in [0, 1, 2, 0, 2, 3]:
			st_.set_normal(b.y)
			st_.set_uv(q[k][1])
			st_.add_vertex(q[k][0])
	return st_.commit()

func _posto_dado(i: int) -> Vector3:
	return a3d(Vector2(1916, 1622) if i == 0 else Vector2(2186, 1678), TETTO + LATO * 0.5)

func _posto_lotta() -> Vector3:
	return a3d(Vector2(3465, 1100), ROSA + LATO * 0.5)

func _orient(faccia: int, giro: float) -> Quaternion:
	return (Basis(Vector3.UP, giro) * _base_faccia(faccia).inverse()).get_rotation_quaternion()

func _posa(d: MeshInstance3D, faccia: int, pos: Vector3, giro: float) -> void:
	d.position = pos
	d.quaternion = _orient(faccia, giro)

func _lancia(d: MeshInstance3D, faccia: int, dest: Vector3, giro: float, da: Vector3) -> void:
	var q1 := _orient(faccia, giro)
	var asse := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()
	var giri := randf_range(2.2, 3.4) * TAU
	var tw := create_tween()
	tw.tween_method(func(u: float):
		var e := 1.0 - pow(1.0 - u, 2.2)
		var p := da.lerp(dest, e)
		p.y += absf(sin(u * PI * 2.4)) * 1.5 * pow(1.0 - u, 1.4)
		d.position = p
		d.quaternion = Quaternion(asse, giri * pow(1.0 - u, 1.7)) * q1, 0.0, 1.0, 1.0 / vel)
	await tw.finished

## Il Capitano tira i due dadi Azione davanti alla scatola di navigazione.
func tira_dadi(v: Array) -> void:
	var c := a3d(Vector2(2020, 2130), TETTO + LATO * 0.5)
	_lancia(dadi[1], int(v[1]) - 1, _posto_dado(1), 0.62, c + Vector3(1.6, 3.0, 5.0))
	await _lancia(dadi[0], int(v[0]) - 1, _posto_dado(0), 0.62, c + Vector3(-1.0, 3.0, 5.0))

func metti_dadi(mn: Array, dadi_v: Array) -> void:
	if mn[0] != dadi_v[0]:
		var tw := create_tween().set_parallel()
		for i in 2:
			var d: MeshInstance3D = dadi[i]
			var a := d.position
			var b := _posto_dado(1 - i)
			tw.tween_method(func(u: float):
				d.position = a.lerp(b, smoothstep(0.0, 1.0, u)) + Vector3(0, sin(u * PI) * (1.2 if i == 0 else 0.5), 0), 0.0, 1.0, 0.5 / vel)
		await tw.finished
		dadi.reverse()
	for i in 2:
		_posa(dadi[i], int(mn[i]) - 1, _posto_dado(i), 0.62)

func dado_lotta(f: int) -> void:
	var i: int = Dati.FACCE.find(f)
	var p := _posto_lotta()
	await _lancia(dado_l, i, p, 0.0, p + Vector3(1.5, 2.5, 4.0))

# ============================================================== navi

func prepara(mot: Motore) -> void:
	m = mot
	for n in navi:
		n.nodo.queue_free()
	navi = []
	for i in m.st.gi.size():
		navi.append(_crea_nave(m.st.gi[i]))
	sincronizza(true)

func _crea_nave(p: Dictionary) -> Dictionary:
	var nodo := Node3D.new()
	var culla := Node3D.new()
	nodo.add_child(culla)
	var mo := _modello("galeone")
	mo.scale = Vector3.ONE * SCALA_NAVE
	mo.position.y = 0.03
	culla.add_child(mo)
	_colora(mo, Tema.colore(p.pir), p.fantasma)
	var scia := CPUParticles3D.new()
	scia.mesh = QuadMesh.new()
	(scia.mesh as QuadMesh).size = Vector2(0.34, 0.34)
	(scia.mesh as QuadMesh).orientation = PlaneMesh.FACE_Y
	var ms := StandardMaterial3D.new()
	ms.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ms.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ms.albedo_texture = _sfera
	ms.vertex_color_use_as_albedo = true
	scia.material_override = ms
	scia.amount = 46
	scia.lifetime = 1.5
	scia.local_coords = false
	scia.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	scia.emission_box_extents = Vector3(0.10, 0.0, 0.05)
	scia.direction = Vector3(0, 0, 1)
	scia.spread = 40
	scia.gravity = Vector3.ZERO
	scia.initial_velocity_min = 0.05
	scia.initial_velocity_max = 0.22
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.5))
	cu.add_point(Vector2(1, 1.7))
	scia.scale_amount_curve = cu
	var gr := Gradient.new()
	gr.set_color(0, Color(0.95, 1, 1, 0.55))
	gr.set_color(1, Color(0.9, 1, 1, 0.0))
	scia.color_ramp = gr
	scia.position = Vector3(0, 0.035, 0.58)
	scia.emitting = false
	nodo.add_child(scia)
	# base colorata, per riconoscere le navi anche da lontano
	var base := MeshInstance3D.new()
	var tb := TorusMesh.new()
	tb.inner_radius = 0.62
	tb.outer_radius = 0.72
	tb.rings = 36
	tb.ring_segments = 6
	base.mesh = tb
	var mb := _mat(Color(0.5, 1.0, 0.85) if p.fantasma else Tema.colore(p.pir).lightened(0.12))
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	base.material_override = mb
	base.scale = Vector3(0.72, 0.15, 1.12)
	base.position.y = 0.03
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodo.add_child(base)
	radice.add_child(nodo)
	return {"nodo": nodo, "culla": culla, "scia": scia, "c": 0, "muove": false, "f": randf() * TAU, "yaw": 0.0, "arr": false}

func _colora(n: Node, col: Color, fant: bool) -> void:
	if n is MeshInstance3D:
		for i in n.mesh.get_surface_count():
			var b: Material = n.mesh.surface_get_material(i)
			if fant:
				var g := _mat(Color(0.62, 0.86, 0.80, 0.62), 0.9)
				if b.resource_name in ["legno", "legno2", "scuro", "ferro"]:
					g.albedo_color = Color(0.22, 0.36, 0.36, 0.86)
				g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				g.emission_enabled = true
				g.emission = Color(0.14, 0.42, 0.36)
				g.emission_energy_multiplier = 0.35
				g.cull_mode = BaseMaterial3D.CULL_DISABLED
				n.set_surface_override_material(i, g)
			elif b.resource_name == "colore":
				var c := _mat(col.lightened(0.08), 0.85)
				c.emission_enabled = true
				c.emission = col
				c.emission_energy_multiplier = 0.22
				c.cull_mode = BaseMaterial3D.CULL_DISABLED
				n.set_surface_override_material(i, c)
			elif b.resource_name == "vela":
				var c := _mat(Color(0.93, 0.88, 0.76).lerp(col.lightened(0.12), 0.58), 0.9)
				c.cull_mode = BaseMaterial3D.CULL_DISABLED
				n.set_surface_override_material(i, c)
			elif b.resource_name == "vetro":
				var v := _mat(Color(0.95, 0.65, 0.2), 0.4)
				v.emission_enabled = true
				v.emission = Color(1.0, 0.62, 0.18)
				v.emission_energy_multiplier = 0.55
				n.set_surface_override_material(i, v)
	for c in n.get_children():
		_colora(c, col, fant)

## Direzione di marcia in una casella.
func direzione(c: int) -> Vector2:
	var a := Dati.pos(c)
	var d := Vector2.ZERO
	for s in Dati.succ(c):
		d += (_punti(c, s)[1] - a).normalized()
	for s in Dati.prec(c):
		var l := _punti(s, c)
		d += (a - l[l.size() - 2]).normalized()
	return d.normalized() if d.length() > 0.01 else Vector2(0, 1)

func _yaw_di(d: Vector2) -> float:
	return atan2(-d.x, -d.y)

## Punti (pixel del tabellone) per andare da a a b, in un verso o nell'altro.
func _punti(a: int, b: int) -> Array:
	var l := [Dati.pos(a)]
	if VIE.has("%d-%d" % [a, b]):
		for p in VIE["%d-%d" % [a, b]]:
			l.append(Vector2(p[0], p[1]))
	elif VIE.has("%d-%d" % [b, a]):
		var r: Array = VIE["%d-%d" % [b, a]].duplicate()
		r.reverse()
		for p in r:
			l.append(Vector2(p[0], p[1]))
	l.append(Dati.pos(b))
	return l

## Posto di una nave nella casella, secondo quante ce ne sono.
func _posto(c: int, k: int, n: int) -> Vector3:
	var d := direzione(c)
	var lat := Vector2(-d.y, d.x)
	var p := Dati.pos(c)
	if n > 1:
		var righe := 1 if n <= 3 else 2
		var per := n if righe == 1 else int(ceil(n / 2.0))
		var r := k / per
		var in_riga := mini(per, n - r * per)
		p += lat * ((k % per) - (in_riga - 1) * 0.5) * 128.0
		if righe == 2:
			p += d * (0.5 - r) * 300.0
	return a3d(p)

func sincronizza(subito := false) -> void:
	if m == null:
		return
	for i in navi.size():
		navi[i].c = int(m.st.gi[i].c)
		navi[i].arr = m.st.gi[i].arr
	_disponi(subito)
	_metti_forzieri()

func _disponi(subito := false) -> void:
	var gruppi := {}
	for i in navi.size():
		if navi[i].muove:
			continue
		var c: int = navi[i].c
		if not gruppi.has(c):
			gruppi[c] = []
		gruppi[c].append(i)
	for c in gruppi:
		for k in gruppi[c].size():
			var n: Dictionary = navi[gruppi[c][k]]
			var p := _posto(c, k, gruppi[c].size())
			n.yaw = _yaw_di(direzione(c))
			if subito:
				n.nodo.position = p
				n.nodo.rotation.y = n.yaw
			elif n.nodo.position.distance_to(p) > 0.02:
				create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(n.nodo, "position", p, 0.45 / vel)

func _curva(via: Array, inizio: Vector3) -> Curve3D:
	var pt := [inizio]
	for i in range(1, via.size()):
		var l := _punti(via[i - 1], via[i])
		for j in range(1, l.size()):
			pt.append(a3d(l[j]))
	var cu := Curve3D.new()
	for i in pt.size():
		var t := Vector3.ZERO
		if i > 0 and i < pt.size() - 1:
			t = (pt[i + 1] - pt[i - 1]) / 6.0
			var lim: float = minf(pt[i].distance_to(pt[i - 1]), pt[i].distance_to(pt[i + 1])) * 0.4
			t = t.limit_length(lim)
		cu.add_point(pt[i], -t, t)
	return cu

func sposta(p: int, via: Array, motivo: String) -> void:
	var n: Dictionary = navi[p]
	n.muove = true
	n.c = int(via.back())
	_disponi()
	# arrivo già nel posto giusto se la casella è occupata
	var occ := []
	for i in navi.size():
		if i != p and navi[i].c == n.c and not navi[i].muove:
			occ.append(i)
	var cu := _curva(via, n.nodo.position)
	var fine := _posto(n.c, occ.size(), occ.size() + 1)
	cu.set_point_position(cu.point_count - 1, fine)
	var lung := cu.get_baked_length()
	var dur := clampf(0.42 * (via.size() - 1) + 0.45, 0.8, 3.4) / vel * (1.25 if motivo == "deriva" else 1.0)
	n.scia.emitting = true
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(u: float):
		var o := u * lung
		var q := cu.sample_baked(o, true)
		n.nodo.position = q
		var av := cu.sample_baked(minf(o + 0.25, lung), true) - cu.sample_baked(maxf(o - 0.25, 0.0), true)
		if av.length() > 0.05:
			var y := atan2(-av.x, -av.z)
			if motivo == "deriva":
				y += sin(u * 14.0) * 0.5
			n.nodo.rotation.y = lerp_angle(n.nodo.rotation.y, y, 0.16 * minf(vel, 3.0)), 0.0, 1.0, dur)
	await tw.finished
	n.scia.emitting = false
	n.muove = false
	_disponi()
	var gira := create_tween().set_trans(Tween.TRANS_SINE)
	var y1 := _yaw_di(direzione(n.c))
	var y0: float = n.nodo.rotation.y
	gira.tween_method(func(u: float): n.nodo.rotation.y = lerp_angle(y0, y1, u), 0.0, 1.0, 0.35 / vel)
	await gira.finished

# ============================================================== forzieri

func _metti_forzieri() -> void:
	for c in forzieri:
		forzieri[c].queue_free()
	forzieri = {}
	for c in m.st.covi:
		var n := _crea_forziere(int(c))
		forzieri[int(c)] = n
	mazzo.visible = m.st.mazzo_t.size() > 0
	mazzo.scale.y = maxf(0.15, m.st.mazzo_t.size() / 9.0)
	mazzo.position.y = TETTO + 0.15 * mazzo.scale.y

func _crea_forziere(c: int) -> Node3D:
	var q: Array = Dati.FORZIERI[c]
	var n := Node3D.new()
	n.position = a3d(Vector2(q[0], q[1]))
	var iso := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.40
	cm.height = 0.24
	iso.mesh = cm
	iso.material_override = _mat(Color(0.86, 0.72, 0.42), 0.95)
	n.add_child(iso)
	var f := _modello("forziere")
	f.scale = Vector3.ONE * 0.50
	f.position.y = 0.09
	f.rotation.y = 0.35 if c % 2 == 0 else -0.3
	f.name = "forziere"
	n.add_child(f)
	radice.add_child(n)
	return n

## Si apre il forziere e il Tesoro vola verso la nave.
func tesoro(p: int, c: int, t: String, coperto: bool) -> void:
	if not forzieri.has(c):
		return
	var n: Node3D = forzieri[c]
	forzieri.erase(c)
	var cop: Node3D = n.find_child("coperchio", true, false)
	var tw := create_tween()
	if cop:
		tw.tween_property(cop, "rotation:x", -1.9, 0.45 / vel).set_trans(Tween.TRANS_BACK)
	await tw.finished
	_sbuffo(n.position + Vector3(0, 0.35, 0), Color(1.0, 0.82, 0.3), 26, 1.3, 0.09, 0.8, false)
	var carta := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.72, 1.0)
	carta.mesh = pm
	var mc := _mat(Color(0.95, 0.95, 0.95))
	mc.albedo_texture = Tema.img("tesoro_dorso" if coperto else Dati.immagine_tesoro(t))
	mc.cull_mode = BaseMaterial3D.CULL_DISABLED
	carta.material_override = mc
	radice.add_child(carta)
	var a := n.position + Vector3(0, 0.3, 0)
	var alto := a + Vector3(0, 1.7, 0.9)
	carta.rotation.x = deg_to_rad(38)
	var t2 := create_tween()
	t2.tween_method(func(u: float): carta.position = a.lerp(alto, u); carta.scale = Vector3.ONE * lerpf(0.2, 1.9, u), 0.0, 1.0, 0.5 / vel).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t2.tween_interval(0.75 / vel)
	t2.tween_method(func(u: float): carta.position = alto.lerp(navi[p].nodo.position + Vector3(0, 0.4, 0), u); carta.scale = Vector3.ONE * lerpf(1.9, 0.15, u), 0.0, 1.0, 0.4 / vel)
	await t2.finished
	carta.queue_free()
	create_tween().tween_property(n, "scale", Vector3.ONE * 0.01, 0.3 / vel).finished.connect(n.queue_free)
	mazzo.scale.y = maxf(0.15, (mazzo.scale.y * 9.0 - 1.0) / 9.0)
	mazzo.position.y = TETTO + 0.15 * mazzo.scale.y

# ============================================================== effetti

func _sbuffo(pos: Vector3, col: Color, n: int, forza: float, gr: float, vita: float, fumo := true, dir := Vector3.UP, spread := 60.0) -> void:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * gr * 2.0
	p.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_texture = _sfera
	mt.vertex_color_use_as_albedo = true
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	p.material_override = mt
	p.amount = n
	p.lifetime = vita / vel
	p.one_shot = true
	p.explosiveness = 0.92
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = forza * 0.4 * vel
	p.initial_velocity_max = forza * vel
	p.gravity = Vector3(0, 0.25, 0) if fumo else Vector3(0, -3.0 * vel * vel, 0)
	p.damping_min = forza * (0.9 if fumo else 0.0)
	p.damping_max = forza * (1.4 if fumo else 0.0)
	var cu := Curve.new()
	cu.max_value = 3.0
	cu.add_point(Vector2(0, 0.6 if fumo else 1.0))
	cu.add_point(Vector2(1, 2.4 if fumo else 0.4))
	p.scale_amount_curve = cu
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	p.position = pos
	radice.add_child(p)
	p.emitting = true
	get_tree().create_timer(vita / vel + 0.4).timeout.connect(p.queue_free)

func scritta(pos: Vector3, t: String, col: Color, su := 1.5) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = Tema.titolo()
	l.font_size = 110
	l.pixel_size = 0.0085
	l.outline_size = 26
	l.modulate = col
	l.outline_modulate = Color(0.10, 0.05, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3(0, 1.0, 0)
	radice.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", pos.y + 1.0 + su * 0.5, 1.1 / vel)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5 / vel).set_delay(0.7 / vel)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.5 / vel).set_delay(0.7 / vel)
	tw.tween_callback(l.queue_free)

const MODELLO := {"oro": "moneta", "cibo": "cibo", "polvere": "barile"}
const COL_R := {"oro": Color(1.0, 0.84, 0.35), "cibo": Color(1.0, 0.70, 0.52), "polvere": Color(0.82, 0.84, 0.90)}

func _banca(r: String) -> Vector3:
	return Vector3({"oro": -5.0, "cibo": 0.0, "polvere": 5.0}[r], 0.3, -Dati.H * K * 0.5 - 1.7)

## n segnalini volano da a verso b (al massimo sei modelli, il numero vero è scritto).
func vola(r: String, n: int, da: Vector3, a: Vector3, arco := 2.2) -> void:
	var k := mini(n, 6)
	var tw: Tween
	for i in k:
		var o := _modello(MODELLO[r])
		var s: float = {"oro": 0.42, "cibo": 0.55, "polvere": 0.55}[r]
		o.scale = Vector3.ONE * s
		o.position = da
		radice.add_child(o)
		var off := Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15))
		tw = create_tween()
		tw.tween_interval(i * 0.06 / vel)
		tw.tween_method(func(u: float):
			o.position = da.lerp(a + off, u) + Vector3(0, sin(u * PI) * arco, 0)
			o.rotation = Vector3(u * 6.0, u * 4.0, 0), 0.0, 1.0, 0.62 / vel)
		tw.tween_callback(o.queue_free)
	if tw:
		await tw.finished

func pos_nave(p: int) -> Vector3:
	return navi[p].nodo.position + Vector3(0, 0.35, 0)

func carica(p: int, r: String, n: int, furto: bool) -> void:
	if not furto:
		await vola(r, n, _banca(r), pos_nave(p), 3.0)
	scritta(navi[p].nodo.position, "+%d %s" % [n, Dati.NOMI_RISORSE[r]], COL_R[r])

func butta(p: int, r: String, n: int) -> void:
	var a := pos_nave(p)
	var b := a + Vector3(0.7, -0.6, 0.35).rotated(Vector3.UP, navi[p].nodo.rotation.y)
	await vola(r, n, a, b, 0.8)
	_sbuffo(Vector3(b.x, 0.05, b.z), Color(0.9, 0.97, 1.0, 0.9), 16, 1.6, 0.07, 0.6, false)

func paga(p: int, r: String, n: int) -> void:
	var c: int = navi[p].c
	var a := pos_nave(p)
	var b := _banca(r)
	if Dati.tipo(c) == "porto":
		# i dobloni vanno verso il porto, cioè verso l'isola
		b = a3d(Dati.pos(c).lerp(Vector2(2500, 1700), 0.22), 0.4)
	else:
		b = a + Vector3(0, -0.4, 0)
	scritta(navi[p].nodo.position, "-%d %s" % [n, Dati.NOMI_RISORSE[r]], Color(1.0, 0.55, 0.4))
	await vola(r, n, a, b, 1.3)

func ruba(v: int, l: int, r: String, n: int) -> void:
	await vola(r, n, pos_nave(l), pos_nave(v), 1.2)

func ruba_tesoro(v: int, l: int, t: String, coperto: bool) -> void:
	var o := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.72, 1.0)
	o.mesh = pm
	var mc := _mat(Color(0.95, 0.95, 0.95))
	mc.albedo_texture = Tema.img("tesoro_dorso" if coperto else Dati.immagine_tesoro(t))
	mc.cull_mode = BaseMaterial3D.CULL_DISABLED
	o.material_override = mc
	o.rotation.x = deg_to_rad(35)
	radice.add_child(o)
	var a := pos_nave(l)
	var b := pos_nave(v)
	var tw := create_tween()
	tw.tween_method(func(u: float):
		o.position = a.lerp(b, u) + Vector3(0, sin(u * PI) * 1.8, 0)
		o.scale = Vector3.ONE * (0.3 + 1.2 * sin(u * PI)), 0.0, 1.0, 1.0 / vel)
	await tw.finished
	o.queue_free()

## Le due navi si affiancano mostrando i cannoni.
func affianca(a: int, d: int) -> void:
	var pa: Vector3 = navi[a].nodo.position
	var pd: Vector3 = navi[d].nodo.position
	var dir := (pd - pa)
	if dir.length() < 0.05:
		return
	var y := atan2(-dir.x, -dir.z) + PI * 0.5
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for i in [a, d]:
		var n: Dictionary = navi[i]
		var y0: float = n.nodo.rotation.y
		var y1 := y
		if absf(angle_difference(y0, y1)) > PI * 0.5:
			y1 += PI
		tw.tween_method(func(u: float): n.nodo.rotation.y = lerp_angle(y0, y1, u), 0.0, 1.0, 0.4 / vel)
	await tw.finished

## Bordata di s contro b; colpito = schegge e fumo sul bersaglio.
func spara(s: int, b: int, colpito: bool, palle := 5) -> void:
	var da: Vector3 = navi[s].nodo.position
	var a: Vector3 = navi[b].nodo.position
	var dir := (a - da).normalized()
	var lat := Vector3(-dir.z, 0, dir.x)
	for i in palle:
		var o := da + lat * (i - (palle - 1) * 0.5) * 0.12 + dir * 0.2 + Vector3(0, 0.20, 0)
		_sbuffo(o, Color(1.0, 0.78, 0.35, 0.95), 7, 1.6, 0.06, 0.25, true, dir, 18)
		_sbuffo(o, Color(0.86, 0.85, 0.82, 0.75), 9, 1.3, 0.10, 1.3, true, dir + Vector3(0, 0.3, 0), 26)
		var pa := _modello("palla")
		pa.scale = Vector3.ONE * 0.5
		pa.position = o
		radice.add_child(pa)
		var fine := a + lat * (i - (palle - 1) * 0.5) * 0.16 + (Vector3(0, 0.2, 0) if colpito else dir * randf_range(0.5, 1.0) + Vector3(0, 0.02, 0))
		var tw := create_tween()
		tw.tween_method(func(u: float): pa.position = o.lerp(fine, u) + Vector3(0, sin(u * PI) * 0.22, 0), 0.0, 1.0, 0.30 / vel)
		tw.tween_callback(func():
			pa.queue_free()
			if colpito:
				_sbuffo(fine, Color(0.55, 0.30, 0.12), 8, 2.0, 0.035, 0.6, false)
				_sbuffo(fine, Color(0.30, 0.28, 0.27, 0.6), 5, 0.5, 0.12, 1.2)
			else:
				_sbuffo(fine, Color(0.9, 0.97, 1.0, 0.9), 8, 2.2, 0.05, 0.6, false))
		await get_tree().create_timer(0.055 / vel).timeout
	await get_tree().create_timer(0.38 / vel).timeout
	if colpito:
		var c: Node3D = navi[b].culla
		var tw2 := create_tween()
		tw2.tween_property(c, "rotation:z", 0.32, 0.12 / vel)
		tw2.tween_property(c, "rotation:z", 0.0, 0.5 / vel).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		await tw2.finished

## Tempesta sulla nave alla deriva.
func tempesta(p: int) -> void:
	var o: Vector3 = navi[p].nodo.position
	for i in 5:
		_sbuffo(o + Vector3(randf_range(-0.5, 0.5), 1.3, randf_range(-0.5, 0.5)), Color(0.20, 0.23, 0.30, 0.75), 8, 0.5, 0.28, 1.7)
	var c: Node3D = navi[p].culla
	var tw := create_tween()
	tw.tween_method(func(u: float): c.rotation.z = sin(u * 22.0) * 0.28 * (1.0 - u); c.position.y = sin(u * 16.0) * 0.08 * (1.0 - u), 0.0, 1.0, 1.2 / vel)
	await tw.finished

func festa(p: int) -> void:
	for i in 7:
		var o := a3d(Vector2(4000 + randf_range(-500, 500), 700 + randf_range(-300, 250)), randf_range(2.0, 3.6))
		var col := Color.from_hsv(randf(), 0.55, 1.0)
		_sbuffo(o, col, 40, 2.4, 0.06, 1.1, false, Vector3.UP, 180)
		await get_tree().create_timer(0.22 / vel).timeout

## Mattina o notte: la luce del tavolo cambia con l'azione in corso.
func notte(si: bool) -> void:
	create_tween().tween_method(func(v: float):
		_notte = v
		mat_tav.set_shader_parameter("notte", v)
		mat_suolo.set_shader_parameter("notte", v)
		sole.light_color = Color(1.0, 0.95, 0.86).lerp(Color(0.62, 0.74, 1.0), v)
		sole.light_energy = lerpf(0.40, 0.36, v)
		sole.rotation_degrees = Vector3(lerpf(-50, -38, v), lerpf(-38, 35, v), 0)
		env.ambient_light_color = Color(0.95, 0.92, 0.88).lerp(Color(0.72, 0.80, 1.06), v), _notte, 1.0 if si else 0.0, 0.7 / vel)

# ============================================================== caselle evidenziate

## l: [{c, i, testo, col, forte}]. Un anello e una scritta distesa sul mare; toccandoli parte opzione_toccata(i).
func evidenzia(l: Array) -> void:
	for e in evid:
		e.nodo.queue_free()
	evid = []
	var scritte := []
	for e in l:
		var n := Node3D.new()
		n.position = a3d(Dati.pos(e.c), 0.05)
		var a := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.80
		tm.outer_radius = 0.94
		tm.rings = 40
		tm.ring_segments = 6
		a.mesh = tm
		var mt := _mat(e.col)
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.no_depth_test = true
		mt.render_priority = 1
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color.a = 0.95
		a.material_override = mt
		a.scale = Vector3(1, 0.2, 1)
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(a)
		var lb := Label3D.new()
		lb.text = e.testo
		lb.font = Tema.titolo()
		lb.font_size = 96
		lb.pixel_size = 0.0066
		lb.outline_size = 26
		lb.modulate = Color(1, 0.97, 0.86)
		lb.outline_modulate = Color(0.10, 0.05, 0.02)
		lb.rotation = Vector3(deg_to_rad(-90), 0, 0)
		var lato := 1.22 if Dati.pos(e.c).y < 3150 else -1.22
		for altra: Array in scritte:      # due caselle vicine: una scritta sotto, l'altra sopra
			if altra[0].distance_to(Dati.pos(e.c)) < 700.0 and signf(altra[1]) == signf(lato):
				lato = lato * 1.75 if Dati.pos(e.c).y > 2950 else -lato
		scritte.append([Dati.pos(e.c), lato])
		lb.position = Vector3(0, 0.12, lato)
		lb.render_priority = 3
		lb.outline_render_priority = 2
		lb.no_depth_test = true
		n.add_child(lb)
		radice.add_child(n)
		e.nodo = n
		e.anello = a
		evid.append(e)

func casella_a(p: Vector2) -> int:
	var v := _sul_mare(p)
	var q := a2d(v)
	var best := -1
	var d := 215.0
	for c in Dati.n():
		var x := q.distance_to(Dati.pos(c))
		if x < d:
			d = x
			best = c
	return best

func _sul_mare(p: Vector2) -> Vector3:
	var s := Vector2(vp.size) / size
	var o := cam.project_ray_origin(p * s)
	var d := cam.project_ray_normal(p * s)
	return o + d * (-o.y / d.y) if absf(d.y) > 0.001 else Vector3.ZERO

func _clic(p: Vector2) -> void:
	var q := a2d(_sul_mare(p))
	var best := -1
	var d := 300.0
	for e in evid:
		var x := q.distance_to(Dati.pos(e.c))
		if x < d and e.i >= 0:
			d = x
			best = e.i
	if best >= 0:
		opzione_toccata.emit(best)
		return
	for i in navi.size():
		if q.distance_to(a2d(navi[i].nodo.position)) < 95:
			nave_toccata.emit(i)
			return

# ============================================================== telecamera

var _mosso_cam := false
func vista_iniziale() -> void:
	_mosso_cam = false
	yaw = 0.0
	# su schermi alti (iPad) si guarda più dall'alto, così il tabellone riempie lo spazio
	var s := size if size.x > 10 else Vector2(1920, 1080)
	var lx := s.x - margini.x - margini.z
	var ly := s.y - margini.y - margini.w
	var g := 57
	while g < 80 and sin(deg_to_rad(g + 1)) * (Dati.H * K + 1.0) / ly < (Dati.W * K + 1.0) * (1.0 + 0.16 * cos(deg_to_rad(g + 1))) / lx:
		g += 1
	pitch = deg_to_rad(g)
	_adatta()
	_aggiorna_cam()

func vista_alto() -> void:
	_mosso_cam = false
	yaw = 0.0
	pitch = deg_to_rad(89)
	_adatta()
	_aggiorna_cam()

## Distanza e centro per far stare tutto il tabellone nella parte di schermo libera dai pannelli.
func _adatta() -> void:
	var s := size if size.x > 10 else Vector2(1920, 1080)
	var libero := Rect2(margini.x, margini.y, s.x - margini.x - margini.z, s.y - margini.y - margini.w)
	var bw := Dati.W * K + 1.0
	var bh := (Dati.H * K + 1.0)
	var f := tan(deg_to_rad(cam.fov * 0.5)) * 2.0 / s.y       # metri per pixel a distanza 1
	var prof := bh * sin(pitch)
	dist = maxf(bw * (1.0 + 0.16 * cos(pitch)) / (libero.size.x * f), prof / (libero.size.y * f))
	var c := libero.get_center() - s * 0.5
	bersaglio = Vector3(-c.x * f * dist, 0, -c.y * f * dist / maxf(0.35, sin(pitch)))

func _aggiorna_cam() -> void:
	pitch = clampf(pitch, deg_to_rad(18), deg_to_rad(89))
	dist = clampf(dist, 4.0, 70.0)
	bersaglio.x = clampf(bersaglio.x, -14, 14)
	bersaglio.z = clampf(bersaglio.z, -11, 14)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	cam.basis = b
	cam.position = bersaglio + b.z * dist

func inquadra(p: int, d := 9.0) -> void:
	_mosso_cam = true
	var a := bersaglio
	var d0 := dist
	var fine: Vector3 = navi[p].nodo.position
	create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(u: float): bersaglio = a.lerp(fine, u); dist = lerpf(d0, d, u); _aggiorna_cam(), 0.0, 1.0, 0.6)

func _sposta_vista(px: Vector2) -> void:
	var f := tan(deg_to_rad(cam.fov * 0.5)) * 2.0 / size.y * dist
	var v := Vector3(-px.x * f, 0, -px.y * f / maxf(0.4, sin(pitch)))
	bersaglio += v.rotated(Vector3.UP, yaw)
	_mosso_cam = true

func _gui_input(e: InputEvent) -> void:
	var t := tocco.evento(e)
	if not t.is_empty():
		if t.clic:
			_clic(t.centro)
		elif t.dita == 1:
			_sposta_vista(t.sposta)
		elif t.dita >= 2:
			dist /= t.zoom
			yaw += t.ruota
			pitch += t.inclina * 0.006
			_sposta_vista(Vector2(t.sposta.x, 0.0))
		_aggiorna_cam()
		accept_event()
		return
	if ToccoMappa.mouse_finto(e):
		return
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var prima := _sul_mare(e.position)
			dist *= 0.90 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11
			_mosso_cam = true
			_aggiorna_cam()
			var dopo := _sul_mare(e.position)
			bersaglio += (prima - dopo) * Vector3(1, 0, 1)
			_aggiorna_cam()
		elif e.pressed:
			_tasto = e.button_index
			_premuto = e.position
			_mosso = false
		else:
			if not _mosso and e.button_index == MOUSE_BUTTON_LEFT:
				_clic(e.position)
			_tasto = 0
	elif e is InputEventMagnifyGesture:
		dist /= e.factor
		_mosso_cam = true
		_aggiorna_cam()
	elif e is InputEventMouseMotion:
		if _tasto != 0:
			if e.position.distance_to(_premuto) > 6:
				_mosso = true
			if _mosso:
				if _tasto == MOUSE_BUTTON_LEFT and not e.shift_pressed:
					_sposta_vista(e.relative)
				else:
					yaw -= e.relative.x * 0.006
					pitch += e.relative.y * 0.006
					_mosso_cam = true
				_aggiorna_cam()
		else:
			var c := casella_a(e.position)
			if c != _sopra:
				_sopra = c
				casella_sopra.emit(c)

# ============================================================== ogni fotogramma

func _process(dt: float) -> void:
	_controlla_fluidita(dt)
	_t += dt
	if gira_menu:
		yaw += dt * 0.045
		_aggiorna_cam()
	for i in navi.size():
		var n: Dictionary = navi[i]
		var c: Node3D = n.culla
		if absf(c.rotation.z) < 0.09:
			c.rotation.z = sin(_t * 1.1 + n.f) * 0.045
			c.position.y = sin(_t * 1.5 + n.f) * 0.018
		c.rotation.x = sin(_t * 0.9 + n.f * 2.0) * 0.03
	if attivo >= 0 and attivo < navi.size():
		anello.visible = true
		anello.position = navi[attivo].nodo.position + Vector3(0, 0.04, 0)
		var s := 1.0 + 0.06 * sin(_t * 4.0)
		anello.scale = Vector3(s, 0.25, s)
	else:
		anello.visible = false
	for e in evid:
		var s := 1.0 + 0.05 * sin(_t * 5.0 + e.c)
		e.anello.scale = Vector3(s, 0.2, s)
	for g in _gabbiani:
		var a: float = g.f + _t * g.v
		var q: Vector3 = g.c + Vector3(cos(a) * g.r, g.h + sin(_t * 0.5 + g.f) * 0.3, sin(a) * g.r * 0.7)
		var dq := Vector3(-sin(a), 0, cos(a) * 0.7) * signf(g.v)
		g.n.position = q
		g.n.rotation.y = atan2(-dq.x, -dq.z)
		var b := sin(_t * 7.0 + g.f) * 0.55 * clampf(sin(_t * 0.6 + g.f) + 0.6, 0.0, 1.0)
		if g.s:
			g.s.rotation.z = -b
			g.d.rotation.z = b
	if not replay.is_empty():
		_replay_passo(dt)

# ============================================================== replay continuo

const RD := 2.6                # secondi per round

## Tutta la partita di fila: in ogni round le navi si muovono insieme, battaglie e tesori non fermano nessuno.
func avvia_replay(mot: Motore) -> void:
	m = mot
	evidenzia([])
	attivo = -1
	notte(false)
	var n: int = m.st.gi.size()
	var moss := []
	for i in n:
		moss.append({})
	var fatti := []
	for e in m.st.replay:
		var rd := int(e.rd)
		match e.k:
			"mossa":
				if not moss[e.p].has(rd):
					moss[e.p][rd] = []
				moss[e.p][rd].append(e.via)
			"esito":
				fatti.append({"k": "esito", "rd": rd, "a": int(e.a), "d": int(e.d), "v": int(e.v), "dopo": moss[e.a].get(rd, []).size()})
			"tesoro":
				fatti.append({"k": "tesoro", "rd": rd, "a": int(e.p), "c": int(e.c), "dopo": moss[e.p].get(rd, []).size()})
			"arrivo":
				fatti.append({"k": "arrivo", "rd": rd, "a": int(e.p), "dopo": moss[e.p].get(rd, []).size()})
	var linee := []
	for i in n:
		var via := [0]
		var tempi := [[0.0, 0]]       # [tempo, indice in via]
		for rd in range(1, int(m.st.round) + 1):
			if not moss[i].has(rd):
				continue
			var tot := 0
			for v in moss[i][rd]:
				tot += v.size() - 1
			var t0 := (rd - 1) * RD
			tempi.append([t0, via.size() - 1])
			var fatto := 0
			for v in moss[i][rd]:
				for j in range(1, v.size()):
					via.append(int(v[j]))
					fatto += 1
				tempi.append([t0 + RD * 0.96 * fatto / tot, via.size() - 1])
		# curva unica con una corsia fissa per ogni nave
		var pt := []
		var ind := [0]
		pt.append(a3d(Dati.pos(0)))
		for j in range(1, via.size()):
			var l := _punti(via[j - 1], via[j])
			for q in range(1, l.size()):
				pt.append(a3d(l[q]))
			ind.append(pt.size() - 1)
		var cu := Curve3D.new()
		cu.bake_interval = 0.12
		for j in pt.size():
			var tg := Vector3.ZERO
			if j > 0 and j < pt.size() - 1:
				tg = ((pt[j + 1] - pt[j - 1]) / 6.0).limit_length(minf(pt[j].distance_to(pt[j - 1]), pt[j].distance_to(pt[j + 1])) * 0.4)
			cu.add_point(pt[j], -tg, tg)
		var chiavi := []
		var acc := [0.0]
		for j in range(1, pt.size()):
			acc.append(acc[j - 1] + _lung(cu, j - 1))
		for t in tempi:
			chiavi.append([t[0], acc[ind[t[1]]]])
		linee.append({"cu": cu, "k": chiavi, "tot": acc.back(), "lat": (i - (n - 1) * 0.5) * 0.30, "moss": moss[i]})
	for f in fatti:
		var mm: Array = moss[f.a].get(f.rd, [])
		var tot := 0
		var fino := 0
		for j in mm.size():
			tot += mm[j].size() - 1
			if j < f.dopo:
				fino += mm[j].size() - 1
		f.t = (f.rd - 1) * RD + (RD * 0.96 * fino / tot if tot > 0 else 0.1)
	m.st.covi = Dati.FORZIERI.keys()
	_metti_forzieri()
	replay = {"linee": linee, "fatti": fatti, "durata": int(m.st.round) * RD + 1.6, "prox": 0}
	replay_t = 0.0

func _lung(cu: Curve3D, seg: int) -> float:
	var l := 0.0
	var a := cu.sample(seg, 0.0)
	for k in range(1, 9):
		var b := cu.sample(seg, k / 8.0)
		l += a.distance_to(b)
		a = b
	return l

func _replay_passo(dt: float) -> void:
	replay_t += dt * replay_vel
	if replay_t > replay.durata:
		replay_t = 0.0
		replay.prox = 0
		_metti_forzieri()
	for i in navi.size():
		var l: Dictionary = replay.linee[i]
		var k: Array = l.k
		var j := 0
		while j + 1 < k.size() and k[j + 1][0] <= replay_t:
			j += 1
		var o: float = k[j][1]
		if j + 1 < k.size() and k[j + 1][0] > k[j][0]:
			o = lerpf(k[j][1], k[j + 1][1], (replay_t - k[j][0]) / (k[j + 1][0] - k[j][0]))
		var cu: Curve3D = l.cu
		o *= cu.get_baked_length() / maxf(0.01, l.tot)
		var p := cu.sample_baked(o)
		var av := cu.sample_baked(minf(o + 0.3, cu.get_baked_length())) - cu.sample_baked(maxf(o - 0.3, 0.0))
		var n: Dictionary = navi[i]
		if av.length() > 0.05:
			av = av.normalized()
			n.nodo.rotation.y = lerp_angle(n.nodo.rotation.y, atan2(-av.x, -av.z), clampf(dt * 6.0, 0, 1))
		var dest: Vector3 = p + Vector3(-sin(n.nodo.rotation.y + PI * 0.5), 0, -cos(n.nodo.rotation.y + PI * 0.5)) * float(l.lat)
		n.scia.emitting = n.nodo.position.distance_to(dest) > dt * 0.6
		n.nodo.position = n.nodo.position.lerp(dest, clampf(dt * 12.0, 0, 1))
	while replay.prox < replay.fatti.size() and replay.fatti[replay.prox].t <= replay_t:
		var f: Dictionary = replay.fatti[replay.prox]
		replay.prox += 1
		match f.k:
			"esito":
				if f.v >= 0:
					spara(f.v, f.d if f.v == f.a else f.a, true, 4)
			"tesoro":
				if forzieri.has(f.c):
					_sbuffo(forzieri[f.c].position + Vector3(0, 0.3, 0), Color(1.0, 0.82, 0.3), 30, 1.6, 0.09, 0.9, false)
					forzieri[f.c].queue_free()
					forzieri.erase(f.c)
			"arrivo":
				festa(f.a)

func ferma_replay_se() -> void:
	if not replay.is_empty():
		ferma_replay()

func ferma_replay() -> void:
	replay = {}
	for n in navi:
		n.scia.emitting = false
	sincronizza(true)
