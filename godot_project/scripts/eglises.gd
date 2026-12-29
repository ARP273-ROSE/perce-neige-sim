## Églises, chapelles et abbayes de la station ouverte : `eglises.json` (annexe du paquet, écrite par outils/eglises.py d'après
## la carte, le relevé LiDAR et les photos libres). Chaque édifice est une liste de pièces simples (volumes, absides, anneaux de
## clocher, baies…) dans son repère : u de la façade vers le chevet, w à droite, y au-dessus du sol moyen ; cotes en centimètres.
## Une matière pour toutes (eglise.gdshader), deux niveaux de détail, une surface par niveau. Le moteur ne sait rien des styles.
## Fichier contrôlé avant usage : une pièce mal formée est écartée, un fichier illisible ne pose rien.
## (Sans class_name : DecorPC charge ce script, comme batiments_releves.gd.)
extends Node3D

const FICHIER: String = "res://data/station/eglises.json"
const TAILLE_MAX: int = 2 * 1024 * 1024
const EGLISES_MAX: int = 600
const PIECES_MAX: int = 400
const PORTEE: float = 2600.0
const PORTEE_PRES: float = 300.0
const PORTEE_PRES_WEB: float = 160.0
const HEURE_EXTINCTION: float = 1.0            # éclairage du patrimoine éteint à 1 h (arrêté du 27/12/2018, France)
const HEURE_REPRISE: float = 7.0               # ESTIMÉ
const EP_NEIGE: float = 0.38                   # manteau sur un toit peu pentu — ESTIMÉ
const PENTE_NEIGE: float = 0.90                # tangente (42 degrés) au-delà de laquelle il ne tient plus de manteau
## Cloche : place prête, aucun son livré. Poser un son libre à ce chemin suffit (heures pleines, 8 h à 22 h, à moins de 700 m).
const SON_CLOCHE: String = "res://sounds/cloche_eglise.wav"
static var cloches: bool = true
## Nombre d'arguments de chaque pièce (sans le nom) ; « R » en a un nombre variable.
const ARGUMENTS: Dictionary = {"V": 14, "A": 12, "B": 9, "P": 9, "C": 7, "F": 9, "X": 5}

static var _present: Dictionary = {}
static var _matiere: ShaderMaterial = null
static var _matiere_halo: ShaderMaterial = null
const COULEUR_HALO: Color = Color(1.0, 0.80, 0.52)
const HALO_PORTE: float = 0.42                 # racine de la clarté ajoutée au centre (comme les villages) — ESTIMÉ
const HALO_MUR: float = 0.36

var eglises: Array = []                        # [{n, c, axe, e, r, teintes}, …]
var _a_faire: Array = []
var _tache: int = -1
var _boite: Array = []
var _en_cours: Dictionary = {}
var _t_heure: float = 0.0
var _heure_sonnee: int = -1
var _reste_coups: int = 0
var _son: AudioStreamPlayer3D = null
var n_tri: Vector2i = Vector2i.ZERO            # triangles de près, de loin (bancs)
var pretes: bool = false
var _sol: Callable = Callable()
var _halos: Array = []                         # lueurs des projecteurs sur la neige, éteintes avec eux


## « --sans-eglises » (essais) : ce module se tait, et l'église de la carte ou du relevé reste en place.
static func allumees() -> bool:
	return not "--sans-eglises" in OS.get_cmdline_user_args()


static func octets() -> PackedByteArray:
	if not allumees():
		return PackedByteArray()
	var b: PackedByteArray = DonneesStation.octets("eglises.json", FICHIER)
	return b if b.size() > 2 and b.size() <= TAILLE_MAX else PackedByteArray()


static func disponible() -> bool:
	if not _present.has(DonneesStation.id_station):
		_present[DonneesStation.id_station] = not octets().is_empty()
	return _present[DonneesStation.id_station]


static func matiere() -> ShaderMaterial:
	if _matiere == null:
		_matiere = FilPrincipal.demander(func() -> ShaderMaterial:
			var m := ShaderMaterial.new()
			m.shader = load("res://scripts/eglise.gdshader")
			m.resource_name = "eglise"
			return m)
	return _matiere


static func matiere_halo() -> ShaderMaterial:
	if _matiere_halo == null:
		_matiere_halo = FilPrincipal.demander(func() -> ShaderMaterial:
			var m := ShaderMaterial.new()
			m.shader = load("res://scripts/halo_village.gdshader")
			m.resource_name = "eglise_halo"
			return m)
	return _matiere_halo


static func _nombre(v: Variant, lim: float) -> bool:
	return (v is float or v is int) and is_finite(float(v)) and absf(float(v)) <= lim


## Lit et contrôle le fichier ; rend le nombre d'édifices gardés.
func lire(b: PackedByteArray) -> int:
	eglises = []
	if b.is_empty():
		return 0
	var j: Variant = JSON.parse_string(b.get_string_from_utf8())
	if not (j is Dictionary and int((j as Dictionary).get("version", 0)) == 1 and (j as Dictionary).get("eglises") is Array):
		push_error("Églises : eglises.json refusé")
		return 0
	var teintes: Array = []
	for t in ((j["teintes"] as Array) if j.get("teintes") is Array else []):
		teintes.append(Color.from_string(str(t), Color.GRAY))
	for e in (j["eglises"] as Array).slice(0, EGLISES_MAX):
		if not (e is Dictionary and e.get("c") is Array and (e["c"] as Array).size() == 2 and e.get("r") is Array and (e["r"] as Array).size() == 4 and e.get("e") is Array):
			continue
		if not (_nombre(e["c"][0], 1.0e5) and _nombre(e["c"][1], 1.0e5) and _nombre(e.get("a"), 720.0)):
			continue
		var r: Array = e["r"]
		if not r.all(func(x: Variant) -> bool: return _nombre(x, 20000.0)) or (e["e"] as Array).size() > PIECES_MAX:
			continue
		var pieces: Array = (e["e"] as Array).filter(func(p: Variant) -> bool: return _piece_bonne(p, teintes.size()))
		if pieces.is_empty():
			continue
		eglises.append({"n": str(e.get("n", "")).left(80), "c": Vector2(e["c"][0], e["c"][1]), "axe": Vector2.from_angle(deg_to_rad(float(e["a"]))),
			"r": [float(r[0]) * 0.01, float(r[1]) * 0.01, float(r[2]) * 0.01, float(r[3]) * 0.01], "e": pieces, "teintes": teintes})
	return eglises.size()


