extends RefCounted
## Perches des téléskis débrayables posées par le module C++ (NoyauPerches, moteur_cpp/src/noyau_perches.cpp) : en ligne, vides
## ou tenues, avec leurs guides de pylône, l'onde d'arrêt et l'air. Gares, poulies de virage, magasin et rangement restent au
## script ; l'état de chaque perche reste dans ses objets, le script reprend donc la main sans saut. Module absent ou ancien
## (page web comprise) : tout au script, comme avant.
## `--sans-perches-natives` : tout au script (bancs). Mêmes formules des deux côtés ; banc_perches_natives les compare perche par perche.

const VERSION: int = 1
const PAS_ALTITUDE: float = 25.0        # m, table du vent et de la masse volumique de l'air
const PERIODE_AIR: int = 250            # ms : le temps qu'il fait change en minutes ; à chaque image pendant un coup de vent

static var desactive: bool = "--sans-perches-natives" in OS.get_cmdline_user_args()
static var _outil: RefCounted = null
static var _cherche: bool = false


static func _creer() -> RefCounted:
	if not ClassDB.class_exists("NoyauPerches"):
		return null
	var n: RefCounted = ClassDB.instantiate("NoyauPerches")
	if n == null or int(n.version()) != VERSION:
		return null
	n.set_constantes({
		"bascule": VehiculeRemontee.TKD_BASCULE, "guide_e": LigneRemontee.GUIDE_TKD_E, "guide_l": LigneRemontee.GUIDE_TKD_L,
		"guide_x1": LigneRemontee.GUIDE_TKD_X1, "guide_d0": PyloneRemontee.R_POULIE_PYL_TKD + 0.12,
		"repos": VehiculeRemontee.TKD_REPOS, "lmax": 3.25 * VehiculeRemontee.PERCHE_TKD_MAX, "etire": VehiculeRemontee.TKD_RESSORT_ETIRE,
		"boitier": VehiculeRemontee.TKD_BOITIER, "crosse": VehiculeRemontee.TKD_CROSSE, "fut": VehiculeRemontee.TKD_FUT,
		"recouvre": VehiculeRemontee.TKD_RECOUVREMENT, "maillons": PercheDessin.TKD_MAILLONS,
		"tourillon": PercheDessin.TKD_TOURILLON, "levier_bout": PercheDessin.TKD_LEVIER_BOUT,
		"perche_l": VehiculeRemontee.PERCHE_L, "perche_zeta": VehiculeRemontee.PERCHE_ZETA, "contact_tau": VehiculeRemontee.CONTACT_TAU,
		"contact_v": VehiculeRemontee.CONTACT_V, "contact_a": VehiculeRemontee.CONTACT_A, "roulis_tau": VehiculeRemontee.ROULIS_TAU,
		"jeu0": float(VehiculeRemontee.ROULIS_JEU.x), "jeu1": float(VehiculeRemontee.ROULIS_JEU.y), "roulis_max": VehiculeRemontee.ROULIS_MAX,
		"tau_acc": PercheMeca.TAU_ACC, "a_max": PercheMeca.A_MAX, "zeta_long": PercheMeca.ZETA_TKD_LONG, "angle_max": PercheMeca.ANGLE_MAX,
		"w_tel": PercheMeca.W_TELESCOPE, "z_tel": PercheMeca.ZETA_TELESCOPE, "v_tel": PercheMeca.V_TELESCOPE, "k_vent": PercheMeca.K_VENT,
		"rho_k": PercheMeca.RHO_K_VENT, "tau_loin": PercheMeca.TAU_LOIN, "r_air": PercheMeca.R_AIR,
		"t_masse": TractionTeleski.MASSE, "t_mu": TractionTeleski.MU, "t_retrait": TractionTeleski.RETRAIT, "t_pas": TractionTeleski.PAS,
		"t_f0_tke": TractionTeleski.F0_TKE, "t_k_tke": TractionTeleski.K_TKE, "t_c_tke": TractionTeleski.C_TKE, "t_course": TractionTeleski.COURSE_TKE,
		"t_porte": TractionTeleski.PORTE_TKE, "t_butee": TractionTeleski.K_BUTEE, "t_f0_tkd": TractionTeleski.F0_TKD, "t_k_tkd": TractionTeleski.K_TKD,
		"t_c_tkd": TractionTeleski.C_TKD, "t_k_ressort": TractionTeleski.K_RESSORT, "t_v_contact": TractionTeleski.V_CONTACT,
		"t_cot": TractionTeleski.COT_CONTACT, "t_attache": VehiculeRemontee.TKD_ATTACHE,
		"t_tke_long": VehiculeRemontee.TKE_REPOS + VehiculeRemontee.TKE_PERCHE})
	return n


