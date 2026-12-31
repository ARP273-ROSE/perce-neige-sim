## Neige soufflée par le vent (27/12/2026, demande d'utilisateur : « je t'ai envoyé une vidéo de blizzard pour neige soufflée et
## son vent mais à améliorer »). Rien de ses vidéos n'est dans le jeu : ce qu'on y voit — un voile mince qui court au ras de la piste
## en longues traînées dans le vent, transparent vu de dessus, brillant vu en rasant, plus épais sur la bosse et qui
## s'en détache en panache — est calculé ici.
##   1. La NAPPE : trois feuilles qui épousent le sol affiché autour de la caméra, à 0,12, 0,45 et 1,3 m. Quantité de
##      neige : Meteo.flux_neige du vent du moment (seuil de Li et Pomeroy, cube de l'excès), plus forte sur les convexités
##      et les montées au vent, FACTEUR_DAME sur les pistes damées. Opacité d'une feuille traversée en biais :
##      1 − exp(−τ / |cos|). Traînées : un bruit étiré dans le vent, porté par le chemin de l'air (pn_vent.w), à
##      V_FEUILLE de la vitesse à 10 m. Passée une rupture de pente, la feuille garde la pente d'avant et quitte le sol.
##      Altitudes du sol dans une petite texture enroulée sur elle-même : en marchant, seules les cases qui entrent dans
##      la fenêtre sont relevées, au plus BUDGET_US par image. Un seul appel de dessin.
##   2. Les PANACHES des arêtes lointaines : bandes couchées dans le vent sur les points hauts nets (relief à plus de
##      CONVEXE m au-dessus de la moyenne de ses deux côtés à 120 m), au plus N_PANACHES, en un MultiMesh : un appel.
## Sans vent au-dessus du seuil, ou à l'abri : nœuds cachés, aucun calcul que ce test, deux fois par seconde.
## Épaisseurs, hauteurs, vitesses et facteurs : ESTIMÉ (ordres de grandeur de la littérature : saltation sous 10 à 15 cm,
## suspension qui décroît avec la hauteur, grains à la moitié ou aux trois quarts de la vitesse du vent à 10 m).
class_name NeigeSoufflee
extends Node3D

const PAS: float = 2.5
const N: int = 72                         # cases par côté : 180 m
const N_WEB: int = 48
const BUDGET_US: int = 800
const FEUILLES: Array = [[0.12, 1.0, 0.45], [0.45, 0.40, 0.62], [1.3, 0.12, 0.75]]   # [hauteur m, part de τ, vitesse / vent à 10 m]
## Épaisseur optique de la feuille du bas : TAU_1 × q / (1 + TAU_S × q) — proportionnelle au flux q tant qu'il est faible, puis
## bornée : le vent plus fort emporte aussi les grains plus vite et plus haut, on voit encore courir les traînées à 20 m/s.
const TAU_1: float = 2.5
const TAU_S: float = 0.7
const FACTEUR_DAME: float = 0.45
const VIDE: float = -1.0e9
const N_PANACHES: int = 140
const CONVEXE: float = 22.0
const PAS_CRETE: float = 100.0
const DEPL_PANACHES: float = 700.0

var main: Node = null
var _n: int = N
var _nappe: MeshInstance3D = null
var _mat: ShaderMaterial = null
var _img: Image = null
var _tex: ImageTexture = null
var _sol: PackedFloat32Array = PackedFloat32Array()     # par case : altitude, part de neige mobilisable
var _coin: Vector2i = Vector2i(1 << 30, 0)              # case du coin de la fenêtre
var _attente: PackedInt32Array = PackedInt32Array()     # cases (rang dans la texture) à relever
var _i_attente: int = 0
var _a_envoyer: bool = false
var _t: float = 0.0
var _souffle: bool = false
var _pan: MultiMeshInstance3D = null
var _mat_pan: ShaderMaterial = null
var _cretes: Array = []                   # [convexité, Vector3]
var _p_pan: Vector3 = Vector3.INF
var _i_crete: int = -1                    # rang de la case examinée ; −1 : à faire, −2 : fini
var _cle_vent: Array = []
var q_max: float = 0.0                    # flux possible à la caméra (rafales) — bancs