static func _piece_bonne(p: Variant, nt: int) -> bool:
	if not (p is Array and (p as Array).size() > 1 and p[0] is String):
		return false
	for k in range(1, (p as Array).size()):
		if not _nombre(p[k], 20000.0):
			return false
	var n: int = (p as Array).size() - 1
	# (la taille d'abord : la suite lit les cases une à une)
	if p[0] != "R" and n != int(ARGUMENTS.get(p[0], -1)):
		return false
	var genres: Array = []
	var ct: Array = []
	match p[0]:
		"R":
			if n < 11 or n > 70 or n % 2 != 1 or int(p[4]) < 3 or int(p[4]) > 16:
				return false
			genres = [p[5]]
			ct = [p[6]]
		"V":
			genres = [p[9], p[11]]
			ct = [p[10], p[12]]
		"A":
			genres = [p[9], p[11]]
			ct = [p[10], p[12]]
			if int(p[5]) < 3 or int(p[5]) > 16:
				return false
		"B":
			genres = [p[7]]
			ct = [p[8]]
		"P":
			genres = [p[5]]
			ct = [p[6]]
		"C":
			genres = [p[6]]
			ct = [p[7]]
		"F":
			genres = [p[8]]
			ct = [p[9]]
	return genres.all(func(g: Variant) -> bool: return int(g) >= 0 and int(g) <= 15) and ct.all(func(c: Variant) -> bool: return int(c) >= 0 and int(c) < nt)


## Vrai si le bâtiment de la carte centré en `p` est l'un des nôtres (il n'est alors pas dessiné). Tout fil, après `lire`.
func couvre(p: Vector2) -> bool:
	for e in eglises:
		var q: Vector2 = p - (e["c"] as Vector2)
		if absf(q.x) > 60.0 or absf(q.y) > 60.0:
			continue
		var ax: Vector2 = e["axe"]
		var u: float = q.dot(ax)
		var w: float = q.dot(Vector2(-ax.y, ax.x))
		var r: Array = e["r"]
		if u > r[0] and u < r[1] and w > r[2] and w < r[3]:
			return true
	return false


## (fil principal) Prend les édifices de la station et les construit au fil des images, les plus proches d'abord.
## `sol` : hauteur du sol affiché en un point.
func construire(sol: Callable) -> void:
	if eglises.is_empty():
		pretes = true
		set_process(false)
		return
	_sol = sol
	for e in eglises:
		_asseoir(e, sol)
	_a_faire = eglises.duplicate()


## Sol moyen autour de l'édifice (comme le relevé : une couronne de 1 à 4 m) et point le plus bas des murs.
static func _asseoir(e: Dictionary, sol: Callable) -> void:
	var ax: Vector2 = e["axe"]
	var tr: Vector2 = Vector2(-ax.y, ax.x)
	var r: Array = e["r"]
	var ys: Array = []
	for k in range(6):
		var u: float = lerpf(r[0], r[1], float(k) / 5.0)
		for w in [float(r[2]) - 2.0, float(r[3]) + 2.0]:
			ys.append(float(sol.call((e["c"] as Vector2) + ax * u + tr * w)))
	for k in range(1, 4):
		var w2: float = lerpf(r[2], r[3], float(k) / 4.0)
		for u2 in [float(r[0]) - 2.0, float(r[1]) + 2.0]:
			ys.append(float(sol.call((e["c"] as Vector2) + ax * u2 + tr * w2)))
	ys.sort()
	e["y"] = (float(ys[ys.size() / 2]) + float(ys[(ys.size() - 1) / 2])) * 0.5
	e["bas"] = float(ys[0]) - float(e["y"]) - 0.6


func _process(delta: float) -> void:
	if not pretes:
		_avancer()
	_t_heure -= delta
	if _t_heure <= 0.0:
		_t_heure = 1.0
		_regler_heure()


func _regler_heure() -> void:
	var h: float = HeureJeu.heure()
	var m: ShaderMaterial = matiere()
	m.set_shader_parameter("heure", h)
	var eteint: bool = h >= HEURE_EXTINCTION and h < HEURE_REPRISE
	m.set_shader_parameter("eclaire", 0.0 if eteint else 1.0)
	for l in _halos:
		(l as Node3D).visible = not eteint
	_sonner(h)


