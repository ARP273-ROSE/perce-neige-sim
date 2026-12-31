extends "res://scripts/garage_remontee.gd"
## Garage accolé ou enterré de n'importe quelle remontée (table GARAGES, forme « hangar ») : murs sur l'emprise réelle du
## bâtiment, rail continu calculé par garage_trace.gd, véhicules menés par garage_rail.gd (les vrais passent les aiguillages, on
## y entre et on en sort à pied). Fiche : {"forme": "hangar", "contour": [[x, d], …], "enterre", "murs", "bandeau", "fenetres"}.
## Repère du plan : x en travers, d derrière le bout du câble. Portes, rangées et hauteur ESTIMÉES.

const Trace = preload("res://scripts/garage_trace.gd")
const PAS_RAIL: float = 1.0

var trace_: Dictionary = {}


static func fiche(l: LigneRemontee, en_bas: bool) -> Dictionary:
	var t: Dictionary = (DonneesStation.table("GARAGES") as Dictionary).get(String(l.name), {}).get("aval" if en_bas else "amont", {})
	return t if String(t.get("forme", "")) == "hangar" else {}


## Tracé du rail d'après le vrai contour de la gare ; {"refus": raison} si les véhicules n'y tiennent pas.
static func tracer(l: LigneRemontee, en_bas: bool, enc: Vector2, n: int) -> Dictionary:
	var inv: Transform3D = LigneRemontee.GareEnterree.repere(l, en_bas).affine_inverse()
	var rail: Array = []
	var x: float = 0.0
	var lon: float = l.longueur_zone(en_bas)
	while x < lon:
		var a: Vector3 = inv * (l.point(l.s_gare(en_bas, x))[0] as Vector3)
		var b: Vector3 = inv * (l.point(l.s_gare(en_bas, minf(x + 0.2, lon)))[0] as Vector3)
		var v: Vector2 = Vector2(b.x - a.x, a.z - b.z)
		# (hors des lanceurs : le véhicule y roule à la vitesse d'embarquement)
		if v.length() > 1e-3 and x > LigneRemontee.L_FREIN and x < lon - LigneRemontee.L_FREIN:
			rail.append([Vector2(a.x, -a.z), v.normalized(), x])
		x += PAS_RAIL
	var c: PackedVector2Array = PackedVector2Array()
	for p in fiche(l, en_bas)["contour"]:
		c.append(Vector2(p[0], p[1]))
	return Trace.tracer(c, rail, enc, n)


## Chemin pour GarageRail (repère de la ligne, à la hauteur du rail de la gare).
static func chemin(l: LigneRemontee, en_bas: bool, t: Dictionary) -> Dictionary:
	var r: Transform3D = LigneRemontee.GareEnterree.repere(l, en_bas)
	var y: float = (l.point(l.s_gare(en_bas, float(t["entree"])))[0] as Vector3).y
	var pts: PackedVector3Array = PackedVector3Array()
	for p in t["plan"]:
		var q: Vector3 = r * Vector3(p.x, 0.0, -p.y)
		pts.append(Vector3(q.x, y, q.z))
	return {"pts": pts, "debut": t["debut"], "fin": t["fin"]}


static func construire(l: LigneRemontee, calcul: RefCounted, en_bas: bool, encombrement: Vector2, t: Dictionary) -> Node3D:
	var n: Node3D = load("res://scripts/garage_hangar.gd").new()
	n.name = "GarageHangar%s" % ("Aval" if en_bas else "Amont")
	n.lg = l
	n.c = calcul
	n.aval = en_bas
	n.d = fiche(l, en_bas)
	n.trace_ = t
	n._enc = encombrement
	n.transform = LigneRemontee.GareEnterree.repere(l, en_bas)
	n.position.y = 0.0
	l.add_child(n)
	return n


func _ready() -> void:
	_y = (lg.point(lg.s_gare(aval, float(trace_["entree"])))[0] as Vector3).y
	var v: VehiculeRemontee = lg._vehicules[0][0]
	var bas: float = 0.0
	for mi in v.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and LigneRemontee._visible_sous(mi, v):
			bas = minf(bas, (LigneRemontee._relatif(v, mi) * (mi.mesh as Mesh).get_aabb()).position.y)
	_bas = _y + minf(bas, -2.0) - 0.12
	_batir_hangar()


func _process(delta: float) -> void:
	if is_instance_valid(lg) and lg.pret:
		_portes(delta)


func _v(p: Vector2) -> Vector2:
	return Vector2(p.x, -p.y)


