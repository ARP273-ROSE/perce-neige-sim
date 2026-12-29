class_name PyloneCadres
extends RefCounted
## Grand pylône de crête d'un funitel (fiche « dessin_pylones », forme « cadres ») : deux cadres de quatre jambes tubulaires
## l'un derrière l'autre, penchés ensemble vers l'aval, jambes écartées en V sous la ceinture basse ; un long train
## COURBE par câble, dont la poutre suit l'arc du câble, une paire de galets par console, passerelle au bord ; à chaque
## bout, une potence et son petit balancier (deux galets sous le câble, un dessus).
## Cotes d'un relevé laser public et comptage sur photos (hors dépôt) ; ce qui n'est pas mesuré est marqué ESTIMÉ.
##   "pas": m              entraxe des galets le long de l'arc (le nombre vient des galets de la ligne),
##   "cadres": [[d_haut, y_haut, d_bas, y_bas(, y_lisse)]…]   par cadre, depuis l'axe du pylône (m, + vers l'amont) et la
##                         hauteur du câble en son milieu : tube du haut, ceinture basse, seconde lisse haute éventuelle,
##   "jambes": [e, x_ext, x_int]   du câble à l'axe de sa jambe ; pieds du V, depuis l'axe de la ligne,
##   "r_galet": m          rayon des galets,
##   "rayon": m            jambes ; "bouts": bool   potences et petits balanciers aux deux bouts.
## Le câble ne plie que sur les galets du train : au-delà, il repart droit (LigneRemontee._preparer_raccords).

const Fiche: GDScript = preload("res://scripts/pylone_funitel.gd")
const POUTRE_Y: float = -1.12          # du câble au milieu de la poutre (passerelle à 1,25 m sous le câble au laser)
const POUTRE: Vector2 = Vector2(0.26, 0.56)      # largeur, hauteur (ESTIMÉ sur photo)
const DX_POUTRE: float = 0.22          # vers les jambes : le flanc des cabines passe à 27 cm (18 quand elle était sous le câble)
const PASS_Y: float = -1.25
const BOUT: Array = [1.20, 1.95, 1.45]           # du dernier galet du train : deux galets dessous, un dessus (m)
const POTENCE: float = 0.85                      # du dernier galet à la potence (m)


## Train de galets d'un câble : points de l'arc (repère du pylône : z vers l'aval, y depuis le câble au milieu) à
## l'abscisse curviligne voulue.
class Arc:
	var _z: PackedFloat64Array = PackedFloat64Array()
	var _y: PackedFloat64Array = PackedFloat64Array()
	var _s: PackedFloat64Array = PackedFloat64Array()
	const PAS: float = 0.05

	func _init(cable: Callable, demi: float) -> void:
		var n: int = int(ceil(demi / PAS))
		var s: float = 0.0
		for i in range(-n, n + 1):
			var z: float = i * PAS
			var y: float = float(cable.call(z))
			if i > -n:
				s += Vector2(PAS, y - _y[_y.size() - 1]).length()
			_z.append(z)
			_y.append(y)
			_s.append(s)
		var s0: float = _s[n]
		for i in range(_s.size()):
			_s[i] -= s0

	## [z, y, pente] à l'abscisse curviligne s (0 au milieu, + vers l'aval).
	func en(s: float) -> Vector3:
		var j: int = clampi(_s.bsearch(s), 1, _s.size() - 1)
		var u: float = (s - _s[j - 1]) / (_s[j] - _s[j - 1])
		return Vector3(lerpf(_z[j - 1], _z[j], u), lerpf(_y[j - 1], _y[j], u), (_y[j] - _y[j - 1]) / (_z[j] - _z[j - 1]))

	## Point décalé de `e` perpendiculairement au câble (+ : au-dessus).
	func decale(s: float, e: float, x: float) -> Vector3:
		var q: Vector3 = en(s)
		var c: float = 1.0 / sqrt(1.0 + q.z * q.z)
		return Vector3(x, q.y + e * c, q.x - e * q.z * c)


static func forme(f: Dictionary) -> bool:
	return String(f.get("forme", "")) == "cadres" and (f.get("cadres", []) as Array).size() >= 1


