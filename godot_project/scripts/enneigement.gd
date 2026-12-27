class_name Enneigement
extends Node3D
## Enneigement de culture (22/12/2026, d'après des photos d'un utilisateur, référence seulement) : canons à neige
## déplaçables (ventilateurs sur châssis à béquilles) et perches fixes, en bord des pistes basses ; jet, rotation et
## bruit seulement quand la température humide le permet, la nuit (pistes fermées) ou par grand froid.
##
## Placement (règle générale, aucun réseau réel) : pistes vertes, bleues, rouges et noires de plus de 500 m, sur leur
## partie basse (moins de ALT_EQUIPEE au-dessus du point le plus bas des pistes du bloc : retours station, ESTIMÉ) ; une
## piste sur deux reçoit des canons, l'autre des perches ; au bord le plus loin des remontées, hors d'une autre piste,
## à plus de R_LIGNE d'une ligne et de R_GARE d'une gare ; au plus MAX_CANONS et MAX_PERCHES.
##
## Physique (sources ; le reste ESTIMÉ) :
##  - température humide : formule de Stull (2011), J. Appl. Meteor. Climatol. 50, 2267, d'après la température à
##    l'altitude de l'appareil (Meteo.temperature_a) et l'humidité relative du moment (Meteo.cond.hr) ;
##  - jet du ventilateur : jet rond turbulent, vitesse axiale u = U0·B·D/s au-delà du cône potentiel (B = 5,8, taux
##    d'épanouissement 0,094 : Pope, Turbulent Flows, 2000, ch. 5), les gouttes suivent l'air et tombent à leur vitesse
##    limite (0,5 mm : 2,0 m/s, Gunn et Kinzer 1949), plus le vent (Meteo.vent_monde) ; portée calculée, pas imposée ;
##  - perche : gouttes lancées puis freinées en τ = v_lim/g, ensuite portées par le vent en tombant de la tête ;
##  - hélice : moteur asynchrone 4 pôles à 50 Hz (≈ 1 450 tr/min), couple résistant en ω², inertie : démarrage et
##    ralentissement libre en découlent ; orientation : motoréducteur à vitesse et accélération bornées, va-et-vient
##    sur un secteur.

const ALT_EQUIPEE: float = 700.0          # m au-dessus de la piste la plus basse du bloc (ESTIMÉ)
const MAX_CANONS: int = 36
const MAX_PERCHES: int = 60
const PAS_CANON: float = 120.0            # m entre deux canons d'une piste (ESTIMÉ : un regard sur deux équipé)
const PAS_PERCHE: float = 55.0            # m entre deux perches (ESTIMÉ)
const R_LIGNE: float = 45.0               # m d'une ligne de remontée (ESTIMÉ)
const R_GARE: float = 90.0                # m d'une gare (ESTIMÉ)
const ECART_MIN: float = 25.0             # m entre deux appareils, toutes pistes confondues
const LONG_MIN: float = 500.0
const RECUL_CANON: float = 4.5            # m du bord de piste au centre du châssis (ESTIMÉ, photos)
const RECUL_PERCHE: float = 1.5

# --- seuils de production (température humide, °C) ---
const SEUIL_CANON: float = -2.5           # ventilateur : démarrage (ESTIMÉ, ordre de grandeur des fabricants)
const SEUIL_PERCHE: float = -3.5          # perche : il lui faut plus froid (ESTIMÉ)
const HYSTERESIS: float = 0.5             # arrêt à seuil + 0,5 °C (ESTIMÉ)
const SEUIL_JOUR: float = -8.0            # de jour, pistes ouvertes : seulement par grand froid (ESTIMÉ)

# --- canon : géométrie (ESTIMÉE sur les photos, fût d'environ 1,1 m de diamètre) et jet ---
const H_PIVOT: float = 1.45               # m, couronne d'orientation au-dessus du sol
const H_AXE: float = 0.62                 # m, axe du fût au-dessus de la couronne
const ELEV: float = deg_to_rad(15.0)      # inclinaison du fût (ESTIMÉ)
const Z_AVANT: float = -1.05              # bout avant du fût (buses), repère du fût
const Z_HELICE: float = 0.55
const D_BUSE: float = 0.9                 # m, diamètre de sortie (ESTIMÉ)
const U0: float = 32.0                    # m/s, air chargé d'eau en sortie (ESTIMÉ : 40 m/s d'air, 8 kg/s d'eau pour 33)
const B_JET: float = 5.8                  # Pope 2000
const S_JET: float = 0.094                # Pope 2000
const V_LIM: float = 2.0                  # m/s, goutte de 0,5 mm (Gunn et Kinzer 1949)
const SECTEUR: float = deg_to_rad(35.0)   # demi-secteur d'oscillation (ESTIMÉ)
const W_ORIENT: float = deg_to_rad(1.5)   # rad/s, motoréducteur (ESTIMÉ)
const A_ORIENT: float = deg_to_rad(0.5)   # rad/s² (ESTIMÉ)
const W_HELICE: float = 1450.0 * TAU / 60.0
const J_HELICE: float = 4.0               # kg·m² (ESTIMÉ)
const P_MOTEUR: float = 18500.0           # W (ESTIMÉ)
const T_DEMARRAGE: float = 1.3            # couple de démarrage / nominal, démarreur progressif (ESTIMÉ)
const T_VANNE: float = 5.0                # s, ouverture de l'eau (ESTIMÉ)

# --- perche ---
const L_MAT: float = 9.0                  # m (ESTIMÉ sur les photos : mât ≈ 5 housses de 1,8 m)
const INCL_PERCHE: float = deg_to_rad(22.0)  # vers la piste (ESTIMÉ, 8 à 30° sur les photos)
const V_PERCHE: float = 20.0              # m/s, sortie des buses (ESTIMÉ)

## Panache visible : il s'éclaircit en s'élargissant ; au-delà, plus dessiné (ESTIMÉ, photos et vidéos de canons en marche)
const L_VISIBLE_CANON: float = 65.0
const L_VISIBLE_PERCHE: float = 40.0
const PENTE_MAX: float = 0.5              # m d'écart de sol sous les appuis (béquilles réglables, ESTIMÉ)
const PORTEE: float = 350.0               # m, appareils détaillés
const PORTEE_LEGER: float = 220.0
const PORTEE_HELICE: float = 120.0
const PORTEE_JET: float = 1500.0
const PORTEE_JET_LEGER: float = 800.0
const R_ANIM: float = 500.0
const CASE: float = 400.0

var dom: Node = null
var leger: bool = false
var sans_visuel: bool = false              # (--sans-enneigement : placements seuls, pour les bancs de coût)
## Un appareil : {genre "canon"|"perche", xf (repère au sol, −Z vers le jet), y, lacet, w, sens, w_helice, a_helice, eau,
## marche, tw, jet [k, fin], mm {partie: [MultiMesh, indice]}}
var appareils: Array = []
var n_canons: int = 0
var n_perches: int = 0
var _mm: Dictionary = {}                   # Vector2i case → {partie: MultiMesh}
var _t_regime: float = 0.0
var _horloge: float = 0.0
var _positions: PackedVector3Array = PackedVector3Array()   # origines des appareils (distance à la caméra, chaque image)
var _corps: StaticBody3D = null
var _formes: Array = []
var _son_canon: AudioStreamPlayer3D = null
var _son_perche: AudioStreamPlayer3D = null
var _mat: StandardMaterial3D = null
var _mat_jet: ShaderMaterial = null
var _mat_jet_perche: ShaderMaterial = null
var _maillages: Dictionary = {}


# ============================================================ physique (statique : bancs) ===========================

