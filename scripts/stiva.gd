class_name Stiva
extends Control
## La plancia della nave (l'originale) con i segnalini nelle cinque stive e i Tesori accanto. Quando serve, le stive si toccano:
## per scegliere dove caricare o da dove pagare.

signal toccata(i: int)

const X := [[268, 470], [488, 690], [712, 915], [932, 1132], [1148, 1338]]   # su un'immagine larga 1400
var main
var p := -1
var scegli := []               # stive che si possono toccare
var tolti := {}                # pagamento in corso: stiva -> quanti
var _sopra := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func rett(i: int) -> Rect2:
	var pw := _larga()
	var k := pw / 1400.0
	if i >= 5:
		var h := size.y - 4
		return Rect2(pw + 6, 2, h * 400 / 561.0, h)
	return Rect2(X[i][0] * k, 50 * k, (X[i][1] - X[i][0]) * k, 270 * k)

func _larga() -> float:
	return size.y * 1400.0 / 375.0

func larghezza(con_sesta: bool) -> float:
	return _larga() + (size.y * 0.72 + 8 if con_sesta else 0.0)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var s := -1
		for i in 6:
			if rett(i).has_point(e.position) and i in scegli:
				s = i
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if s >= 0 else Control.CURSOR_ARROW
		if s != _sopra:
			_sopra = s
			queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and s >= 0:
			accept_event()
			toccata.emit(s)

func _draw() -> void:
	draw_texture_rect(Tema.img("stiva"), Rect2(0, 0, _larga(), size.y), false)
	if p < 0 or main.vista.size() <= p:
		return
	var v: Dictionary = main.vista[p]
	var ft := Tema.titolo()
	for i in v.s.size():
		var r := rett(i)
		if i == 5:
			draw_texture_rect(Tema.img("tesoro_stiva6"), r, false)
		var s: Array = v.s[i]
		var n := int(s[1]) - int(tolti.get(i, 0))
		if n > 0:
			var ic := Tema.img(s[0])
			var l := minf(r.size.x * 0.44, r.size.y * 0.34)
			var k := mini(n, 6)
			for j in k:
				var c := r.position + Vector2(r.size.x * (0.26 + 0.42 * (j % 2)), r.size.y * (0.22 + 0.27 * (j / 2)))
				if k == 1:
					c = r.get_center() - Vector2(0, r.size.y * 0.06)
				draw_texture_rect(ic, Rect2(c - Vector2(l, l) * 0.5, Vector2(l, l)), false)
			var t := str(n)
			var fs := int(r.size.y * 0.46)
			var pos := Vector2(r.end.x - ft.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - 4, r.end.y - 2)
			draw_string_outline(ft, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.10, 0.05, 0.02))
			draw_string(ft, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		if tolti.get(i, 0) > 0:
			draw_string_outline(ft, r.position + Vector2(5, 30), "-%d" % tolti[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 10, Color(0.10, 0.05, 0.02))
			draw_string(ft, r.position + Vector2(5, 30), "-%d" % tolti[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1.0, 0.45, 0.35))
		if i in scegli:
			draw_rect(r.grow(1), Color(1.0, 0.85, 0.35, 0.28 if i == _sopra else 0.10))
			draw_rect(r.grow(1), Color(1.0, 0.85, 0.35), false, 6.0 if i == _sopra else 4.0)
