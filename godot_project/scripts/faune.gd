class_name Faune
extends Node3D
## Faune du domaine autour de la caméra (point 47 de la feuille de route, retour d'essai PC/PWA : « marmottes qui se
## promènent, hors pistes, l'été et au printemps, cachées l'hiver ; chocards à bec jaune toute l'année, en bandes
## autour des gares et des terrasses ; vautours barbus planant haut au-dessus des crêtes, rares ; chamois en hardes
## sur les pentes raides hors piste, toute l'année ; un dahu, pattes plus courtes d'un côté, toujours à flanc dans le
## même sens, très rare, pique dédiée »).
## Une MultiMesh par maillage (corps, ailes) ; quelques dizaines d'animaux au plus, de jour seulement. Maillages
## procéduraux à couleurs de sommets, une seule matière. Quand on approche : une pique (signal `croise`), les
## marmottes rentrent au terrier, les chamois s'enfuient vers l'amont.

signal croise(type: String)

var relief: ReliefBuilder = null
## Hors piste ? (DomaineSkiable.hors_piste) — posé par le domaine.
var hors_piste: Callable = Callable()
## Gares des remontées proches (positions monde), pour les chocards — posé par le domaine (peut rester vide).
var gares: Callable = Callable()
## Nuit (0..1), posé par main comme pour les skieurs.
var nuit: float = 0.0
## Forcer une espèce (captures, bancs) : toutes présentes, sans tirage ni saison.
var tout_forcer: bool = false

const PORTEE_SOL: float = 320.0
const PORTEE_CIEL: float = 700.0
const R_PIQUE: Dictionary = {"marmotte": 35.0, "chamois": 70.0, "chocard": 25.0, "vautour": 350.0, "dahu": 90.0}
const ATTENTE_PIQUE: float = 40.0

var _rng := RandomNumberGenerator.new()
var _mm: Dictionary = {}                 # nom de maillage → MultiMeshInstance3D
var _n: Dictionary = {}                  # nom → places prises à cette image
var _groupes: Array = []                 # {type, c (Vector3 centre), membres: [...], ...}
var _t_maj: float = 0.0
var _t_pique: float = 0.0
var _vus: Dictionary = {}                # id de groupe → true (pique déjà dite)
var _n_ids: int = 0
var _t: float = 0.0


func preparer(r: ReliefBuilder) -> void:
	relief = r
	_rng.seed = 47
	# (ombrage cuit dans les couleurs de sommets, matière non éclairée : éclairée par la scène, elle sortait noire)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED      # (ailes gauches en miroir)
	var mailles: Dictionary = {
		"marmotte": _marmotte(false), "marmotte_debout": _marmotte(true), "chamois": _quadrupede(false),
		"dahu": _quadrupede(true), "chocard": _oiseau_corps(0.34, Color(0.05, 0.05, 0.06), Color(0.95, 0.80, 0.10)),
		"chocard_aile": _aile(0.36, 0.13, Color(0.06, 0.06, 0.07)),
		"vautour": _oiseau_corps(1.05, Color(0.85, 0.55, 0.30), Color(0.20, 0.18, 0.16)),
		"vautour_aile": _aile(1.35, 0.42, Color(0.20, 0.19, 0.18))}
	var nmax: Dictionary = {"marmotte": 12, "marmotte_debout": 12, "chamois": 16, "dahu": 1, "chocard": 24,
		"chocard_aile": 48, "vautour": 1, "vautour_aile": 2}
	for k in mailles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mailles[k]
		mm.instance_count = int(nmax[k])
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "Faune_" + k
		mi.multimesh = mm
		mi.material_override = mat
		mi.top_level = true
		mi.extra_cull_margin = PORTEE_CIEL
		# (sans ombre portée, comme les skieurs : petites et lointaines, elles s'ombraient elles-mêmes et sortaient noires)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mm[k] = mi


