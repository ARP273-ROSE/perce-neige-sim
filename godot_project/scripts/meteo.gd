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
## Conditions du moment : température (°C), vent moyen et rafales (m/s), direction d'où il vient (°), nuages (0..1),
## neige (cm/h), visibilité (m), code WMO, humidité relative « hr » (%, enneigement de culture : température humide ;
## grand beau 55 %, jour de neige 95 % : ESTIMÉ), source (« réelle hh:mm », « grand beau », …)
static var cond: Dictionary = {}
static var _reel: Dictionary = {}               # dernier relevé réel (vide : jamais reçu)
static var _charge: bool = false

var _http: HTTPRequest = null
var _t: float = 0.0


static func _init_une_fois() -> void:
	if _charge:
		return
	_charge = true
	var c: ConfigFile = ConfigFile.new()
	if c.load(FICHIER) == OK:
		var m: String = String(c.get_value("meteo", "mode", "reelle"))
		if m in MODES:
			mode = m
	var force: bool = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--meteo="):
			var m2: String = a.substr(8)
			if m2 in MODES:
				mode = m2
				force = true
	if DisplayServer.get_name() == "headless" and not force:
		actif = false
	_calculer()


static func choisir(m: String) -> void:
	_init_une_fois()
	if not m in MODES:
		return
	mode = m
	var c: ConfigFile = ConfigFile.new()
	c.set_value("meteo", "mode", mode)
	c.save(FICHIER)
	_calculer()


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


## Vent au sol (m/s, vers où il souffle) à l'instant t : vent moyen et rafales du moment, en sommes de sinus (sans
## hasard : mêmes images d'une partie à l'autre) ; la direction flotte de ±15°.
## `altitude` : celle où l'on est (défaut : celle de la vue).
static func vent_monde(t: float, altitude: float = altitude_vue) -> Vector3:
	_init_une_fois()
	var v0: float = a_altitude("vent", altitude)
	var g: float = maxf(a_altitude("rafales", altitude, v0), v0)
	var v: float = v0 * (1.0 + 0.25 * sin(0.13 * t)) + (g - v0) * (0.55 * maxf(sin(0.71 * t + 1.0), 0.0)
		+ 0.45 * maxf(sin(1.9 * t + 2.0), 0.0))
	# « vient du » nord (0°) : souffle vers le sud (+z) ; repère du jeu : x vers l'est, −z vers le nord
	var vers: float = deg_to_rad(a_altitude("dir", altitude) + 180.0 + 15.0 * sin(0.021 * t))
	return Vector3(sin(vers), 0.0, -cos(vers)) * maxf(v, 0.0)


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
static func densite_voile() -> float:
	var v: float = visibilite()
	return 0.0 if v >= VIS_CLAIR else DENSITE_VIS / v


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
