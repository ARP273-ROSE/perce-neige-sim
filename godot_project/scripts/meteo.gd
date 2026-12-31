## Météo du domaine (29/11/2026, demande d'un utilisateur : « affiche en permanence l'heure réelle, l'heure du jeu et la
## météo réelle, et simule tout avec, avec l'option d'un grand beau temps, d'un jour de neige et de la météo réelle »).
## Trois modes, gardés dans user://meteo.cfg (et --meteo=reelle|beau|neige en ligne de commande) :
##   - « reelle » : les conditions du moment à Tignes (2 100 m), relevées toutes les 15 min auprès d'Open-Meteo
##     (service libre, sans clé ; la requête ne porte que les coordonnées du domaine) ; hors ligne : grand beau ;
##   - « beau »   : grand beau, ciel bleu, vent faible ;
##   - « neige »  : jour de neige, ciel couvert, visibilité réduite, flocons, vent soutenu à rafales.
## Ce qui en dépend : le vent des remontées (LigneRemontee.vent_monde : balancement des véhicules et souffle à bord),
## le ciel, le soleil et le brouillard (Main._maj_jour : Meteo.modifier_etat ; Main : visibilite), les flocons autour de la caméra
## (MeteoNeige), et le bandeau permanent du HUD (Meteo.bandeau).
## Bancs sans écran : vent d'avant (6 m/s de nord-ouest à rafales, sans hasard) et aucun effet visuel, sauf --meteo.
class_name Meteo
extends Node

const FICHIER: String = "user://meteo.cfg"
## Bulletin au point météo de la station (DonneesStation, table LIEU) ; "" si la station n'en donne pas.
const SERVICE: String = "https://api.open-meteo.com/v1/forecast"
const DEMANDE: String = "&current=temperature_2m,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,wind_gusts_10m,snowfall,visibility,relative_humidity_2m" \
	+ "&wind_speed_unit=ms&timezone="


## Points relevés : [[latitude, longitude, altitude]…] — le point de la station, puis la gare la plus haute et la plus
## basse de ses remontées (demande d'utilisateur du 25/12/2026 : « tu récupères les valeurs sur les sommets aussi ? » ;
## avant, un seul point, et la température des sommets n'était que déduite du gradient). Une gare à moins de
## ECART_POINTS m d'altitude d'un point déjà pris n'en fait pas un de plus.
const ECART_POINTS: float = 150.0


static func points() -> Array:
	var lieu: Dictionary = DonneesStation.table("LIEU")
	if lieu.is_empty():
		return []
	var out: Array = [[float(lieu["meteo_latitude"]), float(lieu["meteo_longitude"]), float(lieu["meteo_altitude"])]]
	var haut: Array = []
	var bas: Array = []
	for D in RemonteesDonnees.LIGNES:
		var pr: Array = D.get("profil", [])
		if pr.is_empty():
			continue
		var y0: float = float(D["altitude_aval"])
		var y1: float = y0 + float(pr[pr.size() - 1][1])
		for g in [[D["aval"], y0], [D["amont"], y1]]:
			var pt: Array = [float(g[0][0]), float(g[0][1]), float(g[1])]
			if haut.is_empty() or float(pt[2]) > float(haut[2]):
				haut = pt
			if bas.is_empty() or float(pt[2]) < float(bas[2]):
				bas = pt
	for c in [haut, bas]:
		if not c.is_empty() and out.all(func(o: Array) -> bool: return absf(float(o[2]) - float(c[2])) >= ECART_POINTS):
			out.append(c)
	return out


static func url() -> String:
	var pts: Array = points()
	if pts.is_empty():
		return ""
	var la: PackedStringArray = PackedStringArray()
	var lo: PackedStringArray = PackedStringArray()
	var al: PackedStringArray = PackedStringArray()
	for p in pts:
		la.append(String.num(float(p[0]), 4))
		lo.append(String.num(float(p[1]), 4))
		al.append(String.num(float(p[2]), 0))
	return "%s?latitude=%s&longitude=%s&elevation=%s%s%s" % [SERVICE, ",".join(la), ",".join(lo), ",".join(al), DEMANDE,
		String(DonneesStation.table("LIEU")["fuseau"]).uri_encode()]

