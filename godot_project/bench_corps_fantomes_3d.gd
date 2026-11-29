## Banc des corps de collision fantômes (PC, module C++) : retour d'essai PC du 29/11/2026, « des sièges fantômes
## immobiles en gare basse qu'on voit pas et qui empêchent d'avancer jusqu'à la marque stop ». Le noyau ne posait le
## corps d'un véhicule qu'à moins de 60 m du point de vue : au-delà, le corps restait actif à sa dernière place.
## Le skieur va à la gare aval d'un télésiège ; pendant 60 s, toutes les 2 s, tout corps de collision actif (couche
## non nulle) à plus de 3 m de son véhicule est un fantôme.
extends SceneTree
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _att: int = 0
var _fant: int = 0
var _mes: int = 0
var _actifs_max: int = 0


func _initialize() -> void:
	OS.set_environment("NOYAU", "1")
	LigneRemontee.noyau_desactive = false
	OccupationRemontees.heure_forcee = 11.0
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _tick() -> void:
	_f += 1
	var pm: Node = _main.get("perf_manager")
	if pm != null and not bool(pm.get("banc")):
		pm.set("banc", true)
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if _t0 == 0:
		_t0 = _f
		_main.basculer_skieur()
		return
	if not _main.mode_skieur or _main.remontees == null or not _main.remontees.pret:
		return
	var lg: LigneRemontee = _main.remontees.ligne_par_id(OS.get_environment("CLE") if OS.has_environment("CLE") else "tsd6_grattalu")
	if _att == 0:
		_main.aller_a_remontee(lg)
	_att += 1
	if _att < 400 or _att % 120 != 0:
		return
	_mes += 1
	var actifs: int = 0
	for e in _main.remontees.lignes:
		var l2: LigneRemontee = e[0]
		for i in range(mini(l2._corps.size(), l2._vehicules.size())):
			if l2._corps[i] == null:
				continue
			var co: StaticBody3D = l2._corps[i][0]
			if co.collision_layer == 0:
				continue
			actifs += 1
			var v: Node3D = l2._vehicules[i][0]
			var d: float = co.global_position.distance_to(v.global_position)
			if d > 3.0:
				_fant += 1
				if _fant <= 5:
					print("FANTOME %s véhicule %d à %.1f m de son corps" % [l2.name, i, d])
	_actifs_max = maxi(_actifs_max, actifs)
	if _mes >= 30:
		print("CORPS actifs max %d, fantômes %d sur %d relevés" % [_actifs_max, _fant, _mes])
		print("BENCH_CORPS_FANTOMES ", "OK" if _fant == 0 else "ECHEC")
		quit(0 if _fant == 0 else 1)
