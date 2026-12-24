class_name Regolamento
extends Control
## Regolamento completo, scritto in italiano a partire da quello ufficiale della 2a edizione, più consigli e guida alla
## versione digitale. I capitoli si dividono da soli in pagine che stanno nella finestra: niente barre di scorrimento.

var capitoli := []
var cap := 0
var pag := 0
var testo: RichTextLabel
var titolo: Label
var numero: Label
var indice: VBoxContainer
var misura: RichTextLabel
var area: Control
var _larg := 0.0
var _alt := 0.0
var _apri := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 10
	theme = Tema.tema
	var fondo := TextureRect.new()
	fondo.texture = Tema.img("assi")
	fondo.stretch_mode = TextureRect.STRETCH_TILE
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.modulate = Color(0.6, 0.6, 0.6)
	add_child(fondo)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + k, 14)
	add_child(mc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	mc.add_child(h)
	var sx := PanelContainer.new()
	sx.add_theme_stylebox_override("panel", Tema.legno(20, 20))
	sx.custom_minimum_size.x = 400
	h.add_child(sx)
	indice = VBoxContainer.new()
	indice.add_theme_constant_override("separation", 6)
	sx.add_child(indice)
	var lg := Tema.icona("logo", 100)
	lg.custom_minimum_size = Vector2(340, 118)
	indice.add_child(lg)
	for i in CAPITOLI.size():
		var b := Tema.pulsante(CAPITOLI[i][1], 23, 356, 54)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): _vai(i, 0))
		indice.add_child(b)
	var dx := PanelContainer.new()
	dx.add_theme_stylebox_override("panel", Tema.pergamena(56, 36))
	dx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(dx)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dx.add_child(v)
	titolo = Tema.etichetta("", 54, Tema.ROSSO, Tema.titolo())
	v.add_child(titolo)
	area = Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	v.add_child(area)
	testo = _rtl()
	testo.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(testo)
	misura = _rtl()
	misura.fit_content = true
	misura.modulate.a = 0.0
	misura.position = Vector2(0, 5000)
	area.add_child(misura)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	v.add_child(bar)
	for x in [["Indietro", -1], ["", 0], ["Avanti", 1]]:
		if x[1] == 0:
			numero = Tema.etichetta("", 22)
			numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			numero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(numero)
		else:
			var b := Tema.pulsante(x[0], 24, 200, 58)
			b.pressed.connect(func(): _sfoglia(x[1]))
			bar.add_child(b)
	var ch := Tema.pulsante("Chiudi", 24, 180, 58)
	ch.pressed.connect(queue_free)
	bar.add_child(ch)
	area.resized.connect(func(): _impagina.call_deferred())
	_impagina.call_deferred()

func _rtl() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["normal", "bold", "italics"]:
		r.add_theme_font_size_override(k + "_font_size", 26)
	r.add_theme_constant_override("table_h_separation", 18)
	r.add_theme_constant_override("table_v_separation", 6)
	r.add_theme_constant_override("line_separation", 2)
	return r

func apri(k: String) -> void:
	_apri = k
	for i in CAPITOLI.size():
		if CAPITOLI[i][0] == k:
			_vai(i, 0)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode in [KEY_RIGHT, KEY_PAGEDOWN, KEY_SPACE]:
			_sfoglia(1)
		elif e.keycode in [KEY_LEFT, KEY_PAGEUP]:
			_sfoglia(-1)
		elif e.keycode == KEY_ESCAPE:
			queue_free()
		get_viewport().set_input_as_handled()

func _impagina() -> void:
	if area.size.x < 100 or (absf(area.size.x - _larg) < 1 and absf(area.size.y - _alt) < 1 and not capitoli.is_empty()):
		return
	_larg = area.size.x
	_alt = area.size.y
	misura.size.x = _larg
	misura.custom_minimum_size.x = _larg
	var nuovi := []
	for c in CAPITOLI:
		var pagine := []
		var cur := ""
		for bl in _blocchi(c[2]):
			var prova: String = bl if cur == "" else cur + "\n" + bl
			misura.text = prova
			if misura.get_content_height() > _alt - 8 and cur != "":
				pagine.append(cur)
				cur = bl
			else:
				cur = prova
		if cur != "":
			pagine.append(cur)
		nuovi.append(pagine)
	misura.text = ""
	capitoli = nuovi
	_vai(cap, pag)
	if _apri != "":
		apri(_apri)
		_apri = ""

