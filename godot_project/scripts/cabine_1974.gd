extends RefCounted
## Télécabine de six places du milieu des années 1970 (caisse d'une petite série française, pinces à vis suisses), dessinée
## d'après photographies et coupes (28 et 30/12/2026) : bas effilé aux deux bouts et du côté opposé aux portes, face des portes
## droite, pare-chocs clair en saillie, une seule grande vitre bombée à chaque bout, banquette moulée en U, barre d'appui qui
## fait le tour, cadre blanc à deux joues en trapèze sur le toit, suspente en tube blanc courbée en bas.
## Cotes ESTIMÉES : relevées sur la photo de profil d'une caisse sœur, à 6 % près (étalon : une personne assise, 0,85 m).
##   relevé : haut 1,92 m, long 2,29 m aux pare-chocs, toit 1,87 m, large 1,62 m, vitres 1,12 à 1,19 m, câble au toit 1,84 m.
##
## Repère de la caisse comme CabineModerne : y = 0 à 0,10 m sous le bas de la suspente, plancher à −2,085, portes vers x+,
## câble le long de z. Les pinces gardent le gabarit de gare du moteur (galets sur le rail, patin sous les pneus, boules sur le
## rail du contour).

const Moderne: GDScript = preload("res://scripts/cabine_moderne.gd")
const NOM: String = "cabine_1974"
## Mêmes caisses (ACL, Weber) sur deux téléphériques pulsés, à pince fixe et chariot au lieu des pinces à vis : porte-vélos
## (Charlannes, reportage 3058), bacs à skis en aluminium et suspente bleu marine (Meije, second tronçon, reportage 15).
const VTT: String = "cabine_1974_vtt"
const MARINE: String = "cabine_1974_marine"
const Y_PL: float = -2.085
## [y, côté des portes, côté opposé, demi-longueur, rayon des coins opposés aux portes]
const PROFIL: Array = [[-2.17, 0.70, 0.50, 0.58, 0.06], [-2.14, 0.735, 0.545, 0.84, 0.09], [-1.76, 0.795, 0.735, 1.005, 0.13],
	[-1.47, 0.80, 0.82, 1.05, 0.15], [-0.33, 0.775, 0.765, 0.91, 0.15], [-0.25, 0.77, 0.76, 0.90, 0.15]]
const Y_TOIT: float = -0.25
const Y_VITRE: float = -1.47                 # bas des vitres, dessus du pare-chocs
const Y_HAUT: float = -0.335                 # haut des vitres
const Z_PORTE: float = 0.54
const BAIE: float = 0.44                     # demi-largeur de la baie opposée aux portes
const DEBOITE: float = 0.07
const MONTANT: float = 0.085                 # largeur du montant orangé entre les portes (ou la baie) et la vitre du bout
const COULISSE: float = 0.46
const X_TUBE: float = 0.36                   # tube de suspente, de l'axe du câble
const Y_PLAQUE: float = 0.24                 # haut de la plaque que prennent les chaînes des rampes, au-dessus de l'axe du câble
const EP_PLAQUE: float = 0.012
const Z_PINCE: float = 0.34                  # demi-écart des deux pinces
const BANC_Z: float = 0.74
const PAS: float = 0.44
const ORANGE: String = "caisse"
const BLANC: String = "cabine_blanche"

static var _cache: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func est(nom: String) -> bool:
	return nom in [NOM, VTT, MARINE]


static func _peinture(nom: String) -> String:
	return "bleu_marine" if nom in [MARINE, VehiculeRemontee.EVO6] else "blanc_plaque"


static func cotes() -> Dictionary:
	return {"banc_z": BANC_Z, "dy": 0.0, "ech": Vector3(0.72, 1.0, 1.24), "pas": PAS, "x0": -0.02}


## Contour à la hauteur y : [côté des portes, côté opposé, demi-longueur, rayon].
static func contour(y: float) -> PackedFloat64Array:
	var i: int = 0
	while i < PROFIL.size() - 2 and y > float(PROFIL[i + 1][0]):
		i += 1
	var u: float = clampf(inverse_lerp(float(PROFIL[i][0]), float(PROFIL[i + 1][0]), y), 0.0, 1.0)
	var o: PackedFloat64Array = PackedFloat64Array()
	for k in range(1, 5):
		o.append(lerpf(PROFIL[i][k], PROFIL[i + 1][k], u))
	return o


## Tour de la caisse à la hauteur y, d'un montant de porte à l'autre par les bouts et le côté opposé. 18 points :
## 0 montant, 1-2 petit coin, 3 début de la vitre du bout, 4-8 coin opposé, puis les mêmes en miroir.
static func _tour(y: float, e: float = 0.0) -> Array:
	var c: PackedFloat64Array = contour(y)
	var xp: float = c[0] + e
	var xn: float = c[1] + e
	var z: float = c[2] + e
	var r: float = c[3] + e
	var d: Array = [Vector3(xp, y, Z_PORTE), Vector3(xp, y, z - 0.10), Vector3(xp - 0.03, y, z - 0.03), Vector3(xp - 0.10, y, z)]
	for k in range(5):
		var a: float = PI * 0.125 * k
		d.append(Vector3(-xn + r - sin(a) * r, y, z - r + cos(a) * r))
	var o: Array = d.duplicate()
	for k in range(8, -1, -1):
		o.append((d[k] as Vector3) * Vector3(1, 1, -1))
	return o


static func _matiere(m: String, fam: String, teinte: String) -> Material:
	match m:
		"caisse":
			return VehiculeRemontee._mat_cabine("caisse", fam, teinte)
		"vitre":
			return VehiculeRemontee._mat_cabine("vitre", "cabine_ancienne", teinte)
		"cabine_blanche":
			return RemonteeKit.mat("blanc_use")
		"acier":                               # (tringles, tôle de frottement : terni, sans reflet du ciel)
			return RemonteeKit.mat("alu_use")
	return Moderne.matiere(m, fam, teinte)


static func maillages(fam: String, teinte: String, nom: String = NOM) -> Dictionary:
	var c: String = nom + "|" + fam + "|" + teinte
	_verrou.lock()
	var deja: Dictionary = _cache.get(c, {})
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var mats: Callable = func(m: String) -> Material: return _matiere(m, fam, teinte)
	var p: Moderne.Pile = Moderne.Pile.new()
	_coque(p, nom)
	_interieur(p)
	_toit(p)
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


## Bande entre deux tours de la caisse, points i0 à i1.
static func _bande(p: Moderne.Pile, m: String, a: Array, b: Array, i0: int, i1: int, sens: float = 1.0) -> void:
	p.nappe(m, [a.slice(i0, i1 + 1), b.slice(i0, i1 + 1)], Vector3(0, ((a[0] as Vector3).y + (b[0] as Vector3).y) * 0.5, 0), sens)


static func _couvercle(p: Moderne.Pile, m: String, t: Array, n: Vector3) -> void:
	for i in range(1, t.size() - 1):
		p.tri(m, [t[0], t[i], t[i + 1]], [n, n, n])


## Tracé de la vitre d'un bout à la hauteur y : du montant des portes à celui de la baie opposée, par les deux coins.
static func _ligne_vitre(y: float, e: float, sz: float) -> Array:
	var c: PackedFloat64Array = contour(y)
	var o: Array = [Vector3(c[0] + e, y, Z_PORTE + MONTANT)]
	o.append_array(_tour(y, e).slice(1, 9))
	o.append(Vector3(-c[1] - e, y, BAIE + MONTANT))
	return o.map(func(v: Vector3) -> Vector3: return v * Vector3(1, 1, sz))


