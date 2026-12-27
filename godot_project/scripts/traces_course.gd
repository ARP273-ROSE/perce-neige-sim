class_name TracesCourse
extends Node3D
## Tracés de Coupe du monde piquetés sur les pistes de Val d'Isère (retour d'essai PC/PWA du 01/12/2026 : « tu peux
## rajouter les tracés des descentes slalom, slalom géant, super-G sur les pistes adéquates avec les portes au bon
## écartement et des compétiteurs en combinaison avec dossards »).
## Pistes et altitudes : dossier Coupe du monde (fiche Val d'Isère) — Face de Bellevarde, géant H 2 300 → 1 850 m et
## slalom H 2 053 → 1 850 m ; Oreiller-Killy, super-G 2 408 → 1 810 m et descente dames 2 580 → 1 810 m (jours alternés). Portes : règlement FIS (ICR 2026) —
## changements de direction = 30 à 35 % du dénivelé en slalom (6 à 13 m entre piquets, portes de 4 à 6 m), 11 à 15 %
## en géant (10 m au moins entre portes, 4 à 8 m), 6 % au moins en super-G (25 m au moins, 6 à 8 m).
## Les compétiteurs (dossards) sont des skieurs de SkieursPistes qui suivent la trajectoire des portes.

## Pistes OSM (noms) chaînées de haut en bas, coupées aux altitudes officielles. Géant et slalom de la Face ne sont
## jamais piquetés le même jour (« jour » : parité du jour de l'année ; −1 : tous les jours).
const COURSES: Array = [
	{"nom": "Face de Bellevarde — géant", "disc": "GS", "z0": 2300.0, "z1": 1850.0, "pistes": ["Face de Bellevarde"], "jour": 0},
	{"nom": "Face de Bellevarde — slalom", "disc": "SL", "z0": 2053.0, "z1": 1850.0, "pistes": ["Face de Bellevarde"], "jour": 1},
	{"nom": "Oreiller-Killy — super-G", "disc": "SG", "z0": 2408.0, "z1": 1810.0, "pistes": ["Coupe du Monde"], "jour": 1},
	# descente dames du Critérium de la première neige : 2 580 → 1 810 m, 3 037 m (FIS 2021-2024)
	{"nom": "Oreiller-Killy — descente dames", "disc": "DH", "z0": 2580.0, "z1": 1810.0, "pistes": ["Coupe du Monde"], "jour": 0},
]
## part du dénivelé en changements de direction ; écart mini/maxi entre portes (m) ; largeur de porte ; décalage
## latéral des portes de part et d'autre de l'axe ; vitesse des coureurs (m/s)
const REGLES: Dictionary = {
	"SL": {"part": 0.32, "ecart": [6.5, 13.0], "largeur": 5.0, "lat": 3.2, "v": 12.0, "panneaux": false},
	"GS": {"part": 0.13, "ecart": [12.0, 35.0], "largeur": 6.5, "lat": 6.0, "v": 19.0, "panneaux": true},
	# descente : tracé libre, portes (8 m au moins) pour marquer la ligne, une tous les 70 à 90 m environ
	"DH": {"part": 0.05, "ecart": [65.0, 110.0], "largeur": 10.0, "lat": 7.0, "v": 29.0, "panneaux": true},
	"SG": {"part": 0.07, "ecart": [28.0, 70.0], "largeur": 7.5, "lat": 9.0, "v": 25.0, "panneaux": true},
}
const ROUGE: Color = Color(0.82, 0.07, 0.05)
const BLEU: Color = Color(0.05, 0.20, 0.78)
const H_PIQUET: float = 1.85
const R_PIQUET: float = 0.016
const PANNEAU: Vector2 = Vector2(0.75, 0.50)     # toile des portes de géant et de super-G (l × h)
const PORTES_PAR_LOT: int = 8                    # MultiMesh par lot de portes : la portée de vue compte à leur centre
const PORTEE_PORTES: float = 700.0

var relief: ReliefBuilder = null
var skieurs: SkieursPistes = null
## Annonce au joueur qui prend le départ par la cabane : départ, porte manquée, abandon, chrono [français, anglais].
signal annonce(fr: String, en: String)
## Position du skieur joueur (Vector3), ou null hors du mode skieur ; posée par le domaine.
var position_joueur: Callable = Callable()
var _run: Dictionary = {}                 # manche du joueur : {j, t, porte, ratees, i, immobile, prec}
const NOMS_DISC: Dictionary = {"SL": ["slalom", "slalom"], "GS": ["géant", "giant slalom"], "SG": ["super-G", "super-G"], "DH": ["descente", "downhill"]}
var _t_jour: float = 0.0
## [{nom, disc, pts (PackedVector2Array), l (cumul), portes: [[s, lat]…], trajet: PackedVector2Array}]
var parcours: Array = []


## Axes chaînés, portes posées, piquets et toiles dessinés ; trajectoires données aux coureurs de `sk`.
func preparer(r: ReliefBuilder, sk: SkieursPistes) -> void:
	relief = r
	skieurs = sk
	var j: int = jour_jeu()
	for c in liste():
		# (altitudes de départ et d'arrivée de l'édition du jour : elles changent d'une année à l'autre)
		var zz: Vector2 = _altitudes(c, _edition(c, j))
		var p: Dictionary = _parcours(c, zz)
		if p.is_empty():
			continue
		p["c"] = c
		p["z"] = zz
		p["jour"] = int(c["jour"])
		var racine := Node3D.new()
		racine.name = String(c["disc"]) + "_" + String(c["pistes"][0]).replace(" ", "")
		add_child(racine)
		p["racine"] = racine
		p["sk"] = sk.ajouter_parcours(p["trajet"], float(REGLES[c["disc"]]["v"]), String(c["disc"])) if sk != null else -1
		parcours.append(p)
		_dessiner(p)
	_maj_jour()
	var t: Array = []
	for p in parcours:
		t.append("%s : %d portes, %.0f m, %.0f m de dénivelé" % [p["nom"], (p["portes"] as Array).size(), p["long"], p["deniv"]])
	print("[Courses] " + " ; ".join(t))


## Courses de la station ouverte. Une station porte les siennes dans `courses.json` (outils/courses_fis.py) :
## {"courses": [{nom, disc, z0, z1, pistes, jour, resultats}…], "resultats": {clé: [[date, n°, [[dossard, nom, nation,
## temps]…], z0, z1]…]}} ; une station qui n'en porte pas n'a pas de course. Sans station ouverte (dossier du moteur
## sans ce fichier) : les courses ci-dessus et leurs résultats (CoursesFis). Tout est contrôlé à la lecture.
const FICHIER_COURSES: String = "res://data/station/courses.json"
const TAILLE_COURSES_MAX: int = 4 * 1024 * 1024
static var _lues: bool = false
static var _liste: Array = []
static var _resultats: Dictionary = {}


