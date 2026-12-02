## Banc « embarquer ensemble » (mode réseau, compagnon simulé) : un autre joueur vient de prendre le siège qui part ; à
## 4 m on monte à côté de lui, à 45 m non (rayon 20 m).
extends SceneTree

var _main: Node = null
var _f: int = 0
var _lg: LigneRemontee = null
var _tp: Telepherique = null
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
	if not _lg.pret or not _lg.roule:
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
			# téléphérique : un joueur dedans, un autre à 8 m de la cabine → on attend ; tous dedans → on part
			rd.quitter()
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
		RemonteesDomaine.autres_joueurs = Callable()
		_fin()
	if _t > 6000:
		_verif("délai", false, "phase %d" % _ph)
		_fin()
