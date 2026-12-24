class_name IA
extends RefCounted
## I pirati del computer. Per ogni carta in mano simulano mattina e notte con i dadi del round (tutte le rotte, i pagamenti,
## il rischio di deriva, le battaglie e i covi), poi guardano la mano che resta per il round dopo, e danno un voto al risultato.
## Non sbirciano: carte in mano e Tesori coperti degli altri non vengono usati.
## Dai consigli dei giocatori in rete: riempire le stive prima di salpare quando la partenza è affollata, portare abbastanza
## cibo e dobloni per la tratta davanti, tenere almeno una stiva libera, polvere per scoraggiare gli attacchi, oro con i dadi
## alti, giro lungo dei bivi quando ci sono i covi da saccheggiare, tagliare il traguardo quando si è in vantaggio.
## I pesi sono stati messi a punto con tornei automatici (tests/torneo.gd).

const PESI := {"pos": 1.18, "oro": 1.0, "cibo": 0.65, "cibo_max": 7.0, "polv": 0.30, "polv_max": 7.0, "tes": 2.58, "vuote": 0.154, "guerra": 0.75, "danno": 0.343,
	"passo": 0.16, "vel": 3.9, "futuro": 0.55, "sigma": 1.41, "fine": 1.22, "deriva": 0.44}

const R_ID := {"oro": 1, "cibo": 2, "polvere": 3}
const R_NOME := ["", "oro", "cibo", "polvere"]
const F_ARR := [15, 10, 9, 8, 7, 6, 5, 4, 3, 2]

var m: Motore
var pesi := PESI.duplicate()
var livello := 2            # 0 mozzo, 1 pirata, 2 capitano
var caso := RandomNumberGenerator.new()
var _rounds := 8.0          # round che mancano, stimati
var _io := 0
var _occ := {}              # casella*4+giro+1 -> [indici]
var _covi := {}
var _tes_medio := 2.3
var _bat := {}              # cache del valore della battaglia
var _w_guerra := 0.75

func _init(motore: Motore, liv := 2, p := {}) -> void:
	m = motore
	livello = liv
	for k in p:
		pesi[k] = p[k]
	caso.randomize()

# ------------------------------------------------------------ preparazione della valutazione

func _prepara(gi: int) -> void:
	_io = gi
	_occ = {}
	_bat = {}
	_covi = {}
	for c in m.st.covi:
		_covi[int(c)] = true
	if m.st.mazzo_t.is_empty():
		_covi = {}
	var primo := 99
	for i in m.st.gi.size():
		var p: Dictionary = m.st.gi[i]
		primo = mini(primo, Motore.manca(p))
		if i == gi or p.arr or int(p.c) == 0:
			continue
		var k := int(p.c) * 4 + int(p.giro) + 1
		if not _occ.has(k):
			_occ[k] = []
		_occ[k].append(i)
	_rounds = maxf(0.0, float(primo) / float(pesi.vel))
	var indole := {"rackham": 1.25, "bonny": 1.1, "levasseur": 1.35, "read": 0.9, "bellamy": 0.8, "morgan": 1.0}
	_w_guerra = float(pesi.guerra) * float(indole.get(m.st.gi[gi].pir, 1.0))

## Stato leggero di un giocatore: [casella, giro, arrivato, valore tesori, stive codificate (risorsa*100+n)]
func _mini(gi: int) -> Array:
	var p: Dictionary = m.st.gi[gi]
	var s := []
	for x in p.stive:
		s.append(0 if x.n == 0 else int(R_ID[x.r]) * 100 + int(x.n))
	return [int(p.c), int(p.giro), bool(p.arr), 0.0, s]

func _somma(s: Array, r: int) -> int:
	var t := 0
	for x in s:
		if x / 100 == r:
			t += x % 100
	return t

