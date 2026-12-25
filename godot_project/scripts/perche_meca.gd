class_name PercheMeca
extends RefCounted
## Perches de téléski (chantier « mécanismes réels », étape 6) : ce qui pend sous la pince obéit à la mécanique, à
## toute vitesse, charge, freinage (normal ou d'urgence) et position (ligne, pylônes, demi-tours des gares).
##
## 1. Pendule. Libre (sans skieur), la perche est une tige pendue à son articulation (sur l'axe de la pince de l'enrouleur (bras et
##    boîtier suivent), ou sous les anneaux de la douille d'un TKD). L'articulation suit le câble : son accélération a (relevée sur la
##    place de la pince d'une image à l'autre, lissée sur TAU_ACC) incline la pesanteur apparente g − a. Deux angles
##    dans le repère du véhicule : θ dans le plan du câble (θ > 0 : le bout part vers l'avant, au freinage), φ en
##    travers (φ > 0 : vers l'extérieur de la boucle, X+, dans un demi-tour) :
##        θ'' = −(ω²/g)·[(g + a_y)·sin θ − a_z·cos θ] − 2ζω·θ'
##        φ'' = −(ω²/g)·[(g + a_y)·sin φ + a_x·cos φ] − 2ζω·φ'
##    ω² = 3g / 2L (tige pendue par un bout, L de l'articulation au bout). Équilibre : tan θ = a_z / (g + a_y) —
##    8,7° à 1,5 m/s² (arrêt d'urgence), ~17° de premier élan, puis l'oscillation s'amortit. Au passage d'un pylône le
##    câble change de pente : l'articulation prend un à-coup (en partie horizontal sur une ligne en pente) et la perche
##    se balance. TKD : φ reste celui de VehiculeRemontee.balancer_perche (guides de pylône, guides en U de la gare
##    motrice) ; seul θ s'y ajoute.
## 2. Rappel. Lâchée, la perche n'est plus « remise » d'un coup sous le boîtier : l'enrouleur (TKE, archets) ré-enroule
##    la corde sous son ressort, vitesse bornée par son régulateur ; la canne télescopique du TKD rentre sous son
##    ressort et son amortisseur pneumatique. Longueur l : l'' = −W²·(l − l_repos) − 2ζ_l·W·l', |l'| ≤ V_MAX, butée
##    au repos sans rebond. Pendant ce temps le pendule part de l'angle qu'avait la perche tirée.
## Tenue par un skieur (tirés, joueur), la perche reste posée par VehiculeRemontee.tendre_perche ; on y relève seulement
## longueur et angles (vitesses comprises) pour que le lâcher parte de là sans saut.
## Toutes les constantes sont ESTIMÉES (aucune fiche constructeur publique trouvée).

const G: float = 9.81
const TAU_ACC: float = 0.20             # s, lissage de l'accélération de l'articulation (polygone des poulies)
const A_MAX: float = 30.0               # m/s², borne d'un à-coup relevé
const ZETA_TKE: float = 0.15            # ESTIMÉ : corde, anneaux et traînée de la perche (lâchée à l'horizontale, elle
                                        # repart d'environ 60° de l'autre côté, pas de 90°)
const ZETA_TKD_LONG: float = 0.15       # ESTIMÉ : anneaux de la douille, traînée (en travers : PERCHE_ZETA)
const ANGLE_MAX: float = 1.57           # rad (perche tirée presque à l'horizontale par un skieur loin derrière)
# enrouleur : ressort du tambour, régulateur centrifuge (ESTIMÉ : 3,4 m de corde rentrés en ~2,3 s)
const W_ENROULEUR: float = 3.0
const ZETA_ENROULEUR: float = 0.8
const V_ENROULEUR: float = 1.6
# canne télescopique du TKD : ressort et amortisseur pneumatique (ESTIMÉ : 2,1 m rentrés en ~2,5 s)
const W_TELESCOPE: float = 2.0
const ZETA_TELESCOPE: float = 1.0
const V_TELESCOPE: float = 0.9
# vent sur la perche vide : 0,5·ρ·Cx·S/m, Cx·S ≈ 0,11 m², m ≈ 15 kg (ESTIMÉ)
const K_VENT: float = 0.0044
const L_PERCHE_TKE: float = VehiculeRemontee.TKE_PERCHE        # de l'attache de la corde au bout (rondelle, archet)

