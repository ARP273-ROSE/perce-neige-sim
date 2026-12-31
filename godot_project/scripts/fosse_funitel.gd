extends RefCounted
## Dedans d'une gare de funitel : la fosse où passent les cabines, le long du quai, et ce qui va avec. Voie, longueur et demi-tour
## viennent de la ligne. Posé seulement là où les câbles plongent sur des roues dressées (RenvoiFunitel). D'après photos (reportages, rien repris) :
## quai en caoutchouc noir alvéolé à bord de tôle, fosse de béton d'un mètre — le dessous de la cabine passe sous le niveau du quai —,
## rail de guidage au ras du bord, garde-corps là où l'on n'embarque pas, passerelle technique au-dessus de l'îlot, avec son échelle,
## loge vitrée du conducteur près de l'entrée des cabines, tubes au néon. Profondeur, largeurs et places : ESTIMÉES sur photos.
## Avant le 30/12/2026, les cabines raclaient un sol plat : leur dessous passait 16 à 22 cm sous le quai et sous la neige.
##
## Repère : celui de l'enveloppe (z depuis le nez vers le fond, x à droite). Deux formes : le U des cabines qui font le tour, ou une
## fosse droite par voie (va-et-vient, gare traversée).

const Renvoi: GDScript = preload("res://scripts/renvoi_funitel.gd")
const PROF: float = 1.0                # m sous le quai
const E_EXT: float = 1.66              # de l'axe des cabines au bord du quai
const E_INT: float = 1.62              # de l'axe au bord de l'îlot
const EVASE: float = 0.22             # m de plus au demi-tour
const DETAILS_JUSQUA: float = 160.0
const L_QUAI: float = 1.9              # largeur du tapis de caoutchouc
const AVANT: float = 4.0               # la fosse mord d'autant sur l'aire devant le nez
const N_ARC: int = 14
const H_GARDE: float = 1.05
const L_LOGE: Vector3 = Vector3(2.1, 2.5, 2.6)


static func active(lg: LigneRemontee, aval: bool) -> bool:
	return lg.trainage == null and Renvoi.voulu(lg)          # (les autres funitels gardent leur quai plat)


## Tout ce qui est creux dans le sol de la gare : fosses des cabines et ouverture au-dessus des roues.
static func creux(lg: LigneRemontee, aval: bool) -> Array:
	return polys(lg, aval) + [Renvoi.contour(aval)]


## Une ligne du bord des fosses, sans ce qui tombe dans l'ouverture (deux côtés parallèles aux voies).
static func _hors(aval: bool, l: PackedVector2Array) -> Array:
	var o: Vector2 = Renvoi.ouverture(aval)
	var r: Array = []
	var c: PackedVector2Array = PackedVector2Array()
	for i in range(l.size()):
		if i > 0 and absf(l[i].x - l[i - 1].x) < 0.01 and minf(l[i].y, l[i - 1].y) < o.x and maxf(l[i].y, l[i - 1].y) > o.y:
			var va: bool = l[i].y > l[i - 1].y
			c.append(Vector2(l[i].x, o.x if va else o.y))
			r.append(c)
			c = PackedVector2Array([Vector2(l[i].x, o.y if va else o.x)])
		c.append(l[i])
	r.append(c)
	return r


static func _droite(lg: LigneRemontee, aval: bool) -> bool:
	return lg.navette() or lg.lien(aval) != null


## Fin d'une fosse droite : au bout du quai du train arrêté, ou de part en part.
static func _z_bout(lg: LigneRemontee, aval: bool) -> float:
	if lg.lien(aval) != null:
		return float(GareFunitel.cotes(lg, aval)["zs"]) + 0.5
	var m: GDScript = LigneRemontee.FunitelMarche
	return m.milieu_quai(lg) + (m.groupe(lg) - 1) * m.ecart(lg) * 0.5 + m.DEMI_CAISSE + 0.45


## Ligne parallèle au chemin des cabines, à `e` de lui vers le dehors (e < 0 : vers l'îlot), de z = z0 à gauche à z = z0 à droite.
static func contour(lg: LigneRemontee, e: float, z0: float) -> PackedVector2Array:
	var r: float = lg.voie * 0.5 + e
	var o: PackedVector2Array = PackedVector2Array([Vector2(-r, z0)])
	for k in range(N_ARC + 1):
		var t: float = PI * (1.0 - float(k) / N_ARC)
		# (au demi-tour, les coins de la caisse débordent : le quai s'écarte)
		var rt: float = r + (EVASE * smoothstep(0.0, 0.35, sin(t)) if e > 0.0 else 0.0)
		o.append(Vector2(rt * cos(t), lg.l_gare + rt * sin(t)))
	o.append(Vector2(r, z0))
	return o


## Surfaces entre l'axe − `ei` et l'axe + `ee` : un U, ou deux rectangles.
static func _bandes(lg: LigneRemontee, aval: bool, ei: float, ee: float, z0: float) -> Array:
	var R: float = lg.voie * 0.5
	if _droite(lg, aval):
		var zb: float = _z_bout(lg, aval) + maxf(ee - E_EXT, 0.0)
		var o: Array = []
		for sx in [-1.0, 1.0]:
			var a: float = minf(sx * (R - ei), sx * (R + ee))
			var b: float = maxf(sx * (R - ei), sx * (R + ee))
			o.append(PackedVector2Array([Vector2(a, z0), Vector2(b, z0), Vector2(b, zb), Vector2(a, zb)]))
		return o
	var u: PackedVector2Array = contour(lg, ee, z0)
	var i: PackedVector2Array = contour(lg, -ei, z0)
	i.reverse()
	u.append_array(i)
	return [u]


static func polys(lg: LigneRemontee, aval: bool) -> Array:
	return _bandes(lg, aval, E_INT, E_EXT, _z_avant(lg, aval))


