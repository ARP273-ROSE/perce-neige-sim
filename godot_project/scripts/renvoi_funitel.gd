extends RefCounted
## Renvoi des câbles d'un funitel à deux boucles d'UN seul câble (halles : « renvoi » : « vertical »), d'après les deux schémas et les
## photos d'un reportage sur la gare (rien repris). Chaque roue est décrite par son centre, son plan et son rayon ; le câble en est
## déduit : arcs sur les gorges, tangentes communes entre les roues. Aucun tronçon courbe n'est sans appui.
##   Gare du haut : sept roues. Quatre dressées, une par brin ; derrière elles les brins tombent d'aplomb sur trois roues en travers :
##   celle du milieu ferme la boucle des deux brins du dedans, les deux autres celle des brins du dehors.
##   Gare du bas : quatre roues de dérivation de 5,60 m, sur deux chariots (celui du brin montant tend la ligne, un vérin), qui
##   renvoient les brins sous le plancher de l'avant ; là, deux roues motrices et une roue à double gorge, à plat.
## La cabine passe ENTRE les deux roues de sa voie, au-dessus du chariot : le câble quitte les pinces par le bas, sur huit galets.
##
## Repère : celui de l'enveloppe (GareFunitel) — x à droite, y depuis le quai, z du nez vers le fond.
## Lus : nombre, rôle et disposition des roues ; 5,60 m ; huit galets par brin ; moteurs, freins, vérin. Le reste est ESTIMÉ.

const RD: float = 30.0             # rayon de la courbe sur les galets de déviation
const ZD: float = 2.6              # m du nez : les pinces ont lâché (LigneRemontee.L_OUVERTURE)
const RG: float = 0.23             # galets de 460 mm
const NG: int = 8
const NIVEAU: float = 0.08         # demi-écart des deux gorges
const X_CUVE: float = 5.95
## Baisse du dessus des roues sous le câble des quais, rayon, place : gare du bas, gare du haut.
const BAISSE: Array = [1.0, 0.9]
const RAYON: Array = [2.8, 1.7]
const ZP: Array = [11.6, 10.5]
const R_MOTRICE: float = 2.0
const Z_GORGE: float = -3.4        # roue à double gorge, puis motrices, depuis l'axe des dérivations
const Z_MOTRICE_M: float = -6.4
const Z_MOTRICE_D: float = -8.6
const R_TRAVERS: float = 1.7
const Y_MILIEU: float = -1.3
const Y_COTES: float = -2.5
const FOND: Array = [-6.1, -4.9]
const PLAFOND: float = -1.3        # dessous de la dalle avant
const ROUGE: String = "rouge_poulie"


static func voulu(lg: LigneRemontee) -> bool:
	if not lg.funitel() or lg.navette():
		return false
	for aval in [true, false]:
		if String(GareFunitel.fiche(lg, aval).get("renvoi", "")) != "vertical":
			return false
	return true


# --- tracé ----------------------------------------------------------------------------------------------------------
# Arc : {c: centre, r, a: du centre au premier contact, t: sens du câble à ce point, w: angle, n: nom de la roue ("" : galets)}

static func _u(a: Dictionary, w: float) -> Vector3:
	return (a["a"] as Vector3) * cos(w) + (a["t"] as Vector3) * sin(w)


static func _dir(a: Dictionary, w: float) -> Vector3:
	return (a["t"] as Vector3) * cos(w) - (a["a"] as Vector3) * sin(w)


static func _arc(n: String, c: Vector3, r: float, a: Vector3, t: Vector3, w: float) -> Dictionary:
	return {"n": n, "c": c, "r": r, "a": a, "t": t, "w": w}


## Le même chemin parcouru dans l'autre sens.
static func _retour(l: Array) -> Array:
	var o: Array = []
	for i in range(l.size() - 1, -1, -1):
		var a: Dictionary = l[i]
		o.append(_arc(a["n"], a["c"], a["r"], _u(a, a["w"]), -_dir(a, a["w"]), a["w"]))
	return o


## Angle d'enroulement sur une roue (centre ca, rayon ra, premier contact a, sens t) avant la tangente commune qui mène à la suivante,
## qui tourne dans le même sens.
static func _quitte(ca: Vector3, ra: float, cb: Vector3, rb: float, a: Vector3, t: Vector3) -> float:
	var d: Vector3 = cb - ca
	var pa: float = d.dot(a)
	var pt: float = d.dot(t)
	var phi: float = atan2(pt, pa)
	var g: float = acos(clampf((ra - rb) / Vector2(pa, pt).length(), -1.0, 1.0))
	for w in [phi - g, phi + g, phi - g + TAU, phi + g + TAU]:
		if w > 0.0 and w < PI and (t * cos(w) - a * sin(w)).dot(d) > 0.0:
			return w
	return 0.0


## Un brin qui entre en gare, à `x` : galets de déviation, puis la roue dressée ; `fin` : angle où il la quitte depuis le dessus.
static func _entree(lg: LigneRemontee, k: int, x: float, dy: float, fin: float, n: String) -> Array:
	var h: float = lg.H_CABLE_GARE
	var c1: Vector3 = Vector3(x, h - RD, ZD)
	var c2: Vector3 = Vector3(x, h - float(BAISSE[k]) - float(RAYON[k]) + dy, ZP[k])
	var w: float = _quitte(c1, RD, c2, RAYON[k], Vector3.UP, Vector3.BACK)
	var a1: Dictionary = _arc("", c1, RD, Vector3.UP, Vector3.BACK, w)
	return [a1, _arc(n, c2, RAYON[k], _u(a1, w), _dir(a1, w), fin - w)]


