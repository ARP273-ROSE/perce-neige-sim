class_name PhysiquePannes
extends RefCounted
## Physique des pannes (28/12/2026, demande d'utilisateur : « quand tu balances des pannes de temps en temps, il faut que
## ce soit réaliste ; tu m'as mis un balancement excessif mais la cabine ne bougeait pas du tout »). Règle : l'état
## physique d'abord, la panne ensuite. Une par exploitation (ExploitationRemontee.phys).
##
## FICHES dit, pour chaque panne de PannesRemontees.P, sa cause, son effet dans le jeu, et comment elle sort :
##   « mesure »    : une grandeur simulée passe son seuil → la panne sort ; elle ne finit que lorsque la grandeur est
##                   revenue de l'autre côté de « retour » (hystérésis). Tirer la panne au hasard ou au pupitre pose la
##                   CAUSE (imposer), jamais le message : si la grandeur n'atteint pas son seuil, il n'y a pas de panne ;
##   « evenement » : un fait ponctuel (une personne, un contact qui s'ouvre) ; l'effet est l'arrêt de la ligne ;
## naturelle : surveillée en permanence, sans cause posée (vent, balancement, orage, tension du câble, freinage).
## Audit complet, sources et valeurs ESTIMÉES : docs/PANNES.md.

## Balancement : le guide STRMTG RM2 v3 (A3-7.2.1.4 et 7.2.1.5) dimensionne le gabarit pour 0,20 rad en travers et
## 0,34 rad en long ; la surveillance ralentit avant, aux trois quarts (ESTIMÉ), et lâche à la moitié du seuil (ESTIMÉ).
## Sièges : écart à leur équilibre sous la charge (un passager seul au bout penche déjà le siège de plusieurs degrés).
const SEUIL_TRAVERS: float = 0.15
const SEUIL_LONG: float = 0.255
const RETOUR_BALANCEMENT: float = 0.5
const T_ASSISE: float = 15.0               # s après la gare (ou avant) sans mesure en travers sur un siège — ESTIMÉ
const T_ACCALMIE: float = 45.0             # s sous le seuil de retour avant de lever une consigne de vent — ESTIMÉ
const RETOUR_VENT: float = 0.9             # ESTIMÉ
const T_CAUSE_MAX: float = 90.0            # s : une cause qui ne mène à rien est oubliée
const PORTEE_CABINE: float = 105.0         # m de la vue : au-delà de 120 m le jeu ne calcule plus le pendule

