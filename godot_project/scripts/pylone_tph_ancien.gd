class_name PyloneTphAncien
extends RefCounted
## Pylônes des téléphériques bicâbles anciens à un porteur par voie, bâtis dans un PyloneTreillis (même repère : X en
## travers, −Z vers l'amont, y = 0 au pied ; mêmes sabots cintrés de toute la déviation et galets de tracteur mobiles).
## Réglage de ligne « pylones » : « rivete_1936 », « chevalet_1975 », « treillis_1976_* » (PyloneTph1976). Formes d'après photos (hors dépôt), cotes ESTIMÉES à l'échelle d'un
## homme et des cabines.

const FORMES: Array = ["rivete_1936", "chevalet_1975", "treillis_1976_brun", "treillis_1976_blanc"]
## Ouvrage de compression devant la gare du bas (il vient avec le chevalet de 1975, jamais choisi seul).
const COMPRESSION: String = "compression_1975"


static func batir(py: PyloneTreillis) -> void:
	match py.forme_ancienne:
		"chevalet_1975":
			_chevalet_1975(py)
		"treillis_1976_brun", "treillis_1976_blanc":
			PyloneTph1976.batir(py)
		"compression_1975":
			_compression_1975(py)
		_:
			_rivete_1936(py)


## Sabot d'une voie, dans un repère incliné de la pente du câble : gorge cintrée, joue pleine sous elle, galets du
## tracteur à la file dessous. Rend le nœud incliné.
static func sabot(py: PyloneTreillis, sx: float, yc: float, m: String, joue: float, r_t: float, pas_galets: float, y_tr: float = 0.45) -> Node3D:
	var ls: float = py.l_sabot
	var s: Node3D = Node3D.new()
	s.position = Vector3(sx * (py.voie * 0.5 - py.dx_porteur), yc, 0.0)
	s.rotation.x = py.pente
	py.add_child(s)
	var kappa: float = maxf(py.deviation, 0.004) / maxf(ls, 1.0)
	var gorge: PackedVector3Array = PackedVector3Array()
	var ame: PackedVector3Array = PackedVector3Array()
	for i in range(17):
		var z: float = lerpf(-ls * 0.5, ls * 0.5, float(i) / 16.0)
		var y: float = -kappa * z * z * 0.5
		gorge.append(Vector3(0.0, y - PyloneRemontee.R_CABLE - 0.05, z))
		ame.append(Vector3(0.0, y - 0.06 - joue * 0.5, z))
	RemonteeKit.tube(s, gorge, 0.075, "acier_noir", 8)
	# (la joue est d'un seul côté, vers l'axe : le tracteur et ses galets restent découverts, photos)
	var dec: float = -sx * 0.20
	for i2 in range(16):
		var a: Vector3 = ame[i2] + Vector3(dec, 0.0, 0.0)
		var b: Vector3 = ame[i2 + 1] + Vector3(dec, 0.0, 0.0)
		RemonteeKit.poutre(s, a, b, 0.05, joue, m)
		RemonteeKit.poutre(s, a + Vector3(-dec * 0.5, joue * 0.5 - 0.02, 0.0), b + Vector3(-dec * 0.5, joue * 0.5 - 0.02, 0.0), 0.26, 0.04, m)
		RemonteeKit.poutre(s, a + Vector3(dec * 0.3, -joue * 0.5, 0.0), b + Vector3(dec * 0.3, -joue * 0.5, 0.0), 0.16, 0.04, m)
	if PyloneTreillis._maillage_galet == null:
		PyloneTreillis._maillage_galet = RollerMesh.build_galet(true)
	var n: int = maxi(3, int(round(ls * 0.94 / pas_galets)) + 1)
	for k in range(n):
		var zg: float = lerpf(-ls * 0.47, ls * 0.47, float(k) / (n - 1))
		var yg: float = -y_tr - 0.02 - r_t - kappa * zg * zg * 0.5
		var kg: float = r_t / RollerMesh.R_BANDE
		var g: MeshInstance3D = MeshInstance3D.new()
		g.name = "GaletTracteur"
		g.mesh = PyloneTreillis._maillage_galet
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(0.0, yg, zg))
		s.add_child(g)
		py.mobiles.append(g)
		py._galets.append([g, sx, r_t])
		RemonteeKit.barre(s, Vector3(dec, yg, zg), Vector3(-dec * 0.6, yg, zg), 0.025, "acier_noir", 6)
	return s


