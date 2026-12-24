class_name Tutorial
extends CanvasLayer
## La prima traversata guidata: tu sei Anne Bonny contro Rackham e Levasseur. I primi tre round sono preparati (dadi, mano,
## mosse dei rivali) per incontrare subito carico, covo, battaglia e bivio; poi si gioca liberi e le altre regole vengono
## spiegate la prima volta che capitano. Finché una lezione è aperta la partita aspetta.

const SEME := 4242
const REGIA := {1: {"dadi": [3, 5], "mano": [2, 9, 4], "rng": 11}, 2: {"dadi": [4, 2], "mano": [1, 9, 4], "rng": 12}, 3: {"dadi": [1, 6], "mano": [7, 9, 4], "rng": 5}}
const CARTA_MIA := {1: 2, 2: 1, 3: 7}
const CARTE_IA := {1: {1: 9, 2: 2}, 2: {1: 6, 2: 10}, 3: {1: 2, 2: 1}}

var main
var coda := []
var aperta := {}
var viste := {}
var numero := 0
var pan: PanelContainer
var lab_t: Label
var lab_x: RichTextLabel
var lab_n: Label
var bt_ok: Button
var bt_reg: Button
var luce: Control
var _t := 0.0

func _ready() -> void:
	layer = 4
	var rad := Control.new()
	rad.set_anchors_preset(Control.PRESET_FULL_RECT)
	rad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rad.theme = Tema.tema
	add_child(rad)
	luce = Control.new()
	luce.set_anchors_preset(Control.PRESET_FULL_RECT)
	luce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luce.draw.connect(_disegna_luce)
	rad.add_child(luce)
	pan = PanelContainer.new()
	pan.custom_minimum_size.x = 640
	pan.visible = false
	rad.add_child(pan)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pan.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	lab_t = Tema.etichetta("", 36, Tema.ROSSO, Tema.titolo())
	lab_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(lab_t)
	lab_n = Tema.etichetta("", 20, Color(0.42, 0.25, 0.12), null, false, 100)
	lab_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(lab_n)
	lab_x = RichTextLabel.new()
	lab_x.bbcode_enabled = true
	lab_x.fit_content = true
	lab_x.scroll_active = false
	lab_x.custom_minimum_size.x = 570
	lab_x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lab_x)
	var b := HBoxContainer.new()
	v.add_child(b)
	bt_reg = Tema.pulsante("Leggi la regola", 20, 210, 52)
	b.add_child(bt_reg)
	bt_reg.pressed.connect(func(): main._regolamento(aperta.get("reg", "")))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(sp)
	bt_ok = Tema.pulsante("Avanti", 24, 200, 56)
	bt_ok.name = "avanti"
	b.add_child(bt_ok)
	bt_ok.pressed.connect(_prossima)

func blocca() -> bool:
	return not aperta.is_empty()

## Una lezione; su = zona dello schermo da illuminare (nome), reg = capitolo del regolamento.
func di(id: String, titolo: String, testo: String, su := "", reg := "") -> void:
	if viste.has(id):
		return
	viste[id] = true
	coda.append({"t": titolo, "x": testo, "su": su, "reg": reg})
	if aperta.is_empty():
		_prossima()
	else:
		bt_ok.text = "Avanti"

func _prossima() -> void:
	if coda.is_empty():
		aperta = {}
		pan.visible = false
		luce.queue_redraw()
		return
	aperta = coda.pop_front()
	numero += 1
	lab_t.text = aperta.t
	lab_x.text = aperta.x
	lab_n.text = "Lezione %d" % numero
	bt_ok.text = "Avanti" if not coda.is_empty() else "Ho capito"
	bt_reg.visible = aperta.reg != ""
	pan.visible = true

func _process(dt: float) -> void:
	_t += dt
	if pan.visible:
		pan.reset_size()
		var s := luce.size
		var y := (s.y - 250 - pan.size.y) * 0.5 + 30
		pan.position = Vector2((s.x - pan.size.x) * 0.5, clampf(y, 66, s.y - pan.size.y - 256))
		if aperta.get("su", "") == "mappa":
			pan.position.x = 290
		luce.queue_redraw()

