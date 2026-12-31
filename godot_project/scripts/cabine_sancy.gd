class_name CabineSancy
extends RefCounted
## Cabines des deux téléphériques du Sancy (formes « /courte » et « /rivetee » de CabineMonoporteur), dessinées d'après
## deux reportages consultés hors dépôt : portes coulissantes à deux vantaux et tout ce qui est peint dessus, livrée,
## aménagement intérieur, suspente en treillis et sa nacelle de visite. Rien n'est copié d'une photo : dessins, logos et
## lettrages sont redessinés ici en polygones simples. Cotes lues à l'échelle de la caisse sur les photos : ESTIMÉES.
##
## Règle des inscriptions : un dessin ou un texte du flanc est DÉCOUPÉ aux bords de la baie ; ce qui tombe sur un vantail
## est posé sur le vantail et part avec lui (retour d'utilisateur du 30/12/2026 : « ouverte, on traverse des écritures »).
## Banc : banc_portes_tph.gd.

const FORMES: Array = ["rivetee", "courte"]
## Bord de la baie de porte, en part du plat du flanc (points de VehiculeRemontee._contour).
const S_PORTE: Dictionary = {"rivetee": 0.40, "courte": 0.28}


static func est(f: String) -> bool:
	return f in FORMES


## Demi-largeur de la baie de porte (m, vraie grandeur).
static func demi_porte(f: String) -> float:
	return demi_porte_dessin(f) * CabineMonoporteur.echelle("/" + f).z


## La même, dans le repère du dessin (avant mise à l'échelle de la caisse).
static func demi_porte_dessin(f: String) -> float:
	return float(S_PORTE[f]) * (2.80 - (0.26 if f == "rivetee" else 0.24))


## Anneau de la caisse à la hauteur y (repère du dessin) : demi-largeur, demi-longueur.
static func _anneau(f: String, y: float) -> Vector2:
	var p: Array = CabineMonoporteur.profil(f)
	for i in range(p.size() - 1):
		if y <= float(p[i][0]) and y >= float(p[i + 1][0]):
			var u: float = (float(p[i][0]) - y) / maxf(float(p[i][0]) - float(p[i + 1][0]), 1e-6)
			return Vector2(lerpf(p[i][1], p[i + 1][1], u), lerpf(p[i][2], p[i + 1][2], u))
	return Vector2(p[0][1], p[0][2])


## Le même maillage vu dans un miroir (x → −x), normales et sens des faces compris : un nœud d'échelle négative assombrit
## ou éclaircit la peinture (matières à deux faces).
static func miroir_x(m: Mesh) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	for k in range(m.get_surface_count()):
		var a: Array = m.surface_get_arrays(k)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var id: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(p.size()))
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, id.size(), 3):
			for j in [0, 2, 1]:
				var q: int = id[t + j]
				st.set_normal(n[q] * Vector3(-1, 1, 1))
				st.add_vertex(p[q] * Vector3(-1, 1, 1))
		MeshMerge.valider(st, out)
		out.surface_set_material(k, m.surface_get_material(k))
	return out


# --- petites pièces en vraie grandeur ---------------------------------------------------------------------------------

## Boîte de taille `t` et de centre `c` en mètres vrais, dans une caisse mise à l'échelle `e`.
static func _b(n: Node3D, e: Vector3, t: Vector3, c: Vector3, m: String) -> void:
	RemonteeKit.boite_en(n, t / e, c / e, m)


static func _tube(n: Node3D, e: Vector3, a: Vector3, b: Vector3, r: float, m: String, seg: int = 8) -> void:
	# (barre dans un nœud déjà étiré : section ronde rendue par l'échelle inverse des deux axes en travers)
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.005:
		return
	var y: Vector3 = d / l
	var x: Vector3 = (Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).cross(y).normalized()
	var ba: Basis = Basis(x, y, x.cross(y))
	var k: Basis = Basis.from_scale(Vector3.ONE / e)
	RemonteeKit.cylindre(n, r, r, l, Transform3D(k * ba, k * ((a + b) * 0.5)), m, seg)


## Polygone plein (points u, y vus du dehors, vraie grandeur) sur le flanc `sx`, découpé par panneau (vantaux compris)
## et par bande de la caisse, dont il suit la forme.
static func _dessin(cab: Node3D, f: String, vantaux: Dictionary, sx: float, pts: PackedVector2Array, m: String, saillie: float = 0.006) -> void:
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var d: float = demi_porte(f)
	var prof: Array = CabineMonoporteur.profil(f)
	for pan in [[-9.0, -d, 0.0], [-d, 0.0, -1.0], [0.0, d, 1.0], [d, 9.0, 0.0]]:       # z de, z à, vantail
		for i in range(prof.size() - 1):
			var y0: float = prof[i][0]
			var y1: float = prof[i + 1][0]
			# (u vers la droite du spectateur : −z sur le flanc x+, +z sur le flanc x−)
			var za: float = minf(-sx * float(pan[0]), -sx * float(pan[1]))
			var zb: float = maxf(-sx * float(pan[0]), -sx * float(pan[1]))
			var cadre: PackedVector2Array = PackedVector2Array([Vector2(za, y1), Vector2(zb, y1), Vector2(zb, y0), Vector2(za, y0)])
			for mo in Geometry2D.intersect_polygons(pts, cadre):
				var tri: PackedInt32Array = Geometry2D.triangulate_polygon(mo)
				if tri.is_empty():
					continue
				var st: SurfaceTool = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var porte: bool = float(pan[2]) != 0.0
				var pere: Node3D = cab
				if porte:
					pere = vantaux[float(pan[2])][0 if sx > 0.0 else 1]
				for k in range(0, tri.size(), 3):
					var q: Array = []
					for j in range(3):
						var w: Vector2 = mo[tri[k + j]]
						var x: float = _anneau(f, w.y).x + saillie / e.x + (0.03 if porte else 0.0)
						q.append(Vector3(sx * x, w.y, -sx * w.x / e.z))
					var nr: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[2] as Vector3) - q[0])
					if nr.x * sx > 0.0:
						q = [q[0], q[2], q[1]]
					for v in q:
						st.set_normal(Vector3(sx, 0, 0))
						st.add_vertex(v)
				var am: ArrayMesh = ArrayMesh.new()
				MeshMerge.valider(st, am)
				am.surface_set_material(0, RemonteeKit.mat(m))
				var mi: MeshInstance3D = MeshInstance3D.new()
				mi.mesh = am
				mi.name = "Livree"
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pere.add_child(mi)


## Polygone plein sur un bout (u, y vus du dehors, vraie grandeur) ; sz : bout.
static func _dessin_bout(cab: Node3D, f: String, sz: float, pts: PackedVector2Array, m: String, saillie: float = 0.006) -> void:
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if tri.is_empty():
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, tri.size(), 3):
		var q: Array = []
		for j in range(3):
			var w: Vector2 = pts[tri[k + j]]
			q.append(Vector3(sz * w.x / e.x, w.y, sz * (_anneau(f, w.y).y + saillie / e.z)))
		var nr: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[2] as Vector3) - q[0])
		if nr.z * sz > 0.0:
			q = [q[0], q[2], q[1]]
		for v in q:
			st.set_normal(Vector3(0, 0, sz))
			st.add_vertex(v)
	var am: ArrayMesh = ArrayMesh.new()
	MeshMerge.valider(st, am)
	am.surface_set_material(0, RemonteeKit.mat(m))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = am
	mi.name = "Livree"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cab.add_child(mi)


