## Mode réseau (demande d'utilisateur du 21/11/2026 : « un mode réseau que je puisse skier avec mon frère,
## intercompatible PWA / PC ») : client du relais WebSocket (reseau/relais/relais.py). Tout en GDScript (la PWA
## n'a pas le module C++), WebSocketPeer marche au PC comme dans le navigateur.
##
## Salon : le créateur reçoit un code (8 caractères) que les autres tapent ; le relais ne fait que redistribuer.
## - État du skieur ~10 fois par seconde (position, cap, vitesse, posture ; à bord : ligne, véhicule, abscisse,
##   place dans le véhicule), daté en temps commun.
## - Horloge commune façon NTP : décalage local → serveur pris sur l'échange au plus court aller-retour.
## - Les autres skieurs sont dessinés DELAI_RENDU en retard, interpolés entre deux états (extrapolés au plus
##   EXTRAPOLATION_MAX) ; à bord, posés dans le véhicule de NOTRE ligne le plus proche de leur abscisse.
## - Remontées calées (« cale tout », 21/11/2026) : chaque remontée a un PILOTE, l'hôte (premier du salon) par
##   défaut. Il publie deux fois par seconde l'état de celles qui tournent chez lui : état d'exploitation (marche,
##   arrêt, urgence), cran, plafond des pannes ; pour les débrayables et pinces fixes, l'abscisse d'un véhicule en
##   ligne (les autres ajustent de quelques % la marche du temps de la ligne, LigneRemontee.facteur_temps, jusqu'à
##   avoir leurs véhicules aux mêmes places, modulo l'espacement ; tronçons jumelés ensemble) ; pour les va-et-vient
##   (téléphériques, Funival), l'état complet (position, vitesse, sens, phase, quai, portes : Telepherique.
##   appliquer_reseau) ; pour le funiculaire, la position de la rame, son sens, ses portes, l'urgence (Main.
##   pn_reseau). Chacun ne retient que l'état publié par le pilote de la remontée.
## - Pilotage : celui qui agit sur une remontée (poste, pupitre, arrêt d'urgence ; mener le funiculaire) en demande
##   la main ; l'hôte l'accorde au dernier geste (01/01/2027) et publie les pilotes. Un seul
##   pilote par remontée ; en attendant la réponse, son geste n'est pas défait par l'état de l'ancien pilote.
## Hors réseau, ce nœud n'existe pas (créé à la première ouverture du panneau RÉSEAU).
class_name ReseauClient
extends Node

signal change(texte: String)
## Salons ouverts reçus du relais : [{code, hote, n}] (rejoindre d'un bouton, sans clavier — 21/11/2026)
signal liste_recue(salons: Array)

const PERIODE_ETAT: float = 0.1
const PERIODE_LIGNES: float = 0.5
const TAILLE_MESSAGE: int = 960
const LIGNES_PAR_MESSAGE: int = 12        # (1 Ko par message au plus, côté relais)
const MESSAGES_LIGNES: int = 2            # messages d'état des remontées par période, au plus
const BAIL_S: float = 60.0                # la main sur une remontée, sans geste, se perd après une minute
const ATTENTE_PRISE: float = 1.5          # geste local protégé le temps que l'hôte réponde
const PN: String = "perce_neige"
const PN_GESTE: String = "perce_neige_geste"   # (geste au pupitre du funiculaire, pour l'arbitrage de l'hôte)
const DELAI_RENDU: float = 0.12
const EXTRAPOLATION_MAX: float = 0.3
const PORTEE_CALAGE: float = 900.0
const GAIN_CALAGE_S: float = 4.0          # l'écart de phase est rattrapé en ~4 s
const SAUT_CALAGE_NEUVE_M: float = 8.0    # premier calage d'une ligne : au-delà, posée d'un coup
const FACTEUR_MAX: float = 0.25           # marche du temps d'une ligne : 1 ± 25 % au plus
const RECONNEXIONS_MAX: int = 5
const PERIODE_LISTE: float = 3.0           # le panneau RÉSEAU ouvert redemande la liste des salons ouverts
## Commandes d'une remontée partagées avec tout le salon (retour d'utilisateur du 21/11/2026 : « mon frère a demandé un
## arrêt que je n'ai pas eu, et du coup on est désynchronisés ») : chacun les exécute chez lui, quel que soit le pilote.
const ORDRES: Array = ["demarrer", "arreter", "urgence", "rearmer", "cran"]
const K_USAGER: int = 9
## Ligne arrêtée (ou tout juste construite) dont les véhicules ne sont pas à la place de ceux du pilote : décalés d'un
## coup au premier état reçu (au-delà, la marche du temps s'en charge en roulant).
const SAUT_CALAGE_M: float = 0.3
const _RE_LIGNE: String = "^[a-z0-9_]{1,40}$"

var main: Node = null
var url: String = ""
var nom: String = "Skieur"
var couleur: Color = Color(0.85, 0.2, 0.2)
var code: String = ""
var jeton: String = ""
var mon_id: int = -1
var hote_id: int = -1
var connecte: bool = false
var statut: String = "Hors réseau"
var pairs: Dictionary = {}                 # id → {nom, c, snaps, rendu, choix}
var dessin: SkieursDistants = null
var decalage: float = 0.0                  # temps commun − temps local (s)
var a_decalage: bool = false
var calages: int = 0                       # messages de calage appliqués (bancs)

var _ws: WebSocketPeer = null
var _ws_liste: WebSocketPeer = null        # connexion courte : liste des salons ouverts (avant d'entrer)
var _t_liste: float = 0.0
var _liste_voulue: bool = false
var _t_reliste: float = -1.0
var salons_ouverts: Array = []
var _entree: Dictionary = {}
var _entree_envoyee: bool = false
var _t_etat: float = 0.0
var _t_lignes: float = 0.0
var _t_horloge: float = 0.0
var _n_horloge: int = 0
var _mesures: Array = []                   # [aller-retour, décalage]
var _cal_lignes: Dictionary = {}           # LigneRemontee → instant local du dernier état reçu
var pilotes: Dictionary = {}               # remontée → identifiant de son pilote (absente : l'hôte)
var _bail: Dictionary = {}                 # (hôte) remontée → temps commun du dernier geste de son pilote
var _prise: Dictionary = {}                # remontée → instant local de notre demande de pilotage
var _ordre_distant: bool = false           # commande d'un autre joueur en cours d'exécution : pas renvoyée
var _calees: Dictionary = {}               # LigneRemontee → n° de la construction déjà calée une fois
var _t_vu: float = 0.0
var _t_pilotes: float = 0.0
var _t_pn: float = 0.0
var _rotation: int = 0
var _reconnexions: int = 0
var _t_reconnexion: float = -1.0
var _voulu: bool = false
var _re: RegEx = null
## Piques du mode réseau (21/11/2026) : GuetReseau décide, on affiche.
var guet: GuetReseau = GuetReseau.new()
var _t_guet: float = 0.0
var _seul_s: float = 0.0
var _rtt: float = 0.0
# descente à la corde chacun son tour (21/11/2026)
var file_corde: FileCorde = FileCorde.new()     # (hôte) demandes et files
var cordes: Dictionary = {}                     # id → {"ph", "l", "s", "t" (local), "snaps", "bilan", "vu": {}}
var _ma_corde: Dictionary = {}                  # notre demande : {"l", "s", "ph", "t0", "rang", "go", "tours", "am"}
var _file_recue: Dictionary = {}                # {"d": [ids], "t": local} : la file qui nous contient
var _t_corde: float = 0.0
var _t_file: float = 0.0
var _files_publiees: bool = false
var _cordes_mi: Dictionary = {}                 # id → [brin porteur, brin libre]
## Commandes du funiculaire partagées (retour d'utilisateur, 23/11/2026 : « si l'un éteint les phares ou le tunnel ou
## toute autre commande, ça doit être synchro chez l'autre ») : phares, éclairage de la cabine, éclairage du tunnel
## (Main.pn_drapeaux). Chacun publie leur état avec un compteur de changements ; le plus grand l'emporte, l'hôte à
## égalité (en arrivant, on prend l'état de l'hôte). Pas de pilote : n'importe qui peut éteindre le tunnel.
const PN_CMD: String = "pn_cmd"
var _drap: int = -1
var _drap_seq: int = 0
var _drap_id: int = -1
var _drap_t_app: float = -10.0


func _init() -> void:
	name = "Reseau"
	_re = RegEx.new()
	_re.compile(_RE_LIGNE)
	set_process(false)


## Adresse du relais : réglage (user://reseau.cfg, ou --reseau=URL), sinon, dans le navigateur, /reseau de
## l'origine de la page (wss:// en https), sinon celle du fichier de réglages des serveurs (Serveurs) — aucune
## adresse n'est écrite dans le code.
static func url_par_defaut() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--reseau="):
			return a.trim_prefix("--reseau=")
	var cfg := ConfigFile.new()
	if cfg.load("user://reseau.cfg") == OK and Serveurs.admise(String(cfg.get_value("reseau", "url", ""))):
		return String(cfg.get_value("reseau", "url", ""))
	if OS.has_feature("web"):
		var u: Variant = JavaScriptBridge.eval(
			"(location.protocol === 'https:' ? 'wss://' : 'ws://') + location.host + '/reseau'", true)
		if u is String:
			return u
		return ""
	# appli PC : le relais public de la PWA (retour d'utilisateur du 21/11/2026 : champ vide, le frère « a rejoint »
	# sans jamais atteindre le relais — et il ne pouvait de toute façon rien y taper)
	return Serveurs.adresse("relais")


func charger_reglages() -> void:
	url = url_par_defaut()
	var cfg := ConfigFile.new()
	if cfg.load("user://reseau.cfg") == OK:
		nom = String(cfg.get_value("reseau", "nom", nom))
		var c: Variant = cfg.get_value("reseau", "couleur", couleur)
		if c is Color:
			couleur = c


func garder_reglages(url_saisie: String = "") -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://reseau.cfg")
	cfg.set_value("reseau", "nom", nom)
	cfg.set_value("reseau", "couleur", couleur)
	if url_saisie != "":
		cfg.set_value("reseau", "url", url_saisie)
	cfg.save("user://reseau.cfg")


static func temps_local() -> float:
	return float(Time.get_ticks_usec()) / 1.0e6


## Temps commun (secondes, celui du relais), estimé.
func maintenant() -> float:
	return temps_local() + decalage


# --- salon -----------------------------------------------------------------------------------------------

## Station jouée (identifiant de son paquet, posé par la porte de Cimes ; vide : le domaine d'origine). Un salon est
## lié à sa station : la liste ne montre que ceux de la même, le relais refuse d'y entrer depuis une autre (retour
## d'utilisateur du 11/12/2026 : des joueurs de deux stations se seraient vus sur un relief qui n'est pas le leur).
static var station_jeu: String = ""


func creer() -> void:
	_entree = {"t": "creer", "nom": nom, "c": [couleur.r, couleur.g, couleur.b], "station": station_jeu}
	_ouvrir()


func rejoindre(code_saisi: String) -> void:
	code = code_saisi.strip_edges().to_upper().replace("-", "").replace(" ", "")
	_entree = entree_rejoindre(code)
	_ouvrir()


## Message d'entrée dans un salon : le même au premier essai et aux reconnexions. (La reconnexion l'écrivait sans la
## station : sur une station de Cimes, le relais la refusait — « autre station » — et l'on restait dehors.)
func entree_rejoindre(c: String) -> Dictionary:
	return {"t": "rejoindre", "code": c, "nom": nom, "c": [couleur.r, couleur.g, couleur.b], "station": station_jeu}


## Liste des salons ouverts, redemandée toutes les PERIODE_LISTE s jusqu'à arreter_liste() (panneau fermé, salon
## rejoint) : liste_recue à chaque réponse.
func lister() -> void:
	if url == "":
		_statut("Adresse du relais à régler")
		return
	if not Serveurs.admise(url):
		_statut("Adresse du relais refusée : liaison chiffrée exigée (wss://)")
		return
	_liste_voulue = true
	if _ws_liste != null:
		return
	_ws_liste = WebSocketPeer.new()
	_t_liste = 0.0
	if _ws_liste.connect_to_url(url) != OK:
		_ws_liste = null
		_t_reliste = PERIODE_LISTE
		return
	set_process(true)


func arreter_liste() -> void:
	_liste_voulue = false
	if _ws_liste != null:
		_ws_liste.close(1000, "liste")
	_ws_liste = null
	if _ws == null and not _voulu:
		set_process(false)


## Entrer dans un salon de la liste (son code vient du relais : rien à taper).
func rejoindre_salon(code_liste: String) -> void:
	arreter_liste()
	quitter()
	rejoindre(code_liste)


func _poll_liste(delta: float) -> void:
	if _ws_liste == null:
		if _liste_voulue and _t_reliste >= 0.0:
			_t_reliste -= delta
			if _t_reliste < 0.0:
				lister()
		return
	_ws_liste.poll()
	var st: int = _ws_liste.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		_t_liste -= delta
		if _t_liste <= 0.0:
			_t_liste = PERIODE_LISTE
			# (avec la station : le relais ne donne que ses salons ; un relais d'avant l'ignore, le tri ci-dessous reste)
			_ws_liste.send_text(JSON.stringify({"t": "liste", "station": station_jeu}))
		# (un bouton de la liste peut fermer cette connexion pendant liste_recue : on s'arrête là)
		while _ws_liste != null and _ws_liste.get_available_packet_count() > 0:
			var d: Variant = JSON.parse_string(_ws_liste.get_packet().get_string_from_utf8())
			if d is Dictionary and String((d as Dictionary).get("t", "")) == "liste" and (d as Dictionary).get("d") is Array:
				salons_ouverts = []
				for e in (d as Dictionary)["d"]:
					if e is Dictionary and String(e.get("code", "")).length() == 8 \
							and (not e.has("station") or String(e["station"]) == station_jeu):
						# (relais d'avant les stations : il ne dit rien, le salon reste proposé)
						salons_ouverts.append({"code": String(e["code"]), "hote": String(e.get("hote", "?")).substr(0, 16),
							"n": int(e.get("n", 1))})
				liste_recue.emit(salons_ouverts)
	elif st == WebSocketPeer.STATE_CLOSED:
		# (coupée par le relais au bout de 10 s sans demande, ou réseau perdu) : rouverte au tour suivant
		_ws_liste = null
		_t_reliste = PERIODE_LISTE


func quitter() -> void:
	_voulu = false
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify({"t": "quitter"}))
		_ws.close(1000, "quitter")
	_ws = null
	_fin()
	code = ""
	jeton = ""
	_statut("Hors réseau")
	set_process(_ws_liste != null)


func _ouvrir() -> void:
	if url == "":
		_statut("Adresse du relais à régler")
		return
	if not Serveurs.admise(url):
		_statut("Adresse du relais refusée : liaison chiffrée exigée (wss://)")
		return
	_voulu = true
	_ws = WebSocketPeer.new()
	_seau = SEAU_RAFALE - 1.0          # (le message d'entrée)
	_seau_us = Time.get_ticks_usec()
	_ws.outbound_buffer_size = 1 << 16
	_ws.inbound_buffer_size = 1 << 16
	_entree_envoyee = false
	var err: int = _ws.connect_to_url(url)
	if err != OK:
		_statut("Relais injoignable (%d)" % err)
		_ws = null
		return
	_statut("Connexion…")
	set_process(true)


