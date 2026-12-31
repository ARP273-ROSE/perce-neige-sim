extends Node3D
## Garage où rentrent les véhicules d'une remontée qui ferme (docs/GARAGES_REMONTEES.md), accolé ou enterré : murs sur
## l'emprise réelle, rails, et les véhicules que le calcul du rangement y a mis (RangementCalcul.au_garage). Du dessin seul :
## la remontée ne sait pas qu'il existe, un véhicule sans place dessinée est au garage quand même. Essai : posé seulement
## quand le réglage « rangement » porte la clé « dessin » {aval|amont: {…}} (essai par --rangements=, aucun paquet ne l'a).
##   {"contour": [[x, z], …] emprise, "axe": [x, z, dx, dz, long] bord où commencent les voies et leur direction, "largeur",
##    "voies", "porte": [x, z, dx, dz] milieu de la porte et sens d'entrée, "large_porte", "part": [garage, …] garages du calcul
##    montrés ici et leurs voies, "forme": "accole" | "enterre", "murs", "bandeau": matières, "fenetres"}
## Repère : celui de la gare (x en travers, z depuis le bout du câble), comme les vues de banc_vues.

const Calcul = preload("res://scripts/rangement_calcul.gd")
const HAUT: float = 1.15                   # rail → dessous du toit — ESTIMÉ
const EP: float = 0.30
const PORTEE: float = 170.0
const V_MAX: float = 1.0                   # m/s sur les rails du garage — ESTIMÉ
const JEU: float = 0.25                    # entre deux véhicules rangés

var lg: LigneRemontee = null
var c: RefCounted = null                   # RangementCalcul
var d: Dictionary = {}
var aval: bool = true
var _y: float = 0.0                        # rail, repère de la remontée
var _bas: float = 0.0                      # plancher
var _enc: Vector2 = Vector2(2.2, 2.0)      # longueur, largeur d'un véhicule
var _chemins: Array = []                   # garage montré → [[Curve3D, longueur], …], une place chacun
var _mms: Array = []
var _avance: Dictionary = {}               # véhicule → m parcourus depuis l'aiguillage
var _place: Dictionary = {}                # véhicule → [garage, place]
var _vantaux: Array = []
var _ouvert: float = 0.0
var _a_jour: bool = false
var _veh: Node3D = Node3D.new()            # les véhicules, cachés au-delà de PORTEE


static func poser(l: LigneRemontee, calcul: RefCounted, dessin: Dictionary, en_bas: bool, encombrement: Vector2) -> Node3D:
	var n: Node3D = load("res://scripts/garage_remontee.gd").new()
	n.name = "GarageRangement"
	n.lg = l
	n.c = calcul
	n.d = dessin
	n.aval = en_bas
	n._enc = encombrement
	l.add_child(n)
	return n


func _ready() -> void:
	add_child(_veh)
	if not aval:
		position.z = -lg.longueur_h()
	_y = (lg.point(lg.s_gare(aval, 2.0))[0] as Vector3).y
	var boite: AABB = _vehicules()
	_bas = _y + minf(boite.position.y, -2.0) - 0.12
	_tracer()
	_batir()


## Point du plan du garage : a mètres le long des voies, b mètres en travers.
func _pt(a: float, b: float) -> Vector3:
	var x: Array = d["axe"]
	var u: Vector2 = Vector2(x[2], x[3]).normalized()
	var p: Vector2 = Vector2(x[0], x[1]) + u * a + _travers() * b
	return Vector3(p.x, _y, p.y)


## Sens des b croissants : vers le milieu de l'emprise.
func _travers() -> Vector2:
	var x: Array = d["axe"]
	var n: Vector2 = Vector2(-float(x[3]), float(x[2])).normalized()
	var m: Vector2 = Vector2.ZERO
	for q in d["contour"]:
		m += Vector2(q[0], q[1]) / float((d["contour"] as Array).size())
	return n if n.dot(m - Vector2(x[0], x[1])) > 0.0 else -n


