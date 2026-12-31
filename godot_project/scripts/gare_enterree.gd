extends Node3D
## Gare à demi enterrée sous une terrasse, avec son garage de véhicules au même niveau, derrière le demi-tour (table
## GARAGES, forme « salle »). Première écrite d'après la gare amont de la télécabine de Tovière (reportage 5537 de
## remontees-mecaniques.net, photo aérienne et altimétrie IGN) : hall ouvert vers la ligne, long mur vitré côté piste, local
## de conduite blanc à filets bleus, porte de garage à quatre vantaux à hublot, escaliers mécaniques et ascenseur jusqu'à
## l'édicule vitré posé sur la terrasse. Le plan du garage n'est décrit nulle part : six voies en épingles sous la partie de
## terrasse relevée à l'IGN — ESTIMÉ, comme toutes les épaisseurs.
## Repère du plan : x en travers (véhicules arrivant à droite), d mètres derrière le bout du câble, y au-dessus du sol du hall.

const Calcul = preload("res://scripts/rangement_calcul.gd")
const EP: float = 0.30
const X_ENTREE: float = -0.42             # rail d'entrée au passage de la porte (la sortie est à −voie / 2)
const D_AIG: float = 24.0                 # aiguillages d'entrée et de sortie, au droit de la poulie
const R_COIN: float = 2.6
const PAS_VOIE: float = 3.2               # entre deux rangées ; demi-tours de 1,6 m
const PORTE_PISTE: float = 27.0           # milieu de la porte du vitrage, vers la piste
const RETRAIT: float = 2.0                # dernière rangée → mur du fond
const DEMI_FENTE: float = 1.32            # passage des véhicules à travers le quai
const PENTE_ESC: float = 0.57735          # 30°
const V_ESC: float = 0.5                  # m/s
const LOIN: float = 1500.0
const PRES: float = 260.0

var lg: LigneRemontee = null
var aval: bool = false
var f: Dictionary = {}
var calcul: RefCounted = null             # RangementCalcul, donné par rangement_ligne.gd
var _corps: StaticBody3D = StaticBody3D.new()
var _dehors: Node3D = Node3D.new()
var _dedans: Node3D = Node3D.new()
var _vantaux: Array = []                  # [charnière, vantail du bout, sens]
var _battants: Array = []                 # portes battantes devant les voies
var _trappes: Array = []                  # [nœud, sens, forme de collision]
var _ouvert: float = 0.0
var _ferme: float = 0.0
var _marches: MultiMesh = null
var _esc: Array = []                      # [x, sens]
var _phase: float = 0.0
var _lampes: Array = []


## Fiche de la gare enterrée d'un bout de la ligne, ou vide.
static func fiche(l: LigneRemontee, en_bas: bool) -> Dictionary:
	var d: Dictionary = (DonneesStation.table("GARAGES") as Dictionary).get(String(l.name), {}).get("aval" if en_bas else "amont", {})
	return d if String(d.get("forme", "")) == "salle" else {}


## Repère du plan → repère de la ligne.
static func repere(l: LigneRemontee, en_bas: bool) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI if en_bas else 0.0), Vector3(0.0, l.terrain(0.0 if en_bas else l.longueur_h()), 0.0 if en_bas else -l.longueur_h()))


## Place du local de conduite (repère de la ligne) : au fond à droite, derrière le contour.
static func local(l: LigneRemontee, en_bas: bool) -> Vector3:
	var s: Array = fiche(l, en_bas)["salle"]
	return repere(l, en_bas) * Vector3(float(s[2]) - 1.9, 0.0, -(float(s[3]) - 3.0))


## Chemin d'un voyageur descendu, du quai à la piste par la porte du vitrage (points du monde, au sol du hall).
static func sortie(l: LigneRemontee, en_bas: bool, rang: int) -> PackedVector3Array:
	var s: Array = fiche(l, en_bas)["salle"]
	var t: Transform3D = l.global_transform * repere(l, en_bas)
	var e: float = 0.45 * float(rang % 3 - 1)
	var x: float = s[2]
	return PackedVector3Array([t * Vector3(x - 2.0 + e * 0.5, 0.0, -24.0), t * Vector3(x - 1.2, 0.0, -(PORTE_PISTE + e)), t * Vector3(x + 1.5, 0.0, -(PORTE_PISTE + e)),
		t * Vector3(x + 2.8 + e, 0.0, -(PORTE_PISTE - 2.0)), t * Vector3(x + 2.8 + e, 0.0, -(PORTE_PISTE - 6.0 + 2.0 * e))])


static func construire(l: LigneRemontee, en_bas: bool) -> void:
	var n: Node3D = load("res://scripts/gare_enterree.gd").new()
	n.name = "GareEnterree%s" % ("Aval" if en_bas else "Amont")
	n.lg = l
	n.aval = en_bas
	n.f = fiche(l, en_bas)
	n.transform = repere(l, en_bas)
	n._batir()
	l._enfant(n)


# --- rail du garage --------------------------------------------------------------------------------------
## Rail continu de l'aiguillage d'entrée à celui de sortie (points du plan : x, d), abscisses où attendent le dernier et le premier.
static func trace(fi: Dictionary, voie: float) -> Dictionary:
	var ga: Array = fi["garage"]
	var s: Array = fi["salle"]
	var o: PackedVector2Array = PackedVector2Array()
	var d1: float = s[3]
	for k in 19:
		var t: float = k / 18.0
		o.append(Vector2(lerpf(voie * 0.5, X_ENTREE, smoothstep(0.0, 1.0, t)), lerpf(D_AIG, d1, t)))
	var n: int = int(fi.get("rangees", 6))
	var haut: float = float(ga[3]) - RETRAIT
	_coin(o, Vector2(X_ENTREE - R_COIN, haut - R_COIN), R_COIN, 0.0, PI * 0.5)
	var gauche: float = float(ga[0]) + 4.0             # (un piéton passe entre les demi-tours et le mur, et devant la première voie)
	var droite: float = -voie * 0.5 - 4.2
	for k in n:
		var d: float = haut - PAS_VOIE * k
		if k == n - 1:
			break
		if k % 2 == 0:
			_coin(o, Vector2(gauche, d - PAS_VOIE * 0.5), PAS_VOIE * 0.5, PI * 0.5, PI * 1.5)
		else:
			_coin(o, Vector2(droite, d - PAS_VOIE * 0.5), PAS_VOIE * 0.5, PI * 0.5, -PI * 0.5)
	var bas: float = haut - PAS_VOIE * (n - 1)
	_coin(o, Vector2(-voie * 0.5 - R_COIN, bas - R_COIN), R_COIN, PI * 0.5, 0.0)
	o.append(Vector2(-voie * 0.5, d1))
	o.append(Vector2(-voie * 0.5, D_AIG))
	# (points serrés : la courbe passe d'un point à l'autre en ligne droite)
	var fin: PackedVector2Array = PackedVector2Array([o[0]])
	for k in range(1, o.size()):
		var l: float = o[k - 1].distance_to(o[k])
		if l < 0.02:
			continue
		var m: int = maxi(1, ceili(l / 1.5))
		for j in range(1, m + 1):
			fin.append(o[k - 1].lerp(o[k], float(j) / m))
	var debut: float = 0.0
	var fin_s: float = 0.0
	var lon: float = 0.0
	for k in range(1, fin.size()):
		lon += fin[k - 1].distance_to(fin[k])
		if debut == 0.0 and fin[k].y > d1 + 1.8:
			debut = lon
		if fin[k].x < -voie * 0.5 - R_COIN and fin[k].y < bas + 0.1:
			fin_s = lon
	return {"plan": fin, "debut": debut, "fin": fin_s}


