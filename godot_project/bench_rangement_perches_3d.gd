## Perches débrayables qui rentrent au magasin (retour d'essai du 25/12/2026 : « tes perches se rangent mal ») : une ligne
## d'essai tourne ; on suit chaque perche dans l'arrondi, à son débrayage, puis sur le rail.
##   godot --headless --fixed-fps 60 --path . -s bench_rangement_perches_3d.gd -- [--vitesse=3.0] [--duree=150]
## Contrôle : jamais au-delà du guide du bas, redressée 3 s après son débrayage. Code 1 sinon.
extends SceneTree

var _lg: LigneRemontee = null
var _t: float = 0.0
var _duree: float = 150.0
var _rail: Dictionary = {}
var _entree: float = 0.0
var _arrondi: float = 0.0
var _debrayage: float = 0.0
var _apres: float = 0.0
var _rangees: Dictionary = {}
var _hors: float = -1.0


func _initialize() -> void:
	var v: float = 3.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vitesse="):
			v = float(a.trim_prefix("--vitesse="))
		elif a.begins_with("--duree="):
			_duree = float(a.trim_prefix("--duree="))
	_lg = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	for k in range(41):
		prof.append(Vector2(k * 9.0, k * 9.0 * 0.22))
	_lg.profil = prof
	_lg.famille = "perche_debrayable"
	_lg.pylones = [{"d": 45.0}, {"d": 130.0}, {"d": 215.0}, {"d": 290.0}, {"d": 335.0}]
	_lg.voie = 3.0
	_lg.vitesse = v
	_lg.espacement = 12.0
	_lg.sens_droite = true
	_lg.nom_ligne = "Essai"
	_lg.diametre_cable = 16.0
	root.add_child(_lg)
	await _lg.construire()
	process_frame.connect(_pas)


## Écart de la perche à la verticale, en travers et en long (rad).
func _ecart(i: int) -> Vector2:
	var ve: VehiculeRemontee = _lg._vehicules[i][0]
	var d: Vector3 = (ve._bras.global_transform.basis * Vector3.DOWN).normalized()
	return Vector2(asin(clampf(d.x, -1.0, 1.0)), asin(clampf(d.z, -1.0, 1.0)))


func _pas() -> void:
	_t += 1.0 / 60.0
	for i in range(_lg._vehicules.size()):
		var z: Array = _lg.zone(float(_lg._vehicules[i][1]))
		var e: Vector2 = _ecart(i)
		if _lg._au_magasin[i] >= 0.0:
			if _rail.has(i):
				if _rail[i] < 0.0:
					_rail[i] = _t
					_debrayage = maxf(_debrayage, e.length())
				elif _t - _rail[i] > 3.0:
					_apres = maxf(_apres, e.length())
					_rangees[i] = true
			continue
		_rail.erase(i)
		if z[0] != "gare_aval":
			continue
		var q: float = float(z[1]) - _lg.longueur_zone(true) + _lg.l_gare + PI * LigneRemontee.R_POULIE_TKD
		if q > PI * LigneRemontee.R_POULIE_TKD + 0.7:
			continue
		_rail[i] = -1.0
		var phi: float = _lg._vehicules[i][0]._phi_perche
		if q < 0.0:
			_entree = maxf(_entree, absf(phi))
		else:
			_arrondi = maxf(_arrondi, absf(phi))
		_hors = maxf(_hors, phi - TeleskiGare.plafond_guide_bas(q))
	if _t < _duree:
		return
	print("RANGEMENT : %d perches rentrées ; pied écarté au plus de %.2f m sur le brin retour, %.2f m dans l'arrondi ; au débrayage %.1f°, 3 s après %.2f°" % [
		_rangees.size(), sin(_entree) * 3.65, sin(_arrondi) * 3.65, rad_to_deg(_debrayage), rad_to_deg(_apres)])
	var ok: bool = _rangees.size() >= 3 and _apres < 0.005 and _hors < 0.03
	print("BANC_RANGEMENT ", "OK" if ok else "ECHEC (dépassement du guide %.3f rad)" % _hors)
	quit(0 if ok else 1)