## Les deux chemins de câble de la gare, dans le sens de la marche : [entré par le brin du dehors, entré par le brin du dedans].
static func chemins(lg: LigneRemontee, aval: bool) -> Array:
	var xo: float = lg.voie * 0.5 + lg.e_funitel() * 0.5
	var xi: float = lg.voie * 0.5 - lg.e_funitel() * 0.5
	var e: float = -signf(lg._x_brin(true))          # côté du brin qui entre (repère de l'enveloppe : le même aux deux gares)
	var k: int = 0 if aval else 1
	var h: float = lg.H_CABLE_GARE
	var ex: Vector3 = Vector3(e, 0, 0)
	if not aval:
		var z: float = float(ZP[1]) + float(RAYON[1])
		var o: Array = _entree(lg, 1, e * xo, 0.0, PI * 0.5, "dressee_dehors_entree")
		o.append(_arc("travers_entree", Vector3(e * (xo - R_TRAVERS), Y_COTES, z), R_TRAVERS, ex, Vector3.DOWN, PI * 0.5))
		o.append(_arc("travers_sortie", Vector3(-e * (xo - R_TRAVERS), Y_COTES, z), R_TRAVERS, Vector3.DOWN, -ex, PI * 0.5))
		o.append_array(_retour(_entree(lg, 1, -e * xo, 0.0, PI * 0.5, "dressee_dehors_sortie")))
		var i: Array = _entree(lg, 1, e * xi, 0.0, PI * 0.5, "dressee_dedans_entree")
		i.append(_arc("travers_milieu", Vector3(0, Y_MILIEU, z), xi, ex, Vector3.DOWN, PI))
		i.append_array(_retour(_entree(lg, 1, -e * xi, 0.0, PI * 0.5, "dressee_dedans_sortie")))
		return [o, i]
	var yb: float = h - float(BAISSE[k]) - 2.0 * float(RAYON[k])
	var zp: float = ZP[0]
	var cg: Vector3 = Vector3(0, yb, zp + Z_GORGE)
	var cd: Vector3 = Vector3(e * (xo - R_MOTRICE), yb, zp + Z_MOTRICE_D)
	var cm: Vector3 = Vector3(-e * (xo - R_MOTRICE), yb, zp + Z_MOTRICE_M)
	var bas: Vector3 = Vector3(0, -NIVEAU, 0)
	var o2: Array = _entree(lg, 0, e * xo, -NIVEAU, PI, "derivation_dehors_entree")
	var w: float = _quitte(cd, R_MOTRICE, cg, xi, ex, Vector3.FORWARD)
	o2.append(_arc("motrice_entree", cd + bas, R_MOTRICE, ex, Vector3.FORWARD, w))
	o2.append(_arc("double_gorge", cg + bas, xi, _u(o2[-1], w), _dir(o2[-1], w), PI - w))
	o2.append_array(_retour(_entree(lg, 0, -e * xi, -NIVEAU, PI, "derivation_dedans_sortie")))
	var i2: Array = _entree(lg, 0, e * xi, NIVEAU, PI, "derivation_dedans_entree")
	w = _quitte(cg, xi, cm, R_MOTRICE, ex, Vector3.FORWARD)
	i2.append(_arc("double_gorge", cg - bas, xi, ex, Vector3.FORWARD, w))
	i2.append(_arc("motrice_sortie", cm - bas, R_MOTRICE, _u(i2[-1], w), _dir(i2[-1], w), PI - w))
	i2.append_array(_retour(_entree(lg, 0, -e * xo, NIVEAU, PI, "derivation_dehors_sortie")))
	return [o2, i2]


## Points d'un chemin ; un arc tous les 3°, et assez de points sur les galets.
static func points(l: Array) -> PackedVector3Array:
	var o: PackedVector3Array = PackedVector3Array()
	for a in l:
		var n: int = maxi(NG * 2 if a["n"] == "" else 2, int(ceil(float(a["w"]) / deg_to_rad(3.0))))
		for k in range(n + 1):
			o.append((a["c"] as Vector3) + _u(a, float(a["w"]) * k / n) * float(a["r"]))
	return o


static func repere(lg: LigneRemontee, aval: bool) -> Transform3D:
	return Transform3D(Basis.IDENTITY if aval else Basis(Vector3.UP, PI), Vector3(0, lg.terrain(0.0 if aval else lg.longueur_h()), 0.0 if aval else -lg.longueur_h()))


## Le câble entier, un seul brin sans fin, dans le sens de la marche ; `pts` : tracé de l'axe de la boucle, dont on garde la ligne.
static func boucle(lg: LigneRemontee, pts: PackedVector3Array) -> PackedVector3Array:
	var L: float = lg.longueur_h()
	var sm: float = signf(lg._x_brin(true))
	var brins: Array = [[], []]
	for p in pts:
		if maxf(p.z, -L - p.z) < ZD - 0.05:
			brins[0 if signf(p.x) == sm else 1].append(p)
	brins[0].sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	brins[1].sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	var ge: Dictionary = {}
	for aval in [true, false]:
		var ch: Array = chemins(lg, aval)
		var r: Transform3D = repere(lg, aval)
		ge[aval] = [r * points(ch[0]), r * points(ch[1])]
	var o: PackedVector3Array = PackedVector3Array()
	var e: float = lg.e_funitel() * 0.5
	for tour in [1.0, -1.0]:                       # montant et descendant du dehors, puis du dedans
		for b in range(2):
			var dx: float = tour * e * (sm if b == 0 else -sm)
			var der: float = INF
			for p in brins[b]:
				if absf(p.z - der) > 1e-4:
					o.append(p + Vector3(dx, 0, 0))
					der = p.z
			o.append_array(ge[b == 1][0 if tour > 0.0 else 1])
	o.append(o[0])
	return o