static func phases(py: PyloneRemontee) -> Array:
	var mat: Node3D = Node3D.new()
	mat.name = "Mat"
	py.add_child(mat)
	py.roues_fixes.clear()
	var trains: Array = []
	for montee in [true, false]:
		for k in [-1.0, 1.0]:
			trains.append([montee, k, py._x_brin(montee) + k * py.ecart_funitel * 0.5])
	var o: Array = [func() -> void: _structure(py, mat)]
	for t in trains:
		o.append(func() -> void: _train(py, mat, t[0], t[1], t[2]))
	if bool(py.dessin.get("bouts", false)):
		o.append(func() -> void: _liens_potences(py, mat))
	o.append(func() -> void: poser_roues(py, false))
	return o


static func _pas(py: PyloneRemontee) -> float:
	return Fiche.pas_galets(py.dessin)


static func _nombre(py: PyloneRemontee, montee: bool) -> int:
	var n: int = 0
	for g in (py.compo_montee if montee else py.compo_descente):
		n += int(g[0]) if g[0] != null else 2
	return n


## Galets d'un brin [place le long du câble depuis l'axe du pylône (m, + vers l'amont), « S » ou « C »], de l'aval vers
## l'amont : un choc par galet (SonsRemontees).
static func chocs(py: PyloneRemontee, montee: bool) -> Array:
	var ng: int = _nombre(py, montee)
	var pas: float = _pas(py)
	var demi: float = 0.5 * (ng - 1) * pas
	var o: Array = []
	for i in range(ng):
		o.append([-demi + i * pas, "S"])
	if bool(py.dessin.get("bouts", false)):
		for sg in [1.0, -1.0]:
			o.append_array([[sg * (demi + float(BOUT[0])), "S"], [sg * (demi + float(BOUT[1])), "S"], [sg * (demi + float(BOUT[2])), "C"]])
	o.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return o


static func _arc(py: PyloneRemontee, montee: bool) -> Arc:
	var c: Callable = py.cable_repos.get(montee, Callable())
	if not c.is_valid():
		var p: float = tan(py.pente)
		c = func(z: float) -> float: return -z * p
	return Arc.new(c, 0.5 * _nombre(py, montee) * _pas(py) + 4.0)


## Du point le plus haut d'un cadre à sa ceinture basse, prolongé jusqu'au sol : z à la hauteur y.
static func _z_cadre(c: Array, y: float) -> float:
	return -lerpf(float(c[2]), float(c[0]), (y - float(c[3])) / maxf(float(c[1]) - float(c[3]), 0.1))