## Texte sur un bout, ou sur un panneau du flanc (`pan` : −1 ou 1, le vantail de ce côté ; 0, un panneau fixe).
static func _texte_bout(cab: Node3D, f: String, sz: float, t: String, u: float, y: float, h: float, c: Color, gras: bool, miroir: bool, etire: float = 1.0) -> void:
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var mi: MeshInstance3D = RemonteeKit.texte_fige(cab, t, 80, h / 80.0, c, HORIZONTAL_ALIGNMENT_CENTER, gras)
	mi.visibility_range_end = 160.0
	mi.position = Vector3(sz * u / e.x, y, sz * (_anneau(f, y).y + 0.012 / e.z))
	mi.rotation.y = 0.0 if sz > 0.0 else PI
	mi.scale = Vector3((-1.0 if miroir else 1.0) / e.x, etire, 1.0)


static func _texte_flanc(cab: Node3D, f: String, vantaux: Dictionary, sx: float, t: String, z: float, y: float, h: float, c: Color, miroir: bool, etire: float, large: float = 1.0) -> void:
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var porte: bool = absf(z) < demi_porte(f)
	var pere: Node3D = vantaux[signf(z)][0 if sx > 0.0 else 1] if porte else cab
	var mi: MeshInstance3D = RemonteeKit.texte_fige(pere, t, 80, h / 80.0, c, HORIZONTAL_ALIGNMENT_CENTER, true)
	mi.visibility_range_end = 160.0
	mi.position = Vector3(sx * (_anneau(f, y).x + 0.012 / e.x + (0.03 if porte else 0.0)), y, z / e.z)
	mi.rotation.y = sx * PI * 0.5
	mi.scale = Vector3((-large if miroir else large) / e.z, etire, 1.0)


static func _pts(l: Array, o: Vector2 = Vector2.ZERO, k: float = 1.0) -> PackedVector2Array:
	var p: PackedVector2Array = PackedVector2Array()
	for q in l:
		p.append(o + Vector2(q[0], q[1]) * k)
	return p


# --- caisse -----------------------------------------------------------------------------------------------------------

static func matieres() -> void:
	RemonteeKit.mat_couleur("sancy_blanc", Color(0.93, 0.93, 0.90))
	RemonteeKit.mat_couleur("sancy_vert", Color(0.05, 0.48, 0.33))
	RemonteeKit.mat_couleur("sancy_jaune", Color(0.84, 0.82, 0.22))
	RemonteeKit.mat_couleur("sancy_orange", Color(0.93, 0.42, 0.08))
	RemonteeKit.mat_couleur("sancy_rouge_vif", Color(0.80, 0.10, 0.12))
	RemonteeKit.mat_couleur("sancy_vert_clair", Color(0.25, 0.70, 0.35))


## `vantaux` : {−1.0: [face x+, face x−], 1.0: […]}, les nœuds qui coulissent.
static func habiller(cab: Node3D, f: String, vantaux: Dictionary, altitudes: Array, miroir: bool) -> void:
	matieres()
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var jaune: bool = f == "rivetee"
	var y0: float = -0.20                                      # haut et bas des vitres
	var y1: float = -1.74 if jaune else -1.50
	var y_seuil: float = -2.57
	var ym: float = (y0 + y1) * 0.5
	var hv: float = y0 - y1
	var lx: float = 1.52 * e.x
	var lz: float = 2.80 * e.z
	var d: float = demi_porte(f)
	var noir: String = "noir_mat"
	var corps: String = "jaune_securite" if jaune else noir
	for sz in [-1.0, 1.0]:
		# bouts : ancienne cabine, une porte de secours au milieu, à la couleur de la caisse ; l'autre, un meneau
		if jaune:
			for sx in [-1.0, 1.0]:
				_b(cab, e, Vector3(0.045, 1.64, 0.035), Vector3(sx * 0.33, -1.06, sz * (lz + 0.012)), corps)
			_b(cab, e, Vector3(0.70, 0.045, 0.035), Vector3(0, -0.26, sz * (lz + 0.012)), corps)
			_b(cab, e, Vector3(0.62, 0.10, 0.02), Vector3(0, -1.22, sz * (lz + 0.004)), corps)      # traverse de la porte
			_b(cab, e, Vector3(0.03, 0.12, 0.05), Vector3(0.27, -1.10, sz * (lz + 0.03)), "acier")
		else:
			_b(cab, e, Vector3(0.055, hv, 0.03), Vector3(0, ym, sz * (lz + 0.008)), corps)
		for sx2 in [-1.0, 1.0]:
			_b(cab, e, Vector3(0.030, hv, 0.025), Vector3(sx2 * (lx - 0.22), ym, sz * (lz - 0.004)), noir)
		# pare-chocs de caoutchouc
		if jaune:
			_b(cab, e, Vector3(2.0 * lx - 0.42, 0.10, 0.06), Vector3(0, -2.37, sz * (_anneau(f, -2.37).y * e.z + 0.02)), noir)
		else:
			for sxc in [-1.0, 1.0]:                        # (deux bouts courts aux angles : la devise passe dessous)
				_b(cab, e, Vector3(0.34, 0.075, 0.05), Vector3(sxc * (lx - 0.36), -2.27, sz * (_anneau(f, -2.27).y * e.z + 0.02)), noir)
	for sx3 in [-1.0, 1.0]:
		var xv: float = lx + 0.008
		var yc_p: float = -2.37 if jaune else -2.27
		for sz3 in [-1.0, 1.0]:
			# montant de la baie, montant de la vitre fixe et son meneau fin
			_poteau(cab, f, sx3, sz3 * (d + 0.030), 0.055, y0 + 0.02, y_seuil, noir, 0.012)
			_b(cab, e, Vector3(0.03, hv, 0.035), Vector3(sx3 * xv, ym, sz3 * (lz - 0.16)), noir)
			if not jaune:
				_b(cab, e, Vector3(0.025, hv, 0.025), Vector3(sx3 * xv, ym, sz3 * ((d + lz) * 0.5)), noir)
			if jaune:
				# (lisse jaune en travers des vitres, à hauteur de main, sur les panneaux fixes)
				_b(cab, e, Vector3(0.02, 0.10, lz - d - 0.2), Vector3(sx3 * xv, -1.36, sz3 * ((d + lz) * 0.5 - 0.05)), corps)
			_b(cab, e, Vector3(0.025, 0.025, lz - d - 0.2), Vector3(sx3 * xv, y0 - 0.28, sz3 * ((d + lz) * 0.5 - 0.05)), noir)
			# pare-chocs du flanc, de part et d'autre de la baie (sur la caisse, sous le passage des vantaux)
			_b(cab, e, Vector3(0.028, 0.10, lz - d - 0.25), Vector3(sx3 * (_anneau(f, yc_p).x * e.x + 0.012), yc_p, sz3 * ((d + lz) * 0.5 - 0.05)), noir)
		# rail des portes : profil en U au-dessus de la baie, où roulent les galets des vantaux ; guide au ras du seuil
		_b(cab, e, Vector3(0.016, 0.13, 4.0 * d + 0.10), Vector3(sx3 * (lx + 0.125), -0.125, 0), "galva_pylone")
		_b(cab, e, Vector3(0.13, 0.016, 4.0 * d + 0.10), Vector3(sx3 * (lx + 0.065), -0.062, 0), "galva_pylone")
		_b(cab, e, Vector3(0.05, 0.03, 4.0 * d + 0.06), Vector3(sx3 * (_anneau(f, -2.60).x * e.x + 0.03), -2.605, 0), "acier")
		for sz4 in [-1.0, 1.0]:
			_b(cab, e, Vector3(0.05, 0.05, 0.03), Vector3(sx3 * (lx + 0.09), -0.17, sz4 * (2.0 * d + 0.04)), noir)       # butée
		# seuil d'aluminium strié
		var xs: float = _anneau(f, -2.55).x * e.x
		_b(cab, e, Vector3(0.12, 0.012, 2.0 * d), Vector3(sx3 * (xs - 0.05), -2.540, 0), "alu_pince")
		for ks in range(3):
			_b(cab, e, Vector3(0.010, 0.006, 2.0 * d - 0.04), Vector3(sx3 * (xs - 0.02 - 0.035 * ks), -2.532, 0), "acier_noir")
		_b(cab, e, Vector3(0.03, 0.03, 2.0 * lz - 0.4), Vector3(sx3 * (1.46 * e.x), 0.0, 0), "galva_pylone")               # gouttière
		for sz5 in [-1.0, 1.0]:
			_vantail(vantaux[sz5][0 if sx3 > 0.0 else 1], f, sx3, sz5, d, y0, y1, y_seuil, noir)
	# dessous : châssis en caissons (grille claire sous le plancher de la cabine bordeaux, photos)
	var m_d: String = "peinture_anthracite" if jaune else "creme_suspente"
	for x in [-0.90, -0.30, 0.30, 0.90]:
		RemonteeKit.boite_en(cab, Vector3(0.07, 0.07, 4.50), Vector3(x, -2.76, 0), m_d)
	for k in range(7):
		RemonteeKit.boite_en(cab, Vector3(2.20, 0.06, 0.06), Vector3(0, -2.755, -2.10 + 0.70 * k), m_d)
	if not jaune:
		_b(cab, e, Vector3(0.55, 0.05, 0.40), Vector3(0, -2.80, 0), "creme_suspente")                 # trappe de visite
		# toit d'aluminium strié, bombé, et ses deux lanterneaux
		for kn in range(9):
			_b(cab, e, Vector3(0.012, 0.012, 2.0 * lz - 0.5), Vector3(-0.96 + 0.24 * kn, 0.008, 0), "alu_pince")
		for sl in [-1.0, 1.0]:
			_b(cab, e, Vector3(0.90, 0.05, 0.62), Vector3(0, 0.02, sl * (lz - 0.62)), "vitre_teintee")
			_b(cab, e, Vector3(1.00, 0.03, 0.72), Vector3(0, 0.012, sl * (lz - 0.62)), "alu_pince")
	else:
		_b(cab, e, Vector3(0.62, 0.05, 0.50), Vector3(0.45, 0.02, lz - 0.55), "jaune_securite")       # trappe de toit
	_livree(cab, f, vantaux, altitudes, miroir)