## Toutes les roues de la gare : {n, c, axe (le câble la fait tourner dans le sens direct autour de lui), r, gorges : [hauteurs]}.
static func roues(lg: LigneRemontee, aval: bool) -> Array:
	var o: Dictionary = {}
	for ch in chemins(lg, aval):
		for a in ch:
			if a["n"] == "":
				continue
			var axe: Vector3 = (a["a"] as Vector3).cross(a["t"]).normalized()
			if o.has(a["n"]):
				var c0: Vector3 = o[a["n"]]["c"]
				o[a["n"]]["c"] = (c0 + (a["c"] as Vector3)) * 0.5
				o[a["n"]]["gorges"] = [-NIVEAU, NIVEAU]
			else:
				o[a["n"]] = {"n": a["n"], "c": a["c"], "axe": axe, "r": a["r"], "gorges": [0.0]}
	return o.values()


## Les galets de déviation : {c, axe, r (au contact du câble), u : du galet vers le câble}.
static func galets(lg: LigneRemontee, aval: bool) -> Array:
	var o: Array = []
	var rc: float = lg.diametre_cable * 0.0005
	for ch in chemins(lg, aval):
		for a in ch:
			if a["n"] != "":
				continue
			for k in range(NG):
				var u: Vector3 = _u(a, float(a["w"]) * (k + 0.5) / NG)
				o.append({"c": (a["c"] as Vector3) + u * (RD - RG - rc), "axe": (a["a"] as Vector3).cross(a["t"]).normalized(), "r": RG, "u": u})
	return o


# --- dessin ---------------------------------------------------------------------------------------------------------

static func construire(lg: LigneRemontee, g: Node3D, aval: bool) -> void:
	var r: Transform3D = Transform3D(repere(lg, aval).basis, Vector3(0, 0, 0.0 if aval else -lg.longueur_h()))
	var t: Node3D = Node3D.new()
	t.name = "Poulie"                              # (tout ce qui tourne : hors de la fusion de la gare)
	t.transform = r
	g.add_child(t)
	var rc: float = lg.diametre_cable * 0.0005
	for q in roues(lg, aval):
		var roue: Node3D = _tournant(t, q["c"], q["axe"], String(q["n"]).to_pascal_case())
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _maille(float(q["r"]), rc, q["gorges"], 6 if aval else 8)
		mi.visibility_range_end = 700.0
		roue.add_child(mi)
		lg._poulies.append([roue, lg.vitesse / float(q["r"])])
	for q2 in galets(lg, aval):
		var gal: Node3D = _tournant(t, q2["c"], q2["axe"], "GaletDeviation")
		RemonteeKit.galet(gal, Vector3.ZERO, RG, 0.0, "", "", true)
		var m2: MeshInstance3D = gal.get_child(0)
		m2.basis = Basis.from_scale(m2.basis.get_scale())
		m2.visibility_range_end = 120.0
		m2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lg._poulies.append([gal, lg.vitesse / RG])
	var f: Node3D = Node3D.new()
	f.name = "Bati"
	f.transform = r
	g.add_child(f)
	_balanciers(lg, f, aval)
	_cuve(lg, f, aval)
	if aval:
		_bati_bas(lg, f)
	else:
		_bati_haut(lg, f)
	# local technique au fond de la halle, là où étaient les anciennes poulies : groupe électrogène en bas, armoires aux deux gares
	var c: Dictionary = GareFunitel.cotes(lg, aval)
	var zt: float = lg.l_gare + lg.recul_poulie(aval)
	var y: float = GareFunitel.Y_SOL
	if aval:
		RemonteeKit.boite_en(f, Vector3(3.3, 0.22, 1.4), Vector3(0, y + 0.11, zt), "galva_sombre")
		RemonteeKit.boite_en(f, Vector3(3.1, 1.45, 1.2), Vector3(0, y + 0.945, zt), "vert_noir")
		RemonteeKit.boite_en(f, Vector3(0.03, 0.95, 0.90), Vector3(-1.56, y + 0.95, zt), "noir_mat")
		RemonteeKit.boite_en(f, Vector3(0.80, 0.50, 0.03), Vector3(0.9, y + 1.15, zt - 0.61), "peinture_gris")
		RemonteeKit.barre(f, Vector3(-1.1, y + 1.6, zt), Vector3(-1.1, float(c["y_plafond"]) + 0.2, zt), 0.07, "galva_sombre", 12)
	else:
		RemonteeKit.boite_en(f, Vector3(1.2, 1.0, 1.2), Vector3(0, y + 0.5, zt), "peinture_gris")
	for i in range(5):
		RemonteeKit.boite_en(f, Vector3(0.88, 2.0, 0.45), Vector3(-1.84 + 0.92 * i, y + 1.0, float(c["zs"]) - 0.45), "peinture_gris")


## Nœud qui tourne autour de son axe y, dans un support orienté.
static func _tournant(p: Node3D, c: Vector3, axe: Vector3, nom: String) -> Node3D:
	var piv: Node3D = Node3D.new()
	piv.name = "Axe" + nom
	var x: Vector3 = axe.cross(Vector3.UP if absf(axe.y) < 0.9 else Vector3.RIGHT).normalized()
	piv.transform = Transform3D(Basis(x, axe, x.cross(axe)), c)
	p.add_child(piv)
	var w: Node3D = Node3D.new()
	w.name = nom
	piv.add_child(w)
	return w