# --- saison, présence ------------------------------------------------------------------------------------------

static func mois() -> int:
	return int(HeureJeu.maintenant().get("month", 1))


## Marmottes : sorties d'avril-mai à septembre-octobre, en hibernation le reste de l'année.
static func marmottes_dehors() -> bool:
	var m: int = mois()
	return m >= 5 and m <= 9


## Tirage stable par tranche de `periode` s (même résultat pour tout le monde, sans hasard d'une image à l'autre).
static func tirage(graine: int, periode: float) -> float:
	return float(hash(graine * 7919 + int(HeureJeu.unix_utc() / periode)) & 0xFFFF) / 65535.0


func _process(delta: float) -> void:
	if relief == null or _mm.is_empty() or not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	_t += delta
	var pc: Vector3 = cam.global_position
	_t_maj -= delta
	_t_pique -= delta
	if _t_maj <= 0.0:
		_t_maj = 3.0
		_gerer_groupes(pc)
	for k in _n:
		_n[k] = 0
	for k2 in _mm:
		_n[k2] = 0
	for gr in _groupes:
		match String(gr["type"]):
			"marmotte":
				_marmottes(gr, pc, delta)
			"chamois", "dahu":
				_chamois(gr, pc, delta)
			"chocard":
				_chocards(gr, delta)
			"vautour":
				_vautour(gr, delta)
		# pique : une fois par groupe, quand on s'approche (et pas plus d'une toutes les ATTENTE_PIQUE s)
		var t: String = gr["type"]
		var c: Vector3 = gr.get("vu_en", gr["c"])
		if not _vus.has(int(gr["id"])) and _t_pique <= 0.0 and c.distance_to(pc) < float(R_PIQUE[t]):
			_vus[int(gr["id"])] = true
			_t_pique = ATTENTE_PIQUE
			croise.emit(t)
	for k3 in _mm:
		(_mm[k3] as MultiMeshInstance3D).multimesh.visible_instance_count = int(_n[k3])


func _poser(nom: String, xf: Transform3D) -> void:
	var mm: MultiMesh = (_mm[nom] as MultiMeshInstance3D).multimesh
	var i: int = int(_n.get(nom, 0))
	if i >= mm.instance_count:
		return
	mm.set_instance_transform(i, xf)
	_n[nom] = i + 1


# --- groupes : apparition, retrait ----------------------------------------------------------------------------

func _gerer_groupes(pc: Vector3) -> void:
	var jour: bool = nuit < 0.5
	var leger: bool = PerfManager.allege or OS.has_feature("web")
	var voulus: Dictionary = {
		"marmotte": (2 if not leger else 1) if (jour and (marmottes_dehors() or tout_forcer)) else 0,
		"chamois": (2 if not leger else 1) if jour else 0,
		"chocard": 1 if jour else 0,
		"vautour": 1 if jour and (tout_forcer or tirage(11, 1800.0) < 0.25) else 0,
		"dahu": 1 if jour and (tout_forcer or tirage(23, 1200.0) < 0.03) else 0,
	}
	# trop loin, ou plus voulus : retirés
	for k in range(_groupes.size() - 1, -1, -1):
		var gr: Dictionary = _groupes[k]
		var t: String = gr["type"]
		var portee: float = PORTEE_CIEL if t in ["vautour", "chocard"] else PORTEE_SOL
		if (gr["c"] as Vector3).distance_to(pc) > portee * 1.3 or int(voulus[t]) <= 0:
			_groupes.remove_at(k)
	for t2 in voulus:
		var n: int = _groupes.filter(func(g: Dictionary) -> bool: return g["type"] == t2).size()
		var essais: int = 0
		while n < int(voulus[t2]) and essais < 6:
			essais += 1
			var gr2: Dictionary = _nouveau_groupe(String(t2), pc)
			if not gr2.is_empty():
				_groupes.append(gr2)
				n += 1