static func _coin(o: PackedVector2Array, c: Vector2, r: float, a0: float, a1: float) -> void:
	var n: int = maxi(3, ceili(absf(a1 - a0) * r / 0.35))
	for k in n + 1:
		var a: float = lerpf(a0, a1, float(k) / n)
		o.append(c + Vector2(cos(a), sin(a)) * r)


## Le même pour GarageRail (repère de la ligne, à la hauteur du rail de la gare).
static func chemin(l: LigneRemontee, en_bas: bool) -> Dictionary:
	var ch: Dictionary = trace(fiche(l, en_bas), l.voie)
	var y: float = (l.point(l.s_gare(en_bas, D_AIG))[0] as Vector3).y
	var t: Transform3D = repere(l, en_bas)
	var pts: PackedVector3Array = PackedVector3Array()
	for p in ch["plan"]:
		var q: Vector3 = t * Vector3(p.x, 0.0, -p.y)
		pts.append(Vector3(q.x, y, q.z))
	# (guet : à 5,5 m de l'aiguillage, hors du gabarit des véhicules qui tournent au contour)
	var lon: float = 0.0
	for k in range(1, pts.size()):
		lon += pts[k - 1].distance_to(pts[k])
	return {"pts": pts, "debut": ch["debut"], "fin": ch["fin"], "guet": lon - 5.5}


## Bandes que les véhicules traversent dans le quai : quadrilatères du plan (repère de la ligne en x, z).
static func fentes(l: LigneRemontee, en_bas: bool) -> Array:
	var r: Array = []
	var t: Transform3D = repere(l, en_bas)
	var plan: PackedVector2Array = trace(fiche(l, en_bas), l.voie)["plan"]
	var s: float = float(fiche(l, en_bas)["salle"][3])
	for sens in [1, -1]:
		var pts: PackedVector2Array = plan.duplicate()
		if sens < 0:
			pts.reverse()
		var k: int = 1
		while k < pts.size() and pts[k].y <= s + 0.01:
			var q: PackedVector2Array = PackedVector2Array()
			for e in [[k - 1, -1.0], [k, -1.0], [k, 1.0], [k - 1, 1.0]]:
				var i: int = e[0]
				var h: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
				var p: Vector2 = pts[i] + Vector2(-h.y, h.x) * float(e[1]) * DEMI_FENTE
				var w: Vector3 = t * Vector3(p.x, 0.0, -p.y)
				q.append(Vector2(w.x, w.z))
			r.append(q)
			k += 1
	return r


## Retire d'une liste de triangles ce qui est au-dessus de ces bandes, plus haut que y. faces : trois points par triangle ;
## suivre : tableaux parallèles (normales, uv) interpolés de même ; ote : reçoit de même ce qui est retiré.
static func retrancher(faces: Array, bandes: Array, y: float, suivre: Array = [], ote: Array = []) -> void:
	for q in bandes:
		var c: PackedVector2Array = q
		var bb: Rect2 = Rect2(c[0], Vector2.ZERO)
		var aire: float = 0.0
		for k in 4:
			bb = bb.expand(c[k])
			aire += c[k].cross(c[(k + 1) % 4])
		var sortie: Array = []
		var so: Array = suivre.map(func(_a: Variant) -> Array: return [])
		for i in range(0, faces.size(), 3):
			var tri: Array = [[faces[i]], [faces[i + 1]], [faces[i + 2]]]
			for a in suivre:
				for k in 3:
					tri[k].append(a[i + k])
			var bt: Rect2 = Rect2(Vector2(tri[0][0].x, tri[0][0].z), Vector2.ZERO).expand(Vector2(tri[1][0].x, tri[1][0].z)).expand(Vector2(tri[2][0].x, tri[2][0].z))
			var hors: Array = []
			if maxf(tri[0][0].y, maxf(tri[1][0].y, tri[2][0].y)) <= y or not bt.intersects(bb):
				hors.append(tri)
			else:
				var reste: Array = tri
				for k in 4:
					var a2: Vector2 = c[k]
					var nn: Vector2 = c[(k + 1) % 4] - a2
					nn = Vector2(-nn.y, nn.x) * signf(aire)       # vers l'intérieur
					var g: Array = _couper(reste, a2, nn)
					if (g[1] as Array).size() >= 3:
						hors.append(g[1])
					reste = g[0]
					if reste.size() < 3:
						break
				if not ote.is_empty() and reste.size() >= 3:
					for k in range(1, reste.size() - 1):
						for v in [reste[0], reste[k], reste[k + 1]]:
							for a5 in ote.size():
								(ote[a5] as Array).append(v[a5])
			for po in hors:
				for k in range(1, po.size() - 1):
					for v in [po[0], po[k], po[k + 1]]:
						sortie.append(v[0])
						for a3 in so.size():
							so[a3].append(v[a3 + 1])
		faces.assign(sortie)
		for a4 in so.size():
			(suivre[a4] as Array).assign(so[a4])


## Polygone coupé par une droite : [dedans, dehors].
static func _couper(p: Array, a: Vector2, n: Vector2) -> Array:
	var de: Array = []
	var ho: Array = []
	for k in p.size():
		var u: Array = p[k]
		var v: Array = p[(k + 1) % p.size()]
		var du: float = (Vector2(u[0].x, u[0].z) - a).dot(n)
		var dv: float = (Vector2(v[0].x, v[0].z) - a).dot(n)
		if du >= 0.0:
			de.append(u)
		if du <= 0.0:
			ho.append(u)
		if du * dv < 0.0:
			var t: float = du / (du - dv)
			var m: Array = []
			for j in u.size():
				m.append(u[j].lerp(v[j], t))
			de.append(m)
			ho.append(m)
	return [de, ho]


# --- bâtiment --------------------------------------------------------------------------------------------
## Boîte du plan entre x0 et x1, y0 et y1, d0 et d1.
func _b(n: Node3D, m: String, x0: float, x1: float, y0: float, y1: float, d0: float, d1: float, solide: bool = true) -> void:
	if x1 - x0 < 0.005 or y1 - y0 < 0.005 or d1 - d0 < 0.005:
		return
	var t: Vector3 = Vector3(x1 - x0, y1 - y0, d1 - d0)
	var c: Vector3 = Vector3(x0 + x1, y0 + y1, -d0 - d1) * 0.5
	RemonteeKit.boite_en(n, t, c, m)
	if solide:
		_solide(t, Transform3D(Basis.IDENTITY, c))


func _solide(t: Vector3, x: Transform3D, corps: Node = null) -> CollisionShape3D:
	var fo: BoxShape3D = BoxShape3D.new()
	fo.size = t
	var s: CollisionShape3D = CollisionShape3D.new()
	s.shape = fo
	s.transform = x
	(_corps if corps == null else corps).add_child(s)
	return s


func _batir() -> void:
	_corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	_corps.collision_mask = 0
	add_child(_corps)
	add_child(_dehors)
	add_child(_dedans)
	var s: Array = f["salle"]
	var h: float = f["toit"]
	_hall(s, h)
	_vitrage(s, h)
	_devant(s, h)
	_soutenement(s, h)
	_fond(s, h)
	_local(s)
	_murs_du_garage(f["garage"])
	_escaliers(s, h)
	_edicule(s, h)
	_quai_ouvrant()
	MeshMerge.merge(_dehors, [], "GareEnterree")
	MeshMerge.merge(_dedans, [], "GareEnterreeDedans")
	for e in [[_dehors, LOIN], [_dedans, PRES]]:
		for m in (e[0] as Node3D).find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).visibility_range_end = e[1]


