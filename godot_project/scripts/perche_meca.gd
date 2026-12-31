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
##    motrice, vent de travers) ; seul θ s'y ajoute.
##    Air : traînée quadratique de la perche dans l'air RELATIF (vent − marche du câble − balancement, prise aux deux
##    tiers de la longueur), donc penchée par le vent et amortie par lui ; en gare, abritée.
##    Au-delà de 60 m de la vue (retour d'essai du 27/12/2026, « les perches des tkd sautent dans tous les sens en
##    ligne ») : même perche, sans l'inertie dans le plan du câble — θ (et φ de l'enrouleur) rejoint l'inclinaison
##    d'équilibre sous le vent en TAU_LOIN, le rappel de la corde ou de la canne est le même. Avant, elle était remise
##    d'aplomb et repliée D'UN COUP en passant les 60 m.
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
# vent sur la perche vide : 0,5·ρ·Cx·S/m, Cx·S ≈ 0,11 m², m ≈ 15 kg (ESTIMÉ), pour ρ = RHO_K_VENT ; l'air du moment :
# Meteo.rho à l'altitude de la perche (27/12/2026 ; avant : 1,2 kg/m³ partout, et le vent à l'altitude de la vue)
const K_VENT: float = 0.0044
const RHO_K_VENT: float = 1.2
const TAU_LOIN: float = 0.5             # s : retour à l'équilibre au loin (1/ω du pendule)
const R_AIR: float = 0.667              # part de la longueur où la traînée du balancement est prise (tige : 2/3)
const L_PERCHE_TKE: float = VehiculeRemontee.TKE_PERCHE        # de l'attache de la corde au bout (rondelle, archet)

## Temps (s) du vent, imposé par un banc qui n'avance pas au temps réel ; < 0 : celui de l'horloge, comme tout le jeu.
static var temps_banc: float = -1.0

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


## Animée il y a peu (au loin, une image sur 4, et la ligne une sur pas_lod) : le lâcher passe par le rappel au lieu de replier la perche d'un coup.
func anime() -> bool:
	return Engine.get_process_frames() - image <= 20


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
		if tkd:
			v.rouler_attache(dt, false)
		m._ranger(v, dt)
		return
	if tkd:
		v.rouler_attache(dt, proche and z0 == "ligne")
	# (dt : temps avancé par la ligne depuis sa dernière mise à jour ; elle ne passe ici qu'une image sur pas_lod)
	var n: int = Engine.get_process_frames() - m.image
	m.image = Engine.get_process_frames()
	if proche:
		m._mesurer(v.global_position, cadre(v.global_transform.basis), dt, n > lg.pas_lod + 1)
	else:
		m._p = Vector3.INF
		m._acc = Vector3.ZERO
	if tenue_i:
		m._suivre(v, dt)
		return
	if m.tenue:
		m._lacher(v)
	if z0 != "ligne":
		m.lachee = false
	var en_ligne: bool = z0 == "ligne"
	# (gare amont aussi : au demi-tour, le bout d'une perche encore longue sautait de 0,8 m avec le véhicule)
	m._tourner(v, z0 != "gare_aval", tkd)
	var air: Vector3 = m._air(v, lg) if en_ligne else Vector3.INF
	if tkd:
		_balancer_tkd(lg, v, z0, s, dt, air)
	m._pas(v, dt, tkd, proche, air)


## Virage de la ligne : le véhicule tourne avec le câble (8 à 14° en un dixième de seconde sur la poulie), le plan de
## balancement de la perche, non : son inclinaison garde sa direction dans le monde.
var _cx: Vector3 = Vector3.INF
var _cz: Vector3 = Vector3.INF