func _blocchi(t: String) -> Array:
	var out := []
	for p in t.strip_edges().split("\n\n"):
		var s := p.strip_edges()
		if s.begins_with("# "):
			out.append("[font_size=36][color=#99210f][font=res://assets/font/PirataOne-Regular.ttf]%s[/font][/color][/font_size]" % s.substr(2))
		elif s.begins_with("- "):
			var r := []
			for x in s.split("\n"):
				r.append(x.substr(2) if x.begins_with("- ") else x)
			out.append("[ul]" + "\n".join(r) + "[/ul]")
		elif s.begins_with("| "):
			var righe := s.split("\n")
			var col := righe[0].split("|", false).size()
			var o := "[table=%d]" % col
			for x in righe:
				for c in x.split("|", false):
					o += "[cell padding=6,4,12,4]%s[/cell]" % c.strip_edges()
			out.append(o + "[/table]")
		else:
			out.append(s.replace("\n", " "))
	# {nome:altezza} = immagine
	var re := RegEx.create_from_string("\\{(\\w+):(\\d+)\\}")
	for i in out.size():
		var s: String = out[i]
		for x in re.search_all(s):
			var e := "png" if ResourceLoader.exists("res://assets/img/%s.png" % x.get_string(1)) else "jpg"
			s = s.replace(x.get_string(0), "[img=0x%s]res://assets/img/%s.%s[/img]" % [x.get_string(2), x.get_string(1), e])
		out[i] = s
	return out

func _vai(c: int, p: int) -> void:
	cap = clampi(c, 0, CAPITOLI.size() - 1)
	if capitoli.is_empty():
		return
	pag = clampi(p, 0, capitoli[cap].size() - 1)
	titolo.text = CAPITOLI[cap][1]
	testo.text = capitoli[cap][pag]
	numero.text = "Pagina %d di %d" % [pag + 1, capitoli[cap].size()]
	for i in CAPITOLI.size():
		indice.get_child(i + 1).add_theme_color_override("font_color", Tema.ORO if i == cap else Color(1.0, 0.93, 0.78))

func _sfoglia(d: int) -> void:
	if capitoli.is_empty():
		return
	if pag + d >= capitoli[cap].size():
		if cap + 1 < capitoli.size():
			_vai(cap + 1, 0)
	elif pag + d < 0:
		if cap > 0:
			_vai(cap - 1, 99)
	else:
		_vai(cap, pag + d)