func _ready() -> void:
	if lg.relief_trous != null and is_instance_valid(lg.relief_trous):
		var s: Array = f["salle"]
		var g: Array = f["garage"]
		var h: float = f["toit"]
		lg.relief_trous.percer_volume("%s_%s_salle" % [lg.name, name], [_volume(s[0] - EP + 0.02, s[2] + EP - 0.02, -1.4, h + 3.0, s[1] - 0.25, s[3] + 0.1),
			_volume(g[0] - EP + 0.02, g[2] + EP - 0.02, -1.4, _plafond() + 0.2, s[3], g[3] + EP - 0.02)], true)


func _volume(x0: float, x1: float, y0: float, y1: float, d0: float, d1: float) -> Transform3D:
	return global_transform * Transform3D(Basis.from_scale(Vector3(x1 - x0, y1 - y0, d1 - d0) * 0.5), Vector3(x0 + x1, y0 + y1, -d0 - d1) * 0.5)


func _exit_tree() -> void:
	if is_instance_valid(lg) and lg.relief_trous != null and is_instance_valid(lg.relief_trous):
		lg.relief_trous.reboucher_volume("%s_%s_salle" % [lg.name, name])


func _rail_y() -> float:
	return lg.H_CABLE_GARE


func _plafond() -> float:
	return _rail_y() + 1.35


## Trémie des escaliers dans la terrasse : [x0, x1, d0, d1].
func _tremie() -> Array:
	var s: Array = f["salle"]
	var d_haut: float = float(s[3]) - 10.0 - float(f["toit"]) / PENTE_ESC
	return [float(s[0]) + 2.75, float(s[0]) + 6.0, d_haut - 0.2, d_haut + 4.6]


func _hall(s: Array, h: float) -> void:
	# tout le sol est du même caoutchouc alvéolé que le quai (photos) : le plan incliné s'y fond, mur du fond de vallée (côté terre) en béton, plafond de béton sombre à poutres d'acier
	_solide(Vector3(s[2] - s[0], 0.35, s[3] - s[1]), Transform3D(Basis.IDENTITY, Vector3(s[0] + s[2], -0.35, -s[1] - s[3]) * 0.5))
	_caoutchouc(_dedans, Vector3(s[2] - s[0], 0.35, s[3] - s[1]), Vector3(s[0] + s[2], -0.35, -s[1] - s[3]) * 0.5)
	_b(_dehors, "beton", s[0] - EP, s[2] + EP, -4.5, -0.35, s[1], s[3], false)
	_b(_dehors, "beton", s[0] - EP, s[0], -4.5, h - 0.6, s[1] + 0.3, s[3] + EP)
	_b(_dedans, "blanc_plaque", s[0], s[0] + 0.05, 0.0, 4.2, s[1] + 0.4, s[3], false)
	_b(_dedans, "bleu_moteur", s[0] + 0.05, s[0] + 0.07, 2.65, 2.80, s[1] + 0.4, s[3], false)
	_b(_dedans, "plaque_bleue", s[0] + 0.05, s[0] + 0.07, 2.50, 2.58, s[1] + 0.4, s[3], false)
	var t: Array = _tremie()
	for r in [[s[0] - EP, s[2] + EP, s[1], t[2]], [s[0] - EP, s[2] + EP, t[3], s[3] + EP], [s[0] - EP, t[0], t[2], t[3]], [t[1], s[2] + EP, t[2], t[3]]]:
		_b(_dedans, "beton_use", r[0], r[1], h - 0.6, h - 0.35, r[2], r[3], false)
		_b(_dehors, "beton", r[0], r[1], h - 0.36, h - 0.10, r[2], r[3], false)
		_b(_dehors, "neige_damee", r[0] + (0.25 if r[0] < s[0] else 0.0), r[1] - (0.25 if r[1] > s[2] else 0.0), h - 0.10, h, r[2] + (0.25 if r[2] == s[1] else 0.0), r[3], false)
		_solide(Vector3(r[1] - r[0], 0.6, r[3] - r[2]), Transform3D(Basis.IDENTITY, Vector3(r[0] + r[1], 2.0 * h - 0.6, -r[2] - r[3]) * 0.5))
	var d: float = float(s[1]) + 2.5
	while d < float(s[3]):
		if d < t[2] - 0.2 or d > t[3] + 0.2:
			_b(_dedans, "acier_noir", s[0], s[2], h - 0.98, h - 0.6, d - 0.12, d + 0.12, false)
		d += 4.6
	# poteaux ronds le long du mur côté terre, et garde-corps de la terrasse au-dessus de la façade et du vitrage
	for e in [[Vector3(s[0] - 0.1, h, -float(s[1]) - 0.15), Vector3(s[2] + 0.1, h, -float(s[1]) - 0.15)], [Vector3(s[2] + 0.1, h, -float(s[1]) - 0.15), Vector3(s[2] + 0.1, h, -float(s[3]))]]:
		_garde_corps(_dehors, e[0], e[1])
	for z in [4.0, 13.0, 22.0, 31.0]:
		for x in [s[0] + 5.5, s[2] - 0.9]:
			GareGarage.neon(_dedans, Vector3(x, h - 1.05, -z))


static func _caoutchouc(n: Node3D, t: Vector3, c: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = RemonteeKit.maillage_boite(t, LigneRemontee.GareTcdModerne.mat_quai())
	mi.position = c
	n.add_child(mi)


## Mur de soutènement de la terrasse côté terre (photo de la façade) : le long de la façade puis en retour, dalle enneigée
## jusqu'au terrain, garde-corps. mur : [x du bout, d du mur, d où finit le retour] — longueurs ESTIMÉES.
func _soutenement(s: Array, h: float) -> void:
	if not f.has("mur"):
		return
	var m: Array = f["mur"]
	var x1: float = float(s[0]) - EP
	_b(_dehors, "beton", m[0], x1, -9.0, h - 0.10, m[1], float(m[1]) + EP)
	_b(_dehors, "beton", m[0], float(m[0]) + EP, -9.0, h - 0.10, float(m[1]) + EP, m[2])
	_b(_dehors, "neige_damee", float(m[0]) + EP, x1, h - 0.40, h, float(m[1]) + EP, float(m[1]) + 4.2)
	_b(_dehors, "neige_damee", float(m[0]) + EP, float(m[0]) + 2.5, h - 0.40, h, float(m[1]) + 4.2, m[2])
	var x: float = float(m[0]) + 3.0
	while x < x1 - 1.0:
		_b(_dehors, "beton", x - 0.2, x + 0.2, -9.0, h - 0.5, float(m[1]) - 0.35, m[1], false)
		x += 4.6
	_garde_corps(_dehors, Vector3(float(m[0]) + 0.15, h, -float(m[1]) - 0.15), Vector3(x1 + 0.15, h, -float(m[1]) - 0.15))
	_garde_corps(_dehors, Vector3(float(m[0]) + 0.15, h, -float(m[1]) - 0.15), Vector3(float(m[0]) + 0.15, h, -float(m[2])))
	_garde_corps(_dehors, Vector3(x1 + 0.15, h, -float(s[1]) - 0.15), Vector3(x1 + 0.15, h, -float(m[1]) - 0.15))


func _garde_corps(n: Node3D, a: Vector3, b: Vector3) -> void:
	var l: float = a.distance_to(b)
	var k: int = maxi(1, roundi(l / 1.8))
	for i in k + 1:
		RemonteeKit.boite_en(n, Vector3(0.05, 1.10, 0.05), a.lerp(b, float(i) / k) + Vector3(0, 0.55, 0), "galva_pylone")
	for y in [0.12, 0.45, 0.78, 1.10]:
		RemonteeKit.poutre(n, a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.035, 0.035, "galva_pylone")
	var m: Vector3 = (a + b) * 0.5
	_solide(Vector3(0.1, 1.15, l), Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)), m + Vector3(0, 0.57, 0)))


