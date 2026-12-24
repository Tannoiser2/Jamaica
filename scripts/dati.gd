class_name Dati
## Tabelle del gioco: caselle del percorso (ricavate dal tabellone, coordinate in pixel dell'originale 4961x3508),
## carte Azione, Tesori, pirati.

const W := 4961.0
const H := 3508.0

## [x, y, tipo, costo, punti, successive]. Tipi: "royal", "mare" (cibo), "porto" (dobloni), "covo" (gratis).
## Il percorso gira in senso orario; tre bivi (dopo 6, 17 e 28 dell'elenco) con un ramo corto e uno lungo.
const CASELLE := [
	[4400, 860, "royal", 0, 15, [1]],
	[4450, 1100, "mare", 2, -5, [2]],
	[4470, 1380, "mare", 3, -5, [3]],
	[4470, 1640, "mare", 2, -5, [4]],
	[4400, 1870, "covo", 0, -5, [5]],
	[4490, 2110, "porto", 3, -5, [6]],
	[4470, 2330, "porto", 5, -5, [7, 9]],
	[3950, 2450, "mare", 3, -5, [8]],             # 7: ramo corto, interno
	[3600, 2650, "mare", 4, -5, [15]],            # 8
	[4680, 2660, "mare", 2, -5, [10]],            # 9: ramo lungo, esterno
	[4510, 2900, "mare", 3, -5, [11]],            # 10
	[4270, 3060, "covo", 0, -5, [12]],            # 11
	[4100, 3270, "mare", 3, -5, [13]],            # 12
	[3790, 3320, "covo", 0, -5, [14]],            # 13
	[3500, 3310, "mare", 2, -5, [15]],            # 14
	[3250, 2960, "mare", 3, -5, [16]],            # 15
	[2950, 2960, "porto", 3, -5, [17]],           # 16
	[2620, 2830, "mare", 2, -5, [18]],            # 17
	[2300, 2920, "porto", 3, -5, [19]],           # 18
	[1960, 2900, "covo", 0, -5, [20, 22]],        # 19
	[1580, 2600, "mare", 4, -5, [21]],            # 20: ramo corto
	[1000, 2560, "mare", 4, -5, [28]],            # 21
	[1550, 3270, "mare", 3, -5, [23]],            # 22: ramo lungo
	[1290, 3290, "porto", 3, -5, [24]],           # 23
	[930, 3330, "covo", 0, -5, [25]],             # 24
	[530, 3230, "mare", 2, -5, [26]],             # 25
	[310, 3010, "mare", 3, -5, [27]],             # 26
	[440, 2600, "covo", 0, -5, [28]],             # 27
	[430, 2220, "porto", 5, -5, [29]],            # 28
	[430, 1950, "mare", 1, -5, [30]],             # 29
	[400, 1640, "porto", 5, -5, [31]],            # 30
	[410, 1260, "porto", 3, -5, [32]],            # 31
	[420, 960, "mare", 3, -5, [33, 35]],          # 32
	[1030, 800, "mare", 4, -5, [34]],             # 33: ramo corto
	[1560, 800, "mare", 4, -5, [41]],             # 34
	[200, 480, "covo", 0, -5, [36]],              # 35: ramo lungo
	[400, 200, "porto", 3, -5, [37]],             # 36
	[735, 215, "mare", 2, -5, [38]],              # 37
	[1010, 235, "mare", 1, -5, [39]],             # 38
	[1310, 460, "covo", 0, -5, [40]],             # 39
	[1660, 300, "mare", 1, -5, [41]],             # 40
	[1935, 430, "porto", 5, 2, [42]],             # 41
	[2190, 470, "mare", 2, 3, [43]],              # 42
	[2460, 530, "mare", 3, 4, [44]],              # 43
	[2690, 470, "covo", 0, 5, [45]],              # 44
	[2960, 230, "porto", 7, 6, [46]],             # 45
	[3400, 230, "mare", 2, 7, [47]],              # 46
	[3790, 250, "mare", 3, 8, [48]],              # 47
	[4220, 250, "mare", 3, 9, [49]],              # 48
	[4590, 350, "mare", 3, 10, [0]],              # 49
]

## Posto dei forzieri sui nove covi (dove il tabellone ha il segno del Tesoro).
const FORZIERI := {4: [4440, 1887], 11: [4322, 3108], 13: [3800, 3330], 19: [1975, 2950], 24: [910, 3330], 27: [425, 2625], 35: [190, 520], 39: [1320, 475], 44: [2700, 430]}

## Le 11 carte Azione, uguali per tutti: [mattina, notte].
const CARTE := [["avanti", "avanti"], ["avanti", "cibo"], ["cibo", "polvere"], ["cibo", "avanti"], ["avanti", "indietro"],
	["avanti", "polvere"], ["oro", "oro"], ["indietro", "avanti"], ["polvere", "oro"], ["oro", "avanti"], ["polvere", "cibo"]]
