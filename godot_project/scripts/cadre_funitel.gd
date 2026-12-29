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

const DEMI: float = 1.15              # m, demi-écart des deux pinces d'un même câble (CabineFunitel.cadre)
const JUSQUA: float = 160.0           # m du point de vue : au-delà, l'écart (3 cm) ne se voit pas


## Hauteur du câble dessiné en d, comme le nuanceur : anneau le plus proche glissé le long de sa pente, sinon (changement
## de pas des anneaux) droite entre les deux voisins, chacun à sa flèche.
static func y_pince(lg: LigneRemontee, d: float, montee: bool, milieu: float, z: float) -> float:
	if lg._d_sommets.is_empty():
		lg._fleche_affichee(d, montee)           # (table des sommets de la boucle)
	var e: Array = lg._d_sommets[0 if montee else 1]
	var t: PackedFloat32Array = e[0]
	var j: int = clampi(t.bsearch(d), 1, t.size() - 1)
	var jp: int = j if absf(t[j] - d) < absf(d - t[j - 1]) else j - 1
	if float(e[3][jp]) > 0.0 and absf(t[jp] - d) < float(e[3][jp]):
		return float(e[1][jp]) + float(e[2][jp]) * (d - t[jp]) - lg._fleche(d, montee)
	# (un anneau entre les deux pinces est sur la corde : même correction que le nuanceur ; P/H lu sur la cassure de la flèche)
	const EPS: float = 0.1
	var w: float = maxf(2.0 * lg._fleche(milieu, montee) - lg._fleche(milieu - EPS, montee) - lg._fleche(milieu + EPS, montee), 0.0) / EPS
	var ya: float = float(e[1][j - 1]) - lg._fleche(t[j - 1], montee) + 0.5 * w * maxf(z - absf(t[j - 1] - milieu), 0.0)
	var yb: float = float(e[1][j]) - lg._fleche(t[j], montee) + 0.5 * w * maxf(z - absf(t[j] - milieu), 0.0)
	return lerpf(ya, yb,
		(d - t[j - 1]) / maxf(t[j] - t[j - 1], 1e-4))


## À chaque image, après la pose des véhicules : cadres proches reposés sur leurs quatre mors.
static func suivre(lg: LigneRemontee) -> void:
	if lg._n_appuis < 2 or lg._boucle.is_empty():
		return
	var xm: float = signf(lg._x_brin(true))
	var l: float = lg.longueur_h()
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