## Poteau qui suit la forme du flanc, de y_h à y_b.
static func _poteau(n: Node3D, f: String, sx: float, z: float, l: float, y_h: float, y_b: float, m: String, s: float, dx: float = 0.0) -> void:
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var ys: Array = [y_h]
	for r in CabineMonoporteur.profil(f):
		if float(r[0]) < y_h - 0.02 and float(r[0]) > y_b + 0.02:
			ys.append(float(r[0]))
	ys.append(y_b)
	for i in range(ys.size() - 1):
		var a: Vector3 = Vector3(sx * (_anneau(f, ys[i]).x + s / e.x + dx), ys[i], z / e.z)
		var b: Vector3 = Vector3(sx * (_anneau(f, ys[i + 1]).x + s / e.x + dx), ys[i + 1], z / e.z)
		var c: Vector3 = (a + b) * 0.5
		var lon: float = a.distance_to(b)
		var inc: float = atan2(b.x - a.x, a.y - b.y)
		RemonteeKit.boite(n, Vector3(0.026 / e.x, lon + 0.01, l / e.z), Transform3D(Basis(Vector3.BACK, inc), c), m)


## Vantail (repère de la caisse, flanc `sx`) : cadre, joints de caoutchouc, poignée, galets du rail. Il occupe z de 0 à sz·d.
static func _vantail(v: Node3D, f: String, sx: float, sz: float, d: float, y0: float, y1: float, yb: float, corps: String) -> void:
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var dx: float = 0.03
	var xv: float = 1.52 * e.x + dx * e.x + 0.006
	for z in [0.030, d - 0.030]:
		_poteau(v, f, sx, sz * float(z), 0.050, y0, yb + 0.02, corps, 0.006, dx)
	for y in [y0 - 0.03, y1, yb + 0.05]:
		_b(v, e, Vector3(0.026, 0.055, d - 0.06), Vector3(sx * ((_anneau(f, y).x + dx) * e.x + 0.006), y, sz * d * 0.5), corps)
	# joint au milieu, sur toute la hauteur
	_poteau(v, f, sx, sz * 0.004, 0.010, y0, yb + 0.02, "caoutchouc", 0.012, dx)
	# poignée verticale près de la jonction, deux pattes
	var yp: float = (y1 if f == "courte" else -1.20)
	for h in [-0.02, 0.26]:
		_b(v, e, Vector3(0.050, 0.03, 0.03), Vector3(sx * (xv + 0.030), yp + h, sz * 0.085), "acier_noir")
	_tube(v, e, Vector3(sx * (xv + 0.055), yp - 0.04, sz * 0.085), Vector3(sx * (xv + 0.055), yp + 0.28, sz * 0.085), 0.012, "alu_pince")
	# galets dans le rail
	for z2 in [0.12, d - 0.12]:
		_b(v, e, Vector3(0.012, 0.13, 0.06), Vector3(sx * (xv + 0.004), y0 + 0.055, sz * float(z2)), "acier")
		RemonteeKit.cylindre(v, 0.030, 0.030, 0.020 / e.x, Transform3D(Basis.from_scale(Vector3(1, 1, 1.0 / e.z)) * Basis(Vector3.FORWARD, PI * 0.5),
			Vector3(sx * (xv + 0.026) / e.x, y0 + 0.095, sz * float(z2) / e.z)), "noir_mat", 12)


# --- livrées ----------------------------------------------------------------------------------------------------------

