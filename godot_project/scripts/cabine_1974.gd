extends RefCounted
## Télécabine de six places du milieu des années 1970, dessinée d'après photographies (28/12/2026) : caisse orangée au bas
## effilé, ceinture gris clair en saillie, grandes vitres à coins, deux vantaux étroits à fenêtre haute et arrondie,
## intérieur en plastique clair, barre d'appui devant les vitres, cadre blanc sur le toit et suspente en tube blanc courbée
## en bas. Deux pinces à vis sur un tube horizontal, deux galets chacune, deux ergots inclinés à bout rond.
## Cotes ESTIMÉES sur les photos (étalon : 3 places de 44 cm par banquette).
##
## Repère de la caisse comme CabineModerne : y = 0 à 0,10 m sous le bas de la suspente, plancher à −2,085, portes vers x+,
## câble le long de z. Les pinces gardent le gabarit de gare du moteur (galets sur le rail, patin sous les pneus).

const Moderne: GDScript = preload("res://scripts/cabine_moderne.gd")
const NOM: String = "cabine_1974"
const Y_PL: float = -2.085
## [y, demi-largeur en travers, demi-longueur dans le sens du câble]
const PROFIL: Array = [[-2.17, 0.56, 0.58], [-2.06, 0.64, 0.68], [-1.56, 0.80, 0.94], [-1.38, 0.80, 0.94], [-0.12, 0.71, 0.82], [0.0, 0.70, 0.80]]
const Z_PORTE: float = 0.46
const DEBOITE: float = 0.07
const X_TUBE: float = 0.36                   # tube de suspente, de l'axe du câble
const Z_PINCE: float = 0.34                  # demi-écart des deux pinces
const BANC_Z: float = 0.62
const PAS: float = 0.44

static var _cache: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func est(nom: String) -> bool:
	return nom == NOM


static func cotes() -> Dictionary:
	return {"banc_z": BANC_Z, "dy": 0.0, "ech": Vector3(0.72, 1.0, 1.05), "pas": PAS, "x0": 0.0}


static func demi(y: float) -> Vector2:
	var i: int = 0
	while i < PROFIL.size() - 2 and y > float(PROFIL[i + 1][0]):
		i += 1
	var u: float = clampf(inverse_lerp(float(PROFIL[i][0]), float(PROFIL[i + 1][0]), y), 0.0, 1.0)
	return Vector2(lerpf(PROFIL[i][1], PROFIL[i + 1][1], u), lerpf(PROFIL[i][2], PROFIL[i + 1][2], u))


static func _matiere(m: String, fam: String, teinte: String) -> Material:
	match m:
		"caisse":
			return VehiculeRemontee._mat_cabine("caisse", fam, teinte)
		"vitre":
			return VehiculeRemontee._mat_cabine("vitre", "cabine_ancienne", teinte)
		"cabine_blanche":
			return RemonteeKit.mat("blanc_use")
		"acier":                               # (marchepied, porte-skis : aluminium terni, sans reflet du ciel)
			return RemonteeKit.mat("alu_use")
	return Moderne.matiere(m, fam, teinte)