var theta: float = 0.0
var dtheta: float = 0.0
var phi: float = 0.0
var dphi: float = 0.0
var l: float = -1.0                     # longueur : corde (TKE) ou articulation → assiette (TKD) ; < 0 : à relever
var dl: float = 0.0
var tenue: bool = false
var image: int = -10                    # dernière image animée
var _p: Vector3 = Vector3.INF
var _vit: Vector3 = Vector3.INF
var _acc: Vector3 = Vector3.ZERO       # (repère du véhicule)
var lachee: bool = false              # lâchée en ligne par un skieur : libre jusqu'à la gare (TKD en montée)


## Animée à l'image précédente (ou à celle-ci) : le lâcher passe par le rappel au lieu de replier la perche d'un coup.
func anime() -> bool:
	return Engine.get_process_frames() - image <= 2


## Appelé par LigneRemontee._placer pour chaque perche posée (pt0 : place de la pince, repère de la ligne).
static func placer(lg: LigneRemontee, v: VehiculeRemontee, i: int, z0: String, s: float, pt0: Vector3,
		montee_v: bool, au_rail: bool, proche: bool) -> void:
	var tkd: bool = lg.famille == "perche_debrayable"
	if tkd:
		v.ecarter_tkd(lg.ecart_guides_tkd(-pt0.z, montee_v) if z0 == "ligne" and not au_rail else 0.0)
	var tenue_i: bool = i == lg.perche_joueur or lg._tires_tendues.has(i)
	var m: PercheMeca = v.meca_perche
	if m == null:
		m = PercheMeca.new()
		v.meca_perche = m
	var dt: float = lg._dt
	if dt <= 0.0 or m.image == Engine.get_process_frames():
		return
	if au_rail:
		m._ranger(v, dt)
		return
	if not proche:
		# (au loin : la pose simple d'avant, sans dynamique)
		m.repos(v, false)
		if tkd and not tenue_i and not (montee_v and z0 == "ligne"):
			_balancer_tkd(lg, v, z0, s, dt)
		return
	# pas réel depuis la dernière image animée (une image sur quatre au-delà de 250 m)
	var n: int = Engine.get_process_frames() - m.image
	var dt_e: float = dt * float(clampi(n, 1, 8))
	m.image = Engine.get_process_frames()
	m._mesurer(v.global_position, cadre(v.global_transform.basis), dt_e, n > 8)
	if tenue_i:
		m._suivre(v, dt_e)
		return
	if m.tenue:
		m._lacher(v)
	if z0 != "ligne":
		m.lachee = false
	if tkd:
		# en travers : le pendule existant (guides, centrifuge des demi-tours) ; en montée, seulement une perche lâchée
		# par son skieur (une perche montante jamais tenue reste comme avant : en ligne, un TKD ne lance de perche que
		# pour un skieur)
		if montee_v and z0 == "ligne" and not m.lachee:
			return
		_balancer_tkd(lg, v, z0, s, dt)
	m._pas(v, dt, tkd)


## Lignes menées par le noyau natif (téléskis à enrouleur et archets : il pose les véhicules, _placer n'y passe plus
## qu'en gare de tronçons jumelés) : mêmes perches, sur les véhicules visibles ; à plus de 60 m du point de vue, la pose
## simple (comme _corps_proche).
static func etape_noyau(lg: LigneRemontee) -> void:
	if lg._dt <= 0.0:
		return
	var veh: Array = lg._vehicules
	var signe_montee: float = signf(lg._x_brin(true))
	for i in range(veh.size()):
		var v: VehiculeRemontee = veh[i][0]
		if v == null or not v.visible:
			continue
		var p: Vector3 = v.position
		var proche: bool = not lg.vue_active or Vector2(p.x - lg.point_vue.x, p.z - lg.point_vue.z).length_squared() < 3600.0
		if not proche and v.meca_perche == null:
			continue
		var s: float = float(veh[i][1])
		placer(lg, v, i, String(lg.zone(s)[0]), s, p, lg._cote(p) == signe_montee, false, proche)


