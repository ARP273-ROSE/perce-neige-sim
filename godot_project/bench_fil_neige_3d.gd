## Banc du fil neige du Replat : le skieur chaussé, posé au départ, attrape une poignée et arrive en haut.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _fil: FilNeige = null
var _t: float = -1.0
var _pris: bool = false
var _vmax: float = 0.0
var _smax: float = 0.0


func _initialize() -> void:
	HeureJeu.regler(2026, 2, 21, 11, 0, 1.0, false)
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


func _fin(ok: bool, txt: String) -> void:
	print("%s fil neige — %s" % ["[OK]  " if ok else "[ECHEC]", txt])
	print("BENCH_FIL_NEIGE " + ("OK" if ok else "ECHEC"))
	FinBanc.quitter(self, _main, 0 if ok else 1)


func _tick() -> void:
	_f += 1
	var relief = _main.get("relief")
	if relief == null or not relief.pret or _f < 30:
		return
	if not _main.mode_skieur:
		_main.basculer_skieur()
		return
	if _main.remontees == null or not _main.remontees.pret or _main.domaine == null or not _main.domaine.pret:
		return
	var sk: SkieurJoueur = _main.skieur
	if _fil == null:
		_fil = _main.remontees.get_node_or_null("FilNeige")
		if _fil == null:
			_fin(false, "absent")
		return
	if _t < 0.0 or (_t < 4.0):
		_t = maxf(_t, 0.0) + 1.0 / 60.0
		var q: Vector2 = _fil.a + _fil._u * 3.0 + _fil._w * -0.45
		if not sk.chausse:
			sk.basculer_ski(true)
		sk.embarque = false
		sk.support = null
		sk.global_position = Vector3(q.x, relief.hauteur_sol(q.x, q.y) + 0.05, q.y)
		sk._v_ski = Vector3.ZERO
		return
	_t += 1.0 / 60.0
	var p: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	var s: float = (p - _fil.a).dot(_fil._u)
	_smax = maxf(_smax, s)
	if _fil._tenu:
		_pris = true
		_vmax = maxf(_vmax, _fil._v)
	if _pris and s > _fil._L - 5.0:
		_fin(absf(_vmax - FilNeige.VITESSE) < 0.05, "arrivé en %.0f s, %.0f m, vitesse maxi %.1f m/s" % [_t - 4.0, s, _vmax])
	elif _t > 330.0:
		_fin(false, "pris %s, au plus loin %.0f m sur %.0f, à %.1f m de travers" % [_pris, _smax, _fil._L, (p - _fil.a).dot(_fil._w)])
