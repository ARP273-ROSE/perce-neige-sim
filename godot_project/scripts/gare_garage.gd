class_name GareGarage
extends RefCounted
## Garage de cabines dans une aile de gare (clé « garage » d'une aile, GareFunitel) : corps creux et vitré, plancher au
## niveau du quai, voies de rangement en acier pendues au toit, cabines en réserve dessus, ouvert sur la halle au-delà du
## mur de façade. Tracé des voies d'après les plans d'époque (Perdrix 1974), ramené aux cotes de l'aile :
##   aile plus longue que large (gare du bas) : quatre voies le long de la ligne ; la première part du brin d'arrivée, la
##   deuxième et la troisième se rejoignent au fond, la quatrième suit le mur du fond jusqu'au contour ;
##   aile plus large (gare du haut) : quatre voies en travers, prises au contour et au brin d'arrivée, reliées au bout.
## Aiguillages, chaînes anti-retour (rouges) ; atelier et cabine d'essai sans vitres (gare du bas, place ESTIMÉE).
##   {"y": plancher (m au-dessus du sol de l'aile), "voies": nombre de voies, "cabines": nombre, "plein": [largeur, h] pan
##    plein de la façade, contre la halle, "plein_m": matière}
## Repère : celui de l'aile (x en travers, z le long). La halle est du côté cote_halle, sa voie d'arrivée la plus proche.

const Cabine: GDScript = preload("res://scripts/cabine_1974.gd")
const GareTapis: GDScript = preload("res://scripts/gare_tapis.gd")
const Y_RAIL: float = 3.86                 # rail au-dessus du plancher : la hauteur du second rail, au contour
const HS: float = 1.50                     # pince → bas de la suspente, comme en ligne
const PORTEE: float = 170.0                # m : au-delà, l'intérieur ne se voit plus derrière les vitres
const MUR: float = 1.60                    # m, rail → mur le plus proche : 18 cm au moins au coin d'une cabine qui tourne
const OUVERT: float = 1.45                 # m, rail tenu libre de part et d'autre de la ligne du mur de la halle (personne à cheval)
const X_ARRIVEE: float = 3.0               # brin d'arrivée et contour, repère de la gare (voie de 6 m)
const Z_CONTOUR: float = 24.0
const Z_OUVERTURE: float = 10.0            # le mur de la halle ferme les dix premiers mètres (plan)


static func plancher(a: Dictionary) -> float:
	return float((a["garage"] as Dictionary).get("y", 0.0))


## Aile plus large que longue : voies en travers.
static func travers(a: Dictionary) -> bool:
	return float(a["l"]) > float(a["p"])


## Point du plan : t mètres depuis la halle, b mètres depuis le mur du fond, à la hauteur du rail.
static func _pt(a: Dictionary, t: float, b: float) -> Vector3:
	return Vector3(cote_halle(a) * (float(a["l"]) * 0.5 - t), plancher(a) + Y_RAIL, float(a["p"]) * 0.5 - b)


## Point du repère de la gare (x, z depuis le nez), ramené dans l'aile, à la hauteur du rail.
static func _halle(a: Dictionary, x: float, z: float) -> Vector3:
	return Vector3(x - float(a["x"]), plancher(a) + Y_RAIL, z - float(a["z"]))


## Milieux des voies, m depuis la halle (gare du bas), dans l'ordre du parcours. Le schéma d'époque montre quatre voies, sans
## échelle ; le texte annonce 70 cabines environ. Dans les murs de cette aile, quatre voies n'en tiennent que 55 : les deux
## voies de plus sont un CHOIX de l'utilisateur (30/12/2026), pour que tout rentre ; elles ne sont sur aucun plan. « voies »
## dit combien en poser (nombre pair, pour ressortir au fond).
static func traverses(a: Dictionary) -> Array:
	var n: int = clampi(int((a["garage"] as Dictionary).get("voies", 4)) / 2 * 2, 2, 8)
	var o: Array = []
	for k in n:
		o.append(lerpf(2.2, float(a["l"]) - MUR, k / float(n - 1)))
	return o


