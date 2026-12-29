class_name CabineFunitel
extends RefCounted
## Cabines, cadres et suspentes des funitels, choisis ligne par ligne par la fin de la livrée (« /diamant », « /bandeau »…,
## complément « cabines ») ; sans elle, la caisse commune (VehiculeRemontee._zeta_caisse) et son cadre.
## Dessinées d'après des reportages (consultés les 26 et 27/12/2026, rien n'en est repris : ni photo, ni texte, ni
## marque). Même plancher (2,08 m sous le toit) et même enveloppe au sol que la caisse commune : gares et quais
## inchangés ; largeur, longueur, pans, baies : ESTIMÉS sur les photos. Portes sur UN flanc, du côté du quai (vu à
## la Perdrix : le flanc opposé est plein).
##   diamant      : 20 places (10 assises), Perdrix. Avec le modèle acheté « telecabine_10 » (hors dépôt), sa caisse
##                  ALLONGÉE (caisse_modele) ; sans lui, la caisse à pans dessinée ici.
##   bandeau      : 33 places debout, coque blanche ou de couleur, grande baie aux bouts, tampons de mousse aux angles.
##   galbee       : 24 places (12 assises dessinées, 19 à la fiche), coque arrondie sombre, baies qui tournent aux angles.
##   bulle        : 26 places (14 assises à la fiche), coque arrondie blanche, bandeau vitré continu.
##   bulle_haute  : 32 places debout, même coque, long bras de chaque côté.
##   anguleux     : 40 places debout, flancs penchés, arêtes vives, deux barres de liaison par train.
##   dmc          : double monocâble — deux câbles RAPPROCHÉS au-dessus d'une seule tige : cabine à pans coupés noire.

const FORMES: Array = ["diamant", "bandeau", "galbee", "bulle", "bulle_haute", "anguleux", "dmc"]
## Par forme : places (fiches) ; assis : places par banquette (0 : tout le monde debout) ; pas des places ; hs : du plan
## des câbles au toit ; ecart : entre les deux câbles d'une voie (3,4 et 3,2 m relevés à Péclet et à la Grande
## Rochette, ESTIMÉ ailleurs) ; masse à vide avec le chariot (fiches ; DMC : ESTIMÉE) ; bras : dessin de la suspente.
const FICHES: Dictionary = {
	"diamant": {"places": 20, "assis": 5, "pas": 0.46, "hs": 0.60, "ecart": 3.4, "masse": 1600.0, "bras": "court"},
	"bandeau": {"places": 33, "assis": 0, "hs": 1.00, "ecart": 3.4, "masse": 2016.0, "bras": "courbe"},
	"galbee": {"places": 24, "assis": 6, "pas": 0.42, "hs": 1.00, "ecart": 3.4, "masse": 2200.0, "bras": "courbe"},
	"bulle": {"places": 26, "assis": 6, "pas": 0.42, "hs": 1.00, "ecart": 3.2, "masse": 2500.0, "bras": "haut"},
	"bulle_haute": {"places": 32, "assis": 0, "hs": 1.50, "ecart": 3.2, "masse": 2470.0, "bras": "haut"},
	"anguleux": {"places": 40, "assis": 0, "hs": 0.80, "ecart": 3.4, "masse": 2310.0, "bras": "court"},
	"dmc": {"places": 25, "assis": 0, "hs": 2.00, "ecart": 0.9, "masse": 1500.0, "bras": "mat"}}
const E_COMMUN: float = 3.4             # caisse commune (sans livrée de funitel)
const HS_COMMUN: float = 1.30
const PLACES_COMMUN: int = 30