static func _livree(cab: Node3D, f: String, vantaux: Dictionary, altitudes: Array, miroir: bool) -> void:
	var veh: VehiculeRemontee = cab.get_parent() as VehiculeRemontee
	if altitudes.size() != 2:
		if veh != null:
			for sz0 in [-1.0, 1.0]:
				veh._numero(cab, str(veh.numero), Vector3(0, -2.20, sz0 * 2.83), 0.0 if sz0 > 0.0 else PI, 80, 0.0030, Color(0.08, 0.08, 0.09), 0.0, "%d")
		return
	if f == "rivetee":
		_livree_jaune(cab, f, vantaux, altitudes, miroir)
	else:
		_livree_bordeaux(cab, f, vantaux, altitudes, miroir)


static func _livree_jaune(cab: Node3D, f: String, vantaux: Dictionary, altitudes: Array, miroir: bool) -> void:
	var noir: Color = Color(0.08, 0.08, 0.09)
	var d: float = demi_porte(f)
	for sx in [-1.0, 1.0]:
		# « LE MONT-DORE » en grandes lettres étroites, réparti sur les quatre panneaux (aucune lettre à cheval)
		var zs: Array = [-(d + 0.40), -d * 0.5, d * 0.5, d + 0.40]
		var mots: Array = ["LE", "MON", "T-D", "ORE"]
		for k in range(4):
			var u: float = zs[k]
			_texte_flanc(cab, f, vantaux, sx, mots[k], -sx * u, -2.05, 0.205, noir, miroir, 1.45, 0.84)
	for sz in [-1.0, 1.0]:
		_texte_bout(cab, f, sz, str(altitudes[0]), -0.74, -2.10, 0.19, noir, true, miroir)
		_texte_bout(cab, f, sz, str(altitudes[1]), 0.74, -1.96, 0.19, noir, true, miroir)
		# soleil orange, deux pentes vertes en M et un trait blanc
		var o: Vector2 = Vector2(0.0, -2.16)
		var rond: PackedVector2Array = PackedVector2Array()
		for a in range(14):
			rond.append(o + Vector2(0.02 + 0.11 * cos(TAU * a / 14.0), 0.26 + 0.11 * sin(TAU * a / 14.0)))
		_dessin_bout(cab, f, sz, rond, "sancy_orange", 0.005)
		_dessin_bout(cab, f, sz, _pts([[-0.40, 0.0], [-0.12, 0.27], [0.02, 0.10], [0.16, 0.25], [0.40, 0.0], [0.27, 0.0], [0.15, 0.13], [0.02, -0.02], [-0.13, 0.14], [-0.27, 0.0]], o), "sancy_vert_clair", 0.008)
		_dessin_bout(cab, f, sz, _pts([[-0.30, 0.17], [0.30, 0.22], [0.30, 0.20], [-0.30, 0.145]], o), "sancy_blanc", 0.011)


static func _sapin(cab: Node3D, f: String, vantaux: Dictionary, sx: float, u: float, y: float, h: float, m: String) -> void:
	var p: Array = []
	var g: Array = []
	for k in range(4):
		var yk: float = h * (0.12 + 0.22 * k)
		var l: float = h * 0.26 * (1.0 - 0.21 * k)
		p.append([l, yk])
		p.append([l * 0.45, yk + h * 0.17])
		g.append([-l, yk])
		g.append([-l * 0.45, yk + h * 0.17])
	g.reverse()
	var tout: Array = [[h * 0.03, 0.0], [h * 0.03, h * 0.12]] + p + [[0.0, h]] + g + [[-h * 0.03, h * 0.12], [-h * 0.03, 0.0]]
	_dessin(cab, f, vantaux, sx, _pts(tout, Vector2(u, y)), m, 0.009)