static var _mailles: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func _maille(r: float, rc: float, gorges: Array, bras: int) -> ArrayMesh:
	var cle: String = "%.3f|%.4f|%d|%d" % [r, rc, gorges.size(), bras]
	_verrou.lock()
	var m: ArrayMesh = _mailles.get(cle)
	_verrou.unlock()
	if m == null:
		m = _maille_neuve(r, rc, gorges, bras)
		_verrou.lock()
		_mailles[cle] = m
		_verrou.unlock()
	return m


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-14:
		return
	for v in ([a, c, b] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c]):
		st.set_normal(n)
		st.add_vertex(v)


## Roue ajourée : jante à une ou deux gorges garnies de caoutchouc, bras larges, trous aux coins ronds, moyeu.
static func _maille_neuve(r: float, rc: float, gorges: Array, bras: int) -> ArrayMesh:
	const N: int = 96
	const EP: float = 0.055                       # demi-épaisseur du voile
	var peint: SurfaceTool = SurfaceTool.new()
	var noir: SurfaceTool = SurfaceTool.new()
	var acier: SurfaceTool = SurfaceTool.new()
	for s in [peint, noir, acier]:
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rb: float = r - 0.09
	var rh: float = r * 0.24
	var demi_bras: float = r * (0.10 if bras == 6 else 0.085)
	var g: float = rc + 0.010                     # demi-largeur de la gorge
	var hj: float = float(gorges[-1]) + g + 0.045
	# profil de la jante, de bas en haut, dehors à droite : [rayon, hauteur], et ce qui suit est la garniture ?
	var pr: Array = [[Vector2(rb, -hj), false], [Vector2(r + 0.03, -hj), false]]
	for y in gorges:
		pr.append([Vector2(r + 0.03, y - g - 0.02), false])
		pr.append([Vector2(r - rc, y - g), true])
		pr.append([Vector2(r - rc, y + g), false])
		pr.append([Vector2(r + 0.03, y + g + 0.02), false])
	pr.append([Vector2(r + 0.03, hj), false])
	pr.append([Vector2(rb, hj), false])
	pr.append([Vector2(rb, -hj), false])
	for k in range(N):
		var a0: float = TAU * k / N
		var a1: float = TAU * (k + 1) / N
		var u0: Vector3 = Vector3(cos(a0), 0, sin(a0))
		var u1: Vector3 = Vector3(cos(a1), 0, sin(a1))
		var um: Vector3 = (u0 + u1).normalized()
		for i in range(pr.size() - 1):
			var p: Vector2 = pr[i][0]
			var q: Vector2 = pr[i + 1][0]
			var n2: Vector2 = Vector2(q.y - p.y, p.x - q.x).normalized()
			_quad(noir if pr[i][1] else peint, u0, u1, p, q, um * n2.x + Vector3(0, n2.y, 0))
		var t0: Vector2 = _trou(a0, bras, rh, rb - 0.10 * r, demi_bras, r)
		var t1: Vector2 = _trou(a1, bras, rh, rb - 0.10 * r, demi_bras, r)
		for s2 in [-1.0, 1.0]:
			var n: Vector3 = Vector3(0, s2, 0)
			var h: Vector3 = n * EP
			for c in [[rh * 0.5, rh * 0.5, t0.x, t1.x], [t0.y, t1.y, rb, rb]]:
				_tri(peint, u0 * float(c[0]) + h, u1 * float(c[1]) + h, u1 * float(c[3]) + h, n)
				_tri(peint, u0 * float(c[0]) + h, u1 * float(c[3]) + h, u0 * float(c[2]) + h, n)
		var y1: Vector3 = Vector3(0, EP, 0)
		if t0.y - t0.x > 0.002 or t1.y - t1.x > 0.002:
			for c2 in [[t0.x, t1.x, 1.0], [t0.y, t1.y, -1.0]]:
				var a: Vector3 = u0 * float(c2[0])
				var b: Vector3 = u1 * float(c2[1])
				var nt: Vector3 = Vector3(a.z - b.z, 0, b.x - a.x).normalized()
				nt *= signf(nt.dot(um)) * float(c2[2])
				_tri(peint, a - y1, b - y1, b + y1, nt)
				_tri(peint, a - y1, b + y1, a + y1, nt)
		# moyeu : bossage peint, bout d'arbre et chapeau d'acier
		for m in [[peint, rh * 0.62, EP + 0.010], [acier, rh * 0.36, EP + 0.016]]:
			for s3 in [-1.0, 1.0]:
				var hm: Vector3 = Vector3(0, s3 * float(m[2]), 0)
				_tri(m[0], hm, u0 * float(m[1]) + hm, u1 * float(m[1]) + hm, Vector3(0, s3, 0))
			_quad(m[0], u0, u1, Vector2(m[1], -float(m[2])), Vector2(m[1], m[2]), um)
	var mesh: ArrayMesh = ArrayMesh.new()
	for e in [[peint, ROUGE], [noir, "noir_mat"], [acier, "acier"]]:
		(e[0] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, RemonteeKit.mat(e[1]))
	return mesh


