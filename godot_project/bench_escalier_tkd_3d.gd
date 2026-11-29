## Banc de l'escalier de la gare de départ des TKD (retour d'essai PC du 29/11/2026 : « je n'arrive pas à prendre
## l'escalier pour monter dans la gare du bas des TKD ») : à pied, du pied de l'escalier jusqu'au milieu de la
## passerelle (TeleskiGare._collisions_escalier), en 25 s au plus, sans passer à travers le caillebotis.
extends SceneTree
var _main: Node = null
var _f: int = 0
var _t0: int = 0
var _t: float = -1.0
var _lg: LigneRemontee = null
var _but: Vector3
var _ok: bool = true
var _cles: Array = ["tkd_chardonnet", "tkd_combe_folle"]
var _k: int = 0


func _initialize() -> void:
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
	var sk: SkieurJoueur = _main.skieur
	if _lg == null:
		_lg = _main.remontees.ligne_par_id(_cles[_k])
		_main.aller_a_remontee(_lg)
		_t = -6.0
		return
	if not _lg.pret:
		return
	_t += 1.0 / 60.0
	if _t < 0.0:
		return
	var xf: Transform3D = _lg.global_transform
	var cx: float = _lg.x_poulie(true)
	var z0: float = TeleskiGare.Z_ESCALIER
	var y0: float = _lg.terrain(0.0)
	var tg := TeleskiGare.new(_lg)
	var ya: float = y0 + tg._y_passerelle(z0)
	var hesc: float = ya - _lg._sol(cx, z0 - 2.5)
	var ze: float = z0 - hesc / TeleskiGare.PENTE_ESCALIER
	var zm: float = (z0 + tg._z_fin_passerelle(_lg.l_gare)) * 0.5
	if _t < 1.0 / 59.0:
		if sk.chausse and sk.has_method("dechausser"):
			sk.dechausser()
		sk.global_position = xf * Vector3(cx, _lg._sol(cx, ze - 1.2) + 0.2, ze - 1.2)
		sk.velocity = Vector3.ZERO
		_but = xf * Vector3(cx, y0 + tg._y_passerelle(zm), zm)
		sk.chemin = [xf * Vector3(cx, ya, z0 + 0.3), _but]
		print("%s : pied %.2f, haut %.2f m (%.1f m), chaussé %s" % [_lg.name, ze, ya - y0, hesc, sk.chausse])
	if _t > 25.0 or sk.chemin.is_empty():
		var p: Vector3 = sk.global_position
		var d: float = Vector2(p.x - _but.x, p.z - _but.z).length()
		var bon: bool = d < 0.8 and absf(p.y - _but.y) < 0.4
		print("%s %s : fin à %.2f m du but, écart de hauteur %.2f m, %.1f s" % ["[OK]  " if bon else "[ECHEC]", _lg.name, d, p.y - _but.y, _t])
		_ok = _ok and bon
		sk.chemin = []
		_k += 1
		_lg = null
		if _k >= _cles.size():
			print("BENCH_ESCALIER_TKD " + ("OK" if _ok else "ECHEC"))
			quit(0 if _ok else 1)
