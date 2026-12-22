extends RefCounted
## Pylône de virage des téléskis à perches débrayables, d'après des photos prises sur place (21/12/2026, non versées au
## dépôt) : gros fût galvanisé à colliers rapprochés, plaque du numéro en tête ; par brin, UNE grande poulie de déviation
## presque à plat au bout d'une console, dans le plan des deux brins de câble qui y arrivent et en repartent ; passerelle et
## garde-corps au brin descendant, arceau au brin montant, anneau-guide de perche, longue barre noire coudée côté retour,
## matelas rouge, filet, corde et bannière. Cotes ESTIMÉES (poulie d'environ 1 m prise pour échelle).
##
## Le centre de la poulie est du côté où le câble tourne. Poulie côté fût (« dedans ») : console dessous ; à l'opposé
## (« dehors ») : console au-dessus du câble, moyeu pendu, et l'attache des perches tourne sous la jante, menée par
## l'anneau-guide. Vaut donc pour les virages à droite et à gauche, sur les deux brins.
## Le tracé ne change pas : le câble garde ses deux brins, le sommet du coude est seulement arrondi sur la poulie
## (LigneRemontee._pas_ligne et _boucle_ligne), les perches suivent.

const ANGLE_MINI: float = 0.05            # rad en plan : au-dessous, le pylône ordinaire (comme le triangle de virage)
const R: float = 0.50                    # fond de gorge (Ø 1 m : PyloneRemontee.R_POULIE_PYL_TKD)
const ECART_PLAN: float = 0.026           # rad : biais admis du câble dans la gorge (1,5°, ESTIMÉ)
const RELEVE: float = deg_to_rad(20.0)    # poulie « dehors » : bord opposé au câble plus haut (photos : 15 à 25°)
const A_PLAT: float = deg_to_rad(35.0)    # centre à moins de 35° de la verticale du câble : poulie ordinaire
const ARC: int = 4                        # segments du câble sur la jante
const L_GUIDE: float = 1.3                # demi-longueur où l'attache tourne
const L_PLEIN: float = 0.35               # tournée à fond au droit de la poulie
const ANGLE_ATTACHE: float = deg_to_rad(153.0)       # de la direction du centre à celle du levier : col sous la jante
const R_FUT: float = 0.225
const CORNE_ANNEAU: float = 0.10          # remontée de la lisse basse de l'anneau-guide à ses bouts, ESTIMÉ
const Y_PANNEAUX: float = 3.40            # (PanneauxRemontees : le numéro est en tête, le triangle juste au-dessus du matelas)


## Essais : --sans-virage-tkd garde les pylônes ordinaires (comparaison du coût).
static var inactif: bool = "--sans-virage-tkd" in OS.get_cmdline_user_args()


## Déviation en plan au pylône i (rad ; > 0 : vers +X en montant).
static func angle(lg: LigneRemontee, i: int) -> float:
	var P: Array = lg.pylones
	var d: float = float(P[i]["d"])
	var x: float = float(P[i].get("x", 0.0))
	var a: Vector2 = Vector2(float(P[i - 1]["d"]), float(P[i - 1].get("x", 0.0))) if i > 0 else Vector2.ZERO
	var b: Vector2 = Vector2(float(P[i + 1]["d"]), float(P[i + 1].get("x", 0.0))) if i < P.size() - 1 else Vector2(lg.longueur_h(), 0.0)
	return atan2(b.y - x, maxf(b.x - d, 0.01)) - atan2(x - a.y, maxf(d - a.x, 0.01))


## Le brin tourne-t-il au pylône i sur une poulie de virage ? (sans axe coudé, seule la montée dévie, sur sa potence)
static func tourne(lg: LigneRemontee, i: int, montee: bool) -> bool:
	if inactif or lg.famille != "perche_debrayable" or not (lg.pylones[i] as Dictionary).has("x") or absf(angle(lg, i)) <= ANGLE_MINI:
		return false
	return lg.axe_coude or (montee and absf(float(lg.pylones[i]["x"])) >= 2.0)