## Mur vitré côté piste (croquis du reportage : trame d'acier sur toute la longueur), une porte vers la piste.
func _vitrage(s: Array, h: float) -> void:
	var x: float = s[2]
	var porte: Vector2 = Vector2(25.6, 28.4)
	for r in [[s[1], porte.x], [porte.y, s[3] + EP]]:
		_b(_dehors, "beton", x, x + EP, -4.5, 0.9, r[0], r[1])
		_solide(Vector3(0.14, h - 0.9, r[1] - r[0]), Transform3D(Basis.IDENTITY, Vector3(x + 0.15, (h + 0.9) * 0.5, -(r[0] + r[1]) * 0.5)))
	_b(_dehors, "beton", x, x + EP, -4.5, 0.0, porte.x, porte.y)
	_solide(Vector3(0.14, h - 2.6, porte.y - porte.x), Transform3D(Basis.IDENTITY, Vector3(x + 0.15, (h + 2.6) * 0.5, -(porte.x + porte.y) * 0.5)))
	_b(_dehors, "peinture_anthracite", x - 0.02, x + 0.34, h - 1.0, h - 0.10, s[1], s[3] + EP, false)
	for y in [2.6, 4.9]:
		_b(_dehors, "peinture_anthracite", x + 0.06, x + 0.24, y, y + 0.14, s[1], s[3] + EP, false)
	var d: float = s[1] + 0.2
	while d <= float(s[3]) + 0.2:
		if d < porte.x or d > porte.y:
			_b(_dehors, "peinture_anthracite", x + 0.02, x + 0.28, 0.9, h - 1.0, d - 0.08, d + 0.08, false)
		d += 2.45
	for e in [porte.x, porte.y]:
		_b(_dehors, "peinture_anthracite", x, x + EP, 0.0, 2.6, e - 0.08, e + 0.08, false)
	_b(_dehors, "vitre_teintee", x + 0.13, x + 0.16, 0.9, h - 1.0, s[1], porte.x, false)
	_b(_dehors, "vitre_teintee", x + 0.13, x + 0.16, 0.9, h - 1.0, porte.y, s[3], false)
	_b(_dehors, "vitre_teintee", x + 0.13, x + 0.16, 2.6, h - 1.0, porte.x, porte.y, false)


## Façade vers la ligne : béton et acier sombre, ouverture au passage des véhicules, deux grandes portes battantes.
func _devant(s: Array, h: float) -> void:
	var o: float = lg.voie * 0.5 + 2.15
	var d0: float = s[1]
	_b(_dehors, "beton", s[0] - EP, -o, -4.5, h - 0.36, d0, d0 + EP)
	_b(_dehors, "beton", o, s[2] + EP, -4.5, h - 0.36, d0, d0 + EP)
	_b(_dehors, "acier_noir", -o, o, h - 1.25, h - 0.36, d0, d0 + EP)
	_b(_dehors, "peinture_anthracite", s[0] - EP - 0.04, s[2] + EP + 0.04, h - 0.75, h - 0.05, d0 - 0.06, d0, false)
	_b(_dehors, "beton", -o, o, -4.5, -1.15, d0, d0 + EP)
	# barrière invisible au bord du sol, là où sortent les cabines (portes battantes ouvertes) : le joueur tombait en contrebas
	# (bench_garde_fous) ; les cabines n'en tiennent pas compte
	_solide(Vector3(2.0 * o, 2.7, 0.12), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.35, -d0 - 0.12)))
	# bandeau vitré sombre de part et d'autre de l'ouverture, nervures de béton côté terre (photo de la façade)
	for r in [[-o - 4.6, -o - 0.1], [o + 0.1, float(s[2]) - 0.7]]:
		_b(_dehors, "vitrage_sombre", r[0], r[1], h - 3.6, h - 2.1, d0 - 0.03, d0, false)
		_b(_dehors, "peinture_anthracite", r[0], r[1], h - 3.7, h - 3.6, d0 - 0.05, d0, false)
	for x in [float(s[0]) + 0.6, float(s[0]) + 4.4, -o - 4.9, float(s[2]) - 0.35]:
		_b(_dehors, "beton", x - 0.22, x + 0.22, -4.5, h - 0.75, d0 - 0.45, d0, false)
	for sg in [-1.0, 1.0]:
		var v: Node3D = Node3D.new()
		v.position = Vector3(sg * o, 0.0, -d0 + 0.08)
		var c: Vector3 = Vector3(-sg * o * 0.5, 1.75, 0.0)
		RemonteeKit.boite_en(v, Vector3(o - 0.04, 4.6, 0.09), c, "blanc_plaque")
		for y in [0.0, 1.75, 3.9]:
			RemonteeKit.boite_en(v, Vector3(o - 0.04, 0.12, 0.15), Vector3(c.x, y - 0.35, 0), "peinture_anthracite")
		MeshMerge.merge(v, [], "Battant")
		var co: StaticBody3D = StaticBody3D.new()
		co.collision_layer = CollisionsJeu.COUCHE_DECOR
		co.collision_mask = 0
		v.add_child(co)
		_solide(Vector3(o - 0.04, 4.6, 0.12), Transform3D(Basis.IDENTITY, c), co)
		add_child(v)
		_battants.append([v, sg])


## Mur du fond : porte du garage à quatre vantaux à hublot, porte de service ouverte à côté.
func _fond(s: Array, h: float) -> void:
	var d: float = s[3]
	var a: float = -lg.voie * 0.5 - DEMI_FENTE
	var b: float = X_ENTREE + DEMI_FENTE
	var hp: float = _rail_y() - 0.75
	var pa: float = a - 2.0
	for r in [[s[0], pa, 0.0], [pa + 1.0, a, 0.0], [b, s[2], 0.0], [pa, pa + 1.0, 2.15], [a, b, hp]]:
		if r[2] == hp:
			# (au-dessus des vantaux : fente du rail et des suspentes, puis linteau)
			_b(_dedans, "blanc_plaque", r[0], r[1], _rail_y() + 0.75, h - 0.6, d, d + EP)
			continue
		_b(_dedans, "blanc_plaque", r[0], r[1], r[2], h - 0.6, d, d + EP)
		_b(_dedans, "plaque_bleue", r[0], r[1], 3.30, 3.42, d - 0.02, d, false)
		_b(_dedans, "bleu_moteur", r[0], r[1], 3.50, 3.72, d - 0.02, d, false)
	for x in [a - 0.10, b]:
		_b(_dedans, "peinture_anthracite", x, x + 0.10, 0.0, _rail_y() + 0.75, d - 0.05, d + EP + 0.05, false)
	var l: float = (b - a) / 4.0
	for sg in [-1.0, 1.0]:
		var g1: Node3D = _vantail(l, hp, sg)
		g1.position = Vector3(a if sg < 0.0 else b, 0.0, -d + 0.02)
		var g2: Node3D = _vantail(l, hp, sg)
		g2.position = Vector3(-sg * l, 0.0, 0.0)
		g1.add_child(g2)
		add_child(g1)
		_vantaux.append([g1, g2, sg])
	RemonteeKit.texte_fige(_dedans, "GARAGE", 64, 0.004, Color(0.10, 0.24, 0.55)).transform = Transform3D(Basis.IDENTITY, Vector3(pa + 0.5, 2.55, -d + 0.03))


