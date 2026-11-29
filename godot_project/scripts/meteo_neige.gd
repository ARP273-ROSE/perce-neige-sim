## Flocons autour de la caméra (Meteo.flocons : 0 = rien, 1 = forte neige) : un nuage de particules qui suit la caméra,
## poussé par le vent du moment (LigneRemontee.vent_monde), seulement dehors (Main : meteo_dehors).
class_name MeteoNeige
extends CPUParticles3D

const N_MAX: int = 5200                 # (durée de vie doublée : même densité qu'avant)
const N_MAX_WEB: int = 1800
var main: Node = null
var _t: float = 0.0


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
	initial_velocity_min = 0.8
	initial_velocity_max = 1.4
	gravity = Vector3(0, -0.35, 0)
	damping_min = 0.4
	damping_max = 0.8
	scale_amount_min = 0.6
	scale_amount_max = 1.4
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.06, 0.06)          # (un peu plus gros qu'un vrai flocon : visible à l'écran)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = Color(1, 1, 1, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
	global_position = cam.global_position + Vector3(0, 11.0, 0)
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		var w: Vector3 = LigneRemontee.vent_monde(Time.get_ticks_msec() / 1000.0)
		# (les flocons tombent à ~1 m/s et suivent le vent : la gravité de la boîte porte la dérive)
		gravity = Vector3(w.x * 0.35, -0.35, w.z * 0.35)
