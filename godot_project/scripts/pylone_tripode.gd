class_name PyloneTripode
extends RefCounted
## Pylônes de monocâble des années 1960-1970 décrits par la station (réglage « dessin_pylones » d'une télécabine ou d'un
## télésiège ; fiche de PyloneFunitel) : fûts d'aplomb, sans l'embase ni la potence des pylônes récents.
##   « tripode » : tronçon haut effilé sur trois jambes tubulaires, traverse en T, potences de décâblage en V reliées par
##                 deux tirants croisés ;
##   « portique » : poutre au-dessus des câbles sur quatre jambes en caisson (deux paires inclinées), trains pendus dessous ;
##   « fut » :      fût effilé de béton peint, traverse près du sommet (pylône bas devant une gare) ;
##   « deux_futs » : pylône de compression à deux tubes d'aplomb hors des brins, poutre en I entre eux au-dessus des câbles,
##                 passerelle et garde-corps dessus (télésiège à virage de 1983 ; écart des tubes : photo aérienne IGN) ;
##   « suspendu » : la poutre seule, portée par un bâtiment (sortie de gare).
## D'après photos (Perdrix, 1974) ; cotes ESTIMÉES, l'écart des deux brins pour étalon.

const Matelas: GDScript = preload("res://scripts/matelas_pylone.gd")
const InstrumentsVent: GDScript = preload("res://scripts/instruments_vent.gd")
const FORMES: Array = ["tripode", "portique", "suspendu", "fut", "deux_futs"]
const H_POUTRE: float = 1.55                 # de l'axe des câbles au milieu de la poutre
const X_JAMBE: float = 1.75                  # de l'axe d'un brin à la jambe, en tête (passage d'une cabine qui balance)
const EVASE_X: float = 0.15                 # écartement des jambes vers le pied (m par m)
const EVASE_Z: float = 0.19                  # (les deux : pieds lus sur la photo aérienne IGN de 2004, à 0,02 près)
const Z_TETE: float = 0.20                   # en tête, les deux jambes d'un côté se touchent presque
const JAMBE: Vector2 = Vector2(0.60, 0.42)   # section d'une jambe : de face, puis dans le sens de la ligne
const H_CAISSON: float = 0.70                # hauteur de la poutre
const X_TUBE: float = 1.95                   # « deux_futs » : de l'axe d'un brin à l'axe du tube (7,9 m entre tubes pour 4 m de voie)
const R_TUBE: float = 0.27                   # ESTIMÉ sur photo
const H_POUTRE_I: float = 0.42               # ESTIMÉ sur photo


## Pieds [x, 0] des deux tubes (dessin et collisions).
static func tubes(voie: float) -> Array:
	return [Vector2(-voie * 0.5 - X_TUBE, 0.0), Vector2(voie * 0.5 + X_TUBE, 0.0)]


## Pieds [x, z] des jambes d'un portique, `h` : du sol au milieu de la poutre (dessin et collisions).
static func jambes(voie: float, h: float) -> Array:
	var x: float = voie * 0.5 + X_JAMBE + EVASE_X * h
	var z: float = Z_TETE + EVASE_Z * h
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
		elif fo == "deux_futs":
			_deux_futs(py, mat, f)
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


## Hauteur du nœud des trois jambes d'un tripode de `h` m.
static func noeud(h: float) -> float:
	return clampf(h * 0.56, 2.2, h - 2.4)


## Pieds des trois jambes : les deux de côté vers l'aval, celle de l'axe vers l'amont.
static func pieds_tripode(h: float) -> Array:
	var e: float = 0.6 + 0.24 * noeud(h)
	return [Vector3(-e, 0, 0.45 * e), Vector3(e, 0, 0.45 * e), Vector3(0, 0, -0.75 * e)]


