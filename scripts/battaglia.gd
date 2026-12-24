class_name Battaglia
extends Control
## Il riquadro della battaglia: i due pirati uno di fronte all'altro, dado, polvere, Lady Beth e potenza di fuoco.

var a := {}                    # {pir, nome, fant, dado (-1 = non ancora), pol, beth}
var d := {}
var vince := -1                # 0 attaccante, 1 difensore, 2 pari
var stella := false

func _ready() -> void:
	custom_minimum_size = Vector2(760, 236)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func lato(g: Dictionary, beth: int) -> Dictionary:
	return {"pir": g.pir, "nome": "Vascello Fantasma" if g.fantasma else str(g.nome), "fant": g.fantasma, "dado": -1, "pol": 0, "beth": beth}

func _draw() -> void:
	draw_style_box(Tema.legno(), Rect2(Vector2.ZERO, size))
	_mezzo(a, 0)
	_mezzo(d, 1)
	var ft := Tema.titolo()
	var t := "contro"
	if vince == 2:
		t = "Pari!"
	elif vince >= 0:
		t = "Stella!" if stella else "Vince"
	draw_string_outline(ft, Vector2(size.x * 0.5 - 70, 52), t, HORIZONTAL_ALIGNMENT_CENTER, 140, 40, 10, Color(0.08, 0.04, 0.02))
	draw_string(ft, Vector2(size.x * 0.5 - 70, 52), t, HORIZONTAL_ALIGNMENT_CENTER, 140, 40, Tema.ORO)

func _mezzo(q: Dictionary, i: int) -> void:
	if q.is_empty():
		return
	var w := size.x * 0.5 - 24
	var x := 14.0 if i == 0 else size.x * 0.5 + 10
	var ft := Tema.titolo()
	var fx := Tema.testo()
	var perso := vince >= 0 and vince != 2 and vince != i
	var tono := Color(0.45, 0.45, 0.45) if perso else Color.WHITE
	var rr := Rect2(x if i == 0 else x + w - 236, 14, 236, 112)
	draw_texture_rect_region(Tema.img("dorso_" + q.pir), rr, Rect2(12, 0, 736, 349), tono * (Color(0.75, 1, 0.95) if q.fant else Color.WHITE))
	draw_rect(rr, Tema.ORO if vince == i else Color(0.1, 0.05, 0.02), false, 5.0 if vince == i else 2.0)
	draw_string(fx, Vector2(x, 148), ("Attacca: " if i == 0 else "Difende: ") + str(q.nome), HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, w, 20, Color(1, 0.93, 0.78))
	# dado + polvere + Lady Beth = potenza
	var y := 158.0
	var cx := x + 2
	if int(q.dado) >= 0:
		draw_texture_rect(Tema.img("lotta_%d" % int(q.dado)), Rect2(cx, y, 62, 62), false, tono)
	else:
		draw_rect(Rect2(cx, y, 62, 62), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(cx, y, 62, 62), Color(0.7, 0.5, 0.25), false, 2.0)
	cx += 70
	if int(q.pol) > 0:
		draw_string(ft, Vector2(cx, y + 45), "+%d" % int(q.pol), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE)
		cx += 24 + ft.get_string_size(str(int(q.pol)), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		draw_texture_rect(Tema.img("polvere"), Rect2(cx, y + 10, 42, 42), false, tono)
		cx += 48
	if int(q.beth) > 0:
		draw_string(ft, Vector2(cx, y + 45), "+2", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE)
		draw_texture_rect(Tema.img("tesoro_beth"), Rect2(cx + 42, y + 2, 42, 58), false, tono)
	if int(q.dado) > 0:
		var tot := int(q.dado) + int(q.pol) + int(q.beth)
		draw_string_outline(ft, Vector2(x, y + 54), str(tot), HORIZONTAL_ALIGNMENT_RIGHT, w - 4, 64, 12, Color(0.08, 0.04, 0.02))
		draw_string(ft, Vector2(x, y + 54), str(tot), HORIZONTAL_ALIGNMENT_RIGHT, w - 4, 64, Tema.ORO if not perso else Color(0.7, 0.65, 0.6))
