class_name CabineDeuxEtages
extends RefCounted
## Cabine de téléphérique à deux niveaux, sa suspente et son chariot (réglage de ligne « cabine » : "deux_etages") :
## la cabine panoramique du grand va-et-vient double de Tarentaise (2003), refaite d'après photos le 30/12/2026.
##
## Lu à la source (reportage technique et fiche du constructeur) : 83 passagers et le cabinier en haut, 119 en bas ;
## 29 000 daN en charge ; douze galets par porteur, chariot sans frein ; tracteur tenu par deux « chapeaux de
## gendarme » ; suspente symétrique, fermée autour des câbles ; embarquement d'un côté, débarquement de l'autre ;
## plancher vitré de 1 407 × 1 207 mm au niveau bas.
## Mesuré dans le relevé laser de l'IGN (LiDAR HD 2025, les quatre cabines à quai des deux gares, à 5 cm près) : profil
## en long (4,8 m au toit, 7,9 m au plancher bas), 4,0 m de large, planchers à 2,43 et 5,20 m sous le toit.
## ESTIMÉ, mis à l'échelle sur trois photos : bas de caisse, axe de la suspente à 4,5 m du toit, chariot de 6,6 m,
## vitrages, portes et bandeaux. Échelle entre les deux niveaux : non vue, ESTIMÉE.
## Masse : 29 000 daN moins 203 personnes de 80 kg, il reste 13 300 kg pour la caisse, la suspente et le chariot.
##
## Repère : celui du véhicule (origine sur l'axe des porteurs, z le long de la ligne, portes sur les faces ±x).
## `t` : profondeur sous le toit ; b(t) : demi-longueur de la caisse à cette profondeur.

const MASSE_VIDE: float = 13300.0
const GALETS_PAR_PORTEUR: int = 12
const Y_TOIT: float = -4.16
const H_CAISSE: float = 5.80
const DEMI_LARGEUR: float = 2.00
## Profondeur des deux planchers sous le toit.
const T_PL_HAUT: float = 2.43
const T_PL_BAS: float = 5.20
const H_ETAGE: float = T_PL_BAS - T_PL_HAUT
## De l'axe de la suspente au centre de gravité du pendule (caisse à vide et suspente). ESTIMÉ.
const LONGUEUR_PENDULE: float = 6.7
const Y_AXE: float = 0.33                 # axe de la suspente, au-dessus de l'axe des porteurs
const R_GORGE: float = 0.17               # galet, au fond de la gorge (joues : 1,28 fois)
const PAS_PAIRES: float = 1.12
const DEMI_PAIRE: float = 0.28
const EP: float = 0.05                    # épaisseur de la paroi
const R_ANGLE: float = 0.10
## Demi-longueur de la caisse selon la profondeur (relevé laser ; galbe lissé).
const PROFIL: Array = [[0.0, 2.42], [0.08, 2.54], [0.36, 2.76], [0.77, 2.95], [1.30, 3.13], [1.85, 3.32], [2.24, 3.45],
	[2.60, 3.58], [3.05, 3.74], [3.60, 3.88], [4.25, 3.95], [4.90, 3.96], [5.40, 3.95]]
const T_JUPE: float = 5.40                # bas des parois ; dessous, le fond cintré, en retrait
## Vantaux de chaque niveau : [t haut, t bas, demi-baie en haut, demi-baie en bas, course].
const PORTES: Array = [[2.88, 5.17, 1.91, 1.91, 1.74], [0.28, 2.40, 1.22, 1.68, 1.40]]
## Plancher vitré (le long de la ligne, en travers).
const VITRE_SOL: Vector2 = Vector2(1.407, 1.207)
const Z_VITRE_SOL: float = -2.45

static var _mats: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func demi_long(t: float) -> float:
	for i in range(1, PROFIL.size()):
		if t <= PROFIL[i][0]:
			return lerpf(PROFIL[i - 1][1], PROFIL[i][1], (t - PROFIL[i - 1][0]) / (PROFIL[i][0] - PROFIL[i - 1][0]))
	return PROFIL[PROFIL.size() - 1][1]


## Plancher d'un niveau (0 : bas, 1 : haut).
static func y_plancher(niveau: int) -> float:
	return Y_TOIT - (T_PL_HAUT if niveau >= 1 else T_PL_BAS)


## Hauteur du porteur au-dessus du quai bas, la cabine à quai.
static func h_cable_gare() -> float:
	return -y_plancher(0)


## Niveau dont le plancher est le plus proche de la hauteur `y` d'un marcheur.
static func niveau_de(y: float) -> int:
	return 1 if y > y_plancher(0) + H_ETAGE * 0.6 else 0


## Abscisses des paires de galets d'une rangée (repère du chariot).
static func z_paires() -> Array:
	var o: Array = []
	for k in range(GALETS_PAR_PORTEUR / 2):
		o.append((k - (GALETS_PAR_PORTEUR / 2 - 1) * 0.5) * PAS_PAIRES)
	return o


# --- maillage de la coque -----------------------------------------------------------

## Matières propres : vitres fumées, presque noires du dehors et claires du dedans (photos), chacune sur sa face.
static func _mat(nom: String) -> Material:
	_verrou.lock()
	var m: Material = _mats.get(nom)
	_verrou.unlock()
	if m != null:
		return m
	match nom:
		"vitre_dehors":
			m = FilPrincipal.copie(RemonteeKit.mat("vitre_teintee"), {"albedo_color": Color(0.035, 0.045, 0.06, 0.66),
				"cull_mode": BaseMaterial3D.CULL_BACK, "metallic": 0.2, "roughness": 0.06})
		"vitre_dedans":
			m = FilPrincipal.copie(RemonteeKit.mat("vitre_teintee"), {"albedo_color": Color(0.22, 0.26, 0.29, 0.16),
				"cull_mode": BaseMaterial3D.CULL_BACK, "metallic": 0.0, "roughness": 0.10})
		_:
			m = RemonteeKit.mat(nom)
	_verrou.lock()
	_mats[nom] = m
	_verrou.unlock()
	return m