static func maillages(fam: String, teinte: String) -> Dictionary:
	var c: String = fam + "|" + teinte
	_verrou.lock()
	var deja: Dictionary = _cache.get(c, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var mats: Callable = func(m: String) -> Material: return _matiere(m, fam, teinte)
	var p: Moderne.Pile = Moderne.Pile.new()
	_coque(p)
	_interieur(p)
	var res: Dictionary = {"caisse": p.maillage(mats)}
	for sz in [-1.0, 1.0]:
		var v: Moderne.Pile = Moderne.Pile.new()
		_vantail(v, sz)
		res["porte_m" if sz < 0.0 else "porte_p"] = v.maillage(mats)
	_verrou.lock()
	if not _cache.has(c):
		_cache[c] = res
	res = _cache[c]
	_verrou.unlock()
	return res


## Panneau plein percé d'une fenêtre à coins ronds. o : coin bas ; u, v : le long et vers le haut ; m : marges
## [gauche, droite, bas, haut] ; c : rayon des coins ; n : vers le dehors.
static func _cadre(p: Moderne.Pile, o: Vector3, u: Vector3, v: Vector3, m: Array, c: float, n: Vector3, mat: String, vitre: bool = true) -> void:
	var lu: float = u.length()
	var lv: float = v.length()
	var pt: Callable = func(a: float, b: float, e: float = 0.0) -> Vector3: return o + u * (a / lu) + v * (b / lv) + n * e
	var x0: float = m[0]
	var x1: float = lu - float(m[1])
	var y0: float = m[2]
	var y1: float = lv - float(m[3])
	# ouverture à coins ronds (photos) : quatre arcs, chacun en CRANS segments, dans l'ordre bas droit, haut droit…
	const CRANS: int = 4
	var f: PackedVector2Array = PackedVector2Array()
	for k in range(4):
		var ce: Vector2 = [Vector2(x1 - c, y0 + c), Vector2(x1 - c, y1 - c), Vector2(x0 + c, y1 - c), Vector2(x0 + c, y0 + c)][k]
		for i in range(CRANS + 1):
			var a: float = PI * 0.5 * (float(i) / CRANS + k - 1.0)
			f.append(ce + Vector2(cos(a), sin(a)) * c)
	var nf: int = f.size()
	var pv: Callable = func(q: Vector2, e: float = 0.0) -> Vector3: return pt.call(q.x, q.y, e)
	# plein autour : un côté, puis le coin en éventail
	var bords: Array = [[Vector2(x1 - c, 0), Vector2(lu, 0), Vector2(lu, y0 + c)], [Vector2(lu, y1 - c), Vector2(lu, lv), Vector2(x1 - c, lv)],
		[Vector2(x0 + c, lv), Vector2(0, lv), Vector2(0, y1 - c)], [Vector2(0, y0 + c), Vector2(0, 0), Vector2(x0 + c, 0)]]
	for k in range(4):
		var d0: int = k * (CRANS + 1)
		var d1: int = d0 + CRANS
		var suiv: int = (d1 + 1) % nf
		p.quad(mat, pv.call(f[d1]), pv.call(f[suiv]), pv.call(bords[(k + 1) % 4][0]), pv.call(bords[k][2]), n)
		var co: Vector3 = pv.call(bords[k][1])
		p.tri(mat, [co, pv.call(bords[k][0]), pv.call(f[d0])], [n, n, n])
		p.tri(mat, [co, pv.call(f[d1]), pv.call(bords[k][2])], [n, n, n])
		for i in range(d0, d1):
			p.tri(mat, [co, pv.call(f[i]), pv.call(f[i + 1])], [n, n, n])
	# joint noir, puis vitre en retrait
	var mil: Vector2 = Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	for i in range(nf):
		var a2: Vector2 = f[i]
		var b2: Vector2 = f[(i + 1) % nf]
		if a2.is_equal_approx(b2):
			continue
		var d: Vector2 = (b2 - a2).normalized()
		var q: Vector2 = Vector2(-d.y, d.x) * 0.018
		p.quad("noir_mat", pv.call(a2, 0.004), pv.call(b2, 0.004), pv.call(b2 + q, 0.004), pv.call(a2 + q, 0.004), n)
		if vitre:
			p.tri("vitre", [pv.call(mil, -0.006), pv.call(a2, -0.006), pv.call(b2, -0.006)], [n, n, n])


static func _coque(p: Moderne.Pile) -> void:
	var fond: Vector2 = demi(-2.17)
	var pl: Vector2 = demi(-2.06)
	var ce: Vector2 = demi(-1.56)
	var h: Vector2 = demi(-0.12)
	var mi: float = 0.10                        # coins coupés de la caisse
	# dessous, bas effilé (la baie des portes descend jusqu'au seuil)
	p.quad("gris_noir", Vector3(-fond.x, -2.17, -fond.y), Vector3(fond.x, -2.17, -fond.y), Vector3(fond.x, -2.17, fond.y), Vector3(-fond.x, -2.17, fond.y), Vector3.DOWN)
	for q in [[fond, -2.17, pl, -2.06, 0.05, 0.07, "gris_noir"], [pl, -2.06, ce, -1.56, 0.07, mi, "caisse"]]:
		var a: Vector2 = q[0]
		var b: Vector2 = q[2]
		var ya: float = q[1]
		var yb: float = q[3]
		var ca: float = q[4]
		var cb: float = q[5]
		var m: String = q[6]
		for sz in [-1.0, 1.0]:
			p.quad(m, Vector3(-a.x + ca, ya, sz * a.y), Vector3(a.x - ca, ya, sz * a.y), Vector3(b.x - cb, yb, sz * b.y), Vector3(-b.x + cb, yb, sz * b.y), Vector3(0, 0, sz))
			for sx in [-1.0, 1.0]:
				p.quad(m, Vector3(sx * (a.x - ca), ya, sz * a.y), Vector3(sx * a.x, ya, sz * (a.y - ca)), Vector3(sx * b.x, yb, sz * (b.y - cb)), Vector3(sx * (b.x - cb), yb, sz * b.y), Vector3(sx, 0, sz))
		p.quad(m, Vector3(-a.x, ya, -a.y + ca), Vector3(-a.x, ya, a.y - ca), Vector3(-b.x, yb, b.y - cb), Vector3(-b.x, yb, -b.y + cb), Vector3.LEFT)
		if m == "gris_noir":
			p.quad(m, Vector3(a.x, ya, -a.y + ca), Vector3(a.x, ya, a.y - ca), Vector3(b.x, yb, b.y - cb), Vector3(b.x, yb, -b.y + cb), Vector3.RIGHT)
		else:
			for sz in [-1.0, 1.0]:
				p.quad(m, Vector3(a.x, ya, sz * Z_PORTE), Vector3(a.x, ya, sz * (a.y - ca)), Vector3(b.x, yb, sz * (b.y - cb)), Vector3(b.x, yb, sz * Z_PORTE), Vector3.RIGHT)
	# marchepied
	p.boite("acier", Vector3(0.16, 0.05, 2.0 * Z_PORTE + 0.06), Vector3(pl.x + 0.05, -2.10, 0))
	# ceinture claire en saillie : bouts, fond, retours jusqu'aux portes
	var e: float = 0.07
	var sec: Callable = func(x: float, z: float, nx: float, nz: float) -> Array:
		return [Vector3(x, -1.58, z), Vector3(x + nx * e, -1.53, z + nz * e), Vector3(x + nx * e, -1.41, z + nz * e), Vector3(x, -1.36, z)]
	var an: Array = [sec.call(ce.x, -Z_PORTE - 0.02, 1.0, 0.0), sec.call(ce.x, -ce.y + mi, 1.0, -0.4), sec.call(ce.x - mi, -ce.y, 0.4, -1.0), sec.call(-ce.x + mi, -ce.y, -0.4, -1.0),
		sec.call(-ce.x, -ce.y + mi, -1.0, -0.4), sec.call(-ce.x, ce.y - mi, -1.0, 0.4), sec.call(-ce.x + mi, ce.y, -0.4, 1.0), sec.call(ce.x - mi, ce.y, 0.4, 1.0), sec.call(ce.x, ce.y - mi, 1.0, 0.4), sec.call(ce.x, Z_PORTE + 0.02, 1.0, 0.0)]
	p.profile("cabine_blanche", an, true)
	# vitrages : bouts, fond en deux baies, angles, de part et d'autre des portes
	var y0: float = -1.38
	var y1: float = -0.12
	for sz in [-1.0, 1.0]:
		var o: Vector3 = Vector3(-ce.x + mi, y0, sz * ce.y)
		_cadre(p, o, Vector3(2.0 * (ce.x - mi), 0, 0), Vector3((ce.x - h.x), y1 - y0, sz * (h.y - ce.y)) * Vector3(0, 1, 1), [0.03, 0.03, 0.05, 0.05], 0.09, Vector3(0, 0.08, sz).normalized(), "caisse")
		# montants d'angle
		for sx in [-1.0, 1.0]:
			p.quad("caisse", Vector3(sx * (ce.x - mi), y0, sz * ce.y), Vector3(sx * ce.x, y0, sz * (ce.y - mi)), Vector3(sx * h.x, y1, sz * (h.y - mi)), Vector3(sx * (ce.x - mi), y1, sz * h.y), Vector3(sx, 0, sz))
		# petite baie à côté des portes
		var lz: float = ce.y - mi - Z_PORTE
		_cadre(p, Vector3(ce.x, y0, sz * Z_PORTE), Vector3(0, 0, sz * lz), Vector3(h.x - ce.x, y1 - y0, 0), [0.05, 0.04, 0.06, 0.06], 0.07, Vector3(1, 0.07, 0).normalized(), "caisse")
		# baie du fond
		_cadre(p, Vector3(-ce.x, y0, 0), Vector3(0, 0, sz * (ce.y - mi)), Vector3(ce.x - h.x, y1 - y0, 0), [0.04, 0.04, 0.05, 0.05], 0.09, Vector3(-1, 0.07, 0).normalized(), "caisse")
	# toit : bord orangé en saillie, dessus clair
	var bd: Array = [[-0.13, 0.0], [-0.09, 0.09], [-0.03, 0.09], [0.03, 0.02]]
	var anneau: Callable = func(y: float, s: float) -> Array:
		var x: float = h.x + s
		var z: float = h.y + s
		var c: float = 0.12
		return [Vector3(x, y, -z + c), Vector3(x, y, z - c), Vector3(x - c, y, z), Vector3(-x + c, y, z), Vector3(-x, y, z - c), Vector3(-x, y, -z + c), Vector3(-x + c, y, -z), Vector3(x - c, y, -z)]
	p.profile("caisse", bd.map(func(q: Array) -> Array: return anneau.call(q[0], q[1])))
	var t: Array = anneau.call(0.03, 0.02)
	var g: Array = anneau.call(-0.13, 0.0)
	for i in range(1, 7):
		p.tri("caisse", [t[0], t[i], t[i + 1]], [Vector3.UP, Vector3.UP, Vector3.UP])
		p.tri("cabine_blanche", [g[0], g[i], g[i + 1]], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	# commande des portes, sur le toit : mât à tête ronde sur une barre rouillée, ressort, deux tringles vers le cadre
	p.barre("rouille", Vector3(0.56, 0.075, -0.52), Vector3(0.56, 0.075, 0.52), 0.045, 0.035)
	p.boite("acier", Vector3(0.10, 0.05, 0.20), Vector3(0.56, 0.11, 0.0))
	p.barre("acier", Vector3(0.56, 0.12, 0.0), Vector3(0.56, 0.42, 0.0), 0.042, 0.042, Vector3.RIGHT)
	var tete: Array = []
	for q3 in [[0.42, 0.05], [0.435, 0.085], [0.475, 0.085], [0.49, 0.06]]:
		var an2: Array = []
		for i in range(10):
			an2.append(Vector3(0.56 + cos(TAU * i / 10.0) * float(q3[1]), q3[0], sin(TAU * i / 10.0) * float(q3[1])))
		tete.append(an2)
	p.profile("peinture_gris", tete)
	for i in range(1, 9):
		p.tri("peinture_gris", [tete[3][0], tete[3][i], tete[3][i + 1]], [Vector3.UP, Vector3.UP, Vector3.UP])
	p.barre("acier_noir", Vector3(0.60, 0.06, 0.12), Vector3(0.60, 0.06, 0.40), 0.026, 0.026)
	for sz in [-1.0, 1.0]:
		p.barre("acier", Vector3(0.53, 0.115, sz * 0.10), Vector3(0.27, 0.075, sz * 0.42), 0.014, 0.014)
	# porte-skis de part et d'autre des portes : panier bas, arceau haut
	for sz in [-1.0, 1.0]:
		p.boite("acier", Vector3(0.17, 0.03, 0.30), Vector3(0.93, -1.90, sz * 0.66))
		for q2 in [[Vector3(1.01, -1.74, sz * 0.52), Vector3(1.01, -1.74, sz * 0.80)], [Vector3(1.01, -1.90, sz * 0.52), Vector3(1.01, -1.74, sz * 0.52)], [Vector3(1.01, -1.90, sz * 0.80), Vector3(1.01, -1.74, sz * 0.80)],
				[Vector3(0.66, -1.90, sz * 0.66), Vector3(0.90, -1.90, sz * 0.66)], [Vector3(0.80, -1.0, sz * 0.54), Vector3(0.99, -1.0, sz * 0.54)], [Vector3(0.80, -1.0, sz * 0.78), Vector3(0.99, -1.0, sz * 0.78)], [Vector3(0.99, -1.0, sz * 0.54), Vector3(0.99, -1.0, sz * 0.78)]]:
			p.barre("acier", q2[0], q2[1], 0.018, 0.018, Vector3(0.1, 1, 0.13).normalized())


static func _interieur(p: Moderne.Pile) -> void:
	var d: Vector2 = demi(-2.06) - Vector2(0.02, 0.02)
	p.quad("tapis_fonce", Vector3(-d.x, Y_PL, -d.y), Vector3(d.x, Y_PL, -d.y), Vector3(d.x, Y_PL, d.y), Vector3(-d.x, Y_PL, d.y), Vector3.UP)
	for sz in [-1.0, 1.0]:
		# banquette moulée claire, d'une seule pièce : caisson, assise, dossier bas
		p.boite("cabine_blanche", Vector3(1.24, 0.40, 0.24), Vector3(0, -1.88, sz * 0.60))
		p.boite("cabine_blanche", Vector3(1.40, 0.05, 0.46), Vector3(0, -1.670, sz * 0.66))
		p.boite("cabine_blanche", Vector3(1.40, 0.42, 0.04), Vector3(0, -1.40, sz * 0.895), Basis(Vector3.RIGHT, sz * 0.06))
		# barre d'appui devant la vitre
		p.boite("cabine_blanche", Vector3(1.40, 0.055, 0.03), Vector3(0, -0.93, sz * 0.855))
	p.boite("cabine_blanche", Vector3(0.03, 0.055, 1.62), Vector3(-0.715, -0.93, 0))
	# poignée d'évacuation : étrier sous le plafond, près des portes (ouvre de l'intérieur)
	p.boite("acier", Vector3(0.09, 0.012, 0.09), Vector3(0.50, -0.140, 0.30))
	p.barre("rouille", Vector3(0.50, -0.145, 0.30), Vector3(0.50, -0.205, 0.30), 0.016, 0.016, Vector3.RIGHT)
	for q in [[Vector3(0.44, -0.205, 0.24), Vector3(0.56, -0.205, 0.24)], [Vector3(0.44, -0.205, 0.36), Vector3(0.56, -0.205, 0.36)], [Vector3(0.44, -0.205, 0.24), Vector3(0.44, -0.205, 0.36)], [Vector3(0.56, -0.205, 0.24), Vector3(0.56, -0.205, 0.36)], [Vector3(0.44, -0.205, 0.30), Vector3(0.56, -0.205, 0.30)]]:
		p.barre("acier", q[0], q[1], 0.012, 0.012)
	# ouvrant haut d'une baie du fond : traverse, deux compas, poignée (place de la baie ESTIMÉE)
	p.barre("acier", Vector3(-0.728, -0.56, 0.06), Vector3(-0.728, -0.56, 0.78), 0.022, 0.035)
	p.barre("acier_noir", Vector3(-0.70, -0.53, 0.42), Vector3(-0.68, -0.53, 0.50), 0.020, 0.028)
	for z in [0.09, 0.74]:
		p.barre("acier", Vector3(-0.715, -0.55, z), Vector3(-0.690, -0.36, z), 0.012, 0.012, Vector3.RIGHT)
	# doublage clair sous les vitres, côté fond
	p.quad("cabine_blanche", Vector3(-0.63, -2.05, -0.62), Vector3(-0.63, -2.05, 0.62), Vector3(-0.77, -1.40, 0.84), Vector3(-0.77, -1.40, -0.84), Vector3.RIGHT)


## Vantail étroit : panneau orangé qui suit le galbe, fenêtre haute à coins ronds, joint noir au milieu.
static func _vantail(p: Moderne.Pile, sz: float) -> void:
	var xb: float = 0.665
	var xm: float = demi(-1.47).x + 0.012
	var xh: float = demi(-0.14).x + 0.012
	var a: float = sz * 0.012
	var b: float = sz * (Z_PORTE + 0.005)
	for s in [1.0, -1.0]:
		var e: float = 0.0 if s > 0.0 else -0.03
		var m: String = "caisse" if s > 0.0 else "cabine_blanche"
		p.quad(m, Vector3(xb + e, -2.05, a), Vector3(xb + e, -2.05, b), Vector3(xm + e, -1.47, b), Vector3(xm + e, -1.47, a), Vector3(s, 0, 0))
		_cadre(p, Vector3(xm + e, -1.47, a), Vector3(0, 0, b - a), Vector3(xh - xm, 1.33, 0), [0.10, 0.10, 0.06, 0.10], 0.10, Vector3(s, 0.06 * s, 0).normalized(), m, s > 0.0)
	p.barre("noir_mat", Vector3(xb - 0.01, -2.05, a), Vector3(xm - 0.01, -1.47, a), 0.02, 0.045, Vector3.RIGHT)
	p.barre("noir_mat", Vector3(xm - 0.01, -1.47, a), Vector3(xh - 0.01, -0.14, a), 0.02, 0.045, Vector3.RIGHT)


static func poser(v: VehiculeRemontee, hs: float) -> void:
	var mm: Dictionary = maillages(v.famille, v.teinte)
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.10, 0)
	v.add_child(cab)
	VehiculeRemontee._piece_mi(cab, "Coque", mm["caisse"])
	for sz in [-1.0, 1.0]:
		var n: Node3D = Node3D.new()
		n.name = "Vantail%s" % ("Avant" if sz < 0 else "Arriere")
		cab.add_child(n)
		VehiculeRemontee._piece_mi(n, "Vantail", mm["porte_m" if sz < 0 else "porte_p"])
		v._portes.append([n, Vector3.ZERO, Vector3(DEBOITE, 0, sz * 0.40)])
		var sk: Node3D = Node3D.new()
		sk.name = "SkisRanges"
		sk.visible = false
		cab.add_child(sk)
		for dz in [-0.07, 0.07]:
			RemonteeKit.boite_en(sk, Vector3(0.05, 1.60, 0.07), Vector3(0.945, -1.08, sz * 0.66 + dz), "assise_bleue")
		v._skis_ranges.append(sk)
	# numéro sur le cadre du toit, aux deux bouts
	for sz in [-1.0, 1.0]:
		v._numero(cab, "%d" % v.numero, Vector3(0, 0.155, sz * 0.615), 0.0 if sz > 0 else PI, 56, 0.0014, Color(0.1, 0.1, 0.1), 0.0, "%d")


## Cadre blanc du toit et tube de suspente : droit sous les pinces, courbé vers l'axe de la caisse en bas.
static func suspente(v: VehiculeRemontee, hs: float) -> void:
	var n: Node3D = Node3D.new()
	n.name = "SuspenteModele"
	v.add_child(n)
	var y0: float = -hs - 0.10
	const M: String = "blanc_plaque"
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(0.07, 0.10, 1.20), Vector3(sx * 0.26, y0 + 0.13, 0), M)
		for sz in [-1.0, 1.0]:
			RemonteeKit.cylindre(n, 0.045, 0.045, 0.08, Transform3D(Basis.IDENTITY, Vector3(sx * 0.26, y0 + 0.05, sz * 0.48)), "noir_mat", 8)
	for z in [-0.58, 0.0, 0.58]:
		RemonteeKit.boite_en(n, Vector3(0.60, 0.13, 0.05 if z != 0.0 else 0.16), Vector3(0, y0 + 0.155, z), M)
	var pts: PackedVector3Array = PackedVector3Array([v.pivot, Vector3(X_TUBE, v.pivot.y - 0.10, 0)])
	var yb: float = y0 + 0.24
	const R: float = 0.32
	for i in range(9):
		var a: float = PI * 0.5 * i / 8.0
		pts.append(Vector3(X_TUBE - R * (1.0 - cos(a)), yb + R * (1.0 - sin(a)), 0))
	pts.append(Vector3(-0.10, yb, 0))
	RemonteeKit.tube(n, pts, 0.052, M, 12)
	v._mi_suspente = Vector3(X_TUBE + 0.05, y0 + 0.85, 0)
	v.commande.merge(CommandesGare.levier_portes(v, v, v._pivot_levier_mi(), 0.60, y0, v._commandes, v._mi_suspente))