func _vantail(l: float, h: float, sg: float) -> Node3D:
	var v: Node3D = Node3D.new()
	var x: float = -sg * l * 0.5
	RemonteeKit.boite_en(v, Vector3(l - 0.02, 1.35, 0.06), Vector3(x, 0.72, 0), "blanc_plaque")
	RemonteeKit.boite_en(v, Vector3(l - 0.02, h - 2.25, 0.06), Vector3(x, (h + 2.25) * 0.5, 0), "blanc_plaque")
	for e in [-1.0, 1.0]:
		RemonteeKit.boite_en(v, Vector3(0.28, 0.86, 0.06), Vector3(x + e * (l * 0.5 - 0.15), 1.82, 0), "blanc_plaque")
	RemonteeKit.boite_en(v, Vector3(l - 0.58, 0.86, 0.03), Vector3(x, 1.82, 0), "vitrage_sombre")
	MeshMerge.merge(v, [], "Vantail")
	var co: StaticBody3D = StaticBody3D.new()
	co.collision_layer = CollisionsJeu.COUCHE_DECOR
	co.collision_mask = 0
	v.add_child(co)
	_solide(Vector3(l - 0.02, h, 0.08), Transform3D(Basis.IDENTITY, Vector3(x, h * 0.5, 0)), co)
	return v


## Local de conduite : murs blancs, filets bleus, « Bienvenue » (photo du reportage), vitre vers le contour. Sa boîte solide
## est celle de la cabine du conducteur (LigneRemontee._collisions_fixes).
func _local(s: Array) -> void:
	var c: Vector3 = local(lg, aval)
	c = transform.affine_inverse() * c
	var x0: float = c.x - 1.6
	var x1: float = float(s[2]) - 0.02
	var d0: float = -c.z - 2.7
	var d1: float = float(s[3])
	_b(_dedans, "peinture_anthracite", x0, x1, 0.0, 1.05, d0, d1, false)      # (allèges et porte d'acier sombre : photo)
	_b(_dedans, "blanc_plaque", x0, x1, 2.25, 4.1, d0, d1, false)
	_b(_dedans, "vitre_chalet", x0 + 0.04, x1 - 0.04, 1.05, 2.25, d0 + 0.04, d1, false)
	for x in [x0, x1 - 0.12]:
		_b(_dedans, "blanc_plaque", x, x + 0.12, 1.05, 2.25, d0, d0 + 0.12, false)
	_b(_dedans, "blanc_plaque", x0, x0 + 0.12, 0.0, 2.25, d0 + 2.3, d1, false)
	_b(_dedans, "plaque_bleue", x0 - 0.02, x0, 2.60, 2.70, d0 - 0.02, d1, false)
	_b(_dedans, "bleu_moteur", x0 - 0.02, x0, 2.78, 2.98, d0 - 0.02, d1, false)
	_b(_dedans, "plaque_bleue", x0 - 0.02, x1, 2.60, 2.70, d0 - 0.02, d0, false)
	_b(_dedans, "bleu_moteur", x0 - 0.02, x1, 2.78, 2.98, d0 - 0.02, d0, false)
	var bleu: Color = Color(0.08, 0.30, 0.62)
	# cordon sur poteaux d'acier devant le local (photo), sans prise sur les skieurs
	var po: Array = []
	for k in 3:
		var pc: Vector3 = Vector3(lerpf(x0 + 0.1, x1 - 0.7, k * 0.5), 0.0, -d0 + 1.0)
		RemonteeKit.cylindre(_dedans, 0.16, 0.16, 0.03, Transform3D(Basis.IDENTITY, pc + Vector3(0, 0.015, 0)), "galva_mat", 14)
		RemonteeKit.cylindre(_dedans, 0.022, 0.022, 0.96, Transform3D(Basis.IDENTITY, pc + Vector3(0, 0.48, 0)), "galva_mat", 8)
		po.append(pc + Vector3(0, 0.92, 0))
	for k in 2:
		var co: PackedVector3Array = PackedVector3Array()
		for j in 9:
			var t: float = j / 8.0
			co.append((po[k] as Vector3).lerp(po[k + 1], t) - Vector3(0, 0.6 * t * (1.0 - t), 0))
		RemonteeKit.tube(_dedans, co, 0.018, "corde_chanvre", 5)
	# panneaux bleus de sortie (texte seul), sur le mur à droite de la porte du garage
	var xp: float = (X_ENTREE + DEMI_FENTE + 0.15 + x0) * 0.5
	var blanc: Color = Color(0.94, 0.95, 0.96)
	_b(_dedans, "plaque_bleue", xp - 0.75, xp + 0.75, 2.15, 2.85, d1 - 0.04, d1, false)
	_b(_dedans, "plaque_bleue", xp - 0.75, xp + 0.75, 1.15, 2.05, d1 - 0.04, d1, false)
	for q in [["SORTIE", 2.60, 0.0030], ["EXIT", 2.32, 0.0024], ["BORSAT", 1.84, 0.0018], ["TOMMEUSES", 1.60, 0.0018], ["VAL D'ISÈRE", 1.36, 0.0018]]:
		RemonteeKit.texte_fige(_dedans, q[0], 64, q[2], blanc).transform = Transform3D(Basis.IDENTITY, Vector3(xp + (0.15 if float(q[1]) > 2.2 else 0.0), q[1], -d1 + 0.055))
	for e in [[-0.52, 2.50, 0.34, 0.0], [-0.60, 2.56, 0.20, 0.8], [-0.60, 2.44, 0.20, -0.8]]:
		RemonteeKit.boite(_dedans, Vector3(e[2], 0.05, 0.01), Transform3D(Basis(Vector3(0, 0, 1), e[3]), Vector3(xp + e[0], e[1], -d1 + 0.05)), "blanc_plaque")
	RemonteeKit.texte_fige(_dedans, "BIENVENUE", 96, 0.0042, bleu).transform = Transform3D(Basis.IDENTITY, Vector3((x0 + x1) * 0.5, 3.45, -d0 + 0.03))
	RemonteeKit.texte_fige(_dedans, String(f.get("nom", "")), 110, 0.006, bleu).transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x0 - 0.03, 3.45, -(d0 + d1) * 0.5))