const FICHES: Dictionary = {
	"vent_fort": {"type": "mesure", "naturelle": true, "u": "km/h", "cause": "rafales au-dessus du seuil de ralentissement", "effet": "petite vitesse tant que le vent dure"},
	"tempete": {"type": "mesure", "naturelle": true, "u": "km/h", "cause": "rafales au-dessus du seuil d'arrêt", "effet": "arrêt tant que le vent dure"},
	"balancement": {"type": "mesure", "naturelle": true, "u": "°", "cause": "rafale de travers, freinage, ou passagers qui se balancent", "effet": "la cabine nommée balance pour de vrai (équation du pendule) ; petite vitesse jusqu'au calme"},
	"orage": {"type": "mesure", "naturelle": true, "u": "", "cause": "orage dans le relevé météo (code 95 et plus)", "effet": "arrêt tant que l'orage dure"},
	"pompage": {"type": "mesure", "naturelle": true, "u": "m", "cause": "freinage brusque d'une ligne chargée", "effet": "le câble ondule (onde des portées) ; avis jusqu'au calme"},
	"decel_insuffisante": {"type": "mesure", "naturelle": true, "u": "m/s²", "cause": "ligne lourde en descente que le frein de service retient mal", "effet": "le frein de poulie prend le relais"},
	"f_tension": {"type": "mesure", "naturelle": true, "u": "%", "cause": "freinage ou à-coup : la voiture tire sur le câble élastique", "effet": "la voiture oscille au bout de son câble ; avis"},
	"f_mou": {"type": "mesure", "naturelle": true, "u": "%", "cause": "freinage : la voiture qui monte rattrape son câble", "effet": "la voiture oscille au bout de son câble ; avis"},
	"survitesse": {"type": "mesure", "u": "%", "seuil": 110.0, "cause": "consigne du variateur qui dérive", "effet": "la ligne accélère vraiment, puis arrêt d'urgence"},
	"vitesse_entree": {"type": "mesure", "u": "%", "seuil": 110.0, "cause": "consigne trop haute à l'approche du quai", "effet": "la cabine arrive trop vite, puis arrêt d'urgence"},
	"devire": {"type": "mesure", "u": "m/s", "cause": "frein de service qui glisse, ligne chargée à l'arrêt", "effet": "la ligne recule vraiment, puis le frein de poulie la bloque"},
	"surchauffe": {"type": "mesure", "u": "°C", "seuil": 95.0, "retour": 88.0, "sain": 65.0, "panne": 125.0, "tau": 600.0, "marche": true, "cause": "refroidisseur d'huile arrêté", "effet": "70 % de la vitesse : l'huile cesse de chauffer"},
	"roulement_poulie": {"type": "mesure", "u": "°C", "seuil": 80.0, "retour": 70.0, "sain": 40.0, "panne": 110.0, "tau": 400.0, "marche": true, "cause": "graissage insuffisant", "effet": "moitié de la vitesse : le roulement refroidit"},
	"f_thermique": {"type": "mesure", "u": "°C", "seuil": 105.0, "retour": 95.0, "sain": 75.0, "panne": 140.0, "tau": 300.0, "marche": true, "cause": "ventilation du moteur arrêtée", "effet": "vitesse plafonnée : les bobinages refroidissent"},
	"pression_huile": {"type": "mesure", "u": "bar", "seuil": 0.8, "retour": 1.5, "sain": 2.0, "panne": 0.0, "tau": 6.0, "cause": "pompe de graissage arrêtée", "effet": "arrêt"},
	"frein_service": {"type": "mesure", "u": "%", "seuil": 80.0, "retour": 95.0, "sain": 100.0, "panne": 55.0, "tau": 5.0, "cause": "fuite au circuit du frein de service", "effet": "arrêt sur le frein de poulie"},
	"tension": {"type": "mesure", "u": "%", "seuil": 95.0, "retour": 80.0, "sain": 50.0, "panne": 105.0, "tau": 20.0, "cause": "fuite du vérin : le chariot de tension avance", "effet": "arrêt"},
	"coupure_reseau": {"type": "mesure", "u": "%", "seuil": 85.0, "retour": 95.0, "sain": 100.0, "panne": 0.0, "tau": 0.3, "cause": "coupure du réseau", "effet": "arrêt sur le frein, puis moteur de secours à 30 %"},
	"variateur": {"type": "mesure", "u": "%", "seuil": 85.0, "retour": 95.0, "sain": 100.0, "panne": 70.0, "tau": 0.2, "bref": 1.0, "cause": "creux de tension du réseau", "effet": "arrêt, réarmement"},
	"f_alim": {"type": "mesure", "u": "%", "seuil": 85.0, "retour": 95.0, "sain": 100.0, "panne": 0.0, "tau": 0.3, "cause": "perte du 400 V auxiliaire", "effet": "arrêt d'urgence, frein à manque de courant"},
	"f_rail_mouille": {"type": "mesure", "u": "mm d'eau", "seuil": 2.0, "retour": 1.0, "sain": 0.0, "panne": 5.0, "tau": 40.0, "cause": "suintement du tunnel", "effet": "vitesse plafonnée"},
	"f_inondation": {"type": "mesure", "u": "mm d'eau", "seuil": 30.0, "retour": 10.0, "sain": 0.0, "panne": 60.0, "tau": 50.0, "cause": "pompe de relevage arrêtée", "effet": "vitesse plafonnée"},
	"givre": {"type": "mesure", "u": "mm", "seuil": 4.0, "retour": 1.5, "sain": 0.0, "panne": 7.0, "tau": 60.0, "meteo": "gel", "cause": "brouillard givrant ou neige par le gel", "effet": "80 % de la vitesse (le givre lui-même n'est pas dessiné)"},
	"f_neige_voie": {"type": "evenement", "meteo": "neige", "cause": "neige qui tombe ou que le vent soulève", "effet": "vitesse plafonnée jusqu'au déneigement"},
	"f_eclairage": {"type": "evenement", "cause": "disjoncteur de l'éclairage", "effet": "le tunnel est vraiment éteint ; vitesse plafonnée"},
	"chute": {"type": "evenement", "lieu": "embarquement", "cause": "un skieur tombe", "effet": "un skieur à terre au quai de départ ; arrêt jusqu'à ce qu'il soit relevé"},
	"chute_debarquement": {"type": "evenement", "lieu": "debarquement", "cause": "un skieur tombe", "effet": "un skieur à terre au quai d'arrivée ; arrêt jusqu'à ce qu'il soit relevé"},
	"choc_vehicule": {"type": "evenement", "lieu": "embarquement", "cause": "un skieur resté sur le passage", "effet": "un skieur à terre au quai de départ ; arrêt"},
	"depassement": {"type": "evenement", "lieu": "apres_debarquement", "cause": "un skieur n'a pas débarqué à temps", "effet": "un skieur à terre après le quai ; arrêt d'urgence"},
	"usager_hors_trace": {"type": "evenement", "lieu": "piste", "cause": "un skieur lâche la perche", "effet": "un skieur à terre sur la trace ; arrêt jusqu'à ce qu'il soit parti"},
	"arret_usager": {"type": "evenement", "cause": "bouton d'arrêt appuyé par un joueur", "effet": "arrêt d'urgence d'une minute"},
	"bouton_arret": {"type": "evenement", "cause": "bouton d'arrêt appuyé en gare", "effet": "arrêt d'urgence"},
	"non_debarquement": {"type": "evenement", "cause": "passager resté assis après le quai (portique du sommet)", "effet": "arrêt d'urgence"},
	"secu_ligne": {"type": "evenement", "cause": "contact de pylône ouvert (givre, vibration)", "effet": "arrêt d'urgence, inspection"},
	"pince": {"type": "evenement", "lieu": "gare", "cause": "ressort de pince fatigué", "effet": "arrêt avant la sortie du véhicule nommé"},
	"refermeture_pince": {"type": "evenement", "lieu": "gare", "cause": "pince qui ne se referme pas assez à l'essai", "effet": "arrêt"},
	"embrayage": {"type": "evenement", "lieu": "gare", "cause": "capteur d'accouplement : pince mal posée", "effet": "arrêt d'urgence"},
	"espacement": {"type": "evenement", "cause": "capteur qui a manqué un passage", "effet": "arrêt, comptage à refaire"},
	"anticollision": {"type": "evenement", "lieu": "gare", "cause": "capteur de zone resté occupé", "effet": "arrêt"},
	"pneus_lanceur": {"type": "evenement", "cause": "courroie du lanceur rompue", "effet": "arrêt avant qu'un véhicule parte trop lentement"},
	"position_cable": {"type": "evenement", "cause": "capteur de position du câble en gare", "effet": "arrêt d'urgence"},
	"portes": {"type": "evenement", "lieu": "gare", "cause": "contact de verrouillage de porte", "effet": "arrêt, départ refusé"},
	"detection_porte_quai": {"type": "evenement", "lieu": "quai", "cause": "contact du portillon de quai", "effet": "départ refusé"},
	"pince_fixe_glisse": {"type": "evenement", "cause": "pince fixe qui glisse sur le câble", "effet": "arrêt, resserrage"},
	"enrouleur": {"type": "evenement", "cause": "ressort d'enrouleur fatigué", "effet": "avis à l'agent, sans effet sur la marche"},
	"corde_perche": {"type": "evenement", "cause": "corde de perche usée", "effet": "avis à l'agent, sans effet sur la marche"},
	"magasin_perches": {"type": "evenement", "cause": "perche coincée au magasin", "effet": "arrêt"},
	"fourreau_3s": {"type": "evenement", "cause": "galet de chariot abîmé", "effet": "80 % de la vitesse"},
	"f_porte": {"type": "evenement", "lieu": "quai", "cause": "capteur de porte", "effet": "départ refusé tant que les portes n'ont pas été refermées"},
	"f_frein_parking": {"type": "evenement", "lieu": "quai", "cause": "frein de parking collé", "effet": "départ refusé"},
	"f_moteur": {"type": "evenement", "cause": "un groupe moteur isolé", "effet": "vitesse plafonnée"},
	"f_comms": {"type": "evenement", "cause": "radio du tunnel coupée", "effet": "avis à l'agent, sans effet sur la marche"},
	"f_aiguillage": {"type": "evenement", "cause": "contact de position de l'évitement", "effet": "arrêt"},
	"f_obstacle": {"type": "evenement", "cause": "détecteur d'obstacle de la voie", "effet": "arrêt d'urgence, inspection"},
	"f_galet_voie": {"type": "evenement", "cause": "galet de voie grippé", "effet": "vitesse plafonnée"},
	"sortie_cable": {"type": "evenement", "cause": "câble sorti de ses galets (pupitre seulement)", "effet": "arrêt d'urgence, évacuation (le câble sorti n'est pas dessiné)"},
	"sortie_cable_tk": {"type": "evenement", "cause": "câble sorti de ses galets (pupitre seulement)", "effet": "arrêt d'urgence, évacuation à ski (le câble sorti n'est pas dessiné)"},
	"deraillement_tph": {"type": "evenement", "cause": "chariot sorti du porteur (pupitre seulement)", "effet": "arrêt d'urgence, évacuation (le chariot sorti n'est pas dessiné)"},
	"frein_porteur": {"type": "evenement", "cause": "frein de chariot serré (pupitre seulement)", "effet": "arrêt d'urgence, évacuation"},
	"f_rupture": {"type": "evenement", "cause": "rupture du tracteur (pupitre seulement)", "effet": "arrêt d'urgence, évacuation"},
	"f_frein_service": {"type": "evenement", "cause": "perte du frein de service (pupitre seulement)", "effet": "arrêt d'urgence, évacuation"},
	"f_incendie": {"type": "evenement", "cause": "détecteur de fumée (pupitre seulement)", "effet": "arrêt d'urgence, évacuation (pas de fumée dessinée)"},
	"f_desenfumage": {"type": "evenement", "cause": "détecteur de fumée, ventilation arrêtée (pupitre seulement)", "effet": "arrêt d'urgence, évacuation (pas de fumée dessinée)"},
}

