class_name CabineAiguilleRouge
extends RefCounted
## Équipage du téléphérique de l'Aiguille Rouge (constructeur Habegger, 1981 ; caisses habillées de rouge depuis 2018) :
## chariot sur deux porteurs, suspente en portique, caisse à coins arrondis. Livrée finissant par « /arcs70 ».
##
## Cotes MESURÉES dans le relevé laser public (nuage de points classé, trois passages de la cabine en ligne, remis dans
## son repère par sa vitesse) : porteur → toit 6,50 m, toit → bas de caisse 2,55 m, caisse 5,5 × 3,28 m (3,74 m au
## marchepied, sous le quai), porteur → plancher 8,52 m (niveau des quais et des porteurs aux deux gares), nacelle de visite 2,45 m au-dessus du toit, bras à ± 0,80 m au toit et ± 0,58 m au chariot, chariot de
## 4,8 m qui dépasse de 0,9 m le porteur, porteurs à 0,55 m l'un de l'autre. Fenêtres, portes, coins : calage d'une photo
## publique (consultée, non reprise), à 3 cm près. ESTIMÉS : nombre et rayon des galets, frein, dessous, intérieur.
## Repère : axe des porteurs à y = 0, amont vers −z. Rien n'est copié d'une photo ; logo redessiné en traits.

const SUFFIXE: String = "/arcs70"
const Y_TOIT: float = -6.50
const PLANCHER: float = -2.02                  # sous le toit : au-dessus du marchepied
const H_SUSP: float = 5.86                     # (VehiculeRemontee : plancher à −H_SUSP − 0,08 − 2,70 + 0,12)
const E_PORTEURS: float = 0.55
const DEMI_LARGEUR: float = 1.64
const N_PAIRES: int = 4                        # par porteur (8 galets) — ESTIMÉ
const PAS_PAIRES: float = 1.14
const E_GALETS: float = 0.27                   # demi-entraxe des deux galets d'une paire
const R_GALET: float = 0.17
const Z_TIRANT: float = -1.25
const Y_CHAPE: float = -0.30                 # au bas du chariot : tirants presque d'aplomb même dans la pente (photo)
const X_CHAPE: float = 0.76
const MASSE_VIDE: float = 4500.0               # ESTIMÉ

const ZF: float = 2.09                         # bout de la partie plane des flancs
const XF: float = 0.98                         # … des bouts
const R_COIN: float = 0.66
const D_PORTE: float = 0.95                    # largeur d'un vantail
const COURSE: float = 0.92
## Profil de la caisse : hauteur sous le toit, demi-largeur, demi-longueur.
const PROFIL: Array = [[0.0, 1.50, 2.61], [-0.035, 1.585, 2.695], [-0.10, 1.61, 2.72], [-2.04, 1.64, 2.75], [-2.50, 1.65, 2.76],
	[-2.56, 1.60, 2.71]]
const CREME: String = "ar_interieur"
const ROUGE: String = "ar_rouge"
const BLANC: String = "ar_blanc"
const GRIS: String = "ar_gris"
const LISSE: String = "ar_interieur"           # (même matière que l'habillage : pas de dessin de plus)


static func est(teinte: String) -> bool:
	return teinte.ends_with(SUFFIXE)


static func z_paires() -> Array:
	var o: Array = []
	for k in range(N_PAIRES):
		o.append((float(k) - (N_PAIRES - 1) * 0.5) * PAS_PAIRES)
	return o


static func _matieres() -> void:
	RemonteeKit.mat_couleur(ROUGE, Color(0.78, 0.15, 0.085))
	RemonteeKit.mat_couleur(BLANC, Color(0.93, 0.93, 0.92))
	RemonteeKit.mat_couleur(GRIS, Color(0.50, 0.52, 0.535))
	RemonteeKit.mat_couleur(CREME, Color(0.80, 0.81, 0.80))


# --- surfaces de la caisse --------------------------------------------------------------------------------------------

static func _profil(y: float) -> Vector2:
	for i in range(PROFIL.size() - 1):
		if y >= float(PROFIL[i + 1][0]):
			var u: float = clampf((float(PROFIL[i][0]) - y) / (float(PROFIL[i][0]) - float(PROFIL[i + 1][0])), 0.0, 1.0)
			return Vector2(lerpf(PROFIL[i][1], PROFIL[i + 1][1], u), lerpf(PROFIL[i][2], PROFIL[i + 1][2], u))
	return Vector2(PROFIL[-1][1], PROFIL[-1][2])


## Point de la caisse et sa normale. face 0 : flanc sx, t = z ; 1 : coin (sx, sz), t = longueur d'arc depuis le flanc ;
## 2 : bout sz, t = x. `o` : écart vers le dehors.
static func _p(face: int, sx: float, sz: float, t: float, y: float, o: float) -> Array:
	var h: Vector2 = _profil(y)
	if face == 0:
		return [Vector3(sx * (h.x + o), y, t), Vector3(sx, 0, 0)]
	if face == 2:
		return [Vector3(t, y, sz * (h.y + o)), Vector3(0, 0, sz)]
	var a: float = t / R_COIN
	var n: Vector3 = Vector3(sx * cos(a), 0, sz * sin(a))
	return [Vector3(sx * (XF + (h.x - XF) * cos(a)), y, sz * (ZF + (h.y - ZF) * sin(a))) + n * o, n]