## Un sac de triangles par matière.
class Sac:
	extends RefCounted
	var st: Dictionary = {}

	func tri(m: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
		if not st.has(m):
			var s: SurfaceTool = SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[m] = s
		var t: SurfaceTool = st[m]
		var x: Vector3 = (b - a).cross(c - a)
		if x.length_squared() < 1e-12:
			return
		for p in ([a, c, b] if x.dot(n) > 0.0 else [a, b, c]):
			t.set_normal(n)
			t.add_vertex(p)

	func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		tri(m, a, b, c, n)
		tri(m, a, c, d, n)

	func poser(parent: Node3D) -> void:
		for m in st:
			var mesh: ArrayMesh = MeshMerge.valider(st[m])
			if mesh.get_surface_count() == 0:
				continue
			mesh.surface_set_material(0, CabineDeuxEtages._mat(m))
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = mesh
			mi.name = "Coque_" + String(m)
			if String(m).begins_with("vitre"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)


## Panneau plan : `region` moins `trous` (repère u, v posé en `o`), normale `n`. Découpé en bandes verticales entre les
## sommets : chaque bande est pleine un intervalle sur deux.
static func _pan(s: Sac, m: String, o: Vector3, u: Vector3, v: Vector3, n: Vector3, region: PackedVector2Array,
		trous: Array) -> void:
	var xs: PackedFloat64Array = PackedFloat64Array()
	var polys: Array = [region] + trous
	for p in polys:
		for q in p:
			xs.append(q.x)
	xs.sort()
	for i in range(xs.size() - 1):
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 1e-5:
			continue
		var l: Array = []
		for p in polys:
			for k in range(p.size()):
				var a: Vector2 = p[k]
				var b: Vector2 = p[(k + 1) % p.size()]
				if a.x > b.x:
					var w: Vector2 = a
					a = b
					b = w
				if a.x <= x0 + 1e-6 and b.x >= x1 - 1e-6 and b.x - a.x > 1e-6:
					l.append([lerpf(a.y, b.y, (x0 - a.x) / (b.x - a.x)), lerpf(a.y, b.y, (x1 - a.x) / (b.x - a.x))])
		l.sort_custom(func(e: Array, f: Array) -> bool: return e[0] + e[1] < f[0] + f[1])
		for k in range(0, l.size() - 1, 2):
			s.quad(m, o + u * x0 + v * l[k][0], o + u * x1 + v * l[k][1], o + u * x1 + v * l[k + 1][1],
				o + u * x0 + v * l[k + 1][0], n)


## Tranches d'une ouverture (ou d'un bord) : bande de profondeur `n` × `ep` le long du contour ; `sens` : +1 vers le
## dedans du contour (une ouverture), −1 vers le dehors (un bord).
static func _tranche(s: Sac, m: String, o: Vector3, u: Vector3, v: Vector3, n: Vector3, p: PackedVector2Array,
		ep: float, sens: float) -> void:
	var c: Vector2 = Vector2.ZERO
	for q in p:
		c += q / p.size()
	for k in range(p.size()):
		var a: Vector2 = p[k]
		var b: Vector2 = p[(k + 1) % p.size()]
		var e: Vector2 = Vector2(-(b - a).y, (b - a).x).normalized()
		if e.dot(c - (a + b) * 0.5) * sens < 0.0:
			e = -e
		var pa: Vector3 = o + u * a.x + v * a.y
		var pb: Vector3 = o + u * b.x + v * b.y
		s.quad(m, pa, pb, pb - n * ep, pa - n * ep, u * e.x + v * e.y)


static func _vitre(s: Sac, o: Vector3, u: Vector3, v: Vector3, n: Vector3, p: PackedVector2Array) -> void:
	_pan(s, "vitre_dehors", o, u, v, n, p, [])
	_pan(s, "vitre_dedans", o - n * 0.006, u, v, -n, p, [])


## Points [z, −t] d'un contour qui suit le galbe de la caisse à `marge` du bord, de t0 à t1.
static func _galbe(t0: float, t1: float, marge: float) -> PackedVector2Array:
	var o: PackedVector2Array = PackedVector2Array([Vector2(demi_long(t0) - marge, -t0)])
	for e in PROFIL:
		if e[0] > t0 + 0.01 and e[0] < t1 - 0.01:
			o.append(Vector2(e[1] - marge, -float(e[0])))
	o.append(Vector2(demi_long(t1) - marge, -t1))
	return o


static func _miroir(p: PackedVector2Array) -> PackedVector2Array:
	var o: PackedVector2Array = PackedVector2Array()
	for q in p:
		o.append(Vector2(-q.x, q.y))
	return o


## Vitres d'angle d'une grande face : [haute, basse] du côté z+.
static func _vitres_angle() -> Array:
	var h: PackedVector2Array = _galbe(0.37, 2.13, 0.22)
	h.append(Vector2(1.93, -2.13))
	h.append(Vector2(1.37, -0.37))
	var b: PackedVector2Array = _galbe(2.98, 5.02, 0.22)
	# (bord intérieur presque droit, puis un quart de cercle jusqu'au bas, photos)
	for k in range(9):
		var a: float = PI * 0.5 * k / 8.0
		b.append(Vector2(3.52 - 1.08 * sin(a), -4.02 - 1.0 * cos(a)))
	b.append(Vector2(2.36, -2.98))
	return [h, b]


## Baie d'un niveau, et vantail z+ ou z− avec sa vitre.
static func _baie(niv: int) -> PackedVector2Array:
	var p: Array = PORTES[niv]
	return PackedVector2Array([Vector2(-p[2], -p[0]), Vector2(p[2], -p[0]), Vector2(p[3], -p[1]), Vector2(-p[3], -p[1])])


static func _vantail(niv: int) -> Array:
	var p: Array = PORTES[niv]
	var r: PackedVector2Array = PackedVector2Array([Vector2(0.004, -p[0]), Vector2(p[2], -p[0]), Vector2(p[3], -p[1]),
		Vector2(0.004, -p[1])])
	var v: PackedVector2Array
	if niv == 1:
		v = PackedVector2Array([Vector2(0.12, -0.39), Vector2(1.11, -0.39), Vector2(1.53, -2.11), Vector2(0.12, -2.11)])
	else:
		# (vitre basse : elle descend en pointe vers le milieu de la porte)
		v = PackedVector2Array([Vector2(0.13, -3.02), Vector2(1.70, -3.02), Vector2(1.73, -4.18), Vector2(0.13, -4.60)])
	return [r, v]


static func _coque(cab: Node3D) -> void:
	var s: Sac = Sac.new()
	var m: String = "cabine_blanche"
	var w: float = DEMI_LARGEUR
	var va: Array = _vitres_angle()
	# grandes faces
	var g: PackedVector2Array = _galbe(0.08, T_JUPE, R_ANGLE)
	var region: PackedVector2Array = g.duplicate()
	for k in range(g.size() - 1, -1, -1):
		region.append(Vector2(-g[k].x, g[k].y))
	var vitres: Array = [va[0], va[1], _miroir(va[0]), _miroir(va[1])]
	var baies: Array = [_baie(0), _baie(1)]
	for sx in [-1.0, 1.0]:
		var n: Vector3 = Vector3(sx, 0, 0)
		var o: Vector3 = Vector3(sx * w, 0, 0)
		_pan(s, m, o, Vector3.BACK, Vector3.UP, n, region, vitres + baies)
		_pan(s, "blanc_plaque", o - n * EP, Vector3.BACK, Vector3.UP, -n, region, vitres + baies)
		for p in vitres:
			_tranche(s, "noir_mat", o, Vector3.BACK, Vector3.UP, n, p, EP, 1.0)
			_vitre(s, o - n * 0.012, Vector3.BACK, Vector3.UP, n, p)
		for p2 in baies:
			_tranche(s, "peinture_gris", o, Vector3.BACK, Vector3.UP, n, p2, EP, 1.0)
		# joints sombres : arête du cerceau de bout, entre les deux niveaux, bas de caisse
		var oj: Vector3 = o + n * 0.004
		for sz in [-1.0, 1.0]:
			for k in range(g.size() - 1):
				var a: Vector2 = g[k]
				var b: Vector2 = g[k + 1]
				s.quad("noir_mat", oj + Vector3(0, a.y, sz * a.x), oj + Vector3(0, b.y, sz * b.x),
					oj + Vector3(0, b.y, sz * (b.x - 0.035)), oj + Vector3(0, a.y, sz * (a.x - 0.035)), n)
		for pj in baies:
			for sz4 in [-1.0, 1.0]:
				s.quad("peinture_anthracite", oj + Vector3(0, pj[1].y, sz4 * pj[1].x), oj + Vector3(0, pj[2].y, sz4 * pj[2].x),
					oj + Vector3(0, pj[2].y, sz4 * (pj[2].x + 0.035)), oj + Vector3(0, pj[1].y, sz4 * (pj[1].x + 0.035)), n)
		for tj in [[2.44, 0.055], [2.80, 0.025], [5.33, 0.065]]:
			var bz: float = demi_long(tj[0]) - R_ANGLE
			s.quad("noir_mat", oj + Vector3(0, -tj[0], -bz), oj + Vector3(0, -tj[0], bz),
				oj + Vector3(0, -tj[0] - tj[1], bz), oj + Vector3(0, -tj[0] - tj[1], -bz), n)
	# bouts galbés : bandes horizontales entre les hauteurs utiles, percées de trois colonnes de vitres
	var ts: PackedFloat64Array = PackedFloat64Array()
	for e in PROFIL:
		if e[0] >= 0.08:
			ts.append(e[0])
	var bandes: Array = [[0.38, 0.50], [0.61, 2.10], [3.10, 3.22], [3.33, 4.96]]
	for b2 in bandes:
		ts.append(b2[0])
		ts.append(b2[1])
	ts.sort()
	var xs: Array = [-w + R_ANGLE, -1.80, -0.65, -0.57, 0.57, 0.65, 1.80, w - R_ANGLE]
	for sz in [-1.0, 1.0]:
		for i in range(ts.size() - 1):
			var t0: float = ts[i]
			var t1: float = ts[i + 1]
			if t1 - t0 < 1e-4:
				continue
			var z0: float = demi_long(t0)
			var z1: float = demi_long(t1)
			var n2: Vector3 = Vector3(0, z1 - z0, t1 - t0).normalized()
			n2.z *= sz
			var ouvert: bool = false
			for b3 in bandes:
				ouvert = ouvert or (t0 >= b3[0] - 1e-4 and t1 <= b3[1] + 1e-4)
			for c in range(xs.size() - 1):
				var p0: Vector3 = Vector3(xs[c], -t0, sz * z0)
				var p1: Vector3 = Vector3(xs[c + 1], -t0, sz * z0)
				var p2b: Vector3 = Vector3(xs[c + 1], -t1, sz * z1)
				var p3: Vector3 = Vector3(xs[c], -t1, sz * z1)
				var d: Vector3 = n2 * EP
				if ouvert and c in [1, 3, 5]:
					var d2: Vector3 = n2 * 0.012
					s.quad("vitre_dehors", p0 - d2, p1 - d2, p2b - d2, p3 - d2, n2)
					s.quad("vitre_dedans", p0 - d2 * 1.5, p1 - d2 * 1.5, p2b - d2 * 1.5, p3 - d2 * 1.5, -n2)
					s.quad("noir_mat", p0, p3, p3 - d, p0 - d, Vector3.RIGHT)
					s.quad("noir_mat", p1, p2b, p2b - d, p1 - d, Vector3.LEFT)
				else:
					s.quad(m, p0, p1, p2b, p3, n2)
					s.quad("blanc_plaque", p0 - d, p1 - d, p2b - d, p3 - d, -n2)
			# angle arrondi entre le bout et la grande face
			for sx2 in [-1.0, 1.0]:
				s.quad("blanc_plaque", Vector3(sx2 * (w - R_ANGLE), -t0, sz * (z0 - EP)), Vector3(sx2 * (w - EP), -t0, sz * (z0 - R_ANGLE)),
					Vector3(sx2 * (w - EP), -t1, sz * (z1 - R_ANGLE)), Vector3(sx2 * (w - R_ANGLE), -t1, sz * (z1 - EP)), Vector3(-sx2, 0, -sz).normalized())
				for k2 in range(4):
					var a0: float = PI * 0.5 * k2 / 4.0
					var a1: float = PI * 0.5 * (k2 + 1) / 4.0
					var q: Array = []
					for e2 in [[a0, z0, t0], [a1, z0, t0], [a1, z1, t1], [a0, z1, t1]]:
						q.append(Vector3(sx2 * (w - R_ANGLE + R_ANGLE * sin(e2[0])), -e2[2], sz * (e2[1] - R_ANGLE + R_ANGLE * cos(e2[0]))))
					var am: float = (a0 + a1) * 0.5
					s.quad(m, q[0], q[1], q[2], q[3], Vector3(sx2 * sin(am), 0.0, sz * cos(am)))
		# ouïes du bas de bout
		for xo in [-1.22, 0.0, 1.22]:
			for ko in range(3):
				var to: float = 5.08 + 0.065 * ko
				var zo: float = demi_long(to) + 0.004
				s.quad("noir_mat", Vector3(xo - 0.50, -to, sz * zo), Vector3(xo + 0.50, -to, sz * zo),
					Vector3(xo + 0.50, -to - 0.022, sz * zo), Vector3(xo - 0.50, -to - 0.022, sz * zo), Vector3(0, 0, sz))
	# toit (chanfrein, tôle, plafond) et dessous (chanfrein, fond percé du plancher vitré)
	var carre: Callable = func(a: float, b: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(-b, -a), Vector2(b, -a), Vector2(b, a), Vector2(-b, a)])
	var ch: Array = [[0.08, demi_long(0.08), w, 0.0, demi_long(0.0), w - 0.10, 1.0]]
	# fond cintré, en retrait sous les parois (photos)
	var fond: Array = [[T_JUPE, 3.95, w], [5.52, 3.91, w - 0.04], [5.63, 3.81, w - 0.13], [5.72, 3.64, w - 0.28], [5.78, 3.40, w - 0.50], [H_CAISSE, 3.12, w - 0.75]]
	for kf in range(fond.size() - 1):
		ch.append(fond[kf] + fond[kf + 1] + [-1.0])
	for c4 in ch:
		var ha: Array = [Vector3(c4[2], -c4[0], c4[1]), Vector3(-c4[2], -c4[0], c4[1]), Vector3(-c4[2], -c4[0], -c4[1]), Vector3(c4[2], -c4[0], -c4[1])]
		var hb: Array = [Vector3(c4[5], -c4[3], c4[4]), Vector3(-c4[5], -c4[3], c4[4]), Vector3(-c4[5], -c4[3], -c4[4]), Vector3(c4[5], -c4[3], -c4[4])]
		for k3 in range(4):
			var k4: int = (k3 + 1) % 4
			var hors: Vector3 = ((ha[k3] + ha[k4]) * 0.5 * Vector3(1, 0, 1)).normalized()
			var nc: Vector3 = (hb[k4] - ha[k3]).cross(ha[k4] - ha[k3]).normalized()
			if nc.dot(hors + Vector3(0, 0.5 * c4[6], 0)) < 0.0:
				nc = -nc
			s.quad(m, ha[k3], ha[k4], hb[k4], hb[k3], nc)
	_pan(s, "cabine_blanche", Vector3.ZERO, Vector3.BACK, Vector3.RIGHT, Vector3.UP, carre.call(w - 0.10, demi_long(0.0)), [])
	_pan(s, "blanc_plaque", Vector3(0, -0.12, 0), Vector3.BACK, Vector3.RIGHT, Vector3.DOWN, carre.call(w - EP, demi_long(0.12) - EP), [])
	var trou: PackedVector2Array = carre.call(VITRE_SOL.y * 0.5, VITRE_SOL.x * 0.5)
	for k5 in range(4):
		trou[k5].x += Z_VITRE_SOL
	var of: Vector3 = Vector3(0, -H_CAISSE, 0)
	_pan(s, m, of, Vector3.BACK, Vector3.RIGHT, Vector3.DOWN, carre.call(w - 0.75, 3.12), [trou])
	for zf in [-1.2, 0.0, 1.2, 2.4]:
		s.quad("peinture_gris", of + Vector3(-w + 0.76, -0.003, zf), of + Vector3(w - 0.76, -0.003, zf),
			of + Vector3(w - 0.76, -0.003, zf + 0.025), of + Vector3(-w + 0.76, -0.003, zf + 0.025), Vector3.DOWN)
	# plancher bas, plancher haut (tapis dessus, plafond du niveau bas dessous)
	var opb: Vector3 = Vector3(0, -T_PL_BAS, 0)
	_pan(s, "tapis_fonce", opb, Vector3.BACK, Vector3.RIGHT, Vector3.UP, carre.call(w - EP, demi_long(T_PL_BAS) - EP), [trou])
	_tranche(s, "blanc_plaque", opb, Vector3.BACK, Vector3.RIGHT, Vector3.UP, trou, H_CAISSE - T_PL_BAS, 1.0)
	_pan(s, "vitre_dedans", opb - Vector3(0, 0.004, 0), Vector3.BACK, Vector3.RIGHT, Vector3.UP, trou, [])
	_pan(s, "vitre_dehors", of + Vector3(0, 0.02, 0), Vector3.BACK, Vector3.RIGHT, Vector3.DOWN, trou, [])
	_pan(s, "tapis_fonce", Vector3(0, -T_PL_HAUT, 0), Vector3.BACK, Vector3.RIGHT, Vector3.UP, carre.call(w - EP, demi_long(T_PL_HAUT) - EP), [])
	_pan(s, "blanc_plaque", Vector3(0, -T_PL_HAUT - 0.16, 0), Vector3.BACK, Vector3.RIGHT, Vector3.DOWN, carre.call(w - EP, demi_long(2.59) - EP), [])
	s.poser(cab)


