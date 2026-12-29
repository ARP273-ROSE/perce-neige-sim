class_name PyloneTripode
extends RefCounted
## Pylônes de monocâble des années 1960-1970 décrits par la station (réglage « dessin_pylones » d'une télécabine ou d'un
## télésiège ; fiche de PyloneFunitel) : fûts d'aplomb, sans l'embase ni la potence des pylônes récents.
##   « tripode » : tronçon haut effilé sur trois jambes tubulaires, traverse en T, potences de décâblage en V reliées par
##                 deux tirants croisés ;
##   « portique » : poutre au-dessus des câbles sur quatre jambes en caisson (deux paires inclinées), trains pendus dessous ;
##   « fut » :      fût effilé de béton peint, traverse près du sommet (pylône bas devant une gare) ;
##   « suspendu » : la poutre seule, portée par un bâtiment (sortie de gare).
## D'après photos (Perdrix, 1974) ; cotes ESTIMÉES, l'écart des deux brins pour étalon.

const Matelas: GDScript = preload("res://scripts/matelas_pylone.gd")
const FORMES: Array = ["tripode", "portique", "suspendu", "fut"]
const H_POUTRE: float = 1.55                 # de l'axe des câbles au milieu de la poutre
const X_JAMBE: float = 1.75                  # de l'axe d'un brin à la jambe, en tête (passage d'une cabine qui balance)
const EVASE_X: float = 0.075                 # écartement des jambes vers le pied (m par m)
const EVASE_Z: float = 0.15


## Pieds [x, z] des jambes d'un portique, `h` : du sol au milieu de la poutre (dessin et collisions).
static func jambes(voie: float, h: float) -> Array:
	var x: float = voie * 0.5 + X_JAMBE + EVASE_X * h
	var z: float = 0.35 + EVASE_Z * h
	return [Vector2(-x, -z), Vector2(x, -z), Vector2(-x, z), Vector2(x, z)]


static func forme(f: Dictionary) -> String:
	return String(f.get("forme", "")) if String(f.get("forme", "")) in FORMES else ""


static func phases(py: PyloneRemontee) -> Array:
	var f: Dictionary = py.dessin
	var fo: String = forme(f)
	var mat: Node3D = Node3D.new()
	mat.name = "Mat"
	py.add_child(mat)
	var trains: Array = []
	var o: Array = []
	o.append(func() -> void:
		if fo == "tripode":
			_tripode(py, mat, f)
		elif fo == "portique":
			_portique(py, mat, f)
		elif fo == "fut":
			_fut(py, mat, f)
		else:
			_poutre(py, mat, f))
	for montee in [true, false]:
		o.append(func() -> void:
			py._n = py
			trains.append(py._train_galets(montee)))
	o.append(func() -> void:
		for t in trains:
			if fo in ["tripode", "fut"]:
				py._train_structure(t)
				# (consoles et passerelles galvanisées du dessin commun, à la peinture du pylône)
				if String(f["matiere"]) != "beton":
					_peindre(t[1], String(f["matiere"]))
			else:
				_pendu(t, py, String(f["matiere"])))
	return o


static func _peindre(n: Node, m: String) -> void:
	var de: Material = RemonteeKit.mat("galva_pylone")
	for q in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = q
		if mi.material_override == de:
			mi.material_override = RemonteeKit.mat(m)
		elif mi.mesh != null and mi.mesh.get_surface_count() == 1 and mi.mesh.surface_get_material(0) == de:
			mi.material_override = RemonteeKit.mat(m)


## Numéro peint sur les deux faces (« numero_zero » : le premier pylône porte le numéro 0).
static func _numero(py: PyloneRemontee, n: Node3D, p: Vector3, fond: Color, px: float = 0.0032) -> void:
	var no: int = py.numero - (1 if bool(py.dessin.get("numero_zero", false)) else 0)
	for sz in [-1.0, 1.0]:
		var t: MeshInstance3D = RemonteeKit.texte_fige(n, "%d" % no, 90, px, fond)
		t.position = Vector3(p.x, p.y, sz * p.z)
		t.rotation.y = 0.0 if sz > 0.0 else PI