## Cloche de l'édifice le plus proche, à l'heure pleine : autant de coups que d'heures. Rien sans fichier de son.
func _sonner(h: float) -> void:
	if not cloches or not ResourceLoader.exists(SON_CLOCHE) or not is_inside_tree():
		return
	if _heure_sonnee < 0:
		_heure_sonnee = int(h)
	if int(h) != _heure_sonnee:
		_heure_sonnee = int(h)
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null or _heure_sonnee < 8 or _heure_sonnee > 22 or fposmod(h, 1.0) > 0.1:
			return
		var best: float = 700.0
		var ou: Vector3 = Vector3.ZERO
		for e in eglises:
			var q: Vector3 = Vector3((e["c"] as Vector2).x, float(e.get("y", 0.0)) + 15.0, (e["c"] as Vector2).y)
			if q.distance_to(cam.global_position) < best:
				best = q.distance_to(cam.global_position)
				ou = q
		if best >= 700.0:
			return
		if _son == null:
			_son = AudioStreamPlayer3D.new()
			_son.stream = load(SON_CLOCHE)
			_son.unit_size = 25.0
			_son.max_distance = 900.0
			_son.volume_db = -8.0
			add_child(_son)
		_son.position = ou
		_reste_coups = posmod(_heure_sonnee - 1, 12) + 1
	if _reste_coups > 0 and _son != null and int(Time.get_ticks_msec() / 1000) % 2 == 0:
		_reste_coups -= 1
		_son.play()


func _avancer() -> void:
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_poser(_en_cours, _boite)
		return
	if _a_faire.is_empty():
		pretes = true
		print("[Eglises] %d édifices, %d triangles de près, %d de loin" % [eglises.size(), n_tri.x, n_tri.y])
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var q: Vector2 = Vector2(cam.global_position.x, cam.global_position.z) if cam != null else Vector2.ZERO
	var k: int = 0
	for i in range(1, _a_faire.size()):
		if (_a_faire[i]["c"] as Vector2).distance_squared_to(q) < (_a_faire[k]["c"] as Vector2).distance_squared_to(q):
			k = i
	_en_cours = _a_faire[k]
	_a_faire.remove_at(k)
	_boite = [null, null]
	_poser_halo(_en_cours)
	_tache = WorkerThreadPool.add_task(_calculer.bind(_en_cours, _boite), false, "église")


## Lueur des projecteurs sur la neige, devant la porte et le long des grands murs : cuite dans la couleur des sommets (matière des
## halos de village), aucune vraie lumière. Rend [positions autour du centre, couleurs].
static func halo(e: Dictionary, sol: Callable) -> Array:
	var places: Array = []                    # [u, w, direction du mur, rayon, force]
	for p in e["e"]:
		if p[0] == "P" and int(p[5]) == 15 and float(p[3]) < 30.0 and places.size() < 2:
			places.append([float(p[1]) * 0.01, float(p[2]) * 0.01, deg_to_rad(float(p[4])), 6.0, HALO_PORTE])
	for p in e["e"]:
		if p[0] == "V":                       # (la nef : premier volume)
			var l: float = float(p[2] - p[1]) * 0.01
			if l > 12.0:
				for f in [0.28, 0.72]:
					places.append([float(p[1]) * 0.01 + l * f, float(p[3]) * 0.01, -PI * 0.5, 6.5, HALO_MUR])
					places.append([float(p[1]) * 0.01 + l * f, float(p[4]) * 0.01, PI * 0.5, 6.5, HALO_MUR])
			break
	var ax: Vector2 = e["axe"]
	var tr: Vector2 = Vector2(-ax.y, ax.x)
	var v: PackedVector3Array = PackedVector3Array()
	var co: PackedColorArray = PackedColorArray()
	for q in places:
		var m: Vector2 = ax * float(q[0]) + tr * float(q[1])
		var nm: Vector2 = ax * cos(q[2]) + tr * sin(q[2])
		var pts: Array = []
		var o: Vector2 = m + nm * 1.4
		for k in range(4):
			for i in range(1 if k == 0 else 10):
				var d: Vector2 = o + Vector2.from_angle(TAU * float(i) / 10.0) * (float(q[3]) * float(k) / 3.0)
				d -= nm * minf((d - m).dot(nm), 0.0)
				var x: float = 1.0 - float(k) / 3.0
				pts.append([Vector3(d.x, float(sol.call((e["c"] as Vector2) + d)) + 0.12 - float(e["y"]), d.y), float(q[4]) * x * (0.6 + 0.4 * x)])
		for k in range(3):
			for i in range(10):
				var j: int = (i + 1) % 10
				var a0: int = 0 if k == 0 else 1 + 10 * (k - 1) + i
				var a1: int = 0 if k == 0 else 1 + 10 * (k - 1) + j
				var b0: int = 1 + 10 * k + i
				var b1: int = 1 + 10 * k + j
				for s in ([a0, b0, b1] if k == 0 else [a0, b0, b1, a0, b1, a1]):
					v.append(pts[s][0])
					var f: float = pts[s][1]
					co.append(Color(COULEUR_HALO.r * f, COULEUR_HALO.g * f, COULEUR_HALO.b * f))
	return [v, co]


func _poser_halo(e: Dictionary) -> void:
	var h: Array = halo(e, _sol)
	if (h[0] as PackedVector3Array).is_empty():
		return
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = h[0]
	arr[Mesh.ARRAY_COLOR] = h[1]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, matiere_halo())
	var mi := MeshInstance3D.new()
	mi.name = "Eglise_lueur_%d_%d" % [roundi((e["c"] as Vector2).x), roundi((e["c"] as Vector2).y)]
	mi.mesh = am
	mi.position = Vector3((e["c"] as Vector2).x, e["y"], (e["c"] as Vector2).y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 900.0
	add_child(mi)
	_halos.append(mi)
	_t_heure = minf(_t_heure, 0.0)


static func _calculer(e: Dictionary, boite: Array) -> void:
	boite[0] = tableaux(e, false)
	boite[1] = tableaux(e, true)


func _poser(e: Dictionary, boite: Array) -> void:
	var ax: Vector2 = e["axe"]
	var x: Transform3D = Transform3D(Basis(Vector3(ax.x, 0, ax.y), Vector3.UP, Vector3(-ax.y, 0, ax.x)), Vector3((e["c"] as Vector2).x, e["y"], (e["c"] as Vector2).y))
	var pres: float = PORTEE_PRES_WEB if OS.has_feature("web") else PORTEE_PRES
	for k in range(2):
		var arr: Array = boite[k]
		if arr.is_empty():
			continue
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, matiere())
		var mi := MeshInstance3D.new()
		mi.name = "Eglise_%d_%d_%s" % [roundi((e["c"] as Vector2).x), roundi((e["c"] as Vector2).y), "loin" if k == 1 else "pres"]
		mi.mesh = am
		mi.transform = x
		mi.layers = 1 | Cabin.LAYER_VOIE
		if k == 0:
			mi.visibility_range_end = pres
			mi.visibility_range_end_margin = 15.0
		else:
			mi.visibility_range_begin = pres
			mi.visibility_range_begin_margin = 15.0
			mi.visibility_range_end = PORTEE
			mi.visibility_range_end_margin = 100.0
		add_child(mi)
		var nt: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		n_tri += Vector2i(nt, 0) if k == 0 else Vector2i(0, nt)