static func _tripode(py: PyloneRemontee, n: Node3D, f: Dictionary) -> void:
	var m: String = f["matiere"]
	var h: float = py.hauteur
	var xe: float = py.voie * 0.5 - PyloneRemontee.RETRAIT_TRAVERSE
	var r: float = 0.27
	# nœud des jambes à un peu plus de la mi-hauteur
	var yk: float = noeud(h)
	RemonteeKit.poutre(n, Vector3(0, yk - 0.3, 0), Vector3(0, h - 1.2, 0), 2.0 * r, 2.0 * r, m, Vector3.BACK)
	# tête en gousset : elle s'évase jusque sous la traverse
	for sx in [-1.0, 1.0]:
		RemonteeKit.poutre(n, Vector3(sx * 0.10, h - 1.9, 0), Vector3(sx * 0.62, h - 0.42, 0), 0.50, 0.36, m, Vector3.BACK)
	RemonteeKit.boite_en(n, Vector3(1.0, 0.8, 0.46), Vector3(0, h - 0.75, 0), m)
	RemonteeKit.boite_en(n, Vector3(2.0 * xe, 0.34, 0.46), Vector3(0, h - 0.17, 0), m)
	# passerelle étroite sous la traverse
	py._n = n
	py._passerelle(Vector3(0, h - 0.62, -0.55), Vector3(2.0 * xe, 0.0, 0.5))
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
		var iv: Node3D = InstrumentsVent.poser(n, Vector3(0.0, h + 1.62, 0), Vector3(0.6, h + 1.58, 0), 0.17)
		for q in range(3):
			var a: float = TAU * q / 3.0
			RemonteeKit.barre(iv.moulinet, Vector3.ZERO, Vector3(cos(a) * 0.17, 0, sin(a) * 0.17), 0.008, "acier_noir", 5)
			RemonteeKit.cylindre(iv.moulinet, 0.05, 0.03, 0.07, Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.17, 0, sin(a) * 0.17)), "acier_noir", 8)
		RemonteeKit.boite_en(iv.girouette, Vector3(0.02, 0.12, 0.30), Vector3(0, 0, 0.05), "acier_noir")
		iv.finir()
	# trois jambes : deux de part et d'autre vers l'aval, une dans l'axe de la ligne vers l'amont (témoin de l'exploitation, photos)
	var e: float = 0.6 + 0.24 * yk
	for q in pieds_tripode(h):
		var tete: Vector3 = Vector3(signf(q.x) * 0.20, yk + 0.25, signf(q.z) * 0.14)
		RemonteeKit.boite_en(n, Vector3(1.1, 2.4, 1.1), Vector3(q.x, -1.0, q.z), "beton")
		RemonteeKit.barre(n, q + Vector3(0, 0.1, 0), tete, 0.17, m, 14)
	RemonteeKit.boite_en(n, Vector3(0.72, 0.10, 0.62), Vector3(0, yk + 0.35, 0), m)
	_echelle(py, n, Vector3(0, 0.9, 0.75 * e + 0.05), Vector3(0, yk + 0.2, 0.36), Vector3(0, h, 0.36), m, -1.0)
	_numero(py, n, Vector3(0, yk + 0.9, r + 0.012), Color(0.08, 0.08, 0.08), 0.0050)
	if py.matelas or bool(f.get("matelas", false)):
		for q in pieds_tripode(h):
			Matelas.poser(n, q + Vector3(0, 0.2, 0), 0.34, 1.9, "matelas_piste")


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