const NOMI_AZIONI := {"avanti": "avanti", "indietro": "indietro", "oro": "Dobloni", "cibo": "Cibo", "polvere": "Polvere"}
## «1 Doblone», «3 Dobloni», «2 Cibo»
static func quanti(n: int, r: String) -> String:
	return "1 Doblone" if r == "oro" and n == 1 else "%d %s" % [n, NOMI_RISORSE[r]]
const NOMI_RISORSE := {"oro": "Dobloni", "cibo": "Cibo", "polvere": "Polvere da sparo"}

const TESORI := ["mappa", "sciabola", "beth", "stiva6", "p3a", "p3b", "p5", "p7a", "p7b", "m2", "m3", "m4"]
const POTERI := ["mappa", "sciabola", "beth", "stiva6"]
const PUNTI_TESORO := {"p3a": 3, "p3b": 3, "p5": 5, "p7a": 7, "p7b": 7, "m2": -2, "m3": -3, "m4": -4}
const NOMI_TESORI := {"mappa": "Mappa di Morgan", "sciabola": "Sciabola di Saran", "beth": "Lady Beth", "stiva6": "Sesta stiva",
	"p3a": "Tesoro +3", "p3b": "Tesoro +3", "p5": "Tesoro +5", "p7a": "Tesoro +7", "p7b": "Tesoro +7", "m2": "Tesoro maledetto -2", "m3": "Tesoro maledetto -3", "m4": "Tesoro maledetto -4"}
const SPIEGA_TESORI := {"mappa": "Hai 4 carte in mano invece di 3.", "sciabola": "Una volta per battaglia fai ritirare un dado, il tuo o quello del nemico.",
	"beth": "Aggiungi 2 al tuo dado da combattimento.", "stiva6": "Hai una stiva in più."}

## Dado da combattimento e deriva: 0 = stella.
const FACCE := [2, 4, 6, 8, 10, 0]

const PIRATI := ["rackham", "bonny", "levasseur", "read", "bellamy", "morgan"]
const NOMI := {"rackham": "John Rackham", "bonny": "Anne Bonny", "levasseur": "Olivier Levasseur", "read": "Mary Read", "bellamy": "Samuel Bellamy", "morgan": "Henry Morgan"}
const CORTI := {"rackham": "Rackham", "bonny": "Bonny", "levasseur": "Levasseur", "read": "Read", "bellamy": "Bellamy", "morgan": "Morgan"}
const COLORI := {"rackham": Color("c22a1a"), "bonny": Color("e0a81c"), "levasseur": Color("2f8a2b"), "read": Color("8a3fae"), "bellamy": Color("2a74c4"), "morgan": Color("4a4a50")}
const NAVI := {"rackham": "Kingston", "bonny": "Revenge", "levasseur": "Vittorioso", "read": "Sirena Viola", "bellamy": "Whydah", "morgan": "Satisfaction"}

static var _prec := []
static var _dist := []

static func n() -> int:
	return CASELLE.size()

static func tipo(c: int) -> String:
	return CASELLE[c][2]

static func costo(c: int) -> int:
	return CASELLE[c][3]

static func pos(c: int) -> Vector2:
	return Vector2(CASELLE[c][0], CASELLE[c][1])

static func succ(c: int) -> Array:
	return CASELLE[c][5]

static func prec(c: int) -> Array:
	if _prec.is_empty():
		_prepara()
	return _prec[c]

## Caselle che mancano a Port Royal per la via più breve (Port Royal stessa: il giro intero).
static func dist(c: int) -> int:
	if _dist.is_empty():
		_prepara()
	return _dist[c]

static func _prepara() -> void:
	var p := []
	for i in n():
		p.append([])
	for i in n():
		for s in succ(i):
			p[s].append(i)
	_prec = p
	var d := []
	d.resize(n())
	d.fill(-1)
	var fronte := []
	for q in p[0]:
		d[q] = 1
		fronte.append(q)
	while not fronte.is_empty():
		var x: int = fronte.pop_front()
		if x == 0:
			continue
		for q in p[x]:
			if d[q] < 0:
				d[q] = d[x] + 1
				fronte.append(q)
	_dist = d

static func descrivi(c: int) -> String:
	match tipo(c):
		"mare": return "mare aperto (%d Cibo)" % costo(c)
		"porto": return "porto (%d Dobloni)" % costo(c)
		"covo": return "covo dei pirati (gratis)"
	return "Port Royal"

static func immagine_tesoro(t: String) -> String:
	return "tesoro_" + (t.substr(0, 2) if t[0] in ["p", "m"] and t != "mappa" else t)
