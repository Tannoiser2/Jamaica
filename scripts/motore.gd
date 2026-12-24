class_name Motore
extends RefCounted
## Regole complete di Jamaica (2a edizione). Lo stato è un dizionario che si salva in JSON; il gioco avanza da solo
## finché serve una decisione: allora st.richiesta dice che cosa e a chi (chi = indici dei giocatori), e si va avanti
## con rispondi({"g": giocatore, ...}). Gli eventi (preleva_eventi) servono alle animazioni e alla cronaca.

var st: Dictionary

func _init(s: Dictionary = {}) -> void:
	st = s

# ============================================================== preparazione

## giocatori: [{pir, nome, fantasma?}]; opz: {deriva: "2021"/"2007"}
static func nuova(opz: Dictionary, giocatori: Array, seme: int) -> Motore:
	var m := Motore.new({"opz": opz.duplicate(), "rng": (absi(seme) % 2000000000) + 7, "round": 0, "fase": "inizio", "cap": 0, "gi": [], "mazzo_t": [],
		"covi": [], "dadi": [1, 1], "mn": [1, 1], "pila": [], "richiesta": {}, "comb": {}, "finita": false, "classifica": [], "cronaca": [], "eventi": [], "replay": [], "azione": []})
	var st: Dictionary = m.st
	var fant := false
	for g in giocatori:
		var p := {"pir": g.pir, "nome": g.get("nome", Dati.CORTI[g.pir]), "fantasma": g.get("fantasma", false), "c": 0, "giro": 0, "arr": false,
			"stive": [], "tes": [], "mano": [], "mazzo": [], "scarti": [], "carta": -1}
		for i in 5:
			p.stive.append({"r": "", "n": 0})
		if p.fantasma:
			fant = true
			p.stive[0] = {"r": "oro", "n": 5}
			p.stive[1] = {"r": "oro", "n": 3}
			p.tes = ["beth"]
		else:
			p.stive[0] = {"r": "cibo", "n": 3}
			p.stive[1] = {"r": "oro", "n": 3}
			p.mazzo = range(11)
			m._mescola(p.mazzo)
			for i in 3:
				p.mano.append(p.mazzo.pop_back())
		st.gi.append(p)
	var t: Array = Dati.TESORI.duplicate()
	if fant:
		t.erase("beth")
	m._mescola(t)
	st.mazzo_t = t.slice(0, 9)
	st.covi = Dati.FORZIERI.keys()
	st.covi.sort()
	var umani := []
	for i in st.gi.size():
		if not st.gi[i].fantasma:
			umani.append(i)
	st.cap = opz.get("capitano", umani[m._r(umani.size())])
	m._cron("Tutti a Port Royal: comincia la Grande Sfida! La bussola va a %s." % m.nome(st.cap), st.cap)
	st.pila = [{"k": "round"}]
	m.regia = opz.get("regia", {})
	st.opz.erase("regia")
	m._avanza()
	return m

func _r(n: int) -> int:
	st.rng = (int(st.rng) * 1103515245 + 12345) & 0x7fffffff
	return (int(st.rng) >> 8) % n

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _r(i + 1)
		var x = a[i]
		a[i] = a[j]
		a[j] = x

## Il JSON trasforma gli interi in numeri con la virgola: si riportano a interi.
static func interi(v):
	if v is float and v == floor(v):
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = interi(v[i])
	elif v is Dictionary:
		for k in v:
			v[k] = interi(v[k])
	return v

# ============================================================== letture

func g(i: int) -> Dictionary:
	return st.gi[i]

func nome(i: int) -> String:
	var p: Dictionary = st.gi[i]
	return "il Vascello Fantasma" if p.fantasma else str(p.nome)

func in_attesa() -> Array:
	return st.richiesta.get("chi", [])

static func quanti(p: Dictionary, r: String) -> int:
	var t := 0
	for s in p.stive:
		if s.r == r:
			t += int(s.n)
	return t

## Quante caselle mancano all'arrivo (0 = arrivato).
static func manca(p: Dictionary) -> int:
	if p.arr:
		return 0
	return Dati.dist(p.c) - int(p.giro) * Dati.dist(0)

