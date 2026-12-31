## Où la neige n'entre pas (retour d'essai du 30/12/2026 : « le blizzard qui traverse les bâtiments fermés »). Un point est à
## l'abri s'il a un toit au-dessus de lui ET un obstacle du côté d'où viennent les flocons : dans une gare fermée, rien ; sous
## un auvent ouvert, la tempête entre ; par une porte ouverte aussi ; dehors, derrière une maison, il neige.
## Deux relevés par rayons sur les formes solides du décor autour de la caméra, N × N cases de PAS m, en une texture :
##   v : altitude du toit le plus haut, rayons verticaux, cases du plan horizontal ;
##   x : distance du premier obstacle le long de la course des flocons (vent, chute de 1 m/s), cases du plan qui lui est
##       perpendiculaire. Relevé seulement s'il y a un toit dans la fenêtre. Lu avec ses quatre voisines, la plus proche :
##       une fente entre mur et toit ne laisse pas entrer la neige, une porte ouverte de plus de 2,5 m oui.
## Au plus BUDGET_US par image ; refait quand la caméra s'éloigne de DEPL m ou que le vent tourne ; l'ancien relevé, en
## coordonnées du monde, sert jusque-là. Partagé par les flocons (MeteoNeige) et la neige soufflée (NeigeSoufflee).
class_name AbriNeige
extends RefCounted

const N: int = 64
const PAS: float = 1.25
const BUDGET_US: int = 500
const DEPL: float = 6.0
const HAUT: float = 45.0                   # m au-dessus de la caméra : départ des rayons verticaux
const BAS: float = 12.0
const AMONT: float = 60.0                  # m contre la course : départ des rayons du vent
const AVAL: float = 45.0
const LOIN: float = 1.0e6
const COS_TOURNE: float = 0.985            # 10°
const AGE_MAX: int = 20000                 # ms : le décor a pu changer (gare chargée entre-temps)

static var tex: ImageTexture = null
static var actif: bool = false             # un toit dans la fenêtre du relevé en service
static var centre: Vector3 = Vector3.INF
static var course: Vector3 = Vector3.DOWN
static var n_releves: int = 0              # (bancs)
static var us_total: int = 0
static var _val: PackedFloat32Array = PackedFloat32Array()
static var _i: int = -1                    # rang du prochain rayon ; −1 : aucun relevé en cours
static var _c: Vector3 = Vector3.ZERO
static var _d: Vector3 = Vector3.DOWN
static var _toit: bool = false
static var _image: int = -1
static var _t_fin: int = 0


## Les deux axes du plan perpendiculaire à la course `d`.
static func axes(d: Vector3) -> Array:
	var a: Vector3 = d.cross(Vector3.RIGHT if absf(d.x) < 0.7 else Vector3.BACK).normalized()
	return [a, d.cross(a).normalized()]


## À appeler à chaque image par qui dessine de la neige (une seule fois comptée). `vent` : vent moyen du moment, m/s.
static func suivre(monde: World3D, cam: Vector3, vent: Vector3) -> void:
	var im: int = Engine.get_process_frames()
	if im == _image or monde == null:
		return
	_image = im
	if _i < 0:
		var d: Vector3 = Vector3(vent.x, -MeteoNeige.V_CHUTE, vent.z).normalized()
		if centre != Vector3.INF and centre.distance_squared_to(cam) < DEPL * DEPL and course.dot(d) > COS_TOURNE \
				and Time.get_ticks_msec() - _t_fin < AGE_MAX:
			return
		_c = cam
		_d = d
		_i = 0
		_toit = false
		_val.resize(N * N * 2)
		_val.fill(LOIN)
		for k in range(N * N):
			_val[2 * k + 1] = -LOIN
	_relever(monde.direct_space_state)