## Collecte de triangles par nœud et par matière.
class Tas:
	var st: Dictionary = {}

	func tri(pere: Node3D, m: String, q: Array) -> void:
		var k: Array = [pere, m]
		if not st.has(k):
			var s: SurfaceTool = SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[k] = s
		var a: Vector3 = q[0][0]
		var b: Vector3 = q[1][0]
		var c: Vector3 = q[2][0]
		var g: Vector3 = (b - a).cross(c - a)
		if g.length_squared() < 1e-12:
			return
		var ordre: Array = [q[0], q[2], q[1]] if g.dot(q[0][1] + q[1][1] + q[2][1]) > 0.0 else q
		for v in ordre:
			(st[k] as SurfaceTool).set_normal(v[1])
			(st[k] as SurfaceTool).add_vertex(v[0])

	func quad(pere: Node3D, m: String, a: Array, b: Array, c: Array, d: Array) -> void:
		tri(pere, m, [a, b, c])
		tri(pere, m, [a, c, d])

	func finir(vitres: Array, sans_ombre: Array) -> void:
		for k in st:
			(st[k] as SurfaceTool).index()
			var ta: Array = (st[k] as SurfaceTool).commit_to_arrays()
			if ta.is_empty() or ta[Mesh.ARRAY_VERTEX] == null or (ta[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			# (mêmes champs que les pièces du kit : une matière, un seul dessin après la fusion)
			var nv: int = (ta[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var uv: PackedVector2Array = PackedVector2Array()
			uv.resize(nv)
			ta[Mesh.ARRAY_TEX_UV] = uv
			if (MeshMerge.arrays_boite(Vector3.ONE)[Mesh.ARRAY_TANGENT]) != null:
				var tg: PackedFloat32Array = PackedFloat32Array()
				tg.resize(nv * 4)
				for i in range(nv):
					tg[i * 4] = 1.0
					tg[i * 4 + 3] = 1.0
				ta[Mesh.ARRAY_TANGENT] = tg
			var am: ArrayMesh = MeshMerge.maillage_retenu(ta, RemonteeKit.mat(k[1]))
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = am
			mi.name = "Coque"
			if k[1] in vitres or k[1] in sans_ombre:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(k[0] as Node3D).add_child(mi)


## Panneau sans fenêtre, de t0 à t1 et de y0 (haut) à y1.
static func _plein(tas: Tas, n: Node3D, m: String, face: int, sx: float, sz: float, t0: float, t1: float, y0: float, y1: float, o: float) -> void:
	# (3 mm sous les pièces voisines : sans ce recouvrement, un pointillé clair apparaissait à leur jointure)
	y0 += 0.003
	y1 -= 0.003
	var ys: Array = [y0]
	for r in PROFIL:
		if float(r[0]) < y0 - 0.001 and float(r[0]) > y1 + 0.001:
			ys.append(float(r[0]))
	ys.append(y1)
	var nt: int = 6 if face == 1 else 1
	for i in range(ys.size() - 1):
		for k in range(nt):
			var ta: float = lerpf(t0, t1, float(k) / nt)
			var tb: float = lerpf(t0, t1, float(k + 1) / nt)
			tas.quad(n, m, _p(face, sx, sz, ta, ys[i], o), _p(face, sx, sz, tb, ys[i], o),
				_p(face, sx, sz, tb, ys[i + 1], o), _p(face, sx, sz, ta, ys[i + 1], o))


## Contour d'une fenêtre à coins ronds (dans l'ordre), et le point du bord du panneau en face de chacun.
static func _contour(w: Rect2, r: float, p: Rect2, n_cote: int) -> Array:
	var o: Array = []
	var c: Array = [[w.end.x - r, w.end.y - r, 0.0, p.end.x, p.end.y], [w.position.x + r, w.end.y - r, PI * 0.5, p.position.x, p.end.y],
		[w.position.x + r, w.position.y + r, PI, p.position.x, p.position.y], [w.end.x - r, w.position.y + r, PI * 1.5, p.end.x, p.position.y]]
	for i in range(4):
		for k in range(4):
			var a: float = float(c[i][2]) + PI * 0.5 * k / 3.0
			o.append([Vector2(c[i][0] + r * cos(a), c[i][1] + r * sin(a)), Vector2(c[i][3], c[i][4])])
		if i % 2 == 0:
			# (haut, puis bas : points intermédiaires sur un panneau courbe)
			var j: Array = c[(i + 1) % 4]
			for k2 in range(1, n_cote):
				var x: float = lerpf(c[i][0], j[0], float(k2) / n_cote)
				o.append([Vector2(x, w.end.y if i == 0 else w.position.y), Vector2(x, c[i][4])])
	return o


## Panneau percé d'une fenêtre : tôle, joint noir et vitre.
static func _vitre(tas: Tas, n: Node3D, m: String, face: int, sx: float, sz: float, t0: float, t1: float, y0: float, y1: float,
		w: Rect2, o: float, joint: float, doublure: bool = false) -> void:
	var nc: int = 5 if face == 1 else 1
	var r: float = minf(0.10, w.size.y * 0.3)
	var ct: Array = _contour(w, r, Rect2(t0, y1, t1 - t0, y0 - y1), nc)
	var q = func(v: Vector2, e: float) -> Array: return _p(face, sx, sz, v.x, v.y, e)
	var nb: int = ct.size()
	for i in range(nb):
		var a: Array = ct[i]
		var b: Array = ct[(i + 1) % nb]
		tas.quad(n, m, q.call(a[0], o), q.call(b[0], o), q.call(b[1], o), q.call(a[1], o))
	if doublure:
		return
	# joint : couronne de 32 mm, en saillie de 8 mm
	var ce: Array = _contour(w, r, w, nc)
	var ci: Array = _contour(w.grow(-joint), maxf(r - joint, 0.02), w, nc)
	for i in range(nb):
		var i2: int = (i + 1) % nb
		var e0: Array = q.call(ce[i][0], o + 0.008)
		var e1: Array = q.call(ce[i2][0], o + 0.008)
		tas.quad(n, "caoutchouc", e0, e1, q.call(ci[i2][0], o + 0.008), q.call(ci[i][0], o + 0.008))
	# vitre : bandes verticales
	var xs: Array = []
	var wi: Rect2 = w.grow(-0.01)
	for k in range(nc + 1):
		xs.append(lerpf(wi.position.x, wi.end.x, float(k) / nc))
	for k in range(nc):
		tas.quad(n, "vitre", q.call(Vector2(xs[k], wi.end.y), o - 0.004), q.call(Vector2(xs[k + 1], wi.end.y), o - 0.004),
			q.call(Vector2(xs[k + 1], wi.position.y), o - 0.004), q.call(Vector2(xs[k], wi.position.y), o - 0.004))


## Trait du logo ou bande peinte : ligne brisée (t, y) large de l, découpée par panneau.
static func _trait(tas: Tas, noeud: Callable, face: int, sx: float, sz: float, pts: Array, l: float, m: String) -> void:
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d: Vector2 = (b - a).normalized()
		a -= d * l * 0.3
		b += d * l * 0.3
		var g: Vector2 = d.orthogonal() * l * 0.5
		var poly: PackedVector2Array = PackedVector2Array([a + g, b + g, b - g, a - g])
		for pan in ([[-9.0, -D_PORTE], [-D_PORTE, 0.0], [0.0, D_PORTE], [D_PORTE, 9.0]] if face == 0 else [[-9.0, 9.0]]):
			for ban in [[0.0, -2.04], [-2.04, -2.50]]:
				var cadre: PackedVector2Array = PackedVector2Array([Vector2(pan[0], ban[1]), Vector2(pan[1], ban[1]), Vector2(pan[1], ban[0]), Vector2(pan[0], ban[0])])
				for mo in Geometry2D.intersect_polygons(poly, cadre):
					var tr: PackedInt32Array = Geometry2D.triangulate_polygon(mo)
					var n: Array = noeud.call((float(pan[0]) + float(pan[1])) * 0.5)
					for k in range(0, tr.size(), 3):
						tas.tri(n[0], m, [_p(face, sx, sz, mo[tr[k]].x, mo[tr[k]].y, float(n[1])), _p(face, sx, sz, mo[tr[k + 1]].x, mo[tr[k + 1]].y, float(n[1])),
							_p(face, sx, sz, mo[tr[k + 2]].x, mo[tr[k + 2]].y, float(n[1]))])


static func _arc(a: Vector2, b: Vector2, fleche: float, n: int = 8) -> Array:
	var o: Array = []
	var g: Vector2 = (b - a).orthogonal().normalized() * fleche
	for k in range(n + 1):
		var u: float = float(k) / n
		o.append(a.lerp(b, u) + g * 4.0 * u * (1.0 - u))
	return o


## Triangle à facettes de la station, redessiné : côtés bombés, base arrondie, deux arcs et trois rangs de petits triangles.
static func _logo(c: Vector2, la: float, h: float) -> Array:
	var s: Vector2 = c + Vector2(0, h * 0.5)
	var g: Vector2 = c + Vector2(-la * 0.5, -h * 0.42)
	var d: Vector2 = c + Vector2(la * 0.5, -h * 0.42)
	var cg: Array = _arc(s, g, la * 0.085, 12)
	var cd: Array = _arc(s, d, -la * 0.085, 12)
	var bas: Array = _arc(g, d, h * 0.09, 12)
	var o: Array = [[cg, 1.0], [cd, 1.0], [bas, 1.0]]
	var r1: Array = _arc(cg[2], cd[2], -h * 0.02, 4)
	var r2: Array = _arc(cg[5], cd[5], -h * 0.045, 6)
	var r3: Array = _arc(cg[9], cd[9], -h * 0.06, 9)
	for r in [r1, r2, r3]:
		o.append([r, 0.62])
	for seg in [[cg[2], r2[3]], [cd[2], r2[3]], [cg[5], r3[3]], [r2[3], r3[3]], [r2[3], r3[6]], [cd[5], r3[6]],
			[cg[9], bas[2]], [r3[3], bas[2]], [r3[3], bas[6]], [r3[6], bas[6]], [r3[6], bas[10]], [cd[9], bas[10]]]:
		o.append([seg, 0.5])
	return o


# --- caisse -----------------------------------------------------------------------------------------------------------

static func _caisse(v: VehiculeRemontee) -> void:
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, Y_TOIT, 0)
	v.add_child(cab)
	var tas: Tas = Tas.new()
	var vant: Dictionary = {}
	for sx in [1.0, -1.0]:
		for sz in [-1.0, 1.0]:
			var n: Node3D = Node3D.new()
			n.name = "%s%s" % ["Vantail" if sx > 0.0 else "PorteMiroir", "Avant" if sz < 0.0 else "Arriere"]
			cab.add_child(n)
			vant[Vector2(sx, sz)] = n
			v._portes.append([n, Vector3.ZERO, Vector3(sx * 0.055, 0, sz * COURSE)])
	var ep: float = -0.035                       # habillage intérieur
	var bas: float = float(PROFIL[-1][0])
	for sx in [1.0, -1.0]:
		for sz in [-1.0, 1.0]:
			# panneau fixe du flanc
			var t0: float = minf(sz * D_PORTE, sz * ZF)
			var t1: float = maxf(sz * D_PORTE, sz * ZF)
			var w: Rect2 = Rect2(minf(sz * 1.10, sz * 1.92), -1.56, 0.82, 1.41)
			for dbl in [false, true]:
				var m: String = CREME if dbl else ROUGE
				var o: float = ep if dbl else 0.0
				_vitre(tas, cab, m, 0, sx, sz, t0, t1, -0.10, -1.62, w, o, 0.032, dbl)
				_plein(tas, cab, m, 0, sx, sz, t0, t1, -1.62, PLANCHER if dbl else bas, o)
				if not dbl:
					_plein(tas, cab, m, 0, sx, sz, t0, t1, 0.0, -0.10, o)
				# coin
				var lc: float = R_COIN * PI * 0.5
				_vitre(tas, cab, m, 1, sx, sz, 0.0, lc, -0.10, -1.70, Rect2(0.10, -1.64, lc - 0.20, 1.44), o, 0.032, dbl)
				_plein(tas, cab, m, 1, sx, sz, 0.0, lc, -1.70, PLANCHER if dbl else bas, o)
				if not dbl:
					_plein(tas, cab, m, 1, sx, sz, 0.0, lc, 0.0, -0.10, o)
			# vantail : même peau, 8 mm en avant ; joints sur ses bords
			var n: Node3D = vant[Vector2(sx, sz)]
			var a0: float = minf(sz * 0.006, sz * (D_PORTE - 0.006))
			var a1: float = maxf(sz * 0.006, sz * (D_PORTE - 0.006))
			var wp: Rect2 = Rect2(minf(sz * 0.075, sz * 0.875), -1.56, 0.80, 1.41)
			for dbl in [false, true]:
				var m: String = CREME if dbl else ROUGE
				var o: float = 0.008 + (ep + 0.01 if dbl else 0.0)
				_vitre(tas, n, m, 0, sx, sz, a0, a1, -0.10, -1.62, wp, o, 0.032, dbl)
				_plein(tas, n, m, 0, sx, sz, a0, a1, -1.62, PLANCHER + 0.01, o)
			for yj in [[-0.10, PLANCHER + 0.01]]:
				for tj in [[0.0, 0.010], [D_PORTE - 0.012, D_PORTE - 0.002]]:
					_plein(tas, n, "caoutchouc", 0, sx, sz, minf(sz * tj[0], sz * tj[1]), maxf(sz * tj[0], sz * tj[1]), yj[0], yj[1], 0.013)
			# linteau et bas de caisse de la baie
			_plein(tas, cab, ROUGE, 0, sx, sz, minf(0.0, sz * D_PORTE), maxf(0.0, sz * D_PORTE), 0.0, -0.10, 0.0)
			_plein(tas, cab, ROUGE, 0, sx, sz, minf(0.0, sz * D_PORTE), maxf(0.0, sz * D_PORTE), PLANCHER, bas, 0.0)
			# lisses blanches en travers des vitres, dedans (sur le vantail, elles partent avec lui)
			for yl in [-0.55, -0.83, -1.11, -1.39]:
				var xl: float = sx * (_profil(yl).x - 0.075)
				RemonteeKit.barre(cab, Vector3(xl, yl, sz * (D_PORTE + 0.04)), Vector3(xl, yl, sz * (ZF - 0.02)), 0.008, LISSE, 5)
				RemonteeKit.barre(n, Vector3(xl, yl, sz * 0.05), Vector3(xl, yl, sz * (D_PORTE - 0.05)), 0.008, LISSE, 5)
				var arc: PackedVector3Array = PackedVector3Array()
				for k in range(6):
					arc.append(_p(1, sx, sz, R_COIN * PI * 0.5 * k / 5.0, yl, -0.075)[0])
				RemonteeKit.tube(cab, arc, 0.008, LISSE, 5)
			# barre noire d'accostage : du toit à dessous la caisse, coudée par le marchepied ; anneau de levage au toit
			var pb: PackedVector3Array = PackedVector3Array()
			for y in [0.02, -0.06, -2.02]:
				pb.append(Vector3(sx * (_profil(y).x + 0.028), y, sz * ZF))
			for yx in [[-2.30, 1.888], [-2.50, 1.898], [-2.74, 1.878]]:
				pb.append(Vector3(sx * float(yx[1]), yx[0], sz * ZF))
			for i in range(pb.size() - 1):
				RemonteeKit.poutre(cab, pb[i], pb[i + 1], 0.055, 0.05, "caoutchouc")
			RemonteeKit.boite_en(cab, Vector3(0.10, 0.22, 0.06), Vector3(sx * 1.78, -2.64, sz * (ZF - 0.03)), GRIS)
			RemonteeKit.cylindre(cab, 0.010, 0.010, 0.09, Transform3D(Basis.IDENTITY, Vector3(sx * 1.52, 0.05, sz * ZF)), "acier", 6)
			RemonteeKit.tube(cab, RemonteeKit.arc(Vector3(sx * 1.52, 0.125, sz * ZF), Vector3.BACK, Vector3.UP, 0.035, 0.0, TAU, 10), 0.009, "acier", 5)
	# marchepied incliné le long du flanc, d'une barre d'accostage à l'autre (la caisse, elle, descend droit)
	for sx in [-1.0, 1.0]:
		var pm: Array = [Vector2(1.635, -2.045), Vector2(1.86, -2.30), Vector2(1.87, -2.46), Vector2(1.60, -2.555)]
		for i in range(3):
			var d: Vector2 = (pm[i + 1] - pm[i]).normalized()
			var nr: Vector3 = Vector3(-d.y * sx, d.x, 0.0)
			tas.quad(cab, ROUGE, [Vector3(sx * pm[i].x, pm[i].y, -ZF), nr], [Vector3(sx * pm[i + 1].x, pm[i + 1].y, -ZF), nr],
				[Vector3(sx * pm[i + 1].x, pm[i + 1].y, ZF), nr], [Vector3(sx * pm[i].x, pm[i].y, ZF), nr])
		for sz in [-1.0, 1.0]:
			var nz: Vector3 = Vector3(0, 0, sz)
			tas.quad(cab, ROUGE, [Vector3(sx * pm[0].x, pm[0].y, sz * ZF), nz], [Vector3(sx * pm[1].x, pm[1].y, sz * ZF), nz],
				[Vector3(sx * pm[2].x, pm[2].y, sz * ZF), nz], [Vector3(sx * pm[3].x, pm[3].y, sz * ZF), nz])
	for sz in [-1.0, 1.0]:
		for dbl in [false, true]:
			var m: String = CREME if dbl else ROUGE
			var o: float = ep if dbl else 0.0
			# bout : vasistas à deux battants, grande vitre
			_vitre(tas, cab, m, 2, 1.0, sz, -XF, XF, -0.10, -0.485, Rect2(-0.85, -0.45, 1.70, 0.29), o, 0.026, dbl)
			_vitre(tas, cab, m, 2, 1.0, sz, -XF, XF, -0.485, -1.62, Rect2(-0.85, -1.57, 1.70, 1.05), o, 0.032, dbl)
			_plein(tas, cab, m, 2, 1.0, sz, -XF, XF, -1.62, PLANCHER if dbl else bas, o)
			if not dbl:
				_plein(tas, cab, m, 2, 1.0, sz, -XF, XF, 0.0, -0.10, o)
		_plein(tas, cab, GRIS, 2, 1.0, sz, -0.025, 0.025, -0.17, -0.44, 0.012)
		for sx in [-1.0, 1.0]:
			# (nervures de part et d'autre du bout)
			var pn: PackedVector3Array = PackedVector3Array()
			for y in [-0.03, -2.04, -2.30, -2.45]:
				pn.append(Vector3(sx * (XF + 0.01), y, sz * (_profil(y).y + 0.006)))
			for i in range(3):
				RemonteeKit.poutre(cab, pn[i], pn[i + 1], 0.05, 0.03, ROUGE)
		for yl in [-0.83, -1.11, -1.39]:
			RemonteeKit.barre(cab, Vector3(-XF, yl, sz * (_profil(yl).y - 0.075)), Vector3(XF, yl, sz * (_profil(yl).y - 0.075)), 0.008, LISSE, 5)
	# toit légèrement bombé, fond, plancher, plafond
	for couche in [[0.0, 0.035, GRIS, Vector3.UP, 0.0], [bas, 0.0, "peinture_anthracite", Vector3.DOWN, 0.0], [PLANCHER, 0.0, "tapis_fonce", Vector3.UP, 0.05], [-0.095, 0.0, CREME, Vector3.DOWN, 0.04]]:
		var y: float = couche[0]
		var tour: Array = []
		for sq in [[1.0, 1.0], [-1.0, 1.0], [-1.0, -1.0], [1.0, -1.0]]:
			for k in range(7):
				var kk: int = k if float(sq[0]) * float(sq[1]) > 0.0 else 6 - k
				var pt: Vector3 = _p(1, sq[0], sq[1], R_COIN * PI * 0.5 * kk / 6.0, y, -float(couche[4]))[0]
				tour.append([pt, couche[3]])
		var mil: Array = [Vector3(0, y + float(couche[1]), 0), couche[3]]
		for i in range(tour.size()):
			tas.tri(cab, couche[2], [mil, tour[i], tour[(i + 1) % tour.size()]])
	_livree(tas, cab, vant, v.miroir)
	_dedans(cab)
	tas.finir(["vitre"], [BLANC])


static func _livree(tas: Tas, cab: Node3D, vant: Dictionary, miroir: bool) -> void:
	for sx in [1.0, -1.0]:
		var ou = func(t: float) -> Array:
			return [vant[Vector2(sx, signf(t))], 0.020] if absf(t) < D_PORTE else [cab, 0.012]
		for e in _logo(Vector2(0.0, -1.085), 1.86, 1.86):
			_trait(tas, ou, 0, sx, 1.0, e[0], 0.066 * float(e[1]), BLANC)
		# « LES » sur le coin, « ARCS / Paradiski » sur le panneau de gauche (vu du dehors)
		var g: float = sx * 1.0                   # sens : la gauche du spectateur est vers +z sur le flanc x+
		_mot(cab, "ARCS", 0, sx, g, g * 1.49, -1.72, 0.185, true, miroir, 0.92)
		_mot(cab, "Paradiski", 0, sx, g, g * 1.36, -1.89, 0.115, false, miroir, 0.92)
		_mot(cab, "LES", 1, sx, g, 0.34, -1.78, 0.185, true, miroir, 0.80)
	for sz in [1.0, -1.0]:
		var ici = func(_t: float) -> Array: return [cab, 0.012]
		for e2 in _logo(Vector2(0.0, -0.98), 1.62, 1.50):
			_trait(tas, ici, 2, 1.0, sz, e2[0], 0.056 * float(e2[1]), BLANC)
		_mot(cab, "3226m", 2, 1.0, sz, -sz * 0.73, -2.02, 0.115, true, miroir, 0.92)
		_mot(cab, "L'AIGUILLE ROUGE", 2, 1.0, sz, sz * 0.36, -1.90, 0.098, true, miroir, 0.92)


static func _mot(cab: Node3D, t: String, face: int, sx: float, sz: float, u: float, y: float, h: float, gras: bool, miroir: bool, large: float) -> void:
	var p: Array = _p(face, sx, sz, u, y, 0.019 if face == 1 else 0.014)
	var mi: MeshInstance3D = RemonteeKit.texte_fige(cab, t, 80, h / 60.0, Color(0.93, 0.93, 0.92), HORIZONTAL_ALIGNMENT_CENTER, gras)
	mi.visibility_range_end = 160.0
	mi.position = p[0]
	mi.rotation.y = atan2((p[1] as Vector3).x, (p[1] as Vector3).z)
	mi.scale = Vector3(-large if miroir else large, 1.0, 1.0)


## Aménagement : colonnes, barres de plafond et poignées, éclairage, seuils — ESTIMÉ (seules les lisses se voient de dehors).
static func _dedans(cab: Node3D) -> void:
	for z in [-1.55, 1.55]:
		RemonteeKit.barre(cab, Vector3(0, PLANCHER, z), Vector3(0, -0.10, z), 0.022, LISSE, 8)
	for x in [-0.62, 0.62]:
		RemonteeKit.barre(cab, Vector3(x, -0.36, -2.1), Vector3(x, -0.36, 2.1), 0.016, LISSE, 6)
		for z2 in [-2.05, -0.7, 0.7, 2.05]:
			RemonteeKit.barre(cab, Vector3(x, -0.36, z2), Vector3(x, -0.10, z2), 0.010, LISSE, 5)
		for k in range(8):
			var zk: float = -1.75 + 0.5 * k
			RemonteeKit.boite_en(cab, Vector3(0.012, 0.13, 0.03), Vector3(x, -0.43, zk), "caoutchouc")
			RemonteeKit.boite_en(cab, Vector3(0.02, 0.03, 0.11), Vector3(x, -0.51, zk), "caoutchouc")
	for z3 in [-1.3, 1.3]:
		RemonteeKit.boite_en(cab, Vector3(0.16, 0.035, 1.10), Vector3(0, -0.115, z3), "neon")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(cab, Vector3(0.10, 0.02, 2.0 * D_PORTE - 0.02), Vector3(sx * 1.585, PLANCHER - 0.008, 0), "acier")
	# dessous : châssis en caissons
	for x2 in [-1.1, 0.0, 1.1]:
		RemonteeKit.boite_en(cab, Vector3(0.12, 0.10, 4.6), Vector3(x2, -2.59, 0), "peinture_anthracite")


# --- suspente ---------------------------------------------------------------------------------------------------------

## Tôle découpée dans le plan (z, y), épaisse de e, dont le milieu passe de x0 (en y0) à x1 (en y1).
static func _decoupe(n: Node3D, pts: PackedVector2Array, e: float, y0: float, x0: float, y1: float, x1: float, m: String) -> void:
	var tas: Tas = Tas.new()
	var tr: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	var q = func(w: Vector2, s: float, nr: Vector3) -> Array:
		return [Vector3(lerpf(x0, x1, clampf((w.y - y0) / (y1 - y0), 0.0, 1.0)) + s * e * 0.5, w.y, w.x), nr]
	for s in [-1.0, 1.0]:
		for k in range(0, tr.size(), 3):
			tas.tri(n, m, [q.call(pts[tr[k]], s, Vector3(s, 0, 0)), q.call(pts[tr[k + 1]], s, Vector3(s, 0, 0)), q.call(pts[tr[k + 2]], s, Vector3(s, 0, 0))])
	var horaire: float = -1.0 if Geometry2D.is_polygon_clockwise(pts) else 1.0
	for i in range(pts.size()):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var d: Vector2 = (b - a).normalized() * horaire
		var nr: Vector3 = Vector3(0, -d.x, d.y)
		tas.quad(n, m, q.call(a, -1.0, nr), q.call(a, 1.0, nr), q.call(b, 1.0, nr), q.call(b, -1.0, nr))
	tas.finir([], [])


static func _suspente(v: VehiculeRemontee) -> void:
	var yt: float = Y_TOIT + 0.03
	var y_n: float = Y_TOIT + 2.45               # nacelle de visite
	for sx in [-1.0, 1.0]:
		# bras : caisson, pied évasé en congé sur un longeron de 3 m
		var pts: PackedVector2Array = PackedVector2Array()
		var y_l: float = yt + 0.30
		for sz in [1.0, -1.0]:
			var cote: Array = [Vector2(sz * 1.50, yt), Vector2(sz * 1.50, y_l)]
			for k in range(7):
				var a: float = PI * 0.5 * k / 6.0
				cote.append(Vector2(sz * (0.23 + 0.62 * (1.0 - sin(a))), y_l + 0.62 * (1.0 - cos(a))))
			cote.append(Vector2(sz * 0.20, -0.42))
			cote.append(Vector2(sz * 0.24, -0.25))
			cote.append(Vector2(sz * 0.24, 0.10))
			cote.append(Vector2(sz * 0.12, 0.24))
			if sz < 0.0:
				cote.reverse()
			pts.append_array(PackedVector2Array(cote))
		_decoupe(v, pts, 0.24, Y_TOIT, sx * 0.80, 0.0, sx * 0.58, GRIS)
		RemonteeKit.boite_en(v, Vector3(0.34, 0.03, 3.04), Vector3(sx * 0.80, yt + 0.01, 0), GRIS)
		# axe du bras : bossage et écrou
		RemonteeKit.cylindre(v, 0.15, 0.15, 0.05, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * 0.72, 0, 0)), "galva_sombre", 16)
		RemonteeKit.cylindre(v, 0.07, 0.07, 0.10, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * 0.77, 0, 0)), "galva_sombre", 6)
		RemonteeKit.boite_en(v, Vector3(0.14, 0.20, 0.10), Vector3(sx * 0.80, yt + 0.12, Z_TIRANT), "galva_sombre")
	for z in [-1.42, 1.42]:
		RemonteeKit.boite_en(v, Vector3(1.36, 0.24, 0.12), Vector3(0, yt + 0.13, z), GRIS)
	RemonteeKit.boite_en(v, Vector3(1.36, 0.20, 0.16), Vector3(0, yt + 0.13, 0), GRIS)
	# nacelle : caillebotis sur cadre, garde-corps à deux lisses, trappe côté échelle
	var x_n: float = 0.55
	RemonteeKit.boite_en(v, Vector3(2.0 * x_n, 0.03, 1.70), Vector3(0, y_n, 0.02), "caillebotis")
	for sx2 in [-1.0, 1.0]:
		RemonteeKit.boite_en(v, Vector3(0.05, 0.12, 1.74), Vector3(sx2 * x_n, y_n - 0.03, 0.02), "galva_sombre")
		for z2 in [-0.83, -0.30, 0.34, 0.87]:
			RemonteeKit.barre(v, Vector3(sx2 * x_n, y_n, z2), Vector3(sx2 * x_n, y_n + 1.05, z2), 0.018, "galva_sombre", 6)
		for h in [0.55, 1.05]:
			RemonteeKit.barre(v, Vector3(sx2 * x_n, y_n + h, -0.83), Vector3(sx2 * x_n, y_n + h, 0.87), 0.018, "galva_sombre", 6)
	for z3 in [-0.83, 0.87]:
		RemonteeKit.boite_en(v, Vector3(2.0 * x_n, 0.12, 0.05), Vector3(0, y_n - 0.03, z3), "galva_sombre")
		for h2 in [0.55, 1.05]:
			RemonteeKit.barre(v, Vector3(-x_n, y_n + h2, z3), Vector3(x_n, y_n + h2, z3), 0.018, "galva_sombre", 6)
	# échelle, sur la tranche aval du bras x+, du longeron au chariot
	for sl in [-0.16, 0.16]:
		RemonteeKit.barre(v, Vector3(0.79 + sl, Y_TOIT + 1.05, 0.52), Vector3(0.61 + sl, -0.75, 0.52), 0.018, GRIS, 6)
	for k2 in range(16):
		var u: float = (k2 + 0.5) / 16.0
		var ye: float = lerpf(Y_TOIT + 1.05, -0.75, u)
		var xe: float = lerpf(0.79, 0.61, u)
		RemonteeKit.barre(v, Vector3(xe - 0.16, ye, 0.52), Vector3(xe + 0.16, ye, 0.52), 0.012, GRIS, 5)
		if k2 % 5 == 0:
			RemonteeKit.barre(v, Vector3(xe, ye, 0.52), Vector3(xe, ye, 0.18), 0.014, GRIS, 5)
	# arceau de toit et son câble, en bout amont
	RemonteeKit.tube(v, PackedVector3Array([Vector3(-0.25, yt, -2.05), Vector3(-0.25, yt + 0.42, -2.05), Vector3(-0.18, yt + 0.52, -2.05), Vector3(-0.08, yt + 0.42, -2.05), Vector3(-0.08, yt, -2.05)]), 0.022, GRIS, 6)