func _exit_tree() -> void:
	_a_faire.clear()
	if _tache >= 0:
		FilPrincipal.attendre(_tache)
		_tache = -1


# --- pièces → triangles (tout fil) -----------------------------------------------------------------------------------
class Toile:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	var u: PackedVector2Array = PackedVector2Array()
	var u2: PackedVector2Array = PackedVector2Array()
	var i: PackedInt32Array = PackedInt32Array()
	var teinte: Color = Color.WHITE

	func encre(genre: int, co: Color) -> void:
		teinte = Color(co.r, co.g, co.b, (float(genre) + 0.5) / 16.0)

	## Polygone convexe plan, face tournée vers `dehors` (Godot : sens horaire vu de devant).
	func face(p: Array, dehors: Vector3, uv: Array = [], t2: Vector2 = Vector2.ZERO, normales: Array = []) -> void:
		var no: Vector3 = Vector3.ZERO
		for k in range(1, p.size() - 1):
			no += (p[k] - p[0]).cross(p[k + 1] - p[0])
		if no.length_squared() < 1e-10:
			return
		no = no.normalized()
		var horaire: bool = no.dot(dehors) < 0.0
		if horaire:
			no = -no
		var o: int = v.size()
		for k in range(p.size()):
			v.append(p[k])
			n.append(normales[k] if not normales.is_empty() else no)
			c.append(teinte)
			u.append(uv[k] if not uv.is_empty() else Vector2.ZERO)
			u2.append(t2)
		for k in range(1, p.size() - 1):
			i.append_array(PackedInt32Array([o, o + k, o + k + 1] if horaire else [o, o + k + 1, o + k]))


static func tableaux(e: Dictionary, loin: bool) -> Array:
	var t := Toile.new()
	var co: Array = e["teintes"]
	var bas: float = minf(float(e.get("bas", -0.6)), -0.6)
	var lobes: int = (e["e"] as Array).filter(func(q: Array) -> bool: return q[0] == "A").size()
	for p in e["e"]:
		var a: Array = []
		for k in range(1, (p as Array).size()):
			a.append(float(p[k]) * 0.01)
		match p[0]:
			"V":
				_volume(t, a, int(p[8]), int(p[9]), co[int(p[10])], int(p[11]), co[int(p[12])], bas, loin, int(p[14]))
			"A":
				_abside(t, a, deg_to_rad(float(p[4])), int(p[5]), int(p[9]), co[int(p[10])], int(p[11]), co[int(p[12])], bas, loin)
				if lobes >= 3:
					_faitage_lobe(t, a, deg_to_rad(float(p[4])), int(p[11]), co[int(p[12])])
			"B":
				if loin and int(p[9]) != 0:
					continue
				t.encre(int(p[7]), co[int(p[8])])
				_boite_(t, a[0], a[1], a[2], a[3], bas if int(p[5]) == 0 else a[4], a[5])
			"R":
				t.encre(int(p[5]), co[int(p[6])])
				_anneaux(t, a, int(p[4]), loin, float(p[7]))
			"P":
				if loin and int(p[9]) != 0:
					continue
				t.encre(int(p[5]), co[int(p[6])])
				_pose(t, Vector3(a[0], a[2], a[1]), deg_to_rad(float(p[4])), a[6], a[7])
				if int(p[5]) == 15 and a[2] < 0.3 and not loin:
					_perron(t, Vector2(a[0], a[1]), deg_to_rad(float(p[4])), a[6] + 0.5, a[2] - 0.03, bas)
			"C":
				if loin:
					continue
				t.encre(int(p[6]), co[int(p[7])])
				_colonne(t, Vector2(a[0], a[1]), bas if int(p[3]) == 0 else a[2], a[3], a[4])
			"F":
				if loin:
					continue
				t.encre(int(p[8]), co[int(p[9])])
				_fronton(t, a[0], a[1], a[2], a[3], a[4], a[5], a[6])
			"X":
				t.encre(5, Color(0.09, 0.08, 0.08))
				_croix(t, Vector3(a[0], a[2], a[1]), a[3], int(p[5]), loin)
	if t.v.is_empty():
		return []
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = t.v
	arr[Mesh.ARRAY_NORMAL] = t.n
	arr[Mesh.ARRAY_COLOR] = t.c
	arr[Mesh.ARRAY_TEX_UV] = t.u
	arr[Mesh.ARRAY_TEX_UV2] = t.u2
	arr[Mesh.ARRAY_INDEX] = t.i
	return arr