## Poulie de virage d'un brin, repère de la ligne : point `c` du coude, câble qui arrive `e` et qui repart `s` (unitaires,
## vers l'amont), cercle tangent aux deux brins (centre `o`, rayon `r` à l'axe du câble, points de tangence à `t` du coude),
## `n` : axe de la poulie (vers le haut), `dehors`, `beta` : direction du centre vue le long du câble (0 : dessous, 90° :
## à plat dehors, −90° : à plat dedans), `attache` : rotation de l'attache des perches (rad). Vide si le brin ne tourne pas à plat.
static func poulie(lg: LigneRemontee, i: int, montee: bool) -> Dictionary:
	if not tourne(lg, i, montee):
		return {}
	var d: float = float(lg.pylones[i]["d"])
	var c: Vector3 = lg._point_brin(d, montee)
	var e: Vector3 = (c - lg._point_brin(maxf(d - 3.0, 0.0), montee)).normalized()
	var s: Vector3 = (lg._point_brin(minf(d + 3.0, lg.longueur_h()), montee) - c).normalized()
	var th: float = e.angle_to(s)
	if th < 0.01:
		return {}
	var vc: Vector3 = (s - e).normalized()                # du coude vers le centre
	var dir: Vector3 = (e + s).normalized()
	var ext: Vector3 = dir.cross(Vector3.UP).normalized() * signf(lg._x_brin(montee))      # dehors de la boucle
	var haut: Vector3 = ext.cross(dir).normalized()
	if haut.y < 0.0:
		haut = -haut
	var beta: float = atan2(vc.dot(ext), -vc.dot(haut))
	if absf(beta) < A_PLAT or absf(beta) > PI - A_PLAT:
		return {}
	var r: float = R + lg.diametre_cable * 0.0005
	var o: Vector3 = c + vc * (r / cos(th * 0.5))
	# plan de la poulie : celui des deux brins, à ECART_PLAN près (dehors, relevée pour laisser passer l'attache dessous)
	var b2: float = beta
	if beta > 0.0:
		b2 = clampf(PI * 0.5 + RELEVE, beta, beta + minf(ECART_PLAN / sin(th * 0.5), 0.35)) if beta < PI * 0.5 + RELEVE else beta
	var vp: Vector3 = ext * sin(b2) - haut * cos(b2)
	var n: Vector3 = dir.cross(vp).normalized()
	if n.y < 0.0:
		n = -n
	# (la poulie penchée touche encore le câble au milieu de l'arc)
	var op: Vector3 = o - vc * r + vp * r
	return {"i": i, "d": d, "c": c, "e": e, "s": s, "th": th, "vc": vc, "vp": vp, "dir": dir, "ext": ext, "haut": haut, "n": n, "o": o, "op": op, "r": r,
		"t": r * tan(th * 0.5), "beta": beta, "beta_p": b2, "dehors": beta > 0.0, "montee": montee,
		"attache": minf(b2 - ANGLE_ATTACHE, 0.0) if beta > 0.0 else 0.0}


# --- câble et perches --------------------------------------------------------------------------------------------------

## Poulies de virage de la ligne, par brin, et points du câble sur leurs jantes ([d croissantes], [points]) ; refait avec la boucle.
static func _table(lg: LigneRemontee) -> Dictionary:
	if not lg.virages_tkd.is_empty():
		return lg.virages_tkd
	var T: Dictionary = {}
	for m in [true, false]:
		var P: Array = []
		var D: PackedFloat64Array = PackedFloat64Array()
		var Q: PackedVector3Array = PackedVector3Array()
		for i in range(lg.pylones.size()):
			var p: Dictionary = poulie(lg, i, m)
			if p.is_empty():
				continue
			P.append(p)
			for k in range(ARC + 1):
				var a: float = float(p["th"]) * (float(k) / ARC - 0.5)
				var q: Vector3 = (p["o"] as Vector3) + ((p["dir"] as Vector3) * sin(a) - (p["vc"] as Vector3) * cos(a)) * float(p["r"])
				D.append(-q.z)
				Q.append(q)
		T[m] = [P, D, Q]
	lg.virages_tkd = T
	return T


## Pas du tracé depuis d (sens +1 : vers l'amont, −1 : vers l'aval), arrêté sur le prochain point d'une jante.
static func pas(lg: LigneRemontee, d: float, sens: float, pas_ordinaire: float) -> float:
	var D: PackedFloat64Array = _table(lg)[sens > 0.0][1]
	if D.is_empty():
		return pas_ordinaire
	if sens > 0.0:
		var j: int = D.bsearch(d + 1e-5, false)
		return minf(pas_ordinaire, D[j] - d) if j < D.size() else pas_ordinaire
	var k: int = D.bsearch(d - 1e-5) - 1
	return minf(pas_ordinaire, d - D[k]) if k >= 0 else pas_ordinaire


## Point du tracé : sur la jante si d en est un point, sinon `p`.
static func point(lg: LigneRemontee, montee: bool, d: float, p: Vector3) -> Vector3:
	if lg.famille != "perche_debrayable":
		return p
	var t: Array = _table(lg)[montee]
	var j: int = (t[1] as PackedFloat64Array).bsearch(d - 1e-4)
	return t[2][j] if j < (t[1] as PackedFloat64Array).size() and absf(t[1][j] - d) < 1e-4 else p