func _voto(a: Array) -> float:
	var oro := 0
	var cibo := 0
	var polv := 0
	var vuote := 0
	for x in a[4]:
		match x / 100:
			0: vuote += 1
			1: oro += x % 100
			2: cibo += x % 100
			3: polv += x % 100
	var v: float = a[3] + float(pesi.oro) * oro
	if a[2]:
		return v + 15.0 * float(pesi.fine)
	var manca := Dati.dist(a[0]) - int(a[1]) * Dati.dist(0)
	# punteggio atteso della posizione quando la corsa finirà
	var resto := manca - float(pesi.vel) * 0.92 * _rounds
	var sg := float(pesi.sigma) * sqrt(maxf(0.0, _rounds)) + 0.25
	var ep := 0.0
	var tot := 0.0
	for k in [-1.6, -0.8, 0.0, 0.8, 1.6]:
		var peso := exp(-0.5 * k * k)
		var d := int(round(resto + k * sg))
		if _rounds > 0.3:
			d = maxi(d, 0)
		else:
			d = maxi(d, 1)
		ep += peso * (float(F_ARR[d]) if d < 10 else -5.0)
		tot += peso
	v += float(pesi.pos) * ep / tot - float(pesi.passo) * manca * minf(1.0, _rounds / 3.0)
	var futuro := clampf(_rounds / 3.0, 0.0, 1.0)
	v += futuro * float(pesi.cibo) * _satura(cibo, float(pesi.cibo_max))
	v += futuro * float(pesi.polv) * _satura(polv, float(pesi.polv_max))
	v += futuro * float(pesi.vuote) * (float(mini(vuote, 2)) + 0.3 * maxi(0, vuote - 2))
	if oro < 3 and futuro > 0.0:
		v -= futuro * 0.35 * (3 - oro)
	return v

func _satura(n: int, mx: float) -> float:
	var x := float(n)
	return x if x <= mx else mx + (x - mx) * 0.25

# ------------------------------------------------------------ simulazione di due azioni

func _simula(a: Array, az: Array, i: int) -> float:
	if i >= az.size() or a[2]:
		return _voto(a)
	var s: String = az[i][0]
	var n: int = az[i][1]
	if s == "avanti" or s == "indietro":
		var best := -1e9
		for d in Motore.destinazioni(a[0], a[1], n, 1 if s == "avanti" else -1):
			best = maxf(best, _arrivo(a, d.c, d.giro, d.arr, az, i))
		return best
	return _carico(a, int(R_ID[s]), n, az, i)

func _carico(a: Array, r: int, n: int, az: Array, i: int) -> float:
	var st: Array = a[4]
	var best := -1e9
	for k in st.size():
		if st[k] == 0:
			var b := a.duplicate()
			b[4] = st.duplicate()
			b[4][k] = r * 100 + n
			return _simula(b, az, i + 1)
	var visti := {}
	for k in st.size():
		if st[k] / 100 != r and not visti.has(st[k]):
			visti[st[k]] = true
			var b := a.duplicate()
			b[4] = st.duplicate()
			b[4][k] = r * 100 + n
			best = maxf(best, _simula(b, az, i + 1))
	return best if best > -1e8 else _simula(a, az, i + 1)

func _arrivo(a: Array, c: int, giro: int, arr: bool, az: Array, i: int, paga := true) -> float:
	var b := a.duplicate()
	b[0] = c
	b[1] = giro
	b[2] = arr
	if arr:
		return _voto(b)
	b[4] = a[4].duplicate()
	var extra := _scontro(b, c, giro)
	b[3] += extra
	if paga:
		var tp := Dati.tipo(c)
		if tp == "mare" or tp == "porto":
			var r := 2 if tp == "mare" else 1
			var costo := Dati.costo(c)
			if _somma(b[4], r) >= costo:
				_spendi(b[4], r, costo)
			else:
				return _alla_deriva(b, r, az, i)
	if _covi.has(c):
		b[3] += float(pesi.tes) if _rounds > 0.5 or true else 0.0
	return _simula(b, az, i + 1)

func _spendi(st: Array, r: int, n: int) -> void:
	for k in st.size():
		if st[k] == r * 100 + n:
			st[k] = 0
			return
	while n > 0:
		var j := -1
		for k in st.size():
			if st[k] / 100 == r and (j < 0 or st[k] < st[j]):
				j = k
		if j < 0:
			return
		var x := mini(n, st[j] % 100)
		st[j] -= x
		n -= x
		if st[j] % 100 == 0:
			st[j] = 0

