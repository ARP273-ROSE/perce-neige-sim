## Banc des quais (02/12/2026) : téléskis, télécabines, 3S, téléphériques — des gens attendent, montent et descendent un à
## un, personne ne saute d'un endroit à l'autre. Avec un écran : captures dans _shots_tmp (argument « images »).
##   godot --headless --fixed-fps 60 --path godot_project -s bench_quais_3d.gd
extends SceneTree

const CAS: Array = [["tk", false], ["tbar", false], ["tcd", true], ["3s", true], ["tph", true], ["funi", true]]
var _main: Node = null
var _f: int = 0
var _ok: bool = true
var _il: int = 0
var _cote: int = 0
var _lg: LigneRemontee = null
var _t: int = 0
var _cam: Camera3D = null
var _sorties: int = 0
var _saut: float = 0.0
var _prec: Dictionary = {}
var _vus: Dictionary = {}
var _dessin_max: int = 0
var _baisse: int = 0
var _nb_prec: Dictionary = {}
var _images: bool = false
var _seuls: Array = []


func _initialize() -> void:
	_images = "images" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cas="):
			_seuls = Array(a.substr(4).split(","))
	OccupationRemontees.heure_forcee = 10.25
	HeureJeu.regler(2026, 2, 21, 11, 0, 1.0, false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s — %s" % ["[OK]  " if cond else "[ECHEC]", label, detail])
	_ok = _ok and cond


func _genre(lg: LigneRemontee) -> String:
	if lg is Funival:
		return "funi"
	if lg.vaetvient():
		return "tph"
	if lg.tricable():
		return "3s"
	if lg.famille == "perche_debrayable":
		return "tk"
	if lg.famille == "perche_tbar":
		return "tbar"
	return "tcd" if lg.famille.begins_with("cabine") else ""


func _cacher(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			c.visible = false
		_cacher(c)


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
	if _il >= CAS.size():
		return
	var g: String = CAS[_il][0]
	if not _seuls.is_empty() and not g in _seuls:
		_il += 1
		if _il >= CAS.size():
			_finir()
		return
	if _lg == null:
		for e in _main.remontees.lignes:
			if _genre(e[0]) == g:
				_lg = e[0]
				break
		if _lg == null:
			print("(pas de ligne ", g, ")")
			_il += 1
			return
		_main.aller_a_remontee(_lg)
		_cam = Camera3D.new()
		_cam.far = 4000
		_main.add_child(_cam)
		_t = 0
		return
	if not _lg.pret:
		return
	_cam.make_current()
	_t += 1
	var L: float = _lg.longueur_h()
	var aval: bool = _cote == 0
	var sg: float = 1.0 if aval else -1.0
	var z0: float = 0.0 if aval else -L
	var xb: float = _lg._x_brin(true)
	var y: float = _lg.terrain(0.0 if aval else L)
	# (en bas : à l'extérieur du brin montant ; en haut : près de la sortie)
	var op: Vector3 = Vector3(xb + signf(xb) * 9.0, y + 2.6, z0 + sg * 3.0)
	var ci: Vector3 = Vector3(xb, y + 1.0, z0 + sg * 5.0)
	if g == "tk" or g == "tbar":
		op = Vector3(xb + signf(xb) * 6.0, y + 2.2, z0 - sg * 14.0)
		ci = Vector3(xb, y + 1.0, z0 - sg * 4.0)
	if g == "funi" and _lg._vehicules.size() > 0:
		# au bout du quai, dans l'axe, au-dessus des gradins
		var d_q: float = (_lg as Funival)._x_quai(aval) + (-19.0 if aval else 12.0)
		op = Vector3(5.5, _lg.y_voie(clampf(d_q, 0.0, L)) + 6.0, -d_q)
		ci = Vector3(1.5, _lg.y_voie(clampf((_lg as Funival)._x_quai(aval), 0.0, L)) + 1.5, -(_lg as Funival)._x_quai(aval))
	_cam.global_position = _lg.global_transform * op
	_cam.look_at(_lg.global_transform * ci, Vector3.UP)
	# (le joueur derrière la caméra : le détail des lignes se règle sur lui)
	if _t < 3:
		(_main.skieur as Node3D).global_position = _cam.global_position + Vector3(0, 1, 0)
	var sp: SkieursPistes = _main.domaine.skieurs if _main.get("domaine") != null and _main.domaine.get("skieurs") != null else _trouver(_main)
	if sp == null:
		_verif("skieurs trouvés", false)
		_finir()
		return
	_dessin_max = maxi(_dessin_max, sp.positions.size())
	# (d'une image à la suivante seulement : parti sur la piste puis revenu, il garde son numéro, plus loin)
	var ici: Dictionary = {}
	for d in sp._descendus:
		var id: int = int(d["id"])
		if not _vus.has(id):
			_vus[id] = true
			_sorties += 1
		elif _prec.has(id):
			_saut = maxf(_saut, (_prec[id] as Vector2).distance_to(d["q"]))
		ici[id] = d["q"]
	_prec = ici
	if _images and _t in [500, 800]:
		_cacher(get_root())
		RenderingServer.force_draw()
		get_root().get_texture().get_image().save_png("res://../../_shots_tmp/q_%s_%s_%d.png" % [g, "aval" if aval else "amont", _t])
	if _t >= (820 if _images else (9000 if g in ["tph", "funi"] else 3000)):
		print("%s %s %s : dessinés %d au plus, sorties %d, saut %.2f m" % [g, _lg.name, "aval" if aval else "amont", _dessin_max, _sorties, _saut])
		_verif("%s : personne ne saute" % g, _saut < 0.35, "%.2f m par image" % _saut)
		if aval:
			_verif("%s : du monde au départ" % g, _dessin_max >= 3, str(_dessin_max))
		else:
			_verif("%s : on sort en haut" % g, _sorties >= 2, str(_sorties))
		_cote = 1 - _cote
		_t = 0
		_dessin_max = 0
		_sorties = 0
		_saut = 0.0
		_prec.clear()
		_vus.clear()
		if _cote == 0:
			_lg = null
			_cam.queue_free()
			_il += 1
			if _il >= CAS.size():
				_finir()
		else:
			_main.aller_a_remontee(_lg)


func _trouver(n: Node) -> SkieursPistes:
	for c in n.get_children():
		if c is SkieursPistes:
			return c
		var r: SkieursPistes = _trouver(c)
		if r != null:
			return r
	return null


func _finir() -> void:
	OccupationRemontees.heure_forcee = -1.0
	print("BENCH_QUAIS " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if _ok else 1)
