class_name QR
extends Control
## Disegna un QR code (la matrice arriva da qrcode.js come stringa di 0 e 1).

var bits := ""
var n := 0

func imposta(s: String) -> void:
	bits = s
	n = int(round(sqrt(s.length()))) if s.length() > 0 else 0
	queue_redraw()

func _draw() -> void:
	if n == 0:
		return
	var lato := minf(size.x, size.y)
	var c := lato / float(n + 4)
	draw_rect(Rect2(0, 0, lato, lato), Color.WHITE)
	for y in n:
		for x in n:
			if bits[y * n + x] == "1":
				draw_rect(Rect2((x + 2) * c, (y + 2) * c, c + 0.5, c + 0.5), Color.BLACK)