const PERIODE_S: float = 900.0
## Taille au-delà de laquelle la réponse du service météo est refusée (octets).
const REPONSE_MAX: int = 65536
## Densité du brouillard × visibilité : 1 % de contraste à la visibilité (e^-4,6)
const DENSITE_VIS: float = 4.6
## Visibilité par temps clair (m, ESTIMÉ) : l'air sec d'hiver en montagne porte à plus de 100 km ; le service météo
## plafonne sa valeur vers 24 km. À 60 km, la moitié du contraste était perdue à 9 km (essai à l'écran du 09/12/2026,
## Aiguilles Rouges vues des Grands Montets dans une brume blanche) ; à 120 km il en reste les trois quarts.
const VIS_CLAIR: float = 120000.0
const MODES: Array = ["reelle", "beau", "neige"]
const LIBELLES: Dictionary = {"reelle": "MÉTÉO RÉELLE", "beau": "GRAND BEAU", "neige": "JOUR DE NEIGE"}

static var mode: String = "reelle"
static var actif: bool = true                   # faux : bancs sans écran (vent d'avant, pas d'effets)
## « Ignorer le vent » (demande d'utilisateur du 27/12/2026 : en météo réelle, la tempête arrêtait toutes les remontées
## et il restait bloqué) : les remontées ne sont plus ni ralenties (« vent_fort ») ni arrêtées (« tempete ») par le vent,
## relevé ou tiré au hasard (ExploitationRemontee, PannesRemontees.au_hasard). Rien d'autre ne change : le vent souffle
## toujours, balance les véhicules, pousse le skieur et les flocons, s'entend. Gardé dans user://meteo.cfg ; faux par
## défaut. Réseau : réglage local, jamais transmis — les pannes d'une ligne sont celles du joueur qui la pilote
## (ExploitationRemontee.miroir), donc c'est SON réglage qui vaut pour cette ligne, chez tous.
static var ignorer_vent: bool = false
## Conditions du moment : température (°C), vent moyen et rafales (m/s), direction d'où il vient (°), nuages (0..1),
## neige (cm/h), visibilité (m), code WMO, humidité relative « hr » (%, enneigement de culture : température humide ;
## grand beau 55 %, jour de neige 95 % : ESTIMÉ), source (« réelle hh:mm », « grand beau », …)
static var cond: Dictionary = {}
static var _reel: Dictionary = {}               # dernier relevé réel (vide : jamais reçu)
static var _charge: bool = false
## Vent imposé pour les essais : --vent=<m/s>[,<cap d'où il vient, 270 par défaut>[,<rafales, 1,4 × le vent>]]
static var vent_force: Array = []

var _http: HTTPRequest = null
var _t: float = 0.0


static func _init_une_fois() -> void:
	if _charge:
		return
	_charge = true
	table_rafales()              # (avant les fils de construction des lignes, qui la donnent au noyau)
	var c: ConfigFile = ConfigFile.new()
	if c.load(FICHIER) == OK:
		var m: String = String(c.get_value("meteo", "mode", "reelle"))
		if m in MODES:
			mode = m
		ignorer_vent = bool(c.get_value("meteo", "ignorer_vent", false))
	var force: bool = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--meteo="):
			var m2: String = a.substr(8)
			if m2 in MODES:
				mode = m2
				force = true
		elif a == "--ignorer-vent":
			ignorer_vent = true
		elif a.begins_with("--vent="):
			var vf: PackedStringArray = a.substr(7).split(",")
			vent_force = [maxf(vf[0].to_float(), 0.0), vf[1].to_float() if vf.size() > 1 else 270.0,
				maxf(vf[2].to_float(), 0.0) if vf.size() > 2 else maxf(vf[0].to_float(), 0.0) * 1.4]
	if DisplayServer.get_name() == "headless" and not force:
		actif = false
	_calculer()


static func choisir(m: String) -> void:
	_init_une_fois()
	if not m in MODES:
		return
	mode = m
	_enregistrer()
	_calculer()


static func _enregistrer() -> void:
	var c: ConfigFile = ConfigFile.new()
	c.set_value("meteo", "mode", mode)
	c.set_value("meteo", "ignorer_vent", ignorer_vent)
	c.save(FICHIER)


static func choisir_ignorer_vent(oui: bool) -> void:
	_init_une_fois()
	ignorer_vent = oui
	_enregistrer()