## Point de terrain autour de pc, entre r0 et r1, de pente dans [p0, p1] (degrés), hors piste si demandé ; INF sinon.
func _point(pc: Vector3, r0: float, r1: float, p0: float, p1: float, hors: bool) -> Vector3:
	for k in range(12):
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(r0, r1)
		var x: float = pc.x + cos(a) * r
		var z: float = pc.z + sin(a) * r
		if relief.has_method("dans_le_bloc") and not relief.dans_le_bloc(x, z):
			continue
		var n: Vector3 = relief.normale_sol(x, z, 3.0)
		var pente: float = rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
		if pente < p0 or pente > p1:
			continue
		var p: Vector3 = Vector3(x, relief.hauteur_sol(x, z), z)
		if hors and hors_piste.is_valid() and not bool(hors_piste.call(p)):
			continue
		return p
	return Vector3.INF


func _nouveau_groupe(t: String, pc: Vector3) -> Dictionary:
	_n_ids += 1
	var gr: Dictionary = {"type": t, "id": _n_ids, "membres": []}
	match t:
		"marmotte":
			var c: Vector3 = _point(pc, 90.0, 260.0, 3.0, 28.0, true)
			if c == Vector3.INF:
				return {}
			gr["c"] = c
			for k in range(_rng.randi_range(3, 5)):
				var o: Vector2 = Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
				gr["membres"].append({"q": Vector2(c.x, c.z) + o, "cap": _rng.randf() * TAU, "etat": "marche",
					"t": _rng.randf_range(1.0, 6.0), "cache": 0.0})
		"chamois", "dahu":
			var c2: Vector3 = _point(pc, 110.0, 290.0, 28.0 if t == "chamois" else 22.0, 48.0, true)
			if c2 == Vector3.INF:
				return {}
			gr["c"] = c2
			var nb: int = 1 if t == "dahu" else _rng.randi_range(3, 7)
			for k2 in range(nb):
				var o2: Vector2 = Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-10, 10))
				gr["membres"].append({"q": Vector2(c2.x, c2.z) + o2, "cap": _rng.randf() * TAU, "etat": "broute",
					"t": _rng.randf_range(2.0, 8.0)})
			# dahu : toujours à flanc, dans le même sens (versant à sa gauche : pattes gauches plus courtes)
			gr["sens"] = 1.0
		"chocard":
			var c3: Vector3 = Vector3.INF
			if gares.is_valid():
				var best: float = 450.0
				for gp in gares.call():
					var dg: float = (gp as Vector3).distance_to(pc)
					if dg < best:
						best = dg
						c3 = gp
			if c3 == Vector3.INF:
				c3 = _point(pc, 40.0, 160.0, 0.0, 60.0, false)
			if c3 == Vector3.INF:
				return {}
			gr["c"] = c3
			for k3 in range(_rng.randi_range(6, 12)):
				gr["membres"].append({"r": _rng.randf_range(12.0, 40.0), "h": _rng.randf_range(8.0, 30.0),
					"a": _rng.randf() * TAU, "w": _rng.randf_range(0.35, 0.7) * (1.0 if _rng.randf() < 0.8 else -1.0),
					"ph": _rng.randf() * TAU})
		"vautour":
			# au-dessus du point le plus haut alentour (crête)
			var best_p: Vector3 = Vector3.INF
			for k4 in range(24):
				var a4: float = _rng.randf() * TAU
				var r4: float = _rng.randf_range(150.0, 600.0)
				var x4: float = pc.x + cos(a4) * r4
				var z4: float = pc.z + sin(a4) * r4
				var y4: float = relief.hauteur_sol(x4, z4)
				if best_p == Vector3.INF or y4 > best_p.y:
					best_p = Vector3(x4, y4, z4)
			if best_p == Vector3.INF:
				return {}
			gr["c"] = best_p
			gr["membres"].append({"r": _rng.randf_range(90.0, 160.0), "h": _rng.randf_range(120.0, 220.0),
				"a": _rng.randf() * TAU, "w": 0.06 * (1.0 if _rng.randf() < 0.5 else -1.0)})
	return gr