## Température humide (°C) : Stull 2011, valable de 5 à 99 % et de −20 à 50 °C (bornée).
static func temperature_humide(t: float, hr: float) -> float:
	var h: float = clampf(hr, 5.0, 99.0)
	var tt: float = clampf(t, -20.0, 50.0)
	return tt * atan(0.151977 * sqrt(h + 8.313659)) + atan(tt + h) - atan(h - 1.676331) \
		+ 0.00391838 * pow(h, 1.5) * atan(0.023101 * h) - 4.686035


## Produit-on ? Pistes fermées (heure des dameuses) ou grand froid ; hystérésis à l'arrêt.
static func produit(tw: float, heure: float, seuil: float, en_marche: bool) -> bool:
	if not (CycleJour.heure_damage(heure) or tw <= SEUIL_JOUR):
		return false
	return tw <= (seuil + HYSTERESIS if en_marche else seuil)


## Abscisse le long de l'axe du jet au temps t (jet rond : vitesse constante dans le cône potentiel, puis en 1/s).
static func _s_jet(t: float, u0: float) -> float:
	var sc: float = B_JET * D_BUSE
	var tc: float = sc / u0
	return u0 * t if t < tc else sqrt(sc * sc + 2.0 * u0 * sc * (t - tc))


static func _v_jet(t: float, u0: float) -> float:
	var sc: float = B_JET * D_BUSE
	return u0 if t < sc / u0 else u0 * sc / _s_jet(t, u0)


## Trajectoire d'une goutte du canon, depuis la buse : axe (unitaire, monde), vent (m/s), h_sol(p) → hauteur du sol sous
## p (monde). Rend [point d'arrivée, vitesse à l'arrivée, durée, s final] ; u0 réduit avec l'hélice qui ralentit.
static func trajectoire_canon(o: Vector3, axe: Vector3, vent: Vector3, u0: float, h_sol: Callable, l_max: float = INF) -> Array:
	var f: Callable = func(t: float) -> Vector3:
		return o + axe * _s_jet(t, u0) + vent * t + Vector3.DOWN * V_LIM * t
	var t1: float = _fin_vol(f, o, h_sol, l_max)
	var v: Vector3 = axe * _v_jet(t1, u0) + vent + Vector3.DOWN * V_LIM
	return [f.call(t1), v, t1, _s_jet(t1, u0)]


## Instant où la goutte touche le sol, ou s'éloigne de l_max de la buse (fin du panache visible) : dichotomie.
static func _fin_vol(f: Callable, o: Vector3, h_sol: Callable, l_max: float) -> float:
	var fini: Callable = func(t: float) -> bool:
		var p: Vector3 = f.call(t)
		return p.y <= float(h_sol.call(p)) or p.distance_to(o) >= l_max
	var t0: float = 0.0
	var t1: float = 1.0
	while t1 < 300.0 and not fini.call(t1):
		t0 = t1
		t1 *= 1.6
	for _i in range(18):
		var tm: float = (t0 + t1) * 0.5
		if fini.call(tm):
			t1 = tm
		else:
			t0 = tm
	return t1


## Perche : goutte lancée à V_PERCHE vers `axe`, freinée en τ = v_lim/g, puis portée par le vent en tombant.
static func trajectoire_perche(o: Vector3, axe: Vector3, vent: Vector3, h_sol: Callable, l_max: float = INF) -> Array:
	var tau: float = V_LIM / 9.81
	var f: Callable = func(t: float) -> Vector3:
		return o + axe * V_PERCHE * tau * (1.0 - exp(-t / tau)) + vent * t + Vector3.DOWN * V_LIM * t
	var t1: float = _fin_vol(f, o, h_sol, l_max)
	var v: Vector3 = axe * V_PERCHE * exp(-t1 / tau) + vent + Vector3.DOWN * V_LIM
	return [f.call(t1), v, t1, (f.call(t1) - o).length()]


## Point de contrôle d'une courbe de Bézier quadratique de o à p2 : sur la tangente de départ (axe), au plus près de la
## tangente d'arrivée (v) ; rend la distance k le long de l'axe.
static func controle(o: Vector3, axe: Vector3, p2: Vector3, v: Vector3) -> float:
	var d: Vector3 = v.normalized()
	var w: Vector3 = o - p2
	var b: float = axe.dot(d)
	var den: float = 1.0 - b * b
	if den < 1e-4:
		return o.distance_to(p2) * 0.5
	var k: float = (b * w.dot(d) - w.dot(axe)) / den
	return clampf(k, 0.5, o.distance_to(p2) * 1.2)


## Hélice : J dω/dt = T_moteur − c ω² − b ω (c au point nominal, b : paliers, 5 % du couple nominal).
static func pas_helice(w: float, moteur: bool, dt: float) -> float:
	var t_nom: float = P_MOTEUR / W_HELICE
	var c: float = t_nom * 0.95 / (W_HELICE * W_HELICE)
	var b: float = t_nom * 0.05 / W_HELICE
	var tm: float = 0.0
	if moteur:
		# moteur asynchrone : couple de démarrage borné, qui tombe à zéro au synchronisme (glissement)
		tm = minf(T_DEMARRAGE * t_nom, t_nom * maxf(W_HELICE * 1.03 - w, 0.0) / (W_HELICE * 0.03))
	return maxf(w + (tm - c * w * w - b * w) / J_HELICE * dt, 0.0)


## Orientation : va-et-vient sur ±SECTEUR, vitesse et accélération bornées ; rend [lacet, vitesse, sens].
static func pas_orientation(a: float, w: float, sens: float, marche: bool, dt: float) -> Array:
	var cible: float = sens * W_ORIENT if marche else 0.0
	# freinage pour s'arrêter au bout du secteur
	if marche and sens * a > 0.0 and absf(a) >= SECTEUR - w * w / (2.0 * A_ORIENT):
		cible = 0.0
		if absf(w) < 1e-3:
			sens = -sens
	w = move_toward(w, cible, A_ORIENT * dt)
	a = clampf(a + w * dt, -SECTEUR, SECTEUR)
	return [a, w, sens]


# ============================================================ placement =============================================

func construire(d: Node, dir: RefCounted) -> void:
	dom = d
	set_process(false)
	leger = OS.has_feature("web") or PerfManager.allege
	sans_visuel = "--sans-enneigement" in OS.get_cmdline_user_args()
	var rel: ReliefBuilder = dom.relief
	var remontees: Array = dir._remontees
	var cand: Array = []               # [altitude basse, piste, axe descendant]
	var alt_bas: float = INF
	for ip in range(PistesDonnees.PISTES.size()):
		var c: int = PistesDonnees.PISTES[ip][1]
		if c < 0 or c > 3 or (dom._axes[ip] as PackedVector2Array).size() < 2:
			continue
		var A: PackedVector2Array = dir._descente(ip)
		var l: float = 0.0
		for i in range(A.size() - 1):
			l += A[i].distance_to(A[i + 1])
		var bas: Vector2 = A[A.size() - 1]
		if not rel.dans_le_bloc(bas.x, bas.y):
			continue
		var y: float = dir._sol(bas)
		alt_bas = minf(alt_bas, y)
		if l >= LONG_MIN:
			cand.append([y, ip, A])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	await dom._tranche()
	var poses: Array = []
	for e in cand:
		if n_canons >= MAX_CANONS and n_perches >= MAX_PERCHES:
			break
		var ip: int = e[1]
		var perche: bool = absi(hash(String(PistesDonnees.PISTES[ip][0]) + str(ip))) % 2 == 1
		if (perche and n_perches >= MAX_PERCHES) or (not perche and n_canons >= MAX_CANONS):
			perche = not perche
		_poser_piste(e[2], perche, alt_bas + ALT_EQUIPEE, remontees, dir, poses)
		await dom._tranche()
		if dom._abandon:
			return
	# régime établi au chargement : les appareils qui doivent tourner tournent depuis le soir
	var hr: float = float(Meteo.cond.get("hr", 70.0))
	for e in appareils:
		e["tw"] = temperature_humide(Meteo.temperature_a(float(e["y"])), hr)
		e["marche"] = produit(float(e["tw"]), HeureJeu.heure(), SEUIL_CANON if e["genre"] == "canon" else SEUIL_PERCHE, false)
		if e["marche"]:
			e["eau"] = 1.0
			e["w_helice"] = W_HELICE if e["genre"] == "canon" else 0.0
	for e in appareils:
		_positions.append((e["xf"] as Transform3D).origin)
	if not sans_visuel:
		_construire_visuels()
	set_process(true)
	print("[Enneigement] %d canons, %d perches (pistes sous %.0f m)%s" % [n_canons, n_perches, alt_bas + ALT_EQUIPEE,
		" — sans visuel" if sans_visuel else ""])