static func _coque(p: Moderne.Pile, nom: String = NOM) -> void:
	# dessous et bas effilé
	var t0: Array = _tour(-2.17)
	var t1: Array = _tour(-2.14)
	var t2: Array = _tour(-1.76)
	var t3: Array = _tour(Y_VITRE)
	# (Charlannes et la Meije : dessous de la couleur de la caisse, sans tôle de frottement, sangles seules — photos)
	var fond: String = "acier" if nom == NOM else ORANGE
	_couvercle(p, fond, t0, Vector3.DOWN)
	_bande(p, fond, t0, t1, 0, 17)
	for q in [[t1, t2], [t2, t3]]:
		_bande(p, ORANGE, q[0], q[1], 0, 17)
		_bande(p, BLANC, (q[0] as Array).map(func(v: Vector3) -> Vector3: return v * Vector3(0.975, 1, 0.98)),
			(q[1] as Array).map(func(v: Vector3) -> Vector3: return v * Vector3(0.975, 1, 0.98)), 0, 17, -1.0)
	p.quad("acier", Vector3(0.70, -2.17, -Z_PORTE), Vector3(0.70, -2.17, Z_PORTE), Vector3(0.735, -2.14, Z_PORTE), Vector3(0.735, -2.14, -Z_PORTE), Vector3.RIGHT)
	p.boite("acier", Vector3(0.10, 0.055, 2.0 * Z_PORTE), Vector3(0.69, -2.1125, 0))            # seuil
	for sz in [-1.0, 1.0]:
		# tôle de frottement qui remonte sur le bas des bouts (photos)
		var ya: float = -2.14
		var yb: float = -1.93
		var za: float = contour(ya)[2] + 0.004
		var zb: float = contour(yb)[2] + 0.004
		if nom == NOM:
			p.quad("acier", Vector3(-0.40, ya, sz * za), Vector3(0.62, ya, sz * za), Vector3(0.62, yb, sz * zb), Vector3(-0.40, yb, sz * zb), Vector3(0, -0.4, sz))
		# sangles grises, du dessous au côté opposé
		var l: Array = [Vector3(0.70, -2.1715, 0), Vector3(-0.50, -2.1715, 0)]
		for y in [-2.14, -1.95, -1.76, -1.48]:
			l.append(Vector3(-contour(y)[1] - 0.005, y, 0))
		for i in range(l.size() - 1):
			var o: Vector3 = Vector3(0, 0, 0.025)
			var m: Vector3 = Vector3(0, 0, sz * 0.535)
			p.quad("peinture_gris", l[i] + m - o, l[i] + m + o, l[i + 1] + m + o, l[i + 1] + m - o, Vector3.DOWN if i == 0 else Vector3(-1, -0.3, 0))
	if nom == MARINE:
		_bacs(p)
	else:
		_pare_chocs(p)
	if nom == VTT:
		_porte_velos(p)
	# vitre bombée des bouts : d'une seule pièce, elle tourne les deux coins jusqu'au montant des portes et à celui de la baie
	# opposée, sans montant d'angle (photos) ; joint noir tout autour, coins arrondis côté montants
	var ym: float = (Y_VITRE + Y_HAUT) * 0.5
	for sz in [-1.0, 1.0]:
		var bas: Array = _ligne_vitre(Y_VITRE, 0.0, sz)
		var haut: Array = _ligne_vitre(Y_HAUT, 0.0, sz)
		p.nappe("vitre", [bas, _ligne_vitre(ym, 0.008, sz), haut], Vector3(0, -0.9, 0))
		for q in [[Y_VITRE, Y_VITRE + 0.03], [Y_HAUT - 0.03, Y_HAUT]]:
			p.nappe("noir_mat", [_ligne_vitre(q[0], 0.006, sz), _ligne_vitre(q[1], 0.006, sz)], Vector3(0, -0.9, 0))
		for i in [0, bas.size() - 1]:
			var cote: float = 1.0 if i == 0 else -1.0
			var n: Vector3 = Vector3(cote, 0.02, 0)
			var pied: Vector3 = bas[i]
			var tete: Vector3 = haut[i]
			var u: Vector3 = (tete - pied).normalized()
			var w: Vector3 = Vector3(0, 0, sz)
			for q in [[ORANGE, 0.004, 1.0], [BLANC, -0.028, -1.0]]:
				var d: Vector3 = Vector3(cote * float(q[1]), 0, 0)
				p.quad(q[0], pied + d, pied - w * MONTANT + d, tete - w * MONTANT + d, tete + d, n * float(q[2]))
				# coins arrondis : l'angle est orangé, l'arc est à la vitre
				for k in [[pied, 1.0], [tete, -1.0]]:
					var o: Vector3 = (k[0] as Vector3) + d
					var v: Vector3 = u * float(k[1])
					for j in range(5):
						var a0: float = PI * 0.5 * j / 5.0
						var a1: float = PI * 0.5 * (j + 1) / 5.0
						var c: Vector3 = o + (w + v) * 0.10
						p.tri(q[0], [o, c - (w * cos(a0) + v * sin(a0)) * 0.10, c - (w * cos(a1) + v * sin(a1)) * 0.10], [n * float(q[2]), n * float(q[2]), n * float(q[2])])
			p.barre("noir_mat", pied + u * 0.10 + Vector3(cote * 0.004, 0, sz * 0.008), tete - u * 0.10 + Vector3(cote * 0.004, 0, sz * 0.008), 0.008, 0.016, w)
			for k in [[pied, 1.0], [tete, -1.0]]:
				var c2: Vector3 = (k[0] as Vector3) + (w + u * float(k[1])) * 0.10 + Vector3(cote * 0.004, 0, 0)
				for j in range(5):
					var b0: float = PI * 0.5 * j / 5.0
					var b1: float = PI * 0.5 * (j + 1) / 5.0
					p.barre("noir_mat", c2 - (w * cos(b0) + u * float(k[1]) * sin(b0)) * 0.092, c2 - (w * cos(b1) + u * float(k[1]) * sin(b1)) * 0.092, 0.008, 0.016, w)
	# baie du côté opposé aux portes
	var c0: PackedFloat64Array = contour(Y_VITRE)
	var c1: PackedFloat64Array = contour(Y_HAUT)
	for q in [[ORANGE, 0.0, 1.0], [BLANC, -0.028, -1.0]]:
		var e: float = q[1]
		var s: float = q[2]
		_cadre(p, Vector3(-c0[1] - e, Y_VITRE, -BAIE), Vector3(0, 0, 2.0 * BAIE), Vector3(c0[1] - c1[1], Y_HAUT - Y_VITRE, 0), [0.035, 0.035, 0.05, 0.05], 0.09, Vector3(-s, 0.05 * s, 0).normalized(), q[0], s > 0.0)
	# linteau et montants de la baie des portes
	p.boite(ORANGE, Vector3(0.05, 0.06, 2.0 * Z_PORTE), Vector3(0.755, -0.335, 0))
	for sz in [-1.0, 1.0]:
		p.barre(BLANC, Vector3(0.745, -2.09, sz * (Z_PORTE + 0.02)), Vector3(0.750, -0.36, sz * (Z_PORTE + 0.02)), 0.04, 0.05, Vector3.RIGHT)


## Meije : pas de pare-chocs ; un bac à skis en aluminium de chaque côté de la porte, sur deux équerres (photos).
static func _bacs(p: Moderne.Pile) -> void:
	for sz in [-1.0, 1.0]:
		var z: float = sz * 0.82
		for q in [[0.905, 0.0, 0.008, 0.40], [1.045, 0.0, 0.008, 0.40], [0.975, -0.196, 0.148, 0.008], [0.975, 0.196, 0.148, 0.008], [0.975, 0.0, 0.148, 0.008]]:
			p.boite("alu_use", Vector3(q[2], 0.52, q[3]), Vector3(q[0], -1.74, z + float(q[1])))
		p.boite("alu_use", Vector3(0.148, 0.008, 0.40), Vector3(0.975, -1.998, z))
		p.barre("alu_use", Vector3(0.60, -1.60, sz * 1.045), Vector3(0.95, -1.66, sz * 1.025), 0.012, 0.09, Vector3(0, 0, sz))