var ex: WeakRef = null
var lg: LigneRemontee = null
var causes: Dictionary = {}               # id → {t, menu, reparee, …}
var valeurs: Dictionary = {}              # id → grandeur mesurée (dans l'unité de la fiche)
var derive: float = 1.0                   # survitesse : la vitesse visée est multipliée par cela
var veh: int = -1                         # cabine qui balance (panne en cours) ou visée par la cause
var cause_bal: int = 0                    # 0 : naturelle (vent, freinage), 1 : rafale locale, 2 : passagers
var angle_t: float = 0.0                  # plus grand angle en travers du moment (rad), cabine `veh`
var angle_l: float = 0.0
var t_calme_vent: float = 0.0
var t_grace: float = 0.0                  # « tout réparer » : le balancement n'est pas redéclaré tout de suite
var _bal: Dictionary = {}                 # cause du balancement en cours
var _t_mes: float = 0.0
var _crete: Array = []                    # [t, veh, |travers|, |long|] des dernières secondes
var _t: float = 0.0
var _v_prec: float = 0.0
var _a_lisse: float = 0.0
var _t_mou: float = 0.0
var _figures: Dictionary = {}             # id → Node3D
var _tunnel_avant: bool = false
var _coup: bool = false                   # le coup de vent du domaine vient de nous
var _pilotes: Array = []                  # véhicules dont on pousse le pendule


func _init(e: ExploitationRemontee) -> void:
	ex = weakref(e)
	lg = e.lg


static func fiche(id: String) -> Dictionary:
	return FICHES.get(id, {})


static func naturelle(id: String) -> bool:
	return bool(fiche(id).get("naturelle", false))


static func a_modele(id: String) -> bool:
	return fiche(id).has("tau")


# --- conditions ------------------------------------------------------------------------------------------------------

func _alt() -> float:
	return lg.global_position.y + lg.y_cable(lg.longueur_h(), true)


func rafales() -> float:
	return Meteo.a_altitude("rafales", ExploitationRemontee.Instruments.lieu(lg).y) if Meteo.actif else 0.0


## Le temps qu'il fait permet-il cette panne ?
func temps_permet(id: String) -> bool:
	match String(fiche(id).get("meteo", "")):
		"gel":
			return Meteo.actif and Meteo.temperature_a(_alt()) < 1.0 and (Meteo.a_altitude("neige", _alt()) > 0.0
				or Meteo.a_altitude("nuages", _alt()) > 0.9 and Meteo.a_altitude("hr", _alt(), 60.0) >= 90.0)
		"neige":
			return Meteo.actif and (Meteo.a_altitude("neige", _alt()) > 0.0
				or Meteo.flux_neige(rafales(), Meteo.temperature_a(_alt())) > 0.02)
	return true


## Pannes qu'aucun bouton ne peut faire naître : elles ne sortent que de la mesure.
static func mesure_seule(id: String) -> bool:
	return id in ["orage", "pompage", "decel_insuffisante", "f_tension", "f_mou"]


## Poids du tirage au hasard, selon ce que fait la ligne (0 : impossible en ce moment).
func facteur(id: String) -> float:
	if naturelle(id) and id != "balancement" or not temps_permet(id):
		return 0.0
	if id == "devire":
		return 1.0 if lg.etat == "arret" and lg.vitesse_reelle <= 0.0 and _a_charge() > 0.03 else 0.0
	var quai: bool = lg.vaetvient() and lg.get("_phase") == "quai"
	if String(fiche(id).get("lieu", "")) == "quai" or id == "portes" and lg.vaetvient():
		return 1.0 if quai else 0.0
	if lg.etat != "marche" or quai or lg.vitesse_reelle < 0.3 * lg.vitesse:
		return 0.0
	match id:
		"balancement":
			return 1.0 if not _choisir_balancement(true).is_empty() else 0.0
		"survitesse":
			return 1.0 if lg._voisines_couplees().is_empty() else 0.0
		"chute", "chute_debarquement", "choc_vehicule", "depassement", "usager_hors_trace":
			return clampf(2.0 * lg.occupation(true), 0.0, 1.5)      # (pas de skieur, pas de chute)
		"secu_ligne":
			return 1.0 + (1.0 if rafales() > 10.0 else 0.0) + (1.0 if temps_permet("givre") else 0.0)
		"coupure_reseau", "variateur":
			return 2.0 if int(Meteo.cond.get("code", 0)) >= 75 or rafales() > 14.0 else 1.0
		"f_eclairage":
			return 1.0 if Funival.tunnel_allume else 0.0
	return 1.0


## Accélération (m/s²) avec laquelle la charge ferait repartir la ligne en arrière, freins desserrés.
func _a_charge() -> float:
	if lg.vaetvient() or lg.teleski() or lg._vehicules.is_empty():
		return 0.0
	return float(lg._forces_freinage()[2]) / maxf(lg.masse_en_mouvement(), 1.0)


# --- poser une cause --------------------------------------------------------------------------------------------------