func _poser_piste(A: PackedVector2Array, perche: bool, alt_max: float, remontees: Array, dir: RefCounted, poses: Array) -> void:
	var pas: float = PAS_PERCHE if perche else PAS_CANON
	var recul: float = RECUL_PERCHE if perche else RECUL_CANON
	var cote: float = 0.0                  # côté choisi pour toute la piste (0 : pas encore)
	var u: float = pas * 0.5
	for i in range(A.size() - 1):
		var a: Vector2 = A[i]
		var b: Vector2 = A[i + 1]
		var l: float = a.distance_to(b)
		if l < 1e-3:
			continue
		var t: Vector2 = (b - a) / l
		var nrm: Vector2 = Vector2(-t.y, t.x)
		while u < l:
			var q: Vector2 = a + t * u
			u += pas
			if (perche and n_perches >= MAX_PERCHES) or (not perche and n_canons >= MAX_CANONS):
				return
			if dir._sol(q) > alt_max:
				continue
			var cotes: Array = [cote] if cote != 0.0 else [1.0, -1.0]
			var meilleur: float = 0.0
			var marge_meilleure: float = -INF
			for s in cotes:
				var p: Vector2 = q + nrm * float(s) * (PistesDonnees.LARGEUR * 0.5 + recul)
				var m: float = _marge(p, remontees, poses)
				if m > marge_meilleure:
					marge_meilleure = m
					meilleur = s
			if marge_meilleure < 0.0:
				continue
			var p2: Vector2 = q + nrm * meilleur * (PistesDonnees.LARGEUR * 0.5 + recul)
			if _ecart_appuis(p2, 0.6 if perche else 1.5, dir) > PENTE_MAX:
				continue
			cote = meilleur
			poses.append(p2)
			_ajouter(perche, p2, -nrm * cote, t, dir)
		u -= l


## Écart de hauteur du sol sous les appuis (carré de demi-côté r autour de p) : un bord trop pentu n'est pas équipé.
func _ecart_appuis(p: Vector2, r: float, dir: RefCounted) -> float:
	var lo: float = INF
	var hi: float = -INF
	for c in [Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r), Vector2.ZERO]:
		var y: float = dir._sol(p + c)
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return hi - lo


## Distance à la contrainte la plus proche (négative : interdit) : bloc, autre piste, lignes, gares, autres appareils.
func _marge(p: Vector2, remontees: Array, poses: Array) -> float:
	if not dom.relief.dans_le_bloc(p.x, p.y, 200.0) or not dom.hors_piste(Vector3(p.x, 0.0, p.y)):
		return -1.0
	var m: float = INF
	for rm in remontees:
		var av: Vector2 = rm[2]
		var am: Vector2 = rm[3]
		m = minf(m, Geometry2D.get_closest_point_to_segment(p, av, am).distance_to(p) - R_LIGNE)
		m = minf(m, minf(av.distance_to(p), am.distance_to(p)) - R_GARE)
	for q in poses:
		m = minf(m, (q as Vector2).distance_to(p) - ECART_MIN)
	return m


func _ajouter(perche: bool, p: Vector2, vers_piste: Vector2, t: Vector2, dir: RefCounted) -> void:
	var y: float = dir._sol(p)
	var e: Dictionary = {"genre": "perche" if perche else "canon", "lacet": 0.0, "w": 0.0, "sens": 1.0, "w_helice": 0.0,
		"a_helice": 0.0, "eau": 0.0, "marche": false, "tw": 0.0,
		"jet": [Vector3(0, 0, -1), Vector3(0, 0, -2), 0.0, 2.0], "mm": {}, "branche": true, "attele": false}
	if perche:
		var b: Basis = Basis.looking_at(Vector3(vers_piste.x, 0.0, vers_piste.y), Vector3.UP)
		e["xf"] = Transform3D(b, Vector3(p.x, y, p.y))
		n_perches += 1
	else:
		# jet vers la piste, tourné de 35° vers l'aval ; châssis de niveau (béquilles), posé sur le plus haut de ses pieds
		var d: Vector2 = (vers_piste + t * 0.7).normalized()
		var b: Basis = Basis.looking_at(Vector3(d.x, 0.0, d.y), Vector3.UP)
		var hmax: float = y
		for c in [Vector3(1.1, 0, 1.0), Vector3(-1.1, 0, 1.0), Vector3(1.1, 0, -1.0), Vector3(-1.1, 0, -1.0)]:
			var w: Vector3 = b * c
			hmax = maxf(hmax, dir._sol(Vector2(p.x + w.x, p.y + w.z)))
		e["xf"] = Transform3D(b, Vector3(p.x, hmax, p.y))
		e["ecart_sol"] = hmax - y
		# regard (côté hors piste, un peu en amont) et matelas (côté piste, en amont)
		var r: Vector2 = p - vers_piste * 2.4 - t * 1.2
		var pm: Vector2 = p + vers_piste * 1.9 - t * 1.4
		var vr: Vector3 = Vector3(p.x - r.x, 0.0, p.y - r.y)
		e["xf_regard"] = Transform3D(Basis.looking_at(vr.normalized(), Vector3.UP), Vector3(r.x, dir._sol(r), r.y))
		e["l_tuyau"] = vr.length()
		var face: Vector3 = Vector3(-t.x - vers_piste.x * 0.4, 0.0, -t.y - vers_piste.y * 0.4).normalized()
		e["xf_matelas"] = Transform3D(Basis.looking_at(face, Vector3.UP), Vector3(pm.x, dir._sol(pm), pm.y))
		n_canons += 1
	e["y"] = (e["xf"] as Transform3D).origin.y
	e["i"] = appareils.size()
	appareils.append(e)


# ============================================================ repères des pièces mobiles =============================

func repere_fut(e: Dictionary) -> Transform3D:
	return (e["xf"] as Transform3D) * Transform3D(Basis(Vector3.UP, float(e["lacet"])), Vector3(0, H_PIVOT, 0))


func repere_buse(e: Dictionary) -> Transform3D:
	if e["genre"] == "perche":
		var xf: Transform3D = e["xf"]
		var tete: Vector3 = xf * (Vector3(0, 0.9, 0) + Vector3(0, cos(INCL_PERCHE), -sin(INCL_PERCHE)) * L_MAT)
		return Transform3D(xf.basis, tete)
	return repere_fut(e) * Transform3D(Basis(Vector3.RIGHT, ELEV), Vector3(0, H_AXE, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, Z_AVANT))


func _repere_helice(e: Dictionary) -> Transform3D:
	return repere_fut(e) * Transform3D(Basis(Vector3.RIGHT, ELEV), Vector3(0, H_AXE, 0)) \
		* Transform3D(Basis(Vector3.BACK, float(e["a_helice"])), Vector3(0, 0, Z_HELICE))