static func _vantaux(v: VehiculeRemontee, cab: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for niv in range(2):
		var p: Array = PORTES[niv]
		var rv: Array = _vantail(niv)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var nd: Node3D = Node3D.new()
				nd.name = "Vantail%s%s%s" % ["Bas" if niv == 0 else "Haut", "P" if sx > 0 else "M", "p" if sz > 0 else "m"]
				cab.add_child(nd)
				var s: Sac = Sac.new()
				var n: Vector3 = Vector3(sx, 0, 0)
				var o: Vector3 = Vector3(sx * (DEMI_LARGEUR - 0.002), 0, 0)
				var u: Vector3 = Vector3(0, 0, sz)
				var ep: float = 0.04
				_pan(s, "cabine_blanche", o, u, Vector3.UP, n, rv[0], [rv[1]])
				_pan(s, "blanc_plaque", o - n * ep, u, Vector3.UP, -n, rv[0], [rv[1]])
				_tranche(s, "caoutchouc", o, u, Vector3.UP, n, rv[0], ep, -1.0)
				_tranche(s, "noir_mat", o, u, Vector3.UP, n, rv[1], ep, 1.0)
				_vitre(s, o - n * 0.012, u, Vector3.UP, n, rv[1])
				# joint central et poignée
				var a: Vector3 = o + n * 0.003
				s.quad("noir_mat", a + Vector3(0, -p[0], 0), a + Vector3(0, -p[1], 0), a + Vector3(0, -p[1], sz * 0.03), a + Vector3(0, -p[0], sz * 0.03), n)
				s.poser(nd)
				v._portes.append([nd, Vector3.ZERO, Vector3(sx * 0.07, 0, sz * p[4])])
				out["%d_%d_%d" % [niv, int(sx), int(sz)]] = nd
	return out


## Aménagement : mains courantes, colonnes, plafonniers, échelle et trappe entre les niveaux, pupitre du cabinier.
static func _interieur(cab: Node3D) -> void:
	var xi: float = DEMI_LARGEUR - EP - 0.09
	for niv in range(2):
		var tp: float = T_PL_BAS if niv == 0 else T_PL_HAUT
		var yp: float = -tp
		var y_pf: float = -T_PL_HAUT - 0.16 if niv == 0 else -0.12
		var zi: float = demi_long(tp - 1.0) - EP - 0.10
		var zb: float = float(PORTES[niv][3]) + 0.12
		for s in [-1.0, 1.0]:
			# (mains courantes coupées au droit des portes ; bouts entiers)
			for sz in [-1.0, 1.0]:
				RemonteeKit.barre(cab, Vector3(s * xi, yp + 1.0, sz * zb), Vector3(s * xi, yp + 1.0, sz * zi), 0.02, "acier", 6)
				RemonteeKit.barre(cab, Vector3(s * xi, yp + 1.0, sz * zb), Vector3(s * (xi + 0.09), yp + 1.0, sz * zb), 0.015, "acier", 5)
			RemonteeKit.barre(cab, Vector3(-xi, yp + 1.0, s * zi), Vector3(xi, yp + 1.0, s * zi), 0.02, "acier", 6)
			# plafonniers en deux lignes, barres de maintien dessous
			RemonteeKit.boite_en(cab, Vector3(0.12, 0.03, 4.2), Vector3(s * 1.0, y_pf - 0.014, 0), "lampe_cabine" if RemonteeKit.COULEURS.has("lampe_cabine") else "blanc_plaque")
			RemonteeKit.barre(cab, Vector3(s * 0.62, y_pf - 0.16, -1.9), Vector3(s * 0.62, y_pf - 0.16, 1.9), 0.018, "acier", 6)
			for zs in [-1.8, 0.0, 1.8]:
				RemonteeKit.barre(cab, Vector3(s * 0.62, y_pf, zs), Vector3(s * 0.62, y_pf - 0.16, zs), 0.012, "acier", 5)
		# colonnes, hors du passage entre les deux portes
		for zc in ([-2.1, 2.1] if niv == 1 else [-1.5, 2.1]):
			RemonteeKit.barre(cab, Vector3(0, yp, zc), Vector3(0, y_pf, zc), 0.022, "acier", 8)
	# cadre du plancher vitré
	var y0: float = -T_PL_BAS + 0.006
	for s2 in [-1.0, 1.0]:
		RemonteeKit.boite_en(cab, Vector3(VITRE_SOL.y + 0.10, 0.012, 0.05), Vector3(0, y0, Z_VITRE_SOL + s2 * (VITRE_SOL.x * 0.5 + 0.025)), "alu_pince")
		RemonteeKit.boite_en(cab, Vector3(0.05, 0.012, VITRE_SOL.x), Vector3(s2 * (VITRE_SOL.y * 0.5 + 0.025), y0, Z_VITRE_SOL), "alu_pince")
	# trappe et échelle entre les deux niveaux, au bout amont opposé au pupitre
	var xt: float = -1.30
	var zt: float = 2.75
	RemonteeKit.boite_en(cab, Vector3(0.72, 0.012, 0.72), Vector3(xt, -T_PL_HAUT + 0.006, zt), "alu_pince")
	RemonteeKit.boite_en(cab, Vector3(0.62, 0.014, 0.62), Vector3(xt, -T_PL_HAUT + 0.008, zt), "tapis_fonce")
	RemonteeKit.boite_en(cab, Vector3(0.72, 0.02, 0.72), Vector3(xt, -T_PL_HAUT - 0.168, zt), "alu_pince")
	for se in [-0.2, 0.2]:
		RemonteeKit.barre(cab, Vector3(xt + se, -T_PL_BAS, zt + 0.42), Vector3(xt + se, -T_PL_HAUT - 0.17, zt + 0.32), 0.018, "alu_pince", 6)
	for ke in range(8):
		var f: float = (ke + 0.6) / 8.0
		var pe: Vector3 = Vector3(xt, lerpf(-T_PL_BAS, -T_PL_HAUT - 0.17, f), zt + lerpf(0.42, 0.32, f))
		RemonteeKit.barre(cab, pe - Vector3(0.2, 0, 0), pe + Vector3(0.2, 0, 0), 0.014, "alu_pince", 5)
	# pupitre du cabinier, niveau haut (reportage : deux écrans, anémomètre, commandes)
	var zp: float = -demi_long(T_PL_HAUT - 0.5) + 0.46
	var yq: float = -T_PL_HAUT
	RemonteeKit.boite_en(cab, Vector3(1.10, 0.92, 0.42), Vector3(-1.15, yq + 0.46, zp), "peinture_gris")
	RemonteeKit.boite(cab, Vector3(1.14, 0.04, 0.50), Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(-1.15, yq + 0.97, zp + 0.02)), "peinture_anthracite")
	for xe in [-1.45, -1.10]:
		RemonteeKit.boite(cab, Vector3(0.30, 0.20, 0.03), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(xe, yq + 1.14, zp - 0.16)), "noir_mat")
	for kb in range(6):
		RemonteeKit.cylindre(cab, 0.014, 0.014, 0.03, Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(-1.5 + 0.12 * kb, yq + 0.985, zp + 0.10)), ["vert_quai", "rouge_quai", "jaune_securite"][kb % 3] if RemonteeKit.COULEURS.has("vert_quai") else "jaune_securite", 8)