## Anneaux de la coque, du toit au fond : [hauteur sous le toit, demi-largeur (x), demi-longueur (z), arrondi d'angle,
## matières de la bande dessous : bout, angle, flanc]. « seg » : facettes par angle.
const COQUES: Dictionary = {
	"diamant": {"seg": 1, "porte": 0.94, "anneaux": [
		[0.00, 1.10, 1.10, 0.16, "toit", "toit", "toit"], [-0.10, 1.20, 1.20, 0.17, "caisse", "caisse", "caisse"],
		[-0.16, 1.21, 1.21, 0.17, "alu", "caisse", "alu"], [-0.32, 1.24, 1.24, 0.17, "vitre", "caisse", "vitre"],
		[-1.22, 1.40, 1.36, 0.18, "vitre", "caisse", "alu"], [-1.86, 1.35, 1.31, 0.18, "alu", "caisse", "alu"],
		[-1.93, 1.34, 1.30, 0.18, "joint", "caisse", "joint"], [-1.96, 1.34, 1.30, 0.18, "alu", "caisse", "alu"],
		[-2.12, 1.31, 1.27, 0.18, "dessous", "dessous", "dessous"], [-2.30, 1.18, 1.14, 0.16, "", "", ""]]},
	"bandeau": {"seg": 4, "porte": 0.64, "anneaux": [
		[0.00, 1.00, 1.00, 0.30, "caisse", "caisse", "caisse"], [-0.05, 1.22, 1.22, 0.34, "caisse", "caisse", "caisse"],
		[-0.18, 1.34, 1.34, 0.38, "joint", "caisse", "caisse"], [-0.36, 1.38, 1.38, 0.38, "vitre", "caisse", "caisse"],
		[-1.20, 1.42, 1.42, 0.38, "joint", "joint", "caisse"], [-1.24, 1.42, 1.42, 0.38, "caisse", "caisse", "caisse"],
		[-1.29, 1.42, 1.42, 0.38, "joint", "joint", "caisse"], [-1.32, 1.42, 1.42, 0.38, "caisse", "caisse", "caisse"],
		[-1.90, 1.38, 1.38, 0.38, "caisse", "caisse", "caisse"], [-2.18, 1.26, 1.26, 0.36, "dessous", "dessous", "dessous"],
		[-2.30, 1.12, 1.12, 0.32, "", "", ""]]},
	"galbee": {"seg": 4, "porte": 0.60, "anneaux": [
		[0.00, 0.98, 0.98, 0.32, "toit", "toit", "toit"], [-0.05, 1.18, 1.18, 0.38, "toit", "toit", "toit"],
		[-0.16, 1.30, 1.30, 0.42, "vitre", "vitre", "liseré"], [-0.60, 1.38, 1.38, 0.44, "vitre", "vitre", "liseré"],
		[-1.14, 1.42, 1.42, 0.44, "caisse", "caisse", "liseré"], [-1.70, 1.40, 1.40, 0.44, "caisse", "caisse", "liseré"],
		[-2.02, 1.34, 1.34, 0.42, "caisse", "caisse", "caisse"], [-2.20, 1.22, 1.22, 0.38, "dessous", "dessous", "dessous"],
		[-2.30, 1.08, 1.08, 0.34, "", "", ""]]},
	"bulle": {"seg": 4, "porte": 0.66, "anneaux": [
		[0.00, 0.98, 1.00, 0.32, "caisse", "caisse", "caisse"], [-0.05, 1.18, 1.20, 0.36, "caisse", "caisse", "caisse"],
		[-0.18, 1.30, 1.32, 0.40, "vitre", "vitre", "vitre"], [-0.60, 1.38, 1.40, 0.42, "vitre", "vitre", "vitre"],
		[-1.10, 1.42, 1.44, 0.42, "caisse", "caisse", "caisse"], [-1.16, 1.42, 1.44, 0.42, "liseré", "liseré", "liseré"],
		[-1.20, 1.42, 1.44, 0.42, "caisse", "caisse", "caisse"], [-1.70, 1.40, 1.42, 0.42, "caisse", "caisse", "caisse"],
		[-2.08, 1.33, 1.35, 0.40, "caisse", "caisse", "caisse"], [-2.22, 1.24, 1.26, 0.38, "dessous", "dessous", "dessous"],
		[-2.30, 1.12, 1.14, 0.34, "", "", ""]]},
	"anguleux": {"seg": 1, "porte": 0.78, "anneaux": [
		[0.00, 1.18, 1.26, 0.08, "toit", "toit", "toit"], [-0.12, 1.25, 1.34, 0.08, "liseré", "liseré", "liseré"],
		[-0.20, 1.26, 1.35, 0.08, "vitre", "liseré", "vitre"], [-1.12, 1.39, 1.44, 0.08, "liseré", "liseré", "liseré"],
		[-1.17, 1.39, 1.44, 0.08, "caisse", "liseré", "caisse"], [-2.12, 1.36, 1.41, 0.08, "liseré", "liseré", "liseré"],
		[-2.20, 1.35, 1.40, 0.08, "dessous", "dessous", "dessous"], [-2.30, 1.26, 1.30, 0.08, "", "", ""]]},
	"dmc": {"seg": 1, "porte": 0.60, "anneaux": [
		[0.00, 0.84, 0.90, 0.34, "toit", "toit", "toit"], [-0.12, 1.06, 1.12, 0.42, "caisse", "caisse", "caisse"],
		[-0.24, 1.14, 1.20, 0.46, "vitre", "vitre", "vitre"], [-1.12, 1.30, 1.36, 0.50, "caisse", "caisse", "caisse"],
		[-1.18, 1.31, 1.37, 0.50, "liseré", "liseré", "liseré"], [-1.20, 1.31, 1.37, 0.50, "joint", "joint", "joint"],
		[-1.24, 1.31, 1.37, 0.50, "liseré", "liseré", "liseré"], [-1.26, 1.31, 1.37, 0.50, "caisse", "caisse", "caisse"],
		[-1.44, 1.31, 1.37, 0.50, "liseré", "liseré", "liseré"], [-1.46, 1.31, 1.37, 0.50, "caisse", "caisse", "caisse"],
		[-2.10, 1.16, 1.22, 0.44, "dessous", "dessous", "dessous"], [-2.30, 1.00, 1.06, 0.38, "", "", ""]]}}
const MATIERES: Dictionary = {"vitre": "vitre_teintee", "alu": "alu_pince", "joint": "noir_mat", "dessous": "noir_mat",
	"dedans": "peinture_gris", "tole": "peinture_gris", "ajoure": "noir_mat"}
## Couleurs sans livrée complète : [caisse, liseré, toit, cadre et suspente] (rangs de VehiculeRemontee.couleur_livree).
const COULEURS: Array = ["#e8eaec", "#1b1c1f", "#e8eaec", "#33373b"]
const CADRES: Dictionary = {"diamant": "#a9adb0"}       # (cadre gris clair : photos)
const Y_HAUT_PORTE: float = -0.16
const Y_BAS_PORTE: float = -2.08        # plancher


static func forme(teinte: String) -> String:
	var k: int = teinte.rfind("/")
	var f: String = teinte.substr(k + 1) if k >= 0 else ""
	return f if f in FORMES else ""


static func fiche(teinte: String) -> Dictionary:
	return FICHES.get(forme(teinte), {})


## Écart des deux câbles d'une voie (m), du plan des câbles au toit (m), places, d'après la livrée.
static func ecart(teinte: String) -> float:
	return float(fiche(teinte).get("ecart", E_COMMUN))


static func suspente(teinte: String) -> float:
	return float(fiche(teinte).get("hs", HS_COMMUN))


static func places(teinte: String) -> int:
	return int(fiche(teinte).get("places", PLACES_COMMUN))


## Cabine où tout le monde voyage debout.
static func debout(teinte: String) -> bool:
	return int(fiche(teinte).get("assis", 6)) == 0


## La caisse du modèle acheté, allongée, remplace la caisse dessinée.
static func avec_modele(teinte: String) -> bool:
	return forme(teinte) == "diamant" and Modeles3D.existe("telecabine_10")


## Matière du moteur à la couleur `rang` de la livrée (0 caisse, 1 liseré, 2 toit, 3 cadre et suspente), rangée parmi
## celles du kit : pièces, fusion et cache comme les autres.
static func matiere(teinte: String, rang: int) -> String:
	var c: Variant = VehiculeRemontee.couleur_livree(teinte, ["caisse", "liseré", "toit", "cadre"][rang])
	if c == null:
		c = Color.html(CADRES.get(forme(teinte), COULEURS[3])) if rang == 3 else \
			(VehiculeRemontee.couleur_livree(teinte, "caisse") if rang == 2 else null)
	if c == null:
		c = Color.html(COULEURS[rang])
	var nom: String = "livree_" + (c as Color).to_html(false)
	RemonteeKit.mat_couleur(nom, c)
	return nom


static func _matiere(teinte: String, m: String) -> String:
	var r: int = ["caisse", "liseré", "toit", "cadre"].find(m)
	return matiere(teinte, r) if r >= 0 else String(MATIERES.get(m, m))


