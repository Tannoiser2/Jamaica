class_name CartaMano
extends Control
## Una carta Azione: l'illustrazione originale con, accanto alle due icone, il dado della mattina e quello della notte.

signal toccata(c: int)
signal sopra(c: int, si: bool)

var c := 0
var mn := []
var attiva := true
var scelta := false
var meta := -1                 # -1 tutta la carta, 0 mattina in corso, 1 notte in corso
var dorso := ""
var bordo := Color(0.13, 0.07, 0.03)
var _su := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if attiva else Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func(): _su = true; sopra.emit(c, true); queue_redraw())
	mouse_exited.connect(func(): _su = false; sopra.emit(c, false); queue_redraw())
	if attiva:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _gui_input(e: InputEvent) -> void:
	if attiva and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		toccata.emit(c)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if (_su and attiva) or scelta:
		r = r.grow(5)
		r.position.y -= 8
	draw_rect(r.grow(5), Color(0, 0, 0, 0.35))
	draw_rect(r.grow(4), Tema.ORO if ((_su and attiva) or scelta) else bordo)
	if dorso != "":
		draw_texture_rect_region(Tema.img(dorso), r, Rect2(0, 0, 760, 349))
		return
	draw_texture_rect(Tema.img("carta_%d" % c), r, false)
	if meta >= 0:
		var m2 := Rect2(r.position + Vector2(r.size.x * 0.5 if meta == 0 else 0.0, 0), Vector2(r.size.x * 0.5, r.size.y))
		draw_rect(m2, Color(0.05, 0.03, 0.02, 0.52))
	if mn.size() == 2:
		var l := r.size.y * 0.25
		var y := r.position.y + r.size.y * 0.03
		var ic := r.size.x * 0.105
		draw_texture_rect(Tema.img("dado_%d" % int(mn[0])), Rect2(r.position.x + ic + 4, y, l, l), false)
		draw_texture_rect(Tema.img("sole"), Rect2(r.position.x + ic + 8 + l, y + l * 0.12, l * 0.76, l * 0.76), false)
		draw_texture_rect(Tema.img("dado_%d" % int(mn[1])), Rect2(r.end.x - ic - 4 - l, y, l, l), false)
		draw_texture_rect(Tema.img("luna"), Rect2(r.end.x - ic - 8 - l * 1.76, y + l * 0.12, l * 0.76, l * 0.76), false)