## Pose la cause de la panne `id`. Rend "" si c'est fait, sinon pourquoi c'est impossible (français, anglais).
func imposer(id: String, menu: bool) -> Array:
	var f: Dictionary = fiche(id)
	if causes.has(id):
		return ["Cause déjà en cours", "Cause already under way"]
	if not temps_permet(id):
		return ["Impossible par ce temps", "Not possible in this weather"]
	if mesure_seule(id):
		return ["Cette panne ne se commande pas : elle sort quand la mesure dépasse son seuil", "This fault cannot be forced: it comes from the measurement"]
	var c: Dictionary = {"t": 0.0, "menu": menu, "reparee": false}
	match id:
		"vent_fort", "tempete":
			if not Meteo.actif or Meteo.ignorer_vent:
				return ["Vent ignoré ou absent : réglage de la météo", "Wind ignored or absent: weather setting"]
			var s: Vector2 = ex.get_ref().seuils_vent()
			c["vise"] = maxf((s.x * 0.45 + minf(s.y, s.x * 1.4) * 0.55 if id == "vent_fort" else s.y * 1.12) - rafales(), 0.0)
		"balancement":
			c.merge(_choisir_balancement(false))
			if not c.has("veh"):
				return ["Aucune cabine chargée assez près pour le voir", "No loaded cabin close enough"]
			causes[id] = c
			_commencer_balancement(c)
			return []
		"devire":
			if _a_charge() <= 0.03:
				return ["Ligne pas assez chargée à la montée pour repartir en arrière", "Uphill load too light to roll back"]
			if lg.etat == "marche":
				lg.arreter()
				c["arretee"] = true      # (la ligne ne repart seule qu'une fois la cause finie : finie)
		"survitesse":
			if not lg._voisines_couplees().is_empty():
				return ["Impossible sur deux tronçons couplés", "Not possible on two coupled sections"]
		"vitesse_entree":
			if lg.get("_phase") != "route":
				return ["Seulement en ligne", "Only on the line"]
	if a_modele(id):
		# (au pupitre, la grandeur est déjà au seuil : la cause est ancienne ; au hasard, on la voit monter)
		var seuil: float = float(f["seuil"])
		var depart: float = lerpf(float(f["sain"]), seuil, 1.0 if menu else (0.93 if f.get("marche", false) else 0.0))
		valeurs[id] = depart
	causes[id] = c
	return []


## Répare la cause (l'agent, le mécanicien) : la grandeur revient d'elle-même.
func reparer(id: String) -> void:
	if causes.has(id):
		causes[id]["reparee"] = true
	if id in ["survitesse", "vitesse_entree"]:
		derive = 1.0
	if id == "f_eclairage" and _tunnel_avant:
		Funival.eclairer_tunnel(true)
		_tunnel_avant = false
	if _figures.has(id):
		if is_instance_valid(_figures[id]):
			(_figures[id] as Node3D).queue_free()
		_figures.erase(id)


func reparer_tout() -> void:
	for id in causes.keys() + _figures.keys():
		reparer(id)
	if _tunnel_avant:
		reparer("f_eclairage")
	causes.clear()
	valeurs.clear()
	derive = 1.0
	_finir_balancement()
	_poser_coup(0.0)
	t_grace = 60.0


## La grandeur est-elle revenue de l'autre côté de l'hystérésis ?
func revenue(id: String) -> bool:
	var f: Dictionary = fiche(id)
	if id == "balancement":
		return maxf(angle_t / SEUIL_TRAVERS, angle_l / SEUIL_LONG) < RETOUR_BALANCEMENT and _crete.size() > 10
	if id in ["vent_fort", "tempete"]:
		return t_calme_vent >= T_ACCALMIE or id == "tempete" and t_calme_arret >= T_ACCALMIE
	if id == "orage":
		return not _orage()
	if id == "pompage":
		return lg._onde_amp < ONDE_SEUIL * 0.25
	if id in ["f_tension", "f_mou"]:
		return _crete_cable() < 0.5 * float(SEUIL_CABLE[id])
	if not a_modele(id):
		return true
	var x: float = float(valeurs.get(id, f["sain"]))
	return x <= float(f["retour"]) if _monte(f) else x >= float(f["retour"])


static func _monte(f: Dictionary) -> bool:
	return float(f["panne"]) > float(f["sain"])


## Oublie une cause finie.
func finie(id: String) -> void:
	reparer(id)
	if bool((causes.get(id, {}) as Dictionary).get("arretee", false)) and lg.etat != "marche":
		ex.get_ref()._arret_panne = true
	causes.erase(id)
	valeurs.erase(id)
	if id == "balancement":
		_finir_balancement()
	elif id in ["vent_fort", "tempete"] and not causes.has("vent_fort") and not causes.has("tempete"):
		_poser_coup(0.0)


# --- mesures ----------------------------------------------------------------------------------------------------------

const PORTEE_PENDULE: float = 240.0        # m autour de la vue : un peu moins que les 250 m du noyau
const ONDE_SEUIL: float = 0.8              # m au milieu des portées — ESTIMÉ
const SEUIL_CABLE: Dictionary = {"f_tension": 35.0, "f_mou": 80.0}     # % de la tension due à la pente — ESTIMÉ
var t_calme_arret: float = 0.0
var _cretes_cable: Array = []


func _orage() -> bool:
	return Meteo.actif and int(Meteo.cond.get("code", 0)) >= 95


## Effort du câble élastique sur la voiture, en % de l'effort dû à la pente (funiculaires) : k·u / (m·g·sin).
func _effort_cable() -> float:
	if not lg is Telepherique or lg.get("_entrainement") == null:
		return 0.0
	var t: Telepherique = lg as Telepherique
	var l: float = maxf(lg.longueur_h(), 1.0)
	var pente: float = absf(lg.terrain(l) - lg.terrain(0.0))
	var r: float = 0.0
	for i in range(2):
		var m: float = t.masse_cabine(i)
		if m > 0.0:
			r = maxf(r, t.ea_tracteur() / t._longueur_brin(i) * absf(float(t._u[i])) / (m * 9.81 * maxf(sin(atan(pente / l)), 0.05)))
	return 100.0 * r


func _crete_cable() -> float:
	var m: float = 0.0
	for c in _cretes_cable:
		m = maxf(m, float(c[1]))
	return m