static func punti_casella(p: Dictionary) -> int:
	if p.arr:
		return 15
	if int(p.giro) < 0 or int(p.c) == 0:
		return -5
	return Dati.CASELLE[p.c][4]

static func punti_tesori(p: Dictionary) -> int:
	var t := 0
	for x in p.tes:
		t += int(Dati.PUNTI_TESORO.get(x, 0))
	return t

static func punti(p: Dictionary) -> int:
	return punti_casella(p) + quanti(p, "oro") + punti_tesori(p)

## Chi decide per i=i: lui stesso, o per il Fantasma il giocatore dopo (che non sia l'altro in battaglia).
func decide(i: int, altro := -1) -> int:
	if not st.gi[i].fantasma:
		return i
	var n: int = st.gi.size()
	var da := altro if altro >= 0 else int(st.cap)
	for k in range(1, n + 1):
		var j: int = (da + k) % n
		if j != altro and not st.gi[j].fantasma:
			return j
	return st.cap

func ordine() -> Array:
	var o := []
	var n: int = st.gi.size()
	for k in n:
		var j: int = (int(st.cap) + k) % n
		if not st.gi[j].fantasma:
			o.append(j)
	return o

## Destinazioni possibili muovendo di n caselle: [{c, giro, arr, via}]. via comprende la casella di partenza.
static func destinazioni(c: int, giro: int, n: int, verso: int) -> Array:
	var out := []
	_dest(c, giro, n, verso, [c], out)
	return out

static func _dest(c: int, giro: int, n: int, verso: int, via: Array, out: Array) -> void:
	if n == 0:
		_dest_agg(c, giro, false, via, out)
		return
	if verso > 0:
		for s in Dati.succ(c):
			var v := via.duplicate()
			v.append(s)
			if s == 0:
				if giro >= 0:
					_dest_agg(0, 1, true, v, out)
				else:
					_dest(0, giro + 1, n - 1, verso, v, out)
			else:
				_dest(s, giro, n - 1, verso, v, out)
	else:
		for s in Dati.prec(c):
			var v := via.duplicate()
			v.append(s)
			_dest(s, giro - 1 if c == 0 else giro, n - 1, verso, v, out)

static func _dest_agg(c: int, giro: int, arr: bool, via: Array, out: Array) -> void:
	for o in out:
		if o.c == c and o.giro == giro:
			return
	out.append({"c": c, "giro": giro, "arr": arr, "via": via})

## Deriva: andando indietro, la prima casella che va bene su ogni ramo; non si passa oltre Port Royal.
static func indietro_fino(c: int, giro: int, va_bene: Callable) -> Array:
	var out := []
	_ind(c, giro, va_bene, [c], out)
	return out

static func _ind(c: int, giro: int, va_bene: Callable, via: Array, out: Array) -> void:
	if c == 0:
		_dest_agg(0, giro, false, via, out)
		return
	for s in Dati.prec(c):
		var v := via.duplicate()
		v.append(s)
		if s == 0 or va_bene.call(s):
			_dest_agg(s, giro, false, v, out)
		else:
			_ind(s, giro, va_bene, v, out)

## Stive in cui si può mettere la risorsa r: {opz, svuota}. Prima le vuote; se non ce ne sono, quelle con altro da buttare.
static func dove_caricare(p: Dictionary, r: String) -> Dictionary:
	var vuote := []
	var altre := []
	for i in p.stive.size():
		if p.stive[i].n == 0:
			vuote.append(i)
		elif p.stive[i].r != r:
			altre.append(i)
	if vuote.size() > 0:
		return {"opz": vuote, "svuota": false}
	return {"opz": altre, "svuota": true}

# ============================================================== eventi

## Con foto = true ogni evento porta un numero progressivo e la situazione delle stive in quel momento, così lo schermo
## mostra le cose quando succedono nell'animazione (nelle prove automatiche resta spento).
var foto := false

## Solo per il tutorial: dadi, mano e caso decisi in anticipo per i primi round {round: {dadi, mano, rng}}.
var regia := {}

func _segui_regia() -> void:
	var r: Dictionary = regia[st.round]
	if r.has("rng"):
		st.rng = r.rng
	st.dadi = r.dadi.duplicate()
	var p: Dictionary = st.gi[0]
	p.mano = r.mano.duplicate()
	p.scarti = p.scarti.filter(func(c): return not (c in p.mano))
	p.mazzo = range(11).filter(func(c): return not (c in p.mano) and not (c in p.scarti))
	_mescola(p.mazzo)

