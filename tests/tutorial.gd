extends SceneTree
## Percorre il tutorial da solo: stampa le lezioni e l'esito dei round preparati.
var main
var n := 0
var ult := ""
func _init() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		main._avvia_tutorial()
		main.mondo.vel = 80.0
		for x in main.ia.values(): x.caso.seed = 5
	if n < 5: return false
	main.mondo.vel = 80.0
	var t = main.tutorial
	if t == null: quit(); return false
	if t.blocca():
		if t.aperta.t != ult:
			ult = t.aperta.t
			print("[%d] LEZIONE %d %s" % [main.m.st.round, t.numero, ult])
		t._prossima()
		return false
	if main.m.st.finita:
		if n % 200 == 0:
			for c in main.m.st.cronaca: print("   ", c.t) if OS.get_environment("CRONACA") != "" else null
			print("FINITA ", main.m.st.classifica.map(func(c): return [c.p, c.tot])); quit()
		return false
	if main._in_corso or not main._coda.is_empty() or main._mostrata == "": return false
	var q: Dictionary = main.m.st.richiesta
	if q.is_empty() or not (0 in q.chi): return false
	var rd: int = main.m.st.round
	if q.tipo == "dadi" and rd == 1: main._rispondi({"g": 0, "scambia": true}); return false
	if q.tipo == "carta" and rd <= 3: main._rispondi({"g": 0, "c": Tutorial.CARTA_MIA[rd]}); return false
	if q.tipo == "rotta" and rd == 3:
		for i in q.opz.size():
			if Dati.tipo(q.opz[i].c) == "covo": main._rispondi({"g": 0, "i": i}); return false
	if q.tipo == "polvere" and rd == 3: main._rispondi({"g": 0, "n": 3}); return false
	main._rispondi(main.ia[0].decidi(0))
	return false