func _murs_du_garage(g: Array) -> void:
	var s: Array = f["salle"]
	var h: float = _plafond()
	var d0: float = float(s[3]) + EP
	_b(_dedans, "beton_use", g[0], g[2], -0.35, 0.0, s[3], g[3])
	_b(_dedans, "beton_use", g[0], g[2], h, h + 0.35, d0, g[3], false)
	_b(_dedans, "blanc_plaque", g[0] - EP, g[0], 0.0, h, s[3], float(g[3]) + EP)
	_b(_dedans, "blanc_plaque", g[2], g[2] + EP, 0.0, h, s[3], float(g[3]) + EP)
	_b(_dedans, "blanc_plaque", g[0], g[2], 0.0, h, g[3], float(g[3]) + EP)
	_b(_dedans, "blanc_plaque", g[0], s[0], 0.0, h, s[3], d0)
	for e in [["plaque_bleue", 1.05, 1.15], ["bleu_moteur", 1.22, 1.42]]:
		_b(_dedans, e[0], g[0], g[2], e[1], e[2], float(g[3]) - 0.02, g[3], false)
		_b(_dedans, e[0], g[0], g[0] + 0.02, e[1], e[2], d0, g[3], false)
		_b(_dedans, e[0], g[2] - 0.02, g[2], e[1], e[2], d0, g[3], false)
	# rails suspendus, poutres du plafond, tubes entre les voies
	var plan: PackedVector2Array = trace(f, lg.voie)["plan"]
	var reste: float = 0.0
	for k in range(1, plan.size()):
		var a: Vector3 = Vector3(plan[k - 1].x, _rail_y(), -plan[k - 1].y)
		var b: Vector3 = Vector3(plan[k].x, _rail_y(), -plan[k].y)
		var u: Vector3 = (b - a).normalized()
		var o: Vector3 = u.cross(Vector3.UP)
		RemonteeKit.poutre(_dedans, a + o * 0.22 - u * 0.03, b + o * 0.22 + u * 0.03, 0.10, 0.16, "acier")
		reste -= a.distance_to(b)
		if reste <= 0.0:
			reste = 3.0
			var haut: float = h if plan[k].y > d0 else float(f["toit"]) - 0.6
			var p: Vector3 = b + o * 0.40
			RemonteeKit.boite_en(_dedans, Vector3(0.10, haut - p.y, 0.10), Vector3(p.x, (haut + p.y) * 0.5, p.z), "acier")
			RemonteeKit.poutre(_dedans, p - o * 0.2, p + o * 0.04, 0.10, 0.12, "acier")
	var x: float = float(g[0]) + 4.0
	while x < float(g[2]):
		_b(_dedans, "acier_noir", x - 0.1, x + 0.1, h - 0.3, h, d0, g[3], false)
		x += 6.0
	for k in int(f.get("rangees", 6)) - 1:
		for i in 5:
			GareGarage.neon(_dedans, Vector3(lerpf(float(g[0]) + 4.0, -7.0, i / 4.0), h - 0.12, -(float(g[3]) - RETRAIT - PAS_VOIE * (k + 0.5))))
	for i in 3:
		var la: OmniLight3D = OmniLight3D.new()
		la.position = Vector3(lerpf(float(g[0]) + 6.0, float(g[2]) - 5.0, i * 0.5), h - 1.0, -(d0 + float(g[3])) * 0.5)
		_lampe(la, 17.0, 1.5)
	for d in [9.0, 27.0]:
		var lb: OmniLight3D = OmniLight3D.new()
		lb.position = Vector3(float(s[0]) + 5.0, float(f["toit"]) - 1.6, -d)
		_lampe(lb, 18.0, 1.1)


func _lampe(l: OmniLight3D, portee: float, e: float) -> void:
	l.omni_range = portee
	l.light_energy = e
	l.light_color = Color(0.95, 0.97, 1.0)
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	add_child(l)
	_lampes.append(l)


# --- escaliers mécaniques et ascenseur -------------------------------------------------------------------
func _escaliers(s: Array, h: float) -> void:
	var t: Array = _tremie()
	var d_bas: float = float(s[3]) - 10.0
	var d_haut: float = d_bas - h / PENTE_ESC
	var lx: float = (float(t[1]) - float(t[0])) * 0.5
	var pente: Basis = Basis(Vector3.RIGHT, -atan(PENTE_ESC))
	var lon: float = sqrt(h * h + (d_bas - d_haut) * (d_bas - d_haut))
	var mil: Vector3 = Vector3(0.0, h * 0.5, -(d_bas + d_haut) * 0.5)
	for k in 2:
		var x: float = float(t[0]) + lx * (k + 0.5)
		_esc.append([x, 1.0 if k == 0 else -1.0])
		var corps: StaticBody3D = StaticBody3D.new()
		corps.collision_layer = CollisionsJeu.COUCHE_DECOR
		corps.collision_mask = 0
		corps.name = "Escalier%d" % k
		add_child(corps)
		_solide(Vector3(lx, 0.3, lon + 0.3), Transform3D(pente, Vector3(x, mil.y, mil.z) - pente.y * 0.15), corps)
		RemonteeKit.boite(_dedans, Vector3(lx - 0.06, 0.55, lon), Transform3D(pente, Vector3(x, mil.y, mil.z) - pente.y * 0.42), "galva_mat")
	for k in 3:
		var x2: float = float(t[0]) + lx * k
		for e in [["galva_mat", 0.12, 0.18], ["vitre_teintee", 0.03, 0.62], ["noir_mat", 0.09, 0.07]]:
			var y: float = {"galva_mat": 0.05, "vitre_teintee": 0.45, "noir_mat": 0.80}[e[0]]
			RemonteeKit.boite(_dedans, Vector3(e[1], e[2], lon + 0.9), Transform3D(pente, Vector3(x2, mil.y, mil.z) + pente.y * y), e[0])
		_solide(Vector3(0.1, 1.0, lon), Transform3D(pente, Vector3(x2, mil.y, mil.z) + pente.y * 0.5))
	_b(_dedans, "galva_mat", t[0], t[1], 0.0, 0.02, d_bas, d_bas + 1.3, false)
	_b(_dedans, "galva_mat", t[0], t[1], h, h + 0.02, d_haut - 1.2, d_haut, false)
	_solide(Vector3(float(t[1]) - float(t[0]), 0.3, 0.4), Transform3D(Basis.IDENTITY, Vector3((t[0] + t[1]) * 0.5, h - 0.15, -d_haut + 0.0)))
	# marches de 20 cm, une seule nappe pour les deux
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = RemonteeKit.maillage_boite(Vector3(lx - 0.16, 0.05, 0.36), RemonteeKit.mat("acier"))
	mm.instance_count = 2 * int(h / 0.2)
	_marches = mm
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = 90.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_poser_marches()
	# trois époques au-dessus des escaliers (photo) : trois panneaux unis, aucune photo reprise
	for k in 3:
		_b(_dedans, ["bleu_moteur", "plaque_bleue", "bleu_ardoise"][k], s[0] + 0.06, s[0] + 0.10, 4.35, 6.1, d_haut + 3.0 + k * 3.2, d_haut + 6.0 + k * 3.2, false)
		RemonteeKit.texte_fige(_dedans, ["1956", "1967", "1986"][k], 128, 0.006, Color(0.94, 0.95, 0.96)).transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s[0] + 0.12, 5.2, -(d_haut + 4.5 + k * 3.2)))
	# ascenseur vitré à cadre d'acier, du hall à l'édicule, à gauche des escaliers
	var ax: float = float(s[0]) + 0.35
	var ad: float = d_haut + 0.4
	for y in [0.0, h]:
		for p in [[ax, ad], [ax + 2.0, ad], [ax, ad + 2.0], [ax + 2.0, ad + 2.0]]:
			_b(_dedans, "peinture_anthracite", p[0] - 0.09, p[0] + 0.09, y, y + (h if y == 0.0 else 2.9), p[1] - 0.09, p[1] + 0.09, false)
		_b(_dedans, "vitre", ax, ax + 0.02, y, y + 2.9, ad, ad + 2.0, false)
		_b(_dedans, "vitre", ax + 1.98, ax + 2.0, y, y + 2.9, ad, ad + 2.0, false)
		_b(_dedans, "vitre", ax, ax + 2.0, y, y + 2.9, ad, ad + 0.02, false)
		for e in [0.12, 1.02]:
			_b(_dedans, "galva_mat", ax + e, ax + e + 0.86, y + 0.02, y + 2.15, ad + 1.96, ad + 2.02, false)
		_b(_dedans, "plaque_bleue", ax + 0.1, ax + 1.9, y + 2.25, y + 2.75, ad + 2.0, ad + 2.04, false)
		_solide(Vector3(2.1, 2.9, 2.1), Transform3D(Basis.IDENTITY, Vector3(ax + 1.0, y + 1.45, -ad - 1.0)))
	_b(_dedans, "peinture_anthracite", ax - 0.05, ax + 2.05, h + 2.9, h + 3.05, ad - 0.05, ad + 2.05, false)


