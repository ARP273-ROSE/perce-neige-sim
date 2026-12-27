extends SceneTree
## Décor du PC sur les autres cœurs (DecorPC._trier_en_fond, taches_bati) : le tri des bâtiments (contours, ceux qui
## tombent sur une gare ou une ligne écartés) donne les mêmes octets sur un fil et par bandes sur plusieurs ; carrés de
## bâtiments : mêmes tableaux qu'avec une seule tâche. Durées affichées.
var _main: Node
var _f: int = 0
var _echecs: int = 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(nom: String, ok: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if ok else "[ECHEC]", nom, (" — " + detail) if detail != "" else ""])
	if not ok:
		_echecs += 1


func _tick() -> void:
	_f += 1
	var rel: Variant = _main.get("relief")
	if rel != null and rel.pret and not _main.mode_skieur and _f % 60 == 0:
		_main.basculer_skieur()          # (décor du PC : construit en mode skieur)
	var d: Variant = _main.get("decor")
	if d == null or not d.routes_pretes:
		if _f > 60 * 900:
			_verif("décor lu en 15 min", false)
			_fin()
		return
	process_frame.disconnect(_tick)
	if "--duree" in OS.get_cmdline_user_args():
		# (durées du chargement seules : sans les comparaisons, qui tiennent le fil principal plusieurs secondes)
		process_frame.connect(_attendre)
		return
	_verif("décor : tâches sur plusieurs cœurs", DecorPC.taches_bati() > 1 or "--decor-fils=1" in OS.get_cmdline_user_args(),
		"%d tâches" % DecorPC.taches_bati())
	var f: FileAccess = FileAccess.open(DonneesStation.chemin("decor.bin", DecorPC.FICHIER), FileAccess.READ)
	var tete: PackedByteArray = f.get_buffer(20)
	var nb: int = tete.decode_u32(8)
	var b: PackedByteArray = f.get_buffer(f.get_length() - 20)
	var offs: PackedInt32Array = DecorPC.offsets_batiments(b, nb)
	var t0: int = Time.get_ticks_usec()
	var seq: Array = []
	d._trier_batiments(b, offs, 0, nb, seq)
	var t_seq: int = Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	var nbandes: int = (nb + DecorPC.BANDE_BATI - 1) / DecorPC.BANDE_BATI
	var bandes: Array = []
	for k in range(nbandes):
		bandes.append([])
	var t: int = WorkerThreadPool.add_group_task(func(k: int) -> void:
		d._trier_batiments(b, offs, k * DecorPC.BANDE_BATI, mini(nb, (k + 1) * DecorPC.BANDE_BATI), bandes[k]), nbandes, 8)
	WorkerThreadPool.wait_for_group_task_completion(t)
	var par: Array = []
	for bd in bandes:
		par.append_array(bd)
	var t_par: int = Time.get_ticks_usec() - t0
	var a: PackedByteArray = var_to_bytes(seq)
	_verif("tri des bâtiments : mêmes octets sur un fil et sur plusieurs (%d bâtiments)" % nb, a == var_to_bytes(par),
		"%.1f Mo comparés, %d écartés" % [a.size() / 1.0e6, seq.count(null)])
	_verif("tri du chargement identique", seq.count(null) == d._n_ecartes and nb - seq.count(null) == d._n_bati,
		"%d bâtiments, %d écartés au chargement" % [d._n_bati, d._n_ecartes])
	# un carré de bâtiments : mêmes tableaux calculés sur le fil principal et dans une tâche
	var garde: Array = []
	for e in seq:
		if e != null and garde.size() < 40:
			var sols: PackedFloat32Array = []          # (sol sous chaque sommet, lu par le calcul des façades)
			sols.resize((e[0] as PackedVector2Array).size())
			sols.fill(1000.0)
			garde.append([e[0], e[1], e[2], e[3], 1000.0, 1001.0, sols])
	var k0: Vector2i = Vector2i(0, 0)
	var b1: Array = [null]
	d._calculer_carre(k0, garde, b1)
	var b2: Array = [null]
	var t2: int = WorkerThreadPool.add_task(d._calculer_carre.bind(k0, garde, b2))
	WorkerThreadPool.wait_for_task_completion(t2)
	_verif("carré de bâtiments : mêmes tableaux sur le fil principal et dans une tâche", var_to_bytes(b1[0]) == var_to_bytes(b2[0]),
		"%d bâtiments, %.1f Mo" % [garde.size(), var_to_bytes(b1[0]).size() / 1.0e6])
	# routes : carrés répartis entre plusieurs tâches, mêmes tableaux qu'en une seule
	var liste: Array = d.routes_lues
	t0 = Time.get_ticks_usec()
	var r1: Array = [null]
	d._calculer_routes(liste, r1)
	var t_r1: int = Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	var ordre: Array = d.carres_routes(liste)
	var parts: Array = [{}, {}, {}, {}, {}, {}, {}, {}]
	for j in range(ordre.size()):
		parts[j % 8][ordre[j]] = true
	var boites: Array = []
	var tr: Array = []
	for g in parts:
		var bx: Array = [null]
		boites.append(bx)
		tr.append(WorkerThreadPool.add_task(d._calculer_routes.bind(liste, bx, g)))
	for x in tr:
		WorkerThreadPool.wait_for_task_completion(x)
	var par_carre: Dictionary = {}
	for bx in boites:
		for e in bx[0]:
			par_carre[e[0]] = e
	var r8: Array = []
	for k in ordre:
		r8.append(par_carre[k])
	var t_r8: int = Time.get_ticks_usec() - t0
	var o1: PackedByteArray = var_to_bytes(r1[0])
	_verif("routes : mêmes tableaux en une tâche et en huit (%d routes, %d carrés)" % [liste.size(), ordre.size()],
		o1 == var_to_bytes(r8), "%.1f Mo comparés" % (o1.size() / 1.0e6))
	print("[DecorFils] routes : %.0f ms en une tâche, %.0f ms en huit" % [t_r1 / 1000.0, t_r8 / 1000.0])
	print("[DecorFils] tri de %d bâtiments : %.0f ms sur un fil, %.0f ms en bandes (%d cœurs)" % [nb, t_seq / 1000.0,
		t_par / 1000.0, OS.get_processor_count()])
	# attendre la fin du décor (temps affiché par DecorPC._finir)
	process_frame.connect(_attendre)


func _attendre() -> void:
	_f += 1
	var d: Variant = _main.get("decor")
	if d.pret or _f > 60 * 1800:
		_verif("décor posé", d.pret)
		_fin()


func _fin() -> void:
	print("BENCH_DECOR_FILS %s" % ("OK" if _echecs == 0 else "ECHEC"))
	quit(0 if _echecs == 0 else 1)