## Une courbe par place, de l'aiguillage de la gare au fond de la voie : les plus profondes d'abord, voie après voie.
func _tracer() -> void:
	var x: Array = d["axe"]
	var e: Array = d["porte"]
	var u: Vector3 = Vector3(x[2], 0.0, x[3]).normalized()
	var h: Vector3 = Vector3(e[2], 0.0, e[3]).normalized()
	var porte: Vector3 = Vector3(e[0], _y, e[1])
	var aig: float = LigneRemontee.L_FREIN + 6.0
	var p0: Vector3 = lg.point(lg.s_gare(aval, aig))[0]
	var p1: Vector3 = lg.point(lg.s_gare(aval, aig - 0.5))[0]
	p0.z -= position.z
	p1.z -= position.z
	var h0: Vector3 = (p0 - p1).normalized()
	var nv: int = d["voies"]
	var pas: float = (float(d["largeur"]) - _enc.y) / maxf(nv - 1, 1.0)
	var parts: Array = d.get("part", [0 if aval else 1])
	var fait: int = 0
	for g in parts.size():
		var places: Array = []
		var n: int = (nv - fait) / (parts.size() - g)
		for k in range(fait, fait + n):
			var debut: Vector3 = _pt(0.0, _enc.y * 0.5 + pas * k)
			var a: float = float(x[4]) - _enc.x * 0.5
			while a >= 0.0:
				var cu: Curve3D = Curve3D.new()
				cu.bake_interval = 0.4
				var l0: float = p0.distance_to(porte) * 0.45
				var l1: float = porte.distance_to(debut) * 0.4
				cu.add_point(p0, Vector3.ZERO, h0 * l0)
				cu.add_point(porte, -h * l0 * 0.7, h * l1)
				cu.add_point(debut, -u * l1, Vector3.ZERO)
				if a > 0.05:
					cu.add_point(debut + u * a)
				places.append([cu, cu.get_baked_length()])
				a -= _enc.x + JEU
		fait += n
		_chemins.append([parts[g], places])


# --- véhicules -----------------------------------------------------------------------------------------------
## Le véhicule de la remontée, un maillage par matière et réglage d'ombre, comme pour la vue de loin. Rend sa boîte.
func _vehicules() -> AABB:
	var v0: Node3D = lg._vehicules[0][0]
	var groupes: Dictionary = {}
	for mi in v0.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not LigneRemontee._visible_sous(mi, v0) or lg._sous_detail(mi, v0) or mi.has_meta("relais_lod"):
			continue
		var k: String = "%d_%d" % [mi.material_override.get_instance_id() if mi.material_override != null else 0, mi.cast_shadow]
		if not groupes.has(k):
			groupes[k] = [mi, []]
		groupes[k][1].append([mi.mesh, LigneRemontee._relatif(v0, mi)])
	var boite: AABB = AABB()
	for k in groupes:
		var m: Mesh = LigneRemontee._fondre_pieces(groupes[k][1])
		if not lg.sens_droite:
			m = lg._maillage_miroir(m)
		boite = m.get_aabb() if boite.size == Vector3.ZERO else boite.merge(m.get_aabb())
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = 0
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = (groupes[k][0] as MeshInstance3D).material_override
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = PORTEE
		_veh.add_child(mmi)
		_mms.append(mm)
	return boite


func places() -> int:
	var n: int = 0
	for g in _chemins:
		n += (g[1] as Array).size()
	return n


func montres() -> int:
	return _place.size()


func _process(delta: float) -> void:
	if not is_instance_valid(lg) or not lg.pret:
		return                                 # (« prête » vient après « en route » : la gare se construit encore)
	var cam: Camera3D = get_viewport().get_camera_3d()
	_veh.visible = cam != null and cam.global_position.distance_to(to_global(Vector3(d["porte"][0], _y, d["porte"][1]))) < PORTEE + 40.0
	var change: bool = _relever()
	var v: float = minf(maxf(lg.vitesse_reelle * 0.1, 0.4), V_MAX) if lg.vitesse_reelle > 0.0 else V_MAX
	for i in _avance:
		var l: float = _chemins[_place[i][0]][1][_place[i][1]][1]
		if float(_avance[i]) < l:
			_avance[i] = minf(float(_avance[i]) + v * delta, l)
			change = true
	_portes(delta)
	if not _veh.visible:
		_a_jour = false
	elif change or not _a_jour:
		_dessiner()


