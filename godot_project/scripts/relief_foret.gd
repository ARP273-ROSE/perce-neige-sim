class_name ReliefForet
extends Node3D
## Forêt relevée (PC) : arbres du pack haute définition (hauteur de végétation de l'IGN) et du paquet de station.
## Trois niveaux, en MultiMesh, sans texture ni transparence : conifère en neuf étages de près, en quatre étages jusqu'à
## 1,2 km, un triangle tourné vers la caméra au-delà. Posés étalés sur plusieurs images, pour ne pas prolonger le
## chargement. Ombres portées des deux premiers niveaux (la lumière les coupe à 600 m).
## Mesuré le 29/12/2026 (sept vues de la vallée de Chamonix) : les cônes d'avant, de 1 à 5 km, étaient le premier poste
## (0,9 à 2,7 ms de triangles de quelques pixels), les neuf étages jusqu'à 1 km le deuxième ; pixels et sommets, rien.
const PORTEE_PRES: float = 400.0
const PORTEE_MOYEN: float = 1200.0
const PORTEE_LOIN: float = 12000.0
## Neige des versions simplifiées (UV.x du bas et du haut), réglée pour rendre la même clarté que les neuf étages dessinés
## jusqu'à 5 km : plus haut, la forêt blanchit d'un coup au changement de niveau.
const NEIGE_MOYEN: float = 0.55
const NEIGE_LOIN: Vector2 = Vector2(0.05, 0.45)
const BLOC: int = 4                    # cases de 250 m par bloc lointain, par côté
const BUDGET_US: int = 2000