static func _structure(py: PyloneRemontee, n: Node3D) -> void:
	var f: Dictionary = py.dessin
	var m: String = f["matiere"]
	var yc: float = py.hauteur_cable()
	var r: float = f["rayon"]
	var j: Array = f["jambes"]
	var x_int: float = py.voie * 0.5 - py.ecart_funitel * 0.5 - float(j[0])
	var x_ext: float = py.voie * 0.5 + py.ecart_funitel * 0.5 + float(j[0])
	var cadres: Array = f["cadres"]
	for ic in range(cadres.size()):
		var c: Array = cadres[ic]
		var P := func(x: float, y: float) -> Vector3: return Vector3(x, yc + y, _z_cadre(c, y))
		var yh: float = c[1]
		var yb: float = c[3]
		for sx in [-1.0, 1.0]:
			for q in [[x_ext, float(j[1])], [x_int, float(j[2])]]:
				var x: float = sx * float(q[0])
				# pied : la droite du cadre prolongée jusqu'au sol (deux passes : le sol change avec z)
				var xp: float = sx * float(q[1])
				var ys: float = py.sol_local.call(xp, _z_cadre(c, -yc)) - yc
				ys = py.sol_local.call(xp, _z_cadre(c, ys)) - yc
				var pied: Vector3 = P.call(xp, ys + 0.10)
				var coude: Vector3 = P.call(x, yb)
				RemonteeKit.barre(n, coude, P.call(x, yh), r, m, 14)
				RemonteeKit.barre(n, pied, coude, r, m, 14)
				RemonteeKit.barre(n, P.call(x, yb - 0.02), P.call(x, yb + 0.02), r + 0.16, m, 14)
				# colliers boulonnés : sous le train, et au tiers bas de la jambe
				for yk in [lerpf(yb, yh, 0.16), lerpf(yb, yh, 0.84)]:
					RemonteeKit.barre(n, P.call(x, yk - 0.05), P.call(x, yk + 0.05), r + 0.09, m, 14)
				RemonteeKit.barre(n, pied.lerp(coude, 0.02), pied.lerp(coude, 0.035), r + 0.13, m, 14)
				if ic == cadres.size() - 1 and sx * x_ext != x:
					_echelle(n, pied.lerp(coude, 0.10) + Vector3(0, 0, r + 0.10), coude + Vector3(0, 0, r + 0.10))
			RemonteeKit.boite_en(n, Vector3(absf(float(j[1]) - float(j[2])) + 2.0 * r + 0.9, 2.2, 2.0 * r + 1.0),
				Vector3(sx * (float(j[1]) + float(j[2])) * 0.5, yc - 0.95 + _y_pied(py, c, sx * (float(j[1]) + float(j[2])) * 0.5),
				_z_cadre(c, _y_pied(py, c, sx * (float(j[1]) + float(j[2])) * 0.5))), "beton")
		# tube du haut d'un bord à l'autre, seconde lisse, ceinture basse en caisson
		RemonteeKit.barre(n, P.call(-x_ext - r - 0.15, yh), P.call(x_ext + r + 0.15, yh), 0.24, m, 14)
		if c.size() > 4:
			RemonteeKit.barre(n, P.call(-x_ext, float(c[4])), P.call(x_ext, float(c[4])), 0.16, m, 12)
		RemonteeKit.poutre(n, P.call(-x_ext, yb), P.call(x_ext, yb), 0.36, 0.50, m)
	# d'un cadre à l'autre : tubes du haut, ceinture basse, contreventement en travers (photos)
	for i in range(cadres.size() - 1):
		var a: Array = cadres[i]
		var b: Array = cadres[i + 1]
		for x in [-x_ext, -x_int, x_int, x_ext]:
			RemonteeKit.barre(n, Vector3(x, yc + float(a[1]), -float(a[0])), Vector3(x, yc + float(b[1]), -float(b[0])), 0.20, m, 12)
			RemonteeKit.barre(n, Vector3(x, yc + float(a[3]), -float(a[2])), Vector3(x, yc + float(b[3]), -float(b[2])), 0.17, m, 12)
		for s in [-1.0, 1.0]:
			RemonteeKit.barre(n, Vector3(s * x_int, yc + float(a[3]), -float(a[2])), Vector3(-s * x_int, yc + float(b[3]), -float(b[2])), 0.10, m, 8)
	# échelle du milieu, du sol à la ceinture du cadre amont, et son petit palier
	var cb: Array = cadres[cadres.size() - 1]
	var zb: float = -float(cb[2])
	var y_s: float = py.sol_local.call(0.0, zb)
	var y_p: float = yc + float(cb[3]) + 0.30
	_echelle(n, Vector3(0, y_s + 0.2, zb + 0.35), Vector3(0, y_p + 1.0, zb + 0.35))
	RemonteeKit.boite_en(n, Vector3(2.4, 0.05, 1.1), Vector3(0, y_p, zb + 0.95), "caillebotis")
	for sx in [-1.2, 1.2]:
		for zz in [0.42, 1.48]:
			RemonteeKit.boite_en(n, Vector3(0.05, 1.1, 0.05), Vector3(sx, y_p + 0.55, zb + zz), "galva")
		RemonteeKit.boite_en(n, Vector3(0.04, 0.04, 1.06), Vector3(sx, y_p + 1.1, zb + 0.95), "galva")
	RemonteeKit.boite_en(n, Vector3(2.4, 0.04, 0.04), Vector3(0, y_p + 1.1, zb + 1.48), "galva")


## Sol sous un cadre, compté depuis la hauteur du câble au milieu du pylône.
static func _y_pied(py: PyloneRemontee, c: Array, x: float) -> float:
	var yc: float = py.hauteur_cable()
	var ys: float = py.sol_local.call(x, _z_cadre(c, -yc)) - yc
	return py.sol_local.call(x, _z_cadre(c, ys)) - yc