static func _boite_(t: Toile, u0: float, u1: float, w0: float, w1: float, y0: float, y1: float, dessous: bool = true) -> void:
	var a: Array = [Vector2(u0, w0), Vector2(u1, w0), Vector2(u1, w1), Vector2(u0, w1)]
	for k in range(4):
		var p: Vector2 = a[k]
		var q: Vector2 = a[(k + 1) % 4]
		var d: Vector2 = (p + q) * 0.5 - (a[0] + a[2]) * 0.5
		t.face([Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y)], Vector3(d.x, 0, d.y))
	t.face([Vector3(u0, y1, w0), Vector3(u1, y1, w0), Vector3(u1, y1, w1), Vector3(u0, y1, w1)], Vector3.UP)
	if dessous and y0 > 0.5:
		t.face([Vector3(u0, y0, w0), Vector3(u1, y0, w0), Vector3(u1, y0, w1), Vector3(u0, y0, w1)], Vector3.DOWN)


## Pan de toit : plan `p` (rive en premier : p[0], p[1]), épaisseur de couverture puis manteau de neige à bord franc.
static func _pan(t: Toile, p: Array, gt: int, ct: Color, dehors: Vector3, rives: Array) -> void:
	var no: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	if no.y < 0.0:
		no = -no
	var pente: float = Vector2(no.x, no.z).length() / maxf(no.y, 0.01)
	var ne: float = EP_NEIGE * smoothstep(PENTE_NEIGE, 0.55, pente) if pente < PENTE_NEIGE else 0.0
	var ep: float = 0.16
	var n: int = p.size()
	for k in range(n):
		if not rives[k]:
			continue
		var a: Vector3 = p[k]
		var b: Vector3 = p[(k + 1) % n]
		var m: Vector3 = (a + b) * 0.5 - (p[0] + p[2]) * 0.5
		var d: Vector3 = Vector3(b.z - a.z, 0, a.x - b.x)
		if d.dot(m) < 0.0:
			d = -d
		t.encre(5 if gt != 9 and gt != 10 else gt, ct * 0.75)
		t.face([a, b, b + Vector3(0, ep, 0), a + Vector3(0, ep, 0)], d)
		if ne > 0.02:
			t.encre(4, Color.WHITE)
			t.face([a + Vector3(0, ep, 0), b + Vector3(0, ep, 0), b + Vector3(0, ep + ne, 0), a + Vector3(0, ep + ne, 0)], d)
	if ne > 0.02:
		t.encre(4, Color.WHITE)
	else:
		t.encre(gt, ct)
	var haut: Array = p.map(func(q: Vector3) -> Vector3: return q + Vector3(0, ep + ne, 0))
	t.face(haut, dehors)
	# dessous de l'avant-toit
	t.encre(5, Color(0.23, 0.16, 0.11))
	t.face(p, -dehors)