static func _tripode(py: PyloneRemontee, n: Node3D, f: Dictionary) -> void:
	var m: String = f["matiere"]
	var h: float = py.hauteur
	var xe: float = py.voie * 0.5 - PyloneRemontee.RETRAIT_TRAVERSE
	var r: float = 0.27
	# nœud des jambes à un peu plus de la mi-hauteur
	var yk: float = clampf(h * 0.56, 2.2, h - 2.4)
	RemonteeKit.poutre(n, Vector3(0, yk - 0.3, 0), Vector3(0, h - 1.2, 0), 2.0 * r, 2.0 * r, m, Vector3.BACK)
	# tête en gousset : elle s'évase jusque sous la traverse
	for sx in [-1.0, 1.0]:
		RemonteeKit.poutre(n, Vector3(sx * 0.10, h - 1.9, 0), Vector3(sx * 0.62, h - 0.42, 0), 0.50, 0.36, m, Vector3.BACK)
	RemonteeKit.boite_en(n, Vector3(1.0, 0.8, 0.46), Vector3(0, h - 0.75, 0), m)
	RemonteeKit.boite_en(n, Vector3(2.0 * xe, 0.34, 0.46), Vector3(0, h - 0.17, 0), m)
	# passerelle étroite sous la traverse
	py._n = n
	py._passerelle(Vector3(0, h - 0.62, 0.55), Vector3(2.0 * xe, 0.0, 0.5))
	py._n = py
	# potences en V et tirants croisés
	for sx in [-1.0, 1.0]:
		if bool(f.get("sans_potence", false)) and sx == signf(py._x_brin(true)):
			continue                               # (un pylône n'en avait pas du côté de la montée : reportage)
		var bas: Vector3 = Vector3(sx * (xe - 0.25), h, 0)
		var haut: Vector3 = Vector3(sx * (xe + 0.40), h + 2.35, 0)
		RemonteeKit.poutre(n, bas, haut, 0.16, 0.16, m, Vector3.BACK)
		RemonteeKit.boite_en(n, Vector3(0.34, 0.12, 0.30), haut, m)
		RemonteeKit.barre(n, haut, Vector3(-sx * (xe * 0.55), h, 0), 0.035, "galva_patine", 6)
	if bool(f.get("anemometre", false)):
		# mât, girouette et moulinet à trois coupelles, au milieu de la traverse
		RemonteeKit.barre(n, Vector3(0.3, h, 0), Vector3(0.3, h + 1.7, 0), 0.03, "galva_patine", 8)
		RemonteeKit.barre(n, Vector3(0.0, h + 1.45, 0), Vector3(0.6, h + 1.45, 0), 0.02, "galva_patine", 6)
		for q in range(3):
			var a: float = TAU * q / 3.0
			RemonteeKit.barre(n, Vector3(0.0, h + 1.62, 0), Vector3(cos(a) * 0.17, h + 1.62, sin(a) * 0.17), 0.008, "acier_noir", 5)
			RemonteeKit.cylindre(n, 0.05, 0.03, 0.07, Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.17, h + 1.62, sin(a) * 0.17)), "acier_noir", 8)
		RemonteeKit.boite_en(n, Vector3(0.02, 0.12, 0.30), Vector3(0.6, h + 1.58, 0.05), "acier_noir")
	# trois jambes : deux de part et d'autre, une dans l'axe de la ligne
	var e: float = 0.6 + 0.24 * yk
	for q in [Vector3(-e, 0, -0.45 * e), Vector3(e, 0, -0.45 * e), Vector3(0, 0, 0.75 * e)]:
		var tete: Vector3 = Vector3(signf(q.x) * 0.20, yk + 0.25, signf(q.z) * 0.14)
		RemonteeKit.boite_en(n, Vector3(1.1, 2.4, 1.1), Vector3(q.x, -1.0, q.z), "beton")
		RemonteeKit.barre(n, q + Vector3(0, 0.1, 0), tete, 0.17, m, 14)
	RemonteeKit.boite_en(n, Vector3(0.72, 0.10, 0.62), Vector3(0, yk + 0.35, 0), m)
	_echelle(py, n, Vector3(0, 0.9, 0.75 * e + 0.05), Vector3(0, yk + 0.2, 0.36), Vector3(0, h, 0.36), m)
	_numero(py, n, Vector3(0, yk + 0.9, r + 0.012), Color(0.08, 0.08, 0.08), 0.0050)
	if py.matelas or bool(f.get("matelas", false)):
		for q in [Vector3(-e, 0.2, -0.45 * e), Vector3(e, 0.2, -0.45 * e), Vector3(0, 0.2, 0.75 * e)]:
			Matelas.poser(n, q, 0.34, 1.9, "matelas_piste")