static func _echelle(n: Node3D, a: Vector3, b: Vector3) -> void:
	var l: float = a.distance_to(b)
	if l < 1.0:
		return
	for sx in [-0.2, 0.2]:
		RemonteeKit.poutre(n, a + Vector3(sx, 0, 0), b + Vector3(sx, 0, 0), 0.05, 0.05, "galva")
	var k: int = int(l / 0.33)
	for i in range(1, k):
		RemonteeKit.boite_en(n, Vector3(0.40, 0.03, 0.03), a.lerp(b, float(i) / k), "galva")


## Train d'un câble : `k` = ±1, côté de la jambe (à l'opposé de la cabine).
static func _train(py: PyloneRemontee, n: Node3D, montee: bool, k: float, x: float) -> void:
	var f: Dictionary = py.dessin
	var m: String = f["matiere"]
	var yc: float = py.hauteur_cable()
	var pas: float = _pas(py)
	var ng: int = _nombre(py, montee)
	var arc: Arc = _arc(py, montee)
	var demi: float = 0.5 * (ng - 1) * pas
	var haut: Vector3 = Vector3(0, yc, 0)
	var bouts: bool = bool(f.get("bouts", false))
	var s_bout: float = demi + (POTENCE + 0.15 if bouts else 0.35)
	var dy: float = py.r_galet + PyloneRemontee.R_CABLE
	# galets : au contact du câble au repos, un par un (il ne bouge pas là : il repose sur tout le train)
	for i in range(ng):
		py.roues_fixes.append([haut + arc.decale(demi - i * pas, -dy, x), -1.0 if montee else 1.0, montee])
	# paires : deux flasques d'un galet à l'autre, une console jusqu'à la poutre
	for i in range(0, ng - 1, 2):
		var s1: float = demi - i * pas
		var sm: float = s1 - pas * 0.5
		var a: Vector3 = haut + arc.decale(s1, -dy, x)
		var b: Vector3 = haut + arc.decale(s1 - pas, -dy, x)
		var bas: Vector3 = Vector3(0, 0.06, 0)
		# (tout du côté des jambes : de l'autre, le cadre des cabines frôle les galets)
		RemonteeKit.poutre(n, a - bas + Vector3(k * 0.14, 0, 0), b - bas + Vector3(k * 0.14, 0, 0), 0.04, 0.13, "galva_sombre")
		var xc: float = x + k * 0.15
		RemonteeKit.poutre(n, haut + arc.decale(sm, -dy + 0.02, xc), haut + arc.decale(sm, POUTRE_Y + POUTRE.y * 0.5 - 0.03, xc), 0.12, 0.20, "galva_sombre", Vector3.BACK)
	# poutre courbe, un tronçon toutes les deux paires ; passerelle du côté des jambes, garde-corps
	var nt: int = maxi(4, int(round(2.0 * s_bout / (4.0 * pas))))
	var xj: float = x + k * float(f["jambes"][0])
	var x0: float = x + k * 0.36
	var x1: float = x + k * 1.06
	var libres: Array = []          # (abscisses des jambes : la passerelle s'y interrompt, un palier en fait le tour)
	for c in f["cadres"]:
		var zj: float = _z_cadre(c, float(arc.en(0.0).y))
		for _i in range(3):
			zj = _z_cadre(c, _y_en_z(arc, zj) + PASS_Y)
		libres.append(_s_en_z(arc, zj))
	for i in range(nt):
		var sa: float = lerpf(s_bout, -s_bout, float(i) / nt)
		var sb: float = lerpf(s_bout, -s_bout, float(i + 1) / nt)
		RemonteeKit.poutre(n, haut + arc.decale(sa, POUTRE_Y, x + k * DX_POUTRE), haut + arc.decale(sb, POUTRE_Y, x + k * DX_POUTRE), POUTRE.x, POUTRE.y, m)
		var pa: Vector3 = haut + arc.decale(sa, PASS_Y, (x0 + x1) * 0.5)
		var pb: Vector3 = haut + arc.decale(sb, PASS_Y, (x0 + x1) * 0.5)
		var coupe: bool = false
		for sj in libres:
			coupe = coupe or (float(sj) < sa + 0.55 and float(sj) > sb - 0.55)
		if coupe:
			continue
		RemonteeKit.poutre(n, pa, pb, absf(x1 - x0), 0.05, "caillebotis")
		for yy in [0.55, 1.05]:
			RemonteeKit.poutre(n, Vector3(x1, pa.y + yy, pa.z), Vector3(x1, pb.y + yy, pb.z), 0.035, 0.035, "galva")
		for q in [pa, pa.lerp(pb, 0.5)]:
			RemonteeKit.boite_en(n, Vector3(0.04, 1.05, 0.04), Vector3(x1, q.y + 0.52, q.z), "galva")
			RemonteeKit.boite_en(n, Vector3(absf(x1 - x0) + 0.25, 0.08, 0.08), Vector3((x0 + x1) * 0.5 - k * 0.10, q.y - 0.07, q.z), m)
	# corbeaux des jambes sous la poutre, palier autour de chaque jambe
	for sj in libres:
		var pj: Vector3 = haut + arc.decale(float(sj), POUTRE_Y - POUTRE.y * 0.5 - 0.10, x)
		RemonteeKit.poutre(n, pj + Vector3(k * (DX_POUTRE - POUTRE.x * 0.5), 0, 0), Vector3(xj, pj.y, pj.z), 0.50, 0.34, m)
		var yp: float = pj.y - 0.18
		var xe: float = xj + k * (float(f["rayon"]) + 0.70)
		RemonteeKit.boite_en(n, Vector3(0.65, 0.05, 2.6), Vector3(xe - k * 0.33, yp, pj.z), "caillebotis")
		for zz in [-1.3, 0.0, 1.3]:
			RemonteeKit.boite_en(n, Vector3(0.04, 1.05, 0.04), Vector3(xe, yp + 0.52, pj.z + zz), "galva")
		for yy in [0.55, 1.05]:
			RemonteeKit.boite_en(n, Vector3(0.035, 0.035, 2.6), Vector3(xe, yp + yy, pj.z), "galva")
	# jambes de force : du haut du cadre amont au bout amont, du pied du cadre aval au bout aval
	var c_am: Array = (f["cadres"] as Array)[-1]
	var c_av: Array = (f["cadres"] as Array)[0]
	RemonteeKit.barre(n, Vector3(xj, yc + float(c_am[1]), -float(c_am[0])), haut + arc.decale(-s_bout + 0.5, POUTRE_Y, x + k * 0.2), 0.13, m, 10)
	RemonteeKit.barre(n, Vector3(xj, yc + float(c_av[3]), -float(c_av[2])), haut + arc.decale(s_bout - 1.0, POUTRE_Y, x + k * 0.2), 0.13, m, 10)
	if bouts:
		var tete: Node3D = Node3D.new()
		tete.name = "TeteMontee" if montee else "TeteDescente"
		tete.position = Vector3(x, yc, 0)
		tete.rotation.x = py.pente
		py.add_child(tete)
		for sg in [1.0, -1.0]:
			_bout(py, n, tete, arc, montee, k, x, demi, sg)