## Demi-largeur (x), demi-longueur (z) et arrondi d'angle à la hauteur y.
static func _gabarit(an: Array, y: float) -> Vector3:
	for i in range(an.size() - 1):
		var a: Array = an[i]
		var b: Array = an[i + 1]
		if y <= float(a[0]) and y >= float(b[0]):
			var u: float = (float(a[0]) - y) / (float(a[0]) - float(b[0]))
			return Vector3(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u))
	var d: Array = an[an.size() - 1]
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


static func _poser(parent: Node3D, dico: Dictionary, nom: String, teinte: String) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	for m in dico.keys():
		var s: SurfaceTool = dico[m]
		s.generate_normals()
		MeshMerge.valider(s, mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, RemonteeKit.mat(_matiere(teinte, m)))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom
	mi.mesh = mesh
	parent.add_child(mi)
	return mi


## Bande du flanc sx entre z = za et zb, de y0 (haut) à y1 (bas), recoupée aux anneaux pour suivre les pans ; `dx` :
## saillie vers le dehors.
static func _bande_flanc(an: Array, dico: Dictionary, m: String, sx: float, za: float, zb: float, y0: float, y1: float, dx: float, dedans: String = "") -> void:
	var ys: Array = [y0]
	for r in an:
		if float(r[0]) < y0 - 0.001 and float(r[0]) > y1 + 0.001:
			ys.append(float(r[0]))
	ys.append(y1)
	for i in range(ys.size() - 1):
		var xa: float = sx * (_gabarit(an, ys[i]).x + dx)
		var xb: float = sx * (_gabarit(an, ys[i + 1]).x + dx)
		_quad(dico, m, Vector3(xa, ys[i], za), Vector3(xa, ys[i], zb), Vector3(xb, ys[i + 1], zb), Vector3(xb, ys[i + 1], za),
			Vector3(sx, 0, 0), dedans)


## Contour d'un anneau, en tournant depuis le flanc x+ : quatre côtés (rang 0 : flanc x+, 1 : bout z+, 2 : flanc x−,
## 3 : bout z−), chacun suivi de son angle en `n` facettes. Le côté du rang c va du point c·(n + 1) au suivant.
static func _contour(r: Array, n: int, plus: float = 0.0) -> Array:
	var y: float = r[0]
	var a: float = float(r[1]) + plus
	var b: float = float(r[2]) + plus
	var c: float = float(r[3]) + plus
	var out: Array = [Vector3(a, y, -(b - c))]
	for q in range(4):
		var o: Vector3 = [Vector3(a - c, y, b - c), Vector3(-(a - c), y, b - c), Vector3(-(a - c), y, -(b - c)),
			Vector3(a - c, y, -(b - c))][q]
		for k in range(n + 1):
			if q == 3 and k == n:
				break
			var t: float = (float(q) + float(k) / n) * PI * 0.5
			out.append(o + Vector3(cos(t) * c, 0, sin(t) * c))
	return out


## Caisse, vantaux, intérieur et numéros, dans `cab` (toit à y = 0) ; `v` : le véhicule (portes, numéros).
static func caisse(v: VehiculeRemontee, cab: Node3D) -> void:
	var t: String = v.teinte
	var f: String = forme(t)
	if avec_modele(t):
		caisse_modele(v, cab)
		return
	var co: Dictionary = COQUES["bulle" if f == "bulle_haute" else f]
	var an: Array = co["anneaux"]
	var n: int = co["seg"]
	var dp: float = co["porte"]
	var dico: Dictionary = {}
	var n_p: int = 4 * (n + 1)
	for i in range(an.size() - 1):
		var a: Array = an[i]
		var b: Array = an[i + 1]
		var pa: Array = _contour(a, n)
		var pb: Array = _contour(b, n)
		for k in range(n_p):
			var k2: int = (k + 1) % n_p
			var cote: int = k / (n + 1) if k % (n + 1) == 0 else -1
			var m: String = a[5] if cote < 0 else (a[6] if cote % 2 == 0 else a[4])
			var dd: String = "" if m == "vitre" else "dedans"
			var hors: Vector3 = ((pa[k] as Vector3) + (pa[k2] as Vector3)) * 0.5
			hors.y = 0.0
			if cote == 0 and float(b[0]) < Y_HAUT_PORTE - 0.001 and float(a[0]) > Y_BAS_PORTE + 0.001:
				# (flanc du quai : la baie des portes reste ouverte ; de part et d'autre, la bande de la coque)
				for q in [[(pa[k] as Vector3).z, (pb[k] as Vector3).z], [(pa[k2] as Vector3).z, (pb[k2] as Vector3).z]]:
					var zb: float = signf(float(q[0])) * dp
					_quad(dico, m, Vector3(a[1], a[0], q[0]), Vector3(a[1], a[0], zb), Vector3(b[1], b[0], zb), Vector3(b[1], b[0], q[1]), hors, dd)
				continue
			_quad(dico, m, pa[k], pa[k2], pb[k2], pb[k], hors, dd)
	for bout in [[0, 1.0, String(an[0][4])], [an.size() - 1, -1.0, "dessous"]]:
		var pr: Array = _contour(an[bout[0]], n)
		var c: Vector3 = Vector3(0, float(an[bout[0]][0]), 0)
		for k3 in range(n_p):
			var s3: SurfaceTool = _st(dico, bout[2])
			var t3: Array = [c, pr[k3], pr[(k3 + 1) % n_p]]
			if ((t3[1] as Vector3) - c).cross((t3[2] as Vector3) - c).y * float(bout[1]) > 0.0:
				t3 = [c, pr[(k3 + 1) % n_p], pr[k3]]
			for q3 in t3:
				s3.add_vertex(q3)
	_details(f, an, n, dp, dico)
	_poser(cab, dico, "Coque", t)
	_montants(f, an, dp, cab, t)
	# deux vantaux du côté du quai : déboîtés puis glissés le long de la caisse
	for sz in [-1.0, 1.0]:
		var nv: Node3D = Node3D.new()
		nv.name = "Vantail%s" % ("Avant" if sz < 0.0 else "Arriere")
		cab.add_child(nv)
		var dv: Dictionary = {}
		_vantail(f, an, dp, sz, dv)
		_poser(nv, dv, "Vantail", t)
		v._portes.append([nv, Vector3.ZERO, Vector3(0.06, 0, sz * (dp - 0.04))])
	_interieur(f, an, cab, t)
	# numéro : en haut des bouts (diamant, bandeau, dmc) ou au bas de la baie
	var haut: bool = f in ["diamant", "bandeau", "dmc"]
	var yn: float = {"diamant": -0.24, "bandeau": -0.27, "dmc": -0.18}.get(f, -1.46)
	var blanc: bool = f in ["diamant", "bandeau", "dmc", "galbee", "anguleux"]
	var dn: float = _gabarit(an, yn).y + 0.03
	for q4 in [[Vector3(0.62 if haut else -0.72, yn, dn), 0.0], [Vector3(-0.62 if haut else 0.72, yn, -dn), PI]]:
		v._numero(cab, "%d" % v.numero, q4[0], q4[1], 56, 0.0022 if haut else 0.0030,
			Color(1, 1, 1) if blanc and f != "diamant" else Color(0.08, 0.08, 0.09), 0.0, "%d")