## Un pas : les causes agissent, les grandeurs bougent, les pannes mesurées sortent. `decide` faux (ligne pilotée par un
## autre joueur) : les causes agissent ici aussi, mais c'est lui qui déclare.
func avancer(dt: float, decide: bool) -> void:
	_t += dt
	t_grace = maxf(t_grace - dt, 0.0)
	var e: ExploitationRemontee = ex.get_ref()
	for id in causes.keys():
		var c: Dictionary = causes[id]
		c["t"] = float(c["t"]) + dt
		var f: Dictionary = fiche(id)
		if a_modele(id):
			var malade: bool = not bool(c["reparee"]) and float(c["t"]) < float(f.get("bref", INF))
			var vers: float = float(f["panne"] if malade else f["sain"])
			if f.get("marche", false):
				vers = 15.0 + (vers - 15.0) * clampf(lg.regime(), 0.0, 1.0)      # (machinerie à 15 °C : ESTIMÉ)
			valeurs[id] = lerpf(float(valeurs[id]), vers, 1.0 - exp(-dt / float(f["tau"])))
			var x: float = float(valeurs[id])
			if decide and not bool(c["reparee"]) and not e.a_panne(id) and (x >= float(f["seuil"]) - 1e-3 if _monte(f) else x <= float(f["seuil"]) + 1e-3):
				e.declarer(id)
		match id:
			"survitesse":
				_survitesse(e, c, dt, decide)
			"vitesse_entree":
				if float(c.get("ratio", 0.0)) >= 110.0 and decide and not e.a_panne(id) and not bool(c["reparee"]):
					valeurs[id] = c["ratio"]
					e.declarer(id)
				if not e.a_panne(id) and lg.get("_phase") == "quai":
					finie(id)
			"devire":
				_deviree(e, c, dt, decide)
			"vent_fort", "tempete":
				var tc: float = float(c["t"])
				# (coup de vent : monte en 20 s, tient 70 s, tombe en 40 s — ESTIMÉ)
				_poser_coup(float(c["vise"]) * smoothstep(0.0, 20.0, tc) * (1.0 - smoothstep(90.0, 130.0, tc)))
				if tc > 130.0:
					causes.erase(id)
		if causes.has(id) and not e.a_panne(id) and float(c["t"]) > T_CAUSE_MAX and not id in ["vent_fort", "tempete", "vitesse_entree"]:
			finie(id)
	if lg.v_recul > 0.0 and not causes.has("devire"):
		lg.v_recul = 0.0
	if not _bal.is_empty():
		_solliciter(dt)
	if e.suivie or not _bal.is_empty():
		_mesurer(e, dt, decide)


func _survitesse(e: ExploitationRemontee, c: Dictionary, _dt: float, decide: bool) -> void:
	if not bool(c["reparee"]):
		derive = 1.0 + 0.25 * smoothstep(0.0, 6.0, float(c["t"]))
	var pct: float = 100.0 * lg.vitesse_reelle / maxf(lg.vitesse_cran(lg.cran), 0.1)
	if e.a_panne("survitesse"):
		return
	valeurs["survitesse"] = pct
	if decide and pct >= 110.0:
		derive = 1.0
		c["reparee"] = true
		e.declarer("survitesse")


## Téléphérique : vitesse permise à l'approche du quai (appelé par Telepherique avec la vitesse de son profil).
func entree_tph(permise: float, reste: float) -> float:
	var c: Dictionary = causes.get("vitesse_entree", {})
	if c.is_empty() or bool(c["reparee"]):
		return permise
	if permise < 0.9 * lg.vitesse and permise > 1.0 and reste < 0.4 * lg.longueur_h():
		c["ratio"] = 100.0 * absf(float(lg.get("_v"))) / permise if c.has("ratio") else 100.0
		return permise * 1.25
	return permise


func _deviree(e: ExploitationRemontee, c: Dictionary, dt: float, decide: bool) -> void:
	if e.a_panne("devire") or bool(c["reparee"]):
		lg.v_recul = maxf(lg.v_recul - LigneRemontee.A_URGENCE * dt, 0.0)
		return
	if lg.vitesse_reelle > 0.0 or lg.etat == "marche":
		lg.v_recul = 0.0
		return
	# (le frein de service qui glisse ne retient plus que la moitié de la charge : ESTIMÉ)
	lg.v_recul += 0.5 * _a_charge() * dt
	valeurs["devire"] = lg.v_recul
	# (premier dispositif antidévirage : au plus 10 % de la vitesse nominale, STRMTG RM1 I.2.2.2 ; réglé ici à 5 %)
	if decide and lg.v_recul >= 0.05 * lg.vitesse:
		e.declarer("devire")


func _poser_coup(v: float) -> void:
	if v <= 0.0 and not _coup:
		return
	_coup = v > 0.0
	Meteo.coup_vent = v
	Meteo.t_souffle = Time.get_ticks_msec()


## Vent mesuré `g` contre les seuils : temps passé sous chaque seuil de retour.
func accalmie(g: float, s: Vector2, dt: float) -> void:
	t_calme_vent = t_calme_vent + dt if g < s.x * RETOUR_VENT else 0.0
	t_calme_arret = t_calme_arret + dt if g < s.y * RETOUR_VENT else 0.0
	valeurs["vent_fort"] = g * 3.6
	valeurs["tempete"] = g * 3.6