static func liste() -> Array:
	if _lues:
		return _liste
	_lues = true
	_liste = COURSES
	_resultats = CoursesFis.COURSES
	var ch: String = DonneesStation.chemin("courses.json", FICHIER_COURSES)
	if ch.is_empty():
		_liste = []
		_resultats = {}
		return _liste
	if not FileAccess.file_exists(ch):
		return _liste
	_liste = []
	_resultats = {}
	var f: FileAccess = FileAccess.open(ch, FileAccess.READ)
	if f == null or f.get_length() > TAILLE_COURSES_MAX:
		push_error("Courses : fichier illisible ou trop gros")
		return _liste
	var lu: Variant = JSON.parse_string(f.get_as_text())
	if not (lu is Dictionary and (lu as Dictionary).get("courses") is Array and (lu as Dictionary).get("resultats") is Dictionary):
		push_error("Courses : forme inattendue")
		return _liste
	for brut in (lu["courses"] as Array).slice(0, 24):
		if not (brut is Dictionary):
			continue
		var c: Dictionary = brut
		if not (c.get("nom") is String and c.get("disc") is String and REGLES.has(c["disc"]) and c.get("pistes") is Array
				and (c.get("z0") is float or c.get("z0") is int) and (c.get("z1") is float or c.get("z1") is int)):
			continue
		var z0: float = float(c["z0"])
		var z1: float = float(c["z1"])
		var noms: Array = []
		for n in (c["pistes"] as Array).slice(0, 12):
			if n is String and (n as String).length() <= 80:
				noms.append(n)
		if not (is_finite(z0) and is_finite(z1) and z1 >= 0.0 and z0 <= 5000.0 and z0 > z1 + 20.0) or noms.is_empty():
			continue
		var jour: int = int(c["jour"]) if (c.get("jour") is float or c.get("jour") is int) else -1
		var course: Dictionary = {"nom": String(c["nom"]).left(80), "disc": String(c["disc"]), "z0": z0, "z1": z1, "pistes": noms,
			"jour": clampi(jour, -1, 1), "resultats": String(c.get("resultats", c["disc"])).left(40)}
		if c.has("axe"):
			# (axe à plat [x, z, x, z…] en mètres du repère de la station : borné, nombres finis seulement)
			var brut_axe: Variant = c["axe"]
			if not (brut_axe is Array and (brut_axe as Array).size() >= 4 and (brut_axe as Array).size() <= 4000
					and (brut_axe as Array).size() % 2 == 0 and DonneesStation.nombres(brut_axe)):
				continue
			var axe: PackedVector2Array = PackedVector2Array()
			for k in range(0, (brut_axe as Array).size(), 2):
				axe.append(Vector2(clampf(float(brut_axe[k]), -200000.0, 200000.0), clampf(float(brut_axe[k + 1]), -200000.0, 200000.0)))
			course["axe"] = axe
		_liste.append(course)
	for cle in (lu["resultats"] as Dictionary):
		if not (cle is String and lu["resultats"][cle] is Array):
			continue
		var editions: Array = []
		for brut_e in (lu["resultats"][cle] as Array).slice(0, 40):
			if not (brut_e is Array and (brut_e as Array).size() >= 5 and brut_e[0] is String and brut_e[2] is Array
					and DonneesStation.nombres([brut_e[1], brut_e[3], brut_e[4]])):
				continue
			var partants: Array = []
			for e in (brut_e[2] as Array).slice(0, 160):
				if e is Array and (e as Array).size() >= 4 and e[1] is String and e[2] is String and DonneesStation.nombres([e[0], e[3]]):
					partants.append([int(e[0]), String(e[1]).left(60), String(e[2]).left(3), clampf(float(e[3]), -1.0, 600.0)])
			if not partants.is_empty():
				editions.append([String(brut_e[0]).left(10), int(brut_e[1]), partants, int(brut_e[3]), int(brut_e[4])])
		if not editions.is_empty():
			_resultats[String(cle).left(40)] = editions
	return _liste


## Édition réelle du jour (CoursesFis) : une par période de deux jours, à tour de rôle ; [] sans données.
static func _edition(c: Dictionary, j: int) -> Array:
	liste()
	var eds: Array = _resultats.get(String(c.get("resultats", c["disc"])), [])
	return [] if eds.is_empty() else eds[posmod(int(floor(float(j) / 2.0)), eds.size())]


## Départ et arrivée (m) : ceux de l'édition (données techniques FIS), sinon ceux du tracé type.
static func _altitudes(c: Dictionary, ed: Array) -> Vector2:
	if ed.size() >= 5 and int(ed[3]) > 0 and int(ed[4]) > 0:
		return Vector2(float(ed[3]), float(ed[4]))
	return Vector2(float(c["z0"]), float(c["z1"]))


## Tracé refait aux altitudes d'une autre édition : portes, cabane, arrivée, filets, trajectoire des coureurs.
func _refaire(i: int, zz: Vector2) -> void:
	var p: Dictionary = parcours[i]
	var n: Dictionary = _parcours(p["c"], zz)
	if n.is_empty():
		return
	for k in n:
		p[k] = n[k]
	p["z"] = zz
	var racine: Node3D = p["racine"]
	for ch in racine.get_children():
		ch.queue_free()
	_dessiner(p)
	if skieurs != null and int(p["sk"]) >= 0:
		skieurs.remplacer_trajet(int(p["sk"]), p["trajet"])
	print("[Courses] %s refait : départ %.0f m, arrivée %.0f m, %d portes" % [p["nom"], zz.x, zz.y,
		(p["portes"] as Array).size()])


## Jour de l'année du jeu (heure de Paris) : géant les jours pairs, slalom les impairs, sur la Face.
static func jour_jeu() -> int:
	var t: float = HeureJeu.unix_utc()
	return int(floor((t + float(HeureJeu.decalage_paris(t))) / 86400.0))


func _maj_jour() -> void:
	var j: int = jour_jeu()
	for p in parcours:
		var on: bool = int(p["jour"]) < 0 or posmod(j, 2) == int(p["jour"])
		(p["racine"] as Node3D).visible = on
		# édition réelle du jour (résultats FIS, CoursesFis) : une par période de deux jours, à tour de rôle
		var ed: Array = _edition(p["c"], j)
		if not ed.is_empty():
			if String(p.get("edition", "")) != String(ed[0]):
				var zz: Vector2 = _altitudes(p["c"], ed)
				if zz.distance_to(p["z"]) > 2.0:
					if not _run.is_empty():
						continue            # (pas pendant la manche du joueur : au prochain passage)
					_refaire(parcours.find(p), zz)
				p["edition"] = ed[0]
				p["liste"] = ed[2]
				var best: Array = []
				for e in ed[2]:
					if float(e[3]) > 0.0 and (best.is_empty() or float(e[3]) < float(best[3])):
						best = e
				p["meilleur"] = best
				if skieurs != null and int(p["sk"]) >= 0:
					var sp: Dictionary = skieurs.parcours[int(p["sk"])]
					sp["liste"] = ed[2]
					sp["prochain"] = 0
		if skieurs != null and int(p["sk"]) >= 0:
			skieurs.parcours[int(p["sk"])]["actif"] = on
	# pistes des tracés du jour fermées au public
	if skieurs != null:
		var f: Dictionary = {}
		for p2 in parcours:
			if (p2["racine"] as Node3D).visible:
				for i in range(PistesDonnees.PISTES.size()):
					if (p2["c"]["pistes"] as Array).has(PistesDonnees.PISTES[i][0]):
						f[i] = true
		f.merge(skieurs.fermees_reglage)
		skieurs.pistes_fermees = f


func _process(delta: float) -> void:
	_suivre_joueur(delta)
	_baguettes(delta)
	_t_jour -= delta
	if _t_jour <= 0.0:
		_t_jour = 10.0
		_maj_jour()
		_regler_stade()


