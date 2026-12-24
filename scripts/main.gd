extends Control
## Jamaica: menu, preparazione, partita (questo schermo, computer, telefoni, online), salvataggi, replay.
## Il motore va avanti da solo fino alla prossima decisione; qui i suoi eventi diventano animazioni una dopo l'altra
## e, finite quelle, si chiede la decisione a chi tocca.

const LIVELLI := ["Mozzo", "Pirata", "Capitano"]
const VELOCITA := [["Lenta", 0.7], ["Normale", 1.0], ["Rapida", 2.0], ["Lampo", 4.5]]

var rete: Rete
var suoni: Suoni
var mondo: Mondo3D
var ui: Control                # tutto ciò che sta sopra la mappa
var m: Motore
var ia := {}                   # g -> IA
var posti := []                # un posto per giocatore: {pir, chi, uid, nome, liv}. chi: schermo, computer, telefono, online, no, fantasma
var opz := {"deriva": "2021", "fantasma": false, "liv": 2}
var modo := ""                 # locale, tv, online, ospite
var schermo := ""
var vista := []                # situazione delle stive mostrata (segue le animazioni)
var sessione := 0
var tutorial: Tutorial = null

var _coda := []
var _in_corso := false
var _evp := []                 # ultimi eventi, per ospiti e telefoni
var _visto := 0
var _attesa_ia := 0.0
var _mostrata := ""
var _ver := 0
var _vel := 1
var _chi_sotto := -1           # giocatore mostrato in basso
var _passa := -1               # con più giocatori sullo stesso schermo: chi ha già preso il posto
var _scambio := false
var _dal_alto := false

# nodi della partita
var schede := []
var lab_round: Label
var dado_m: TextureRect
var dado_n: TextureRect
var stiva: Stiva
var box_tesori: HBoxContainer
var box_mano: Control
var riquadro: PanelContainer
var riq: VBoxContainer
var sugg: Label
var sugg_box: PanelContainer
var carta_gioco: CartaMano
var batt: Battaglia
## Da ospite: a quale richiesta del tavolo sta rispondendo (chi ospita scarta le risposte vecchie)
var _ch := ""
var avviso: Label
var avviso_box: PanelContainer
var finestra: Control
var diario := []
var fondo: Control
var lab_fondo: Label

func _ready() -> void:
	Tema.carica()
	theme = Tema.tema
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mondo = Mondo3D.new()
	mondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(mondo)
	mondo.opzione_toccata.connect(_opzione_mappa)
	mondo.nave_toccata.connect(func(p): if schermo == "partita": _dettagli(p))
	mondo.casella_sopra.connect(_casella_sopra)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	suoni = Suoni.new()
	add_child(suoni)
	resized.connect(_ridimensiona)
	_menu()
	var par = rete.parametri()
	if par.has("s"):
		_chiedi_codice(str(par.s))

func _pulisci() -> void:
	sessione += 1
	_coda = []
	_in_corso = false
	_mostrata = ""
	for c in ui.get_children():
		c.queue_free()
	finestra = null
	schede = []
	riquadro = null
	carta_gioco = null
	batt = null
	lab_round = null
	stiva = null
	box_mano = null
	avviso = null
	sugg = null
	fondo = null
	mondo.evidenzia([])
	mondo.attivo = -1