func _alla_deriva(b: Array, r: int, az: Array, i: int) -> float:
	for k in b[4].size():
		if b[4][k] / 100 == r:
			b[4][k] = 0
	b[3] -= float(pesi.deriva)
	if m.st.opz.get("deriva", "2021") == "2007":
		var ok := func(c: int) -> bool:
			match Dati.tipo(c):
				"mare": return _somma(b[4], 2) >= Dati.costo(c)
				"porto": return _somma(b[4], 1) >= Dati.costo(c)
			return true
		var mx := -1e9
		for d in Motore.indietro_fino(b[0], b[1], ok):
			mx = maxf(mx, _arrivo(b, d.c, d.giro, false, az, i))
		return mx
	var tot := _simula(b, az, i + 1) / 6.0
	for t in [["porto", 2.0 / 6.0], ["mare", 2.0 / 6.0], ["covo", 1.0 / 6.0]]:
		var tp: String = t[0]
		var mx := -1e9
		for d in Motore.indietro_fino(b[0], b[1], func(c): return Dati.tipo(c) == tp):
			mx = maxf(mx, _arrivo(b, d.c, d.giro, false, az, i, false))
		tot += float(t[1]) * mx
	return tot

# ------------------------------------------------------------ battaglie

## Valore di un bottino preso da pl (per chi vince), senza guardare i Tesori coperti.
func _valore_bottino(pl: Dictionary) -> float:
	var best := 0.0
	for s in pl.stive:
		if s.n > 0:
			var x := float(s.n) * (1.0 if s.r == "oro" else float(pesi.cibo if s.r == "cibo" else pesi.polv))
			best = maxf(best, x)
	for t in pl.tes:
		if pl.fantasma and t == "beth":
			continue
		best = maxf(best, 3.4 if (t in Dati.POTERI and not pl.fantasma) else 2.2)
	return best

## Probabilità di battere chi ha forza "contro" (dado incluso) con questo bonus: [vinco, pari]
static func p_batte(bonus: int, contro: int) -> Vector2:
	var v := 0
	var q := 0
	for f in Dati.FACCE:
		if f == 0 or f + bonus > contro:
			v += 1
		elif f + bonus == contro:
			q += 1
	return Vector2(v / 6.0, q / 6.0)

## Probabilità che l'attaccante (bonus ba) vinca e che vinca il difensore (bonus bd).
static func p_attacco(ba: int, bd: int) -> Vector2:
	var va := 0.0
	var vd := 0.0
	for f in Dati.FACCE:
		if f == 0:
			va += 1.0 / 6.0
			continue
		var r := p_batte(bd, f + ba)
		vd += r.x / 6.0
		va += (1.0 - r.x - r.y) / 6.0
	return Vector2(va, vd)

func _bonus(p: Dictionary) -> int:
	return 2 if "beth" in p.tes else 0

func _scontro(b: Array, c: int, giro: int) -> float:
	if c == 0:
		return 0.0
	var k := c * 4 + giro + 1
	if not _occ.has(k):
		return 0.0
	var mia := _somma(b[4], 3)
	var chiave := k * 1000 + mia
	if _bat.has(chiave):
		return _bat[chiave]
	var best := -1e9
	for j in _occ[k]:
		best = maxf(best, _valore_battaglia(j, mia))
	_bat[chiave] = best
	return best

func _valore_battaglia(j: int, mia: int) -> float:
	var io: Dictionary = m.st.gi[_io]
	var lui: Dictionary = m.st.gi[j]
	var w := _valore_bottino(lui) * (1.0 + float(pesi.danno))
	var l := _valore_bottino(io)
	var sua := Motore.quanti(lui, "polvere")
	var best := -1e9
	for n in [0, mini(mia, 2), mini(mia, 4), mini(mia, 6), mia]:
		var p := p_attacco(n + _bonus(io), int(sua * 0.7) + _bonus(lui))
		best = maxf(best, p.x * w - p.y * l - n * float(pesi.polv))
	return best * _w_guerra + (0.6 if "sciabola" in io.tes else 0.0) - (0.6 if "sciabola" in lui.tes else 0.0)