## Bourrelet qui suit la coque de y0 à y1 : aux quatre angles seulement, ou côté du quai (seuil).
static func _bourrelet(an: Array, n: int, dico: Dictionary, m: String, y0: float, y1: float, dehors: float, long_x: float, long_z: float) -> void:
	var ym: float = (y0 + y1) * 0.5
	var g: Vector3 = _gabarit(an, ym)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pts: Array = [Vector3(g.x, 0, g.y - g.z - long_z)]
			for k in range(n + 1):
				var t: float = float(k) / n * PI * 0.5
				pts.append(Vector3(g.x - g.z + cos(t) * g.z, 0, g.y - g.z + sin(t) * g.z))
			pts.append(Vector3(g.x - g.z - long_x, 0, g.y))
			var prec: Array = []
			for i in range(pts.size()):
				var p: Vector3 = pts[i]
				var u: Vector3 = Vector3(1, 0, 0) if i == 0 else (Vector3(0, 0, 1) if i == pts.size() - 1 else
					Vector3(cos(float(i - 1) / n * PI * 0.5), 0, sin(float(i - 1) / n * PI * 0.5)))
				var e: Array = []
				for q in [[y0, 0.0], [y0 - 0.02, dehors], [y1 + 0.02, dehors], [y1, 0.0]]:
					var w: Vector3 = p + u * float(q[1])
					e.append(Vector3(w.x * sx, float(q[0]), w.z * sz))
				if not prec.is_empty():
					var h: Vector3 = Vector3(u.x * sx, 0, u.z * sz)
					_quad(dico, m, prec[1], e[1], e[2], prec[2], h)
					_quad(dico, m, prec[0], e[0], e[1], prec[1], Vector3.UP)
					_quad(dico, m, prec[3], e[3], e[2], prec[2], Vector3.DOWN)
				if i == 0 or i == pts.size() - 1:
					_quad(dico, m, e[0], e[1], e[2], e[3], Vector3(0, 0, -sz) if i == 0 else Vector3(-sx, 0, 0))
				prec = e


static func _details(f: String, an: Array, n: int, dp: float, dico: Dictionary) -> void:
	match f:
		"bandeau":
			_bourrelet(an, n, dico, "liseré", -1.12, -1.38, 0.09, 0.22, 0.14)
		"galbee":
			_bourrelet(an, n, dico, "joint", -1.18, -1.42, 0.07, 0.20, 0.10)
		"bulle", "bulle_haute":
			_bourrelet(an, n, dico, "joint", -2.02, -2.16, 0.05, 0.05, 0.20)
		"diamant":
			_bourrelet(an, n, dico, "joint", -1.17, -1.33, 0.05, 0.05, 0.05)
	if f != "dmc":
		# seuil et pare-chocs bas, du côté du quai
		for q in [[-2.10, -2.15, "alu" if f == "diamant" else "joint"], [-2.17, -2.22, "alu" if f == "diamant" else "joint"]]:
			_bande_flanc(an, dico, q[2], 1.0, -dp - 0.25, dp + 0.25, q[0], q[1], 0.05)


## Montants : arêtes des coques à pans, encadrement de la porte, meneaux des baies.
static func _montants(f: String, an: Array, dp: float, cab: Node3D, t: String) -> void:
	var cadre: String = _matiere(t, {"bandeau": "joint", "galbee": "joint", "anguleux": "liseré", "diamant": "caisse",
		"dmc": "caisse"}.get(f, "caisse"))
	var pts: Array = [Y_HAUT_PORTE]
	for r in an:
		if float(r[0]) < Y_HAUT_PORTE - 0.02 and float(r[0]) > Y_BAS_PORTE + 0.02 and (absf(float(r[0]) - float(pts[-1])) > 0.25):
			pts.append(float(r[0]))
	pts.append(Y_BAS_PORTE)
	for sz in [-1.0, 1.0]:
		for i in range(pts.size() - 1):
			RemonteeKit.barre(cab, Vector3(_gabarit(an, pts[i]).x, pts[i], sz * (dp + 0.03)),
				Vector3(_gabarit(an, pts[i + 1]).x, pts[i + 1], sz * (dp + 0.03)), 0.034, cadre, 6)
	RemonteeKit.boite_en(cab, Vector3(0.06, 0.08, 2.0 * dp + 0.12), Vector3(_gabarit(an, Y_HAUT_PORTE).x, Y_HAUT_PORTE + 0.02, 0), cadre)
	RemonteeKit.boite_en(cab, Vector3(0.05, 0.035, 2.0 * (_gabarit(an, -0.14).y - _gabarit(an, -0.14).z) + 0.10), Vector3(_gabarit(an, -0.14).x + 0.045, -0.14, 0), "alu_pince")
	RemonteeKit.boite_en(cab, Vector3(0.10, 0.03, 2.0 * dp), Vector3(_gabarit(an, Y_BAS_PORTE).x - 0.04, Y_BAS_PORTE + 0.005, 0), "alu_pince")
	if f in ["bulle", "bulle_haute", "anguleux"]:
		# meneau au milieu des bouts, deux sur le flanc plein
		var y0: float = -0.20
		var y1: float = -1.12
		var g0: Vector3 = _gabarit(an, y0)
		var gm: Vector3 = _gabarit(an, -0.60)
		var g1: Vector3 = _gabarit(an, y1)
		var mm: String = "noir_mat" if f != "anguleux" else cadre
		for sz2 in [-1.0, 1.0]:
			RemonteeKit.barre(cab, Vector3(0, y0, sz2 * g0.y), Vector3(0, -0.60, sz2 * gm.y), 0.02, mm, 5)
			RemonteeKit.barre(cab, Vector3(0, -0.60, sz2 * gm.y), Vector3(0, y1, sz2 * g1.y), 0.02, mm, 5)
			RemonteeKit.barre(cab, Vector3(-g0.x, y0, sz2 * 0.45), Vector3(-gm.x, -0.60, sz2 * 0.45), 0.03, cadre, 5)
			RemonteeKit.barre(cab, Vector3(-gm.x, -0.60, sz2 * 0.45), Vector3(-g1.x, y1, sz2 * 0.45), 0.03, cadre, 5)
	if f == "galbee":
		for sx in [-1.0, 1.0]:                    # galets sous le plancher (guidage des quais)
			for sz3 in [-1.0, 1.0]:
				RemonteeKit.barre(cab, Vector3(sx * 0.80, -2.28, sz3 * 0.80), Vector3(sx * 0.80, -2.40, sz3 * 0.80), 0.02, "acier", 6)
				RemonteeKit.barre(cab, Vector3(sx * 0.80, -2.40, sz3 * 0.80), Vector3(sx * 0.80, -2.45, sz3 * 0.80), 0.07, "caoutchouc", 10)