## Baguettes de départ : ouvertes (basculées vers l'aval) quand un coureur ou le joueur vient de s'élancer.
func _baguettes(delta: float) -> void:
	for j in range(parcours.size()):
		var p: Dictionary = parcours[j]
		var piv: Node3D = p.get("baguette")
		if piv == null or not (p["racine"] as Node3D).visible:
			continue
		var ouvre: bool = float(p.get("t_ouvre", 0.0)) > 0.0
		p["t_ouvre"] = maxf(float(p.get("t_ouvre", 0.0)) - delta, 0.0)
		if skieurs != null and int(p["sk"]) >= 0 and not ouvre:
			for x in skieurs._coureurs:
				if int(x["parc"]) == int(p["sk"]) and String(x.get("etat", "")) == "course" and float(x["s"]) < 4.0:
					ouvre = true
					break
		var a: float = float(p.get("a_bag", 0.0))
		a = move_toward(a, 1.35 if ouvre else 0.0, delta * (9.0 if ouvre else 1.5))
		p["a_bag"] = a
		var b: Basis = piv.transform.basis.orthonormalized()
		piv.set_meta("b0", piv.get_meta("b0", b))
		piv.transform.basis = (piv.get_meta("b0") as Basis) * Basis(Vector3.UP, -a)


func _h(q: Vector2) -> float:
	return relief.hauteur_sol(q.x, q.y) if relief != null else 0.0


static func _cumul(a: PackedVector2Array) -> PackedFloat32Array:
	var l: PackedFloat32Array = PackedFloat32Array([0.0])
	for k in range(1, a.size()):
		l.append(l[k - 1] + a[k - 1].distance_to(a[k]))
	return l


static func _au(a: PackedVector2Array, l: PackedFloat32Array, s: float) -> Vector2:
	s = clampf(s, 0.0, l[l.size() - 1])
	var k: int = clampi(l.bsearch(s, true) - 1, 0, a.size() - 2)
	return a[k].lerp(a[k + 1], (s - l[k]) / maxf(l[k + 1] - l[k], 1e-3))


## Segments OSM portant ces noms, orientés vers le bas, chaînés bout à bout (bouts à moins de 80 m) depuis le plus
## haut ; puis coupés entre les altitudes z0 et z1 (relevées sur le relief, tous les 2 m).
func _chaine(noms: Array, z0: float, z1: float) -> PackedVector2Array:
	var segs: Array = []
	for i in range(PistesDonnees.PISTES.size()):
		if not noms.has(PistesDonnees.PISTES[i][0]):
			continue
		var a: PackedVector2Array = PistesDonnees.axe(i)
		if a.size() < 2:
			continue
		if _h(a[0]) < _h(a[a.size() - 1]):
			a.reverse()
		segs.append(a)
	if segs.is_empty():
		return PackedVector2Array()
	segs.sort_custom(func(u, v): return _h(u[0]) > _h(v[0]))
	var out: PackedVector2Array = segs.pop_front()
	while true:
		var fin: Vector2 = out[out.size() - 1]
		var best: int = -1
		var d_best: float = 80.0
		for k in range(segs.size()):
			var d: float = (segs[k][0] as Vector2).distance_to(fin)
			if d < d_best:
				d_best = d
				best = k
		var depuis: int = 0
		if best < 0:
			# (aucun tronçon ne commence là : celui qui passe au plus près, repris à ce point — une variante de départ
			# qui rejoint la piste en chemin)
			for k in range(segs.size()):
				for j in range(segs[k].size() - 1):
					var d: float = (segs[k][j] as Vector2).distance_to(fin)
					if d < d_best:
						d_best = d
						best = k
						depuis = j
		if best < 0:
			break
		out.append_array((segs[best] as PackedVector2Array).slice(depuis))
		segs.remove_at(best)
	return _couper(out, z0, z1)


## Axe coupé aux altitudes officielles de départ et d'arrivée, rééchantillonné tous les 4 m.
func _couper(out: PackedVector2Array, z0: float, z1: float) -> PackedVector2Array:
	if out.size() < 2:
		return PackedVector2Array()
	var l: PackedFloat32Array = _cumul(out)
	var L: float = l[l.size() - 1]
	var s0: float = -1.0
	var s1: float = L
	var s: float = 0.0
	while s <= L:
		var y: float = _h(_au(out, l, s))
		if s0 < 0.0 and y <= z0:
			s0 = s
		if s0 >= 0.0 and y >= z1:
			s1 = s
		s += 2.0
	if s0 < 0.0:
		s0 = 0.0
	var res: PackedVector2Array = PackedVector2Array()
	s = s0
	while s < s1:
		res.append(_au(out, l, s))
		s += 4.0
	res.append(_au(out, l, s1))
	return res


## Axe lissé, rééchantillonné tous les 2 m ; portes au pas réglementaire ; trajectoire des coureurs.
func _parcours(c: Dictionary, zz: Vector2) -> Dictionary:
	# (axe porté par la station quand ses pistes ne s'enchaînent pas par leur nom ; sinon pistes chaînées)
	var brut: PackedVector2Array = _couper(c["axe"], zz.x, zz.y) if c.has("axe") else _chaine(c["pistes"], zz.x, zz.y)
	if brut.size() < 2:
		return {}
	# (rééchantillonné tous les 2 m, puis lissé sur ± 10 m : les coudes des axes OSM ne font pas des virages)
	var lb: PackedFloat32Array = _cumul(brut)
	var a: PackedVector2Array = PackedVector2Array()
	var s: float = 0.0
	while s < lb[lb.size() - 1]:
		a.append(_au(brut, lb, s))
		s += 2.0
	a.append(brut[brut.size() - 1])
	for passe in range(3):
		var b: PackedVector2Array = a.duplicate()
		for k in range(1, a.size() - 1):
			var m: Vector2 = Vector2.ZERO
			var n: int = 0
			for j in range(maxi(k - 5, 0), mini(k + 6, a.size())):
				m += a[j]
				n += 1
			b[k] = m / float(n)
		a = b
	var l: PackedFloat32Array = _cumul(a)
	var L: float = l[l.size() - 1]
	var regle: Dictionary = REGLES[c["disc"]]
	var deniv: float = _h(a[0]) - _h(a[a.size() - 1])
	var n_portes: int = int(round(float(regle["part"]) * maxf(deniv, 50.0)))
	var ec: Array = regle["ecart"]
	n_portes = clampi(n_portes, int(ceil(L / float(ec[1]))), int(floor(L / float(ec[0]))))
	var pas: float = L / float(n_portes + 1)
	var portes: Array = []
	var trajet: PackedVector2Array = PackedVector2Array([a[0]])
	var lat0: float = float(regle["lat"])
	for k in range(n_portes):
		var sk: float = pas * float(k + 1)
		var q: Vector2 = _au(a, l, sk)
		var tg: Vector2 = (_au(a, l, sk + 2.0) - _au(a, l, sk - 2.0)).normalized()
		var nrm: Vector2 = Vector2(-tg.y, tg.x)
		var lat: float = lat0 * (1.0 if k % 2 == 0 else -1.0)
		portes.append([sk, lat, q, tg])
		# (le coureur passe la porte près du piquet intérieur, côté de l'axe)
		trajet.append(q + nrm * (lat - signf(lat) * float(regle["largeur"]) * 0.25))
	trajet.append(a[a.size() - 1])
	# trajectoire lissée en courbe (Catmull-Rom), un point tous les 1 m environ
	var lisse: PackedVector2Array = PackedVector2Array()
	for k in range(trajet.size() - 1):
		var p0: Vector2 = trajet[maxi(k - 1, 0)]
		var p1: Vector2 = trajet[k]
		var p2: Vector2 = trajet[k + 1]
		var p3: Vector2 = trajet[mini(k + 2, trajet.size() - 1)]
		var n_s: int = maxi(int(p1.distance_to(p2)), 2)
		for i in range(n_s):
			var t: float = float(i) / float(n_s)
			var t2: float = t * t
			var t3: float = t2 * t
			lisse.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	lisse.append(trajet[trajet.size() - 1])
	return {"nom": c["nom"], "disc": c["disc"], "pts": a, "l": l, "long": L, "deniv": deniv, "portes": portes,
		"trajet": lisse}


