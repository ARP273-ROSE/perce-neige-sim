class_name CabineFunitel
extends RefCounted
## Cabine de funitel à pans, choisie ligne par ligne par la fin de la livrée (« /diamant », complément « cabines ») ;
## les autres funitels gardent la caisse commune (VehiculeRemontee._zeta_caisse).
## Dessinée d'après un reportage (consulté le 26/12/2026, rien n'en est repris) : grande cabine de 20 places à fond
## plat, flancs à deux pans (les vitres penchent vers le dehors jusqu'à la ceinture, le bas rentre), angles coupés,
## caisse anthracite, grandes baies teintées, deux vantaux coulissants d'aluminium clair sur CHAQUE flanc (vitre haute,
## bandeau ajouré au-dessus), trois joncs d'aluminium en pare-chocs au bas de caisse, numéro blanc en haut des bouts ;
## dedans : deux banquettes relevables sombres le long des bouts (10 places assises : fiche), barre de maintien le
## long des vitres, mains courantes au plafond, plafonnier. Pas de porte-skis extérieur sur les photos.
## Enveloppe de la caisse commune (2,93 × 2,83 × 2,30 m, plancher à 2,08 m sous le toit) : gares, quais, places et
## collisions inchangés. Cotes des pans, des baies et des vantaux : ESTIMÉES sur les photos.

const FORMES: Array = ["diamant"]
## Anneaux à huit côtés : [hauteur sous le toit, demi-largeur (x), demi-longueur (z), pan coupé, bande dessous].
const ANNEAUX: Array = [
	[0.00, 1.20, 1.15, 0.20, "toit"], [-0.10, 1.34, 1.29, 0.22, "cadre"], [-0.22, 1.37, 1.32, 0.22, "vitre"],
	[-1.30, 1.465, 1.415, 0.24, "cadre"], [-1.36, 1.465, 1.415, 0.24, "caisse"], [-1.95, 1.41, 1.36, 0.23, "alu"],
	[-2.00, 1.41, 1.36, 0.23, "joint"], [-2.03, 1.41, 1.36, 0.23, "alu"], [-2.08, 1.40, 1.35, 0.23, "joint"],
	[-2.11, 1.40, 1.35, 0.23, "alu"], [-2.16, 1.38, 1.33, 0.22, "dessous"], [-2.30, 1.22, 1.17, 0.20, ""]]
const MATIERES: Dictionary = {"toit": "peinture_anthracite", "cadre": "peinture_anthracite", "vitre": "vitre_teintee",
	"caisse": "peinture_anthracite", "alu": "alu_pince", "joint": "noir_mat", "dessous": "noir_mat", "dedans": "peinture_gris",
	"ajoure": "noir_mat"}
const DEMI_PORTE: float = 0.72          # demi-largeur de la baie des portes, sur chaque flanc
const Y_HAUT_PORTE: float = -0.16
const Y_BAS_PORTE: float = -2.08        # plancher
const COURSE_VANTAIL: float = 0.70


static func forme(teinte: String) -> String:
	var k: int = teinte.rfind("/")
	var f: String = teinte.substr(k + 1) if k >= 0 else ""
	return f if f in FORMES else ""


## Demi-largeur (x), demi-longueur (z) et pan coupé à la hauteur y.
static func _gabarit(y: float) -> Vector3:
	for i in range(ANNEAUX.size() - 1):
		var a: Array = ANNEAUX[i]
		var b: Array = ANNEAUX[i + 1]
		if y <= float(a[0]) and y >= float(b[0]):
			var u: float = (float(a[0]) - y) / (float(a[0]) - float(b[0]))
			return Vector3(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u))
	var d: Array = ANNEAUX[ANNEAUX.size() - 1]
	return Vector3(d[1], d[2], d[3])


static func _st(dico: Dictionary, m: String) -> SurfaceTool:
	if not dico.has(m):
		var s: SurfaceTool = SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		dico[m] = s
	return dico[m]