## Volume rectangulaire : u0, u1, w0, w1, y0, égout, faîtage. Toit : 0 deux pans (faîtage selon u), 1 deux pans (selon w), 2 croupe
## au chevet, 3 croupes aux deux bouts, 4 plat, 5 appentis montant vers w0, 6 appentis montant vers w1, 7 croupe côté façade.
static func _volume(t: Toile, a: Array, toit: int, gm: int, cm: Color, gt: int, ct: Color, bas: float, loin: bool, _res: int) -> void:
	var u0: float = a[0]
	var u1: float = a[1]
	var w0: float = a[2]
	var w1: float = a[3]
	var y0: float = bas if a[4] == 0.0 else a[4]
	var he: float = a[5]
	var hf: float = a[6]
	var deb: float = a[12]
	if toit == 1:
		# (le même, tourné d'un quart : on dessine selon w)
		var t2 := Toile.new()
		_volume(t2, [w0, w1, -u1, -u0, a[4], he, hf, 0, 0, 0, 0, 0, deb], 0, gm, cm, gt, ct, bas, loin, 0)
		var o: int = t.v.size()
		for k in range(t2.v.size()):
			t.v.append(Vector3(-t2.v[k].z, t2.v[k].y, t2.v[k].x))
			t.n.append(Vector3(-t2.n[k].z, t2.n[k].y, t2.n[k].x))
		t.c.append_array(t2.c)
		t.u.append_array(t2.u)
		t.u2.append_array(t2.u2)
		for k in t2.i:
			t.i.append(o + k)
		return
	var wm: float = (w0 + w1) * 0.5
	var dw: float = (w1 - w0) * 0.5
	var h0: float = he
	var h1_: float = he
	if toit == 5:
		h0 = hf
	elif toit == 6:
		h1_ = hf
	t.encre(gm, cm)
	t.face([Vector3(u0, y0, w0), Vector3(u1, y0, w0), Vector3(u1, h0, w0), Vector3(u0, h0, w0)], Vector3(0, 0, -1))
	t.face([Vector3(u0, y0, w1), Vector3(u1, y0, w1), Vector3(u1, h1_, w1), Vector3(u0, h1_, w1)], Vector3(0, 0, 1))
	for k in range(2):
		var u: float = u1 if k == 1 else u0
		var pignon: bool = toit == 0 or (toit == 2 and k == 0) or (toit == 7 and k == 1)
		var f: Array = [Vector3(u, y0, w0), Vector3(u, y0, w1), Vector3(u, h1_, w1)]
		if pignon:
			f.append(Vector3(u, hf, wm))
		elif toit == 7:
			f.append_array([Vector3(u, (he + hf) * 0.5, wm + dw * 0.5), Vector3(u, (he + hf) * 0.5, wm - dw * 0.5)])
		f.append(Vector3(u, h0, w0))
		t.face(f, Vector3(1 if k == 1 else -1, 0, 0))
	if toit == 4:
		_pan(t, [Vector3(u0 - deb, he, w0 - deb), Vector3(u1 + deb, he, w0 - deb), Vector3(u1 + deb, he, w1 + deb), Vector3(u0 - deb, he, w1 + deb)], gt, ct, Vector3.UP, [true, true, true, true])
		return
	if toit == 5 or toit == 6:
		var s: float = (hf - he) / (w1 - w0) * (1.0 if toit == 6 else -1.0)
		var y_en: Callable = func(w: float) -> float: return h0 + s * (w - w0)
		var wa: float = w0 - (deb if toit == 6 else 0.0)
		var wb: float = w1 + (deb if toit == 5 else 0.0)
		_pan(t, [Vector3(u0 - 0.2, y_en.call(wa), wa), Vector3(u1 + 0.2, y_en.call(wa), wa), Vector3(u1 + 0.2, y_en.call(wb), wb), Vector3(u0 - 0.2, y_en.call(wb), wb)], gt, ct, Vector3.UP, [toit == 6, true, toit == 5, true])
		return
	var p: float = (hf - he) / maxf(dw, 0.1)
	var yb: float = he - p * deb
	var c0: float = dw * (0.45 if toit == 7 else 0.9) if toit == 3 or toit == 7 else 0.0          # recul du faîtage aux croupes
	var c1: float = dw * 0.9 if toit == 2 or toit == 3 else 0.0
	c0 = minf(c0, (u1 - u0) * 0.5)
	c1 = minf(c1, (u1 - u0) * 0.5)
	var d0: float = deb * 0.8
	var f0: float = u0 + c0 if c0 > 0.0 else u0 - d0
	var f1: float = u1 - c1 if c1 > 0.0 else u1 + d0
	for sg in [-1.0, 1.0]:
		var wr: float = wm + sg * (dw + deb)
		if toit == 7:                  # demi-croupe de façade : le pignon monte à mi-toit, la croupe coiffe le reste
			_pan(t, [Vector3(u0 - d0, yb, wr), Vector3(u1 + d0, yb, wr), Vector3(f1, hf, wm), Vector3(f0, hf, wm), Vector3(u0 - d0, (he + hf) * 0.5, wm + sg * dw * 0.5)],
				gt, ct, Vector3(0, 1, sg), [true, true, false, false, true])
			continue
		_pan(t, [Vector3(u0 - d0, yb, wr), Vector3(u1 + d0, yb, wr), Vector3(f1, hf, wm), Vector3(f0, hf, wm)], gt, ct, Vector3(0, 1, sg), [true, c1 == 0.0, false, c0 == 0.0])
	if toit == 7:
		_pan(t, [Vector3(u0 - d0, (he + hf) * 0.5, wm - dw * 0.5), Vector3(u0 - d0, (he + hf) * 0.5, wm + dw * 0.5), Vector3(f0, hf, wm)], gt, ct, Vector3(-1, 1, 0), [true, false, false])
	elif c0 > 0.0:
		_pan(t, [Vector3(u0 - d0, yb, wm - dw - deb), Vector3(u0 - d0, yb, wm + dw + deb), Vector3(f0, hf, wm)], gt, ct, Vector3(-1, 1, 0), [true, false, false])
	if c1 > 0.0:
		_pan(t, [Vector3(u1 + d0, yb, wm - dw - deb), Vector3(u1 + d0, yb, wm + dw + deb), Vector3(f1, hf, wm)], gt, ct, Vector3(1, 1, 0), [true, false, false])


## Abside à pans : centre u, w, rayon, direction (0 : vers le chevet), pans du demi-tour, y0, égout, faîte, débord.
static func _abside(t: Toile, a: Array, dir: float, n: int, gm: int, cm: Color, gt: int, ct: Color, bas: float, loin: bool) -> void:
	var c: Vector2 = Vector2(a[0], a[1])
	var r: float = a[2]
	var y0: float = bas if a[5] == 0.0 else a[5]
	var he: float = a[6]
	var hf: float = a[7]
	var deb: float = 0.45
	if loin:
		n = mini(n, 4)
	for k in range(n):
		var e0: Vector2 = Vector2.from_angle(dir - PI * 0.5 + PI * float(k) / float(n))
		var e1: Vector2 = Vector2.from_angle(dir - PI * 0.5 + PI * float(k + 1) / float(n))
		var p0: Vector2 = c + e0 * r
		var p1: Vector2 = c + e1 * r
		var d: Vector3 = Vector3(e0.x + e1.x, 0, e0.y + e1.y)
		t.encre(gm, cm)
		t.face([Vector3(p0.x, y0, p0.y), Vector3(p1.x, y0, p1.y), Vector3(p1.x, he, p1.y), Vector3(p0.x, he, p0.y)], d)
		var yb: float = he - (hf - he) / r * deb
		var q0: Vector2 = c + e0 * (r + deb)
		var q1: Vector2 = c + e1 * (r + deb)
		_pan(t, [Vector3(q0.x, yb, q0.y), Vector3(q1.x, yb, q1.y), Vector3(c.x, hf, c.y)], gt, ct, d + Vector3(0, 2, 0), [true, false, false])


## Plan en trèfle : le toit de chaque lobe file en deux pans jusqu'au milieu (sinon le demi-cône reste ouvert derrière).
static func _faitage_lobe(t: Toile, a: Array, dir: float, gt: int, ct: Color) -> void:
	var c: Vector2 = Vector2(a[0], a[1])
	var r: float = a[2]
	var arr: Vector2 = -Vector2.from_angle(dir) * r
	var yb: float = a[6] - (a[7] - a[6]) / r * 0.45
	for sg in [-1.0, 1.0]:
		var o: Vector2 = Vector2.from_angle(dir + PI * 0.5 * sg)
		var q: Vector2 = c + o * (r + 0.45)
		_pan(t, [Vector3(q.x, yb, q.y), Vector3(q.x + arr.x, yb, q.y + arr.y), Vector3(c.x + arr.x, a[7], c.y + arr.y), Vector3(c.x, a[7], c.y)],
			gt, ct, Vector3(o.x, 1, o.y), [false, false, false, false])