## Tour rivetée de 1936 (Sancy, Applevage ; deux cartes postales de l'époque, photos de 2010) : quatre pieds évasés vers
## le terrain, membrures en cornières doublées, croisillons ; tête : poutre-caisson rivetée au dessous en étrave, un
## sabot plongeant à chaque bout ; au-dessus, deux cornes de treillis effilées qui s'écartent, une petite plate-forme à
## garde-corps ; dessous, un anneau de deux tôles cintrées couché dans la pente, où glissent les cabines par vent.
static func _rivete_1936(py: PyloneTreillis) -> void:
	var m: String = "vert_wagon_fonce"
	var tole: String = "peinture_gris"
	var yc: float = py.hauteur_porteurs()
	var x0: float = py.voie * 0.5
	var ls: float = py.l_sabot
	# tête : poutre-caisson de 0,55 m de haut aux bouts, 1,0 m au milieu
	var y_p: float = yc - 1.05                            # dessus de la poutre, sous les galets
	var xb: float = x0 - 0.05
	for sz in [-0.42, 0.42]:
		var face: Array = [[-xb, -0.30], [-0.9, -0.95], [0.9, -0.95], [xb, -0.30]]
		for k in range(3):
			var a: Array = face[k]
			var b: Array = face[k + 1]
			var ma: Vector3 = Vector3(float(a[0]), y_p + float(a[1]) * 0.5, sz)
			var mb: Vector3 = Vector3(float(b[0]), y_p + float(b[1]) * 0.5, sz)
			var ha: float = -float(a[1])
			var hb: float = -float(b[1])
			# (l'âme va de 0,30 m au bout à 0,95 m au milieu : quatre tronçons par versant)
			var n: int = 1 if absf(ha - hb) < 0.01 else 4
			for j in range(n):
				var u: float = (float(j) + 0.5) / n
				RemonteeKit.poutre(py, ma.lerp(mb, float(j) / n), ma.lerp(mb, float(j + 1) / n), 0.03, lerpf(ha, hb, u), m)
			RemonteeKit.poutre(py, Vector3(float(a[0]), y_p + float(a[1]), sz), Vector3(float(b[0]), y_p + float(b[1]), sz), 0.16, 0.03, m)
		RemonteeKit.poutre(py, Vector3(-xb, y_p, sz), Vector3(xb, y_p, sz), 0.16, 0.03, m)
		for k2 in range(9):                                # raidisseurs rivetés
			var xr: float = lerpf(-xb, xb, float(k2) / 8.0)
			var hr: float = lerpf(0.95, 0.30, clampf((absf(xr) - 0.9) / (xb - 0.9), 0.0, 1.0))
			RemonteeKit.boite_en(py, Vector3(0.09, hr, 0.05), Vector3(xr, y_p - hr * 0.5, sz * 1.05), m)
	RemonteeKit.boite_en(py, Vector3(2.0 * xb, 0.02, 0.9), Vector3(0.0, y_p + 0.01, 0.0), "caillebotis")
	for sx in [-1.0, 1.0]:
		var s: Node3D = sabot(py, sx, yc, m, 0.36, 0.13, 0.42)
		# berceau : le sabot repose sur le bout de la poutre par deux goussets, contrefiches sous ses bouts
		for dz in [-0.42, 0.42]:
			var haut: Vector3 = s.transform * Vector3(-sx * 0.20, -0.42, dz)
			RemonteeKit.poutre(py, Vector3(sx * (xb - 0.12), y_p, dz), haut, 0.12, 0.10, m)
		for z in [-ls * 0.36, ls * 0.36]:
			var bout: Vector3 = s.transform * Vector3(-sx * 0.24, -0.42 - maxf(py.deviation, 0.004) / ls * z * z * 0.5, z)
			RemonteeKit.poutre(py, bout, Vector3(sx * (xb - 0.7), y_p - 0.45, signf(z) * 0.42), 0.10, 0.10, m)
		# corne de treillis : deux montants qui se rejoignent 2,6 m au-dessus des porteurs, penchés vers le dehors ; elle
		# part en dedans du sabot et passe au-dessus du chariot, hors du bras des cabines
		var pte: Vector3 = Vector3(sx * (x0 - 0.62), yc + 2.6, 0.0)
		var pieds: Array = [Vector3(sx * (x0 - 1.55), y_p, -0.40), Vector3(sx * (x0 - 1.55), y_p, 0.40), Vector3(sx * (x0 - 0.95), y_p, 0.0)]
		for q in pieds:
			RemonteeKit.poutre(py, q, pte + ((q as Vector3) - (pieds[2] as Vector3)) * 0.12, 0.09, 0.09, m)
		for k3 in range(1, 7):
			var u3: float = float(k3) / 7.0
			var u4: float = float(k3 - 1) / 7.0
			for f in [[0, 1], [1, 2], [2, 0]]:
				RemonteeKit.poutre(py, (pieds[f[0]] as Vector3).lerp(pte, u3), (pieds[f[1]] as Vector3).lerp(pte, u4), 0.04, 0.04, m)
		RemonteeKit.boite_en(py, Vector3(0.24, 0.16, 0.24), pte, m)
		RemonteeKit.poutre(py, pte + Vector3(0.0, -0.1, 0.0), Vector3(sx * 0.35, y_p, 0.0), 0.06, 0.06, m)
		# garde-corps de la plate-forme
		for sz2 in [-0.45, 0.45]:
			for h in [0.55, 1.05]:
				RemonteeKit.barre(py, Vector3(sx * 0.35, y_p + h, sz2), Vector3(sx * (x0 - 1.6), y_p + h, sz2), 0.022, m, 6)
			for xg in [0.35, x0 - 1.6]:
				RemonteeKit.barre(py, Vector3(sx * xg, y_p, sz2), Vector3(sx * xg, y_p + 1.05, sz2), 0.022, m, 6)
	# tour : gabarit des cabines (paroi intérieure à x0 − 1,25, de 3,1 à 5,8 m sous les porteurs) laissé libre
	var yt: float = y_p - 0.95
	var y_g: float = yc - 4.6                              # milieu de l'anneau de guidage
	var xg1: float = maxf(x0 - 1.62, 0.55)                 # demi-largeur dehors de l'anneau
	var y_l: float = yc - 6.2                              # en dessous des cabines, la tour s'évase
	var ht: float = 0.62                                  # demi-côté en tête
	var demi := func(y: float) -> Vector2:
		var hl: float = maxf(xg1 - 0.22, ht)
		if y >= y_l:
			var u: float = clampf((yt - y) / maxf(yt - y_l, 0.1), 0.0, 1.0)
			return Vector2(lerpf(ht, hl, u), lerpf(ht, 1.15, u))
		return Vector2(hl + (y_l - y) * 0.30, 1.15 + (y_l - y) * 0.27)
	var coins: Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var niv: Array = [yt]
	var y: float = yt
	while y > 0.6:
		y -= 1.5 if y > y_l + 0.2 else 2.1
		if absf(y - y_l) < 0.7:
			y = y_l
		niv.append(maxf(y, 0.0))
	var pt := func(c: Vector2, yy: float) -> Vector3:
		var h: Vector2 = demi.call(yy)
		return Vector3(c.x * h.x, yy, c.y * h.y)
	for c in coins:
		for k4 in range(niv.size() - 1):
			RemonteeKit.poutre(py, pt.call(c, niv[k4]), pt.call(c, niv[k4 + 1]), 0.18, 0.18, m)
		# pied : la membrure descend jusqu'au terrain, sur son massif de béton
		# (point où la membrure, prolongée, touche le terrain : au-dessus du pied à l'amont, en dessous à l'aval)
		var y_sol: float = 0.0
		var p0: Vector3 = pt.call(c, 0.0)
		for it in range(12):
			y_sol = lerpf(y_sol, py._sol(p0.x, p0.z), 0.6)
			p0 = pt.call(c, y_sol)
		if y_sol < 0.0:
			RemonteeKit.poutre(py, pt.call(c, 0.0), p0, 0.18, 0.18, m)
		RemonteeKit.boite_en(py, Vector3(0.95, 1.6, 0.95), Vector3(p0.x, y_sol - 0.45, p0.z), "beton")
		RemonteeKit.boite_en(py, Vector3(0.42, 0.06, 0.42), Vector3(p0.x, y_sol + 0.38, p0.z), m)
	for k5 in range(niv.size() - 1):
		for f2 in range(4):
			var c0: Vector2 = coins[f2]
			var c1: Vector2 = coins[(f2 + 1) % 4]
			RemonteeKit.poutre(py, pt.call(c0, niv[k5 + 1]), pt.call(c1, niv[k5 + 1]), 0.10, 0.10, m)
			RemonteeKit.poutre(py, pt.call(c0, niv[k5]), pt.call(c1, niv[k5 + 1]), 0.07, 0.07, m)
			RemonteeKit.poutre(py, pt.call(c1, niv[k5]), pt.call(c0, niv[k5 + 1]), 0.07, 0.07, m)
	# anneau de guidage : deux tôles cintrées, une par voie, qui se rejoignent aux bouts, couchées dans la pente
	var lg: float = minf(ls * 0.5 + 0.4, 3.4)
	var tp: float = tan(py.pente)
	var k_y := func(z: float) -> float: return y_g - z * tp
	for sx2 in [-1.0, 1.0]:
		var av: Vector3 = Vector3.ZERO
		for i3 in range(19):
			var a3: float = lerpf(-PI * 0.5, PI * 0.5, float(i3) / 18.0)
			var pz: float = lg * sin(a3)
			var px: float = sx2 * xg1 * pow(maxf(cos(a3), 0.0), 0.55)
			var q3: Vector3 = Vector3(px, k_y.call(pz), pz)
			if i3 > 0:
				RemonteeKit.poutre(py, av, q3, 0.03, 0.62, tole)
				for dy in [-0.27, 0.27]:
					RemonteeKit.poutre(py, av + Vector3(-sx2 * 0.05, dy, 0), q3 + Vector3(-sx2 * 0.05, dy, 0), 0.08, 0.05, m)
			av = q3
		for zb in [-lg * 0.55, 0.0, lg * 0.55]:            # bras horizontaux qui le tiennent à la tour
			var xb2: float = sx2 * xg1 * pow(cos(asin(zb / lg)), 0.55)
			var yb: float = k_y.call(zb)
			var hy: Vector2 = demi.call(yb)
			RemonteeKit.poutre(py, Vector3(xb2 - sx2 * 0.06, yb, zb), Vector3(sx2 * hy.x, yb, clampf(zb, -hy.y, hy.y)), 0.09, 0.09, m)
	# échelle, dans la tour, jusqu'à la plate-forme
	py._echelle(Vector3(0.0, 0.4, 0.30), Vector3(0.0, y_p, 0.30))