## Deux pinces à vis sur un tube horizontal blanc. Galets et patin au gabarit de gare du moteur.
static func pince(v: VehiculeRemontee) -> void:
	var p: Node3D = Node3D.new()
	p.name = "Pince"
	p.set_meta("pince_vis", true)
	v.add_child(p)
	v.pivot = Vector3(X_TUBE, 0.02, 0)
	const M: String = "blanc_plaque"
	var lz: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	var tx: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	RemonteeKit.cylindre(p, 0.050, 0.050, 1.16, Transform3D(lz, Vector3(0.14, 0.105, 0)), M, 12)
	# du tube à la suspente, par-dessus le rail de gare
	RemonteeKit.boite_en(p, Vector3(0.26, 0.07, 0.13), Vector3(0.24, 0.075, 0), M)
	for sz in [-1.0, 1.0]:
		var z: float = sz * Z_PINCE
		# mécanisme sous capot rouillé, patin dessus ; mors fixe sur le câble
		RemonteeKit.boite_en(p, Vector3(0.12, 0.10, 0.26), Vector3(0.16, 0.19, z), "rouille")
		RemonteeKit.boite_en(p, Vector3(0.13, 0.02, 0.36), Vector3(0.17, 0.25, z), "acier_noir")
		RemonteeKit.boite_en(p, Vector3(0.05, 0.05, 0.16), Vector3(0.05, 0.045, z), "acier_noir")
		RemonteeKit.boite_en(p, Vector3(0.07, 0.016, 0.16), Vector3(0.0, 0.033, z), "acier_noir")
		for dz in [-0.15, 0.15]:
			var g: Vector3 = Vector3(0.22, 0.05, z + dz)
			RemonteeKit.cylindre(p, 0.065, 0.065, 0.045, Transform3D(tx, g), "acier", 16)
			RemonteeKit.cylindre(p, 0.050, 0.050, 0.05, Transform3D(tx, g), "rouille", 12)
			RemonteeKit.barre(p, g, Vector3(0.14, 0.08, z + dz), 0.014, "acier_noir", 6)
		# ergots inclinés à bout rond
		for q in [0.20, 0.44]:
			var a: Vector3 = Vector3(0.30, 0.07, sz * q)
			var b: Vector3 = Vector3(0.40, -0.10, sz * (q + 0.04))
			RemonteeKit.barre(p, Vector3(0.17, 0.095, sz * q), a, 0.022, M, 6)
			RemonteeKit.barre(p, a, b, 0.036, M, 10)
			RemonteeKit.cylindre(p, 0.045, 0.030, 0.05, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), b), "acier", 10)
		# mors mobile, articulé au-dessus du câble
		var m: Node3D = Node3D.new()
		m.name = "MachoireMobile"
		m.position = Vector3(-0.045, 0.045, z)
		p.add_child(m)
		RemonteeKit.boite_en(m, Vector3(0.022, 0.085, 0.16), Vector3(0.010, -0.035, 0), "acier_noir")
		RemonteeKit.boite_en(m, Vector3(0.030, 0.014, 0.16), Vector3(0.025, -0.075, 0), "acier_noir")
		v._machoires.append(m)