func _tourner(v: VehiculeRemontee, en_ligne: bool, tkd: bool) -> void:
	var c: Basis = cadre(v.global_transform.basis)
	if en_ligne and _cx.is_finite() and c.z.dot(_cz) < 0.9999999 and c.z.dot(_cz) > 0.8:
		# (bout à (sin φ, −sin θ) dans le plan horizontal, petits angles)
		var p: Vector3 = _cx * (v._phi_perche if tkd else phi) - _cz * theta
		var w: Vector3 = _cx * (v._dphi_perche if tkd else dphi) - _cz * dtheta
		theta = -p.dot(c.z)
		dtheta = -w.dot(c.z)
		if tkd:
			v._phi_perche = p.dot(c.x)
			v._dphi_perche = w.dot(c.x)
		else:
			phi = p.dot(c.x)
			dphi = w.dot(c.x)
	_cx = c.x
	_cz = c.z


## Air relatif à la perche (repère horizontal du véhicule) : vent moins marche du câble. INF : à l'abri.
func _air(v: VehiculeRemontee, lg: LigneRemontee) -> Vector3:
	var w: Vector3 = LigneRemontee.vent_monde(temps_banc if temps_banc >= 0.0 else Meteo.horloge(), v.global_position.y)
	# (le véhicule avance vers −Z)
	return cadre(v.global_transform.basis).inverse() * w + Vector3(0.0, 0.0, lg.vitesse * lg.regime())


## Lignes menées par le noyau natif (téléskis à enrouleur et archets : il pose les véhicules, _placer n'y passe plus
## qu'en gare de tronçons jumelés) : mêmes perches, sur les véhicules visibles ; dynamique entière à moins de 60 m du
## point de vue, allégée jusqu'à 250 m ; au-delà, une image sur quatre et seulement si elle a encore à bouger.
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
		var d2: float = Vector2(p.x - lg.point_vue.x, p.z - lg.point_vue.z).length_squared() if lg.vue_active else 0.0
		var proche: bool = d2 < 3600.0
		var dt0: float = lg._dt
		if d2 > 62500.0:
			if v.meca_perche == null or v.meca_perche.au_calme() or (i + Engine.get_process_frames()) % 4 != 0:
				continue
			lg._dt = 4.0 * dt0
		var s: float = float(veh[i][1])
		var z0: String = String(lg.zone(s)[0])
		if z0 == "ligne":
			var y: float = lg.y_trace_tk(-p.z, lg._cote(p) == signe_montee)
			if not is_nan(y):
				p.y = y
				v.position.y = y
		placer(lg, v, i, z0, s, p, lg._cote(p) == signe_montee, false, proche)
		lg._dt = dt0


## TKD sans skieur, en travers : secouée par les guides de pylône, penchée par le vent, poussée dehors par la centrifuge dans les demi-tours, retenue
## par les guides en U de la gare motrice (VehiculeRemontee.balancer_perche).
static func _balancer_tkd(lg: LigneRemontee, v: VehiculeRemontee, z0: String, s: float, dt: float, air: Vector3) -> void:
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
	v.balancer_perche(dt, v.butee_guide(), a_lat, plafond, air)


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
	# (cap relevé aussi pendant la tenue : au lâcher, _tourner repartait du cap de la prise, à l'autre bout de la ligne)
	var c: Basis = cadre(bv)
	_cx = c.x
	_cz = c.z


## Lâchée : le pendule part de l'angle de la perche tirée, la longueur de la sienne (VehiculeRemontee.longueur_perche
## ne l'a pas repliée, voir anime()).
func _lacher(v: VehiculeRemontee) -> void:
	tenue = false
	lachee = true
	dl = minf(dl, 0.0)
	if v.famille == "perche_debrayable":
		# (en travers : repris par balancer_perche)
		v._phi_perche = phi
		v._dphi_perche = dphi
		v._x_art = NAN
		v._vx_art = 0.0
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


## Rien à animer au loin : ni corde ni canne à rentrer, ni skieur à lâcher.
func au_calme() -> bool:
	return not tenue and dl == 0.0