## Mode pris sans l'enregistrer (réseau : celui de l'hôte).
static func prendre(m: String) -> void:
	_init_une_fois()
	if m in MODES:
		mode = m
		_calculer()


static func _calculer() -> void:
	if mode == "neige":
		cond = {"temp": -6.0, "vent": 7.0, "rafales": 13.0, "dir": 300.0, "nuages": 1.0, "neige": 2.0, "visibilite": 2000.0,
			"code": 73, "source": "jour de neige", "hr": 95.0}
	elif mode == "reelle" and not _reel.is_empty():
		cond = _reel.duplicate()
	else:
		cond = {"temp": -3.0, "vent": 2.5, "rafales": 4.5, "dir": 310.0, "nuages": 0.0, "neige": 0.0, "visibilite": VIS_CLAIR,
			"code": 0, "hr": 55.0, "source": "grand beau" if mode == "beau" else "réelle : en attente (grand beau)"}
	if not vent_force.is_empty():
		cond["vent"] = vent_force[0]
		cond["dir"] = vent_force[1]
		cond["rafales"] = maxf(vent_force[2], vent_force[0])
		for e in cond.get("etages", []):
			for n in ["vent", "dir", "rafales"]:
				e[n] = cond[n]


func _ready() -> void:
	name = "Meteo"
	_init_une_fois()
	if not actif:
		set_process(false)
		return
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	# (la réponse du service fait un kilo-octet : au-delà de REPONSE_MAX elle est abandonnée, pas gardée en mémoire)
	_http.body_size_limit = REPONSE_MAX
	_http.max_redirects = 2
	add_child(_http)
	_http.request_completed.connect(_recu)
	_demander()


func _process(delta: float) -> void:
	_maj_vent_vue(delta)
	_t += delta
	if _t >= PERIODE_S:
		_t = 0.0
		_demander()


func _demander() -> void:
	if _http == null or _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	if url() == "":
		return
	_http.request(url(), PackedStringArray(["User-Agent: cimes"]))


func _recu(result: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	if lire(JSON.parse_string(corps.get_string_from_utf8())) and mode == "reelle":
		_calculer()


## Réponse du service : un relevé par point demandé (un objet seul s'il n'y en a qu'un). Vrai si elle est lisible.
static func lire(j: Variant) -> bool:
	var liste: Array = j if j is Array else [j]
	var etages: Array = []
	for r in liste.slice(0, 3):
		if not (r is Dictionary) or not ((r as Dictionary).get("current") is Dictionary):
			return false
		var c: Dictionary = _conditions(r["current"])
		c["alt"] = float((r as Dictionary).get("elevation", NAN))
		if is_nan(float(c["alt"])):
			return false
		etages.append(c)
	if etages.is_empty():
		return false
	_reel = (etages[0] as Dictionary).duplicate()
	etages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["alt"]) < float(b["alt"]))
	_reel["etages"] = etages
	return true


static func _conditions(c: Dictionary) -> Dictionary:
	var heure: String = String(c.get("time", ""))
	heure = heure.substr(heure.length() - 5) if heure.length() >= 5 else heure
	var o: Dictionary = {"temp": float(c.get("temperature_2m", 0.0)), "vent": float(c.get("wind_speed_10m", 0.0)),
		"rafales": maxf(float(c.get("wind_gusts_10m", 0.0)), float(c.get("wind_speed_10m", 0.0))),
		"dir": float(c.get("wind_direction_10m", 0.0)), "nuages": clampf(float(c.get("cloud_cover", 0.0)) / 100.0, 0.0, 1.0),
		# (la visibilité des modèles plafonne vers 24 km : au-delà de 20 km relevés, c'est l'air clair — 60 km)
		"neige": float(c.get("snowfall", 0.0)), "visibilite": _vis_relevee(float(c.get("visibility", 50000.0))),
		"code": int(c.get("weather_code", 0)), "source": "réelle %s" % heure,
		"hr": clampf(float(c.get("relative_humidity_2m", 80.0)), 1.0, 100.0)}
	# (des flocons sans cumul : codes WMO 71-77 et 85-86, neige faible)
	var wmo: int = int(o["code"])
	if float(o["neige"]) <= 0.0 and ((wmo >= 71 and wmo <= 77) or wmo == 85 or wmo == 86):
		o["neige"] = 0.3 if wmo in [71, 77, 85] else 1.0
	return o