static func _livree_bordeaux(cab: Node3D, f: String, vantaux: Dictionary, altitudes: Array, miroir: bool) -> void:
	var blanc: Color = Color(0.93, 0.93, 0.90)
	# flanc x+ : massif blanc à arêtes bordeaux, qui monte sur les vitres, éclats de neige (photo) ;
	# flanc x− : crête verte, piste blanche, sapins verts et blancs, nuage et parapente
	var bas: float = -2.33
	_dessin(cab, f, vantaux, 1.0, _pts([[-2.10, bas], [-2.10, -1.80], [-1.86, -1.62], [-1.66, -1.36], [-1.50, -1.46], [-1.30, -1.16], [-1.14, -1.38],
		[-0.98, -1.30], [-0.84, -1.50], [-0.62, -1.56], [-0.30, -1.74], [0.10, -1.70], [0.42, -1.86], [0.80, -1.72], [1.10, -1.84], [1.46, -1.66], [1.80, -1.90], [2.05, -1.98],
		[2.05, -2.12], [1.2, -2.22], [0.2, -2.16], [-0.8, bas]]), "sancy_blanc", 0.006)
	for tr in [[[-1.68, -1.42], [-1.56, -1.70], [-1.62, -1.72], [-1.74, -1.60]], [[-1.30, -1.22], [-1.12, -1.62], [-1.20, -1.64], [-1.36, -1.44]], [[-0.98, -1.36], [-0.80, -1.72], [-0.90, -1.74]],
			[[-1.90, -1.80], [-1.50, -2.02], [-1.52, -2.06], [-1.94, -1.88]], [[-1.20, -1.90], [-0.70, -2.06], [-0.72, -2.10], [-1.24, -1.96]], [[0.05, -1.80], [0.50, -2.02], [0.44, -2.06], [0.0, -1.88]],
			[[1.05, -1.90], [1.55, -1.80], [1.50, -1.86], [1.10, -1.98]]]:
		_dessin(cab, f, vantaux, 1.0, _pts(tr), "bordeaux_sancy", 0.009)
	for ec in [[-1.75, -0.80, 0.07], [-1.52, -0.62, 0.05], [-1.36, -0.88, 0.06], [-1.18, -0.70, 0.04], [-1.02, -0.92, 0.05], [-1.60, -1.05, 0.05], [0.95, -0.70, 0.05], [1.25, -0.58, 0.07], [1.50, -0.82, 0.05]]:
		_dessin(cab, f, vantaux, 1.0, _pts([[-1.0, 0.1], [0.1, 1.0], [1.0, -0.2], [-0.2, -0.9]], Vector2(ec[0], ec[1]), ec[2]), "sancy_blanc", 0.006)
	var cr: Array = [[-2.0, -1.62], [-1.74, -1.30], [-1.60, -1.42], [-1.40, -1.08], [-1.20, -1.36], [-0.96, -1.22], [-0.70, -1.52], [-0.40, -1.46], [-0.10, -1.72]]
	for k in range(cr.size() - 1):
		var a: Vector2 = Vector2(cr[k][0], cr[k][1])
		var b: Vector2 = Vector2(cr[k + 1][0], cr[k + 1][1])
		var n: Vector2 = (b - a).orthogonal().normalized() * 0.022
		_dessin(cab, f, vantaux, -1.0, PackedVector2Array([a - n, b - n, b + n, a + n]), "sancy_vert", 0.007)
	_dessin(cab, f, vantaux, -1.0, _pts([[-1.34, -1.40], [-1.10, -1.62], [-1.24, -1.80], [-0.86, -2.00], [-1.02, -2.16], [-0.66, bas], [-0.92, bas], [-1.26, -2.16], [-1.08, -2.00], [-1.44, -1.80], [-1.28, -1.62]]), "sancy_blanc", 0.007)
	for s in [[-1.86, 0.62, 1], [-0.42, 0.70, 0], [0.30, 0.62, 1], [0.92, 1.05, 1], [1.22, 0.62, 0], [1.56, 0.86, 1], [-1.60, 0.42, 0]]:
		_sapin(cab, f, vantaux, -1.0, s[0], bas, s[1], "sancy_vert" if int(s[2]) == 1 else "sancy_blanc")
	for nu in [[0.72, -0.46, 0.20], [0.92, -0.42, 0.16], [0.55, -0.50, 0.13], [-1.62, -0.52, 0.12], [-1.50, -0.50, 0.09]]:
		var c: PackedVector2Array = PackedVector2Array()
		for a2 in range(14):
			c.append(Vector2(float(nu[0]) + float(nu[2]) * cos(TAU * a2 / 14.0), float(nu[1]) + float(nu[2]) * 0.62 * sin(TAU * a2 / 14.0)))
		_dessin(cab, f, vantaux, -1.0, c, "sancy_blanc", 0.006 + 0.0006 * float(nu[2]) * 10.0)
	# voile du parapente (croissant à caissons), suspentes et pilote
	var o: Vector2 = Vector2(1.62, -1.22)
	for kc in range(7):
		var t0: float = lerpf(2.75, 0.75, kc / 7.0)
		var t1: float = lerpf(2.75, 0.75, (kc + 0.80) / 7.0)
		_dessin(cab, f, vantaux, -1.0, PackedVector2Array([o + Vector2(cos(t0), sin(t0)) * 0.40, o + Vector2(cos(t1), sin(t1)) * 0.40, o + Vector2(cos(t1), sin(t1)) * 0.56, o + Vector2(cos(t0), sin(t0)) * 0.56]), "sancy_blanc", 0.007)
	for ang in [2.65, 2.0, 1.4, 0.85]:
		var h: Vector2 = o + Vector2(cos(ang), sin(ang)) * 0.40
		_dessin(cab, f, vantaux, -1.0, PackedVector2Array([o + Vector2(-0.006, 0), o + Vector2(0.006, 0), h + Vector2(0.004, 0), h - Vector2(0.004, 0)]), "sancy_blanc", 0.008)
	_dessin(cab, f, vantaux, -1.0, _pts([[-0.05, -0.12], [0.07, -0.10], [0.05, 0.02], [-0.03, 0.03]], o), "sancy_blanc", 0.007)
	# bande crème au bas de caisse, au milieu des flancs (photos)
	for sx in [-1.0, 1.0]:
		_dessin(cab, f, vantaux, sx, _pts([[-0.62, -2.555], [0.62, -2.555], [0.62, -2.36], [-0.62, -2.36]]), "sancy_blanc", 0.012)
	for sz in [-1.0, 1.0]:
		_texte_bout(cab, f, sz, "%d m" % int(altitudes[1]), -0.50, -1.64, 0.085, blanc, true, miroir)
		_texte_bout(cab, f, sz, "%d m" % int(altitudes[0]), 0.50, -1.86, 0.085, blanc, true, miroir)
		# emblème : crête jaune-vert en M, bonhomme blanc aux bras levés, goutte verte à gauche, goutte rouge à droite
		var g: Vector2 = Vector2(0.0, -1.73)
		var k: float = 1.08
		_dessin_bout(cab, f, sz, _pts([[-0.25, 0.014], [-0.16, 0.12], [-0.07, 0.20], [-0.005, 0.172], [0.097, 0.25], [0.18, 0.236], [0.278, 0.111], [0.25, 0.085], [0.125, 0.07],
			[0.078, 0.111], [-0.028, 0.056], [-0.083, 0.083], [-0.208, -0.02]], g, k), "sancy_jaune", 0.006)
		_dessin_bout(cab, f, sz, _pts([[-0.35, -0.097], [-0.32, -0.056], [-0.27, -0.048], [-0.20, -0.07], [-0.14, -0.139], [-0.11, -0.222], [-0.25, -0.18], [-0.33, -0.14]], g, k), "sancy_vert_clair", 0.007)
		_dessin_bout(cab, f, sz, _pts([[0.355, 0.056], [0.33, 0.092], [0.29, 0.10], [0.22, 0.07], [0.167, 0.0], [0.117, -0.106], [0.222, -0.042], [0.32, 0.0]], g, k), "sancy_rouge_vif", 0.007)
		var tete: PackedVector2Array = PackedVector2Array()
		for at in range(12):
			tete.append(g + Vector2(-0.055 + 0.040 * cos(TAU * at / 12.0), -0.003 + 0.040 * sin(TAU * at / 12.0)) * k)
		_dessin_bout(cab, f, sz, tete, "sancy_blanc", 0.010)
		_dessin_bout(cab, f, sz, _pts([[-0.167, -0.05], [-0.083, -0.07], [-0.01, -0.055], [0.05, 0.03], [0.085, 0.042], [0.09, -0.02], [0.083, -0.083], [0.133, -0.167], [0.014, -0.17], [-0.06, -0.25], [-0.085, -0.22],
			[-0.097, -0.139]], g, k), "sancy_blanc", 0.010)
		_texte_bout(cab, f, sz, "LE MONT-DORE", 0.0, -2.085, 0.125, blanc, true, miroir)
		_texte_bout(cab, f, sz, "Où la vie prend des couleurs", 0.0, -2.20, 0.076, blanc, false, miroir)
		_texte_bout(cab, f, sz, "Du haut de ses 1885 m, le Puy de Sancy domine le Massif central" if sz > 0.0 else "De la rencontre de la Dore et de la Dogne naît la Dordogne",
			0.0, -2.395, 0.068, blanc, true, miroir)


# --- intérieur --------------------------------------------------------------------------------------------------------

