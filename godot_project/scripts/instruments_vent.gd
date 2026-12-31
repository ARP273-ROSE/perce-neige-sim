extends Node3D
## Anémomètre à coupelles et girouette (pylônes, toits de gares) : ils montrent le vent de Meteo là où ils sont, celui
## qui ralentit ou arrête la ligne et que lit le pupitre (`lieu`). « Ignorer le vent » ne touche que la ligne.
##  - Moulinet : centre des coupelles à U / K_COUPELLES (Robinson 1846 : un tiers du vent ; les modernes, 2,2 à 3,5).
##    Inertie en distance d'air L (dω/dt = (ω_eq − ω)·U / L) : la constante de distance d'un anémomètre est de quelques
##    mètres, plus longue quand le vent tombe qu'il ne monte — L_MONTE et L_TOMBE ESTIMÉS.
##  - Girouette : ressort-amortisseur du second ordre, raideur en U² (longueur d'onde propre LAMBDA, amortissement ZETA :
##    ESTIMÉS dans les plages usuelles) ; la pointe (−z au repos) vers d'où vient le vent.
##  - À l'image : au plus PAS_MAX par image (trois coupelles : au-delà de 60°, il semblerait tourner à l'envers) et un
##    disque flou qui monte. Rien au-delà de PORTEE ni hors champ.
## Un nœud à script n'est pas pris par MeshMerge : les pièces restent mobiles.

const K_COUPELLES: float = 3.0
const L_MONTE: float = 3.0
const L_TOMBE: float = 7.0
const U_SEUIL: float = 0.4                # m/s : en dessous, le frottement l'arrête (ESTIMÉ)
const LAMBDA: float = 5.0
const ZETA: float = 0.35
const PORTEE: float = 160.0
const PAS_MAX: float = 0.70               # rad par image (40°)
const TRAVERS: float = 0.35               # turbulence de travers / de face : petites oscillations du cap (ESTIMÉ)

var r_bras: float = 0.17
var moulinet: Node3D = Node3D.new()
var girouette: Node3D = Node3D.new()
var omega: float = 0.0                    # rad/s, vraie vitesse (celle dessinée est bornée)
var cap: float = 0.0                      # rad autour de Y, repère du parent
var _w_cap: float = 0.0
var _flou: MeshInstance3D = null
var _mat_flou: StandardMaterial3D = null
var _repos: float = 0.0
var _cale: bool = false


## Instrument sous `parent` : centre du moulinet et pied de la girouette (repère du parent), rayon des bras.
static func poser(parent: Node3D, moulin: Vector3, pied: Vector3, r: float) -> Node3D:
	var i: Node3D = (load("res://scripts/instruments_vent.gd") as GDScript).new()
	i.name = "InstrumentsVent"
	i.position = moulin
	i.r_bras = r
	i.moulinet.name = "Moulinet"
	i.girouette.name = "Girouette"
	i.girouette.position = pied - moulin
	i.add_child(i.moulinet)
	i.add_child(i.girouette)
	parent.add_child(i)
	return i


## Pièces dessinées : deux maillages au lieu d'une dizaine, portée bornée, et le disque flou des grands vents.
func finir() -> void:
	MeshMerge.merge(moulinet, [], "Moulinet")
	MeshMerge.merge(girouette, [], "Girouette")
	_mat_flou = StandardMaterial3D.new()
	_mat_flou.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_flou.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_flou.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_flou.albedo_color = Color(0.10, 0.10, 0.11, 0.0)
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = r_bras - 0.05
	t.outer_radius = r_bras + 0.05
	t.rings = 24
	t.ring_segments = 6
	t.material = _mat_flou
	_flou = MeshInstance3D.new()
	_flou.name = "Flou"
	_flou.mesh = t
	_flou.scale = Vector3(1, 0.6, 1)
	_flou.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flou.visible = false
	add_child(_flou)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = PORTEE


## Vent (m/s, monde) à l'instant t au point p.
static func vent(t: float, p: Vector3) -> Vector3:
	return Meteo.vent_lieu(t, p) if Meteo.actif else LigneRemontee.vent_monde(t, p.y)