func _materiau() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	return m


## Piquets (et toiles en géant et super-G) en MultiMesh par lot de portes ; portillon de départ, arche d'arrivée.
func _dessiner(p: Dictionary) -> void:
	var piquet := CylinderMesh.new()
	piquet.top_radius = R_PIQUET
	piquet.bottom_radius = R_PIQUET
	piquet.height = H_PIQUET
	piquet.radial_segments = 6
	piquet.rings = 1
	var toile := BoxMesh.new()
	toile.size = Vector3(PANNEAU.x, PANNEAU.y, 0.01)
	var mat: StandardMaterial3D = _materiau()
	var regle: Dictionary = REGLES[p["disc"]]
	var w: float = float(regle["largeur"])
	var portes: Array = p["portes"]
	for lot in range(0, portes.size(), PORTES_PAR_LOT):
		var xp: Array = []          # [Transform3D, Color]
		var xt: Array = []
		for k in range(lot, mini(lot + PORTES_PAR_LOT, portes.size())):
			var e: Array = portes[k]
			var q: Vector2 = e[2]
			var tg: Vector2 = e[3]
			var nrm: Vector2 = Vector2(-tg.y, tg.x)
			var lat: float = e[1]
			var coul: Color = ROUGE if k % 2 == 0 else BLEU
			# (face de la porte tournée vers l'amont : sa normale est la tangente de l'axe)
			var bt: Basis = Basis(Vector3.UP, atan2(-tg.x, -tg.y))
			var cotes: Array = [lat - w * 0.5, lat + w * 0.5]
			for i in range(2):
				var xs: Array = [cotes[i]]
				if bool(regle["panneaux"]):
					xs.append(cotes[i] + (-PANNEAU.x if i == 0 else PANNEAU.x))
				for x in xs:
					var g: Vector2 = q + nrm * float(x)
					var y: float = _h(g)
					xp.append([Transform3D(Basis(), Vector3(g.x, y + H_PIQUET * 0.5 - 0.1, g.y)), coul])
				if bool(regle["panneaux"]):
					var gm: Vector2 = q + nrm * (float(cotes[i]) + (-PANNEAU.x if i == 0 else PANNEAU.x) * 0.5)
					xt.append([Transform3D(bt, Vector3(gm.x, _h(gm) + H_PIQUET - 0.1 - PANNEAU.y * 0.5 - 0.05, gm.y)), coul])
		_lot(p["racine"], piquet, mat, xp, "Piquets")
		if not xt.is_empty():
			_lot(p["racine"], toile, mat, xt, "Toiles")
	_depart_arrivee(p)
	_filets(p)
	_bleu(p)


## Teinture bleue sur la neige (retour d'essai PC/PWA du 01/12/2026 : « rajoute du bleu par terre de manière
## officielle ») : colorant bleu des courses FIS, pour la lisibilité du relief et des portes par lumière plate —
## une ligne en travers de chaque porte, d'un piquet à l'autre ; en slalom et en géant, des tirets sur la ligne qui
## mène au piquet intérieur ; en super-G et en descente, les bords du tracé en tirets.
func _bleu(p: Dictionary) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var regle: Dictionary = REGLES[p["disc"]]
	var w: float = float(regle["largeur"])
	var vitesse: bool = p["disc"] in ["SG", "DH"]
	var tr: PackedVector2Array = p["trajet"]
	var ltr: PackedFloat32Array = _cumul(tr)
	for e in p["portes"]:
		var q: Vector2 = e[2]
		var tg: Vector2 = e[3]
		var nrm: Vector2 = Vector2(-tg.y, tg.x)
		var lat: float = e[1]
		_ruban(st, [q + nrm * (lat - w * 0.5), q + nrm * (lat + w * 0.5)], 0.14)
		if not vitesse:
			# tirets sur la ligne des coureurs, dans les 9 m qui précèdent la porte
			var pin: Vector2 = q + nrm * (lat - signf(lat) * w * 0.5)
			var k: int = _proche(tr, pin, 0, tr.size())
			var s0: float = ltr[k]
			for d0 in [9.0, 6.0, 3.0]:
				_ruban(st, [_au(tr, ltr, s0 - d0), _au(tr, ltr, s0 - d0 + 0.5), _au(tr, ltr, s0 - d0 + 1.5)], 0.12)
	if vitesse:
		var a: PackedVector2Array = p["pts"]
		var l: PackedFloat32Array = p["l"]
		var d: float = float(regle["lat"]) + w * 0.5 + 2.0
		for cote in [-1.0, 1.0]:
			var s2: float = 10.0
			while s2 < l[l.size() - 1] - 10.0:
				var tir: Array = []
				for u in [0.0, 1.5, 3.0]:
					var qq: Vector2 = _au(a, l, s2 + u)
					var tt: Vector2 = (_au(a, l, s2 + u + 2.0) - _au(a, l, s2 + u - 2.0)).normalized()
					tir.append(qq + Vector2(-tt.y, tt.x) * d * cote)
				_ruban(st, tir, 0.15)
				s2 += 5.0
	var mi := MeshInstance3D.new()
	mi.name = "Bleu"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.10, 0.32, 0.92, 0.70)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.resource_name = "bleu_de_trace"
	RemonteeKit.peinture(m, RemonteeKit.PEINT_TEINTE)            # (sans normales : teinté comme la neige qui le porte)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = PORTEE_PORTES
	(p["racine"] as Node3D).add_child(mi)


## Bande de largeur `larg` posée sur la neige le long des points 2D (relevés au relief, 4 cm au-dessus).
func _ruban(st: SurfaceTool, pts: Array, larg: float) -> void:
	for k in range(pts.size() - 1):
		var p0: Vector2 = pts[k]
		var p1: Vector2 = pts[k + 1]
		var t: Vector2 = (p1 - p0).normalized()
		if t == Vector2.ZERO:
			continue
		var o: Vector2 = Vector2(-t.y, t.x) * larg * 0.5
		# (subdivisé tous les 1 m : la bande suit les bosses)
		var n: int = maxi(1, int(ceil(p0.distance_to(p1))))
		for i in range(n):
			var a0: Vector2 = p0.lerp(p1, float(i) / n)
			var a1: Vector2 = p0.lerp(p1, float(i + 1) / n)
			var c: Array = []
			for g in [a0 - o, a1 - o, a1 + o, a0 + o]:
				c.append(Vector3(g.x, _h(g) + 0.04, g.y))
			for j in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(c[j])