## Ce qui ne dépend d'aucune ligne (traction d'un skieur, perche tendue) ; null sans module.
static func outil() -> RefCounted:
	if desactive:
		return null
	if not _cherche:
		_cherche = true
		_outil = _creer()
	return _outil


## Module d'une ligne débrayable, à son tracé du moment ; null : au script.
static func de_ligne(lg: LigneRemontee) -> RefCounted:
	if desactive or lg.famille != "perche_debrayable" or lg._boucle.size() < 2 or lg.jumele():
		return null
	var pd: PackedFloat64Array = PackedFloat64Array()
	var px: PackedFloat64Array = PackedFloat64Array()
	for p in lg.pylones:
		if (p as Dictionary).has("x"):
			pd.append(float(p["d"]))
			px.append(float(p["x"]))
	if not px.is_empty() and px.size() != lg.pylones.size():
		return null
	var n: RefCounted = _creer()
	if n == null:
		return null
	lg._fleche_affichee(1.0, true)          # (relève les sommets de chaque brin)
	lg.ecart_guides_tkd(1.0, true)          # (relève les roues portantes)
	if lg._d_sommets.size() != 2 or lg._d_guides.size() != 3:
		return null
	var z0: PackedFloat64Array = PackedFloat64Array()
	var z1: PackedFloat64Array = PackedFloat64Array()
	for z in lg._zones:
		z0.append(z[0])
		z1.append(z[1])
	var vm: Array = [PackedFloat64Array(), PackedFloat64Array()]
	for k in range(2):
		for p in LigneRemontee.PouliesTk.table(lg)[k == 0][0]:
			vm[k].append(float(p["d"]))
	n.set_ligne({"boucle": lg._boucle, "cumul": lg._cumul, "longueur": lg.longueur_boucle, "signe_montee": signf(lg._x_brin(true)),
		"sens_droite": lg.sens_droite, "axe_coude": lg.axe_coude, "longueur_h": lg.longueur_h(), "demi_appui": lg._demi_appui_tk,
		"z_debut": z0, "z_fin": z1, "appuis": PackedFloat64Array(Array(lg._appuis).slice(0, lg._n_appuis)), "pylones_d": pd, "pylones_x": px,
		"guides_m": PackedFloat64Array(lg._d_guides[0]), "guides_d": PackedFloat64Array(lg._d_guides[1]),
		"virages_m": vm[0], "virages_d": vm[1], "l_virage": maxf(LigneRemontee.VirageTkd.L_GUIDE, 1.0) + 0.01,
		"sommets_m": lg._d_sommets[0][0], "sommets_d": lg._d_sommets[1][0]})
	return n