## Un vantail (flanc x+, côté sz) : cadre, haut ajouré ou vitré, vitre, bas plein ou vitré.
static func _vantail(f: String, an: Array, dp: float, sz: float, dv: Dictionary) -> void:
	var z0: float = sz * 0.012
	var z1: float = sz * dp
	var zi0: float = sz * 0.06
	var zi1: float = sz * (dp - 0.06)
	var e: float = 0.03
	var cadre: String = {"diamant": "alu", "bandeau": "joint", "galbee": "joint", "anguleux": "liseré", "dmc": "caisse"}.get(f, "caisse")
	var y_v: float = {"diamant": -1.24, "bandeau": -1.30, "galbee": -1.98, "anguleux": -1.12, "dmc": -1.12}.get(f, -1.10)
	var bas: String = {"diamant": "alu", "galbee": "joint"}.get(f, "caisse")
	var y_h: float = Y_HAUT_PORTE - 0.06
	_bande_flanc(an, dv, cadre, 1.0, z0, z1, Y_HAUT_PORTE, y_h, e, "dedans")
	if f == "diamant" or f == "bandeau":
		_bande_flanc(an, dv, "ajoure" if f == "diamant" else "caisse", 1.0, zi0, zi1, y_h, -0.44, e + 0.004, "dedans")
		_bande_flanc(an, dv, cadre, 1.0, z0, z1, y_h, -0.44, e, "dedans")
		_bande_flanc(an, dv, cadre, 1.0, z0, z1, -0.44, -0.50, e, "dedans")
		y_h = -0.50
	_bande_flanc(an, dv, cadre, 1.0, z0, zi0, y_h, y_v, e, "dedans")
	_bande_flanc(an, dv, cadre, 1.0, zi1, z1, y_h, y_v, e, "dedans")
	_bande_flanc(an, dv, "vitre", 1.0, zi0, zi1, y_h, y_v, e)
	if y_v > -1.9:
		_bande_flanc(an, dv, cadre, 1.0, z0, z1, y_v, Y_BAS_PORTE + 0.02, e, "dedans")
		_bande_flanc(an, dv, bas, 1.0, zi0, zi1, y_v - 0.05, Y_BAS_PORTE + 0.10, e + 0.004)
	else:
		_bande_flanc(an, dv, cadre, 1.0, z0, z1, y_v, Y_BAS_PORTE + 0.02, e, "dedans")


## Intérieur : plancher, plafond et plafonnier ; banquettes le long des bouts (assise à 0,485 m du plancher) ou, tout le
## monde debout, colonnes et mains courantes (le rang des passagers passe entre elles : places_debout).
static func _interieur(f: String, an: Array, cab: Node3D, t: String) -> void:
	var yp: float = Y_BAS_PORTE
	var gp: Vector3 = _gabarit(an, yp + 0.05)
	# (dessus 2 cm plus haut, 28/12/2026 : dans une gare de plain-pied, la neige sous la cabine affleurait le tapis à 1,5 cm)
	RemonteeKit.boite_en(cab, Vector3(2.0 * (gp.x - 0.02), 0.05, 2.0 * (gp.y - gp.z * 0.55)), Vector3(0, yp + 0.01, 0), "tapis_fonce")
	# (bouts entre les coins coupés : bandes à part, le dessus d'un seul tenant sous l'autre s'y disputait l'affichage à 2 mm)
	var l_bout: float = gp.z * 0.55 - 0.02
	for sz in [-1.0, 1.0]:
		RemonteeKit.boite_en(cab, Vector3(2.0 * (gp.x - gp.z * 0.55), 0.05, l_bout), Vector3(0, yp + 0.01, sz * (gp.y - 0.02 - l_bout * 0.5)), "tapis_fonce")
	var gh: Vector3 = _gabarit(an, -0.12)
	RemonteeKit.boite_en(cab, Vector3(2.0 * (gh.x - gh.z * 0.4) - 0.04, 0.02, 2.0 * (gh.y - gh.z * 0.4) - 0.04), Vector3(0, -0.13, 0), "peinture_gris")
	RemonteeKit.boite_en(cab, Vector3(1.40, 0.03, 0.34), Vector3(0, -0.155, 0), "blanc_plaque")
	var tube: String = "jaune_securite" if f == "bandeau" else "acier"
	var nb: int = int(FICHES[f]["assis"])
	var pas: float = float(FICHES[f].get("pas", 0.45))
	for sz in [-1.0, 1.0]:
		var z_mur: float = sz * (_gabarit(an, yp + 0.80).y - 0.06)
		if nb == 0:
			# barre de maintien le long des bouts, colonne et main courante de chaque côté du milieu
			RemonteeKit.barre(cab, Vector3(-0.85, yp + 1.02, z_mur - sz * 0.03), Vector3(0.85, yp + 1.02, z_mur - sz * 0.03), 0.018, tube, 6)
			for xb in [-0.80, 0.80]:
				RemonteeKit.barre(cab, Vector3(xb, yp + 1.02, z_mur - sz * 0.03), Vector3(xb, yp + 1.02, z_mur + sz * 0.05), 0.012, tube, 4)
			var zb: float = 0.62 if f == "dmc" else 0.42         # (entre deux rangs de places_debout)
			RemonteeKit.barre(cab, Vector3(0, yp, sz * zb), Vector3(0, -0.13, sz * zb), 0.02, tube, 8)
			RemonteeKit.barre(cab, Vector3(-0.85, -0.26, sz * zb), Vector3(0.85, -0.26, sz * zb), 0.016, tube, 6)
			for xh in [-0.85, 0.85]:
				RemonteeKit.barre(cab, Vector3(xh, -0.26, sz * zb), Vector3(xh, -0.13, sz * zb), 0.012, tube, 4)
			continue
		var lb: float = nb * pas
		if f == "galbee":
			for i in range(nb):                  # sièges individuels rouges (photos)
				var xi: float = (i - (nb - 1) * 0.5) * pas
				RemonteeKit.coussin(cab, Vector3(pas - 0.03, 0.08, 0.42), Transform3D(Basis.IDENTITY, Vector3(xi, yp + 0.445, sz * 1.02)), "cabine_rouge", 0.035)
				RemonteeKit.coussin(cab, Vector3(pas - 0.03, 0.46, 0.07), Transform3D(Basis(Vector3.RIGHT, sz * 0.10), Vector3(xi, yp + 0.78, sz * 1.25)), "cabine_rouge", 0.03)
			RemonteeKit.boite_en(cab, Vector3(lb - 0.1, 0.38, 0.34), Vector3(0, yp + 0.20, sz * 1.06), "noir_mat")
		else:
			RemonteeKit.boite_en(cab, Vector3(lb, 0.05, 0.42), Vector3(0, yp + 0.46, sz * 1.02), "feutre_anthracite")
			for xc in [-0.42, -0.14, 0.14, 0.42]:
				RemonteeKit.boite_en(cab, Vector3(0.04, 0.30, 0.34), Vector3(xc * lb, yp + 0.25, sz * 1.08), "alu_pince")
			RemonteeKit.boite_en(cab, Vector3(lb, 0.24, 0.10), Vector3(0, yp + 0.80, sz * 1.27), "feutre_anthracite")
		# mains courantes pendues au plafond, de part et d'autre du rang debout
		RemonteeKit.barre(cab, Vector3(-0.90, -0.28, sz * 0.42), Vector3(0.90, -0.28, sz * 0.42), 0.018, tube, 8)
		for xh2 in [-0.90, 0.0, 0.90]:
			RemonteeKit.barre(cab, Vector3(xh2, -0.28, sz * 0.42), Vector3(xh2, -0.13, sz * 0.42), 0.012, tube, 6)