## Jet en cours : [k, fin] dans le repère de la buse, d'après la trajectoire calculée (vent du moment).
func calculer_jet(e: Dictionary, vent: Vector3) -> Array:
	var b: Transform3D = repere_buse(e)
	var rel: ReliefBuilder = dom.relief
	var h_sol: Callable = func(p: Vector3) -> float: return rel.hauteur_sol(p.x, p.z)
	var axe: Vector3 = -b.basis.z.normalized()
	var r: Array
	if e["genre"] == "perche":
		axe = (axe + Vector3.UP * 0.25).normalized()        # buses de tête légèrement vers le haut (ESTIMÉ)
		r = trajectoire_perche(b.origin, axe, vent, h_sol, L_VISIBLE_PERCHE)
	else:
		r = trajectoire_canon(b.origin, axe, vent, U0 * float(e["w_helice"]) / W_HELICE + 0.01, h_sol, L_VISIBLE_CANON)
	var k: float = controle(b.origin, axe, r[0], r[1])
	var loc: Basis = b.basis.inverse()
	var fin: Vector3 = loc * ((r[0] as Vector3) - b.origin)
	var k_loc: Vector3 = loc * (axe * k)
	return [k_loc, fin, float(r[2]), float(r[3])]


# ============================================================ attelage à la dameuse =================================

## Canon dont les crochets avant (à 1,3 m devant le châssis, 0,8 m de haut) sont à moins de r de p ; {} sinon.
func canon_a_atteler(p: Vector3, r: float) -> Dictionary:
	var best: Dictionary = {}
	for e in appareils:
		if e["genre"] != "canon" or bool(e["attele"]):
			continue
		var d: float = ((e["xf"] as Transform3D) * Vector3(0, 0.8, -1.3)).distance_to(p)
		if d < r:
			r = d
			best = e
	return best


## Le canon suit la dameuse (repère de son châssis) : débranché, l'eau et l'hélice s'arrêtent d'elles-mêmes.
func porter(e: Dictionary, xf: Transform3D) -> void:
	if not bool(e["attele"]):
		e["attele"] = true
		e["branche"] = false
		e["marche"] = false
		_masquer(e, "tuyau")
		_maj_collisions(Vector3.INF if get_viewport() == null or get_viewport().get_camera_3d() == null
			else get_viewport().get_camera_3d().global_position)
	e["xf"] = xf
	e["y"] = xf.origin.y
	_positions[int(e["i"])] = xf.origin
	_poser_pieces(e)


## Posé là où il est, châssis de niveau sur le plus haut de ses pieds ; rebranché s'il est à son regard (moins de 5 m).
func poser(e: Dictionary) -> void:
	var xf: Transform3D = e["xf"]
	var av: Vector3 = Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized()
	var b: Basis = Basis.looking_at(av if av.length() > 0.1 else Vector3.FORWARD, Vector3.UP)
	var rel: ReliefBuilder = dom.relief
	var h: float = -INF
	for c in [Vector3(1.1, 0, 1.0), Vector3(-1.1, 0, 1.0), Vector3(1.1, 0, -1.0), Vector3(-1.1, 0, -1.0), Vector3.ZERO]:
		var w: Vector3 = xf.origin + b * c
		h = maxf(h, rel.hauteur_sol(w.x, w.z))
	e["xf"] = Transform3D(b, Vector3(xf.origin.x, h, xf.origin.z))
	e["y"] = h
	_positions[int(e["i"])] = (e["xf"] as Transform3D).origin
	e["attele"] = false
	var reg: Transform3D = e["xf_regard"]
	e["branche"] = Vector2(reg.origin.x - xf.origin.x, reg.origin.z - xf.origin.z).length() < 5.0
	if e["branche"]:
		_mettre(e["mm"], "tuyau", Transform3D(Basis.looking_at(Vector3(xf.origin.x - reg.origin.x, 0, xf.origin.z - reg.origin.z).normalized(),
			Vector3.UP), reg.origin))
	_poser_pieces(e)


func _poser_pieces(e: Dictionary) -> void:
	var mm: Dictionary = e["mm"]
	_mettre(mm, "chassis", e["xf"])
	_mettre(mm, "fut", repere_fut(e))
	if mm.has("helice"):
		_mettre(mm, "helice", _repere_helice(e))


func _masquer(e: Dictionary, partie: String) -> void:
	_mettre(e["mm"], partie, Transform3D(Basis().scaled(Vector3.ONE * 1e-4), (e["xf"] as Transform3D).origin))


# ============================================================ animation =============================================

## Près de la caméra (R_ANIM), chaque image ; plus loin, seulement aux bilans de régime (deux fois par seconde), le temps
## écoulé intégré en pas de 0,1 s au plus : 81 appareils pris à chaque image coûtaient 0,31 ms (relevé du 22/12/2026).
func _process(dt: float) -> void:
	if appareils.is_empty() or dt <= 0.0 or _positions.size() != appareils.size():
		return              # (construction en cours, étalée sur plusieurs images)
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	var pc: Vector3 = cam.global_position if cam != null else Vector3.INF
	_horloge += dt
	_t_regime -= dt
	var regime: bool = _t_regime <= 0.0
	if regime:
		_t_regime = 0.5
	var h: float = HeureJeu.heure()
	var hr: float = float(Meteo.cond.get("hr", 70.0))
	var r_anim: float = R_ANIM * (0.5 if leger else 1.0)
	var r_jet: float = PORTEE_JET_LEGER if leger else PORTEE_JET
	var pres_canon: Dictionary = {}
	var pres_perche: Dictionary = {}
	for k in range(appareils.size()):
		var d: float = _positions[k].distance_to(pc) if pc.is_finite() else 0.0
		if d >= r_anim and not regime:
			continue
		var e: Dictionary = appareils[k]
		var canon: bool = e["genre"] == "canon"
		if regime:
			e["tw"] = temperature_humide(Meteo.temperature_a(float(e["y"])), hr)
			e["marche"] = bool(e["branche"]) and produit(float(e["tw"]), h, SEUIL_CANON if canon else SEUIL_PERCHE, bool(e["marche"]))
		var marche: bool = e["marche"]
		var eau_avant: float = e["eau"]
		var reste: float = _horloge - float(e.get("t_maj", _horloge - dt))
		e["t_maj"] = _horloge
		if canon and (marche or float(e["w_helice"]) > 0.0 or float(e["w"]) != 0.0):
			while reste > 0.0:
				var pas: float = minf(reste, 0.1)
				reste -= pas
				e["w_helice"] = pas_helice(float(e["w_helice"]), marche, pas)
				var o: Array = pas_orientation(float(e["lacet"]), float(e["w"]), float(e["sens"]), marche and float(e["eau"]) > 0.5, pas)
				e["lacet"] = o[0]
				e["w"] = o[1]
				e["sens"] = o[2]
				e["a_helice"] = fposmod(float(e["a_helice"]) + float(e["w_helice"]) * pas, TAU)
				var pret: bool = marche and float(e["w_helice"]) > 0.9 * W_HELICE
				e["eau"] = move_toward(float(e["eau"]), 1.0 if pret else 0.0, pas / T_VANNE)
		elif not canon:
			e["eau"] = move_toward(float(e["eau"]), 1.0 if marche else 0.0, reste / T_VANNE)
		if sans_visuel:
			continue
		if canon and float(e["w_helice"]) > 0.0 and d < 150.0:
			pres_canon[d] = e
		elif not canon and float(e["eau"]) > 0.0 and d < 100.0:
			pres_perche[d] = e
		var mm: Dictionary = e["mm"]
		if canon and (float(e["w_helice"]) > 0.0 or float(e["w"]) != 0.0) and not bool(e["attele"]):
			_mettre(mm, "fut", repere_fut(e))
			if mm.has("helice") and d < PORTEE_HELICE:
				_mettre(mm, "helice", _repere_helice(e))
		if float(e["eau"]) > 0.0 or eau_avant > 0.0:
			if d < r_jet and float(e["eau"]) > 0.0 and (regime or eau_avant == 0.0 or not bool(e.get("jet_ok", false))):
				# (vent à l'altitude de l'appareil, pas à celle de la vue : le même champ que partout, 27/12/2026)
				e["jet"] = calculer_jet(e, Meteo.vent_monde(Time.get_ticks_msec() * 0.001, float(e["y"])))
				e["jet_ok"] = true
			_jet(e)
	_maj_sons(pres_canon, pres_perche)
	if regime and pc.is_finite():
		_maj_collisions(pc)