## Suit les listes du calcul. Un véhicule tout juste rentré part de l'aiguillage ; les autres (ligne fermée d'un coup) sont
## déjà à leur place.
func _relever() -> bool:
	var change: bool = false
	var vus: Dictionary = {}
	for q in _chemins.size():
		var l: Array = c.au_garage[_chemins[q][0]] if int(_chemins[q][0]) < c.au_garage.size() else []
		var pl: Array = _chemins[q][1]
		var neufs: int = 0
		for k in mini(l.size(), pl.size()):
			neufs += int(not _place.has(l[k]))
		for k in mini(l.size(), pl.size()):
			vus[l[k]] = true
			if _place.get(l[k], []) != [q, k]:
				_avance[l[k]] = 0.0 if neufs == 1 and not _place.has(l[k]) and lg.vitesse_reelle > 0.0 and q == 0 else float(pl[k][1])
				_place[l[k]] = [q, k]
				change = true
	for i in _place.keys():
		if not vus.has(i):
			_place.erase(i)
			_avance.erase(i)
			change = true
	return change


func _dessiner() -> void:
	_a_jour = true
	var n: int = _place.size()
	for mm in _mms:
		if mm.instance_count < n:
			mm.instance_count = places()
		mm.visible_instance_count = n
	var k: int = 0
	if n == 0:
		return
	for i in _place:
		var cu: Curve3D = _chemins[_place[i][0]][1][_place[i][1]][0]
		var a: float = _avance[i]
		var p: Vector3 = cu.sample_baked(a)
		var h: Vector3 = cu.sample_baked(a + 0.3) - cu.sample_baked(a - 0.3)
		var t: Transform3D = Transform3D(Basis.looking_at(Vector3(h.x, 0.0, h.z).normalized()), p)
		for mm in _mms:
			mm.set_instance_transform(k, t)
		k += 1