## Quadrilatère a, b, c, d vu du dehors (le dehors est du côté de `hors`), doublé d'une face de dedans si `dedans`.
static func _quad(dico: Dictionary, m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hors: Vector3, dedans: String = "") -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length() < 1e-9:
		n = (c - a).cross(d - a)
	var q: Array = [a, b, c, d] if n.dot(hors) < 0.0 else [a, d, c, b]     # (Godot : face avant en sens horaire)
	var s: SurfaceTool = _st(dico, m)
	for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
		s.add_vertex(v)
	if dedans != "":
		var e: Vector3 = hors.normalized() * 0.025
		var s2: SurfaceTool = _st(dico, dedans)
		for v2 in [q[0], q[3], q[2], q[0], q[2], q[1]]:
			s2.add_vertex((v2 as Vector3) - e)


static func _poser(parent: Node3D, dico: Dictionary, nom: String) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	for m in dico.keys():
		var s: SurfaceTool = dico[m]
		s.generate_normals()
		MeshMerge.valider(s, mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, RemonteeKit.mat(MATIERES.get(m, m)))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom
	mi.mesh = mesh
	parent.add_child(mi)
	return mi


## Bande du flanc sx entre z = za et zb, de y0 (haut) à y1 (bas), recoupée aux anneaux pour suivre les pans ; `dx` :
## saillie vers le dehors.
static func _bande_flanc(dico: Dictionary, m: String, sx: float, za: float, zb: float, y0: float, y1: float, dx: float, dedans: String = "") -> void:
	var ys: Array = [y0]
	for r in ANNEAUX:
		if float(r[0]) < y0 - 0.001 and float(r[0]) > y1 + 0.001:
			ys.append(float(r[0]))
	ys.append(y1)
	for i in range(ys.size() - 1):
		var xa: float = sx * (_gabarit(ys[i]).x + dx)
		var xb: float = sx * (_gabarit(ys[i + 1]).x + dx)
		_quad(dico, m, Vector3(xa, ys[i], za), Vector3(xa, ys[i], zb), Vector3(xb, ys[i + 1], zb), Vector3(xb, ys[i + 1], za),
			Vector3(sx, 0, 0), dedans)