func _fin() -> void:
	connecte = false
	pairs.clear()
	var tr0: Node = _trains()
	if tr0 != null:
		tr0.set("instant_fige", NAN)
	_trains_vus.clear()
	for lg in _cal_lignes:
		if is_instance_valid(lg):
			(lg as LigneRemontee).facteur_temps = 1.0
			(lg as LigneRemontee).cap_reseau = -1.0
			(lg as LigneRemontee).exploitation().miroir = false
	_cal_lignes.clear()
	_calees.clear()
	pilotes.clear()
	_bail.clear()
	LigneRemontee.sur_geste = Callable()
	RemonteesDomaine.choix_place_perche = Callable()
	RemonteesDomaine.perche_libre = Callable()
	SkieurJoueur.pres_d_un_joueur = Callable()
	_rendre_monde()
	_monde_seq = 0
	_monde_attente = -1.0
	_monde_ref = []
	RemonteesDomaine.compagnons = Callable()
	RemonteesDomaine.autres_joueurs = Callable()
	if RemonteesDomaine.corde_reseau == self:
		RemonteesDomaine.corde_reseau = null
	cordes.clear()
	_tenir_lignes_corde()
	file_corde = FileCorde.new()
	_file_recue = {}
	_cacher_cordes([])
	_prise.clear()
	if main != null:
		main.set("pn_reseau", {})
	if dessin != null:
		dessin.vider()
	_carte_distants([])


func _statut(t: String) -> void:
	statut = t
	change.emit(t)


# --- boucle -----------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_poll_liste(delta)
	_guetter(delta)
	if _ws == null:
		if _voulu and _t_reconnexion >= 0.0:
			_t_reconnexion -= delta
			if _t_reconnexion < 0.0:
				_ouvrir()
		return
	_ws.poll()
	var st: int = _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _entree_envoyee:
			_ws.send_text(JSON.stringify(_entree))
			_entree_envoyee = true
		while _ws.get_available_packet_count() > 0:
			_recevoir(_ws.get_packet().get_string_from_utf8())
		if connecte:
			_horloge_trains()
			_journal(delta)
			_envoyer(delta)
			_dessiner()
	elif st == WebSocketPeer.STATE_CLOSED:
		var raison: String = _ws.get_close_reason()
		_ws = null
		_fin()
		# Entrée refusée par le relais (fermeture « salon » : autre station, salon plein ou inconnu ; son message
		# « erreur », envoyé juste avant, est perdu avec la fermeture) : rien à retenter — on retentait cinq fois en vain
		# sans jamais dire pourquoi (audit du 15/12/2026).
		if raison == "salon" or raison.begins_with("salon:"):
			_voulu = false
			var pourquoi: String = raison.trim_prefix("salon").trim_prefix(":").strip_edges()
			_statut("Refusé : " + (pourquoi if pourquoi != "" else "salon introuvable, plein ou d'une autre station"))
		# (aussi une création coupée avant « bienvenue » : sans code, elle n'était jamais retentée et l'on restait
		# hors salon pour de bon)
		var creation: bool = code == "" and String(_entree.get("t", "")) == "creer"
		if _voulu and (code != "" or creation) and _reconnexions < RECONNEXIONS_MAX:
			_reconnexions += 1
			_t_reconnexion = 2.0 * pow(2.0, _reconnexions - 1)
			if not creation:
				_entree = entree_rejoindre(code)
			if jeton != "":
				_entree["jeton"] = jeton
			_statut("Coupé (%s) — reconnexion…" % raison)
			guet.signaler("COUPURE", temps_local())
		else:
			_voulu = false
			if not statut.begins_with("Refusé"):
				_statut("Déconnecté" + ((" (%s)" % raison) if raison != "" else ""))
			set_process(_ws_liste != null)


## Forme exigée d'un message reçu, par type : champs lus sans valeur de repli plus bas. Un message d'un autre
## joueur qui ne la suit pas est ignoré en entier (il levait une erreur de script à chaque réception).
## "n" nombre fini, "s" texte, "v" suite de trois nombres finis.
const TAILLE_MESSAGE_MAX: int = 65536
const FORMES: Dictionary = {
	"arrivee": {"id": "n"}, "depart": {"id": "n"}, "horloge": {"c": "n", "s": "n"},
	"etat": {"tc": "n", "p": "v"}, "corde": {"ph": "n", "l": "s", "s": "n"},
}
const FORME_CORDE_TIREE: Dictionary = {"tc": "n", "psi": "n", "a": "v", "p": "v"}
const FORME_MEMBRE: Dictionary = {"id": "n", "nom": "s"}


static func _champ_ok(x: Variant, genre: String) -> bool:
	match genre:
		"n":
			return (x is float or x is int) and is_finite(float(x))
		"s":
			return x is String and (x as String).length() <= 256
		"v":
			if not (x is Array and (x as Array).size() == 3):
				return false
			for c in (x as Array):
				if not ((c is float or c is int) and is_finite(float(c))):
					return false
			return true
	return false


static func _suit(d: Dictionary, forme: Dictionary) -> bool:
	for champ in forme:
		if not d.has(champ) or not _champ_ok(d[champ], forme[champ]):
			return false
	return true


## Vrai si le message décodé peut être traité : type en texte, champs obligatoires de son type bien formés.
static func forme_ok(d: Dictionary) -> bool:
	if not d.get("t") is String:
		return false
	var t: String = d["t"]
	if not _suit(d, FORMES.get(t, {})):
		return false
	if t == "corde" and int(d["ph"]) == 1 and not _suit(d, FORME_CORDE_TIREE):
		return false
	# (« d » se parcourt : toujours une liste, courte — un relais hostile, atteint par une adresse changée à la main,
	# ne fige pas le jeu avec un nombre géant ; le relais officiel borne déjà ces listes)
	if d.has("d") and not (d["d"] is Array and (d["d"] as Array).size() <= 64):
		return false
	if t == "bienvenue":
		if d.has("membres") and not d["membres"] is Array:
			return false
		for mb in d.get("membres", []):
			if not (mb is Dictionary and _suit(mb, FORME_MEMBRE)):
				return false
	return true


func _recevoir(txt: String) -> void:
	if txt.length() > TAILLE_MESSAGE_MAX:
		return
	var m: Variant = JSON.parse_string(txt)
	if not (m is Dictionary) or not forme_ok(m):
		return
	var d: Dictionary = m
	match String(d.get("t", "")):
		"bienvenue":
			connecte = true
			if _reconnexions > 0:
				guet.signaler("RECONNEXION", temps_local())
			_reconnexions = 0
			code = String(d.get("code", ""))
			mon_id = int(d.get("id", -1))
			hote_id = int(d.get("hote", -1))
			if String(d.get("jeton", "")) != "":
				jeton = String(d["jeton"])
			if not a_decalage:
				decalage = float(d.get("ts", 0.0)) - temps_local()
			for mb in d.get("membres", []):
				if int(mb["id"]) != mon_id:
					_nouveau_pair(int(mb["id"]), String(mb["nom"]), mb.get("c", [0.8, 0.2, 0.2]))
			_n_horloge = 0
			_t_horloge = 0.0
			LigneRemontee.sur_geste = _geste_ligne
			RemonteesDomaine.choix_place_perche = place_perche
			RemonteesDomaine.perche_libre = perche_libre
			SkieurJoueur.pres_d_un_joueur = place_pres_d_un_joueur
			_remettre_mixte()
			_ws.set_no_delay(true)
			RemonteesDomaine.compagnons = compagnons_a_bord
			RemonteesDomaine.autres_joueurs = liste_joueurs
			RemonteesDomaine.corde_reseau = self
			_statut("Salon %s — %d joueur(s)" % [code_lisible(code), pairs.size() + 1])
		"arrivee":
			_changer_hote(int(d.get("hote", hote_id)))
			_nouveau_pair(int(d["id"]), String(d.get("nom", "")), d.get("c", [0.8, 0.2, 0.2]))
			guet.signaler("ARRIVEE", temps_local(), String(d.get("nom", "")))
			_statut("Salon %s — %d joueur(s)" % [code_lisible(code), pairs.size() + 1])
		"depart":
			if pairs.has(int(d["id"])):
				guet.signaler("DEPART", temps_local(), String(pairs[int(d["id"])]["nom"]))
			pairs.erase(int(d["id"]))
			cordes.erase(int(d["id"]))
			file_corde.oublier(int(d["id"]))
			_changer_hote(int(d.get("hote", hote_id)))
			if hote_id == mon_id:
				var change_p: bool = false
				for n in pilotes.keys():
					if int(pilotes[n]) == int(d["id"]):
						pilotes.erase(n)
						change_p = true
				if change_p:
					_publier_pilotes()
			_statut("Salon %s — %d joueur(s)" % [code_lisible(code), pairs.size() + 1])
		"etat":
			var id: int = int(d.get("id", -1))
			if not pairs.has(id):
				_nouveau_pair(id, "?", [0.8, 0.8, 0.8])
			var sn: Array = pairs[id]["snaps"]
			_noter_retard(id, maintenant() - float(d.get("tc", 0.0)))
			# (depuis quand il est à bord de cette ligne : monter ensemble ne vaut qu'au départ)
			var ligne_d: String = String(d["l"]) if d.get("l") is String else ""
			if ligne_d != String(pairs[id].get("ligne", "")):
				pairs[id]["ligne"] = ligne_d
				pairs[id]["t_ligne"] = maintenant()
			sn.append(d)
			sn.sort_custom(func(a, b) -> bool: return float(a["tc"]) < float(b["tc"]))
			while sn.size() > 24:
				sn.pop_front()
		"horloge":
			var c: float = float(d["c"])
			var rtt: float = temps_local() - c
			_mesures.append([rtt, float(d["s"]) - (c + rtt * 0.5)])
			if _mesures.size() > 12:
				_mesures.pop_front()
			var best: Array = _mesures[0]
			for me in _mesures:
				if float(me[0]) < float(best[0]):
					best = me
			decalage = float(best[1])
			a_decalage = true
			_rtt = float(_mesures[_mesures.size() - 1][0])
		"lignes":
			_caler(d, int(d.get("id", -1)))
		"cmd":
			if int(d.get("a", 0)) == 2:
				_executer_ordre(d)
			elif hote_id == mon_id:
				if int(d.get("a", 0)) == 0:
					_arbitrer(String(d.get("l", "")), int(d.get("id", -1)))
				elif pilotes.get(String(d.get("l", "")), -1) == int(d.get("id", -1)):
					pilotes.erase(String(d.get("l", "")))
					_publier_pilotes()
		"corde":
			_recevoir_corde(d)
		"file":
			var fd: Array = []
			for v in d.get("d", []):
				fd.append(int(v))
			if int(d.get("id", -1)) == hote_id and fd.has(mon_id):
				_file_recue = {"d": fd, "t": temps_local()}
		"pilotes":
			if int(d.get("id", -1)) == hote_id:
				_recevoir_pilotes(d.get("d", []))
		"erreur":
			_voulu = false
			_statut("Refusé : " + String(d.get("raison", "")))


func _nouveau_pair(id: int, n: String, c: Variant) -> void:
	var col: Color = Color(0.8, 0.2, 0.2)
	if c is Array and (c as Array).size() == 3:
		col = Color(float(c[0]), float(c[1]), float(c[2]))
	pairs[id] = {"nom": n, "c": col, "snaps": [], "rendu": {}, "choix": ""}


static func code_lisible(c: String) -> String:
	return c.substr(0, 4) + "-" + c.substr(4) if c.length() == 8 else c


# --- envoi ------------------------------------------------------------------------------------------------

# --- qualité de la connexion (analyse demandée après une partie réelle, 03/12/2026 : le relais ne gardait pas le ping) ---
## Retard d'affichage propre à chaque joueur : couvre 9 de ses messages sur 10 (au moins DELAI_RENDU, au plus DELAI_MAX),
## au lieu de 0,12 s pour tous — une connexion irrégulière le faisait avancer par bonds.
const DELAI_MAX: float = 0.45
const JOURNAL: String = "user://reseau_journal.csv"
const JOURNAL_MAX: int = 1000000
var _t_journal: float = 0.0
var _trou_max: float = 0.0
var _t_dernier: Dictionary = {}


func _noter_retard(id: int, r: float) -> void:
	var p: Dictionary = pairs[id]
	var l: Array = p.get_or_add("retards", [])
	l.append(clampf(r, 0.0, 5.0))
	if l.size() > 40:
		l.pop_front()
	var tl: float = temps_local()
	if _t_dernier.has(id):
		_trou_max = maxf(_trou_max, tl - float(_t_dernier[id]))
	_t_dernier[id] = tl
	if l.size() >= 10:
		var tri: Array = l.duplicate()
		tri.sort()
		# (l'écart entre deux états s'ajoute : on doit avoir reçu le suivant)
		var voulu: float = clampf(float(tri[int(tri.size() * 0.9)]) + 0.06, DELAI_RENDU, DELAI_MAX)
		p["delai"] = lerpf(float(p.get("delai", DELAI_RENDU)), voulu, 0.08)


func delai(id: int) -> float:
	return float((pairs[id] as Dictionary).get("delai", DELAI_RENDU)) if pairs.has(id) else DELAI_RENDU


## « ping 38 ms · régularité 12 ms » ; vide hors salon.
func qualite() -> String:
	if not connecte or _mesures.is_empty():
		return ""
	var l: Array = []
	for me in _mesures:
		l.append(float(me[0]) * 1000.0)
	l.sort()
	return "ping %d ms (de %d à %d)" % [roundi(l[l.size() / 2]), roundi(l[0]), roundi(l[l.size() - 1])]


## Toutes les 10 s : ping, retards des autres (médiane, 9/10, pire), plus long silence, images par seconde. Aucun nom.
func _journal(delta: float) -> void:
	_t_journal += delta
	if _t_journal < 10.0 or pairs.is_empty():
		return
	_t_journal = 0.0
	var neuf: bool = not FileAccess.file_exists(JOURNAL)
	var f: FileAccess = FileAccess.open(JOURNAL, FileAccess.WRITE if neuf else FileAccess.READ_WRITE)
	if f == null:
		return
	if neuf or f.get_length() > JOURNAL_MAX:
		f.close()
		f = FileAccess.open(JOURNAL, FileAccess.WRITE)
		f.store_line("date;joueurs;ping_ms;ping_min;ping_max;retard_median_ms;retard_p90;retard_max;affichage_ms;silence_max_ms;ips;gel_max_ms;reconnexions")
	else:
		f.seek_end()
	var pg: Array = [0.0]
	if not _mesures.is_empty():
		pg = []
		for me in _mesures:
			pg.append(float(me[0]) * 1000.0)
		pg.sort()
	var rt: Array = []
	var aff: float = 0.0
	for id in pairs:
		rt.append_array(pairs[id].get("retards", []))
		aff = maxf(aff, delai(id))
	rt.sort()
	if rt.is_empty():
		rt = [0.0]
	f.store_line("%s;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d;%d" % [Time.get_datetime_string_from_system(), pairs.size() + 1,
		roundi(pg[pg.size() / 2]), roundi(pg[0]), roundi(pg[pg.size() - 1]), roundi(float(rt[rt.size() / 2]) * 1000.0),
		roundi(float(rt[int(rt.size() * 0.9)]) * 1000.0), roundi(float(rt[rt.size() - 1]) * 1000.0), roundi(aff * 1000.0),
		roundi(_trou_max * 1000.0), roundi(Engine.get_frames_per_second()), roundi(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0), _reconnexions])
	f.close()
	_trou_max = 0.0