## Échelle : le long de la jambe, puis du tronçon haut. `face` : +1 côté aval, −1 côté amont (les points sont donnés côté aval).
static func _echelle(py: PyloneRemontee, n: Node3D, a: Vector3, b: Vector3, c: Vector3, m: String, face: float = 1.0) -> void:
	var f: Vector3 = Vector3(1, 1, face)
	a *= f
	b *= f
	c *= f
	py.a_echelle = true
	py.echelle_face = face
	py.echelle_bas = b
	py.echelle_haut = c
	for s in [[a + Vector3(0, 0, 0.30) * f, b + Vector3(0, 0, 0.12) * f], [b + Vector3(0, 0, 0.12) * f, c + Vector3(0, 0, 0.12) * f]]:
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
	if forme(f) == "suspendu":
		# (photo, sous l'entrée de la gare du haut : large poutre pleine orange, trains noirs dessous)
		RemonteeKit.boite_en(n, Vector3(2.0 * x + 0.4, 0.80, 0.05), Vector3(0, y + 0.17, 0), "jaune_rail_use")
		for dy in [-0.23, 0.57]:
			RemonteeKit.boite_en(n, Vector3(2.0 * x + 0.4, 0.05, 0.42), Vector3(0, y + dy, 0), "jaune_rail_use")
		for k in range(9):
			RemonteeKit.boite_en(n, Vector3(0.03, 0.78, 0.34), Vector3(lerpf(-x, x, k / 8.0), y + 0.17, 0), "jaune_rail_use")
		return
	RemonteeKit.boite_en(n, Vector3(2.0 * x + JAMBE.x, H_CAISSON, 0.46), Vector3(0, y, 0), m)
	# semelle basse débordante
	RemonteeKit.boite_en(n, Vector3(2.0 * x - JAMBE.x, 0.05, 0.56), Vector3(0, y - H_CAISSON * 0.5 - 0.02, 0), m)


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
		var tete: Vector3 = Vector3(sx * x, y - 0.1, sz * Z_TETE)
		RemonteeKit.boite_en(n, Vector3(1.25, 2.8, 1.15), Vector3(j.x, -1.15, j.y), "beton")
		# (prolongée sous le massif : pas de jour dans la pente)
		RemonteeKit.poutre(n, pied, tete, JAMBE.y, JAMBE.x, m, Vector3.RIGHT)
		if tapis:
			Matelas.poser(n, Vector3(j.x, 0.2, j.y), 0.48, 1.7, "mousse_orange")
	# échelle sur une jambe
	var b: Vector3 = Vector3(x + EVASE_X * y, 0.0, Z_TETE + EVASE_Z * y)
	var pb: Vector3 = b.lerp(Vector3(x, y, Z_TETE), 2.2 / y)
	var pc: Vector3 = Vector3(x, y, Z_TETE)
	py.a_echelle = true
	py.echelle_bas = pb + Vector3(0, 0, 0.36)
	py.echelle_haut = pc + Vector3(0, 0, 0.36)
	for dx in [-0.18, 0.18]:
		RemonteeKit.poutre(n, pb + Vector3(dx, 0, 0.36), pc + Vector3(dx, 0, 0.36), 0.03, 0.05, m, Vector3.BACK)
	var k: int = maxi(1, int((y - 2.2) / 0.33))
	for i in range(1, k):
		RemonteeKit.boite_en(n, Vector3(0.36, 0.025, 0.025), pb.lerp(pc, float(i) / k) + Vector3(0, 0, 0.36), m)
	# (photo : chiffres pâles, juste au-delà du brin montant)
	_numero(py, n, Vector3(signf(py._x_brin(true)) * (py.voie * 0.5 + 0.75), y, 0.242), Color(0.62, 0.64, 0.66))