## Dessus du toit : traverses de la suspente, passerelle et garde-corps, échelle du chariot, coffre, antenne.
static func _toit(cab: Node3D) -> void:
	for sz in [-1.0, 1.0]:
		RemonteeKit.boite_en(cab, Vector3(3.0, 0.14, 0.16), Vector3(0, 0.10, sz * 1.88), "galva_pylone")
		RemonteeKit.boite_en(cab, Vector3(0.12, 0.10, 3.8), Vector3(sz * 1.37, 0.09, 0), "galva_pylone")
	RemonteeKit.boite_en(cab, Vector3(0.80, 0.04, 2.6), Vector3(0, 0.30, 0), "galva")
	for zq in [-1.25, 1.25]:
		RemonteeKit.boite_en(cab, Vector3(0.80, 0.26, 0.06), Vector3(0, 0.15, zq), "galva_pylone")
	for sx in [-1.0, 1.0]:
		for y in [0.80, 1.30]:
			RemonteeKit.barre(cab, Vector3(sx * 0.40, y, -1.28), Vector3(sx * 0.40, y, 1.28), 0.018, "galva", 6)
		for z in [-1.28, -0.43, 0.43, 1.28]:
			RemonteeKit.barre(cab, Vector3(sx * 0.40, 0.30, z), Vector3(sx * 0.40, 1.30, z), 0.018, "galva", 6)
	for y2 in [0.80, 1.30]:
		RemonteeKit.barre(cab, Vector3(-0.40, y2, 1.28), Vector3(0.40, y2, 1.28), 0.018, "galva", 6)
	RemonteeKit.boite_en(cab, Vector3(0.45, 0.34, 0.70), Vector3(0.82, 0.32, 0.55), "blanc_plaque")
	RemonteeKit.boite_en(cab, Vector3(0.36, 0.24, 0.50), Vector3(-0.84, 0.27, -0.60), "blanc_plaque")
	RemonteeKit.boite_en(cab, Vector3(0.62, 0.05, 0.62), Vector3(-0.95, 0.03, 1.15), "galva")          # trappe du toit
	# antenne râteau, tournée vers la gare
	RemonteeKit.barre(cab, Vector3(-1.15, 0.05, -1.45), Vector3(-1.15, 1.25, -1.45), 0.018, "galva", 6)
	RemonteeKit.barre(cab, Vector3(-1.15, 1.20, -1.95), Vector3(-1.15, 1.20, -0.95), 0.012, "galva", 5)
	for ka in range(6):
		var za: float = -1.92 + 0.18 * ka
		RemonteeKit.barre(cab, Vector3(-1.15, 1.05 + 0.01 * ka, za), Vector3(-1.15, 1.35 - 0.01 * ka, za), 0.006, "galva", 4)