func _lot(parent: Node3D, mesh: Mesh, mat: Material, xs: Array, nom: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for k in range(xs.size()):
		mm.set_instance_transform(k, xs[k][0])
		mm.set_instance_color(k, xs[k][1])
	var mi := MultiMeshInstance3D.new()
	mi.name = nom
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = PORTEE_PORTES
	parent.add_child(mi)


## Portillon de départ (deux montants, barre, cabane du starter) et arche d'arrivée (banderole) en travers de l'axe.
func _depart_arrivee(p: Dictionary) -> void:
	var a: PackedVector2Array = p["pts"]
	for fin in [false, true]:
		var q: Vector2 = a[a.size() - 1] if fin else a[0]
		var q2: Vector2 = a[a.size() - 3] if fin else a[2]
		var tg: Vector2 = (q - q2).normalized() if fin else (q2 - q).normalized()
		var nrm: Vector2 = Vector2(-tg.y, tg.x)
		var demi: float = 9.0 if fin else 1.2
		var h_arche: float = 4.2 if fin else 1.3
		var bt: Basis = Basis(Vector3.UP, atan2(-tg.x, -tg.y))
		var y0: float = minf(_h(q + nrm * demi), _h(q - nrm * demi))
		var racine := Node3D.new()
		racine.name = "Arrivee" if fin else "Depart"
		(p["racine"] as Node3D).add_child(racine)
		for sx in [-1.0, 1.0]:
			var g: Vector2 = q + nrm * demi * sx
			var mont := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.3 if fin else 0.08, h_arche + 0.5, 0.3 if fin else 0.08)
			mont.mesh = bm
			mont.material_override = RemonteeKit.mat("rouge_val") if fin else RemonteeKit.mat("acier")
			mont.position = Vector3(g.x, _h(g) + (h_arche + 0.5) * 0.5 - 0.5, g.y)
			racine.add_child(mont)
		var barre := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(demi * 2.0, 1.1 if fin else 0.05, 0.12 if fin else 0.05)
		barre.mesh = bb
		barre.material_override = RemonteeKit.mat("rouge_val") if fin else RemonteeKit.mat("acier")
		barre.transform = Transform3D(bt, Vector3(q.x, y0 + h_arche - (0.55 if fin else 0.6), q.y))
		racine.add_child(barre)
		if not fin:
			# baguette du chronométrage (« il n'y a pas la barre du chrono ») : à hauteur de tibia, articulée sur le
			# montant gauche ; le coureur la pousse des jambes en s'élançant, elle bascule vers l'aval et lance le chrono
			var piv := Node3D.new()
			piv.name = "Baguette"
			var gp: Vector2 = q - nrm * demi
			piv.transform = Transform3D(bt, Vector3(gp.x, y0 + 0.45, gp.y))
			racine.add_child(piv)
			var tige := MeshInstance3D.new()
			var tb := CylinderMesh.new()
			tb.top_radius = 0.018
			tb.bottom_radius = 0.018
			tb.height = demi * 2.0 - 0.1
			tb.radial_segments = 6
			tige.mesh = tb
			tige.material_override = RemonteeKit.mat("rouge_val")
			tige.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(demi - 0.05, 0.0, 0.0))
			piv.add_child(tige)
			var boitier := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = Vector3(0.14, 0.22, 0.14)
			boitier.mesh = bx
			boitier.material_override = RemonteeKit.mat("peinture_anthracite")
			boitier.position = Vector3(-0.06, 0.0, 0.0)
			piv.add_child(boitier)
			p["baguette"] = piv
		# banderole lisible des deux côtés
		for sens in [0.0, PI]:
			var txt := MeshInstance3D.new()
			txt.mesh = RemonteeKit.maillage_texte("ARRIVÉE" if fin else "DÉPART", 96, 0.012 if fin else 0.004, 4.0,
				HORIZONTAL_ALIGNMENT_CENTER, true)
			txt.material_override = RemonteeKit.mat("blanc_plaque")
			var dz: float = (0.07 if fin else 0.04)
			txt.transform = Transform3D(bt * Basis(Vector3.UP, sens), Vector3(q.x, y0 + h_arche - (0.55 if fin else 0.85), q.y)) \
				* Transform3D(Basis(), Vector3(0.0, 0.0, dz))
			racine.add_child(txt)
		if fin:
			_ligne_arrivee(racine, q, nrm, demi)
		else:
			_cabane_depart(racine, q, tg, nrm, bt)
	if String(p["disc"]) == "SL":
		_projecteurs(p)


## Maison de départ à cheval sur le portillon (refaite le 03/12/2026 : « c'est microscopique, fais un truc réaliste »).
## Règlement FIS : plancher au niveau de la neige, baguette à 50 cm au plus, poteaux d'élan de chaque côté du portillon,
## trois personnes au plus dans le départ, une aire d'attente derrière. Dimensions (8 × 7 m, 3 m sous la poutre) et
## décor : non sourcés, estimés. Charpente apparente, bâches, toit à deux pans, grand fronton, aire de pré-départ, barrières.
const DEP_DEMI: float = 4.0
const DEP_PROF: float = 7.0