func _mettre(mm: Dictionary, partie: String, xf: Transform3D) -> void:
	var r: Array = mm.get(partie, [])
	if not r.is_empty():
		(r[0] as MultiMesh).set_instance_transform(int(r[1]), xf)


## Jet d'un appareil : repère de la buse, Bézier en données d'instance, intensité et largeur en couleur.
func _jet(e: Dictionary) -> void:
	var r: Array = (e["mm"] as Dictionary).get("jet", [])
	if r.is_empty():
		return
	var mm: MultiMesh = r[0]
	var i: int = r[1]
	var eau: float = e["eau"]
	if eau <= 0.0:
		mm.set_instance_color(i, Color(0, 0, 0, 0))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 1e-4), (e["xf"] as Transform3D).origin))
		return
	var j: Array = e["jet"]
	var k: Vector3 = j[0]
	var fin: Vector3 = j[1]
	var s_fin: float = float(j[3]) if j.size() > 3 else fin.length()
	var b: Transform3D = repere_buse(e)
	mm.set_instance_transform(i, b)
	# demi-largeur au bout : épanouissement du jet rond (canon), diffusion dans le vent (perche, ESTIMÉ)
	var r1: float = (0.45 + S_JET * s_fin) if e["genre"] == "canon" else (0.6 + 0.12 * s_fin)
	# (fin du jet : x et y en couleur, ramenés dans 0..1 à ±100 m ; z en donnée d'instance w, après le point de contrôle)
	mm.set_instance_color(i, Color(minf(r1 / 10.0, 1.0), clampf(fin.x / 200.0 + 0.5, 0.0, 1.0), clampf(fin.y / 200.0 + 0.5, 0.0, 1.0), eau))
	mm.set_instance_custom_data(i, Color(k.x, k.y, k.z, fin.z))


# ============================================================ sons et collisions =====================================

func _maj_sons(canons: Dictionary, perches: Dictionary) -> void:
	if _son_canon == null:
		return
	for paire in [[_son_canon, canons, true], [_son_perche, perches, false]]:
		var p: AudioStreamPlayer3D = paire[0]
		var l: Dictionary = paire[1]
		if l.is_empty():
			if p.playing:
				p.stop()
			continue
		var cles: Array = l.keys()
		cles.sort()
		var e: Dictionary = l[cles[0]]
		p.global_position = (e["xf"] as Transform3D).origin + Vector3.UP * 2.0
		var f: float = float(e["w_helice"]) / W_HELICE if paire[2] else float(e["eau"])
		# bruit aérodynamique d'un ventilateur : puissance en ω⁵ (loi de similitude), donc 50·log10(ω/ωn) dB
		p.volume_db = (50.0 * log(maxf(f, 0.02)) / log(10.0)) if paire[2] else (20.0 * log(maxf(f, 0.02)) / log(10.0) - 6.0)
		p.pitch_scale = clampf(0.55 + 0.35 * f, 0.3, 1.2) if paire[2] else 1.25
		if not p.playing:
			p.play()


func _maj_collisions(pc: Vector3) -> void:
	if _corps == null:
		return
	var proches: Array = []
	for e in appareils:
		var d: float = (e["xf"] as Transform3D).origin.distance_to(pc)
		if d < 80.0 and not bool(e["attele"]):
			proches.append([d, e])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var k: int = 0
	for pr in proches:
		var e: Dictionary = pr[1]
		var xf: Transform3D = e["xf"]
		var boites: Array = [[Vector3(2.4, 1.3, 2.4), Vector3(0, 0.75, 0)], [Vector3(1.3, 1.3, 2.0), Vector3(0, H_PIVOT + H_AXE, 0)]] \
			if e["genre"] == "canon" else [[Vector3(0.7, 2.4, 0.7), Vector3(0, 1.2, 0)]]
		for bx in boites:
			if k >= _formes.size():
				break
			var cs: CollisionShape3D = _formes[k]
			(cs.shape as BoxShape3D).size = bx[0]
			cs.global_transform = Transform3D(xf.basis, xf * (bx[1] as Vector3))
			cs.disabled = false
			k += 1
	for i in range(k, _formes.size()):
		(_formes[i] as CollisionShape3D).disabled = true


# ============================================================ maillages =============================================

func _construire_visuels() -> void:
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.62
	var sh: Shader = Shader.new()
	sh.code = _SHADER_JET
	_mat_jet = ShaderMaterial.new()
	_mat_jet.shader = sh
	_mat_jet.set_shader_parameter("gamma", dom.relief._gamma())
	_mat_jet.set_shader_parameter("r0", 0.45)
	_mat_jet_perche = _mat_jet.duplicate()
	_mat_jet_perche.set_shader_parameter("r0", 0.12)
	var n: int = 6 if leger else 12
	_maillages = {"chassis": _m_chassis(n), "fut": _m_fut(n), "regard": _m_regard(n), "tuyau": _m_tuyau(), "matelas": _m_matelas(),
		"perche": _m_perche(n), "jet": _m_jet(10 if leger else 20, 6 if leger else 10)}
	if not leger:
		_maillages["helice"] = _m_helice()
	# lots par case : la portée d'un MultiMesh se mesure au centre de son lot
	var lots: Dictionary = {}
	for e in appareils:
		var o: Vector3 = (e["xf"] as Transform3D).origin
		var c: Vector2i = Vector2i(floori(o.x / CASE), floori(o.z / CASE))
		if not lots.has(c):
			lots[c] = []
		(lots[c] as Array).append(e)
	var portee: float = PORTEE_LEGER if leger else PORTEE
	for c in lots:
		var l: Array = lots[c]
		var parts: Dictionary = {}           # partie → [[appareil, xf]]
		for e in l:
			if e["genre"] == "canon":
				for nom in ["chassis", "fut", "regard", "tuyau", "matelas", "helice", "jet"]:
					if not _maillages.has(nom):
						continue
					var xf: Transform3D = e["xf"]
					match nom:
						"fut": xf = repere_fut(e)
						"regard", "tuyau": xf = e["xf_regard"]
						"matelas": xf = e["xf_matelas"]
						"helice": xf = _repere_helice(e)
						"jet": xf = repere_buse(e)
					if not parts.has(nom):
						parts[nom] = []
					(parts[nom] as Array).append([e, xf])
			else:
				for nom in ["perche", "jet_perche"]:
					if not parts.has(nom):
						parts[nom] = []
					(parts[nom] as Array).append([e, (e["xf"] as Transform3D) if nom == "perche" else repere_buse(e)])
		for nom in parts:
			var xs: Array = parts[nom]
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			var jet: bool = String(nom).begins_with("jet")
			mm.use_colors = jet
			mm.use_custom_data = jet
			mm.mesh = _maillages["jet" if jet else nom]
			mm.instance_count = xs.size()
			for k in range(xs.size()):
				var e: Dictionary = xs[k][0]
				(e["mm"] as Dictionary)["jet" if jet else nom] = [mm, k]
				mm.set_instance_transform(k, xs[k][1])
				if jet:
					mm.set_instance_color(k, Color(0, 0, 0, 0))
					mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 1e-4), (xs[k][1] as Transform3D).origin))
			if jet:
				# (le jet bouge : boîte englobante large, pas recalculée à chaque image)
				var o: Vector3 = (xs[0][1] as Transform3D).origin
				mm.custom_aabb = AABB(Vector3(c.x * CASE, o.y - 300.0, c.y * CASE) - Vector3(150, 0, 150), Vector3(CASE + 300.0, 600.0, CASE + 300.0)) \
					.merge(AABB(o - Vector3(200, 200, 200), Vector3(400, 400, 400)))
			var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mi.name = "Enneigement_%s" % nom
			mi.set_meta("partie", nom)
			mi.multimesh = mm
			mi.material_override = (_mat_jet_perche if nom == "jet_perche" else _mat_jet) if jet else _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not leger and nom in ["chassis", "fut"] \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = (PORTEE_JET_LEGER if leger else PORTEE_JET) if jet else \
				(PORTEE_HELICE if nom == "helice" else (portee * 1.6 if nom == "perche" else portee))
			mi.layers = 1 | Cabin.LAYER_VOIE
			mi.set_meta("sans_collision", true)
			add_child(mi)
	# collisions : quelques boîtes, reposées sur les appareils les plus proches de la caméra
	_corps = StaticBody3D.new()
	_corps.name = "EnneigementCorps"
	_corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	_corps.collision_mask = 0
	add_child(_corps)
	for _i in range(8):
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.disabled = true
		_corps.add_child(cs)
		_formes.append(cs)
	# bruit : le plus proche en marche (aucun enregistrement de canon : souffle et vent du jeu, transposés)
	_son_canon = _son("res://sounds/vent_dehors.wav", 9.0)
	_son_perche = _son("res://sounds/souffle_tunnel.wav", 5.0)


