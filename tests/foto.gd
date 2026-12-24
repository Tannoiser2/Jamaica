extends SceneTree
## Schermate vere: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s tests/foto.gd -- scenario uscita.png
var main
var sc := ""
var out := ""
var n := 0
var fatto := false
var fase := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	sc = a[0]
	out = a[1]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func vista(c: Vector3, d: float, gradi: float, giro: float) -> void:
	main.mondo.bersaglio = c; main.mondo.dist = d; main.mondo.pitch = deg_to_rad(gradi); main.mondo.yaw = giro
	main.mondo._mosso_cam = true; main.mondo._aggiorna_cam()

func salva(s := "") -> void:
	root.get_texture().get_image().save_png(out.replace(".png", s + ".png"))
	print("FOTO ", out.replace(".png", s + ".png"))

func gioca(np: int, umano: bool, fant := false) -> void:
	main._preparazione("locale")
	for i in 6:
		main.posti[i].chi = "no" if i >= np else ("schermo" if i == 0 and umano else "computer")
	main.opz.fantasma = fant
	main._vel = 3
	seed(seme)
	main._salpa()

var seme := 3
func ferma_a(tipo: String, da_round := 1) -> bool:
	if main.m == null or main._in_corso or not main._coda.is_empty(): return false
	var q: Dictionary = main.m.st.richiesta
	if main.m.st.finita and main._mostrata == "fine" and tipo not in ["zzz"]:
		seme += 1; gioca(4, true); return false
	if q.is_empty(): return false
	if sc == "sciabola" and not ("sciabola" in main.m.st.gi[0].tes): main.m.st.gi[0].tes.append("sciabola")
	if q.tipo == tipo and main._mio(q.chi[0]) and main.m.st.round >= da_round and main._mostrata != "": return true
	if main._mio(q.chi[0]) and n % 3 == 0:
		main._applica(main.ia[q.chi[0]].decidi(q.chi[0]))
	return false

func _process(_d: float) -> bool:
	n += 1
	# si disegna il 3D solo quando serve la foto: qui non c'è scheda grafica
	var lento: bool = sc in ["tutorial", "menu", "prep", "regole"] or fatto
	RenderingServer.render_loop_enabled = lento
	if not lento and main.mondo: main.mondo.vel = 60.0
	if n == 3:
		match sc:
			"prep": main._preparazione("locale")
			"regole": main._regolamento("tesori")
			"tutorial": main._avvia_tutorial()
			"menu": pass
			"due": gioca(2, true)
			"tv": main._preparazione("tv"); gioca(6, false); main.modo = "tv"
			_: gioca(4 if sc != "sei" else 6, true, sc == "fine")
		return false
	if fatto:
		n += 0
		fase += 1
		if fase == 12: salva(); quit()
		return false
	match sc:
		"menu", "prep", "regole":
			if n == 25: salva(); quit()
		"tutorial":
			if n in [40, 60, 80, 100]: main.tutorial._prossima()
			if n == 55: salva("_1")
			if n == 95: salva("_2")
			if n == 220: salva("_3"); quit()
		"dadi", "carta", "rotta", "carica", "paga", "polvere", "bottino", "avversario", "sciabola":
			if ferma_a(sc, 3 if sc == "carta" else 1):
				if sc == "carta": main._carta_sopra(main.m.st.gi[0].mano[0], true)
				fatto = true
		"alto", "vicino", "vicino2", "vicino3", "vicino4", "diario", "scheda", "replay":
			if (main._mostrata == "fine" if sc == "replay" else ferma_a("carta", 4)):
				match sc:
					"alto": main.mondo.vista_alto()
					"vicino": vista(Vector3(5, 0, -4), 9.5, 38, 0.2)
					"vicino2": vista(Vector3(-7.5, 0, 1.5), 9.0, 35, -0.35)
					"vicino3": vista(Vector3(3, 0, 5), 10.0, 32, 0.0)
					"vicino4": vista(Vector3(-7, 0, -5.5), 10.0, 38, 0.6)
					"diario": main._mostra_diario()
					"scheda": main._dettagli(1)
					"replay":
						main._avvia_replay()
						main.mondo.vel = 1.0
						main.mondo.replay_t = 11.0
				fatto = true
			elif sc == "replay": ferma_a("zzz")
		"due": if ferma_a("fantasma"): fatto = true
		"sei": if ferma_a("carta", 5): fatto = true
		"tv": 
			if main.m and main.m.st.round >= 4 and main.batt != null and main.batt.a.dado >= 0 and main.batt.d.dado >= 0: fatto = true; main.mondo.vel = 0.1
		"batt":
			if main.batt != null and main.batt.vince >= 0: fatto = true; main.mondo.vel = 0.1
			ferma_a("zzz")
		"fine":
			if main.m and main._mostrata == "fine": fatto = true
			else: ferma_a("zzz")
	if n > 40000: print("TROPPO ", main.m.st.round if main.m else -1); salva(); quit()
	return false