func fotografia() -> Array:
	var l := []
	for p in st.gi:
		var s := []
		for x in p.stive:
			s.append([x.r, x.n])
		l.append({"s": s, "t": p.tes.duplicate(), "c": p.c, "g": p.giro, "a": p.arr})
	return l

func _ev(k: String, d := {}) -> void:
	d.k = k
	if foto:
		st.nev = int(st.get("nev", 0)) + 1
		d.id = st.nev
		if k in ["carica", "butta", "paga", "polvere", "ruba", "tesoro", "mossa", "arrivo"]:
			d.fg = fotografia()
	st.eventi.append(d)
	if k in ["mossa", "esito", "tesoro", "deriva", "round", "carta", "carica", "paga", "arrivo", "ruba"]:
		var x := d.duplicate()
		x.erase("fg")
		x.rd = st.round
		st.replay.append(x)

func _cron(t: String, p := -1) -> void:
	t = t.replace(" a il V", " al V").replace(" di il V", " del V")
	t = t[0].to_upper() + t.substr(1)
	st.cronaca.append({"t": t, "p": p})
	if st.cronaca.size() > 400:
		st.cronaca = st.cronaca.slice(100)
	_ev("cronaca", {"t": t, "p": p})

func preleva_eventi() -> Array:
	var e: Array = st.eventi
	st.eventi = []
	return e

func _chiedi(tipo: String, chi: Array, d := {}) -> void:
	d.tipo = tipo
	d.chi = chi
	st.richiesta = d

func _spingi(l: Array) -> void:
	# il primo della lista si esegue per primo
	for i in range(l.size() - 1, -1, -1):
		st.pila.append(l[i])

func _avanza() -> void:
	var guardia := 0
	while st.richiesta.is_empty() and not st.pila.is_empty() and not st.finita:
		guardia += 1
		if guardia > 5000:
			push_error("motore: ciclo senza fine")
			return
		var t: Dictionary = st.pila.pop_back()
		call("_t_" + t.k, t)

# ============================================================== round

func _t_round(_t: Dictionary) -> void:
	st.round += 1
	st.fase = "dadi"
	st.dadi = [_r(6) + 1, _r(6) + 1]
	if regia.has(st.round):
		_segui_regia()
	st.mn = []
	st.azione = []
	_ev("round", {"n": st.round, "cap": st.cap})
	_ev("dadi", {"v": st.dadi.duplicate(), "p": st.cap})
	_cron("Round %d. %s, il Capitano, tira %d e %d." % [st.round, nome(st.cap), st.dadi[0], st.dadi[1]], st.cap)
	if st.dadi[0] == st.dadi[1]:
		_metti_dadi(false)
	else:
		_chiedi("dadi", [st.cap], {"dadi": st.dadi.duplicate()})

func _metti_dadi(scambia: bool) -> void:
	st.mn = [st.dadi[1], st.dadi[0]] if scambia else st.dadi.duplicate()
	_ev("mn", {"v": st.mn.duplicate(), "p": st.cap})
	_cron("Mattina %d, notte %d." % [st.mn[0], st.mn[1]], st.cap)
	st.fase = "carte"
	_chiedi("carta", ordine())

func _t_turno(t: Dictionary) -> void:
	var p: Dictionary = st.gi[t.p]
	st.fase = "azioni"
	var c: int = p.carta
	_ev("carta", {"p": t.p, "c": c})
	var a: Array = Dati.CARTE[c]
	_cron("%s gioca %s / %s." % [nome(t.p), Dati.NOMI_AZIONI[a[0]], Dati.NOMI_AZIONI[a[1]]], t.p)
	_spingi([{"k": "azione", "p": t.p, "q": 0}, {"k": "azione", "p": t.p, "q": 1}])

func _t_azione(t: Dictionary) -> void:
	var p: Dictionary = st.gi[t.p]
	st.azione = [t.p, t.q]
	_ev("azione", {"p": t.p, "q": t.q})
	if p.arr:
		return
	var s: String = Dati.CARTE[p.carta][t.q]
	var n: int = st.mn[t.q]
	if s == "avanti" or s == "indietro":
		_muovi(t.p, n, 1 if s == "avanti" else -1, t.p)
	else:
		_carica(t.p, s, n, "banca")

