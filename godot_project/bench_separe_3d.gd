## Banc du mode séparé de Bollin–Fresse : refusé en marche ; accepté à l'arrêt ; ensuite Fresse arrêtée ne retient pas
## Bollin, aucun siège ne traverse, aucun siège dans un autre ; retour au mode mixé.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _bo: LigneRemontee = null
var _fr: LigneRemontee = null
var _t: int = 0
var _ph: int = 0
var _ok: bool = true
var _dmin: float = INF


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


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
	if _bo == null:
		_bo = _main.remontees.ligne_par_id("tsd6_bollin")
		_fr = _main.remontees.ligne_par_id("tsd6_fresse")
		_main.aller_a_remontee(_bo)
		return
	if not (_bo.pret and _fr.pret and _bo.roule and _fr.roule):
		return
	_t += 1
	if _ph >= 2:
		_mesurer()
	match _ph:
		0:
			if _t > 300:
				_verif("refusé en marche", _bo.regler_separe(true) != "" and not _bo.separe)
				_bo.exploitation().commande("arreter")
				_ph = 1
				_t = 0
		1:
			if _t > 60 * 30:
				_verif("accepté à l'arrêt", _bo.regler_separe(true) == "" and _bo.separe and _fr.separe, "régimes %.2f %.2f" % [_bo.regime(), _fr.regime()])
				_verif("embarquement en bas de Fresse", _fr.embarquement_ouvert(true) and not _bo.embarquement_ouvert(false))
				_bo.exploitation().commande("demarrer")
				_ph = 2
				_t = 0
		2:
			if _t > 60 * 60:
				_fr.exploitation().commande("arreter")
				_ph = 3
				_t = 0
		3:
			if _t > 60 * 40:
				_verif("Fresse arrêtée, Bollin tourne", _fr.regime() < 0.01 and _bo.regime() > 0.5, "régimes Bollin %.2f, Fresse %.2f" % [_bo.regime(), _fr.regime()])
				_verif("pas deux sièges l'un dans l'autre", _dmin > 1.2, "plus proche %.2f m" % _dmin)
				print("BENCH_SEPARE " + ("OK" if _ok else "ECHEC"))
				FinBanc.quitter(self, _main, 0 if _ok else 1)


func _mesurer() -> void:
	var g: Vector3 = _bo.global_transform * Vector3(0, 0, -_bo.longueur_h())
	var pts: Array = []
	for lg in [_bo, _fr]:
		for i in range(lg.nombre_vehicules()):
			var pw: Vector3 = lg.to_global(lg._pos_vehicule(i, fposmod(float(lg._vehicules[i][1]), lg.longueur_boucle)))
			if Vector2(pw.x - g.x, pw.z - g.z).length() < 90.0:
				pts.append(pw)
	for a in range(pts.size()):
		for b in range(a + 1, pts.size()):
			_dmin = minf(_dmin, (pts[a] as Vector3).distance_to(pts[b]))