## Le rail du garage, d'un seul tenant : {"pts": de l'aiguillage d'entrée (brin d'arrivée) à celui de sortie (contour),
## "debut", "fin": places du dernier et du premier (m), "chaines", "aiguillages"}. Les demi-tours des bouts que le schéma
## laisse ouverts sont AJOUTÉS (ESTIMÉ) : leur rayon est la moitié de l'écart des deux voies.
static func chemin(a: Dictionary) -> Dictionary:
	var l: float = a["l"]
	var p: float = a["p"]
	var s: float = cote_halle(a)
	var o: PackedVector3Array = PackedVector3Array()
	var ch: Array = []
	var debut: float = 0.0
	var fin: float = 0.0
	if travers(a):
		# haut : on entre par la deuxième voie, demi-tour au fond, demi-tour AJOUTÉ côté halle, puis le mur du bout et retour
		var b: Array = [MUR, 4.40, 7.62, p - MUR]
		var e: Vector3 = _halle(a, -s * X_ARRIVEE, 21.5)
		var q: Vector3 = _pt(a, 1.0, b[1])
		o.append_array(_courbe(e, e + Vector3(0, 0, 2.6), q + Vector3(s * 2.8, 0, 0), q))
		debut = _long(o) - 1.2
		var r1: float = (float(b[2]) - float(b[1])) * 0.5
		var r2: float = (float(b[3]) - float(b[2])) * 0.5
		_tour(o, a, Vector2(l - MUR - 2.35 - r1, float(b[1]) + r1), r1, -90.0, 90.0)
		_tour(o, a, Vector2(1.2 + r2, float(b[2]) + r2), r2, -90.0, -270.0)
		_tour(o, a, Vector2(l - MUR - 1.6, float(b[3]) - 1.6), 1.6, 90.0, 0.0)
		_tour(o, a, Vector2(l - MUR - 1.6, float(b[0]) + 1.6), 1.6, 0.0, -90.0)
		var f: Vector3 = _halle(a, -s * 4.0, 0.0)          # (déjà dans la halle, derrière le contour : il en est à 2,3 m)
		f.z = _pt(a, 0.0, b[0]).z
		o.append(f)
		fin = _long(o)
		var c0: Vector3 = _halle(a, s * 0.5, Z_CONTOUR + sqrt(X_ARRIVEE * X_ARRIVEE - 0.25))
		o.append_array(_courbe(f, f + Vector3(s * 3.2, 0, 0), c0 - Vector3(s * 2.4, 0, 0.0), c0).slice(1))
		ch = [[_pt(a, l * 0.35, b[1]), _pt(a, l * 0.60, b[1])], [_pt(a, l * 0.12, b[2]), _pt(a, l * 0.37, b[2])]]
	else:
		# bas : du brin d'arrivée à la première voie, un demi-tour à chaque bout, puis le mur du fond jusqu'au contour
		var t: Array = traverses(a)
		var x0: float = s * (float(a["x"]) + s * l * 0.5) + X_ARRIVEE       # brin d'arrivée, m depuis la halle (négatif)
		x0 = -absf(X_ARRIVEE - absf(float(a["x"]) + s * l * 0.5))
		var r0: float = (float(t[0]) - x0) * 0.5
		_tour(o, a, Vector2(x0 + r0, 8.0), r0, 180.0, 360.0)
		debut = _long(o) - 1.8                   # (jusque dans le demi-tour d'entrée, hors du gabarit du brin d'arrivée)
		for k in t.size() - 1:
			var r: float = (float(t[k + 1]) - float(t[k])) * 0.5
			if k % 2 == 0:
				_tour(o, a, Vector2(float(t[k]) + r, p - 2.0 - r), r, 180.0, 0.0)
			else:
				_tour(o, a, Vector2(float(t[k]) + r, 3.96 + r), r, 180.0, 360.0)
		_tour(o, a, Vector2(float(t[-1]) - 2.2, MUR + 2.2), 2.2, 0.0, -90.0)
		var f2: Vector3 = _halle(a, -s * 3.2, 0.0)
		f2.z = _pt(a, 0.0, MUR).z
		o.append(f2)
		fin = _long(o)
		var c1: Vector3 = _halle(a, s * 1.75, Z_CONTOUR + sqrt(X_ARRIVEE * X_ARRIVEE - 1.75 * 1.75))
		var h: Vector3 = Vector3(s * (c1.z - _halle(a, 0, Z_CONTOUR).z), 0, -1.75) / X_ARRIVEE
		o.append_array(_courbe(f2, f2 + Vector3(s * 2.2, 0, 0), c1 - h * 1.8, c1).slice(1))
		ch = [[_pt(a, t[1], p * 0.42), _pt(a, t[1], p * 0.55)], [_pt(a, t[-1], p * 0.42), _pt(a, t[-1], p * 0.55)]]
	return {"pts": o, "debut": debut, "fin": fin, "vides": _a_cheval(o, a), "chaines": ch, "aiguillages": [o[0], o[-1]]}