## Caisse, vantaux, intérieur et numéros, dans `cab` (toit à y = 0) ; `v` : le véhicule (portes, numéros).
static func caisse(v: VehiculeRemontee, cab: Node3D) -> void:
	var dico: Dictionary = {}
	var n_a: int = ANNEAUX.size()
	for i in range(n_a - 1):
		var a: Array = ANNEAUX[i]
		var b: Array = ANNEAUX[i + 1]
		var bande: String = a[4]
		var dd: String = "" if bande == "vitre" else "dedans"
		var pa: Array = _huit(a)
		var pb: Array = _huit(b)
		for k in range(8):
			var k2: int = (k + 1) % 8
			var hors: Vector3 = ((pa[k] as Vector3) + (pa[k2] as Vector3)) * 0.5
			hors.y = 0.0
			if k == 0 or k == 4:
				# flanc (x = ±) : la baie des portes reste ouverte, de son linteau au plancher
				var sx: float = 1.0 if k == 0 else -1.0
				var ya: float = a[0]
				var yb: float = b[0]
				var za: float = (pa[k] as Vector3).z
				var zb: float = (pa[k2] as Vector3).z
				var zc: float = (pb[k] as Vector3).z
				var zd: float = (pb[k2] as Vector3).z
				if yb >= Y_HAUT_PORTE - 0.001 or ya <= Y_BAS_PORTE + 0.001:
					_quad(dico, bande, pa[k], pa[k2], pb[k2], pb[k], hors, dd)
					continue
				# (de part et d'autre des portes : vitre fixe étroite, encadrée)
				var xh: float = sx * float(a[1])
				var xl: float = sx * float(b[1])
				for q in [[za, zc], [zb, zd]]:
					var s_z: float = signf(float(q[0]))
					_quad(dico, bande, Vector3(xh, ya, q[0]), Vector3(xh, ya, s_z * DEMI_PORTE), Vector3(xl, yb, s_z * DEMI_PORTE),
						Vector3(xl, yb, q[1]), hors, dd)
				continue
			_quad(dico, bande, pa[k], pa[k2], pb[k2], pb[k], hors, dd)
	# toit et fond
	for bout in [[0, 1.0, "toit"], [n_a - 1, -1.0, "dessous"]]:
		var pr: Array = _huit(ANNEAUX[bout[0]])
		var c: Vector3 = Vector3(0, float(ANNEAUX[bout[0]][0]), 0)
		for k3 in range(8):
			var s3: SurfaceTool = _st(dico, bout[2])
			var t3: Array = [c, pr[k3], pr[(k3 + 1) % 8]]
			var n3: Vector3 = ((t3[1] as Vector3) - c).cross((t3[2] as Vector3) - c)
			if n3.y * float(bout[1]) > 0.0:
				t3 = [c, pr[(k3 + 1) % 8], pr[k3]]
			for q3 in t3:
				s3.add_vertex(q3)
	# arêtes des pans coupés et montants des baies : profilés anthracite devant le vitrage
	_poser(cab, dico, "Coque")
	for k4 in range(8):
		var h: Array = _huit(ANNEAUX[2])
		var l: Array = _huit(ANNEAUX[3])
		RemonteeKit.barre(cab, h[k4], l[k4], 0.035, "peinture_anthracite", 6)
	for sx2 in [-1.0, 1.0]:
		for sz2 in [-1.0, 1.0]:
			RemonteeKit.barre(cab, Vector3(sx2 * (_gabarit(-0.22).x + 0.005), -0.22, sz2 * (DEMI_PORTE + 0.03)),
				Vector3(sx2 * (_gabarit(-1.30).x + 0.005), -1.30, sz2 * (DEMI_PORTE + 0.03)), 0.03, "peinture_anthracite", 6)
		# linteau des portes : bandeau de couleur (photos : orange) et rail des vantaux
		RemonteeKit.boite_en(cab, Vector3(0.02, 0.09, 2.0 * DEMI_PORTE + 0.5), Vector3(sx2 * (_gabarit(-0.11).x + 0.012), -0.155, 0), "orange_perche")
		RemonteeKit.boite_en(cab, Vector3(0.05, 0.04, 4.0 * DEMI_PORTE - 0.2), Vector3(sx2 * (_gabarit(-0.20).x + 0.05), -0.20, 0), "alu_pince")
		# seuil d'aluminium
		RemonteeKit.boite_en(cab, Vector3(0.10, 0.03, 2.0 * DEMI_PORTE), Vector3(sx2 * (_gabarit(Y_BAS_PORTE).x - 0.04), Y_BAS_PORTE + 0.005, 0), "alu_pince")
	# vantaux : deux par flanc, coulissants, déboîtés puis glissés le long de la caisse
	for sx3 in [-1.0, 1.0]:
		for sz3 in [-1.0, 1.0]:
			var nv: Node3D = Node3D.new()
			nv.name = "Vantail%s%s" % ["Avant" if sz3 < 0.0 else "Arriere", "" if sx3 > 0.0 else "Miroir"]
			cab.add_child(nv)
			var dv: Dictionary = {}
			var z_m: float = sz3 * 0.012                      # (joint au milieu)
			var z_e: float = sz3 * DEMI_PORTE
			var z_i0: float = sz3 * 0.07                       # vitre entre deux montants d'aluminium
			var z_i1: float = sz3 * (DEMI_PORTE - 0.07)
			var e: float = 0.03
			_bande_flanc(dv, "alu", sx3, z_m, z_e, Y_HAUT_PORTE, -0.24, e, "dedans")
			_bande_flanc(dv, "ajoure", sx3, z_m, z_e, -0.24, -0.46, e, "dedans")
			_bande_flanc(dv, "alu", sx3, z_m, z_e, -0.46, -0.52, e, "dedans")
			_bande_flanc(dv, "alu", sx3, z_m, z_i0, -0.52, -1.24, e, "dedans")
			_bande_flanc(dv, "alu", sx3, z_i1, z_e, -0.52, -1.24, e, "dedans")
			_bande_flanc(dv, "vitre", sx3, z_i0, z_i1, -0.52, -1.24, e)
			_bande_flanc(dv, "alu", sx3, z_m, z_e, -1.24, Y_BAS_PORTE + 0.02, e, "dedans")
			_poser(nv, dv, "Vantail")
			# poignée
			RemonteeKit.barre(nv, Vector3(sx3 * (_gabarit(-1.45).x + e + 0.03), -1.45, sz3 * 0.10),
				Vector3(sx3 * (_gabarit(-1.75).x + e + 0.03), -1.75, sz3 * 0.10), 0.012, "acier", 6)
			v._portes.append([nv, Vector3.ZERO, Vector3(sx3 * 0.06, 0, sz3 * COURSE_VANTAIL)])
	_interieur(cab)
	# numéro blanc en haut des bouts et sur les flancs, à côté des portes
	var yn: float = -1.62
	for f in [[Vector3(-0.80, yn, _gabarit(yn).y + 0.03), 0.0], [Vector3(0.80, yn, -_gabarit(yn).y - 0.03), PI],
			[Vector3(_gabarit(yn).x + 0.03, yn, 0.94), PI * 0.5], [Vector3(-_gabarit(yn).x - 0.03, yn, -0.94), -PI * 0.5]]:
		v._numero(cab, "%d" % v.numero, f[0], f[1], 56, 0.0034, Color(1, 1, 1), 0.0, "%d")