const _SHADER: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform float gamma = 1.0;
uniform vec3 brume = vec3(0.50, 0.62, 0.78);
uniform float hiver = 0.0;
global uniform vec3 pn_soleil;      // vers la lumière du décor : Soleil ou Lune (main._maj_jour)
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;      // brume du temps (Meteo) : x densité (1/m), yzw couleur        // teinte du jour, de l'aube, du crépuscule et de la nuit (CycleJour)
global uniform vec4 pn_vent;       // vent du moment (Meteo) : direction x et z, vitesse à 10 m, chemin de l'air
#define soleil pn_soleil
uniform float billboard = 0.0;
varying float lum;
varying float neige;
varying vec3 pw;
void vertex() {
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (billboard > 0.5) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float r = length(MODEL_MATRIX[0].xyz);
		float h = length(MODEL_MATRIX[1].xyz);
		vec3 versCam = CAMERA_POSITION_WORLD - o;
		vec3 droite = normalize(vec3(versCam.z, 0.0, -versCam.x));
		vec3 w = o + droite * VERTEX.x * r + vec3(0.0, VERTEX.y * h, 0.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
		n = vec3(0.0, 1.0, 0.0);
	}
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// cimes au vent (27/12/2026) : flèche de la tête en U² (poutre encastrée, donc en carré de la hauteur), 0,5 m à 15 m/s
	// pour un conifère de 12 m, au plus 9 % de sa hauteur ; elle oscille vers 0,3 Hz, chaque arbre à son rythme (ESTIMÉ)
	if (pn_vent.z > 3.0 && VERTEX.y > 0.1) {
		float ha = length(MODEL_MATRIX[1].xyz);
		float tete = min(0.00019 * ha * pn_vent.z * pn_vent.z, 0.09 * ha);
		float ph = dot(MODEL_MATRIX[3].xz, vec2(0.37, 0.61));
		vec2 dep = pn_vent.xy * (0.7 + 0.3 * sin(TIME * (1.7 + 0.5 * fract(ph)) + ph))
			+ vec2(-pn_vent.y, pn_vent.x) * 0.18 * sin(TIME * 2.1 + ph * 1.7);
		pw.xz += dep * tete * VERTEX.y * VERTEX.y;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(pw, 1.0)).xyz;
	}
	lum = (0.42 + 0.68 * max(dot(n, normalize(soleil)), 0.0)) * UV.y;
	neige = UV.x;
}
void fragment() {
	vec3 vert = vec3(0.045, 0.085, 0.060) * COLOR.rgb;
	vec3 tronc = vec3(0.09, 0.07, 0.05);
	vec3 base = mix(tronc, vert, smoothstep(-0.5, 0.0, neige));
	// neige en paquets épais sur le dessus des étages, aiguilles presque noires dessous (photos du 21/12/2026) : couverture
	// tachée d'un bruit doux du monde (paquets de l'ordre du mètre), dessous assombri ; neige d'un blanc à peine bleuté
	vec2 q = pw.xz * 0.9 + vec2(pw.y * 1.7, -pw.y * 1.3);
	vec2 qi = floor(q); vec2 qf = fract(q); qf = qf * qf * (3.0 - 2.0 * qf);
	float h00 = fract(sin(dot(qi, vec2(127.1, 311.7))) * 43758.55);
	float h10 = fract(sin(dot(qi + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.55);
	float h01 = fract(sin(dot(qi + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.55);
	float h11 = fract(sin(dot(qi + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.55);
	float paquet = mix(mix(h00, h10, qf.x), mix(h01, h11, qf.x), qf.y);
	float couvre = smoothstep(0.22, 0.50, clamp(neige, 0.0, 1.0) + 0.30 * (paquet - 0.5)) * 0.85 * hiver;
	base *= mix(1.0, 0.72, hiver * (1.0 - smoothstep(0.0, 0.4, neige)) * step(-0.5, neige));
	vec3 c = mix(base, vec3(0.80, 0.83, 0.88), couvre);
	c *= lum;
	float d = distance(pw, CAMERA_POSITION_WORLD);
	ALBEDO = pow(max(mix(c, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour, vec3(0.0)), vec3(gamma));
}
"""

var _mats: Array = []
var _meshes: Array = []
var _a_poser: Array = []
var _rel: ReliefBuilder = null
var nb_arbres: int = 0


## Fil de préparation : blocs lointains, un seul appel de dessin par kilomètre carré.
static func preparer_blocs(cases: Array) -> Array:
	var d: Dictionary = {}
	for c in cases:
		var cle: Vector2i = Vector2i(int(c[0]) / BLOC, int(c[1]) / BLOC)
		if not d.has(cle):
			d[cle] = []
		(d[cle] as Array).append(c)
	var r: Array = []
	for cle in d:
		var t: PackedFloat32Array = PackedFloat32Array()
		var nb: int = 0
		for c in d[cle]:
			t.append_array(c[3])
			nb += int(c[2])
		r.append([t, nb])
	return r


func demarrer(rel: ReliefBuilder, cases: Array, blocs: Array) -> void:
	name = "ReliefForet"
	_rel = rel
	var rang_bloc: Dictionary = {}          # case de blocs → [rang du bloc, arbres déjà comptés]
	for c in cases:
		nb_arbres += int(c[2])
		var tc: PackedFloat32Array = c[3]
		if tc.size() >= 16:
			var kc: Vector2i = Vector2i(floori(tc[3] / CASE_TRONCS), floori(tc[11] / CASE_TRONCS))
			if not _cases_tr.has(kc):
				_cases_tr[kc] = []
			(_cases_tr[kc] as Array).append(tc)
		var kb: Vector2i = Vector2i(int(c[0]) / BLOC, int(c[1]) / BLOC)      # (rangement des blocs : preparer_blocs)
		if not rang_bloc.has(kb):
			rang_bloc[kb] = [rang_bloc.size(), 0]
		if tc.size() >= 16:
			_cases.append([Vector2(tc[3], tc[11]), tc, _a_poser.size() / 2, rang_bloc[kb][0], rang_bloc[kb][1]])
		rang_bloc[kb][1] += int(c[2])
		_a_poser.append([1, c[3], c[2], 0.0, PORTEE_PRES, _a_poser.size() / 2])                # près
		_a_poser.append([2, c[3], c[2], PORTEE_PRES, PORTEE_MOYEN, _a_poser.size() / 2])      # moyen
	for k in range(blocs.size()):
		_a_poser.append([3, blocs[k][0], blocs[k][1], PORTEE_MOYEN - 200.0, PORTEE_LOIN, k])
	print("[ReliefForet] %d arbres, %d cases, %d blocs" % [nb_arbres, cases.size(), blocs.size()])


## --- dégagement des lignes (DegagementLignes) : arbres qui entreraient dans le passage des véhicules, ôtés dès que
## les hauteurs de la ligne sont connues, une case par image ---
var _cases: Array = []                  # [un arbre en plan, tampon, rang à près / moyen, rang du bloc, rang dans le bloc]
var _poses: Dictionary = {}             # Vector2i(niveau, rang) → MultiMesh posé
var _a_degager: Array = []              # [gabarit, rang dans _cases]
var _vues: Dictionary = {}              # lignes déjà passées
var nb_otes: int = 0
var us_degager: PackedInt32Array = PackedInt32Array()      # coût (µs) : gabarit d'une ligne, puis une case
var us_pas: PackedInt32Array = PackedInt32Array()
const RAYON_CASE: float = 400.0         # m : au plus, entre deux arbres d'une même case (marge comprise)


func _rangs_pres(g: Dictionary) -> PackedInt32Array:
	var o: PackedInt32Array = PackedInt32Array()
	var inv: Transform3D = g["inv"]
	for i in range(_cases.size()):
		var q: Vector2 = _cases[i][0]
		if q.distance_to(g["c"]) > float(g["r"]) + RAYON_CASE:
			continue
		if absf(inv.basis.x.x * q.x + inv.basis.z.x * q.y + inv.origin.x) < RAYON_CASE:
			o.append(i)
	return o


func tampons_pres(g: Dictionary) -> Array:
	var o: Array = []
	for i in _rangs_pres(g):
		o.append(_cases[i][1])
	return o


func degager(lg: Node3D) -> void:
	if _vues.has(lg.name) or "--sans-degager" in OS.get_cmdline_user_args():      # (banc : comparer avant et après)
		return
	_vues[lg.name] = true
	var t0: int = Time.get_ticks_usec()
	var g: Dictionary = DegagementLignes.gabarit(lg)
	for i in _rangs_pres(g):
		_a_degager.append([g, i])
	us_degager.append(Time.get_ticks_usec() - t0)
	set_process(true)


func degagee() -> bool:
	return _a_degager.is_empty()


func _degager_pas() -> void:
	var e: Array = _a_degager.pop_back()
	var c: Array = _cases[e[1]]
	var t: PackedFloat32Array = c[1]
	var l: PackedInt32Array = DegagementLignes.touches(e[0], t)
	if l.is_empty():
		return
	nb_otes += l.size()
	# (réduits à presque rien sur place : ni trou dans les tampons, ni boîte englobante changée)
	for cible in [[1, c[2], 0], [2, c[2], 0], [3, c[3], c[4]]]:
		var mm: MultiMesh = _poses.get(Vector2i(cible[0], cible[1]))
		if mm != null:
			for i in l:
				var x: Transform3D = mm.get_instance_transform(i + int(cible[2]))
				mm.set_instance_transform(i + int(cible[2]), Transform3D(Basis.from_scale(Vector3.ONE * 0.001), x.origin))
			continue
		for a in _a_poser:
			if int(a[0]) == int(cible[0]) and int(a[5]) == int(cible[1]):
				a[1] = _reduire(a[1], l, cible[2])
	c[1] = _reduire(t, l, 0)
	var kc: Vector2i = Vector2i(floori(t[3] / CASE_TRONCS), floori(t[11] / CASE_TRONCS))
	if _cases_tr.has(kc):
		for i in range((_cases_tr[kc] as Array).size()):
			if _cases_tr[kc][i] == t:
				_cases_tr[kc][i] = c[1]


static func _reduire(t: PackedFloat32Array, l: PackedInt32Array, debut: int) -> PackedFloat32Array:
	for i in l:
		var o: int = (i + debut) * 16
		for q in [0, 2, 8, 10]:
			t[o + q] = 0.0
		t[o] = 0.001
		t[o + 5] = 0.001
		t[o + 10] = 0.001
	return t


## --- troncs, pour les heurts de la dameuse pilotée (16/12/2026) ---
## Pas un corps physique par arbre : les tampons des cases (déjà en mémoire pour les MultiMesh) rangés par case de
## 250 m de leur premier arbre, puis, à la demande et autour d'un seul point, indexés en cellules de 16 m (x, z).
const CASE_TRONCS: float = 250.0
const CELL_TRONCS: float = 16.0
const H_TRONC_MIN: float = 2.5          # m : les arbustes plus bas ne l'arrêtent pas (ESTIMÉ)
const CASES_PAR_APPEL: int = 3          # cases de 250 m indexées au plus par appel (le reste aux images suivantes)
var _cases_tr: Dictionary = {}          # Vector2i → [PackedFloat32Array] (pas encore indexées)
var _cell_tr: Dictionary = {}           # Vector2i → PackedFloat32Array [x, z, …]


## Troncs (x, z à plat) à moins de `r` (en carré) de `p`. Les cases proches sont indexées au fil des appels, les plus
## proches d'abord : quelques millisecondes au premier passage dans une forêt, rien ensuite.
func troncs_pres(p: Vector2, r: float) -> PackedFloat32Array:
	var kp: Vector2i = Vector2i(floori(p.x / CASE_TRONCS), floori(p.y / CASE_TRONCS))
	var faites: int = 0
	for anneau in range(3):
		for dx in range(-anneau, anneau + 1):
			for dz in range(-anneau, anneau + 1):
				if maxi(absi(dx), absi(dz)) != anneau or faites >= CASES_PAR_APPEL:
					continue
				var k: Vector2i = kp + Vector2i(dx, dz)
				if _cases_tr.has(k):
					for t in _cases_tr[k]:
						_indexer(t)
					_cases_tr.erase(k)
					faites += 1
	var out: PackedFloat32Array = PackedFloat32Array()
	for cx in range(floori((p.x - r) / CELL_TRONCS), floori((p.x + r) / CELL_TRONCS) + 1):
		for cz in range(floori((p.y - r) / CELL_TRONCS), floori((p.y + r) / CELL_TRONCS) + 1):
			var c: Variant = _cell_tr.get(Vector2i(cx, cz))
			if c != null:
				out.append_array(c)
	return out


func _indexer(t: PackedFloat32Array) -> void:
	var tmp: Dictionary = {}
	for i in range(0, t.size() - 15, 16):
		if t[i + 5] < H_TRONC_MIN:
			continue
		var k: Vector2i = Vector2i(floori(t[i + 3] / CELL_TRONCS), floori(t[i + 11] / CELL_TRONCS))
		if not tmp.has(k):
			tmp[k] = []
		(tmp[k] as Array).append_array([t[i + 3], t[i + 11]])
	for k2 in tmp:
		var pa: PackedFloat32Array = _cell_tr.get(k2, PackedFloat32Array())
		pa.append_array(PackedFloat32Array(tmp[k2]))
		_cell_tr[k2] = pa


## Une étape par image : maillages et nuanceur réunis faisaient 90 ms en fin de chargement.
func _preparer_pas() -> void:
	match _pas_prepa:
		0:
			_meshes.append(_conifere(9, 9, true, 0.70))
		1:
			_meshes.append(_conifere(4, 6, false, NEIGE_MOYEN))
			_meshes.append(_triangle())
		2:
			for k in range(3):
				var m: ShaderMaterial = _rel._shader(_SHADER) if k == 0 else (_mats[0] as ShaderMaterial).duplicate()
				m.set_shader_parameter("billboard", 1.0 if k == 2 else 0.0)
				m.set_shader_parameter("hiver", _rel._hiver)
				_rel._mats_hiver.append(m)
				_mats.append(m)
	_pas_prepa += 1


var _pas_prepa: int = 0
## Repli de départ, appliqué une fois la forêt posée (puce intégrée : 1, sans ombres des arbres).
var repli_voulu: int = 0


func _process(_dt: float) -> void:
	if _pas_prepa < 3 and DisplayServer.get_name() != "headless":
		_preparer_pas()
		return
	if not _a_degager.is_empty():
		var t0: int = Time.get_ticks_usec()
		_degager_pas()
		us_pas.append(Time.get_ticks_usec() - t0)
	if DisplayServer.get_name() == "headless" or _a_poser.is_empty():
		set_process(not _a_degager.is_empty())
		if _repli_pose or DisplayServer.get_name() == "headless":
			return
		_repli_pose = true
		if repli_voulu > 0:
			regler_repli(repli_voulu)      # posée en entier : le repli de départ s'applique à tout
		return
	var fin: int = Time.get_ticks_usec() + BUDGET_US
	while not _a_poser.is_empty() and Time.get_ticks_usec() < fin:
		var e: Array = _a_poser.pop_back()
		_poser(int(e[0]) - 1, e[1], e[2], e[3], e[4], e[5])


var _repli_pose: bool = false


## Repli en jeu : 0 tel quel ; 1 sans ombre des arbres, proches à 200 m ; 2 forêt lointaine à 900 m et
## au-delà jusqu'à 6 km. Sans rechargement, le temps de parcourir les nœuds.
func regler_repli(n: int) -> void:
	var pres: float = PORTEE_PRES if n == 0 else 200.0
	var moyen: float = PORTEE_MOYEN if n < 2 else 900.0
	var loin: float = PORTEE_LOIN if n < 2 else 6000.0
	for c in get_children():
		var mi: MultiMeshInstance3D = c as MultiMeshInstance3D
		if mi == null:
			continue
		if mi.material_override == _mats[0]:
			mi.visibility_range_end = pres
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if n == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.material_override == _mats[1]:
			mi.visibility_range_begin = pres
			mi.visibility_range_end = moyen
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if n == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.visibility_range_begin = moyen - 200.0
			mi.visibility_range_end = loin


func _poser(niveau: int, tampon: PackedFloat32Array, nb: int, debut: float, fin_portee: float, rang: int) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _meshes[niveau]
	mm.instance_count = nb
	mm.buffer = tampon
	_poses[Vector2i(niveau + 1, rang)] = mm
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mats[niveau]
	mi.layers = 1 | Cabin.LAYER_RELIEF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if niveau < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = debut
	mi.visibility_range_end = fin_portee
	mi.set_meta("sans_collision", true)
	add_child(mi)


## Hauteur 1, rayon 1 : `etages` couronnes de `pans` pans, irrégulières, normales adoucies
## (UV : x neige, y ombre).
func _conifere(etages: int, pans: int, avec_tronc: bool, neige_haut: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alea: RandomNumberGenerator = RandomNumberGenerator.new()
	alea.seed = 2747
	for e in range(etages):
		var t0: float = float(e) / etages
		var bas: float = 0.06 + 0.84 * t0
		var haut: float = minf(bas + 2.1 / etages, 1.0)
		var rayon: float = 0.62 * pow(1.0 - t0 * 0.93, 0.9)
		var pointes: Array = []
		for p in range(pans):
			var a: float = TAU * (p + 0.41 * e) / pans
			var rr: float = rayon * alea.randf_range(0.78, 1.15)
			pointes.append(Vector3(cos(a) * rr, bas - alea.randf_range(0.0, 0.03), sin(a) * rr))
		var s: Vector3 = Vector3(0.0, haut, 0.0)
		for p in range(pans):
			var v0: Vector3 = pointes[p]
			var v1: Vector3 = pointes[(p + 1) % pans]
			# la moitié du cône seulement reçoit la neige : le dessus de la branche
			for q in [[v0, 0.05, 0.55], [s, neige_haut, 1.0], [v1, 0.05, 0.55]]:
				var pt: Vector3 = q[0]
				var nm: Vector3 = (Vector3(pt.x, 0.0, pt.z).normalized() + Vector3.UP * 0.9).normalized() if pt != s else Vector3.UP
				st.set_normal(nm)
				st.set_uv(Vector2(q[1], q[2]))
				st.add_vertex(pt)
	if avec_tronc:
		for p in range(4):
			var a0: float = TAU * p / 4.0
			var a1: float = TAU * (p + 1) / 4.0
			var b0: Vector3 = Vector3(cos(a0) * 0.035, 0.0, sin(a0) * 0.035)
			var b1: Vector3 = Vector3(cos(a1) * 0.035, 0.0, sin(a1) * 0.035)
			var h0: Vector3 = b0 + Vector3.UP * 0.12
			var h1: Vector3 = b1 + Vector3.UP * 0.12
			for q in [b0, h0, b1, b1, h0, h1]:
				st.set_normal(Vector3(cos(a0), 0.0, sin(a0)))
				st.set_uv(Vector2(-1.0, 0.6))
				st.add_vertex(q)
	return st.commit()


func _triangle() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[Vector3(-0.6, 0.06, 0.0), NEIGE_LOIN.x, 0.55], [Vector3(0.0, 1.0, 0.0), NEIGE_LOIN.y, 1.0], [Vector3(0.6, 0.06, 0.0), NEIGE_LOIN.x, 0.55]]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(q[1], q[2]))
		st.add_vertex(q[0])
	var m: ArrayMesh = st.commit()
	return m