# --- comportements --------------------------------------------------------------------------------------------

func _sol(q: Vector2) -> Vector3:
	return Vector3(q.x, relief.hauteur_sol(q.x, q.y), q.y)


## Repère posé au sol : cap (rad, 0 = −Z), d'aplomb à 60 % (les bêtes restent à peu près debout).
func _repere(p: Vector3, cap: float, n: Vector3) -> Basis:
	var nb: Vector3 = Vector3.UP.slerp(n, 0.4).normalized()
	return Basis(Quaternion(Vector3.UP, nb)) * Basis(Vector3.UP, cap)


func _marmottes(gr: Dictionary, pc: Vector3, delta: float) -> void:
	var c: Vector3 = gr["c"]
	var proche: bool = Vector2(pc.x, pc.z).distance_to(Vector2(c.x, c.z)) < 22.0
	for m in gr["membres"]:
		var q: Vector2 = m["q"]
		# on approche : sifflement (pique) et tout le monde au terrier ; on s'éloigne : elles ressortent
		m["cache"] = clampf(float(m["cache"]) + (delta if proche else -delta * 0.15), 0.0, 1.0)
		if float(m["cache"]) >= 1.0:
			continue
		m["t"] = float(m["t"]) - delta
		if float(m["t"]) <= 0.0:
			m["etat"] = "debout" if (m["etat"] == "marche" and _rng.randf() < 0.45) else "marche"
			m["t"] = _rng.randf_range(2.0, 7.0)
			m["cap"] = float(m["cap"]) + _rng.randf_range(-1.6, 1.6)
		if m["etat"] == "marche" and not proche:
			var dir: Vector2 = Vector2(-sin(float(m["cap"])), -cos(float(m["cap"])))
			q += dir * 0.5 * delta
			# (elles restent près de la colonie)
			if q.distance_to(Vector2(c.x, c.z)) > 9.0:
				m["cap"] = atan2(-(c.x - q.x), -(c.z - q.y))
			m["q"] = q
		var p: Vector3 = _sol(q)
		# (au terrier : elles s'enfoncent)
		p.y -= float(m["cache"]) * 0.5
		var b: Basis = _repere(p, float(m["cap"]), relief.normale_sol(q.x, q.y, 1.0))
		_poser("marmotte_debout" if m["etat"] == "debout" or proche else "marmotte", Transform3D(b, p))


func _chamois(gr: Dictionary, pc: Vector3, delta: float) -> void:
	var dahu: bool = gr["type"] == "dahu"
	var c: Vector3 = gr["c"]
	var fuite: bool = not dahu and Vector2(pc.x, pc.z).distance_to(Vector2(c.x, c.z)) < 55.0
	var cq: Vector2 = Vector2.ZERO
	for m in gr["membres"]:
		var q: Vector2 = m["q"]
		var n: Vector3 = relief.normale_sol(q.x, q.y, 2.0)
		var amont: Vector2 = -Vector2(n.x, n.z).normalized() if Vector2(n.x, n.z).length() > 0.02 else Vector2(0, -1)
		var v: float = 0.0
		if dahu:
			# à flanc, toujours dans le même sens : l'amont à sa gauche
			var flanc: Vector2 = Vector2(amont.y, -amont.x) * float(gr["sens"])
			m["cap"] = atan2(-flanc.x, -flanc.y)
			v = 0.7
		elif fuite:
			# vers l'amont, en s'écartant du joueur
			var loin: Vector2 = (q - Vector2(pc.x, pc.z)).normalized()
			var d2: Vector2 = (amont * 0.7 + loin * 0.5).normalized()
			m["cap"] = lerp_angle(float(m["cap"]), atan2(-d2.x, -d2.y), minf(1.0, delta * 4.0))
			v = 7.0
		else:
			m["t"] = float(m["t"]) - delta
			if float(m["t"]) <= 0.0:
				m["etat"] = "marche" if m["etat"] == "broute" else "broute"
				m["t"] = _rng.randf_range(3.0, 10.0)
				m["cap"] = float(m["cap"]) + _rng.randf_range(-1.2, 1.2)
			if m["etat"] == "marche":
				v = 0.5
				if q.distance_to(Vector2(c.x, c.z)) > 16.0:
					m["cap"] = atan2(-(c.x - q.x), -(c.z - q.y))
		q += Vector2(-sin(float(m["cap"])), -cos(float(m["cap"]))) * v * delta
		m["q"] = q
		cq += q
		var p: Vector3 = _sol(q)
		var b: Basis = _repere(p, float(m["cap"]), n) if not dahu else Basis(Vector3.UP, float(m["cap"]))
		_poser("dahu" if dahu else "chamois", Transform3D(b, p))
	if not gr["membres"].is_empty():
		cq /= float(gr["membres"].size())
		gr["vu_en"] = _sol(cq)
		if fuite or dahu:
			gr["c"] = gr["vu_en"]