func _son(chemin: String, unite: float) -> AudioStreamPlayer3D:
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	var s: AudioStream = load(chemin)
	if s is AudioStreamWAV:
		var w: AudioStreamWAV = (s as AudioStreamWAV).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = maxi(int(w.get_length() * w.mix_rate) - 1, 0)
		s = w
	p.stream = s
	p.unit_size = unite
	p.max_distance = 220.0
	if PNConstants.safari_web():
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	return p


# --- outils de maillage : sommets colorés, faces tournées vers leur normale (sens horaire vu de dehors) ---

const GALVA: Color = Color(0.64, 0.66, 0.68)
const JAUNE: Color = Color(0.95, 0.70, 0.06)
const BLANC: Color = Color(0.90, 0.91, 0.92)
const GRIS: Color = Color(0.52, 0.54, 0.57)
const LAITON: Color = Color(0.74, 0.56, 0.24)
const NOIR: Color = Color(0.055, 0.055, 0.06)
const ROUGE: Color = Color(0.78, 0.10, 0.08)
const VERT: Color = Color(0.17, 0.40, 0.19)
const BLEU: Color = Color(0.10, 0.30, 0.78)
const ORANGE: Color = Color(0.95, 0.42, 0.06)
const NEIGE: Color = Color(0.95, 0.96, 0.98)
const ALU: Color = Color(0.70, 0.72, 0.74)
const HOUSSE: Color = Color(0.86, 0.36, 0.11)
const BRIQUE: Color = Color(0.58, 0.20, 0.13)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var x: Vector3 = b
		b = c
		c = x
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(st, a, b, c, n, col)
	_tri(st, a, c, d, n, col)


## Pavé de taille t centré sur xf.
static func _boite(st: SurfaceTool, xf: Transform3D, t: Vector3, col: Color) -> void:
	var h: Vector3 = t * 0.5
	for ax in range(3):
		for s in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[ax] = s
			var u: Vector3 = Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var v: Vector3 = Vector3.ZERO
			v[(ax + 2) % 3] = h[(ax + 2) % 3]
			var c: Vector3 = n * h[ax]
			_quad(st, xf * (c - u - v), xf * (c + u - v), xf * (c + u + v), xf * (c - u + v), (xf.basis * n).normalized(), col)


## Repère d'origine a dont l'axe Z va vers b.
static func _le_long(a: Vector3, b: Vector3) -> Transform3D:
	var z: Vector3 = (b - a).normalized()
	var x: Vector3 = (Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), a)


## Tube (tronc de cône) le long de Z de xf, de z0 à z1 ; secteur a0..a1 ; bouts fermés à la demande.
static func _tube(st: SurfaceTool, xf: Transform3D, z0: float, z1: float, r0: float, r1: float, n: int, col: Color,
		bouts: bool = false, a0: float = 0.0, a1: float = TAU, dedans: bool = false) -> void:
	var pente: float = (r0 - r1) / maxf(absf(z1 - z0), 1e-4) * signf(z1 - z0)
	for i in range(n):
		var aa: float = a0 + (a1 - a0) * i / n
		var ab: float = a0 + (a1 - a0) * (i + 1) / n
		var am: float = (aa + ab) * 0.5
		var ca: Vector3 = Vector3(cos(aa), sin(aa), 0.0)
		var cb: Vector3 = Vector3(cos(ab), sin(ab), 0.0)
		var nm: Vector3 = (xf.basis * (Vector3(cos(am), sin(am), pente))).normalized() * (-1.0 if dedans else 1.0)
		_quad(st, xf * (ca * r0 + Vector3(0, 0, z0)), xf * (cb * r0 + Vector3(0, 0, z0)), xf * (cb * r1 + Vector3(0, 0, z1)),
			xf * (ca * r1 + Vector3(0, 0, z1)), nm, col)
		if bouts:
			_tri(st, xf * Vector3(0, 0, z0), xf * (ca * r0 + Vector3(0, 0, z0)), xf * (cb * r0 + Vector3(0, 0, z0)),
				(xf.basis * Vector3(0, 0, -signf(z1 - z0))).normalized(), col)
			_tri(st, xf * Vector3(0, 0, z1), xf * (ca * r1 + Vector3(0, 0, z1)), xf * (cb * r1 + Vector3(0, 0, z1)),
				(xf.basis * Vector3(0, 0, signf(z1 - z0))).normalized(), col)


## Anneau plat de rayons ri..re à z, normal ±Z de xf.
static func _anneau(st: SurfaceTool, xf: Transform3D, z: float, ri: float, re: float, n: int, col: Color, sens: float) -> void:
	var nm: Vector3 = (xf.basis * Vector3(0, 0, sens)).normalized()
	for i in range(n):
		var a: float = TAU * i / n
		var b: float = TAU * (i + 1) / n
		var ca: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var cb: Vector3 = Vector3(cos(b), sin(b), 0.0)
		_quad(st, xf * (ca * ri + Vector3(0, 0, z)), xf * (cb * ri + Vector3(0, 0, z)), xf * (cb * re + Vector3(0, 0, z)),
			xf * (ca * re + Vector3(0, 0, z)), nm, col)


static func _barre(st: SurfaceTool, a: Vector3, b: Vector3, e: float, col: Color) -> void:
	var xf: Transform3D = _le_long(a, b)
	_boite(st, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, a.distance_to(b) * 0.5)), Vector3(e, e, a.distance_to(b)), col)


## Tore d'axe Z de xf.
static func _tore(st: SurfaceTool, xf: Transform3D, R: float, r: float, n1: int, n2: int, col: Color) -> void:
	for i in range(n1):
		var a: float = TAU * i / n1
		var b: float = TAU * (i + 1) / n1
		var pa: Vector3 = Vector3(cos(a), sin(a), 0) * R
		var pb: Vector3 = Vector3(cos(b), sin(b), 0) * R
		_tube(st, xf * _le_long(pa, pb), 0.0, pa.distance_to(pb), r, r, n2, col)


func _finir(st: SurfaceTool) -> ArrayMesh:
	st.index()
	return st.commit()


