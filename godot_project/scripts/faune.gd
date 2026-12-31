class_name Faune
extends Node3D
## Faune du domaine autour de la caméra (point 47 de la feuille de route, retour d'essai PC/PWA : « marmottes qui se
## promènent, hors pistes, l'été et au printemps, cachées l'hiver ; chocards à bec jaune toute l'année, en bandes
## autour des gares et des terrasses ; gypaètes barbus planant haut au-dessus des crêtes, rares ; chamois en hardes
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
const R_PIQUE: Dictionary = {"marmotte": 35.0, "chamois": 70.0, "bouquetin": 45.0, "chocard": 25.0, "vautour": 350.0, "dahu": 90.0}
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
## Sifflement d'alarme de la marmotte (enregistrement réel, Savoie ; crédits dans docs/CREDITS.md), joué à la colonie quand
## elle se dresse à votre approche.
var _siffle: AudioStreamPlayer3D = null
const SONS_SIFFLE: Array = ["res://sounds/marmotte_sifflement_1.wav", "res://sounds/marmotte_sifflement_2.wav"]
## Cris du chocard à bec jaune (enregistrements réels ; crédits dans docs/CREDITS.md), lancés en vol par un oiseau de la
## bande, à intervalles irréguliers. Tirage à part : celui des animaux ne change pas.
var _cri_chocard: AudioStreamPlayer3D = null
var _rng_cri := RandomNumberGenerator.new()
const SONS_CHOCARD: Array = ["res://sounds/chocard_cri_1.wav", "res://sounds/chocard_cri_2.wav",
	"res://sounds/chocard_cri_3.wav", "res://sounds/chocard_cri_4.wav", "res://sounds/chocard_cri_5.wav"]
const PORTEE_CRI: float = 280.0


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
		"dahu": _quadrupede(true), "bouquetin": _quadrupede(false, true), "chocard": _oiseau_corps(0.34, Color(0.05, 0.05, 0.06), Color(0.95, 0.80, 0.10)),
		"chocard_aile": _aile(0.36, 0.13, Color(0.06, 0.06, 0.07)),
		"vautour": _oiseau_corps(1.05, Color(0.85, 0.55, 0.30), Color(0.20, 0.18, 0.16)),
		"vautour_aile": _aile(1.35, 0.42, Color(0.20, 0.19, 0.18))}
	var nmax: Dictionary = {"marmotte": 30, "marmotte_debout": 30, "chamois": 24, "dahu": 3, "bouquetin": 18, "chocard": 24,
		"chocard_aile": 48, "vautour": 1, "vautour_aile": 2}
	for k in mailles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		# (couleur d'instance blanche : sans elle, le rendu Compatibility — PWA, PC en secours — lit une couleur nulle
		# et le nuanceur des pattes, ALBEDO = COLOR.rgb, rend les bêtes noires ; relevé du simulateur du funiculaire,
		# 15/12/2026)
		mm.use_colors = true
		mm.mesh = mailles[k]
		mm.instance_count = int(nmax[k])
		for i_c in range(mm.instance_count):
			mm.set_instance_color(i_c, Color.WHITE)
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "Faune_" + k
		mi.multimesh = mm
		match String(k):
			"chamois", "dahu", "bouquetin":
				mi.material_override = _matiere_pattes(0.60, 0.56, -0.38, 0.82, 0.50)
			"marmotte":
				mi.material_override = _matiere_pattes(0.12, 0.09, -9.0, 0.2, 0.60)
			_:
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
			"chamois", "dahu", "bouquetin":
				_chamois(gr, pc, delta)
			"chocard":
				_chocards(gr, pc, delta)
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