static func _bruit() -> ImageTexture:
	var f: FastNoiseLite = FastNoiseLite.new()
	f.seed = 7
	f.frequency = 0.035
	f.fractal_octaves = 4
	return ImageTexture.create_from_image(f.get_seamless_image(256, 256))


func _ready() -> void:
	name = "NeigeSoufflee"
	if OS.has_feature("web") or PerfManager.allege:
		_n = N_WEB
	visible = false


func _creer() -> void:
	var bruit: ImageTexture = _bruit()
	var g: float = main.relief._gamma()
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = _SHADER
	_sol.resize(_n * _n * 2)
	_sol.fill(VIDE)
	_img = Image.create_from_data(_n, _n, false, Image.FORMAT_RGF, _sol.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	for e in [["sol", _tex], ["bruit", bruit], ["n", float(_n)], ["pas", PAS], ["gamma", g]]:
		_mat.set_shader_parameter(e[0], e[1])
	var v: PackedVector3Array = PackedVector3Array()
	var c: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for k in range(FEUILLES.size()):
		var o: int = v.size()
		for j in range(_n):
			for i in range(_n):
				v.append(Vector3(i, FEUILLES[k][0], j))
				c.append(Vector2(FEUILLES[k][1], FEUILLES[k][2]))
		for j in range(_n - 1):
			for i in range(_n - 1):
				var a: int = o + j * _n + i
				idx.append_array([a, a + 1, a + _n, a + 1, a + _n + 1, a + _n])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _mat)
	_nappe = MeshInstance3D.new()
	_nappe.name = "Nappe"
	_nappe.mesh = m
	_nappe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nappe.custom_aabb = AABB(Vector3(0, -400, 0), Vector3(_n * PAS, 800, _n * PAS))
	add_child(_nappe)
	_mat_pan = ShaderMaterial.new()
	_mat_pan.shader = Shader.new()
	_mat_pan.shader.code = _SHADER_PANACHE
	_mat_pan.set_shader_parameter("bruit", bruit)
	_mat_pan.set_shader_parameter("gamma", g)


## Direction moyenne du vent (sans son flottement) : axe des traînées. Tournée à chaque image autour de l'origine du
## monde, à des kilomètres de là, elle ferait balayer les traînées de côté.
static func axe_vent() -> Vector2:
	var a: Vector3 = Meteo.avance_rafales().normalized()
	return Vector2(a.x, a.z)


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_souffle = false
		if Meteo.actif and cam != null and main != null and bool(main.get("meteo_dehors")) and main.relief != null and main.relief.pret \
				and main.relief.visible:
			var y: float = cam.global_position.y
			# (rafale : plus forte moyenne de 3 s ; les pointes la dépassent un peu)
			q_max = Meteo.flux_neige(maxf(Meteo.a_altitude("rafales", y), Meteo.a_altitude("vent", y)) * 1.05, Meteo.temperature_a(y))
			_souffle = q_max > 0.004
		if _souffle and _nappe == null:
			_creer()
		visible = _souffle
	if not _souffle or cam == null:
		return
	var p: Vector3 = cam.global_position
	var coin: Vector2i = Vector2i(floori(p.x / PAS) - _n / 2, floori(p.z / PAS) - _n / 2)
	if coin != _coin:
		_glisser(coin)
	_relever()
	var y0: float = roundf(p.y)
	_nappe.position = Vector3(coin.x * PAS, y0, coin.y * PAS)
	_mat.set_shader_parameter("coin", Vector2(coin))
	_mat.set_shader_parameter("y0", y0)
	var ax: Vector2 = axe_vent()
	_mat.set_shader_parameter("axe", ax)
	var u: float = Meteo.vent_monde(Meteo.horloge(), p.y).length()
	var q: float = Meteo.flux_neige(u, Meteo.temperature_a(p.y))
	_mat.set_shader_parameter("tau", TAU_1 * q / (1.0 + TAU_S * q))
	AbriNeige.suivre(get_world_3d(), p, Vector3(ax.x, 0.0, ax.y) * u)
	AbriNeige.regler(_mat)
	_panaches(p, ax, u)


