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
	for c in COURSES:
		# (altitudes de départ et d'arrivée de l'édition du jour : elles changent d'une année à l'autre)
		var zz: Vector2 = _altitudes(c, _edition(String(c["disc"]), j))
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


## Édition réelle du jour (CoursesFis) : une par période de deux jours, à tour de rôle ; [] sans données.
static func _edition(disc: String, j: int) -> Array:
	var eds: Array = CoursesFis.COURSES.get(disc, [])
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
		var ed: Array = _edition(String(p["disc"]), j)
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
		skieurs.pistes_fermees = f


func _process(delta: float) -> void:
	_suivre_joueur(delta)
	_baguettes(delta)
	_t_jour -= delta
	if _t_jour <= 0.0:
		_t_jour = 10.0
		_maj_jour()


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
		if best < 0:
			break
		out.append_array(segs[best])
		segs.remove_at(best)
	# coupe aux altitudes officielles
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
	var brut: PackedVector2Array = _chaine(c["pistes"], zz.x, zz.y)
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
			piv.transform = Transform3D(bt, Vector3(gp.x, y0 + 0.55, gp.y))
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


## Cabane de départ à cheval sur le portillon : plancher plat, fond et flancs en bois, toit à un pan, ouverte vers
## l'aval ; le coureur s'élance entre les deux montants du portillon, à son bord aval.
func _cabane_depart(racine: Node3D, q: Vector2, tg: Vector2, nrm: Vector2, bt: Basis) -> void:
	var y0: float = _h(q) + 0.05
	var c: Vector2 = q - tg * 1.6
	var yc: float = maxf(y0, _h(c))
	var bois: Material = RemonteeKit.mat("bois_meleze")
	var parts: Array = [
		# [taille, centre local (x travers, y, z amont+), matériau]
		[Vector3(3.2, 0.2, 3.2), Vector3(0.0, -0.1, 1.6), bois],                      # plancher
		# fond ouvert d'une porte de 1,2 m (« le fond de la cabane de départ est fermé » : on y entre par l'amont)
		[Vector3(1.0, 2.6, 0.12), Vector3(-1.1, 1.3, 3.2), bois],                      # fond, de part et d'autre
		[Vector3(1.0, 2.6, 0.12), Vector3(1.1, 1.3, 3.2), bois],
		[Vector3(1.2, 0.5, 0.12), Vector3(0.0, 2.35, 3.2), bois],                      # linteau
		[Vector3(0.12, 2.6, 3.2), Vector3(-1.6, 1.3, 1.6), bois],                      # flancs
		[Vector3(0.12, 2.6, 3.2), Vector3(1.6, 1.3, 1.6), bois],
		[Vector3(3.6, 0.12, 3.8), Vector3(0.0, 2.75, 1.5), RemonteeKit.mat("rouge_val")],   # toit
		[Vector3(3.2, 0.5, 0.06), Vector3(0.0, 2.35, 0.02), RemonteeKit.mat("rouge_val")],  # fronton (banderole)
	]
	var base: Transform3D = Transform3D(bt, Vector3(q.x, y0, q.y))
	# (repère : x = travers, z = vers l'amont ; bt tourne −Z vers l'aval)
	for e in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = e[0]
		mi.mesh = bm
		mi.material_override = e[2]
		var loc: Vector3 = e[1]
		if (e[0] as Vector3).y < 0.3 and loc.y > 2.0:
			# toit : pente vers l'aval
			mi.transform = base * Transform3D(Basis(Vector3.RIGHT, -0.12), loc)
		else:
			mi.transform = base * Transform3D(Basis(), loc)
		racine.add_child(mi)
	# remblai sous le plancher (la pente passe sous la cabane)
	var socle := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(3.2, maxf(yc - y0, 0.0) + 2.0, 3.2)
	socle.mesh = sb
	socle.material_override = RemonteeKit.mat("neige_damee")
	socle.transform = base * Transform3D(Basis(), Vector3(0.0, -0.2 - sb.size.y * 0.5, 1.6))
	racine.add_child(socle)
	for sens in [0.0, PI]:
		var txt := MeshInstance3D.new()
		txt.mesh = RemonteeKit.maillage_texte("START", 96, 0.0035, 4.0, HORIZONTAL_ALIGNMENT_CENTER, true)
		txt.material_override = RemonteeKit.mat("blanc_plaque")
		txt.transform = base * Transform3D(Basis(Vector3.UP, PI - sens), Vector3(0.0, 2.33, -0.02 if sens == 0.0 else 0.06))
		racine.add_child(txt)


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