# ------------------------------------------------------------ decisioni

func decidi(gi: int) -> Dictionary:
	var q: Dictionary = m.st.richiesta
	var r := {"g": gi}
	match q.tipo:
		"dadi":
			_prepara(gi)
			var a := _meglio(gi, q.dadi[0], q.dadi[1])
			var b := _meglio(gi, q.dadi[1], q.dadi[0])
			r.scambia = b[1] > a[1]
		"carta":
			_prepara(gi)
			r.c = _meglio(gi, m.st.mn[0], m.st.mn[1])[0]
		"rotta":
			_prepara(gi)
			r.i = _scegli_rotta(gi, q)
		"carica":
			_prepara(gi)
			var best := -1e9
			for s in q.opz:
				var a := _mini(q.p)
				a[4][s] = int(R_ID[q.r]) * 100 + int(q.n)
				var v := _simula(a, _resto(), 0) - (0.4 if s == 5 else 0.0)
				if v > best:
					best = v
					r.s = s
		"paga":
			r.q = {}
		"avversario":
			_prepara(gi)
			var best := -1e9
			for v in q.opz:
				var x := _valore_battaglia(v, Motore.quanti(m.st.gi[_io], "polvere")) if q.p == gi else (-5.0 if v == gi else float(Motore.punti_casella(m.st.gi[v])) + caso.randf())
				if x > best:
					best = x
					r.v = v
		"polvere":
			_prepara(gi)
			r.n = _polvere(q)
		"sciabola":
			r.si = _sciabola(q)
		"bottino":
			_prepara(q.p)
			r.i = _bottino(q)
		"fantasma":
			r.verso = _verso_fantasma(gi, q)
	return r

## La carta migliore con questi dadi: [carta, voto]
func _meglio(gi: int, mat: int, notte: int) -> Array:
	var mano: Array = m.st.gi[gi].mano
	var best := -1e9
	var car: int = mano[0]
	var base := _mini(gi)
	for c in mano:
		var az := [[Dati.CARTE[c][0], mat], [Dati.CARTE[c][1], notte]]
		var v := _simula(base, az, 0)
		if livello >= 2 and _rounds > 0.8 and float(pesi.futuro) > 0.0:
			v += float(pesi.futuro) * _mano_dopo(base, mano, c)
		if livello == 0:
			v += caso.randfn(0.0, 3.5)
		elif livello == 1:
			v += caso.randfn(0.0, 1.8)
		if v > best:
			best = v
			car = c
	return [car, best]

## Quanto varrà la mano senza la carta c: la seconda migliore, giocata con dadi medi, rispetto allo stare fermi.
var _cache_mano := {}
func _mano_dopo(base: Array, mano: Array, c: int) -> float:
	var v0 := _voto(base)
	var best := -1e9
	for x in mano:
		if x == c:
			continue
		var chiave := "%d|%d|%d|%s" % [x, m.st.round, _io, str(base[4])]
		if not _cache_mano.has(chiave):
			if _cache_mano.size() > 400:
				_cache_mano = {}
			var t := 0.0
			for d in [[4, 3], [2, 5]]:
				t += _simula(base, [[Dati.CARTE[x][0], d[0]], [Dati.CARTE[x][1], d[1]]], 0) * 0.5
			_cache_mano[chiave] = t
		best = maxf(best, _cache_mano[chiave])
	return clampf(best - v0, -6.0, 8.0) if best > -1e8 else 0.0

## Azioni che mi restano in questo turno dopo quella in corso.
func _resto() -> Array:
	var a: Array = m.st.azione
	if a.size() == 2 and a[1] == 0 and a[0] == _io and int(m.st.gi[_io].carta) >= 0:
		return [[Dati.CARTE[m.st.gi[_io].carta][1], m.st.mn[1]]]
	return []

