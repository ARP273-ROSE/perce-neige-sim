class_name FilNeige
extends Node3D
## Fil neige : câble bas à poignées, pour débutants. Celui du Replat (Tignes, près du départ du TSD des Merles) manquait
## (retour d'essai PC/PWA du 02/12/2026 : « tu as oublié un fil neige du côté du TSD Merles »). Position et longueur :
## OpenStreetMap (way 1155416294), GMM 2021, 350 personnes/h. Hauteur du câble, écart des brins et des poignées :
## non sourcés, estimés. On attrape une poignée en s'arrêtant au départ, skis aux pieds ; on lâche en tournant, en freinant
## ou à l'arrivée.

const FILS: Array = [["Fil neige du Replat", [45.4677504, 6.8885693], [45.4698677, 6.8901320]]]
const VITESSE: float = 3.0           # m/s (demande de l'utilisateur, 02/12/2026)
const H_CABLE: float = 0.85
const ECART: float = 1.3
const PAS_POIGNEE: float = 8.0
const R_POULIE: float = 0.65
const PORTEE: float = 700.0

var nom: String = ""
var relief: ReliefBuilder = null
var domaine: RemonteesDomaine = null
var a: Vector2
var b: Vector2
var _L: float = 0.0
var _u: Vector2
var _w: Vector2
var _ys: PackedFloat32Array = PackedFloat32Array()
var _construit: bool = false
var _defile: float = 0.0
var _poignees: MultiMesh = null
var _tenu: bool = false
var _t_repos: float = 0.0
var _v: float = 0.0
var _roues: Array = []
var _sonde: PackedFloat32Array = PackedFloat32Array()
var _t_verif: float = 0.0


static func poser_tous(parent: RemonteesDomaine, r: ReliefBuilder) -> void:
	for t in FILS:
		var n: FilNeige = FilNeige.new()
		n.name = "FilNeige"
		n.nom = String(t[0])
		n.relief = r
		n.domaine = parent
		n.a = RemonteesDomaine.monde(float(t[1][0]), float(t[1][1]))
		n.b = RemonteesDomaine.monde(float(t[2][0]), float(t[2][1]))
		parent.add_child(n)


func _ready() -> void:
	process_priority = 100          # (après le skieur)
	top_level = true
	_L = a.distance_to(b)
	_u = (b - a) / maxf(_L, 0.01)
	_w = Vector2(-_u.y, _u.x)


func _sol(s: float, w: float = 0.0) -> float:
	var q: Vector2 = a + _u * s + _w * w
	return relief.hauteur_sol(q.x, q.y)


## Hauteur du câble : corde tendue au-dessus de la neige (moyenne sur ±8 m, jamais à moins de 55 cm).
func _y(s: float) -> float:
	var f: float = clampf(s / 2.0, 0.0, float(_ys.size() - 1))
	var i: int = mini(int(f), _ys.size() - 2)
	return lerpf(_ys[i], _ys[i + 1], f - float(i))


func _pt(s: float, w: float, dy: float = 0.0) -> Vector3:
	var q: Vector2 = a + _u * s + _w * w
	return Vector3(q.x, _y(s) + dy, q.y)