func _envoyer(delta: float) -> void:
	_t_horloge -= delta
	if _t_horloge <= 0.0:
		_t_horloge = 0.25 if _n_horloge < 8 else 5.0
		_n_horloge += 1
		_envoyer_txt(JSON.stringify({"t": "horloge", "c": temps_local()}), false)
	_t_etat -= delta
	if _t_etat <= 0.0:
		# (en descente à la corde, la position part à 10 Hz dans les messages « corde » : l'état seulement à 2 Hz, le
		# relais coupe au-delà de 20 messages par seconde)
		_t_etat = 0.5 if not _ma_corde.is_empty() and int(_ma_corde["ph"]) == 1 else PERIODE_ETAT
		var e: Dictionary = etat_local()
		# (la dameuse que l'on a laissée, le treuil : quoi que l'on fasse, à bord d'un train ou d'une remontée aussi)
		var dpe: Node = main.get("dameuse_pilote")
		if not e.is_empty() and dpe != null:
			var dg: Array = dpe.call("etat_laissee")
			if not dg.is_empty():
				e["dg"] = dg
			var tr: Array = dpe.call("etat_treuil")
			if not tr.is_empty():
				e["tr"] = tr
		if not e.is_empty():
			_envoyer_txt(JSON.stringify(e), false)
	_t_vu -= delta
	if _t_vu <= 0.0:
		_t_vu = 0.1
		_gestes_locaux()
		_places_perche()
		_suivre_drapeaux()
		_suivre_monde()
		_suivre_trains()
	_t_lignes -= delta
	if _t_lignes <= 0.0:
		_t_lignes = PERIODE_LIGNES
		var dl: Array = _lignes_a_publier()
		if not dl.is_empty():
			var n_msg: int = mini(MESSAGES_LIGNES, int(ceil(float(dl.size()) / LIGNES_PAR_MESSAGE)))
			var debut: int = (_rotation * LIGNES_PAR_MESSAGE) % dl.size()
			for m in range(n_msg):
				var morceau: Array = []
				for k in range(LIGNES_PAR_MESSAGE):
					if m * LIGNES_PAR_MESSAGE + k >= dl.size():
						break
					morceau.append(dl[(debut + m * LIGNES_PAR_MESSAGE + k) % dl.size()])
				# (jamais plus gros que ce que le relais accepte : il couperait la connexion ; ce qui dépasse part dans
				# un message de plus)
				while not morceau.is_empty():
					var bout: Array = morceau.duplicate()
					var txt: String = JSON.stringify({"t": "lignes", "tc": maintenant(), "d": bout})
					while txt.length() > TAILLE_MESSAGE and bout.size() > 1:
						bout.pop_back()
						txt = JSON.stringify({"t": "lignes", "tc": maintenant(), "d": bout})
					_envoyer_txt(txt, false)
					morceau = morceau.slice(bout.size())
			_rotation += n_msg
	_envoyer_corde(delta)
	if hote_id == mon_id:
		_t_pilotes -= delta
		if _t_pilotes <= 0.0:
			_t_pilotes = 5.0
			_expirer_bails()


static func _borne(x: float, b: float) -> float:
	return clampf(x, -b, b) if is_finite(x) else 0.0


## État du skieur local, au format du relais (bornes du schéma respectées), ou {} s'il n'y a pas de skieur.
func etat_local() -> Dictionary:
	var sk: SkieurJoueur = main.get("skieur") if main != null else null
	if sk == null:
		return {}
	if not sk.actif:
		return _etat_range(sk)
	var p: Vector3 = sk.global_position
	var cap: float = wrapf(sk._visuel.global_rotation.y if sk._visuel != null else 0.0, -PI, PI)
	var v: Vector3 = sk.velocity
	var po: int = 0 if sk.chausse else 1
	var e: Dictionary = {"t": "etat", "p": [_borne(p.x, 39999.0), clampf(p.y, -499.0, 5999.0), _borne(p.z, 39999.0)],
		"cap": cap, "v": [_borne(v.x, 79.0), _borne(v.y, 79.0), _borne(v.z, 79.0)], "po": po, "tc": maintenant()}
	var rd: Node = main.get("remontees")
	var ab: Array = rd.get("a_bord") if rd != null else []
	var en_corde: bool = rd != null and not (rd.get("_corde") as Dictionary).is_empty()
	if en_corde:
		e["po"] = 2
	elif ab.size() >= 2 and is_instance_valid(ab[0]):
		var lg: LigneRemontee = ab[0]
		var i: int = int(ab[1])
		if ab.size() <= 5:
			e["po"] = 2 if sk.assis else 3
		if _re.search(String(lg.name)) != null and i >= 0 and i < lg._vehicules.size():
			var veh: Node3D = lg.vehicule(i)
			var o: Vector3 = veh.global_transform.affine_inverse() * p
			e["l"] = String(lg.name)
			e["i"] = i
			e["s"] = fposmod(float(lg._vehicules[i][1]), maxf(lg.longueur_boucle, 1.0))
			e["o"] = [_borne(o.x, 39.9), _borne(o.y, 39.9), _borne(o.z, 39.9)]
			if int(rd.get("ensemble_id")) >= 0:
				e["av"] = int(rd.get("ensemble_id"))
	elif sk.embarque and sk.support != null:
		e["po"] = 3
		if _a_bord_train(sk, p, e):
			return e
		# dans une rame du funiculaire : sa place dans la rame (même rame chez les autres, calée)
		var rame: Node3D = main.call("_rame_du_skieur") if main.has_method("_rame_du_skieur") else null
		if rame != null and main.get("physics") != null:
			var o2: Vector3 = rame.global_transform.affine_inverse() * p
			e["l"] = PN
			e["i"] = _rame_commune(rame)
			e["s"] = clampf(_pn_commun(float(main.physics.s), 0.0, 0)[0], 0.0, 99999.0)
			e["o"] = [_borne(o2.x, 39.9), _borne(o2.y, 39.9), _borne(o2.z, 39.9)]
	# au poste d'une dameuse : elle, chez les autres (DameusePilote.etat_reseau, lu par leur DameusePilote) ; assis
	# (un ancien client le dessine assis au poste) ; passager : sa place dans la dameuse de l'autre (etat_passager)
	var dp: Node = main.get("dameuse_pilote")
	if dp != null and bool(dp.get("a_bord")):
		e["dam"] = dp.call("etat_reseau")
		e.merge(dp.call("signal_conducteur"), true)   # (volant offert ou refusé à un passager : sa « ligne »)
		e["po"] = 2
		e["cap"] = wrapf(float((e["dam"] as Array)[3]), -PI, PI)
	elif dp != null and bool(dp.get("passager")):
		e.merge(dp.call("etat_passager"), true)
	return e


## Rames du funiculaire dans un repère COMMUN au salon (retour d'utilisateur, 23/11/2026 : « suivant qu'on choisit la
## rame 1 ou 2 à l'écran initial, on monte ensemble mais l'un dans la 1 et l'autre dans la 2 ») : chacun mène SA rame
## (`cabin`, la 2 si _scenario_rame2), physics.s est l'abscisse de celle-là, l'autre est en MIROIR_S − s. Échangés,
## abscisse, vitesse, sens et numéro de rame sont ceux de la RAME 1 ; chacun les ramène à la sienne.
func _rame2() -> bool:
	return main != null and bool(main.get("_scenario_rame2"))


## [s, v, sens] de notre rame ↔ ceux de la rame 1 (la transformation est sa propre inverse).
func _pn_commun(s: float, v: float, sens: int) -> Array:
	if not _rame2():
		return [s, v, sens]
	return [PNConstants.MIROIR_S - s, -v, -sens]


## Numéro commun (0 : rame 1, 1 : rame 2) d'une de nos rames, et l'inverse.
func _rame_commune(rame: Node3D) -> int:
	return (0 if rame == main.get("cabin") else 1) ^ (1 if _rame2() else 0)


func _rame_locale(i: int) -> Node3D:
	return main.get("cabin") if (i ^ (1 if _rame2() else 0)) == 0 else main.get("cabin_ghost")


## Hors mode skieur (conduite du funiculaire, autre vue), le skieur laissé dans une rame y reste (Main._skieur_voiture) :
## on continue de le publier à sa place, sinon les autres le voyaient figé dans le tunnel, la rame partie sans lui
## (retour d'utilisateur, 23/11/2026). Ailleurs, rien : il reste où on l'a laissé, chez les autres aussi.
func _etat_range(sk: SkieurJoueur) -> Dictionary:
	var voit: Variant = main.get("_skieur_voiture")
	if not (voit is Node3D) or not is_instance_valid(voit) or main.get("physics") == null:
		return {}
	var rame: Node3D = null
	for c in [main.get("cabin"), main.get("cabin_ghost")]:
		if c != null and (c == voit or (c as Node).is_ancestor_of(voit)):
			rame = c
	if rame == null:
		return {}
	var p: Vector3 = (voit as Node3D).global_transform * (main.get("_skieur_local") as Vector3)
	var o2: Vector3 = rame.global_transform.affine_inverse() * p
	var cap: float = wrapf(sk._visuel.global_rotation.y if sk._visuel != null else 0.0, -PI, PI)
	return {"t": "etat", "p": [_borne(p.x, 39999.0), clampf(p.y, -499.0, 5999.0), _borne(p.z, 39999.0)],
		"cap": cap, "v": [0.0, 0.0, 0.0], "po": 3, "tc": maintenant(), "l": PN, "i": _rame_commune(rame),
		"s": clampf(_pn_commun(float(main.physics.s), 0.0, 0)[0], 0.0, 99999.0),
		"o": [_borne(o2.x, 39.9), _borne(o2.y, 39.9), _borne(o2.z, 39.9)]}


## Ligne à véhicules en boucle calable par la marche du temps (débrayables, pinces fixes, téléskis ; tronçons
## jumelés compris : le tronçon bas mène, le haut suit au même facteur).
static func calable(lg: LigneRemontee) -> bool:
	return lg != null and is_instance_valid(lg) and lg.pret and lg.roule and not lg.vaetvient() \
		and not lg._vehicules.is_empty() and lg.espacement > 1.0 and lg.longueur_boucle > 0.0


static func _reference(lg: LigneRemontee) -> int:
	# (marche pulsée : le véhicule 0, tête de son train — un autre véhicule en ligne pouvait être la 2e ou 3e cabine
	# d'un train chez l'un et la 1re chez l'autre, et les trains restaient décalés de l'écart des cabines)
	if lg.pulsee() and not lg._vehicules.is_empty():
		return 0
	for k in range(lg._vehicules.size()):
		if lg.zone_vehicule(k) == "ligne":
			return k
	return -1


## Pilote d'une remontée : celui que l'hôte a désigné, sinon l'hôte (aussi quand le pilote est parti).
func pilote_de(n: String) -> int:
	var id: int = int(pilotes.get(n, hote_id))
	if id != mon_id and id != hote_id and not pairs.has(id):
		return hote_id
	return id


static func _active(lg: LigneRemontee) -> bool:
	return lg != null and is_instance_valid(lg) and lg.pret and lg.roule and lg.is_processing()


## État des remontées que nous pilotons et qui tournent chez nous (les autres en prennent ce qu'ils voient).
func _lignes_a_publier() -> Array:
	var out: Array = []
	var rd: Node = main.get("remontees") if main != null else null
	if rd != null:
		for e in rd.get("lignes"):
			var lg: LigneRemontee = e[0]
			var n: String = String(lg.name)
			if not _active(lg) or _re.search(n) == null or pilote_de(n) != mon_id:
				continue
			lg.exploitation().miroir = false
			var cap: float = clampf(lg.cap_exploitation(), 0.0, 1.5)
			var base: Array = [n, 0.0, 0.0, clampf(lg.regime(), 0.0, 1.5), lg.etat_reseau_code(), clampi(lg.cran, 0, 9),
				cap, []]
			if lg.vaetvient() and lg is Telepherique:
				var x: Array = (lg as Telepherique).etat_reseau()
				base[1] = clampf(float(x[0]), -99999.0, 99999.0)
				base[2] = clampf(float(x[1]), -39.9, 39.9)
				base[7] = x
			elif calable(lg):
				var k: int = _reference(lg)
				base[1] = fposmod(float(lg._vehicules[k][1]), lg.longueur_boucle) if k >= 0 else -1.0
				base[2] = clampf(LigneRemontee.FunitelMarche.vitesse_publiee(lg) if lg.navette() else lg.vitesse_reelle, -39.9, 39.9)
			else:
				base[1] = -1.0
				base[2] = clampf(lg.vitesse_reelle * lg.sens_marche(), -39.9, 39.9)
			out.append(base)
			# (pannes de nos lignes : une ligne à part, ignorée des versions d'avant ; tant qu'il y en a eu)
			var xp: Array = lg.exploitation().pannes_reseau()
			var xr: Array = _rangement.entree_ligne(lg)
			if not xr.is_empty():
				out.push_front(xr)
			# (nom de plus de 40 signes avec son suffixe : le relais refuserait tout le message)
			if (not xp.is_empty() or _a_eu_pannes.has(n)) and n.length() + SUITE_PANNES.length() <= 40:
				_a_eu_pannes[n] = true
				out.push_front([n + SUITE_PANNES, 0.0, 0.0, 0.0, 0, 0, 0.0, xp])
	if hote_id == mon_id or _monde_attente >= 0.0:
		out.push_front([NOM_MONDE, float(_monde_seq), 0.0, 0.0, 0, 0, 0.0, _monde_local()])
	var xs: Array = _rangement.entree_station()
	if not xs.is_empty():
		out.push_front(xs)
	var sol: Array = _sol_local()
	if not sol.is_empty():
		out.push_front([NOM_SOL, 0.0, 0.0, 0.0, 0, 0, 0.0, sol])
	if _drap >= 0:
		out.push_front([PN_CMD, float(_drap_seq), 0.0, 0.0, 0, clampi(_drap, 0, 9), 0.0, []])
	var tr: Node = _trains()
	if tr != null:
		for l in tr.get("lignes"):
			var nt: String = nom_train(String(l["cle"]))
			if pilote_de(nt) == mon_id:
				out.append([nt, clampf(float(l["retard"]), 0.0, 99999.0), 0.0, clampf(float(l["regime"]), 0.0, 1.0),
					0 if bool(l["marche"]) else 2, clampi(int(l["cran"]), 0, 9), 1.0,
					[1.0 if bool(l.get("portes_voie", false)) else 0.0]])
	var ph: Variant = main.get("physics") if main != null else null
	if ph != null and pilote_de(PN) == mon_id:
		var c: Array = _pn_commun(float(ph.s), float(ph.v), int(ph.direction))
		out.append([PN, clampf(float(c[0]), 0.0, 99999.0), clampf(float(c[1]), -39.9, 39.9), 0.0,
			3 if bool(ph.emergency) else 0, 0, 1.0, [float(c[2]), 1.0 if bool(ph.doors_open) else 0.0]])
	return out