func _pieno(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

func _spazio(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

# ============================================================== menu

func _menu() -> void:
	if tutorial:
		tutorial.queue_free()
		tutorial = null
	schermo = "menu"
	m = null
	_pulisci()
	# sullo sfondo il tabellone vero, con le navi alla partenza, che gira piano
	var gg := []
	for p in Dati.PIRATI:
		gg.append({"pir": p})
	var finto := Motore.nuova({}, gg, 5)
	var dove := [47, 42, 31, 23, 14, 2]
	for i in 6:
		finto.st.gi[i].c = dove[i]
	mondo.replay = {}
	mondo.prepara(finto)
	mondo.notte(false)
	mondo.margini = Vector4(640, 0, 0, 0)
	mondo.vista_iniziale()
	mondo.pitch = deg_to_rad(38)
	mondo.dist *= 0.80
	mondo.gira_menu = true
	var c := VBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	c.offset_left = 50
	c.offset_right = 650
	c.add_theme_constant_override("separation", 10)
	ui.add_child(c)
	var lg := Tema.icona("logo", 200)
	lg.custom_minimum_size = Vector2(600, 196)
	c.add_child(lg)
	var st := Tema.chiara("La Grande Sfida di Port Royal", 32, Tema.ORO, Tema.titolo())
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(st)
	c.add_child(_spazio(6))
	for v in [["Gioca su questo schermo", _preparazione.bind("locale")], ["TV e telefoni", _preparazione.bind("tv")], ["Apri una partita online", _preparazione.bind("online")],
			["Entra in una partita online", _chiedi_codice.bind("")], ["Riprendi la partita salvata", _riprendi], ["Tutorial: la prima traversata", _avvia_tutorial], ["Regolamento", _regolamento.bind("")]]:
		var b := Tema.pulsante(v[0], 30, 560, 70)
		b.pressed.connect(v[1])
		c.add_child(b)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(h)
	var fs := Tema.pulsante("Schermo intero", 22, 240, 54)
	fs.pressed.connect(_schermo_intero)
	h.add_child(fs)
	h.add_child(_bottone_suoni(22, 240, 54))
	var n := Tema.chiara("Gioco di Bruno Cathala, Malcolm Braff e Sébastien Pauchon, illustrato da Mathieu Leyssenne", 17, Color(1, 0.93, 0.8))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(n)

func _bottone_suoni(f := 20, w := 140.0, h := 46.0) -> Button:
	var b := Tema.pulsante("Suoni: " + ("sì" if suoni.attivi else "no"), f, w, h)
	b.pressed.connect(func():
		suoni.attiva(not suoni.attivi)
		b.text = "Suoni: " + ("sì" if suoni.attivi else "no"))
	return b

func _schermo_intero() -> void:
	if OS.has_feature("web"):
		rete.schermo_intero()
	else:
		var mo := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mo == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

# ============================================================== preparazione

func _preparazione(mo: String) -> void:
	modo = mo
	schermo = "preparazione"
	_pulisci()
	posti = []
	for i in 6:
		var chi := "computer" if i < 4 else "no"
		if i == 0:
			chi = "telefono" if mo == "tv" else "schermo"
		elif i < 4 and mo == "tv":
			chi = "telefono"
		elif i == 1 and mo == "online":
			chi = "online"
		posti.append({"pir": Dati.PIRATI[i], "chi": chi, "uid": "", "nome": Dati.CORTI[Dati.PIRATI[i]]})
	if mo in ["tv", "online"]:
		rete.avvia()
	_schermata_preparazione()

func _schermata_preparazione() -> void:
	_pulisci()
	var velo := ColorRect.new()
	velo.color = Color(0.05, 0.03, 0.02, 0.62)
	ui.add_child(_pieno(velo))
	var cc := CenterContainer.new()
	ui.add_child(_pieno(cc))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	cc.add_child(h)
	var pa := PanelContainer.new()
	pa.custom_minimum_size = Vector2(1060, 0)
	h.add_child(pa)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	pa.add_child(v)
	v.add_child(Tema.etichetta({"locale": "Gioca su questo schermo", "tv": "TV e telefoni", "online": "Partita online"}[modo], 48, Tema.ROSSO, Tema.titolo()))
	v.add_child(Tema.etichetta("Da 2 a 6 pirati. Scegli chi comanda ogni nave.", 24, Tema.INCHIOSTRO, null, true, 600))
	var scelte := [["schermo", "Questo schermo"], ["computer", "Computer"], ["no", "Resta in porto"]]
	if modo == "tv":
		scelte = [["telefono", "Telefono"], ["computer", "Computer"], ["schermo", "Questo schermo"], ["no", "Resta in porto"]]
	elif modo == "online":
		scelte = [["schermo", "Questo schermo"], ["online", "Un amico online"], ["computer", "Computer"], ["no", "Resta in porto"]]
	for i in posti.size():
		var q: Dictionary = posti[i]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		v.add_child(r)
		var at := AtlasTexture.new()
		at.atlas = Tema.img("dorso_" + q.pir)
		at.region = Rect2(0, 0, 760, 349)
		var im := TextureRect.new()
		im.texture = at
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		im.custom_minimum_size = Vector2(216, 92)
		im.modulate = Color(0.5, 0.5, 0.5) if q.chi == "no" else Color.WHITE
		r.add_child(im)
		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(290, 60)
		ob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ob.focus_mode = Control.FOCUS_NONE
		for s in scelte:
			ob.add_item(s[1])
			if s[0] == q.chi:
				ob.selected = ob.item_count - 1
		ob.item_selected.connect(func(k):
			q.chi = scelte[k][0]
			q.uid = ""
			im.modulate = Color(0.5, 0.5, 0.5) if q.chi == "no" else Color.WHITE
			_aggiorna_preparazione())
		r.add_child(ob)
		var le := LineEdit.new()
		le.text = q.nome
		le.max_length = 14
		le.placeholder_text = "Nome del pirata"
		le.custom_minimum_size = Vector2(300, 56)
		le.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		le.text_changed.connect(func(t): q.nome = t.strip_edges() if t.strip_edges() != "" else Dati.CORTI[q.pir])
		le.name = "nome%d" % i
		r.add_child(le)
	var pb := PanelContainer.new()
	pb.custom_minimum_size = Vector2(620, 0)
	h.add_child(pb)
	var w := VBoxContainer.new()
	w.add_theme_constant_override("separation", 10)
	pb.add_child(w)
	if modo in ["tv", "online"]:
		var info := Tema.etichetta("Apro la stanza...", 24, Tema.INCHIOSTRO, null, true, 520)
		info.name = "info"
		w.add_child(info)
		var qr := QR.new()
		qr.name = "qr"
		qr.custom_minimum_size = Vector2(230, 230)
		qr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		w.add_child(qr)
	w.add_child(Tema.etichetta("Regole", 38, Tema.ROSSO, Tema.titolo()))
	w.add_child(Tema.etichetta("Se finisci nella carestia:", 22))
	var de := OptionButton.new()
	de.custom_minimum_size = Vector2(540, 56)
	de.focus_mode = Control.FOCUS_NONE
	de.add_item("Dado della deriva (2a edizione)")
	de.add_item("Torni dove puoi pagare (2007)")
	de.selected = 1 if opz.deriva == "2007" else 0
	de.item_selected.connect(func(k): opz.deriva = ["2021", "2007"][k])
	w.add_child(de)
	var fa := CheckBox.new()
	fa.text = "Vascello Fantasma"
	fa.button_pressed = opz.fantasma
	fa.toggled.connect(func(x): opz.fantasma = x; _aggiorna_preparazione())
	w.add_child(fa)
	var nf := Tema.etichetta("", 20, Color(0.38, 0.24, 0.12), null, true, 520)
	nf.name = "nota"
	w.add_child(nf)
	w.add_child(Tema.etichetta("Bravura del computer:", 22))
	var hl := HBoxContainer.new()
	w.add_child(hl)
	var bl := []
	for i in 3:
		var b := Tema.pulsante(LIVELLI[i], 22, 168, 54)
		b.toggle_mode = true
		b.button_pressed = opz.liv == i
		hl.add_child(b)
		bl.append(b)
		b.pressed.connect(func():
			opz.liv = i
			for j in 3:
				bl[j].button_pressed = j == i)
	w.add_child(_spazio(4))
	var via := Tema.pulsante("Si salpa!", 38, 540, 84)
	via.name = "via"
	via.pressed.connect(_salpa)
	w.add_child(via)
	var ind := Tema.pulsante("Indietro", 22, 200, 52)
	ind.pressed.connect(func(): rete.chiudi(); _menu())
	w.add_child(ind)
	_aggiorna_preparazione()

func _attivi() -> Array:
	return posti.filter(func(q): return q.chi != "no")

func _aggiorna_preparazione() -> void:
	var n := _attivi().size()
	var nota: Label = ui.find_child("nota", true, false)
	if nota == null:
		return
	if n == 2:
		nota.text = "In due il Vascello Fantasma corre sempre con voi: è la regola ufficiale."
	elif n == 6:
		nota.text = "Con sei pirati non c'è posto per il Vascello Fantasma."
	else:
		nota.text = "Facoltativo da 3 a 5 pirati: più battaglie e più colpi di scena."
	var via: Button = ui.find_child("via", true, false)
	via.disabled = n < 2
	var info: Label = ui.find_child("info", true, false)
	if info == null:
		return
	if rete.codice == "":
		info.text = "Apro la stanza..." if rete.web else "Le stanze funzionano nella versione web del gioco."
		return
	info.text = ("Stanza %s. Inquadra il codice con il telefono: chi entra prende il primo posto «Telefono» libero." if modo == "tv" else "Stanza %s. Gli amici scelgono «Entra in una partita online» e scrivono il codice, oppure aprono questo link.") % rete.codice
	var dentro := []
	for q in posti:
		if q.uid != "":
			dentro.append(q.nome)
	if not dentro.is_empty():
		info.text += "\nA bordo: " + ", ".join(dentro) + "."
	for i in posti.size():
		var le: LineEdit = ui.find_child("nome%d" % i, true, false)
		if le and not le.has_focus() and le.text != posti[i].nome:
			le.text = posti[i].nome
	var qr: QR = ui.find_child("qr", true, false)
	qr.imposta(rete.qr(rete.url if modo == "tv" else rete.url.replace("telefono.html?s=", "?s=")))

func _salpa() -> void:
	var p := _attivi()
	if p.size() < 2:
		return
	var presi := p.map(func(q): return q.pir)
	if p.size() == 2 or (opz.fantasma and p.size() < 6):
		var pir := "morgan"
		if pir in presi:
			for x in Dati.PIRATI:
				if not (x in presi):
					pir = x
		p.append({"pir": pir, "chi": "fantasma", "uid": "", "nome": "Vascello Fantasma"})
	posti = p
	# i posti rimasti senza telefono o senza amico li prende il computer (chi arriva tardi può ancora subentrare)
	for q in posti:
		if q.chi in ["telefono", "online"] and q.uid == "":
			q.libero = q.chi
			q.chi = "computer"
	var gg := []
	for q in posti:
		gg.append({"pir": q.pir, "nome": q.nome, "fantasma": q.chi == "fantasma"})
	_nuova_partita(gg, opz, int(Time.get_unix_time_from_system()) ^ randi())

func _nuova_partita(gg: Array, o: Dictionary, seme: int) -> void:
	m = Motore.nuova(o, gg, seme)
	_avvia_partita(false)
	# gli eventi dell'inizio (primo tiro di dadi) si vedono come tutti gli altri
	_raccogli()
	_pubblica()

func _avvia_partita(ripresa: bool) -> void:
	schermo = "partita"
	m.foto = true
	ia = {}
	for i in posti.size():
		if posti[i].chi != "fantasma":
			ia[i] = IA.new(m, int(posti[i].get("liv", opz.get("liv", 2))))
	_evp = []
	_passa = -1
	_chi_sotto = -1
	diario = []
	for c in m.st.cronaca:
		if ripresa:
			diario.append(c)
	mondo.gira_menu = false
	mondo.replay = {}
	mondo.prepara(m)
	if m.st.mn.size() == 2:
		mondo.metti_dadi(m.st.mn, m.st.mn)
	mondo.notte(false)
	vista = m.fotografia()
	_schermo_partita()

# ============================================================== schermo della partita

func _umani_qui() -> Array:
	var l := []
	for i in posti.size():
		if _mio(i):
			l.append(i)
	return l

## Il giocatore i è comandato da chi sta davanti a questo schermo?
func _mio(i: int) -> bool:
	if modo == "ospite":
		return posti[i].uid == rete.uid and rete.uid != ""
	return posti[i].chi == "schermo"

## Il Tesoro va mostrato coperto? I poteri sono sempre scoperti; i punti li vede solo chi li ha.
func tesoro_nascosto(p: int, t: String) -> bool:
	if m.st.finita and not _in_corso:
		return false
	if posti[p].chi == "fantasma":
		return t != "beth"
	if t in Dati.POTERI:
		return false
	return not (_mio(p) and (_umani_qui().size() == 1 or _chi_sotto == p))

func _schermo_partita() -> void:
	_pulisci()
	schermo = "partita"
	var tv := _umani_qui().is_empty()
	# barra in alto
	var alto := PanelContainer.new()
	alto.add_theme_stylebox_override("panel", Tema.legno(18, 6))
	alto.set_anchors_preset(Control.PRESET_TOP_WIDE)
	alto.offset_bottom = 60
	ui.add_child(alto)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	alto.add_child(h)
	lab_round = Tema.chiara("", 28, Tema.ORO, Tema.titolo())
	lab_round.custom_minimum_size.x = 470
	h.add_child(lab_round)
	var e1 := Control.new()
	e1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e1)
	h.add_child(Tema.icona("sole", 42))
	dado_m = Tema.icona("dado_1", 42)
	h.add_child(dado_m)
	h.add_child(_largo(18))
	h.add_child(Tema.icona("luna", 42))
	dado_n = Tema.icona("dado_1", 42)
	h.add_child(dado_n)
	var e2 := Control.new()
	e2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(e2)
	var bv := Tema.pulsante("Dall'alto" if not _dal_alto else "Vista 3D", 20, 130, 46)
	bv.pressed.connect(func():
		_dal_alto = not _dal_alto
		bv.text = "Dall'alto" if not _dal_alto else "Vista 3D"
		if _dal_alto: mondo.vista_alto()
		else: mondo.vista_iniziale())
	h.add_child(bv)
	var ce := Tema.pulsante("Centra", 20, 100, 46)
	ce.pressed.connect(func():
		if _dal_alto: mondo.vista_alto()
		else: mondo.vista_iniziale())
	h.add_child(ce)
	var ve := Tema.pulsante(VELOCITA[_vel][0], 20, 120, 46)
	ve.pressed.connect(func():
		_vel = (_vel + 1) % VELOCITA.size()
		ve.text = VELOCITA[_vel][0]
		mondo.vel = VELOCITA[_vel][1])
	h.add_child(ve)
	mondo.vel = VELOCITA[_vel][1]
	h.add_child(_bottone_suoni(20, 130, 46))
	for x in [["Diario", _mostra_diario], ["Regole", _regolamento.bind("")], ["Menu", _chiedi_menu]]:
		var b := Tema.pulsante(x[0], 20, 104, 46)
		b.pressed.connect(x[1])
		h.add_child(b)
	# i pirati ai lati, senza sfondo in mezzo
	for i in m.st.gi.size():
		var s := Scheda.new()
		s.main = self
		s.p = i
		s.toccata.connect(_dettagli)
		ui.add_child(s)
		schede.append(s)
	# in basso: stiva, tesori e mano di chi gioca qui; oppure la tavola della TV
	fondo = PanelContainer.new()
	fondo.add_theme_stylebox_override("panel", Tema.legno(20, 16))
	fondo.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fondo.offset_top = -244
	fondo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.add_child(fondo)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 20)
	fondo.add_child(bh)
	if tv:
		_fondo_tv(bh)
	else:
		var sx := VBoxContainer.new()
		sx.add_theme_constant_override("separation", 6)
		bh.add_child(sx)
		box_tesori = HBoxContainer.new()
		box_tesori.custom_minimum_size.y = 58
		box_tesori.add_theme_constant_override("separation", 6)
		sx.add_child(box_tesori)
		stiva = Stiva.new()
		stiva.main = self
		stiva.custom_minimum_size = Vector2(566, 146)
		stiva.toccata.connect(_stiva_toccata)
		sx.add_child(stiva)
		box_mano = Control.new()
		box_mano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box_mano.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box_mano.resized.connect(_disponi_mano)
		bh.add_child(box_mano)
	# suggerimento sopra la mano
	sugg_box = PanelContainer.new()
	sugg_box.add_theme_stylebox_override("panel", Tema.piatto(Color(0.08, 0.045, 0.025, 0.88), Color(0.72, 0.52, 0.22), 2, 10))
	sugg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sugg_box.visible = false
	ui.add_child(sugg_box)
	sugg = Tema.etichetta("", 23, Color(1, 0.94, 0.80))
	sugg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sugg_box.add_child(sugg)
	# decisioni
	riquadro = PanelContainer.new()
	riquadro.visible = false
	ui.add_child(riquadro)
	riq = VBoxContainer.new()
	riq.add_theme_constant_override("separation", 10)
	riquadro.add_child(riq)
	# avviso: ultima riga della cronaca
	avviso_box = PanelContainer.new()
	avviso_box.add_theme_stylebox_override("panel", Tema.piatto(Color(0.08, 0.045, 0.025, 0.86), Color(0.72, 0.52, 0.22), 2, 10))
	avviso_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(avviso_box)
	avviso = Tema.etichetta("", 24, Color(1, 0.94, 0.80))
	avviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avviso_box.add_child(avviso)
	avviso_box.visible = false
	mondo.margini = Vector4(284, 62, 284, 250)
	if _dal_alto:
		mondo.vista_alto()
	else:
		mondo.vista_iniziale()
	_ridimensiona()
	_aggiorna()

