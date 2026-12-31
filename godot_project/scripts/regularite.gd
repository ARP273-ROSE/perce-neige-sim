extends RefCounted
## Régularité du défilement à ski, image par image (30/12/2026 : « le défilement du décor sous les skis a une tendance de
## saccade légère », sur une machine qui n'est pas à la peine — la moyenne d'images par seconde ne le voit pas).
## À chaque image, un point de la neige pris 6 m devant le skieur à l'image d'avant est projeté par la caméra d'avant et par
## celle de maintenant : son déplacement à l'écran, en pixels. Trois écarts, en pixels, au défilement régulier (vitesse à
## l'écran lissée sur ± DEMI images) :
##   mouvement : ce que le jeu a calculé, à durée d'image égale (sol à facettes, caméra qui sautille) ;
##   horloge   : durée donnée au calcul (delta) contre durée réellement passée à l'écran ;
##   total     : les deux ensemble, ce que l'œil reçoit.

const DEMI: int = 4
const DEVANT: float = 6.0
const V_MIN: float = 3.0                    # m/s : à l'arrêt, rien ne défile
const IMAGES_MAX: int = 30000

var hz: float = 60.0
var synchro: bool = true                    # affichage calé sur l'écran : une image y reste un nombre entier de périodes
var _cam: Transform3D
var _fov: float = 70.0
var _pied: Vector3 = Vector3.INF
var _cap: Vector3 = Vector3.FORWARD
var _t: int = -1
var _suite: int = 0                         # change à chaque coupure (arrêt, saut de caméra) : pas de lissage à travers
var _d: PackedVector2Array = PackedVector2Array()
var _dt: PackedFloat32Array = PackedFloat32Array()
var _aff: PackedFloat32Array = PackedFloat32Array()
var _suites: PackedInt32Array = PackedInt32Array()


func vider() -> void:
	_d.clear()
	_dt.clear()
	_aff.clear()
	_suites.clear()
	couper()


func couper() -> void:
	_t = -1
	_suite += 1


func images() -> int:
	return _d.size()


static func _ecran(cam: Transform3D, fov: float, haut: float, p: Vector3) -> Vector2:
	var l: Vector3 = cam.affine_inverse() * p
	if l.z > -0.3:
		return Vector2.INF
	var f: float = haut * 0.5 / tan(deg_to_rad(fov) * 0.5)
	return Vector2(l.x, -l.y) * (f / -l.z)


## Une image : caméra telle qu'elle sera dessinée, pied du skieur sur la neige, vitesse, delta reçu, heure (µs).
func noter(cam: Transform3D, fov: float, haut: float, pied: Vector3, v: Vector3, delta: float, t_us: int) -> void:
	var vh: Vector3 = Vector3(v.x, 0.0, v.z)
	if vh.length() < V_MIN or _d.size() >= IMAGES_MAX:
		couper()
		return
	if _t >= 0:
		var g: Vector3 = _pied + _cap * DEVANT
		var a: Vector2 = _ecran(_cam, _fov, haut, g)
		var b: Vector2 = _ecran(cam, fov, haut, g)
		var reel: float = float(t_us - _t) / 1.0e6
		if a == Vector2.INF or b == Vector2.INF or reel > 0.25 or pied.distance_to(_pied) > 5.0:
			couper()
		else:
			_d.append(b - a)
			_dt.append(delta)
			_aff.append(maxf(roundf(reel * hz), 1.0) / hz if synchro else reel)
			_suites.append(_suite)
	_cam = cam
	_fov = fov
	_pied = pied
	_cap = v.normalized()
	_t = t_us


static func _rangs(a: PackedFloat32Array) -> Array:
	if a.is_empty():
		return [0.0, 0.0, 0.0, 0.0]
	a.sort()
	return [a[a.size() / 2], a[int(a.size() * 0.95)], a[int(a.size() * 0.99)], a[a.size() - 1]]


## {n, defilement (px par image, médiane), mouvement, horloge, total : [médiane, p95, p99, max] en px, inegales : part des
## images restées à l'écran plus ou moins longtemps que la plupart, en %}
func bilan() -> Dictionary:
	var mv: PackedFloat32Array = PackedFloat32Array()
	var ho: PackedFloat32Array = PackedFloat32Array()
	var tt: PackedFloat32Array = PackedFloat32Array()
	var df: PackedFloat32Array = PackedFloat32Array()
	var durees: PackedFloat32Array = _aff.duplicate()
	durees.sort()
	var mode: float = durees[durees.size() / 2] if not durees.is_empty() else 0.0
	var inegales: int = 0
	for i in range(_d.size()):
		if absf(_aff[i] - mode) > 0.25 * mode:
			inegales += 1
		if i < DEMI or i + DEMI >= _d.size() or _suites[i - DEMI] != _suites[i + DEMI]:
			continue
		var s: Vector2 = Vector2.ZERO
		var sdt: float = 0.0
		for k in range(i - DEMI, i + DEMI + 1):
			s += _d[k]
			sdt += _dt[k]
		if sdt <= 0.0:
			continue
		var r: Vector2 = s / sdt
		mv.append((_d[i] - r * _dt[i]).length())
		ho.append(r.length() * absf(_dt[i] - _aff[i]))
		tt.append((_d[i] - r * _aff[i]).length())
		df.append(_d[i].length())
	return {"n": mv.size(), "defilement": _rangs(df)[0], "mouvement": _rangs(mv), "horloge": _rangs(ho), "total": _rangs(tt),
		"inegales": 100.0 * inegales / maxi(_d.size(), 1)}


func texte() -> String:
	var b: Dictionary = bilan()
	if int(b["n"]) < 30:
		return "  régularité du défilement à ski : pas assez d'images en glisse (%d)" % int(b["n"])
	var t: String = "  régularité du défilement à ski, écart en pixels (médiane / p95 / p99 / max) sur %d images, défilement %.1f px par image, écran %.0f Hz :" % [b["n"], b["defilement"], hz]
	for nom in ["mouvement", "horloge", "total"]:
		t += " %s %.2f / %.2f / %.2f / %.1f ;" % ([nom] + (b[nom] as Array))
	return t + " durées d'affichage inégales %.1f %%" % float(b["inegales"])