## Début de la fosse : sur l'aire devant le nez, ou au ras de la façade quand le terrain est déjà plus bas.
static func _z_avant(lg: LigneRemontee, aval: bool) -> float:
	var f: Dictionary = GareFunitel.fiche(lg, aval)
	if f.has("pilotis"):
		return 0.0
	return float(GareFunitel.cotes(lg, aval)["z0"]) if f.has("pied") or f.has("socle") else -AVANT


static func _soustraire(l: Array, trous: Array) -> Array:
	for t in trous:
		var o: Array = []
		for p in l:
			o.append_array(_moins(p, t))
		l = o
	return l


static func _moins(p: PackedVector2Array, t: PackedVector2Array, fois: int = 0) -> Array:
	var r: Array = Geometry2D.clip_polygons(p, t)
	var pleins: Array = r.filter(func(q: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(q))
	if pleins.size() == r.size() or fois > 3:
		return pleins
	# (un trou au milieu : la pièce est fendue par ce trou, puis chaque moitié entaillée)
	var trou: PackedVector2Array = r.filter(func(q: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(q))[0]
	var x: float = 0.0
	for v in trou:
		x += v.x / trou.size()
	var o: Array = []
	for d in [_rect(-1000.0, x, -100000.0, 100000.0), _rect(x, 1000.0, -100000.0, 100000.0)]:
		for q2 in Geometry2D.intersect_polygons(p, d):
			o.append_array(_moins(q2, t, fois + 1))
	return o


static func _croiser(l: Array, m: Array) -> Array:
	var o: Array = []
	for p in l:
		for q in m:
			for r in Geometry2D.intersect_polygons(p, q):
				if not Geometry2D.is_polygon_clockwise(r):
					o.append(r)
	return o


## Triangles du terre-plein (repère de la ligne) sans ce qui couvrirait la fosse : dessin et collision.
static func creuser(lg: LigneRemontee, aval: bool, tri: PackedVector3Array) -> PackedVector3Array:
	if not active(lg, aval):
		return tri
	var L: float = lg.longueur_h()
	var trous: Array = []
	for p in creux(lg, aval):
		var q: PackedVector2Array = PackedVector2Array()
		for v in p:
			q.append(v if aval else Vector2(-v.x, -L - v.y))
		if Geometry2D.is_polygon_clockwise(q):
			q.reverse()
		trous.append(q)
	var o: PackedVector3Array = PackedVector3Array()
	for k in range(0, tri.size(), 3):
		var a: Vector3 = tri[k]
		var b: Vector3 = tri[k + 1]
		var c: Vector3 = tri[k + 2]
		var n: Vector3 = (b - a).cross(c - a)
		if absf(n.y) < 1e-4:
			# (pan d'aplomb : gardé, sauf s'il se dresse dans la fosse)
			var g: Vector2 = Vector2((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0)
			if not trous.any(func(t: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(g, t)):
				o.append_array(PackedVector3Array([a, b, c]))
			continue
		var pl: PackedVector2Array = PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
		if Geometry2D.is_polygon_clockwise(pl):
			pl.reverse()
		if not trous.any(func(t: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(pl, t).is_empty()):
			o.append_array(PackedVector3Array([a, b, c]))
			continue
		for p2 in _soustraire([pl], trous):
			var ix: PackedInt32Array = Geometry2D.triangulate_polygon(p2)
			for j in range(0, ix.size(), 3):
				var t3: Array = []
				for m in range(3):
					var w: Vector2 = p2[ix[j + m]]
					t3.append(Vector3(w.x, a.y - (n.x * (w.x - a.x) + n.z * (w.y - a.z)) / n.y, w.y))
				if ((t3[1] - t3[0]) as Vector3).cross(t3[2] - t3[0]).y * n.y < 0.0:
					t3 = [t3[0], t3[2], t3[1]]
				o.append_array(PackedVector3Array(t3))
	return o


## Mur de façade sous le quai d'une gare au-dessus du sol, du bas `fond` au quai, entaillé aux deux voies jusqu'au fond de la fosse.
static func mur_avant(lg: LigneRemontee, n: Node3D, aval: bool, z0: float, W: float, fond: float, m: String) -> void:
	var o: Vector2 = Vector2(0, -1)
	if not active(lg, aval):
		GareFunitel._bande(n, Vector2(-W, z0), Vector2(W, z0), o, fond, 0.0, {"h": -fond - 0.02, "m": m})
		return
	fond = minf(fond, -PROF - 0.4)
	GareFunitel._bande(n, Vector2(-W, z0), Vector2(W, z0), o, fond, 0.0, {"h": -PROF - fond, "m": m})
	var R: float = lg.voie * 0.5
	for s in [[-W, -R - E_EXT], [-R + E_INT, R - E_INT], [R + E_EXT, W]]:
		GareFunitel._bande(n, Vector2(s[0], z0), Vector2(s[1], z0), o, -PROF, 0.0, {"h": PROF - 0.02, "m": m})


## Boîtes où le relief de la station n'est ni dessiné ni solide (ReliefBuilder.percer_volume), repère du monde.
static func volumes(lg: LigneRemontee, aval: bool) -> Array:
	var f: Dictionary = GareFunitel.fiche(lg, aval)
	if not active(lg, aval) or f.has("pilotis") or GareHaute.voulue(lg, aval):
		return []
	var L: float = lg.longueur_h()
	var v: Array = Renvoi.volume(lg, aval)
	var zv: float = (float(v[1]) + float(v[2])) * 0.5
	var y1: float = 0.3
	var cuve: Transform3D = lg.global_transform * Transform3D(Basis.from_scale(Vector3(float(v[0]) + 0.05, (y1 - float(v[3]) + 0.15) * 0.5, (float(v[2]) - float(v[1])) * 0.5 + 0.05)),
		Vector3(0, lg.terrain(0.0 if aval else L) + (y1 + float(v[3]) - 0.15) * 0.5, zv if aval else -L - zv))
	if f.has("socle"):
		return [cuve]                   # (gare au-dessus du sol : la salle des machines seule y descend)
	var zb: float = (_z_bout(lg, aval) if _droite(lg, aval) else lg.l_gare + lg.voie * 0.5 + E_EXT + EVASE) + 0.16
	var za: float = -0.6
	var zm: float = (za + zb) * 0.5
	return [cuve, lg.global_transform * Transform3D(Basis.from_scale(Vector3(lg.voie * 0.5 + E_EXT + EVASE + 0.16, 0.85, (zb - za) * 0.5)),
		Vector3(0, lg.terrain(0.0 if aval else L) - 0.55, zm if aval else -L - zm))]


# --- dessin ---------------------------------------------------------------------------------------------------------

## Surface à plat (contours en x, z), dessus à la hauteur y.
static func _plaque(n: Node3D, l: Array, y: float, m: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vide: bool = true
	for p in l:
		var ix: PackedInt32Array = Geometry2D.triangulate_polygon(p)
		for k in range(0, ix.size(), 3):
			var t: Array = [p[ix[k]], p[ix[k + 1]], p[ix[k + 2]]]
			if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
				t = [t[0], t[2], t[1]]
			for v in t:
				st.set_normal(Vector3.UP)
				st.set_tangent(Plane(1, 0, 0, 1))
				st.set_uv(Vector2(v.x, v.y) / 0.05 if m == "caoutchouc_pastilles" else Vector2(v.x, v.y))
				st.add_vertex(Vector3(v.x, y, v.y))
			vide = false
	if vide:
		return
	var mesh: ArrayMesh = MeshMerge.valider(st)
	mesh.surface_set_material(0, LigneRemontee.GareTcdModerne.mat_quai() if m == "caoutchouc_pastilles" else _mat_sol(m))
	RemonteeKit._mi(n, mesh, Transform3D.IDENTITY, m)


static var _mats: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


## Sol des quais : les teintes « tapis_… » du kit ont l'alvéole du caoutchouc des quais (photos : rouge à Péclet, noir ailleurs).
static func _mat_sol(m: String) -> StandardMaterial3D:
	if not m.begins_with("tapis_") or m == "tapis_fonce":
		return RemonteeKit.mat(m)
	_verrou.lock()
	var d: StandardMaterial3D = _mats.get(m)
	_verrou.unlock()
	return d if d != null else FilPrincipal.demander(_tapis_neuf.bind(m))


static func _tapis_neuf(m: String) -> StandardMaterial3D:
	var q: StandardMaterial3D = LigneRemontee.GareTcdModerne.mat_quai().duplicate()
	var c: Color = RemonteeKit.mat(m).albedo_color
	q.albedo_color = Color(c.r / 0.23, c.g / 0.23, c.b / 0.23)          # (texture du quai : 0,23 en moyenne)
	_verrou.lock()
	_mats[m] = q
	_verrou.unlock()
	return q


static func _rect(xa: float, xb: float, za: float, zb: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(xa, za), Vector2(xb, za), Vector2(xb, zb), Vector2(xa, zb)])


## Bords de la fosse : [ligne brisée, sens du vide (+1 : à droite en suivant la ligne), quai ?], à partir de z = za.
static func _bords(lg: LigneRemontee, aval: bool, za: float) -> Array:
	if not _droite(lg, aval):
		return [[contour(lg, E_EXT, za), true], [contour(lg, -E_INT, za), false]]
	var R: float = lg.voie * 0.5
	var zb: float = _z_bout(lg, aval)
	var o: Array = []
	for sx in [-1.0, 1.0]:
		o.append([PackedVector2Array([Vector2(sx * (R + E_EXT), za), Vector2(sx * (R + E_EXT), zb)]), true])
		o.append([PackedVector2Array([Vector2(sx * (R - E_INT), za), Vector2(sx * (R - E_INT), zb)]), false])
		if lg.lien(aval) == null:
			o.append([PackedVector2Array([Vector2(sx * (R - E_INT), zb), Vector2(sx * (R + E_EXT), zb)]), false])
	return o


## Direction du vide depuis le milieu d'un bord : vers l'axe des cabines.
static func _vers_vide(lg: LigneRemontee, aval: bool, a: Vector2, b: Vector2) -> Vector2:
	var u: Vector2 = (b - a).normalized()
	var nr: Vector2 = Vector2(-u.y, u.x)
	var m: Vector2 = (a + b) * 0.5 + nr * 0.3
	for p in polys(lg, aval):
		if Geometry2D.is_point_in_polygon(m, p):
			return nr
	return -nr


## z (depuis le nez) où les portes commencent à s'ouvrir : avant, le bord du quai a son garde-corps.
static func z_portes(lg: LigneRemontee, aval: bool) -> float:
	if lg.navette():
		var m: GDScript = LigneRemontee.FunitelMarche
		return m.milieu_quai(lg) - (m.groupe(lg) - 1) * m.ecart(lg) * 0.5 - m.DEMI_CAISSE
	if lg.lien(aval) != null:
		return 1.5
	return minf(LigneRemontee.L_FREIN + 0.4, lg.l_gare)


static func construire(lg: LigneRemontee, n: Node3D, f: Dictionary, aval: bool) -> void:
	var c: Dictionary = GareFunitel.cotes(lg, aval)
	var W: float = float(c["W"]) - 0.08
	var ouverte: bool = String(f.get("forme", "halle")) == "ouverte"
	var ferme: bool = not ouverte or bool(f.get("vitres", false))
	var za: float = 0.6 if ouverte else float(c["z0"]) + 0.16
	var zb: float = lg.l_gare + 0.9 if ouverte else (float(c["zs"]) if bool(c["traverse"]) else float(c["zf"]) + 0.06)
	var y: float = GareFunitel.Y_SOL
	var acier: String = f.get("charpente", "galva_pylone")
	var fosses: Array = creux(lg, aval)
	# sol fini : caoutchouc le long du quai, puis le sol de la gare ; îlot
	var salle: Array = [_rect(-W, W, za, zb)]
	var large: Array = _bandes(lg, aval, E_INT, E_EXT + L_QUAI, za - 1.0)
	var bord_q: Array = _soustraire(_croiser(salle, large), fosses)
	_plaque(n, bord_q, y, String(f.get("quai", "caoutchouc_pastilles")))
	if ferme:
		_plaque(n, _soustraire(salle, large + [Renvoi.contour(aval)]), y, _sol_use(String(f.get("sol", "beton"))))
	_plaque(n, _soustraire(polys(lg, aval), [Renvoi.contour(aval)]), -PROF, _sol_use(String(f.get("sol_fosse", "beton"))))
	# parois, bord de tôle, rail de guidage, garde-corps
	var zp: float = z_portes(lg, aval)
	var bords: Array = []
	for b0 in _bords(lg, aval, _z_avant(lg, aval)):
		bords.append_array(_hors(aval, b0[0]))
	for l in bords:
		for i in range(l.size() - 1):
			var p: Vector2 = l[i]
			var q: Vector2 = l[i + 1]
			var v: Vector2 = _vers_vide(lg, aval, p, q)
			var lon: float = p.distance_to(q)
			var bs: Basis = Basis(Vector3.UP, atan2(q.x - p.x, q.y - p.y))
			var m: Vector2 = (p + q) * 0.5
			RemonteeKit.boite(n, Vector3(0.16, PROF + 0.30 + y - 0.05, lon + 0.02), Transform3D(bs, Vector3(m.x - v.x * 0.08, (y - 0.05 - PROF - 0.30) * 0.5, m.y - v.y * 0.08)), "beton_use")
			RemonteeKit.boite(n, Vector3(0.14, 0.055, lon + 0.02), Transform3D(bs, Vector3(m.x - v.x * 0.055, y - 0.003, m.y - v.y * 0.055)), "galva_pylone")
	# détails : dessinés au près seulement (de loin, une halle n'est que son enveloppe, son sol et ses fosses)
	var d: Node3D = Node3D.new()
	n.add_child(d)
	for b2 in _bords(lg, aval, za):
		var l2: PackedVector2Array = b2[0]
		if bool(b2[1]):
			for z2 in [[za, Renvoi.ouverture(aval).x], [Renvoi.ouverture(aval).y, zp - 0.5]]:
				_garde(d, _troncon(l2, z2[0], z2[1]), -0.10, lg, aval, y)
		elif ferme or lg.navette():
			for l3 in _hors(aval, l2):
				_garde(d, l3, -0.10, lg, aval, y)
	_guide(d, lg, aval, f)
	if ferme:
		_neons(d, lg, c, za, zb)
		_fermes(d, c, za, zb, acier)
		_panneaux(d, lg, aval, c, y)
		if not _droite(lg, aval):
			_passerelle(d, lg, c, acier, y)
	if loge(lg, aval) != Vector3.INF:
		_loge(d, loge(lg, aval), f, y)
	for g in d.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).visibility_range_end <= 0.0:
			(g as GeometryInstance3D).visibility_range_end = DETAILS_JUSQUA


## Morceaux d'une ligne brisée où z est entre za et zb (deux au plus : un par voie).
static func _troncon(l: PackedVector2Array, za: float, zb: float) -> PackedVector2Array:
	var o: PackedVector2Array = PackedVector2Array()
	for i in range(l.size() - 1):
		if absf(l[i].x - l[i + 1].x) < 0.01 and minf(l[i].y, l[i + 1].y) <= za + 0.01 and zb > za + 0.5:
			# (deux points par voie, une coupure entre les deux : NAN)
			if not o.is_empty():
				o.append(Vector2(NAN, NAN))
			o.append(Vector2(l[i].x, za))
			o.append(Vector2(l[i].x, minf(zb, maxf(l[i].y, l[i + 1].y))))
	return o


## Garde-corps galvanisé : potelets tous les 1,7 m au plus, deux lisses, plinthe ; `e` : recul du bord, à l'opposé du vide.
static func _garde(n: Node3D, l: PackedVector2Array, e: float, lg: LigneRemontee, aval: bool, y: float) -> void:
	for i in range(l.size() - 1):
		if is_nan(l[i].x) or is_nan(l[i + 1].x):
			continue
		var v: Vector2 = _vers_vide(lg, aval, l[i], l[i + 1]) * e
		var p: Vector2 = l[i] + v
		var q: Vector2 = l[i + 1] + v
		for h in [0.55, H_GARDE]:
			RemonteeKit.poutre(n, Vector3(p.x, y + h, p.y), Vector3(q.x, y + h, q.y), 0.045, 0.045, "galva_pylone")
		RemonteeKit.poutre(n, Vector3(p.x, y + 0.08, p.y), Vector3(q.x, y + 0.08, q.y), 0.012, 0.12, "galva_pylone")
		var k: int = maxi(1, int(ceil(p.distance_to(q) / 1.7)))
		for j in range(k + 1 if i == l.size() - 2 or is_nan(l[mini(i + 2, l.size() - 1)].x) else k):
			var w: Vector2 = p.lerp(q, float(j) / k)
			RemonteeKit.boite_en(n, Vector3(0.05, H_GARDE, 0.05), Vector3(w.x, y + H_GARDE * 0.5, w.y), "galva_pylone")


## Rail bas, le long du quai, sous le plancher des cabines : leurs galets de guidage le suivent, elles ne balancent plus en travers.
static func _guide(n: Node3D, lg: LigneRemontee, aval: bool, f: Dictionary) -> void:
	const E: float = E_EXT - 0.20
	const Y: float = -0.36
	var m: String = f.get("guide", "galva_pylone")
	var lignes: Array = []
	if _droite(lg, aval):
		for sx in [-1.0, 1.0]:
			var x: float = sx * (lg.voie * 0.5 + E)
			lignes.append(PackedVector2Array([Vector2(x + sx * 0.12, 0.0), Vector2(x, 1.4), Vector2(x, _z_bout(lg, aval) - 0.1)]))
	else:
		# (derrière l'ouverture : la cabine passe à 5 cm des roues, sans place pour un rail)
		var z0: float = Renvoi.ouverture(aval).y + 0.2
		var l: PackedVector2Array = contour(lg, E, z0 + 1.4)
		l.insert(0, Vector2(l[0].x - 0.12, z0))
		l.append(Vector2(l[l.size() - 1].x + 0.12, z0))
		lignes.append(l)
	for l2 in lignes:
		var p: PackedVector3Array = PackedVector3Array()
		for v in l2:
			p.append(Vector3(v.x, Y, v.y))
		RemonteeKit.tube(n, p, 0.036, m, 8)
		# consoles vers la paroi, tous les 1,8 m au plus
		for i in range(p.size() - 1):
			var k: int = maxi(1, int(ceil(p[i].distance_to(p[i + 1]) / 1.8)))
			var a: Vector2 = Vector2(p[i].x, p[i].z)
			var b: Vector2 = Vector2(p[i + 1].x, p[i + 1].z)
			var d: Vector2 = -_vers_vide(lg, aval, a.lerp(b, 0.5) + (a.lerp(b, 0.5) - Vector2(0, minf(lg.l_gare, a.lerp(b, 0.5).y))).normalized() * 0.2 - (b - a) * 0.5,
				a.lerp(b, 0.5) + (a.lerp(b, 0.5) - Vector2(0, minf(lg.l_gare, a.lerp(b, 0.5).y))).normalized() * 0.2 + (b - a) * 0.5)
			for j in range(k):
				var c: Vector3 = p[i].lerp(p[i + 1], (j + 0.5) / k)
				RemonteeKit.poutre(n, c, c + Vector3(d.x, 0, d.y) * 0.21, 0.05, 0.05, m)


static func _sol_use(m: String) -> String:
	return "beton_use" if m == "beton" else m


## Fermes en treillis sous le toit, tous les 3 m environ, et pannes (photos : charpente apparente, dense).
static func _fermes(n: Node3D, c: Dictionary, za: float, zb: float, m: String) -> void:
	var W: float = float(c["W"]) - 0.25
	var yb: float = float(c["y_plafond"]) + 0.22
	var yh: float = yb + 0.42
	var k: int = maxi(2, int(round((zb - za) / 3.2)))
	for i in range(k):
		var z: float = lerpf(za, zb, (i + 0.5) / k)
		RemonteeKit.boite_en(n, Vector3(2.0 * W, 0.08, 0.10), Vector3(0, yb, z), m)
		var nd: int = 2 * int(round(W / 0.9))
		for j in range(nd):
			var x0: float = lerpf(-W, W, float(j) / nd)
			var x1: float = lerpf(-W, W, (j + 1.0) / nd)
			RemonteeKit.poutre(n, Vector3(x0, yb if j % 2 == 0 else yh, z), Vector3(x1, yh if j % 2 == 0 else yb, z), 0.05, 0.05, m)
	for x in [-0.75, -0.38, 0.38, 0.75]:
		RemonteeKit.boite_en(n, Vector3(0.09, 0.14, zb - za), Vector3(x * W, yh, (za + zb) * 0.5), m)


## Signalétique : sens de la sortie et de l'embarquement au-dessus des quais, plan des remontées de la station au mur, consigne.
static func _panneaux(n: Node3D, lg: LigneRemontee, aval: bool, c: Dictionary, y0: float) -> void:
	var y: float = 2.75
	var sm: float = signf(lg._x_brin(true)) * (1.0 if aval else -1.0)         # côté de la montée, repère de l'enveloppe
	var x: float = lg.voie * 0.5 + E_EXT + 1.2
	var z: float = z_portes(lg, aval) + 1.5
	for e in [[sm if aval else -sm, "EMBARQUEMENT" if aval else "SORTIE", "bleu_signal" if aval else "vert_signal"], [-sm if aval else sm, "SORTIE" if aval else "EMBARQUEMENT", "vert_signal" if aval else "bleu_signal"]]:
		var p: Vector3 = Vector3(float(e[0]) * x, y, z)
		RemonteeKit.boite_en(n, Vector3(1.50, 0.34, 0.05), p, "peinture_gris")
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(1.44, 0.28, 0.01), p + Vector3(0, 0, sz * 0.026), "acier_noir" if e[2] == "bleu_signal" else "galva_sombre")
			var t: MeshInstance3D = RemonteeKit.texte_fige(n, String(e[1]), 64, 0.0021, Color(0.95, 0.95, 0.95) if e[2] == "bleu_signal" else Color(0.45, 0.95, 0.55), HORIZONTAL_ALIGNMENT_CENTER, true)
			t.position = p + Vector3(0, 0, sz * 0.036)
			t.rotation.y = 0.0 if sz > 0.0 else PI
		for dx in [-0.6, 0.6]:
			RemonteeKit.barre(n, p + Vector3(dx, 0.17, 0), Vector3(p.x + dx, float(c["y_plafond"]) + 0.2, p.z), 0.010, "acier", 4)
	# plan au mur du quai de montée, à côté des portes
	var pl: Texture2D = _plan()
	if pl == null:
		return
	var w: float = float(c["W"]) - 0.30
	var mi: MeshInstance3D = MeshInstance3D.new()
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(2.7, 1.5)
	mi.mesh = qm
	mi.material_override = _mat_plan(pl)
	mi.name = "PlanGare"
	mi.position = Vector3(sm * (w - 0.05), 1.75, z + 3.0)
	mi.rotation.y = -sm * PI * 0.5
	mi.visibility_range_end = 60.0
	n.add_child(mi)
	RemonteeKit.boite_en(n, Vector3(0.06, 1.62, 2.82), Vector3(sm * w, 1.75, z + 3.0), "peinture_gris")


static var _plan_tex: ImageTexture = null
static var _plan_mat: StandardMaterial3D = null


static func _mat_plan(t: Texture2D) -> StandardMaterial3D:
	if _plan_mat == null:
		_plan_mat = FilPrincipal.demander(func() -> StandardMaterial3D:
			var m: StandardMaterial3D = StandardMaterial3D.new()
			m.albedo_texture = t
			m.roughness = 0.5
			return m)
	return _plan_mat


## Schéma des remontées de la station, dessiné d'après nos données (aucun plan copié) : une image pour toute la partie.
static func _plan() -> Texture2D:
	if _plan_tex != null or RemonteesDonnees.LIGNES.size() < 2:
		return _plan_tex
	const L: int = 432
	const H: int = 240
	var bb: Rect2 = Rect2()
	var pts: Array = []
	for D in RemonteesDonnees.LIGNES:
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		bb = Rect2(a, Vector2.ZERO).expand(b) if pts.is_empty() else bb.expand(a).expand(b)
		pts.append([a, b, String(D["famille"])])
	var im: Image = Image.create(L, H, false, Image.FORMAT_RGB8)
	for y in range(H):
		for x in range(L):
			var v: float = 0.5 + 0.5 * sin(x * 0.035 + 1.7 * sin(y * 0.03)) * cos(y * 0.041 + x * 0.013)
			im.set_pixel(x, y, Color(0.80, 0.88, 0.96).lerp(Color(0.97, 0.98, 1.0), v))
	var k: float = minf((L - 40) / maxf(bb.size.x, 1.0), (H - 40) / maxf(bb.size.y, 1.0))
	var o: Vector2 = Vector2(L, H) * 0.5 - bb.get_center() * k
	for p in pts:
		var a2: Vector2 = (p[0] as Vector2) * k + o
		var b2: Vector2 = (p[1] as Vector2) * k + o
		var c: Color = Color(0.75, 0.10, 0.10) if String(p[2]).begins_with("cabine") else (Color(0.12, 0.25, 0.60) if String(p[2]).begins_with("siege") else Color(0.15, 0.45, 0.25))
		var n: int = maxi(2, int(a2.distance_to(b2) * 1.5))
		for i in range(n + 1):
			var q: Vector2 = a2.lerp(b2, float(i) / n)
			im.fill_rect(Rect2i(int(q.x) - 1, int(q.y) - 1, 2, 2), c)
		for e in [a2, b2]:
			im.fill_rect(Rect2i(int(e.x) - 2, int(e.y) - 2, 5, 5), c)
	im.generate_mipmaps()
	_plan_tex = FilPrincipal.demander(func() -> ImageTexture: return ImageTexture.create_from_image(im))
	return _plan_tex


## Dessous du toit plat : bac acier galvanisé, une nervure tous les 50 cm (photos de la Perdrix et du Grand Fond).
static func sous_face(n: Node3D, W: float, za: float, zb: float, H: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nb: int = int(round(2.0 * W / 0.5))
	var pas: float = 2.0 * W / nb
	var prof: Array = [[0.0, -0.10], [0.30, -0.10], [0.42, -0.02], [0.88, -0.02], [1.0, -0.10]]
	for i in range(nb):
		for k in range(4):
			var a: Vector2 = Vector2(-W + (i + float(prof[k][0])) * pas, H + float(prof[k][1]))
			var b: Vector2 = Vector2(-W + (i + float(prof[k + 1][0])) * pas, H + float(prof[k + 1][1]))
			var o: Vector3 = Vector3(b.y - a.y, a.x - b.x, 0).normalized()
			for v in [Vector3(a.x, a.y, za), Vector3(b.x, b.y, zb), Vector3(b.x, b.y, za), Vector3(a.x, a.y, za), Vector3(a.x, a.y, zb), Vector3(b.x, b.y, zb)]:
				st.set_normal(o)
				st.set_uv(Vector2(v.x, v.z))
				st.add_vertex(v)
	var me: ArrayMesh = st.commit()
	var mi: MeshInstance3D = RemonteeKit._mi(n, me, Transform3D.IDENTITY, "galva_mat")
	mi.name = "SousFace"


## Tubes au néon au-dessus des deux quais.
static func _neons(n: Node3D, lg: LigneRemontee, c: Dictionary, za: float, zb: float) -> void:
	var x: float = lg.voie * 0.5 + E_EXT + 1.5
	var y: float = float(c["y_plafond"]) - 0.25
	var k: int = maxi(1, int((zb - za) / 5.0))
	for i in range(k):
		var z: float = lerpf(za, zb, (i + 0.5) / k)
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.16, 0.05, 1.56), Vector3(sx * x, y + 0.05, z), "blanc_plaque")
			RemonteeKit.boite_en(n, Vector3(0.06, 0.05, 1.46), Vector3(sx * x, y, z), "neon")
			for dz in [-0.6, 0.6]:
				RemonteeKit.barre(n, Vector3(sx * x, y + 0.07, z + dz), Vector3(sx * x, y + 0.55, z + dz), 0.008, "acier", 4)


## Passerelle technique au-dessus de l'îlot, à hauteur des lanceurs : caillebotis, garde-corps, suspentes, échelle depuis l'îlot.
## Largeur : ce que laissent les câbles intérieurs et les pinces.
static func _passerelle(n: Node3D, lg: LigneRemontee, c: Dictionary, acier: String, y0: float) -> void:
	var b: float = minf(lg.voie * 0.5 - lg.e_funitel() * 0.5 - 0.85, 1.1)
	var za: float = float(c["z0"]) + 1.0
	var zb: float = lg.l_gare - 0.6
	if b < 0.45 or zb - za < 4.0:
		return
	var y: float = lg.H_CABLE_GARE - 0.30
	var haut: float = float(c["y_plafond"]) + 0.10
	RemonteeKit.boite_en(n, Vector3(2.0 * b, 0.04, zb - za), Vector3(0, y - 0.02, (za + zb) * 0.5), "tapis_fonce")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(0.07, 0.16, zb - za), Vector3(sx * b, y - 0.06, (za + zb) * 0.5), acier)
		var k: int = maxi(2, int(round((zb - za) / 2.4)))
		for i in range(k + 1):
			var z: float = lerpf(za + 0.04, zb - 0.04, float(i) / k)
			RemonteeKit.boite_en(n, Vector3(0.05, haut - y if i % 2 == 0 else 1.0, 0.05), Vector3(sx * b, (haut + y) * 0.5 if i % 2 == 0 else y + 0.5, z), acier)
		for h in [0.5, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.04, 0.04, zb - za), Vector3(sx * b, y + h, (za + zb) * 0.5), "galva_pylone")
	# échelle inclinée, de l'îlot au bout de la passerelle côté demi-tour
	var h_e: float = y - y0
	var pied: float = zb + 0.30 * h_e
	if lg.voie * 0.5 - E_INT > 0.7 and pied < lg.l_gare + lg.voie * 0.5 - E_INT - 0.2:
		for sx2 in [-1.0, 1.0]:
			RemonteeKit.poutre(n, Vector3(sx2 * 0.30, y0, pied), Vector3(sx2 * 0.30, y, zb), 0.04, 0.12, "galva_pylone")
		var nm: int = int(round(h_e / 0.27))
		for i2 in range(1, nm):
			RemonteeKit.boite_en(n, Vector3(0.58, 0.03, 0.14), Vector3(0, lerpf(y0, y, float(i2) / nm), lerpf(pied, zb, float(i2) / nm)), "galva_pylone")