## Aménagement d'après photos : on y est debout, ni banquette ni pupitre ; un simple boîtier de commande.
static func interieur(cab: Node3D, f: String) -> void:
	var e: Vector3 = CabineMonoporteur.echelle("/" + f)
	var jaune: bool = f == "rivetee"
	var yp: float = -2.545                                         # dessus du plancher
	var d: float = demi_porte(f)
	var xi: float = 1.52 * e.x - 0.06
	var zi: float = 2.80 * e.z - 0.08
	var y1: float = -1.74 if jaune else -1.50
	var m_paroi: String = "peinture_gris" if jaune else "alu_pince"
	_b(cab, e, Vector3(2.0 * 1.38 * e.x, 0.05, 2.0 * zi - 0.10), Vector3(0, yp - 0.025, 0), "tapis_fonce" if jaune else "alu_use")
	if not jaune:
		for k in range(12):                                          # tôle larmée : fines nervures croisées
			_b(cab, e, Vector3(2.0 * 1.36 * e.x, 0.004, 0.012), Vector3(0, yp + 0.002, -zi + 0.25 + k * (2.0 * zi - 0.5) / 11.0), "alu_pince")
	var h_s: float = y1 - yp                                       # soubassement plein sous les vitres
	for sz in [-1.0, 1.0]:
		_b(cab, e, Vector3(2.0 * xi - 0.36, h_s, 0.02), Vector3(0, yp + h_s * 0.5, sz * (zi - 0.02)), m_paroi)
		_b(cab, e, Vector3(2.0 * xi - 0.30, 0.05, 0.07), Vector3(0, y1 + 0.01, sz * (zi - 0.045)), "alu_pince")
		for sx in [-1.0, 1.0]:
			var lf: float = zi - d - 0.22
			var zf: float = sz * (d + 0.06 + lf * 0.5)
			_b(cab, e, Vector3(0.02, h_s, lf), Vector3(sx * (1.40 * e.x), yp + h_s * 0.5, zf), m_paroi)
			_b(cab, e, Vector3(0.06, 0.05, lf), Vector3(sx * (xi - 0.03), y1 + 0.01, zf), "alu_pince")
			# colonnes d'aluminium de part et d'autre des portes, du plancher au plafond
			_tube(cab, e, Vector3(sx * (xi - 0.17), yp, sz * (d + 0.10)), Vector3(sx * (xi - 0.17), -0.16, sz * (d + 0.10)), 0.024 if jaune else 0.032, "alu_pince", 12)
			# deux barres à noix noires devant les vitres du flanc
			for hb in ([0.98, 1.36] if not jaune else [0.95, 1.42]):
				_tube(cab, e, Vector3(sx * (xi - 0.09), yp + hb, sz * (d + 0.10)), Vector3(sx * (xi - 0.09), yp + hb, sz * (zi - 0.12)), 0.014, "alu_pince")
				for zn in [d + 0.14, (d + zi) * 0.5, zi - 0.14]:
					_b(cab, e, Vector3(0.05, 0.05, 0.06), Vector3(sx * (xi - 0.09), yp + hb, sz * float(zn)), "noir_mat")
		for hb2 in ([0.98, 1.36] if not jaune else [0.95, 1.42]):
			_tube(cab, e, Vector3(-xi + 0.09, yp + hb2, sz * (zi - 0.12)), Vector3(xi - 0.09, yp + hb2, sz * (zi - 0.12)), 0.014, "alu_pince")
			for xn in [-0.62, 0.0, 0.62]:
				_b(cab, e, Vector3(0.06, 0.05, 0.05), Vector3(xn, yp + hb2, sz * (zi - 0.12)), "noir_mat")
	# plafond clair à nervures, gaines, éclairage
	_b(cab, e, Vector3(2.0 * xi - 0.20, 0.02, 2.0 * zi - 0.25), Vector3(0, -0.13, 0), "creme_interieur" if jaune else "alu_use")
	for kx in range(5):
		_b(cab, e, Vector3(2.0 * xi - 0.24, 0.035, 0.05), Vector3(0, -0.155, -zi + 0.35 + kx * (2.0 * zi - 0.7) / 4.0), m_paroi)
	for sxp in [-1.0, 1.0]:
		_b(cab, e, Vector3(0.10, 0.045, 0.62), Vector3(sxp * 0.42, -0.165, 0), "neon")
		_b(cab, e, Vector3(0.14, 0.03, 0.70), Vector3(sxp * 0.42, -0.150, 0), "blanc_plaque")
	if jaune:
		# inclinomètre rouge à bille sur le montant, porte de secours du bout : sa crémone
		_b(cab, e, Vector3(0.035, 0.42, 0.11), Vector3(-xi + 0.02, -0.62, d + 0.10), "cabine_rouge")
		_b(cab, e, Vector3(0.02, 0.26, 0.035), Vector3(-xi + 0.045, -0.62, d + 0.10), "blanc_plaque")
		_b(cab, e, Vector3(0.04, 0.22, 0.03), Vector3(0.27, -1.30, zi - 0.03), "acier")
	else:
		# deux coffres sous le plafond aux têtes de porte, plaque du constructeur, boîtier gris de l'agent près de la porte
		for sz2 in [-1.0, 1.0]:
			for sx2 in [-1.0, 1.0]:
				_b(cab, e, Vector3(0.30, 0.16, 0.34), Vector3(sx2 * (xi - 0.20), -0.24, sz2 * (d + 0.10)), "alu_use")
		_b(cab, e, Vector3(0.62, 0.12, 0.02), Vector3(0, -0.24, -(zi - 0.30)), "blanc_plaque")
		_b(cab, e, Vector3(0.20, 0.30, 0.12), Vector3(-xi + 0.10, -1.36, d + 0.32), "peinture_gris")
		_b(cab, e, Vector3(0.02, 0.05, 0.03), Vector3(-xi + 0.21, -1.36, d + 0.38), "noir_mat")
	# consignes : un panneau blanc à texte court, sur la vitre fixe
	_b(cab, e, Vector3(0.006, 0.30, 0.22), Vector3(xi + 0.005, -0.72, -(d + 0.34)), "blanc_plaque")
	for kl in range(5):
		_b(cab, e, Vector3(0.004, 0.014, 0.16), Vector3(xi - 0.001, -0.62 - 0.045 * kl, -(d + 0.34)), "noir_mat")


# --- suspente en treillis ---------------------------------------------------------------------------------------------

## Axe d'articulation de la suspente, au-dessus du porteur : dans le haut de la poutre du chariot, à hauteur du dessus
## des galets (photos). ESTIMÉ sur photo, au dixième de la longueur du chariot.
const Y_PIVOT: float = 0.32
## Plancher de la nacelle de visite, en part de la distance toit de la caisse → axe d'articulation (0,70 mesuré sur
## photo) ; son garde-corps dépasse un peu l'axe (1,08).
const NACELLE_PLANCHER: float = 0.70
const NACELLE_LISSE: float = 1.08


## Barre plate ou membrure de cornière entre deux points d'un flanc (`hors` : normale du flanc).
static func _plat(v: Node3D, a: Vector3, b: Vector3, l: float, m: String, hors: Vector3 = Vector3.RIGHT, e: float = 0.03) -> void:
	RemonteeKit.caisson(v, PackedVector3Array([a, b]), l, l, e, m, hors)