func _zona(n: String) -> Rect2:
	var s := luce.size
	match n:
		"dadi": return Rect2(s.x * 0.5 - 170, 2, 330, 58)
		"stiva": return main.stiva.get_global_rect().grow(6) if main.stiva else Rect2()
		"mano": return main.box_mano.get_global_rect().grow(4) if main.box_mano else Rect2()
		"tesori": return main.box_tesori.get_global_rect().grow(6) if main.box_tesori else Rect2()
		"schede": return main.schede[1].get_global_rect().merge(main.schede[0].get_global_rect()).grow(4)
	return Rect2()

func _disegna_luce() -> void:
	if aperta.is_empty():
		return
	var r := _zona(aperta.get("su", ""))
	if r.size.x > 0:
		var a := 0.6 + 0.4 * sin(_t * 5.0)
		luce.draw_rect(r, Color(1.0, 0.85, 0.35, a), false, 7.0)

# ============================================================== i round preparati

func risposta_ia(q: Dictionary, g: int) -> Dictionary:
	var rd := int(main.m.st.round)
	if CARTE_IA.has(rd):
		if q.tipo == "carta":
			var c: int = CARTE_IA[rd][g]
			var p: Dictionary = main.m.st.gi[g]
			if not (c in p.mano):
				p.mazzo.append(p.mano.pop_back())
				p.mazzo.erase(c)
				p.scarti.erase(c)
				p.mano.append(c)
			return {"g": g, "c": c}
		if q.tipo == "dadi":
			return {"g": g, "scambia": false}
	return {}

func permette_dadi(scambio: bool) -> bool:
	if int(main.m.st.round) == 1 and not scambio:
		main._avvisa("Per questa volta fidati: premi «Scambia», così il 5 va alla mattina.")
		return false
	return true

func permette_carta(c: int) -> bool:
	var rd := int(main.m.st.round)
	if CARTA_MIA.has(rd) and c != CARTA_MIA[rd]:
		main._avvisa("Gioca la carta %s: ti faccio vedere una cosa." % _nome_carta(CARTA_MIA[rd]))
		return false
	return true

func permette_rotta(i: int) -> bool:
	if int(main.m.st.round) == 3:
		var d: Dictionary = main.m.st.richiesta.opz[i]
		if Dati.tipo(d.c) != "covo":
			main._avvisa("Prendi il ramo lungo, quello con il covo: c'è un Tesoro che ti aspetta.")
			return false
	return true

func _nome_carta(c: int) -> String:
	return "%s / %s" % [Dati.NOMI_AZIONI[Dati.CARTE[c][0]], Dati.NOMI_AZIONI[Dati.CARTE[c][1]]]

# ============================================================== le lezioni

const ICO := "[img=34]res://assets/img/%s.png[/img]"

func inizia() -> void:
	di("ciao", "Benvenuta a bordo, Anne", "Trent'anni fa Henry Morgan, da pirata, diventò governatore della Giamaica. Per festeggiare ha indetto la [b]Grande Sfida[/b]: un giro completo dell'isola, da Port Royal a Port Royal.\n\nVince chi alla fine ha [b]più ricchezze[/b], non chi arriva primo. Ma arrivare avanti vale molti punti.", "", "scopo")
	di("mappa", "Il tabellone", "Si parte dalla casella [b]Port Royal[/b], in alto a destra, e si gira in senso orario: prima giù, poi verso sinistra, poi di nuovo in alto.\n\nTrascina la mappa per spostarla, usa la rotella o due dita per avvicinarti, il tasto destro o due dita per ruotarla. «Centra» rimette tutto a posto.", "", "comandi")
	di("caselle", "Tre tipi di casella", "Quando ti fermi, paghi:\n[ul]nel [b]mare[/b], tanto " + ICO % "cibo" + " Cibo quanti sono i quadratini bianchi;\nin un [b]porto[/b], i " + ICO % "oro" + " Dobloni scritti sullo spillo d'oro;\nin un [b]covo dei pirati[/b] (le rocce a teschio), niente. E il primo che ci arriva apre il forziere.[/ul]", "", "caselle")
	di("stiva", "La tua stiva", "La tua nave ha [b]cinque stive[/b]. In ognuna sta un solo carico alla volta: Dobloni, Cibo o " + ICO % "polvere" + " Polvere da sparo, in qualunque quantità.\n\nParti con 3 Cibo e 3 Dobloni.", "stiva", "carico")
	di("rivali", "I tuoi rivali", "Ai lati vedi gli altri pirati: stive, Tesori e quanto manca al traguardo. Toccali per i dettagli. La bussola indica il Capitano del round.", "schede")