## Bout d'un train : montant de la potence à côté du câble, bras, et le petit balancier (deux galets dessous, un dessus) ;
## ces galets-là suivent le câble (hors du train, il descend sous la charge) : ils sont calés comme ceux des autres lignes.
static func _bout(py: PyloneRemontee, n: Node3D, tete: Node3D, arc: Arc, montee: bool, k: float, x: float, demi: float, sg: float) -> void:
	var m: String = py.dessin["matiere"]
	var haut: Vector3 = Vector3(0, py.hauteur_cable(), 0)
	var xm: float = x + k * 0.42
	var sp: float = sg * (demi + POTENCE)
	RemonteeKit.poutre(n, haut + arc.decale(sp, POUTRE_Y - 0.25, xm), haut + arc.decale(sp, 0.92, xm), 0.34, 0.40, m, Vector3.BACK)
	RemonteeKit.poutre(n, haut + arc.decale(sp, 0.0, xm), haut + arc.decale(sg * (demi + 1.60), 0.0, xm), 0.14, 0.34, m)
	var cable: Callable = py.cable_repos.get(montee, Callable())
	if not cable.is_valid():
		cable = func(z: float) -> float: return -z * tan(py.pente)
	var cp: float = cos(py.pente)
	var sn: float = sin(py.pente)
	for q in [[BOUT[0], BOUT[1], -1.0], [BOUT[2], BOUT[2], 1.0]]:
		var zz: Array = []
		for sb in [q[0], q[1]]:
			var e: Vector3 = arc.en(sg * (demi + float(sb)))
			zz.append(e.x * cp - e.y * sn)          # (repère penché de la tête)
		var za: float = maxf(zz[0], zz[1])
		var zb: float = minf(zz[0], zz[1])
		var s: float = q[2]
		var zp: float = (za + zb) * 0.5
		var pose: Array = py._pose_paire(tete.rotation.x, zp, s, cable, (za - zb) * 0.5)
		var piv: Node3D = Node3D.new()
		piv.name = "PaireBout%s%d" % ["S" if s < 0.0 else "C", int(sg)]
		piv.position = pose[0]
		piv.rotation.x = pose[1]
		tete.add_child(piv)
		if not MeshMerge.poser_partage(piv, "bout|%.0f|%.3f|%.0f" % [s, za - zb, k]):
			for dz in ([(za - zb) * 0.5, (zb - za) * 0.5] if za - zb > 0.01 else [0.0]):
				RemonteeKit.galet(piv, Vector3(0, -s * 0.11, dz), py.r_galet, 0.10, "moyeu", "garniture")
				RemonteeKit.cylindre(piv, 0.035, 0.035, 0.44, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(k * 0.16, -s * 0.11, dz)), "acier_noir", 8)
			RemonteeKit.boite_en(piv, Vector3(0.03, 0.16, za - zb + 0.24), Vector3(k * 0.20, -s * 0.11, 0), "galva_sombre")
		py.mobiles.append(piv)
		(py._paires[montee] as Array).append([piv, pose[0], pose[1], za, zb, s])


