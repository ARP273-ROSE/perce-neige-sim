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
	if has_meta("parti"):
		return
	var r = _main.get("relief")
	if r == null or not r.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	set_meta("parti", true)
	var lg: LigneRemontee = _main.remontees.ligne_par_id("funival")
	var a := ExploitationRemontee.new(lg)
	var b := ExploitationRemontee.new(lg)
	var ok: bool = true
	var id: String = PannesRemontees.au_hasard("funival", a._facteur)      # (la météo du moment refuse certaines pannes)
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
		rc._recevoir_sol(5, [q.x, q.z, y - 14.3, 0.0])
	ok = ok and absf(float(rc.pairs[5]["ecart_sol"]) - 14.3) < 0.05
	rc.pairs[5]["snaps"][0]["po"] = 1
	for k3 in range(12):
		rc._recevoir_sol(5, [q.x, q.z, y - 2.0, 1.2])
	ok = ok and absf(float(rc.pairs[5]["ecart_sol"])) < 0.05
	print("neige ", ok)
	# perche à une place : le plus petit identifiant part d'abord, l'autre attend qu'il soit à 7 m
	var tk: LigneRemontee = null
	for e in _main.remontees.lignes:
		if e[0].famille == "perche_debrayable":
			tk = e[0]
			break
	_main.aller_a_remontee(tk)
	while not tk.pret:
		await process_frame
	rc.mon_id = 7
	var dq: Vector3 = tk.global_transform * tk.point_embarquement(true)
	rc.pairs[5]["snaps"] = [{"tc": rc.maintenant(), "po": 0, "p": [dq.x, dq.y, dq.z]}]
	var p1: bool = rc.perche_libre(tk, dq, 1.0)
	rc.mon_id = 3
	var p2: bool = rc.perche_libre(tk, dq, 1.0)
	rc.pairs[5]["snaps"] = [{"tc": rc.maintenant(), "po": 0, "p": [dq.x, dq.y, dq.z], "l": String(tk.name), "s": tk.s_lancement() + 1.0}]
	var p3: bool = rc.perche_libre(tk, dq, 1.0)
	rc.pairs[5]["snaps"][0]["s"] = tk.s_lancement() + 15.0
	var p4: bool = rc.perche_libre(tk, dq, 1.0)
	ok = ok and not p1 and p2 and not p3 and p4
	print("perche ", p1, p2, p3, p4, " ", ok)
	# tombé dans un trou : à 2 m de l'autre joueur, sur notre neige ; pas s'il est à bord
	rc.connecte = true
	rc.pairs[5]["snaps"] = [{"tc": rc.maintenant(), "po": 0, "p": [q.x, y - 14.3, q.z]}]
	rc.pairs[5]["h_sol"] = 0.0
	var pl: Vector3 = rc.place_pres_d_un_joueur(q - Vector3(0, 3000, 0))
	var ok_p: bool = pl != Vector3.INF and Vector2(pl.x - q.x, pl.z - q.z).length() < 2.2 and absf(pl.y - r.hauteur_sol(pl.x, pl.z)) < 0.3
	rc.pairs[5]["snaps"][0]["l"] = "tsd6_bollin"
	ok_p = ok_p and rc.place_pres_d_un_joueur(q) == Vector3.INF
	ok = ok and ok_p
	print("repêche ", ok_p)
	# heure et météo de l'hôte, rendues à la sortie
	# (beau temps d'abord : la météo réelle de la station peut être la neige, et « rendue » ne se verrait pas)
	Meteo.prendre("beau")
	var avant: float = HeureJeu.unix_utc()
	rc._recevoir_monde([20500.0, 36000.0, 10.0, 2.0], 0.0)
	var ok_m: bool = absf(HeureJeu.unix_utc() - (20500.0 * 86400.0 + 36000.0)) < 5.0 and HeureJeu.acceleration == 10.0 and Meteo.mode == "neige"
	rc._rendre_monde()
	ok_m = ok_m and absf(HeureJeu.unix_utc() - avant) < 60.0 and Meteo.mode != "neige"
	ok = ok and ok_m
	print("monde ", ok_m)
	# réglages communs
	a.mode = "manuel"
	a.phares_force = 1
	b.recevoir_pannes(a.pannes_reseau())
	var ok_r: bool = b.mode == "manuel" and b.phares_force == 1 and b.eclairage_force == -1
	ok = ok and ok_r
	print("réglages ", ok_r)
	# retard d'affichage : court si régulier, plus long si la connexion est irrégulière, borné
	for n in range(200):
		rc._noter_retard(5, 0.02)
	var d1: float = rc.delai(5)
	for n2 in range(200):
		rc._noter_retard(5, 0.3 if n2 % 4 == 0 else 0.05)
	var d2: float = rc.delai(5)
	var ok_d: bool = d1 < 0.125 and d2 > 0.3 and d2 <= 0.45
	ok = ok and ok_d
	print("retard ", d1, " ", d2, " ", ok_d)
	# Bollin–Fresse : décalés ensemble, les sièges restent accordés
	var fr: LigneRemontee = _main.remontees.ligne_par_id("tsd6_fresse")
	_main.aller_a_remontee(fr)
	while not (fr.pret and fr.jumelee != null and fr.jumelee.pret and fr.roule and fr.jumelee.roule):
		await process_frame
	for w in range(120):
		await process_frame
	var bo: LigneRemontee = fr.jumelee
	var s0: float = float(fr._vehicules[0][1])
	var tb0: float = bo._t_de_s(float(bo._vehicules[1][1]))
	var tf0: float = fr._t_de_s(s0)
	fr.decaler_jumelees(5.0)
	var tbm: float = (bo._tab_s.size() - 1) * 0.05
	var tfm: float = (fr._tab_s.size() - 1) * 0.05
	var db2: float = fposmod(bo._t_de_s(float(bo._vehicules[1][1])) - tb0, tbm)
	var df2: float = fposmod(fr._t_de_s(float(fr._vehicules[0][1])) - tf0, tfm)
	var ok_j: bool = absf(db2 - 5.0) < 0.1 and absf(df2 - 5.0) < 0.1
	ok = ok and ok_j
	print("jumelées ", df2, " ", db2, " ", ok_j)
	rc.free()
	# corde : un sol solide 1,5 m au-dessus de la neige calculée arrête la descente
	var sb := StaticBody3D.new()
	sb.collision_layer = CollisionsJeu.COUCHE_DECOR
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(6, 0.2, 6)
	cs.shape = bx
	sb.add_child(cs)
	_main.add_child(sb)
	sb.global_position = Vector3(q.x, y + 1.4, q.z)
	await physics_frame
	await physics_frame
	var ysol: float = _main.remontees._sol_corde(Vector3(q.x, y + 8.0, q.z), y)
	ok = ok and absf(ysol - y - 1.5) < 0.05
	print("corde ", ysol - y, " ", ok)
	set_meta("fait", true)
	print("BENCH_PANNES_RESEAU " + ("OK" if ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if ok else 1)