static func _fut(py: PyloneRemontee, n: Node3D, f: Dictionary) -> void:
	var m: String = f["matiere"]
	var h: float = py.hauteur
	var xe: float = py.voie * 0.5 - PyloneRemontee.RETRAIT_TRAVERSE
	var haut: float = h + 1.15
	RemonteeKit.boite_en(n, Vector3(2.0, 2.4, 2.0), Vector3(0, -1.0, 0), "beton")
	# (photo : à peu près deux fois plus large au pied qu'en tête)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			RemonteeKit.poutre(n, Vector3(sx * 0.28, 0, sz * 0.24), Vector3(sx * 0.14, haut, sz * 0.13), 0.59, 0.50, m, Vector3.BACK)
	RemonteeKit.boite_en(n, Vector3(0.62, 0.10, 0.56), Vector3(0, haut, 0), "galva_patine")
	# (fût de béton brut : la traverse et l'échelle sont d'acier — photo)
	RemonteeKit.boite_en(n, Vector3(2.0 * xe, 0.34, 0.42), Vector3(0, h - 0.17, 0), "acier_noir" if m == "beton" else m)
	_echelle(py, n, Vector3(0, 0.9, 0.24), Vector3(0, h * 0.5, 0.46), Vector3(0, haut, 0.40), "galva_patine" if m == "beton" else m)
	if py.matelas or bool(f.get("matelas", false)):
		Matelas.poser(n, Vector3(0, 0, 0), 0.72, 2.0, "matelas_piste")


## Échelle : le long de la jambe, puis du tronçon haut.
static func _echelle(py: PyloneRemontee, n: Node3D, a: Vector3, b: Vector3, c: Vector3, m: String) -> void:
	py.a_echelle = true
	py.echelle_bas = b
	py.echelle_haut = c
	for s in [[a + Vector3(0, 0, 0.30), b + Vector3(0, 0, 0.12)], [b + Vector3(0, 0, 0.12), c + Vector3(0, 0, 0.12)]]:
		for sx in [-0.18, 0.18]:
			RemonteeKit.poutre(n, (s[0] as Vector3) + Vector3(sx, 0, 0), (s[1] as Vector3) + Vector3(sx, 0, 0), 0.03, 0.05, m, Vector3.BACK)
		var l: float = (s[0] as Vector3).distance_to(s[1])
		var k: int = maxi(1, int(l / 0.33))
		for i in range(1, k):
			var p: Vector3 = (s[0] as Vector3).lerp(s[1], float(i) / k)
			RemonteeKit.boite_en(n, Vector3(0.36, 0.025, 0.025), p, m)


