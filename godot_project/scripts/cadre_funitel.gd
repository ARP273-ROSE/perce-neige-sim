class_name CadreFunitel
extends RefCounted
## Cadre rigide du funitel posé sur ses deux câbles par ses quatre pinces.
##
## Deux pinces par câble, à ±DEMI du milieu du cadre : chacune porte la moitié de la cabine, et entre elles le câble est
## droit, tenu par les mors. Le câble dessiné cassait en un seul point, au milieu du cadre : au droit des pinces il passait
## 2,6 cm au-dessus des mors en moyenne, 4,5 cm au pire (relevé à la Perdrix, banc_pinces_funitel du 28/12/2026 ; le mors ne
## dépasse le câble que de 2 cm) — « on dirait que les pinces ne s'accrochent pas au câble ».
## Mécanique : la flèche d'une charge P en a est linéaire en a de chaque côté du point regardé ; deux demi-charges en a ± z
## donnent donc la même flèche au-delà des pinces, et entre elles la corde : f(d) = f₁(d) − (P/H)·(z − |d − a|)/2. Le
## nuanceur du câble fait cette correction (demi_cadre) et pose un anneau sous chaque pince ; suivre() pose le cadre sur
## ces deux points (hauteur moyenne, pente de la corde), au près seulement.

const DEMI: float = 0.60              # m, demi-écart des deux pinces d'un même câble (CabineFunitel.cadre) : chariot de 1,2 à 1,4 m
                                      # sur les photos, l'entraxe des câbles et la porte pour étalons — ESTIMÉ (1,15 avant le 30/12/2026)
const JUSQUA: float = 160.0           # m du point de vue : au-delà, l'écart (3 cm) ne se voit pas


## Portée [x1, x2] de d entre deux appuis ; vide hors des appuis.
static func _portee(lg: LigneRemontee, d: float) -> PackedFloat32Array:
	var n: int = lg._n_appuis
	if n < 2 or d <= lg._appuis[0] or d >= lg._appuis[n - 1]:
		return PackedFloat32Array()
	var k: int = clampi(lg._appuis.bsearch(d), 1, n - 1)
	return PackedFloat32Array([lg._appuis[k - 1], lg._appuis[k]])


## Anneau j du câble tel que le nuanceur le dessine (accrocher et fleche_points, ligne à ligne) : glissé sous la pince la plus
## proche de sa portée, celle de la cabine voisine du train comprise, puis abaissé de la flèche, la corde sous chaque cadre
## arrêtée à l'appui. (La même cassure lue sur la flèche se trompait sur un pylône : 1,2 cm.)
static func _anneau(lg: LigneRemontee, e: Array, j: int, montee: bool, milieu: float, z: float) -> Vector2:
	var x: float = e[0][j]
	var y: float = e[1][j]
	z = DEMI / sqrt(1.0 + float(e[2][j]) * float(e[2][j]))       # (le long du câble → à plat, avec la pente de cet anneau : le nuanceur fait de même)
	var charges: Array = lg._charges[0 if montee else 1] if lg._charges.size() == 2 else []
	var xs: PackedFloat32Array = _portee(lg, x)
	if not xs.is_empty():
		var h: float = maxf(float(e[3][j]), 2.0 * float(e[3][j]) - z)      # (un anneau sous chacune des deux pinces)
		var c: float = x
		for q in charges:
			var a: float = (q as Vector2).x
			if absf(a - milieu) > 8.0 or a <= xs[0] or a >= xs[1]:
				continue
			a += -z if x < a else z
			if a > xs[0] and a < xs[1] and absf(a - x) < h:
				h = absf(a - x)
				c = a
		y += float(e[2][j]) * (c - x)
		x = c
	y -= lg._fleche(x, montee)
	xs = _portee(lg, x)
	if not xs.is_empty():
		for q in charges:
			var a2: float = (q as Vector2).x
			if absf(a2 - milieu) < 8.0 and a2 > xs[0] and a2 < xs[1]:
				y += (q as Vector2).y * 0.5 * maxf(minf(z, minf(a2 - xs[0], xs[1] - a2)) - absf(x - a2), 0.0)
	return Vector2(x, y)