## Chariot bordeaux du n° 2 (photos) : la poutre est à hauteur des galets, haute à la tête et fine à ses bouts, qui
## portent chacun un second longeron bas d'où sortent les galets ; plaques de bout, butoir orange à l'amont. Huit
## galets par paires, longueur 3,3 m, comme avant (CabineMonoporteur._chariot_huit). Cotes ESTIMÉES sur photo.
static func chariot(v: VehiculeRemontee, ch: Node3D, c: float) -> void:
	var m: String = "bordeaux_sancy"
	var r: float = 0.125
	var e: float = 0.36
	var yg: float = r + PyloneRemontee.R_CABLE
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	for z0 in [-1.20, -0.52, 0.52, 1.20]:
		var pn: Node3D = v._paire_tph(ch, 0.0, z0, e)
		for sj in [-1.0, 1.0]:
			CabineMonoporteur._galet_voile(v, pn, Vector3(0, yg, sj * e * 0.5), r)
		for sf in [-1.0, 1.0]:
			RemonteeKit.boite_en(pn, Vector3(0.018, 0.10, e + 0.20), Vector3(sf * 0.080, yg - 0.03, 0), m)
		RemonteeKit.cylindre(pn, 0.030, 0.030, 0.30, Transform3D(ax, Vector3(0, yg - 0.03, 0)), "acier", 10)
	for sp in [-1.0, 1.0]:
		for sf2 in [-1.0, 1.0]:
			# poutre maîtresse en fuseau : de la tête (0,46 m) à son bout (0,17 m)
			_plat2(ch, Vector3(sf2 * 0.150, 0.265, 0), Vector3(sf2 * 0.150, 0.265, sp * 0.24), 0.46, 0.46, 0.035, m)
			_plat2(ch, Vector3(sf2 * 0.150, 0.265, sp * 0.24), Vector3(sf2 * 0.150, 0.130, sp * 1.10), 0.46, 0.17, 0.035, m)
			# second longeron, bas, jusqu'à la plaque de bout ; ses deux semelles
			_plat2(ch, Vector3(sf2 * 0.118, 0.115, sp * 0.86), Vector3(sf2 * 0.118, 0.115, sp * 1.62), 0.13, 0.13, 0.024, m)
			RemonteeKit.boite_en(ch, Vector3(0.055, 0.014, 0.70), Vector3(sf2 * 0.140, 0.178, sp * 1.27), m)
			RemonteeKit.boite_en(ch, Vector3(0.055, 0.014, 0.70), Vector3(sf2 * 0.140, 0.052, sp * 1.27), m)
			# gros axes apparents et boulons
			for q in [Vector2(0.55, 0.20), Vector2(1.20, 0.115)]:
				RemonteeKit.cylindre(ch, 0.036, 0.036, 0.03, Transform3D(ax, Vector3(sf2 * 0.176, q.y, sp * q.x)), "acier", 10)
			for kb in range(4):
				RemonteeKit.cylindre(ch, 0.013, 0.013, 0.02, Transform3D(ax, Vector3(sf2 * 0.172, 0.16 - 0.02 * (kb % 2), sp * (0.82 + 0.07 * kb))), "acier", 6)
			# étrier de garde-câble sous la poutre, de part et d'autre du porteur
			RemonteeKit.boite_en(ch, Vector3(0.016, 0.16, 0.15), Vector3(sf2 * 0.066, -0.01, sp * 0.80), m)
			RemonteeKit.boite_en(ch, Vector3(0.016, 0.15, 0.13), Vector3(sf2 * 0.066, 0.0, sp * 1.53), m)
		# dessus de la tête, mâchoires du frein
		RemonteeKit.boite_en(ch, Vector3(0.30, 0.03, 0.26), Vector3(0, 0.485, sp * 0.12), m)
		RemonteeKit.caisson(ch, PackedVector3Array([Vector3(0, 0.485, sp * 0.24), Vector3(0, 0.345, sp * 0.68)]), 0.03, 0.03, 0.30, m, Vector3.RIGHT)
		for sm in [-1.0, 1.0]:
			RemonteeKit.boite_en(ch, Vector3(0.045, 0.11, 0.24), Vector3(sm * 0.060, 0.015, sp * 0.20), "peinture_anthracite")
			# axe et levier noir du frein à main, au flanc de la poutre
			var pl: Vector3 = Vector3(sm * 0.215, 0.33, sp * 0.46)
			RemonteeKit.cylindre(ch, 0.045, 0.045, 0.10, Transform3D(ax, pl), "noir_mat", 12)
			RemonteeKit.barre(ch, pl + Vector3(sm * 0.04, 0, 0), pl + Vector3(sm * 0.04, -0.26, sp * -0.06), 0.018, "noir_mat", 6)
		# plaque de bout et butoir
		RemonteeKit.boite_en(ch, Vector3(0.32, 0.36, 0.05), Vector3(0, 0.215, sp * 1.645), m)
		RemonteeKit.boite_en(ch, Vector3(0.18, 0.13, 0.08), Vector3(0, 0.30, sp * 1.71), "orange_sabot" if sp < 0.0 else "noir_mat")
	# flasques vers l'attache des deux tracteurs, mordache claire, culots
	var yt: float = -Telepherique.Y_TRACTEUR_TPH
	for sl in [-1.0, 1.0]:
		RemonteeKit.boite_en(ch, Vector3(0.030, 0.12 - (yt - 0.05), 0.40), Vector3(sl * 0.185, (0.12 + yt - 0.05) * 0.5, 0), m)
	RemonteeKit.boite_en(ch, Vector3(0.40, 0.10, 0.62), Vector3(0, yt, 0), "alu_pince")
	for xt in [-Telepherique.E_TRACTEURS, Telepherique.E_TRACTEURS]:
		for st in [-1.0, 1.0]:
			RemonteeKit.cylindre(ch, 0.026, 0.05, 0.30, Transform3D(Basis(Vector3.RIGHT, st * PI * 0.5), Vector3(xt, yt, st * 0.46)), "noir_mat", 10)


static func _plat2(n: Node3D, a: Vector3, b: Vector3, l0: float, l1: float, e: float, m: String) -> void:
	RemonteeKit.caisson(n, PackedVector3Array([a, b]), l0, l1, e, m, Vector3.RIGHT)


