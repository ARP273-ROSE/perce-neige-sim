extends RefCounted
## Funitel à VA-ET-VIENT : deux trains de une à trois cabines à pinces qui restent serrées, un par voie. Un seul mouvement
## de câble les mène l'un vers le haut, l'autre vers le bas ; ils se croisent au milieu, s'arrêtent à quai, les portes
## s'ouvrent, puis le câble repart DANS L'AUTRE SENS : chaque train recule par où il est venu. Ni contour, ni lanceur, ni
## rail d'ouverture. (Funitels débrayables : cabines en boucle, espacées, pinces ouvertes en gare — LigneRemontee.)
## Réglage de ligne : « pulse » : {"va_et_vient": true, "groupe": cabines par train, "ecart": m, "arret": s, "acc": m/s²}.
##
## État (LigneRemontee.nav) : u, chemin fait depuis la gare aval par le train 0 (0 à d) ; sens (+1 : le train 0 monte) ;
## d, longueur du trajet ; k, longueur du trajet du train 1 / d ; s0, abscisses de départ des deux trains sur la boucle ;
## dec, [train, décalage dans le train] de chaque véhicule ; porte (0 à 1).

const ARRET: float = 15.0              # s à quai, portes comprises (ESTIMÉ ; prolongé pour un joueur sur le quai)
const T_PORTE: float = 1.6             # s d'ouverture ou de fermeture (ESTIMÉ)
const A_MARCHE: float = 0.5            # m/s² (ESTIMÉ)
const V_APPROCHE: float = 0.12         # m/s, derniers centimètres
const DEMI_CAISSE: float = 1.50
const RETRAIT_FOND: float = 0.6        # du bout du quai à la première caisse


## (télécabine monocâble à va-et-vient : la même marche, un seul câble par voie)
static func nom(lg: LigneRemontee) -> String:
	return "Funitel" if lg.funitel() else "Télécabine"


static func groupe(lg: LigneRemontee) -> int:
	return clampi(int(lg._pulse("groupe", 1.0)), 1, 3)


static func ecart(lg: LigneRemontee) -> float:
	return clampf(lg._pulse("ecart", 4.2), 3.4, 12.0)


## Du nez de la gare au milieu du train à quai (m) : le train au fond de la partie droite.
static func milieu_quai(lg: LigneRemontee) -> float:
	return lg.l_gare - RETRAIT_FOND - DEMI_CAISSE - (groupe(lg) - 1) * 0.5 * ecart(lg)


static func peupler(lg: LigneRemontee) -> void:
	var gr: int = groupe(lg)
	var e: float = ecart(lg)
	var q: float = milieu_quai(lg)
	var lb: float = lg.longueur_boucle
	var a: float = lg.s_gare(true, lg.longueur_zone(true) - q)
	var b: float = lg.s_gare(false, lg.longueur_zone(false) - q)
	var d: float = fposmod(lg.s_gare(false, q) - a, lb)
	var dec: Array = []
	for t in range(2):
		for j in range(gr):
			dec.append([t, (float(j) - (gr - 1) * 0.5) * e])
	lg.nav = {"u": 0.0, "sens": 1.0, "d": d, "k": fposmod(lg.s_gare(true, q) - b, lb) / maxf(d, 1.0), "s0": [a, b], "dec": dec,
		"porte": 1.0, "depart": false}
	for i in range(dec.size()):
		await lg._ajouter_vehicule(abscisse(lg, i))
		await lg._pause("véhicules")
	lg._pulse_attente = duree_arret(lg)
	lg._pulse_t_arret = 0.0


## Livrée et liaison du véhicule qui va être ajouté : une couleur par train, barres vers les voisines du même train.
static func habiller(lg: LigneRemontee, v: VehiculeRemontee) -> void:
	var i: int = lg._vehicules.size()
	if i >= (lg.nav.get("dec", []) as Array).size():
		return
	var gr: int = groupe(lg)
	if i >= gr:
		v.teinte = String(lg.reglage("livree_b", v.teinte))
	if bool((lg.reglage("pulse", {}) as Dictionary).get("lie", false)):
		var j: int = i % gr
		v.lien = Vector2(ecart(lg) * 0.5 if j < gr - 1 else 0.0, ecart(lg) * 0.5 if j > 0 else 0.0)


static func duree_arret(lg: LigneRemontee) -> float:
	return clampf(lg._pulse("arret", ARRET), 2.0 * T_PORTE + 2.0, 60.0)


static func abscisse(lg: LigneRemontee, i: int) -> float:
	var n: Dictionary = lg.nav
	var e: Array = (n["dec"] as Array)[i]
	var u: float = float(n["u"]) * (1.0 if int(e[0]) == 0 else float(n["k"]))
	return fposmod(float((n["s0"] as Array)[int(e[0])]) + u + float(e[1]), lg.longueur_boucle)