## Condition `nom` (vent, rafales, nuages, neige, visibilite, hr…) à cette altitude : entre deux relevés, à proportion de
## l'altitude ; au-delà du plus haut ou du plus bas, sa valeur. Sans relevés étagés (beau, neige, hors ligne) : la même partout.
static func a_altitude(nom: String, altitude: float, defaut: float = 0.0) -> float:
	var x: float = _a_altitude(nom, altitude, defaut)
	if coup_vent > 0.0 and _souffle_vif() and (nom == "rafales" or nom == "vent"):
		x += coup_vent * (1.0 if nom == "rafales" else 0.6)
	return x


## Coup de vent passager sur tout le domaine (m/s ajoutés aux rafales ; 0,6 fois autant au vent moyen, ESTIMÉ) : cause
## posée par PhysiquePannes quand on demande « vent fort » au pupitre. Rafale isolée là où est la vue : même origine.
static var coup_vent: float = 0.0
static var rafale_vue: Vector3 = Vector3.ZERO
## Dernière pose (ms) : la ligne qui les a posés est mise au repos quand on s'en éloigne ; ils s'éteignent alors seuls.
static var t_souffle: int = -100000


static func _souffle_vif() -> bool:
	return Time.get_ticks_msec() - t_souffle < 2000


static func _a_altitude(nom: String, altitude: float, defaut: float = 0.0) -> float:
	_init_une_fois()
	var et: Array = cond.get("etages", [])
	if et.size() < 2 or is_nan(altitude):
		return float(cond.get(nom, defaut))
	for k in range(et.size() - 1):
		var a: Dictionary = et[k]
		var b: Dictionary = et[k + 1]
		if altitude <= float(b["alt"]) or k == et.size() - 2:
			var u: float = clampf((altitude - float(a["alt"])) / maxf(float(b["alt"]) - float(a["alt"]), 1.0), 0.0, 1.0)
			if nom == "dir":
				return fposmod(rad_to_deg(lerp_angle(deg_to_rad(float(a["dir"])), deg_to_rad(float(b["dir"])), u)), 360.0)
			return lerpf(float(a.get(nom, defaut)), float(b.get(nom, defaut)), u)
	return float(cond.get(nom, defaut))


## Altitude à laquelle les conditions sont données (celle du relevé de la station), et altitude de la vue du moment
## (posée par Main) : le bandeau affiche la température à cette altitude.
static var altitude_vue: float = NAN


static func altitude_reference() -> float:
	var lieu: Dictionary = DonneesStation.table("LIEU")
	return float(lieu.get("meteo_altitude", NAN)) if not lieu.is_empty() else NAN


## Gradient de température (°C par mètre) : air sec par beau temps, air saturé sous les nuages ou la neige.
static func gradient() -> float:
	_init_une_fois()
	return -0.0055 if float(cond.get("nuages", 0.0)) > 0.75 or float(cond.get("neige", 0.0)) > 0.05 else -0.0065


## Température (°C) à cette altitude : celle du relevé, corrigée du gradient (retour d'utilisateur du 07/12/2026 :
## « la température a l'air fixe alors qu'elle varie avec l'altitude »). Écart d'altitude borné à ±3 000 m.
static func temperature_a(altitude: float) -> float:
	_init_une_fois()
	var et: Array = cond.get("etages", [])
	if et.size() >= 2 and not is_nan(altitude):
		# (relevés à plusieurs altitudes : entre eux, la vraie variation, inversion comprise ; au-delà, le gradient)
		var bord: float = clampf(altitude, float(et[0]["alt"]), float(et[et.size() - 1]["alt"]))
		return a_altitude("temp", altitude) + gradient() * clampf(altitude - bord, -3000.0, 3000.0)
	var t0: float = float(cond.get("temp", 0.0))
	var ref: float = altitude_reference()
	if is_nan(ref) or is_nan(altitude):
		return t0
	return t0 + gradient() * clampf(altitude - ref, -3000.0, 3000.0)


## Température ressentie (°C) dans un air à `temp` °C qui passe à `v_air` m/s (indice de refroidissement éolien,
## valable sous 10 °C et au-dessus de 4,8 km/h ; hors de là : la température elle-même).
static func ressenti(temp: float, v_air: float) -> float:
	var kmh: float = v_air * 3.6
	if temp > 10.0 or kmh < 4.8:
		return temp
	var p: float = pow(kmh, 0.16)
	return minf(temp, 13.12 + 0.6215 * temp - 11.37 * p + 0.3965 * temp * p)