func _pas(v: VehiculeRemontee, dt: float, tkd: bool, proche: bool, air: Vector3) -> void:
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
	var alt: float = v.global_position.y
	var kv: float = K_VENT * Meteo.rho(alt) / RHO_K_VENT if air.is_finite() else 0.0
	var vent: Vector3 = air if air.is_finite() else Vector3.ZERO
	var lp: float = VehiculeRemontee.PERCHE_L if tkd else l + L_PERCHE_TKE
	if proche:
		var ge: float = maxf(G + _acc.y, 2.0)
		var w2: float = 3.0 * G / (2.0 * maxf(lp, 0.5))
		var w0: float = sqrt(w2)
		var zl: float = ZETA_TKD_LONG if tkd else ZETA_TKE
		var k: int = clampi(int(ceil(dt / 0.01)), 1, 32)
		var h: float = dt / k
		var r: float = R_AIR * lp
		for _j in range(k):
			# (bout à (sin φ, −cos, −sin θ)·lp : sa vitesse s'ôte de l'air)
			var u: Vector3 = Vector3(vent.x - r * cos(phi) * dphi, 0.0, vent.z + r * cos(theta) * dtheta)
			var f: Vector3 = _acc - u * (u.length() * kv)
			dtheta += (-(w2 / G) * (ge * sin(theta) - f.z * cos(theta)) - 2.0 * zl * w0 * dtheta) * h
			theta = clampf(theta + dtheta * h, -ANGLE_MAX, ANGLE_MAX)
			if not tkd:
				dphi += (-(w2 / G) * (ge * sin(phi) + f.x * cos(phi)) - 2.0 * zl * w0 * dphi) * h
				phi = clampf(phi + dphi * h, -ANGLE_MAX, ANGLE_MAX)
	else:
		var f2: Vector3 = vent * (vent.length() * kv)
		# (amortissement critique, pas implicite : stable à tout pas)
		var wl: float = 1.0 / TAU_LOIN
		var den: float = 1.0 + 2.0 * wl * dt + wl * wl * dt * dt
		dtheta = (dtheta + wl * wl * (atan(-f2.z / G) - theta) * dt) / den
		theta += dtheta * dt
		if not tkd:
			dphi = (dphi + wl * wl * (atan(f2.x / G) - phi) * dt) / den
			phi += dphi * dt
	if tkd:
		v._telescoper(l)
		v._bras.basis = _vers_vehicule(v, Basis(Vector3.RIGHT, theta) * v._bras.basis)
		v.serrage_tkd = move_toward(v.serrage_tkd, 0.2, 3.0 * dt)
		v.poser_attache_tkd()
	else:
		v.deroule_longueur(l)
		v._perche_tige.rotation.x *= exp(-6.0 * dt)      # (lâchée : elle revient dans l'axe de la corde)
		v._bras.basis = _vers_vehicule(v, Basis(Vector3.RIGHT, theta) * Basis(Vector3.BACK, phi))


## Perche remontrée après avoir été cachée (700 m) : repart au repos. Sans oublier la place de l'articulation d'avant, le
## trajet fait pendant ce temps comptait pour une secousse d'une image (66° au passage d'un pylône).
static func oublier(v: VehiculeRemontee) -> void:
	v.meca_perche = null
	v._phi_perche = 0.0
	v._dphi_perche = 0.0
	v._x_art = NAN
	v._vx_art = 0.0
	v.longueur_perche(0.0)


## Direction horizontale de la pince vers le skieur tiré (monde). Ligne droite : l'arrière du véhicule. Montée déviée
## (pylônes de virage) : le skieur suit la trace, il est encore dans l'ancienne direction quand la pince a tourné sur la
## poulie (27/12/2026 ; avant, il pivotait avec elle, 0,5 m de côté en deux images).
static func arriere_tire(lg: LigneRemontee, v: VehiculeRemontee) -> Vector3:
	if lg._np != null:
		return lg._np.arriere(v, v.traction.x if v.traction != null else 0.0)
	var a: Vector3 = v.global_transform.basis.z
	if not lg.pylones.is_empty() and (lg.pylones[0] as Dictionary).has("x"):
		var d: float = -v.position.z
		var x: float = maxf(v.traction.x if v.traction != null else 0.0, 0.5) + TractionTeleski.RETRAIT
		a = lg.global_transform.basis * Vector3(lg.decalage_montee(maxf(d - x, 0.0)) - lg.decalage_montee(d), 0.0, x)
	a.y = 0.0
	return a.normalized()


