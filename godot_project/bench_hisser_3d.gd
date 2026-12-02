## Banc de l'escalade (touche Espace) : le skieur à pied, dans le passage des cabines du 3S en bas, remonte sur le quai.
extends SceneTree

var _main: Node = null
var _f: int = 0
var _lg: LigneRemontee = null
var _t: int = 0
var _y0: float = 0.0
var _n: int = 0
var _essais: Array = []


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(_main)
	process_frame.connect(_tick)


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
		for e in _main.remontees.lignes:
			if (e[0] as LigneRemontee).tricable():
				_lg = e[0]
		_main.aller_a_remontee(_lg)
		return
	if not _lg.pret:
		return
	_t += 1
	if _t < 240:
		return
	var sk: SkieurJoueur = _main.skieur
	var k: int = (_t - 240) % 150
	var zs: Array = [_lg.l_gare - 8.0, _lg.l_gare - 5.0, _lg.l_gare - 2.0]
	if _n >= zs.size() * 2:
		var ok: int = _essais.filter(func(x: Array) -> bool: return x[1]).size()
		print("%s hisser — %s" % ["[OK]  " if ok >= 4 else "[ECHEC]", str(_essais)])
		print("BENCH_HISSER " + ("OK" if ok >= 4 else "ECHEC"))
		FinBanc.quitter(self, _main, 0 if ok >= 4 else 1)
		return
	var z: float = zs[_n % zs.size()]
	var cote: float = 1.0 if _n < zs.size() else -1.0
	if k == 0:
		if sk.chausse:
			sk.basculer_ski()
		sk.embarque = false
		sk.support = null
		sk.velocity = Vector3.ZERO
		sk.global_position = _lg.global_transform * Vector3(cote * (_lg.voie * 0.5 + Machinerie3S.DEMI_TRANCHEE - 0.5), Machinerie3S.new(_lg).y_plancher(true) + 0.3, z)
	elif k == 60:
		_y0 = sk.global_position.y
	elif k > 60 and k < 140:
		# vers le quai, en travers
		var d: Vector3 = _lg.global_transform.basis.x * (cote if k % 2 == 0 else cote)
		sk._cap = atan2(-d.x, -d.z)
		if k % 10 == 0:
			sk.global_position += d * 0.10
			var r: bool = sk.hisser()
			if k == 70:
				var l: Vector3 = _lg.to_local(sk.global_position)
				print("HIS z %.0f local %s sol %s quai %.2f terrain %.2f chausse %s embarque %s assis %s support %s rendu %s : %s" % [z, l, sk.is_on_floor(), l.y - _lg.terrain(0.0), _lg.terrain(0.0), sk.chausse, sk.embarque, sk.assis, sk.support, r, sk.debug_marche])
	elif k == 149:
		_essais.append(["z %.0f côté %+.0f" % [z, cote], sk.global_position.y - _y0 > 0.2, snappedf(sk.global_position.y - _y0, 0.01)])
		_n += 1