## Train pendu à la poutre (photos) : bras en col de cygne, qui part au-dessus du câble et s'en écarte du côté de l'axe de la
## ligne (la suspente des cabines passe de l'autre côté), pivots, poutre maîtresse ; à côté, une échelle pendue et sa petite
## passerelle ; au-dessus de la poutre, un rail de levage dans le sens de la ligne ; de part et d'autre des galets, les supports
## des plaques antigivre, et sur le pylône « plaques » les plaques elles-mêmes, de part et d'autre du train (témoins : P17 seul). Cotes ESTIMÉES sur photos.
## Deux tubes galvanisés un peu plus hauts que la poutre, sur massifs ; poutre en I, goussets en biais ; passerelle au milieu
## de la poutre, garde-corps et numéro ; échelle au dos du tube côté montée. Matelas au pied sur demande (« matelas »).
static func _deux_futs(py: PyloneRemontee, n: Node3D, f: Dictionary) -> void:
	var m: String = f["matiere"]
	var y: float = py.hauteur_cable() + H_POUTRE
	var x: float = py.voie * 0.5 + X_TUBE
	var yt: float = y + 0.45
	py._n = n
	py._poutre_i(Vector3(-x, y, 0), Vector3(x, y, 0), H_POUTRE_I, 0.30)
	for p in tubes(py.voie):
		var sx: float = signf(p.x)
		RemonteeKit.cylindre(n, R_TUBE + 0.02, R_TUBE, yt + 1.2, Transform3D(Basis.IDENTITY, Vector3(p.x, (yt - 1.2) * 0.5, 0)), m, 20)
		RemonteeKit.cylindre(n, R_TUBE + 0.03, R_TUBE + 0.03, 0.03, Transform3D(Basis.IDENTITY, Vector3(p.x, yt, 0)), m, 20)
		RemonteeKit.boite_en(n, Vector3(1.2, 2.4, 1.2), Vector3(p.x, -1.05, 0), "beton")
		RemonteeKit.cylindre(n, R_TUBE + 0.20, R_TUBE + 0.20, 0.05, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.18, 0)), m, 20)
		# gousset en biais entre le tube et la poutre
		RemonteeKit.poutre(n, Vector3(p.x - sx * R_TUBE, y - 1.05, 0), Vector3(p.x - sx * 1.15, y - H_POUTRE_I * 0.5, 0), 0.10, 0.10, m, Vector3.BACK)
		if bool(f.get("matelas", false)) or py.matelas:
			Matelas.poser(n, Vector3(p.x, 0.0, 0), R_TUBE + 0.16, 2.0, "mousse_orange")
	# passerelle sur la poutre, entre les deux brins et un peu au-delà ; garde-corps des deux côtés
	var xp: float = py.voie * 0.5 + 0.2
	var yp: float = y + H_POUTRE_I * 0.5 + 0.03
	for sz in [-1.0, 1.0]:
		py._passerelle(Vector3(0, yp, sz * 0.32), Vector3(2.0 * xp, 0.0, 0.5))
		py._rambarde(Vector3(-xp, yp, sz * 0.58), Vector3(xp, yp, sz * 0.58))
	RemonteeKit.boite_en(n, Vector3(0.80, 0.42, 1.16), Vector3(0, yp + 0.80, 0), "blanc_plaque")
	_numero(py, n, Vector3(0, yp + 0.80, 0.585), Color(0.10, 0.35, 0.62), 0.0036)
	# échelle le long du tube côté montée, à l'extérieur du passage
	var xe: float = signf(py._x_brin(true)) * x
	_echelle(py, n, Vector3(xe, 0.4, R_TUBE + 0.02), Vector3(xe, 2.4, R_TUBE + 0.02), Vector3(xe, yt - 0.1, R_TUBE + 0.02), "galva")
	py._n = py