## Charlannes : une potence jaune de chaque côté de la porte, crochet au-dessus du toit, gouttière de roue en bas ; une barre
## les relie par-dessus le toit (photos). Cotes ESTIMÉES.
static func _porte_velos(p: Moderne.Pile) -> void:
	for sz in [-1.0, 1.0]:
		var z: float = sz * 0.80
		p.barre(ORANGE, Vector3(1.05, -1.66, z), Vector3(0.90, 0.10, z), 0.035, 0.035, Vector3.RIGHT)
		p.barre(ORANGE, Vector3(0.90, 0.02, z), Vector3(1.10, 0.02, z), 0.025, 0.025)
		p.barre(ORANGE, Vector3(1.10, 0.02, z), Vector3(1.10, 0.09, z), 0.025, 0.025, Vector3.RIGHT)
		p.barre(ORANGE, Vector3(0.90, -0.12, z), Vector3(-0.50, -0.12, z), 0.025, 0.025)
		for dx in [-0.035, 0.035]:
			p.barre(ORANGE, Vector3(1.08 + dx, -1.42, z), Vector3(1.10 + dx, -1.90, z), 0.008, 0.10, Vector3.RIGHT)


## Pare-chocs clair des deux bouts : il tourne sur le coin opposé, s'avance côté portes en deux caissons où l'on pose les
## skis ; trois logements de vis au bout ; bras et pied des porte-skis.
static func _pare_chocs(p: Moderne.Pile) -> void:
	for sz in [-1.0, 1.0]:
		var c: PackedFloat64Array = contour(-1.6)
		var z: float = c[2]
		var de: Array = [Vector2(1.02, 0.62), Vector2(1.02, z - 0.06), Vector2(0.90, z + 0.07), Vector2(-c[1] + 0.12, z + 0.07), Vector2(-c[1] - 0.02, z + 0.02), Vector2(-c[1] - 0.05, z - 0.13)]
		var dd: Array = [Vector2(0.78, 0.62), Vector2(0.78, z - 0.10), Vector2(0.70, z - 0.03), Vector2(-c[1] + 0.12, z - 0.03), Vector2(-c[1] + 0.05, z - 0.06), Vector2(-c[1] + 0.01, z - 0.13)]
		var an: Array = []
		for i in range(de.size()):
			var a: Vector2 = de[i]
			var b: Vector2 = dd[i]
			var f: Vector2 = a.lerp(b, 0.10)
			an.append([Vector3(b.x, -1.755, sz * b.y), Vector3(f.x, -1.75, sz * f.y), Vector3(a.x, -1.725, sz * a.y), Vector3(a.x, -1.505, sz * a.y), Vector3(f.x, -1.48, sz * f.y), Vector3(b.x, -1.475, sz * b.y)])
		p.profile("blanc_use", an, true)
		for x in [-0.46, 0.02, 0.50]:
			p.boite("gris_noir", Vector3(0.075, 0.055, 0.006), Vector3(x, -1.615, sz * (z + 0.0705)))
			p.boite("acier", Vector3(0.024, 0.024, 0.012), Vector3(x + 0.008, -1.615, sz * (z + 0.072)))
		# fente des skis, bras et pied (photos)
		p.boite("noir_mat", Vector3(0.13, 0.006, 0.26), Vector3(0.925, -1.477, sz * 0.80))
		p.barre("blanc_use", Vector3(0.97, -1.74, sz * 0.88), Vector3(0.93, -2.02, sz * 0.86), 0.05, 0.13, Vector3.RIGHT)
		p.barre("blanc_use", Vector3(0.74, -2.045, sz * 0.80), Vector3(1.01, -2.045, sz * 0.80), 0.18, 0.025)


## Toit orangé à bord arrondi ; commande des portes : mât à tête ronde du côté opposé, barre rouillée, tringles, ressort.
static func _toit(p: Moderne.Pile) -> void:
	var an: Array = []
	for q in [[-0.345, 0.0], [-0.340, 0.022], [-0.285, 0.024], [-0.262, 0.012], [-0.250, -0.018]]:
		var t: Array = _tour(minf(q[0], -0.25), q[1]).map(func(v: Vector3) -> Vector3: return Vector3(v.x, q[0], v.z))
		t.append(t[0])
		an.append(t)
	p.nappe(ORANGE, an, Vector3(0, -0.30, 0))
	_couvercle(p, ORANGE, an[-1], Vector3.UP)
	_couvercle(p, BLANC, an[0], Vector3.DOWN)
	p.barre("rouille", Vector3(-0.60, -0.205, -0.42), Vector3(-0.60, -0.205, 0.42), 0.045, 0.035)
	p.boite("acier", Vector3(0.10, 0.05, 0.20), Vector3(-0.60, -0.175, 0.0))
	_rond(p, "acier", Vector3(-0.60, -0.17, 0), Vector3.UP, [[0.0, 0.021], [0.27, 0.021]], 8)
	_rond(p, "peinture_gris", Vector3(-0.60, 0.10, 0), Vector3.UP, [[0.0, 0.055], [0.012, 0.070], [0.050, 0.070], [0.062, 0.050]], 12)
	p.barre("acier_noir", Vector3(-0.64, -0.215, 0.12), Vector3(-0.64, -0.215, 0.38), 0.026, 0.026)
	for sz in [-1.0, 1.0]:
		p.barre("acier", Vector3(-0.57, -0.165, sz * 0.10), Vector3(0.52, -0.205, sz * 0.30), 0.014, 0.014)


## Pièce ronde : profil [[distance le long de l'axe, rayon], …] tourné autour de l'axe `d` passant par `o`, bouts bouchés.
static func _rond(p: Moderne.Pile, m: String, o: Vector3, d: Vector3, prof: Array, seg: int = 12) -> void:
	d = d.normalized()
	var u: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = d.cross(u)
	for i in range(prof.size() - 1):
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		var pe: Vector2 = Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).normalized()
		for k in range(seg):
			var q: Array = []
			for j in [k, k + 1]:
				var r: Vector3 = u * cos(TAU * j / seg) + v * sin(TAU * j / seg)
				q.append([o + d * float(a[0]) + r * float(a[1]), o + d * float(b[0]) + r * float(b[1]), (r * pe.x - d * pe.y).normalized()])
			if float(a[1]) > 1e-4:
				p.tri(m, [q[0][0], q[1][0], q[1][1]], [q[0][2], q[1][2], q[1][2]])
			if float(b[1]) > 1e-4:
				p.tri(m, [q[0][0], q[1][1], q[0][1]], [q[0][2], q[1][2], q[0][2]])
	for e in [[prof[0], -d], [prof[-1], d]]:
		if float(e[0][1]) < 1e-4:
			continue
		var c: Vector3 = o + d * float(e[0][0])
		for k in range(seg):
			p.tri(m, [c, c + (u * cos(TAU * k / seg) + v * sin(TAU * k / seg)) * float(e[0][1]), c + (u * cos(TAU * (k + 1) / seg) + v * sin(TAU * (k + 1) / seg)) * float(e[0][1])], [e[1], e[1], e[1]])


## Tour intérieur en U, à `d` m des parois mesurées à la hauteur yr, posé à la hauteur y ; coins ronds.
static func _u(yr: float, d: float, y: float) -> Array:
	var c: PackedFloat64Array = contour(yr)
	var x1: float = c[0] - 0.035
	var xn: float = c[1] - d
	var z: float = c[2] - d
	var r: float = 0.13 + d * 0.35
	var o: Array = [Vector3(x1, y, z)]
	for k in range(7):
		var a: float = PI * k / 12.0
		o.append(Vector3(-xn + r - sin(a) * r, y, z - r + cos(a) * r))
	for k in range(6, -1, -1):
		o.append((o[k + 1] as Vector3) * Vector3(1, 1, -1))
	o.append(Vector3(x1, y, -z))
	return o