static func _quad(st: SurfaceTool, u0: Vector3, u1: Vector3, p: Vector2, q: Vector2, n: Vector3) -> void:
	var a: Vector3 = u0 * p.x + Vector3(0, p.y, 0)
	var b: Vector3 = u1 * p.x + Vector3(0, p.y, 0)
	var c: Vector3 = u1 * q.x + Vector3(0, q.y, 0)
	var d: Vector3 = u0 * q.x + Vector3(0, q.y, 0)
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)


## Trou entre deux bras à l'angle `a` : [rayon du bas, rayon du haut] (égaux : plein).
static func _trou(a: float, bras: int, rh: float, re: float, demi: float, r: float) -> Vector2:
	var pas: float = TAU / bras
	var d: float = absf(wrapf(a, -pas * 0.5, pas * 0.5))
	var bas: float = pow(pow(rh * 1.15, 6.0) + pow(demi / maxf(sin(d), 1e-3), 6.0), 1.0 / 6.0)
	if bas >= re:
		return Vector2(re, re)
	var k: float = clampf((re - bas) / (0.30 * r), 0.0, 1.0)
	return Vector2(bas, maxf(re - 0.10 * r * (1.0 - sqrt(k * (2.0 - k))), bas))


## Poutres des galets de déviation, du côté opposé à la cabine, sur deux poteaux.
static func _balanciers(lg: LigneRemontee, n: Node3D, aval: bool) -> void:
	var l: Array = galets(lg, aval)
	for i in range(0, l.size(), NG):
		var p: Vector3 = l[i]["c"]
		var q: Vector3 = l[i + NG - 1]["c"]
		var cote: float = signf(absf(p.x) - lg.voie * 0.5) * signf(p.x)        # (à l'opposé de la cabine)
		for s in [-0.13, 0.13]:
			var o: Vector3 = Vector3(s, -0.02, 0)
			RemonteeKit.poutre(n, p + o + (p - q).normalized() * 0.30, q + o + (q - p).normalized() * 0.30, 0.016, 0.20, "galva_pylone")
		for k in range(NG):
			var c: Vector3 = l[i + k]["c"]
			RemonteeKit.barre(n, c - Vector3(0.16, 0, 0), c + Vector3(0.16, 0, 0), 0.022, "acier", 8)
		for f in [0.12, 0.88]:
			var b: Vector3 = p.lerp(q, f)
			var x: float = b.x + cote * 0.24
			RemonteeKit.boite_en(n, Vector3(0.26, 0.12, 0.20), Vector3(b.x + cote * 0.20, b.y - 0.06, b.z), "galva_pylone")
			RemonteeKit.boite_en(n, Vector3(0.14, b.y, 0.18), Vector3(x + cote * 0.05, b.y * 0.5, b.z), "galva_pylone")


## Ouverture dans le sol de la gare : [z avant, z arrière].
static func ouverture(aval: bool) -> Vector2:
	var k: int = 0 if aval else 1
	return Vector2(float(ZP[k]) - float(RAYON[k]) - 0.45, float(ZP[k]) + float(RAYON[k]) + (0.45 if aval else 1.15))


static func contour(aval: bool) -> PackedVector2Array:
	var z: Vector2 = ouverture(aval)
	return PackedVector2Array([Vector2(-X_CUVE, z.x), Vector2(X_CUVE, z.x), Vector2(X_CUVE, z.y), Vector2(-X_CUVE, z.y)])


## Volume creusé : [demi-largeur, z avant, z arrière, y du fond, y du plafond] (gare du bas : la salle passe sous la dalle avant).
static func volume(lg: LigneRemontee, aval: bool) -> Array:
	var z: Vector2 = ouverture(aval)
	if aval:
		var c: Dictionary = GareFunitel.cotes(lg, true)
		return [float(c["W"]) - 0.12, float(c["z0"]) + 0.12, z.y, FOND[0], PLAFOND]
	return [X_CUVE, z.x, z.y, FOND[1], 0.0]