## Skieur(s) tiré(s) par la perche `v` à l'abscisse s : état avancé une fois par image (skieurs dessinés, joueur). `u` :
## course depuis la prise. Vue pour la première fois en pleine ligne : équilibre établi.
static func suivre_traction(lg: LigneRemontee, v: VehiculeRemontee, s: float, relief: ReliefBuilder, n: int, u: float) -> TractionTeleski:
	var tkd: bool = lg.famille == "perche_debrayable"
	var tr: TractionTeleski = v.traction
	if tr == null:
		tr = TractionTeleski.new()
		v.traction = tr
	var img: int = Engine.get_process_frames()
	if tr.image == img:
		return tr
	if img - tr.image > 80:              # (32 images × pas_lod entre deux poses au loin)
		tr.pret = false
	tr.image = img
	tr.oeil = Vector2(sin(v._pente_tkd), cos(v._pente_tkd)) * -PercheDessin.TKD_LEVIER_BOUT.y if tkd else Vector2.ZERO
	var arriere: Vector3 = arriere_tire(lg, v)
	var tg: Vector3 = (lg._point_cable(s)[1] as Vector3).normalized()
	var vr: float = lg.vitesse_en(s) * lg.regime()
	var vh: float = vr * Vector2(tg.x, tg.z).length()
	var pc: Vector3 = v.global_position
	var ha: float = TractionTeleski.HAUTEUR + 0.02
	if not tr.pret:
		var y0: float = lg._sol_skieur(pc, relief)
		var pe: float = clampf((y0 - lg._sol_skieur(pc + arriere * 3.0, relief)) / 3.0, -0.6, 1.2)
		if u < 6.0:
			tr.partir(lg.ecart_prise(u, RemonteesDomaine.RECUL_PERCHE))
			tr.vs = vh * clampf(u / (2.0 * RemonteesDomaine.RECUL_PERCHE), 0.0, 1.0)
		else:
			tr.etablir(pc.y - y0 - ha, pe, vh, tkd, n)
	var p: Vector3 = pc + arriere * tr.x
	var pente: float = clampf((lg._sol_skieur(p - arriere * 0.8, relief) - lg._sol_skieur(p + arriere * 0.8, relief)) / 1.6, -0.6, 1.2)
	tr.pas(lg._dt_ligne, vh, vr * tg.y, pc.y - lg._sol_skieur(p, relief) - ha, pente, tkd, n)
	return tr