## Traverse de chaque voie entre ses deux potences, au-dessus du câble (le cadre des cabines passe dessous).
static func _liens_potences(py: PyloneRemontee, n: Node3D) -> void:
	var haut: Vector3 = Vector3(0, py.hauteur_cable(), 0)
	for montee in [true, false]:
		var arc: Arc = _arc(py, montee)
		var demi: float = 0.5 * (_nombre(py, montee) - 1) * _pas(py)
		var e: float = py.ecart_funitel * 0.5 + 0.55
		for sg in [1.0, -1.0]:
			var p: Vector3 = haut + arc.decale(sg * (demi + POTENCE), 0.80, py._x_brin(montee))
			RemonteeKit.poutre(n, p - Vector3(e, 0, 0), p + Vector3(e, 0, 0), 0.26, 0.24, py.dessin["matiere"])


# --- galets des trains : une seule pose groupée par pylône -----------------------------------------------------------

static var _roue_loin: ArrayMesh = null
static var _roue_pres: ArrayMesh = null


## Roue d'un train (mêmes rayons que RollerMesh) : au loin, joues fermées ; de près, joues ouvertes sur un moyeu et cinq
## bras, qu'on voit tourner. Plus légères que RollerMesh.build_galet : il y en a jusqu'à cent quarante-quatre par pylône.
static func _maillage_roue(pres: bool) -> ArrayMesh:
	var mats: Dictionary = RollerMesh.materiaux()
	var mesh: ArrayMesh = ArrayMesh.new()
	var h: float = RollerMesh.LARGEUR * 0.5
	var rj: float = RollerMesh.R_JOUE
	var rb: float = RollerMesh.R_BANDE
	var n: int = 18 if pres else 12
	var ri: float = RollerMesh.R_JANTE if pres else 0.0
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	RollerMesh._lathe(st, PackedVector2Array([Vector2(ri, -h * 0.8), Vector2(rj, -h), Vector2(rb + 0.02, -h * 0.55)]), n, 1.0)
	RollerMesh._lathe(st, PackedVector2Array([Vector2(rb + 0.02, h * 0.55), Vector2(rj, h), Vector2(ri, h * 0.8)]), n, 1.0)
	if pres:
		RollerMesh._lathe(st, PackedVector2Array([Vector2(ri, h * 0.8), Vector2(ri, -h * 0.8)]), n, 1.0)
		RollerMesh._cylindre(st, Vector3.ZERO, Vector3.UP, RollerMesh.R_MOYEU, RollerMesh.L_MOYEU, 10)
		for k in range(RollerMesh.N_BRAS):
			var a: float = TAU * float(k) / float(RollerMesh.N_BRAS)
			var u: Vector3 = Vector3(cos(a), 0, sin(a))
			RollerMesh._boite(st, u * (RollerMesh.R_MOYEU + ri) * 0.5, Vector3((ri - RollerMesh.R_MOYEU) * 0.5 + 0.01, 0.02, 0.05 if k == 0 else 0.022),
				u, Vector3.UP, Vector3(-sin(a), 0, cos(a)))
	MeshMerge.valider(st, mesh)
	mesh.surface_set_material(0, mats["alu"])
	var st2: SurfaceTool = SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	RollerMesh._lathe(st2, PackedVector2Array([Vector2(rb + 0.02, -h * 0.55), Vector2(rb, 0.0), Vector2(rb + 0.02, h * 0.55)]), n, 1.0)
	MeshMerge.valider(st2, mesh)
	mesh.surface_set_material(1, mats["caoutchouc"])
	return mesh