## Rotation de l'attache (rad, < 0 : le col passe sous le câble) à d ; NAN loin de toute poulie de virage.
static func attache(lg: LigneRemontee, d: float, montee: bool) -> float:
	for p in _table(lg)[montee][0]:
		var a: float = absf(d - float(p["d"]))
		if a < L_GUIDE:
			return float(p["attache"]) * (1.0 - smoothstep(L_PLEIN, L_GUIDE, a))
	return NAN


## Accélération en travers (m/s², > 0 : vers l'extérieur de la boucle) que ressent une perche vide qui prend le virage :
## v²·κ, la courbure relevée sur 1 m de câble ; la perche file tout droit et se balance vers l'extérieur du virage.
static func a_travers(lg: LigneRemontee, s: float, d: float, montee: bool) -> float:
	for p in _table(lg)[montee][0]:
		if absf(d - float(p["d"])) < 1.0:
			var t0: Vector3 = lg._point_cable(s - 0.5)[1]
			var t1: Vector3 = lg._point_cable(s + 0.5)[1]
			var k: float = Vector2(t0.x, t0.z).angle_to(Vector2(t1.x, t1.z))
			var v: float = lg.vitesse_en(s) * lg.regime()
			return -v * v * absf(k) * (1.0 if p["dehors"] else -1.0)
	return 0.0


# --- pylône ------------------------------------------------------------------------------------------------------------

## Relevé des poulies d'un pylône posé (transform fixé), dans son repère ; vide : pylône ordinaire.
static func preparer(lg: LigneRemontee, py: PyloneRemontee, i: int) -> void:
	py.virage_tkd = {}
	if not py.tkd:
		return
	var inv: Transform3D = py.transform.affine_inverse()
	for m in [true, false]:
		if py.cote != 0 and m != (py.cote == 1):
			continue
		var p: Dictionary = poulie(lg, i, m)
		if p.is_empty():
			continue
		for k in ["c", "o", "op"]:
			p[k] = inv * (p[k] as Vector3)
		for k in ["e", "s", "vc", "vp", "dir", "ext", "haut", "n"]:
			p[k] = inv.basis * (p[k] as Vector3)
		py.virage_tkd[m] = p


static func leger() -> bool:
	return PercheDessin.leger()


static func construire(py: PyloneRemontee) -> void:
	py.x_fut = 0.0
	var brins: Array = py.virage_tkd.keys()
	var l: bool = leger()
	var g: String = "galva"
	# console de chaque brin : hauteur, moyeu, colliers du fût
	var colliers: PackedFloat32Array = PackedFloat32Array()
	var y_haut: float = 0.0
	var r_f: float = R_FUT
	for m in brins:
		r_f = minf(r_f, maxf(0.15, Vector2(py.virage_tkd[m]["c"].x, py.virage_tkd[m]["c"].z).length() - 2.0 * R - 0.12))
	for m in brins:
		var y: Array = _console(py, py.virage_tkd[m], r_f)
		y_haut = maxf(y_haut, y[0])
		for k in range(1, y.size()):
			colliers.append(y[k])
	# brin dont la poulie reste ordinaire (déviation surtout en hauteur) : son bras d'avant
	for m in [true, false]:
		if brins.has(m) or (py.cote != 0 and m != (py.cote == 1)) or py.genre_poulie_tkd(m) == "":
			continue
		var x: float = py._x_brin(m)
		var yc: float = py.hauteur - PyloneRemontee.DESSUS_BRAS_TELESKI + (0.0 if m else py.dy_retour)
		py._bras_treillis_tkd(py._y_centre_poulie_tkd(m) + 0.02 + PyloneRemontee.BRAS_TKD * 0.5, x - signf(x) * 0.365, [])
		py._poulie_tkd_dans_le_plan(Vector3(x, yc, 0), py.dirs_cable[m][0], py.dirs_cable[m][1], yc, m, py.genre_poulie_tkd(m) == "C")
		y_haut = maxf(y_haut, yc + 0.4)
	var h: float = y_haut + 1.25
	# fût, massif, platine, chapeau
	RemonteeKit.boite_en(py, Vector3(0.80, 0.5, 0.80), Vector3(0, -0.1, 0), "beton")
	RemonteeKit.cylindre(py, r_f + 0.015, r_f, h, Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), g, 12 if l else 20)
	RemonteeKit.boite_en(py, Vector3(0.70, 0.05, 0.70), Vector3(0, 0.175, 0), g)
	# colliers : rapprochés aux consoles, quelques-uns plus bas (triangle, échelle)
	var bas: float = 2.75
	for y0 in colliers:
		var n: int = 2 if l else 4
		for k in range(n):
			_collier(py, r_f, y0 + (float(k) - (n - 1) * 0.5) * (0.24 if l else 0.11), l)
	for y1 in [2.10, bas]:
		_collier(py, r_f, y1, l)
	if brins.has(false):
		_barre_coudee(py, py.virage_tkd[false], r_f, l)
	# échelle côté amont, du matelas à la tête
	var ze: float = -r_f - 0.16
	for dx in [-0.19, 0.19]:
		RemonteeKit.barre(py, Vector3(dx, 2.0, ze), Vector3(dx, y_haut + 0.9, ze), 0.018, g, 4)
	var ye: float = 2.2
	while ye < y_haut + 0.8:
		RemonteeKit.barre(py, Vector3(-0.19, ye, ze), Vector3(0.19, ye, ze), 0.012, g, 3 if l else 4)
		ye += 0.45 if l else 0.30
	for yf in [2.4, (2.0 + y_haut) * 0.5, y_haut + 0.7]:
		RemonteeKit.barre(py, Vector3(0, yf, -r_f), Vector3(0, yf, ze), 0.02, g, 4)
	# matelas rouge : gaine carrée évasée vers le bas, rabat en haut
	# (axe très de biais : le câble passe à moins d'un mètre du fût, le matelas s'amincit)
	var dl: float = INF
	for m in brins:
		dl = minf(dl, absf((py.virage_tkd[m]["c"] as Vector3).x))
	var lm: float = clampf((dl - 0.47) * 2.0, 0.56, 0.78)
	RemonteeKit.coussin(py, Vector3(lm - 0.04, 1.10, 0.70), Transform3D(Basis.IDENTITY, Vector3(0, 0.50, 0)), "matelas_piste", 0.05)
	RemonteeKit.coussin(py, Vector3(lm - 0.12, 1.00, 0.62), Transform3D(Basis.IDENTITY, Vector3(0, 1.45, 0)), "matelas_piste", 0.05)
	RemonteeKit.boite_en(py, Vector3(lm, 0.07, 0.72), Vector3(0, 1.93, 0), "matelas_piste")
	py.haut_fut = h


