class_name Suoni
extends Node
## Effetti sonori (assets/audio, sintetizzati da tools/suoni.py) e il mare in sottofondo. La scelta resta salvata.

const COLPI := ["cannone", "moneta", "dadi", "barile", "cibo", "tuffo", "campana", "tesoro", "vittoria", "sconfitta", "vento", "carta", "gabbiano"]
var flussi := {}
var voci := []
var mare: AudioStreamPlayer
var attivi := true
var _prossimo := 14.0

func _ready() -> void:
	attivi = not (FileAccess.file_exists("user://jam_suoni.txt") and FileAccess.get_file_as_string("user://jam_suoni.txt").strip_edges() == "no")
	for n in COLPI:
		flussi[n] = load("res://assets/audio/%s.wav" % n)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		voci.append(p)
	mare = AudioStreamPlayer.new()
	var s: AudioStreamWAV = load("res://assets/audio/mare.wav").duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	mare.stream = s
	mare.volume_db = -19.0
	add_child(mare)
	if attivi:
		mare.play()

func suona(n: String, vol := 0.0, tono := 1.0) -> void:
	if not attivi or not flussi.has(n):
		return
	for p in voci:
		if not p.playing:
			p.stream = flussi[n]
			p.volume_db = vol
			p.pitch_scale = tono * randf_range(0.95, 1.05)
			p.play()
			return

func _process(dt: float) -> void:
	_prossimo -= dt
	if _prossimo < 0.0:
		_prossimo = randf_range(18.0, 45.0)
		suona("gabbiano", -20.0)

func attiva(si: bool) -> void:
	attivi = si
	if si:
		mare.play()
	else:
		mare.stop()
	var f := FileAccess.open("user://jam_suoni.txt", FileAccess.WRITE)
	if f:
		f.store_string("si" if si else "no")