func _cabane_depart(racine: Node3D, q: Vector2, tg: Vector2, nrm: Vector2, bt: Basis) -> void:
	var y0: float = _h(q) + 0.05
	# (repère : x = travers, y depuis le portillon, z = vers l'amont)
	var sol := func(x: float, z: float) -> float: return _h(q - tg * z + nrm * x) + 0.02 - y0
	var y_fond: float = maxf(0.0, maxf(float(sol.call(0.0, DEP_PROF)), maxf(float(sol.call(-DEP_DEMI, DEP_PROF)), float(sol.call(DEP_DEMI, DEP_PROF)))))
	var h: float = y_fond + 3.0               # dessous des poutres, de niveau
	var faite: float = h + 1.7
	var g := Node3D.new()
	g.name = "MaisonDepart"
	g.transform = Transform3D(bt, Vector3(q.x, y0, q.y))
	racine.add_child(g)
	# plancher dans la neige et tapis antidérapant, devant ; la neige de la pente derrière
	RemonteeKit.boite_en(g, Vector3(2.0 * DEP_DEMI, 0.5, 2.6), Vector3(0, -0.27, 1.3), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(2.4, 0.03, 2.4), Vector3(0, 0.0, 1.2), "caoutchouc")
	# poteaux, sablières, entraits, jambes de force
	for z in [0.15, DEP_PROF * 0.5, DEP_PROF]:
		for sx in [-1.0, 1.0]:
			var yb: float = minf(float(sol.call(sx * DEP_DEMI, z)), 0.0) - 1.0
			RemonteeKit.boite_en(g, Vector3(0.24, h - yb, 0.24), Vector3(sx * DEP_DEMI, (h + yb) * 0.5, z), "bois_meleze")
			RemonteeKit.poutre(g, Vector3(sx * DEP_DEMI, h - 1.1, z), Vector3(sx * (DEP_DEMI - 1.1), h, z), 0.14, 0.14, "bois_meleze")
			RemonteeKit.poutre(g, Vector3(sx * DEP_DEMI, h, z), Vector3(0, faite - 0.1, z), 0.16, 0.22, "bois_meleze")
		RemonteeKit.boite_en(g, Vector3(2.0 * DEP_DEMI, 0.26, 0.20), Vector3(0, h, z), "bois_meleze")
		RemonteeKit.boite_en(g, Vector3(0.18, faite - h, 0.18), Vector3(0, (h + faite) * 0.5, z), "bois_meleze")
	# flancs : planches jusqu'à mi-hauteur, bâche blanche au-dessus ; fond : deux pans et une large entrée de 3 m
	for sx in [-1.0, 1.0]:
		for k in range(4):
			var za: float = DEP_PROF * float(k) / 4.0
			var zb: float = DEP_PROF * float(k + 1) / 4.0
			var ys: float = minf(float(sol.call(sx * DEP_DEMI, za)), float(sol.call(sx * DEP_DEMI, zb))) - 0.8
			var y_pl: float = maxf(float(sol.call(sx * DEP_DEMI, za)), float(sol.call(sx * DEP_DEMI, zb))) + 1.1
			RemonteeKit.boite_en(g, Vector3(0.08, y_pl - ys, zb - za), Vector3(sx * (DEP_DEMI + 0.05), (y_pl + ys) * 0.5, (za + zb) * 0.5), "bois_meleze")
			RemonteeKit.boite_en(g, Vector3(0.03, h - y_pl, zb - za), Vector3(sx * (DEP_DEMI + 0.05), (h + y_pl) * 0.5, (za + zb) * 0.5), "blanc_plaque")
		RemonteeKit.boite_en(g, Vector3(DEP_DEMI - 1.5, h + 1.0, 0.06), Vector3(sx * (DEP_DEMI + 1.5) * 0.5, (h - 1.0) * 0.5, DEP_PROF), "blanc_plaque")
	# toit à deux pans, neige dessus
	for sx in [-1.0, 1.0]:
		var a: Vector3 = Vector3(sx * (DEP_DEMI + 0.6), h - 0.25, DEP_PROF * 0.5)
		var b: Vector3 = Vector3(0, faite + 0.12, DEP_PROF * 0.5)
		var lp: float = a.distance_to(b)
		var bp: Basis = Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x)) if sx < 0.0 else Basis(Vector3.BACK, atan2(a.y - b.y, a.x - b.x))
		RemonteeKit.boite(g, Vector3(lp, 0.08, DEP_PROF + 1.6), Transform3D(bp, (a + b) * 0.5), "rouge_val")
		RemonteeKit.boite(g, Vector3(lp - 0.35, 0.24, DEP_PROF + 1.3), Transform3D(bp, (a + b) * 0.5 + bp.y * 0.16), "neige_damee")
	# grand fronton au-dessus de l'ouverture, pignon fermé, deux mâts d'oriflammes
	# (bandeau rouge de 1,3 m au-dessus du passage ; au-dessus, bâche blanche jusqu'à l'entrait)
	RemonteeKit.boite_en(g, Vector3(2.0 * DEP_DEMI + 0.6, 1.3, 0.14), Vector3(0, 3.55, -0.05), "rouge_val")
	RemonteeKit.boite_en(g, Vector3(2.0 * DEP_DEMI + 0.6, 0.10, 0.20), Vector3(0, 2.90, -0.05), "blanc_plaque")
	if h > 4.3:
		RemonteeKit.boite_en(g, Vector3(2.0 * DEP_DEMI, h - 4.2, 0.04), Vector3(0, (h + 4.2) * 0.5, 0.0), "blanc_plaque")
	for sx in [-1.0, 1.0]:
		# joues de l'ouverture (5 m de passage)
		RemonteeKit.boite_en(g, Vector3(DEP_DEMI - 2.5, 2.9, 0.12), Vector3(sx * (DEP_DEMI + 2.5) * 0.5, 1.45, -0.02), "rouge_val")
		RemonteeKit.cylindre(g, 0.05, 0.06, 7.0, Transform3D(Basis.IDENTITY, Vector3(sx * (DEP_DEMI + 1.6), 3.0, 0.4)), "galva", 8)
		RemonteeKit.boite_en(g, Vector3(0.9, 3.4, 0.02), Vector3(sx * (DEP_DEMI + 1.6) + 0.5, 4.6, 0.4), "rouge_val" if sx < 0.0 else "blanc_plaque")
		# poteaux d'élan, garnis, à 0,9 m de l'axe
		RemonteeKit.cylindre(g, 0.06, 0.06, 1.25, Transform3D(Basis.IDENTITY, Vector3(sx * 0.95, 0.55, 0.25)), "mousse_rouge", 12)
		# barrières de l'aire de pré-départ, derrière
		for k2 in range(5):
			var zc: float = DEP_PROF + 1.0 + 2.2 * float(k2)
			var yc: float = float(sol.call(sx * 3.4, zc))
			RemonteeKit.boite_en(g, Vector3(0.05, 1.1, 0.05), Vector3(sx * 3.4, yc + 0.5, zc), "galva")
			if k2 > 0:
				RemonteeKit.barre(g, Vector3(sx * 3.4, float(sol.call(sx * 3.4, zc - 2.2)) + 1.0, zc - 2.2), Vector3(sx * 3.4, yc + 1.0, zc), 0.03, "mousse_rouge", 6)
				RemonteeKit.barre(g, Vector3(sx * 3.4, float(sol.call(sx * 3.4, zc - 2.2)) + 0.5, zc - 2.2), Vector3(sx * 3.4, yc + 0.5, zc), 0.02, "galva", 6)
	# dedans : table du starter et son boîtier, grande horloge de compte à rebours, banc, râtelier à skis, lampes
	RemonteeKit.boite_en(g, Vector3(1.3, 0.06, 0.6), Vector3(-2.4, 0.95, 0.9), "bois_meleze")
	for px in [-2.95, -1.85]:
		RemonteeKit.boite_en(g, Vector3(0.06, 0.95, 0.5), Vector3(px, 0.47, 0.9), "acier")
	RemonteeKit.boite_en(g, Vector3(0.35, 0.22, 0.28), Vector3(-2.4, 1.09, 0.9), "peinture_anthracite")
	RemonteeKit.boite_en(g, Vector3(0.95, 0.45, 0.12), Vector3(0.0, 2.55, 0.25), "peinture_anthracite")
	RemonteeKit.texte_fige(g, "00:10", 96, 0.0040, Color(1.0, 0.25, 0.15), HORIZONTAL_ALIGNMENT_CENTER, false, true).position = Vector3(0.0, 2.55, 0.33)
	RemonteeKit.boite_en(g, Vector3(0.45, 0.08, 2.4), Vector3(3.3, float(sol.call(3.3, 4.5)) + 0.5, 4.5), "bois_meleze")
	for sz in [3.5, 5.5]:
		RemonteeKit.boite_en(g, Vector3(0.40, 0.5, 0.08), Vector3(3.3, float(sol.call(3.3, sz)) + 0.22, sz), "bois_meleze")
	for yr in [0.5, 1.3]:
		RemonteeKit.barre(g, Vector3(-3.7, float(sol.call(-3.7, 4.0)) + yr, 3.4), Vector3(-3.7, float(sol.call(-3.7, 6.2)) + yr, 6.2), 0.03, "galva", 6)
	for zl in [1.2, 4.6]:
		RemonteeKit.boite_en(g, Vector3(1.5, 0.06, 0.14), Vector3(0, h - 0.2, zl), "blanc_plaque")
	# remblai sous le devant
	RemonteeKit.boite_en(g, Vector3(2.0 * DEP_DEMI + 1.0, 2.4, 2.6), Vector3(0, -1.75, 1.3), "neige_damee")
	MeshMerge.merge(g, [], "MaisonDepart")
	for e in [["VAL D'ISÈRE", 3.75, 0.0062], ["START", 3.20, 0.0046]]:
		var txt := MeshInstance3D.new()
		txt.mesh = RemonteeKit.maillage_texte(String(e[0]), 96, float(e[2]), 4.0, HORIZONTAL_ALIGNMENT_CENTER, true)
		txt.material_override = RemonteeKit.mat("blanc_plaque")
		txt.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, float(e[1]), -0.14))
		g.add_child(txt)