## Bouts du rail (m) où une cabine arrêtée serait à cheval sur l'ouverture du mur de la halle : [de, à].
static func _a_cheval(o: PackedVector3Array, a: Dictionary) -> Array:
	var r: Array = []
	var u: float = 0.0
	var d: float = -1.0
	for i in o.size() - 1:
		var n: int = maxi(1, int(o[i].distance_to(o[i + 1]) / 0.05))
		for k in n:
			var q: Vector3 = o[i].lerp(o[i + 1], float(k) / n)
			var dedans: bool = absf(float(a["l"]) * 0.5 - q.x * cote_halle(a)) < OUVERT
			if dedans and d < 0.0:
				d = u
			elif not dedans and d >= 0.0:
				r.append([d, u])
				d = -1.0
			u += o[i].distance_to(o[i + 1]) / n
	return r


## Arc du rail, centre et rayon dans le plan (t, b) de _pt, angles en degrés.
static func _tour(o: PackedVector3Array, a: Dictionary, c: Vector2, r: float, de: float, vers: float) -> void:
	var n: int = maxi(4, int(absf(vers - de) / 9.0))
	for i in n + 1:
		var g: float = deg_to_rad(lerpf(de, vers, float(i) / n))
		o.append(_pt(a, c.x + cos(g) * r, c.y + sin(g) * r))


static func _long(o: PackedVector3Array) -> float:
	var l: float = 0.0
	for i in o.size() - 1:
		l += o[i].distance_to(o[i + 1])
	return l


## Poteaux du garage du bas (photos), entre deux voies où l'on circule : [t, b].
static func poteaux(a: Dictionary) -> Array:
	var t: Array = traverses(a)
	var o: Array = []
	for k in ([0, t.size() - 2] if t.size() < 6 else [1, t.size() - 3]):
		for q in [0.262, 0.5, 0.738]:
			o.append([(float(t[k]) + float(t[k + 1])) * 0.5, q * float(a["p"])])
	return o


## Courbe de Bézier de p à q, tangente aux deux points de contrôle.
static func _courbe(p: Vector3, c: Vector3, e: Vector3, q: Vector3) -> PackedVector3Array:
	var o: PackedVector3Array = PackedVector3Array()
	for i in range(11):
		o.append(p.bezier_interpolate(c, e, q, i / 10.0))
	return o