static func _cuve(lg: LigneRemontee, n: Node3D, aval: bool) -> void:
	var v: Array = volume(lg, aval)
	var o: Vector2 = ouverture(aval)
	var W: float = v[0]
	var yf: float = v[3]
	var yh: float = v[4]
	var mur: String = "blanc_plaque" if aval else "beton_use"
	var zl: float = float(v[2]) - float(v[1])
	var zm: float = (float(v[1]) + float(v[2])) * 0.5
	RemonteeKit.boite_en(n, Vector3(2.0 * W, 0.20, zl), Vector3(0, yf - 0.10, zm), "beton_use")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(0.10, yh - yf, zl), Vector3(sx * (W + 0.05), (yf + yh) * 0.5 - (0.0 if aval else 0.03), zm), mur)
	RemonteeKit.boite_en(n, Vector3(2.0 * W, yh - yf - 0.06, 0.10), Vector3(0, (yf + yh) * 0.5 - 0.03, float(v[2]) + 0.05), mur)
	RemonteeKit.boite_en(n, Vector3(2.0 * W, yh - yf - (0.0 if aval else FosseFunitel.PROF + 0.06), 0.10), Vector3(0, (yf + yh - (0.0 if aval else FosseFunitel.PROF + 0.06)) * 0.5, float(v[1]) - 0.05), mur)
	var R: float = lg.voie * 0.5
	var ei: float = R - FosseFunitel.E_INT
	var ee: float = R + FosseFunitel.E_EXT
	if aval:
		# dalle avant et passages de côté : leur dessous et leur tranche
		RemonteeKit.boite_en(n, Vector3(2.0 * W, 0.24, o.x - float(v[1])), Vector3(0, PLAFOND + 0.12, (o.x + float(v[1])) * 0.5), "beton_use")
		for sx2 in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(W - X_CUVE, 0.24, o.y - o.x), Vector3(sx2 * (W + X_CUVE) * 0.5, PLAFOND + 0.12, (o.x + o.y) * 0.5), "beton_use")
			RemonteeKit.boite_en(n, Vector3(0.10, -PLAFOND - 0.05, o.y - o.x), Vector3(sx2 * (X_CUVE + 0.05), PLAFOND * 0.5 - 0.025, (o.x + o.y) * 0.5), "beton")
	# tranches avant et arrière, entre les fosses des cabines
	for z in ([o.x - 0.05, o.y + 0.05]):
		for s in [[-X_CUVE, -ee], [-ei, ei], [ee, X_CUVE]]:
			RemonteeKit.boite_en(n, Vector3(float(s[1]) - float(s[0]), -PLAFOND - 0.05, 0.10), Vector3((float(s[0]) + float(s[1])) * 0.5, PLAFOND * 0.5 - 0.025, z), "beton")
	# garde-corps au bord de l'ouverture, là où l'on peut marcher ; échelle au mur du fond
	var y: float = GareFunitel.Y_SOL
	var gc: Array = [[Vector2(-X_CUVE - 0.12, o.x), Vector2(-X_CUVE - 0.12, o.y)], [Vector2(X_CUVE + 0.12, o.x), Vector2(X_CUVE + 0.12, o.y)]]
	for z2 in [o.x - 0.16, o.y + 0.16]:
		for s2 in [[-X_CUVE - 0.12, -ee - 0.06], [-ei + 0.06, ei - 0.06], [ee + 0.06, X_CUVE + 0.12]]:
			gc.append([Vector2(s2[0], z2), Vector2(s2[1], z2)])
	for l in gc:
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		for h in [0.55, FosseFunitel.H_GARDE]:
			RemonteeKit.poutre(n, Vector3(a.x, y + h, a.y), Vector3(b.x, y + h, b.y), 0.045, 0.045, "galva_pylone")
		RemonteeKit.poutre(n, Vector3(a.x, y + 0.08, a.y), Vector3(b.x, y + 0.08, b.y), 0.012, 0.12, "galva_pylone")
		var np: int = maxi(1, int(ceil(a.distance_to(b) / 1.7)))
		for j in range(np + 1):
			var w: Vector2 = a.lerp(b, float(j) / np)
			RemonteeKit.boite_en(n, Vector3(0.05, FosseFunitel.H_GARDE, 0.05), Vector3(w.x, y + FosseFunitel.H_GARDE * 0.5, w.y), "galva_pylone")
	var ze: float = o.y - 0.14
	for dx in [-0.22, 0.22]:
		RemonteeKit.poutre(n, Vector3(dx, yf, ze), Vector3(dx, y + 1.0, ze), 0.03, 0.06, "galva_pylone")
	var ne: int = int((y - yf) / 0.28)
	for i in range(1, ne + 1):
		RemonteeKit.barre(n, Vector3(-0.22, yf + 0.28 * i, ze), Vector3(0.22, yf + 0.28 * i, ze), 0.014, "galva_pylone", 6)
	# lampes de service
	for x in ([-4.0, 0.0, 4.0] if aval else [-3.0, 3.0]):
		RemonteeKit.boite_en(n, Vector3(1.3, 0.05, 0.08), Vector3(x, yh - 0.10 if aval else -1.5, float(v[1]) + (3.0 if aval else 0.06)), "neon")