const SUITE_PANNES: String = "_pannes"
const NOM_SOL: String = "joueur_sol"
## Heure de jeu et météo : les mêmes pour tout le salon, publiées par l'hôte, réglables par chacun (_suivre_monde) (affluence, horaires, courses, nuit et vent en dépendent ;
## chacun avait les siennes). Reprises à la sortie. [jours, secondes du jour (UTC), accélération, rang du mode météo,
## versions des remontées (VersionsRemontees.code)]
const NOM_MONDE: String = "monde_jeu"
var _monde_avant: Array = []
var _versions_dites: float = -1.0       # versions de l'hôte déjà annoncées (une fois par changement)


## N'importe quel joueur règle l'heure ou la météo de tout le salon (01/01/2027 : l'invité les réglait chez lui, l'hôte les
## remettait une demi-seconde après). Son réglage porte le rang suivant ; l'hôte le reprend et le publie à tous. Deux
## réglages au même rang : celui de l'hôte.
const ATTENTE_MONDE: float = 3.0         # s : sans reprise par l'hôte (version d'avant, message perdu), on rend la main
var _monde_seq: int = 0
var _monde_attente: float = -1.0         # instant de notre réglage que l'hôte n'a pas encore repris (−1 : aucun)
var _monde_ref: Array = []               # [heure de jeu, accélération, mode météo, temps local] au dernier passage


func _suivre_monde() -> void:
	var t: float = HeureJeu.unix_utc()
	var tl: float = temps_local()
	var acc: float = HeureJeu.acceleration
	if _monde_attente >= 0.0 and tl - _monde_attente > ATTENTE_MONDE:
		_monde_attente = -1.0
	if not _monde_ref.is_empty():
		var prevu: float = float(_monde_ref[0]) + (tl - float(_monde_ref[3])) * float(_monde_ref[1])
		if String(_monde_ref[2]) != Meteo.mode or absf(acc - float(_monde_ref[1])) > 0.01 or absf(t - prevu) > 2.0 + 2.0 * acc:
			_monde_seq += 1
			_monde_attente = tl if hote_id != mon_id else -1.0
			_monde_avant = []                  # (notre choix : gardé à la sortie du salon)
			_t_lignes = 0.0                    # (publié tout de suite)
	_monde_ref = [t, acc, Meteo.mode, tl]


func _arbitrer_monde(id: int, seq: int, x: Array, age: float) -> void:
	if hote_id == mon_id:
		if seq <= _monde_seq or seq > _monde_seq + 1000:
			return
		x = x.slice(0, 4)                      # (les versions des remontées restent celles de l'hôte)
	elif id != hote_id or (_monde_attente >= 0.0 and seq < _monde_seq):
		return
	var m_av: String = Meteo.mode
	_monde_seq = seq
	_monde_attente = -1.0
	_recevoir_monde(x, age)
	_monde_ref = [HeureJeu.unix_utc(), HeureJeu.acceleration, Meteo.mode, temps_local()]
	var cs: Node = main.get("commandes_skieur") if main != null else null
	if hote_id == mon_id and cs != null and cs.has_method("message"):
		cs.message("%s a changé %s" % [_nom_de(id), "la météo" if Meteo.mode != m_av else "l'heure"], 3.0)


func _monde_local() -> Array:
	var t: float = HeureJeu.unix_utc()
	return [floorf(t / 86400.0), snappedf(fposmod(t, 86400.0), 0.01), HeureJeu.acceleration, float(maxi(Meteo.MODES.find(Meteo.mode), 0)),
		VersionsRemontees.code()]


func _recevoir_monde(x: Array, age: float) -> void:
	if x.size() < 4:
		return
	if _monde_avant.is_empty():
		_monde_avant = [HeureJeu.choisie, HeureJeu.unix_utc(), HeureJeu.acceleration, temps_local(), Meteo.mode]
	var acc: float = clampf(float(x[2]), 0.0, 3600.0)
	var t: float = float(x[0]) * 86400.0 + float(x[1]) + clampf(age, 0.0, 5.0) * acc
	if absf(t - HeureJeu.unix_utc()) > 2.0 + 2.0 * acc or absf(acc - HeureJeu.acceleration) > 0.01:
		HeureJeu.caler(t, acc)
		if main != null:
			main.set("_t_jour", 0.0)
	var m: String = String(Meteo.MODES[clampi(int(x[3]), 0, Meteo.MODES.size() - 1)])
	if m != Meteo.mode:
		Meteo.prendre(m)
	if x.size() > 4 and float(x[4]) != _versions_dites and is_finite(float(x[4])):
		_versions_dites = float(x[4])
		_dire_versions(VersionsRemontees.ecart(clampf(float(x[4]), 0.0, 281474976710655.0)))


## L'hôte joue avec une autre version d'une remontée : le terrain et la ligne diffèrent, on le dit et on dit quoi faire.
func _dire_versions(noms: PackedStringArray) -> void:
	var cmd: Variant = main.get("commandes_skieur") if main != null else null
	if noms.is_empty() or cmd == null:
		return
	if "--langue=en" in OS.get_cmdline_user_args():
		cmd.message("The host plays with: %s. To see the same lift: PAST LIFTS button, same choice, restart, then join again." % ", ".join(noms), 14.0)
	else:
		cmd.message("L'hôte joue avec : %s. Pour voir la même remontée : bouton REMONTÉES D'ÉPOQUE, même choix, relance, puis rejoins le salon." % ", ".join(noms), 14.0)


func _rendre_monde() -> void:
	if _monde_avant.is_empty():
		return
	if bool(_monde_avant[0]):
		HeureJeu.caler(float(_monde_avant[1]) + (temps_local() - float(_monde_avant[3])) * float(_monde_avant[2]), float(_monde_avant[2]))
	else:
		HeureJeu.revenir_reelle(false)
	Meteo.prendre(String(_monde_avant[4]))
	_monde_avant = []
	_versions_dites = -1.0


## Tombé dans un trou du décor : place libre à côté d'un autre joueur, sur NOTRE neige (pas celle de l'autre : le relief
## diffère) ; INF si personne n'est dehors, à pied ou à ski.
func place_pres_d_un_joueur(p: Vector3) -> Vector3:
	var rel: ReliefBuilder = main.get("relief") if main != null else null
	if not connecte or rel == null or not rel.pret:
		return Vector3.INF
	var best: Vector3 = Vector3.INF
	var dmin: float = INF
	for id in pairs:
		var sn: Array = pairs[id]["snaps"]
		if sn.is_empty():
			continue
		var der: Dictionary = sn[sn.size() - 1]
		if maintenant() - float(der["tc"]) > 5.0 or der.has("l") or not int(der.get("po", 1)) in [0, 1]:
			continue
		# (sous terre, sur un quai ou un toit : on ne le rejoint pas)
		if absf(float(pairs[id].get("h_sol", 0.0))) > 1.0:
			continue
		var q: Vector3 = _v3(der["p"])
		var d: float = q.distance_to(p)
		if d >= dmin:
			continue
		for k in range(8):
			var a: float = TAU * float(k) / 8.0
			var x: float = q.x + cos(a) * 2.0
			var z: float = q.z + sin(a) * 2.0
			var y: float = rel.hauteur_sol(x, z)
			if is_finite(y) and absf(y - rel.hauteur_sol(q.x, q.z)) < 1.5:
				best = Vector3(x, y + 0.15, z)
				dmin = d
				break
	return best


var _a_eu_pannes: Dictionary = {}
## Fermeture et rangement (rangement_station.gd) : entrées à part, ignorées des versions d'avant.
var _rangement: GDScript = load("res://scripts/rangement_station.gd")
const K_VIDE: int = 7                     # « demarrer » de ce cran : le câble seul, remontée fermée (versions d'avant : simple départ)
const K_UNE: int = 9                      # « demarrer » de ce cran : sortir une seule cabine (avant : simple départ)
# (14,3 m mesurés au sommet de Leissières entre le relief fin et la maille à 50 m)
const ECART_SOL_MAX: float = 30.0


## [x, z, altitude de notre neige, notre hauteur au-dessus] à notre place ; [] à bord ou sans relief.
func _sol_local() -> Array:
	var sk: SkieurJoueur = main.get("skieur") if main != null else null
	var rel: ReliefBuilder = main.get("relief") if main != null else null
	if sk == null or not sk.actif or sk.embarque or rel == null or not rel.pret:
		return []
	var p: Vector3 = sk.global_position
	var y: float = rel.hauteur_sol(p.x, p.z)
	if not is_finite(y):
		return []
	return [clampf(p.x, -39999.0, 39999.0), clampf(p.z, -39999.0, 39999.0), clampf(y, -499.0, 5999.0), clampf(p.y - y, -999.0, 999.0)]


## Écart entre notre neige et la sienne au même point, lissé ; nul s'il est sur un quai, un pylône ou sous terre.
func _recevoir_sol(id: int, x: Array) -> void:
	var rel: ReliefBuilder = main.get("relief") if main != null else null
	if x.size() < 4 or not pairs.has(id) or rel == null or not rel.pret:
		return
	var h: float = float(x[3])
	pairs[id]["h_sol"] = h
	var sn: Array = pairs[id]["snaps"]
	var a_ski: bool = not sn.is_empty() and int(sn[sn.size() - 1].get("po", 1)) == 0
	var e: float = 0.0
	if h > -0.6 and h < (6.0 if a_ski else 0.5):
		var y: float = rel.hauteur_sol(float(x[0]), float(x[1]))
		e = y - float(x[2]) if is_finite(y) and absf(y - float(x[2])) < ECART_SOL_MAX else 0.0
	pairs[id]["ecart_sol"] = lerpf(float(pairs[id].get("ecart_sol", e)), e, 0.6)


## État publié par un joueur : seules les remontées dont il est le pilote sont prises.
func _caler(d: Dictionary, id: int) -> void:
	var rd: Node = main.get("remontees") if main != null else null
	if rd == null or id == mon_id:
		return
	var tc: float = float(d.get("tc", 0.0))
	var tl: float = temps_local()
	var age: float = maintenant() - tc
	for e in d.get("d", []):
		if not (e is Array and (e as Array).size() >= 8 and e[0] is String and e[7] is Array):
			continue
		var n: String = String(e[0])
		if n == PN_CMD:
			_recevoir_drapeaux(id, int(e[1]), int(e[5]))
			continue
		if n == NOM_MONDE:
			_arbitrer_monde(id, int(e[1]), e[7], age)
			continue
		if n == NOM_SOL:
			_recevoir_sol(id, e[7])
			continue
		if _rangement.recevoir(e, id == hote_id, age, func(nl: String) -> bool: return pilote_de(nl) == id \
				and not (_prise.has(nl) and tl - float(_prise[nl]) < ATTENTE_PRISE)):
			continue
		if n.ends_with(SUITE_PANNES):
			var np: String = n.trim_suffix(SUITE_PANNES)
			var lp: LigneRemontee = rd.call("_ligne_nommee", np)
			if lp != null and pilote_de(np) == id and not (_prise.has(np) and tl - float(_prise[np]) < ATTENTE_PRISE):
				lp.exploitation().recevoir_pannes(e[7])
			continue
		if pilote_de(n) != id or (_prise.has(n) and tl - float(_prise[n]) < ATTENTE_PRISE):
			continue
		if n.begins_with(PREFIXE_TRAIN):
			_recevoir_train(n, e, age)
			continue
		if n == PN:
			var x0: Array = e[7]
			if x0.size() >= 2 and main != null:
				var l: Array = _pn_commun(float(e[1]), float(e[2]), 1 if float(x0[0]) >= 0.0 else -1)
				main.set("pn_reseau", {"s": float(l[0]), "v": float(l[1]), "dir": int(l[2]),
					"portes": float(x0[1]) > 0.5, "urg": int(e[4]) == 3, "tc": tc})
				calages += 1
			continue
		var lg: LigneRemontee = rd.call("_ligne_nommee", n)
		if lg == null:
			continue
		# (aussi pas encore construite ici : elle naîtra dans l'état du pilote — arrêtée, au même cran)
		lg.appliquer_etat_reseau(int(e[4]), int(e[5]), float(e[6]))
		if not lg.pret:
			continue
		_cal_lignes[lg] = tl
		lg.exploitation().miroir = true
		if lg.vaetvient() and lg is Telepherique:
			(lg as Telepherique).appliquer_reseau(e[7], age)
			calages += 1
			continue
		# (tronçons jumelés : calés sur le tronçon HAUT, dont les sièges sont tous pareils ; le bas suit au même
		# facteur. Calé sur le bas, modulo son espacement, le haut pouvait rester décalé d'un siège du bas — l'autre
		# solution du jumelage — et ses sièges à mi-chemin de ceux de l'hôte)
		# (lignes à plusieurs tronçons : calées sur le tronçon du haut, toute la chaîne suit)
		if not calable(lg) or float(e[1]) < 0.0 or lg.lien(false) != null:
			continue
		if lg.navette():
			# (funitel à va-et-vient : place et sens du premier train, FunitelMarche)
			var ab_n: Array = rd.get("a_bord")
			lg.facteur_temps = LigneRemontee.FunitelMarche.recevoir(lg, float(e[1]) + float(e[2]) * age, float(e[2]),
				not ab_n.is_empty() and ab_n[0] == lg)
			calages += 1
			continue
		var ch: Array = lg.chaine() if lg.jumele() else []
		var jm: LigneRemontee = lg.lien(true)
		var vh: float = float(e[2])
		var v: float = lg.vitesse_reelle
		var f: float = 1.0
		var k: int = _reference(lg)
		# (marche pulsée : les véhicules se ressemblent d'un train au suivant, pas d'un espacement au suivant)
		var esp: float = lg._pas_pulse() if lg.pulsee() else lg.espacement
		var sh: float = float(e[1]) + vh * age
		var ecart: float = 0.0
		if k >= 0:
			ecart = wrapf(sh - float(lg._vehicules[k][1]), -esp * 0.5, esp * 0.5) if lg.pulsee() else ecart_proche(lg, sh, esp)
		if k >= 0 and absf(v) < 0.05 and absf(vh) < 0.05:
			# arrêtées toutes deux : la marche du temps n'y peut rien. Première fois depuis sa construction (on arrive
			# à une ligne arrêtée par un autre) : ses véhicules sont posés d'un coup à la place de ceux du pilote
			if int(_calees.get(lg, -1)) != lg.constructions and absf(ecart) > SAUT_CALAGE_M:
				lg.decaler_phase(ecart)
				calages += 1
			_calees[lg] = lg.constructions
		elif k >= 0 and absf(v) >= 0.3 and absf(vh - v) <= maxf(0.05, 0.08 * absf(vh)):
			# (aussi au démarrage et au freinage, pas seulement à pleine vitesse : après un arrêt les deux repartent
			# presque ensemble, l'écart est rattrapé dès qu'elles roulent)
			# (aussi après un gel de l'image, 02/12/2026 : jusqu'à un demi-espacement de retard, rattrapé en une minute à
			# quelques % — un autre joueur y était dessiné à 40 m ; sauf si l'on est soi-même à bord de la ligne)
			var ab: Array = rd.get("a_bord")
			var dessus: bool = not ab.is_empty() and (ab[0] == lg or ab[0] in ch)
			# (première fois : dès 8 m — sur une ligne à sièges très espacés, un quart d'espacement faisait 60 à 90 m, et
			# l'arrivant mettait 25 s à se caler ; banc à deux joueurs du 27/12/2026)
			var neuve: bool = int(_calees.get(lg, -1)) != lg.constructions
			if absf(ecart) > (minf(esp * 0.25, SAUT_CALAGE_NEUVE_M) if neuve else esp * 0.25) and (neuve or not dessus):
				# première fois depuis sa construction, loin de la place du pilote : d'un coup plutôt qu'en 10 s (à la
				# perche prise aussitôt arrivés, l'autre aurait été dessiné sur la perche voisine)
				# (tronçons jumelés : decaler_phase ne fait rien sur eux ; l'écart, cru rattrapé, restait — Fresse, 28 m,
				# bancs du 02/12/2026)
				if jm != null:
					if lg.decaler_jumelees(ecart / maxf(lg.vitesse, 0.1)):
						ecart = 0.0
				else:
					lg.decaler_phase(ecart)
					ecart = 0.0
			_calees[lg] = lg.constructions
			f = 1.0 if absf(ecart) < 0.02 else clampf(1.0 + ecart / (v * GAIN_CALAGE_S), 1.0 - FACTEUR_MAX,
				1.0 + FACTEUR_MAX)
			calages += 1
		lg.facteur_temps = f
		for jm2 in ch:
			if jm2 != lg:
				(jm2 as LigneRemontee).facteur_temps = f
				_cal_lignes[jm2] = tl
	for lg2 in _cal_lignes.keys():
		if not is_instance_valid(lg2) or tl - float(_cal_lignes[lg2]) > 3.0:
			if is_instance_valid(lg2):
				(lg2 as LigneRemontee).facteur_temps = 1.0
				(lg2 as LigneRemontee).exploitation().miroir = false
				(lg2 as LigneRemontee).cap_reseau = -1.0
			_cal_lignes.erase(lg2)