func _t_fine_round(_t: Dictionary) -> void:
	st.azione = []
	for p in st.gi:
		if p.fantasma:
			continue
		p.carta = -1
		var lim := 4 if "mappa" in p.tes else 3
		while p.mano.size() < lim:
			if p.mazzo.is_empty():
				p.mazzo = p.scarti
				p.scarti = []
				_mescola(p.mazzo)
			if p.mazzo.is_empty():
				break
			p.mano.append(p.mazzo.pop_back())
	for p in st.gi:
		if p.arr:
			_fine()
			return
	var n: int = st.gi.size()
	st.cap = (st.cap + 1) % n
	while st.gi[st.cap].fantasma:
		st.cap = (st.cap + 1) % n
	_ev("capitano", {"p": st.cap})
	st.pila.append({"k": "round"})

func _fine() -> void:
	st.finita = true
	st.fase = "fine"
	var cl := []
	for i in st.gi.size():
		var p: Dictionary = st.gi[i]
		cl.append({"p": i, "casella": punti_casella(p), "oro": quanti(p, "oro"), "tesori": punti_tesori(p), "tot": punti(p), "manca": manca(p)})
	cl.sort_custom(func(a, b): return a.tot > b.tot if a.tot != b.tot else a.manca < b.manca)
	var pos := 0
	for i in cl.size():
		if i == 0 or cl[i].tot != cl[i - 1].tot or cl[i].manca != cl[i - 1].manca:
			pos = i + 1
		cl[i].pos = pos
	st.classifica = cl
	var v := []
	for x in cl:
		if x.pos == 1:
			v.append(nome(x.p))
	_ev("fine", {})
	_cron("La corsa è finita. %s %s con %d punti!" % [" e ".join(v), "vince" if v.size() == 1 else "dividono la vittoria", cl[0].tot], cl[0].p)

# ============================================================== carico

func _carica(p: int, r: String, n: int, da: String) -> void:
	var d := dove_caricare(st.gi[p], r)
	if d.opz.is_empty():
		_ev("niente", {"p": p, "r": r})
		_cron("%s ha tutte le stive piene di %s: il carico va perso." % [nome(p), Dati.NOMI_RISORSE[r]], p)
		return
	# le stive normali vuote sono tutte uguali; la sesta no, perché si può rubare intera
	var classi := {}
	for i in d.opz:
		var s: Dictionary = st.gi[p].stive[i]
		classi["%s%d%s" % [s.r, s.n, "x" if i == 5 else ""]] = i
	if classi.size() == 1 or st.gi[p].fantasma:
		_metti(p, d.opz[0], r, n, da)
		return
	_chiedi("carica", [p], {"p": p, "r": r, "n": n, "opz": d.opz, "svuota": d.svuota, "da": da})

func _metti(p: int, i: int, r: String, n: int, da: String) -> void:
	var s: Dictionary = st.gi[p].stive[i]
	if s.n > 0:
		_ev("butta", {"p": p, "r": s.r, "n": s.n, "i": i})
		_cron("%s butta in mare %s per fare posto." % [nome(p), Dati.quanti(s.n, s.r)], p)
	st.gi[p].stive[i] = {"r": r, "n": n}
	_ev("carica", {"p": p, "r": r, "n": n, "i": i, "da": da})
	if da == "banca":
		_cron("%s carica %s." % [nome(p), Dati.quanti(n, r)], p)

# ============================================================== movimento

func _muovi(p: int, n: int, verso: int, chi: int) -> void:
	var g_: Dictionary = st.gi[p]
	_scegli_rotta(p, destinazioni(g_.c, g_.giro, n, verso), "indietro" if verso < 0 else "avanti", chi, true)

func _scegli_rotta(p: int, d: Array, motivo: String, chi: int, paga: bool) -> void:
	if d.size() == 1:
		_vai(p, d[0], motivo, paga)
	else:
		_chiedi("rotta", [chi], {"p": p, "opz": d, "motivo": motivo, "paga": paga})