# --- bâtiment ------------------------------------------------------------------------------------------------
func _batir() -> void:
	var n: Node3D = Node3D.new()
	add_child(n)
	var enterre: bool = d.get("forme", "accole") == "enterre"
	var murs: String = d.get("murs", "beton_use")
	var bandeau: String = d.get("bandeau", "anthracite_modele")
	var haut: float = _y + HAUT
	var corps: StaticBody3D = StaticBody3D.new()
	add_child(corps)
	var pts: PackedVector2Array = PackedVector2Array()
	for q in d["contour"]:
		pts.append(Vector2(q[0], q[1]))
	var aire: float = 0.0
	for i in pts.size():
		aire += pts[i].cross(pts[(i + 1) % pts.size()])
	if aire < 0.0:                             # (dehors est à droite de chaque côté, en marchant de a vers b)
		pts.reverse()
	var sol: PackedFloat32Array = PackedFloat32Array()
	for p in pts:
		sol.append(_sol(p))
	_dalle(n, corps, pts, _bas - 0.30, _bas, "beton_use")
	_dalle(n, corps, pts, haut, haut + 0.35, "beton_use" if enterre else "anthracite_modele")
	# neige du toit ; l'enterré garde le talus par-dessus
	_dalle(n, null, _rentre(pts, 0.35), haut + 0.35, haut + (0.75 if enterre else 0.60), "neige_damee")
	var e: Array = d["porte"]
	var porte: Vector2 = Vector2(e[0], e[1])
	var lp: float = float(d.get("large_porte", 3.4))
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var l: float = a.distance_to(b)
		if l < 0.1:
			continue
		var t: Vector2 = (b - a) / l
		var pied: float = minf(minf(sol[i], sol[(i + 1) % pts.size()]), _bas) - 1.2
		var s: float = (porte - a).dot(t)
		if absf((porte - a).dot(Vector2(-t.y, t.x))) < 0.6 and s > lp * 0.5 and s < l - lp * 0.5:
			_mur(n, corps, a, a + t * (s - lp * 0.5), pied, haut, murs)
			_mur(n, corps, a + t * (s + lp * 0.5), b, pied, haut, murs)
			_mur(n, corps, a + t * (s - lp * 0.5), a + t * (s + lp * 0.5), pied, _bas, "beton_use")
			_mur(n, corps, a + t * (s - lp * 0.5), a + t * (s + lp * 0.5), _y + 0.55, haut, bandeau)
			for sg in [-1.0, 1.0]:
				var v: Node3D = Node3D.new()
				var gond: Vector2 = a + t * (s + sg * lp * 0.5)
				v.position = Vector3(gond.x, _bas, gond.y)
				v.rotation.y = atan2(-t.y, t.x)
				RemonteeKit.boite_en(v, Vector3(lp * 0.5, _y + 0.55 - _bas, 0.10), Vector3(-sg * lp * 0.25, (_y + 0.55 - _bas) * 0.5, 0.0), "anthracite_modele")
				add_child(v)
				_vantaux.append([v, v.rotation.y, sg])
			continue
		_mur(n, corps, a, b, pied, haut, murs)
		var dehors: Vector2 = Vector2(t.y, -t.x) * (EP * 0.5 + 0.03)
		if not enterre:
			# bandeaux de tôle en haut et au pied (photos)
			_mur(n, null, a + dehors, b + dehors, haut - 0.9, haut + 0.5, bandeau, 0.08)
			_mur(n, null, a + dehors, b + dehors, _bas - 0.5, _bas + 0.15, bandeau, 0.08)
		if bool(d.get("fenetres", false)) and l > 7.0:
			for k in int(l / 6.0):
				var m: Vector2 = a + t * ((k + 0.5) * l / int(l / 6.0))
				_mur(n, null, m - t * 1.1 + dehors * 0.6, m + t * 1.1 + dehors * 0.6, _bas + 1.1, _bas + 2.6, "vitrage_sombre", 0.30)
	# rails : un par voie, plus l'entrée ; suspentes au toit
	for g in _chemins:
		var vu: Dictionary = {}
		for pl in g[1]:
			var cu: Curve3D = pl[0]
			var cle: Vector3 = cu.get_point_position(2).snappedf(0.1)
			if vu.has(cle):
				continue
			vu[cle] = true
			_rail(n, cu, haut, pts)
	for k in range(2):
		for a in [0.25, 0.75]:
			GareGarage.neon(n, Vector3(1, 0, 1) * _pt(float(d["axe"][4]) * a, float(d["largeur"]) * (0.3 + 0.4 * k)) + Vector3(0, haut - 0.16, 0))
	MeshMerge.merge(n, [], "GarageRangement")
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = 1500.0
	# le terrain ne traverse pas la salle
	if lg.relief_trous != null and is_instance_valid(lg.relief_trous):
		var x: Array = d["axe"]
		var trous: Array = []
		for r in d.get("creux", [[-3.0, float(x[4]) + 0.6, 0.0, float(d["largeur"])]]):
			var o: Vector3 = _pt((float(r[0]) + float(r[1])) * 0.5, (float(r[2]) + float(r[3])) * 0.5)
			var ba: Basis = Basis(Vector3(x[2], 0, x[3]).normalized() * (float(r[1]) - float(r[0])) * 0.5, Vector3.UP * (haut - _bas) * 0.5,
				Vector3(-float(x[3]), 0, x[2]).normalized() * (float(r[3]) - float(r[2])) * 0.5)
			trous.append(global_transform * Transform3D(ba, Vector3(o.x, (haut + _bas) * 0.5, o.z)))
		lg.relief_trous.percer_volume(_cle(), trous, true)


func _cle() -> String:
	return "%s_garage_%s" % [lg.name, "aval" if aval else "amont"]


func _exit_tree() -> void:
	if is_instance_valid(lg) and lg.relief_trous != null and is_instance_valid(lg.relief_trous):
		lg.relief_trous.reboucher_volume(_cle())


func _sol(p: Vector2) -> float:
	if lg.relief_trous == null or not is_instance_valid(lg.relief_trous):
		return _bas
	var w: Vector3 = to_global(Vector3(p.x, _y, p.y))
	return to_local(Vector3(w.x, lg.relief_trous.hauteur_sol(w.x, w.z), w.z)).y


static func _rentre(pts: PackedVector2Array, e: float) -> PackedVector2Array:
	var r: Array = Geometry2D.offset_polygon(pts, -e)
	return pts if r.is_empty() else r[0]