static func _collier(py: PyloneRemontee, r_f: float, y: float, l: bool) -> void:
	RemonteeKit.cylindre(py, r_f + 0.024, r_f + 0.024, 0.022, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), "acier", 10 if l else 16)


## Console, poulie, anneau-guide, galet détecteur et accès d'un brin ; rend [haut de la pièce, hauteurs des colliers…].
static func _console(py: PyloneRemontee, p: Dictionary, r_f: float) -> Array:
	var l: bool = leger()
	var g: String = "galva"
	var C: Vector3 = p["op"]
	var n: Vector3 = p["n"]
	var c: Vector3 = p["c"]
	var dehors: bool = p["dehors"]
	# plan vertical du fût au moyeu : u vers le moyeu, w à l'horizontale vers l'aval
	var u: Vector3 = Vector3(C.x, 0, C.z).normalized()
	var w: Vector3 = u.cross(Vector3.UP)
	if w.z < 0.0:
		w = -w
	var P := func(a: float, y: float, z: float) -> Vector3: return u * a + Vector3.UP * y + w * z
	_roue(py, p, l)
	# hauteur des poutres : au-dessus du câble et de la poulie (dehors) ou sous elle (dedans)
	var y: float
	if dehors:
		y = maxf(c.y, C.y) + 0.27
	else:
		y = minf(C.y, (C + (p["vp"] as Vector3) * R).y) - 0.20
	var k: float = (y - C.y) / n.y                        # le long de l'axe, du centre à la hauteur des poutres
	var B: Vector3 = C + n * k
	var ub: float = Vector2(B.x, B.z).length()
	var uc: float = u.dot(c)
	if not dehors and ub > uc - 0.46:
		# (poulie très penchée : la console s'arrête avant le passage des perches)
		ub = uc - 0.46
		B = P.call(ub, y, 0.0)
	var s: float = 1.0 if dehors else -1.0
	RemonteeKit.barre(py, C + n * (0.09 * s), B, 0.032, "acier_noir", 6 if l else 10)
	var tete: Vector3 = C + n * (0.12 * s)
	if not dehors:
		tete -= u * maxf(u.dot(tete) - (uc - 0.46), 0.0)      # (même retrait que la console)
	RemonteeKit.poutre(py, tete, B + n * (0.05 * s) if dehors else B, 0.16, 0.12, g, u)
	RemonteeKit.poutre(py, P.call(ub, y, -0.24), P.call(ub, y, 0.24), 0.14, 0.10, g)
	for z in [-0.17, 0.17]:
		RemonteeKit.poutre(py, P.call(r_f * 0.7, y, z), P.call(ub + 0.05, y, z), 0.07, 0.11, g)
	# jambes de force, du fût sous les poutres ; dehors, elles s'arrêtent avant le passage des perches
	var uj: float = minf(ub - 0.05, uc - 0.66) if dehors else lerpf(r_f, ub, 0.8)
	var dj: float = 0.95 if dehors else 0.60
	for z in [-0.15, 0.15]:
		RemonteeKit.poutre(py, P.call(r_f * 0.8, y - dj, z), P.call(uj, y - 0.05, z), 0.06, 0.07, g)
	for yp in [y, y - dj]:
		RemonteeKit.boite(py, Vector3(0.10, 0.20, 0.44), Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), P.call(r_f + 0.03, yp, 0.0)), g)
	_galet(py, p, l)
	_anneau(py, p, y, l)
	var haut: float = y
	if p["montee"]:
		# arceau, côté amont de la console
		var ua: float = r_f + 0.12
		var ub2: float = (uc - 0.55) if dehors else minf(ub + 0.25, uc - 0.60)
		if ub2 - ua > 0.35:
			var za: float = -R - 0.16
			for a in [ua + 0.10, ub2 - 0.10]:
				RemonteeKit.barre(py, P.call(a, y, -0.17), P.call(a, y, za), 0.022, g, 5)
			var yh: float = maxf(c.y, y) + 0.72
			RemonteeKit.tube(py, PackedVector3Array([P.call(ua, y - 0.03, za), P.call(ua, yh - 0.10, za), P.call(ua + 0.10, yh, za),
				P.call(ub2 - 0.10, yh, za), P.call(ub2, yh - 0.10, za), P.call(ub2, y - 0.03, za)]), 0.02, g, 4 if l else 6)
		haut = maxf(haut, c.y)
	else:
		# passerelle grillagée et deux garde-corps à barreaux ; dedans, elle est sous la console
		var yp: float = y + 0.09 if dehors else y - 1.02
		var u1: float = uc - 0.52
		if u1 - r_f > 0.4:
			RemonteeKit.poutre(py, P.call(r_f, yp, -0.10), P.call(u1, yp, -0.10), 0.72, 0.035, "caillebotis")
			if not dehors:
				for z in [-0.42, 0.22]:
					RemonteeKit.poutre(py, P.call(r_f * 0.5, yp - 0.05, z), P.call(u1, yp - 0.05, z), 0.05, 0.07, g)
				RemonteeKit.poutre(py, P.call(r_f, yp - 0.55, -0.10), P.call(u1 - 0.15, yp - 0.07, -0.10), 0.05, 0.05, g)
			var um: float = (r_f + u1) * 0.5
			for ga in [[r_f + 0.06, um - 0.05], [um + 0.05, u1]]:
				var hg: float = 1.02 if dehors else 0.90
				RemonteeKit.tube(py, PackedVector3Array([P.call(ga[0], yp - 0.05, -0.47), P.call(ga[0], yp + hg - 0.08, -0.47), P.call(ga[0] + 0.07, yp + hg, -0.47),
					P.call(ga[1] - 0.07, yp + hg, -0.47), P.call(ga[1], yp + hg - 0.08, -0.47), P.call(ga[1], yp - 0.05, -0.47)]), 0.018, g, 4 if l else 6)
				for f in ([0.5] if l else [0.33, 0.66]):
					RemonteeKit.barre(py, P.call(ga[0], yp + hg * f, -0.47), P.call(ga[1], yp + hg * f, -0.47), 0.012, g, 4)
		return [maxf(haut, c.y), y, y - dj] + ([] if dehors else [yp])
	return [haut, y, y - dj]