func _vai(p: int, d: Dictionary, motivo: String, paga: bool) -> void:
	var g_: Dictionary = st.gi[p]
	g_.c = d.c
	g_.giro = d.giro
	_ev("mossa", {"p": p, "via": d.via, "motivo": motivo})
	if d.arr:
		g_.arr = true
		_ev("arrivo", {"p": p})
		_cron("%s entra a Port Royal! Si finisce il round e poi si contano le ricchezze." % nome(p), p)
		return
	_cron("%s %s: %s." % [nome(p), {"avanti": "avanza di %d" % (d.via.size() - 1), "indietro": "torna indietro di %d" % (d.via.size() - 1), "deriva": "va alla deriva"}[motivo], Dati.descrivi(d.c)], p)
	_spingi([{"k": "scontro", "p": p}, {"k": "paga", "p": p, "si": paga}, {"k": "covo", "p": p}])

func _t_paga(t: Dictionary) -> void:
	var p: Dictionary = st.gi[t.p]
	if not t.si or p.fantasma or p.arr:
		return
	var tp := Dati.tipo(p.c)
	if tp != "mare" and tp != "porto":
		return
	var r := "cibo" if tp == "mare" else "oro"
	var costo := Dati.costo(p.c)
	var ho := quanti(p, r)
	if ho < costo:
		if ho > 0:
			_togli(t.p, _paga_auto(p, r, ho), r, ho, false)
		_cron("%s non può pagare %s (ne ha %d): carestia!" % [nome(t.p), Dati.quanti(costo, r), ho], t.p)
		_deriva(t.p)
		return
	var con := 0
	for s in p.stive:
		if s.n > 0 and s.r == r:
			con += 1
	if con == 1 or ho == costo:
		_togli(t.p, _paga_auto(p, r, costo), r, costo, true)
	else:
		_chiedi("paga", [t.p], {"p": t.p, "r": r, "n": costo})

## Pagamento automatico: si svuotano prima le stive più scarse, così si libera posto.
static func _paga_auto(p: Dictionary, r: String, n: int) -> Dictionary:
	var l := []
	for i in p.stive.size():
		if p.stive[i].r == r and p.stive[i].n > 0:
			l.append(i)
	l.sort_custom(func(a, b): return p.stive[a].n < p.stive[b].n)
	# se una stiva ha esattamente il prezzo si usa quella
	for i in l:
		if p.stive[i].n == n:
			return {i: n}
	var q := {}
	for i in l:
		var x := mini(n, p.stive[i].n)
		if x > 0:
			q[i] = x
			n -= x
	return q

func _togli(p: int, q: Dictionary, r: String, n: int, intero: bool) -> void:
	for i in q:
		var s: Dictionary = st.gi[p].stive[int(i)]
		s.n -= int(q[i])
		if s.n <= 0:
			st.gi[p].stive[int(i)] = {"r": "", "n": 0}
	_ev("paga", {"p": p, "r": r, "n": n, "intero": intero})
	if intero:
		_cron("%s paga %s." % [nome(p), Dati.quanti(n, r)], p)

func _deriva(p: int) -> void:
	var g_: Dictionary = st.gi[p]
	if st.opz.get("deriva", "2021") == "2007":
		# 1a edizione: indietro fino alla prima casella che si può pagare per intero
		var ok := func(c: int) -> bool:
			match Dati.tipo(c):
				"mare": return quanti(g_, "cibo") >= Dati.costo(c)
				"porto": return quanti(g_, "oro") >= Dati.costo(c)
			return true
		_ev("deriva", {"p": p, "faccia": -1})
		_scegli_rotta(p, indietro_fino(g_.c, g_.giro, ok), "deriva", p, true)
		return
	var f: int = Dati.FACCE[_r(6)]
	_ev("deriva", {"p": p, "faccia": f})
	if f == 0:
		_cron("Dado della deriva: stella! %s resta dov'è." % nome(p), p)
		return
	var tp: String = "porto" if f <= 4 else ("mare" if f <= 8 else "covo")
	_cron("Dado della deriva: %d. %s torna indietro fino %s." % [f, nome(p), {"porto": "al porto precedente", "mare": "alla casella di mare precedente", "covo": "al covo precedente"}[tp]], p)
	_scegli_rotta(p, indietro_fino(g_.c, g_.giro, func(c): return Dati.tipo(c) == tp), "deriva", p, false)