static func _interieur(p: Moderne.Pile) -> void:
	_couvercle(p, "cuir_courroie", _u(-1.76, 0.40, Y_PL + 0.004), Vector3.UP)
	p.quad("cuir_courroie", Vector3(0.69, Y_PL + 0.003, -0.62), Vector3(0.69, Y_PL + 0.003, 0.62), Vector3(-0.30, Y_PL + 0.003, 0.62), Vector3(-0.30, Y_PL + 0.003, -0.62), Vector3.UP)
	# banquette moulée d'une pièce sur trois côtés : dossier bas, assise à quatre rainures, devant incliné (photos)
	var prof: Array = [[0.012, Y_VITRE + 0.005], [0.030, -1.55], [0.060, -1.612], [0.110, -1.632]]
	for k in range(4):
		var d: float = 0.19 + 0.055 * k
		prof.append_array([[d, -1.636], [d + 0.008, -1.643], [d + 0.016, -1.636]])
	prof.append_array([[0.400, -1.638], [0.428, -1.655], [0.440, -1.700], [0.415, -2.02], [0.385, Y_PL + 0.004]])
	var g: Array = prof.map(func(q: Array) -> Array: return _u(maxf(q[1], -1.76), q[0], q[1]))
	p.nappe(BLANC, g, Vector3(0.1, -1.0, 0), -1.0)
	for i in [0, -1]:
		# bouts de la banquette, contre les montants des portes
		var pied: Vector3 = Vector3((g[0][i] as Vector3).x, Y_PL, (g[0][i] as Vector3).z)
		for k in range(g.size() - 1):
			p.tri(BLANC, [pied, g[k][i], g[k + 1][i]], [Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT])
	# barre d'appui large et plate, sur trois côtés (photos : son dessus à 0,66 m sous le haut des vitres)
	for q in [[0.075, 0.075, -1.0], [0.115, 0.115, 1.0]]:
		p.nappe(BLANC, [_u(-1.06, q[0], -1.135), _u(-1.06, q[1], -0.99)], Vector3(0, -1.06, 0), -float(q[2]))
	for y in [-1.135, -0.99]:
		p.nappe(BLANC, [_u(-1.06, 0.075, y), _u(-1.06, 0.115, y)], Vector3(0, -1.06, 0), 1.0)
	for sz in [-1.0, 1.0]:
		p.boite(BLANC, Vector3(0.045, 0.145, 0.05), Vector3(contour(-1.06)[0] - 0.05, -1.0625, sz * (contour(-1.06)[2] - 0.095)))
	# colonne du milieu
	_rond(p, "acier", Vector3(0, Y_PL, 0), Vector3.UP, [[0.0, 0.032], [0.02, 0.030], [0.022, 0.016], [1.745, 0.016]], 10)
	# poignée d'évacuation : étrier sous le plafond, près des portes (ouvre de l'intérieur)
	p.boite("acier", Vector3(0.09, 0.012, 0.09), Vector3(0.55, -0.352, 0.30))
	p.barre("rouille", Vector3(0.55, -0.355, 0.30), Vector3(0.55, -0.415, 0.30), 0.016, 0.016, Vector3.RIGHT)
	for q in [[Vector3(0.49, -0.415, 0.24), Vector3(0.61, -0.415, 0.24)], [Vector3(0.49, -0.415, 0.36), Vector3(0.61, -0.415, 0.36)], [Vector3(0.49, -0.415, 0.24), Vector3(0.49, -0.415, 0.36)], [Vector3(0.61, -0.415, 0.24), Vector3(0.61, -0.415, 0.36)], [Vector3(0.49, -0.415, 0.30), Vector3(0.61, -0.415, 0.30)]]:
		p.barre("acier", q[0], q[1], 0.012, 0.012)
	# ouvrant haut de la baie du milieu, côté opposé aux portes : traverse, deux compas, poignée (photos)
	p.barre("acier", Vector3(-0.770, -0.74, -0.40), Vector3(-0.770, -0.74, 0.40), 0.022, 0.035)
	p.barre("acier_noir", Vector3(-0.745, -0.71, -0.04), Vector3(-0.725, -0.71, 0.04), 0.020, 0.028)
	for z in [-0.36, 0.36]:
		p.barre("acier", Vector3(-0.755, -0.73, z), Vector3(-0.735, -0.50, z), 0.012, 0.012, Vector3.RIGHT)


## Vantail : tôle droite, fenêtre haute à coins ronds, plaque claire, gros joint noir au milieu.
static func _vantail(p: Moderne.Pile, sz: float) -> void:
	var xb: float = 0.752
	var xm: float = contour(Y_VITRE)[0] + 0.012
	var xh: float = contour(-0.36)[0] + 0.012
	var a: float = sz * 0.012
	var b: float = sz * (Z_PORTE + 0.005)
	for s in [1.0, -1.0]:
		var e: float = 0.0 if s > 0.0 else -0.03
		var m: String = ORANGE if s > 0.0 else BLANC
		p.quad(m, Vector3(xb + e, -2.08, a), Vector3(xb + e, -2.08, b), Vector3(xm + e, Y_VITRE, b), Vector3(xm + e, Y_VITRE, a), Vector3(s, 0, 0))
		_cadre(p, Vector3(xm + e, Y_VITRE, a), Vector3(0, 0, b - a), Vector3(xh - xm, 1.11, 0), [0.10, 0.085, 0.04, 0.06], 0.10, Vector3(s, 0.02 * s, 0).normalized(), m, s > 0.0)
	p.boite("blanc_plaque", Vector3(0.006, 0.075, 0.15), Vector3(xm + 0.003, -1.575, sz * 0.27))
	p.barre("noir_mat", Vector3(xb - 0.01, -2.08, sz * 0.026), Vector3(xm - 0.01, Y_VITRE, sz * 0.026), 0.05, 0.05, Vector3.RIGHT)
	p.barre("noir_mat", Vector3(xm - 0.01, Y_VITRE, sz * 0.026), Vector3(xh - 0.01, -0.36, sz * 0.026), 0.05, 0.05, Vector3.RIGHT)


static func poser(v: VehiculeRemontee, hs: float) -> void:
	var mm: Dictionary = maillages(v.famille, v.teinte, v.modele_cabine)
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
		v._portes.append([n, Vector3.ZERO, Vector3(DEBOITE, 0, sz * COULISSE)])
		var sk: Node3D = Node3D.new()
		sk.name = "SkisRanges"
		sk.visible = false
		cab.add_child(sk)
		for dz in [-0.07, 0.07]:
			RemonteeKit.boite_en(sk, Vector3(0.05, 1.60, 0.07), Vector3(0.925, -1.23, sz * 0.80 + dz), "assise_bleue")
		v._skis_ranges.append(sk)
	# numéro sur les joues du cadre du toit, aux deux bouts
	for sz in [-1.0, 1.0]:
		v._numero(cab, "%d" % v.numero, Vector3(0, -0.035, sz * 0.368), 0.0 if sz > 0 else PI, 56, 0.0014, Color(0.1, 0.1, 0.1) if v.modele_cabine != VTT else Color(0.72, 0.08, 0.10), 0.0, "%d")
		if v.modele_cabine == VTT:
			# (nom de la ville peint en vert sur le biais, sous le pare-chocs, aux deux bouts : photos du reportage)
			v._numero(cab, "LA BOURBOULE", Vector3(0.02, -1.875, sz * 0.963), 0.0 if sz > 0 else PI, 92, 0.0014, Color(0.05, 0.27, 0.13), 0.41)


static var _pieces: Dictionary = {}           # nom → maillage du cadre, de la pince (et sa version de la cabine d'essai)


static func _piece(nom: String, faire: Callable) -> ArrayMesh:
	_verrou.lock()
	var deja: ArrayMesh = _pieces.get(nom)
	_verrou.unlock()
	if deja != null:
		return deja
	var p: Moderne.Pile = Moderne.Pile.new()
	faire.call(p)
	var neuf: ArrayMesh = p.maillage(func(m: String) -> Material: return RemonteeKit.mat(m))
	_verrou.lock()
	if not _pieces.has(nom):
		_pieces[nom] = neuf
	neuf = _pieces[nom]
	_verrou.unlock()
	return neuf


## Cadre blanc du toit (deux longerons, deux joues en trapèze qui portent le numéro, quatre silentblocs) et tube de suspente :
## droit sous les pinces, courbé vers l'axe de la caisse en bas, une oreille à mi-hauteur. Repère de la caisse.
static func _cadre_toit(p: Moderne.Pile, M: String = "blanc_plaque") -> void:
	for x in [-0.40, 0.26]:
		p.boite(M, Vector3(0.07, 0.09, 0.98), Vector3(x, -0.155, 0))
		for z in [-0.42, 0.42]:
			_rond(p, "noir_mat", Vector3(x, -0.255, z), Vector3.UP, [[0.0, 0.040], [0.055, 0.040]], 8)
	for z in [-0.36, 0.36]:
		var f: Array = []
		for e in [-0.006, 0.006]:
			f.append([Vector2(-0.44, -0.20), Vector2(0.30, -0.20), Vector2(0.30, -0.115), Vector2(0.13, -0.10), Vector2(0.065, 0.015), Vector2(-0.065, 0.015), Vector2(-0.24, -0.10), Vector2(-0.44, -0.115)].map(
				func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, z + e)))
		p.profile(M, f, true)
	p.boite(M, Vector3(0.62, 0.012, 0.72), Vector3(-0.07, -0.195, 0))