static func _pendu(c: Array, py: PyloneRemontee, m: String) -> void:
	var tete: Node3D = c[1]
	var dy: float = c[4]
	var ext: float = c[5]
	var l: float = maxf(1.2, float(c[6]) + 0.3)
	var xs: float = -ext * 0.46
	var fo: String = forme(py.dessin)
	var suspendu: bool = fo in ["suspendu", "deux_futs"]
	var y_p: float = H_POUTRE - (0.23 if fo == "suspendu" else H_POUTRE_I * 0.5 if fo == "deux_futs" else H_CAISSON * 0.5)       # sous la poutre
	var bas: float = dy + 0.36
	if not (c[2] as Array).is_empty():
		bas = -dy - 0.36
	RemonteeKit.boite_en(tete, Vector3(0.44, 0.10, 0.50), Vector3(-ext * 0.10, y_p - 0.03, 0), m)
	RemonteeKit.poutre(tete, Vector3(-ext * 0.10, y_p + 0.05, 0), Vector3(xs, y_p - 0.42, 0), 0.30, 0.24, m, Vector3.BACK)
	RemonteeKit.boite_en(tete, Vector3(0.22, y_p - 0.36 - bas + 0.14, 0.28), Vector3(xs, (y_p - 0.36 + bas - 0.14) * 0.5, 0), m)
	for q in [[c[2], -dy - 0.36], [c[3], dy + 0.36]]:
		if (q[0] as Array).is_empty():
			continue
		var pen: Basis = Basis(Vector3.BACK, py.penche_galets(x_montee(py, c)))
		RemonteeKit.poutre(tete, Vector3(xs, q[1], 0), pen * Vector3(ext * 0.05, q[1], 0), 0.20, 0.24, m, Vector3.UP)
		RemonteeKit.cylindre(tete, 0.07, 0.07, 0.36, Transform3D(pen * Basis(Vector3.FORWARD, PI * 0.5), pen * Vector3(0, q[1], 0)), "acier_noir", 12)
		RemonteeKit.boite_en(tete, Vector3(0.09, 0.20, l), Vector3(xs * 0.55, q[1], 0), m)
	if suspendu:
		return
	# échelle pendue, côté axe de la ligne, et passerelle au pied
	var xe: float = -ext * 1.02
	var y_h: float = H_POUTRE + H_CAISSON * 0.5 + 0.12
	var y_b: float = -0.95
	for d in [-0.21, 0.21]:
		RemonteeKit.boite_en(tete, Vector3(0.10, y_h - y_b, 0.07), Vector3(xe + d, (y_h + y_b) * 0.5, 0.30), m)
	for i in range(1, int((y_p - y_b) / 0.30) + 1):
		RemonteeKit.boite_en(tete, Vector3(0.36, 0.03, 0.03), Vector3(xe, y_b + 0.30 * i, 0.30), m)
	var lp: float = minf(l, 3.0)
	for d in [-0.20, 0.20]:
		RemonteeKit.boite_en(tete, Vector3(0.05, 0.08, lp), Vector3(xe + d, y_b, 0), m)
	for i in range(int(lp / 0.22) + 1):
		RemonteeKit.boite_en(tete, Vector3(0.42, 0.03, 0.05), Vector3(xe, y_b + 0.03, -lp * 0.5 + 0.22 * i), "galva_patine")
	# rail de levage : deux profilés jumeaux au-dessus de la poutre, posés sur deux cales
	var y_r: float = H_POUTRE + H_CAISSON * 0.5 + 0.34
	for d in [-0.09, 0.09]:
		RemonteeKit.boite_en(tete, Vector3(0.07, 0.16, 3.4), Vector3(d, y_r, 0), m)
	for z in [-0.17, 0.17]:
		RemonteeKit.boite_en(tete, Vector3(0.30, 0.30, 0.08), Vector3(0, y_r - 0.20, z), m)
	# supports des plaques antigivre : une lisse de chaque côté des galets, tenue aux deux bouts
	var lg: float = l + 0.5
	for cote in [-1.0, 1.0]:
		var x: float = cote * ext * 0.19
		var y: float = -0.70 if cote > 0.0 else -0.42
		if bool(py.dessin.get("plaques", false)):
			# à la hauteur des galets, des deux côtés ; celle du dehors au-delà de la pince entière (galets et ergots de la
			# cabine de 1974 : 0,60 m du câble), pendue à la poutre par une lisse et trois montants qui passent au-dessus
			_plaques_du_vent(tete, m, lg, ext, cote, y_p)
			continue
		RemonteeKit.boite_en(tete, Vector3(0.04, 0.06, lg * 0.92), Vector3(x, y, 0), m)
		for z in [-0.42, 0.0, 0.42]:
			RemonteeKit.boite_en(tete, Vector3(0.035, 0.42, 0.05), Vector3(x, y, z * lg), m)
	if (c[2] as Array).is_empty():
		return
	for z in [-0.42, 0.42]:
		RemonteeKit.boite_en(tete, Vector3(0.40, 0.05, 0.05), Vector3(0, -dy - 0.44, z * lg), m)


