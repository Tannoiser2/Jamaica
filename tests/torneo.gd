extends SceneTree
## Messa a punto dell'IA: pesi mutati contro i campioni in partite a 4 (due posti ciascuno).
## godot --headless --path . -s tests/torneo.gd -- evolvi <secondi> <seme>   |  -- livelli <partite>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "livelli":
		_livelli(int(a[1]))
	else:
		_evolvi(float(a[1]), int(a[2]))
	quit()

func partita(ia_di: Array, seme: int) -> Array:
	var gg := []
	for i in ia_di.size():
		gg.append({"pir": Dati.PIRATI[i]})
	var m := Motore.nuova({"deriva": "2021"}, gg, seme)
	var ias := []
	for x in ia_di:
		ias.append(IA.new(m, x[0], x[1]))
	while not m.st.finita:
		var g: int = m.in_attesa()[0]
		m.rispondi(ias[g].decidi(g))
		m.st.eventi = []
		m.st.replay = []
	return m.st.classifica

func confronto(p: Dictionary, q: Dictionary, n: int, seme: int) -> Array:
	var vp := 0.0
	var diff := 0.0
	for k in n:
		var posti := [[2, p], [2, q], [2, p], [2, q]] if k % 2 == 0 else [[2, q], [2, p], [2, q], [2, p]]
		var cl := partita(posti, seme + k / 2)
		var primi := cl.filter(func(c): return c.pos == 1)
		for c in cl:
			var mio: bool = (int(c.p) + k) % 2 == 0
			if c.pos == 1 and mio:
				vp += 1.0 / primi.size()
			diff += c.tot * (0.5 if mio else -0.5)
	return [vp / n, diff / n]

func _evolvi(sec: float, seme: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seme
	var camp: Dictionary = IA.PESI.duplicate()
	var t0 := Time.get_ticks_msec()
	var it := 0
	while Time.get_ticks_msec() - t0 < sec * 1000:
		it += 1
		var c := camp.duplicate()
		var ch := c.keys()
		for j in 1 + r.randi() % 3:
			var k: String = ch[r.randi() % ch.size()]
			if k == "oro":
				continue
			c[k] = c[k] * exp(r.randfn(0.0, 0.35)) + r.randfn(0.0, 0.03)
		var x := confronto(c, camp, 60, seme * 100000 + it * 1000)
		var s: float = x[0] + 0.015 * x[1]
		if s > 0.55:
			var y := confronto(c, camp, 200, seme * 100000 + it * 1000 + 500)
			s = y[0] + 0.015 * y[1]
			if s > 0.535:
				camp = c
				print("it %d nuovo campione %.3f diff %.2f %s" % [it, y[0], y[1], JSON.stringify(camp)])
	var f := confronto(camp, IA.PESI, 400, 77777777)
	print("FINALE contro i pesi di partenza: vittorie %.3f, punti %+.2f  it %d  %s" % [f[0], f[1], it, JSON.stringify(camp)])

func _livelli(n: int) -> void:
	for co in [[2, 1], [2, 0], [1, 0]]:
		var v := 0.0
		var d := 0.0
		for k in n:
			var cl := partita([[co[0], {}], [co[1], {}], [co[0], {}], [co[1], {}]] if k % 2 == 0 else [[co[1], {}], [co[0], {}], [co[1], {}], [co[0], {}]], 5000 + k)
			for c in cl:
				var mio: bool = (int(c.p) + k) % 2 == 0
				if c.pos == 1 and mio: v += 1
				d += c.tot * (0.5 if mio else -0.5)
		print("livello %d contro %d: vittorie %.2f, punti %+.1f" % [co[0], co[1], v / n, d / n])