func _poser_marches() -> void:
	var h: float = f["toit"]
	var n: int = _marches.instance_count / 2
	var d_bas: float = float(f["salle"][3]) - 10.0
	for k in 2:
		for i in n:
			var y: float = fposmod(i * 0.2 + _phase * float(_esc[k][1]), n * 0.2)
			_marches.set_instance_transform(k * n + i, Transform3D(Basis.IDENTITY, Vector3(_esc[k][0], y + 0.02 + (h - n * 0.2) * 0.5, -(d_bas - y / PENTE_ESC))))


# --- édicule ---------------------------------------------------------------------------------------------
## Pavillon vitré de la terrasse : côté droit plat, côté gauche en demi-cercle, bandeau de bois au nom de la station, toit épais
## de tôle grise sur sous-face de bois (photos). edicule : [x du centre, d du centre, demi-longueur].
func _edicule(_s: Array, h: float) -> void:
	var e: Array = f["edicule"]
	var c: Vector2 = Vector2(e[0], e[1])
	var r: float = e[2]
	var pts: PackedVector2Array = PackedVector2Array([c + Vector2(r, -r), c + Vector2(r, r)])
	for k in 15:
		var a: float = PI * 0.5 + PI * k / 14.0
		pts.append(c + Vector2(cos(a) * r * 1.10, sin(a) * r))
	var y: float = h
	var n: int = pts.size()
	for i in n:
		var a2: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var l: float = a2.distance_to(b)
		if l < 0.05:
			continue
		var u: Vector2 = (b - a2) / l
		var bas: Basis = Basis(Vector3.UP, atan2(u.x, -u.y))           # z le long du mur
		var m: Vector2 = (a2 + b) * 0.5
		var porte: bool = i in [8, 9]
		var pose := func(ep: float, y0: float, y1: float, mat: String, dec: float = 0.0, plus: float = 0.03) -> void:
			var nx: Vector2 = Vector2(u.y, -u.x) * dec
			RemonteeKit.boite(_dehors, Vector3(ep, y1 - y0, l + plus), Transform3D(bas, Vector3(m.x + nx.x, y + (y0 + y1) * 0.5, -(m.y + nx.y))), mat)
		if not porte:
			pose.call(0.24, -0.1, 0.75 if i == 0 else 0.18, "beton")
			pose.call(0.04, 0.18, 2.55, "vitre_teintee")
			_solide(Vector3(0.2, 3.2, l), Transform3D(bas, Vector3(m.x, y + 1.6, -m.y)))
		pose.call(0.20, 2.55, 3.20, "bois_meleze", 0.06)
		pose.call(0.05, 3.20, 4.05, "vitre_teintee")
		var np: int = maxi(1, roundi(l / 2.2))
		for k in np:
			var p: Vector2 = a2.lerp(b, float(k) / np)
			RemonteeKit.cylindre(_dehors, 0.13, 0.13, 4.1, Transform3D(Basis.IDENTITY, Vector3(p.x, y + 2.05, -p.y)), "peinture_anthracite", 10)
	var bord: PackedVector2Array = PackedVector2Array()
	for p in pts:
		bord.append(p + (p - c).normalized() * 1.5)
	_plaque(bord, y + 4.05, y + 4.12, "bois_meleze")
	_plaque(bord, y + 4.12, y + 5.05, "tole_grise")
	var neige: PackedVector2Array = PackedVector2Array()
	for p in bord:
		neige.append(p - (p - c).normalized() * 0.35)
	_plaque(neige, y + 5.05, y + 5.25, "neige_damee")
	var fo: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var so: PackedVector3Array = PackedVector3Array()
	for p in bord:
		so.append(Vector3(p.x, y + 4.05, -p.y))
		so.append(Vector3(p.x, y + 5.25, -p.y))
	fo.points = so
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = fo
	_corps.add_child(cs)
	# sol de caillebotis (sauf la trémie), garde-corps autour d'elle
	var t: Array = _tremie()
	for q in [[c.x - r * 0.95, c.x + r, c.y - r, t[2]], [c.x - r * 0.8, t[0], t[2], minf(t[3], c.y + r)], [t[1], c.x + r, t[2], c.y + r]]:
		_b(_dedans, "caillebotis", q[0], q[1], h, h + 0.03, q[2], q[3], false)
	for q in [[Vector3(t[0], h, -t[2] - 0.6), Vector3(t[0], h, -t[3])], [Vector3(t[1], h, -t[2] - 0.6), Vector3(t[1], h, -t[3])], [Vector3(t[0], h, -t[3]), Vector3(t[1], h, -t[3])]]:
		_garde_corps(_dedans, q[0], q[1])
	# noms, vers la terrasse
	for q in [[6, "TIGNES", Color(0.80, 0.07, 0.10)], [10, String(f.get("nom", "")), Color(0.30, 0.30, 0.31)]]:
		var a3: Vector2 = pts[q[0]]
		var b3: Vector2 = pts[q[0] + 1]
		var no: Vector2 = Vector2((b3 - a3).y, -(b3 - a3).x).normalized()
		if no.dot((a3 + b3) * 0.5 - c) < 0.0:
			no = -no
		var p3: Vector2 = (a3 + b3) * 0.5 + no * 0.19
		if String(q[1]) != "TIGNES" or not ResourceLoader.exists("res://scripts/logos_remontees.gd"):
			RemonteeKit.texte_fige(_dehors, q[1], 96, 0.0042, q[2]).transform = Transform3D(Basis(Vector3.UP, atan2(no.x, -no.y)), Vector3(p3.x, y + 2.87, -p3.y))
		else:
			load("res://scripts/logos_remontees.gd").poser(self, "tignes", Vector3(p3.x, y + 2.87, -p3.y), Vector3(no.x, 0, -no.y), 1.75)


func _plaque(pts: PackedVector2Array, y0: float, y1: float, m: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector2 = Vector2.ZERO
	for p in pts:
		c += p / pts.size()
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		for fa in [[Vector3.UP, y1], [Vector3.DOWN, y0]]:
			_tri(st, [Vector3(c.x, fa[1], -c.y), Vector3(a.x, fa[1], -a.y), Vector3(b.x, fa[1], -b.y)], fa[0])
		var no: Vector3 = Vector3((a + b).x * 0.5 - c.x, 0.0, -((a + b).y * 0.5 - c.y)).normalized()
		_tri(st, [Vector3(a.x, y0, -a.y), Vector3(b.x, y0, -b.y), Vector3(b.x, y1, -b.y)], no)
		_tri(st, [Vector3(a.x, y0, -a.y), Vector3(b.x, y1, -b.y), Vector3(a.x, y1, -a.y)], no)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, RemonteeKit.mat(m))
	_dehors.add_child(mi)


