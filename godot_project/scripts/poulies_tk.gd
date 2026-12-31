extends RefCounted
## Câble des téléskis au passage des pylônes : tangent, puis enroulé au fond de la gorge, puis tangent (retour d'essai du
## 30/12/2026 : « ça reste au-dessus de la poulie, la courbe est pas bonne, ça rentre dans la poulie »). Avant, un raccord
## de 2 m, le même qu'aux trains des télésièges, arrondissait le câble sans regarder la roue dessinée dessous.
##
## Les deux portées (chaînettes) arrivent au pylône avec leurs tangentes `e` et `s` ; elles se croisent au coude `c`. Dans leur
## plan, une roue de fond de gorge Rf, câble de rayon rc : son centre est sur la bissectrice, à (Rf + rc) / cos(θ/2) du coude, et
## le câble la touche sur l'arc θ, exactement la déviation. Train de n galets : chacun prend θ/n (balancier équilibré), le câble
## est droit de l'un à l'autre. La roue est du côté où le câble tourne : dessous sur une bosse, dessus dans un creux
## (compression), à plat dans un virage. Le tracé (LigneRemontee) et le pylône (PyloneRemontee) se servent du même calcul.

const PAS_TKE: float = 0.36               # entraxe des galets d'un téléski à enrouleurs
const R_TKE: float = 0.14                 # fond de gorge de ces galets
const FOND_TKD: float = 0.002             # garniture des grandes poulies : fond de gorge, au-delà de PyloneRemontee.r_poulie_tkd
const PLI: float = 0.06                   # rad au plus d'un sommet du câble tracé à l'autre sur une roue (jour : 0,2 mm)
const PAS_TANGENTE: float = 0.25


## Tangentes du câble au pylône, d'aval et d'amont, unitaires, vers l'amont (repère de la ligne) : prises d'un seul côté.
static func tangentes(lg: LigneRemontee, d: float, montee: bool) -> Array:
	var L: float = lg.longueur_h()
	var h0: float = minf(PAS_TANGENTE, d)
	var h1: float = minf(PAS_TANGENTE, L - d)
	var x := func(q: float) -> float: return lg.decalage_montee(q) if montee else lg.decalage_descente(q) + lg.decalage_axe(q)
	var x0: float = x.call(d)
	var y0: float = lg.y_cable(d, montee)
	# (différences en double précision : à 1 800 m d'altitude, un Vector3 ne garde que 0,1 mm)
	var e: Vector3 = Vector3(0, 0, -1)
	var s: Vector3 = Vector3(0, 0, -1)
	if h0 > 0.01:
		e = Vector3((x0 - float(x.call(d - h0))) / h0, (y0 - lg.y_cable(d - h0, montee)) / h0, -1.0)
	if h1 > 0.01:
		s = Vector3((float(x.call(d + h1)) - x0) / h1, (lg.y_cable(d + h1, montee) - y0) / h1, -1.0)
	return [e.normalized(), s.normalized()]


## Rayon où passe l'axe du câble sur les roues du pylône.
static func rayon(lg: LigneRemontee, compression: bool) -> float:
	return (PyloneRemontee.r_poulie_tkd(compression) + FOND_TKD if lg.famille == "perche_debrayable" else R_TKE) + lg.diametre_cable * 0.0005


## Nombre de galets du brin (téléskis à enrouleurs) : la composition du pylône ; dans un virage, selon son angle.
static func nombre(lg: LigneRemontee, i: int, montee: bool, th: float) -> int:
	if lg.famille == "perche_debrayable":
		return 1
	var n: int = 0
	for g in (lg.pylones[i] as Dictionary).get("montee" if montee else "descente", [[4, "S"]]):
		n += int(g[0]) if g[0] != null else 2
	return maxi(n, clampi(int(th / 0.04) + 2, 2, 10))


## Roues d'un train et sommets du câble : coude `c`, tangentes `e`, `s`, `n` roues au pas `p`, câble au rayon `r`.
## {"th", "vc" : vers le centre, "dir", "roues" : [[centre, vers le centre, direction du câble]…], "points" : de l'aval à l'amont}.
static func enrouler(c: Vector3, e: Vector3, s: Vector3, n: int, p: float, r: float) -> Dictionary:
	var th: float = e.angle_to(s)
	var dir: Vector3 = (e + s).normalized()
	var vc: Vector3 = Vector3.DOWN
	if th > 1e-4:
		vc = s - e
	vc = (vc - dir * vc.dot(dir)).normalized()
	var k_th: float = th / n                  # part de chaque roue
	# sommets du train, dans le plan (dir, vc), symétriques autour du coude
	var u: PackedFloat64Array = PackedFloat64Array([0.0])
	var v: PackedFloat64Array = PackedFloat64Array([0.0])
	for k in range(1, n):
		var a: float = -th * 0.5 + k * k_th
		u.append(u[k - 1] + p * cos(a))
		v.append(v[k - 1] + p * sin(a))
	var u0: float = -u[n - 1] * 0.5
	var v0: float = -u0 * tan(th * 0.5)       # (le câble d'aval, prolongé, passe par le coude)
	var roues: Array = []
	var pts: PackedVector3Array = PackedVector3Array()
	var m: int = maxi(1, int(ceil(k_th / PLI)))
	for k in range(n):
		var b: float = -th * 0.5 + (k + 0.5) * k_th
		var q: Vector3 = c + dir * (u0 + u[k]) + vc * (v0 + v[k])
		var vk: Vector3 = vc * cos(b) - dir * sin(b)
		var dk: Vector3 = dir * cos(b) + vc * sin(b)
		var o: Vector3 = q + vk * (r / cos(k_th * 0.5))
		roues.append([o, vk, dk])
		# polygone CIRCONSCRIT à l'arc : chaque côté touche la gorge, aucun n'y entre
		var rs: float = r / cos(k_th * 0.5 / m)
		for j in range(m):
			var f: float = -k_th * 0.5 + (j + 0.5) * k_th / m
			pts.append(o + (dk * sin(f) - vk * cos(f)) * rs)
	return {"th": th, "vc": vc, "dir": dir, "roues": roues, "points": pts}