static func poser_roues(py: PyloneRemontee, pres: bool) -> void:
	if py.roues_fixes.is_empty():
		return
	if pres and _roue_pres == null:
		_roue_pres = _maillage_roue(true)
	elif not pres and _roue_loin == null:
		_roue_loin = _maillage_roue(false)
	var mi: MultiMeshInstance3D = py.get_node_or_null("PaireRoues")
	if mi == null:
		mi = MultiMeshInstance3D.new()
		mi.name = "PaireRoues"          # (« Paire… » : même portée d'affichage que les galets des autres pylônes)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.multimesh = MultiMesh.new()
		mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mi.multimesh.mesh = _roue_pres if pres else _roue_loin
		mi.multimesh.instance_count = py.roues_fixes.size()
		py.add_child(mi)
	else:
		mi.multimesh.mesh = _roue_pres if pres else _roue_loin
	tourner(py, 0.0)


## Le câble a parcouru R·dphi : tous les galets d'un même brin tournent ensemble.
static func tourner(py: PyloneRemontee, dphi: float) -> void:
	var mi: MultiMeshInstance3D = py.get_node_or_null("PaireRoues")
	if mi == null:
		return
	# (dphi est compté pour le galet de 42 cm)
	py.angle_roues = fposmod(py.angle_roues + dphi * PyloneRemontee.R_GALET / py.r_galet, TAU)
	var k: float = py.r_galet / RollerMesh.R_BANDE
	var base: Basis = Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(k, k, k))
	var sens: Dictionary = {-1.0: base * Basis(Vector3.UP, -py.angle_roues), 1.0: base * Basis(Vector3.UP, py.angle_roues)}
	for i in range(py.roues_fixes.size()):
		var q: Array = py.roues_fixes[i]
		mi.multimesh.set_instance_transform(i, Transform3D(sens[q[1]], q[0]))


# --- petites recherches sur l'arc ---------------------------------------------------------------------------------------

static func _y_en_z(arc: Arc, z: float) -> float:
	var j: int = clampi(arc._z.bsearch(z), 1, arc._z.size() - 1)
	return lerpf(arc._y[j - 1], arc._y[j], (z - arc._z[j - 1]) / (arc._z[j] - arc._z[j - 1]))


static func _s_en_z(arc: Arc, z: float) -> float:
	var j: int = clampi(arc._z.bsearch(z), 1, arc._z.size() - 1)
	return lerpf(arc._s[j - 1], arc._s[j], (z - arc._z[j - 1]) / (arc._z[j] - arc._z[j - 1]))