const CAPITOLI := [
["scopo", "Scopo del gioco", """
Febbraio 1678: dopo una lunga carriera da pirata, Henry Morgan riesce a farsi nominare governatore della Giamaica, con l'incarico di cacciare pirati e bucanieri. Lui invece invita tutti i vecchi compagni a godersi in pace il bottino.

Trent'anni dopo, per l'anniversario della nomina, si corre la [b]Grande Sfida[/b]: un giro completo dell'isola, in senso orario, da Port Royal a Port Royal.

# Chi vince

Quando la prima nave torna a Port Royal si finisce il round e la corsa si ferma. Vince chi ha [b]più punti[/b], sommando:

- la posizione della nave sul percorso (da -5 fino a 15);
- i Dobloni rimasti nelle stive, 1 punto l'uno;
- i Tesori, togliendo quelli maledetti.

Arrivare primi aiuta molto, ma una nave vuota al traguardo può perdere contro una nave carica d'oro tre caselle più indietro.

# In breve

A ogni round il Capitano tira due dadi e ne assegna uno alla [b]mattina[/b] e uno alla [b]notte[/b]. Tutti scelgono in segreto una carta con due azioni e poi, a turno, le eseguono: prima quella della mattina, poi quella della notte.

{carta_1:190}  {carta_8:190}
"""],
["materiale", "Il materiale", """
# Il tabellone

Mostra l'isola e il percorso, diviso in 50 caselle da linee bianche. Al centro c'è la [b]scatola di navigazione[/b], con il posto per il dado della mattina e quello della notte e il mazzo dei Tesori.

# Le carte Azione

Ogni pirata ha un mazzo di 11 carte del suo colore, uguale per tutti:

| [b]Mattina[/b] | [b]Notte[/b] | [b]Mattina[/b] | [b]Notte[/b] |
| {avanti:38} avanti | {avanti:38} avanti | {oro:38} Dobloni | {oro:38} Dobloni |
| {avanti:38} avanti | {cibo:38} Cibo | {oro:38} Dobloni | {avanti:38} avanti |
| {avanti:38} avanti | {polvere:38} Polvere | {polvere:38} Polvere | {oro:38} Dobloni |
| {avanti:38} avanti | {indietro:38} indietro | {polvere:38} Polvere | {cibo:38} Cibo |
| {indietro:38} indietro | {avanti:38} avanti | {cibo:38} Cibo | {avanti:38} avanti |
| {cibo:38} Cibo | {polvere:38} Polvere | | |

# Le risorse

- {oro:40} [b]Dobloni[/b]: pagano i porti e a fine corsa valgono un punto l'uno.
- {cibo:40} [b]Cibo[/b]: paga le caselle di mare aperto.
- {polvere:40} [b]Polvere da sparo[/b]: aumenta il tiro in battaglia.

# Il resto

Due dadi Azione normali, un dado da combattimento e deriva, 12 carte Tesoro, 9 forzieri per i covi, una bussola per il Capitano e una plancia con cinque stive per ogni nave.
"""],
["preparazione", "Preparazione", """
- Tutte le navi partono da [b]Port Royal[/b].
- Su ognuno dei nove [b]covi dei pirati[/b] si mette un forziere.
- Si mescolano i 12 Tesori, se ne tolgono 3 senza guardarli e gli altri 9 formano il mazzo nella scatola di navigazione. Nessuno sa quali mancano.
- Ogni pirata mescola il proprio mazzo di 11 carte e ne pesca [b]3[/b].
- Ogni pirata carica [b]3 Cibo[/b] in una stiva e [b]3 Dobloni[/b] in un'altra.
- Si sceglie a caso il primo [b]Capitano[/b], che prende la bussola.

{stiva:170}

# Quanti giocatori

Da 3 a 6 si gioca normalmente. [b]In due[/b] corre con voi anche il Vascello Fantasma: ha un capitolo tutto suo. Chi vuole può aggiungerlo anche in 3, 4 o 5.
"""],
["round", "Il round", """
# 1. Il Capitano tira i dadi

Il Capitano tira i due dadi Azione, [b]guarda la propria mano[/b] e decide quale dado vale per la mattina {sole:40} e quale per la notte {luna:40}. La scelta vale per tutti.

# 2. Tutti scelgono una carta

Ognuno sceglie in segreto una delle proprie carte e la mette coperta davanti a sé. Il Capitano sceglie anche lui: gli altri vedono come ha messo i dadi, ma non la sua carta.

# 3. Si eseguono le azioni

Cominciando dal Capitano e poi in senso orario, ognuno scopre la carta e fa le sue due azioni: prima quella di sinistra con il dado della mattina, poi quella di destra con il dado della notte.

L'azione della mattina va finita [b]del tutto[/b] (movimento, battaglia, pagamento, tesoro) prima di cominciare quella della notte. Quindi:

- non puoi pagare la casella della mattina con quello che caricherai di notte;
- fra due movimenti non puoi evitare la battaglia né il pagamento della prima casella;
- i Dobloni delle due metà della carta Dobloni / Dobloni finiscono in due stive diverse.

Le azioni sono obbligatorie: se la carta dice indietro, si va indietro.

# 4. Fine del round

Tutti pescano fino ad avere di nuovo 3 carte (4 con la Mappa di Morgan). Finito il mazzo, si rimescolano gli scarti. La bussola passa a sinistra e il nuovo Capitano comincia un altro round.
"""],
["carico", "Caricare", """
Con {oro:40} {cibo:40} {polvere:40} si prendono dalla banca tanti segnalini quanti ne dice il dado e si mettono [b]tutti insieme in una stiva vuota[/b].

- Non si può mai aggiungere a una stiva che contiene già qualcosa, nemmeno dello stesso tipo.
- Non si può dividere il carico fra più stive, né spostarlo dopo.

# Se non ci sono stive vuote

Devi liberarne una: ne scegli una che contiene un tipo di risorsa [b]diverso[/b] da quello che carichi, butti in mare tutto il contenuto e ci metti il nuovo carico.

Se tutte le stive sono piene proprio della risorsa che dovresti caricare, l'azione si perde.

[b]Esempio.[/b] Hai 5 stive piene: 3 Dobloni, 4 Dobloni, 2 Cibo, 5 Cibo, 1 Polvere. Devi caricare 6 Cibo: puoi svuotare una delle due stive di Dobloni o quella di Polvere, non quelle di Cibo.

Le stesse regole valgono per il carico rubato in battaglia.
"""],
["movimento", "Muoversi", """
Con {avanti:40} o {indietro:40} la nave si sposta [b]esattamente[/b] del numero di caselle indicato dal dado, avanti (senso orario) o indietro. Le navi degli altri non bloccano il passaggio.

# I tre bivi

In tre punti si può passare dentro o fuori da un'isola. Il ramo interno è lungo due caselle e costa caro, quello esterno sei e passa accanto a due covi. A ogni bivio scegli la strada, sia andando avanti sia tornando indietro.

# Port Royal

- Si può tornare indietro anche partendo da Port Royal; però per finire la corsa bisogna completare un giro intero in senso orario.
- Chi raggiunge Port Royal dopo il giro si ferma lì, anche se avanzano caselle.

# Quando ti fermi

Si fanno queste cose, nell'ordine:

- se c'è almeno una nave nemica, [b]battaglia[/b];
- si [b]paga[/b] il costo della casella, e se non si può è [b]carestia[/b];
- se è un covo con il forziere, si prende il [b]Tesoro[/b].

Si paga una volta sola, quando ci si ferma. Le caselle attraversate non costano niente.
"""],
["caselle", "Le caselle", """
# Mare aperto

Costa 1 Cibo per ogni quadratino bianco disegnato, da 1 a 4. Il Cibo va alla banca.

# Porti

Costano i Dobloni scritti sullo spillo d'oro: 3, 5 o 7. Vanno alla banca.

# Covi dei pirati

Sono le rocce a forma di teschio. Non costano mai niente. Chi ci arriva per primo apre il forziere e pesca un Tesoro; gli altri ci si possono fermare gratis.

# Da dove si paga

Puoi prendere il pagamento da una o più stive, come preferisci. Conviene svuotare quelle con pochi segnalini, per liberare spazio.

# I numeri bianchi

Le ultime caselle prima di Port Royal hanno un numero, da 2 a 10: sono i punti per chi si trova lì alla fine. Port Royal vale 15. Tutte le caselle prima della [b]linea rossa[/b] fanno perdere 5 punti.
"""],
["battaglia", "La battaglia", """
Se finisci un movimento su una casella con una nave nemica devi combattere, [b]prima[/b] di pagare. Se le navi sono più d'una scegli un solo avversario. A Port Royal non si combatte.

# L'attacco

Attacca chi è arrivato. Decide quanta Polvere usare (anche niente), poi tira il dado. La sua [b]potenza di fuoco[/b] è il dado più la Polvere.

{lotta_2:72} {lotta_4:72} {lotta_6:72} {lotta_8:72} {lotta_10:72} {lotta_0:72}

# La difesa

Poi il difensore, che sa già quanto deve superare, decide quanta Polvere usare e tira.

- Vince chi ha la potenza [b]più alta[/b]. In caso di pareggio non succede niente.
- La [b]stella[/b] vince subito: se esce all'attaccante, il difensore non tira nemmeno; se esce al difensore, vince qualunque sia la potenza dell'attaccante.
- La Polvere usata è persa in ogni caso, anche con la stella.

# Il bottino

Chi vince può scegliere [b]una[/b] di queste cose:

- rubare tutto il contenuto di una stiva dello sconfitto, che va caricato con le regole normali;
- rubare un Tesoro, scoperto o coperto. Quelli coperti non si possono guardare prima;
- dare allo sconfitto un proprio Tesoro maledetto.

Vince anche il difensore, e in quel caso è lui a scegliere. Poi chi è arrivato paga la casella con quello che gli resta: se gli hanno rubato il Cibo, può finire nella carestia.
"""],
["carestia", "Carestia e deriva", """
Se non puoi pagare tutto il costo della casella:

- versi alla banca [b]tutto quello che hai[/b] di quella risorsa (Cibo in mare, Dobloni nei porti);
- tiri il dado e la nave va alla deriva.

| {lotta_2:64} {lotta_4:64} | indietro fino al [b]porto[/b] precedente |
| {lotta_6:64} {lotta_8:64} | indietro fino alla casella di [b]mare[/b] precedente |
| {lotta_10:64} | indietro fino al [b]covo[/b] precedente |
| {lotta_0:64} | si resta dove si è |

- Nella nuova casella [b]non si paga[/b] mai.
- Se però c'è una nave nemica, si combatte.
- Se si finisce in un covo con il forziere, si prende il Tesoro.
- A un bivio si sceglie da che parte tornare.
- La deriva non può mai riportarti dietro Port Royal: se non c'è una casella adatta ti fermi lì.

# La regola del 2007

Nella prima edizione non si tira il dado: dopo aver versato tutto si torna indietro fino alla [b]prima casella che si può pagare per intero[/b] (covi e Port Royal sono gratis), la si paga e, se c'è una nave, prima si combatte. Se la battaglia ti toglie le risorse per pagare, torni indietro ancora. Si sceglie nella preparazione della partita.
"""],
["tesori", "I Tesori", """
# I quattro poteri

Si tengono scoperti e funzionano finché li hai.

| {tesoro_mappa:130} | {tesoro_sciabola:130} | {tesoro_beth:130} | {tesoro_stiva6:130} |
| [b]Mappa di Morgan[/b] | [b]Sciabola di Saran[/b] | [b]Lady Beth[/b] | [b]Sesta stiva[/b] |
| 4 carte in mano | ritira un dado | +2 al dado | una stiva in più |

- [b]Sciabola di Saran[/b]: una volta per battaglia fai ritirare il tuo dado o quello del nemico, stella compresa. Va usata subito dopo il tiro. Il secondo risultato vale per forza, e non si può aggiungere altra Polvere.
- [b]Sesta stiva[/b]: chi la ruba prende anche quello che c'è dentro.
- [b]Mappa di Morgan[/b]: dalla fine del round peschi fino a 4 carte.

# Ricchezze e maledizioni

Le altre otto carte si tengono coperte e si scoprono a fine corsa: +3, +3, +5, +7, +7 e, maledette, -2, -3, -4.

{tesoro_p3:120} {tesoro_p5:120} {tesoro_p7:120} {tesoro_m2:120} {tesoro_m3:120} {tesoro_m4:120}

I tuoi Tesori coperti li puoi guardare sempre; quelli degli altri mai. Non c'è limite a quanti ne puoi avere. Dato che tre carte restano fuori, non tutti questi Tesori sono in gioco.
"""],
["fine", "Fine e punteggio", """
Quando una nave completa il giro e arriva a Port Royal si ferma, e l'eventuale azione della notte non si fa. Gli altri finiscono il round con tutte e due le azioni: può arrivare più di una nave. Poi la corsa è finita.

# Il conteggio

| Port Royal | 15 punti |
| caselle con il numero bianco | da 2 a 10 punti |
| tutte le altre, compresa la partenza | -5 punti |
| Dobloni nelle stive | 1 punto l'uno |
| Tesori | da +3 a +7 |
| Tesori maledetti | da -2 a -4 |

Cibo e Polvere non valgono niente. I poteri nemmeno, ma i Dobloni nella Sesta stiva sì.

# Parità

Vince chi è più avanti sul percorso. Se sono anche nella stessa casella, si dividono la vittoria.

[b]Esempio.[/b] Una nave ferma sulla casella 8, con 3, 3 e 6 Dobloni, un Tesoro +7 e uno maledetto -4 fa 8 + 12 + 7 - 4 = 23 punti.
"""],
["fantasma", "Il Vascello Fantasma", """
In due giocatori corre anche una terza nave, il Vascello Fantasma. Se volete, può correre anche in 3, 4 o 5.

# Preparazione

Parte da Port Royal con 5 Dobloni in una stiva e 3 in un'altra. Ha sempre [b]Lady Beth[/b] (+2 al dado), che si toglie dal mazzo dei Tesori e che nessuno può rubargli.

# Come si muove

Dopo le azioni di tutti i pirati, il Capitano lo muove due volte: con il dado della mattina e con quello della notte. Prima di ogni movimento:

- se è [b]da solo in testa[/b] deve andare indietro;
- se è [b]da solo in coda[/b] deve andare avanti;
- altrimenti decide il Capitano, e può mandarlo addosso a chi vuole. Il Capitano sceglie anche la strada ai bivi.

Il Vascello Fantasma non paga mai le caselle. Se si ferma in un covo con il forziere prende il Tesoro, che resta coperto e che nessuno può guardare.

# In battaglia

Per lui tira il dado, e sceglie il bottino, l'avversario di chi sta combattendo contro di lui (in più di due, il primo pirata dopo di lui).

- Se vince, può rubare quello che vuole: i Dobloni li carica, Cibo e Polvere li getta in mare. Può rubare anche i Tesori, ma non ne dà mai.
- Chi lo batte può rubargli una stiva o un Tesoro (non Lady Beth), oppure rifilargli un Tesoro maledetto.

Attenzione: non è raro che la corsa la vinca lui.
"""],
["consigli", "Consigli di navigazione", """
# La partenza

- Al primo round tutte le navi sono insieme: chi esce subito rischia una battaglia senza polvere. Restare in porto un round o due a caricare è una buona mossa, e una nave piena recupera in fretta.
- Il primo covo è a 4 caselle esatte dalla partenza: con un 4 vale la pena di correre.

# Le stive

- Sono solo cinque: ogni carico con un dado basso occupa un posto prezioso. Carica con i numeri alti, muoviti con quelli che ti portano nella casella giusta.
- Tieni sempre una stiva vuota, oppure una con poco dentro, per non buttare in mare un buon carico.
- Porta quello che serve per la tratta davanti a te: nella parte in basso e a sinistra dell'isola i porti sono tanti, e servono Dobloni; nel ramo alto e verso l'arrivo serve quasi solo Cibo.

# I dadi del Capitano

- Prima di metterli pensa alla tua carta migliore, ma guarda anche dove manderesti gli altri: a volte un 1 al posto giusto li lascia senza cibo.
- Quando non sei Capitano, tieni in mano carte diverse tra loro: tre carte «avanti» ti fanno muovere quando non vuoi.

# Le battaglie

- Con la difesa si ha un vantaggio: si sa già quanto superare. Attacca chi ha molto oro e poca polvere.
- Una stiva di polvere ben in vista tiene lontani gli altri.
- Chi porta tanti Dobloni in una stiva sola è un bersaglio: meglio due stive medie.

# I bivi e i covi

- Un Tesoro vale in media un paio di punti e può essere un potere: il ramo lungo conviene finché ci sono i forzieri e la testa della corsa non è lontana.
- Le caselle dei covi sono gratis: sono il rifugio di chi è rimasto a corto di tutto.

# Il finale

- Quando sei davanti nel punteggio, corri: chiudere la corsa lascia gli altri a -5.
- Quando qualcuno è a meno di sette o otto caselle, pensa solo a due cose: superare la linea rossa e caricare oro.
- Prima dell'ultimo sprint conta il Cibo: le ultime caselle chiedono 2 o 3 Cibo l'una e un porto costa 7 Dobloni.
"""],
["comandi", "Questa versione", """
# Modi di gioco

- [b]Su questo schermo[/b]: da soli contro il computer, oppure in più persone passandosi il posto. Quando tocca a un altro le carte restano coperte finché non preme «Eccomi!».
- [b]TV e telefoni[/b]: il tabellone sta sullo schermo grande; ognuno inquadra il codice QR e ha sul telefono le sue carte, la stiva e le decisioni.
- [b]Online[/b]: chi apre la partita dà agli amici il codice di quattro lettere.

I posti liberi li prende il computer, con tre livelli: Mozzo, Pirata e Capitano. I pirati del computer non guardano le vostre carte né i Tesori coperti.

# Comandi

- Trascina per spostare la mappa; rotella o due dita che si allontanano per ingrandire; tasto destro, o due dita che girano, per ruotare; due dita su o giù per inclinare. «Centra» la rimette a posto, «Dall'alto» la mostra in piano.
- Passa sopra una carta per vedere dove ti porta: anello verde se puoi pagare, rosso se rischi la carestia. Un clic la gioca. Con il dito il primo tocco mostra, il secondo gioca.
- Tocca una nave o il riquadro di un pirata per vedere che cosa trasporta.
- «Normale» cambia la velocità delle animazioni. «Diario» racconta tutta la corsa.

# Che cosa fa da solo il gioco

- Se c'è una sola scelta possibile, la fa lui.
- La Polvere usata in battaglia si prende prima dalle stive più scarse, e così il pagamento quando lo lasci al quartiermastro.
- La partita si salva a ogni round, qui e in rete: «Riprendi la partita salvata» nel menu.

A fine corsa «Rivedi la corsa» fa scorrere tutta la partita senza pause.
"""],
]