## Places debout (x, z) dans la caisse : cabine sans siège, rangs de quatre tous les 0,42 m, hors des colonnes ;
## DMC, plus étroite : rangs de deux. Dessinés : 24 au plus, la capacité de la fiche reste celle du débit.
static func places_debout(teinte: String) -> Array:
	var out: Array = []
	var f: String = forme(teinte)
	var xs: Array = [-0.62, 0.62] if f == "dmc" else [-0.94, -0.38, 0.38, 0.94]
	var nz: int = 5 if f == "dmc" else 6         # (pans des bouts plus rentrants)
	for iz in range(nz):
		var z: float = 0.42 * (iz - (nz - 1) * 0.5)
		for x in xs:
			if absf(z) > 0.95 and absf(x) > 0.70 and f != "anguleux":
				continue                     # (angles arrondis)
			out.append(Vector2(x, z))
	return out


# --- caisse du modèle acheté, allongée ------------------------------------------------------------------------------

## Diamond de 10 places du modèle (2,71 m en travers, 2,05 m le long du câble) portée à 20 places : ALLONGÉE de
## 2 × ALLONGE le long du câble, sans rien étirer d'autre que les panneaux plats. Tous les sommets à plus de Z_COUPE du
## milieu se décalent d'un bloc : angles, joints, montants, banquettes et seuils gardent leur forme ; aucune pièce
## n'a de sommet près de la coupe, qui ne traverse que des vitres, des tôles et des rails droits (mesuré sur le modèle).
## Vantaux : même coupe, au milieu de leur vitre — la porte s'élargit avec la caisse (porte / flanc 0,74 sur les photos).
const Z_COUPE: float = 0.25
const ALLONGE: float = 0.33
const Y_DESSUS_MODELE: float = 0.20      # attaches de la suspente de télécabine, au-dessus : retirées
const COURSE_MODELE: float = 0.92
const BANC_Z_MODELE: float = 0.59 + ALLONGE
const DY_PIEDS_MODELE: float = 0.029     # pieds des assis au-dessus du plancher (assise du modèle, comme en télécabine)
static var _modele: Dictionary = {}


## `vantail` : porte-skis de la télécabine retiré (pas de porte-skis dehors sur les photos), cadre en aluminium clair.
static func _allonger(mesh: Mesh, vantail: bool) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	for s in range(mesh.get_surface_count()):
		var a: Array = mesh.surface_get_arrays(s)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if not idx.is_empty():
			var garde: PackedInt32Array = PackedInt32Array()
			for k in range(0, idx.size(), 3):
				var panier: bool = vantail
				for j in range(3 if vantail else 0):
					var q: Vector3 = p[idx[k + j]]
					panier = panier and q.x > 1.365 and q.y > -1.51 and q.y < -1.42
				if panier:
					continue
				if maxf(p[idx[k]].y, maxf(p[idx[k + 1]].y, p[idx[k + 2]].y)) < Y_DESSUS_MODELE:
					garde.append_array([idx[k], idx[k + 1], idx[k + 2]])
			if garde.is_empty():
				continue
			a[Mesh.ARRAY_INDEX] = garde
			a = VehiculeRemontee._tableaux_reduits(a, garde)
			p = a[Mesh.ARRAY_VERTEX]
		for i in range(p.size()):
			if absf(p[i].z) > Z_COUPE:
				p[i].z += signf(p[i].z) * ALLONGE
		a[Mesh.ARRAY_VERTEX] = p
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
		if vantail and out.surface_get_material(out.get_surface_count() - 1).albedo_color.a > 0.99:
			out.surface_set_material(out.get_surface_count() - 1, RemonteeKit.mat("alu_pince"))
	return out