## Perche d'un skieur trop loin pour être dessiné : elle reste tendue vers sa place, à l'équilibre de sa traction, refaite
## une image sur 4 (sur 8 au-delà de 160 m, sur 32 au-delà de 250 m). Avant (27/12/2026), chaque perche chargée se
## repliait d'un coup en passant la portée des skieurs (110 m), et se dépliait d'un coup de l'autre côté : 46° et 1,8 m,
## 3,9 m au bout.
static func tendre_au_loin(lg: LigneRemontee, v: VehiculeRemontee, i: int, s: float, relief: ReliefBuilder, tbar: bool, d_cam: float) -> bool:
	if (not lg._au_magasin.is_empty() and float(lg._au_magasin[i]) >= 0.0) or String(lg.zone(s)[0]) != "ligne":
		return false
	var deja: bool = lg._tires_tendues.has(i)
	var u: float = lg.course_prise(s)
	# (à la prise, la perche se tend sur quelques mètres : une image sur 2)
	var periode: int = 2 if u < 12.0 else (4 if d_cam < 160.0 else (8 if d_cam < 250.0 else 32)) * (2 if OS.has_feature("web") else 1)
	if v.ecart_tkd != 0.0:
		periode = 1 if d_cam < 250.0 else 4          # (guides de pylône : l'articulation s'écarte en 0,2 s)
	# (virage : refaite dès que le véhicule a tourné d'un demi-degré, elle ne pivote pas avec lui, ou la direction du
	# skieur, qui tourne après lui sur quelques mètres)
	var arriere: Vector3 = arriere_tire(lg, v)
	var z_v: Vector3 = v.transform.basis.z + arriere
	if deja and z_v.distance_squared_to(v.z_tendue) < 1e-4 and (i + Engine.get_process_frames() / maxi(lg.pas_lod, 1)) % periode != 0:
		return true
	v.z_tendue = z_v
	var tg: Vector3 = (lg._point_cable(s)[1] as Vector3).normalized()
	if tg.z >= -0.1 or lg.passagers(i, true) <= 0:
		return false
	var tkd: bool = lg.famille == "perche_debrayable"
	var tr: TractionTeleski = v.traction
	if tr == null:
		tr = TractionTeleski.new()
		v.traction = tr
	var pc: Vector3 = v.global_position
	tr.oeil = Vector2(sin(v._pente_tkd), cos(v._pente_tkd)) * -PercheDessin.TKD_LEVIER_BOUT.y if tkd else Vector2.ZERO
	var ha: float = TractionTeleski.HAUTEUR + 0.02
	var y0: float = lg._sol_skieur(pc, relief)
	var x0: float = tr.x
	var pret0: bool = tr.pret and deja
	tr.etablir(pc.y - y0 - ha, clampf((y0 - lg._sol_skieur(pc + arriere * 3.0, relief)) / 3.0, -0.6, 1.2),
		lg.vitesse_en(s) * lg.regime() * Vector2(tg.x, tg.z).length(), tkd, lg.passagers(i, true) if tbar else 1)
	tr.x = minf(tr.x, lg.ecart_prise(u, RemonteesDomaine.RECUL_PERCHE)) if u < 6.0 else tr.x      # (prise en cours)
	if pret0:
		tr.x = lerpf(x0, tr.x, 1.0 - exp(-lg._dt_ligne * periode / 1.0))
	tr.image = Engine.get_process_frames()
	var pos: Vector3 = pc + arriere * tr.x
	pos.y = lg._sol_skieur(pos, relief) + 0.02
	var pris: float = smoothstep(0.0, LigneRemontee.PRISE_TIRE * RemonteesDomaine.RECUL_PERCHE, u)
	if not deja:
		v.bout_prise = v.bout_perche()
	v.tendre_perche(v.bout_prise.lerp(v.to_local(pos + arriere * TractionTeleski.RETRAIT + Vector3.UP * TractionTeleski.HAUTEUR), pris), pris)
	return true


## La boucle, avec un point de plus 2 cm avant et après chaque sommet (sur le segment) : même tracé. [points, cumul]
## Le module natif accroche au véhicule le sommet de câble le plus proche, à moins d'un demi-pas, comme le nuanceur le fait
## pour les charges ponctuelles ; un téléski n'en a pas : la pince y sautait de 14 à 25 cm en entrant en gare aval. Ces
## points réduisent le demi-pas à rien.
static func boucle_doublee(lg: LigneRemontee) -> Array:
	var b := PackedVector3Array()
	var c := PackedFloat32Array()
	var n: int = lg._boucle.size()
	for k in range(n):
		var q: Vector3 = lg._boucle[k]
		b.append(q)
		c.append(lg._cumul[k])
		var fin: float = lg._cumul[k + 1] if k + 1 < lg._cumul.size() else lg.longueur_boucle
		var l: float = fin - lg._cumul[k]
		if l > 0.05:
			var suiv: Vector3 = lg._boucle[(k + 1) % n]
			for e in [0.02, l - 0.02]:
				b.append(q.lerp(suiv, e / l))
				c.append(lg._cumul[k] + e)
	return [b, c]