func _t_covo(t: Dictionary) -> void:
	var p: Dictionary = st.gi[t.p]
	if p.arr or not (int(p.c) in st.covi) or st.mazzo_t.is_empty():
		return
	st.covi.erase(int(p.c))
	var x: String = st.mazzo_t.pop_back()
	p.tes.append(x)
	if x == "stiva6" and not p.fantasma:
		p.stive.append({"r": "", "n": 0})
	var coperto: bool = p.fantasma or not (x in Dati.POTERI)
	_ev("tesoro", {"p": t.p, "t": x, "c": int(p.c), "coperto": coperto})
	_cron("%s saccheggia il covo e trova un Tesoro%s." % [nome(t.p), " (coperto)" if coperto else ": " + Dati.NOMI_TESORI[x]], t.p)

# ============================================================== combattimento

func _t_scontro(t: Dictionary) -> void:
	var p: Dictionary = st.gi[t.p]
	if p.arr or int(p.c) == 0:
		return
	var nem := []
	for i in st.gi.size():
		if i != t.p and not st.gi[i].arr and st.gi[i].c == p.c and st.gi[i].giro == p.giro:
			nem.append(i)
	if nem.is_empty():
		return
	if nem.size() == 1:
		_battaglia(t.p, nem[0])
	else:
		_chiedi("avversario", [int(st.cap) if p.fantasma else t.p], {"p": t.p, "opz": nem})

func _battaglia(a: int, d: int) -> void:
	st.comb = {"a": a, "d": d, "pol": {}, "dado": {}, "sab": false, "vinto": -1}
	_ev("battaglia", {"a": a, "d": d})
	_cron("%s attacca %s!" % [nome(a), nome(d)], a)
	_spingi([{"k": "polvere", "x": a}, {"k": "lancio", "x": a}, {"k": "polvere", "x": d}, {"k": "lancio", "x": d}, {"k": "esito"}])

func _t_polvere(t: Dictionary) -> void:
	if st.comb.vinto >= 0:
		return
	var ho := quanti(st.gi[t.x], "polvere")
	st.comb.pol[str(t.x)] = 0
	if ho > 0:
		_chiedi("polvere", [decide(t.x, _altro(t.x))], {"p": t.x, "max": ho, "ruolo": "attacco" if t.x == st.comb.a else "difesa"})

func _altro(x: int) -> int:
	return st.comb.d if x == st.comb.a else st.comb.a

func _t_lancio(t: Dictionary) -> void:
	if st.comb.vinto >= 0:
		return
	var f: int = Dati.FACCE[_r(6)]
	st.comb.dado[str(t.x)] = f
	_ev("dado", {"p": t.x, "f": f, "pol": st.comb.pol.get(str(t.x), 0), "beth": _beth(t.x)})
	st.pila.append({"k": "dopo", "x": t.x})
	if not st.comb.sab:
		for h in [st.comb.a, st.comb.d]:
			if "sciabola" in st.gi[h].tes and not st.gi[h].fantasma:
				_chiedi("sciabola", [h], {"p": h, "di": t.x, "f": f})
				return

func _beth(x: int) -> int:
	return 2 if "beth" in st.gi[x].tes else 0

func _t_dopo(t: Dictionary) -> void:
	if int(st.comb.dado[str(t.x)]) == 0:
		st.comb.vinto = t.x

func forza(x: int) -> int:
	return int(st.comb.dado.get(str(x), 0)) + int(st.comb.pol.get(str(x), 0)) + _beth(x)

func _t_esito(_t: Dictionary) -> void:
	var a: int = st.comb.a
	var d: int = st.comb.d
	var v: int = st.comb.vinto
	var stella := v >= 0
	var fa := forza(a)
	var fd := forza(d)
	if v < 0:
		v = a if fa > fd else (d if fd > fa else -1)
	_ev("esito", {"a": a, "d": d, "v": v, "fa": fa, "fd": fd, "stella": stella})
	if v < 0:
		_cron("Pari, %d a %d: le navi si separano." % [fa, fd])
		return
	var l := d if v == a else a
	_cron(("Stella! %s vince subito la battaglia." % nome(v)) if stella else ("%s vince la battaglia %d a %d." % [nome(v), maxi(fa, fd), mini(fa, fd)]), v)
	var o := bottini(v, l)
	if o.size() > 1:
		_chiedi("bottino", [decide(v, l)], {"p": v, "l": l, "opz": o})
	else:
		_cron("Non c'è niente da prendere.", v)