## Éclairage de nuit du stade de slalom de Bellevarde (demande du 03/12/2026). Réel : rapport d'homologation FIS/FFS de 2022
## (« mâts d'éclairage » à protéger le long du tracé), entraînements de nuit, bas de piste éclairé. Places des mâts, hauteur et
## puissance : non sourcées, estimées (un mât tous les 45 m, en quinconce). Allumé de la tombée de la nuit à 22 h. La neige
## est éclairée par une bande lumineuse posée sur la piste : aucune vraie lumière.
var _mat_projo: StandardMaterial3D = null
var _mat_nappe: ShaderMaterial = null
var _noeud_stade: Node3D = null
const STADE_FIN: float = 22.0


func _projecteurs(p: Dictionary) -> void:
	var a: PackedVector2Array = p["pts"]
	if a.size() < 4:
		return
	# (hors du tracé du jour : les mâts restent, course ou pas)
	if _noeud_stade != null:
		_noeud_stade.queue_free()
	_noeud_stade = Node3D.new()
	_noeud_stade.name = "StadeNocturne"
	add_child(_noeud_stade)
	_mat_projo = StandardMaterial3D.new()
	_mat_projo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_projo.albedo_color = Color(1.0, 0.97, 0.90)
	var mats := Node3D.new()
	_noeud_stade.add_child(mats)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parcouru: float = 0.0
	var prochain: float = 10.0
	var cote: float = 1.0
	var larg: float = 17.0
	for i in range(a.size() - 1):
		var tg: Vector2 = (a[i + 1] - a[i]).normalized()
		var nrm: Vector2 = Vector2(-tg.y, tg.x)
		var lg: float = a[i].distance_to(a[i + 1])
		# nappe de lumière, par carreaux d'environ 4 m de large
		for k in range(8):
			var u0: float = lerpf(-larg, larg, float(k) / 8.0)
			var u1: float = lerpf(-larg, larg, float(k + 1) / 8.0)
			var c: Array = []
			for e in [[a[i], u0], [a[i + 1], u0], [a[i + 1], u1], [a[i], u1]]:
				var g: Vector2 = (e[0] as Vector2) + nrm * float(e[1])
				c.append([Vector3(g.x, _h(g) + 0.35, g.y), Vector2(float(e[1]) / larg, 0.0)])
			for m in [0, 1, 2, 0, 2, 3]:
				st.set_uv(c[m][1])
				st.add_vertex(c[m][0])
		while prochain < parcouru + lg:
			var q: Vector2 = a[i] + tg * (prochain - parcouru) + nrm * cote * (larg + 3.0)
			var y: float = _h(q)
			RemonteeKit.cylindre(mats, 0.16, 0.10, 13.0, Transform3D(Basis.IDENTITY, Vector3(q.x, y + 6.0, q.y)), "galva", 8)
			RemonteeKit.cylindre(mats, 0.45, 0.45, 2.0, Transform3D(Basis.IDENTITY, Vector3(q.x, y + 0.9, q.y)), "mousse_rouge", 12)
			RemonteeKit.boite_en(mats, Vector3(1.6, 0.10, 1.6), Vector3(q.x, y + 12.5, q.y), "galva")
			for kk in range(3):
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.45, 0.32, 0.16)
				mi.mesh = bm
				mi.material_override = _mat_projo
				var dir: Vector3 = Vector3(-nrm.x * cote, -0.6, -nrm.y * cote).normalized()
				mi.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(q.x, y + 12.8, q.y) + Vector3(tg.x, 0, tg.y) * (float(kk) - 1.0) * 0.55)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.add_to_group("projo_stade")
				_noeud_stade.add_child(mi)
			cote = -cote
			prochain += 45.0
		parcouru += lg
	MeshMerge.merge(mats, [], "MatsStade")
	_mat_nappe = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float niveau = 0.0;