static func suspente(v: VehiculeRemontee, hs: float) -> void:
	var n: Node3D = Node3D.new()
	n.name = "SuspenteModele"
	v.add_child(n)
	var y0: float = -hs - 0.10
	var M: String = _peinture(v.modele_cabine)
	var c: MeshInstance3D = MeshInstance3D.new()
	c.mesh = _piece("cadre_" + M, _cadre_toit.bind(M))
	c.position.y = y0
	n.add_child(c)
	RemonteeKit.tube(n, trace_suspente(hs, v.pivot.y), 0.054, M, 12)
	# oreille de levage, à mi-hauteur, côté dehors (photos)
	RemonteeKit.boite_en(n, Vector3(0.085, 0.10, 0.014), Vector3(X_TUBE + 0.075, -0.92, 0), M)
	RemonteeKit.cylindre(n, 0.017, 0.017, 0.018, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(X_TUBE + 0.095, -0.925, 0)), "acier_noir", 8)
	v._mi_suspente = Vector3(X_TUBE + 0.05, y0 + 0.62, 0)
	v.commande.merge(CommandesGare.levier_portes(v, v, v._pivot_levier_mi(), 0.60, y0 + Y_TOIT, v._commandes, v._mi_suspente))


## Cadre du toit, suspente et pinces d'une cabine posée là sans être un véhicule (cabine d'essai de l'atelier) : axe de la
## pince à l'origine de `c`.
static func accrocher(c: Node3D, hs: float, rouge: bool = false) -> void:
	for q in [["cadre_blanc_plaque", _cadre_toit, Vector3(0, -hs - 0.10, 0)], ["pince_rouge" if rouge else "pince", _pince_fixe.bind(rouge), Vector3.ZERO],
			["MachoireMobile", _mors, Vector3(0, 0, -Z_PINCE)], ["MachoireMobile", _mors, Vector3(0, 0, Z_PINCE)],
			["RoueDentee", _roue, Vector3(X_PIGNON, Y_AXE, -Z_PINCE)], ["RoueDentee", _roue, Vector3(X_PIGNON, Y_AXE, Z_PINCE)]]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _piece(q[0], q[1])
		mi.position = q[2]
		c.add_child(mi)
	RemonteeKit.tube(c, trace_suspente(hs, 0.02), 0.054, "blanc_plaque", 12)


static func trace_suspente(hs: float, y_haut: float) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array([Vector3(X_TUBE, y_haut + 0.10, 0), Vector3(X_TUBE, y_haut - 0.10, 0)])
	var yb: float = -hs - 0.10 - 0.125
	const R: float = 0.36
	for i in range(9):
		var a: float = PI * 0.5 * i / 8.0
		pts.append(Vector3(X_TUBE - R * (1.0 - cos(a)), yb + R * (1.0 - sin(a)), 0))
	pts.append(Vector3(-0.38, yb, 0))
	return pts


# --- pinces à vis ----------------------------------------------------------------------------------------------------
#
# Deux pinces, reliées par un tube. Chacune : un mors fixe, longue coquille qui coiffe le câble ; un mors mobile, au milieu,
# poussé contre le câble ; une vis dans son axe, tournée par une roue dentée ; dans le barillet, des rondelles élastiques que la
# vis comprime et qui gardent l'effort. En gare, une crémaillère à barreaux fait tourner la roue : dessus à l'arrivée, elle
# desserre ; dessous au départ, elle serre (textes et coupes d'un constructeur suisse). Entre les deux, rien ne force : la
# pince reste ouverte toute la gare. Cotes de la roue, des galets et du corps lues sur les coupes d'un modèle voisin ; le rail
# du jeu passe 15 mm sous le câble au lieu de 83 mm (gabarit de gare inchangé).
const X_PIGNON: float = 0.32                  # milieu de la denture, sous les crémaillères
const Y_AXE: float = 0.075                    # axe de la vis, de la roue et du barillet
const R_PIGNON: float = 0.075                 # rayon où passent les barreaux
const DENTS: int = 12
const U0: float = 0.4                         # crémaillère, comptée du nez de la gare (GareTapis._cremailleres)
const U1: float = 1.4
const TOURS: float = (U1 - U0) / (TAU * R_PIGNON)     # 1,9 tour par mètre de crémaillère
const COURSE_MORS: float = 0.012              # m, recul du mors mobile — ESTIMÉ
const R_MORS: float = 0.0225                  # câble de 44 mm


## Tour de la roue (rad) et ouverture (0 à 1) d'une pince à `u` m du nez ; `depart` : côté du lanceur, où la remise à zéro
## desserre à fond avant que le doigt redonne un huitième de tour.
static func vis(u: float, depart: bool) -> Vector2:
	var f: float = clampf((u - U0) / (U1 - U0), 0.0, 1.0)
	var a: float = f * TOURS * TAU
	if depart:
		a += TAU / 8.0 * (clampf((u - 17.0) / 0.12, 0.0, 1.0) - clampf((u - 18.2) / 0.24, 0.0, 1.0))
	return Vector2(a, f)


## Consigne d'une cabine en gare, à x m de l'entrée d'une zone de longueur l : distance au nez en demi-mètres, positive à
## l'arrivée, négative au départ. 0 : en ligne, serrée ; 1 : ouverte.
static func consigne(x: float, l: float) -> float:
	return minf(x * 0.5, 1.0) if x < l * 0.5 else -(l - x) * 0.5


## Pièces mobiles des deux pinces : la pince de tête passe la crémaillère avant l'autre.
static func animer(pieces: Array, t: float) -> void:
	for m in pieces:
		var n: Node3D = m
		var z: float = n.get_meta("z", 0.0)
		var u: float = absf(t) * 2.0
		var d: bool = t < 0.0
		var e: Vector2 = vis(u + (z if d else -z) if u > 0.0 and u < 1.999 or d else (0.0 if u <= 0.0 else 9.0), d)
		if n.has_meta("roue"):
			n.rotation.x = -e.x
		else:
			n.position.x = COURSE_MORS * e.y