## Poulie : bandage noir à gorge peu profonde (le câble au fond, la lèvre du bas ne dépasse que de 4 mm : l'attache passe
## dessous), jante, anneau de garde au-dessus, six rayons plats, moyeu. Nœud à part, qui tourne à la vitesse du câble
## (PyloneRemontee.tourner_roues) ; immobile, donc fondue dans le pylône, en version allégée.
static func _roue(py: PyloneRemontee, p: Dictionary, l: bool) -> void:
	var n: Vector3 = p["n"]
	var y: Vector3 = -(p["vp"] as Vector3)                # du centre vers le câble
	var roue: Node3D = Node3D.new()
	roue.name = "RoueVirage" + ("Montee" if p["montee"] else "Retour")
	roue.transform = Transform3D(Basis(n, y, n.cross(y)), p["op"])
	py.add_child(roue)
	var nt: int = 24 if l else 40
	# (le long de l'axe, rayon) : lèvre basse, fond de gorge, joue haute, dos du bandage
	var gorge: Array = [[-0.004, R - 0.045], [-0.018, R - 0.010], [-0.015, R + 0.004], [-0.007, R + 0.0012], [0.0, R], [0.007, R + 0.0012],
		[0.018, R + 0.014], [0.034, R + 0.014], [0.040, R - 0.045]]
	if l:
		gorge = [[-0.004, R - 0.045], [-0.016, R + 0.003], [0.0, R], [0.020, R + 0.014], [0.040, R - 0.045]]
	_tour(roue, gorge, nt, "caoutchouc")
	_tour(roue, [[0.002, R - 0.040], [0.038, R - 0.040], [0.038, R - 0.075], [0.002, R - 0.075], [0.002, R - 0.040]], nt, "galva")
	# anneau de garde (photos : second cercle, au-dessus du bandage)
	RemonteeKit.tube(roue, RemonteeKit.arc(Vector3(0.095, 0, 0), Vector3.BACK, Vector3.UP, R - 0.02, 0.0, TAU, nt), 0.010, "galva", 3 if l else 5)
	for k in range(6):
		var a: float = TAU * k / 6.0
		var v: Vector3 = Vector3(0, sin(a), cos(a))
		RemonteeKit.poutre(roue, v * 0.07 + Vector3(0.022, 0, 0), v * (R - 0.07) + Vector3(0.020, 0, 0), 0.012, 0.055, "galva", v.cross(Vector3.RIGHT))
		RemonteeKit.barre(roue, v * (R - 0.055) + Vector3(0.036, 0, 0), v * (R - 0.02) + Vector3(0.095, 0, 0), 0.007, "galva", 3 if l else 4)
	var ax: Basis = Basis(Vector3.BACK, PI * 0.5)
	RemonteeKit.cylindre(roue, 0.095, 0.095, 0.03, Transform3D(ax, Vector3(0.022, 0, 0)), "galva", 8 if l else 16)
	RemonteeKit.cylindre(roue, 0.055, 0.055, 0.17, Transform3D(ax, Vector3(0.0, 0, 0)), "galva", 8 if l else 12)
	if l and PerfManager.allege:
		return
	py._poulies_tkd.append([roue, _sens(p, roue.transform.basis.z), float(p["r"])])