func _chocards(gr: Dictionary, delta: float) -> void:
	var c: Vector3 = gr["c"]
	var y0: float = relief.hauteur_sol(c.x, c.z)
	for m in gr["membres"]:
		m["a"] = float(m["a"]) + float(m["w"]) * delta
		var a: float = m["a"]
		var r: float = float(m["r"]) * (1.0 + 0.15 * sin(_t * 0.3 + float(m["ph"])))
		var p: Vector3 = Vector3(c.x + cos(a) * r, y0 + float(m["h"]) + 3.0 * sin(_t * 0.5 + float(m["ph"])), c.z + sin(a) * r)
		# tangente au cercle ; penché vers l'intérieur
		var tg: Vector3 = Vector3(-sin(a), 0, cos(a)) * signf(float(m["w"]))
		var cap: float = atan2(-tg.x, -tg.z)
		var b: Basis = Basis(Vector3.UP, cap) * Basis(Vector3.BACK, 0.35 * signf(float(m["w"])))
		_poser("chocard", Transform3D(b, p))
		var battement: float = 0.6 * sin(_t * 9.0 + float(m["ph"]))
		for s in [-1.0, 1.0]:
			var ba: Basis = b * Basis(Vector3.BACK, s * battement) * Basis.from_scale(Vector3(s, 1, 1))
			_poser("chocard_aile", Transform3D(ba, p + b * Vector3(s * 0.05, 0.03, -0.02)))


func _vautour(gr: Dictionary, delta: float) -> void:
	var c: Vector3 = gr["c"]
	for m in gr["membres"]:
		m["a"] = float(m["a"]) + float(m["w"]) * delta
		var a: float = m["a"]
		var r: float = float(m["r"])
		var p: Vector3 = Vector3(c.x + cos(a) * r, c.y + float(m["h"]) + 8.0 * sin(_t * 0.07), c.z + sin(a) * r)
		var tg: Vector3 = Vector3(-sin(a), 0, cos(a)) * signf(float(m["w"]))
		var b: Basis = Basis(Vector3.UP, atan2(-tg.x, -tg.z)) * Basis(Vector3.BACK, 0.25 * signf(float(m["w"])))
		_poser("vautour", Transform3D(b, p))
		# ailes à plat, légèrement relevées (vol plané, pas de battement)
		for s in [-1.0, 1.0]:
			_poser("vautour_aile", Transform3D(b * Basis(Vector3.BACK, s * 0.08) * Basis.from_scale(Vector3(s, 1, 1)), p + b * Vector3(s * 0.12, 0.05, 0)))
		gr["vu_en"] = p


# --- maillages procéduraux (couleurs de sommets) ---------------------------------------------------------------