static func _corps_pince(p: Moderne.Pile, z: float, rouge: bool) -> void:
	const F: String = "alu_use"
	const R: String = "rouille_vive"
	var barillet: String = "rouge_val" if rouge else "blanc_use"
	# mors fixe : grande coquille rouillée, bombée, d'un galet à l'autre ; elle coiffe le câble et descend devant lui ; bouts
	# rognés, lumière du mors (trou allongé) au milieu de sa face (photo)
	var prof: Array = [[40.0, 0.0], [70.0, 0.0], [100.0, 0.0], [130.0, 0.0], [160.0, 0.0], [180.0, 0.0], [180.0, 0.016], [180.0, 0.036]]
	var zs: Array = [-0.128, -0.100, -0.036, 0.036, 0.100, 0.128]
	var g: Array = []
	for e in [R_MORS + 0.0008, R_MORS + 0.0095]:
		var ls: Array = []
		for zz in zs:
			var l: Array = []
			var bord: bool = absf(zz) > 0.11
			for q in prof:
				var a: float = deg_to_rad(float(q[0]))
				# (dos bombé d'un bout à l'autre : les contre-galets y montent en douceur — pylone_remontee.surepaisseur)
				var dos: float = 0.020 * (1.0 - pow(float(zz) / 0.128, 2.0)) * maxf(sin(a), 0.0) if e > 0.025 else 0.0
				l.append(Vector3(cos(a) * e, sin(a) * e + dos - float(q[1]) * (0.35 if bord else 1.0), z + float(zz)))
			ls.append(l)
		g.append(ls)
	for i in zs.size() - 1:
		for k in prof.size() - 1:
			if i == 2 and k == 5:
				continue                         # (la lumière)
			var m: Vector3 = ((g[1][i][k] as Vector3) + (g[1][i + 1][k + 1] as Vector3)) * 0.5 - Vector3(0, 0, z)
			var n: Vector3 = Vector3(m.x, m.y if k < 5 else 0.0, 0)
			p.quad(R, g[1][i][k], g[1][i][k + 1], g[1][i + 1][k + 1], g[1][i + 1][k], n)
			p.quad("acier", g[0][i][k], g[0][i][k + 1], g[0][i + 1][k + 1], g[0][i + 1][k], -n)
	for k in prof.size() - 1:
		for i in [0, zs.size() - 1]:
			p.quad(R, g[0][i][k], g[0][i][k + 1], g[1][i][k + 1], g[1][i][k], Vector3(0, 0, -1.0 if i == 0 else 1.0))
	for i in zs.size() - 1:
		p.quad(R, g[0][i][-1], g[1][i][-1], g[1][i + 1][-1], g[0][i + 1][-1], Vector3.DOWN)
		p.quad(R, g[0][i][0], g[1][i][0], g[1][i + 1][0], g[0][i + 1][0], Vector3.RIGHT)
	# col : deux joues de part et d'autre du mors mobile, du câble au corps
	for sz in [-1.0, 1.0]:
		p.profile("fonte_noire", [[Vector3(0.018, 0.014, z + sz * 0.062), Vector3(0.018, 0.031, z + sz * 0.062), Vector3(0.018, 0.031, z + sz * 0.090), Vector3(0.018, 0.014, z + sz * 0.090)],
			[Vector3(0.085, 0.012, z + sz * 0.050), Vector3(0.085, 0.040, z + sz * 0.050), Vector3(0.085, 0.040, z + sz * 0.082), Vector3(0.085, 0.012, z + sz * 0.082)],
			[Vector3(0.165, 0.030, z + sz * 0.040), Vector3(0.165, 0.115, z + sz * 0.040), Vector3(0.165, 0.115, z + sz * 0.080), Vector3(0.165, 0.030, z + sz * 0.080)]])
	# corps : flasque arrière, et devant la roue dentée une pièce de fonte à deux bras, un œil et un boulon au bout de chacun,
	# un gros bossage au milieu ; la roue ne dépasse que de ses dents, dessus et dessous (photos)
	var a2: Array = []
	for x in [0.160, 0.190]:
		a2.append([Vector2(-0.092, 0.020), Vector2(-0.080, 0.006), Vector2(0.080, 0.006), Vector2(0.092, 0.020), Vector2(0.088, 0.090), Vector2(0.055, 0.132), Vector2(-0.055, 0.132), Vector2(-0.088, 0.090)].map(
			func(w: Vector2) -> Vector3: return Vector3(x, w.y, z + w.x)))
	p.profile(F, a2, true)
	for sz in [-1.0, 1.0]:
		var bras: Array = []
		for q in [[0.335, 0.030, 0.034, 0.066, 0.375], [0.318, 0.085, 0.022, 0.030, 0.362], [0.262, 0.128, 0.012, -0.004, 0.312], [0.250, 0.180, 0.018, -0.016, 0.292]]:
			var yb: float = 0.010 + 0.006 * float(q[2]) / 0.034
			var yh: float = 0.062 + float(q[3])
			bras.append([Vector3(q[0], yb, z + sz * float(q[1])), Vector3(q[4], yb + 0.006, z + sz * float(q[1])), Vector3(q[4], yh - 0.008, z + sz * float(q[1])), Vector3(q[0], yh, z + sz * float(q[1]))])
		p.profile(F, bras, true)
	p.boite(F, Vector3(0.036, 0.110, 0.066), Vector3(0.353, 0.070, z))
	_rond(p, "galva", Vector3(0.150, Y_AXE, z), Vector3.RIGHT, [[0.0, 0.034], [0.15, 0.034]], 12)
	for dz in [-0.145, 0.145]:
		_rond(p, R, Vector3(0.197, 0.035, z + dz), Vector3.RIGHT, [[0.0, 0.046], [0.006, 0.050], [0.040, 0.050], [0.046, 0.046]], 18)
		_rond(p, "peinture_gris", Vector3(0.1945, 0.035, z + dz), Vector3.RIGHT, [[0.0, 0.030], [0.003, 0.034], [0.050, 0.034]], 14)
		_rond(p, R, Vector3(0.190, 0.035, z + dz), Vector3.RIGHT, [[0.0, 0.007], [0.006, 0.007]], 6)
		_rond(p, F, Vector3(0.246, 0.035, z + dz), Vector3.RIGHT, [[0.0, 0.034], [0.048, 0.032]], 14)
		_rond(p, "acier", Vector3(0.292, 0.035, z + dz), Vector3.RIGHT, [[0.0, 0.020], [0.004, 0.020], [0.005, 0.013], [0.014, 0.013]], 6)
	# bossage, collier de graisse noire, barillet clair à bout arrondi : les rondelles élastiques sont dedans
	_rond(p, F, Vector3(0.360, Y_AXE, z), Vector3.RIGHT, [[0.0, 0.060], [0.028, 0.058], [0.034, 0.052], [0.056, 0.050]], 18)
	_rond(p, "acier_noir", Vector3(0.412, Y_AXE, z), Vector3.RIGHT, [[0.0, 0.043], [0.014, 0.043]], 16)
	_rond(p, barillet, Vector3(0.420, Y_AXE, z), Vector3.RIGHT, [[0.0, 0.037], [0.145, 0.037], [0.162, 0.033], [0.173, 0.024], [0.179, 0.012], [0.180, 0.0]], 16)


static func _pince_fixe(p: Moderne.Pile, rouge: bool) -> void:
	const F: String = "alu_use"
	# poutre de fonte qui relie les deux pinces, un bouchon rouillé de chaque côté ; bague et axe fileté de la suspente
	var a3: Array = []
	for z in [-0.50, -0.485, 0.485, 0.50]:
		var k: float = 0.006 if absf(z) > 0.49 else 0.0
		a3.append([Vector3(0.250 + k, 0.066, z), Vector3(0.262, 0.056 + k, z), Vector3(0.298, 0.056 + k, z), Vector3(0.310 - k, 0.066, z), Vector3(0.310 - k, 0.126, z), Vector3(0.298, 0.136 - k, z), Vector3(0.262, 0.136 - k, z), Vector3(0.250 + k, 0.126, z)])
	p.profile(F, a3, true)
	for sz in [-1.0, 1.0]:
		_rond(p, "rouille", Vector3(0.238, 0.100, sz * 0.095), Vector3.RIGHT, [[0.0, 0.017], [0.004, 0.022], [0.014, 0.022]], 12)
	_rond(p, "acier_noir", Vector3(0.265, 0.02, 0), Vector3.RIGHT, [[0.0, 0.058], [0.035, 0.058]], 16)
	_rond(p, "acier", Vector3(0.300, 0.02, 0), Vector3.RIGHT, [[0.0, 0.030], [0.125, 0.030], [0.130, 0.022], [0.165, 0.022]], 12)
	_rond(p, "acier_noir", Vector3(0.418, 0.02, 0), Vector3.RIGHT, [[0.0, 0.046], [0.014, 0.046], [0.016, 0.034], [0.034, 0.034]], 6)
	p.boite(F, Vector3(0.055, 0.10, 0.11), Vector3(0.280, 0.040, 0))
	# plaque des chaînes, au milieu des deux pinces : tôle debout en travers de la marche, sur le haut de la suspente, deux
	# pointes — une par lame des dents (vidéo de l'arrivée d'une cabine, repère (d) du reportage ; cotes ESTIMÉES)
	const E: float = EP_PLAQUE * 0.5
	var fourche: PackedVector2Array = PackedVector2Array([Vector2(-0.045, 0.105), Vector2(0.045, 0.105), Vector2(0.045, Y_PLAQUE - 0.008), Vector2(0.037, Y_PLAQUE), Vector2(0.018, Y_PLAQUE), Vector2(0.012, 0.165),
		Vector2(-0.012, 0.165), Vector2(-0.018, Y_PLAQUE), Vector2(-0.037, Y_PLAQUE), Vector2(-0.045, Y_PLAQUE - 0.008)])
	p.profile("blanc_plaque", [-E, E].map(func(z: float) -> Array: return Array(fourche).map(func(q: Vector2) -> Vector3: return Vector3(X_TUBE + q.x, q.y, z))), false)
	for q in [[0, 1, 4, 5], [0, 5, 6, 9], [1, 2, 3, 4], [6, 7, 8, 9]]:
		for z in [-E, E]:
			var f: Array = q.map(func(k: int) -> Vector3: return Vector3(X_TUBE + fourche[k].x, fourche[k].y, z))
			p.quad("blanc_plaque", f[0], f[1], f[2], f[3], Vector3(0, 0, z))
	for sz in [-1.0, 1.0]:
		_corps_pince(p, sz * Z_PINCE, rouge)
		# tige à boule, entre la suspente et le barillet : elle porte la cabine sur le rail du contour
		var a: Vector3 = Vector3(0.285, 0.085, sz * 0.165)
		# (entre les galets et la suspente : le rail est de l'autre côté du tube — photos)
		var b: Vector3 = Vector3(0.271, -0.097, sz * 0.24)
		_rond(p, F, a, b - a, [[-0.02, 0.036], [0.05, 0.034], [0.10, 0.030], [a.distance_to(b) - 0.030, 0.028]], 14)
		_rond(p, "acier", b, b - a, [[-0.034, 0.015], [-0.022, 0.028], [0.0, 0.033], [0.022, 0.028], [0.033, 0.0]], 16)


