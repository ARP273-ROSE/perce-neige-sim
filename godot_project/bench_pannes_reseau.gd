## Pannes communes en réseau : une panne du pilote apparaît chez l'autre, qui n'en tire plus ; levée, elle disparaît.
extends SceneTree
var _main: Node = null
var _f: int = 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var r = _main.get("relief")
	if r == null or not r.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	var lg: LigneRemontee = _main.remontees.ligne_par_id("funival")
	var a := ExploitationRemontee.new(lg)
	var b := ExploitationRemontee.new(lg)
	var ok: bool = true
	var id: String = PannesRemontees.au_hasard("funival")
	ok = a.declencher(id) and ok
	b.recevoir_pannes(a.pannes_reseau())
	ok = ok and b.pannes.size() == 1 and String(b.pannes[0]["id"]) == id and b.miroir
	print("reçue ", id, " ", ok)
	b.hasard = true
	b.suivie = true
	for k in range(200000):
		b.avancer(0.1)
	ok = ok and b.pannes.size() == 1
	print("aucune autre tirée ", ok)
	b.recevoir_pannes([])
	ok = ok and b.pannes.is_empty()
	print("levée ", ok)
	var codes: Dictionary = {}
	for i in PannesRemontees.P:
		codes[ExploitationRemontee.code_panne(String(i))] = true
	ok = ok and codes.size() == PannesRemontees.P.size()
	print("codes tous différents ", codes.size(), " / ", PannesRemontees.P.size())
	# neige de l'autre 2 m plus basse : on le relève de 2 m ; sur un quai, non
	var rc = ReseauClient.new()
	rc.main = _main
	rc._nouveau_pair(5, "x", [1, 1, 1])
	rc.pairs[5]["snaps"].append({"po": 0})
	var q: Vector3 = _main.skieur.global_position
	var y: float = r.hauteur_sol(q.x, q.z)
	for k2 in range(12):
		rc._recevoir_sol(5, [q.x, q.z, y - 2.0, 0.0])
	ok = ok and absf(float(rc.pairs[5]["ecart_sol"]) - 2.0) < 0.05
	rc.pairs[5]["snaps"][0]["po"] = 1
	for k3 in range(12):
		rc._recevoir_sol(5, [q.x, q.z, y - 2.0, 1.2])
	ok = ok and absf(float(rc.pairs[5]["ecart_sol"])) < 0.05
	print("neige ", ok)
	rc.free()
	print("BENCH_PANNES_RESEAU " + ("OK" if ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if ok else 1)