## Pied de la loge du conducteur (centre, au sol) : à gauche en entrant dans la gare, avant l'ouverture des portes ; INF s'il n'y a pas
## la place.
static func loge(lg: LigneRemontee, aval: bool) -> Vector3:
	var c: Dictionary = GareFunitel.cotes(lg, aval)
	var f: Dictionary = GareFunitel.fiche(lg, aval)
	if String(f.get("forme", "halle")) == "ouverte" or not bool(f.get("flancs", true)) or z_portes(lg, aval) < L_LOGE.z + 1.4 \
			or float(c["W"]) - float(c["R"]) - E_EXT < L_LOGE.x + 0.7:
		return Vector3.INF
	return Vector3(-float(c["W"]) + 0.12 + L_LOGE.x * 0.5, 0.0, float(c["z0"]) + 0.5 + L_LOGE.z * 0.5)


static func _loge(n: Node3D, p: Vector3, f: Dictionary, y: float) -> void:
	var m: String = f.get("loge_m", "blanc_plaque")
	var t: Vector3 = L_LOGE
	var x1: float = t.x * 0.5
	var z1: float = t.z * 0.5
	# allège, vitrage, bandeau et toit ; le mur de la halle ferme la gauche
	for e in [[Vector3(0.07, 1.0, t.z), Vector3(x1, y + 0.5, 0), m], [Vector3(t.x, 1.0, 0.07), Vector3(0, y + 0.5, -z1), m], [Vector3(t.x - 0.9, 1.0, 0.07), Vector3(-0.45, y + 0.5, z1), m],
			[Vector3(0.03, 1.1, t.z), Vector3(x1, y + 1.55, 0), "vitre"], [Vector3(t.x, 1.1, 0.03), Vector3(0, y + 1.55, -z1), "vitre"], [Vector3(t.x - 0.9, 1.1, 0.03), Vector3(-0.45, y + 1.55, z1), "vitre"],
			[Vector3(0.09, 0.35, t.z + 0.08), Vector3(x1, y + 2.275, 0), m], [Vector3(t.x, 0.35, 0.09), Vector3(0, y + 2.275, -z1), m], [Vector3(t.x, 0.35, 0.09), Vector3(0, y + 2.275, z1), m],
			[Vector3(t.x + 0.1, 0.08, t.z + 0.14), Vector3(0, y + t.y - 0.01, 0), m], [Vector3(0.80, 2.05, 0.04), Vector3(x1 - 0.45, y + 1.03, z1), "galva_sombre"]]:
		RemonteeKit.boite_en(n, e[0], p + (e[1] as Vector3), e[2])
	for q in [Vector3(x1, 0, -z1), Vector3(x1, 0, 0), Vector3(x1, 0, z1), Vector3(-x1, 0, -z1), Vector3(x1 - 0.88, 0, z1)]:
		RemonteeKit.boite_en(n, Vector3(0.08, t.y - 0.1, 0.08), p + Vector3(q.x, y + (t.y - 0.1) * 0.5, q.z), m)
	# pupitre face au quai, deux écrans, armoire de commande
	RemonteeKit.boite_en(n, Vector3(0.55, 0.80, t.z - 0.5), p + Vector3(x1 - 0.34, y + 0.40, -0.1), "peinture_gris")
	for dz in [-0.45, 0.25]:
		RemonteeKit.boite(n, Vector3(0.04, 0.32, 0.50), Transform3D(Basis(Vector3.BACK, 0.25), p + Vector3(x1 - 0.22, y + 1.02, dz)), "acier_noir")
	RemonteeKit.boite_en(n, Vector3(0.40, 1.9, 1.1), p + Vector3(-x1 + 0.22, y + 0.95, -0.5), "peinture_gris")