static func construire(w: Node3D, a: Dictionary, acier: String, livree: String) -> void:
	var g: Dictionary = a["garage"]
	var n: Node3D = Node3D.new()
	n.name = "Garage"
	w.add_child(n)
	var hx: float = float(a["l"]) * 0.5
	var hz: float = float(a["p"]) * 0.5
	var y: float = plancher(a)
	var H: float = a["h"]
	RemonteeKit.boite_en(n, Vector3(2.0 * hx - 0.1, 0.24, 2.0 * hz - 0.1), Vector3(0, y - 0.12, 0), "beton_garage")
	# poteaux et poutres du toit
	var np: int = maxi(1, int(round(2.0 * hz / 7.5)))
	for i in range(np + 1):
		var z: float = lerpf(-hz + 0.5, hz - 0.5, float(i) / np)
		RemonteeKit.boite_en(n, Vector3(2.0 * hx - 0.4, 0.34, 0.22), Vector3(0, H - 0.22, z), "acier_noir")
	# rail des ergots, comme dans le contour (reportage), et ses potences du côté opposé aux suspentes (dans la halle, elles
	# montent à sa charpente) ; les galets, 5 cm plus haut, ne touchent rien
	var re: Array = GareTapis.RAIL_ERGOTS
	var li: Dictionary = chemin(a)
	for v in [li["pts"]]:
		var reste: float = 0.6
		for i in range((v as PackedVector3Array).size() - 1):
			var p: Vector3 = v[i]
			var q: Vector3 = v[i + 1]
			var d: Vector3 = (q - p).normalized()
			var o: Vector3 = d.cross(Vector3.UP).normalized()
			var dy: Vector3 = Vector3(0, re[1], 0)
			RemonteeKit.poutre(n, p + o * float(re[0]) + dy - d * 0.03, q + o * float(re[0]) + dy + d * 0.03, re[2], re[3], acier)
			var l: float = p.distance_to(q)
			while reste < l:
				var c: Vector3 = p + d * reste + o * GareTapis.X_POTENCE + Vector3(0, GareTapis.Y_BRAS, 0)
				var haut: float = H + 0.02 if absf(c.x) < hx else p.y + 2.20
				RemonteeKit.boite_en(n, Vector3(0.12, haut - c.y + 0.05, 0.12), Vector3(c.x, (haut + c.y) * 0.5, c.z), acier)
				RemonteeKit.poutre(n, c - o * 0.04, c + o * (float(re[0]) - GareTapis.X_POTENCE), 0.10, 0.10, acier)
				reste += 3.0
			reste -= l
	for q in li["aiguillages"]:
		RemonteeKit.boite_en(n, Vector3(0.34, 0.24, 0.46), (q as Vector3) + Vector3(0, 0.50, 0), "vert_bouteille")
		RemonteeKit.boite_en(n, Vector3(0.10, 0.30, 0.10), (q as Vector3) + Vector3(0, 0.25, 0), "vert_bouteille")
	for c in li["chaines"]:
		var m: Vector3 = Vector3(0, 0.55, 0)
		for s in [-0.09, 0.09]:
			var e: Vector3 = ((c[1] as Vector3) - (c[0] as Vector3)).normalized().cross(Vector3.UP) * s
			RemonteeKit.poutre(n, (c[0] as Vector3) + m + e, (c[1] as Vector3) + m + e, 0.03, 0.16, "rouge_carmin")
		for k in range(9):
			RemonteeKit.boite_en(n, Vector3(0.05, 0.10, 0.05), (c[0] as Vector3).lerp(c[1], (k + 0.5) / 9.0) + Vector3(0, 0.44, 0), "acier_noir")
	_plafond(n, a)
	if travers(a):
		_mur_quai(n, a)
	else:
		_materiel(n, a)
		_atelier(n, a, livree)
		for t in [0.25, 0.75]:
			for k in range(3):
				neon(n, _pt(a, t * float(a["l"]), (k + 0.5) * float(a["p"]) / 3.0) * Vector3(1, 0, 1) + Vector3(0, H - 0.48, 0))
	MeshMerge.merge(n, [], "Garage")
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = PORTEE


## Réglette à tube fluorescent, dans le sens z.
static func neon(n: Node3D, p: Vector3) -> void:
	RemonteeKit.boite_en(n, Vector3(0.14, 0.06, 1.30), p + Vector3(0, 0.05, 0), "blanc_use")
	RemonteeKit.boite_en(n, Vector3(0.07, 0.04, 1.20), p, "neon")