## Nouvelle fenêtre : les cases qui y entrent sont vidées et mises en attente ; celles qui y restent gardent leur place
## dans la texture (rang = case modulo n).
func _glisser(coin: Vector2i) -> void:
	var tout: bool = absi(coin.x - _coin.x) >= _n or absi(coin.y - _coin.y) >= _n
	var ancien: Rect2i = Rect2i(_coin, Vector2i(_n, _n))
	_coin = coin
	var reste: PackedInt32Array = _attente.slice(_i_attente) if not tout else PackedInt32Array()
	# (colonnes neuves des rangées gardées : à droite ou à gauche selon le sens de la marche)
	var i0: int = 0 if tout or coin.x < ancien.position.x else ancien.end.x - coin.x
	var i1: int = _n if tout or coin.x >= ancien.position.x else ancien.position.x - coin.x
	for j in range(_n):
		var garde: bool = not tout and coin.y + j >= ancien.position.y and coin.y + j < ancien.end.y
		for i in range(i0 if garde else 0, i1 if garde else _n):
			var r: int = posmod(coin.y + j, _n) * _n + posmod(coin.x + i, _n)
			_sol[r * 2] = VIDE
			reste.append(r)
	_attente = reste
	_i_attente = 0
	_a_envoyer = true


func _relever() -> void:
	if _i_attente < _attente.size():
		var t0: int = Time.get_ticks_usec()
		var rel: ReliefBuilder = main.relief
		var dom: DomaineSkiable = main.domaine
		var n0: Vector2i = Vector2i(posmod(_coin.x, _n), posmod(_coin.y, _n))
		while _i_attente < _attente.size() and Time.get_ticks_usec() - t0 < BUDGET_US:
			var r: int = _attente[_i_attente]
			_i_attente += 1
			var x: float = (_coin.x + posmod(r % _n - n0.x, _n)) * PAS
			var z: float = (_coin.y + posmod(r / _n - n0.y, _n)) * PAS
			if not rel.dans_le_bloc(x, z, 5.0):
				continue
			var h: float = rel.hauteur_sol(x, z)
			if is_finite(h):
				_sol[r * 2] = h
				_sol[r * 2 + 1] = 1.0 if dom == null or dom.hors_piste(Vector3(x, h, z)) else FACTEUR_DAME
		_a_envoyer = true
	if _a_envoyer:
		_a_envoyer = false
		_img.set_data(_n, _n, false, Image.FORMAT_RGF, _sol.to_byte_array())
		_tex.update(_img)


# --- panaches des arêtes ---------------------------------------------------------------------------------------------