## Sens de rotation autour de l'axe X du nœud : le point qui touche le câble (Y) file avec lui.
static func _sens(p: Dictionary, z: Vector3) -> float:
	return signf(z.dot((p["dir"] as Vector3) * (1.0 if p["montee"] else -1.0)))


## Surface de révolution autour de l'axe X : profil [[x, rayon], …], arêtes vives.
static func _tour(parent: Node3D, profil: Array, n: int, m: String) -> void:
	var pr: Array = []
	for q in profil:
		pr.append(Vector2(q[1], -float(q[0])))
	PercheDessin.tournee(parent, pr, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), m, n)


## Petit galet posé sur le câble à la sortie de la poulie, au bout d'une tige tenue par l'axe : si le câble déraille, il
## tombe et arrête l'installation.
static func _galet(py: PyloneRemontee, p: Dictionary, l: bool) -> void:
	var sortie: Vector3 = p["s"] if p["montee"] else -(p["e"] as Vector3)
	var haut: Vector3 = p["haut"]
	var rg: float = 0.075
	var q: Vector3 = (p["c"] as Vector3) + sortie * (float(p["t"]) + 0.42) + haut * (rg + float(p["r"]) - R)
	var axe: Vector3 = sortie.cross(haut).normalized()
	var gal: Node3D = Node3D.new()
	gal.name = "Detecteur" + ("Montee" if p["montee"] else "Retour")
	gal.transform = Transform3D(Basis(axe, haut, axe.cross(haut)), q)
	py.add_child(gal)
	RemonteeKit.cylindre(gal, rg, rg, 0.05, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), "acier", 8 if l else 14)
	if not (l and PerfManager.allege):
		# (le bas du galet touche le câble : il file avec lui)
		var bas: float = signf((-gal.transform.basis.z).dot(sortie))
		py._poulies_tkd.append([gal, bas, rg])
	var tete: Vector3 = (p["op"] as Vector3) + (p["n"] as Vector3) * 0.20
	var cote: Vector3 = (p["vp"] as Vector3)
	cote = (cote - haut * cote.dot(haut)).normalized()
	var coude: Vector3 = q + cote * 0.10 + haut * 0.16
	RemonteeKit.barre(py, q - cote * 0.03, q + cote * 0.10, 0.010, "acier", 5)
	RemonteeKit.barre(py, q + cote * 0.10, coude, 0.014, "acier", 5)
	RemonteeKit.barre(py, coude, tete, 0.018, "galva", 5)
	RemonteeKit.poutre(py, coude - haut * 0.05, coude + haut * 0.06, 0.07, 0.09, "acier_noir", cote)      # contacteur
	if not p["dehors"]:
		RemonteeKit.barre(py, (p["op"] as Vector3) + (p["n"] as Vector3) * 0.08, tete, 0.028, "galva", 6)