## Gare du haut : porte et rideau métallique dans le mur de la halle, en face du garage, derrière les deux voies (photo ; places ESTIMÉES).
static func _mur_quai(n: Node3D, a: Dictionary) -> void:
	var s: float = cote_halle(a)
	var y: float = plancher(a)
	var x: float = s * 7.44                   # nu intérieur du mur, repère de la gare
	var au: Callable = func(dx: float, h: float, z: float) -> Vector3:
		var p: Vector3 = _halle(a, x - s * dx, z)
		return Vector3(p.x, y + h, p.z)
	RemonteeKit.boite_en(n, Vector3(0.05, 2.36, 3.20), au.call(0.02, 1.18, 10.65), "tole_grise")
	for k in range(18):
		RemonteeKit.boite_en(n, Vector3(0.05, 0.085, 3.10), au.call(0.055, 0.10 + 0.13 * k, 10.65), "galva_patine")
	RemonteeKit.boite_en(n, Vector3(0.30, 0.30, 3.40), au.call(0.13, 2.50, 10.65), "galva_patine")
	for z in [9.0, 12.3]:
		RemonteeKit.boite_en(n, Vector3(0.12, 2.40, 0.10), au.call(0.06, 1.20, z), "galva_sombre")
	RemonteeKit.boite_en(n, Vector3(0.07, 2.10, 1.00), au.call(0.03, 1.05, 7.4), "galva_sombre")
	RemonteeKit.boite_en(n, Vector3(0.05, 2.02, 0.88), au.call(0.08, 1.02, 7.4), "blanc_use")
	RemonteeKit.boite_en(n, Vector3(0.06, 0.03, 0.12), au.call(0.13, 1.05, 7.75), "acier_noir")
	# porte bleue, dans son renfoncement de béton
	RemonteeKit.boite_en(n, Vector3(0.07, 2.16, 1.12), au.call(0.03, 1.08, 21.0), "beton_use")
	RemonteeKit.boite_en(n, Vector3(0.05, 2.02, 0.90), au.call(0.08, 1.02, 21.0), "bleu_chassis")
	RemonteeKit.boite_en(n, Vector3(0.06, 0.03, 0.12), au.call(0.13, 1.05, 21.33), "acier_noir")


## Atelier, au bout vitré de la première voie : la cabine d'essai (pinces rouges, sans vitres ni fermeture des portes),
## établi, étagère, fût bleu (photos ; place ESTIMÉE).
static func _atelier(n: Node3D, a: Dictionary, livree: String) -> void:
	var t: float = 0.117 * float(a["l"])
	var p: float = a["p"]
	_cabine(n, _essai(a), livree, true)
	var y: float = plancher(a)
	var s: float = cote_halle(a)
	var e: Vector3 = _pt(a, t, p - 1.0)
	RemonteeKit.boite_en(n, Vector3(2.4, 0.08, 0.7), Vector3(e.x, y + 0.90, e.z), "bois_blond")
	for q in [-1.1, 1.1]:
		RemonteeKit.boite_en(n, Vector3(0.08, 0.86, 0.6), Vector3(e.x + q, y + 0.43, e.z), "acier_noir")
	RemonteeKit.boite_en(n, Vector3(0.30, 0.22, 0.24), Vector3(e.x - 0.6, y + 1.05, e.z), "bleu_moteur")
	for k in range(3):
		RemonteeKit.boite_en(n, Vector3(1.6, 0.04, 0.45), Vector3(e.x - s * 3.0, y + 0.5 + 0.55 * k, e.z), "tole_grise")
	for q in [-0.78, 0.78]:
		RemonteeKit.boite_en(n, Vector3(0.05, 1.75, 0.45), Vector3(e.x - s * 3.0 + q, y + 0.87, e.z), "tole_grise")
	RemonteeKit.cylindre(n, 0.29, 0.29, 0.88, Transform3D(Basis.IDENTITY, Vector3(e.x - s * 1.7, y + 0.44, e.z + 0.2)), "bleu_moteur", 16)


## Place de la cabine d'essai : au bout de la voie du fond, de l'autre côté du contour (« atelier » du schéma).
static func _essai(a: Dictionary) -> Transform3D:
	var s: float = cote_halle(a)
	var c: Vector3 = _halle(a, s * 5.6, 0.0)
	c.z = _pt(a, 0.0, MUR).z
	return Transform3D(Basis.looking_at(Vector3(s, 0, 0)), c)