## TKD sans skieur, en travers : menée par les guides, poussée dehors par la centrifuge dans les demi-tours, retenue
## par les guides en U de la gare motrice (VehiculeRemontee.balancer_perche).
static func _balancer_tkd(lg: LigneRemontee, v: VehiculeRemontee, z0: String, s: float, dt: float) -> void:
	var a_lat: float = LigneRemontee.VirageTkd.a_travers(lg, s, -v.position.z, lg._cote(v.position) == signf(lg._x_brin(true))) if z0 == "ligne" else 0.0
	if z0 != "ligne":
		# courbure du chemin en plan (demi-tour : 1/R ; parties droites de la gare : 0)
		var t0: Vector3 = lg._point_cable(s - 0.5)[1]
		var t1: Vector3 = lg._point_cable(s + 0.5)[1]
		t0.y = 0.0
		t1.y = 0.0
		var kappa: float = t0.normalized().angle_to(t1.normalized()) if t0.length() > 1e-4 and t1.length() > 1e-4 else 0.0
		var vv: float = lg.vitesse_en(s) * lg.regime()
		a_lat = vv * vv * kappa
	var plafond: float = 1.2
	if z0 == "gare_aval":
		plafond = TeleskiGare.plafond_guide_bas(float(lg.zone(s)[1]) - lg.longueur_zone(true) + lg.l_gare + PI * LigneRemontee.R_POULIE_TKD)
	v.balancer_perche(dt, v.ecart_perche(), a_lat, plafond)


## Repère horizontal du véhicule (cap seul, X vers l'extérieur de la boucle, miroir compris) : le noyau natif incline
## tout le véhicule (boîtier compris) au freinage ; la perche, elle, pend selon la verticale vraie.
static func cadre(bv: Basis) -> Basis:
	var z: Vector3 = Vector3(bv.z.x, 0.0, bv.z.z)
	if z.length_squared() < 1e-8:
		return Basis.IDENTITY
	z = z.normalized()
	var x: Vector3 = Vector3.UP.cross(z)
	if x.dot(bv.x) < 0.0:
		x = -x
	return Basis(x, Vector3.UP, z)


## Repère du bras (repère du véhicule) pour une pose `b` exprimée dans le repère horizontal.
static func _vers_vehicule(v: VehiculeRemontee, b: Basis) -> Basis:
	var bv: Basis = v.global_transform.basis.orthonormalized()
	return (bv.inverse() * cadre(bv)) * b


## Accélération de l'articulation, lissée dans le repère du véhicule (lissée dans celui du monde, elle retardait sur la
## rotation du véhicule dans un demi-tour : une part de la centripète passait dans le sens du câble). reset : pas
## d'historique valable.
func _mesurer(p: Vector3, b: Basis, dt: float, reset: bool) -> void:
	if reset or not _p.is_finite() or p.distance_to(_p) > 3.0:
		_p = p
		_vit = Vector3.INF
		_acc = Vector3.ZERO
		return
	var vit: Vector3 = (p - _p) / dt
	_p = p
	if _vit.is_finite():
		var a: Vector3 = b.inverse() * ((vit - _vit) / dt).limit_length(A_MAX)
		_acc += (a - _acc) * minf(1.0, dt / TAU_ACC)
	_vit = vit


## Perche tenue : relève longueur et angles posés par tendre_perche (et leurs vitesses).
func _suivre(v: VehiculeRemontee, dt: float) -> void:
	var lv: float = _longueur(v)
	var bv: Basis = v.global_transform.basis.orthonormalized()
	var d: Vector3 = (cadre(bv).inverse() * (bv * (v._bras.basis * Vector3.DOWN))).normalized()
	var th: float = atan2(-d.z, -d.y)
	var ph: float = asin(clampf(d.x, -1.0, 1.0))      # (d = (sin φ, −cos φ·cos θ, −cos φ·sin θ))
	if tenue and l >= 0.0:
		dl = (lv - l) / dt
		dtheta = clampf((th - theta) / dt, -4.0, 4.0)
		dphi = clampf((ph - phi) / dt, -4.0, 4.0)
	else:
		dl = 0.0
		dtheta = 0.0
		dphi = 0.0
	l = lv
	theta = th
	phi = ph
	tenue = true


## Lâchée : le pendule part de l'angle de la perche tirée, la longueur de la sienne (VehiculeRemontee.longueur_perche
## ne l'a pas repliée, voir anime()).
func _lacher(v: VehiculeRemontee) -> void:
	tenue = false
	lachee = true
	dl = minf(dl, 0.0)
	if v.famille == "perche_debrayable":
		# (en travers : repris par balancer_perche, relativement à l'écart des guides)
		v._phi_perche = phi + v.ecart_perche()
		v._dphi_perche = dphi
		phi = 0.0
		dphi = 0.0


func _longueur(v: VehiculeRemontee) -> float:
	if v.famille == "perche_debrayable":
		return v.longueur_tkd
	return -v._perche_tige.position.y if v._corde != null else VehiculeRemontee.TKE_REPOS


