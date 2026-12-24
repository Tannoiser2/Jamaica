extends SceneTree
## Partite automatiche: controlla che il motore arrivi sempre in fondo e che i conti tornino.
## godot --headless --path . -s tests/sim.gd -- [partite] [2021|2007]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 20
	var regola: String = a[1] if a.size() > 1 else "2021"
	var t0 := Time.get_ticks_msec()
	var cont := {}
	var rounds := 0
	var err := 0
	var som := 0.0
	var ng := 0
	for k in n:
		var gg := []
		var np := 2 + k % 5
		for i in np:
			gg.append({"pir": Dati.PIRATI[i]})
		if np == 2 or k % 7 == 3 and np < 6:
			gg.append({"pir": "morgan", "fantasma": true})
		var m := Motore.nuova({"deriva": regola}, gg, 1000 + k * 7919)
		var ia := IA.new(m)
		var passi := 0
		while not m.st.finita and passi < 3000:
			passi += 1
			var att := m.in_attesa()
			if att.is_empty():
				print("BLOCCATO ", m.st.fase, " ", m.st.pila)
				err += 1
				break
			var q: String = m.st.richiesta.tipo
			cont[q] = cont.get(q, 0) + 1
			# ogni tanto lo stato passa dal JSON come nei salvataggi e online
			if passi % 40 == 0:
				m.st = Motore.interi(JSON.parse_string(JSON.stringify(m.st)))
			var e := m.rispondi(ia.decidi(m.in_attesa()[0]))
			if e != "":
				print("ERRORE ", e, " ", m.st.richiesta)
				err += 1
				break
			for ev in m.preleva_eventi():
				cont["ev_" + ev.k] = cont.get("ev_" + ev.k, 0) + 1
			var carte := 0
			for p in m.st.gi:
				for s in p.stive:
					if s.n < 0 or (s.n == 0) != (s.r == ""):
						print("STIVA ", s); err += 1
				if p.stive.size() != (6 if "stiva6" in p.tes and not p.fantasma else 5):
					print("STIVE ", p.stive.size(), p.tes); err += 1
				if not p.fantasma and p.mano.size() + p.mazzo.size() + p.scarti.size() != 11:
					print("CARTE"); err += 1
		if not m.st.finita: err += 1
		rounds += m.st.round
		for c in m.st.classifica:
			som += c.tot; ng += 1
		if OS.get_environment("CRONACA") != "":
			for c in m.st.cronaca: print("  ", c.t)
			print(m.st.classifica)
	print("partite %d, errori %d, round medi %.1f, punti medi %.1f, %.0f ms a partita" % [n, err, float(rounds) / n, som / maxi(1, ng), float(Time.get_ticks_msec() - t0) / n])
	print(cont)
	quit()