static func _maillages_modele(teinte: String) -> Dictionary:
	RemonteeKit.verrou.lock()
	var deja: Dictionary = _modele.get(teinte, {})
	RemonteeKit.verrou.unlock()
	if not deja.is_empty():
		return deja
	var src: Dictionary = VehiculeRemontee._maillages_glb("telecabine_10", "cabine_sigma_diamond", teinte)
	var res: Dictionary = {}
	for k in ["caisse", "porte_m", "porte_p"]:
		if src.get(k) != null:
			res[k] = _allonger(src[k], k != "caisse")
	RemonteeKit.verrou.lock()
	_modele[teinte] = res
	RemonteeKit.verrou.unlock()
	return res


## Saillie des pans vitrés du modèle à la hauteur y (0 au toit et au fond, 0,195 m à la ceinture), mesurée.
static func _pan_modele(y: float) -> float:
	return 0.195 * clampf(minf((-0.09 - y) / 0.90, (y + 2.03) / 0.93), 0.0, 1.0)


## Habillage de la Perdrix sur la caisse du modèle : bandeaux d'aluminium en haut et en bas des bouts et du flanc plein,
## bas du flanc en tôle, vantaux à haut ajouré et bas plein (`sz` : un vantail ; 0 : la caisse).
static func _bandeaux_modele(dico: Dictionary, sz: float) -> void:
	var l: Array = [["tole", -0.15, -0.33], ["tole", -0.36, -0.39], ["tole", -1.72, -1.80], ["tole", -1.83, -1.97]] if sz == 0.0 \
		else [["ajoure", -0.20, -0.42], ["tole", -1.12, -1.94]]
	for b in l:
		var y0: float = b[1]
		var y1: float = b[2]
		var a0: float = _pan_modele(y0)
		var a1: float = _pan_modele(y1)
		if sz != 0.0:
			var za: float = sz * 0.07
			var zb: float = sz * (0.45 + ALLONGE)
			_quad(dico, b[0], Vector3(1.222 + a0, y0, za), Vector3(1.222 + a0, y0, zb), Vector3(1.222 + a1, y1, zb), Vector3(1.222 + a1, y1, za),
				Vector3.RIGHT, "dedans")
			continue
		for s2 in [-1.0, 1.0]:
			var z0: float = s2 * (0.80 + ALLONGE + a0)
			var z1: float = s2 * (0.80 + ALLONGE + a1)
			_quad(dico, b[0], Vector3(-1.0 - a0, y0, z0), Vector3(1.0 + a0, y0, z0), Vector3(1.0 + a1, y1, z1), Vector3(-1.0 - a1, y1, z1),
				Vector3(0, 0, s2), "dedans")
	if sz == 0.0:
		for b2 in [[-0.17, -0.33], [-1.20, -1.97]]:
			var a2: float = _pan_modele(b2[0])
			var a3: float = _pan_modele(b2[1])
			_quad(dico, "tole", Vector3(-1.168 - a2, b2[0], -0.66 - ALLONGE - a2), Vector3(-1.168 - a2, b2[0], 0.66 + ALLONGE + a2),
				Vector3(-1.168 - a3, b2[1], 0.66 + ALLONGE + a3), Vector3(-1.168 - a3, b2[1], -0.66 - ALLONGE - a3), Vector3.LEFT, "dedans")


static func caisse_modele(v: VehiculeRemontee, cab: Node3D) -> void:
	var mm: Dictionary = _maillages_modele(v.teinte)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Coque"
	mi.mesh = mm.get("caisse")
	cab.add_child(mi)
	for sz in [-1.0, 1.0]:
		var nv: Node3D = Node3D.new()
		nv.name = "Vantail%s" % ("Avant" if sz < 0.0 else "Arriere")
		cab.add_child(nv)
		var mp: MeshInstance3D = MeshInstance3D.new()
		mp.mesh = VehiculeRemontee._vantail_glb(mm, sz)
		nv.add_child(mp)
		var dv: Dictionary = {}
		_bandeaux_modele(dv, sz)
		_poser(nv, dv, "Panneaux", v.teinte)
		v._portes.append([nv, Vector3.ZERO, Vector3(0.06, 0, sz * COURSE_MODELE)])
	var dc: Dictionary = {}
	_bandeaux_modele(dc, 0.0)
	_poser(cab, dc, "Bandeaux", v.teinte)
	for yb in [-2.06, -2.105, -2.15]:                 # trois joncs d'aluminium au bas de la porte
		RemonteeKit.barre(cab, Vector3(1.548, yb, -0.60 - ALLONGE), Vector3(1.548, yb, 0.60 + ALLONGE), 0.016, "alu_pince", 6)
	# numéro en haut des bouts (photos), mains courantes au plafond pour le rang debout, plafonnier
	RemonteeKit.boite_en(cab, Vector3(1.20, 0.03, 0.30), Vector3(0, 0.03, 0), "blanc_plaque")
	for sz2 in [-0.42, 0.42]:
		RemonteeKit.barre(cab, Vector3(-0.85, -0.12, sz2), Vector3(0.85, -0.12, sz2), 0.018, "acier", 8)
		for xh in [-0.85, 0.0, 0.85]:
			RemonteeKit.barre(cab, Vector3(xh, -0.12, sz2), Vector3(xh, 0.05, sz2), 0.012, "acier", 6)
	for f in [[Vector3(0.70, -0.25, 0.86 + ALLONGE), 0.0], [Vector3(-0.70, -0.25, -0.86 - ALLONGE), PI]]:
		v._numero(cab, "%d" % v.numero, f[0], f[1], 56, 0.0022, Color(0.08, 0.08, 0.09), 0.0, "%d")


# --- cadre et suspente ----------------------------------------------------------------------------------------------