## Le véhicule i monte-t-il (à quai : montera-t-il au prochain départ) ?
static func monte(lg: LigneRemontee, i: int) -> bool:
	return (float(lg.nav.get("sens", 1.0)) > 0.0) == (train(lg, i) == 0)


static func train(lg: LigneRemontee, i: int) -> int:
	var dec: Array = lg.nav.get("dec", [])
	return int(dec[i][0]) if i < dec.size() else 0


## Avance les trains de `ds` m de câble (positif) dans le sens de marche.
static func avancer(lg: LigneRemontee, ds: float) -> void:
	var n: Dictionary = lg.nav
	n["u"] = clampf(float(n["u"]) + ds * float(n["sens"]), 0.0, float(n["d"]))
	for i in range(mini(lg._vehicules.size(), (n["dec"] as Array).size())):
		lg._vehicules[i][1] = abscisse(lg, i)


static func a_quai(lg: LigneRemontee) -> bool:
	return lg._pulse_attente > 0.0


static func _reste(lg: LigneRemontee) -> float:
	var n: Dictionary = lg.nav
	return float(n["d"]) - float(n["u"]) if float(n["sens"]) > 0.0 else float(n["u"])


## Vitesse du câble (m/s, positive) : à quai, portes et attente ; en route, accélération et freinage constants, arrêt
## exactement à quai. En manuel (pupitre), le train attend l'ordre de départ (depart_quai) ; à quai sans marche, les
## portes se rouvrent. Rend faux quand le câble s'arrête en route : freinage commun aux remontées (_regler_vitesse).
static func marche(lg: LigneRemontee, delta: float, cible: float) -> bool:
	var n: Dictionary = lg.nav
	if n.is_empty() or lg._vehicules.is_empty():
		return false
	if lg._pulse_attente > 0.0:
		_quai(lg, delta)
		return true
	if lg.etat != "marche":
		return false
	lg.vitesse_reelle = maxf(lg.vitesse_reelle, 0.0)
	n["porte"] = 0.0
	lg._pulse_t_trajet += delta
	var reste: float = _reste(lg)
	if reste < 0.004:
		avancer(lg, reste)
		_arriver(lg)
		lg._pulse_duree_trajet = lg._pulse_t_trajet
		lg._pulse_t_trajet = 0.0
		return true
	var a: float = lg._pulse("acc", A_MARCHE)
	var v: float = minf(cible, maxf(sqrt(2.0 * a * maxf(reste - 0.02, 0.0)), V_APPROCHE))
	# (monocâble : le démarrage doux des autres trains de cabines)
	var a_dem: float = a if lg.funitel() else minf(a, LigneRemontee.A_DEMARRAGE_PULSE)
	lg.vitesse_reelle = move_toward(lg.vitesse_reelle, v, a_dem * delta) if v > lg.vitesse_reelle else maxf(v, lg.vitesse_reelle - 2.0 * a * delta)
	if delta > 0.0:
		lg.vitesse_reelle = minf(lg.vitesse_reelle, maxf(reste / delta, 0.0))
	return true


## Trains à quai : le prochain départ se fait dans l'autre sens.
static func _arriver(lg: LigneRemontee) -> void:
	var n: Dictionary = lg.nav
	n["sens"] = -1.0 if float(n["u"]) > float(n["d"]) * 0.5 else 1.0
	n["depart"] = false
	lg.vitesse_reelle = 0.0
	lg._pulse_attente = duree_arret(lg)
	lg._pulse_t_arret = 0.0


const T_FIN: float = T_PORTE + 0.4     # s avant le départ : début de la fermeture
const T_RETENU: float = T_FIN + 0.3  # s : attente gardée par un train retenu (on y monte encore)


## À quai : ouverture, attente (joueur sur le quai, pupitre en manuel, ou trains encore à quai chez le pilote du salon),
## fermeture, départ portes fermées. Un ordre de départ ferme tout de suite.
static func _quai(lg: LigneRemontee, delta: float) -> void:
	var n: Dictionary = lg.nav
	lg.vitesse_reelle = 0.0
	if lg.etat != "marche":
		if lg.etat == "arret_normal":
			lg.etat = "arret"
		if lg.etat == "urgence":
			n["depart"] = false
		lg._pulse_attente = maxf(lg._pulse_attente, T_RETENU)
		n["porte"] = move_toward(float(n["porte"]), 1.0, delta / T_PORTE)
		return
	lg._pulse_t_arret += delta
	n["tenu"] = maxf(float(n.get("tenu", 0.0)) - delta, 0.0)
	if bool(n["depart"]):
		lg._pulse_attente = minf(lg._pulse_attente, T_FIN)
	var retenu: bool = not bool(n["depart"]) and (float(n["tenu"]) > 0.0 or lg._exploit != null and lg._exploit.mode == "manuel"
		or lg._pulse_t_arret < LigneRemontee.ARRET_PULSE_MAX and lg._joueur_quai_pulse())
	if lg._pulse_attente > T_FIN or not retenu:
		lg._pulse_attente -= delta
		if lg._pulse_attente <= T_FIN and retenu:
			lg._pulse_attente = T_RETENU
	n["porte"] = move_toward(float(n["porte"]), 1.0 if lg._pulse_attente > T_FIN else 0.0, delta / T_PORTE)
	if lg._pulse_attente <= 0.0:
		if float(n["porte"]) > 0.0:
			lg._pulse_attente = 0.05
		else:
			lg._pulse_attente = 0.0
			n["depart"] = false
			lg._pulse_t_trajet = 0.0