func _mesurer(e: ExploitationRemontee, dt: float, decide: bool) -> void:
	# freinage de service trop mou (STRMTG RM1, contrôle A204 : décélération insuffisante → l'autre frein)
	var v: float = lg.vitesse_reelle
	_a_lisse = lerpf(_a_lisse, (_v_prec - v) / dt, 1.0 - exp(-dt / 0.5))
	_v_prec = v
	if decide and not lg.vaetvient() and not lg.teleski():
		_t_mou = _t_mou + dt if lg.etat == "arret_normal" and v > 0.5 and _a_lisse < 0.6 * LigneRemontee.A_ARRET else 0.0
		if _t_mou > 2.0 and not e.a_panne("decel_insuffisante"):
			valeurs["decel_insuffisante"] = _a_lisse
			e.declarer("decel_insuffisante")
		if lg._onde_amp >= ONDE_SEUIL and not e.a_panne("pompage"):
			valeurs["pompage"] = lg._onde_amp
			e.declarer("pompage")
	if lg is Funival and decide:
		var x: float = _effort_cable()
		_cretes_cable.append([_t, x])
		while float(_cretes_cable[0][0]) < _t - 4.0:
			_cretes_cable.pop_front()
		for id in SEUIL_CABLE:
			if x >= float(SEUIL_CABLE[id]) and lg.get("_phase") == "route" and not e.a_panne(id):
				valeurs[id] = x
				e.declarer(id)
	if lg.teleski() or lg is Funival:
		return
	_t_mes += dt
	if _t_mes < 0.1:
		return
	_t_mes = 0.0
	# pendules : plus grand angle, dans le véhicule (seuls les véhicules proches de la vue ont un pendule calculé)
	var pire: float = 0.0
	var vi: int = -1
	var at: float = 0.0
	var al: float = 0.0
	# (siège : quelqu'un vient de s'asseoir au bord ou de se lever, il cherche son nouvel équilibre — ce n'est pas le vent)
	var pres: float = T_ASSISE * maxf(lg.vitesse, 0.5)
	var loin: float = lg.longueur_h() - pres
	# (noyau C++ : au-delà de 250 m de la vue le pendule n'est plus calculé, l'angle y reste figé à sa dernière valeur ;
	# compté quand même, il tenait la ligne à 40 % par beau temps jusqu'à la gare)
	var cam: Camera3D = lg.get_viewport().get_camera_3d() if _noyau() and lg.is_inside_tree() else null
	var vue: Vector3 = lg.to_local(cam.global_position) if cam != null else Vector3.ZERO
	for i in range(lg._vehicules.size()):
		var w: VehiculeRemontee = lg._vehicules[i][0]
		if cam != null and Vector2(w.position.x - vue.x, w.position.z - vue.z).length_squared() > PORTEE_PENDULE * PORTEE_PENDULE:
			continue
		var t: float = absf(w.psi)
		if not w.cabine:
			var z: float = -w.position.z
			t = absf(w.psi - _repos(i)) if z > pres and z < loin else 0.0
		var l: float = absf(w.phi)
		var r: float = maxf(t / SEUIL_TRAVERS, l / SEUIL_LONG)
		if r > pire and w.visible and lg.zone_vehicule(i) == "ligne":
			pire = r
			vi = i
			at = t
			al = l
	_crete.append([_t, vi, at, al])
	while float(_crete[0][0]) < _t - 5.0:
		_crete.pop_front()
	angle_t = 0.0
	angle_l = 0.0
	for c in _crete:
		angle_t = maxf(angle_t, float(c[2]))
		angle_l = maxf(angle_l, float(c[3]))
	var active: bool = e.a_panne("balancement")
	if active:
		angle_max = maxf(angle_max, maxf(at, al))
	if not decide or active or pire < 1.0 or t_grace > 0.0 or not String(e.groupe) in (PannesRemontees.P["balancement"]["g"] as Array):
		return
	if _bal.is_empty() and _t - _t_fin_bal > 15.0 or vi != veh:
		cause_bal = 0
	veh = vi
	travers = at / SEUIL_TRAVERS >= al / SEUIL_LONG
	valeurs["balancement"] = rad_to_deg(at if travers else al)
	angle_max = at if travers else al
	e.declarer("balancement")


var travers: bool = true
var angle_max: float = 0.0
var _t_fin_bal: float = -99.0


# --- balancement : la cause pousse le pendule, l'équation fait le reste -----------------------------------------------

func _pax(i: int) -> int:
	if lg is Telepherique:
		return (lg as Telepherique).passagers_cabine(i)
	return lg.passagers(i, _monte_veh(i))


func _monte_veh(i: int) -> bool:
	return lg._cote(lg._vehicules[i][0].position) == signf(lg._x_brin(true))


## Secondes avant le prochain pylône ou la gare, à la vitesse du moment.
func t_ouvrage(i: int) -> float:
	var d: float = -(lg._vehicules[i][0] as VehiculeRemontee).position.z
	var sens: float = 1.0 if _monte_veh(i) else -1.0
	if lg is Telepherique:
		sens = float(lg.get("_sens")) * (1.0 if i == 0 else -1.0)
	var m: float = (lg.longueur_h() - d) if sens > 0.0 else d
	for p in lg.pylones:
		var x: float = (float((p as Dictionary)["d"]) - d) * sens
		if x > 0.0:
			m = minf(m, x)
	return maxf(m, 0.0) / maxf(lg.vitesse_reelle, 0.5)


func _joueur_a_bord() -> int:
	var rd: Node = lg.get_parent()
	var ab: Variant = rd.get("a_bord") if rd != null else null
	return int(ab[1]) if ab is Array and (ab as Array).size() > 1 and ab[0] == lg else -1


## Une cabine et une cause plausibles, là où on peut les voir : {veh, kind} ou {}.
func _choisir_balancement(essai: bool) -> Dictionary:
	if lg.teleski() or lg is Funival or lg.funitel():
		return {}
	var cam: Camera3D = lg.get_viewport().get_camera_3d() if lg.is_inside_tree() else null
	if cam == null:
		return {}
	var moi: int = _joueur_a_bord()
	var pos: Vector3 = lg.to_local(cam.global_position)
	var bons: Array = []
	for i in range(lg._vehicules.size()):
		var w: VehiculeRemontee = lg._vehicules[i][0]
		if not w.visible or w.position.distance_to(pos) > PORTEE_CABINE or lg.zone_vehicule(i) != "ligne" or t_ouvrage(i) < 12.0:
			continue
		# (noyau C++ : un seul véhicule à charge imposée ; si le joueur est à bord d'un autre, seulement le brin montant)
		if _noyau() and moi >= 0 and i != moi and not _monte_veh(i):
			continue
		bons.append(i)
	if bons.is_empty():
		return {}
	if essai:
		return {"veh": bons[0]}
	var souffle: bool = Meteo.actif and rafales() >= 10.0      # (« ignorer le vent » : il souffle toujours)
	if moi in bons and randf() < 0.6:
		bons = [moi]
	bons.shuffle()
	if souffle and randf() < 0.6:
		return {"veh": bons[0], "kind": 1}
	for i in bons:
		if _pax(i) >= 3 and (lg._vehicules[i][0] as VehiculeRemontee).cabine:
			return {"veh": i, "kind": 2}
	return {"veh": bons[0], "kind": 1} if souffle else {}


func _commencer_balancement(c: Dictionary) -> void:
	cause_bal = int(c["kind"])
	veh = int(c["veh"])
	var w: VehiculeRemontee = lg._vehicules[veh][0]
	_bal = {"veh": veh, "kind": cause_bal, "t": 0.0, "psi": w.psi, "p0": 0.0}
	if cause_bal == 1:
		# rafale isolée « 1 − cosinus » (forme des rafales discrètes de la certification des avions, CS 25.341), portée par
		# le vent moyen, large de 2 × R_RAFALE ; pointe 1,5 fois la rafale du relevé (survitesse de crête : ESTIMÉ)
		var m: Array = Meteo.vent_moyen(Meteo.horloge(), _alt())
		var dir: Vector3 = (m[0] as Vector3).normalized()
		var u: float = maxf(float(m[1]), 4.0)
		var vv: Vector3 = Vector3.ZERO
		if w.position.distance_to(w._p_prec) < 1.0:
			vv = -lg.global_basis.z * lg.vitesse_reelle * (1.0 if _monte_veh(veh) else -1.0)
		var t_per: float = TAU * sqrt(w.longueur_pendule / 9.81)
		_bal.merge({"dir": dir, "u": u, "a": maxf(1.5 * rafales() - float(m[1]), 0.0), "duree": 1.2 * t_per,
			"p": w.global_position + vv * 5.0, "t0": 5.0 - 0.6 * t_per}, true)