## Suspente : deux A, un de chaque côté des câbles, de l'axe du chariot aux quatre pieds sur le toit ; mât d'échelle au
## milieu, sous les câbles. `v` : elle balance avec la caisse.
static func _suspente(v: VehiculeRemontee) -> void:
	var g: String = "galva_pylone"
	for sx in [-1.0, 1.0]:
		var tete: Vector3 = Vector3(sx * 0.84, Y_AXE, 0)
		# flasque de tête : disque de l'axe et gousset
		RemonteeKit.cylindre(v, 0.24, 0.24, 0.16, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), tete), g, 20)
		RemonteeKit.cylindre(v, 0.11, 0.11, 0.24, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), tete), "acier", 16)
		RemonteeKit.boite_en(v, Vector3(0.12, 0.62, 0.40), tete + Vector3(0, -0.34, 0), g)
		# barre du A, qui porte la traverse sous les câbles
		RemonteeKit.boite_en(v, Vector3(0.14, 0.18, 1.10), Vector3(sx * 0.98, -0.98, 0), g)
		for sz in [-1.0, 1.0]:
			var a: Vector3 = tete + Vector3(0, -0.20, sz * 0.12)
			var b: Vector3 = Vector3(sx * 1.36, Y_TOIT + 0.16, sz * 1.88)
			RemonteeKit.poutre(v, a, b, 0.17, 0.20, g, Vector3.RIGHT)
			# platine boulonnée à mi-jambe, chape du pied
			var c: Vector3 = a.lerp(b, 0.60)
			RemonteeKit.poutre(v, c - (b - a).normalized() * 0.03, c + (b - a).normalized() * 0.03, 0.27, 0.30, g, Vector3.RIGHT)
			RemonteeKit.boite_en(v, Vector3(0.28, 0.20, 0.34), b + Vector3(0, -0.02, 0), g)
			RemonteeKit.cylindre(v, 0.05, 0.05, 0.36, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), b), "acier", 10)
	# traverse basse et V blanc sous les câbles : la suspente fait le tour des câbles
	RemonteeKit.boite_en(v, Vector3(1.96, 0.20, 0.24), Vector3(0, -0.98, 0), g)
	for sx2 in [-1.0, 1.0]:
		RemonteeKit.poutre(v, Vector3(sx2 * 0.78, -0.30, 0), Vector3(sx2 * 0.10, -0.90, 0), 0.12, 0.10, "cabine_blanche", Vector3.BACK)
	# mât et échelle d'accès au chariot
	for xm in [-0.20, 0.20]:
		RemonteeKit.barre(v, Vector3(xm, -1.05, 0.0), Vector3(xm, Y_TOIT + 0.30, 0.0), 0.045, "peinture_anthracite", 8)
	for k in range(9):
		var y: float = -1.25 - 0.29 * k
		RemonteeKit.barre(v, Vector3(-0.20, y, 0.0), Vector3(0.20, y, 0.0), 0.014, "galva", 5)