func _mur(n: Node3D, corps: Node, a: Vector2, b: Vector2, y0: float, y1: float, m: String, ep: float = EP) -> void:
	var l: float = a.distance_to(b)
	if l < 0.05 or y1 - y0 < 0.05:
		return
	var o: Vector2 = (a + b) * 0.5
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, atan2(-(b.y - a.y), b.x - a.x)), Vector3(o.x, (y0 + y1) * 0.5, o.y))
	var t: Vector3 = Vector3(l + (ep if corps != null else 0.0), y1 - y0, ep)
	RemonteeKit.boite(n, t, xf, m)
	if corps != null:
		_bloc(corps, t, xf)


static func _bloc(corps: Node, t: Vector3, xf: Transform3D) -> void:
	var f: BoxShape3D = BoxShape3D.new()
	f.size = t
	var s: CollisionShape3D = CollisionShape3D.new()
	s.shape = f
	s.transform = xf
	corps.add_child(s)


## Dalle sur un contour quelconque : dessus, dessous et chant.
func _dalle(n: Node3D, corps: Node, pts: PackedVector2Array, y0: float, y1: float, m: String) -> void:
	var ix: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces: PackedVector3Array = PackedVector3Array()
	for k in range(0, ix.size(), 3):
		var tri: Array = [pts[ix[k]], pts[ix[k + 1]], pts[ix[k + 2]]]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]) < 0.0:
			tri.reverse()
		for f in [[y1, Vector3.UP, [0, 1, 2]], [y0, Vector3.DOWN, [0, 2, 1]]]:
			for j in f[2]:
				st.set_normal(f[1])
				st.set_uv((tri[j] as Vector2) * 0.5)
				var p: Vector3 = Vector3(tri[j].x, f[0], tri[j].y)
				st.add_vertex(p)
				faces.append(p)
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var no: Vector2 = Vector2(b.y - a.y, a.x - b.x).normalized()
		for q in [[a, y0], [b, y1], [a, y1], [a, y0], [b, y0], [b, y1]]:
			st.set_normal(Vector3(no.x, 0, no.y))
			st.set_uv(Vector2((q[0] as Vector2).distance_to(a), q[1]))
			st.add_vertex(Vector3(q[0].x, q[1], q[0].y))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, RemonteeKit.mat(m))
	n.add_child(mi)
	if corps != null:
		var f2: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		f2.backface_collision = true
		f2.set_faces(faces)
		var s: CollisionShape3D = CollisionShape3D.new()
		s.shape = f2
		corps.add_child(s)


func _rail(n: Node3D, cu: Curve3D, haut: float, pts: PackedVector2Array) -> void:
	var l: float = cu.get_baked_length()
	var np: int = maxi(2, int(l / 0.8))
	var reste: float = 1.5
	for i in np:
		var p: Vector3 = cu.sample_baked(l * i / np)
		var q: Vector3 = cu.sample_baked(l * (i + 1) / np)
		var h: Vector3 = (q - p).normalized()
		var o: Vector3 = h.cross(Vector3.UP).normalized()
		RemonteeKit.poutre(n, p + o * 0.22 - h * 0.04, q + o * 0.22 + h * 0.04, 0.10, 0.16, "acier")
		reste -= p.distance_to(q)
		if reste <= 0.0:
			reste = 3.0
			var k: Vector3 = p + o * 0.40
			if Geometry2D.is_point_in_polygon(Vector2(k.x, k.z), pts):
				RemonteeKit.boite_en(n, Vector3(0.10, haut - k.y, 0.10), Vector3(k.x, (haut + k.y) * 0.5, k.z), "acier")
				RemonteeKit.poutre(n, k - o * 0.20, k + o * 0.04, 0.10, 0.12, "acier")


## La porte s'ouvre pendant le rangement et la sortie des véhicules ; arrêtée, elle reste entrouverte : on y entre et on en
## sort toujours à pied (les vantaux ne bloquent pas).
func _portes(delta: float) -> void:
	var but: float = 1.0 if c.etat in [Calcul.RANGE, Calcul.SORT_UN, Calcul.REMET] else 0.3
	if is_equal_approx(_ouvert, but):
		return
	_ouvert = move_toward(_ouvert, but, delta / 6.0)
	for v in _vantaux:
		v[0].rotation.y = float(v[1]) - float(v[2]) * _ouvert * PI * 0.5