## Masse volumique de l'air (kg/m³) à cette altitude : gaz parfait ρ = p / (R·T), R = 287,05 J/(kg·K) (air sec),
## p = 101 325 · (1 − 2,25577e-5 · h)^5,25588 Pa (atmosphère type OACI, troposphère), T = température du moment à cette
## altitude (temperature_a) + 273,15. Repères : 1,225 au niveau de la mer à 15 °C ; ~1,03 à 2 000 m à −3 °C ; ~0,86 à
## 3 500 m à −13 °C. Altitude inconnue (NAN) : RHO_REF.
const RHO_REF: float = 1.0               # kg/m³ : la valeur fixe d'avant le 27/12/2026 (≈ 2 300 m à −3 °C)
static func rho(altitude: float) -> float:
	if is_nan(altitude):
		return RHO_REF
	var h: float = clampf(altitude, -500.0, 9000.0)
	var p: float = 101325.0 * pow(1.0 - 2.25577e-5 * h, 5.25588)
	return p / (287.05 * (clampf(temperature_a(h), -60.0, 45.0) + 273.15))


## Vent à hauteur d'homme, pour le skieur : le relevé est celui de 10 m (norme des stations et d'Open-Meteo,
## wind_speed_10m) ; profil logarithmique de la couche de surface u(z) = u(10) · ln(z / z0) / ln(10 / z0), à z = 1 m
## au-dessus d'une neige de rugosité z0 = 3 mm (ESTIMÉ : neige damée ou ventée 0,2 à 5 mm selon les auteurs) :
## ln(333) / ln(3333) = 0,72. Les véhicules des remontées, vers 10 m du sol, prennent le relevé tel quel.
## Bancs sans écran (Meteo.actif faux) : air calme pour le skieur, comme avant (bancs de glisse répétables).
## L'abri de la forêt et du relief n'est pas modélisé ; celui des gares et des tunnels, oui (dehors).
const K_SOL: float = 0.72
## Le joueur est dehors (posé par Main à chaque image, comme pour les flocons) ; à l'abri (gare, tunnel) : pas de vent.
static var dehors: bool = true
static func vent_sol(t: float, altitude: float) -> Vector3:
	_init_une_fois()
	if not actif or not dehors or not LigneRemontee.vent_actif:
		return Vector3.ZERO
	return vent_monde(t, altitude) * K_SOL


## Rafales (27/12/2026) : turbulence à large bande au lieu de deux sinus. L'ancienne raie à 1,9 rad/s tombait sur la
## pulsation propre d'un siège (1,8 rad/s) et le faisait résonner. Spectre longitudinal de Kaimal et al. (1972,
## J. Royal Met. Soc. 98), couche de surface neutre : n·S(n)/u*² = 105·f / (1 + 33·f)^(5/3), f = n·z/U ; pris une
## fois pour toutes à z = 10 m et U = U_SPECTRE (ESTIMÉ : le spectre glisse vers l'aigu quand le vent forcit).
## Synthèse : N_RAIES sinus d'amplitude √(2·S·Δn), fréquences de 1/T_RAFALES à N_MAX_HZ en progression géométrique,
## arrondies aux multiples de 1/T_RAFALES (table qui se referme sur elle-même), phases tirées d'une graine fixe (mêmes
## images d'une partie à l'autre). Échelle : la plus forte moyenne sur 3 s vaut 1 (définition de la rafale, OMM n° 8),
## donc vent = moyen + (rafales − moyen) × rafale(t) ; moyenne nulle : le vent moyen est celui du relevé.
const T_RAFALES: float = 1024.0          # s
const PAS_RAFALES: float = 0.125         # s
const N_RAIES: int = 72
const N_MAX_HZ: float = 1.0
const U_SPECTRE: float = 12.0            # m/s
static var _rafales: PackedFloat32Array = PackedFloat32Array()