## Hauteur du câble dessiné en d : droite entre les deux anneaux voisins, une fois glissés. (Avec des pinces à 1,2 m l'une de
## l'autre et un anneau tous les 2 m, une pince sur deux tombe entre deux anneaux.)
static func y_pince(lg: LigneRemontee, d: float, montee: bool, milieu: float, z: float) -> float:
	if lg._d_sommets.is_empty():
		lg._fleche_affichee(d, montee)           # (table des sommets de la boucle)
	var e: Array = lg._d_sommets[0 if montee else 1]
	var n: int = (e[0] as PackedFloat32Array).size()
	var j: int = clampi((e[0] as PackedFloat32Array).bsearch(d), 1, n - 1)
	var a: Vector2 = _anneau(lg, e, j - 1, montee, milieu, z)
	var b: Vector2 = _anneau(lg, e, j, montee, milieu, z)
	if d > b.x and j + 1 < n:
		a = b
		b = _anneau(lg, e, j + 1, montee, milieu, z)
	elif d < a.x and j >= 2:
		b = a
		a = _anneau(lg, e, j - 2, montee, milieu, z)
	return lerpf(a.y, b.y, (d - a.x) / maxf(b.x - a.x, 1e-4))


## À chaque image, après la pose des véhicules : cadres proches reposés sur leurs quatre mors.
static func suivre(lg: LigneRemontee) -> void:
	if lg._n_appuis < 2 or lg._boucle.is_empty():
		return
	var xm: float = signf(lg._x_brin(true))
	var l: float = lg.longueur_h()
	var zeros: PackedFloat32Array = PackedFloat32Array()
	zeros.resize(64)
	var dv: Array = [zeros, zeros.duplicate()]
	for e in lg._vehicules:
		var v: VehiculeRemontee = e[0]
		if v == null or not v.visible or v._pince == null:
			continue
		var p: Vector3 = v.position
		if Vector2(p.x - lg.point_vue.x, p.z - lg.point_vue.z).length_squared() > JUSQUA * JUSQUA:
			continue
		var d: float = -p.z
		if d <= 0.0 or d >= l:
			continue                   # (en gare : posé sur le rail)
		var m: bool = lg._cote(p) == xm
		var a: float = v._pince.rotation.x
		var z: float = DEMI * cos(a)
		var y0: float = y_pince(lg, d - z, m, d, z)
		var y1: float = y_pince(lg, d + z, m, d, z)
		# (nez de gare : du rail au câble sur 3 m)
		var k: float = smoothstep(0.0, 3.0, minf(d, l - d))
		v.position.y = lerpf(p.y, (y0 + y1) * 0.5, k)
		v.inclinaison(lerpf(a, atan2(y1 - y0 if m else y0 - y1, 2.0 * z), k))
		# (le noyau pose la suspente seule : le cadre prend le même roulis)
		v.phi = v._susp.rotation.x
		v.psi = v._susp.rotation.z
		v._poser_suspente()
		if v.psi != 0.0 and lg._charges.size() == 2:
			var ch: Array = lg._charges[0 if m else 1]
			for j in mini(ch.size(), 64):
				if absf((ch[j] as Vector2).x - d) < 0.5:
					var t: PackedFloat32Array = dv[0 if m else 1]
					t[j] = devers(v)
					dv[0 if m else 1] = t
					break
	_poser_devers(lg, dv)


## Ce dont monte (m) le câble du côté +x de la ligne sous le cadre penché du véhicule ; l'autre descend d'autant.
static func devers(v: VehiculeRemontee) -> float:
	return signf(v.transform.basis.x.x) * sin(v.psi) * v.ecart_funitel * 0.5


static func _poser_devers(lg: LigneRemontee, dv: Array) -> void:
	for mat in lg._mats_charges():
		if mat == null:
			continue
		mat.set_shader_parameter("devers", true)
		mat.set_shader_parameter("x_brins", Vector2(lg._x_brin(true), lg._x_brin(false)))
		for k in 2:
			var packs: PackedVector4Array = PackedVector4Array()
			for j in 16:
				packs.append(Vector4(dv[k][j * 4], dv[k][j * 4 + 1], dv[k][j * 4 + 2], dv[k][j * 4 + 3]))
			mat.set_shader_parameter("devers_m" if k == 0 else "devers_d", packs)