func _largo(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	return c

## Riprendendo una partita la stanza risponde dopo che il tavolo è già disegnato: il codice compare allora.
var _qr_tv: QR = null
func _mostra_qr_tv() -> void:
	if is_instance_valid(_qr_tv) and rete.codice != "":
		_qr_tv.imposta(rete.qr(rete.url))

var _strisce := []
func _fondo_tv(bh: HBoxContainer) -> void:
	_strisce = []
	_qr_tv = null
	if modo == "tv":
		_qr_tv = QR.new()
		_qr_tv.custom_minimum_size = Vector2(188, 188)
		bh.add_child(_qr_tv)
		_mostra_qr_tv()
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(v)
	lab_fondo = Tema.chiara("", 26, Tema.ORO, Tema.titolo())
	v.add_child(lab_fondo)
	var hc := HBoxContainer.new()
	hc.add_theme_constant_override("separation", 14)
	hc.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(hc)
	for i in m.st.gi.size():
		if posti[i].chi == "fantasma":
			continue
		var c := CartaMano.new()
		c.attiva = false
		c.dorso = "dorso_" + str(m.st.gi[i].pir)
		c.bordo = Tema.colore(m.st.gi[i].pir)
		var lw := minf(344.0, (1850.0 - (230.0 if modo == "tv" else 0.0)) / m.st.gi.size() - 14.0)
		c.custom_minimum_size = Vector2(lw, lw * 0.474)
		c.modulate.a = 0.35
		hc.add_child(c)
		_strisce.append({"p": i, "carta": c})

func _ridimensiona() -> void:
	if schermo != "partita" or schede.is_empty():
		return
	var n := schede.size()
	var alto := 66.0
	var basso := size.y - 250.0
	var sx := int(ceil(n / 2.0))
	var h := minf(256.0, (basso - alto - 6.0 * (sx - 1)) / sx)
	for i in n:
		var s: Scheda = schede[i]
		# senso orario attorno al tavolo: a sinistra dal basso verso l'alto, poi a destra dall'alto in basso
		var a_sin := i < sx
		var riga := (sx - 1 - i) if a_sin else (i - sx)
		s.size = Vector2(272, h)
		s.position = Vector2(4 if a_sin else size.x - 276, alto + riga * (h + 6))
		s.queue_redraw()
	_metti_centro()

func _metti_centro() -> void:
	if avviso_box and is_instance_valid(avviso_box):
		avviso_box.reset_size()
		avviso_box.position = Vector2((size.x - avviso_box.size.x) * 0.5, 68)
	if sugg_box and is_instance_valid(sugg_box):
		sugg_box.reset_size()
		sugg_box.position = Vector2((size.x - sugg_box.size.x) * 0.5, 68)
	if riquadro and is_instance_valid(riquadro):
		riquadro.reset_size()
		riquadro.position = Vector2((size.x - riquadro.size.x) * 0.5, size.y - 252 - riquadro.size.y)
	if batt and is_instance_valid(batt):
		batt.position = Vector2((size.x - batt.size.x) * 0.5, 112)
	if carta_gioco and is_instance_valid(carta_gioco):
		carta_gioco.position = Vector2(size.x - 284 - carta_gioco.size.x, 74)

func _process(dt: float) -> void:
	if schermo != "partita" or m == null:
		return
	if _in_corso:
		return
	if not _coda.is_empty():
		_esegui_coda()
		return
	if finestra != null and finestra.has_meta("blocca"):
		return
	if tutorial and tutorial.blocca():
		return
	if m.st.finita:
		if _mostrata != "fine":
			_fine_partita()
		return
	if modo != "ospite":
		for g in m.in_attesa():
			if _chi(g) == "computer":
				_attesa_ia -= dt * mondo.vel
				if _attesa_ia <= 0.0:
					_attesa_ia = 0.0 if m.st.richiesta.tipo == "carta" else 0.45
					var r: Dictionary = tutorial.risposta_ia(m.st.richiesta, g) if tutorial else {}
					_applica(ia[g].decidi(g) if r.is_empty() else r)
				return
	_mostra_richiesta()

func _chi(g: int) -> String:
	return posti[g].chi

func _applica(r: Dictionary) -> String:
	var e := m.rispondi(r)
	if e != "":
		_avvisa(e)
		return e
	_mostrata = ""
	_raccogli()
	_pubblica()
	if modo != "ospite" and m.st.richiesta.get("tipo", "") in ["dadi", "carta"]:
		_salva()
	return ""

func _raccogli() -> void:
	for e in m.preleva_eventi():
		_coda.append(e)
		_evp.append(e)
	if _evp.size() > 90:
		_evp = _evp.slice(_evp.size() - 90)

# ============================================================== eventi -> animazioni

func _esegui_coda() -> void:
	_in_corso = true
	var s := sessione
	_nascondi_decisioni()
	while not _coda.is_empty():
		var e: Dictionary = _coda.pop_front()
		await _anima(e)
		if s != sessione:
			return
		if e.has("fg"):
			vista = e.fg
			_aggiorna()
		while tutorial and tutorial.blocca():
			await get_tree().process_frame
			if s != sessione:
				return
	vista = m.fotografia()
	_in_corso = false
	if carta_gioco and m.st.richiesta.get("tipo", "") in ["dadi", "carta", ""]:
		carta_gioco.queue_free()
		carta_gioco = null
	if m.st.richiesta.get("tipo", "") in ["dadi", "carta"]:
		mondo.sincronizza()
		mondo.attivo = -1
	_aggiorna()
	_pubblica()

func _pausa(t: float) -> void:
	await get_tree().create_timer(t / mondo.vel).timeout

func _anima(e: Dictionary) -> void:
	if tutorial:
		tutorial.evento(e)
	match e.k:
		"cronaca":
			diario.append({"t": e.t, "p": e.get("p", -1)})
			_avvisa(e.t)
		"round":
			mondo.notte(false)
			suoni.suona("campana", -10.0)
			for x in schede:
				x.pronta = false
			for x in _strisce:
				if is_instance_valid(x.carta):
					x.carta.dorso = "dorso_" + str(m.st.gi[x.p].pir)
					x.carta.modulate.a = 0.35
					x.carta.queue_redraw()
			_aggiorna_barra(int(e.n), int(e.cap))
		"dadi":
			suoni.suona("dadi")
			dado_m.texture = Tema.img("dado_%d" % int(e.v[0]))
			dado_n.texture = Tema.img("dado_%d" % int(e.v[1]))
			await mondo.tira_dadi(e.v)
		"mn":
			await mondo.metti_dadi(e.v, m.st.dadi if m.st.dadi.size() == 2 else e.v)
			dado_m.texture = Tema.img("dado_%d" % int(e.v[0]))
			dado_n.texture = Tema.img("dado_%d" % int(e.v[1]))
		"scelta":
			schede[e.p].pronta = true
			schede[e.p].queue_redraw()
			for x in _strisce:
				if x.p == int(e.p) and is_instance_valid(x.carta):
					x.carta.modulate.a = 1.0
		"carta":
			mondo.attivo = e.p
			suoni.suona("carta")
			_attiva(int(e.p))
			_mostra_carta(int(e.p), int(e.c), -1)
			await _pausa(0.75)
		"azione":
			mondo.attivo = e.p
			mondo.notte(int(e.q) == 1)
			if carta_gioco:
				carta_gioco.meta = int(e.q)
				carta_gioco.queue_redraw()
			for x in _strisce:
				if x.p == int(e.p) and is_instance_valid(x.carta):
					x.carta.meta = int(e.q)
					x.carta.queue_redraw()
			await _pausa(0.35)
		"carica":
			suoni.suona({"oro": "moneta", "cibo": "cibo", "polvere": "barile"}[e.r], -4.0)
			await mondo.carica(int(e.p), e.r, int(e.n), e.da == "furto")
		"butta":
			suoni.suona("tuffo", -6.0)
			await mondo.butta(int(e.p), e.r, int(e.n))
		"paga":
			suoni.suona("moneta" if e.r == "oro" else "cibo", -5.0)
			await mondo.paga(int(e.p), e.r, int(e.n))
		"mossa":
			mondo.attivo = e.p
			suoni.suona("vento" if e.motivo == "deriva" else "tuffo", -9.0)
			if posti[e.p].chi == "fantasma":
				_attiva(int(e.p))
				if carta_gioco:
					carta_gioco.queue_free()
					carta_gioco = null
			await mondo.sposta(int(e.p), e.via, e.motivo)
			await _pausa(0.15)
		"deriva":
			suoni.suona("vento")
			await mondo.tempesta(int(e.p))
			if int(e.faccia) >= 0:
				suoni.suona("dadi", -4.0)
				await mondo.dado_lotta(int(e.faccia))
				await _pausa(0.4)
		"battaglia":
			suoni.suona("campana", -6.0, 1.3)
			batt = Battaglia.new()
			batt.a = Battaglia.lato(m.st.gi[e.a], 2 if "beth" in vista[e.a].t else 0)
			batt.d = Battaglia.lato(m.st.gi[e.d], 2 if "beth" in vista[e.d].t else 0)
			batt.set_meta("a", int(e.a))
			ui.add_child(batt)
			_metti_centro()
			await mondo.affianca(int(e.a), int(e.d))
			await _pausa(0.3)
		"polvere":
			suoni.suona("barile", -6.0)
			if batt:
				(batt.a if int(e.p) == batt.get_meta("a") else batt.d).pol = int(e.n)
				batt.queue_redraw()
			mondo.scritta(mondo.navi[e.p].nodo.position, "%d Polvere" % int(e.n), Mondo3D.COL_R.polvere)
			await _pausa(0.4)
		"dado":
			suoni.suona("dadi", -3.0)
			await mondo.dado_lotta(int(e.f))
			if batt:
				var q: Dictionary = batt.a if int(e.p) == batt.get_meta("a") else batt.d
				q.dado = int(e.f)
				q.pol = int(e.pol)
				batt.queue_redraw()
			await _pausa(0.45)
		"esito":
			if batt:
				batt.vince = 2 if int(e.v) < 0 else (0 if int(e.v) == int(e.a) else 1)
				batt.stella = e.stella
				batt.queue_redraw()
			suoni.suona("cannone")
			if int(e.v) >= 0:
				await mondo.spara(int(e.v), int(e.d) if int(e.v) == int(e.a) else int(e.a), true)
			else:
				mondo.spara(int(e.a), int(e.d), false, 3)
				await mondo.spara(int(e.d), int(e.a), false, 3)
			await _pausa(0.9)
			if batt:
				batt.queue_free()
				batt = null
		"ruba":
			if e.has("r"):
				suoni.suona("moneta" if e.r == "oro" else "barile", -4.0)
				await mondo.ruba(int(e.v), int(e.l), e.r, int(e.n))
			else:
				suoni.suona("carta")
				await mondo.ruba_tesoro(int(e.v), int(e.l), e.t, e.coperto)
		"tesoro":
			suoni.suona("tesoro", -3.0)
			await mondo.tesoro(int(e.p), int(e.c), e.t, bool(e.coperto) and not (_mio(int(e.p)) and _umani_qui().size() == 1))
		"arrivo":
			suoni.suona("vittoria", -3.0)
			await mondo.festa(int(e.p))
		"niente":
			mondo.scritta(mondo.navi[e.p].nodo.position, "Stive piene!", Color(1.0, 0.6, 0.4))
			await _pausa(0.5)

func _attiva(p: int) -> void:
	for x in schede:
		x.attiva = x.p == p
		x.queue_redraw()

func _mostra_carta(p: int, c: int, meta: int) -> void:
	for x in _strisce:
		if x.p == p and is_instance_valid(x.carta):
			x.carta.dorso = ""
			x.carta.c = c
			x.carta.meta = meta
			x.carta.mn = m.st.mn
			x.carta.modulate.a = 1.0
			x.carta.queue_redraw()
	if box_mano == null:
		return
	if carta_gioco:
		carta_gioco.queue_free()
	carta_gioco = CartaMano.new()
	carta_gioco.attiva = false
	carta_gioco.c = c
	carta_gioco.meta = meta
	carta_gioco.bordo = Tema.colore(m.st.gi[p].pir)
	carta_gioco.size = Vector2(330, 156)
	ui.add_child(carta_gioco)
	_metti_centro()

func _avvisa(t: String) -> void:
	if avviso == null:
		return
	avviso.text = t
	avviso_box.visible = t != ""
	if t != "":
		sugg_box.visible = false
	_metti_centro()

func _aggiorna_barra(n: int, cap: int) -> void:
	if lab_round:
		lab_round.text = "Round %d. Capitano: %s" % [n, "Vascello Fantasma" if m.st.gi[cap].fantasma else str(m.st.gi[cap].nome)]
	for x in schede:
		x.capitano = x.p == cap
		x.queue_redraw()

func _aggiorna() -> void:
	if schermo != "partita" or m == null:
		return
	if not _in_corso:
		_aggiorna_barra(int(m.st.round), int(m.st.cap))
		if m.st.mn.size() == 2:
			dado_m.texture = Tema.img("dado_%d" % int(m.st.mn[0]))
			dado_n.texture = Tema.img("dado_%d" % int(m.st.mn[1]))
		for x in schede:
			x.pronta = m.st.fase == "carte" and posti[x.p].chi != "fantasma" and not (x.p in m.in_attesa())
			if m.st.richiesta.get("tipo", "") in ["dadi", "carta"]:
				x.attiva = false
	for x in schede:
		x.queue_redraw()
	_aggiorna_sotto()

## In basso: stiva, Tesori e mano del giocatore che sta davanti allo schermo.
func _aggiorna_sotto() -> void:
	if stiva == null:
		return
	var qui := _umani_qui()
	if not (_chi_sotto in qui):
		_chi_sotto = qui[0]
	stiva.p = _chi_sotto
	stiva.custom_minimum_size.x = maxf(566.0 if vista[_chi_sotto].s.size() > 5 else 545.0, stiva.larghezza(vista[_chi_sotto].s.size() > 5))
	stiva.queue_redraw()
	for c in box_tesori.get_children():
		c.queue_free()
	var g: Dictionary = m.st.gi[_chi_sotto]
	var pan := Tema.chiara("%s: " % g.nome, 26, Tema.ORO, Tema.titolo())
	box_tesori.add_child(pan)
	var v: Dictionary = vista[_chi_sotto]
	for t in v.t:
		var im := Tema.icona("tesoro_dorso" if tesoro_nascosto(_chi_sotto, t) else Dati.immagine_tesoro(t), 58)
		im.custom_minimum_size = Vector2(42, 58)
		box_tesori.add_child(im)
	var oro := 0
	for s in v.s:
		if s[0] == "oro":
			oro += int(s[1])
	var corsa := Motore.punti_casella({"arr": v.a, "c": v.c, "giro": v.g})
	var tes := Motore.punti_tesori({"tes": v.t})
	var so := qui.size() > 1 and _passa != _chi_sotto
	var l := Tema.chiara("Dobloni %d, corsa %d%s" % [oro, corsa, "" if so else ", Tesori %d. Totale %d" % [tes, oro + corsa + tes]], 21)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box_tesori.add_child(l)
	_disegna_mano()

func _disegna_mano() -> void:
	if box_mano == null:
		return
	for c in box_mano.get_children():
		c.queue_free()
	var g: Dictionary = m.st.gi[_chi_sotto]
	var coperta := _umani_qui().size() > 1 and _passa != _chi_sotto
	var tocca: bool = not _in_corso and m.st.richiesta.get("tipo", "") == "carta" and _chi_sotto in m.in_attesa() and not coperta
	var dadi_v: Array = m.st.mn
	if not _in_corso and m.st.richiesta.get("tipo", "") == "dadi" and _chi_sotto in m.in_attesa():
		dadi_v = [m.st.dadi[1], m.st.dadi[0]] if _scambio else m.st.dadi
	for c in g.mano:
		var x := CartaMano.new()
		x.c = c
		x.mn = dadi_v
		x.attiva = tocca
		x.bordo = Tema.colore(g.pir)
		if coperta:
			x.dorso = "dorso_" + str(g.pir)
		x.toccata.connect(_carta_toccata)
		x.sopra.connect(_carta_sopra)
		box_mano.add_child(x)
	_disponi_mano()

func _disponi_mano() -> void:
	if box_mano == null:
		return
	var l := box_mano.get_children().filter(func(c): return not c.is_queued_for_deletion())
	var n := l.size()
	if n == 0:
		return
	var w := (box_mano.size.x - 16.0 * (n - 1) - 12) / n
	var h := minf(box_mano.size.y - 14, w * 0.474)
	w = h / 0.474
	var x0 := (box_mano.size.x - w * n - 16.0 * (n - 1)) * 0.5
	for i in n:
		l[i].size = Vector2(w, h)
		l[i].position = Vector2(x0 + i * (w + 16), (box_mano.size.y - h) * 0.5 + 4)

# ============================================================== decisioni

var _carta_scelta := -1

func _nascondi_decisioni() -> void:
	if riquadro:
		riquadro.visible = false
	if sugg_box:
		sugg_box.visible = false
	mondo.evidenzia([])
	if stiva:
		stiva.scegli = []
		stiva.tolti = {}
		stiva.queue_redraw()
	_carta_scelta = -1

func _svuota_riquadro() -> void:
	for c in riq.get_children():
		riq.remove_child(c)
		c.queue_free()

func _apri_riquadro(titolo: String, testo := "") -> void:
	_svuota_riquadro()
	riquadro.visible = true
	var t := Tema.etichetta(titolo, 36, Tema.ROSSO, Tema.titolo())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riq.add_child(t)
	if testo != "":
		var l := Tema.etichetta(testo, 23, Tema.INCHIOSTRO, Tema.lungo(), true, 640)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		riq.add_child(l)

func _riga() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	riq.add_child(h)
	return h

func _suggerisci(t: String) -> void:
	if sugg == null:
		return
	sugg.text = t
	sugg_box.visible = t != ""
	avviso_box.visible = t == "" and avviso.text != "" and schermo == "partita"
	_metti_centro()

func _mostra_richiesta(forza := false) -> void:
	var q: Dictionary = m.st.richiesta
	if q.is_empty():
		return
	var mie := []
	for g in m.in_attesa():
		if _mio(g):
			mie.append(g)
	var ch := "%s|%s|%d|%d|%s" % [q.tipo, str(m.in_attesa()), int(m.st.round), int(m.st.get("nev", 0)), str(_passa)]
	if ch == _mostrata and not forza:
		return
	_mostrata = ch
	_nascondi_decisioni()
	if mie.is_empty():
		_attendi(q)
		return
	var g: int = mie[0]
	_chi_sotto = g
	# più giocatori sullo stesso schermo: prima di mostrare la mano si passa il posto
	if _umani_qui().size() > 1 and _passa != g and q.tipo in ["carta", "dadi"]:
		_aggiorna_sotto()
		_apri_riquadro("Tocca a %s" % m.st.gi[g].nome, "Gli altri guardino il mare: si scoprono le carte.")
		var b := Tema.pulsante("Eccomi!", 28, 260, 66)
		b.pressed.connect(func():
			_passa = g
			_mostra_richiesta(true))
		_riga().add_child(b)
		_metti_centro()
		return
	if _umani_qui().size() > 1 and not (q.tipo in ["carta", "dadi"]):
		_passa = -1
	_scambio = false
	_aggiorna_sotto()
	if tutorial:
		tutorial.richiesta(q, g)
	call("_q_" + q.tipo, q, g)
	_metti_centro()

func _attendi(q: Dictionary) -> void:
	_aggiorna_sotto()
	var nomi := []
	var rem := -1
	for g in m.in_attesa():
		nomi.append(str(m.st.gi[g].nome))
		if _chi(g) in ["telefono", "online"]:
			rem = g
	var che: String = {"dadi": "sistema i dadi", "carta": "sceglie la carta", "rotta": "sceglie la rotta", "carica": "sceglie la stiva", "paga": "paga", "avversario": "sceglie chi attaccare", "polvere": "carica i cannoni",
		"sciabola": "pensa alla Sciabola di Saran", "bottino": "sceglie il bottino", "fantasma": "muove il Vascello Fantasma"}[q.tipo]
	if lab_fondo and is_instance_valid(lab_fondo) and box_mano == null:
		lab_fondo.text = "%s: %s" % [", ".join(nomi), che]
	_suggerisci(("%s %s..." % [nomi[0], che]) if nomi.size() == 1 else "Scelgono la carta: %s." % ", ".join(nomi))
	if rem >= 0 and modo != "ospite":
		# se un amico non risponde, il computer può decidere per lui
		var s := sessione
		var ch := _mostrata
		await get_tree().create_timer(25.0).timeout
		if s == sessione and ch == _mostrata and not _in_corso and riquadro:
			_svuota_riquadro()
			riquadro.visible = true
			var b := Tema.pulsante("Non risponde? Decida il computer", 22, 420, 54)
			b.pressed.connect(func(): _applica(ia[rem].decidi(rem)))
			_riga().add_child(b)
			_metti_centro()

func _rispondi(r: Dictionary) -> void:
	if modo == "ospite":
		r.ch = _ch
		rete.azione("r", r)
		_nascondi_decisioni()
		_suggerisci("Scelta inviata...")
		return
	_nascondi_decisioni()
	_applica(r)

func _q_dadi(q: Dictionary, g: int) -> void:
	_apri_riquadro("Capitano, a te la bussola")
	var agg := func(): pass
	var h := _riga()
	var im := []
	var quadri := [["sole", "Mattina"], ["luna", "Notte"]]
	for i in 2:
		var v := VBoxContainer.new()
		var x := HBoxContainer.new()
		x.alignment = BoxContainer.ALIGNMENT_CENTER
		x.add_child(Tema.icona(quadri[i][0], 60))
		var d := Tema.icona("dado_1", 78)
		im.append(d)
		x.add_child(d)
		v.add_child(x)
		var l := Tema.etichetta(quadri[i][1], 24)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		h.add_child(v)
		if i == 0:
			var sc := Tema.pulsante("Scambia", 26, 170, 66)
			sc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sc.pressed.connect(func():
				_scambio = not _scambio
				suoni.suona("dadi", -8.0)
				im[0].texture = Tema.img("dado_%d" % int(q.dadi[1 if _scambio else 0]))
				im[1].texture = Tema.img("dado_%d" % int(q.dadi[0 if _scambio else 1]))
				_disegna_mano())
			h.add_child(sc)
	im[0].texture = Tema.img("dado_%d" % int(q.dadi[0]))
	im[1].texture = Tema.img("dado_%d" % int(q.dadi[1]))
	var ok := Tema.pulsante("Così va bene", 28, 260, 66)
	ok.name = "conferma"
	ok.pressed.connect(func():
		if tutorial and not tutorial.permette_dadi(_scambio):
			return
		_rispondi({"g": g, "scambia": _scambio}))
	_riga().add_child(ok)
	_suggerisci("")

func _q_carta(_q: Dictionary, _g: int) -> void:
	_suggerisci("Scegli una carta: mattina con il %d, notte con il %d." % [int(m.st.mn[0]), int(m.st.mn[1])])

func _carta_toccata(c: int) -> void:
	if m.st.richiesta.get("tipo", "") != "carta" or _in_corso or not (_chi_sotto in m.in_attesa()):
		return
	if tutorial and not tutorial.permette_carta(c):
		return
	# col dito: il primo tocco mostra dove porta la carta, il secondo la gioca
	if DisplayServer.is_touchscreen_available() and _carta_scelta != c:
		_carta_scelta = c
		for x in box_mano.get_children():
			if x is CartaMano:
				x.scelta = x.c == c
				x.queue_redraw()
		_anteprima(c, "Tocca di nuovo per giocarla. ")
		return
	suoni.suona("carta")
	var g := _chi_sotto
	_passa = -1
	_rispondi({"g": g, "c": c})

func _carta_sopra(c: int, si: bool) -> void:
	if _in_corso or box_mano == null or riquadro == null or m == null:
		return
	var t: String = m.st.richiesta.get("tipo", "")
	if not (t in ["carta", "dadi"]) or not (_chi_sotto in m.in_attesa()):
		return
	if si:
		_anteprima(c)
	elif _carta_scelta < 0:
		mondo.evidenzia([])
		if t == "carta":
			_q_carta({}, _chi_sotto)
		else:
			_suggerisci("")

## Che cosa succede giocando la carta c: testo e caselle evidenziate sulla mappa.
func _anteprima(c: int, prima := "") -> void:
	var mn: Array = m.st.mn
	if m.st.richiesta.get("tipo", "") == "dadi":
		mn = [m.st.dadi[1], m.st.dadi[0]] if _scambio else m.st.dadi
	var d := _prevedi(_chi_sotto, c, mn)
	mondo.evidenzia(d.ev)
	_suggerisci(prima + d.t)

func _prevedi(chi: int, c: int, mn: Array) -> Dictionary:
	var g: Dictionary = m.st.gi[chi]
	var a: Array = Dati.CARTE[c]
	var ev := []
	var testi := []
	var da := [{"c": int(g.c), "giro": int(g.giro), "arr": false}]
	var ris := {"oro": Motore.quanti(g, "oro"), "cibo": Motore.quanti(g, "cibo")}
	for q in 2:
		var n: int = mn[q]
		var quando := "Mattina" if q == 0 else "Notte"
		if a[q] in ["avanti", "indietro"]:
			var visti := {}
			var nuovi := []
			for x in da:
				if x.arr:
					continue
				for d in Motore.destinazioni(x.c, x.giro, n, 1 if a[q] == "avanti" else -1):
					if visti.has(d.c):
						continue
					visti[d.c] = true
					nuovi.append(d)
			var parti := []
			for d in nuovi:
				var costo := Dati.costo(d.c) if not d.arr else 0
				var r := "cibo" if Dati.tipo(d.c) == "mare" else "oro"
				var ok: bool = costo <= int(ris[r])
				var nem := 0
				for j in m.st.gi.size():
					if j != chi and int(m.st.gi[j].c) == int(d.c) and int(d.c) != 0 and int(m.st.gi[j].giro) == int(d.giro) and not m.st.gi[j].arr:
						nem += 1
				var lab := "Port Royal" if d.c == 0 else ("Covo" if Dati.tipo(d.c) == "covo" else "%d %s" % [costo, "Cibo" if r == "cibo" else "Dobloni"])
				ev.append({"c": d.c, "i": -1, "testo": quando + ": " + lab, "col": Color(0.45, 0.95, 0.4) if ok else Color(1.0, 0.32, 0.22)})
				parti.append(lab + ("" if ok else " (carestia!)") + (", battaglia" if nem > 0 else ""))
			testi.append("%s: %s di %d, %s" % [quando, a[q], n, " oppure ".join(parti) if not parti.is_empty() else "sei già arrivato"])
			da = nuovi
		else:
			testi.append("%s: carichi %d %s" % [quando, n, Dati.NOMI_RISORSE[a[q]]])
			if ris.has(a[q]):
				ris[a[q]] += n
	return {"ev": ev, "t": ". ".join(testi) + "."}

func _q_rotta(q: Dictionary, g: int) -> void:
	var l := []
	var p: Dictionary = m.st.gi[q.p]
	for i in q.opz.size():
		var d: Dictionary = q.opz[i]
		var t := "Port Royal" if d.c == 0 else ("Covo" if Dati.tipo(d.c) == "covo" else "%d %s" % [Dati.costo(d.c), "Cibo" if Dati.tipo(d.c) == "mare" else "Dobloni"])
		var ok: bool = not q.paga or p.fantasma or Dati.costo(d.c) <= Motore.quanti(p, "cibo" if Dati.tipo(d.c) == "mare" else "oro")
		l.append({"c": d.c, "i": i, "testo": t, "col": Color(0.45, 0.95, 0.4) if ok else Color(1.0, 0.32, 0.22)})
	mondo.evidenzia(l)
	var chi := "il Vascello Fantasma" if p.fantasma else "la tua nave"
	_suggerisci(("Alla deriva: scegli dove finisce %s." if q.motivo == "deriva" else "Un bivio! Tocca sulla mappa dove va %s.") % chi)

func _opzione_mappa(i: int) -> void:
	if schermo == "partita" and not _in_corso and m and m.st.richiesta.get("tipo", "") == "rotta":
		var g: int = m.in_attesa()[0]
		if _mio(g):
			if tutorial and not tutorial.permette_rotta(i):
				return
			_rispondi({"g": g, "i": i})

func _q_carica(q: Dictionary, _g: int) -> void:
	stiva.scegli = q.opz.duplicate()
	stiva.queue_redraw()
	if q.svuota:
		_suggerisci("Stive piene: quale svuoti per caricare %s?" % [Dati.quanti(int(q.n), q.r)])
	else:
		_suggerisci("Tocca la stiva dove mettere %s." % [Dati.quanti(int(q.n), q.r)])

func _q_paga(q: Dictionary, g: int) -> void:
	stiva.scegli = []
	stiva.tolti = {}
	for i in m.st.gi[q.p].stive.size():
		if m.st.gi[q.p].stive[i].r == q.r:
			stiva.scegli.append(i)
	stiva.queue_redraw()
	_apri_riquadro("Devi pagare %s" % [Dati.quanti(int(q.n), q.r)], ("Tocca la stiva da cui prenderlo" if int(q.n) == 1 else "Tocca le stive da cui prenderli, uno per volta") + ", oppure lascia fare al quartiermastro (svuota prima le stive più scarse).")
	var b := Tema.pulsante("Paga il quartiermastro", 26, 340, 62)
	b.pressed.connect(func(): _rispondi({"g": g, "q": {}}))
	_riga().add_child(b)

func _stiva_toccata(i: int) -> void:
	var q: Dictionary = m.st.richiesta
	if _in_corso or q.is_empty() or not (_chi_sotto in m.in_attesa()):
		return
	if q.tipo == "carica":
		_rispondi({"g": _chi_sotto, "s": i})
	elif q.tipo == "paga":
		if int(stiva.tolti.get(i, 0)) < int(m.st.gi[q.p].stive[i].n):
			stiva.tolti[i] = int(stiva.tolti.get(i, 0)) + 1
		var tot := 0
		for k in stiva.tolti:
			tot += stiva.tolti[k]
		suoni.suona("moneta" if q.r == "oro" else "cibo", -12.0)
		stiva.queue_redraw()
		if tot >= int(q.n):
			var s := {}
			for k in stiva.tolti:
				s[str(k)] = stiva.tolti[k]
			_rispondi({"g": _chi_sotto, "q": s})

func _q_avversario(q: Dictionary, g: int) -> void:
	_apri_riquadro("Chi attacchi?" if q.p == g else "Chi attacca il Vascello Fantasma?")
	var h := _riga()
	for v in q.opz:
		var c := VBoxContainer.new()
		var im := Tema.icona("dorso_" + str(m.st.gi[v].pir), 100)
		im.custom_minimum_size = Vector2(240, 114)
		c.add_child(im)
		var b := Tema.pulsante("Vascello Fantasma" if m.st.gi[v].fantasma else str(m.st.gi[v].nome), 24, 240, 58)
		b.pressed.connect(func(): _rispondi({"g": g, "v": v}))
		c.add_child(b)
		h.add_child(c)

func _q_polvere(q: Dictionary, g: int) -> void:
	var x: int = q.p
	var alt: int = m._altro(x)
	var bon := 2 if "beth" in m.st.gi[x].tes else 0
	_apri_riquadro("Ai cannoni!")
	var h := _riga()
	h.add_child(Tema.icona("polvere", 62))
	var meno := Tema.pulsante("-", 38, 74, 66)
	h.add_child(meno)
	var num := Tema.etichetta("0", 60, Tema.ROSSO, Tema.titolo(), false, 90)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(num)
	var piu := Tema.pulsante("+", 38, 74, 66)
	h.add_child(piu)
	var tutto := Tema.pulsante("Tutta (%d)" % int(q.max), 24, 150, 66)
	h.add_child(tutto)
	var cons := Tema.etichetta("", 24, Tema.INCHIOSTRO, Tema.lungo_g(), true, 640)
	cons.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riq.add_child(cons)
	var val := [0]
	var agg := func():
		num.text = str(val[0])
		if q.ruolo == "difesa":
			var p := IA.p_batte(val[0] + bon, m.forza(alt))
			cons.text = "%s ha fatto %d. Con %d di Polvere vinci nel %d%% dei casi." % [m.nome(alt).capitalize() if m.st.gi[alt].fantasma else m.nome(alt), m.forza(alt), val[0], int(round(p.x * 100))]
		else:
			var lui: Dictionary = m.st.gi[alt]
			var pp := Motore.quanti(lui, "polvere")
			var p := IA.p_attacco(val[0] + bon, 2 if "beth" in lui.tes else 0)
			var p2 := IA.p_attacco(val[0] + bon, pp + (2 if "beth" in lui.tes else 0))
			cons.text = "Con %d di Polvere vinci nel %d%% dei casi." % [val[0], int(round(p.x * 100))] if pp == 0 else "Con %d di Polvere vinci nel %d%% dei casi; nel %d%% se il nemico usa tutta la sua (%d)." % [val[0], int(round(p.x * 100)), int(round(p2.x * 100)), pp]
	meno.pressed.connect(func(): val[0] = maxi(0, val[0] - 1); agg.call())
	piu.pressed.connect(func(): val[0] = mini(int(q.max), val[0] + 1); agg.call())
	tutto.pressed.connect(func(): val[0] = int(q.max); agg.call())
	agg.call()
	var ok := Tema.pulsante("Fuoco!", 30, 260, 68)
	ok.pressed.connect(func(): _rispondi({"g": g, "n": val[0]}))
	_riga().add_child(ok)

func _q_sciabola(q: Dictionary, g: int) -> void:
	var suo: bool = q.di != g
	_apri_riquadro("Sciabola di Saran", "%s fatto %s. Vuoi far ritirare il dado? Il secondo tiro vale, qualunque sia." % [("Il nemico ha" if suo else "Hai"), "la stella" if int(q.f) == 0 else str(int(q.f))])
	var h := _riga()
	for x in [["Si ritira!", true], ["Va bene così", false]]:
		var b := Tema.pulsante(x[0], 26, 240, 64)
		b.pressed.connect(func(): _rispondi({"g": g, "si": x[1]}))
		h.add_child(b)

func _q_bottino(q: Dictionary, g: int) -> void:
	_apri_riquadro("Hai vinto la battaglia!" if q.p == g else "Il Vascello Fantasma ha vinto", "Scegli il bottino." if q.p == g else "Decidi tu per lui: l'oro lo carica, il resto finisce in mare.")
	var h := _riga()
	var nl := m.nome(q.l)
	for i in q.opz.size():
		var o: Dictionary = q.opz[i]
		if o.k == "niente":
			continue
		var c := VBoxContainer.new()
		c.custom_minimum_size.x = 150
		var im: TextureRect
		var t := ""
		match o.k:
			"stiva":
				im = Tema.icona(o.r, 92)
				t = "Ruba %d" % int(o.n)
			"tesoro":
				im = Tema.icona("tesoro_dorso" if o.t == "" else Dati.immagine_tesoro(o.t), 92)
				t = "Ruba"
			"maledici":
				im = Tema.icona(Dati.immagine_tesoro(o.t), 92)
				t = "Rifila"
		c.add_child(im)
		var b := Tema.pulsante(t, 24, 146, 58)
		b.pressed.connect(func(): _rispondi({"g": g, "i": i}))
		c.add_child(b)
		h.add_child(c)
	var n := Tema.pulsante("Lascia andare %s" % nl, 20, 280, 50)
	n.pressed.connect(func(): _rispondi({"g": g, "i": q.opz.size() - 1}))
	_riga().add_child(n)

func _q_fantasma(q: Dictionary, g: int) -> void:
	_apri_riquadro("Dove va il Vascello Fantasma?", "Capitano, muovilo di %d. Puoi mandarlo addosso ai tuoi rivali." % int(q.n))
	var h := _riga()
	var f: Dictionary = m.st.gi[q.p]
	for x in [["Indietro", -1], ["Avanti", 1]]:
		var b := Tema.pulsante(x[0], 28, 220, 66)
		b.pressed.connect(func(): _rispondi({"g": g, "verso": x[1]}))
		b.mouse_entered.connect(func():
			var l := []
			for d in Motore.destinazioni(f.c, f.giro, q.n, x[1]):
				l.append({"c": d.c, "i": -1, "testo": x[0], "col": Color(0.55, 1.0, 0.9)})
			mondo.evidenzia(l))
		h.add_child(b)

func _casella_sopra(c: int) -> void:
	if schermo != "partita" or _in_corso or m == null or riquadro == null:
		return
	if m.st.richiesta.get("tipo", "") in ["carta"] and _carta_scelta < 0 and not _umani_qui().is_empty() and _chi_sotto in m.in_attesa():
		if c > 0:
			var x: String = Dati.descrivi(c)
			_suggerisci("%s. %s" % [x[0].to_upper() + x.substr(1), "Chi finisce qui la corsa perde 5 punti." if Dati.CASELLE[c][4] < 0 else "Chi finisce qui la corsa guadagna %d punti." % Dati.CASELLE[c][4]])
		else:
			_q_carta({}, _chi_sotto)

# ============================================================== finestre

func _chiudi_finestra() -> void:
	if finestra:
		finestra.queue_free()
		finestra = null

func _apri_finestra(titolo: String, larg := 820.0, blocca := true) -> VBoxContainer:
	_chiudi_finestra()
	var velo := ColorRect.new()
	velo.color = Color(0.03, 0.02, 0.01, 0.55)
	ui.add_child(_pieno(velo))
	if blocca:
		velo.set_meta("blocca", true)
	finestra = velo
	var c := CenterContainer.new()
	velo.add_child(_pieno(c))
	var p := PanelContainer.new()
	p.custom_minimum_size.x = larg
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var t := Tema.etichetta(titolo, 44, Tema.ROSSO, Tema.titolo())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	return v

func _bottoni(v: VBoxContainer, l: Array) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	for x in l:
		var b := Tema.pulsante(x[0], 26, 230, 64)
		b.pressed.connect(x[1])
		h.add_child(b)

func _chiedi_menu() -> void:
	var v := _apri_finestra("Lasciare la partita?")
	v.add_child(Tema.etichetta("La partita è salvata: dal menu puoi riprenderla quando vuoi.", 26, Tema.INCHIOSTRO, Tema.lungo(), true, 640))
	_bottoni(v, [["Torna al menu", func(): _salva(); rete.chiudi(); mondo.ferma_replay_se(); _menu()], ["Continua", _chiudi_finestra]])

func _mostra_diario() -> void:
	var v := _apri_finestra("Diario di bordo", 1120.0, false)
	var per := int((size.y - 330.0) / 38.0)
	# si apre sulle ultime righe; «Prima» torna indietro di una pagina piena
	var da := [maxi(0, diario.size() - per)]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.custom_minimum_size.y = per * 37
	v.add_child(box)
	var riempi := func():
		for c in box.get_children():
			c.queue_free()
		for k in range(da[0], mini(diario.size(), da[0] + per)):
			var d: Dictionary = diario[k]
			var h := HBoxContainer.new()
			var q := ColorRect.new()
			q.custom_minimum_size = Vector2(16, 26)
			q.color = Tema.colore(m.st.gi[d.p].pir) if int(d.p) >= 0 else Color(0, 0, 0, 0)
			h.add_child(q)
			h.add_child(Tema.etichetta(d.t, 23, Tema.INCHIOSTRO, Tema.lungo_g() if d.t.begins_with("Round") else Tema.lungo()))
			box.add_child(h)
	riempi.call()
	_bottoni(v, [["Prima", func(): da[0] = maxi(0, da[0] - per); riempi.call()], ["Dopo", func(): da[0] = mini(maxi(0, diario.size() - per), da[0] + per); riempi.call()], ["Chiudi", _chiudi_finestra]])

func _dettagli(p: int) -> void:
	if finestra != null or m == null:
		return
	var g: Dictionary = m.st.gi[p]
	var v := _apri_finestra("Vascello Fantasma" if g.fantasma else str(g.nome), 860.0, false)
	var im := Tema.icona("dorso_" + str(g.pir), 180)
	im.custom_minimum_size = Vector2(400, 190)
	v.add_child(im)
	var vi: Dictionary = vista[p]
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 26)
	v.add_child(h)
	for r in ["oro", "cibo", "polvere"]:
		var n := 0
		for s in vi.s:
			if s[0] == r:
				n += int(s[1])
		var x := HBoxContainer.new()
		x.add_child(Tema.icona(r, 58))
		x.add_child(Tema.etichetta(str(n), 40, Tema.INCHIOSTRO, Tema.titolo()))
		h.add_child(x)
	if not vi.t.is_empty():
		var ht := HBoxContainer.new()
		ht.alignment = BoxContainer.ALIGNMENT_CENTER
		ht.add_theme_constant_override("separation", 12)
		v.add_child(ht)
		for t in vi.t:
			var cop := tesoro_nascosto(p, t)
			var c := VBoxContainer.new()
			c.custom_minimum_size.x = 190
			var it := Tema.icona("tesoro_dorso" if cop else Dati.immagine_tesoro(t), 150)
			c.add_child(it)
			c.add_child(Tema.etichetta("Tesoro coperto" if cop else (Dati.NOMI_TESORI[t] + (". " + Dati.SPIEGA_TESORI[t] if Dati.SPIEGA_TESORI.has(t) else "")), 19, Tema.INCHIOSTRO, Tema.lungo(), true, 190))
			ht.add_child(c)
	var dove := "È arrivato a Port Royal." if vi.a else "Si trova in: %s. Mancano %d caselle al traguardo per la via più breve." % [Dati.descrivi(vi.c), Motore.manca({"arr": vi.a, "c": vi.c, "giro": vi.g})]
	var l := Tema.etichetta(dove, 24, Tema.INCHIOSTRO, Tema.lungo(), true, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	_bottoni(v, [["Vai alla nave", func(): _chiudi_finestra(); mondo.inquadra(p)], ["Chiudi", _chiudi_finestra]])

func _regolamento(cap := "") -> void:
	var r := Regolamento.new()
	add_child(_pieno(r))
	if cap != "":
		r.apri(cap)

# ============================================================== fine partita e replay

func _fine_partita() -> void:
	_mostrata = "fine"
	_nascondi_decisioni()
	_avvisa("")
	mondo.attivo = -1
	mondo.notte(false)
	_salva()
	_pubblica()
	_aggiorna()
	var qui := _umani_qui()
	var vinto: bool = qui.is_empty() or m.st.classifica.any(func(c): return c.pos == 1 and int(c.p) in qui)
	suoni.suona("vittoria" if vinto else "sconfitta")
	if tutorial:
		tutorial.fine()
	_finestra_classifica()

func _finestra_classifica() -> void:
	var primi: Array = m.st.classifica.filter(func(c): return c.pos == 1)
	var nomi: Array = primi.map(func(c): return "Vascello Fantasma" if m.st.gi[c.p].fantasma else str(m.st.gi[c.p].nome))
	var v := _apri_finestra(("Vince %s!" % nomi[0]) if nomi.size() == 1 else "Vittoria divisa: %s!" % " e ".join(nomi), 1180.0, false)
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(g)
	for t in ["", "", "Pirata", "Corsa", "Dobloni", "Tesori", "Punti"]:
		g.add_child(Tema.etichetta(t, 24, Color(0.42, 0.25, 0.12), null, false, 90 if t != "" else 0))
	for c in m.st.classifica:
		var p: Dictionary = m.st.gi[c.p]
		g.add_child(Tema.etichetta(str(int(c.pos)), 44, Tema.ROSSO, Tema.titolo(), false, 40))
		var im := Tema.icona("dorso_" + str(p.pir), 72)
		im.custom_minimum_size = Vector2(152, 72)
		g.add_child(im)
		g.add_child(Tema.etichetta("Vascello Fantasma" if p.fantasma else str(p.nome), 30, Tema.INCHIOSTRO, null, false, 230))
		for k in ["casella", "oro", "tesori"]:
			g.add_child(Tema.etichetta(str(int(c[k])), 32, Tema.INCHIOSTRO, Tema.titolo(), false, 90))
		g.add_child(Tema.etichetta(str(int(c.tot)), 44, Tema.ROSSO, Tema.titolo(), false, 90))
	_bottoni(v, [["Rivedi la corsa", _avvia_replay], ["Menu", func(): rete.chiudi(); _menu()]])

func _avvia_replay() -> void:
	_chiudi_finestra()
	_avvisa("")
	mondo.avvia_replay(m)
	mondo.replay_vel = 1.0
	_svuota_riquadro()
	riquadro.visible = true
	var h := _riga()
	h.add_child(Tema.etichetta("La corsa di fila", 30, Tema.ROSSO, Tema.titolo()))
	for x in [["Piano", 0.5], ["Normale", 1.0], ["Svelto", 2.0]]:
		var b := Tema.pulsante(x[0], 22, 130, 54)
		b.pressed.connect(func(): mondo.replay_vel = x[1])
		h.add_child(b)
	var f := Tema.pulsante("Classifica", 22, 170, 54)
	f.pressed.connect(func():
		mondo.ferma_replay()
		riquadro.visible = false
		_finestra_classifica())
	h.add_child(f)
	_metti_centro()

# ============================================================== salvataggi

func _salva() -> void:
	if m == null or modo == "ospite" or tutorial:
		return
	var st := m.st.duplicate()
	st.eventi = []
	var j := JSON.stringify({"st": st, "posti": posti, "opz": opz, "modo": modo, "codice": rete.codice})
	rete.salva("jam_partita", j)
	if modo in ["tv", "online"]:
		rete.salva_stanza(j)
	if m.st.richiesta.get("tipo", "") == "dadi" or m.st.finita:
		rete.salva_remoto(j)

func _riprendi() -> void:
	var j := rete.carica("jam_partita")
	if j == "":
		_messaggio("Cerco la partita salvata in rete..." if rete.web else "Non c'è nessuna partita salvata.")
		rete.chiedi_remoto()
		return
	_carica(j)

func _carica(j: String) -> void:
	var d = JSON.parse_string(j)
	if not d is Dictionary or not d.has("st"):
		_messaggio("Il salvataggio non si legge.")
		return
	d = Motore.interi(d)
	m = Motore.new(d.st)
	posti = d.posti
	opz = d.opz
	modo = d.modo
	if modo in ["tv", "online"]:
		rete.avvia(d.get("codice", ""))
	_avvia_partita(true)
	_pubblica()

func _messaggio(t: String) -> void:
	var p := PanelContainer.new()
	p.add_child(Tema.etichetta(t, 26, Tema.INCHIOSTRO, null, true, 520))
	ui.add_child(p)
	p.reset_size()
	p.position = Vector2((size.x - p.size.x) * 0.5 + 300, 60)
	get_tree().create_timer(4.0).timeout.connect(func(): if is_instance_valid(p): p.queue_free())

# ============================================================== rete: telefoni e ospiti

func _evento_rete(e: Dictionary) -> void:
	match e.e:
		"stanza":
			_aggiorna_preparazione()
			_mostra_qr_tv()
			_pubblica()
		"entra":
			_entra_posto(str(e.uid), str(e.get("nome", "")))
		"azione":
			_azione_remota(str(e.uid), e.get("p", "{}"))
		"stato":
			if modo == "ospite":
				_stato_ospite(str(e.j))
		"salvataggio":
			if schermo == "menu":
				if str(e.get("j", "")) != "":
					_carica(str(e.j))
				else:
					_messaggio("Non c'è nessuna partita salvata.")
		"errore":
			_messaggio("Rete: " + str(e.get("msg", "")))

func _entra_posto(uid: String, nome: String) -> void:
	if modo not in ["tv", "online"]:
		return
	nome = nome.strip_edges().substr(0, 14)
	var tipo := "telefono" if modo == "tv" else "online"
	var i := -1
	for k in posti.size():
		if posti[k].uid == uid:
			i = k
	if i < 0:
		for k in posti.size():
			if posti[k].chi == tipo and posti[k].uid == "":
				i = k
				break
	if i < 0:
		for k in posti.size():
			if posti[k].get("libero", "") == tipo and posti[k].uid == "":
				i = k
				posti[k].chi = tipo
				_mostrata = ""
				break
	if i < 0:
		_pubblica()
		return
	posti[i].uid = uid
	if nome != "":
		posti[i].nome = nome
		if m and schermo == "partita":
			m.st.gi[i].nome = nome
			_aggiorna()
	_aggiorna_preparazione()
	_pubblica()

func _azione_remota(uid: String, p) -> void:
	if modo == "ospite" or m == null or schermo != "partita":
		return
	var r = JSON.parse_string(str(p)) if p is String else p
	if not r is Dictionary:
		return
	var g := int(r.get("g", -1))
	if g < 0 or g >= posti.size() or posti[g].uid != uid or not (g in m.in_attesa()):
		return
	# le mosse vecchie rimaste nella stanza non valgono: ognuna dice a quale richiesta risponde
	if str(r.get("ch", "")) != _chiave():
		return
	_applica(r)

func _chiave() -> String:
	var q: Dictionary = m.st.richiesta
	# per la carta (tutti insieme) la chiave non cambia mentre gli altri scelgono
	return "%s|%d|%d" % [q.get("tipo", ""), int(m.st.round), 0 if q.get("tipo", "") == "carta" else int(m.st.get("nev", 0))]

## Stato per telefoni e ospiti. "pronto" dice che le animazioni sul tavolo sono finite: solo allora si decide.
func _pubblica() -> void:
	if modo not in ["tv", "online"] or rete.codice == "":
		return
	_ver += 1
	if m == null or schermo != "partita":
		rete.stato({"v": _ver, "attesa": true, "modo": modo, "posti": posti})
		return
	var st := m.st.duplicate()
	st.eventi = []
	st.replay = m.st.replay if m.st.finita else []
	st.cronaca = m.st.cronaca.slice(maxi(0, m.st.cronaca.size() - 12))
	rete.stato({"v": _ver, "modo": modo, "posti": posti, "opz": opz, "st": st, "ev": _evp if modo == "online" else [], "ch": _chiave(), "pronto": not _in_corso and _coda.is_empty(), "aiuti": _aiuti()})

## Per il telefono: probabilità di battaglia già calcolate.
func _aiuti() -> Dictionary:
	var q: Dictionary = m.st.richiesta
	if modo == "tv" and q.get("tipo", "") == "carta":
		var d := {}
		for g in q.chi:
			if posti[g].chi == "telefono":
				for c in m.st.gi[g].mano:
					d["%d_%d" % [g, c]] = _prevedi(g, c, m.st.mn).t
		return {"carte": d}
	if q.get("tipo", "") == "rotta":
		var l := []
		var g: Dictionary = m.st.gi[q.p]
		for o in q.opz:
			var t: String = "Port Royal" if o.c == 0 else Dati.descrivi(o.c)
			if o.via.size() > 1:
				for b in [[7, 8], [20, 21], [33, 34]]:
					if o.via.any(func(x): return int(x) in b):
						t += ", ramo corto"
				for b in [[9, 14], [22, 27], [35, 40]]:
					if o.via.any(func(x): return int(x) >= b[0] and int(x) <= b[1]):
						t += ", ramo lungo"
			if int(o.c) in m.st.covi:
				t += ", con il forziere"
			if q.paga and not g.fantasma and not o.arr and Dati.costo(o.c) > Motore.quanti(g, "cibo" if Dati.tipo(o.c) == "mare" else "oro"):
				t += ": carestia!"
			l.append(t[0].to_upper() + t.substr(1))
		return {"rotte": l}
	if q.get("tipo", "") != "polvere":
		return {}
	var x: int = q.p
	var alt: int = m._altro(x)
	var bon := 2 if "beth" in m.st.gi[x].tes else 0
	var l := []
	for n in int(q.max) + 1:
		if q.ruolo == "difesa":
			l.append(int(round(IA.p_batte(n + bon, m.forza(alt)).x * 100)))
		else:
			l.append(int(round(IA.p_attacco(n + bon, 2 if "beth" in m.st.gi[alt].tes else 0).x * 100)))
	return {"p": l, "contro": m.forza(alt) if q.ruolo == "difesa" else -1, "nemico": m.nome(alt), "sua": Motore.quanti(m.st.gi[alt], "polvere")}

func _chiedi_codice(cod := "") -> void:
	var v := _apri_finestra("Entra in una partita", 640.0)
	var a := LineEdit.new()
	a.placeholder_text = "Codice di 4 lettere"
	a.max_length = 4
	a.text = cod
	a.custom_minimum_size = Vector2(420, 62)
	a.alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := LineEdit.new()
	b.placeholder_text = "Il tuo nome"
	b.max_length = 14
	b.text = rete.carica("jam_nome")
	b.custom_minimum_size = Vector2(420, 62)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	_bottoni(v, [["Sali a bordo", func():
		var c := a.text.strip_edges().to_upper()
		var n := b.text.strip_edges()
		if c.length() == 4:
			rete.salva("jam_nome", n)
			_entra_online(c, n if n != "" else "Pirata")], ["Indietro", _chiudi_finestra]])

func _entra_online(cod: String, nome: String) -> void:
	modo = "ospite"
	m = null
	_visto = 0
	rete.entra(cod, nome)
	var v := _apri_finestra("Stanza %s" % cod, 700.0)
	v.add_child(Tema.etichetta("Sei a bordo. Aspetta che chi ha aperto la partita dia il via.", 26, Tema.INCHIOSTRO, Tema.lungo(), true, 560))
	_bottoni(v, [["Esci", func(): rete.chiudi(); _menu()]])

func _stato_ospite(j: String) -> void:
	var d = JSON.parse_string(j)
	if not d is Dictionary:
		return
	d = Motore.interi(d)
	if d.get("attesa", false):
		posti = d.posti
		if schermo == "partita":
			_menu()
			modo = "ospite"
		return
	if not d.has("st"):
		return
	posti = d.posti
	opz = d.opz
	_ch = str(d.get("ch", ""))
	var nuovo := m == null or schermo != "partita" or int(d.st.round) < int(m.st.round)
	if nuovo:
		m = Motore.new(d.st)
		_visto = int(d.st.get("nev", 0))
		_avvia_partita(true)
	else:
		m.st = d.st
		mondo.m = m
		for e in d.get("ev", []):
			if int(e.get("id", 0)) > _visto:
				_visto = int(e.id)
				_coda.append(e)
	_mostrata = ""

# ============================================================== tutorial

func _avvia_tutorial() -> void:
	modo = "locale"
	posti = [{"pir": "bonny", "chi": "schermo", "uid": "", "nome": "Bonny"}, {"pir": "rackham", "chi": "computer", "uid": "", "nome": "Rackham", "liv": 1}, {"pir": "levasseur", "chi": "computer", "uid": "", "nome": "Levasseur", "liv": 1}]
	opz = {"deriva": "2021", "fantasma": false, "liv": 1}
	tutorial = Tutorial.new()
	tutorial.main = self
	var gg := []
	for q in posti:
		gg.append({"pir": q.pir, "nome": q.nome})
	add_child(tutorial)
	_nuova_partita(gg, {"deriva": "2021", "capitano": 0, "regia": Tutorial.REGIA}, Tutorial.SEME)
	tutorial.inizia()