const R_RAFALE: float = 45.0               # m — ESTIMÉ


## Vitesse de l'air ajoutée par la rafale locale au point `p` (monde), à l'instant de la cause.
func rafale_en(p: Vector3) -> Vector3:
	if _bal.is_empty() or int(_bal["kind"]) != 1:
		return Vector3.ZERO
	var q: Vector3 = p - (_bal["p"] as Vector3)
	var dir: Vector3 = _bal["dir"]
	var le_long: float = q.dot(dir)
	var tau: float = float(_bal["t"]) - float(_bal["t0"]) - le_long / float(_bal["u"])
	var d: float = float(_bal["duree"])
	if tau <= 0.0 or tau >= d:
		return Vector3.ZERO
	var cote2: float = maxf(q.length_squared() - le_long * le_long, 0.0)
	return dir * (0.5 * float(_bal["a"]) * (1.0 - cos(TAU * tau / d)) * exp(-cote2 / (R_RAFALE * R_RAFALE)))


## Équilibre en travers du véhicule i sous sa charge (rad), sans ce que PhysiquePannes y ajoute.
func _repos(i: int) -> float:
	var w: VehiculeRemontee = lg._vehicules[i][0]
	if not is_nan(w.psi0_joueur):
		return w.psi0_joueur
	return w.psi0_tire if not lg is Telepherique and _monte_veh(i) else 0.0


func _noyau() -> bool:
	return lg._noyau != null and lg._noyau_valide() and lg._noyau.has_method("set_charge_joueur")


## Passagers qui se balancent : ils se déplacent ensemble d'un bord à l'autre, du côté où la cabine va déjà (période
## propre). Leur poids décalé change l'équilibre du pendule de psi_charge ; à combien et de combien : ESTIMÉ.
func _decalage_passagers(w: VehiculeRemontee, i: int) -> float:
	# (télécabine : assis, ils se penchent ; 3S et téléphérique : debout, ils passent d'un pied sur l'autre)
	var n: int = mini(_pax(i), 4)
	var x: float = 0.30
	if w.famille == "cabine_tph":
		n = mini(_pax(i), 12)
		x = 0.8
	elif w.famille == "cabine_3s":
		n = mini(_pax(i), 6)
		x = 0.45
	var m: float = w.masse + OccupationRemontees.PAX_KG * _pax(i)
	return atan(OccupationRemontees.PAX_KG * n * x / (m * w.longueur_pendule))


func _solliciter(dt: float) -> void:
	_bal["t"] = float(_bal["t"]) + dt
	var t: float = float(_bal["t"])
	var pousse: Dictionary = {}
	var i0: int = int(_bal["veh"])
	if i0 >= lg._vehicules.size():
		_finir_balancement()
		return
	if int(_bal["kind"]) == 2:
		var w: VehiculeRemontee = lg._vehicules[i0][0]
		var dpsi: float = (w.psi - float(_bal["psi"])) / dt
		_bal["psi"] = w.psi
		var e: ExploitationRemontee = ex.get_ref()
		# (ils arrêtent quand l'agent les rappelle à l'ordre : 4 s après le message, ou lassés au bout d'une minute)
		if e.a_panne("balancement"):
			_bal["fin"] = float(_bal.get("fin", 0.0)) + dt
		var but: float = 0.0
		if float(_bal.get("fin", 0.0)) < 4.0 and t < 60.0 and lg.zone_vehicule(i0) == "ligne":
			but = _decalage_passagers(w, i0) * (signf(dpsi) if absf(dpsi) > 1e-4 else 1.0)
		_bal["p0"] = lerpf(float(_bal["p0"]), but, 1.0 - exp(-dt / 0.25))
		pousse[i0] = float(_bal["p0"])
		if but == 0.0 and absf(float(_bal["p0"])) < 1e-4:
			_finir_balancement()
			return
	else:
		var d: float = float(_bal["duree"])
		for i in range(lg._vehicules.size()):
			var w1: VehiculeRemontee = lg._vehicules[i][0]
			if not w1.visible or lg.zone_vehicule(i) != "ligne":
				continue
			var g: Vector3 = rafale_en(w1.global_position)
			if g == Vector3.ZERO:
				continue
			pousse[i] = _equivalent(w1, i, g)
		var cam: Camera3D = lg.get_viewport().get_camera_3d()
		var gv: Vector3 = rafale_en(cam.global_position) if cam != null else Vector3.ZERO
		Meteo.t_souffle = Time.get_ticks_msec()
		Meteo.rafale_vue = gv                       # (neige soufflée, souffle : là où est la vue)
		if not lg._champ_vent.is_empty():
			lg._vent_local += lg.global_basis.inverse() * gv      # (souffle entendu à bord ; le pendule lit le champ)
		if t > float(_bal["t0"]) + d + 2.0 * R_RAFALE / float(_bal["u"]) + 2.0:
			_finir_balancement()
			return
	_pousser(pousse)


## Rafale sur un pendule : l'accélération A que sa traînée ajoute, écrite comme le décalage d'équilibre qui donne
## exactement la même (−g/L·sin(ψ − ψ0') = −g/L·sin(ψ − ψ0) + A). Traînée quadratique dans l'air relatif, comme balancer.
func _equivalent(w: VehiculeRemontee, i: int, g: Vector3) -> float:
	var pax: int = _pax(i)
	var k: float = 0.5 * lg._rho_air * w.cxs_vent(0 if lg is Telepherique else pax).x
	var m: float = w.masse + OccupationRemontees.PAX_KG * pax
	var inv: Basis = w.transform.basis.inverse()
	var ux: float = (inv * lg.vent_en(w.position)).x
	var gx: float = (inv * (lg.global_basis.inverse() * g)).x
	var a: float = k / (m * w.longueur_pendule) * ((ux + gx) * absf(ux + gx) - ux * absf(ux)) * cos(w.psi)
	var p0: float = _repos(i)
	return w.psi - asin(clampf(sin(w.psi - p0) - a * w.longueur_pendule / 9.81, -0.9, 0.9)) - p0


