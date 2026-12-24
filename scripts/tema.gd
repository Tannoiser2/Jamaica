class_name Tema
## Grafica dell'interfaccia: legno di nave, pergamena, oro. Pirata One per i titoli, Almendra per pulsanti ed etichette,
## Alegreya per i testi lunghi. Pulsanti e riquadri usano le texture assets/img/ui_*.png.

const INCHIOSTRO := Color(0.17, 0.09, 0.04)
const PERGAMENA := Color(0.95, 0.87, 0.70)
const ORO := Color(1.0, 0.80, 0.36)
const ROSSO := Color(0.60, 0.13, 0.07)
const MARE := Color(0.07, 0.30, 0.46)
const VERDE := Color(0.16, 0.42, 0.14)
const NOTTE := Color(0.09, 0.05, 0.03)

static var _titolo: Font
static var _testo: Font
static var _lungo: Font
static var _lungo_g: Font
static var _corsivo: Font
static var tema: Theme
static var _tex := {}

static func img(n: String) -> Texture2D:
	if not _tex.has(n):
		var p := "res://assets/img/%s.png" % n
		if not ResourceLoader.exists(p):
			p = "res://assets/img/%s.jpg" % n
		_tex[n] = load(p)
	return _tex[n]

static func carica() -> void:
	if tema != null:
		return
	_titolo = load("res://assets/font/PirataOne-Regular.ttf")
	_testo = load("res://assets/font/Almendra-Bold.ttf")
	_lungo = _peso("res://assets/font/Alegreya[wght].ttf", 520)
	_lungo_g = _peso("res://assets/font/Alegreya[wght].ttf", 800)
	_corsivo = _peso("res://assets/font/Alegreya-Italic[wght].ttf", 560)
	tema = Theme.new()
	tema.default_font = _testo
	tema.default_font_size = 24
	for c in ["Button", "OptionButton"]:
		tema.set_stylebox("normal", c, bottone("ui_bottone"))
		tema.set_stylebox("hover", c, bottone("ui_bottone_su"))
		tema.set_stylebox("pressed", c, bottone("ui_bottone_giu"))
		tema.set_stylebox("hover_pressed", c, bottone("ui_bottone_giu"))
		tema.set_stylebox("disabled", c, bottone("ui_bottone_no"))
		tema.set_stylebox("focus", c, StyleBoxEmpty.new())
		tema.set_color("font_color", c, Color(1.0, 0.93, 0.78))
		tema.set_color("font_hover_color", c, Color.WHITE)
		tema.set_color("font_pressed_color", c, ORO)
		tema.set_color("font_hover_pressed_color", c, ORO)
		tema.set_color("font_disabled_color", c, Color(0.75, 0.70, 0.62))
		tema.set_color("font_outline_color", c, Color(0.12, 0.05, 0.02))
		tema.set_constant("outline_size", c, 5)
		tema.set_font_size("font_size", c, 24)
	tema.set_color("font_color", "Label", INCHIOSTRO)
	tema.set_stylebox("panel", "PanelContainer", pergamena())
	tema.set_stylebox("normal", "LineEdit", piatto(Color(1, 0.96, 0.85), Color(0.5, 0.3, 0.12), 2, 8))
	tema.set_stylebox("focus", "LineEdit", piatto(Color(1, 0.98, 0.9), Color(0.85, 0.6, 0.2), 3, 8))
	tema.set_color("font_color", "LineEdit", INCHIOSTRO)
	tema.set_color("caret_color", "LineEdit", INCHIOSTRO)
	tema.set_color("font_placeholder_color", "LineEdit", Color(0.45, 0.33, 0.2))
	for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		tema.set_color(k, "CheckBox", INCHIOSTRO if k != "font_hover_color" and k != "font_hover_pressed_color" else ROSSO)
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		tema.set_stylebox(k, "CheckBox", StyleBoxEmpty.new())
	tema.set_constant("outline_size", "CheckBox", 0)
	tema.set_font_size("font_size", "CheckBox", 26)
	tema.set_icon("checked", "CheckBox", _casella(true))
	tema.set_icon("unchecked", "CheckBox", _casella(false))
	tema.set_constant("h_separation", "CheckBox", 12)
	tema.set_constant("arrow_margin", "OptionButton", 26)
	tema.set_stylebox("panel", "PopupMenu", piatto(PERGAMENA, Color(0.5, 0.3, 0.12), 3, 8))
	tema.set_stylebox("hover", "PopupMenu", piatto(Color(0.98, 0.80, 0.45), Color(0.6, 0.35, 0.1), 1, 4))
	tema.set_color("font_color", "PopupMenu", INCHIOSTRO)
	tema.set_color("font_hover_color", "PopupMenu", ROSSO)
	tema.set_font_size("font_size", "PopupMenu", 24)
	tema.set_color("default_color", "RichTextLabel", INCHIOSTRO)
	tema.set_font("normal_font", "RichTextLabel", _lungo)
	tema.set_font("bold_font", "RichTextLabel", _lungo_g)
	tema.set_font("italics_font", "RichTextLabel", _corsivo)
	tema.set_font_size("normal_font_size", "RichTextLabel", 24)
	tema.set_font_size("bold_font_size", "RichTextLabel", 24)
	tema.set_font_size("italics_font_size", "RichTextLabel", 24)
	tema.set_constant("separation", "VBoxContainer", 8)
	tema.set_constant("separation", "HBoxContainer", 10)