func _suivre_drapeaux() -> void:
	if main == null or not main.has_method("pn_drapeaux"):
		return
	var b: int = int(main.call("pn_drapeaux"))
	if b < 0:
		return
	if _drap < 0:
		_drap = b
		_drap_id = mon_id
		return
	if b == _drap:
		return
	# (commande reçue pas encore appliquée — au PC, c'est le simulateur qui la rend : on l'attend)
	if temps_local() - _drap_t_app < 1.5:
		return
	_drap = b
	_drap_seq += 1
	_drap_id = mon_id


func _prio_drapeaux(id: int) -> int:
	return 1 << 30 if id == hote_id else -id


func _recevoir_drapeaux(id: int, seq: int, b: int) -> void:
	if seq < _drap_seq or (seq == _drap_seq and _prio_drapeaux(id) <= _prio_drapeaux(_drap_id)):
		return
	_drap_seq = seq
	_drap_id = id
	if b != _drap and main != null and main.has_method("appliquer_pn_drapeaux"):
		_drap = b
		_drap_t_app = temps_local()
		main.call("appliquer_pn_drapeaux", b)


# --- pilotage ---------------------------------------------------------------------------------------------

## Commande du joueur sur une ligne (ExploitationRemontee.commande : poste, pupitre) : on en demande la main.
func _geste_ligne(lg: LigneRemontee, ordre: String = "", arg: Variant = null) -> void:
	if _ordre_distant or not connecte or lg == null or not is_instance_valid(lg) or _re.search(String(lg.name)) == null:
		return
	_demander(String(lg.name))
	lg.exploitation().miroir = false          # (notre geste : nos règles, le temps que la main arrive)
	# la commande elle-même part à tout le salon : chacun l'exécute, pilote ou pas (l'arrêt d'un joueur qui n'a pas
	# la main n'est plus défait par l'état du pilote, et une ligne pas encore construite chez l'autre naît arrêtée)
	if ordre in ORDRES and _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		var k: int = clampi(int(arg) if ordre == "cran" and arg != null else lg.cran, 0, 9)
		# (bouton des usagers : « urgence » de cran K_USAGER, que le relais laisse passer tel quel)
		if ordre == "urgence" and arg is String and arg == "usager":
			k = K_USAGER
		elif ordre == "demarrer":
			k = K_UNE if arg is String and arg == "une" else (K_VIDE if arg is String and arg == "vide" else 0)
		_envoyer_txt(JSON.stringify({"t": "cmd", "l": String(lg.name), "a": 2, "o": ordre, "k": k, "tc": maintenant()}), true)


## Commande d'une remontée faite par un autre joueur : exécutée ici comme au poste (construite ou pas).
func _executer_ordre(d: Dictionary) -> void:
	var o: String = String(d.get("o", ""))
	var lt: Dictionary = _ligne_train(String(d.get("l", "")))
	if not lt.is_empty() and o in ["demarrer", "arreter", "cran"]:
		_trains().call("commander", lt, o, int(d.get("k", lt["cran"])))
		_trains_vus[String(d["l"])] = [bool(lt["marche"]), int(lt["cran"]), bool(lt.get("portes_voie", false))]
		return
	var rd: Node = main.get("remontees") if main != null else null
	if not (o in ORDRES) or rd == null:
		return
	var lg: LigneRemontee = rd.call("_ligne_nommee", String(d.get("l", "")))
	if lg == null or not is_instance_valid(lg):
		return
	_ordre_distant = true
	var k: int = int(d.get("k", lg.cran))
	var usager: bool = o == "urgence" and k == K_USAGER
	var une: bool = o == "demarrer" and k == K_UNE
	lg.exploitation().commande(o, k if o == "cran" else ("usager_distant" if usager else ("une" if une else ("vide" if o == "demarrer" and k == K_VIDE else null))))
	_ordre_distant = false


## Mener le funiculaire (hors mode skieur) : on en demande la main, renouvelée toutes les 10 s.
## Programme PC (client_mode : le pupitre Python mène la rame, même quand on skie) : la main toujours demandée — un
## autre hôte publiait sa rame, que le pupitre remettait à sa place à l'image suivante : la rame sautait (PLAN DU
## 11/12, item 6).
func _gestes_locaux() -> void:
	_t_pn -= 0.1
	if main != null and main.get("physics") != null and (not bool(main.get("mode_skieur")) or bool(main.get("client_mode"))) and _t_pn <= 0.0:
		_t_pn = 10.0
		_demander(PN)


## Geste au pupitre du PC (client_mode) : on demande la main sur le funiculaire.
func demander_pn() -> void:
	if connecte:
		if pilote_de(PN) != mon_id:
			_prise[PN] = temps_local()
		if hote_id == mon_id:
			_arbitrer(PN_GESTE, mon_id)
		else:
			_demander(PN)                      # (hôte d'une version d'avant : il ne connaît que ce nom)
			_envoyer_txt(JSON.stringify({"t": "cmd", "l": PN_GESTE, "a": 0}), true)
		# (invité : l'état reçu juste avant le geste était encore rejoué et effaçait l'arrêt d'urgence avant la réponse)
		if hote_id != mon_id and pilote_de(PN) != mon_id and main != null:
			main.set("pn_reseau", {})


func _demander(n: String) -> void:
	if hote_id == mon_id:
		_arbitrer(n, mon_id)
		return
	if pilote_de(n) != mon_id:
		_prise[n] = temps_local()
	_envoyer_txt(JSON.stringify({"t": "cmd", "l": n, "a": 0}), true)


## (hôte) Demande de la main sur une remontée : accordée au dernier geste ; funiculaire sans geste : si le demandeur l'a
## déjà, ou si personne n'y a touché depuis BAIL_S. Les pilotes sont republiés dans tous les cas.
func _arbitrer(n: String, id: int) -> void:
	if _re.search(n) == null:
		return
	# (le dernier qui touche au poste commande : refusée pendant une minute, la main laissait sans effet les portes, le sens
	# ou la consigne de l'autre joueur, effacés par l'état du premier. Sauf le funiculaire, dont la main se redemande
	# toutes les 10 s sans geste ; un vrai geste à son pupitre arrive sous PN_GESTE)
	var geste: bool = n != PN
	if n == PN_GESTE:
		n = PN
	var t: float = maintenant()
	var cur: int = pilote_de(n)
	if geste or cur == id or t - float(_bail.get(n, -1e9)) > BAIL_S:
		if id == hote_id:
			pilotes.erase(n)
		else:
			pilotes[n] = id
		_bail[n] = t
		_maj_pilote_local(n)
	_publier_pilotes()


func _expirer_bails() -> void:
	var t: float = maintenant()
	var change_p: bool = false
	for n in pilotes.keys():
		if t - float(_bail.get(n, -1e9)) > BAIL_S:
			pilotes.erase(n)
			change_p = true
	if change_p or not pilotes.is_empty():
		_publier_pilotes()


func _publier_pilotes() -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var d: Array = []
	for n in pilotes:
		d.append([n, int(pilotes[n])])
		if d.size() >= 24:
			break
	_envoyer_txt(JSON.stringify({"t": "pilotes", "d": d}), true)


func _recevoir_pilotes(d: Array) -> void:
	pilotes.clear()
	for e in d:
		pilotes[String(e[0])] = int(e[1])
	for n in _prise.keys():
		_maj_pilote_local(n)
		# (réponse à une autre demande, partie avant la nôtre : notre geste reste protégé jusqu'à ATTENTE_PRISE)
		if pilote_de(n) == mon_id or temps_local() - float(_prise[n]) >= ATTENTE_PRISE:
			_prise.erase(n)
	for n2 in pilotes:
		_maj_pilote_local(n2)


## Remontée dont nous devenons le pilote : plus rien de reçu n'y est appliqué.
func _maj_pilote_local(n: String) -> void:
	if pilote_de(n) != mon_id or main == null:
		return
	if n == PN:
		main.set("pn_reseau", {})
		return
	var rd: Node = main.get("remontees")
	var lg: LigneRemontee = rd.call("_ligne_nommee", n) if rd != null else null
	if lg != null:
		lg.facteur_temps = 1.0
		lg.cap_reseau = -1.0
		_cal_lignes.erase(lg)


# --- rendu des autres -------------------------------------------------------------------------------------

## Position, cap et posture d'un pair au temps commun t (interpolés, ou extrapolés au plus EXTRAPOLATION_MAX).
func etat_pair(id: int, t: float) -> Dictionary:
	if not pairs.has(id):
		return {}
	var sn: Array = pairs[id]["snaps"]
	if sn.is_empty():
		return {}
	var a: Dictionary = sn[0]
	var b: Dictionary = sn[0]
	for k in range(sn.size()):
		if float(sn[k]["tc"]) <= t:
			a = sn[k]
			b = sn[mini(k + 1, sn.size() - 1)]
	var pa: Vector3 = Vector3(a["p"][0], a["p"][1], a["p"][2])
	var pb: Vector3 = Vector3(b["p"][0], b["p"][1], b["p"][2])
	var ta: float = float(a["tc"])
	var tb: float = float(b["tc"])
	var p: Vector3
	var cap: float
	var ref: Dictionary = a
	if tb > ta + 1e-4 and t <= tb:
		var f: float = clampf((t - ta) / (tb - ta), 0.0, 1.0)
		p = pa.lerp(pb, f)
		cap = lerp_angle(float(a["cap"]), float(b["cap"]), f)
		ref = a if f < 0.5 else b
	else:
		var der: Dictionary = sn[sn.size() - 1]
		var pd: Vector3 = Vector3(der["p"][0], der["p"][1], der["p"][2])
		var vd: Vector3 = Vector3(der["v"][0], der["v"][1], der["v"][2])
		p = pd + vd * clampf(t - float(der["tc"]), 0.0, EXTRAPOLATION_MAX)
		cap = float(der["cap"])
		ref = der
	var out: Dictionary = {"p": p, "cap": cap, "po": int(ref["po"])}
	# à ski ou à pied sur la neige : sur NOTRE neige (reliefs différents d'un appareil à l'autre : il était vu enfoncé)
	if not ref.has("l") and int(ref["po"]) in [0, 1]:
		out["p"] = p + Vector3.UP * float((pairs[id] as Dictionary).get("ecart_sol", 0.0))
	# passager d'une dameuse : à sa place dans NOTRE dessin de la dameuse de son conducteur (DameusePilote)
	if String(ref.get("l", "")).begins_with(DameusePilote.PREFIXE_RESEAU):
		var dp: Node = main.get("dameuse_pilote") if main != null else null
		var xd: Variant = dp.call("repere_conducteur", String(ref["l"]).trim_prefix(DameusePilote.PREFIXE_RESEAU).to_int()) if dp != null else null
		if xd is Transform3D:
			out["p"] = (xd as Transform3D) * Vector3(ref["o"][0], ref["o"][1], ref["o"][2])
			out["cap"] = DameusePilote._yaw_de(xd as Transform3D)
			out["bord"] = true
		return out
	# au poste d'une dameuse : assis au poste de NOTRE dessin de sa dameuse (lissée sur son dernier état : la position
	# publiée, interpolée en retard, le laissait plusieurs mètres derrière sa cabine lancée)
	if ref.has("dam"):
		var dp2: Node = main.get("dameuse_pilote") if main != null else null
		var xc: Variant = dp2.call("repere_conducteur", id) if dp2 != null else null
		if xc is Transform3D:
			out["p"] = (xc as Transform3D) * (DameusePilote.oeil() - Vector3(0.0, DameusePilote.OEIL_ASSIS, 0.0))
			out["cap"] = DameusePilote._yaw_de(xc as Transform3D)
			out["po"] = 2
			out["bord"] = true
		return out
	# à bord : dans le véhicule de notre ligne qui est à sa place
	if ref.has("l"):
		var pv: Vector3 = _place_a_bord(id, ref, t)
		if pv != Vector3.INF:
			out["p"] = pv
			out["bord"] = true
		# assis : sa position est celle de ses pieds, devant l'assise ; le corps assis (SkieursDistants, origine sous le
		# bassin) recule d'autant, comme chez lui (SkieurJoueur.asseoir) — il flottait 0,42 m devant le siège
		if int(out["po"]) == 2:
			out["p"] = (out["p"] as Vector3) + Basis(Vector3.UP, float(out["cap"])) * Vector3(0.0, 0.0, SkieurJoueur.RECUL_ASSIS)
	return out