## Anneau-guide : tige cintrée en boucle, le long du câble sous la jante, contre laquelle passe la perche. Dedans : entre la
## poulie et la perche ; dehors : du côté de la poulie, elle tient l'attache tournée sous le câble.
static func _anneau(py: PyloneRemontee, p: Dictionary, y_console: float, l: bool) -> void:
	var haut: Vector3 = p["haut"]
	var v: Vector3 = (p["ext"] as Vector3) * (1.0 if p["dehors"] else -1.0)          # du câble vers la poulie, à plat
	var t: Vector3 = p["dir"]
	var c: Vector3 = p["c"]
	var d: bool = p["dehors"]
	var a0: Vector2 = Vector2(0.27, -0.15) if d else Vector2(0.24, -0.13)      # lisse haute (en travers, hauteur)
	var a1: Vector2 = Vector2(0.12, -0.42) if d else Vector2(0.24, -0.32)      # lisse basse
	var L: float = 0.52
	var evase: float = 0.20
	var k_v: float = tan(float(p["th"]) * 0.5)             # (le câble s'écarte de la tangente, vers la poulie)
	# la lisse basse remonte vers ses bouts (cornes d'entrée et de sortie) : la perche tirée par un skieur resté en arrière
	# passe sous la pointe aval (tk_esserailloux P6 : 29 mm, 21/12/2026)
	var corne: float = CORNE_ANNEAU
	var y_bas := func(z: float) -> float: return a1.y + corne * z * z / (L * L)
	var pts: PackedVector3Array = PackedVector3Array()
	var N: int = 6 if l else 10
	for k in range(N + 1):
		var z: float = lerpf(-L, L, float(k) / N)
		var o: float = a0.x + evase * z * z / (L * L) + k_v * absf(z)
		pts.append(c + v * o + haut * a0.y + t * z)
	var bout: float = (a0.x + a1.x) * 0.5 + evase * 1.25 + k_v * L
	pts.append(c + v * bout + haut * ((a0.y + a1.y + corne) * 0.5) + t * (L + 0.10))
	for k in range(N + 1):
		var z2: float = lerpf(L, -L, float(k) / N)
		pts.append(c + v * (a1.x + evase * z2 * z2 / (L * L) + k_v * absf(z2)) + haut * float(y_bas.call(z2)) + t * z2)
	pts.append(c + v * bout + haut * ((a0.y + a1.y + corne) * 0.5) - t * (L + 0.10))
	pts.append(pts[0])
	RemonteeKit.tube(py, pts, 0.014, "acier", 4 if l else 6)
	# support : du bas de l'axe de la poulie, ou des poutres de la console quand elle est dessous
	var bas: Vector3 = (p["op"] as Vector3) - (p["n"] as Vector3) * (0.13 if d else absf(y_console - (p["op"] as Vector3).y) * 0.9)
	if not d:
		# (poulie très penchée : le pied du support reste en retrait du passage des perches)
		bas += v * maxf(0.42 - (bas - c).dot(v), 0.0)
	for z3 in [-0.22, 0.22]:
		RemonteeKit.barre(py, bas, c + v * (a0.x + evase * 0.15 + k_v * 0.22) + haut * a0.y + t * z3, 0.014, "galva", 4)
		RemonteeKit.barre(py, c + v * (a0.x + evase * 0.15 + k_v * 0.22) + haut * a0.y + t * z3, c + v * (a1.x + evase * 0.15 + k_v * 0.22) + haut * float(y_bas.call(z3)) + t * z3, 0.012, "galva", 4)
	if d:
		RemonteeKit.barre(py, bas, p["op"], 0.03, "acier_noir", 6)


## Longue barre noire coudée, côté retour : tenue au fût par deux tubes qui se rejoignent, elle file vers l'aval entre le
## fût et les perches vides qui sortent du virage en se balançant, et les garde à l'écart du fût.
static func _barre_coudee(py: PyloneRemontee, p: Dictionary, r_f: float, l: bool) -> void:
	var c: Vector3 = p["c"]
	var aval: Vector3 = -(p["e"] as Vector3)
	var dedans: Vector3 = -(p["ext"] as Vector3)
	var ref: Vector3 = c + Vector3.DOWN * (1.75 if p["dehors"] else 2.65)      # (dedans : sous la passerelle et sa jambe)
	var a: Vector3 = ref + dedans * 0.85 + aval * 0.10
	var b: Vector3 = ref + dedans * 0.68 + aval * 2.75 + Vector3.DOWN * 0.75
	var u: Vector3 = Vector3(a.x, 0, a.z).normalized()
	var bas: Vector3 = u * r_f + Vector3.UP * (a.y - 0.02)
	var haut: Vector3 = u * r_f + Vector3.UP * (a.y + 0.62)
	RemonteeKit.tube(py, PackedVector3Array([haut, a.lerp(haut, 0.12), a.lerp(b, 0.05), b]), 0.028, "acier_noir", 5 if l else 8)
	RemonteeKit.barre(py, bas, a, 0.024, "galva", 5)
	for y in [bas.y, haut.y]:
		for dy in ([0.0] if l else [-0.07, 0.07]):
			_collier(py, r_f, y + dy, l)