static func _relever(espace: PhysicsDirectSpaceState3D) -> void:
	var t0: int = Time.get_ticks_usec()
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	q.collision_mask = CollisionsJeu.COUCHE_DECOR
	var ab: Array = axes(_d)
	var n2: int = N * N
	while _i < 2 * n2:
		if _i == n2 and not _toit:
			_i = 2 * n2
			break
		var k: int = _i % n2
		var u: float = (k % N - N * 0.5 + 0.5) * PAS
		@warning_ignore("integer_division")
		var v: float = (k / N - N * 0.5 + 0.5) * PAS
		if _i < n2:
			q.from = _c + Vector3(u, HAUT, v)
			q.to = _c + Vector3(u, -BAS, v)
		else:
			var o: Vector3 = _c + (ab[0] as Vector3) * u + (ab[1] as Vector3) * v
			q.from = o - _d * AMONT
			q.to = o + _d * AVAL
		var r: Dictionary = espace.intersect_ray(q)
		if not r.is_empty():
			if _i < n2:
				_val[2 * k + 1] = (r["position"] as Vector3).y
				_toit = _toit or (r["position"] as Vector3).y > _c.y + 1.0
			else:
				_val[2 * k] = ((r["position"] as Vector3) - _c).dot(_d)
		_i += 1
		if _i % 16 == 0 and Time.get_ticks_usec() - t0 > BUDGET_US:
			break
	us_total += Time.get_ticks_usec() - t0
	if _i < 2 * n2:
		return
	_i = -1
	_t_fin = Time.get_ticks_msec()
	n_releves += 1
	centre = _c
	course = _d
	actif = _toit
	if actif:
		var img: Image = Image.create_from_data(N, N, false, Image.FORMAT_RGF, _val.to_byte_array())
		if tex == null:
			tex = ImageTexture.create_from_image(img)
		else:
			tex.update(img)


## Même calcul que le nuanceur (bancs).
static func a_l_abri(p: Vector3) -> bool:
	if not actif or tex == null:
		return false
	var img: Image = tex.get_image()
	var r: Vector3 = p - centre
	var c: Vector2i = Vector2i(floori(r.x / PAS + N * 0.5), floori(r.z / PAS + N * 0.5))
	var ab: Array = axes(course)
	var e: Vector2i = Vector2i(floori(r.dot(ab[0]) / PAS + N * 0.5), floori(r.dot(ab[1]) / PAS + N * 0.5))
	var w: Rect2i = Rect2i(0, 0, N, N)
	if not w.has_point(c) or not w.has_point(e):
		return false
	var x: float = LOIN
	for q in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if w.has_point(e + q):
			x = minf(x, img.get_pixelv(e + q).r)
	return p.y < img.get_pixelv(c).g - 0.3 and r.dot(course) > x + 0.05


static func regler(m: ShaderMaterial) -> void:
	m.set_shader_parameter("abri_actif", actif)
	if not actif:
		return
	var ab: Array = axes(course)
	m.set_shader_parameter("abri", tex)
	m.set_shader_parameter("abri_c", centre)
	m.set_shader_parameter("abri_d", course)
	m.set_shader_parameter("abri_a", ab[0])
	m.set_shader_parameter("abri_b", ab[1])


## À coller dans un nuanceur : à_l_abri(point du monde).
const NUANCEUR: String = """
uniform sampler2D abri : filter_nearest, repeat_disable;
uniform bool abri_actif = false;
uniform vec3 abri_c;
uniform vec3 abri_d;
uniform vec3 abri_a;
uniform vec3 abri_b;
bool a_l_abri(vec3 p) {
	if (!abri_actif) { return false; }
	vec3 r = p - abri_c;
	ivec2 c = ivec2(floor(r.xz / 1.25 + 32.0));
	ivec2 e = ivec2(floor(vec2(dot(r, abri_a), dot(r, abri_b)) / 1.25 + 32.0));
	if (min(min(c.x, c.y), min(e.x, e.y)) < 0 || max(max(c.x, c.y), max(e.x, e.y)) > 63) { return false; }
	if (p.y >= texelFetch(abri, c, 0).g - 0.3) { return false; }
	float x = texelFetch(abri, e, 0).r;
	x = min(x, min(texelFetch(abri, max(e - ivec2(1, 0), ivec2(0)), 0).r, texelFetch(abri, min(e + ivec2(1, 0), ivec2(63)), 0).r));
	x = min(x, min(texelFetch(abri, max(e - ivec2(0, 1), ivec2(0)), 0).r, texelFetch(abri, min(e + ivec2(0, 1), ivec2(63)), 0).r));
	return dot(r, abri_d) > x + 0.05;
}
"""