## Cabine rangée : caisse, vantaux fermés, cadre du toit et suspente (les vitres à part, _verres). `x` : axe de la pince,
## z le long de la voie. `essai` : la cabine d'essai, sans vitres, portes ouvertes, pinces rouges.
static func _cabine(n: Node3D, x: Transform3D, livree: String, essai: bool = false) -> void:
	var c: Node3D = Node3D.new()
	c.transform = x
	n.add_child(c)
	for q in _pieces(livree):
		if bool(q[3]):
			continue
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = q[1]
		mi.position = Vector3(0, -HS - 0.10, 0)
		if essai and q[0] != "caisse":
			mi.position += Vector3(Cabine.DEBOITE, 0, -Cabine.COULISSE if q[0] == "porte_m" else Cabine.COULISSE)
		mi.material_override = q[2]
		c.add_child(mi)
	Cabine.accrocher(c, HS, essai)


## Pièces de la cabine, une surface chacune : [partie, maillage, matière, vitre ?]. Une vitre dans un maillage empêche
## toute la caisse d'être fusionnée (MeshMerge) : 185 surfaces pour neuf cabines avant ce tri.
static var _tri: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func _pieces(livree: String) -> Array:
	_verrou.lock()
	if not _tri.has(livree):
		var vitre: Material = Cabine._matiere("vitre", "cabine_omega4", livree)
		var o: Array = []
		var mm: Dictionary = Cabine.maillages("cabine_omega4", livree)
		for k in mm:
			var m: ArrayMesh = mm[k]
			for i in range(m.get_surface_count()):
				var st: SurfaceTool = SurfaceTool.new()
				st.create_from_arrays(MeshMerge.tableaux(m, i))
				o.append([k, MeshMerge.valider(st), m.surface_get_material(i), m.surface_get_material(i) == vitre])
		_tri[livree] = o
	var r: Array = _tri[livree]
	_verrou.unlock()
	return r


## Vitres de toutes les cabines rangées : un MultiMesh par pièce vitrée.
static func _verres(n: Node3D, l: Array, livree: String) -> void:
	if l.is_empty():
		return
	for q in _pieces(livree):
		if not bool(q[3]):
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q[1]
		mm.instance_count = l.size()
		for i in range(l.size()):
			mm.set_instance_transform(i, (l[i] as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, -HS - 0.10, 0)))
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = q[2]
		n.add_child(mi)


## Bande vitrée remplacée par des planches (mur du garage opposé à la halle ; photo, côté ESTIMÉ).
static func planches(b: Dictionary) -> Dictionary:
	var o: Dictionary = b.duplicate()
	o["m"] = "bois_grise"
	o["cadre"] = "bois_grise"
	o["pas"] = 0.4
	return o


## Dessous du toit : tôle nervurée et pannes d'acier sombre (photos des deux garages).
static func _plafond(n: Node3D, a: Dictionary) -> void:
	var hx: float = float(a["l"]) * 0.5
	var hz: float = float(a["p"]) * 0.5
	nervures(n, Vector3(0, float(a["h"]), 0), hx - 0.1, -hz + 0.2, hz - 0.2)
	for t in [-0.6, -0.2, 0.2, 0.6]:
		RemonteeKit.boite_en(n, Vector3(0.14, 0.20, 2.0 * hz - 0.4), Vector3(t * hx, float(a["h"]) - 0.13, 0), "acier_noir")


## Nervures d'un bac acier sous un toit posé à la hauteur c.y, tous les 60 cm, de z0 à z1, demi-largeur hx.
static func nervures(n: Node3D, c: Vector3, hx: float, z0: float, z1: float) -> void:
	var k: int = int((z1 - z0) / 0.6)
	for i in range(k):
		RemonteeKit.boite_en(n, Vector3(2.0 * hx, 0.05, 0.24), Vector3(c.x, c.y - 0.03, c.z + z0 + 0.3 + 0.6 * i), "tole_grise")


