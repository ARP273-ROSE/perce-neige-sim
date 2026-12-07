## Banc « embarquer ensemble » (mode réseau, compagnon simulé) : un autre joueur vient de prendre le siège qui part ; à
## 4 m on monte à côté de lui, à 45 m non (rayon 30 m) ; 3S, télécabine, téléphérique : même cabine, même à 40 m au 3S,
## 20 m ailleurs ; places gardées pour le groupe, véhicule privatisé quand deux joueurs sont à la gare.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _lg: LigneRemontee = null
var _tp: Telepherique = null
var _suite: Array = []              # lignes à cabines à essayer : [ligne, écart]
var _t0: int = 0
var _parti: bool = false
var _t: int = 0
var _ph: int = 0
var _siege: int = -1
var _ok: bool = true


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _fin() -> void:
	RemonteesDomaine.compagnons = Callable()
	print("BENCH_ENSEMBLE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)


func _poser(dist: float) -> void:
	var sk: SkieurJoueur = _main.skieur
	var q: Vector3 = _lg.point_embarquement(true)
	var d: Vector3 = Vector3(dist, 0, 0) if q.x > 0.0 else Vector3(-dist, 0, 0)
	var g: Vector3 = _lg.global_transform * (q + d)
	sk.global_position = Vector3(g.x, _main.relief.hauteur_sol(g.x, g.z) + 0.1, g.z)
	sk._v_ski = Vector3.ZERO
	sk.velocity = Vector3.ZERO


## Siège qui vient de passer la ligne d'arrêt (1 à 6 m après).
func _siege_parti() -> int:
	var l: float = _lg.longueur_zone(true)
	for i in range(_lg.nombre_vehicules()):
		var z: Array = _lg.zone(_lg._vehicules[i][1])
		if z[0] == "gare_aval" and float(z[1]) > _lg.x_arret(l) + 2.7 and float(z[1]) < _lg.x_arret(l) + 6.0:
			return i
	return -1


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret:
		return
	if _lg == null:
		_lg = _main.remontees.ligne_par_id("tsd6_grattalu")
		_main.aller_a_remontee(_lg)
		return
	if _ph < 5 and (not _lg.pret or not _lg.roule):
		return
	_t += 1
	if _t < 300:
		return
	var rd: RemonteesDomaine = _main.remontees
	if _ph == 0:
		_poser(45.0)
		_siege = _siege_parti()
		if _siege >= 0:
			RemonteesDomaine.compagnons = func(lg: LigneRemontee) -> Array: return [[_siege, 0.0]] if lg == _lg else []
			_ph = 1
			_t = 300
	elif _ph == 1:
		_poser(45.0)
		if _t > 420:
			_verif("à 45 m : chacun prend le sien", rd.a_bord.is_empty(), str(rd.a_bord.size()))
			RemonteesDomaine.compagnons = Callable()
			_ph = 2
	elif _ph == 2:
		_poser(6.0)
		_siege = _siege_parti()
		if _siege >= 0 and rd.a_bord.is_empty():
			RemonteesDomaine.compagnons = func(lg: LigneRemontee) -> Array: return [[_siege, 0.0]] if lg == _lg else []
			_poser(4.0)
			rd._repos = 0.0
			_ph = 3
			_t = 300
	elif _ph == 3:
		if not rd.a_bord.is_empty() or _t > 360:
			var b: Array = rd.a_bord
			_verif("à 4 m : même siège, autre place", b.size() >= 3 and b[0] == _lg and int(b[1]) == _siege and int(b[2]) != int(rd._places_prises(_lg, _siege)[0]),
				"siège %d, à bord %s, place de l'autre %s" % [_siege, str(b.slice(1, 3)), str(rd._places_prises(_lg, _siege))])
			RemonteesDomaine.compagnons = Callable()
			rd.quitter()
			_ph = 31
			_t = 300
	elif _ph == 31 or _ph == 33:
		# (retour du 07/12/2026) descendu de la ligne, le compagnon encore à bord ne nous reprend pas ; ni, sans cela,
		# un compagnon à bord depuis longtemps (il arrive : il ne part pas)
		_poser(6.0)
		_siege = _siege_parti()
		if _siege >= 0 and rd.a_bord.is_empty():
			var age: float = 0.0 if _ph == 31 else 100.0
			RemonteesDomaine.compagnons = func(lg: LigneRemontee) -> Array: return [[_siege, 0.0, 0.0, 7, age]] if lg == _lg else []
			if _ph == 33:
				rd._quittee = []
			_poser(4.0)
			rd._repos = 0.0
			_ph += 1
			_t = 300
	elif _ph == 32 or _ph == 34:
		_poser(4.0)
		if not rd.a_bord.is_empty() or _t > 400:
			_verif("vient de descendre : pas repris par le compagnon" if _ph == 32 else "compagnon à bord depuis 100 s : pas rejoint",
				rd.a_bord.is_empty() or rd.ensemble_id < 0, "à bord %d, ensemble %d" % [rd.a_bord.size(), rd.ensemble_id])
			RemonteesDomaine.compagnons = Callable()
			rd.quitter()
			_ph += 1
			_t = 300
	elif _ph == 35:
		if true:
			# téléphérique : un joueur dedans, un autre à 8 m de la cabine → on attend ; tous dedans → on part
			for e in rd.lignes:
				if e[0] is Telepherique and not e[0] is Funival:
					_tp = e[0]
			_main.aller_a_remontee(_tp)
			_ph = 4
			_t = 300
	elif _ph == 4:
		if not _tp.pret or _tp._vehicules.is_empty() or _t < 420:
			return
		var tp: Telepherique = _tp
		# (le joueur du banc est loin de la cabine : il ne compte pas)
		_main.skieur.global_position = tp.global_transform * Vector3(200, 0, 100)
		var xv: Transform3D = (tp._vehicules[0][0] as Node3D).global_transform
		RemonteesDomaine.autres_joueurs = func() -> Array: return [[xv.origin, String(tp.name)], [xv * Vector3(8, 0, 0), ""]]
		_verif("téléphérique : un dedans, un dehors → attend", tp._groupe_incomplet(), "")
		RemonteesDomaine.autres_joueurs = func() -> Array: return [[xv.origin, String(tp.name)], [xv * Vector3(0.5, 0, 0), String(tp.name)]]
		_verif("téléphérique : tous dedans → part", not tp._groupe_incomplet(), "")
		RemonteesDomaine.autres_joueurs = func() -> Array: return [[xv.origin, String(tp.name)], [xv * Vector3(60, 0, 0), ""]]
		_verif("téléphérique : l'autre à 60 m → part", not tp._groupe_incomplet(), "")
		_places_gardees()
		RemonteesDomaine.autres_joueurs = Callable()
		_suite = [[_tp, 18.0]]
		var tri: LigneRemontee = null
		var tcd: LigneRemontee = null
		for e2 in rd.lignes:
			var l2: LigneRemontee = e2[0]
			if l2.tricable():
				tri = l2
			elif l2.famille.begins_with("cabine") and not l2.vaetvient() and l2.jumelee == null:
				tcd = l2
		_suite.append([tri, 40.0])
		_suite.append([tcd, 15.0])
		_ph = 5
	elif _ph == 5:
		rd.quitter()
		RemonteesDomaine.compagnons = Callable()
		if _suite.is_empty():
			_fin()
			return
		_main.aller_a_remontee(_suite[0][0])
		_t0 = _t
		_parti = false
		_ph = 6
	elif _ph == 6:
		_essai_cabine(_suite[0][0], float(_suite[0][1]), rd)
	if _t > 20000:
		_verif("délai", false, "phase %d" % _ph)
		_fin()


## Compagnon dans une cabine au départ, nous à `ecart` m sur le quai : même cabine, autre place.
func _essai_cabine(lg: LigneRemontee, ecart: float, rd: RemonteesDomaine) -> void:
	if not lg.pret or _t - _t0 < 400:
		return
	if not _parti:
		rd._repos = 1.0e6              # (pas d'embarquement tant que le compagnon n'est pas placé)
		rd._sortie_cabine = []
		rd._reste_cabine = []
		for i in range(lg.nombre_vehicules()):
			var ok: bool = lg.zone_vehicule(i) == "gare_aval" and lg.vehicule_a_jour(i)
			if ok and lg.vaetvient():
				ok = (lg as Telepherique).portes_ouvertes()
			elif ok:
				var z: Array = lg.zone(float(lg._vehicules[i][1]))
				ok = float(z[1]) > float(z[2]) * 0.55 and float(z[1]) < float(z[2]) * 0.8
			if not ok:
				continue
			_siege = i
			_parti = true
			break
		if not _parti:
			if _t - _t0 > 6000:
				_verif("cabine au départ : %s" % lg.name, false, "aucune")
				_suite.pop_front()
				_ph = 5
			return
		RemonteesDomaine.compagnons = func(l: LigneRemontee) -> Array: return [[_siege, 0.0, 0.0]] if l == lg else []
		rd._repos = 0.0
		_t0 = _t - 400
	var v: VehiculeRemontee = lg.vehicule(_siege)
	if rd.a_bord.is_empty() and _t - _t0 < 460:
		var arr: Vector3 = lg.global_transform.basis * Vector3(0, 0, ecart)
		_main.skieur.global_position = Vector3(v.global_position.x + arr.x, v.to_global(v.place_assise(0)).y, v.global_position.z + arr.z)
		_main.skieur.velocity = Vector3.ZERO
		return
	var b: Array = rd.a_bord
	_verif("%s à %.0f m : même cabine, autre place" % [lg.name, ecart], b.size() >= 3 and b[0] == lg and int(b[1]) == _siege
		and not rd._places_prises(lg, _siege).has(int(b[2])), "cabine %d, à bord %s" % [_siege, str(b.slice(1, 3))])
	_suite.pop_front()
	_ph = 5


## Places gardées : joueurs loin de la gare → autant de places libres que de joueurs ; groupe à la gare → vide.
func _places_gardees() -> void:
	OccupationRemontees.heure_forcee = 10.25
	var g: Vector3 = _lg.global_position
	_main.skieur.global_position = g + Vector3(3000, 0, 0)
	for nb in [1, 3, 9]:
		RemonteesDomaine.autres_joueurs = func() -> Array:
			var l: Array = []
			for k in range(nb):
				l.append([g + Vector3(2000 + k, 0, 0), ""])
			return l
		var pl: int = _lg.places_vehicule()
		var mx: int = 0
		for i in range(200):
			mx = maxi(mx, OccupationRemontees.occupants(_lg, pl, i, 1, true))
		_verif("%d joueurs, %d places" % [nb + 1, pl], mx <= maxi(pl - nb - 1, 0), "%d passagers au plus" % mx)
	RemonteesDomaine.autres_joueurs = func() -> Array: return [[g, ""], [g + Vector3(20, 0, 0), ""]]
	var tot: int = 0
	for i2 in range(200):
		tot += OccupationRemontees.occupants(_lg, _lg.places_vehicule(), i2, 1, true)
	_verif("groupe à la gare : privatisé", tot == 0, "%d" % tot)
	RemonteesDomaine.autres_joueurs = Callable()
	for i3 in range(200):
		tot += OccupationRemontees.occupants(_lg, _lg.places_vehicule(), i3, 1, true)
	_verif("seul : remontées remplies comme avant", tot > 0, "%d" % tot)
	OccupationRemontees.heure_forcee = -1.0