void fragment() {
	ALBEDO = vec3(0.50, 0.52, 0.55) * niveau * smoothstep(1.0, 0.55, abs(UV.x));
}
"""
	_mat_nappe.shader = sh
	var nappe := MeshInstance3D.new()
	nappe.name = "Nappe"
	nappe.mesh = st.commit()
	nappe.material_override = _mat_nappe
	nappe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_noeud_stade.add_child(nappe)
	_regler_stade()


func _regler_stade() -> void:
	if _noeud_stade == null or _mat_nappe == null:
		return
	var h: float = OccupationRemontees.heure()
	var n: float = EclairagesNuit.niveau_courant if h >= 15.0 and h < STADE_FIN else 0.0
	var nappe: Node3D = _noeud_stade.get_node_or_null("Nappe")
	if nappe != null:
		nappe.visible = n > 0.02
	_mat_nappe.set_shader_parameter("niveau", 0.32 * n)
	_mat_projo.albedo_color = Color(0.30, 0.31, 0.33).lerp(Color(1.0, 0.97, 0.90), n)


## Ligne d'arrivée peinte en travers (rouge, 40 cm), suivant la neige, d'un poteau de l'arche à l'autre.
func _ligne_arrivee(racine: Node3D, q: Vector2, nrm: Vector2, demi: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tg: Vector2 = Vector2(nrm.y, -nrm.x)
	var n: int = 16
	for k in range(n):
		var u0: float = -demi + 2.0 * demi * float(k) / float(n)
		var u1: float = -demi + 2.0 * demi * float(k + 1) / float(n)
		var pts: Array = []
		for e in [[u0, -0.2], [u1, -0.2], [u1, 0.2], [u0, 0.2]]:
			var g: Vector2 = q + nrm * float(e[0]) + tg * float(e[1])
			pts.append(Vector3(g.x, _h(g) + 0.03, g.y))
		st.set_normal(Vector3.UP)
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(pts[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = ROUGE
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	racine.add_child(mi)


static var _mat_filet: StandardMaterial3D = null

## Filet rouge : maille de 20 cm (texture à trous, découpe alpha), double face.
static func materiau_filet() -> StandardMaterial3D:
	if _mat_filet != null:
		return _mat_filet
	var n: int = 16
	var im: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var fil: bool = x < 4 or y < 4
			im.set_pixel(x, y, Color(0.86, 0.06, 0.05, 1.0 if fil else 0.0))
	im.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.9
	_mat_filet = m
	return m


## Filets rouges de part et d'autre du tracé (filets B : 1,8 m ; filets A de vitesse en super-G : 2,6 m), sur poteaux
## tous les 8 m, de 15 m sous le départ jusqu'à l'aire d'arrivée ; maillages par tronçon de 200 m (portée de vue).
func _filets(p: Dictionary) -> void:
	var a: PackedVector2Array = p["pts"]
	var l: PackedFloat32Array = p["l"]
	var L: float = l[l.size() - 1]
	var regle: Dictionary = REGLES[p["disc"]]
	var d: float = float(regle["lat"]) + float(regle["largeur"]) * 0.5 + PANNEAU.x + (7.0 if p["disc"] in ["SG", "DH"] else 5.0)
	var hf: float = 2.6 if p["disc"] in ["SG", "DH"] else 1.8
	var pas: float = 8.0
	var poteaux: Array = []
	for cote in [-1.0, 1.0]:
		var st: SurfaceTool = null
		var s: float = 15.0
		var prec: Array = []
		var n_tr: int = 0
		while s < L - 10.0:
			var q: Vector2 = _au(a, l, s)
			var tg: Vector2 = (_au(a, l, s + 2.0) - _au(a, l, s - 2.0)).normalized()
			var g: Vector2 = q + Vector2(-tg.y, tg.x) * d * cote
			var y: float = _h(g)
			poteaux.append([Transform3D(Basis.from_scale(Vector3(1.0, hf / H_PIQUET, 1.0)), Vector3(g.x, y + hf * 0.5, g.y)), Color(0.15, 0.15, 0.16)])
			if st == null:
				st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
			if not prec.is_empty():
				var g0: Vector2 = prec[0]
				var y0: float = prec[1]
				var u0: float = prec[2]
				var u1: float = u0 + g0.distance_to(g) / 0.2
				var v1: float = hf / 0.2
				var c: Array = [[Vector3(g0.x, y0, g0.y), Vector2(u0, v1)], [Vector3(g.x, y, g.y), Vector2(u1, v1)],
					[Vector3(g.x, y + hf, g.y), Vector2(u1, 0.0)], [Vector3(g0.x, y0 + hf, g0.y), Vector2(u0, 0.0)]]
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_uv(c[i][1])
					st.set_normal(Vector3(tg.x, 0.0, tg.y).cross(Vector3.UP) * cote)
					st.add_vertex(c[i][0])
				prec = [g, y, fmod(u1, 64.0)]
				n_tr += 1
			else:
				prec = [g, y, 0.0]
			if n_tr >= 25:
				_filet_troncon(p["racine"], st)
				st = null
				n_tr = 0
				prec = [g, y, 0.0]
			s += pas
		if st != null and n_tr > 0:
			_filet_troncon(p["racine"], st)
	var poteau := CylinderMesh.new()
	poteau.top_radius = 0.025
	poteau.bottom_radius = 0.025
	poteau.height = H_PIQUET
	poteau.radial_segments = 5
	poteau.rings = 1
	_lot(p["racine"], poteau, _materiau(), poteaux, "PoteauxFilets")


func _filet_troncon(parent: Node3D, st: SurfaceTool) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Filet"
	mi.mesh = st.commit()
	mi.material_override = materiau_filet()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = PORTEE_PORTES
	parent.add_child(mi)


func _dire(cle: String, args: Array = [], args_en: Array = [], suite: Array = ["", ""]) -> void:
	var paire: Array = PiquesSkieurs.pique(cle)
	if paire.is_empty() or (args.is_empty() and String(suite[0]) == "" and not PNQuips.peut()):
		return
	if args_en.is_empty():
		args_en = args
	annonce.emit((String(paire[0]) % args if not args.is_empty() else String(paire[0])) + String(suite[0]),
		(String(paire[1]) % args_en if not args_en.is_empty() else String(paire[1])) + String(suite[1]))


static func chrono(t: float) -> String:
	return "%d'%05.2f" % [int(t / 60.0), fmod(t, 60.0)]


## Indice du point de l'axe le plus proche de g, cherché autour de i0 (± n points).
static func _proche(a: PackedVector2Array, g: Vector2, i0: int, n: int) -> int:
	var best: int = i0
	var d_best: float = INF
	for i in range(maxi(i0 - n, 0), mini(i0 + n + 1, a.size())):
		var d: float = a[i].distance_squared_to(g)
		if d < d_best:
			d_best = d
			best = i
	return best


## Manche du joueur : armée dans la cabane de départ, lancée quand il franchit le portillon ; chaque porte franchie
## est contrôlée (entre les deux piquets, à 40 cm près) ; abandon s'il sort du tracé, remonte ou reste planté ;
## chrono à l'arrivée, comparé au temps des coureurs (retour d'essai PC/PWA du 01/12/2026 : « tu rajoutes des
## piques si je prends le départ par la cabane et que je loupe des portes ou que je fais n'importe quoi »).
func _suivre_joueur(delta: float) -> void:
	if not position_joueur.is_valid():
		return
	var pv: Variant = position_joueur.call()
	if pv == null:
		_run.clear()
		return
	var P: Vector3 = pv
	var g: Vector2 = Vector2(P.x, P.z)
	if _run.is_empty():
		for j in range(parcours.size()):
			var pa: Dictionary = parcours[j]
			if not (pa["racine"] as Node3D).visible:
				continue
			var a0: Vector2 = (pa["pts"] as PackedVector2Array)[0]
			if g.distance_to(a0) < 3.0 and absf(P.y - _h(a0)) < 3.0:
				_run = {"j": j, "t": -1.0, "porte": 0, "ratees": 0, "i": 0, "immobile": 0.0, "prec": g}
				return
		return
	var pa2: Dictionary = parcours[int(_run["j"])]
	var a: PackedVector2Array = pa2["pts"]
	var l: PackedFloat32Array = pa2["l"]
	var i: int = _proche(a, g, int(_run["i"]), 25)
	var s: float = l[i]
	var disc: Array = NOMS_DISC[pa2["disc"]]
	if float(_run["t"]) < 0.0:
		# dans la cabane : lancé au portillon (3 m plus bas) ; parti ailleurs : désarmé
		if g.distance_to(a[0]) > 12.0 and s < 3.0:
			_run.clear()
		elif s >= 3.0:
			_run["t"] = 0.0
			pa2["t_ouvre"] = 1.5
			_dire("course_depart", [disc[0]], [disc[1]])
		_run["i"] = i
		return
	_run["t"] = float(_run["t"]) + delta
	# (sortie du tracé, remontée, arrêt prolongé : abandon)
	var ecart: float = g.distance_to(a[i])
	_run["immobile"] = float(_run["immobile"]) + delta if g.distance_to(_run["prec"]) < 0.3 * delta + 0.002 else 0.0
	_run["prec"] = g
	if ecart > 45.0 or s < float(l[int(_run["i"])]) - 25.0 or float(_run["immobile"]) > 15.0:
		_dire("course_abandon")
		_run.clear()
		return
	_run["i"] = maxi(i, int(_run["i"]) - 3)
	var portes: Array = pa2["portes"]
	var w: float = float(REGLES[pa2["disc"]]["largeur"])
	while int(_run["porte"]) < portes.size() and s >= float(portes[int(_run["porte"])][0]):
		var e: Array = portes[int(_run["porte"])]
		var tg: Vector2 = e[3]
		var lat: float = (g - (e[2] as Vector2)).dot(Vector2(-tg.y, tg.x))
		if absf(lat - float(e[1])) > w * 0.5 + 0.4:
			_run["ratees"] = int(_run["ratees"]) + 1
			# (une pique à la première porte manquée, puis au plus une toutes les 12 s)
			if int(_run["ratees"]) == 1 or float(_run["t"]) - float(_run.get("t_pique", -99.0)) > 12.0:
				_run["t_pique"] = float(_run["t"])
				_dire("course_porte", [int(_run["porte"]) + 1])
		_run["porte"] = int(_run["porte"]) + 1
	if s >= l[l.size() - 1] - 3.0:
		var t: float = float(_run["t"])
		var ref: float = l[l.size() - 1] / float(REGLES[pa2["disc"]]["v"])
		var best: Array = pa2.get("meilleur", [])
		var suite: Array = ["", ""]
		if not best.is_empty():
			ref = float(best[3])
			suite = [" Meilleur temps réel (%s, 1re manche) : %s, %s." % [String(pa2["edition"]), String(best[1]), chrono(float(best[3]))],
				" Real best (%s, 1st run): %s, %s." % [String(pa2["edition"]), String(best[1]), chrono(float(best[3]))]]
		if int(_run["ratees"]) > 0:
			_dire("course_dsq", [chrono(t), int(_run["ratees"])], [], suite)
		elif t > ref * 2.5:
			_dire("course_lent", [chrono(t), t - ref], [], suite)
		else:
			_dire("course_arrivee", [chrono(t), t - ref], [], suite)
		_run.clear()