## Châssis galvanisé à béquilles, roues relevées, timon et crochets, caisson du compresseur, coffret, câbles, neige.
func _m_chassis(n: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var I: Transform3D = Transform3D.IDENTITY
	for x in [-0.55, 0.55]:
		_boite(st, I.translated(Vector3(x, 0.62, 0)), Vector3(0.10, 0.10, 2.3), GALVA)          # longerons
	for z in [-1.0, 1.0]:
		_boite(st, I.translated(Vector3(0, 0.62, z)), Vector3(2.3, 0.10, 0.10), GALVA)          # traverses
		for x in [-1.1, 1.1]:
			_boite(st, I.translated(Vector3(x, 0.32, z)), Vector3(0.09, 1.25, 0.09), GALVA)    # béquilles (0,3 m sous la neige)
			_boite(st, I.translated(Vector3(x, 0.03, z)), Vector3(0.26, 0.02, 0.26), GALVA)    # semelles
			if not leger:
				_boite(st, I.translated(Vector3(x, 1.0, z)), Vector3(0.05, 0.12, 0.05), GALVA)   # manivelles
				_boite(st, I.translated(Vector3(x + signf(x) * 0.07, 1.06, z)), Vector3(0.16, 0.03, 0.03), GALVA)
	# timon et deux crochets en C à l'avant (côté jet), pour la dameuse
	_barre(st, Vector3(-0.45, 0.62, -1.0), Vector3(0, 0.55, -1.9), 0.08, GALVA)
	_barre(st, Vector3(0.45, 0.62, -1.0), Vector3(0, 0.55, -1.9), 0.08, GALVA)
	for x in [-0.35, 0.35]:
		_boite(st, I.translated(Vector3(x, 0.62, -1.18)), Vector3(0.05, 0.05, 0.30), GALVA)
		_boite(st, I.translated(Vector3(x, 0.76, -1.32)), Vector3(0.05, 0.30, 0.05), GALVA)
		_boite(st, I.translated(Vector3(x, 0.90, -1.24)), Vector3(0.05, 0.05, 0.18), GALVA)
	# roues à crampons relevées
	for x in [-0.88, 0.88]:
		var xr: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 0.42, 0.35))
		_tube(st, xr, -0.11, 0.11, 0.30, 0.30, n + 2, NOIR, true)
		_tube(st, xr, -0.115, 0.115, 0.13, 0.13, n, GALVA, true)
		_boite(st, I.translated(Vector3(x * 0.8, 0.55, 0.35)), Vector3(0.36, 0.06, 0.06), GALVA)
	# colonne, couronne d'orientation, caisson noir du compresseur
	var vert: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_tube(st, Transform3D(vert, Vector3(0, 0.62, 0)), 0.0, H_PIVOT - 0.62, 0.11, 0.11, n, GALVA)
	_tube(st, Transform3D(vert, Vector3(0, H_PIVOT - 0.06, 0)), 0.0, 0.06, 0.34, 0.34, n + 4, GALVA, true)
	_boite(st, I.translated(Vector3(0, 1.0, 0.15)), Vector3(0.72, 0.62, 0.62), NOIR)
	_boite(st, I.translated(Vector3(0, 1.33, 0.15)), Vector3(0.74, 0.05, 0.64), NEIGE)        # neige sur le caisson
	# coffret gris à arrêt d'urgence, côté droit
	_boite(st, I.translated(Vector3(0.52, 1.05, 0.25)), Vector3(0.20, 0.45, 0.34), GRIS)
	_tube(st, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.62, 1.12, 0.25)), 0.0, 0.05, 0.04, 0.04, 6, ROUGE, true)
	# câbles enroulés sur deux crochets, côté gauche
	if not leger:
		for z in [0.0, 0.42]:
			var xc: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.56, 0.98, z))
			_tore(st, xc, 0.24, 0.045, 10, 4, NOIR)
			_tore(st, xc.translated_local(Vector3(0, 0, 0.06)), 0.22, 0.04, 10, 4, NOIR)
			_boite(st, I.translated(Vector3(-0.48, 1.2, z)), Vector3(0.14, 0.04, 0.04), GALVA)
	return _finir(st)


## Fût orientable (repère de la couronne) : fourche, fût incliné de ELEV, bague avant grise à pans et sa couronne de buses
## en laiton, corps jaune, arrière blanc et sa grille, neige sur le dessus.
func _m_fut(n: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var I: Transform3D = Transform3D.IDENTITY
	var axe: Transform3D = Transform3D(Basis(Vector3.RIGHT, ELEV), Vector3(0, H_AXE, 0))
	# fourche
	for x in [-0.64, 0.64]:
		_barre(st, Vector3(x * 0.55, 0.02, 0), Vector3(x, H_AXE, 0), 0.08, GALVA)
		_tube(st, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, H_AXE, 0)), -0.05, 0.05, 0.10, 0.10, 8, GALVA, true)
	_boite(st, I.translated(Vector3(0, 0.03, 0)), Vector3(0.80, 0.08, 0.30), GALVA)
	var m: int = n * 2
	# (Z du fût vers l'arrière : le jet sort vers −Z)
	_tube(st, axe, 0.85, 0.42, 0.58, 0.575, m, BLANC)               # arrière blanc
	_tube(st, axe, 0.42, -0.62, 0.575, 0.535, m, JAUNE)              # corps jaune
	_tube(st, axe, -0.62, Z_AVANT, 0.535, 0.50, 12, GRIS)            # bague avant à pans
	# faces des deux bouts : couronnes pleines ; intérieur sombre, vu par les bouts ; diffuseur au milieu
	_anneau(st, axe, Z_AVANT, 0.46, 0.50, 12, GRIS, -1.0)
	_anneau(st, axe, 0.85, 0.46, 0.58, m, BLANC, 1.0)
	_tube(st, axe, Z_AVANT, 0.85, 0.46, 0.46, m, NOIR, false, 0.0, TAU, true)
	_anneau(st, axe, -0.62, 0.0, 0.46, m, NOIR, -1.0)
	_anneau(st, axe, -0.30, 0.0, 0.46, m, NOIR, 1.0)
	# découpe en X sur le flanc (bandes grises), des deux côtés
	if not leger:
		for s in [-1.0, 1.0]:
			for d in [-1.0, 1.0]:
				var a: Vector3 = Vector3(s * 0.585, 0.25 * d, 0.30)
				var b: Vector3 = Vector3(s * 0.55, -0.25 * d, -0.45)
				_barre(st, axe * a, axe * b, 0.03, GRIS)
		# buses en laiton sur la couronne avant
		for i in range(30):
			var a: float = TAU * i / 30.0
			_boite(st, axe * Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 0.48 + Vector3(0, 0, Z_AVANT - 0.02)),
				Vector3(0.035, 0.035, 0.05), LAITON)
		# grille arrière : cercles et rayons
		for r in [0.18, 0.34, 0.50]:
			_tore(st, axe * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.87)), r, 0.008, 16, 3, NOIR)
		for i in range(8):
			var a: float = TAU * i / 8.0
			_barre(st, axe * Vector3(cos(a) * 0.06, sin(a) * 0.06, 0.87), axe * Vector3(cos(a) * 0.55, sin(a) * 0.55, 0.87), 0.012, NOIR)
		_tube(st, axe, 0.86, 0.88, 0.07, 0.07, 8, NOIR, true)
	# neige posée sur le dessus du fût
	_tube(st, axe, 0.82, -0.95, 0.60, 0.555, 8, NEIGE, false, PI * 0.30, PI * 0.70)
	return _finir(st)