## Triangle vu du côté de n.
static func _tri(st: SurfaceTool, p: Array, n: Vector3) -> void:
	var o: Array = [0, 1, 2] if ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).dot(n) < 0.0 else [0, 2, 1]
	for k in o:
		st.set_normal(n)
		st.set_uv(Vector2(p[k].x + p[k].y, p[k].z) * 0.5)
		st.add_vertex(p[k])


# --- passage des véhicules à travers le quai -------------------------------------------------------------
## Le quai (GareTcdModerne.quais) est coupé au passage du rail ; des trappes de caillebotis le referment en service.
func _quai_ouvrant() -> void:
	var inv: Transform3D = transform.affine_inverse()
	var moderne: GDScript = LigneRemontee.GareTcdModerne
	var y0: float = lg.terrain(0.0 if aval else lg.longueur_h())
	for q in fentes(lg, aval):
		var p: Array = []
		for v in q:
			p.append(inv * Vector3(v.x, y0, v.y))
		var haut := func(a: Vector3) -> float:
			var w: Vector3 = transform * a
			if moderne.ecart(lg, aval, w).x < moderne.E_BORD - 0.02:
				return 0.0
			return moderne.hauteur(lg, aval, w)
		var h4: Array = p.map(haut)
		if h4.max() < 0.08:
			continue
		# (joues de béton de part et d'autre)
		for e in [[0, 1], [3, 2]]:
			var a: Vector3 = p[e[0]]
			var b: Vector3 = p[e[1]]
			var hh: float = minf(h4[e[0]], h4[e[1]])
			if hh > 0.05:
				RemonteeKit.poutre(_dedans, a + Vector3(0, hh * 0.5, 0), b + Vector3(0, hh * 0.5, 0), 0.05, hh, "noir_mat")
		for cote in [[0, 1, 1.0], [3, 2, -1.0]]:
			var a: Vector3 = p[cote[0]] + Vector3(0, h4[cote[0]], 0)
			var b: Vector3 = p[cote[1]] + Vector3(0, h4[cote[1]], 0)
			var ma: Vector3 = (p[0] + p[3]) * 0.5
			var mb: Vector3 = (p[1] + p[2]) * 0.5
			ma.y = (h4[0] + h4[3]) * 0.5
			mb.y = (h4[1] + h4[2]) * 0.5
			var o: Vector3 = (a + b) * 0.5
			if minf(h4[cote[0]], h4[cote[1]]) < 0.05:
				continue
			var z: Vector3 = (b - a).normalized()
			var x: Vector3 = ((ma + mb) * 0.5 - o)
			x = (x - z * x.dot(z))
			var large: float = x.length()
			x = x.normalized()
			var n: Node3D = Node3D.new()
			n.transform = Transform3D(Basis(x, z.cross(x), z), o)
			var sy: float = signf(n.basis.y.y)
			_caoutchouc(n, Vector3(large - 0.01, 0.03, a.distance_to(b) - 0.01), Vector3(large * 0.5, -0.015 * sy, 0))
			MeshMerge.merge(n, [], "Trappe")
			for m in n.find_children("*", "GeometryInstance3D", true, false):
				(m as GeometryInstance3D).visibility_range_end = 90.0
			add_child(n)
			var cs: CollisionShape3D = _solide(Vector3(large, 0.06, a.distance_to(b)), n.transform * Transform3D(Basis.IDENTITY, Vector3(large * 0.5, -0.03 * sy, 0)))
			n.visible = false                  # (fermé : le quai d'origine, d'un seul tenant — « quai_ferme »)
			cs.disabled = true
			_trappes.append([n, n.basis, sy, cs])


# --- marche ----------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not is_instance_valid(lg) or not lg.pret:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > PRES:
		return
	var e: int = calcul.etat if calcul != null else Calcul.OUVERTE
	var rail: Node = lg.get_node_or_null("GarageRail%d" % (0 if aval else 1))
	var passe: bool = rail != null and rail.has_method("en_passage") and rail.en_passage()
	_porter(1.0 if passe or e in [Calcul.SE_VIDE, Calcul.RANGE, Calcul.SORT_UN, Calcul.REMET] else 0.0, 1.0 if e == Calcul.ARRETEE else 0.0, delta)
	if e != Calcul.ARRETEE and lg.vitesse_reelle > 0.0 and cam.global_position.distance_to(global_position) < 90.0:
		_phase = fposmod(_phase + V_ESC * 0.5 * delta, 0.2 * (_marches.instance_count / 2))
		_poser_marches()


## Les escaliers mécaniques portent le joueur debout sur une marche (un monte, l'autre descend).
func _physics_process(delta: float) -> void:
	if not is_instance_valid(lg) or not lg.pret or lg.vitesse_reelle <= 0.0 or (calcul != null and calcul.etat == Calcul.ARRETEE):
		return
	var r: Node = lg.get_parent()
	var sk: CharacterBody3D = r.get("skieur") as CharacterBody3D
	if sk == null or not sk.is_inside_tree() or sk.get("embarque") or not sk.is_on_floor():
		return
	var p: Vector3 = to_local(sk.global_position)
	var h: float = f["toit"]
	var u: float = float(f["salle"][3]) - 10.0 + p.z            # chemin au sol depuis le bas de l'escalier
	if u < 0.0 or u > h / PENTE_ESC or absf(p.y - u * PENTE_ESC) > 0.6:
		return
	var demi: float = absf(float(_esc[1][0]) - float(_esc[0][0])) * 0.5
	for e in _esc:
		if absf(p.x - float(e[0])) < demi:
			sk.move_and_collide(global_basis * Vector3(0.0, 0.5, -0.866) * float(e[1]) * V_ESC * delta)


## Porte du garage et trappes (ouvertes au rangement et à la sortie), portes battantes (fermées à l'arrêt).
func _porter(garage: float, nuit: float, delta: float) -> void:
	if not is_equal_approx(_ouvert, garage):
		_ouvert = move_toward(_ouvert, garage, delta / 8.0)
		var a: float = smoothstep(0.25, 1.0, _ouvert) * deg_to_rad(86.0)
		for v in _vantaux:
			(v[0] as Node3D).rotation.y = -float(v[2]) * a
			(v[1] as Node3D).rotation.y = float(v[2]) * a * 2.0
		var b: float = smoothstep(0.0, 0.5, _ouvert) * deg_to_rad(92.0)
		for t in _trappes:
			(t[0] as Node3D).basis = (t[1] as Basis) * Basis(Vector3(0, 0, 1), -float(t[2]) * b)
			(t[0] as Node3D).visible = _ouvert > 0.0
			(t[3] as CollisionShape3D).disabled = _ouvert > 0.2 or _ouvert <= 0.0
		var q: Array = lg.get_meta("quai_ferme_%s" % aval, [])
		if not q.is_empty() and is_instance_valid(q[0]):
			(q[0] as Node3D).visible = _ouvert <= 0.0
			(q[1] as CollisionObject3D).process_mode = Node.PROCESS_MODE_INHERIT if _ouvert <= 0.0 else Node.PROCESS_MODE_DISABLED
	if not is_equal_approx(_ferme, nuit) or (_battants[0][0] as Node3D).rotation.y == 0.0 and _ferme < 0.5:
		_ferme = move_toward(_ferme, nuit, delta / 12.0)
		for v in _battants:
			(v[0] as Node3D).rotation.y = float(v[1]) * (1.0 - smoothstep(0.0, 1.0, _ferme)) * deg_to_rad(100.0)