static func _poutre(py: PyloneRemontee, n: Node3D, f: Dictionary) -> void:
	var m: String = f["matiere"]
	var y: float = py.hauteur_cable() + H_POUTRE
	var x: float = py.voie * 0.5 + X_JAMBE
	RemonteeKit.boite_en(n, Vector3(2.0 * x + 0.4, 0.46, 0.40), Vector3(0, y, 0), m)


static func _portique(py: PyloneRemontee, n: Node3D, f: Dictionary) -> void:
	var m: String = f["matiere"]
	var y: float = py.hauteur_cable() + H_POUTRE
	var x: float = py.voie * 0.5 + X_JAMBE
	_poutre(py, n, f)
	var tapis: bool = py.matelas or bool(f.get("matelas", false))
	for j in jambes(py.voie, y):
		var sx: float = signf(j.x)
		var sz: float = signf(j.y)
		var pied: Vector3 = Vector3(j.x, 0.1, j.y)
		var tete: Vector3 = Vector3(sx * x, y, sz * 0.22)
		RemonteeKit.boite_en(n, Vector3(1.0, 2.8, 1.0), Vector3(j.x, -1.15, j.y), "beton")
		# (prolongée sous le massif : pas de jour dans la pente)
		RemonteeKit.poutre(n, pied, tete, 0.36, 0.30, m, Vector3.RIGHT)
		if tapis:
			Matelas.poser(n, Vector3(j.x, 0.2, j.y), 0.34, 1.7, "mousse_orange")
	# échelle sur une jambe
	var b: Vector3 = Vector3(x + EVASE_X * y, 0.0, 0.35 + EVASE_Z * y)
	var pb: Vector3 = b.lerp(Vector3(x, y, 0.22), 2.2 / y)
	var pc: Vector3 = Vector3(x, y, 0.22)
	py.a_echelle = true
	py.echelle_bas = pb + Vector3(0, 0, 0.36)
	py.echelle_haut = pc + Vector3(0, 0, 0.36)
	for dx in [-0.18, 0.18]:
		RemonteeKit.poutre(n, pb + Vector3(dx, 0, 0.36), pc + Vector3(dx, 0, 0.36), 0.03, 0.05, m, Vector3.BACK)
	var k: int = maxi(1, int((y - 2.2) / 0.33))
	for i in range(1, k):
		RemonteeKit.boite_en(n, Vector3(0.36, 0.025, 0.025), pb.lerp(pc, float(i) / k) + Vector3(0, 0, 0.36), m)
	# (photo : chiffres pâles, juste au-delà du brin montant)
	_numero(py, n, Vector3(signf(py._x_brin(true)) * (py.voie * 0.5 + 0.75), y, 0.212), Color(0.62, 0.64, 0.66))


## Train pendu à la poutre, du côté extérieur du câble : montant, bras jusqu'au pivot, poutre maîtresse.
static func _pendu(c: Array, _py: PyloneRemontee, m: String) -> void:
	var tete: Node3D = c[1]
	var dy: float = c[4]
	var ext: float = c[5]
	var l: float = c[6]
	var xs: float = ext * 0.42
	var bas: float = dy + 0.36
	if not (c[2] as Array).is_empty():
		bas = -dy - 0.36
	var haut: float = H_POUTRE - 0.15
	RemonteeKit.boite_en(tete, Vector3(0.20, haut - bas + 0.14, 0.26), Vector3(xs, (haut + bas) * 0.5, 0), m)
	for q in [[c[2], -dy - 0.36], [c[3], dy + 0.36]]:
		if (q[0] as Array).is_empty():
			continue
		RemonteeKit.poutre(tete, Vector3(xs, q[1], 0), Vector3(-ext * 0.05, q[1], 0), 0.20, 0.24, m, Vector3.UP)
		RemonteeKit.cylindre(tete, 0.07, 0.07, 0.36, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, q[1], 0)), "acier_noir", 12)
		RemonteeKit.boite_en(tete, Vector3(0.09, 0.20, maxf(1.2, l + 0.3)), Vector3(xs * 0.55, q[1], 0), m)