const X_PLAQUE: Array = [0.31, 0.88]           # m du câble : plaque du côté du fût, plaque du dehors (jeu de 28 cm à la pince) — ESTIMÉ
const H_PLAQUE: float = 1.10                 # ESTIMÉ


static func _plaques_du_vent(n: Node3D, m: String, l: float, ext: float, cote: float, y_p: float) -> void:
	var x: float = cote * ext * (X_PLAQUE[1] if cote > 0.0 else X_PLAQUE[0])
	_plaque(n, Vector3(x, 0.0, 0), l, H_PLAQUE)
	if cote < 0.0:
		for z in [-0.30, 0.30]:                   # tenue au train par deux équerres, du côté du fût
			RemonteeKit.boite_en(n, Vector3(0.05, 0.70, 0.06), Vector3(x - ext * 0.03, -0.10, z * l), m)
			RemonteeKit.boite_en(n, Vector3(0.14, 0.05, 0.06), Vector3(x + ext * 0.03, -0.45, z * l), m)
		return
	RemonteeKit.boite_en(n, Vector3(0.10, 0.12, l * 0.86), Vector3(x + ext * 0.05, y_p - 0.04, 0), m)
	for z in [-0.40, 0.0, 0.40]:
		RemonteeKit.boite_en(n, Vector3(0.05, y_p + 0.35, 0.06), Vector3(x + ext * 0.03, (y_p - 0.35) * 0.5, z * l), m)


static var _tole_percee: StandardMaterial3D = null


## Longue plaque sombre à bouts arrondis, percée de trous (découpe dans l'image : aucun triangle de plus).
static func _plaque(n: Node3D, o: Vector3, l: float, h: float) -> void:
	if _tole_percee == null:
		var im: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d: float = Vector2(x - 31.5, y - 31.5).length()
				im.set_pixel(x, y, Color(0.17, 0.16, 0.15, clampf((d - 11.0) * 0.5 + 0.5, 0.0, 1.0)))
		im.generate_mipmaps()
		var t: StandardMaterial3D = StandardMaterial3D.new()
		t.albedo_texture = ImageTexture.create_from_image(im)
		t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		t.alpha_scissor_threshold = 0.5
		t.cull_mode = BaseMaterial3D.CULL_DISABLED
		t.metallic = 0.3
		t.roughness = 0.75
		_tole_percee = t
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bord: PackedVector2Array = PackedVector2Array()
	var r: float = h * 0.5
	for k in 9:
		bord.append(Vector2(l * 0.5 - r + r * cos(-PI * 0.5 + PI * k / 8.0), r * sin(-PI * 0.5 + PI * k / 8.0)))
	for k in 9:
		bord.append(Vector2(-l * 0.5 + r + r * cos(PI * 0.5 + PI * k / 8.0), r * sin(PI * 0.5 + PI * k / 8.0)))
	for k in range(1, bord.size() - 1):
		for q in [bord[0], bord[k], bord[k + 1]]:
			st.set_normal(Vector3.RIGHT)
			st.set_uv(q / 0.16)                                  # (un trou de 5,5 cm tous les 16 cm — ESTIMÉ)
			st.add_vertex(Vector3(0, q.y, q.x))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _tole_percee
	mi.position = o
	n.add_child(mi)
	for k in bord.size():                                         # ourlet du bord
		var a: Vector2 = bord[k]
		var b: Vector2 = bord[(k + 1) % bord.size()]
		RemonteeKit.barre(n, o + Vector3(0, a.y, a.x), o + Vector3(0, b.y, b.x), 0.018, "acier_noir", 5)


## Vrai si ce train est celui du brin montant.
static func x_montee(py: PyloneRemontee, c: Array) -> bool:
	return signf(float(c[0])) == signf(py._x_brin(true))