func _place_a_bord(id: int, ref: Dictionary, t: float) -> Vector3:
	var rd: Node = main.get("remontees") if main != null else null
	if rd == null:
		return Vector3.INF
	var o0: Vector3 = Vector3(ref["o"][0], ref["o"][1], ref["o"][2])
	if String(ref["l"]).begins_with(PREFIXE_TRAIN):
		var xt: Variant = repere_voiture_train(String(ref["l"]), int(ref["i"]))
		return (xt as Transform3D) * o0 if xt != null else Vector3.INF
	if String(ref["l"]) == PN:
		# (rames du funiculaire calées : la même rame, à la même place)
		var rame: Node3D = _rame_locale(int(ref["i"]))
		return rame.global_transform * o0 if rame != null else Vector3.INF
	var lg: LigneRemontee = rd.call("_ligne_nommee", String(ref["l"]))
	if lg == null or not lg.pret or lg._vehicules.is_empty():
		return Vector3.INF
	if lg.vaetvient():
		# (va-et-vient calés d'état complet : le même véhicule, par son numéro)
		var iv: int = int(ref["i"])
		if iv < 0 or iv >= lg._vehicules.size() or not lg.vehicule_a_jour(iv):
			return Vector3.INF
		return lg.vehicule(iv).global_transform * o0
	if lg.longueur_boucle <= 0.0:
		return Vector3.INF
	var cle: String = "%s:%d" % [ref["l"], int(ref["i"])]
	var pr: Dictionary = pairs[id]
	# notre véhicule le plus proche de son abscisse (calées : le même endroit). Revu à chaque fois : choisi une fois
	# pour toutes, il restait faux si les véhicules n'étaient pas encore calés quand il est monté (le calage les
	# déplaçait ensuite sous lui) ; gardé tant qu'il reste assez près (pas de bascule d'un véhicule à l'autre)
	var s: float = float(ref["s"]) + lg.vitesse_reelle * lg.sens_marche() * clampf(t - float(ref["tc"]), 0.0, 1.0)
	var pv: Array = vehicule_proche(lg, s)
	var cur: int = int(pr.get("veh", -1)) if String(pr["choix"]) == cle else -1
	# Montés ensemble (l'un a rejoint le véhicule de l'autre) et nous à bord de cette ligne : il est dans NOTRE véhicule,
	# quel que soit l'écart de phase des deux appareils (retour du 07/12/2026, deux tablettes : « on saute d'une cabine
	# à l'autre » — le plus proche de son abscisse changeait quand l'une des deux prenait du retard)
	var ab: Array = rd.get("a_bord")
	var av: int = int(ref["av"]) if (ref.get("av") is float or ref.get("av") is int) else -1
	if lg.navette():
		# (mêmes trains, mêmes numéros partout : à 8 m/s, le retard d'affichage valait l'écart de deux cabines d'un train,
		# et l'autre était dessiné dans la cabine voisine)
		pr["choix"] = cle
		pr["veh"] = clampi(int(ref["i"]), 0, lg._vehicules.size() - 1)
	elif ab.size() >= 2 and ab[0] == lg and int(ab[1]) >= 0 and int(ab[1]) < lg._vehicules.size() \
			and ((av == mon_id and mon_id >= 0) or int(rd.get("ensemble_id")) == id):
		pr["choix"] = cle
		pr["veh"] = int(ab[1])
	elif cur >= 0 and cur < lg._vehicules.size() and absf(wrapf(float(lg._vehicules[cur][1]) - s,
			-lg.longueur_boucle * 0.5, lg.longueur_boucle * 0.5)) < ecart_voisins(lg) * 0.35:
		pass
	elif int(pv[0]) < 0 or float(pv[1]) > lg.espacement:
		return Vector3.INF
	else:
		pr["choix"] = cle
		pr["veh"] = int(pv[0])
	var jv: int = int(pr["veh"])
	if not lg.vehicule_a_jour(jv):
		return Vector3.INF
	var o: Vector3 = Vector3(ref["o"][0], ref["o"][1], ref["o"][2])
	# (version allégée : loin du skieur, le nœud du véhicule n'est plus déplacé, le joueur y restait figé jusqu'à 65 m de
	# sa vraie place — banc réseau, 02/12/2026 ; la place vient alors du câble)
	var nv: Node3D = lg.vehicule(jv)
	var pc: Vector3 = lg._pos_vehicule(jv, float(lg._vehicules[jv][1]))
	# (à plat, et la place prise avec la flèche du câble chargé — LigneRemontee._lod_pose — : jusqu'à 7 m sur un funitel, le
	# joueur était dessiné au-dessus de sa cabine ; banc à deux joueurs du 27/12/2026)
	if Vector2(nv.position.x - pc.x, nv.position.z - pc.z).length() > 3.0:
		var xl: Transform3D = lg._lod_pose(jv)
		return lg.global_transform * xl.origin + lg.global_transform.basis * xl.basis * o
	return nv.global_transform * o


## Écart (signé, le long de la boucle) entre l'abscisse `sh` du véhicule de référence du pilote et le plus proche de
## nos véhicules en ligne. Pris modulo l'espacement, il était faux là où les véhicules en ligne ne sont pas à
## l'espacement de la ligne : 3S des Grands Montets, 319,8 m en ligne pour 313,9 m d'espacement — 5,9 m d'erreur par
## véhicule d'écart entre la référence du pilote et la nôtre, une ligne qui s'éloignait de 30 m au lieu de se caler
## (essai à deux du 15/12/2026). Sans véhicule en ligne : modulo l'espacement, comme avant.
static func ecart_proche(lg: LigneRemontee, sh: float, esp: float) -> float:
	var L: float = lg.longueur_boucle
	var best: float = INF
	for j in range(lg._vehicules.size()):
		if lg.zone_vehicule(j) != "ligne":
			continue
		var d: float = wrapf(sh - float(lg._vehicules[j][1]), -L * 0.5, L * 0.5)
		if absf(d) < absf(best):
			best = d
	if best == INF:
		var k: int = _reference(lg)
		return wrapf(sh - float(lg._vehicules[k][1]), -esp * 0.5, esp * 0.5) if k >= 0 else 0.0
	return best


## Écart entre deux véhicules voisins : l'espacement, ou en marche pulsée l'écart des cabines d'un même train (gardé à
## l'espacement de la ligne, un joueur restait dessiné dans la cabine voisine de la sienne, 6 m plus loin).
static func ecart_voisins(lg: LigneRemontee) -> float:
	return clampf(lg._pulse("ecart", 6.0), 3.0, 40.0) if lg.pulsee() else lg.espacement


## Notre véhicule le plus proche de l'abscisse `s` d'une ligne : [indice, distance] ([-1, INF] sans véhicule).
static func vehicule_proche(lg: LigneRemontee, s: float) -> Array:
	var best: int = -1
	var dmin: float = INF
	for j in range(lg._vehicules.size()):
		var dj: float = absf(wrapf(float(lg._vehicules[j][1]) - s, -lg.longueur_boucle * 0.5, lg.longueur_boucle * 0.5))
		if dj < dmin:
			dmin = dj
			best = j
	return [best, dmin]


## Pairs sur la perche `i` de la ligne `lg` (dernier état reçu, ramené à notre véhicule) : [[id, place], …], la place
## d'après son décalage en travers sur l'archet (-1 tant qu'il est encore au milieu).
func _sur_la_perche(lg: LigneRemontee, i: int) -> Array:
	var out: Array = []
	if lg == null or lg.longueur_boucle <= 0.0:
		return out
	for id in pairs:
		var sn: Array = pairs[id]["snaps"]
		if sn.is_empty():
			continue
		var der: Dictionary = sn[sn.size() - 1]
		if String(der.get("l", "")) != String(lg.name):
			continue
		var s: float = float(der["s"]) + lg.vitesse_reelle * lg.sens_marche() * clampf(maintenant() - float(der["tc"]), 0.0, 1.0)
		var pv: Array = vehicule_proche(lg, s)
		if int(pv[0]) != i or float(pv[1]) > lg.espacement * 0.35:
			continue
		var ox: float = float(der["o"][0])
		out.append([int(id), (1 if ox > 0.0 else 0) if absf(ox) > 0.15 else -1])
	return out


## (RemonteesDomaine.autres_joueurs) Les autres joueurs du salon : [[position, ligne où il est à bord ou ""], …].
func liste_joueurs() -> Array:
	var out: Array = []
	for id in pairs:
		var sn: Array = pairs[id]["snaps"]
		if sn.is_empty() or maintenant() - float(sn[sn.size() - 1]["tc"]) > 3.0:
			continue
		var e: Dictionary = etat_pair(id, maintenant() - delai(id))
		if not e.is_empty():
			out.append([e["p"], String(sn[sn.size() - 1].get("l", ""))])
	return out


## (RemonteesDomaine.compagnons) Joueurs à bord de la ligne : [[véhicule chez nous, décalage en travers], …] ; états de
## moins de 2 s.
func compagnons_a_bord(lg: LigneRemontee) -> Array:
	var out: Array = []
	if lg == null or (lg.longueur_boucle <= 0.0 and not lg.vaetvient()):
		return out
	for id in pairs:
		var sn: Array = pairs[id]["snaps"]
		if sn.is_empty():
			continue
		var der: Dictionary = sn[sn.size() - 1]
		if String(der.get("l", "")) != String(lg.name) or maintenant() - float(der["tc"]) > 2.0:
			continue
		# (va-et-vient calés d'état complet : le même véhicule, par son numéro)
		var age: float = maxf(maintenant() - float((pairs[id] as Dictionary).get("t_ligne", -1.0e9)), 0.0)
		if lg.vaetvient() or lg.navette():
			out.append([int(der.get("i", -1)), float(der["o"][0]), float(der["o"][2]), int(id), age])
			continue
		var pv: Array = vehicule_proche(lg, float(der["s"]) + lg.vitesse_reelle * lg.sens_marche() * clampf(maintenant() - float(der["tc"]), 0.0, 1.0))
		if int(pv[0]) >= 0 and float(pv[1]) <= lg.espacement * 0.35:
			out.append([int(pv[0]), float(der["o"][0]), float(der["o"][2]), int(id), age])
	return out


## (RemonteesDomaine.choix_place_perche) Place à prendre sur la perche `i` : l'autre, si un joueur y est déjà.
func place_perche(lg: LigneRemontee, i: int) -> int:
	for e in _sur_la_perche(lg, i):
		if int(e[1]) >= 0:
			return 1 - int(e[1])
	return 0


## Perche à une place : pas avant que celui qui vient de partir soit à ECART_DEPART m, ni tant qu'un joueur d'identifiant
## plus petit attend au même départ (il part d'abord ; s'il ne part pas en ATTENTE_AUTRE s, on passe).
const ECART_DEPART: float = 7.0
const ATTENTE_AUTRE: float = 25.0


func perche_libre(lg: LigneRemontee, depart: Vector3, attente: float) -> bool:
	for id in pairs:
		var sn: Array = pairs[id]["snaps"]
		if sn.is_empty():
			continue
		var der: Dictionary = sn[sn.size() - 1]
		if maintenant() - float(der["tc"]) > 3.0:
			continue
		if String(der.get("l", "")) == String(lg.name):
			var s: float = float(der["s"]) + lg.vitesse_reelle * lg.sens_marche() * clampf(maintenant() - float(der["tc"]), 0.0, 1.0)
			if fposmod(s - lg.s_lancement(), maxf(lg.longueur_boucle, 1.0)) < ECART_DEPART:
				return false
		elif not der.has("l") and int(id) < mon_id and int(der.get("po", 1)) == 0 and attente < ATTENTE_AUTRE:
			if Vector2(float(der["p"][0]) - depart.x, float(der["p"][2]) - depart.z).length() < 2.0:
				return false
	return true


## Bollin–Fresse séparé avant d'entrer dans le salon : remis en mixé (le mode de tous), sinon les sièges ne s'accordent pas.
func _remettre_mixte() -> void:
	var rd: Node = main.get("remontees") if main != null else null
	if rd == null:
		return
	for e in rd.get("lignes"):
		var lg: LigneRemontee = e[0]
		if is_instance_valid(lg) and lg.separe and lg.jumelee != null and is_instance_valid(lg.jumelee):
			lg.separe = false
			lg.jumelee.separe = false
			(lg if lg.role == "haut" else lg.jumelee).synchroniser()


## Deux joueurs partis ensemble sur la même perche, à la même place : celui dont l'identifiant est le plus grand
## change de côté (chacun le sait de son côté, sans échange de plus).
func _places_perche() -> void:
	var rd: RemonteesDomaine = main.get("remontees") if main != null else null
	if rd == null or rd.a_bord.size() < 6 or String(rd.a_bord[5]) != "perche":
		return
	var lg: LigneRemontee = rd.a_bord[0]
	var k: int = rd.place_perche()
	for e in _sur_la_perche(lg, int(rd.a_bord[1])):
		if int(e[1]) == k and int(e[0]) < mon_id:
			rd.changer_place_perche(1 - k)
			return


func _dessiner() -> void:
	if main == null:
		return
	if dessin == null or not is_instance_valid(dessin):
		dessin = SkieursDistants.new()
		main.add_child(dessin)
	var liste: Array = []
	var carte: Array = []
	var cordes_vues: Array = []
	for id in pairs:
		var t: float = maintenant() - delai(id)
		var e: Dictionary = etat_pair(id, t)
		if e.is_empty():
			continue
		var cd: Dictionary = corde_pair(id, t)
		if not cd.is_empty():
			# (jamais sous NOTRE neige : le relief diffère d'un appareil à l'autre)
			var pc: Vector3 = cd["p"]
			var rel_c: Node = main.get("relief") if main != null else null
			if rel_c != null:
				var ys: float = rel_c.hauteur_sol(pc.x, pc.z)
				if is_finite(ys) and pc.y < ys and ys - pc.y < ECART_SOL_MAX:
					pc.y = ys
			e["p"] = pc
			e["po"] = 2
			e["cap"] = float(e["cap"]) + float(cd["psi"])
			e.erase("bord")
			cordes_vues.append([id, cd["a"], pc])
		pairs[id]["rendu"] = e
		liste.append([e["p"], e["cap"], e["po"], pairs[id]["c"], pairs[id]["nom"]])
		carte.append([Vector2((e["p"] as Vector3).x, (e["p"] as Vector3).z), pairs[id]["c"], pairs[id]["nom"], e["cap"]])
	dessin.poser(liste)
	_carte_distants(carte)
	_cacher_cordes(cordes_vues)
	_tenir_lignes_corde()


## Lignes sous lesquelles un autre joueur descend à la corde (phase 1, nouvelles depuis moins de 8 s) : elles restent
## à l'arrêt jusqu'à ce qu'il soit au sol, chez leur pilote comme chez nous (LigneRemontee.corde_tiers).
var _lignes_tenues: Dictionary = {}


func _tenir_lignes_corde() -> void:
	var rd: Node = main.get("remontees") if main != null and is_instance_valid(main) else null
	var tenues: Dictionary = {}
	if rd != null:
		for id in cordes:
			var c: Dictionary = cordes[id]
			if int(c.get("ph", -1)) == 1 and temps_local() - float(c.get("t", -1e9)) < 8.0:
				var lg: Node = rd.get_node_or_null(NodePath(String(c["l"])))
				if lg is LigneRemontee:
					tenues[String(c["l"])] = lg
	for n in _lignes_tenues:
		if not tenues.has(n) and is_instance_valid(_lignes_tenues[n]):
			(_lignes_tenues[n] as LigneRemontee).corde_tiers = false
	for n in tenues:
		(tenues[n] as LigneRemontee).corde_tiers = true
	_lignes_tenues = tenues


func _carte_distants(l: Array) -> void:
	var cs: Node = main.get("commandes_skieur") if main != null else null
	if cs != null and cs.get("carte") != null:
		cs.carte.distants = l


# --- piques (21/11/2026) ------------------------------------------------------------------------------------

## Nouvel hôte annoncé par le relais : pique si ce n'est plus le même (pas au premier accueil).
func _changer_hote(h: int) -> void:
	if h != hote_id and hote_id != -1 and h != -1:
		if h == mon_id:
			guet.signaler("HOTE_MOI", temps_local())
		elif pairs.has(h):
			guet.signaler("HOTE_AUTRE", temps_local(), String(pairs[h]["nom"]))
	hote_id = h