func _scegli_rotta(gi: int, q: Dictionary) -> int:
	if q.p != gi:
		return caso.randi() % q.opz.size()
	var best := -1e9
	var scelta := 0
	var a := _mini(gi)
	var az := [["", 0]] + _resto()
	for i in q.opz.size():
		var d: Dictionary = q.opz[i]
		var v := _arrivo(a, d.c, d.giro, d.arr, az, 0, q.paga)
		if v > best:
			best = v
			scelta = i
	return scelta

func _polvere(q: Dictionary) -> int:
	var x: int = q.p
	var altro: int = m._altro(x)
	var io: Dictionary = m.st.gi[x]
	var lui: Dictionary = m.st.gi[altro]
	var w := _valore_bottino(lui) * (1.0 + float(pesi.danno)) + _valore_bottino(io)
	var costo := float(pesi.polv) * clampf(_rounds / 2.0, 0.05, 1.0)
	var best := -1e9
	var n := 0
	for k in int(q.max) + 1:
		var p: Vector2
		if q.ruolo == "difesa":
			p = p_batte(k + _bonus(io), m.forza(altro))
			p.y = 1.0 - p.x - p.y
		else:
			p = p_attacco(k + _bonus(io), int(Motore.quanti(lui, "polvere") * 0.7) + _bonus(lui))
		var v := w * 0.5 * (p.x - p.y) - costo * k
		if v > best + 0.001:
			best = v
			n = k
	return n

func _sciabola(q: Dictionary) -> bool:
	var io: int = q.p
	var altro: int = m._altro(io)
	var ultimo: bool = q.di == m.st.comb.d
	var f: int = q.f
	if q.di == io:
		if f == 0:
			return false
		if ultimo:
			return m.forza(io) <= m.forza(altro)
		return f <= 4
	if f == 0:
		return true
	if ultimo:
		return m.forza(altro) >= m.forza(io)
	return f >= 8

func _bottino(q: Dictionary) -> int:
	var v: int = q.p
	var l: int = q.l
	var a := _mini(v)
	var v0 := _voto(a)
	var best := -1e9
	var scelta := 0
	for i in q.opz.size():
		var o: Dictionary = q.opz[i]
		var x := 0.0
		match o.k:
			"stiva":
				if m.st.gi[v].fantasma:
					x = float(o.n) * (1.5 if o.r == "oro" else 0.4)
				else:
					x = _carico(a, int(R_ID[o.r]), int(o.n), [["", 0]], 0) - v0
				x += float(pesi.danno) * float(o.n) * (1.0 if o.r == "oro" else 0.35)
			"tesoro":
				x = 2.4 if o.t == "" else {"stiva6": 3.2, "beth": 3.2, "sciabola": 2.8, "mappa": 3.0}[o.t] * clampf(_rounds / 4.0, 0.0, 1.0)
				if o.t == "stiva6" and m.st.gi[l].stive.size() > 5:
					var s: Dictionary = m.st.gi[l].stive[5]
					x += float(s.n) * (1.35 if s.r == "oro" else 0.4)
			"maledici":
				x = absf(float(Dati.PUNTI_TESORO.get(o.t, 0))) * (1.0 + float(pesi.danno))
			"niente":
				x = -0.1
		if x > best:
			best = x
			scelta = i
	return scelta

func _verso_fantasma(gi: int, q: Dictionary) -> int:
	var f: Dictionary = m.st.gi[q.p]
	var best := -1e9
	var verso := 1
	for v in [1, -1]:
		var x := 0.0
		for d in Motore.destinazioni(f.c, f.giro, q.n, v):
			for j in m.st.gi.size():
				var p: Dictionary = m.st.gi[j]
				if j == q.p or p.arr or p.c == 0 or p.c != d.c:
					continue
				x += -3.0 if j == gi else 2.0
			if int(d.c) in m.st.covi:
				x -= 1.0
			if d.arr:
				x -= 6.0
		x += caso.randf() * 0.5
		if x > best:
			best = x
			verso = v
	return verso