## Gare du bas : chariots des dérivations, vérin, motrices, double gorge, moteurs, réducteurs, freins, arbre de liaison.
static func _bati_bas(lg: LigneRemontee, n: Node3D) -> void:
	var zp: float = ZP[0]
	var ya: float = lg.H_CABLE_GARE - float(BAISSE[0]) - float(RAYON[0])          # axe des dérivations
	var e: float = lg.e_funitel() * 0.5
	var yf: float = FOND[0]
	var sm: float = signf(lg._x_brin(true))
	var haut: float = minf(ya + 0.60, lg.H_CABLE_GARE - CabineFunitel.suspente(lg.livree_ligne()) - 2.30 - 0.12)
	var o: Vector2 = ouverture(true)
	const G: String = "galva_pylone"
	for sx in [-1.0, 1.0]:
		var xl: float = sx * lg.voie * 0.5
		var montant: bool = sx == sm
		for s in [-1.0, 1.0]:
			var x: float = xl + s * (e - 0.52)
			RemonteeKit.boite_en(n, Vector3(0.20, 0.46, 2.5), Vector3(x, ya, zp), G)
			RemonteeKit.cylindre(n, 0.15, 0.15, 0.40, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xl + s * (e - 0.36), ya, zp)), "acier", 20)
			RemonteeKit.cylindre(n, 0.26, 0.26, 0.12, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xl + s * (e - 0.38), ya, zp)), "galva_sombre", 20)
			for dz in [-1.1, 1.1]:
				# jambes vers le rail, montants vers le cadre du dessus
				RemonteeKit.poutre(n, Vector3(x, ya, zp + dz), Vector3(xl + s * 0.62, -2.86, zp + dz * 1.15), 0.16, 0.18, G)
				RemonteeKit.boite_en(n, Vector3(0.14, haut - ya, 0.14), Vector3(xl + s * (e - 0.62), (haut + ya) * 0.5, zp + dz), G)
				RemonteeKit.cylindre(n, 0.13, 0.13, 0.10, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xl + s * 0.62, -2.90, zp + dz * 1.15)), "acier", 16)
			RemonteeKit.boite_en(n, Vector3(0.14, 0.14, 2.34), Vector3(xl + s * (e - 0.62), haut - 0.07, zp), G)
			# rail du chariot, sur la longrine de béton
			RemonteeKit.boite_en(n, Vector3(0.12, 0.14, o.y - o.x), Vector3(xl + s * 0.62, -3.10, (o.x + o.y) * 0.5), "acier")
			# frein au repos et plaque de ripage : garde au bord du chariot
			RemonteeKit.boite_en(n, Vector3(0.05, 0.03, 2.4), Vector3(xl + s * (e - 0.50), ya + 0.245, zp), "tapis_fonce")
		for dz2 in [-1.1, 0.0, 1.1]:
			RemonteeKit.boite_en(n, Vector3(2.0 * (e - 0.62), 0.14, 0.16), Vector3(xl, haut - 0.07, zp + dz2), G)
			RemonteeKit.boite_en(n, Vector3(2.0 * (e - 0.62), 0.30, 0.16), Vector3(xl, ya, zp + dz2), G)
		RemonteeKit.boite_en(n, Vector3(1.75, -3.17 - yf, o.y - o.x), Vector3(xl, (yf - 3.17) * 0.5, (o.x + o.y) * 0.5), "beton")
		if montant:
			# vérin de tension, unique, dans l'axe, ancré au génie civil sous la dalle avant : il repousse le chariot vers le fond
			var yv: float = -1.72
			var za: float = zp - 6.0
			RemonteeKit.cylindre(n, 0.19, 0.19, 2.9, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xl, yv, za + 1.75)), G, 24)
			RemonteeKit.cylindre(n, 0.23, 0.23, 0.14, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xl, yv, za + 3.15)), "galva_sombre", 24)
			RemonteeKit.cylindre(n, 0.11, 0.11, 1.7, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xl, yv, za + 4.02)), "acier", 20)
			RemonteeKit.boite_en(n, Vector3(1.5, 0.50, 0.30), Vector3(xl, yv + 0.10, zp - 1.12), G)
			RemonteeKit.boite_en(n, Vector3(2.2, 0.85, 0.45), Vector3(xl, PLAFOND - 0.42, za + 0.08), "beton")
		else:
			# chariot réglable, bloqué par deux tirants
			for s4 in [-0.45, 0.45]:
				RemonteeKit.cylindre(n, 0.045, 0.045, 1.95, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xl + s4, ya - 0.05, zp + 2.2)), "acier", 12)
	# roues à plat : palier et portique sous chacune ; motrices : réducteur, moteur, deux freins, couronne et moteur de secours
	for q in roues(lg, true):
		var nom: String = q["n"]
		if nom.begins_with("derivation"):
			continue
		var c: Vector3 = q["c"]
		var r: float = q["r"]
		RemonteeKit.cylindre(n, 0.20, 0.24, 0.40, Transform3D(Basis.IDENTITY, c - Vector3(0, 0.42, 0)), "galva_sombre", 24)
		if not nom.begins_with("motrice"):
			RemonteeKit.boite_en(n, Vector3(0.9, c.y - 0.62 - yf, 0.9), Vector3(c.x, (c.y - 0.62 + yf) * 0.5, c.z), "beton")
			continue
		var cx: float = signf(c.x)
		var ym: float = yf + 0.95                # axe des moteurs
		var zm: float = zp - 7.5                 # leur ligne : la même pour les deux, l'arbre de liaison y passe
		RemonteeKit.cylindre(n, 0.36, 0.36, 0.16, Transform3D(Basis.IDENTITY, c - Vector3(0, 0.30, 0)), "jaune_securite", 28)
		RemonteeKit.boite_en(n, Vector3(1.10, 0.95, 1.10 + absf(c.z - zm)), Vector3(c.x, ym + 0.02, (c.z + zm) * 0.5), "peinture_gris")
		RemonteeKit.boite_en(n, Vector3(0.80, 0.25, 0.80), Vector3(c.x, ym + 0.60, c.z), "peinture_gris")
		RemonteeKit.boite_en(n, Vector3(1.5, 0.45, 1.5 + absf(c.z - zm)), Vector3(c.x, yf + 0.22, (c.z + zm) * 0.5), "beton")
		var ax: Basis = Basis(Vector3.BACK, PI * 0.5)
		var x0: float = c.x + cx * 0.55
		RemonteeKit.boite_en(n, Vector3(0.70, 0.62, 0.62), Vector3(x0 + cx * 0.42, ym, zm), "jaune_securite")
		RemonteeKit.cylindre(n, 0.40, 0.40, 1.55, Transform3D(ax, Vector3(x0 + cx * 1.60, ym, zm)), "vert_sol_machine", 28)
		RemonteeKit.boite_en(n, Vector3(0.60, 0.30, 0.55), Vector3(x0 + cx * 1.55, ym + 0.48, zm), "vert_sol_machine")
		RemonteeKit.cylindre(n, 0.34, 0.34, 0.20, Transform3D(ax, Vector3(x0 + cx * 2.45, ym, zm)), "galva_sombre", 24)
		RemonteeKit.boite_en(n, Vector3(2.0, 0.55, 0.9), Vector3(x0 + cx * 1.65, yf + 0.27, zm), "beton")
		# portique du palier
		for s5 in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.18, c.y - 0.62 - yf, 0.18), Vector3(c.x + s5 * 0.85, (c.y - 0.62 + yf) * 0.5, c.z + 0.75), G)
			RemonteeKit.boite_en(n, Vector3(0.18, c.y - 0.62 - yf, 0.18), Vector3(c.x + s5 * 0.85, (c.y - 0.62 + yf) * 0.5, c.z - 0.75), G)
			RemonteeKit.boite_en(n, Vector3(0.18, 0.22, 1.70), Vector3(c.x + s5 * 0.85, c.y - 0.72, c.z), G)
		RemonteeKit.boite_en(n, Vector3(1.88, 0.22, 0.30), Vector3(c.x, c.y - 0.72, c.z), G)
		# freins de poulie : mâchoires jaunes à cheval sur le bord, du côté sans câble
		for w in [-0.42, 0.42]:
			var d: Vector3 = Vector3(sin(w) * 0.8, 0, cos(w)).normalized()
			var p: Vector3 = c + d * (r - 0.16)
			RemonteeKit.cylindre(n, 0.13, 0.13, 0.24, Transform3D(Basis.IDENTITY, p - Vector3(0, 0.27, 0)), "jaune_securite", 20)
			RemonteeKit.cylindre(n, 0.10, 0.10, 0.10, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.17, 0)), "jaune_securite", 20)
			RemonteeKit.boite_en(n, Vector3(0.20, 0.62, 0.10), c + d * (r + 0.12) - Vector3(0, 0.08, 0), "galva_sombre")
			RemonteeKit.boite_en(n, Vector3(0.14, c.y - 0.38 - yf, 0.14), Vector3(p.x, (c.y - 0.38 + yf) * 0.5, p.z + 0.36), G)
		# marche de secours : petit moteur électrique au bord de la couronne
		RemonteeKit.cylindre(n, 0.12, 0.12, 0.50, Transform3D(Basis.IDENTITY, c + Vector3(cx * 0.52, -0.62, 0)), "peinture_gris", 16)
	# arbre de liaison entre les deux réducteurs, sous son carter
	var xr: float = lg.voie * 0.5 + e - R_MOTRICE - 0.55
	RemonteeKit.cylindre(n, 0.07, 0.07, 2.0 * xr, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, yf + 0.95, zp - 7.5)), "acier", 16)
	for xk in [-1.6, 0.0, 1.6]:
		RemonteeKit.boite_en(n, Vector3(0.90, 0.34, 0.34), Vector3(xk, yf + 0.95, zp - 7.5), "jaune_securite")
		RemonteeKit.boite_en(n, Vector3(0.30, 0.78, 0.22), Vector3(xk, yf + 0.39, zp - 7.5), G)
	# armoires des moteurs, au mur du brin montant
	var v: Array = volume(lg, true)
	for i in range(4):
		RemonteeKit.boite_en(n, Vector3(0.50, 2.0, 0.95), Vector3(-sm * (float(v[0]) - 0.30), yf + 1.0, float(v[1]) + 4.6 + 1.0 * i), "peinture_gris")