static func table_rafales() -> PackedFloat32Array:
	if not _rafales.is_empty():
		return _rafales
	var n: int = roundi(T_RAFALES / PAS_RAFALES)
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(n)
	var g: RandomNumberGenerator = RandomNumberGenerator.new()
	g.seed = 19720
	var q: float = pow(N_MAX_HZ * T_RAFALES, 1.0 / (N_RAIES - 1))
	var vus: Dictionary = {}
	for i in range(N_RAIES):
		var k: int = roundi(pow(q, i))
		while vus.has(k):
			k += 1                   # (graves : une raie par multiple)
		vus[k] = true
	var ks: Array = vus.keys()
	for i in range(ks.size()):
		var k: int = ks[i]
		var bas: float = float(ks[i - 1] + k) * 0.5 if i > 0 else 0.5
		var haut: float = float(ks[i + 1] + k) * 0.5 if i < ks.size() - 1 else float(k) + 0.5
		var f: float = float(k) / T_RAFALES * 10.0 / U_SPECTRE
		var a: float = sqrt(2.0 * 105.0 * f / pow(1.0 + 33.0 * f, 5.0 / 3.0) / float(k) * (haut - bas))
		# (sinus par récurrence : trois opérations par point, la table entière se remplit en quelques centièmes de s)
		var w: float = TAU * float(k) / float(n)
		var ph: float = g.randf() * TAU
		var c: float = 2.0 * cos(w)
		var x0: float = a * sin(ph - w)
		var x1: float = a * sin(ph)
		for j in range(n):
			t[j] += x1
			var x2: float = c * x1 - x0
			x0 = x1
			x1 = x2
	# (échelle : plus forte moyenne glissante sur 3 s)
	var m: int = roundi(3.0 / PAS_RAFALES)
	var s: float = 0.0
	for j in range(m):
		s += t[j]
	var pic: float = s
	for j in range(n):
		s += t[(j + m) % n] - t[j]
		pic = maxf(pic, s)
	var e: float = float(m) / pic
	for j in range(n):
		t[j] *= e
	_rafales = t
	return _rafales


## Rafale à l'instant t : 0 en moyenne, 1 à la plus forte (moyenne sur 3 s).
static func rafale(t: float) -> float:
	var tab: PackedFloat32Array = _rafales if not _rafales.is_empty() else table_rafales()
	var x: float = fposmod(t, T_RAFALES) / PAS_RAFALES
	var i: int = int(x)
	var n: int = tab.size()
	return lerpf(tab[i % n], tab[(i + 1) % n], x - i)


## Les rafales voyagent avec le vent moyen (turbulence figée de Taylor) : en un point `pos` (monde), on reçoit à t ce qui
## passait à l'origine à t − pos·AVANCE. Vecteur en s/m, du vent moyen au point météo (le même partout et sans le
## flottement de la direction : sinon le retard, à des kilomètres de l'origine, courrait plus vite que le temps).
static func avance_rafales() -> Vector3:
	_init_une_fois()
	var vers: float = deg_to_rad(float(cond.get("dir", 0.0)) + 180.0)
	return Vector3(sin(vers), 0.0, -cos(vers)) / maxf(float(cond.get("vent", 0.0)), 3.0)


## Vent à 10 m du sol sans les rafales : [direction où il souffle (unitaire, flotte de ±15°), moyen, rafales − moyen].
static func vent_moyen(t: float, altitude: float) -> Array:
	_init_une_fois()
	var v0: float = a_altitude("vent", altitude)
	# « vient du » nord (0°) : souffle vers le sud (+z) ; repère du jeu : x vers l'est, −z vers le nord
	var vers: float = deg_to_rad(a_altitude("dir", altitude) + 180.0 + 15.0 * sin(TAU * 7.0 / 2048.0 * t))
	return [Vector3(sin(vers), 0.0, -cos(vers)), v0, maxf(a_altitude("rafales", altitude, v0) - v0, 0.0)]


## Vent (m/s, vers où il souffle) à l'instant t : vent moyen et rafales du moment, sans hasard (mêmes images d'une
## partie à l'autre) ; la direction flotte de ±15°. `altitude` : celle où l'on est (défaut : celle de la vue).
static func vent_monde(t: float, altitude: float = altitude_vue) -> Vector3:
	var m: Array = vent_moyen(t, altitude)
	return (m[0] as Vector3) * maxf(float(m[1]) + float(m[2]) * rafale(t), 0.0) + (rafale_vue if rafale_vue != Vector3.ZERO and _souffle_vif() else Vector3.ZERO)