## Son des portes à jouer depuis le dernier appel : "ouvre" quand elles commencent à s'ouvrir, "ferme" `avance` s avant
## qu'elles soient fermées (le claquement de la prise), "" sinon.
static func son_portes(lg: LigneRemontee, avance: float) -> String:
	var n: Dictionary = lg.nav
	var p: float = porte(lg)
	var p0: float = float(n.get("porte_son", p))
	n["porte_son"] = p
	if p > p0 and not bool(n.get("ouvre_dit", false)):
		n["ouvre_dit"] = true
		n["ferme_dit"] = false
		return "ouvre"
	if p < p0 and p * T_PORTE <= avance and not bool(n.get("ferme_dit", false)):
		n["ferme_dit"] = true
		n["ouvre_dit"] = false
		return "ferme"
	return ""


## Portes du véhicule (0 fermées, 1 ouvertes) : à quai seulement, tous en même temps.
static func porte(lg: LigneRemontee) -> float:
	return float(lg.nav.get("porte", 0.0)) if a_quai(lg) or lg.nav.is_empty() else 0.0


## Le train qui est, ou qui arrivera le premier, à la gare voulue.
static func train_attendu(lg: LigneRemontee, aval: bool) -> int:
	var n: Dictionary = lg.nav
	if n.is_empty():
		return 0 if aval else 1
	# (à quai, le sens est déjà celui du départ : en gare aval se trouve le train qui va monter)
	var monte0: bool = float(n["sens"]) > 0.0
	return 0 if monte0 == (aval == a_quai(lg)) else 1


## Milieu du quai de la gare voulue (repère de la ligne, à la hauteur du câble), côté du train attendu.
static func point_quai(lg: LigneRemontee, aval: bool) -> Vector3:
	var montee: bool = train_attendu(lg, aval) == 0
	var q: float = milieu_quai(lg)
	return Vector3(lg._x_brin(montee), 0.0, q if aval else -lg.longueur_h() - q)


const V_FERMETURE: float = 0.02         # m/s publiés pendant que les portes se ferment : le départ est donné
const TENU: float = 3.0                 # s : à quai chez le pilote (il publie toutes les ½ s)


## Mode réseau : vitesse signée du câble publiée par le pilote ; à quai, ±V_FERMETURE dès que les portes se ferment.
static func vitesse_publiee(lg: LigneRemontee) -> float:
	if a_quai(lg):
		return V_FERMETURE * float(lg.nav["sens"]) if lg.etat == "marche" and lg._pulse_attente <= T_FIN else 0.0
	return lg.vitesse_reelle * float(lg.nav.get("sens", 1.0))


## Mode réseau : abscisse `s` et vitesse signée `v` du train 0 chez le pilote → notre marche, calée : mêmes arrêts à
## quai (portes ouvertes tant qu'il les tient, fermées quand il les ferme), même sens. Rend le facteur de temps à prendre.
static func recevoir(lg: LigneRemontee, s: float, v: float, a_bord: bool) -> float:
	var n: Dictionary = lg.nav
	if n.is_empty() or (n["dec"] as Array).is_empty():
		return 1.0
	var d: float = float(n["d"])
	var u: float = wrapf(s - float((n["s0"] as Array)[0]) - float((n["dec"] as Array)[0][1]), -lg.longueur_boucle * 0.5, lg.longueur_boucle * 0.5)
	if u < -lg.longueur_boucle * 0.25:
		u += lg.longueur_boucle
	u = clampf(u, 0.0, d)
	var ec: float = u - float(n["u"])
	var loin: bool = absf(ec) > (30.0 if a_bord else 6.0)
	if absf(v) <= 0.05 and minf(u, d - u) < 0.5:
		# à quai chez le pilote
		if a_quai(lg) and not loin:
			if absf(v) > 0.01:
				n["depart"] = true
			elif not bool(n["depart"]):
				n["tenu"] = TENU
		elif loin:
			n["u"] = u
			avancer(lg, 0.0)
			_arriver(lg)
			n["porte"] = 1.0
			n["tenu"] = TENU
		return 1.0
	if a_quai(lg):
		if not loin:
			if signf(v) == float(n["sens"]) and absf(v) > 0.05:
				n["depart"] = true         # (parti chez le pilote : on ferme et on suit)
			else:
				n["tenu"] = TENU           # (il arrive : on l'attend)
			return 1.0
		lg._pulse_attente = 0.0
		n["porte"] = 0.0
		n["depart"] = false
	if absf(v) > 0.05:
		n["sens"] = signf(v)
	if loin:
		n["u"] = u
		avancer(lg, 0.0)
		return 1.0
	if absf(ec) < 0.05 or lg.vitesse_reelle < 0.3:
		return 1.0
	return clampf(1.0 + ec * float(n["sens"]) / (lg.vitesse_reelle * 6.0), 0.8, 1.25)