## Roue dentée : douze dents, une repérée en rouge ; elle tourne autour de x.
static func _roue(p: Moderne.Pile) -> void:
	const E: float = 0.009
	var c: Array = []
	for k in range(DENTS):
		for q in [[-0.36, 0.060], [-0.20, 0.068], [-0.11, 0.085], [0.11, 0.085], [0.20, 0.068]]:
			var a: float = TAU * (k + float(q[0])) / DENTS
			c.append(Vector2(sin(a), cos(a)) * float(q[1]))
	for k in range(c.size()):
		var a2: Vector2 = c[k]
		var b2: Vector2 = c[(k + 1) % c.size()]
		var m: String = "rouge_val" if k < 5 else "rouille"
		for s in [-1.0, 1.0]:
			p.tri(m, [Vector3(s * E, 0, 0), Vector3(s * E, a2.x, a2.y), Vector3(s * E, b2.x, b2.y)], [Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0)])
		p.quad(m, Vector3(-E, a2.x, a2.y), Vector3(E, a2.x, a2.y), Vector3(E, b2.x, b2.y), Vector3(-E, b2.x, b2.y), Vector3(0, a2.x + b2.x, a2.y + b2.y))


## Mors mobile : joue creusée au rayon du câble, poussoir et bout de la vis.
static func _mors(p: Moderne.Pile) -> void:
	var l: Array = []
	for k in range(7):
		var a: float = deg_to_rad(lerpf(-44.0, 18.0, k / 6.0))
		l.append(Vector2(cos(a), sin(a)) * R_MORS)
	for z in [-0.055, 0.055]:
		for k in range(6):
			p.quad("rouille", Vector3(l[k].x, l[k].y, z), Vector3(l[k + 1].x, l[k + 1].y, z), Vector3(0.050, l[k + 1].y, z), Vector3(0.050, l[k].y, z), Vector3(0, 0, z))
	p.nappe("acier", [l.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, -0.055)), l.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, 0.055))], Vector3.ZERO, -1.0)
	p.boite("rouille", Vector3(0.060, 0.022, 0.088), Vector3(0.080, -0.003, 0))
	p.profile("rouille", [[Vector3(0.050, -0.014, -0.036), Vector3(0.050, 0.008, -0.036), Vector3(0.050, 0.008, 0.036), Vector3(0.050, -0.014, 0.036)],
		[Vector3(0.118, 0.040, -0.030), Vector3(0.118, 0.100, -0.030), Vector3(0.118, 0.100, 0.030), Vector3(0.118, 0.040, 0.030)]], true)
	_rond(p, "galva", Vector3(0.116, Y_AXE, 0), Vector3.RIGHT, [[0.0, 0.020], [0.05, 0.020]], 10)


# --- chariots des téléphériques pulsés ---------------------------------------------------------------------------------

## Pince fixe serrée sur le tracteur (à l'origine), galets sur le porteur, 0,55 m plus haut ; tout est du côté des portes, le
## côté de l'axe reste libre pour les sabots des pylônes. Photos des deux reportages ; cotes ESTIMÉES, rapportées à la caisse.
static func chariot(v: VehiculeRemontee, n: Node3D, dy: float, r_porteur: float) -> void:
	var marine: bool = v.modele_cabine != VTT                  # (et la cabine EVO6 : même chariot)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Chariot1974"
	mi.mesh = _piece("chariot_%s_%.3f" % [v.modele_cabine, r_porteur], (_chariot_marine if marine else _chariot_blanc).bind(dy, r_porteur))
	n.add_child(mi)
	if marine:
		# plaque blanche au numéro, sur la suspente (photos)
		RemonteeKit.boite_en(n, Vector3(0.006, 0.17, 0.13), Vector3(X_TUBE + 0.062, -0.55, 0), "blanc_plaque")
		v._numero(n, "%d" % v.numero, Vector3(X_TUBE + 0.067, -0.55, 0), PI * 0.5, 72, 0.0014, Color(0.06, 0.06, 0.07), 0.0, "%d")
	else:
		v._numero(n, "%d" % v.numero, Vector3(0.226, 0.275, 0), PI * 0.5, 80, 0.0014, Color(0.72, 0.08, 0.10), 0.0, "%d")
		_balanciers(v, n, dy + r_porteur + R_GALET_CHARIOT)


## Charlannes : à chaque bout de la platine, un balancier articulé de deux galets à gorge (le galet du moteur, joues de part
## et d'autre du porteur) entre deux flasques blanches ; vus de très près sur les photos 47, 63 et 65 du reportage.
const R_GALET_CHARIOT: float = 0.095       # fond de gorge — ESTIMÉ
const Z_BALANCIER: float = 0.445
const Z_GALET: float = 0.130               # demi-entraxe des deux galets d'un balancier — ESTIMÉ


static func _balanciers(v: VehiculeRemontee, n: Node3D, yg: float) -> void:
	if PyloneTreillis._maillage_galet == null:
		PyloneTreillis._maillage_galet = RollerMesh.build_galet(true)
	var k: float = R_GALET_CHARIOT / RollerMesh.R_BANDE
	var liste: Array = []
	for sz in [-1.0, 1.0]:
		var b: Node3D = Node3D.new()
		b.name = "Balancier%d" % int(sz)
		b.position = Vector3(0.0, yg, sz * Z_BALANCIER)
		n.add_child(b)
		var fl: MeshInstance3D = MeshInstance3D.new()
		fl.mesh = _piece("balancier_blanc", _flasques_balancier)
		b.add_child(fl)
		for z in [-Z_GALET, Z_GALET]:
			var g: MeshInstance3D = MeshInstance3D.new()
			g.name = "GaletChariot"
			g.mesh = PyloneTreillis._maillage_galet
			g.set_surface_override_material(0, RemonteeKit.mat("acier_noir"))      # (roues noires entre les flasques blanches, photos)
			g.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(k, k, k)), Vector3(0.0, 0.0, z))
			b.add_child(g)
			liste.append(g)
	v.set_meta("galets_chariot", liste)
	v.set_meta("balanciers", [n.get_node("Balancier-1"), n.get_node("Balancier1"), yg])


static func _flasques_balancier(p: Moderne.Pile) -> void:
	const M: String = "blanc_plaque"
	for x in [-0.052, 0.052]:
		p.boite(M, Vector3(0.012, 0.050, 0.27), Vector3(x, -0.045, 0))
		for z in [-Z_GALET, Z_GALET]:
			p.boite(M, Vector3(0.012, 0.085, 0.085), Vector3(x, -0.008, z))
			_rond(p, "acier", Vector3(x - 0.012, 0.0, z), Vector3.RIGHT, [[0.0, 0.016], [0.024, 0.016]], 10)
	_rond(p, "acier", Vector3(0.046, -0.030, 0), Vector3.RIGHT, [[0.0, 0.022], [0.062, 0.022]], 10)