func richiesta(q: Dictionary, _g: int) -> void:
	var rd := int(main.m.st.round)
	match q.tipo:
		"dadi":
			di("dadi", "Sei il Capitano", "Ogni round il Capitano tira due dadi e decide quale vale per la [b]mattina[/b] (sole) e quale per la [b]notte[/b] (luna). Vale per tutti i pirati!\n\nSono usciti 3 e 5. Guarda le carte prima di decidere: hai [b]Cibo / Polvere[/b], e il cibo serve di più. Metti il 5 alla mattina con «Scambia», poi conferma.", "mano", "round")
		"carta":
			if rd == 1:
				di("carta1", "Scegli una carta", "Ogni carta ha due azioni: quella a sinistra si fa di mattina, quella a destra di notte, ognuna con il numero del suo dado.\n\nTutti scelgono in segreto. Passa sopra una carta per vedere sulla mappa dove ti porterebbe.\n\nAll'inizio il porto è affollato: conviene [b]riempire le stive[/b] e lasciar partire gli altri. Gioca [b]Cibo / Polvere[/b].", "mano", "round")
			elif rd == 2:
				di("carta2", "Dritti al covo", "Mattina 4, notte 2. Il primo covo dei pirati è proprio a 4 caselle da Port Royal!\n\nGioca [b]avanti / Cibo[/b]: arrivi al covo senza pagare niente, apri il forziere e di notte carichi 2 Cibo.", "mano", "tesori")
			elif rd == 3:
				di("carta3", "All'arrembaggio", "Rackham ha riempito la nave d'oro ed è fermo una casella dietro di te. Mattina 1, notte 6.\n\nGioca [b]indietro / avanti[/b]: torni indietro di 1, gli piombi addosso, e di notte riprendi il largo.", "mano", "battaglia")
			elif rd == 4:
				di("libera", "Ora comandi tu", "Da qui in poi giochi come vuoi: le altre regole te le spiego quando capitano.\n\nQualche consiglio da vecchio lupo di mare:\n[ul]dadi alti: caricare; dadi giusti: muoversi;\nprima di partire controlla di poter pagare la casella d'arrivo;\ntieni una stiva libera, così non butti niente;\nl'oro serve per i porti, ma è anche punteggio.[/ul]", "", "consigli")
		"rotta":
			if q.motivo == "deriva":
				di("rotta_d", "Quale ramo?", "Anche andando alla deriva, a un bivio scegli tu da che parte tornare. Tocca una delle caselle illuminate.", "mappa", "carestia")
			else:
				di("rotta", "Un bivio", "In tre punti il percorso si divide: il [b]ramo corto[/b] ha due sole caselle ma costa caro, quello [b]lungo[/b] ne ha sei, costa meno e passa accanto ai covi.\n\nTocca sulla mappa la casella illuminata dove vuoi fermarti. Per questa volta prendi il ramo lungo: finisci in un covo con un altro forziere.", "mappa", "movimento")
		"polvere":
			di("polvere", "Quanta polvere?", "Prima di tirare il dado decidi quanta Polvere da sparo usare: ogni barile aggiunge 1. Quella che usi è persa comunque.\n\nIl dado ha le facce 2, 4, 6, 8, 10 e una [b]stella[/b] che vince subito. Sotto al numero trovi la probabilità di vincere." + ("\n\nIl bottino di Rackham vale la spesa: stavolta usa [b]tutti e tre[/b] i barili." if rd == 3 else ""), "", "battaglia")
		"bottino":
			di("bottino", "Bottino!", "Chi vince sceglie una cosa sola: svuotare [b]una stiva[/b] del nemico, rubargli [b]un Tesoro[/b], oppure rifilargli un Tesoro [b]maledetto[/b].\n\nIl carico rubato deve trovare posto nelle tue stive, come sempre. L'oro di Rackham fa gola...", "", "battaglia")
		"carica":
			if q.svuota:
				di("svuota", "Stive piene", "Non hai stive vuote: per caricare devi buttare in mare tutto il contenuto di una, purché sia di un tipo [b]diverso[/b] da quello che carichi. Tocca la stiva da svuotare.", "stiva", "carico")
		"paga":
			di("paga", "Da dove paghi?", "Hai questa risorsa in più di una stiva: puoi scegliere da dove prenderla. Di solito conviene svuotare quella più scarsa, così si libera un posto. Il quartiermastro fa proprio così.", "stiva", "caselle")
		"sciabola":
			di("sciabola", "La Sciabola di Saran", "Una volta per battaglia puoi far ritirare un dado, il tuo o quello del nemico, subito dopo il tiro. Anche una stella! Ma il secondo tiro vale per forza.", "", "tesori")