## Ligne d'état du joueur : à bord (véhicule i) ou au quai (i = −1). "" : rien à dire.
static func texte(lg: LigneRemontee, i: int) -> String:
	var r: float = lg.pulse_reprise()
	if i >= 0:
		if lg._pulse_attente > 0.0 and lg._exploit != null and lg._exploit.mode == "manuel" and not bool(lg.nav["depart"]):
			return nom(lg) + " à va-et-vient : à quai, départ sur commande du pupitre"
		return nom(lg) + " à va-et-vient : départ dans %d s" % ceili(r) if r > 0.0 else ""
	if r > 0.0 and lg._exploit != null and lg._exploit.mode == "manuel" and not bool(lg.nav["depart"]):
		return nom(lg) + " à va-et-vient : trains à quai, départ sur commande du pupitre"
	if r > 0.0:
		return (nom(lg) + " à va-et-vient : train à quai, il attend qu'on monte — départ au plus tard dans %d s" if lg.pulse_attend_joueur()
			else nom(lg) + " à va-et-vient : un train à quai en bas, l'autre en haut — départ dans %d s") % ceili(r)
	var n: float = lg.pulse_prochain_arret()
	return nom(lg) + " à va-et-vient : prochain train à quai dans %d s" % ceili(n) if n >= 0.0 else ""


## Galets des pylônes proches recalés sur le câble (LigneRemontee._caler_galets, sans noyau C++ : 5 ms par pylône et par
## image). La flèche ne change que si un train est dans une portée voisine : un seul brin d'un seul pylône à la fois, et
## rien quand le câble autour de lui n'a pas bougé depuis son dernier calage.
static func caler_galets(lg: LigneRemontee) -> void:
	var n: Dictionary = lg.nav
	if n.is_empty() or lg._pyl.is_empty():
		return
	if not n.has("cales"):
		n["cales"] = {}
		n["cale_k"] = 0
	var faits: Dictionary = n["cales"]
	var ds: Array = []
	for e in lg._vehicules:
		var p: Vector3 = lg._point_cable(float(e[1]))[0]
		ds.append([-p.z, lg._cote(p)])
	var np: int = lg._pyl.size()
	lg._cales_vues.clear()
	var libre: bool = true
	for j in range(np * 2):
		var c: int = (int(n["cale_k"]) + j) % (np * 2)
		var k: int = c >> 1
		var montee: bool = c % 2 == 0
		var py: PyloneRemontee = lg._pyl[k][0]
		if py._paires[true].is_empty():
			continue
		if lg.vue_active and Vector2(py.position.x - lg.point_vue.x, py.position.z - lg.point_vue.z).length() > LigneRemontee.CALAGE_JUSQUA:
			continue
		if not faits.has(c) and not libre:
			continue
		lg._cales_vues[py] = true
		var d: float = float(lg._pyl[k][1])
		var d0: float = float(lg._pyl[k - 1][1]) if k > 0 else 0.0
		var d1: float = float(lg._pyl[k + 1][1]) if k < np - 1 else lg.longueur_h()
		var x: float = signf(lg._x_brin(montee))
		var pres: float = 0.0                    # place des véhicules des deux portées : change quand le câble bouge
		for e2 in ds:
			if float(e2[1]) == x and float(e2[0]) > minf(d0, d1) and float(e2[0]) < maxf(d0, d1):
				pres += 1000.0 + float(e2[0])
		if not libre or absf(float(faits.get(c, INF)) - pres) < 0.02:
			continue
		var y_t: float = py.position.y + py.hauteur_cable()
		py.caler(montee, func(z: float) -> float:
			var dp: float = lg._d_calage(py, d, z, montee)
			return lg.y_cable(dp, montee) - lg._fleche(dp, montee) - y_t)
		faits[c] = pres
		n["cale_k"] = c + 1
		libre = false