## Tôle ajourée d'une demi-rampe : profil haut au milieu, bas au bout, percé de trous ronds.
static func _joue(p: Node3D, x: float, sz: float) -> void:
	var s: Sac = Sac.new()
	var r: PackedVector2Array = PackedVector2Array([Vector2(0.10, 0.56), Vector2(0.36, 0.63), Vector2(2.15, 0.55),
		Vector2(2.92, 0.37), Vector2(2.92, 0.22), Vector2(0.32, 0.22), Vector2(0.10, 0.25)])
	var trous: Array = []
	for c in [[0.80, 0.43, 0.092], [1.25, 0.42, 0.087], [1.68, 0.41, 0.080], [2.10, 0.38, 0.070]]:
		var t: PackedVector2Array = PackedVector2Array()
		for k in range(10):
			t.append(Vector2(c[0] + c[2] * cos(TAU * k / 10.0 + 0.1), c[1] + c[2] * sin(TAU * k / 10.0 + 0.1)))
		trous.append(t)
	var u: Vector3 = Vector3(0, 0, sz)
	for f in [-1.0, 1.0]:
		_pan(s, "galva_pylone", Vector3(x + f * 0.012, 0, 0), u, Vector3.UP, Vector3(f, 0, 0), r, trous)
	_tranche(s, "galva_pylone", Vector3(x + 0.012, 0, 0), u, Vector3.UP, Vector3.RIGHT, r, 0.024, -1.0)
	s.poser(p)