static func _ajout(st: SurfaceTool, m: Mesh, xf: Transform3D, c: Color) -> void:
	var arr: Array = m.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var nb: Basis = xf.basis.inverse().transposed()
	var ordre: PackedInt32Array = idx
	if ordre.is_empty():
		ordre.resize(vs.size())
		for i in range(vs.size()):
			ordre[i] = i
	for i in ordre:
		var n: Vector3 = (nb * ns[i]).normalized()
		# lumière cuite : soleil haut, un peu de côté ; dessous dans l'ombre
		var l: float = 0.55 + 0.45 * maxf(n.dot(Vector3(0.35, 0.85, 0.40).normalized()), 0.0) - 0.15 * maxf(-n.y, 0.0)
		st.set_color(Color(c.r * l, c.g * l, c.b * l, c.a))
		st.set_normal(n)
		st.add_vertex(xf * vs[i])


static func _boite(st: SurfaceTool, t: Vector3, c: Vector3, col: Color, b: Basis = Basis()) -> void:
	var bm := BoxMesh.new()
	bm.size = t
	_ajout(st, bm, Transform3D(b, c), col)


static func _boule(st: SurfaceTool, r: Vector3, c: Vector3, col: Color) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 10
	sm.rings = 6
	_ajout(st, sm, Transform3D(Basis.from_scale(r * 2.0), c), col)


static func _fin(st: SurfaceTool) -> ArrayMesh:
	st.index()
	return st.commit()