## Suspente du n° 2 (photos) : quatre membrures claires, en A sur chaque flanc, sommet au gros palier du chariot, de
## part et d'autre du porteur (ligne sans pylône). Une croix en bas, UNE tôle au tiers, un V renversé au-dessus, une
## ceinture sous la nacelle ; plus haut, les membrures seules. Nacelle collée au flanc extérieur, contre le chariot ;
## échelle à son bout AVAL, du toit à la nacelle, en dehors du treillis.
static func treillis(v: VehiculeRemontee, c: float, y_toit: float) -> void:
	var m: String = "cabine_blanche"
	var y0: float = Y_PIVOT
	var yb: float = y_toit + 0.10
	var pt: Callable = func(sx: float, sz: float, u: float) -> Vector3:
		return Vector3(sx * lerpf(0.30, 0.60, u), lerpf(y0, yb, u), sz * lerpf(0.07, 0.98, u))
	var u1: float = 0.36
	var u2: float = 0.66
	for sx in [-1.0, 1.0]:
		# tête en ogive : flasque, moyeu clair, boulons
		var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
		RemonteeKit.cylindre(v, 0.15, 0.15, 0.07, Transform3D(ax, Vector3(sx * 0.30, y0, 0)), m, 24)
		RemonteeKit.boite_en(v, Vector3(0.05, 0.42, 0.26), Vector3(sx * 0.31, y0 - 0.21, 0), m)
		RemonteeKit.cylindre(v, 0.055, 0.055, 0.22, Transform3D(ax, Vector3(sx * 0.24, y0, 0)), "acier", 14)
		for kb in range(6):
			RemonteeKit.cylindre(v, 0.013, 0.013, 0.02, Transform3D(ax, Vector3(sx * 0.340, y0 + cos(TAU * kb / 6.0) * 0.10, sin(TAU * kb / 6.0) * 0.10)), "acier_noir", 6)
		for sz in [-1.0, 1.0]:
			# membrure en cornière : aile au flanc, aile en retour
			_plat(v, pt.call(sx, sz, 0.0), pt.call(sx, sz, 1.0), 0.13, m, Vector3.RIGHT, 0.022)
			var dv: Vector3 = Vector3(-sx * 0.055, 0, sz * 0.050)
			_plat(v, (pt.call(sx, sz, 0.12) as Vector3) + dv, (pt.call(sx, sz, 1.0) as Vector3) + dv, 0.022, m, Vector3.RIGHT, 0.11)
			RemonteeKit.boite_en(v, Vector3(0.26, 0.10, 0.26), Vector3(sx * 0.60, y_toit + 0.05, sz * 0.98), m)
		var g0: Vector3 = Vector3(sx * lerpf(0.30, 0.60, u1), lerpf(y0, yb, u1), 0)
		for sz1 in [-1.0, 1.0]:
			_plat(v, pt.call(sx, sz1, u2), g0, 0.075, m)
			_plat(v, pt.call(sx, sz1, u2), pt.call(sx, -sz1, 1.0), 0.075, m)
		_plat(v, pt.call(sx, -1.0, u1), pt.call(sx, 1.0, u1), 0.075, m)
		_plat(v, pt.call(sx, -1.0, u2), pt.call(sx, 1.0, u2), 0.090, m)
		var qc: Vector3 = Vector3(sx * lerpf(0.30, 0.60, 0.80), lerpf(y0, yb, 0.80), 0)
		for g in [g0, pt.call(sx, -1.0, u2), pt.call(sx, 1.0, u2), qc]:
			RemonteeKit.boite_en(v, Vector3(0.012, 0.20, 0.20), (g as Vector3) + Vector3(sx * 0.024, 0, 0), m)
			for kr in range(4):
				RemonteeKit.boite_en(v, Vector3(0.012, 0.018, 0.018), (g as Vector3) + Vector3(sx * 0.034, 0.06 if kr % 2 else -0.06, 0.06 if kr < 2 else -0.06), "acier_noir")
	for sz3 in [-1.0, 1.0]:
		for uu in [u1, u2]:
			_plat(v, pt.call(-1.0, sz3, uu), pt.call(1.0, sz3, uu), 0.075, m, Vector3.BACK)
		for sd in [-1.0, 1.0]:
			_plat(v, pt.call(-sd, sz3, u1), pt.call(sd, sz3, u2), 0.060, m, Vector3.BACK)
			_plat(v, pt.call(-sd, sz3, u2), pt.call(sd, sz3, 1.0), 0.060, m, Vector3.BACK)
	# l'unique tôle dans le treillis, au tiers de la hauteur
	var pm: Vector3 = pt.call(1.0, 1.0, u2)
	RemonteeKit.boite_en(v, Vector3(2.0 * pm.x - 0.08, 0.025, 2.0 * pm.z - 0.08), Vector3(0, pm.y + 0.03, 0), "alu_pince")
	# nacelle : sur le flanc extérieur, centrée sur l'axe du mât, contre le chariot
	var yn: float = lerpf(y_toit, y0, NACELLE_PLANCHER)
	var yl: float = lerpf(y_toit, y0, NACELLE_LISSE)
	var un: float = (y0 - yn) / (y0 - yb)
	var x0: float = (pt.call(1.0, 1.0, un) as Vector3).x + 0.05
	var x1: float = x0 + 0.48
	var dz: float = 0.45
	var t: float = 0.045
	RemonteeKit.boite_en(v, Vector3(x1 - x0, 0.03, 2.0 * dz), Vector3(c * (x0 + x1) * 0.5, yn, 0), "alu_pince")
	for sz4 in [-1.0, 1.0]:
		RemonteeKit.boite_en(v, Vector3(x1 - x0, 0.17, 0.022), Vector3(c * (x0 + x1) * 0.5, yn + 0.085, sz4 * dz), m)
		for xx in [x0, x1]:
			RemonteeKit.boite_en(v, Vector3(t, yl - yn, t), Vector3(c * xx, (yl + yn) * 0.5, sz4 * dz), m)
		for fr in ([0.60, 1.0] if sz4 < 0.0 else [1.0]):          # (bout aval ouvert à mi-hauteur : l'échelle y arrive)
			RemonteeKit.boite_en(v, Vector3(x1 - x0 - t, t, t), Vector3(c * (x0 + x1) * 0.5, lerpf(yn, yl, fr) - t * 0.5, sz4 * dz), m)
		# jambette, du bord extérieur du plancher à la membrure
		RemonteeKit.barre(v, Vector3(c * (x1 - 0.04), yn - 0.02, sz4 * (dz - 0.04)), Vector3(c * (pt.call(1.0, 1.0, u2) as Vector3).x, lerpf(y0, yb, u2 - 0.06), sz4 * (pt.call(1.0, 1.0, u2 - 0.06) as Vector3).z), 0.024, m, 4)
	RemonteeKit.boite_en(v, Vector3(0.022, 0.17, 2.0 * dz), Vector3(c * x1, yn + 0.085, 0), m)
	for fr2 in [0.60, 1.0]:
		RemonteeKit.boite_en(v, Vector3(t, t, 2.0 * dz - t), Vector3(c * x1, lerpf(yn, yl, fr2) - t * 0.5, 0), m)
	# échelle : pied sur le toit en dehors du treillis, tête dans la nacelle ; barreaux en travers de la voie
	var xe: float = (x0 + x1) * 0.5
	var pied: Vector3 = Vector3(c * xe, y_toit + 0.02, 1.28)
	var tete: Vector3 = Vector3(c * xe, yn + 0.55, dz - 0.09)
	for se in [-0.17, 0.17]:
		_plat(v, pied + Vector3(se, 0, 0), tete + Vector3(se, 0, 0), 0.055, m, Vector3.RIGHT, 0.028)
	var n_e: int = int((tete.y - pied.y) / 0.28)
	for ke in range(1, n_e + 1):
		var q: Vector3 = pied.lerp(tete, float(ke) * 0.28 / (tete.y - pied.y))
		RemonteeKit.barre(v, q - Vector3(0.17, 0, 0), q + Vector3(0.17, 0, 0), 0.014, m, 5)
	# amortisseur d'oscillations, de la tête du chariot à la première ceinture (corps noir, tige claire), flanc intérieur
	var a0: Vector3 = Vector3(-c * 0.42, -0.10, -0.34)
	var a1: Vector3 = (pt.call(-c, -1.0, u1) as Vector3) + Vector3(-c * 0.06, -0.10, 0.02)
	RemonteeKit.barre(v, a0, a0.lerp(a1, 0.62), 0.042, "noir_mat", 8)
	RemonteeKit.barre(v, a0.lerp(a1, 0.62), a1, 0.020, "acier", 6)
	RemonteeKit.cylindre(v, 0.05, 0.05, 0.10, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), a0), "acier", 8)