# --- abords -------------------------------------------------------------------------------------------------------------

## Filet rouge à l'amont du fût, entre les deux brins ; corde sur piquets et bannière au bord de la trace, hors piste et
## loin des autres lignes. `d` : place du pylône.
static func abords(lg: LigneRemontee, py: PyloneRemontee, d: float) -> void:
	if py.virage_tkd.is_empty() or py.cote == -1:
		return
	var l: bool = leger()
	var sol := func(q: Vector3) -> Vector3:
		var w: Vector3 = py.transform * q
		return Vector3(q.x, lg._sol(w.x, w.z) - py.position.y, q.z)
	var r: String = "matelas_piste"
	if py.virage_tkd.size() == 2:
		var pieds: Array = []
		for k in range(4):
			pieds.append(sol.call(Vector3(0, 0, -0.75 - 1.9 * k)))
		for k in range(4):
			RemonteeKit.barre(py, pieds[k] - Vector3(0, 0.4, 0), pieds[k] + Vector3(0, 1.15, 0), 0.018, r, 4)
			if k == 0:
				continue
			var nh: int = 3 if l else 6
			for j in range(nh):
				var yj: Vector3 = Vector3(0, lerpf(0.10, 1.08, float(j) / (nh - 1)), 0)
				RemonteeKit.barre(py, pieds[k - 1] + yj, pieds[k] + yj, 0.006, r, 3)
			var nv: int = 4 if l else 10
			for j in range(1, nv):
				var q: Vector3 = (pieds[k - 1] as Vector3).lerp(pieds[k], float(j) / nv)
				RemonteeKit.barre(py, q + Vector3(0, 0.10, 0), q + Vector3(0, 1.08, 0), 0.005, r, 3)
	if not py.virage_tkd.has(true):
		return
	var pm: Dictionary = py.virage_tkd[true]
	var ext: Vector3 = Vector3((pm["ext"] as Vector3).x, 0, (pm["ext"] as Vector3).z).normalized()
	var bord: float = CouloirsTkd.DEMI_TRACE + 0.45
	var c: Vector3 = pm["c"]
	var W: Vector3 = lg._xf_domaine * (py.transform * (c + ext * (bord + 1.5)))
	if lg._sur_une_piste(d, py.position.y) or _autre_ligne(lg, W, 4.0):
		return
	var q0: Vector3 = Vector3.INF
	for k in range(5):
		var z: float = 5.0 - 2.5 * k
		var dir: Vector3 = -(pm["e"] as Vector3) if z > 0.0 else pm["s"]
		var q: Vector3 = sol.call(c + ext * bord + Vector3(dir.x, 0, dir.z).normalized() * absf(z))
		RemonteeKit.barre(py, q - Vector3(0, 0.4, 0), q + Vector3(0, 1.30, 0), 0.016, "acier_noir", 4)
		if k > 0:
			RemonteeKit.barre(py, q0 + Vector3(0, 1.18, 0), q + Vector3(0, 1.18, 0), 0.007, "acier_noir", 3)
			if k <= 2:
				RemonteeKit.poutre(py, q0 + Vector3(0, 0.88, 0), q + Vector3(0, 0.88, 0), 0.012, 0.46, "filet_bleu")
		q0 = q


## Une autre remontée passe-t-elle à moins de `m` du point p (repère du domaine) ? (lignes et repères relevés sur
## le fil principal au lancement de la construction : elle peut tourner sur un autre fil)
static func _autre_ligne(lg: LigneRemontee, p: Vector3, m: float) -> bool:
	for e in lg.autres_lignes:
		if not is_instance_valid(e[0]):
			continue
		var o: LigneRemontee = e[0]
		var q: Vector3 = (e[1] as Transform3D) * p
		if q.z < 15.0 and q.z > -(o as LigneRemontee).longueur_h() - 15.0 \
				and absf(q.x - (o as LigneRemontee).decalage_axe(clampf(-q.z, 0.0, (o as LigneRemontee).longueur_h()))) < (o as LigneRemontee).voie * 0.5 + m:
			return true
	return false