## Chariot : deux demi-rampes articulées sur l'axe de la suspente ; sur chaque porteur, trois paires de galets par
## demi-rampe, chaque paire sur son petit balancier.
static func _chariot(v: VehiculeRemontee, ch: Node3D) -> void:
	var rc: float = 0.0375
	var xr: float = VehiculeRemontee.E_PORTEURS_TPH * 0.5
	var yg: float = R_GORGE + rc
	for sx in [-1.0, 1.0]:
		for z in z_paires():
			var pg: Node3D = v._paire_tph(ch, sx * xr, z, DEMI_PAIRE)
			for sj in [-1.0, 1.0]:
				v._galet_tph(pg, Vector3(0, yg, sj * DEMI_PAIRE), R_GORGE)
				RemonteeKit.cylindre(pg, 0.03, 0.03, 0.22, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, yg, sj * DEMI_PAIRE)), "acier", 8)
			for sf in [-1.0, 1.0]:
				RemonteeKit.boite_en(pg, Vector3(0.02, 0.14, 0.70), Vector3(sf * 0.105, yg + 0.02, 0), "galva_pylone")
			RemonteeKit.cylindre(pg, 0.035, 0.035, 0.30, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, yg + 0.06, 0)), "acier", 8)
	v._demi_tph.clear()
	for sz in [-1.0, 1.0]:
		var d: Node3D = Node3D.new()
		d.name = "DemiRampe" + ("Aval" if sz > 0 else "Amont")
		d.set_meta("sz", sz)
		ch.add_child(d)
		v._demi_tph.append(d)
		for sx2 in [-1.0, 1.0]:
			for f in [-1.0, 1.0]:
				_joue(d, sx2 * xr + f * 0.135, sz)
				# œil de la demi-rampe, passé sur l'axe de la suspente
				RemonteeKit.cylindre(d, 0.17, 0.17, 0.05, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx2 * xr + f * (0.135 + 0.027 * sz), Y_AXE, 0)), "galva_pylone", 18)
			# dessus de caisson et chape sur l'axe
			RemonteeKit.boite(d, Vector3(0.28, 0.02, 1.80), Transform3D(Basis(Vector3.RIGHT, sz * 0.05), Vector3(sx2 * xr, 0.592, sz * 1.25)), "galva_pylone")
			RemonteeKit.boite_en(d, Vector3(0.10, 0.12, 0.12), Vector3(sx2 * xr, 0.67, sz * 0.60), "cabine_blanche")
			RemonteeKit.boite_en(d, Vector3(0.10, 0.10, 0.12), Vector3(sx2 * xr, 0.63, sz * 1.90), "cabine_blanche")
		for zt in [0.84, 2.1]:
			RemonteeKit.cylindre(d, 0.05, 0.05, 0.70, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.45, sz * zt)), "acier", 10)
	# axe de la suspente en travers du chariot
	RemonteeKit.cylindre(ch, 0.085, 0.085, 1.74, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, Y_AXE, 0)), "acier", 14)
	# attache du tracteur : deux « chapeaux de gendarme » pendus aux porteurs du chariot, le câble y passe en arc
	var yt: float = -Telepherique.Y_TRACTEUR_TPH
	RemonteeKit.boite_en(ch, Vector3(0.16, Y_AXE - yt, 0.22), Vector3(0, (Y_AXE + yt) * 0.5, 0), "galva_pylone")
	for sz3 in [-1.0, 1.0]:
		var pts: PackedVector3Array = PackedVector3Array()
		for k in range(9):
			var q: float = -1.0 + 0.25 * k
			pts.append(Vector3(0, yt - 0.035 + 0.05 * (1.0 - q * q), sz3 * 0.42 + q * 0.30))
		RemonteeKit.tube(ch, pts, 0.045, "acier", 8)
		RemonteeKit.boite_en(ch, Vector3(0.09, 0.14, 0.30), Vector3(0, yt + 0.09, sz3 * 0.42), "galva_pylone")
		RemonteeKit.boite_en(ch, Vector3(0.07, 0.10, 0.36), Vector3(0, yt + 0.12, sz3 * 0.20), "galva_pylone")