## Les huit sommets d'un anneau, du flanc x+ en tournant (0-1 : flanc x+, 2-3 : bout z+, 4-5 : flanc x−, 6-7 : bout z−).
static func _huit(r: Array) -> Array:
	var y: float = r[0]
	var a: float = r[1]
	var b: float = r[2]
	var c: float = r[3]
	return [Vector3(a, y, -(b - c)), Vector3(a, y, b - c), Vector3(a - c, y, b), Vector3(-(a - c), y, b),
		Vector3(-a, y, b - c), Vector3(-a, y, -(b - c)), Vector3(-(a - c), y, -b), Vector3(a - c, y, -b)]


## Intérieur : plancher, banquettes relevables le long des bouts (assises aux places de la caisse commune : 0,485 m du
## plancher, z ±1,00), dossiers, barres de maintien, mains courantes au plafond, plafond clair et plafonnier.
static func _interieur(cab: Node3D) -> void:
	var yp: float = Y_BAS_PORTE
	RemonteeKit.boite_en(cab, Vector3(2.78, 0.03, 2.66), Vector3(0, yp, 0), "tapis_fonce")
	# plafond clair et plafonnier (EclairagesNuit éclaire la caisse la nuit)
	RemonteeKit.boite_en(cab, Vector3(2.50, 0.02, 2.40), Vector3(0, -0.13, 0), "peinture_gris")
	RemonteeKit.boite_en(cab, Vector3(1.60, 0.03, 0.34), Vector3(0, -0.155, 0), "blanc_plaque")
	for sz in [-1.0, 1.0]:
		# banquette : assise sombre ajourée sur consoles, relevable contre la paroi ; dossier en bandeau sous la vitre
		RemonteeKit.boite_en(cab, Vector3(2.62, 0.05, 0.42), Vector3(0, yp + 0.46, sz * 1.02), "feutre_anthracite")
		for xc in [-1.15, -0.40, 0.40, 1.15]:
			RemonteeKit.boite_en(cab, Vector3(0.04, 0.30, 0.34), Vector3(xc, yp + 0.25, sz * 1.10), "alu_pince")
		RemonteeKit.boite_en(cab, Vector3(2.50, 0.24, 0.12), Vector3(0, yp + 0.80, sz * 1.27), "feutre_anthracite")
		# barre de maintien le long de la vitre du bout
		RemonteeKit.barre(cab, Vector3(-1.10, yp + 1.42, sz * 1.27), Vector3(1.10, yp + 1.42, sz * 1.27), 0.018, "acier", 6)
		for xb in [-1.10, 0.0, 1.10]:
			RemonteeKit.barre(cab, Vector3(xb, yp + 1.42, sz * 1.27), Vector3(xb, yp + 1.42, sz * 1.34), 0.012, "acier", 4)
	# deux mains courantes sous le plafond, pendues par trois pattes, de part et d'autre du rang des passagers debout
	# (VehiculeRemontee._places_passagers : un rang en travers dans l'axe, z = 0) ; pas de colonne au plancher : elles
	# étaient dans le rang — place ESTIMÉE
	for sz2 in [-0.42, 0.42]:
		RemonteeKit.barre(cab, Vector3(-0.95, -0.30, sz2), Vector3(0.95, -0.30, sz2), 0.018, "acier", 8)
		for xh in [-0.95, 0.0, 0.95]:
			RemonteeKit.barre(cab, Vector3(xh, -0.30, sz2), Vector3(xh, -0.14, sz2), 0.012, "acier", 6)