## Pattes qui marchent, tête qui broute (demande du 02/12/2026 : « ils peuvent marcher avec leurs pattes ») : le nuanceur
## fait tourner chaque patte autour de la hanche (allure diagonale) et baisse le cou. Donnée d'instance : phase (tours),
## amplitude (0 à 1), cou baissé (0 à 1).
const NUANCEUR_PATTES: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float hanche = 0.6;
uniform float seuil = 0.5;
uniform float angle_max = 0.55;
uniform float cou_z = -0.36;
uniform float cou_y = 0.8;
void vertex() {
	float ph = INSTANCE_CUSTOM.r * 6.2831853;
	float am = INSTANCE_CUSTOM.g;
	if (VERTEX.y < seuil) {
		float cote = VERTEX.x > 0.0 ? 1.0 : -1.0;
		float bout = VERTEX.z > 0.05 ? 1.0 : -1.0;
		float phase = ph + (cote * bout > 0.0 ? 0.0 : 3.14159265);
		float w = smoothstep(seuil, seuil * 0.6, VERTEX.y);
		float a = sin(phase) * angle_max * am * w;
		float lever = max(cos(phase), 0.0) * am * 0.10 * hanche * w;
		float dy = VERTEX.y - hanche;
		float zc = bout > 0.0 ? 0.36 : -0.26;
		float dz = VERTEX.z - zc;
		if (hanche < 0.3) { zc = bout > 0.0 ? 0.14 : -0.12; dz = VERTEX.z - zc; }
		VERTEX.y = hanche + dy * cos(a) - dz * sin(a) + lever;
		VERTEX.z = zc + dz * cos(a) + dy * sin(a);
	} else if (VERTEX.z < cou_z && INSTANCE_CUSTOM.b > 0.001) {
		float k = smoothstep(cou_z, cou_z - 0.12, VERTEX.z) * INSTANCE_CUSTOM.b;
		float a2 = 1.15 * k;
		float dy2 = VERTEX.y - cou_y;
		float dz2 = VERTEX.z - cou_z;
		VERTEX.y = cou_y + dy2 * cos(a2) + dz2 * sin(a2);
		VERTEX.z = cou_z + dz2 * cos(a2) - dy2 * sin(a2);
	}
	VERTEX.y += abs(sin(ph)) * am * 0.03 * hanche;
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""


static func _matiere_pattes(hanche: float, seuil: float, cou_z: float, cou_y: float, angle: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = NUANCEUR_PATTES
	var m := ShaderMaterial.new()
	m.shader = sh
	for e in [["hanche", hanche], ["seuil", seuil], ["cou_z", cou_z], ["cou_y", cou_y], ["angle_max", angle]]:
		m.set_shader_parameter(e[0], e[1])
	return m


## Pose avec sa démarche : phase avancée de la distance parcourue (`pas` : longueur d'une foulée), amplitude selon v.
func _poser_marche(nom: String, xf: Transform3D, m: Dictionary, v: float, pas: float, delta: float, broute: float) -> void:
	m["ph"] = fposmod(float(m.get("ph", 0.0)) + v * delta / pas, 1.0)
	m["am"] = move_toward(float(m.get("am", 0.0)), clampf(v / 0.5, 0.0, 1.0) if v < 1.5 else 1.0, 3.0 * delta)
	m["br"] = move_toward(float(m.get("br", 0.0)), broute, 0.8 * delta)
	var mm: MultiMesh = (_mm[nom] as MultiMeshInstance3D).multimesh
	var i: int = int(_n.get(nom, 0))
	if i >= mm.instance_count:
		return
	mm.set_instance_custom_data(i, Color(float(m["ph"]), float(m["am"]), float(m["br"]), 1.0))
	_poser(nom, xf)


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
		# (retour d'essai du 14/12/2026 : « les marmottes sont invisibles même en bonne saison, le dahu aussi » :
		# plus de colonies, plus près, et un dahu bien plus fréquent)
		"marmotte": (5 if not leger else 3) if (jour and (marmottes_dehors() or tout_forcer)) else 0,
		"chamois": (3 if not leger else 2) if jour else 0,
		# bouquetins (demande du 15/12/2026 : « qui eux n'ont peur de rien ») : toute l'année, ne fuient pas
		"bouquetin": (2 if not leger else 1) if jour else 0,
		"chocard": 1 if jour else 0,
		"vautour": 1 if jour and (tout_forcer or tirage(11, 1800.0) < 0.25) else 0,
		"dahu": 1 if jour and (tout_forcer or tirage(23, 900.0) < 0.35) else 0,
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
			var c: Vector3 = _point(pc, 25.0, 140.0, 3.0, 32.0, not marmottes_dehors())
			if c == Vector3.INF:
				return {}
			gr["c"] = c
			for k in range(_rng.randi_range(4, 7)):
				var o: Vector2 = Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
				gr["membres"].append({"q": Vector2(c.x, c.z) + o, "cap": _rng.randf() * TAU, "etat": "marche",
					"t": _rng.randf_range(1.0, 6.0), "cache": 0.0})
		"chamois", "dahu", "bouquetin":
			var c2: Vector3 = _point(pc, 30.0 if t == "bouquetin" else 60.0, 220.0, 18.0 if t == "dahu" else 26.0, 52.0, true)
			if c2 == Vector3.INF:
				return {}
			gr["c"] = c2
			var nb: int = 1 if t == "dahu" else (_rng.randi_range(2, 6) if t == "bouquetin" else _rng.randi_range(3, 7))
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
	# on approche : la colonie se dresse (sentinelles, sifflement = pique) ; tout près, chacune file à son terrier ;
	# on s'éloigne : elles ressortent (avant : toute la colonie rentrait à 22 m, on ne les voyait jamais de près)
	var d_col: float = Vector2(pc.x, pc.z).distance_to(Vector2(c.x, c.z))
	var proche: bool = d_col < 30.0
	if proche and not bool(gr.get("a_siffle", false)):
		gr["a_siffle"] = true
		_siffler(c + Vector3(0, 0.5, 0))
	elif d_col > 70.0:
		gr["a_siffle"] = false
	for m in gr["membres"]:
		var q: Vector2 = m["q"]
		var tout_pres: bool = Vector2(pc.x, pc.z).distance_to(q) < 9.0
		m["cache"] = clampf(float(m["cache"]) + (delta * 2.0 if tout_pres else -delta * 0.25), 0.0, 1.0)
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
		if m["etat"] == "debout" or proche:
			_poser("marmotte_debout", Transform3D(b, p))
		else:
			_poser_marche("marmotte", Transform3D(b, p), m, 0.5, 0.35, delta, 0.0)


func _siffler(p: Vector3) -> void:
	if _siffle == null:
		_siffle = AudioStreamPlayer3D.new()
		_siffle.name = "SiffleMarmotte"
		_siffle.top_level = true
		_siffle.unit_size = 18.0
		_siffle.max_distance = 260.0
		_siffle.volume_db = -2.0
		add_child(_siffle)
	var st: AudioStream = load(SONS_SIFFLE[_rng.randi() % SONS_SIFFLE.size()])
	if st == null:
		return
	_siffle.stream = st
	_siffle.global_position = p
	_siffle.pitch_scale = _rng.randf_range(0.94, 1.06)
	_siffle.play()


func _chamois(gr: Dictionary, pc: Vector3, delta: float) -> void:
	var dahu: bool = gr["type"] == "dahu"
	var bouq: bool = gr["type"] == "bouquetin"
	var c: Vector3 = gr["c"]
	var fuite: bool = not dahu and not bouq and Vector2(pc.x, pc.z).distance_to(Vector2(c.x, c.z)) < 55.0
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
		elif bouq and Vector2(pc.x, pc.z).distance_to(q) < 25.0:
			# le bouquetin ne fuit pas : il s'arrête et vous regarde (et reprend sa route quand vous êtes passé)
			var vers: Vector2 = Vector2(pc.x, pc.z) - q
			m["cap"] = lerp_angle(float(m["cap"]), atan2(-vers.x, -vers.y), minf(1.0, delta * 1.5))
			m["etat"] = "broute"
			v = 0.0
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
		_poser_marche(String(gr["type"]), Transform3D(b, p), m, v, 2.6 if v > 3.0 else 0.9, delta, 1.0 if String(m["etat"]) == "broute" and v <= 0.0 else 0.0)
	if not gr["membres"].is_empty():
		cq /= float(gr["membres"].size())
		gr["vu_en"] = _sol(cq)
		if fuite or dahu:
			gr["c"] = gr["vu_en"]


## Cri d'un chocard au point p. Un seul lecteur : un cri à la fois, jamais coupé par le suivant.
func _crier(p: Vector3) -> void:
	if _cri_chocard == null:
		_cri_chocard = AudioStreamPlayer3D.new()
		_cri_chocard.name = "CriChocard"
		_cri_chocard.top_level = true
		_cri_chocard.unit_size = 14.0
		_cri_chocard.max_distance = PORTEE_CRI
		_cri_chocard.volume_db = -5.0
		add_child(_cri_chocard)
	if _cri_chocard.playing:
		return
	var st: AudioStream = load(SONS_CHOCARD[_rng_cri.randi() % SONS_CHOCARD.size()])
	if st == null:
		return
	_cri_chocard.stream = st
	_cri_chocard.global_position = p
	_cri_chocard.pitch_scale = _rng_cri.randf_range(0.95, 1.06)
	_cri_chocard.play()


func _chocards(gr: Dictionary, pc: Vector3, delta: float) -> void:
	var c: Vector3 = gr["c"]
	# (deux ou trois cris rapprochés, puis un silence)
	gr["cri_dans"] = float(gr.get("cri_dans", _rng_cri.randf_range(1.0, 5.0))) - delta
	var crieur: Dictionary = {}
	if float(gr["cri_dans"]) <= 0.0 and not (gr["membres"] as Array).is_empty():
		crieur = gr["membres"][_rng_cri.randi() % (gr["membres"] as Array).size()]
		gr["cri_dans"] = _rng_cri.randf_range(0.9, 2.0) if _rng_cri.randf() < 0.55 else _rng_cri.randf_range(6.0, 16.0)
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
		if is_same(m, crieur) and p.distance_to(pc) < PORTEE_CRI:
			_crier(p)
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


# --- maillages procéduraux (couleurs de sommets, lumière cuite) ----------------------------------------------
## Retour d'essai PC/PWA du 01/12/2026 (« drôle de tronche ton dahu ; fais des trucs beaucoup plus jolis et détaillés ») :
## corps, cous et têtes en SECTIONS successives (ellipses le long d'une ligne de dos, lissées), pattes en trois
## segments effilés (cuisse, canon, sabot), cornes en tubes cintrés, plumages en rémiges séparées. Couleur par
## section, ventre éclairci par la normale ; lumière cuite (soleil haut, ombre dessous).

const LUM: Vector3 = Vector3(0.35, 0.85, 0.40)


## Grain du pelage ou du plumage : ±9 % de clarté, stable par sommet (hachage de la position) ; casse l'aplat.
static func _grain(c: Color, p: Vector3) -> Color:
	var h: float = fposmod(sin(p.x * 127.1 + p.y * 311.7 + p.z * 74.7) * 43758.5453, 1.0)
	var k: float = 0.91 + 0.18 * h
	return Color(c.r * k, c.g * k, c.b * k, c.a)


static func _teinte(c: Color, n: Vector3) -> Color:
	var l: float = 0.50 + 0.55 * maxf(n.dot(LUM.normalized()), 0.0) - 0.18 * maxf(-n.y, 0.0)
	# (reflet froid du ciel sur les faces tournées vers le haut : volumes plus lisibles de loin)
	var ciel: float = 0.06 * maxf(n.y, 0.0)
	return Color(c.r * l + ciel * 0.8, c.g * l + ciel * 0.9, c.b * l + ciel, c.a)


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
		st.set_color(_teinte(c, n))
		st.set_normal(n)
		st.add_vertex(xf * vs[i])


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	for e in [[a, ca], [b, cb], [c, cc]]:
		st.set_color(_teinte(e[1], n))
		st.set_normal(n)
		st.add_vertex(e[0])


## Corps en sections : `anneaux` = [[centre, demi-largeur, demi-hauteur, couleur dos, couleur ventre], …] le long
## d'une ligne ; chaque section est une ellipse perpendiculaire à la ligne (haut = +Y). Bouts fermés en pointe.
static func _sections(st: SurfaceTool, anneaux0: Array, n_tour: int = 14) -> void:
	# (sections intermédiaires en courbe de Catmull-Rom : silhouettes arrondies, sans cassures)
	var anneaux: Array = []
	var nb: int = anneaux0.size()
	for k0 in range(nb - 1):
		var a0: Array = anneaux0[maxi(k0 - 1, 0)]
		var a1: Array = anneaux0[k0]
		var a2: Array = anneaux0[k0 + 1]
		var a3: Array = anneaux0[mini(k0 + 2, nb - 1)]
		var pas: int = 1 if (k0 == 0 or k0 == nb - 2) else 3
		for i0 in range(pas):
			var t0: float = float(i0) / float(pas)
			var c0: Vector3 = (a1[0] as Vector3)
			if i0 > 0:
				c0 = 0.5 * ((2.0 * (a1[0] as Vector3)) + (-(a0[0] as Vector3) + (a2[0] as Vector3)) * t0
					+ (2.0 * (a0[0] as Vector3) - 5.0 * (a1[0] as Vector3) + 4.0 * (a2[0] as Vector3) - (a3[0] as Vector3)) * t0 * t0
					+ (-(a0[0] as Vector3) + 3.0 * (a1[0] as Vector3) - 3.0 * (a2[0] as Vector3) + (a3[0] as Vector3)) * t0 * t0 * t0)
			var u0: float = smoothstep(0.0, 1.0, t0)
			anneaux.append([c0, lerpf(float(a1[1]), float(a2[1]), u0), lerpf(float(a1[2]), float(a2[2]), u0),
				(a1[3] as Color).lerp(a2[3], t0), (a1[4] as Color).lerp(a2[4], t0)])
	anneaux.append(anneaux0[nb - 1])
	var cercles: Array = []
	for k in range(anneaux.size()):
		var a: Array = anneaux[k]
		var c: Vector3 = a[0]
		var av: Vector3 = (anneaux[mini(k + 1, anneaux.size() - 1)][0] as Vector3) - (anneaux[maxi(k - 1, 0)][0] as Vector3)
		av = av.normalized() if av.length() > 1e-4 else Vector3.FORWARD
		var x: Vector3 = Vector3.UP.cross(av).normalized()
		if x.length() < 0.1:
			x = Vector3.RIGHT
		var y: Vector3 = av.cross(x).normalized()
		var pts: Array = []
		for j in range(n_tour):
			var t: float = TAU * float(j) / float(n_tour)
			var p: Vector3 = c + x * cos(t) * float(a[1]) + y * sin(t) * float(a[2])
			# normale lisse de l'ellipse (pas de facettes)
			var nrm: Vector3 = (x * cos(t) / maxf(float(a[1]), 1e-3) + y * sin(t) / maxf(float(a[2]), 1e-3)).normalized()
			# dos → ventre : la couleur passe de l'une à l'autre selon la hauteur sur la section
			var u: float = clampf(0.5 - 0.5 * sin(t), 0.0, 1.0)
			var col: Color = _grain((a[3] as Color).lerp(a[4], smoothstep(0.45, 0.95, u)), p)
			pts.append([p, col, nrm])
		cercles.append(pts)
	for k2 in range(cercles.size() - 1):
		var c0: Array = cercles[k2]
		var c1: Array = cercles[k2 + 1]
		for j2 in range(n_tour):
			var j3: int = (j2 + 1) % n_tour
			for v in [c0[j2], c1[j2], c1[j3], c0[j2], c1[j3], c0[j3]]:
				st.set_color(_teinte(v[1], v[2]))
				st.set_normal(v[2])
				st.add_vertex(v[0])
	# bouts : éventail vers le centre
	for bout in [0, cercles.size() - 1]:
		var cc: Vector3 = anneaux[bout][0]
		var ring: Array = cercles[bout]
		for j4 in range(n_tour):
			var j5: int = (j4 + 1) % n_tour
			if bout == 0:
				_tri(st, cc, ring[j5][0], ring[j4][0], ring[j4][1], ring[j5][1], ring[j4][1])
			else:
				_tri(st, cc, ring[j4][0], ring[j5][0], ring[j4][1], ring[j4][1], ring[j5][1])


## Tube effilé de a à b (rayons ra → rb), n côtés.
static func _membre(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, n: int = 7) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = rb
	cm.bottom_radius = ra
	cm.height = maxf(a.distance_to(b), 0.001)
	cm.radial_segments = n
	cm.rings = 1
	var y: Vector3 = (b - a).normalized()
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y)
	_ajout(st, cm, Transform3D(Basis(x, y, z), (a + b) * 0.5), col)


## Tube cintré (cornes, queue touffue, bec) le long de points, rayons interpolés.
static func _tube(st: SurfaceTool, pts: Array, r0: float, r1: float, col: Color) -> void:
	for k in range(pts.size() - 1):
		var u0: float = float(k) / float(pts.size() - 1)
		var u1: float = float(k + 1) / float(pts.size() - 1)
		_membre(st, pts[k], pts[k + 1], lerpf(r0, r1, u0), lerpf(r0, r1, u1), col, 6)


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


## Patte de quadrupède : épaule/hanche → genou/jarret → boulet → sabot ; `pli` : sens du coude (+1 avant, −1 arrière).
static func _patte(st: SurfaceTool, haut: Vector3, h: float, pli: float, epais: float, col: Color, sabot: Color) -> void:
	var genou: Vector3 = haut + Vector3(0, -h * 0.45, pli * 0.05)
	var boulet: Vector3 = haut + Vector3(0, -h * 0.90, -pli * 0.02)
	var pied: Vector3 = haut + Vector3(0, -h, 0.0)
	_membre(st, haut + Vector3(0, epais * 0.6, 0), genou, epais, epais * 0.55, col)
	_membre(st, genou, boulet, epais * 0.5, epais * 0.38, col)
	_membre(st, boulet, pied + Vector3(0, 0.03, 0), epais * 0.4, epais * 0.42, col.darkened(0.25))
	# articulations soudées (genou, boulet) : plus de jour entre les segments
	_boule(st, Vector3(epais * 0.56, epais * 0.62, epais * 0.62), genou, col)
	_boule(st, Vector3(epais * 0.42, epais * 0.45, epais * 0.45), boulet, col.darkened(0.15))
	# sabot fendu : deux onglons effilés vers l'avant
	for so in [-1.0, 1.0]:
		_boule(st, Vector3(epais * 0.22, 0.022, epais * 0.42), pied + Vector3(so * epais * 0.20, 0.018, -epais * 0.18), sabot)


## Marmotte (Marmota marmota) : corps en poire, dos gris-brun grisonnant, ventre et flancs ocre, tête courte au
## museau clair, petites oreilles rondes, queue touffue à bout noir ; à quatre pattes ou dressée en sentinelle.
static func _marmotte(debout: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dos := Color(0.42, 0.34, 0.24)
	var ventre := Color(0.70, 0.55, 0.33)
	var tete := Color(0.30, 0.24, 0.18)
	var museau := Color(0.82, 0.74, 0.60)
	var noir := Color(0.12, 0.09, 0.07)
	if debout:
		# dressée : le corps monte de l'arrière-train (au sol) vers la tête
		_sections(st, [[Vector3(0, 0.02, 0.06), 0.02, 0.02, dos, ventre], [Vector3(0, 0.08, 0.04), 0.13, 0.12, dos, ventre],
			[Vector3(0, 0.20, 0.01), 0.15, 0.13, dos, ventre], [Vector3(0, 0.33, -0.02), 0.12, 0.10, dos, ventre],
			[Vector3(0, 0.42, -0.03), 0.08, 0.07, tete, ventre], [Vector3(0, 0.46, -0.03), 0.02, 0.02, tete, tete]])
		var ct: Vector3 = Vector3(0, 0.50, -0.04)
		_sections(st, [[ct + Vector3(0, 0, 0.07), 0.02, 0.02, tete, tete], [ct + Vector3(0, 0, 0.04), 0.065, 0.06, tete, museau],
			[ct + Vector3(0, -0.01, -0.03), 0.06, 0.05, tete, museau], [ct + Vector3(0, -0.02, -0.08), 0.035, 0.03, museau, museau],
			[ct + Vector3(0, -0.02, -0.10), 0.01, 0.01, noir, noir]])
		for s in [-1.0, 1.0]:
			_boule(st, Vector3(0.018, 0.02, 0.01), ct + Vector3(s * 0.05, 0.05, 0.02), noir)
			_boule(st, Vector3(0.008, 0.008, 0.008), ct + Vector3(s * 0.045, 0.015, -0.05), noir)
			# pattes avant repliées sur la poitrine, pattes arrière au sol
			_membre(st, Vector3(s * 0.07, 0.34, -0.06), Vector3(s * 0.05, 0.27, -0.12), 0.025, 0.018, dos)
			_membre(st, Vector3(s * 0.10, 0.06, 0.0), Vector3(s * 0.11, 0.01, -0.07), 0.035, 0.03, dos)
		_tube(st, [Vector3(0, 0.03, 0.10), Vector3(0, 0.02, 0.17), Vector3(0, 0.03, 0.23)], 0.028, 0.022, tete)
		_boule(st, Vector3(0.022, 0.022, 0.03), Vector3(0, 0.03, 0.25), noir)
	else:
		var y: float = 0.13
		_sections(st, [[Vector3(0, y + 0.01, 0.27), 0.02, 0.02, dos, ventre], [Vector3(0, y + 0.02, 0.22), 0.11, 0.10, dos, ventre],
			[Vector3(0, y + 0.02, 0.12), 0.15, 0.13, dos, ventre], [Vector3(0, y + 0.01, 0.0), 0.14, 0.12, dos, ventre],
			[Vector3(0, y + 0.01, -0.12), 0.11, 0.10, dos, ventre], [Vector3(0, y + 0.03, -0.20), 0.08, 0.08, tete, ventre],
			[Vector3(0, y + 0.04, -0.22), 0.02, 0.02, tete, tete]])
		var ct2: Vector3 = Vector3(0, y + 0.06, -0.27)
		_sections(st, [[ct2 + Vector3(0, 0, 0.07), 0.02, 0.02, tete, tete], [ct2 + Vector3(0, 0, 0.04), 0.065, 0.06, tete, museau],
			[ct2 + Vector3(0, -0.01, -0.03), 0.06, 0.05, tete, museau], [ct2 + Vector3(0, -0.02, -0.08), 0.035, 0.03, museau, museau],
			[ct2 + Vector3(0, -0.02, -0.10), 0.01, 0.01, noir, noir]])
		for s2 in [-1.0, 1.0]:
			_boule(st, Vector3(0.018, 0.02, 0.01), ct2 + Vector3(s2 * 0.05, 0.05, 0.02), noir)
			_boule(st, Vector3(0.008, 0.008, 0.008), ct2 + Vector3(s2 * 0.045, 0.015, -0.05), noir)
			for dz in [-0.12, 0.14]:
				_membre(st, Vector3(s2 * 0.09, y - 0.02, dz), Vector3(s2 * 0.10, 0.01, dz - 0.03), 0.035, 0.028, dos.darkened(0.2))
				_boule(st, Vector3(0.025, 0.012, 0.035), Vector3(s2 * 0.10, 0.008, dz - 0.05), noir)
		_tube(st, [Vector3(0, y + 0.02, 0.25), Vector3(0, y + 0.06, 0.33), Vector3(0, y + 0.03, 0.42)], 0.035, 0.03, tete)
		_boule(st, Vector3(0.03, 0.03, 0.04), Vector3(0, y + 0.03, 0.44), noir)
	return _fin(st)


## Chamois (Rupicapra rupicapra), pelage d'hiver : brun-noir, raie dorsale, miroir clair sous la queue, pattes noires,
## masque blanc à bandeaux noirs de l'œil au museau, cornes noires droites puis en crochet vers l'arrière, oreilles
## pointues. Dahu (Dahutus montanus) : chèvre des crêtes à long poil gris-fauve, barbiche, cornes en lyre ; pattes
## d'AMONT (gauches) plus courtes de 25 cm — il ne tient qu'à flanc, toujours dans le même sens.
static func _quadrupede(dahu: bool, bouq: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dos := Color(0.17, 0.12, 0.09) if not dahu else Color(0.50, 0.44, 0.36)
	var ventre := Color(0.30, 0.22, 0.15) if not dahu else Color(0.72, 0.66, 0.56)
	var pattes := Color(0.08, 0.06, 0.05) if not dahu else Color(0.36, 0.30, 0.24)
	if bouq:
		# bouquetin (Capra ibex), mâle : gris-brun, ventre clair, pattes sombres ; cornes en cimeterre à bourrelets
		dos = Color(0.42, 0.36, 0.28)
		ventre = Color(0.66, 0.60, 0.50)
		pattes = Color(0.20, 0.17, 0.13)
	var noir := Color(0.04, 0.035, 0.03)
	var blanc := Color(0.90, 0.87, 0.80)
	var sabot := Color(0.10, 0.09, 0.08)
	var h: float = 0.68 if not bouq else 0.72   # hauteur au garrot ≈ 0,75 m (bouquetin ≈ 0,9 m)
	var court: float = 0.25 if dahu else 0.0
	var plein: bool = dahu or bouq              # ni miroir blanc, ni raie, ni masque de chamois
	# corps : poitrail profond, taille fine, croupe ronde ; le dahu penche (pattes gauches courtes) : corps de niveau
	_sections(st, [[Vector3(0, h + 0.02, 0.50), 0.03, 0.03, dos, blanc if not plein else ventre],
		[Vector3(0, h + 0.04, 0.44), 0.14, 0.15, dos, blanc if not plein else ventre],
		[Vector3(0, h + 0.05, 0.30), 0.18, 0.19, dos, ventre], [Vector3(0, h + 0.04, 0.10), 0.17, 0.19, dos, ventre],
		[Vector3(0, h + 0.05, -0.10), 0.18, 0.22, dos, ventre], [Vector3(0, h + 0.08, -0.28), 0.16, 0.22, dos, ventre],
		[Vector3(0, h + 0.14, -0.40), 0.10, 0.14, dos, ventre], [Vector3(0, h + 0.18, -0.44), 0.03, 0.04, dos, dos]], 16)
	# raie dorsale
	if not plein:
		_tube(st, [Vector3(0, h + 0.20, 0.36), Vector3(0, h + 0.21, 0.0), Vector3(0, h + 0.24, -0.30)], 0.028, 0.022, noir)
	# épaules et cuisses : masses fondues dans le corps, en haut des pattes
	for s0 in [-1.0, 1.0]:
		_boule(st, Vector3(0.085, 0.17, 0.12), Vector3(s0 * 0.11, h - 0.04, -0.25), dos)
		_boule(st, Vector3(0.10, 0.19, 0.15), Vector3(s0 * 0.11, h - 0.02, 0.33), dos)
	# pattes (avant : coude vers l'arrière ; arrière : jarret)
	for s in [-1.0, 1.0]:
		var c: float = court if s < 0.0 else 0.0
		var ep: float = 1.35 if bouq else 1.0     # (bouquetin : pattes plus fortes)
		_patte(st, Vector3(s * 0.10, h - 0.05 - c * 0.0, -0.26), h - 0.05 - c, 1.0, 0.055 * ep, pattes, sabot)
		_patte(st, Vector3(s * 0.10, h - 0.02, 0.36), h - 0.02 - c, -1.0, 0.065 * ep, pattes, sabot)
	# cou et tête
	var cou0: Vector3 = Vector3(0, h + 0.14, -0.40)
	var tete: Vector3 = Vector3(0, h + 0.40, -0.66)
	_sections(st, [[cou0, 0.09, 0.12, dos, ventre], [cou0.lerp(tete, 0.5) + Vector3(0, 0.02, 0), 0.075, 0.09, dos, ventre],
		[tete + Vector3(0, -0.03, 0.06), 0.065, 0.075, dos, ventre]])
	var face: Color = blanc if not plein else (Color(0.62, 0.56, 0.47) if dahu else dos.lightened(0.08))
	_sections(st, [[tete + Vector3(0, 0.02, 0.08), 0.03, 0.03, dos, dos], [tete + Vector3(0, 0.01, 0.04), 0.07, 0.075, face, face],
		[tete + Vector3(0, -0.02, -0.06), 0.055, 0.06, face, face], [tete + Vector3(0, -0.05, -0.16), 0.04, 0.045, face, face],
		[tete + Vector3(0, -0.06, -0.21), 0.03, 0.03, noir, noir], [tete + Vector3(0, -0.06, -0.22), 0.01, 0.01, noir, noir]])
	for s2 in [-1.0, 1.0]:
		# bandeau noir de l'œil au museau (chamois) ; œil
		if not plein:
			_tube(st, [tete + Vector3(s2 * 0.058, 0.03, 0.02), tete + Vector3(s2 * 0.050, -0.01, -0.07),
				tete + Vector3(s2 * 0.038, -0.04, -0.17)], 0.016, 0.012, noir)
		_boule(st, Vector3(0.014, 0.014, 0.014), tete + Vector3(s2 * 0.062, 0.025, -0.01), noir)
		# oreilles pointues
		_tube(st, [tete + Vector3(s2 * 0.05, 0.06, 0.05), tete + Vector3(s2 * 0.10, 0.13, 0.08)], 0.022, 0.006, dos)
		if bouq:
			# cornes du mâle : longues, en cimeterre vers l'arrière au-dessus du dos, bourrelets transverses (nœuds)
			var bb: Vector3 = tete + Vector3(s2 * 0.035, 0.07, 0.03)
			var arc: Array = []
			# (partent du front vers le haut et l'arrière, à ~35°, puis s'enroulent au-dessus du garrot)
			for k in range(9):
				var a: float = 0.6 + 1.9 * float(k) / 8.0
				arc.append(bb + Vector3(s2 * (0.04 * float(k) / 8.0), (sin(a) - sin(0.6)) * 0.36, (cos(0.6) - cos(a)) * 0.36))
			var corne := Color(0.36, 0.31, 0.24)
			_tube(st, arc, 0.045, 0.012, corne)
			for k2 in range(1, 7):
				_boule(st, Vector3(0.05, 0.016, 0.03) * (1.0 - float(k2) / 9.0), arc[k2], corne.lightened(0.10))
		elif not plein:
			# cornes : droites puis crochet vers l'arrière
			var b0: Vector3 = tete + Vector3(s2 * 0.025, 0.07, 0.0)
			_tube(st, [b0, b0 + Vector3(s2 * 0.005, 0.09, -0.01), b0 + Vector3(s2 * 0.008, 0.15, 0.01),
				b0 + Vector3(s2 * 0.008, 0.16, 0.05), b0 + Vector3(s2 * 0.008, 0.13, 0.07)], 0.014, 0.005, noir)
		else:
			# cornes en lyre, larges et annelées
			var b1: Vector3 = tete + Vector3(s2 * 0.03, 0.07, 0.02)
			_tube(st, [b1, b1 + Vector3(s2 * 0.05, 0.10, 0.05), b1 + Vector3(s2 * 0.12, 0.15, 0.13),
				b1 + Vector3(s2 * 0.15, 0.12, 0.22), b1 + Vector3(s2 * 0.12, 0.06, 0.26)], 0.028, 0.008, Color(0.30, 0.26, 0.20))
	if bouq:
		# courte barbiche du mâle
		_tube(st, [tete + Vector3(0, -0.07, -0.12), tete + Vector3(0, -0.12, -0.11)], 0.02, 0.006, dos.darkened(0.3))
	if dahu:
		# barbiche, long poil (franges sous le ventre et le cou)
		_tube(st, [tete + Vector3(0, -0.06, -0.13), tete + Vector3(0, -0.11, -0.12), tete + Vector3(0, -0.14, -0.10)], 0.018, 0.004, Color(0.30, 0.25, 0.20))
		# long poil : une jupe sous le ventre (section aplatie, un peu plus large que le corps)
		_sections(st, [[Vector3(0, h - 0.06, 0.40), 0.02, 0.02, ventre, ventre], [Vector3(0, h - 0.07, 0.30), 0.19, 0.07, ventre, ventre.darkened(0.15)],
			[Vector3(0, h - 0.09, 0.0), 0.20, 0.09, ventre, ventre.darkened(0.15)], [Vector3(0, h - 0.06, -0.26), 0.19, 0.08, ventre, ventre.darkened(0.15)],
			[Vector3(0, h - 0.04, -0.34), 0.02, 0.02, ventre, ventre]], 12)
	# queue courte
	_tube(st, [Vector3(0, h + 0.14, 0.48), Vector3(0, h + 0.06, 0.55)], 0.03, 0.015, noir if not dahu else dos)
	return _fin(st)


## Corps d'oiseau (repère : −Z devant ; ailes à part, _aile). Chocard (l ≈ 0,34) : noir lustré, bec jaune courbe,
## pattes rouges. Gypaète barbu (l ≥ 0,6) : poitrail et tête rouille-orangé, dos gris ardoise, masque noir et
## « barbe » sous le bec, longue queue en losange.
static func _oiseau_corps(l: float, col: Color, bec: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vautour: bool = l > 0.6
	var dos: Color = Color(0.22, 0.21, 0.20) if vautour else col
	var ventre: Color = Color(0.86, 0.55, 0.28) if vautour else col.lightened(0.05)
	var tete_c: Color = Color(0.90, 0.80, 0.62) if vautour else col
	_sections(st, [[Vector3(0, 0, l * 0.42), l * 0.04, l * 0.03, dos, ventre], [Vector3(0, 0.0, l * 0.30), l * 0.12, l * 0.10, dos, ventre],
		[Vector3(0, 0.0, l * 0.08), l * 0.17, l * 0.15, dos, ventre], [Vector3(0, l * 0.01, -l * 0.12), l * 0.15, l * 0.14, dos, ventre],
		[Vector3(0, l * 0.03, -l * 0.28), l * 0.09, l * 0.09, dos, ventre], [Vector3(0, l * 0.05, -l * 0.34), l * 0.06, l * 0.06, tete_c, tete_c]], 12)
	var ct: Vector3 = Vector3(0, l * 0.07, -l * 0.40)
	_sections(st, [[ct + Vector3(0, 0, l * 0.07), l * 0.05, l * 0.05, tete_c, tete_c], [ct, l * 0.08, l * 0.08, tete_c, tete_c],
		[ct + Vector3(0, -l * 0.005, -l * 0.07), l * 0.05, l * 0.05, tete_c, tete_c]], 10)
	if vautour:
		# masque noir de l'œil au bec, barbe de soies noires sous le bec, œil cerclé de rouge
		for s in [-1.0, 1.0]:
			_tube(st, [ct + Vector3(s * l * 0.06, l * 0.02, 0), ct + Vector3(s * l * 0.04, 0, -l * 0.08)], l * 0.015, l * 0.01, Color(0.05, 0.05, 0.05))
			_boule(st, Vector3(l * 0.012, l * 0.012, l * 0.012), ct + Vector3(s * l * 0.07, l * 0.02, -l * 0.01), Color(0.75, 0.10, 0.08))
		_tube(st, [ct + Vector3(0, -l * 0.04, -l * 0.10), ct + Vector3(0, -l * 0.09, -l * 0.11)], l * 0.02, l * 0.004, Color(0.05, 0.05, 0.05))
		_tube(st, [ct + Vector3(0, 0, -l * 0.07), ct + Vector3(0, -l * 0.005, -l * 0.15), ct + Vector3(0, -l * 0.03, -l * 0.17)], l * 0.025, l * 0.008, bec)
		# queue en losange, longue
		var q0: Vector3 = Vector3(0, 0, l * 0.40)
		var c0: Color = dos.darkened(0.1)
		_tri(st, q0 + Vector3(-l * 0.06, 0, 0), q0 + Vector3(-l * 0.16, 0, l * 0.25), q0 + Vector3(0, 0, l * 0.42), c0, c0, c0)
		_tri(st, q0 + Vector3(l * 0.06, 0, 0), q0 + Vector3(0, 0, l * 0.42), q0 + Vector3(l * 0.16, 0, l * 0.25), c0, c0, c0)
		_tri(st, q0 + Vector3(-l * 0.06, 0, 0), q0 + Vector3(0, 0, l * 0.42), q0 + Vector3(l * 0.06, 0, 0), c0, c0, c0)
	else:
		# bec jaune courbe, pattes rouges repliées, queue arrondie
		_tube(st, [ct + Vector3(0, 0, -l * 0.07), ct + Vector3(0, -l * 0.01, -l * 0.16), ct + Vector3(0, -l * 0.04, -l * 0.20)], l * 0.022, l * 0.006, bec)
		for s4 in [-1.0, 1.0]:
			_boule(st, Vector3(l * 0.012, l * 0.012, l * 0.012), ct + Vector3(s4 * l * 0.06, l * 0.02, -l * 0.02), Color(0.9, 0.9, 0.9))
			_membre(st, Vector3(s4 * l * 0.05, -l * 0.10, l * 0.05), Vector3(s4 * l * 0.05, -l * 0.12, l * 0.20), l * 0.012, l * 0.01, Color(0.85, 0.10, 0.08))
		var q1: Vector3 = Vector3(0, 0, l * 0.38)
		var c1: Color = col
		for k in range(5):
			var a: float = lerpf(-0.35, 0.35, float(k) / 4.0)
			_tri(st, q1, q1 + Vector3(sin(a - 0.09), 0, cos(a - 0.09)) * l * 0.40, q1 + Vector3(sin(a + 0.09), 0, cos(a + 0.09)) * l * 0.40, c1, c1, c1)
	return _fin(st)


## Aile droite (x > 0), du corps vers le bout ; la gauche est la même en miroir (échelle −1 en x). Bras couvert
## (couvertures), puis main aux rémiges SÉPARÉES (« doigts » des grands planeurs et des chocards).
static func _aile(envergure_demi: float, corde: float, col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e: float = envergure_demi
	var couv: Color = col.lightened(0.08)
	# bras : trapèze épais (bord d'attaque arrondi devant, −Z)
	var p: Array = [Vector3(0.02, 0, -corde * 0.45), Vector3(e * 0.55, 0.01, -corde * 0.42), Vector3(e * 0.55, 0, corde * 0.45),
		Vector3(0.02, 0, corde * 0.55)]
	for dy in [0.006, -0.006]:
		var o: Vector3 = Vector3(0, dy, 0)
		_tri(st, p[0] + o, p[1] + o, p[2] + o, couv, couv, col)
		_tri(st, p[0] + o, p[2] + o, p[3] + o, couv, col, col)
	_membre(st, p[0], p[1], corde * 0.06, corde * 0.04, couv, 5)
	# main : 7 rémiges primaires écartées, de plus en plus longues vers le bout
	for k in range(7):
		var u: float = float(k) / 6.0
		var base: Vector3 = Vector3(e * 0.55, 0, lerpf(-corde * 0.35, corde * 0.40, u))
		var lg: float = e * lerpf(0.50, 0.34, u)
		var dir: Vector3 = Vector3(1.0, 0.02, lerpf(-0.10, 0.45, u)).normalized()
		var larg: float = corde * 0.10
		var bout: Vector3 = base + dir * lg
		var c2: Color = col.darkened(0.15 * u)
		_tri(st, base + Vector3(0, 0, -larg), bout, base + Vector3(0, 0, larg), c2, c2, c2)
		_tri(st, base + Vector3(0, 0, -larg), base + Vector3(0, 0, larg), bout, c2, c2, c2)
	return _fin(st)