func _construire() -> void:
	_construit = true
	_roues.clear()
	var n: int = int(ceil(_L / 2.0)) + 1
	var brut: PackedFloat32Array = PackedFloat32Array()
	for i in range(n):
		brut.append(maxf(_sol(minf(i * 2.0, _L), 0.0), _sol(minf(i * 2.0, _L), ECART)))
	_sonde = PackedFloat32Array([brut[0], brut[n / 2], brut[n - 1]])
	_ys = PackedFloat32Array()
	for i in range(n):
		var m: float = 0.0
		var k: int = 0
		for j in range(maxi(i - 4, 0), mini(i + 4, n - 1) + 1):
			m += brut[j]
			k += 1
		_ys.append(maxf(m / float(k) + H_CABLE, brut[i] + 0.55))
	var g: Node3D = Node3D.new()
	add_child(g)
	for w in [0.0, ECART]:
		var pts: PackedVector3Array = PackedVector3Array()
		for i in range(n):
			pts.append(_pt(minf(i * 2.0, _L), w))
		RemonteeKit.tube(g, pts, 0.011, "cable", 6)
	# poulies de bout à plat, sur un pied ; moteur en bas
	var ax: Vector3 = Vector3(_u.x, 0, _u.y)
	for bout in [0.0, _L]:
		var c: Vector3 = _pt(bout, ECART * 0.5) + ax * (-0.2 if bout == 0.0 else 0.2)
		var y0: float = _sol(bout, ECART * 0.5) - 0.5
		RemonteeKit.boite_en(g, Vector3(0.28, c.y - y0, 0.28), Vector3(c.x, (c.y + y0) * 0.5 - 0.06, c.z), "galva_pylone")
		RemonteeKit.boite_en(g, Vector3(0.9, 0.5, 0.9), Vector3(c.x, y0 + 0.5, c.z), "beton")
		if bout == 0.0:
			RemonteeKit.boite_en(g, Vector3(0.7, 0.55, 0.7), c + Vector3(0, 0.42, 0) - ax * 0.1, "rouge_val")
		var r: Node3D = Node3D.new()
		r.position = c
		add_child(r)
		RemonteeKit.cylindre(r, R_POULIE, R_POULIE, 0.09, Transform3D.IDENTITY, "acier", 28)
		RemonteeKit.cylindre(r, 0.16, 0.16, 0.20, Transform3D.IDENTITY, "peinture_anthracite", 14)
		for ka in range(4):
			RemonteeKit.boite(r, Vector3(R_POULIE * 1.8, 0.02, 0.06), Transform3D(Basis(Vector3.UP, PI * 0.25 * ka), Vector3(0, 0.05, 0)), "peinture_anthracite")
		_roues.append(r)
	# petits supports sous le brin de retour
	var s: float = 25.0
	while s < _L - 10.0:
		var p: Vector3 = _pt(s, ECART)
		var ys: float = _sol(s, ECART) - 0.3
		RemonteeKit.barre(g, Vector3(p.x, ys, p.z), Vector3(p.x, p.y - 0.05, p.z), 0.04, "galva_pylone", 8)
		s += 25.0
	MeshMerge.merge(g, [], "FilNeige")
	# poignées : une barre rouge en travers et sa courroie, sur les deux brins
	var tmp: Node3D = Node3D.new()
	RemonteeKit.cylindre(tmp, 0.022, 0.022, 0.34, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), "rouge_val", 8)
	RemonteeKit.cylindre(tmp, 0.012, 0.012, 0.20, Transform3D(Basis.IDENTITY, Vector3(0, 0.10, 0)), "caoutchouc", 6)
	var am: ArrayMesh = ArrayMesh.new()
	for c2 in tmp.get_children():
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (c2 as MeshInstance3D).mesh.surface_get_arrays(0))
		am.surface_set_material(am.get_surface_count() - 1, (c2 as MeshInstance3D).material_override)
	tmp.free()
	_poignees = MultiMesh.new()
	_poignees.transform_format = MultiMesh.TRANSFORM_3D
	_poignees.mesh = am
	_poignees.instance_count = int(2.0 * _L / PAS_POIGNEE)
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = _poignees
	add_child(mi)
	# (le soleil n'éclaire que cette couche)
	for v in find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = 1 | Cabin.LAYER_VOIE


func _process(delta: float) -> void:
	if relief == null or not relief.pret or domaine == null:
		return
	var sk: SkieurJoueur = domaine.skieur
	var cam: Camera3D = get_viewport().get_camera_3d()
	if sk == null and cam == null:
		return
	var p: Vector3 = sk.global_position if sk != null and sk.actif else (cam.global_position if cam != null else Vector3.INF)
	var q: Vector2 = Vector2(p.x, p.z)
	var dist: float = (a + _u * clampf((q - a).dot(_u), 0.0, _L)).distance_to(q)
	if not _construit:
		if dist < PORTEE:
			_construire()
		return
	visible = dist < PORTEE + 200.0
	if not visible:
		return
	_t_verif -= delta
	if _t_verif <= 0.0:
		_t_verif = 2.0
		# (le relief fin arrive après : câble refait si la neige a bougé)
		var n: int = _ys.size()
		for k in range(3):
			var sv: float = minf(float([0, n / 2, n - 1][k]) * 2.0, _L)
			if absf(maxf(_sol(sv, 0.0), _sol(sv, ECART)) - _sonde[k]) > 0.05:
				for c in get_children():
					c.queue_free()
				_construire()
				break
	_t_repos = maxf(_t_repos - delta, 0.0)
	var h: float = OccupationRemontees.heure()
	var marche: bool = h > OccupationRemontees.OUVERTURE and h < OccupationRemontees.FERMETURE
	if marche:
		_defile = fposmod(_defile + VITESSE * delta, PAS_POIGNEE)
		for r in _roues:
			(r as Node3D).rotate_y(VITESSE * delta / R_POULIE)
		if dist < 250.0:
			_poser_poignees()
	if sk != null and sk.actif:
		_tirer(sk, delta, marche)


