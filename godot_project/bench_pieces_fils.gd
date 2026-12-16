extends SceneTree
## Pièces fines du relief sur les autres cœurs (ReliefBuilder._pieces_en_fond) : mêmes octets qu'en une fois sur le
## fil principal. Une fois le relief prêt, chaque pièce est recalculée sur le fil principal, puis toutes en tâches
## parallèles ; tableaux (sommets, normales, UV, indices), masque des bâtiments et emprise comparés octet par octet,
## et altitudes des pièces posées pendant le chargement comparées à celles du fil principal. Durées affichées.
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


static func _octets(d: Array) -> PackedByteArray:
	var img: Image = d[5]
	return var_to_bytes([d[0], d[1], d[2], d[3], d[4], img.get_width(), img.get_height(), img.get_data()])


func _tick() -> void:
	_f += 1
	var rel: Variant = _main.get("relief")
	if rel == null or not rel.pret or not rel.amenagements_poses:
		if _f > 60 * 600:
			_verif("relief prêt en 10 min", false)
			_fin()
		return
	process_frame.disconnect(_tick)
	var ams: Array = rel.amenagements
	var fils: int = ReliefBuilder.fils_pieces()
	# (--pieces-fils=1 : chemin de la page web, pièces étalées sur le fil principal)
	_verif("pièces fines calculées sur %s pendant le chargement" % ("plusieurs fils" if fils > 1 else "le fil principal (imposé)"),
		fils > 1 or "--pieces-fils=1" in OS.get_cmdline_user_args(), "%d fils" % fils)
	# fil principal, une pièce après l'autre
	var t0: int = Time.get_ticks_usec()
	var seq: Array = []
	for am in ams:
		var b: Array = [null]
		rel._piece_donnees.call(am, Callable(), b)
		seq.append(b[0])
	var t_seq: int = Time.get_ticks_usec() - t0
	# toutes en tâches
	t0 = Time.get_ticks_usec()
	var boites: Array = []
	var taches: Array = []
	for am in ams:
		var b2: Array = [null]
		boites.append(b2)
		taches.append(WorkerThreadPool.add_task(rel._piece_donnees.bind(am, Callable(), b2)))
	for t in taches:
		WorkerThreadPool.wait_for_task_completion(t)
	var t_par: int = Time.get_ticks_usec() - t0
	var differentes: Array = []
	var octets: int = 0
	for k in range(ams.size()):
		var a: PackedByteArray = _octets(seq[k])
		var p: PackedByteArray = _octets(boites[k][0])
		octets += a.size()
		if a != p:
			differentes.append(k)
	_verif("mêmes octets sur un fil et sur plusieurs (%d pièces)" % ams.size(), differentes.is_empty(),
		"%.1f Mo comparés%s" % [octets / 1.0e6, ("" if differentes.is_empty() else ", pièces différentes : %s" % [differentes])])
	# pièces posées pendant le chargement (dans l'ordre des aménagements) : mêmes altitudes
	var posees: Array = rel._pieces
	var ecarts: int = 0
	for k in range(mini(ams.size(), posees.size())):
		var verts: PackedVector3Array = (seq[k][4] as Array)[Mesh.ARRAY_VERTEX]
		var hs: PackedFloat32Array = PackedFloat32Array()
		for v in verts:
			hs.append(v.y)
		if hs != posees[k][3] or (posees[k][0] as Rect2) != (seq[k][0] as Rect2):
			ecarts += 1
	_verif("pièces posées au chargement identiques à celles du fil principal", posees.size() >= ams.size() and ecarts == 0,
		"%d posées, %d différentes" % [posees.size(), ecarts])
	print("[Pieces] %d pièces : %.0f ms sur un fil, %.0f ms en tâches (%d cœurs)" % [ams.size(), t_seq / 1000.0,
		t_par / 1000.0, OS.get_processor_count()])
	_fin()


func _fin() -> void:
	print("BENCH_PIECES_FILS %s" % ("OK" if _echecs == 0 else "ECHEC"))
	quit(0 if _echecs == 0 else 1)