## Chevalet de 1975 (Charlannes, Weber ; photos) : deux grands A en caisson vert, l'un derrière l'autre ; en tête, une
## plate-forme à garde-corps, un long sabot noir de chaque côté qui rend la ligne horizontale, une flèche effilée à
## l'amont, un mât d'instruments à l'aval, deux potences obliques. Au milieu, le contrepoids des porteurs : deux
## massifs de béton pendus à leurs câbles, un par voie (fiche : porteurs tendus au niveau du pylône, 50 t). Hauteurs de
## la fiche : 25 m en tout, 20 m aux porteurs ; le reste ESTIMÉ sur photo.
static func _chevalet_1975(py: PyloneTreillis) -> void:
	var m: String = "vert_pylone_1975"
	var yc: float = py.hauteur_porteurs()
	var x0: float = py.voie * 0.5
	var ls: float = py.l_sabot
	var y_p: float = yc - 1.35                             # plancher de la plate-forme
	var y_a: float = y_p - 1.1                             # sommet des A
	# quatre jambes en caisson, jusqu'à leur massif
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var haut: Vector3 = Vector3(sx * 0.42, y_a, sz * 0.95)
			var fx: float = 3.1 / 18.0
			var fz: float = 1.7 / 18.0
			var ys: float = 0.0
			var bas: Vector3 = haut
			for it in range(12):
				bas = Vector3(sx * (0.42 + fx * (y_a - ys)), ys, sz * (0.95 + fz * (y_a - ys)))
				ys = lerpf(ys, py._sol(bas.x, bas.z), 0.6)
			RemonteeKit.poutre(py, bas, bas.lerp(haut, 0.55), 0.66, 0.50, m)
			RemonteeKit.poutre(py, bas.lerp(haut, 0.55), haut, 0.56, 0.46, m)
			RemonteeKit.boite_en(py, Vector3(1.5, 1.6, 1.5), Vector3(bas.x, ys - 0.55, bas.z), "beton")
		# gousset en losange où les jambes se rejoignent, puis le caisson de tête
		RemonteeKit.poutre(py, Vector3(0, y_a - 2.6, sz * 1.0), Vector3(0, y_a + 0.1, sz * 0.95), 1.0, 0.30, m)
		RemonteeKit.boite_en(py, Vector3(1.5, 1.2, 0.5), Vector3(0, y_a + 0.5, sz * 0.95), m)
	for yh in [y_a - 0.2, y_a - 3.2]:                       # entretoises d'un A à l'autre
		for sx1 in [-0.45, 0.45]:
			RemonteeKit.poutre(py, Vector3(sx1, yh, -1.1), Vector3(sx1, yh, 1.1), 0.16, 0.20, m)
	# plate-forme : deux poutres en travers, caillebotis, garde-corps
	var xb: float = x0 - 1.0                                # (la suspente penchée de 4° passe à côté : banc_passage_ouvrages)
	for sz1 in [-0.95, 0.95]:
		RemonteeKit.poutre(py, Vector3(-xb, y_p - 0.22, sz1), Vector3(xb, y_p - 0.22, sz1), 0.20, 0.42, m)
	RemonteeKit.boite_en(py, Vector3(2.0 * xb - 0.4, 0.03, 1.9), Vector3(0, y_p + 0.01, 0), "caillebotis")
	for sz2 in [-1.0, 1.0]:
		for h in [0.55, 1.05]:
			RemonteeKit.barre(py, Vector3(-xb + 0.5, y_p + h, sz2), Vector3(xb - 0.5, y_p + h, sz2), 0.022, m, 5)
		for k in range(8):
			var xg: float = lerpf(-xb + 0.5, xb - 0.5, k / 7.0)
			RemonteeKit.barre(py, Vector3(xg, y_p, sz2), Vector3(xg, y_p + 1.05, sz2), 0.022, m, 5)
	# flèche effilée, sur le A de l'amont, et ses échelons
	for t in range(4):
		var u0: float = t / 4.0
		var y0: float = lerpf(y_p, 25.0 + yc - 20.0, u0)
		var y1: float = lerpf(y_p, 25.0 + yc - 20.0, (t + 1) / 4.0)
		var c: float = lerpf(1.05, 0.55, (t + 0.5) / 4.0)
		RemonteeKit.boite_en(py, Vector3(c, y1 - y0, c * 0.62), Vector3(0, (y0 + y1) * 0.5, -0.95), m)
	for ke in range(18):
		var ye: float = y_p + 0.3 + ke * 0.33
		RemonteeKit.barre(py, Vector3(-0.17, ye, -1.33), Vector3(0.17, ye, -1.33), 0.014, "galva_pylone", 4)
	# mât d'instruments, sur le A de l'aval : caisson, petite cage, tige
	RemonteeKit.boite_en(py, Vector3(0.62, 3.1, 0.5), Vector3(0, y_p + 1.55, 0.95), m)
	RemonteeKit.boite_en(py, Vector3(1.3, 0.06, 0.9), Vector3(0, y_p + 3.1, 0.95), m)
	for sx2 in [-0.6, 0.6]:
		for h2 in [0.5, 1.0]:
			RemonteeKit.barre(py, Vector3(sx2, y_p + 3.1 + h2, 0.6), Vector3(sx2, y_p + 3.1 + h2, 1.3), 0.018, m, 4)
		for zz in [0.6, 1.3]:
			RemonteeKit.barre(py, Vector3(sx2, y_p + 3.1, zz), Vector3(sx2, y_p + 4.1, zz), 0.018, m, 4)
	RemonteeKit.cylindre(py, 0.05, 0.03, 2.2, Transform3D(Basis.IDENTITY, Vector3(0, y_p + 4.2, 0.95)), "cabine_blanche", 8)
	for sx3 in [-1.0, 1.0]:
		# potence oblique, sa poulie et son hauban
		var pp: Vector3 = Vector3(sx3 * (x0 + 0.15), y_p + 2.9, 0.0)
		RemonteeKit.poutre(py, Vector3(sx3 * 0.5, y_p + 0.1, 0.0), pp, 0.16, 0.16, m)
		RemonteeKit.boite_en(py, Vector3(0.34, 0.36, 0.26), pp, m)
		RemonteeKit.barre(py, pp, Vector3(sx3 * 0.3, y_p + 3.6, -0.9), 0.015, "acier_noir", 4)
		# sabot : gorge et joue noires, galets du tracteur ; il tient à la tête par des bras et deux contrefiches
		var s: Node3D = sabot(py, sx3, yc, "noir_mat", 0.62, 0.13, 0.42, LigneRemontee.DY_PORTEUR_PULSE)
		for z in [-ls * 0.42, -ls * 0.2, 0.0, ls * 0.2, ls * 0.42]:
			var a: Vector3 = s.transform * Vector3(-sx3 * 0.24, -0.45 - maxf(py.deviation, 0.004) / ls * z * z * 0.5, z)
			var q: Vector3 = Vector3(sx3 * 0.6, minf(a.y - 0.1, y_p - 0.3), clampf(a.z, -1.0, 1.0))
			RemonteeKit.poutre(py, a, q, 0.15, 0.18, m)
			if z > 0.0:
				# (du milieu du bras, et non du sabot : le coin du toit des cabines y passait à 20 cm dedans)
				RemonteeKit.poutre(py, a.lerp(q, 0.5), Vector3(sx3 * 0.7, y_a - 2.4, 1.05), 0.12, 0.12, m)
		# contrepoids du porteur de cette voie : massif entre ses guides, ses deux câbles, la poulie de renvoi en tête
		var y_m: float = 1.9
		RemonteeKit.boite_en(py, Vector3(0.85, 2.9, 1.3), Vector3(sx3 * 0.52, y_m, 0.0), "beton")
		for sg in [-0.30, 0.30]:
			RemonteeKit.barre(py, Vector3(sx3 * 0.52, y_m + 1.45, sg), Vector3(sx3 * 0.52, y_p - 0.3, sg), 0.022, "acier_noir", 5)
		RemonteeKit.poutre(py, Vector3(0, py._sol(0.0, 0.0) - 0.3, sx3 * 0.55), Vector3(0, y_a, sx3 * 0.55), 0.10, 0.10, m)
	# échelle à crinoline, le long d'une jambe
	var e0: Vector3 = Vector3(-3.75, 0.4, -2.3)
	var e1: Vector3 = Vector3(-0.9, y_p, -1.35)
	for dx in [-0.2, 0.2]:
		RemonteeKit.barre(py, e0 + Vector3(dx, 0, 0), e1 + Vector3(dx, 0, 0), 0.025, "galva_pylone", 5)
	var n: int = int((e1.y - e0.y) / 0.33)
	for k5 in range(n):
		var q5: Vector3 = e0.lerp(e1, float(k5) / n)
		RemonteeKit.barre(py, q5 + Vector3(-0.2, 0, 0), q5 + Vector3(0.2, 0, 0), 0.014, "galva_pylone", 4)