## Gare du haut : paliers des quatre roues dressées et des trois roues en travers.
static func _bati_haut(lg: LigneRemontee, n: Node3D) -> void:
	var yf: float = FOND[1]
	const G: String = "galva_pylone"
	for q in roues(lg, false):
		var c: Vector3 = q["c"]
		if String(q["n"]).begins_with("dressee"):
			# arbre court, palier du côté opposé à la cabine, sur un poteau
			var s: float = signf(absf(c.x) - lg.voie * 0.5) * signf(c.x)
			var x: float = c.x + s * 0.42
			RemonteeKit.cylindre(n, 0.10, 0.10, 0.50, Transform3D(Basis(Vector3.BACK, PI * 0.5), c + Vector3(s * 0.28, 0, 0)), "acier", 18)
			RemonteeKit.boite_en(n, Vector3(0.26, 0.50, 0.62), Vector3(x, c.y, c.z), "galva_sombre")
			RemonteeKit.boite_en(n, Vector3(0.24, c.y - 0.25 - yf, 0.34), Vector3(x, (c.y - 0.25 + yf) * 0.5, c.z), G)
			RemonteeKit.poutre(n, Vector3(x, c.y - 0.4, c.z), Vector3(x, yf, c.z - 1.55), 0.16, 0.18, G)
			RemonteeKit.boite_en(n, Vector3(0.5, 0.25, 2.3), Vector3(x, yf + 0.12, c.z - 0.7), "beton")
			if s * signf(c.x) < 0.0 and c.x > 0.0:
				# entretoise entre les deux poteaux du milieu
				RemonteeKit.boite_en(n, Vector3(2.0 * x, 0.24, 0.24), Vector3(0, c.y - 0.55, c.z), G)
		else:
			# roue en travers : palier derrière, sur sa poutre
			var z: float = c.z + 0.46
			RemonteeKit.cylindre(n, 0.11, 0.11, 0.55, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, 0.30)), "acier", 18)
			RemonteeKit.boite_en(n, Vector3(0.70, 0.50, 0.28), Vector3(c.x, c.y, z), "galva_sombre")
			for s2 in [-1.0, 1.0]:
				RemonteeKit.poutre(n, Vector3(c.x + s2 * 0.24, c.y - 0.1, z + 0.02), Vector3(c.x + s2 * 0.62, yf, z + 0.02), 0.18, 0.22, G)
			RemonteeKit.boite_en(n, Vector3(1.6, 0.25, 0.55), Vector3(c.x, yf + 0.12, z), "beton")


const FosseFunitel: GDScript = preload("res://scripts/fosse_funitel.gd")