## Garage du bas : mur en planches, poteaux sombres à pied rouge, chaîne sur piquets rouges, seaux, établi, armoire bleue
## (photos ; places ESTIMÉES, hors des voies).
static func _materiel(n: Node3D, a: Dictionary) -> void:
	var l: float = a["l"]
	var p: float = a["p"]
	var y: float = plancher(a)
	var H: float = a["h"]
	var au: Callable = func(t: float, h: float, b: float) -> Vector3:
		var q: Vector3 = _pt(a, t, b)
		return Vector3(q.x, y + h, q.z)
	var hm: float = H - y - 0.4
	RemonteeKit.boite_en(n, Vector3(0.05, hm, p - 0.8), au.call(l - 0.42, hm * 0.5, p * 0.5), "bois_fonce")
	var k: int = int((p - 0.8) / 0.30)
	for i in range(k):
		RemonteeKit.boite_en(n, Vector3(0.05, hm, 0.25), au.call(l - 0.47, hm * 0.5, 0.55 + 0.30 * i), "bois_meleze")
	for h in [1.3, 2.9]:
		RemonteeKit.boite_en(n, Vector3(0.10, 0.16, p - 0.8), au.call(l - 0.54, h, p * 0.5), "bois_fonce")
	for q in [poteaux(a)]:
		for tb in q:
			var c: Vector3 = au.call(tb[0], 0.0, tb[1])
			var ht: float = H - y - 0.2
			RemonteeKit.boite_en(n, Vector3(0.10, ht, 0.30), c + Vector3(0, ht * 0.5, 0), "acier_noir")
			for sx in [-0.13, 0.13]:
				RemonteeKit.boite_en(n, Vector3(0.03, ht, 0.30), c + Vector3(sx, ht * 0.5, 0), "acier_noir")
			RemonteeKit.boite_en(n, Vector3(0.32, 1.70, 0.33), c + Vector3(0, 0.85, 0), "rouge_carmin")
	# chaîne tendue entre des piquets rouges, à l'entrée du garage
	var pk: Array = [au.call(0.9, 0.0, p * 0.36), au.call(0.9, 0.0, p * 0.45), au.call(0.9, 0.0, p * 0.54)]
	for c in pk:
		RemonteeKit.cylindre(n, 0.03, 0.03, 1.05, Transform3D(Basis.IDENTITY, (c as Vector3) + Vector3(0, 0.53, 0)), "rouge_carmin", 8)
		RemonteeKit.cylindre(n, 0.16, 0.18, 0.05, Transform3D(Basis.IDENTITY, (c as Vector3) + Vector3(0, 0.03, 0)), "acier_noir", 12)
	for i in range(2):
		var c0: Vector3 = (pk[i] as Vector3) + Vector3(0, 1.0, 0)
		var c1: Vector3 = (pk[i + 1] as Vector3) + Vector3(0, 1.0, 0)
		for m in range(8):
			var u0: float = m / 8.0
			var u1: float = (m + 1) / 8.0
			RemonteeKit.barre(n, c0.lerp(c1, u0) - Vector3(0, 1.2 * u0 * (1.0 - u0), 0), c0.lerp(c1, u1) - Vector3(0, 1.2 * u1 * (1.0 - u1), 0), 0.012, "galva", 5)
	# établi à pieds verts, seaux, armoire bleue, planches appuyées, le long du mur de l'atelier
	var e: Vector3 = au.call(1.0, 0.0, p * 0.66)
	RemonteeKit.boite_en(n, Vector3(0.75, 0.07, 2.6), e + Vector3(0, 0.88, 0), "tole_grise")
	for z in [-1.2, 0.0, 1.2]:
		for x in [-0.3, 0.3]:
			RemonteeKit.boite_en(n, Vector3(0.07, 0.85, 0.07), e + Vector3(x, 0.43, z), "vert_machine")
	RemonteeKit.boite_en(n, Vector3(0.34, 0.18, 0.26), e + Vector3(0.05, 1.00, 0.7), "acier_noir")
	RemonteeKit.boite_en(n, Vector3(0.22, 0.12, 0.40), e + Vector3(-0.1, 0.97, -0.5), "rouille")
	for q in [[0.55, 1.75, "blanc_use"], [0.15, 2.15, "blanc_use"], [0.75, -1.8, "galva"]]:
		RemonteeKit.cylindre(n, 0.15, 0.12, 0.30, Transform3D(Basis.IDENTITY, e + Vector3(float(q[0]) * -cote_halle(a), 0.16, q[1])), String(q[2]), 14)
	RemonteeKit.boite_en(n, Vector3(0.55, 1.80, 0.95), e + Vector3(0, 0.90, -2.7), "bleu_moteur")
	RemonteeKit.boite_en(n, Vector3(0.57, 1.70, 0.02), e + Vector3(0, 0.90, -2.7), "bleu_chassis")
	for i in range(3):
		RemonteeKit.poutre(n, e + Vector3(cote_halle(a) * -0.10, 0.02, -3.5 - 0.22 * i), e + Vector3(cote_halle(a) * 0.45, 2.3, -3.5 - 0.22 * i), 0.18, 0.03, "bois_blond")