## Ce qui change d'une image à l'autre. `t` : temps du vent.
static func debut_image(lg: LigneRemontee, n: RefCounted) -> void:
	var t: float = PercheMeca.temps_banc if PercheMeca.temps_banc >= 0.0 else Time.get_ticks_msec() / 1000.0
	var champ: bool = LigneRemontee.vent_actif and Meteo.actif
	var souffle: bool = champ and Meteo._souffle_vif()
	var ms: int = Time.get_ticks_msec()
	if souffle or ms - lg._np_air > PERIODE_AIR or PercheMeca.temps_banc >= 0.0:
		lg._np_air = ms
		_air(lg, n, champ)
	n.debut_image({"pas_lod": lg.pas_lod, "v": lg.vitesse * lg.regime(), "onde_amp": lg._onde_amp, "onde_t": lg._onde_t, "a_montee": lg._a_montee,
		"w_m": lg._w_veh[0], "w_d": lg._w_veh[1], "el_q": lg._el[0] if lg._el_w > 0.0 else 0.0, "el_s0": lg._el_s0,
		"base": lg.global_transform.basis, "champ": champ, "vent": Vector3.ZERO if champ else LigneRemontee.vent_monde(t),
		"vent_plus": Meteo.rafale_vue if souffle else Vector3.ZERO, "rafale": Meteo.rafale(t) if champ else 0.0, "derive": 15.0 * sin(0.021 * t)})


## Vent moyen, cap, rafales et masse volumique de l'air tous les PAS_ALTITUDE m, de la gare aval à la gare amont.
static func _air(lg: LigneRemontee, n: RefCounted, champ: bool) -> void:
	var y0: float = lg.global_position.y + minf(lg._boucle[0].y, lg._boucle[lg._boucle.size() / 2].y) - 60.0
	var y1: float = lg.global_position.y + maxf(lg._boucle[0].y, lg._boucle[lg._boucle.size() / 2].y) + 60.0
	for q in lg.pylones:
		var y: float = lg.global_position.y + lg.terrain(float(q["d"]))
		y0 = minf(y0, y)
		y1 = maxf(y1, y + 30.0)
	var nb: int = int(ceil((y1 - y0) / PAS_ALTITUDE)) + 1
	var a: PackedFloat64Array = PackedFloat64Array()
	a.resize(nb * 4)
	var cap0: float = 0.0
	for k in range(nb):
		var h: float = y0 + k * PAS_ALTITUDE
		if champ:
			a[k * 4] = Meteo.a_altitude("vent", h)
			var cap: float = Meteo.a_altitude("dir", h) + 180.0
			if k > 0:
				cap = cap0 + wrapf(cap - cap0, -180.0, 180.0)      # (de 350° à 10° : par le nord)
			cap0 = cap
			a[k * 4 + 1] = cap
			a[k * 4 + 2] = maxf(Meteo.a_altitude("rafales", h, a[k * 4]) - a[k * 4], 0.0)
		a[k * 4 + 3] = Meteo.rho(h)
	n.set_air(y0, PAS_ALTITUDE, a)


## Fin de LigneRemontee._etape_gdscript pour une ligne au module : mêmes distances, mêmes images sautées. Le module trie les
## perches et fait avancer celles qui ne se posent pas à cette image ; ici, les autres.
static func poser(lg: LigneRemontee, n: RefCounted, delta: float) -> void:
	var quoi: PackedByteArray = n.trier(lg._vehicules, lg._caches_loin, lg.point_vue, lg._vehicules_jusqua, lg._tour, delta, lg.vitesse * lg.regime() * lg.sens_marche())
	for i in range(quoi.size()):
		var q: int = quoi[i]
		if q == 0:
			continue
		if q == 1:
			lg._cacher_loin(i, true)
			continue
		if q == 5:
			if i < lg._s_magasin.size():
				lg._s_magasin[i] = -1.0
			continue
		var v: VehiculeRemontee = lg._vehicules[i][0]
		var revient: bool = q > 8
		if revient:
			lg._cacher_loin(i, false)
			q -= 8
		lg._corps_proche = q == 4
		if q == 2:
			if i < lg._s_magasin.size():
				lg._s_magasin[i] = -1.0
			if revient and v.meca_perche != null:
				PercheMeca.oublier(v)
			var dt0: float = lg._dt
			lg._dt = 4.0 * dt0
			lg._placer(i)
			lg._dt = dt0
			v.marche_loin = lg._marche(i)
			continue
		v.marche_loin = Vector3.ZERO
		if not lg._range_au_magasin(i):
			lg._placer(i)