static func _peso(p: String, w: int) -> Font:
	var v := FontVariation.new()
	v.base_font = load(p)
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return v

## Casella di spunta disegnata (nessun simbolo del font).
static func _casella(si: bool) -> Texture2D:
	var im := Image.create(34, 34, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.45, 0.25, 0.10))
	im.fill_rect(Rect2i(3, 3, 28, 28), Color(1, 0.96, 0.85))
	if si:
		for i in 22:
			for d in 5:
				im.set_pixel(6 + i, clampi(6 + i + d - 2, 4, 29), ROSSO)
				im.set_pixel(27 - i, clampi(6 + i + d - 2, 4, 29), ROSSO)
	return ImageTexture.create_from_image(im)

static func _nove(n: String, m: int, dentro: Vector2) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = img(n)
	s.set_texture_margin_all(m)
	s.content_margin_left = dentro.x
	s.content_margin_right = dentro.x
	s.content_margin_top = dentro.y
	s.content_margin_bottom = dentro.y
	return s

static func bottone(n := "ui_bottone") -> StyleBoxTexture:
	return _nove(n, 28, Vector2(24, 14))

static func pergamena(dx := 34, dy := 26) -> StyleBoxTexture:
	return _nove("ui_pergamena", 40, Vector2(dx, dy))

static func legno(dx := 26, dy := 22) -> StyleBoxTexture:
	return _nove("ui_legno", 34, Vector2(dx, dy))

static func piatto(fondo: Color, bordo: Color, spessore := 2, raggio := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = bordo
	s.set_border_width_all(spessore)
	s.set_corner_radius_all(raggio)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

static func titolo() -> Font:
	carica()
	return _titolo

static func testo() -> Font:
	carica()
	return _testo

static func lungo() -> Font:
	carica()
	return _lungo

static func lungo_g() -> Font:
	carica()
	return _lungo_g

## Etichetta; con a_capo ha sempre una larghezza minima (mai una lettera per riga).
static func etichetta(t: String, size := 24, col := INCHIOSTRO, font: Font = null, a_capo := false, min_w := 0.0) -> Label:
	carica()
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font:
		l.add_theme_font_override("font", font)
	if a_capo:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = maxf(min_w, 160.0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif min_w > 0:
		l.custom_minimum_size.x = min_w
	return l

## Etichetta chiara con contorno scuro, per stare sopra la mappa o il legno.
static func chiara(t: String, size := 24, col := Color(1, 0.93, 0.78), font: Font = null) -> Label:
	var l := etichetta(t, size, col, font)
	l.add_theme_constant_override("outline_size", maxi(5, size / 4))
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02))
	return l

static func pulsante(t: String, size := 24, min_w := 140.0, alto := 58.0) -> Button:
	carica()
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(min_w, alto)
	b.focus_mode = Control.FOCUS_NONE
	return b

static func icona(n: String, lato := 48.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = img(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(lato, lato)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func colore(pir: String) -> Color:
	return Dati.COLORI.get(pir, Color.GRAY)

static func su_colore(pir: String) -> Color:
	return INCHIOSTRO if colore(pir).get_luminance() > 0.45 else Color(1, 0.95, 0.84)
