extends SceneTree
## Partita online intera senza browser: un gioco ospita, un altro entra e muove dal suo schermo.
class ReteFinta extends Rete:
	var altra: ReteFinta
	var posta := []
	func _process(_d: float) -> void:
		var p := posta
		posta = []
		for e in p: evento.emit(e)
	func stato(d: Dictionary) -> void:
		if altra: altra.posta.append({"e": "stato", "j": JSON.stringify(d)})
	func azione(_k: String, d: Dictionary) -> void:
		altra.posta.append({"e": "azione", "uid": uid, "p": JSON.stringify(d)})
	func avvia(_r := "") -> void: pass
	func entra(_c: String, nome: String) -> void:
		altra.posta.append({"e": "entra", "uid": uid, "nome": nome})
var a
var b
var n := 0
var inviate := 0
var fermo := 0
var ultima := ""
var strappi := 0
func _init() -> void:
	seed(4)
	a = load("res://scenes/main.tscn").instantiate(); b = load("res://scenes/main.tscn").instantiate()
	root.add_child(a); root.add_child(b)
func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		var ra := ReteFinta.new(); var rb := ReteFinta.new(); ra.altra = rb; rb.altra = ra
		for x in [[a, ra, "ospita"], [b, rb, "entra"]]:
			x[1].codice = "PROV"; x[1].uid = x[2]; x[0].rete = x[1]; x[0].add_child(x[1]); x[0].rete.evento.connect(x[0]._evento_rete)
		a._preparazione("online"); a.rete.codice = "PROV"
		b._entra_online("PROV", "Carla")
	if n == 12:
		print("posti ", a.posti.map(func(q): return [q.nome, q.chi, q.uid]))
		a._salpa()
	if n < 20 or a.m == null: return false
	a.mondo.vel = 80.0
	if b.mondo: b.mondo.vel = 80.0
	for x in [a, b]:
		if x.m == null or x._in_corso or not x._coda.is_empty() or x._mostrata == "" or x.m.st.finita: continue
		if n % 4: continue
		for g in x.m.in_attesa():
			if x._mio(g) and (x == a or x._ch != ultima or n % 400 == 0):
				var cer: IA = IA.new(x.m, 2)
				x._rispondi(cer.decidi(g))
				if x == b: inviate += 1; ultima = x._ch
				break
	if a.m.st.finita and b.m and b.m.st.finita and b._coda.is_empty() and not b._in_corso and b._mostrata == "fine":
		print("FINITA round %d, mosse dell'ospite %d, classifica uguale %s" % [a.m.st.round, inviate, JSON.stringify(a.m.st.classifica) == JSON.stringify(b.m.st.classifica)])
		var storti := 0
		for p in a.m.st.gi.size():
			if JSON.stringify(a.vista[p]) != JSON.stringify(b.vista[p]): storti += 1; print("vista diversa ", p, a.vista[p], b.vista[p])
		quit()
	if n > 60000: print("BLOCCATA round ", a.m.st.round, " ", a.m.st.richiesta, " ", b._mostrata, " mosse ", inviate); quit()
	return false