## Cadre sur les deux câbles (x = ±e/2, y = 0) : quatre pinces, deux par câble ; nœud « Pince », qui suit la pente. Dessous,
## la suspente de la ligne jusqu'au toit, qui balance. `v.lien` : barres de liaison vers la cabine de devant (x) et de
## derrière (y), demi-écart des cabines du train (0 : pas de voisine).
static func cadre(v: VehiculeRemontee) -> void:
	var t: String = v.teinte
	var fi: Dictionary = fiche(t)
	var style: String = fi.get("bras", "court")
	v.pivot = Vector3(0, -0.45, 0)
	var ch: Node3D = Node3D.new()
	ch.name = "Pince"
	v.add_child(ch)
	var e: float = v.ecart_funitel * 0.5
	var zc: float = 1.15
	var m: String = matiere(t, 3) if not fi.is_empty() else "peinture_anthracite"
	var piv: Vector3 = VehiculeRemontee.A108_PIVOT
	var mat_central: bool = style == "mat"
	var xc: float = e - piv.x
	for sx in [-1.0, 1.0]:
		# longeron sous chaque câble, en dedans, au droit des chapes des pinces
		if not mat_central:
			RemonteeKit.boite_en(ch, Vector3(0.14, 0.18, 2.0 * zc + 0.5), Vector3(sx * xc, -0.34, 0), m)
		for sz in [-1.0, 1.0]:
			# (DMC : câbles à 0,9 m, corps des pinces tournés vers le dedans ; décalés le long du câble, ils se croisent
			# sans se toucher)
			var z: float = sz * zc if not mat_central else sz * 0.80 + sx * 0.28
			var g: Node3D = Node3D.new()
			g.name = "PinceFunitel"
			g.position = Vector3(sx * e, 0, z)
			if sx > 0.0:
				g.basis = Basis(Vector3.UP, PI)
			ch.add_child(g)
			v._machoires.append(v._pince_debrayable_dans(g))
			RemonteeKit.boite_en(ch, Vector3(0.10, 0.30, 0.12), Vector3(sx * xc, piv.y - 0.17, z), m)
	if mat_central:
		RemonteeKit.boite_en(ch, Vector3(0.44, 0.20, 2.5), Vector3(0, -0.36, 0), m)
	else:
		for sz2 in [-zc, 0.0, zc] if style == "court" else [-0.62, 0.62]:
			RemonteeKit.boite_en(ch, Vector3(2.0 * e - 0.2, 0.16, 0.16), Vector3(0, -0.34, sz2), m)
	# train de cabines liées : deux longerons prolongés jusqu'à mi-chemin de la voisine, une entretoise au bout
	for q in [[v.lien.x, -1.0], [v.lien.y, 1.0]]:
		if float(q[0]) <= zc + 0.3:
			continue
		var z0: float = zc + 0.20
		for sx2 in [-1.0, 1.0]:
			RemonteeKit.boite_en(ch, Vector3(0.10, 0.14, float(q[0]) - z0), Vector3(sx2 * xc, -0.34, float(q[1]) * (z0 + float(q[0])) * 0.5), m)
			RemonteeKit.barre(ch, Vector3(sx2 * xc, -0.34, float(q[1]) * z0), Vector3(0, -0.34, float(q[1]) * float(q[0])), 0.035, m, 6)
	_suspente(v, style, m, xc)


## Partie qui balance : du cadre (y −0,45) au toit de la caisse.
static func _suspente(v: VehiculeRemontee, style: String, m: String, xc: float) -> void:
	var modele: bool = avec_modele(v.teinte)
	var y_toit: float = -suspente(v.teinte) - 0.08 + (0.10 if modele else 0.0)
	match style:
		"courbe":
			# quatre bras cintrés, écartés en haut, ramenés au toit ; semelles sur le toit
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var pts: PackedVector3Array = PackedVector3Array()
					for k in range(9):
						var u: float = float(k) / 8.0
						pts.append(Vector3(sx * lerpf(minf(xc, 1.30), 0.70, sin(u * PI * 0.5)), lerpf(-0.44, y_toit + 0.02, 1.0 - cos(u * PI * 0.5)), sz * 0.62))
					RemonteeKit.caisson(v, pts, 0.20, 0.16, 0.10, m, Vector3.BACK)
				RemonteeKit.boite_en(v, Vector3(0.20, 0.06, 1.60), Vector3(sx * 0.72, y_toit + 0.02, 0), m)
			RemonteeKit.boite_en(v, Vector3(2.0 * minf(xc, 1.30), 0.10, 0.12), Vector3(0, -0.47, 0.62), m)
			RemonteeKit.boite_en(v, Vector3(2.0 * minf(xc, 1.30), 0.10, 0.12), Vector3(0, -0.47, -0.62), m)
		"haut":
			# un seul long bras plat par côté, œil d'articulation sous le cadre, pied large sur le toit
			for sx2 in [-1.0, 1.0]:
				var p2: PackedVector3Array = PackedVector3Array()
				for k2 in range(9):
					var u2: float = float(k2) / 8.0
					p2.append(Vector3(sx2 * lerpf(xc - 0.02, 0.72, smoothstep(0.0, 0.85, u2)), lerpf(-0.42, y_toit + 0.02, u2), 0))
				RemonteeKit.caisson(v, p2, 0.16, 0.24, 0.26, m, Vector3.BACK)
				RemonteeKit.barre(v, Vector3(sx2 * (xc - 0.12), -0.45, 0), Vector3(sx2 * (xc + 0.12), -0.45, 0), 0.10, "acier", 14)
				RemonteeKit.boite_en(v, Vector3(0.26, 0.08, 1.50), Vector3(sx2 * 0.72, y_toit + 0.03, 0), m)
			RemonteeKit.barre(v, Vector3(-0.72, y_toit + 0.10, 0), Vector3(0.72, y_toit + 0.10, 0), 0.05, m, 8)
		"mat":
			# double monocâble : une seule tige entre les deux câbles
			var p3: PackedVector3Array = PackedVector3Array([Vector3(0, -0.40, 0), Vector3(0, (y_toit - 0.4) * 0.5, 0), Vector3(0, y_toit + 0.02, 0)])
			RemonteeKit.caisson(v, p3, 0.24, 0.30, 0.20, m, Vector3.BACK)
			RemonteeKit.barre(v, Vector3(0, -0.45, -0.22), Vector3(0, -0.45, 0.22), 0.11, "acier", 14)
			RemonteeKit.boite_en(v, Vector3(1.10, 0.09, 0.20), Vector3(0, y_toit + 0.04, 0), m)
			RemonteeKit.boite_en(v, Vector3(0.20, 0.09, 1.10), Vector3(0, y_toit + 0.04, 0), m)
		_:
			for sx3 in [-1.0, 1.0]:
				for sz3 in [-1.0, 1.0]:
					RemonteeKit.barre(v, Vector3(sx3 * 0.55, -0.42, sz3 * 0.75), Vector3(sx3 * 0.85, y_toit + 0.02, sz3 * 0.85), 0.06, m, 8)
			RemonteeKit.boite_en(v, Vector3(1.3, 0.14, 1.7), Vector3(0, -0.45, 0), m)
