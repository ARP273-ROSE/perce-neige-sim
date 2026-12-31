## Flocons autour de la caméra (Meteo.flocons : 0 = rien, 1 = forte neige) : un nuage de particules qui suit la caméra,
## porté par le vent du moment (LigneRemontee.vent_monde), seulement dehors (Main : meteo_dehors).
## Physique (27/12/2026) : un flocon n'a presque pas d'inertie — il tombe à sa vitesse limite V_CHUTE (≈ 1 m/s pour
## un flocon en étoile ou un agrégat sec : 0,5 à 1,5 m/s, Locatelli et Hobbs 1974) et va à l'horizontale à la vitesse du
## vent. Chaque flocon naît donc avec la vitesse (vent, −V_CHUTE), sans accélération ni freinage, et la couche où ils
## naissent (H_NAISSANCE au-dessus de la caméra) est décalée contre le vent de vent × H_NAISSANCE / V_CHUTE : ils
## arrivent autour de la caméra, sous l'angle vrai (45° à 1 m/s de vent, 6° de l'horizontale à 10 m/s). Avant : une
## accélération de 0,35 × vent pendant toute la chute — trois fois la vitesse du vent à hauteur d'yeux par jour de
## neige, et des flocons emportés loin de la caméra.
## Vent fort (27/12/2026) : nés 11 s avant d'arriver, les flocons manquaient la caméra dès que le vent changeait en route
## (±4 m/s de rafale sur 11 s : 44 m, pour une boîte de 22 m) — la neige disparaissait dans la tempête. Ils naissent
## maintenant au plus à DIST_NAISSANCE m contre le vent, dans une boîte qui s'étire en hauteur jusqu'au sol. Et chacun
## est étiré dans le sens de sa course de ce qu'il parcourt en EXPOSITION s, comme l'œil et l'appareil le voient.
class_name MeteoNeige
extends CPUParticles3D

const V_CHUTE: float = 1.0
const H_NAISSANCE: float = 11.0
const DIST_NAISSANCE: float = 30.0      # m — ESTIMÉ : au-delà, les flocons ne se distinguent plus
const EXPOSITION: float = 1.0 / 60.0    # s — ESTIMÉ

const N_MAX: int = 5200                 # (durée de vie doublée : même densité qu'avant)
const N_MAX_WEB: int = 1800
var main: Node = null
var _t: float = 0.0
var _vent: Vector3 = Vector3.ZERO
var _mat: ShaderMaterial = null
var _t_vol: float = H_NAISSANCE / V_CHUTE     # s, de la naissance au passage près de la caméra

## Flocon : carré tourné vers la caméra autour de l'axe de sa course (Y de l'instance, particle_flag_align_y), étiré.
const _SHADER: String = "shader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;\n" + AbriNeige.NUANCEUR + """
uniform float etire = 0.0;
uniform float grosseur = 1.0;
varying float pres;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float e = length(MODEL_MATRIX[1].xyz);
	float g = e * grosseur;
	vec3 a = MODEL_MATRIX[1].xyz / max(e, 1e-4);
	vec3 vers = normalize(CAMERA_POSITION_WORLD - o);
	vec3 c = cross(a, vers);
	float s = length(c);
	c = s > 1e-3 ? c / s : vec3(1.0, 0.0, 0.0);
	// (vu dans l'axe de sa course : un point, pas un trait)
	vec3 h = normalize(cross(vers, c));
	vec3 w = o + c * VERTEX.x * g + h * VERTEX.y * g + a * sign(VERTEX.y) * etire * 0.5;
	if (a_l_abri(o)) { w = o; }                            // (dans un bâtiment : pas de flocon)
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	pres = mix(1.0, smoothstep(0.7, 2.5, length(CAMERA_POSITION_WORLD - o)), clamp(etire * 5.0, 0.0, 1.0));      // (près de l'œil, en tempête : flous, effacés)
}
void fragment() {
	ALBEDO = vec3(1.0);
	ALPHA = 0.9 * pres * (1.0 - smoothstep(0.6, 1.0, length(UV * 2.0 - 1.0) * (etire > 0.05 ? 0.8 : 0.0)));
}
"""


func _ready() -> void:
	name = "MeteoNeige"
	emitting = false
	amount = N_MAX_WEB if OS.has_feature("web") else N_MAX
	# (retour d'essai du 29/11/2026 : « la neige ne tombe pas longtemps » — nés 10 m au-dessus de la caméra, ils
	# mouraient au bout de 6 s, à hauteur des yeux : ils naissent maintenant dans une couche de 8 à 14 m au-dessus et
	# vivent 14 s, assez pour tomber jusqu'à ~10 m sous la caméra)
	lifetime = 14.0
	preprocess = 10.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(22.0, 3.0, 22.0)
	direction = Vector3.DOWN
	spread = 12.0
	initial_velocity_min = 0.8 * V_CHUTE
	initial_velocity_max = 1.2 * V_CHUTE
	gravity = Vector3.ZERO
	damping_min = 0.0
	damping_max = 0.0
	scale_amount_min = 0.6
	scale_amount_max = 1.4
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.06, 0.06)          # (un peu plus gros qu'un vrai flocon : visible à l'écran)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = _SHADER
	_mat = m
	particle_flag_align_y = true
	q.material = m
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	var k: float = Meteo.flocons()
	var dehors: bool = main != null and bool(main.get("meteo_dehors"))
	var cam: Camera3D = get_viewport().get_camera_3d()
	if k <= 0.01 or not dehors or cam == null:
		if emitting:
			emitting = false
		visible = false
		return
	visible = true
	emitting = true
	# (nombre par paliers de 100 : changer `amount` relance l'émission)
	var n_max: int = N_MAX_WEB if OS.has_feature("web") else N_MAX
	var voulu: int = maxi(100, int(round(n_max * (0.15 + 0.85 * k) / 100.0)) * 100)
	if absi(voulu - amount) >= 100:
		amount = voulu
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_vent = LigneRemontee.vent_monde(Meteo.horloge(), cam.global_position.y)
		var vf: Vector3 = Vector3(_vent.x, -V_CHUTE, _vent.z)
		direction = vf.normalized()
		# (dispersion : ±12° par vent nul, resserrée quand le vent domine — la turbulence ne grandit pas comme lui)
		spread = rad_to_deg(atan(0.21 * V_CHUTE / vf.length()))
		initial_velocity_min = 0.8 * vf.length()
		initial_velocity_max = 1.2 * vf.length()
		_t_vol = minf(H_NAISSANCE / V_CHUTE, DIST_NAISSANCE / maxf(Vector2(_vent.x, _vent.z).length(), 0.1))
		var f: float = 1.0 - _t_vol * V_CHUTE / H_NAISSANCE          # 0 : air calme, vers 1 : tempête
		emission_box_extents = Vector3(22.0, lerpf(3.0, 9.0, f), 22.0)
		lifetime = maxf(_t_vol * 1.3, 2.5)
		_mat.set_shader_parameter("etire", vf.length() * EXPOSITION)
		# (flocons brisés par le vent : des grains, trois fois plus fins dans la tempête — ESTIMÉ)
		_mat.set_shader_parameter("grosseur", lerpf(1.0, 0.33, f))
	AbriNeige.suivre(get_world_3d(), cam.global_position, _vent)
	AbriNeige.regler(_mat)
	# (couche de naissance décalée contre le vent : les flocons nés là passent autour de la caméra)
	global_position = cam.global_position + Vector3(0, V_CHUTE * _t_vol, 0) - Vector3(_vent.x, 0.0, _vent.z) * _t_vol