func _panaches(p: Vector3, ax: Vector2, u: float) -> void:
	var cle: Array = [Meteo.cond.get("dir"), Meteo.cond.get("vent"), Meteo.cond.get("rafales")]
	if cle != _cle_vent:
		_cle_vent = cle
		_i_crete = -1
	if _i_crete == -2:
		if p.distance_squared_to(_p_pan) > DEPL_PANACHES * DEPL_PANACHES and not _cretes.is_empty():
			_choisir_panaches(p, ax, u)
		if _pan != null:
			_mat_pan.set_shader_parameter("u_vue", maxf(u, 0.1))
		return
	var rel: ReliefBuilder = main.relief
	var x0: float = ReliefDonnees.X_OUEST + 300.0
	var z0: float = ReliefDonnees.Z_NORD + 300.0
	var nx: int = int((ReliefDonnees.X_EST - 300.0 - x0) / PAS_CRETE)
	var nz: int = int((ReliefDonnees.Z_SUD - 300.0 - z0) / PAS_CRETE)
	if _i_crete == -1:
		_i_crete = 0
		_cretes.clear()
	var t0: int = Time.get_ticks_usec()
	var d: Vector2 = ax * 120.0
	while _i_crete < nx * nz and Time.get_ticks_usec() - t0 < BUDGET_US:
		var q: Vector2 = Vector2(x0 + (_i_crete % nx) * PAS_CRETE, z0 + (_i_crete / nx) * PAS_CRETE)
		_i_crete += 1
		# (point le plus haut le long du vent, puis sa convexité)
		var hm: float = -INF
		var qm: Vector2 = q
		for k in range(-2, 3):
			var qk: Vector2 = q + ax * (25.0 * k)
			var hk: float = rel.hauteur(qk.x, qk.y)
			if hk > hm:
				hm = hk
				qm = qk
		var ha: float = rel.hauteur(qm.x - d.x, qm.y - d.y)
		var hb: float = rel.hauteur(qm.x + d.x, qm.y + d.y)
		var cv: float = hm - (ha + hb) * 0.5
		if cv > CONVEXE and hm > hb + 5.0 and hm > ha - 5.0:
			_cretes.append([cv, Vector3(qm.x, hm, qm.y)])
	if _i_crete < nx * nz:
		return
	_i_crete = -2
	# (à 130 m les unes des autres au moins, les plus vives d'abord : un point gardé par case de 130 m et ses voisines)
	_cretes.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var cases: Dictionary = {}
	var pris: Array = []
	for c in _cretes:
		var k: Vector2i = Vector2i(floori((c[1] as Vector3).x / 130.0), floori((c[1] as Vector3).z / 130.0))
		var libre: bool = true
		for m in range(9):
			var e: Variant = cases.get(k + Vector2i(m % 3 - 1, m / 3 - 1))
			if e != null and (e as Vector3).distance_squared_to(c[1]) < 130.0 * 130.0:
				libre = false
				break
		if libre:
			cases[k] = c[1]
			pris.append(c)
	_cretes = pris
	_choisir_panaches(p, ax, u)


## Les arêtes qui comptent d'ici : vives et proches (convexité / distance), refait tous les DEPL_PANACHES m.
func _choisir_panaches(p: Vector3, ax: Vector2, u: float) -> void:
	_p_pan = p
	var notes: Array = []
	for c in _cretes:
		notes.append([minf(float(c[0]), 60.0) / maxf((c[1] as Vector3).distance_to(p), 300.0), c])
	notes.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var pris: Array = []
	for i in range(mini(notes.size(), N_PANACHES if _n == N else N_PANACHES / 2)):
		pris.append(notes[i][1])
	if _pan != null:
		_pan.queue_free()
		_pan = null
	if pris.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var qd: PlaneMesh = PlaneMesh.new()
	qd.orientation = PlaneMesh.FACE_Z
	qd.size = Vector2.ONE
	qd.subdivide_width = 6
	qd.material = _mat_pan
	mm.mesh = qd
	mm.instance_count = pris.size()
	var u0: float = maxf(Meteo.a_altitude("vent", p.y), 0.1)
	var boite: AABB = AABB(pris[0][1], Vector3.ZERO)
	for i in range(pris.size()):
		var pt: Vector3 = pris[i][1]
		boite = boite.expand(pt)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pt))
		mm.set_instance_custom_data(i, Color(Meteo.a_altitude("vent", pt.y) / u0, Meteo.seuil_transport(Meteo.temperature_a(pt.y)),
			clampf(float(pris[i][0]) / 60.0, 0.4, 1.3), float(i % 17) / 17.0))
	_pan = MultiMeshInstance3D.new()
	_pan.name = "Panaches"
	_pan.multimesh = mm
	_pan.custom_aabb = boite.grow(300.0)
	_pan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat_pan.set_shader_parameter("axe", ax)
	_mat_pan.set_shader_parameter("u_vue", maxf(u, 0.1))
	add_child(_pan)


