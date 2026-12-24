class_name Scheda
extends Control
## Il riquadro di un pirata ai lati della mappa: ritratto dal dorso delle sue carte, stive, Tesori, distanza dal traguardo.

signal toccata(p: int)

var main
var p := 0
var attiva := false
var capitano := false
var posto := 0
var pronta := false            # ha già scelto la carta in questo round

func _ready() -> void:
	custom_minimum_size = Vector2(268, 238)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		toccata.emit(p)

func _draw() -> void:
	if main.m == null or main.vista.size() <= p:
		return
	var g: Dictionary = main.m.st.gi[p]
	var v: Dictionary = main.vista[p]
	var w := size.x
	var ft := Tema.titolo()
	var fx := Tema.testo()
	draw_style_box(Tema.legno(), Rect2(Vector2.ZERO, size))
	var hd := (w - 18) / 2.18
	var r := Rect2(9, 9, w - 18, hd)
	var tx := Tema.img("dorso_" + g.pir)
	draw_texture_rect_region(tx, r, Rect2(0, 0, 760, 349), Color(0.75, 1.0, 0.95) if g.fantasma else Color.WHITE)
	draw_rect(r, Color(0.08, 0.04, 0.02), false, 2.0)
	var nome: String = "Vascello Fantasma" if g.fantasma else str(g.nome)
	if g.fantasma or nome != Dati.CORTI[g.pir]:
		draw_rect(Rect2(r.position, Vector2(r.size.x, 27)), Color(0.05, 0.03, 0.02, 0.62))
		draw_string(fx, r.position + Vector2(8, 21), nome, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60, 20, Color(1, 0.93, 0.78))
	if capitano:
		draw_texture_rect(Tema.img("bussola"), Rect2(r.end.x - 52, r.position.y + 2, 50, 50), false)
	if pronta:
		draw_rect(Rect2(r.position.x, r.position.y, 84, 26), Color(0.12, 0.35, 0.10, 0.92))
		draw_string(fx, Vector2(r.position.x + 9, r.position.y + 20), "Pronto", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.95, 0.8))
	# stive
	var n: int = v.s.size()
	var y := r.end.y + 7
	var l := minf((w - 20 - (n - 1) * 3) / n, size.y * 0.205)
	var x0 := (w - (l * n + 3 * (n - 1))) * 0.5
	for i in n:
		var q := Rect2(x0 + i * (l + 3), y, l, l)
		draw_rect(q, Color(0.42, 0.22, 0.09) if i < 5 else Color(0.62, 0.36, 0.12))
		draw_rect(q, Color(0.12, 0.06, 0.03), false, 1.5)
		var s: Array = v.s[i]
		if int(s[1]) > 0:
			draw_texture_rect(Tema.img(s[0]), q.grow(-3), false)
			var t := str(int(s[1]))
			var fs := int(l * 0.62)
			var tw := ft.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var pp := Vector2(q.end.x - tw - 3, q.end.y - 3)
			draw_string_outline(ft, pp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(0.08, 0.04, 0.02))
			draw_string(ft, pp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# Tesori e distanza
	y += l + 6
	var ht := minf(size.y - y - 14, 62.0)
	var x := 12.0
	for t in v.t:
		var cop: bool = main.tesoro_nascosto(p, t)
		var im := Tema.img("tesoro_dorso" if cop else Dati.immagine_tesoro(t))
		var lw := ht * 400.0 / 561.0
		draw_texture_rect(im, Rect2(x, y, lw, ht), false)
		x += minf(lw + 3, (w - 186 - lw) / maxf(1.0, v.t.size() - 1))
	var manca := Motore.manca({"arr": v.a, "c": v.c, "giro": v.g})
	var txt := "Arrivato!" if v.a else "%d al traguardo" % manca
	draw_string(fx, Vector2(12, size.y - 24), txt, HORIZONTAL_ALIGNMENT_RIGHT, w - 30, 20, Tema.ORO)
	if attiva:
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color(1.0, 0.85, 0.35), false, 5.0)