func _batir_hangar() -> void:
	var n: Node3D = Node3D.new()
	add_child(n)
	var enterre: bool = bool(d.get("enterre", false))
	var murs: String = d.get("murs", "beton_use")
	var bandeau: String = d.get("bandeau", "anthracite_modele")
	var haut: float = _y + HAUT
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	add_child(corps)
	var pts: PackedVector2Array = PackedVector2Array()
	for q in d["contour"]:
		pts.append(_v(Vector2(q[0], q[1])))
	var aire: float = 0.0
	for i in pts.size():
		aire += pts[i].cross(pts[(i + 1) % pts.size()])
	if aire < 0.0:
		pts.reverse()
	_dalle(n, corps, pts, _bas - 0.30, _bas, "beton_use")
	_dalle(n, corps, pts, haut, haut + 0.35, "beton_use" if enterre else "anthracite_modele")
	_dalle(n, null, _rentre(pts, 0.35), haut + 0.35, haut + (0.75 if enterre else 0.60), "neige_damee")
	var y_p: float = _y + 0.55
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var l: float = a.distance_to(b)
		if l < 0.1:
			continue
		var t: Vector2 = (b - a) / l
		var pied: float = minf(minf(_sol(a), _sol(b)), _bas) - 1.2
		# baies de ce mur : une par passage du rail, plus large quand il le traverse de biais
		var baies: Array = []
		for p in trace_["portes"]:
			var q: Vector2 = _v(p[0]) - a
			if absf(q.dot(t.orthogonal())) > 0.1 or q.dot(t) < 0.0 or q.dot(t) > l:
				continue
			var de: float = minf((_enc.y * 0.5 + 0.35) / maxf(absf(_v(p[1]).dot(t.orthogonal())), 0.35), 5.0)
			baies.append(Vector2(maxf(q.dot(t) - de, 0.05), minf(q.dot(t) + de, l - 0.05)))
		baies.sort_custom(func(u: Vector2, w: Vector2) -> bool: return u.x < w.x)
		var x: float = 0.0
		var fusion: Array = []
		for q in baies:
			if not fusion.is_empty() and q.x < fusion[-1].y + 0.4:
				fusion[-1].y = maxf(fusion[-1].y, q.y)
			else:
				fusion.append(q)
		for q in fusion:
			_mur(n, corps, a + t * x, a + t * q.x, pied, haut, murs)
			_mur(n, corps, a + t * q.x, a + t * q.y, pied, _bas, "beton_use")
			_mur(n, corps, a + t * q.x, a + t * q.y, y_p, haut, bandeau)
			for sg in [-1.0, 1.0]:
				var v: Node3D = Node3D.new()
				var gond: Vector2 = a + t * (q.x if sg < 0.0 else q.y)
				var lv: float = (q.y - q.x) * 0.5
				v.position = Vector3(gond.x, _bas, gond.y)
				v.rotation.y = atan2(-t.y, t.x)
				RemonteeKit.boite_en(v, Vector3(lv, y_p - _bas, 0.10), Vector3(-sg * lv * 0.5, (y_p - _bas) * 0.5, 0.0), "anthracite_modele")
				add_child(v)
				_vantaux.append([v, v.rotation.y, sg])
			x = q.y
		_mur(n, corps, a + t * x, b, pied, haut, murs)
		if fusion.is_empty() and not enterre:
			var dehors: Vector2 = Vector2(t.y, -t.x) * (EP * 0.5 + 0.03)
			_mur(n, null, a + dehors, b + dehors, haut - 0.9, haut + 0.5, bandeau, 0.08)
			_mur(n, null, a + dehors, b + dehors, _bas - 0.5, _bas + 0.15, bandeau, 0.08)
	var cu: Curve3D = Curve3D.new()
	for p in trace_["plan"]:
		cu.add_point(Vector3(p.x, _y, -p.y))
	_rail(n, cu, haut, pts)
	# néons au-dessus de l'allée, un tous les 9 m de rangée
	var s: float = float(trace_["debut"]) + 3.0
	while s < float(trace_["fin"]):
		var o: Vector3 = cu.sample_baked(s)
		GareGarage.neon(n, Vector3(o.x, haut - 0.16, o.z))
		s += 9.0
	MeshMerge.merge(n, [], "GarageHangar")
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = 1500.0
	# le terrain ne traverse pas la salle : une tranche de 3 m après l'autre, sur la largeur du bâtiment
	if lg.relief_trous != null and is_instance_valid(lg.relief_trous):
		var trous: Array = []
		var u: Vector2 = Trace._axes(pts)[0]
		var w: Vector2 = u.orthogonal()
		var v0: float = INF
		var v1: float = -INF
		for p in pts:
			v0 = minf(v0, p.dot(w))
			v1 = maxf(v1, p.dot(w))
		var pas: float = (v1 - v0) / ceilf((v1 - v0) / 3.0)
		var k: float = v0
		while k < v1 - 0.01:
			var tr: Vector2 = Trace._travee(pts, u, k + pas * 0.5, pas * 0.45)
			if tr.y - tr.x > 0.5:
				var o2: Vector2 = u * (tr.x + tr.y) * 0.5 + w * (k + pas * 0.5)
				var ba: Basis = Basis(Vector3(u.x, 0, u.y) * (tr.y - tr.x) * 0.5, Vector3.UP * (haut - _bas) * 0.5, Vector3(w.x, 0, w.y) * pas * 0.5)
				trous.append(global_transform * Transform3D(ba, Vector3(o2.x, (haut + _bas) * 0.5, o2.y)))
			k += pas
		lg.relief_trous.percer_volume(_cle(), trous, true)