## Pose des balanciers (repère du chariot), puis des demi-rampes : chacune suit la droite de ses paires de galets.
static func articuler(v: VehiculeRemontee, poses: Array) -> void:
	for d in v._demi_tph:
		var sz: float = float((d as Node3D).get_meta("sz"))
		var n: float = 0.0
		var mz: float = 0.0
		var my: float = 0.0
		var pts: Array = []
		for p in poses:
			var o: Vector3 = (p as Transform3D).origin
			if o.z * sz > 0.0:
				pts.append(o)
				n += 1.0
				mz += o.z
				my += o.y
		if n < 2.0:
			continue
		mz /= n
		my /= n
		var a: float = 0.0
		var b: float = 0.0
		for o2 in pts:
			a += (o2.z - mz) * (o2.y - my)
			b += (o2.z - mz) * (o2.z - mz)
		var pente: float = a / maxf(b, 0.001)
		(d as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, -atan(pente)), Vector3(0, my - pente * mz, 0))


## Inscriptions (LogosRemontees, dessins propres au jeu) : un nom de domaine par vantail du niveau bas, trois noms sur
## le bandeau de chaque bout (photo d'août 2022).
static func _inscriptions(cab: Node3D, vantaux: Dictionary) -> void:
	if not ResourceLoader.exists("res://scripts/logos_remontees.gd"):
		return
	var logos: GDScript = load("res://scripts/logos_remontees.gd")
	if not logos.existe("paradiski_2022_noir"):
		return
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			logos.poser(vantaux["0_%d_%d" % [int(sx), int(sz)]], "paradiski_2022_noir", Vector3(sx * (DEMI_LARGEUR - 0.002), -4.88, sz * 0.97), Vector3(sx, 0, 0), 1.60)
	for sz2 in [-1.0, 1.0]:
		var t: float = 2.60
		var n: Vector3 = Vector3(0, 0.358, sz2).normalized()
		var g: Array = []
		var k: int = 0
		for l in ["arcs_noir", "peisey_noir", "plagne_ligne_noir"]:
			# (de gauche à droite pour qui regarde le bout)
			g.append([l, Vector3(sz2 * (-1.22 + 1.22 * k), -t, sz2 * demi_long(t)) + n * 0.004, n, logos.largeur_dans(l, 0.94, 1.0, 0.40)])
			k += 1
		logos.poser_groupe(cab, g)


## Tout le véhicule (VehiculeRemontee._cabine_tph).
static func construire(v: VehiculeRemontee) -> void:
	v.pivot = Vector3(0, Y_AXE, 0)
	var ch: Node3D = Node3D.new()
	ch.name = "Pince"
	v.add_child(ch)
	_chariot(v, ch)
	_suspente(v)
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, Y_TOIT, 0)
	v.add_child(cab)
	_coque(cab)
	var vt: Dictionary = _vantaux(v, cab)
	_interieur(cab)
	_toit(cab)
	_inscriptions(cab, vt)


## Passagers de chaque niveau, bas puis haut (reportage). Ce qui est DESSINÉ est moindre en bas : une centaine de
## silhouettes avec leurs skis, sans qu'elles se traversent.
const PLACES: Array = [119, 83]


## Places debout des deux niveaux (119 en bas, 83 en haut), les deux se remplissant ensemble ; hors du pupitre, de
## l'échelle et des colonnes ; le plancher vitré se couvre en dernier.
static func places(dy: float) -> Array:
	var par_niveau: Array = [[], []]
	for niv in range(2):
		var zm: float = demi_long(T_PL_BAS - 1.2 if niv == 0 else T_PL_HAUT - 1.6) - 0.36
		var pz: float = 0.42 if niv == 0 else 0.44
		var nz: int = int(2.0 * zm / pz)
		var nx: int = 6
		var px: float = 0.58
		var fin: Array = []
		for iz in range(nz + 1):
			var z: float = -zm + 2.0 * zm * iz / nz
			for ix in range(nx):
				var x: float = (ix - (nx - 1) * 0.5) * px - 0.17          # (les skis se tiennent du côté x+)
				var pl: Array = [Transform3D(Basis.IDENTITY, Vector3(x, y_plancher(niv) + dy, z)), false]
				if niv == 1 and z < -zm + 0.85 and x < 0.0:
					continue                 # (pupitre et cabinier)
				if niv == 0 and x < -1.0 and absf(z - 3.1) < 0.35:
					continue                 # (échelle)
				if absf(x) < 0.32 and (minf(absf(z - 2.1), absf(z + (1.5 if niv == 0 else 2.1))) < 0.24):
					continue                 # (colonnes)
				if niv == 0 and absf(x) < 0.7 and absf(z - Z_VITRE_SOL) < 0.8:
					fin.append(pl)
				else:
					par_niveau[niv].append(pl)
		par_niveau[niv].append_array(fin)
		par_niveau[niv].resize(mini(par_niveau[niv].size(), PLACES[niv]))
	var out: Array = []
	var n0: int = par_niveau[0].size()
	var n1: int = par_niveau[1].size()
	var k1: int = 0
	for k in range(n0):
		out.append(par_niveau[0][k])
		while k1 < n1 and k1 * n0 < (k + 1) * n1:
			out.append(par_niveau[1][k1])
			k1 += 1
	return out


## Formes de collision (VehiculeRemontee.formes_collision) : planchers, toit, bouts (suivant leur galbe, par niveau),
## parois des portes (coupées portes ouvertes).
static func formes() -> Array:
	var lx: float = 2.0 * (DEMI_LARGEUR - 0.03)
	var f: Array = [[Vector3(lx, 0.10, 5.0), Vector3(0, Y_TOIT - 0.07, 0), false]]
	for niv in range(2):
		var t: float = T_PL_BAS if niv == 0 else T_PL_HAUT
		var y: float = y_plancher(niv)
		var h: float = 2.30 if niv == 1 else H_ETAGE - 0.18
		var b0: float = demi_long(t) - 0.03
		var bm: float = demi_long(t - h * 0.7) - 0.04          # (à hauteur de tête : le bout penche vers le dedans)
		f.append([Vector3(lx, 0.15, 2.0 * b0), Vector3(0, y - 0.075, 0), false])
		for sz in [-1.0, 1.0]:
			f.append([Vector3(lx, h, 0.06), Vector3(0, y + h * 0.5, sz * bm), false])
			f.append([Vector3(0.06, h, 2.0 * b0), Vector3(sz * (DEMI_LARGEUR - 0.02), y + h * 0.5, 0), true])
	return f