## Collisions, repère de l'aile : étage du dessous, trois murs (le quatrième est celui de la halle), cabines.
static func boites(a: Dictionary) -> Array:
	var hx: float = float(a["l"]) * 0.5
	var hz: float = float(a["p"]) * 0.5
	var y: float = plancher(a)
	var H: float = a["h"]
	var s: float = cote_halle(a)
	var o: Array = [[Vector3(2.0 * hx, y + 3.0, 2.0 * hz), Vector3(0, (y - 3.0) * 0.5, 0)]]
	var h: float = H - y
	o.append([Vector3(0.3, h, 2.0 * hz), Vector3(-s * hx, y + h * 0.5, 0)])
	for sz in [-1.0, 1.0]:
		o.append([Vector3(2.0 * hx, h, 0.3), Vector3(0, y + h * 0.5, sz * hz)])
	if not travers(a):
		var c: Transform3D = _essai(a)
		o.append([Vector3(1.95, 2.3, 1.7), Vector3(c.origin.x, y + 1.25, c.origin.z)])
		var pl: float = a["p"]
		for tb in poteaux(a):
			var k: Vector3 = _pt(a, tb[0], tb[1])
			o.append([Vector3(0.34, 3.0, 0.34), Vector3(k.x, y + 1.5, k.z)])
		var e: Vector3 = _pt(a, 1.0, pl * 0.66)
		o.append([Vector3(0.8, 1.0, 2.7), Vector3(e.x, y + 0.5, e.z)])
		o.append([Vector3(0.6, 1.8, 1.0), Vector3(e.x, y + 0.9, e.z - 2.7)])
	return o


## Bandes du mur de la halle, coupées au toit du garage : ouvertes jusque-là, le mur ne cache ni ne perce les rails.
static func bandes_mur(l: Array, a: Dictionary) -> Array:
	var ha: float = float(a.get("y", 0.0)) + float(a["h"])
	var o: Array = []
	var y: float = 0.0
	var ouvertes: int = 0
	for b in l:
		var h: float = b["h"]
		var b0: Dictionary = (b as Dictionary).duplicate()
		if y + h > ha + 0.2 and y < ha - 0.2:
			var k: float = (ha - y) / h
			var b1: Dictionary = b0.duplicate()
			b1["h"] = ha - y
			b0["h"] = h - (ha - y)
			if b.has("dx"):
				b1["dx"] = float(b["dx"]) * k
				b0["dx"] = float(b["dx"]) * (1.0 - k)
			o.append(b1)
			ouvertes = o.size()
		elif y + h <= ha + 0.2:
			ouvertes = o.size() + 1
		o.append(b0)
		y += h
	(o[0] as Dictionary)["ouvertes"] = ouvertes
	return o


## Bouts pleins du mur de la halle le long du garage : [z0, z1] ; ouvert entre les deux (plan).
static func bouts_mur(a: Dictionary, z0: float, z1: float) -> Array:
	var de: float = maxf(Z_OUVERTURE, float(a["z"]) - float(a["p"]) * 0.5 + 0.3)
	return [[z0, de], [minf(z1 - 0.3, float(a["z"]) + float(a["p"]) * 0.5 - 0.3), z1]]


## Côté de l'aile tourné vers la halle (+1 : x croissants).
static func cote_halle(a: Dictionary) -> float:
	return 1.0 if float(a["x"]) < 0.0 else -1.0