## Où la ligne mesure le vent : son pylône à anémomètre, sinon la gare du haut (instrument du toit, le plus exposé).
static func lieu(lg: LigneRemontee) -> Vector3:
	if not lg.has_meta("anemometre_d"):
		var d: float = lg.longueur_h()
		for tr in (lg.reglage("dessin_pylones", {}) as Dictionary).get("troncons", []):
			if not bool((tr as Dictionary).get("anemometre", false)):
				continue
			for p in lg.pylones:
				if float(p["d"]) >= float(tr["de"]) and float(p["d"]) < float(tr["a"]):
					d = float(p["d"])
		if lg.pylones.is_empty():
			return lg.to_global(Vector3(0.0, lg.y_cable(d, true), -d))      # (pas encore chargée : à revoir)
		lg.set_meta("anemometre_d", d)
	var x: float = float(lg.get_meta("anemometre_d"))
	return lg.to_global(Vector3(0.0, lg.y_cable(x, true), -x))


## [vent du moment, rafales du relevé] (m/s) à l'anémomètre de la ligne. Les rafales, comparées aux seuils, sont la plus
## forte moyenne sur 3 s que l'instrument peut montrer (Meteo.table_rafales).
static func mesure(lg: LigneRemontee) -> Vector2:
	var p: Vector3 = lieu(lg)
	var u: float = vent(Meteo.horloge(), p).length()
	return Vector2(u, Meteo.a_altitude("rafales", p.y) if Meteo.actif else u)


func _process(delta: float) -> void:
	if _repos > 0.0:
		_repos -= delta
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var p: Vector3 = global_position
	if cam == null or cam.global_position.distance_squared_to(p) > PORTEE * PORTEE:
		_repos = 0.5
		_cale = false
		return
	if not cam.is_position_in_frustum(p):
		_repos = 0.1
		_cale = false
		return
	var t: float = Meteo.horloge()
	var w: Vector3 = vent(t, p)
	# (turbulence de travers : la même table, prise ailleurs)
	var v: Vector3 = w.rotated(Vector3.UP, TRAVERS * Meteo.rafale(t + 517.0) * _part_rafale(p.y))
	avancer(delta, global_basis.orthonormalized().inverse() * v)


static func _part_rafale(alt: float) -> float:
	if not Meteo.actif:
		return 0.2
	var u: float = Meteo.a_altitude("vent", alt)
	return clampf((Meteo.a_altitude("rafales", alt, u) - u) / maxf(u, 1.0), 0.0, 1.0)


## Un pas de `dt` s dans le vent `v` (repère de l'instrument, vers où il souffle).
func avancer(dt: float, v: Vector3) -> void:
	var u: float = Vector2(v.x, v.z).length()
	var eq: float = u / (K_COUPELLES * r_bras) if u > U_SEUIL else 0.0
	var vise: float = atan2(v.x, v.z) if u > 0.05 else cap          # la pointe, −z, contre le vent
	if not _cale:
		# (revenu en vue : déjà établi)
		_cale = true
		omega = eq
		cap = vise
		_w_cap = 0.0
	omega = eq + (omega - eq) * exp(-dt * maxf(u, 1.0) / (L_MONTE if eq > omega else L_TOMBE))
	if omega < 0.05 and eq == 0.0:
		omega = 0.0
	moulinet.rotate_y(minf(omega * dt, PAS_MAX))
	var wn: float = TAU * minf(u, 20.0) / LAMBDA
	var n: int = clampi(ceili(wn * dt / 0.25), 1, 12)
	var h: float = minf(dt, 0.1) / n
	for _k in range(n):
		# (sans vent elle garde son cap, freinée par son axe)
		_w_cap += (wn * wn * angle_difference(cap, vise) - (2.0 * ZETA * wn + 0.5) * _w_cap) * h
		cap = wrapf(cap + _w_cap * h, -PI, PI)
	girouette.rotation.y = cap
	if _flou != null:
		var a: float = smoothstep(0.35, 0.9, omega * maxf(dt, 1.0 / 60.0)) * 0.45
		_flou.visible = a > 0.01
		_mat_flou.albedo_color.a = a