## Anneaux d'un clocher : u, w, y0, nombre de côtés, genre, teinte, rotation (degrés), puis (rayon, hauteur au-dessus de y0)…
## Facettes à plat autour, normales adoucies en hauteur quand le galbe est doux (bulbes). Le premier et le dernier anneau sont fermés.
static func _anneaux(t: Toile, a: Array, n: int, loin: bool, rot: float) -> void:
	var c: Vector2 = Vector2(a[0], a[1])
	var y0: float = a[2]
	var an: Array = []
	for k in range(7, a.size() - 1, 2):
		an.append(Vector2(a[k], a[k + 1]))
	if loin and n > 6:
		n = 6 if n < 12 else 8
	if loin and an.size() > 5:
		# (de loin : un anneau sur deux, en gardant le ventre et la pointe)
		var l: Array = [an[0]]
		for k in range(1, an.size() - 1):
			if k % 2 == 0 or (an[k].x >= an[k - 1].x and an[k].x >= an[k + 1].x):
				l.append(an[k])
		l.append(an[an.size() - 1])
		an = l
	var ro: float = deg_to_rad(rot) + PI / float(n)
	var k_coin: float = 1.0 / cos(PI / float(n))
	var pente: Array = []                          # normale (dehors, haut) de chaque bande
	for k in range(an.size() - 1):
		var d: Vector2 = an[k + 1] - an[k]
		pente.append(Vector2(d.y, -d.x).normalized())
	for k in range(an.size() - 1):
		var n0: Vector2 = pente[k]
		var n1_: Vector2 = pente[k]
		if k > 0 and (pente[k - 1] as Vector2).dot(pente[k]) > 0.70:
			n0 = ((pente[k - 1] as Vector2) + (pente[k] as Vector2)).normalized()
		if k < an.size() - 2 and (pente[k + 1] as Vector2).dot(pente[k]) > 0.70:
			n1_ = ((pente[k + 1] as Vector2) + (pente[k] as Vector2)).normalized()
		for i in range(n):
			var e0: Vector2 = Vector2.from_angle(ro + TAU * float(i) / float(n)) * k_coin
			var e1: Vector2 = Vector2.from_angle(ro + TAU * float(i + 1) / float(n)) * k_coin
			var m: Vector2 = (e0 + e1).normalized()
			var p: Array = []
			var no: Array = []
			for s in [[e0, an[k], n0], [e1, an[k], n0], [e1, an[k + 1], n1_], [e0, an[k + 1], n1_]]:
				var q: Vector3 = Vector3(c.x + s[0].x * s[1].x, y0 + s[1].y, c.y + s[0].y * s[1].x)
				if not p.is_empty() and (q.distance_squared_to(p[p.size() - 1]) < 1e-6 or q.distance_squared_to(p[0]) < 1e-6):
					continue
				p.append(q)
				no.append(Vector3(m.x * s[2].x, s[2].y, m.y * s[2].x))
			if p.size() > 2:
				t.face(p, Vector3(m.x * (pente[k] as Vector2).x, (pente[k] as Vector2).y, m.y * (pente[k] as Vector2).x), [], Vector2.ZERO, no)
	for bout in [[an[0], Vector3.DOWN], [an[an.size() - 1], Vector3.UP]]:
		if bout[0].x > 0.06:
			var p2: Array = []
			for i in range(n):
				var e: Vector2 = Vector2.from_angle(ro + TAU * float(i) / float(n)) * k_coin * bout[0].x
				p2.append(Vector3(c.x + e.x, y0 + bout[0].y, c.y + e.y))
			t.face(p2, bout[1])


## Baie, porte, horloge, cadran solaire : rectangle posé à 4 cm du mur, tourné vers `dir` (0 : vers le chevet, 90 : vers w1).
static func _pose(t: Toile, p: Vector3, dir: float, hw: float, h: float) -> void:
	var nm: Vector3 = Vector3(cos(dir), 0, sin(dir))
	var tg: Vector3 = Vector3(nm.z, 0, -nm.x)
	var g: int = int(t.teinte.a * 16.0)
	var m: float = 0.0 if g == 11 or g == 12 else 0.22           # marge pour l'encadrement
	var o: Vector3 = p + nm * 0.04
	var y0: float = 0.0 if g != 11 and h > 0.0 else -hw
	var y1: float = h if g != 11 and h > 0.0 else hw
	if h <= 0.0:
		y0 -= m
	var s: Array = []
	var uv: Array = []
	for q in [Vector2(-hw - m, y0), Vector2(hw + m, y0), Vector2(hw + m, y1 + m), Vector2(-hw - m, y1 + m)]:
		s.append(o + tg * q.x + Vector3(0, q.y, 0))
		uv.append(q)
	t.face(s, nm, uv, Vector2(hw, maxf(h, 0.0) if g != 11 else 0.0))