## Le même, là où est `pos` (monde) : les rafales y arrivent avec le vent moyen (avance_rafales), comme aux véhicules des
## lignes (LigneRemontee._maj_vent).
static func vent_lieu(t: float, pos: Vector3) -> Vector3:
	var m: Array = vent_moyen(t, pos.y)
	return (m[0] as Vector3) * maxf(float(m[1]) + float(m[2]) * rafale(t - pos.dot(avance_rafales())), 0.0)


## Heure du vent (s) : celle du système, la même chez tous les joueurs (avant le 30/12/2026, le temps depuis le lancement :
## chacun avait ses rafales). Ramenée à 65 536 s, multiple des périodes de vent_moyen et de la table des rafales.
static var _dec_horloge: float = -1.0
static func horloge() -> float:
	var t: float = Time.get_ticks_msec() / 1000.0
	if _dec_horloge < 0.0:
		_dec_horloge = fposmod(Time.get_unix_time_from_system() - t, 65536.0)
	return t + _dec_horloge


## Ciel, soleil, brouillard : l'état du jour (CycleJour.etat) voilé par les nuages. Ciel couvert : soleil direct
## éteint à 80 %, ciel gris à la luminosité du moment, lueur du couchant effacée, pas d'étoiles.
static func modifier_etat(e: Dictionary) -> void:
	_init_une_fois()
	if not actif:
		return
	var n: float = clampf(a_altitude("nuages", altitude_vue), 0.0, 1.0)
	if n <= 0.01:
		return
	var k: float = n * n * (3.0 - 2.0 * n)
	e["energie_soleil"] = float(e["energie_soleil"]) * (1.0 - 0.8 * k)
	e["k_soleil"] = float(e["k_soleil"]) * (1.0 - 0.8 * k)
	# (gris de la couche nuageuse à la luminosité de l'horizon du moment : un ciel couvert est clair et uniforme)
	var hz: Color = e["ciel_horizon"]
	var lum: float = minf((hz.r * 0.3 + hz.g * 0.59 + hz.b * 0.11) * 1.15, 1.0)
	var gris: Color = Color(0.80, 0.82, 0.86) * lum
	e["ciel_haut"] = (e["ciel_haut"] as Color).lerp(gris * 0.92, k)
	e["ciel_horizon"] = hz.lerp(gris, k)
	e["lueur"] = (e["lueur"] as Color) * (1.0 - k)
	e["nuit"] = float(e["nuit"]) * (1.0 - 0.95 * k)


## Couverture nuageuse lissée (0..1) pour le ciel ; 0 sans météo (bancs).
static func couverture() -> float:
	_init_une_fois()
	if not actif:
		return 0.0
	var n: float = clampf(a_altitude("nuages", altitude_vue), 0.0, 1.0)
	return n * n * (3.0 - 2.0 * n)


## Visibilité du moment (m), bornée à 80 m – VIS_CLAIR.
static func _vis_relevee(v: float) -> float:
	return VIS_CLAIR if v >= 20000.0 else maxf(v, 50.0)


## Densité du voile d'air (brouillard exponentiel) : nulle par temps clair — contraste entier jusqu'à l'horizon
## (consigne de l'utilisateur, 09/12/2026 : « laisse le contraste à fond ») ; sinon 1 % de contraste à la visibilité.
## Neige qui tombe et vent fort : la neige soulevée s'y ajoute (densite_chasse).
static func densite_voile() -> float:
	var v: float = visibilite()
	return (0.0 if v >= VIS_CLAIR else DENSITE_VIS / v) + densite_chasse()


## Neige soufflée (27/12/2026). Vent à 10 m où la neige sèche commence à partir, selon sa température (°C) : Li et
## Pomeroy 1997 (J. Appl. Meteorol. 36), moyenne de seize stations : 9,43 + 0,18·T + 0,0033·T² (7,7 m/s à −15 °C, 8,5 à
## −6 °C) ; neige humide (0 °C et plus) : 9,9 m/s. Altitude inconnue : la température au point météo.
static func seuil_transport(temp: float) -> float:
	if temp >= 0.0:
		return 9.9
	var t: float = maxf(temp, -27.0)
	return 9.43 + 0.18 * t + 0.0033 * t * t