func evento(e: Dictionary) -> void:
	var io: bool = int(e.get("p", -1)) == 0
	match e.k:
		"azione":
			if io and int(e.q) == 1:
				di("notte", "Scende la notte", "Finita del tutto l'azione della mattina si passa a quella della notte, con l'altro dado. Quello che carichi di notte non può pagare la casella della mattina.", "", "round")
		"tesoro":
			if io:
				var pot: bool = e.t in Dati.POTERI
				di("tesoro", "Un Tesoro!", ("Hai trovato [b]%s[/b]: %s I quattro Tesori con un potere restano scoperti e li usi finché nessuno te li ruba." % [Dati.NOMI_TESORI[e.t], Dati.SPIEGA_TESORI[e.t]]) if pot else ("Hai trovato un [b]%s[/b]. Lo vedi solo tu: gli altri sanno che hai una carta coperta, ma non quale. Si conta a fine corsa." % Dati.NOMI_TESORI[e.t]) + "\n\nNei covi ci sono 9 dei 12 Tesori: quattro poteri, cinque ricchezze (da +3 a +7) e tre maledizioni (da -2 a -4).", "tesori", "tesori")
			else:
				di("tesoro_altri", "Un covo in meno", "Ogni forziere si apre una volta sola. Il covo resta comunque una casella gratuita, comoda per chi ha la dispensa vuota.", "", "tesori")
		"battaglia":
			if int(e.a) == 0:
				di("batt", "Battaglia!", "Se finisci un movimento dove c'è un'altra nave [b]devi[/b] combattere, prima di pagare la casella. Attacca chi arriva. A Port Royal invece non si combatte mai.", "", "battaglia")
			elif int(e.d) == 0:
				di("batt_d", "Ti attaccano!", "Un rivale è arrivato sulla tua casella. Lui tira per primo; tu, sapendo già quanto ha fatto, decidi quanta Polvere usare per superarlo. In caso di pareggio non succede niente.", "", "battaglia")
		"deriva":
			di("deriva", "Carestia: alla deriva", ("Non puoi pagare la casella" if io else "%s non può pagare la casella" % main.m.st.gi[e.p].nome) + ": si versa tutto quello che si ha di quella risorsa e si tira il dado.\n[ul]2 o 4: indietro fino al [b]porto[/b] precedente;\n6 o 8: indietro fino alla casella di [b]mare[/b] precedente;\n10: indietro fino al [b]covo[/b] precedente;\nstella: si resta fermi.[/ul]\nNella nuova casella non si paga, ma se c'è una nave si combatte.", "", "carestia")
		"arrivo":
			di("arrivo", "Port Royal in vista", ("Sei arrivata!" if io else "%s è arrivato!" % main.m.st.gi[e.p].nome) + " Chi arriva si ferma lì anche se avanzano caselle, e salta l'azione che gli resta. Gli altri finiscono il round, poi si contano le ricchezze.", "", "fine")
	# la linea rossa: avvertimento quando la testa della corsa si avvicina al traguardo
	if e.k == "round":
		var primo := 99
		for p in main.m.st.gi:
			primo = mini(primo, Motore.manca(p))
		if primo <= 11 and int(e.n) > 4:
			di("linea", "Attenti alla linea rossa", "La corsa sta per finire. Sulle ultime caselle c'è un numero bianco, da 2 a 10: sono i punti per chi si ferma lì. Port Royal ne vale 15.\n\nChi resta indietro, prima della [b]linea rossa[/b] in alto, ne [b]perde 5[/b].", "", "fine")

func fine() -> void:
	di("fine", "Il conto delle ricchezze", "Punti della casella + Dobloni nelle stive + Tesori (meno le maledizioni). A parità vince chi è più avanti.\n\nOra sei pronta per la vera Grande Sfida: prova contro più rivali, con il Vascello Fantasma o insieme ai tuoi amici.", "", "fine")