## Che cosa può fare chi vince: rubare una stiva, rubare un Tesoro, rifilare una maledizione, niente.
func bottini(v: int, l: int) -> Array:
	var o := []
	var pv: Dictionary = st.gi[v]
	var pl: Dictionary = st.gi[l]
	for i in pl.stive.size():
		var s: Dictionary = pl.stive[i]
		if s.n > 0 and ((pv.fantasma and s.r != "oro") or not dove_caricare(pv, s.r).opz.is_empty()):
			o.append({"k": "stiva", "i": i, "r": s.r, "n": s.n})
	for i in pl.tes.size():
		var x: String = pl.tes[i]
		if pl.fantasma and x == "beth":
			continue
		o.append({"k": "tesoro", "i": i, "t": "" if (pl.fantasma or not (x in Dati.POTERI)) else x})
	if not pv.fantasma:
		for x in pv.tes:
			if x[0] == "m" and x != "mappa":
				o.append({"k": "maledici", "t": x})
	o.append({"k": "niente"})
	return o

func _bottino(v: int, l: int, o: Dictionary) -> void:
	var pv: Dictionary = st.gi[v]
	var pl: Dictionary = st.gi[l]
	match o.k:
		"stiva":
			var s: Dictionary = pl.stive[o.i]
			pl.stive[o.i] = {"r": "", "n": 0}
			_ev("ruba", {"v": v, "l": l, "r": s.r, "n": s.n})
			if pv.fantasma and s.r != "oro":
				_cron("Il Vascello Fantasma getta in mare %s di %s." % [Dati.quanti(s.n, s.r), nome(l)], v)
			else:
				_cron("%s ruba %s a %s." % [nome(v), Dati.quanti(s.n, s.r), nome(l)], v)
				_carica(v, s.r, s.n, "furto")
		"tesoro":
			var x: String = pl.tes[o.i]
			pl.tes.remove_at(o.i)
			pv.tes.append(x)
			if x == "stiva6":
				var con := {"r": "", "n": 0}
				if pl.stive.size() > 5:
					con = pl.stive[5]
					pl.stive.remove_at(5)
				if not pv.fantasma:
					pv.stive.append(con)
			var coperto: bool = pv.fantasma or pl.fantasma or not (x in Dati.POTERI)
			_ev("ruba", {"v": v, "l": l, "t": x, "coperto": coperto})
			_cron("%s ruba %s a %s." % [nome(v), "un Tesoro coperto" if coperto else Dati.NOMI_TESORI[x], nome(l)], v)
		"maledici":
			pv.tes.erase(o.t)
			pl.tes.append(o.t)
			_ev("ruba", {"v": l, "l": v, "t": o.t, "coperto": true, "maledici": true})
			_cron("%s rifila un Tesoro maledetto a %s!" % [nome(v), nome(l)], v)
		_:
			_cron("%s lascia andare %s." % [nome(v), nome(l)], v)

# ============================================================== Vascello Fantasma

func _t_fantasma(t: Dictionary) -> void:
	var f: Dictionary = st.gi[t.p]
	if f.arr:
		return
	var verso := verso_fantasma(t.p)
	if verso != 0:
		_muovi(t.p, st.mn[t.q], verso, st.cap)
	else:
		_chiedi("fantasma", [st.cap], {"p": t.p, "n": st.mn[t.q]})

## 1 avanti se è da solo ultimo, -1 indietro se è da solo in testa, 0 = decide il Capitano.
func verso_fantasma(i: int) -> int:
	var mf := manca(st.gi[i])
	var davanti := 0
	var pari := 0
	var dietro := 0
	for j in st.gi.size():
		if j == i:
			continue
		var x := manca(st.gi[j])
		if x < mf:
			davanti += 1
		elif x > mf:
			dietro += 1
		else:
			pari += 1
	if pari == 0 and davanti == 0:
		return -1
	if pari == 0 and dietro == 0:
		return 1
	return 0

# ============================================================== risposte