const _SHADER: String = "shader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;\n" + AbriNeige.NUANCEUR + """
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;
global uniform vec4 pn_vent;
uniform sampler2D sol : filter_nearest, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float gamma = 1.0;
uniform float n = 72.0;
uniform float pas = 2.5;
uniform vec2 coin;
uniform float y0;
uniform vec2 axe;
uniform float tau;
varying vec3 pw;
varying float dose;
varying float vit;
varying float feuille;
// sol aux cases (relatives au coin de la fenêtre), entre quatre cases ; x altitude, y part mobilisable
vec2 case_sol(vec2 c) {
	vec2 k = mod(coin + clamp(c, vec2(0.0), vec2(n - 1.0)), n);
	return texelFetch(sol, ivec2(k + 0.5), 0).xy;
}
float alt(vec2 c, float defaut) {
	c = clamp(c, vec2(0.0), vec2(n - 1.001));
	vec2 i = floor(c); vec2 f = c - i;
	float a = case_sol(i).x, b = case_sol(i + vec2(1.0, 0.0)).x, e = case_sol(i + vec2(0.0, 1.0)).x, g = case_sol(i + 1.0).x;
	if (min(min(a, b), min(e, g)) < -1.0e8) { return defaut; }
	return mix(mix(a, b, f.x), mix(e, g, f.x), f.y);
}
void vertex() {
	vec2 c = VERTEX.xz;
	vec2 s = case_sol(c);
	float h = s.x;
	feuille = UV.x;
	vit = UV.y;
	dose = 0.0;
	float leve = 0.0;
	if (h > -1.0e8) {
		vec2 e = axe / pas;
		float av = alt(c - e * 7.0, h), av2 = alt(c - e * 14.0, av), ap = alt(c + e * 7.0, h);
		float ar = alt(c - e * 14.0, h), ar2 = alt(c - e * 28.0, ar);
		float pente = (ap - av) / 14.0;                                   // > 0 : le terrain monte dans le vent
		float bosse = (h - 0.5 * (av + ap)) / 7.0;                         // > 0 : convexe
		// rupture de pente : la feuille prolonge la pente d'avant en retombant de 1 pour 8
		leve = max(max(av + (av - av2) - h - 0.9, ar + (ar - ar2) - h - 1.8), 0.0);
		leve = min(leve, 6.0) * 0.8;
		dose = s.y * clamp(1.0 + 0.8 * pente + 3.0 * bosse, 0.25, 3.0) / (1.0 + 0.35 * leve);
	} else {
		h = y0;
	}
	VERTEX = vec3(c.x * pas, h - y0 + VERTEX.y + leve, c.y * pas);
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 bord = abs(pw.xz - CAMERA_POSITION_WORLD.xz) / (n * pas * 0.5);
	dose *= 1.0 - smoothstep(0.62, 0.95, length(bord));
}
void fragment() {
	vec3 vers = pw - CAMERA_POSITION_WORLD;
	float d = length(vers);
	vec3 nor = normalize(cross(dFdx(pw), dFdy(pw)));
	float rasant = max(abs(dot(nor, vers / max(d, 0.01))), mix(0.35, 0.07, feuille));   // (feuilles hautes : diffuses, jamais une ligne)
	// traînées : longues dans le vent, étroites en travers ; elles serpentent un peu
	vec2 q = vec2(dot(pw.xz, axe), dot(pw.xz, vec2(-axe.y, axe.x)));
	float ch = pn_vent.w * vit;
	float serp = texture(bruit, vec2((q.x - ch * 0.6) / 700.0, q.y / 500.0)).r - 0.5;
	q.y += serp * 14.0;
	float n1 = texture(bruit, vec2((q.x - ch) / 110.0 + vit * 3.1, q.y / 13.0)).r;
	float n2 = texture(bruit, vec2((q.x - ch * 1.12) / 46.0, q.y / 4.1 + vit)).r;
	float b = n1 * 0.62 + n2 * 0.38;
	// plus il y a de neige, moins il reste de vides entre les traînées
	float t = tau * feuille * dose;
	float vide = mix(0.52, 0.30, clamp(t * 0.4, 0.0, 1.0));
	float trainee = smoothstep(vide, vide + 0.34, b);
	float a = 1.0 - exp(-t * trainee * trainee * 1.6 / rasant);
	a *= smoothstep(0.4, 2.5, d);
	// feuille à hauteur des yeux, vue par la tranche : effacée
	a *= mix(smoothstep(0.02, 0.10, abs(vers.y) / max(d, 0.01)), 1.0, feuille);
	// cœur des traînées en plein soleil, leurs bords et les creux à leur ombre (sinon, blanc sur blanc : rien ne court)
	vec3 neige = mix(vec3(0.74, 0.79, 0.87), vec3(1.0, 1.0, 1.0), smoothstep(vide + 0.04, vide + 0.36, b));
	vec3 c = mix(neige, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour;
	ALBEDO = pow(max(c, vec3(0.0)), vec3(gamma));
	ALPHA = a_l_abri(pw) ? 0.0 : clamp(a, 0.0, 0.92);
}
"""