## Pose les décalages d'équilibre {véhicule: rad}, par les deux chemins (script : psi_sol ; noyau C++ : ses charges).
func _pousser(pousse: Dictionary) -> void:
	for i in _pilotes:
		if not pousse.has(i) and i < lg._vehicules.size():
			(lg._vehicules[i][0] as VehiculeRemontee).psi_sol = 0.0
	_pilotes = pousse.keys()
	for i in pousse:
		(lg._vehicules[i][0] as VehiculeRemontee).psi_sol = float(pousse[i])
	if not _noyau():
		return
	var moi: int = -1
	var tires: PackedFloat32Array = PackedFloat32Array()
	for i in range(lg._vehicules.size()):
		var w: VehiculeRemontee = lg._vehicules[i][0]
		tires.append(w.psi0_tire + float(pousse.get(i, 0.0)))
		if not is_nan(w.psi0_joueur):
			moi = i
	lg._noyau.set_charges(tires)
	if moi >= 0:
		lg._noyau.set_charge_joueur(moi, (lg._vehicules[moi][0] as VehiculeRemontee).psi0_joueur + float(pousse.get(moi, 0.0)))
	else:
		var i0: int = int(_bal.get("veh", -1))
		if pousse.has(i0) and not _monte_veh(i0):
			lg._noyau.set_charge_joueur(i0, float(pousse[i0]))
		else:
			lg._noyau.set_charge_joueur(-1, 0.0)


func _finir_balancement() -> void:
	if not _bal.is_empty():
		_bal = {}
		_t_fin_bal = _t
		_pousser({})
		Meteo.rafale_vue = Vector3.ZERO
	causes.erase("balancement")


# --- événements : ce qu'on voit ---------------------------------------------------------------------------------------

## Suites visibles d'un événement déclaré : skieur à terre, véhicule nommé, tunnel éteint.
func evenement(id: String, p: Dictionary) -> void:
	if id == "f_eclairage" and Funival.tunnel_allume:
		_tunnel_avant = true
		Funival.eclairer_tunnel(false)
	var lieu: String = String(fiche(id).get("lieu", ""))
	if lieu == "gare":
		p["veh"] = _vehicule_en_gare()
	elif lieu in ["embarquement", "debarquement", "apres_debarquement", "piste"]:
		_figure(id, lieu)


func _vehicule_en_gare() -> int:
	var cam: Camera3D = lg.get_viewport().get_camera_3d() if lg.is_inside_tree() else null
	var pos: Vector3 = lg.to_local(cam.global_position) if cam != null else Vector3.ZERO
	var best: int = -1
	for i in range(lg._vehicules.size()):
		if lg.zone_vehicule(i) != "ligne" and (best < 0 or _place(i).distance_to(pos) < _place(best).distance_to(pos)):
			best = i
	return best


## Véhicule i, dans la ligne (un va-et-vient n'a pas de boucle : la place de la cabine elle-même).
func _place(i: int) -> Vector3:
	return lg._vehicules[i][0].position if lg.vaetvient() else lg.point(float(lg._vehicules[i][1]))[0]


func _figure(id: String, lieu: String) -> void:
	if not lg.is_inside_tree() or _figures.has(id):
		return
	var q: Vector3
	match lieu:
		"embarquement":
			q = lg.point_embarquement(true)
		"debarquement":
			q = lg.point_debarquement(false)
		"apres_debarquement":
			q = lg.point_debarquement(false) + Vector3(0.0, 0.0, -3.0)
		_:
			var d: float = clampf(0.25 * lg.longueur_h(), 30.0, 120.0)
			q = Vector3(lg._x_brin(true), lg.terrain(d) + 0.05, -d)
	var n: Node3D = Node3D.new()
	n.name = "SkieurATerre"
	# (assis dans la neige puis couché sur le côté : pose assise des passagers, bassin au sol)
	n.transform = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 1.25), q + Vector3(0.0, 0.18, 0.0))
	var maill: Dictionary = VehiculeRemontee._maillages_passagers()
	for cle in ["p:assis:casque", "g:skis_pieds"]:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = maill[cle]
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.45, 0.0))
			* (Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.2)) if cle == "g:skis_pieds" else Transform3D.IDENTITY))
		mm.set_instance_custom_data(0, Color(0.62, 0.35, 0.8, 1.0))
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 300.0
		n.add_child(mi)
	lg.add_child(n)
	_figures[id] = n


# --- textes -----------------------------------------------------------------------------------------------------------

func _nom_veh(i: int, en: bool) -> String:
	if i < 0 or i >= lg._vehicules.size():
		return ""
	var w: VehiculeRemontee = lg._vehicules[i][0]
	var n: int = w.numero if w.numero > 0 else i + 1
	if w.cabine:
		return ("Cabin %d" if en else "Cabine n° %d") % n
	return ("Carrier %d" if en else "Véhicule n° %d") % n


## Ce qui est mesuré, en clair : ajouté au texte de la panne (pupitre, poste).
func detail(id: String, p: Dictionary, en: bool) -> String:
	var f: Dictionary = fiche(id)
	if id == "balancement":
		var i: int = int(p.get("veh", veh))
		var s: String = _nom_veh(i, en)
		if s == "":
			return ""
		s += (" : up to %.0f° %s" if en else " : jusqu'à %.0f° %s") % [rad_to_deg(angle_max),
			("sideways" if en else "en travers") if travers else ("fore and aft" if en else "en long")]
		var quoi: Array = ["après un coup de frein ou de vent", "after braking or wind"] if not travers else ["vent de travers", "crosswind"]
		if cause_bal == 1:
			quoi = ["rafale de travers", "crosswind gust"]
		elif cause_bal == 2:
			quoi = ["les passagers s'amusent à la faire balancer", "passengers are rocking it"]
		return s + ", " + String(quoi[1 if en else 0]) + "."
	if p.has("veh"):
		var nv: String = _nom_veh(int(p["veh"]), en)
		return nv + "." if nv != "" else ""
	if not valeurs.has(id) or String(f.get("u", "")) == "":
		return ""
	var x: float = float(valeurs[id])
	var nb: String = ("%.2f" if absf(x) < 1.0 else ("%.1f" if absf(x) < 10.0 else "%.0f")) % x
	return ("Measured: %s %s." if en else "Mesuré : %s %s.") % [nb if en else nb.replace(".", ","), f["u"]]


# --- jeu à plusieurs ---------------------------------------------------------------------------------------------------

## Cause du balancement, pour les autres joueurs : genre (2 bits) et véhicule (12 bits) ; 0 : aucune.
func code_reseau() -> int:
	return 0 if _bal.is_empty() else int(_bal["kind"]) | ((int(_bal["veh"]) + 1) << 2)


func recevoir_code(k: int) -> void:
	if k == code_reseau():
		return
	_finir_balancement()
	var i: int = (k >> 2) - 1
	if (k & 3) in [1, 2] and i >= 0 and i < lg._vehicules.size():
		var c: Dictionary = {"t": 0.0, "menu": false, "reparee": false, "veh": i, "kind": k & 3}
		causes["balancement"] = c
		_commencer_balancement(c)