# --- collisions -----------------------------------------------------------------------------------------------------

## [taille, centre] : fond de la fosse, loge, garde-corps du quai. (L'îlot et le quai sont portés par le terre-plein.)
static func boites(lg: LigneRemontee, aval: bool) -> Array:
	var o: Array = []
	var R: float = lg.voie * 0.5
	var zb: float = _z_bout(lg, aval) if _droite(lg, aval) else lg.l_gare + R + E_EXT + EVASE
	o.append([Vector3(2.0 * (R + E_EXT), 0.5, zb + AVANT), Vector3(0, -PROF - 0.25, (zb - AVANT) * 0.5)])
	var v: Vector2 = Renvoi.ouverture(aval)
	o.append([Vector3(2.0 * Renvoi.X_CUVE, 0.5, v.y - v.x), Vector3(0, -PROF - 0.25, (v.x + v.y) * 0.5)])
	var l: Vector3 = loge(lg, aval)
	if l != Vector3.INF:
		o.append([L_LOGE, l + Vector3(0, L_LOGE.y * 0.5, 0)])
	return o


## Paroi invisible au bord de la fosse, pour le joueur seulement : elle s'efface devant une cabine aux portes ouvertes.
static func garde(lg: LigneRemontee, g: Node3D, aval: bool) -> void:
	if not active(lg, aval):
		return
	var w: Garde = Garde.new()
	w.name = "GardeFosse"
	w.lg = lg
	w.aval = aval
	w._polys = _bandes(lg, aval, E_INT, E_EXT, 0.2) + [Renvoi.contour(aval)]
	w.transform = Transform3D(Basis.IDENTITY if aval else Basis(Vector3.UP, PI), Vector3(0, 0, 0.0 if aval else -lg.longueur_h()))
	w.corps = StaticBody3D.new()
	w.corps.name = "Mur"
	w.corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	w.corps.collision_mask = 0
	var za: float = 0.2
	for b in _bords(lg, aval, za):
		var l: PackedVector2Array = b[0]
		for i in range(l.size() - 1):
			var v: Vector2 = _vers_vide(lg, aval, l[i], l[i + 1])
			_mur(w.corps, l[i], l[i + 1], v * 0.26)
	var ct: PackedVector2Array = Renvoi.contour(aval)
	for i in range(4):
		var m: Vector2 = (ct[i] + ct[(i + 1) % 4]) * 0.5
		_mur(w.corps, ct[i], ct[(i + 1) % 4], ((ct[0] + ct[2]) * 0.5 - m).normalized() * 0.26)
	var R: float = lg.voie * 0.5
	for sx in [-1.0, 1.0]:
		_mur(w.corps, Vector2(sx * (R - E_INT), za), Vector2(sx * (R + E_EXT), za), Vector2(0, 0.30))
		if lg.lien(aval) != null:
			_mur(w.corps, Vector2(sx * (R - E_INT), _z_bout(lg, aval)), Vector2(sx * (R + E_EXT), _z_bout(lg, aval)), Vector2(0, -0.30))
	w.add_child(w.corps)
	g.add_child(w)