## Flux de neige soufflée, sans unité : q = ((U − U_seuil) / 12)³, donc 1 pour 12 m/s d'excès, vers 20 m/s de vent à 10 m
## (loi en cube de l'excès, ESTIMÉ ; les flux mesurés croissent comme U³ à U⁴). 0,02 à 12 m/s, 0,25 à 16, 6 à 30.
static func flux_neige(u: float, temp: float) -> float:
	return pow(maxf(u - seuil_transport(temp), 0.0) / 12.0, 3.0)


## Extinction ajoutée à hauteur d'homme par la neige soulevée (1/m) : K_CHASSE · q · intensité de la neige qui tombe.
## K_CHASSE calé sur la définition du blizzard (400 m de visibilité à 56 km/h, soit 15,6 m/s) — ESTIMÉ : 100 m à 20 m/s ; plafond :
## 40 m de visibilité. Sans neige qui tombe, la neige court au ras du sol (NeigeSoufflee) et l'air reste clair.
const K_CHASSE: float = 0.055
const VIS_CHASSE_MIN: float = 40.0
static var u_vue: float = 0.0                   # vent à 10 m là où est la vue, lissé sur 4 s (posé par _maj_vent_vue)
static func densite_chasse() -> float:
	if not actif or u_vue <= 7.0:
		return 0.0
	return minf(K_CHASSE * flux_neige(u_vue, temperature_a(altitude_vue)) * flocons(), DENSITE_VIS / VIS_CHASSE_MIN)


## Vent donné aux nuanceurs (pn_vent : direction x et z, vitesse à 10 m du moment, chemin de l'air en m) et à la brume.
## Le chemin est la somme de vitesse × temps : les voiles de neige accélèrent dans la rafale sans sauter.
static var chemin_air: float = 0.0
func _maj_vent_vue(delta: float) -> void:
	# (là où est la vue, comme aux anémomètres et aux véhicules voisins)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var w: Vector3 = vent_lieu(horloge(), Vector3(cam.global_position.x, altitude_vue, cam.global_position.z)) if cam != null else vent_monde(horloge())
	var u: float = w.length()
	u_vue = lerpf(u_vue, u, 1.0 - exp(-delta / 4.0))
	chemin_air = fposmod(chemin_air + u * delta, 6000.0)
	var d: Vector3 = w / u if u > 0.01 else Vector3.ZERO
	RenderingServer.global_shader_parameter_set("pn_vent", Vector4(d.x, d.z, u, chemin_air))


static func visibilite() -> float:
	_init_une_fois()
	return clampf(a_altitude("visibilite", altitude_vue, VIS_CLAIR), 80.0, VIS_CLAIR)


## Intensité des flocons (0..1) : 2 cm/h et plus = forte.
static func flocons() -> float:
	_init_une_fois()
	if not actif:
		return 0.0
	return clampf(a_altitude("neige", altitude_vue) / 2.0, 0.0, 1.0)


## Ligne du bandeau permanent : heure réelle à Tignes, heure de jeu, météo (ASCII sûr : polices des mobiles).
static func bandeau() -> String:
	_init_une_fois()
	var tr: float = Time.get_unix_time_from_system()
	var dr: Dictionary = Time.get_datetime_dict_from_unix_time(int(tr) + HeureJeu.decalage_paris(tr))
	var dj: Dictionary = HeureJeu.maintenant()
	var s: String = "Réel %02d:%02d   Jeu %02d:%02d" % [dr["hour"], dr["minute"], dj["hour"], dj["minute"]]
	if HeureJeu.choisie and (dj["day"] != dr["day"] or dj["month"] != dr["month"]):
		s += " (%02d/%02d)" % [dj["day"], dj["month"]]
	var ciel: String = "neige" if a_altitude("neige", altitude_vue) > 0.05 else (
		"couvert" if a_altitude("nuages", altitude_vue) > 0.75 else ("nuageux" if a_altitude("nuages", altitude_vue) > 0.3 else "beau"))
	s += "   |   %s %+.0f C, vent %.0f km/h (raf. %.0f)" % [ciel, temperature_a(altitude_vue), a_altitude("vent", altitude_vue) * 3.6,
		a_altitude("rafales", altitude_vue) * 3.6]
	s += "   [%s]" % ("reelle" if mode == "reelle" else ("grand beau" if mode == "beau" else "jour de neige"))
	return s