func _poser_poignees() -> void:
	var n: int = _poignees.instance_count
	var bas: Basis = Basis(Vector3.UP, atan2(-_u.x, -_u.y))
	for i in range(n):
		var s: float = fposmod(float(i) * 2.0 * _L / float(n) + _defile, 2.0 * _L)
		var w: float = 0.0 if s < _L else ECART
		_poignees.set_instance_transform(i, Transform3D(bas, _pt(s if s < _L else 2.0 * _L - s, w, -0.20)))


## Assez près pour attraper une poignée : au départ (dès 4 m avant la poulie), ou le long du brin montant, des deux côtés.
func _a_portee(s: float, w: float) -> bool:
	if s < -4.0 or s > _L - 12.0:
		return false
	return absf(w + 0.45) < (2.6 if s < 12.0 else 1.1)


var _t_aide: float = 0.0


func _tirer(sk: SkieurJoueur, delta: float, marche: bool) -> void:
	var q: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	var s: float = (q - a).dot(_u)
	var w: float = (q - a).dot(_w)
	var cmd: Vector2 = sk.entree + sk._clavier()
	if _tenu:
		var lache: bool = not marche or not sk.chausse or sk.embarque or absf(cmd.x) > 0.6 or cmd.y < -0.5 or s > _L - 3.0 or absf(w + 0.45) > 4.0
		if lache:
			_tenu = false
			# (il garde son élan)
			sk._v_ski = Vector3(_u.x, 0.0, _u.y) * _v
			_t_repos = 4.0
			if s > _L - 4.0:
				domaine.message.emit("Arrivé — %s" % nom)
			return
	elif not sk.embarque and _t_repos <= 0.0 and _a_portee(s, w) and (not marche or not sk.chausse):
		# (à côté, mais rien ne se passait, sans dire pourquoi : retour d'essai du 03/12/2026)
		_t_aide -= delta
		if _t_aide <= 0.0:
			_t_aide = 12.0
			domaine.message.emit(("%s : chausser les skis pour prendre une poignée (E)" % nom) if marche else ("%s fermé : ouvert de %d h à %d h" % [nom, int(OccupationRemontees.OUVERTURE), int(OccupationRemontees.FERMETURE)]))
	elif marche and sk.chausse and not sk.embarque and _t_repos <= 0.0 and _a_portee(s, w) and sk._v_ski.length() < 2.5:
		_tenu = true
		_v = 0.0
		domaine.message.emit("Poignée attrapée — %s (tourner ou freiner pour lâcher)" % nom)
		var mn: Node = get_tree().root.get_node_or_null("Main")
		if mn != null and mn.has_method("_dire_pique") and randf() < 0.4:
			mn.call("_dire_pique", "fil_neige")
	if _tenu:
		# tiré le long du câble, à 45 cm à côté, mise en vitesse douce ; posé sur la neige à chaque image (la physique des
		# skis, à l'arrêt, annulait la traction)
		_v = move_toward(_v, VITESSE, 0.8 * delta)
		var q2: Vector2 = a + _u * (s + _v * delta) + _w * move_toward(w, -0.45, 0.4 * delta)
		sk.global_position = Vector3(q2.x, relief.hauteur_sol(q2.x, q2.y) + 0.02, q2.y)
		sk._v_ski = Vector3.ZERO
		sk.velocity = Vector3.ZERO
		sk._cap_ski = atan2(-_u.x, -_u.y)
		sk._cap = sk._cap_ski