const _SHADER_PANACHE: String = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;
global uniform vec4 pn_vent;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float gamma = 1.0;
uniform vec2 axe;
uniform float u_vue = 1.0;
varying vec2 uv;
varying float force;
varying float d;
varying float graine;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float u = u_vue * INSTANCE_CUSTOM.x;
	float q = pow(max(u - INSTANCE_CUSTOM.y, 0.0) / 12.0, 3.0);
	uv = vec2(VERTEX.x + 0.5, VERTEX.y + 0.5);
	graine = INSTANCE_CUSTOM.w;
	vec3 vers = CAMERA_POSITION_WORLD - o;
	d = length(vers);
	vec3 t = vec3(axe.x, 0.0, axe.y);
	float cote = length(cross(t, vers / d));                 // 1 : vu de côté, 0 : dans l'axe du vent
	float longueur = (40.0 + 11.0 * u) * INSTANCE_CUSTOM.z;
	float haut = (8.0 + 1.7 * u) * INSTANCE_CUSTOM.z;    // (à 20 m/s : 260 m de long, 42 m de haut — ESTIMÉ)
	// bande dans le plan du vent et de la verticale : part de l'arête, s'épaissit et retombe un peu sous le vent
	float x = uv.x;
	vec3 w = o + t * (x * longueur - 6.0) + vec3(0.0, (uv.y - 0.25) * haut * (0.35 + 0.65 * sqrt(x)) - 0.12 * longueur * x * x, 0.0);
	force = clamp(1.0 - exp(-3.0 * q), 0.0, 1.0) * smoothstep(0.25, 0.6, cote) * smoothstep(90.0, 220.0, d);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	if (force < 0.01) { VERTEX = vec3(0.0); }
}
void fragment() {
	float b = texture(bruit, vec2(uv.x * 0.9 - pn_vent.w / 160.0 + graine, uv.y * 0.35 + graine * 5.0)).r * 0.6
		+ texture(bruit, vec2(uv.x * 2.3 - pn_vent.w / 70.0, uv.y * 0.9 + graine * 3.0)).r * 0.4;
	float env = smoothstep(0.0, 0.10, uv.x) * pow(1.0 - uv.x, 1.3) * smoothstep(0.0, 0.25, uv.y) * (1.0 - smoothstep(0.35, 1.0, uv.y));
	vec3 neige = mix(vec3(0.80, 0.85, 0.92), vec3(1.04), smoothstep(0.35, 0.65, b) * smoothstep(0.05, 0.4, uv.y));   // (dessous à l'ombre)
	vec3 c = mix(neige, pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour;
	ALBEDO = pow(max(c, vec3(0.0)), vec3(gamma));
	ALPHA = clamp(force * env * smoothstep(0.28, 0.60, b), 0.0, 1.0);
}
"""