## Deux fois par seconde : la situation pour GuetReseau, et la pique qu'il choisit, s'il en choisit une.
func _guetter(delta: float) -> void:
	_seul_s = _seul_s + delta if connecte and pairs.is_empty() else 0.0
	_t_guet -= delta
	if _t_guet > 0.0 or main == null:
		return
	_t_guet = 0.5
	var r: Array = guet.observer(temps_local(), observation(), 0.5)
	if r.is_empty():
		return
	var cs: Node = main.get("commandes_skieur")
	if cs == null or not cs.has_method("pique"):
		return
	var lang: String = "fr"
	var ch: Variant = main.get("challenge")
	if ch != null and ch.get("lang") != null:
		lang = String(ch.lang)
	var t: String = PiquesReseau.texte("RESEAU_" + String(r[0]), lang, String(r[1]), float(r[2]), float(r[3]))
	if t != "":
		cs.pique(t, 7.0)
		main.set("_pique_attente", 12.0)     # (les autres piques du skieur laissent la place)


## Situation vue par le guet des piques (bancs : appelable seule).
func observation() -> Dictionary:
	var o: Dictionary = {"connecte": connecte, "latence": _rtt, "seul_s": _seul_s, "pairs": [],
		"pilote_ici": "", "urgence_ici": "", "a_bord": false, "ma_vitesse": 0.0}
	var sk: Node3D = main.get("skieur") if main != null else null
	if sk == null or not is_instance_valid(sk):
		return o
	var moi: Vector3 = sk.global_position
	var mv: Vector3 = sk.get("velocity") if sk.get("velocity") != null else Vector3.ZERO
	o["ma_vitesse"] = mv.length()
	var rd: Node = main.get("remontees")
	var ab: Array = rd.get("a_bord") if rd != null else []
	# (seuls entre joueurs : aucun autre passager dans le véhicule ; pas aux téléskis)
	if ab.size() >= 2 and ab[0] is LigneRemontee and is_instance_valid(ab[0]) and not (ab[0] as LigneRemontee).teleski():
		var lb: LigneRemontee = ab[0]
		var ib: int = int(ab[1])
		if lb is Telepherique:
			o["prive"] = not (lb is Funival) and (lb as Telepherique).passagers_cabine(ib) == 0
		else:
			o["prive"] = lb.zone_vehicule(ib) == "ligne" and lb.passagers(ib, lb._cote(lb.vehicule(ib).position) == signf(lb._x_brin(true))) == 0
	o["a_bord"] = not ab.is_empty() or (main.has_method("_rame_du_skieur") and main.call("_rame_du_skieur") != null)
	for id in pairs:
		var e: Dictionary = pairs[id].get("rendu", {})
		if e.is_empty():
			continue
		var p: Vector3 = e["p"]
		var sn: Array = pairs[id]["snaps"]
		var v: Vector3 = Vector3.ZERO
		if not sn.is_empty():
			var der: Dictionary = sn[sn.size() - 1]
			v = Vector3(der["v"][0], der["v"][1], der["v"][2])
		o["pairs"].append({"nom": String(pairs[id]["nom"]), "dist": moi.distance_to(p), "v_rel": (v - mv).length(),
			"vitesse": v.length(), "skie": int(e.get("po", 1)) in [0, 4], "bord": bool(e.get("bord", false))})
	# la remontée où l'on est : son pilote (s'il a pris la main) et son arrêt d'urgence
	var lg: LigneRemontee = null
	if not ab.is_empty() and ab[0] is LigneRemontee:
		lg = ab[0]
	elif rd != null and rd.has_method("ligne_courante"):
		lg = rd.call("ligne_courante", moi)
	if lg != null and is_instance_valid(lg):
		var n: String = String(lg.name)
		var pil: int = int(pilotes.get(n, hote_id))
		if pilotes.has(n) and pil != mon_id and pairs.has(pil):
			o["pilote_ici"] = String(pairs[pil]["nom"])
		if lg.etat == "urgence" and pil != mon_id and pairs.has(pil):
			o["urgence_ici"] = String(pairs[pil]["nom"])
	return o


# --- descente à la corde, chacun son tour (retour d'utilisateur du 21/11/2026) -------------------------------
## Celui qui doit descendre se signale (corde, phase 0) ; l'hôte range les demandes voisines en files (FileCorde)
## et les publie ; on ne part que premier de sa file et personne de son groupe en descente. Celui qui descend
## publie son pendule à 10 Hz (ancrage, position, rotation, longueur de corde) : les autres le voient au bout de sa
## corde ; au sol, son bilan (tours, balancement) pour les comparaisons. Sans file de l'hôte après
## CORDE_ATTENTE_FILE_S, ordre par identifiant (ordre d'arrivée au salon).

const CORDE_PERIODE_ATTENTE: float = 0.5
const CORDE_PERIODE_DESCENTE: float = 0.1
const CORDE_ATTENTE_FILE_S: float = 3.0
const CORDE_SEUL_S: float = 1.0               # seul à demander : on part après ce délai (une demande voisine en vol)
const CORDE_OMEGA_AUTRE: float = 0.5          # rad/s : « il tourne »
const CORDE_ANGLE_AUTRE: float = 0.12         # rad (7°) : « il balance »
const CORDE_TRAINE_S: float = 8.0
const CORDE_BILAN_S: float = 300.0
## Celui qui descend ne sort de la file qu'au sol (phase 2) ou en quittant le salon (« depart ») ; son silence ne
## compte qu'au-delà de ce délai (une image figée de plusieurs secondes, chez lui ou chez nous, sur une machine
## chargée, laissait sinon le suivant partir pendant qu'il descendait encore — suite des bancs du 21/11/2026).
const CORDE_SILENCE_DESCENTE_S: float = 20.0