## Palier de pierre et marches sous une porte, là où le terrain descend devant elle (sous la neige si le sol est plat).
static func _perron(t: Toile, c: Vector2, dir: float, hw: float, haut: float, bas: float) -> void:
	var nm: Vector3 = Vector3(cos(dir), 0, sin(dir))
	var tg: Vector3 = Vector3(nm.z, 0, -nm.x)
	var o: Vector3 = Vector3(c.x, 0, c.y)
	var n: int = clampi(int((haut - bas) / 0.17), 1, 12)
	var d0: float = -0.2
	t.encre(2, Color(0.60, 0.58, 0.54))
	for k in range(n):
		var y: float = haut - 0.17 * k
		var d1: float = 1.2 + 0.32 * k
		var a: Vector3 = o - tg * hw
		var b: Vector3 = o + tg * hw
		t.face([a + nm * d0 + Vector3(0, y, 0), b + nm * d0 + Vector3(0, y, 0), b + nm * d1 + Vector3(0, y, 0), a + nm * d1 + Vector3(0, y, 0)], Vector3.UP)
		var pied: float = y - 0.17 if k < n - 1 else bas
		t.face([a + nm * d1 + Vector3(0, pied, 0), b + nm * d1 + Vector3(0, pied, 0), b + nm * d1 + Vector3(0, y, 0), a + nm * d1 + Vector3(0, y, 0)], nm)
		for f in [[a, -tg], [b, tg]]:
			t.face([f[0] + nm * d0 + Vector3(0, bas, 0), f[0] + nm * d1 + Vector3(0, bas, 0), f[0] + nm * d1 + Vector3(0, y, 0), f[0] + nm * d0 + Vector3(0, y, 0)], f[1])
		d0 = d1


static func _colonne(t: Toile, c: Vector2, y0: float, y1: float, r: float) -> void:
	for i in range(8):
		var e0: Vector2 = Vector2.from_angle(TAU * float(i) / 8.0)
		var e1: Vector2 = Vector2.from_angle(TAU * float(i + 1) / 8.0)
		var n0: Vector3 = Vector3(e0.x, 0, e0.y)
		var n1_: Vector3 = Vector3(e1.x, 0, e1.y)
		var p0: Vector3 = Vector3(c.x, 0, c.y) + n0 * r
		var p1: Vector3 = Vector3(c.x, 0, c.y) + n1_ * r
		t.face([p0 + Vector3(0, y0, 0), p1 + Vector3(0, y0, 0), p1 + Vector3(0, y1, 0), p0 + Vector3(0, y1, 0)], n0 + n1_, [], Vector2.ZERO, [n0, n1_, n1_, n0])
	_boite_(t, c.x - r * 1.35, c.x + r * 1.35, c.y - r * 1.35, c.y + r * 1.35, y1 - 0.12, y1 + 0.10)


## Fronton triangulaire : u, épaisseur (vers la façade), w0, w1, y du bas, y de la pointe, débord de corniche.
static func _fronton(t: Toile, u: float, ep: float, w0: float, w1: float, y0: float, y1: float, co: float) -> void:
	var wm: float = (w0 + w1) * 0.5
	var a: Array = [Vector3(u - ep, y0, w0), Vector3(u - ep, y0, w1), Vector3(u - ep, y1, wm)]
	t.face(a, Vector3(-1, 0, 0))
	t.face([Vector3(u + ep, y0, w0), Vector3(u + ep, y0, w1), Vector3(u + ep, y1, wm)], Vector3(1, 0, 0))
	_boite_(t, u - ep - co, u + ep, w0 - co, w1 + co, y0 - 0.22, y0)
	for s in [[w0 - co, wm], [w1 + co, wm]]:
		var h: float = 0.20
		var p0: Vector3 = Vector3(0, y0, s[0])
		var p1: Vector3 = Vector3(0, y1 + co * 0.5, s[1])
		var g: Vector3 = Vector3(u - ep - co, 0, 0)
		var d: Vector3 = Vector3(u + ep, 0, 0)
		t.face([p0 + g, p1 + g, p1 + g + Vector3(0, h, 0), p0 + g + Vector3(0, h, 0)], Vector3(-1, 0, 0))
		t.face([p0 + g + Vector3(0, h, 0), p1 + g + Vector3(0, h, 0), p1 + d + Vector3(0, h, 0), p0 + d + Vector3(0, h, 0)], Vector3.UP)
		t.face([p0 + g, p1 + g, p1 + d, p0 + d], Vector3.DOWN)


## Croix de fer (h : hauteur), et un coq au bout si `coq`. Dans le plan de la façade.
static func _croix(t: Toile, p: Vector3, h: float, coq: int, loin: bool) -> void:
	var e: float = 0.05 if not loin else 0.09
	_boite_(t, p.x - e, p.x + e, p.z - e, p.z + e, p.y - 0.3, p.y + h, false)
	if loin:
		return
	_boite_(t, p.x - e, p.x + e, p.z - h * 0.26, p.z + h * 0.26, p.y + h * 0.58, p.y + h * 0.58 + 2.0 * e, false)
	t.encre(9, Color(0.72, 0.55, 0.22))
	var b: float = 0.10
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		for s in [1.0, -1.0]:
			var q: Vector3 = Vector3(d.z, 0, d.x) * b
			t.face([p + d * b + Vector3(0, 0.05, 0), p + q + Vector3(0, 0.05, 0), p + Vector3(0, 0.05 + b * 1.3 * s, 0)], d + q / b + Vector3(0, s, 0))
	if coq != 0:
		var y: float = p.y + h
		for s2 in [-1.0, 1.0]:
			t.face([Vector3(p.x + 0.02 * s2, y, p.z - 0.06), Vector3(p.x + 0.02 * s2, y + 0.16, p.z - 0.30), Vector3(p.x + 0.02 * s2, y + 0.36, p.z - 0.24), Vector3(p.x + 0.02 * s2, y + 0.20, p.z + 0.02),
				Vector3(p.x + 0.02 * s2, y + 0.38, p.z + 0.18), Vector3(p.x + 0.02 * s2, y + 0.12, p.z + 0.20)], Vector3(s2, 0, 0))