# --- chariot ----------------------------------------------------------------------------------------------------------

## Chariot. MESURÉ (LiDAR) : 4,8 m de long, 0,9 m au-dessus du câble, deux porteurs à 0,55 m. ESTIMÉ, faute de photo de
## près : nombre et rayon des galets, forme des balanciers et du châssis, frein, attache du tracteur, chapes des tirants.
static func _chariot(v: VehiculeRemontee) -> void:
	var ch: Node3D = Node3D.new()
	ch.name = "Pince"
	v.add_child(ch)
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var yg: float = R_GALET + 0.025                                   # axe des galets : fond de gorge sur le porteur
	var x_p: float = E_PORTEURS * 0.5
	var zs: Array = z_paires()
	for sx in [-1.0, 1.0]:
		for z in zs:
			var pg: Node3D = v._paire_tph(ch, sx * x_p, z, E_GALETS)
			for sj in [-1.0, 1.0]:
				v._galet_tph(pg, Vector3(0, yg, sj * E_GALETS), R_GALET)
			# balancier : deux flasques en losange aplati, axe au milieu au-dessus des galets
			for sf in [-1.0, 1.0]:
				_decoupe(pg, PackedVector2Array([Vector2(-0.36, yg - 0.06), Vector2(-0.36, yg + 0.05), Vector2(-0.08, yg + 0.24),
					Vector2(0.08, yg + 0.24), Vector2(0.36, yg + 0.05), Vector2(0.36, yg - 0.06)]), 0.016, 0.0, sf * 0.095, 1.0, sf * 0.095, "galva_pylone")
			RemonteeKit.cylindre(pg, 0.040, 0.040, 0.26, Transform3D(ax, Vector3(0, yg + 0.20, 0)), "galva_pylone", 10)
		# palonniers : une poutre pour deux balanciers, au-dessus d'eux
		for sp in [-1.0, 1.0]:
			for sf2 in [-1.0, 1.0]:
				_decoupe(ch, PackedVector2Array([Vector2(sp * PAS_PAIRES - 0.66, yg + 0.15), Vector2(sp * PAS_PAIRES - 0.66, yg + 0.25), Vector2(sp * PAS_PAIRES - 0.12, yg + 0.44),
					Vector2(sp * PAS_PAIRES + 0.12, yg + 0.44), Vector2(sp * PAS_PAIRES + 0.66, yg + 0.25), Vector2(sp * PAS_PAIRES + 0.66, yg + 0.15)]),
					0.018, 0.0, sx * x_p + sf2 * 0.120, 1.0, sx * x_p + sf2 * 0.120, "galva_pylone")
			RemonteeKit.cylindre(ch, 0.05, 0.05, 0.32, Transform3D(ax, Vector3(sx * x_p, yg + 0.45, sp * PAS_PAIRES)), "galva_pylone", 10)
		# flasque extérieur du châssis : descend à l'axe des bras, entre les paires du milieu
		# (deux tôles simples : longeron droit, et patte en trapèze jusqu'à l'axe)
		_decoupe(ch, PackedVector2Array([Vector2(-1.45, yg + 0.40), Vector2(-1.45, yg + 0.56), Vector2(-1.30, yg + 0.64), Vector2(1.30, yg + 0.64), Vector2(1.45, yg + 0.56),
			Vector2(1.45, yg + 0.40)]), 0.030, 0.0, sx * 0.435, 1.0, sx * 0.435, "galva_pylone")
		_decoupe(ch, PackedVector2Array([Vector2(-0.38, yg + 0.41), Vector2(0.38, yg + 0.41), Vector2(0.19, -0.18), Vector2(-0.19, -0.18)]), 0.030, 0.0, sx * 0.435, 1.0, sx * 0.435, "galva_pylone")
		# frein : mâchoires de part et d'autre du porteur, aux deux bouts ; boîtier au-dessus
		for sb in [-1.0, 1.0]:
			for sm in [-1.0, 1.0]:
				RemonteeKit.boite_en(ch, Vector3(0.045, 0.15, 0.32), Vector3(sx * x_p + sm * 0.052, 0.005, sb * 2.30), "peinture_anthracite")
			RemonteeKit.boite_en(ch, Vector3(0.17, 0.16, 0.36), Vector3(sx * x_p, 0.16, sb * 2.30), "peinture_anthracite")
			RemonteeKit.poutre(ch, Vector3(sx * x_p, 0.27, sb * 2.30), Vector3(sx * x_p, yg + 0.40, sb * 1.72), 0.09, 0.07, "galva_pylone")
	# poutre centrale et traverses, au-dessus des porteurs ; axe des bras de part en part
	RemonteeKit.boite_en(ch, Vector3(0.20, 0.26, 2.90), Vector3(0, yg + 0.52, 0), "galva_pylone")
	for z4 in [-1.25, -0.45, 0.45, 1.25]:
		RemonteeKit.boite_en(ch, Vector3(0.84, 0.10, 0.14), Vector3(0, yg + 0.50, z4), "galva_pylone")
	for sx3 in [-1.0, 1.0]:
		RemonteeKit.cylindre(ch, 0.075, 0.075, 0.20, Transform3D(ax, Vector3(sx3 * 0.52, 0, 0)), "galva_pylone", 14)
	# passerelle de visite et lisse, au-dessus de la poutre
	RemonteeKit.boite_en(ch, Vector3(0.62, 0.025, 1.90), Vector3(0, yg + 0.67, 0), "caillebotis")
	# attache du tracteur, au milieu, entre les deux porteurs ; pattes jusqu'à la poutre centrale
	var ytr: float = -Telepherique.Y_TRACTEUR_TPH
	for sb2 in [-1.0, 1.0]:
		RemonteeKit.poutre(ch, Vector3(0, yg + 0.42, sb2 * 0.60), Vector3(0, ytr + 0.05, sb2 * 0.28), 0.10, 0.07, "galva_pylone")
	RemonteeKit.boite_en(ch, Vector3(0.13, 0.14, 0.72), Vector3(0, ytr, 0), "peinture_anthracite")
	for sb3 in [-1.0, 1.0]:
		RemonteeKit.cylindre(ch, 0.030, 0.055, 0.30, Transform3D(Basis(Vector3.RIGHT, sb3 * PI * 0.5), Vector3(0, ytr, sb3 * 0.50)), "galva_pylone", 10)
	# chapes hautes des tirants amortisseurs
	for sx4 in [-1.0, 1.0]:
		RemonteeKit.poutre(ch, Vector3(sx4 * 0.42, yg + 0.50, Z_TIRANT), Vector3(sx4 * (X_CHAPE + 0.05), yg + 0.50, Z_TIRANT), 0.12, 0.12, "galva_pylone")
		RemonteeKit.poutre(ch, Vector3(sx4 * X_CHAPE, yg + 0.50, Z_TIRANT), Vector3(sx4 * X_CHAPE, Y_CHAPE, Z_TIRANT), 0.09, 0.12, "galva_pylone")