## Le brin porte-t-il sur le pylône i ? (retour qui passe libre, pylône sans retour : non)
static func porte(lg: LigneRemontee, i: int, montee: bool) -> bool:
	return montee or not (lg._retour_libre.has(i) or bool((lg.pylones[i] as Dictionary).get("sans_retour", false)))


## Appui d'un brin sur le pylône i (enrouler), {} s'il n'y porte pas.
static func appui(lg: LigneRemontee, i: int, montee: bool) -> Dictionary:
	if not porte(lg, i, montee):
		return {}
	var d: float = lg.d_appui(i, montee)
	var t: Array = tangentes(lg, d, montee)
	var comp: bool = (t[1] as Vector3).y - (t[0] as Vector3).y > 1e-4
	return enrouler(lg._point_brin(d, montee), t[0], t[1], nombre(lg, i, montee, (t[0] as Vector3).angle_to(t[1])), PAS_TKE, rayon(lg, comp))


## Par brin : [poulies de virage à plat (VirageTkd.poulie), abscisses croissantes, points du câble sur les roues] ; refait avec
## la boucle (LigneRemontee.virages_tkd).
static func table(lg: LigneRemontee) -> Dictionary:
	if not lg.virages_tkd.is_empty():
		return lg.virages_tkd
	var T: Dictionary = {}
	var L: float = lg.longueur_h()
	for m in [true, false]:
		var P: Array = []
		var D: PackedFloat64Array = PackedFloat64Array()
		var Q: PackedVector3Array = PackedVector3Array()
		for i in range(lg.pylones.size()):
			var p: Dictionary = LigneRemontee.VirageTkd.poulie(lg, i, m)
			if not p.is_empty():
				P.append(p)
			var a: Dictionary = p if not p.is_empty() else appui(lg, i, m)
			for q in a.get("points", PackedVector3Array()):
				var d: float = -(q as Vector3).z
				if d > 0.01 and d < L - 0.01 and (D.is_empty() or d > D[-1] + 1e-3):
					D.append(d)
					Q.append(q)
		T[m] = [P, D, Q]
	lg.virages_tkd = T
	return T


## Pas du tracé depuis d (sens +1 : vers l'amont, −1 : vers l'aval), arrêté sur le prochain point d'une roue.
static func pas(lg: LigneRemontee, d: float, sens: float, pas_ordinaire: float) -> float:
	var D: PackedFloat64Array = table(lg)[sens > 0.0][1]
	if D.is_empty():
		return pas_ordinaire
	if sens > 0.0:
		var j: int = D.bsearch(d + 1e-5, false)
		return minf(pas_ordinaire, D[j] - d) if j < D.size() else pas_ordinaire
	var k: int = D.bsearch(d - 1e-5) - 1
	return minf(pas_ordinaire, d - D[k]) if k >= 0 else pas_ordinaire


## Point du tracé : sur la roue si d en est un point, sinon `p`.
static func point(lg: LigneRemontee, montee: bool, d: float, p: Vector3) -> Vector3:
	if not lg.teleski():
		return p
	var t: Array = table(lg)[montee]
	var j: int = (t[1] as PackedFloat64Array).bsearch(d - 1e-4)
	return t[2][j] if j < (t[1] as PackedFloat64Array).size() and absf(t[1][j] - d) < 1e-4 else p


## Appuis d'un pylône posé, dans son repère (PyloneRemontee.appuis_tk).
static func preparer(lg: LigneRemontee, py: PyloneRemontee, i: int) -> void:
	py.appuis_tk = {}
	py.r_cable = lg.diametre_cable * 0.0005
	var inv: Transform3D = py.transform.affine_inverse()
	for m in [true, false]:
		if py.cote != 0 and m != (py.cote == 1):
			continue
		var a: Dictionary = appui(lg, i, m)
		if a.is_empty():
			continue
		var roues: Array = []
		for q in a["roues"]:
			roues.append([inv * (q[0] as Vector3), inv.basis * (q[1] as Vector3), inv.basis * (q[2] as Vector3)])
		py.appuis_tk[m] = {"th": a["th"], "vc": inv.basis * (a["vc"] as Vector3), "dir": inv.basis * (a["dir"] as Vector3), "roues": roues}