## Le chariot avance de ds (m) sur son câble ; `demi_angle` : ce dont le câble se plie sous lui de chaque côté (rad), que les
## balanciers suivent.
static func rouler(v: VehiculeRemontee, ds: float, demi_angle: float) -> void:
	for g in v.get_meta("galets_chariot"):
		(g as Node3D).rotate_object_local(Vector3.UP, ds / R_GALET_CHARIOT)
	var b: Array = v.get_meta("balanciers")
	for i in 2:
		var q: Node3D = b[i]
		q.rotation.x = demi_angle if i == 0 else -demi_angle
		q.position.y = float(b[2]) + Z_BALANCIER * tan(demi_angle)


static func _mors_fixe(p: Moderne.Pile, m: String, r: float) -> void:
	# chape qui prend le câble par dehors et par dessous, mors rouillés
	for z in [-0.09, 0.09]:
		p.profile("rouille", [[Vector3(r, 0.032, z), Vector3(0.13, 0.055, z), Vector3(0.13, -0.075, z), Vector3(-0.02, -0.058, z), Vector3(-0.02, -r, z), Vector3(r, -r, z)],
			[Vector3(r, 0.032, z * 0.2), Vector3(0.13, 0.055, z * 0.2), Vector3(0.13, -0.075, z * 0.2), Vector3(-0.02, -0.058, z * 0.2), Vector3(-0.02, -r, z * 0.2), Vector3(r, -r, z * 0.2)]], true)
	p.boite(m, Vector3(0.10, 0.17, 0.20), Vector3(0.175, -0.005, 0))


## Charlannes : platine blanche en T (les balanciers à deux galets de chaque bout : _balanciers) ; en bas, la pince et l'axe de la
## suspente, avec sa bague et son bout d'arbre qui dépasse.
static func _chariot_blanc(p: Moderne.Pile, dy: float, rp: float) -> void:
	const M: String = "blanc_plaque"
	const R: float = R_GALET_CHARIOT
	var yg: float = dy + rp + R
	var t: Array = [Vector2(-0.40, yg + 0.075), Vector2(-0.40, yg - 0.035), Vector2(-0.20, yg - 0.085), Vector2(-0.085, 0.16), Vector2(-0.085, -0.05), Vector2(0.085, -0.05), Vector2(0.085, 0.16), Vector2(0.20, yg - 0.085), Vector2(0.40, yg - 0.035), Vector2(0.40, yg + 0.075)]
	# (platine penchée : contre les galets en haut, écartée du câble en bas)
	var x_de: Callable = func(y: float) -> float: return lerpf(0.185, 0.085, clampf((y - 0.10) / (yg - 0.12), 0.0, 1.0))
	var a: Array = []
	for e in [0.0, 0.035]:
		a.append(t.map(func(q: Vector2) -> Vector3: return Vector3(float(x_de.call(q.y)) + e, q.y, q.x)))
	p.profile(M, a, true)
	p.boite(M, Vector3(0.05, 0.05, 0.78), Vector3(0.135, yg + 0.05, 0))
	p.barre(M, Vector3(0.150, yg - 0.06, 0), Vector3(0.235, 0.09, 0), 0.05, 0.022, Vector3.RIGHT)
	_mors_fixe(p, M, 0.0168)
	_rond(p, M, Vector3(0.20, 0.0, 0), Vector3.RIGHT, [[0.0, 0.062], [0.215, 0.062]], 16)
	_rond(p, M, Vector3(0.415, 0.0, 0), Vector3.RIGHT, [[0.0, 0.095], [0.045, 0.095]], 18)
	_rond(p, M, Vector3(0.460, 0.0, 0), Vector3.RIGHT, [[0.0, 0.050], [0.100, 0.050]], 16)


## Meije, second tronçon : deux grands galets clairs sur le porteur, deux petits plus haut aux deux bouts (ils tiennent la
## cabine sous le pylône de compression), corps bleu marine en V ; la pince est au bas du montant droit.
static func _chariot_marine(p: Moderne.Pile, dy: float, rp: float) -> void:
	const M: String = "bleu_marine"
	const R: float = 0.18
	var yg: float = dy + rp + R - 0.012
	for sz in [-1.0, 1.0]:
		var z: float = sz * 0.265
		_rond(p, "blanc_use", Vector3(-0.055, yg, z), Vector3.RIGHT, [[0.0, R - 0.03], [0.006, R + 0.006], [0.030, R + 0.006], [0.042, R - 0.012], [0.068, R - 0.012], [0.080, R + 0.006], [0.104, R + 0.006], [0.110, R - 0.03]], 24)
		_rond(p, M, Vector3(-0.058, yg, z), Vector3.RIGHT, [[0.0, 0.030], [0.17, 0.030]], 10)
		var zp: float = sz * 0.515
		var yp: float = yg + 0.115
		_rond(p, "blanc_use", Vector3(-0.030, yp, zp), Vector3.RIGHT, [[0.0, 0.085], [0.006, 0.095], [0.054, 0.095], [0.060, 0.085]], 18)
		_rond(p, M, Vector3(-0.034, yp, zp), Vector3.RIGHT, [[0.0, 0.026], [0.13, 0.026]], 10)
		p.barre(M, Vector3(0.085, yg, z), Vector3(0.085, yp, zp), 0.095, 0.030, Vector3.RIGHT)
		# côté porteur : patte de garde devant le grand galet (photos)
		p.boite(M, Vector3(0.022, 0.10, 0.07), Vector3(-0.072, yg - 0.01, z))
		p.boite(M, Vector3(0.050, 0.014, 0.16), Vector3(-0.085, yg - 0.055, z))
	p.boite(M, Vector3(0.040, 0.13, 0.72), Vector3(0.090, yg - 0.01, 0))
	p.boite(M, Vector3(0.012, 0.045, 0.60), Vector3(-0.080, yg + 0.015, 0))
	# V : un montant droit, une jambe oblique ; ils se rejoignent sous le tracteur
	p.barre(M, Vector3(0.100, yg, -0.17), Vector3(0.150, -0.06, -0.05), 0.15, 0.06, Vector3.RIGHT)
	p.barre(M, Vector3(0.100, yg, 0.21), Vector3(0.150, -0.10, 0.03), 0.12, 0.06, Vector3.RIGHT)
	_mors_fixe(p, M, 0.018)
	_rond(p, M, Vector3(0.14, -0.03, 0), Vector3.RIGHT, [[0.0, 0.085], [0.30, 0.085], [0.31, 0.06]], 18)


static func pince(v: VehiculeRemontee, rouge: bool = false) -> void:
	var p: Node3D = Node3D.new()
	p.name = "Pince"
	if v.sans_tige:
		v.add_child(p)                             # (pulsé : le chariot s'y accroche, LigneRemontee.chariot_pulse)
		v.pivot = Vector3(X_TUBE, 0.0, 0)
		return
	p.set_meta("pince_vis", true)
	v.add_child(p)
	v.pivot = Vector3(X_TUBE, 0.02, 0)
	var c: MeshInstance3D = MeshInstance3D.new()
	c.name = "CorpsPinces"
	c.mesh = _piece("pince_rouge" if rouge else "pince", _pince_fixe.bind(rouge))
	p.add_child(c)
	for sz in [-1.0, 1.0]:
		for q in [["MachoireMobile", _mors, Vector3.ZERO], ["RoueDentee", _roue, Vector3(X_PIGNON, Y_AXE, 0)]]:
			var m: Node3D = Node3D.new()
			m.name = q[0]
			m.position = (q[2] as Vector3) + Vector3(0, 0, sz * Z_PINCE)
			m.set_meta("z", sz * Z_PINCE)
			if q[0] == "RoueDentee":
				m.set_meta("roue", true)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = _piece(q[0], q[1])
			m.add_child(mi)
			p.add_child(m)
			v._machoires.append(m)