## Marmotte : corps rond brun, ventre clair, tête, petites oreilles, queue sombre ; à quatre pattes ou dressée.
static func _marmotte(debout: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brun := Color(0.47, 0.35, 0.22)
	var clair := Color(0.72, 0.60, 0.42)
	var sombre := Color(0.22, 0.16, 0.10)
	if debout:
		_boule(st, Vector3(0.13, 0.22, 0.12), Vector3(0, 0.25, 0), brun)
		_boule(st, Vector3(0.10, 0.17, 0.06), Vector3(0, 0.24, -0.08), clair)
		_boule(st, Vector3(0.08, 0.075, 0.085), Vector3(0, 0.49, -0.02), brun)
		_boule(st, Vector3(0.04, 0.03, 0.03), Vector3(0, 0.47, -0.10), sombre)
		for s in [-1.0, 1.0]:
			_boule(st, Vector3(0.02, 0.02, 0.012), Vector3(s * 0.055, 0.55, 0.0), sombre)
			_boite(st, Vector3(0.03, 0.10, 0.03), Vector3(s * 0.06, 0.30, -0.10), brun)
		_boite(st, Vector3(0.04, 0.03, 0.18), Vector3(0, 0.03, 0.12), sombre)
	else:
		_boule(st, Vector3(0.14, 0.12, 0.25), Vector3(0, 0.13, 0), brun)
		_boule(st, Vector3(0.11, 0.06, 0.18), Vector3(0, 0.07, -0.02), clair)
		_boule(st, Vector3(0.08, 0.07, 0.09), Vector3(0, 0.19, -0.27), brun)
		_boule(st, Vector3(0.04, 0.03, 0.03), Vector3(0, 0.17, -0.35), sombre)
		for s in [-1.0, 1.0]:
			_boule(st, Vector3(0.02, 0.02, 0.012), Vector3(s * 0.055, 0.25, -0.25), sombre)
			for dz in [-0.14, 0.12]:
				_boite(st, Vector3(0.04, 0.07, 0.05), Vector3(s * 0.08, 0.035, dz), sombre)
		_boite(st, Vector3(0.05, 0.04, 0.17), Vector3(0, 0.12, 0.29), sombre, Basis(Vector3.RIGHT, 0.4))
	return _fin(st)


## Chamois (ou dahu) : corps brun foncé, pattes fines, cou, tête blanche à bandeaux noirs, cornes en crochet.
## Dahu : pattes gauches (côté amont, à flanc) plus courtes de 22 cm, poil plus gris, l'air ahuri.
static func _quadrupede(dahu: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var robe := Color(0.25, 0.17, 0.11) if not dahu else Color(0.48, 0.44, 0.38)
	var noir := Color(0.06, 0.05, 0.05)
	var blanc := Color(0.90, 0.88, 0.82)
	var h: float = 0.62                       # hauteur du ventre
	_boule(st, Vector3(0.22, 0.22, 0.55), Vector3(0, h + 0.18, 0), robe)
	for s in [-1.0, 1.0]:
		var court: float = 0.22 if (dahu and s < 0.0) else 0.0
		for dz in [-0.38, 0.36]:
			var lp: float = h + 0.05 - court
			_boite(st, Vector3(0.06, lp, 0.07), Vector3(s * 0.12, court + lp * 0.5, dz), robe.darkened(0.3))
			_boite(st, Vector3(0.07, 0.05, 0.09), Vector3(s * 0.12, court + 0.025, dz - 0.01), noir)
	# cou et tête
	_boite(st, Vector3(0.13, 0.36, 0.14), Vector3(0, h + 0.42, -0.50), robe, Basis(Vector3.RIGHT, 0.45))
	_boule(st, Vector3(0.09, 0.10, 0.17), Vector3(0, h + 0.62, -0.66), blanc)
	for s2 in [-1.0, 1.0]:
		_boite(st, Vector3(0.02, 0.05, 0.16), Vector3(s2 * 0.07, h + 0.63, -0.68), noir)
		# cornes en crochet
		_boite(st, Vector3(0.025, 0.15, 0.025), Vector3(s2 * 0.04, h + 0.76, -0.60), noir)
		_boite(st, Vector3(0.025, 0.025, 0.06), Vector3(s2 * 0.04, h + 0.83, -0.57), noir)
		_boite(st, Vector3(0.02, 0.06, 0.04), Vector3(s2 * 0.08, h + 0.72, -0.58), robe)
	_boite(st, Vector3(0.05, 0.08, 0.06), Vector3(0, h + 0.28, 0.55), noir)
	if dahu:
		# yeux ronds, écarquillés
		for s3 in [-1.0, 1.0]:
			_boule(st, Vector3(0.03, 0.03, 0.03), Vector3(s3 * 0.08, h + 0.68, -0.73), blanc)
	return _fin(st)


## Corps d'oiseau (repère : −Z devant) : fuseau, tête, bec ; ailes à part (_aile).
static func _oiseau_corps(l: float, col: Color, bec: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_boule(st, Vector3(l * 0.17, l * 0.17, l * 0.5), Vector3.ZERO, col)
	_boule(st, Vector3(l * 0.13, l * 0.13, l * 0.14), Vector3(0, l * 0.05, -l * 0.46), col)
	_boite(st, Vector3(l * 0.05, l * 0.04, l * 0.12), Vector3(0, l * 0.03, -l * 0.6), bec)
	# queue (vautour barbu : longue, en losange)
	_boite(st, Vector3(l * 0.22, l * 0.02, l * 0.35), Vector3(0, 0, l * 0.55), col.darkened(0.2))
	return _fin(st)


## Aile droite (x > 0), du corps vers l'extérieur ; l'aile gauche est la même, en miroir (échelle −1 en x).
static func _aile(envergure_demi: float, corde: float, col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_boite(st, Vector3(envergure_demi, 0.015, corde), Vector3(envergure_demi * 0.5, 0, 0), col)
	# rémiges : bout digité, un peu plus étroit
	for k in range(4):
		_boite(st, Vector3(envergure_demi * 0.16, 0.012, corde * 0.18),
			Vector3(envergure_demi * 1.05, 0, (float(k) - 1.5) * corde * 0.22), col.darkened(0.1))
	return _fin(st)