## Ouvrage de compression de Charlannes, devant la gare du bas (photos) : le porteur y devient un rail vert où roulent les
## chariots, cintré de l'horizontale de la gare à la pente de la ligne ; sous le rail, une file de galets blancs tient le
## tracteur en bas. Le tout sur des poteaux de béton entre les deux voies, avec deux grandes poulies vertes et, à hauteur
## des caisses, une bande noire cintrée. z = 0 au nez de la gare, −z vers l'amont ; `cable_y` : tracteur ; `l_amont` : fin
## de la courbe. Tout ce qui porte est du côté de l'axe : la suspente passe dehors. Cotes ESTIMÉES sur photo.
static func _compression_1975(py: PyloneTreillis) -> void:
	var v: String = "vert_pylone_1975"
	var x0: float = py.voie * 0.5
	var fin: float = py.l_amont
	var yp: float = LigneRemontee.DY_PORTEUR_PULSE
	var y := func(d: float, montee: bool) -> float: return float(py.cable_y.call(-d, montee))
	if PyloneTreillis._maillage_galet == null:
		PyloneTreillis._maillage_galet = RollerMesh.build_galet(true)
	for sx in [-1.0, 1.0]:
		var mt: bool = signf(py.x_montee) == sx
		var x: float = sx * x0
		var n: int = int(ceil((fin + 1.6) / 0.5))
		var av: Vector3 = Vector3.ZERO
		var avg: Vector3 = Vector3.ZERO
		for i in range(n + 1):
			var d: float = (fin + 1.6) * i / n
			var u: float = clampf((d - fin) / 1.6, 0.0, 1.0)      # (le bout du rail s'effile sur le porteur)
			var h: float = lerpf(0.20, 0.07, u)
			var p: Vector3 = Vector3(x, float(y.call(d, mt)) + yp - h * 0.5 + 0.01, -d)
			# bande noire, à hauteur du bas des caisses, du côté de l'axe
			var g: Vector3 = Vector3(sx * (x0 - 1.30), float(y.call(d, mt)) - 3.05, -d)
			if i > 0:
				RemonteeKit.poutre(py, av, p, lerpf(0.16, 0.07, u), h, v)
				RemonteeKit.poutre(py, avg, g, 0.05, 0.42, "noir_mat")
			av = p
			avg = g
		var ng: int = int(fin / 0.34)
		for k in range(ng):
			var dg: float = 0.25 + k * 0.34
			var gl: MeshInstance3D = MeshInstance3D.new()
			var r: float = 0.13
			gl.name = "GaletTracteur"
			gl.mesh = PyloneTreillis._maillage_galet
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var kg: float = r / RollerMesh.R_BANDE
			var yg: float = float(y.call(dg, mt)) + 0.017 + r
			gl.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(x, yg, -dg))
			py.add_child(gl)
			py.mobiles.append(gl)
			py._galets.append([gl, sx, r])
			RemonteeKit.cylindre(py, r * 0.8, r * 0.8, 0.012, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x + sx * 0.045, yg, -dg)), "cabine_blanche", 14)
			RemonteeKit.barre(py, Vector3(x, yg, -dg), Vector3(x - sx * 0.16, yg, -dg), 0.02, "acier_noir", 5)
		# longeron du côté de l'axe : il porte le rail et la file de galets par des consoles
		var xl: float = x - sx * 0.62
		var a2: Vector3 = Vector3.ZERO
		var nl: int = maxi(2, int(fin / 1.1))
		for i2 in range(nl + 1):
			var d2: float = fin * i2 / nl
			var yc: float = float(y.call(d2, mt))
			var q: Vector3 = Vector3(xl, yc + 0.16, -d2)
			if i2 > 0:
				RemonteeKit.poutre(py, a2, q, 0.14, 0.24, v)
			a2 = q
			RemonteeKit.poutre(py, q, Vector3(x - sx * 0.10, yc + yp - 0.12, -d2), 0.10, 0.12, v)
			RemonteeKit.poutre(py, q, Vector3(x - sx * 0.17, yc + 0.15, -d2), 0.05, 0.10, v)
	# traverses et poteaux de béton : le premier à console, le dernier penché vers la ligne
	var places: Array = [fin * 0.34, fin * 0.70, fin]
	for k2 in range(3):
		var dp: float = places[k2]
		var yb: float = minf(float(y.call(dp, true)), float(y.call(dp, false))) - 0.02
		RemonteeKit.poutre(py, Vector3(-x0 + 0.55, yb - 0.10, -dp), Vector3(x0 - 0.55, yb - 0.10, -dp), 0.24, 0.26, v)
		for sx2 in [-1.0, 1.0]:
			var xp: float = sx2 * (x0 - 1.95)
			var haut: Vector3 = Vector3(xp, yb - 0.22, -dp)
			var pied: Vector3 = Vector3(xp, 0.0, -dp - (0.0 if k2 < 2 else -0.7))
			pied.y = py._sol(pied.x, pied.z) - 0.5
			RemonteeKit.poutre(py, pied, haut, 0.55, 0.62 if k2 < 2 else 0.9, "beton")
			if k2 == 0:
				RemonteeKit.poutre(py, haut + Vector3(0, -1.5, 0.0), haut + Vector3(0, -0.25, 0.75), 0.5, 0.45, "beton")
			# attaches de la bande noire
			RemonteeKit.poutre(py, Vector3(xp, float(y.call(dp, sx2 == signf(py.x_montee))) - 3.05, -dp), Vector3(sx2 * (x0 - 1.32), float(y.call(dp, sx2 == signf(py.x_montee))) - 3.05, -dp), 0.12, 0.12, v)
	# deux grandes poulies vertes à six bras, entre les voies, sur leur massif ; la petite poulie noire derrière
	var ym: float = float(y.call(0.8, true)) - 1.75
	var dw: float = minf(1.45, fin * 0.34 - 0.9)
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	for sx3 in [-1.0, 1.0]:
		var c: Vector3 = Vector3(sx3 * 0.55, ym, -dw)
		var rr: float = 1.2
		var pa: Vector3 = Vector3.ZERO
		for ka in range(25):
			var an: float = TAU * ka / 24.0
			var pj: Vector3 = c + Vector3(0, cos(an) * rr, sin(an) * rr)
			if ka > 0:
				RemonteeKit.poutre(py, pa, pj, 0.16, 0.10, v)
			pa = pj
		for kb in range(6):
			var ab: float = TAU * kb / 6.0
			RemonteeKit.poutre(py, c, c + Vector3(0, cos(ab) * rr, sin(ab) * rr), 0.06, 0.14, v)
		RemonteeKit.cylindre(py, 0.16, 0.16, 0.24, Transform3D(ax, c), v, 14)
	RemonteeKit.barre(py, Vector3(-0.9, ym, -dw), Vector3(0.9, ym, -dw), 0.07, "acier", 10)
	var sm: float = py._sol(0.0, -dw)
	RemonteeKit.boite_en(py, Vector3(0.7, maxf(ym - 0.1 - sm, 0.4) + 0.5, 0.7), Vector3(0, (ym - 0.1 + sm - 0.5) * 0.5, -dw), "beton")