static func _mur(corps: StaticBody3D, a: Vector2, b: Vector2, dec: Vector2) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(0.6, PROF + 1.7, a.distance_to(b) + 0.05)
	cs.shape = bx
	cs.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)), Vector3((a.x + b.x) * 0.5 + dec.x, (1.7 - PROF) * 0.5, (a.y + b.y) * 0.5 + dec.y))
	corps.add_child(cs)


class Garde extends Node3D:
	const PORTEE: float = 45.0
	const DEMI_PORTE: float = 0.85
	var lg: LigneRemontee = null
	var aval: bool = true
	var corps: StaticBody3D = null
	var ferme: bool = true
	var reposes: int = 0                     # (banc : fois où il a fallu le reposer sur le quai)
	var _t_fosse: float = 0.0
	var _polys: Array = []

	func _ready() -> void:
		process_priority = 110                 # après SkieurJoueur (100)

	func _process(d: float) -> void:
		var rd: RemonteesDomaine = lg.get_parent() as RemonteesDomaine if is_instance_valid(lg) else null
		if rd == null or rd.skieur == null or not is_instance_valid(rd.skieur) or not lg.pret:
			return
		var sk: SkieurJoueur = rd.skieur
		var p: Vector3 = global_transform.affine_inverse() * sk.global_position
		p.y -= lg.terrain(0.0 if aval else lg.longueur_h())
		if absf(p.x) > PORTEE or absf(p.z - lg.l_gare) > PORTEE:
			return
		var q: Vector2 = Vector2(p.x, p.z)
		var dedans: bool = _polys.any(func(t: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(q, t))
		var voulu: bool = not sk.embarque and not dedans and not devant_une_porte(sk.global_position)
		if voulu != ferme:
			ferme = voulu
			corps.collision_layer = CollisionsJeu.COUCHE_DECOR if ferme else 0
		# tombé dans la fosse : reposé sur le quai
		if sk.actif and not sk.embarque and dedans and p.y < -0.35 and p.y > -PROF - 0.6:
			_t_fosse += d
			if _t_fosse > 0.4:
				_t_fosse = 0.0
				reposes += 1
				var s: Vector2 = LigneRemontee.FosseFunitel.sur_quai(lg, q)
				var w: Vector3 = global_transform * Vector3(s.x, lg.terrain(0.0 if aval else lg.longueur_h()) + 0.10, s.y)
				sk.activer(w, sk.cam_yaw)
				sk.dernier_sol = w
		else:
			_t_fosse = 0.0

	## Une cabine aux portes ouvertes se trouve à portée de pas.
	func devant_une_porte(w: Vector3) -> bool:
		for e in lg._vehicules:
			var v: VehiculeRemontee = e[0]
			if v == null or not v.visible or v._etat_anim[3] < 0.7 or v.global_position.distance_squared_to(w) > 60.0:
				continue
			var l: Vector3 = v.global_transform.affine_inverse() * w
			if absf(l.z) < DEMI_PORTE and absf(l.x) < 2.6:
				return true
		return false


## Point du quai le plus proche, à 0,7 m du bord (repère de l'enveloppe).
static func sur_quai(lg: LigneRemontee, q: Vector2) -> Vector2:
	var r: float = lg.voie * 0.5 + E_EXT + 0.7
	if q.y <= lg.l_gare or lg.navette():
		return Vector2(r * (signf(q.x) if absf(q.x) > 0.01 else 1.0), maxf(q.y, 1.0))
	return Vector2(0, lg.l_gare) + (q - Vector2(0, lg.l_gare)).normalized() * r