static func _v3(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() == 3 else Vector3.ZERO


static func _proches(l1: String, s1: float, l2: String, s2: float) -> bool:
	return l1 == l2 and absf(s1 - s2) <= FileCorde.ECART_GROUPE_M


func _envoyer_json(o: Dictionary) -> void:
	_envoyer_txt(JSON.stringify(o), true)


## Débit vers le relais (retour du 27/11/2026, « corrige la descente à la corde ») : le relais coupe au-delà de
## 20 messages par seconde (seau de jetons, rafale 30 : salons.py DEBIT_PAR_S, RAFALE). L'hôte en descente à la
## corde en envoyait autant — corde à 10 Hz, état, remontées, file — et, sur une machine qui rattrape des images
## en retard, davantage par seconde réelle : coupé, il revenait sous un autre identifiant, son voisin le croyait
## parti et descendait en même temps. Même seau ici, sur l'horloge réelle, un peu en dessous : les messages
## secondaires (position, état des remontées, horloge) cèdent la place quand il se vide, les autres gardent une
## réserve.
const SEAU_DEBIT: float = 17.0
const SEAU_RAFALE: float = 26.0
const SEAU_RESERVE: float = 8.0
var _seau: float = SEAU_RAFALE
var _seau_us: int = 0


func _jeton(prio: bool) -> bool:
	var now: int = Time.get_ticks_usec()
	if _seau_us > 0:
		_seau = minf(SEAU_RAFALE, _seau + float(now - _seau_us) * 1e-6 * SEAU_DEBIT)
	_seau_us = now
	if _seau < (1.0 if prio else SEAU_RESERVE):
		return false
	_seau -= 1.0
	return true


func _envoyer_txt(txt: String, prio: bool) -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if _jeton(prio):
		_ws.send_text(txt)


func _nom_de(id: int) -> String:
	return String(pairs[id]["nom"]) if pairs.has(id) else ""


## Corde d'un pair en descente au temps commun t : {"a", "p", "psi"} interpolés, ou {}.
func corde_pair(id: int, t: float) -> Dictionary:
	var c: Dictionary = cordes.get(id, {})
	if c.is_empty() or int(c["ph"]) != 1 or temps_local() - float(c["t"]) > 1.5:
		return {}
	var sn: Array = c["snaps"]
	if sn.is_empty():
		return {}
	var a: Dictionary = sn[0]
	var b: Dictionary = sn[0]
	for k in range(sn.size()):
		if float(sn[k]["tc"]) <= t:
			a = sn[k]
			b = sn[mini(k + 1, sn.size() - 1)]
	var f: float = 0.0
	if float(b["tc"]) > float(a["tc"]) + 1e-4:
		f = clampf((t - float(a["tc"])) / (float(b["tc"]) - float(a["tc"])), 0.0, 1.0)
	return {"a": _v3(a["a"]).lerp(_v3(b["a"]), f), "p": _v3(a["p"]).lerp(_v3(b["p"]), f),
		"psi": lerpf(float(a["psi"]), float(b["psi"]), f)}


func _recevoir_corde(d: Dictionary) -> void:
	var id: int = int(d.get("id", -1))
	if id == mon_id or id < 0:
		return
	var ph: int = int(d["ph"])
	var l: String = String(d["l"])
	var s: float = float(d["s"])
	var c: Dictionary = cordes.get(id, {})
	var avant: int = int(c.get("ph", -1))
	if c.is_empty() or (avant == 2 and ph < 2):
		c = {"snaps": [], "vu": {}, "bilan": {}}
	c["ph"] = ph
	c["l"] = l
	c["s"] = s
	c["t"] = temps_local()
	cordes[id] = c
	if hote_id == mon_id:
		file_corde.noter(id, l, s, ph, maintenant())
	var voisin: bool = not _ma_corde.is_empty() and _proches(l, s, String(_ma_corde["l"]), float(_ma_corde["s"]))
	var nom_p: String = _nom_de(id)
	if ph == 1:
		var sn: Array = c["snaps"]
		sn.append({"tc": float(d["tc"]), "a": d["a"], "p": d["p"], "psi": float(d["psi"])})
		sn.sort_custom(func(x, y) -> bool: return float(x["tc"]) < float(y["tc"]))
		while sn.size() > 24:
			sn.pop_front()
		if avant != 1 and voisin and int(_ma_corde["ph"]) == 0:
			guet.signaler("CORDE_AUTRE_DESCEND", temps_local(), nom_p)
		# sa physique : il tourne vite, il balance fort (une fois par descente chacune)
		if voisin and sn.size() >= 2:
			var e1: Dictionary = sn[sn.size() - 2]
			var e2: Dictionary = sn[sn.size() - 1]
			var dt: float = float(e2["tc"]) - float(e1["tc"])
			var vu: Dictionary = c["vu"]
			if dt > 1e-3 and absf(float(e2["psi"]) - float(e1["psi"])) / dt > CORDE_OMEGA_AUTRE and not vu.has("tourne"):
				vu["tourne"] = true
				guet.signaler("CORDE_AUTRE_TOURNE", temps_local(), nom_p)
			var axe: Vector3 = _v3(e2["a"]) - _v3(e2["p"])
			if axe.length() > 0.5 and Vector3.UP.angle_to(axe) > CORDE_ANGLE_AUTRE and not vu.has("balance"):
				vu["balance"] = true
				guet.signaler("CORDE_AUTRE_BALANCE", temps_local(), nom_p)
	elif ph == 2:
		c["bilan"] = {"tr": float(d.get("tr", 0.0)), "am": float(d.get("am", 0.0)), "t": temps_local()}
		if avant == 1 and voisin:
			guet.signaler("CORDE_AUTRE_SOL", temps_local(), nom_p)


func _envoyer_corde(delta: float) -> void:
	var tl: float = temps_local()
	if not _ma_corde.is_empty():
		var ph: int = int(_ma_corde["ph"])
		if ph == 0 and tl - float(_ma_corde.get("t_dem", 0.0)) > 1.0:
			_ma_corde = {}            # (le jeu ne demande plus : remontée repartie, skieur descendu autrement)
		elif ph == 2 and tl - float(_ma_corde.get("fini", tl)) > CORDE_BILAN_S:
			_ma_corde = {}
	_t_corde -= delta
	if not _ma_corde.is_empty() and int(_ma_corde["ph"]) == 0 and _t_corde <= 0.0:
		_t_corde = CORDE_PERIODE_ATTENTE
		_envoyer_json({"t": "corde", "l": _ma_corde["l"], "s": clampf(float(_ma_corde["s"]), 0.0, 99999.0), "ph": 0,
			"tc": maintenant()})
		if hote_id == mon_id:
			file_corde.noter(mon_id, String(_ma_corde["l"]), float(_ma_corde["s"]), 0, maintenant())
	if hote_id == mon_id:
		_t_file -= delta
		if _t_file <= 0.0:
			_t_file = 0.5
			var fl: Array = file_corde.calculer(maintenant())
			for e in fl:
				var ids: Array = (e[1] as Array).slice(0, 8)
				_envoyer_json({"t": "file", "l": e[0], "d": ids})
				if ids.has(mon_id):
					_file_recue = {"d": ids, "t": tl}


## (RemonteesDomaine, à chaque image tant que la descente attend son tour) Notre demande pour la ligne `l`, le
## véhicule à l'abscisse `s`, `h` m au-dessus du sol → {"go": bool, "rang": int, "eta": s, "devant": nom}.
func corde_demander(l: String, s: float, h: float) -> Dictionary:
	var tl: float = temps_local()
	if _ma_corde.is_empty() or int(_ma_corde["ph"]) != 0 or String(_ma_corde["l"]) != l:
		_ma_corde = {"l": l, "s": s, "ph": 0, "t0": tl, "rang": -1, "go": false, "groupe": false, "tete": -1,
			"t_tete": tl}
		_t_corde = 0.0
		if hote_id == mon_id:
			file_corde.noter(mon_id, l, s, 0, maintenant())
	_ma_corde["s"] = s
	_ma_corde["t_dem"] = tl
	if not connecte:
		return {"go": true, "rang": 0, "eta": 0.0, "devant": ""}
	var autres: Array = []
	var descend: int = -1
	var finis: int = 0
	for id in cordes:
		var c: Dictionary = cordes[id]
		if not _proches(l, s, String(c["l"]), float(c["s"])):
			continue
		var vivant: float = CORDE_SILENCE_DESCENTE_S if int(c["ph"]) == 1 else FileCorde.OUBLI_S
		if int(c["ph"]) < 2 and tl - float(c["t"]) < vivant and pairs.has(id):
			autres.append(id)
			if int(c["ph"]) == 1:
				descend = id
		elif int(c["ph"]) == 2 and tl - float((c["bilan"] as Dictionary).get("t", -1e9)) < CORDE_BILAN_S:
			finis += 1
	var ma_file: Array = []
	if not _file_recue.is_empty() and tl - float(_file_recue["t"]) < 2.0:
		ma_file = _file_recue["d"]
	var go: bool = false
	var rang: int = -1
	if autres.is_empty():
		rang = 0
		go = tl - float(_ma_corde["t0"]) >= CORDE_SEUL_S or pairs.is_empty()
	elif descend >= 0:
		rang = maxi(1, FileCorde.rang(ma_file, mon_id))
	elif not ma_file.is_empty() and ma_file.has(mon_id):
		rang = FileCorde.rang(ma_file, mon_id)
		go = rang == 0
	elif tl - float(_ma_corde["t0"]) > CORDE_ATTENTE_FILE_S:
		rang = 0
		for id2 in autres:
			if int(id2) < mon_id:
				rang += 1
		go = rang == 0
	# piques : la file se forme, la tête traîne, c'est notre tour (ou on est le dernier)
	if not autres.is_empty() and not bool(_ma_corde["groupe"]) and rang >= 0:
		_ma_corde["groupe"] = true
		if rang == 0:
			guet.signaler("CORDE_FILE_PREMIER", tl, _nom_de(int(autres[0])))
		else:
			var tete: int = descend if descend >= 0 else (int(ma_file[0]) if not ma_file.is_empty() else int(autres[0]))
			guet.signaler("CORDE_FILE_APRES", tl, _nom_de(tete))
	if not ma_file.is_empty() and int(ma_file[0]) != mon_id:
		var tete2: int = int(ma_file[0])
		if tete2 != int(_ma_corde["tete"]):
			_ma_corde["tete"] = tete2
			_ma_corde["t_tete"] = tl
		elif descend < 0 and tl - float(_ma_corde["t_tete"]) > CORDE_TRAINE_S and not _ma_corde.has("traine"):
			_ma_corde["traine"] = true
			guet.signaler("CORDE_TRAINE", tl, _nom_de(tete2))
	if go and not bool(_ma_corde["go"]) and int(_ma_corde["rang"]) > 0:
		guet.signaler("CORDE_DERNIER" if finis > 0 and autres.is_empty() else "CORDE_MON_TOUR", tl,
			_nom_de(int(_ma_corde.get("dernier_devant", -1))))
	if descend >= 0:
		_ma_corde["dernier_devant"] = descend
	_ma_corde["go"] = go
	if rang >= 0:
		_ma_corde["rang"] = rang
	# temps d'attente estimé : la fin de la descente en cours, puis une descente entière par joueur devant
	var eta: float = 0.0
	var devant: String = ""
	var v_d: float = RemonteesDomaine.V_DESCENTE_CORDE
	if descend >= 0:
		devant = _nom_de(descend)
		var sn: Array = cordes[descend]["snaps"]
		if not sn.is_empty():
			var pd: Vector3 = _v3(sn[sn.size() - 1]["p"])
			var rel: Node = main.get("relief") if main != null else null
			var sol: float = rel.hauteur_sol(pd.x, pd.z) if rel != null else pd.y - h
			eta += maxf(pd.y - sol, 0.0) / v_d + 3.0
	elif not ma_file.is_empty() and int(ma_file[0]) != mon_id:
		devant = _nom_de(int(ma_file[0]))
	var n_devant: int = maxi(0, rang - (1 if descend >= 0 else 0))
	eta += float(n_devant) * (maxf(h, 0.0) / v_d + 6.0)
	return {"go": go, "rang": rang, "eta": eta, "devant": devant}


## (RemonteesDomaine) Notre descente : phase 1 à chaque image (publiée à 10 Hz), phase 2 une fois au sol.
## d : {"l", "s", "a": Vector3, "p": Vector3, "psi", "lc"} ; au sol {"l", "s"}.
func corde_publier(ph: int, d: Dictionary) -> void:
	if not connecte:
		return
	var tl: float = temps_local()
	var l: String = String(d.get("l", ""))
	var s: float = clampf(float(d.get("s", 0.0)), 0.0, 99999.0)
	if _re.search(l) == null:
		return
	if ph == 1:
		if _ma_corde.is_empty() or int(_ma_corde["ph"]) != 1:
			_ma_corde = {"l": l, "s": s, "ph": 1, "t0": tl, "tours": 0.0, "am": 0.0, "t_dem": tl}
			_t_corde = 0.0
		var a: Vector3 = d["a"]
		var p: Vector3 = d["p"]
		var psi: float = float(d.get("psi", 0.0))
		_ma_corde["tours"] = maxf(float(_ma_corde["tours"]), absf(psi) / TAU)
		var axe: Vector3 = a - p
		if axe.length() > 0.5:
			_ma_corde["am"] = maxf(float(_ma_corde["am"]), rad_to_deg(Vector3.UP.angle_to(axe)))
		if hote_id == mon_id:
			file_corde.noter(mon_id, l, s, 1, maintenant())
		_t_corde -= get_process_delta_time()
		if _t_corde > 0.0:
			return
		_t_corde = CORDE_PERIODE_DESCENTE
		_envoyer_json({"t": "corde", "l": l, "s": s, "ph": 1, "tc": maintenant(),
			"a": [_borne(a.x, 39999.0), clampf(a.y, -499.0, 5999.0), _borne(a.z, 39999.0)],
			"p": [_borne(p.x, 39999.0), clampf(p.y, -499.0, 5999.0), _borne(p.z, 39999.0)],
			"psi": clampf(psi, -999.0, 999.0), "lc": clampf(float(d.get("lc", 0.0)), 0.0, 399.0)})
		return
	# au sol : bilan, trois fois (un message perdu ne bloque pas la file : l'hôte oublie aussi après OUBLI_S)
	var tours: float = float(_ma_corde.get("tours", 0.0))
	var am: float = clampf(float(_ma_corde.get("am", 0.0)), 0.0, 89.0)
	var m: Dictionary = {"t": "corde", "l": l, "s": s, "ph": 2, "tc": maintenant(), "tr": clampf(tours, 0.0, 999.0),
		"am": am}
	for _k in range(3):
		_envoyer_json(m)
	if hote_id == mon_id:
		file_corde.noter(mon_id, l, s, 2, maintenant())
	_ma_corde = {"l": l, "s": s, "ph": 2, "fini": tl, "tours": tours, "am": am}
	# comparaison avec la descente d'un voisin déjà au sol
	var meilleur: int = -1
	for id in cordes:
		var c: Dictionary = cordes[id]
		var b: Dictionary = c["bilan"]
		if not b.is_empty() and tl - float(b["t"]) < CORDE_BILAN_S and _proches(l, s, String(c["l"]), float(c["s"])):
			meilleur = id
	if meilleur >= 0:
		var b2: Dictionary = cordes[meilleur]["bilan"]
		var genre: String = "CORDE_COMPARE_BALANCE"
		if absf(float(b2["tr"]) - tours) >= 0.5:
			genre = "CORDE_COMPARE_TOURS_LUI" if float(b2["tr"]) > tours else "CORDE_COMPARE_TOURS_MOI"
		guet.signaler(genre, tl, _nom_de(meilleur))


## Brins de corde des pairs en descente ([id, ancrage, position]) ; les autres cachés.
func _cacher_cordes(vues: Array) -> void:
	var gardes: Dictionary = {}
	for v in vues:
		var id: int = int(v[0])
		gardes[id] = true
		if not _cordes_mi.has(id):
			var paire: Array = []
			for _k in range(2):
				var mi: MeshInstance3D = MeshInstance3D.new()
				var cy: CylinderMesh = CylinderMesh.new()
				cy.top_radius = 0.011
				cy.bottom_radius = 0.011
				cy.height = 1.0
				cy.radial_segments = 6
				cy.rings = 1
				var m: StandardMaterial3D = StandardMaterial3D.new()
				m.albedo_color = Color(0.95, 0.35, 0.10)
				cy.material = m
				mi.mesh = cy
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if main != null:
					main.add_child(mi)
				paire.append(mi)
			_cordes_mi[id] = paire
		var a: Vector3 = v[1]
		var p: Vector3 = v[2]
		var rel: Node = main.get("relief") if main != null else null
		var sol: float = rel.hauteur_sol(p.x, p.z) if rel != null else p.y - 1.0
		RemonteesDomaine._poser_brin(_cordes_mi[id][0], a, p + Vector3(0, 0.9, 0))
		RemonteesDomaine._poser_brin(_cordes_mi[id][1], p + Vector3(0, 0.9, 0), Vector3(p.x, sol, p.z))
	for id2 in _cordes_mi.keys():
		if not gardes.has(id2):
			for mi2 in _cordes_mi[id2]:
				if is_instance_valid(mi2):
					(mi2 as Node).queue_free()
			_cordes_mi.erase(id2)


# --- trains d'une station (Cimes, TrainsDomaine) -----------------------------------------------------------------

## Les rames suivent un horaire fonction de l'heure (TrainsDomaine.instant : l'heure UTC de l'appareil). Dans un salon,
## c'est l'heure du relais (temps commun) : deux appareils dont l'horloge diffère d'une seconde voyaient la même rame à
## une seconde de trajet l'une de l'autre (audit du 15/12/2026). TrainsDomaine.instant_fige, posé à chaque image, revient
## à l'heure de l'appareil (NAN) à la sortie du salon.
const PREFIXE_TRAIN: String = "trn_"
var _trains_vus: Dictionary = {}           # nom réseau → [marche, cran] (dernier état publié, reçu ou vu)


func _trains() -> Node:
	var tr: Node = main.get_node_or_null("Trains") if main != null and is_instance_valid(main) else null
	return tr if tr != null and tr.get("lignes") is Array and tr.has_method("commander") else null


func _horloge_trains() -> void:
	var tr: Node = _trains()
	if tr != null:
		tr.set("instant_fige", maintenant())


## Nom réseau d'une ligne de train (au format des lignes du relais : [a-z0-9_], 40 caractères au plus) ; les versions
## d'avant ne connaissent pas ces noms : elles les ignorent (« lignes », « cmd ») ou ne dessinent que la position
## (« etat »).
static func nom_train(cle: String) -> String:
	var n: String = PREFIXE_TRAIN + cle
	return n if n.length() <= 40 else PREFIXE_TRAIN + cle.sha256_text().left(24)


func _ligne_train(n: String) -> Dictionary:
	var tr: Node = _trains()
	if tr == null or not n.begins_with(PREFIXE_TRAIN):
		return {}
	for l in tr.get("lignes"):
		if nom_train(String(l["cle"])) == n:
			return l
	return {}


## Pupitre (PosteTrain → TrainsDomaine.commander) : un changement de marche ou de cran que nous n'avons pas reçu est un
## geste d'ici — on demande la main sur la ligne et l'ordre part à tout le salon, comme au poste d'une remontée (le
## pupitre d'un joueur n'arrêtait que ses propres rames, audit du 15/12/2026).
func _suivre_trains() -> void:
	var tr: Node = _trains()
	if tr == null:
		return
	for l in tr.get("lignes"):
		var n: String = nom_train(String(l["cle"]))
		var vu: Array = [bool(l["marche"]), int(l["cran"]), bool(l.get("portes_voie", false))]
		if not _trains_vus.has(n):
			_trains_vus[n] = vu
			continue
		var av: Array = _trains_vus[n]
		if vu == av:
			continue
		_trains_vus[n] = vu
		_demander(n)
		var ordre: String = "cran" if bool(av[0]) == bool(vu[0]) else ("demarrer" if bool(vu[0]) else "arreter")
		_envoyer_txt(JSON.stringify({"t": "cmd", "l": n, "a": 2, "o": ordre, "k": clampi(int(vu[1]), 0, 9),
			"tc": maintenant()}), true)


## État d'une ligne de train publié par son pilote : marche, cran, régime ; le retard sur l'horaire (temps que la ligne
## n'a pas parcouru) est repris, avancé de l'âge du message — les rames reviennent aux places de celles du pilote.
func _recevoir_train(n: String, e: Array, age: float) -> void:
	var l: Dictionary = _ligne_train(n)
	if l.is_empty():
		return
	# (geste au pupitre d'ici pas encore relevé par _suivre_trains : l'état du pilote l'effaçait avant qu'il parte —
	# arrêt perdu une fois sur cinq, essai du 15/12/2026 ; il part au prochain tour, la main demandée)
	var n_vus: Array = _trains_vus.get(n, [])
	if not n_vus.is_empty() and [bool(l["marche"]), int(l["cran"]), bool(l.get("portes_voie", false))] != n_vus:
		return
	l["marche"] = int(e[4]) == 0
	l["cran"] = clampi(int(e[5]), 0, LigneRemontee.CRANS.size() - 1)
	l["portes_voie"] = not bool(l["marche"]) and (e[7] as Array).size() > 0 and float(e[7][0]) > 0.5
	var reg: float = clampf(float(e[3]), 0.0, 1.0)
	l["regime"] = reg
	var retard: float = float(e[1]) + (1.0 - reg) * clampf(age, 0.0, 2.0)
	l["retard"] = retard if absf(float(l["retard"]) - retard) > 2.0 else lerpf(float(l["retard"]), retard, 0.5)
	_trains_vus[n] = [bool(l["marche"]), int(l["cran"]), bool(l.get("portes_voie", false))]
	calages += 1


## Dans une rame de train : ligne (nom réseau), rang de la voiture (rame dans sa ligne × 2 + voiture), place dans la
## voiture — les autres le posent dans LEUR rame (calée par l'horaire commun) au lieu de sa position d'il y a
## DELAI_RENDU, quelques mètres derrière une rame lancée (audit du 15/12/2026).
func _a_bord_train(sk: SkieurJoueur, p: Vector3, e: Dictionary) -> bool:
	var tr: Node = _trains()
	var r: Dictionary = tr.call("rame_de", sk) if tr != null else {}
	if r.is_empty():
		return false
	var rang: int = 0
	for r2 in tr.get("rames"):
		if is_same(r2, r):
			break
		if is_same(r2["ligne"], r["ligne"]):
			rang += 1
	var voitures: Array = r["voitures"]
	for c in range(voitures.size()):
		var noeud: Node3D = voitures[c]["noeud"]
		if noeud == sk.support:
			var o: Vector3 = noeud.global_transform.affine_inverse() * p
			e["l"] = nom_train(String(r["ligne"]["cle"]))
			e["i"] = clampi(rang * 2 + c, 0, 2000)
			e["s"] = clampf(float((r["etat"] as Dictionary).get("s", 0.0)), 0.0, 99999.0)
			e["o"] = [_borne(o.x, 39.9), _borne(o.y, 39.9), _borne(o.z, 39.9)]
			return true
	return false


## Repère (monde) de la voiture `i` (rang de la rame dans sa ligne × 2 + voiture) d'une ligne de train, ou null. Rame
## hors de portée chez nous (TrainsDomaine.PORTEE_RAME) : son nœud n'est plus déplacé, le passager y restait figé loin
## de sa vraie place — le repère est alors refait depuis l'horaire, comme TrainsDomaine le pose.
func repere_voiture_train(n: String, i: int) -> Variant:
	var l: Dictionary = _ligne_train(n)
	if l.is_empty() or i < 0:
		return null
	var tr: Node = _trains()
	var rang: int = 0
	for r in tr.get("rames"):
		if not is_same(r["ligne"], l):
			continue
		if rang == i / 2:
			var voitures: Array = r["voitures"]
			if i % 2 >= voitures.size():
				return null
			var noeud: Node3D = voitures[i % 2]["noeud"]
			var e: Dictionary = r["etat"]
			if bool(r.get("vue", true)) or e.is_empty() or not tr.has_method("point_voie"):
				return noeud.global_transform
			var sens: float = 1.0 if i % 2 == 0 else -1.0
			var pa: Vector3 = tr.call("point_voie", l, float(e["s"]), bool(e["evite"]))
			var pb: Vector3 = tr.call("point_voie", l, float(e["s"]) + sens * float(l["cotes"]["appui_dehors"]), bool(e["evite"]))
			if (pb - pa).length() < 0.01:
				return noeud.global_transform
			return Transform3D(Basis.looking_at((pb - pa).normalized(), Vector3.UP), (pa + pb) * 0.5)
		rang += 1
	return null