## Fabrique tout l'équipage dans `v` (appelé par VehiculeRemontee._cabine_tph).
static func monter(v: VehiculeRemontee) -> void:
	_matieres()
	v.pivot = Vector3.ZERO
	_chariot(v)
	_suspente(v)
	# tirants amortisseurs, côté amont : un tube articulé au toit, une tige articulée au chariot qui y coulisse
	for sx in [-1.0, 1.0]:
		var t: Node3D = Node3D.new()
		t.name = "Tirant%s" % ("P" if sx > 0.0 else "M")
		t.position = Vector3(sx * 0.80, Y_TOIT + 0.17, Z_TIRANT)
		t.set_meta("cmd", "tirant")
		v.add_child(t)
		RemonteeKit.cylindre(t, 0.065, 0.065, 4.40, Transform3D(Basis.IDENTITY, Vector3(0, 2.26, 0)), "galva_sombre", 12)
		RemonteeKit.cylindre(t, 0.082, 0.082, 0.12, Transform3D(Basis.IDENTITY, Vector3(0, 0.22, 0)), "galva_sombre", 12)
		RemonteeKit.cylindre(t, 0.078, 0.078, 0.10, Transform3D(Basis.IDENTITY, Vector3(0, 4.44, 0)), "galva_sombre", 12)
		v._commandes.append(t)
		var g: Node3D = Node3D.new()              # (origine : bout haut de la tige)
		g.name = "Tige%s" % ("P" if sx > 0.0 else "M")
		g.position = t.position + Vector3(0, 6.5, 0)
		g.set_meta("cmd", "tige")
		v.add_child(g)
		RemonteeKit.cylindre(g, 0.032, 0.032, 3.20, Transform3D(Basis.IDENTITY, Vector3(0, -1.60, 0)), "acier", 8)
		v._commandes.append(g)
	_caisse(v)


## Tirants amortisseurs : le tube vise la chape du chariot, la tige y est accrochée (repère de la partie suspendue).
static func suivre(v: VehiculeRemontee) -> void:
	if v._pince == null or v._susp == null:
		return
	var k: Transform3D = v._susp.transform.affine_inverse() * v._pince.transform
	for c in v._commandes:
		var n: Node3D = c
		if n == null or not n.has_meta("cmd"):
			continue
		var sx: float = signf(n.position.x)
		var pied: Vector3 = Vector3(sx * 0.80, Y_TOIT + 0.17, Z_TIRANT)
		var haut: Vector3 = k * Vector3(sx * X_CHAPE, Y_CHAPE, Z_TIRANT)
		var y: Vector3 = (haut - pied).normalized()
		var x: Vector3 = y.cross(Vector3.BACK).normalized()
		n.transform = Transform3D(Basis(x, y, x.cross(y)), pied if String(n.get_meta("cmd")) == "tirant" else haut)