## Applica la decisione di un giocatore. Ritorna "" se valida, altrimenti il motivo del rifiuto.
func rispondi(r: Dictionary) -> String:
	var q: Dictionary = st.richiesta
	if q.is_empty():
		return "Nessuna decisione in corso."
	var gi: int = int(r.get("g", q.chi[0]))
	if not (gi in q.chi):
		return "Non tocca a te."
	match q.tipo:
		"dadi":
			st.richiesta = {}
			_metti_dadi(bool(r.get("scambia", false)))
		"carta":
			var c := int(r.get("c", -1))
			var p: Dictionary = st.gi[gi]
			if not (c in p.mano):
				return "Questa carta non è nella tua mano."
			p.mano.erase(c)
			p.carta = c
			p.scarti.append(c)
			q.chi.erase(gi)
			_ev("scelta", {"p": gi})
			if not q.chi.is_empty():
				return ""
			st.richiesta = {}
			var l := []
			for i in ordine():
				l.append({"k": "turno", "p": i})
			for i in st.gi.size():
				if st.gi[i].fantasma:
					l.append({"k": "fantasma", "p": i, "q": 0})
					l.append({"k": "fantasma", "p": i, "q": 1})
			l.append({"k": "fine_round"})
			_spingi(l)
		"rotta":
			var i := int(r.get("i", -1))
			if i < 0 or i >= q.opz.size():
				return "Rotta sconosciuta."
			st.richiesta = {}
			_vai(q.p, q.opz[i], q.motivo, q.paga)
		"carica":
			var s := int(r.get("s", -1))
			if not (s in q.opz):
				return "Non puoi caricare in questa stiva."
			st.richiesta = {}
			_metti(q.p, s, q.r, q.n, q.da)
		"paga":
			var sc: Dictionary = {}
			var tot := 0
			for k in r.get("q", {}):
				var i := int(k)
				var x := int(r.q[k])
				if x <= 0:
					continue
				if i < 0 or i >= st.gi[q.p].stive.size() or st.gi[q.p].stive[i].r != q.r or st.gi[q.p].stive[i].n < x:
					return "Pagamento non valido."
				sc[i] = x
				tot += x
			if tot == 0:
				sc = _paga_auto(st.gi[q.p], q.r, q.n)
			elif tot != q.n:
				return "Devi pagare esattamente %d." % q.n
			st.richiesta = {}
			_togli(q.p, sc, q.r, q.n, true)
		"avversario":
			var v := int(r.get("v", -1))
			if not (v in q.opz):
				return "Avversario non valido."
			st.richiesta = {}
			_battaglia(q.p, v)
		"polvere":
			var n := clampi(int(r.get("n", 0)), 0, q.max)
			st.richiesta = {}
			st.comb.pol[str(q.p)] = n
			if n > 0:
				_togli_polvere(q.p, n)
		"sciabola":
			st.richiesta = {}
			if bool(r.get("si", false)):
				st.comb.sab = true
				var f: int = Dati.FACCE[_r(6)]
				st.comb.dado[str(q.di)] = f
				_cron("%s sguaina la Sciabola di Saran: il dado di %s si tira di nuovo." % [nome(q.p), nome(q.di)], q.p)
				_ev("dado", {"p": q.di, "f": f, "pol": st.comb.pol.get(str(q.di), 0), "beth": _beth(q.di), "sciabola": true})
		"bottino":
			var i := int(r.get("i", -1))
			if i < 0 or i >= q.opz.size():
				return "Bottino sconosciuto."
			st.richiesta = {}
			_bottino(q.p, q.l, q.opz[i])
		"fantasma":
			st.richiesta = {}
			_muovi(q.p, q.n, 1 if int(r.get("verso", 1)) > 0 else -1, st.cap)
	_avanza()
	return ""

func _togli_polvere(p: int, n: int) -> void:
	var q := _paga_auto(st.gi[p], "polvere", n)
	for i in q:
		var s: Dictionary = st.gi[p].stive[i]
		s.n -= q[i]
		if s.n <= 0:
			st.gi[p].stive[i] = {"r": "", "n": 0}
	_ev("polvere", {"p": p, "n": n})
	_cron("%s usa %d Polvere da sparo." % [nome(p), n], p)