## Au magasin des TKD : la perche débrayée se redresse contre ses voisines et le guide du bas, sans rebond, puis ne bouge
## plus. Avant (25/12/2026), elle gardait pour toujours l'angle qu'elle avait en se débrayant.
const TAU_RANGER: float = 0.35          # s (ESTIMÉ)


func _ranger(v: VehiculeRemontee, dt: float) -> void:
	tenue = false
	lachee = false
	_p = Vector3.INF
	if theta == 0.0 and v._phi_perche == 0.0 and l < 0.0:
		return
	var f: float = exp(-dt / TAU_RANGER)
	theta *= f
	v._phi_perche *= f
	v._dphi_perche = 0.0
	dtheta = 0.0
	dphi = 0.0
	phi = 0.0
	dl = 0.0
	if absf(theta) + absf(v._phi_perche) < 0.002:
		theta = 0.0
		v._phi_perche = 0.0
		l = -1.0
		v._poser_repos()
	else:
		v._bras.basis = _vers_vehicule(v, Basis(Vector3.RIGHT, theta) * Basis(Vector3.BACK, v._phi_perche))
	v.poser_attache_tkd()


## Au repos d'un coup (au loin) — la pose d'avant ce chantier.
func repos(v: VehiculeRemontee, au_rail: bool) -> void:
	tenue = false
	_p = Vector3.INF
	if theta == 0.0 and phi == 0.0 and dl == 0.0 and l < 0.0:
		return
	theta = 0.0
	dtheta = 0.0
	phi = 0.0
	dphi = 0.0
	dl = 0.0
	if l >= 0.0 and not au_rail:
		l = -1.0
		v._poser_repos()
	l = -1.0


func _pas(v: VehiculeRemontee, dt: float, tkd: bool) -> void:
	var l0: float = VehiculeRemontee.TKD_REPOS if tkd else VehiculeRemontee.TKE_REPOS
	if l < 0.0:
		l = _longueur(v)
	# rappel : ressort, amortisseur, vitesse bornée, butée au repos
	var w: float = W_TELESCOPE if tkd else W_ENROULEUR
	var ze: float = ZETA_TELESCOPE if tkd else ZETA_ENROULEUR
	var vmax: float = V_TELESCOPE if tkd else V_ENROULEUR
	if l > l0 + 1e-4 or dl > 0.0:
		dl += (-w * w * (l - l0) - 2.0 * ze * w * dl) * dt
		dl = clampf(dl, -vmax, vmax)
		l += dl * dt
	if l <= l0:
		l = l0
		dl = 0.0
	# pendule(s)
	var ve: Vector3 = cadre(v.global_transform.basis).inverse() * LigneRemontee.vent_monde(Time.get_ticks_msec() / 1000.0)
	var a_loc: Vector3 = _acc - ve * ve.length() * K_VENT
	var ge: float = maxf(G + a_loc.y, 2.0)
	var lp: float = VehiculeRemontee.PERCHE_L if tkd else l + L_PERCHE_TKE
	var w2: float = 3.0 * G / (2.0 * maxf(lp, 0.5))
	var w0: float = sqrt(w2)
	var zl: float = ZETA_TKD_LONG if tkd else ZETA_TKE
	var k: int = clampi(int(ceil(dt / 0.01)), 1, 8)
	var h: float = dt / k
	for _j in range(k):
		dtheta += (-(w2 / G) * (ge * sin(theta) - a_loc.z * cos(theta)) - 2.0 * zl * w0 * dtheta) * h
		theta = clampf(theta + dtheta * h, -ANGLE_MAX, ANGLE_MAX)
		if not tkd:
			dphi += (-(w2 / G) * (ge * sin(phi) + a_loc.x * cos(phi)) - 2.0 * zl * w0 * dphi) * h
			phi = clampf(phi + dphi * h, -ANGLE_MAX, ANGLE_MAX)
	if tkd:
		v._telescoper(l)
		v._bras.basis = _vers_vehicule(v, Basis(Vector3.RIGHT, theta) * v._bras.basis)
		v.serrage_tkd = move_toward(v.serrage_tkd, 0.2, 3.0 * dt)
		v.poser_attache_tkd()
	else:
		v.deroule_longueur(l)
		v._perche_tige.rotation.x *= exp(-6.0 * dt)      # (lâchée : elle revient dans l'axe de la corde)
		v._bras.basis = _vers_vehicule(v, Basis(Vector3.RIGHT, theta) * Basis(Vector3.BACK, phi))