## Hélice noire à dix pales et moyeu (repère de l'hélice : axe Z).
func _m_helice() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, Transform3D.IDENTITY, -0.12, 0.08, 0.12, 0.12, 10, NOIR, true)
	for i in range(10):
		var a: float = TAU * i / 10.0
		var xf: Transform3D = Transform3D(Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, deg_to_rad(30.0)), Vector3.ZERO)
		_boite(st, xf.translated_local(Vector3(0.28, 0, 0)), Vector3(0.34, 0.012, 0.15), Color(0.09, 0.09, 0.10))
	return _finir(st)


## Regard de raccordement (cuve verte à couvercle) et tuyau bleu, câble noir, jusqu'au canon (vers −Z du regard).
func _m_regard(n: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vert: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	_tube(st, Transform3D(vert, Vector3(0, -0.3, 0)), 0.0, 0.75, 0.36, 0.34, n + 2, VERT)
	_tube(st, Transform3D(vert, Vector3(0, 0.45, 0)), 0.0, 0.08, 0.38, 0.36, n + 2, Color(0.13, 0.33, 0.15), true)
	_tube(st, Transform3D(vert, Vector3(0, 0.53, 0)), 0.0, 0.03, 0.30, 0.28, n, NEIGE, true)
	return _finir(st)


## Tuyau bleu et câble noir du regard au canon (repère du regard, canon vers −Z), à part : décroché quand le canon part.
func _m_tuyau() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# tuyau et câble posés sur la neige, en légère courbe jusqu'au pied du canon (2,7 m en moyenne)
	var l: float = 2.7
	var pts: Array = [Vector3(0.10, 0.25, -0.30), Vector3(0.20, 0.06, -1.0), Vector3(0.05, 0.06, -l + 0.6), Vector3(0.0, 0.55, -l + 0.1)]
	for k in range(pts.size() - 1):
		_tube(st, _le_long(pts[k], pts[k + 1]), 0.0, (pts[k] as Vector3).distance_to(pts[k + 1]), 0.045, 0.045, 6, BLEU)
		_tube(st, _le_long(pts[k] + Vector3(-0.15, -0.02, 0), pts[k + 1] + Vector3(-0.15, -0.02, 0)), 0.0,
			(pts[k] as Vector3).distance_to(pts[k + 1]), 0.02, 0.02, 4, NOIR)
	return _finir(st)


## Matelas de protection rouge sur deux piquets orange (face vers −Z, vers l'amont).
func _m_matelas() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var I: Transform3D = Transform3D.IDENTITY
	_boite(st, I.translated(Vector3(0, 0.75, 0)), Vector3(2.4, 1.3, 0.12), ROUGE)
	for x in [-1.25, 1.25]:
		_boite(st, I.translated(Vector3(x, 0.65, 0.02)), Vector3(0.04, 2.0, 0.04), ORANGE)
	_boite(st, I.translated(Vector3(0, 1.42, 0)), Vector3(2.4, 0.04, 0.16), NEIGE)
	return _finir(st)


## Perche : socle sous matelas rouge brique, housse orange lacée sur le pied, mât alu incliné vers −Z, bague claire aux
## trois quarts, tête à étages de buses, rond bleu (balise).
func _m_perche(n: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var I: Transform3D = Transform3D.IDENTITY
	_boite(st, I.translated(Vector3(0, 0.15, 0)), Vector3(0.66, 1.3, 0.56), BRIQUE)        # matelas du socle (0,5 m sous la neige)
	_boite(st, I.translated(Vector3(0, 0.82, 0)), Vector3(0.68, 0.04, 0.58), NEIGE)
	var base: Vector3 = Vector3(0, 0.9, 0)
	var d: Vector3 = Vector3(0, cos(INCL_PERCHE), -sin(INCL_PERCHE))
	var xm: Transform3D = _le_long(base, base + d)
	_tube(st, xm, -0.3, 1.6, 0.17, 0.12, 8, HOUSSE, true)                                     # housse
	if not leger:
		for k in range(5):
			_tube(st, xm, 0.05 + k * 0.32, 0.08 + k * 0.32, 0.175 - k * 0.01, 0.175 - k * 0.01, 8, Color(0.25, 0.10, 0.04))   # laçage
	_tube(st, xm, 1.6, L_MAT - 0.5, 0.05, 0.045, maxi(n >> 1, 6), ALU)                         # mât
	_tube(st, xm, L_MAT * 0.75, L_MAT * 0.75 + 0.14, 0.065, 0.065, 8, BLANC, true)          # bague claire
	_tube(st, xm, L_MAT - 0.5, L_MAT, 0.075, 0.075, 8, GRIS, true)                          # tête
	if not leger:
		for k in range(3):
			_tube(st, xm, L_MAT - 0.42 + k * 0.14, L_MAT - 0.36 + k * 0.14, 0.085, 0.085, 8, Color(0.35, 0.36, 0.38))   # étages de buses
	# rond bleu de balise, face à la piste, en haut de la housse
	var xr: Transform3D = Transform3D(Basis.IDENTITY, base + d * 1.75 + Vector3(0, 0, -0.18))
	_tube(st, xr, 0.0, -0.025, 0.16, 0.16, 12, BLEU, true)
	_anneau(st, xr, -0.027, 0.11, 0.13, 12, BLANC, -1.0)
	_tube(st, xm, 1.62, 1.75, 0.13, 0.04, 6, NEIGE, true)                                   # neige sur la housse
	return _finir(st)


## Jet : tube unitaire (UV.x le long, UV.y le tour), déformé dans le nuanceur.
func _m_jet(anneaux: int, cotes: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(anneaux):
		for j in range(cotes):
			var c: Array = [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
			for q in c:
				var t: float = float(q[0]) / anneaux
				var a: float = float(q[1]) / cotes
				st.set_uv(Vector2(t, a))
				st.set_normal(Vector3(cos(a * TAU), sin(a * TAU), 0))
				st.add_vertex(Vector3(cos(a * TAU), sin(a * TAU), -t))
	var m: ArrayMesh = st.commit()
	return m


const _SHADER_JET: String = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
global uniform vec3 pn_jour;
global uniform vec4 pn_meteo;
uniform float gamma = 1.0;
uniform float r0 = 0.45;
varying float t;
varying float intensite;
varying vec3 pw;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float bruit(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	t = UV.x;
	vec3 p1 = INSTANCE_CUSTOM.xyz;
	vec3 p2 = vec3((COLOR.g - 0.5) * 200.0, (COLOR.b - 0.5) * 200.0, INSTANCE_CUSTOM.w);
	float u = 1.0 - t;
	vec3 c = 2.0 * u * t * p1 + t * t * p2;
	vec3 T = normalize(2.0 * u * p1 + 2.0 * t * (p2 - p1) + vec3(0.0, 0.0, -1e-4));
	vec3 haut = abs(T.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 N = normalize(cross(T, haut));
	vec3 B = cross(N, T);
	float r = mix(r0, max(COLOR.r * 10.0, r0), pow(t, 0.8));
	vec3 rad = N * VERTEX.x + B * VERTEX.y;
	VERTEX = c + rad * r;
	NORMAL = rad;
	intensite = COLOR.a;
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float dens = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.72, 1.0, t));
	// bords fondus (le panache n'a pas de surface) ; bouffées qui filent le long du jet
	float bord = pow(abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float n = bruit(vec2(t * 18.0 - TIME * 2.5, UV.y * 7.0 + t * 4.0)) * 0.6 + bruit(vec2(t * 41.0 - TIME * 5.0, UV.y * 13.0)) * 0.4;
	float a = intensite * dens * bord * smoothstep(0.15, 0.85, n) * mix(1.0, 0.55, t);
	float d = distance(pw, CAMERA_POSITION_WORLD);
	vec3 c = mix(vec3(0.93, 0.95, 0.98), pn_meteo.yzw, 1.0 - exp(-d * pn_meteo.x)) * pn_jour;
	ALBEDO = pow(max(c, vec3(0.0)), vec3(gamma));
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
