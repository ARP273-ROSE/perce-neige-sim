class_name SonsRemontees
extends Node3D
## Sons des remontées du domaine (retour d'utilisateur, 25/10/2026) :
##   - les gares s'entendent de loin et montent quand on s'approche (sons
##     positionnés, atténués avec la distance) : débrayables (réducteur,
##     pneus des lanceurs, pinces) ou pinces fixes ; muettes à l'arrêt, plus
##     graves au ralenti ;
##   - à bord : vent du télésiège, intérieur d'une télécabine ou d'une grande
##     cabine (3S, téléphérique), téléski ; leur force suit la vitesse ;
##   - le lanceur : ronflement des pneus dont la hauteur suit la vitesse du
##     véhicule (freinage à l'arrivée, accélération au départ) ;
##   - chaque pylône : une salve de chocs, un par galet du balancier, espacés
##     du pas des galets à la vitesse du câble ; porteur (choc grave) ou
##     compression (choc sec) ; étouffée et plus grave en cabine ; on entend
##     aussi passer les autres véhicules au pylône le plus proche ;
##   - l'arrêt d'urgence : frein de poulie et câble qui vibre.
## Sons : tools_sons_remontees.py (synthétisés, calés sur des vidéos de lignes).

var domaine: RemonteesDomaine = null
const DOSSIER: String = "res://sounds/remontees/"
const N_GARES: int = 4                 # gares entendues à la fois
const PAS_GALET: float = 0.52
const V_PRISE_P74: float = 2.5
var _gares: Array = []                 # AudioStreamPlayer3D
var _repos: AudioStreamPlayer3D = null  # Funival, machinerie : la ventilation, hauteur fixe
var _ligne: AudioStreamPlayer = null   # à bord : vent / intérieur
var _lanceur: AudioStreamPlayer = null
## Skis sur la neige, tiré par une perche (retour d'essai PC du 29/11/2026 : « le bruit des skis sur un TKD et un
## TKE ») : boucle tools_sons_perche.py, force et hauteur selon la vitesse.
var _skis: AudioStreamPlayer = null
## Retour des perches en gare aval d'un TKD (« le bruit d'une perche qui rentre en gare du bas, à chaque retour de
## perche ») : LigneRemontee.retours_magasin compté à chaque débrayage, joué à la glissière, en 3D.
var _retours_vus: Dictionary = {}
var _coups: Array = []                 # AudioStreamPlayer (à bord), en tourniquet
var _coups3d: Array = []               # AudioStreamPlayer3D (pylône proche)
var _arret: AudioStreamPlayer = null
## 3S : prises réelles depuis une cabine (tools_sons_reels.py) — ambiance de gare
## portes ouvertes, gare motrice portes fermées, ligne ; lanceurs et pylônes en
## coups uniques.
var _coup3s: AudioStreamPlayer = null
## Ruisseau sous un télésiège (retour d'utilisateur, 25/10/2026 : « au début du
## trajet du TSF on entend un ruisseau couler ») : la prise monte à l'approche
## du ruisseau (OSM) et s'éteint 40 m après.
var _ruisseau: AudioStreamPlayer = null
const PORTEE_RUISSEAU: float = 40.0
var _coup3s_b: AudioStreamPlayer = null       # second joueur : lanceur puis pylône juste après
var _zone3s: String = ""
var _x3s_prec: float = -1.0
var _pyl3s: Dictionary = {}
var _sons: Dictionary = {}
var _t_gares: float = 0.0
var _file: Array = []                  # chocs à venir : [t, son, 3D ?, position, volume, hauteur]
var _t: float = 0.0
var _d_prec: float = NAN               # à bord : distance précédente le long de la ligne
var _etats: Dictionary = {}            # ligne → dernier état (arrêt d'urgence)
var _proche: Array = []                # [ligne, pylône, d, {i véhicule → d précédent}]


## Sons des remontées (fichiers de DOSSIER), chargés à l'entrée en skieur.
const NOMS: Array = ["gare_debrayable", "gare_fixe", "lanceur", "ligne_siege", "ligne_cabine", "ligne_3s", "teleski",
	"galet_support", "galet_compression", "arret_urgence",
	"3s_gare", "3s_ligne", "3s_motrice", "3s_lanceur_acc", "3s_lanceur_dec", "3s_pylone",
	"tcd_gare", "tcd_ligne", "tcd_lanceur_acc", "tcd_lanceur_dec", "tcd_pyl_s", "tcd_pyl_c", "tcd_pyl_cc", "tcd_pyl_sc", "tcd_pyl_c1", "tsd_pyl_c", "tke_pyl_c1",
	"tsd_galet_c", "tsd_galet_s", "tcd_galet_c", "tcd_galet_s", "tsf_galet_c", "tsf_galet_s", "tkd_galet_c", "tkd_galet_s",
	"tke_galet_c", "boisses_galet_s",
	"tkd_gare", "tkd_ligne", "tkd_depart", "tkd_lacher", "tkd_pyl_s", "tkd_pyl_c",
	"tsf_motrice", "tsf_arrivee", "tsf_ligne", "tsf_arret", "tsf_redemarrage", "tsf_embarquement", "tsf_pyl_s", "tsf_pyl_c",
	"tsf_ruisseau",
	"tsd_forfait", "tsd_gare", "tsd_portillons", "tsd_embarquement", "tsd_pyl_cc", "tsd_pyl_s", "tsd_ligne", "tsd_arret", "tsd_arrete", "tsd_redemarrage", "tsd_arrivee", "tsd_debarquement", "tsd_gare_haut", "boisses_gare", "boisses_lanceur_acc", "boisses_ligne", "boisses_pyl_s", "boisses_lanceur_dec", "file_huees",
	"tke_gare", "tke_depart", "tke_ligne", "tke_pyl_s", "tke_pyl_c", "tke_arrivee",
	"tph_quai",
	# Téléphérique va-et-vient : prises réelles, quai et cabine (outils/sons_tph_reels.py ; source au README)
	"tph_cabine", "tph_quai_marche", "tph_quai_effort",
	"skis_teleski", "perche_retour",
	# Panoramic Mont-Blanc : prises réelles (cabine en ligne, machinerie de Helbronner, passage du pylône vu de la cabine)
	"pano_ligne", "pano_gare", "pano_pyl_s",
	# Télécabine débrayable moderne : prises réelles (outils/sons_telecabine_moderne.py)
	"tcdm_gare", "tcdm_ligne", "tcdm_gare_dehors", "tcdm_gare_effort", "tcdm_cabine_a", "tcdm_cabine_b",
	"tcdm_lanceur_acc", "tcdm_lanceur_dec", "tcdm_portes_ouvre", "tcdm_portes_ferme",
	# Télécabine de la Perdrix, 1974 : prises réelles à 2,5 m/s (outils/sons_perdrix.py)
	"p74_gare", "p74_convoyage", "p74_lanceur_acc", "p74_lanceur_dec", "p74_dent", "p74_prise",
	# 3S : la gare depuis le quai et une cabine qui arrive (outils/sons_gare_3s.py)
	"3s_gare_dehors", "3s_cabine_a", "3s_cabine_b",
	# Télésiège fixe à tapis : prises réelles, portillons adaptés (outils/sons_tapis_tsf.py)
	"tsft_forfait", "tsft_gare", "tsft_motrice", "tsft_galets", "tsft_portillon_ouvre", "tsft_portillon_ferme"]


## Prises qui peuvent venir du dossier privé (hors dépôt, comme celles des trains : SonsTrains) plutôt que des sons du
## moteur, et ce qui les remplace si elles ne sont nulle part ("" : rien, la prise se tait).
const PRISES_PRIVEES: Dictionary = {"tph_cabine": "", "tph_quai_marche": "tph_quai", "tph_quai_effort": ""}


## Fichier du son `nom` : dossier privé d'abord pour PRISES_PRIVEES, puis sons du moteur, puis remplaçant ("" : aucun).
static func _chemin(nom: String) -> String:
	if not PRISES_PRIVEES.has(nom):
		return DOSSIER + nom + ".wav"
	for base in ["res://modeles_prives/sons/" + ("leger/" if OS.has_feature("web") else "complet/"), DOSSIER]:
		if ResourceLoader.exists(base + nom + ".wav"):
			return base + nom + ".wav"
	var rep: String = PRISES_PRIVEES[nom]
	return DOSSIER + rep + ".wav" if rep != "" else ""


## Chargement d'avance, en tâche de fond, dès le démarrage (PC) : à l'entrée en skieur, load() les trouve prêts
## (58 ms d'un bloc sur le fil principal sinon, relevé du 10/11/2026). Mêmes ressources.
static func precharger() -> void:
	for nom in NOMS:
		var ch: String = _chemin(nom)
		if ch != "":
			ResourceLoader.load_threaded_request(ch)
	for e in SONS_FUNI:
		ResourceLoader.load_threaded_request("res://sounds/%s.wav" % e[1])


func _ready() -> void:
	for nom in NOMS:
		var ch: String = _chemin(nom)
		if ch == "":
			_sons[nom] = null
			continue
		var st: AudioStream = load(ch)
		if st is AudioStreamWAV and nom in ["gare_debrayable", "gare_fixe", "lanceur", "ligne_siege", "ligne_cabine",
				"ligne_3s", "teleski", "3s_gare", "3s_ligne", "3s_motrice", "tcd_gare", "tcd_ligne", "tkd_gare", "tkd_ligne", "tsf_motrice", "tsf_arrivee", "tsf_ligne", "tsf_ruisseau",
				"tsd_gare", "tsd_ligne", "tsd_arrete", "tsd_gare_haut", "boisses_gare", "boisses_ligne", "tke_gare", "tke_ligne", "tph_quai", "skis_teleski",
				"tph_cabine", "tph_quai_marche", "tph_quai_effort",
				"pano_ligne", "pano_gare", "p74_gare", "p74_convoyage", "tcdm_gare", "tcdm_ligne", "tcdm_gare_dehors", "tcdm_gare_effort", "3s_gare_dehors", "tsft_gare", "tsft_motrice"]:
			var w: AudioStreamWAV = (st as AudioStreamWAV).duplicate()
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = maxi(int(w.get_length() * w.mix_rate) - 1, 0)
			st = w
		_sons[nom] = st
	# (Perdrix 1974 : ce qui n'a pas sa propre prise reste celle des télécabines)
	for nom in NOMS:
		if String(nom).begins_with("tcd_") and not _sons.has("p74_" + String(nom).trim_prefix("tcd_")):
			_sons["p74_" + String(nom).trim_prefix("tcd_")] = _sons[nom]
	for e in SONS_FUNI:
		var st2: AudioStream = load("res://sounds/%s.wav" % e[1])
		if st2 is AudioStreamWAV and bool(e[2]):
			var w2: AudioStreamWAV = (st2 as AudioStreamWAV).duplicate()
			w2.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w2.loop_begin = 0
			w2.loop_end = maxi(int(w2.get_length() * w2.mix_rate) - 1, 0)
			st2 = w2
		_sons[e[0]] = st2
	for k in range(N_GARES):
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.unit_size = 9.0
		p.max_distance = 220.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_reglage_web3d(p)
		add_child(p)
		_gares.append([p, null])
	_repos = AudioStreamPlayer3D.new()
	_repos.unit_size = 9.0
	_repos.max_distance = 90.0
	_repos.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_reglage_web3d(_repos)
	add_child(_repos)
	_repos.stream = _sons["funi_machines_repos"]
	_tapis_tsf = SonsTapisTsf.new()
	_tapis_tsf.sons = self
	add_child(_tapis_tsf)
	_ligne = _joueur()
	_lanceur = _joueur()
	_lanceur.stream = _sons["lanceur"]
	_skis = _joueur()
	_skis.stream = _sons["skis_teleski"]
	_arret = _joueur()
	_arret.stream = _sons["arret_urgence"]
	_coup3s = _joueur()
	_ruisseau = _joueur()
	_coup3s_b = _joueur()
	for k in range(8):
		_coups.append(_joueur())
	for k in range(6):
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.unit_size = 6.0
		p3.max_distance = 90.0
		_reglage_web3d(p3)
		add_child(p3)
		_coups3d.append(p3)
	for k in range(N_CABINES3D):
		_cab3d.append([_joueur_gare(4.0, PORTEE_CABINES), null, -1, 1.0])
	for k in range(N_GARES):
		_efforts.append(_joueur_gare(9.0, 220.0))
	for nom_b in ["buzzer_lower", "buzzer_upper"]:
		_sons[nom_b] = load("res://sounds/%s.wav" % nom_b)
	for k in range(N_SONNERIES):
		var pb: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		pb.unit_size = 10.0
		pb.max_distance = PORTEE_SONNERIE
		pb.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_reglage_web3d(pb)
		add_child(pb)
		_sonn.append([pb, ""])


func _joueur() -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	if PNConstants.safari_web():
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	return p


func _reglage_web3d(p: AudioStreamPlayer3D) -> void:
	if PNConstants.safari_web():
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("sons_remontees", t0_prof)
	else:
		_process_corps(delta)


## Ambiances des remontées plus fortes (retour d'utilisateur, 27/10/2026 : « trop
## faibles ») ; le vent de dehors s'efface sous elles (`couverture`, lue par
## SonsSkieur), comme au funiculaire.
const GAIN_AMBIANCE: float = 6.0
static var couverture: float = 0.0       # 0 : rien des remontées ; 1 : à bord ou au pied d'une gare


func _maj_couverture(delta: float, sk: Vector3) -> void:
	var c: float = 0.0
	if not _a_bord_ou_funival().is_empty():
		c = 1.0
	else:
		for e in _gares:
			var p3: AudioStreamPlayer3D = e[0]
			if p3.playing and p3.volume_db > -40.0:
				c = maxf(c, clampf(1.0 - (p3.global_position.distance_to(sk) - 25.0) / 60.0, 0.0, 1.0))
	couverture = move_toward(couverture, c, delta * 1.5)


func _process_corps(delta: float) -> void:
	if domaine == null or domaine.skieur == null or not domaine.skieur.actif:
		_tout_couper()
		return
	_t += delta
	var sk: Vector3 = domaine.skieur.global_position
	_t_gares -= delta
	if _t_gares <= 0.0:
		_t_gares = 0.3
		_purger_etats()
		_choisir_gares(sk)
		_choisir_pylone(sk)
	_maj_gares(delta)
	_maj_couverture(delta, sk)
	_portiques(sk)
	_retours_perches(sk)
	_sonneries(sk)
	_cabines_en_gare(sk, delta)
	_a_bord(delta)
	_tapis_tsf.maj(delta, sk)
	_pylone_proche()
	_arrets()
	_jouer_file()
	_sauter_redemarrage()


# --- sonnerie de remise en route (LigneRemontee.sonnerie_t) ---------------------------------------------------------

## Buzzer des deux gares avant que la ligne reparte (buzzers du Perce-Neige : gare basse, gare haute) : bien entendu
## autour de la gare, de moins en moins en s'éloignant, plus rien au-delà de PORTEE_SONNERIE (au milieu d'une ligne).
const N_SONNERIES: int = 4
const PORTEE_SONNERIE: float = 160.0
var _sonn: Array = []                  # [AudioStreamPlayer3D, clé "ligne:aval"]


func _sonneries(sk: Vector3) -> void:
	var cand: Array = []
	for e in domaine.lignes:
		var lg: LigneRemontee = e[0]
		if lg == null or not is_instance_valid(lg) or lg.sonnerie_t < 0.0 or not lg.roule:
			continue
		var L: float = lg.longueur_h()
		for aval in [true, false]:
			var zc: float = lg.l_gare * 0.5 if aval else -L - lg.l_gare * 0.5
			var p: Vector3 = lg.global_transform * Vector3(0, lg.terrain(0.0 if aval else L) + 4.0, zc)
			var d: float = p.distance_to(sk)
			if d < PORTEE_SONNERIE:
				cand.append([d, "%s:%d" % [lg.name, int(aval)], p, aval])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var pris: Dictionary = {}
	for c in cand.slice(0, N_SONNERIES):
		pris[c[1]] = c
	# (un lecteur qui joue déjà cette gare la garde : la sonnerie ne recommence pas)
	var libres: Array = []
	for e2 in _sonn:
		if pris.has(e2[1]):
			var c2: Array = pris[e2[1]]
			_volume_sonnerie(e2[0], float(c2[0]))
			pris.erase(e2[1])
		else:
			libres.append(e2)
	for e3 in libres:
		var pb: AudioStreamPlayer3D = e3[0]
		if pris.is_empty():
			if pb.playing:
				pb.stop()
			e3[1] = ""
			continue
		var cle: String = pris.keys()[0]
		var c3: Array = pris[cle]
		pris.erase(cle)
		e3[1] = cle
		pb.stream = _sons["buzzer_lower" if bool(c3[3]) else "buzzer_upper"]
		pb.global_position = c3[2]
		_volume_sonnerie(pb, float(c3[0]))
		pb.play()


func _volume_sonnerie(pb: AudioStreamPlayer3D, d: float) -> void:
	# (en plus de l'atténuation par la distance : fondu sur le dernier tiers, pas de coupure nette à la portée)
	pb.volume_db = 4.0 - 30.0 * clampf((d - PORTEE_SONNERIE * 0.6) / (PORTEE_SONNERIE * 0.4), 0.0, 1.0)


func _tout_couper() -> void:
	couverture = 0.0
	for e_s in _sonn:
		(e_s[0] as AudioStreamPlayer3D).stop()
	for e in _gares:
		(e[0] as AudioStreamPlayer3D).stop()
	for pe in _efforts:
		(pe as AudioStreamPlayer3D).stop()
	for ec in _cab3d:
		(ec[0] as AudioStreamPlayer3D).stop()
		ec[1] = null
	_cab_x.clear()
	if _annonce != null:
		_annonce.stop()
	_ligne.stop()
	_lanceur.stop()
	_skis.stop()
	_tapis_tsf.couper()


# --- gares ------------------------------------------------------------------------------

func _choisir_gares(sk: Vector3) -> void:
	var cand: Array = []
	for e in domaine.lignes:
		var lg: LigneRemontee = e[0]
		if not lg.roule:
			continue
		var L: float = lg.longueur_h()
		for aval in [true, false]:
			var zc: float = lg.l_gare * 0.5 if aval else -L - lg.l_gare * 0.5
			var p: Vector3 = lg.global_transform * Vector3(0, lg.terrain(0.0 if aval else L) + 3.0, zc)
			var d: float = p.distance_to(sk)
			if d < 220.0:
				cand.append([d, lg, p, aval])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in range(N_GARES):
		var e2: Array = _gares[k]
		var p3: AudioStreamPlayer3D = e2[0]
		if k >= cand.size():
			e2[1] = null
			continue
		var lg2: LigneRemontee = cand[k][1]
		var son: String = "gare_fixe" if (lg2.fixe() or lg2.vaetvient()) else "gare_debrayable"
		if lg2.navette():
			son = "tph_quai_marche"      # (funitel à va-et-vient : un treuil, comme au téléphérique ; ni lanceur ni pneus)
		elif _prises(lg2) == "tsf":
			# (gare alpha : le moteur est du côté que donne la fiche ; sinon la prise d'origine, motrice en bas)
			var mot: bool = bool(cand[k][3]) == (lg2.motrice_aval() if lg2.reglages.has("gare_alpha") else true)
			son = SonsTapisTsf.ambiance(lg2, bool(cand[k][3]), "tsf_motrice" if mot else "tsf_arrivee")
		elif _prises(lg2) == "tph":
			son = "tph_quai_marche"
		elif _prises(lg2) == "funi":
			# (gare amont : la salle des machines, prise réelle ; gare aval : poulie de renvoi, sans moteur)
			# (vidéo du 03/12/2026 : sur le quai du haut, l'ambiance du quai ; près de la machinerie, les poulies)
			son = "gare_fixe" if bool(cand[k][3]) else "funi_quai_haut"
			if not bool(cand[k][3]):
				var zl: float = -(lg2.global_transform.affine_inverse() * sk).z - lg2.longueur_h()
				if zl > -6.0:
					son = "funi_machines_pleine"
		elif _prises(lg2) == "tsd":
			son = "tsd_gare" if bool(cand[k][3]) else "tsd_gare_haut"
		elif _prises(lg2) == "boisses":
			son = "tcd_gare"             # (gares des Boisses : l'ambiance des Brévières ; voir PREF_GARE)
		elif _prises(lg2) in PREFS_QUAI:
			son = _prises(lg2) + "_gare_dehors"
		elif _prises(lg2) != "":
			son = _prises(lg2) + "_gare"
		if p3.stream != _sons[son]:
			p3.stream = _sons[son]
		p3.global_position = cand[k][2]
		e2[1] = lg2


## Régime (0 à 1) : au Funival, la vitesse vraie du véhicule (Telepherique.regime() rend toujours 1 — salle des machines
## au même son quelle que soit la vitesse, retour d'essai du 03/12/2026) ; de même pour TOUS les téléphériques va-et-vient
## (demande d'utilisateur du 16/12/2026 : « un son à vitesse fixe au lieu de la vitesse » — leurs gares et leurs cabines
## sonnaient à pleine vitesse au départ, au freinage et à quai).
func _regime(lg: LigneRemontee) -> float:
	if lg is Funival:
		return clampf(absf((lg as Funival)._v) / Funival.V_FUNI, 0.0, 1.0)
	if lg is Telepherique:
		return clampf(absf((lg as Telepherique)._v) / maxf(lg.vitesse, 0.1), 0.0, 1.2)
	return lg.regime()


## Vitesse VRAIE (m/s) du véhicule i, à chaque image : téléphérique, celle de la cabine ; boucle, celle du câble à
## l'abscisse du véhicule (lanceurs compris) plus l'oscillation du câble élastique là où la pince le tient (pince fixe,
## débrayable en ligne : dérivée de LigneRemontee.ecart_elastique) — à l'arrêt d'urgence, la cabine continue sur son élan
## puis revient : le son la suit, pas la poulie motrice.
func _v_vehicule(lg: LigneRemontee, i: int) -> float:
	if lg is Telepherique:
		return absf((lg as Telepherique)._v)
	var s: float = lg._vehicules[i][1]
	var v: float = lg.vitesse_en(s) * lg.regime()
	if lg._el_w > 0.0 and lg.longueur_boucle > 0.0 and (lg.fixe() or lg.pulsee() or String(lg.zone(s)[0]) == "ligne"):
		v += lg.sens_marche() * lg._el[1] * sin(PI * fposmod(s - lg._el_s0, lg.longueur_boucle) / lg.longueur_boucle)
	return maxf(v, 0.0)


## Rapport vitesse vraie / nominale pour les sons : celui du véhicule où l'on est (_a_bord) sur sa ligne, sinon le régime.
var _lg_bord: LigneRemontee = null
var _r_bord: float = -1.0


func _r_de(lg: LigneRemontee) -> float:
	if lg == _lg_bord and _r_bord >= 0.0 and not (lg is Funival):
		return _r_bord
	return _regime(lg)


## Ventilation de la machinerie : toujours la même, à l'arrêt comme en marche.
func _maj_repos(delta: float) -> void:
	var cible: float = -60.0
	for e in _gares:
		if e[1] != null and is_instance_valid(e[1]) and (e[0] as AudioStreamPlayer3D).stream == _sons["funi_machines_pleine"]:
			_repos.global_position = (e[0] as AudioStreamPlayer3D).global_position
			cible = -6.0 + GAIN_AMBIANCE
	if cible > -60.0 and not _repos.playing:
		_repos.volume_db = -60.0
		_repos.play()
	_repos.volume_db = move_toward(_repos.volume_db, cible, delta * 40.0)
	if cible <= -60.0 and _repos.volume_db <= -59.0 and _repos.playing:
		_repos.stop()


func _maj_gares(delta: float) -> void:
	_maj_repos(delta)
	_maj_efforts(delta)
	for e in _gares:
		var p3: AudioStreamPlayer3D = e[0]
		if e[1] != null and not is_instance_valid(e[1]):
			e[1] = null
		var lg: LigneRemontee = e[1]
		if lg == null or not lg.roule:
			if p3.playing:
				p3.volume_db = move_toward(p3.volume_db, -60.0, delta * 60.0)
				if p3.volume_db <= -59.0:
					p3.stop()
			continue
		var r: float = clampf(_regime(lg), 0.0, 1.0)
		# téléphériques, vu du quai : la prise réelle de croisière en boucle, sa note et son niveau suivant la vitesse vraie
		# de la cabine (mesuré sur la prise du départ : note ∝ vitesse) ; au départ et au freinage, la prise en
		# accélération fondue par-dessus (_maj_efforts). Remplace la prise de synthèse du ralentissement calée sur l'arrêt
		# prévu (retour du 25/11/2026 : « une décélération en boucle » — la boucle suit maintenant la vitesse).
		var cible: float = -60.0 if r < 0.02 else -8.0 + GAIN_AMBIANCE + 20.0 * log(maxf(r, 0.05)) / log(10.0)
		if _gare_quai(p3) and r >= 0.02:
			cible = -8.0 + GAIN_AMBIANCE + float(accord("tcdm_gare_dehors", r)[0]) - 5.0 * _part_effort(_gares.find(e)) - _etouffe()
		elif p3.stream == _sons["tph_quai_marche"] and r >= 0.02:
			cible = -8.0 + GAIN_AMBIANCE + float(accord("tph_quai_marche", r)[0]) - 5.0 * _part_effort(_gares.find(e)) - _etouffe()
		if not p3.playing and r > 0.02:
			p3.volume_db = -60.0
			p3.play(randf() * 4.0)
		p3.volume_db = move_toward(p3.volume_db, cible, delta * 40.0)
		# (Funival, en haut : la hauteur du son EST la vitesse — mesuré sur la vidéo : 8 m/s au croisement = 2/3 de la hauteur)
		if p3.stream == _sons["funi_quai_haut"] or p3.stream == _sons["funi_machines_pleine"]:
			p3.pitch_scale = clampf(r, 0.12, 1.1)
		elif p3.stream == _sons["p74_gare"]:
			# (prise à 2,5 m/s : ronflement et claquements suivent la vitesse vraie du câble)
			p3.pitch_scale = clampf(lg.vitesse_reelle / V_PRISE_P74, 0.2, 1.4)
		elif _gare_quai(p3):
			p3.pitch_scale = float(accord("tcdm_gare_dehors", r)[1])
		elif p3.stream == _sons["tph_quai_marche"]:
			p3.pitch_scale = float(accord("tph_quai_marche", r)[1])
		elif p3.stream == _sons["tsft_gare"]:
			p3.pitch_scale = float(accord("tsft_gare", r)[1])
		else:
			p3.pitch_scale = lerpf(0.55, 1.0, r)


# --- télécabine débrayable moderne (demande d'utilisateur du 21/12/2026, sur ses propres prises) --------------------
## Dehors : la gare monte et descend avec la vitesse du câble, plus présente tant qu'elle accélère ou freine ; chaque
## cabine qui entre ou sort s'entend là où elle est, et ses portes avec elle. À bord : gare portes ouvertes, gare
## portes fermées, ligne, lanceurs ; passages de pylône inchangés (tcd_pyl_*).
const ANNEE_TCD_MODERNE: int = 2010      # ESTIMÉ : grandes cabines récentes ; les autres gardent les prises « tcd »
const PLACES_TCD_MODERNE: int = 8
const N_CABINES3D: int = 5
const PORTEE_CABINES: float = 70.0
const T_CLAQUEMENT: float = 0.32         # instant du claquement dans tcdm_portes_ferme (crête de la prise)
var _cab3d: Array = []                   # [joueur, ligne, véhicule, hauteur] : une prise qui suit sa cabine
var _cab_x: Dictionary = {}              # ligne → {véhicule : [zone, x, ouverture des portes]} au dernier pas
var _efforts: Array = []                 # par gare entendue : la prise « en accélération »
var _part: PackedFloat32Array = PackedFloat32Array()
var _r_gare: Dictionary = {}             # ligne → régime au dernier pas
var _t_cab: float = 0.0
var _portes_bord: float = 0.0
var _portes_dit: int = 0                 # 0 : rien de dit, 1 : ouverture dite, 2 : fermeture dite
var _tapis_tsf: SonsTapisTsf = null      # télésièges fixes à tapis roulant
static var journal: Array = []           # bancs : [t, son, ligne, véhicule, x, longueur de zone]
static var journaliser: bool = false


func _joueur_gare(taille: float, portee: float) -> AudioStreamPlayer3D:
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.unit_size = taille
	p.max_distance = portee
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_reglage_web3d(p)
	add_child(p)
	return p


const PREFS_QUAI: Array = ["tcdm", "3s"]     # appareils dont la gare a sa prise faite depuis le quai
const ETOUFFE_PORTES: float = 14.0           # dB : la gare entendue portes fermées (ESTIMÉ)


func _gare_quai(p3: AudioStreamPlayer3D) -> bool:
	return p3.stream == _sons["tcdm_gare_dehors"] or p3.stream == _sons["3s_gare_dehors"]


## Atténuation (dB) des gares quand on est dans une cabine de ces appareils, portes fermées ; téléphérique va-et-vient :
## selon l'ouverture de ses portes à quai (la gare s'entend en clair portes ouvertes, étouffée à leur fermeture).
func _etouffe() -> float:
	var bord: Array = _a_bord_ou_funival()
	if bord.is_empty() or not is_instance_valid(bord[0]):
		return 0.0
	if _prises(bord[0]) == "tph" and bord[0] is Telepherique:
		return ETOUFFE_PORTES * (1.0 - (bord[0] as Telepherique).ouverture_portes())
	if (bord[0] as LigneRemontee).navette():
		return ETOUFFE_PORTES * (1.0 - LigneRemontee.FunitelMarche.porte(bord[0]))
	if not (_prises(bord[0]) in PREFS_QUAI):
		return 0.0
	return ETOUFFE_PORTES * (1.0 - _portes_bord)


func _part_effort(k: int) -> float:
	return _part[k] if k >= 0 and k < _part.size() else 0.0


## La prise en accélération, redressée à note constante : fondue avec la marche tant que le câble change de vitesse,
## à la hauteur de la vitesse du moment. Au freinage la même prise, la note descend.
func _maj_efforts(delta: float) -> void:
	_part.resize(N_GARES)
	var vus: Dictionary = {}
	for k in range(N_GARES):
		var lg: LigneRemontee = _gares[k][1] if is_instance_valid(_gares[k][1]) else null
		var p: AudioStreamPlayer3D = _efforts[k]
		var voulu: float = 0.0
		var r: float = 0.0
		var pf: String = _prises(lg) if lg != null and lg.roule else ""
		if lg != null and lg.navette() and pf != "":
			pf = "tph"
		if pf == "tcdm" or (pf == "tph" and (_gares[k][0] as AudioStreamPlayer3D).stream == _sons["tph_quai_marche"]):
			r = clampf(_regime(lg), 0.0, 1.0)
			if not vus.has(lg):
				vus[lg] = absf(r - float(_r_gare.get(lg, r))) / maxf(delta, 0.001)
			voulu = clampf(float(vus[lg]) / 0.015, 0.0, 1.0) if r > 0.02 else 0.0
		_part[k] = move_toward(_part[k], voulu, delta * 0.8)
		if _part[k] < 0.01:
			if p.playing:
				p.stop()
			continue
		p.global_position = (_gares[k][0] as AudioStreamPlayer3D).global_position
		var nom_ef: String = "tph_quai_effort" if pf == "tph" else "tcdm_gare_effort"
		if _sons[nom_ef] == null:         # (prise absente : PRISES_PRIVEES)
			p.stop()
			continue
		var ac: Array = accord(nom_ef, r)
		p.volume_db = -8.0 + GAIN_AMBIANCE + float(ac[0]) + 20.0 * log(_part[k]) / log(10.0) - _etouffe()
		p.pitch_scale = float(ac[1])
		if p.stream != _sons[nom_ef]:
			p.stop()
			p.stream = _sons[nom_ef]
		if not p.playing:
			p.play(randf() * 8.0)
	for lg2 in vus:
		_r_gare[lg2] = clampf(_regime(lg2), 0.0, 1.0)


## Ouverture des portes (0 à 1) à l'abscisse x d'une gare de longueur l : la loi de LigneRemontee, terminus.
static func ouverture_portes(x: float, l: float, lf: float = LigneRemontee.L_FREIN) -> float:
	return clampf((minf(x, l - x) - lf) / 2.0, 0.0, 1.0)


func _noter(son: String, lg: LigneRemontee, i: int, x: float, l: float) -> void:
	if journaliser:
		journal.append([_t, son, String(lg.name), i, x, l])


func _cabine_dit(lg: LigneRemontee, i: int, son: String, vol: float, hauteur: float) -> void:
	var libre: Array = []
	for e in _cab3d:
		if not (e[0] as AudioStreamPlayer3D).playing:
			libre = e
			break
	if libre.is_empty():
		libre = _cab3d.pop_front()          # (la plus ancienne cède la place)
		_cab3d.append(libre)
	var p: AudioStreamPlayer3D = libre[0]
	libre[1] = lg
	libre[2] = i
	p.stream = _sons[son]
	p.volume_db = vol
	p.pitch_scale = hauteur
	p.global_position = lg.global_transform * (lg.point(lg._vehicules[i][1])[0] as Vector3)
	p.play()


func _cabines_en_gare(sk: Vector3, delta: float) -> void:
	for e in _cab3d:
		var p: AudioStreamPlayer3D = e[0]
		if p.playing and is_instance_valid(e[1]) and int(e[2]) < (e[1] as LigneRemontee).nombre_vehicules():
			var lge: LigneRemontee = e[1]
			p.global_position = lge.global_transform * (lge.point(lge._vehicules[int(e[2])][1])[0] as Vector3)
	_chaines_1974(sk)
	_t_cab -= delta
	if _t_cab > 0.0:
		return
	_t_cab = 0.05
	var vues: Dictionary = {}
	var bord: Array = _a_bord_ou_funival()
	_portes_navettes(sk, bord)
	for eg in _gares:
		var lg: LigneRemontee = eg[1] if is_instance_valid(eg[1]) else null
		if lg == null or vues.has(lg) or not (_prises(lg) in PREFS_QUAI) \
				or (eg[0] as AudioStreamPlayer3D).global_position.distance_to(sk) > PORTEE_CABINES + lg.l_gare:
			continue
		vues[lg] = true
		var pg: String = _prises(lg)
		var avant: Dictionary = _cab_x.get(lg, {})
		var ici: Dictionary = {}
		var r: float = clampf(_regime(lg), 0.0, 1.0)
		for i in range(lg.nombre_vehicules()):
			var z: Array = lg.zone(lg._vehicules[i][1])
			var en_ligne: bool = z[0] == "ligne"
			if en_ligne and not avant.has(i):
				ici[i] = ["ligne", 0.0, 0.0]
				continue
			var x: float = z[1]
			var l: float = z[2]
			var po: float = 0.0 if en_ligne else ouverture_portes(x, l, lg.l_frein())
			ici[i] = [z[0], x, po]
			if not avant.has(i) or en_ligne or r < 0.05:
				continue
			var a: Array = avant[i]
			var moi: bool = not bord.is_empty() and bord[0] == lg and int(bord[1]) == i
			if moi:
				continue                    # (à bord : prises de l'intérieur)
			var xs: float = l - lg.l_frein() - lg.avance_lanceur(String(z[0]), l)
			if a[0] == "ligne":
				_cabine_dit(lg, i, pg + "_cabine_a", -5.0, clampf(r, 0.6, 1.0))
				_noter("entre", lg, i, x, l)
			elif float(a[1]) < xs and x >= xs:
				_cabine_dit(lg, i, pg + "_cabine_b", -5.0, clampf(r, 0.6, 1.0))
				_noter("sort", lg, i, x, l)
			if lg.traverse(i) or pg != "tcdm":
				continue                    # (3S : aucune prise de ses portes)
			if float(a[2]) <= 0.0 and po > 0.0 and x < l * 0.5:
				_cabine_dit(lg, i, "tcdm_portes_ouvre", -4.0, 1.0)
				_noter("ouvre", lg, i, x, l)
			var vq: float = maxf(_v_vehicule(lg, i), 0.05)
			var tf: float = (l - lg.l_frein() - x) / vq
			var tf0: float = (l - lg.l_frein() - float(a[1])) / vq
			if x > l * 0.5 and tf <= T_CLAQUEMENT and tf0 > T_CLAQUEMENT:
				_cabine_dit(lg, i, "tcdm_portes_ferme", -4.0, 1.0)
				_noter("ferme", lg, i, x, l)
		_cab_x[lg] = ici
	for lg3 in _cab_x.keys():
		if not vues.has(lg3):
			_cab_x.erase(lg3)


## Chaînes anti-retour de 1974 (ChaineAntiRetour) : rien sans cabine qui arrive ; un clac par dent, à l'instant où elle passe
## ou retombe, un coup sourd quand une dent prend la cabine. Niveaux ESTIMÉS.
const V_CHAINE: Array = [-5.0, -1.0, -13.0]        # dB : dent repliée par la cabine, prise, dent qui bascule au pignon du haut


func _chaines_1974(sk: Vector3) -> void:
	for eg in _gares:
		var lg: LigneRemontee = eg[1] if is_instance_valid(eg[1]) else null
		if lg == null or lg.trainage == null:
			continue
		for c in lg.trainage.chaines:
			for ev in c.evenements:
				var p: Vector3 = lg.global_transform * (ev[1] as Vector3)
				if int(ev[2]) + 3 >= Engine.get_process_frames() and p.distance_to(sk) < PORTEE_CABINES:
					_dire_en(p, "p74_prise" if int(ev[0]) == 1 else "p74_dent", V_CHAINE[ev[0]], randf_range(0.94, 1.06))
			c.evenements.clear()


func _dire_en(p: Vector3, son: String, vol: float, hauteur: float) -> void:
	var libre: int = 0                        # (toutes prises : la plus ancienne cède la place)
	for k in _cab3d.size():
		if not (_cab3d[k][0] as AudioStreamPlayer3D).playing:
			libre = k
			break
	var e: Array = _cab3d.pop_at(libre)
	_cab3d.append(e)
	e[1] = null
	e[2] = -1
	var j: AudioStreamPlayer3D = e[0]
	j.stream = _sons[son]
	j.volume_db = vol
	j.pitch_scale = hauteur
	j.global_position = p
	j.play()


## Funitel à va-et-vient : portes des deux trains, ensemble, à quai (FunitelMarche.son_portes) — une prise par train à
## portée, ou celle de l'intérieur pour le train où l'on est.
func _portes_navettes(sk: Vector3, bord: Array) -> void:
	var faites: Array = []
	for eg in _gares:
		var lg: LigneRemontee = eg[1] if is_instance_valid(eg[1]) else null
		if lg == null or lg in faites or not lg.navette():
			continue
		faites.append(lg)
		var son: String = LigneRemontee.FunitelMarche.son_portes(lg, T_CLAQUEMENT)
		if son == "":
			continue
		_noter(son, lg, -1, 0.0, 0.0)
		var gr: int = LigneRemontee.FunitelMarche.groupe(lg)
		var mien: int = LigneRemontee.FunitelMarche.train(lg, int(bord[1])) if not bord.is_empty() and bord[0] == lg else -1
		for t in range(2):
			var i: int = t * gr + (gr >> 1)
			if t == mien:
				_coup(lg, "tcdm_portes_" + son)
			elif i < lg.nombre_vehicules() and (lg.global_transform * (lg.point(lg._vehicules[i][1])[0] as Vector3)).distance_to(sk) < PORTEE_CABINES:
				_cabine_dit(lg, i, "tcdm_portes_" + son, -4.0, 1.0)


## Les portes de la cabine où l'on est : ouverture quand elles commencent à s'ouvrir, claquement calé sur la fermeture.
func _portes_a_bord(lg: LigneRemontee, z: Array, v: float, bruit: bool) -> void:
	if z[0] == "ligne":
		_portes_bord = 0.0
		_portes_dit = 0
		return
	var x: float = z[1]
	var l: float = z[2]
	var po: float = ouverture_portes(x, l, lg.l_frein())
	if not bruit:
		_portes_bord = po
		return
	if x < l * 0.5:
		if po > 0.0 and _portes_dit == 0:
			_portes_dit = 1
			_coup(lg, "tcdm_portes_ouvre")
			_noter("bord_ouvre", lg, -1, x, l)
	elif _portes_dit != 2 and v > 0.05 and (l - lg.l_frein() - x) / v <= T_CLAQUEMENT and x < l - lg.l_frein() + 1.0:
		_portes_dit = 2
		_coup(lg, "tcdm_portes_ferme")
		_noter("bord_ferme", lg, -1, x, l)
	_portes_bord = po


# --- portiques et portillons --------------------------------------------------------

## Sous le portique d'entrée d'une remontée, le forfait est validé (bip, toutes
## les remontées) ; aux TSD, le passage des portillons et du tapis roulant
## (retour d'utilisateur, 25/10/2026).
var _vus: Dictionary = {}          # repère → instant du dernier son


func _portiques(sk: Vector3) -> void:
	if not domaine.a_bord.is_empty():
		return
	for e in _gares:
		if e[1] == null or not is_instance_valid(e[1]):
			continue
		var lg: LigneRemontee = e[1]
		for n in domaine._portiques(lg):          # (en cache : find_children à chaque image coûtait 3 ms)
			var c: Vector3 = (n as Node3D).global_position
			if Vector2(sk.x - c.x, sk.z - c.z).length() < 1.6 and absf(sk.y - c.y) < 3.0:
				_une_fois(n, "tsft_forfait" if lg.tapis != null else "tsd_forfait", 8.0)
		if _prises(lg) == "tsd":
			for aval in [true, false]:
				var q: Vector3 = lg.global_transform * lg.position_portillons(aval)
				if Vector2(sk.x - q.x, sk.z - q.z).length() < 1.4 and absf(sk.y - q.y) < 3.0:
					_une_fois(str(lg.get_instance_id()) + str(aval), "tsd_portillons", 15.0)


func _retours_perches(sk: Vector3) -> void:
	for e in _gares:
		if e[1] == null or not is_instance_valid(e[1]):
			continue
		var lg: LigneRemontee = e[1]
		if lg.famille != "perche_debrayable":
			continue
		var cle: int = lg.get_instance_id()
		var n: int = lg.retours_magasin
		var n0: int = int(_retours_vus.get(cle, n))
		_retours_vus[cle] = n
		if n > n0:
			var pos: Vector3 = lg.global_transform * lg.point(lg.s_debrayage())[0]
			if pos.distance_to(sk) < 90.0:
				_file.append([_t, "perche_retour", true, pos, randf_range(-2.0, 0.0), randf_range(0.94, 1.06)])


func _une_fois(cle: Variant, nom: String, delai: float) -> void:
	if _vus.has(cle) and _t - float(_vus[cle]) < delai:
		_vus[cle] = _t
		return
	_vus[cle] = _t
	_coup(null, nom)


# --- à bord -----------------------------------------------------------------------------

func _son_ligne(lg: LigneRemontee) -> String:
	if lg.teleski():
		return "teleski"
	if lg.tricable() or lg.vaetvient():
		return "ligne_3s"
	if lg.famille.begins_with("cabine"):
		return "ligne_cabine"
	return "ligne_siege"


func _a_bord(delta: float) -> void:
	var ab: Array = _a_bord_ou_funival()
	# téléski : départ à la prise de la perche, lâcher (et retour de la perche) à la fin
	var tk_ici: LigneRemontee = null
	if not ab.is_empty() and is_instance_valid(ab[0]) and (ab[0] as LigneRemontee).teleski():
		tk_ici = ab[0]
	var tsd_ici: LigneRemontee = null
	if not ab.is_empty() and is_instance_valid(ab[0]) and _prises(ab[0]) == "tsd":
		tsd_ici = ab[0]
	if tsd_ici != null and _tsd_prec == null:
		_coup(tsd_ici, "tsd_embarquement")
	elif tsd_ici == null and _tsd_prec != null and is_instance_valid(_tsd_prec):
		_coup(_tsd_prec, "tsd_debarquement")
	_tsd_prec = tsd_ici
	var tsf_ici: LigneRemontee = null
	if not ab.is_empty() and is_instance_valid(ab[0]) and (ab[0] as LigneRemontee).famille.begins_with("siege_fixe"):
		tsf_ici = ab[0]
	if tsf_ici != null and _tsf_prec == null:
		_coup(tsf_ici, "tsf_embarquement")
	_tsf_prec = tsf_ici
	if tk_ici != null and _tk_prec == null:
		_coup(tk_ici, _prises(tk_ici) + "_depart")
	elif tk_ici == null and _tk_prec != null and is_instance_valid(_tk_prec):
		_coup(_tk_prec, "tkd_lacher" if _prises(_tk_prec) == "tkd" else "tke_arrivee")
	_tk_prec = tk_ici
	# skis sur la neige, tiré par la perche : la vitesse du câble
	var v_tk: float = tk_ici.vitesse_reelle if tk_ici != null else 0.0
	var c_skis: float = -60.0 if v_tk < 0.2 else -14.0 + 16.0 * log(clampf(v_tk / 3.0, 0.1, 1.5)) / log(10.0)
	if v_tk >= 0.2 and not _skis.playing:
		_skis.volume_db = -60.0
		_skis.play(randf() * 5.0)
	_skis.volume_db = move_toward(_skis.volume_db, c_skis, get_process_delta_time() * 40.0)
	_skis.pitch_scale = clampf(0.8 + 0.08 * v_tk, 0.8, 1.2)
	if v_tk < 0.2 and _skis.volume_db <= -59.0 and _skis.playing:
		_skis.stop()
	if ab.is_empty() or not is_instance_valid(ab[0]) or not (ab[0] as LigneRemontee).roule:
		_ligne.volume_db = move_toward(_ligne.volume_db, -60.0, delta * 50.0)
		_lanceur.volume_db = move_toward(_lanceur.volume_db, -60.0, delta * 50.0)
		if _ligne.volume_db <= -59.0:
			_ligne.stop()
		if _lanceur.volume_db <= -59.0:
			_lanceur.stop()
		_d_prec = NAN
		_lg_bord = null
		_r_bord = -1.0
		_zone3s = ""
		_x3s_prec = -1.0
		if _annonce != null and _annonce.playing:
			_annonce.stop()                # (descendu de la cabine : l'annonce de bord se tait)
		_ruisseau.volume_db = move_toward(_ruisseau.volume_db, -60.0, delta * 40.0)
		if _ruisseau.volume_db <= -59.0:
			_ruisseau.stop()
		return
	var lg: LigneRemontee = ab[0]
	var i: int = ab[1]
	if i >= lg.nombre_vehicules():
		return
	var s: float = lg._vehicules[i][1]
	var z: Array = lg.zone(s)
	var v: float = _v_vehicule(lg, i)
	var vr: float = clampf(v / maxf(lg.vitesse, 0.1), 0.0, 1.2)
	_lg_bord = lg
	_r_bord = vr
	_maj_ruisseau(delta, lg, s)
	var pref: String = _prises(lg)
	if pref != "":
		_a_bord_3s(delta, lg, s, z, v, pref)
		return
	var son: String = _son_ligne(lg)
	if _ligne.stream != _sons[son]:
		_ligne.stream = _sons[son]
	if not _ligne.playing:
		_ligne.volume_db = -60.0
		_ligne.play(randf() * 6.0)
	# le vent et le roulement suivent la vitesse ; en gare, abrité
	# (retour d'essai PC du 29/11/2026 : « tu simules le vent instantané, faut le répercuter en direct sur le son ») :
	# en ligne, le souffle suit la vitesse de l'AIR par rapport au véhicule — vent du moment (rafales comprises,
	# LigneRemontee.vent_monde) moins le déplacement le long du câble — : vent de face plus fort, dans le dos plus
	# doux, rafales entendues à l'arrêt ; ~v² en puissance (20 log10 du rapport à la vitesse nominale)
	var cible: float = -60.0 if vr < 0.02 else -10.0 + 20.0 * log(maxf(vr, 0.05)) / log(10.0)
	var r_air: float = vr
	if z[0] == "ligne":
		var tg: Vector3 = lg._point_cable(s)[1]
		var v_veh: Vector3 = (tg.normalized() if tg.length() > 1e-4 else Vector3.FORWARD) * v
		var air: float = (lg._vent_local - v_veh).length()
		r_air = air / maxf(lg.vitesse, 1.0)
		var poids_air: float = 1.0 if son == "ligne_siege" else 0.5          # (cabine : le roulement compte autant)
		var c_air: float = -60.0 if r_air < 0.05 else -10.0 + 20.0 * log(r_air) / log(10.0)
		cible = maxf(cible, lerpf(cible, c_air, poids_air)) if vr >= 0.02 else c_air - (0.0 if son == "ligne_siege" else 6.0)
	if z[0] != "ligne" and son == "ligne_siege":
		cible -= 8.0
	if (cible > -59.0) and not _ligne.playing:
		_ligne.play(randf() * 6.0)
	_ligne.volume_db = move_toward(_ligne.volume_db, cible, delta * 30.0)
	_ligne.pitch_scale = lerpf(0.75, 1.10, clampf(maxf(vr, r_air * 0.8), 0.0, 1.2))
	# lanceur : en gare d'un débrayable, pneus à la vitesse du véhicule
	var pneus: bool = z[0] != "ligne" and not lg.fixe() and not lg.vaetvient() and v > 0.05
	var c2: float = -9.0 if pneus else -60.0
	if pneus and not _lanceur.playing:
		_lanceur.volume_db = -60.0
		_lanceur.play()
	_lanceur.volume_db = move_toward(_lanceur.volume_db, c2, delta * 60.0)
	_lanceur.pitch_scale = clampf(v / 5.0, 0.25, 1.8)
	if not pneus and _lanceur.volume_db <= -59.0:
		_lanceur.stop()
	# pylônes franchis par le véhicule où l'on est (pas au téléphérique
	# va-et-vient : il n'a pas de boucle)
	if lg.vaetvient():
		_d_prec = NAN
		return
	var p: Vector3 = lg.point(s)[0]
	var d: float = -p.z
	var montee: bool = lg._cote(p) == signf(lg._x_brin(true))
	if z[0] == "ligne" and not is_nan(_d_prec) and absf(d - _d_prec) < 5.0:
		for q in lg._pyl:
			var dp: float = q[1]
			if (_d_prec - dp) * (d - dp) <= 0.0 and d != _d_prec:
				_salve(lg, q[0], montee, absf(v), false, Vector3.ZERO)
	_d_prec = d if z[0] == "ligne" else NAN


## 3S et télécabines, à bord (prises réelles) : ambiance de la zone (gare portes ouvertes en aval, gare
## motrice portes fermées en amont, ligne), fondue à chaque changement ;
## freinage au lanceur en entrant en gare, accélération en en sortant ;
## passage de pylône joué pour que ses chocs (1,5–2,9 s dans la prise)
## tombent au droit du pylône.
## Préfixe des prises réelles de la ligne : "3s" (Olympique), "tcd" (télécabines
## débrayables), ou "" (sons synthétisés).
func _prises(lg: LigneRemontee) -> String:
	if lg.tricable():
		return "3s"
	if lg.famille == "cabine_funi":
		return "funi"          # (avant le va-et-vient : le Funival en hérite)
	if lg.reglage("groupe_son", "") != "":
		return String(lg.reglage("groupe_son", ""))      # (prises de son propres à un appareil)
	if lg.famille.begins_with("siege") and not lg.famille.begins_with("siege_fixe"):
		return "tsd"
	if lg.famille == "perche_debrayable":
		return "tkd"           # (les téléskis à enrouleur, différents, gardent leurs sons)
	if lg.teleski():
		return "tke"           # enrouleurs et perches en T
	if lg.famille.begins_with("siege_fixe"):
		return "tsf"
	if lg.vaetvient():
		return "tph"
	if lg.famille.begins_with("cabine") and not lg.vaetvient():
		if not lg.fixe() and not lg.pulsee() and not lg.funitel() and lg.annee >= ANNEE_TCD_MODERNE \
				and lg.places_vehicule() >= PLACES_TCD_MODERNE:
			return "tcdm"
		return "tcd"
	return ""


## Prise du passage d'un pylône et instant du choc dans la prise (s) : télécabine
## selon les galets (porteur, compression, les deux, deux compressions
## rapprochées) ; 3S, une seule prise.
## Télécabines et télésièges débrayables (23/12/2026, retour d'utilisateur : « le clac-clac des galets arrive trop tard,
## complètement décalé ; découper le son : l'ambiance du départ d'un côté, le pylône de compression de l'autre ») :
## l'instant rendu est le MILIEU du train de chocs (enveloppe au-dessus de 1,5 kHz), qui tombe au droit du pylône — avant,
## c'était le premier choc, et tout le train sonnait après le pylône ; les prises tcd_pyl_c (6 s d'approche avant les
## galets), tcd_pyl_s et tsd_pyl_s sont coupées juste avant leurs chocs (0,3 s) : moins de temps à prédire dans le lanceur.
func _prise_pylone(lg: LigneRemontee, k: int, montee: bool, pref: String) -> Array:
	if pref == "3s":
		return ["3s_pylone", 1.6]
	if pref == "pano":
		return ["pano_pyl_s", 3.0]       # (choc de la pince dans le pylône à 3,0 s de la prise)
	if pref == "boisses":
		var pr0: Array = _prise_pylone(lg, k, montee, "tcd")
		return pr0 if String(pr0[0]) != "tcd_pyl_s" else ["boisses_pyl_s", 1.7]
	if pref == "tsd":
		# compressions : UN passage par pylône (retour d'utilisateur du 11/11/2026 : « le son des galets compression
		# sur pylône est décalé et en double ») — la prise des deux pylônes n'avait pas de choc repéré : calée à
		# 0,3 s, ses galets ne sonnaient qu'à 1,75 s (spectrogramme), et la fin (souffle) faisait un second
		# passage ; tsd_pyl_c = son premier train de chocs seul, choc à 0,3 s
		var nat0: Array = lg.pylones[k].get("montee" if montee else "descente", []).map(func(g1): return String(g1[1]))
		if "C" in nat0 and not ("S" in nat0 or "SC" in nat0):
			return ["tsd_pyl_c", 0.9]
		return ["tsd_pyl_s", 0.8]
	if pref == "tkd" or pref == "tsf" or pref == "tke":
		# (instants des chocs relus au spectrogramme, 11/11/2026 : téléski à enrouleurs, galets à 2,0 s et non 2,95 —
		# la perche qui redescend, à 3,4 s, faisait un second passage : prise réduite aux galets, tke_pyl_c1)
		var chocs: Dictionary = {"tkd": [0.3, 0.42], "tsf": [T_PYL_C_TSF, 1.65], "tke": [0.3, 1.52]}
		for g0 in lg.pylones[k].get("montee" if montee else "descente", []):
			if String(g0[1]) in ["C", "SC"]:
				return [pref + ("_pyl_c1" if pref == "tke" else "_pyl_c"), chocs[pref][0]]
		return [pref + "_pyl_s", chocs[pref][1]]
	var p: Dictionary = lg.pylones[k]
	var s_: bool = false
	var c_: bool = false
	for g in p.get("montee" if montee else "descente", []):
		var nat: String = String(g[1])
		s_ = s_ or nat in ["S", "SC"]
		c_ = c_ or nat in ["C", "SC"]
	if s_ and c_:
		return ["tcd_pyl_sc", 0.65]
	if c_:
		# une autre compression à moins de 40 m : les deux pylônes rapprochés
		for k2 in [k - 1, k + 1]:
			if k2 >= 0 and k2 < lg.pylones.size() and absf(float(lg.pylones[k2]["d"]) - float(p["d"])) < 40.0:
				for g2 in lg.pylones[k2].get("montee" if montee else "descente", []):
					if String(g2[1]) == "C":
						# (un passage court par pylône : la prise des deux pylônes, déclenchée au premier avec son second
						# train à 2,9 s, ne tombait sur le second qu'à une vitesse et un écart donnés)
						return ["tcd_pyl_c1", 0.6]
		return ["tcd_pyl_c", 1.0]
	return ["tcd_pyl_s", 0.4]


func _a_bord_3s(delta: float, lg: LigneRemontee, s: float, z: Array, v: float, pref: String) -> void:
	_lanceur.volume_db = move_toward(_lanceur.volume_db, -60.0, delta * 60.0)
	var zone: String = "ligne"
	if pref == "tkd" or pref == "tke" or lg.navette():
		z = ["ligne", 0.0, 0.0]          # (funitel à va-et-vient : ni contour ni lanceur, un seul son qui suit la vitesse)
	if lg.navette() and LigneRemontee.FunitelMarche.porte(lg) > 0.5:
		_sans_ambiance(delta)             # (portes ouvertes : la gare elle-même, en 3D)
		return
	if pref == "tph":
		_a_bord_tph(delta, lg)
		return
	if pref == "funi":
		_a_bord_funi(delta, lg)
		return
	if pref == "tsd":
		var zd: String = "ligne" if z[0] == "ligne" else ("gare" if z[0] == "gare_aval" else "gare_haut")
		if zd == "ligne" and lg.regime() < 0.05 and lg.etat != "marche":
			zd = "arrete"
		if _zone3s == "ligne" and zd != "ligne" and zd != "arrete":
			_coup(lg, "tsd_arrivee")
		_zone3s = zd
		if zd == "gare" or zd == "gare_haut":
			# en gare, c'est la gare qu'on entend (son 3D, le même qu'à pied) : la même prise rejouée à bord, sans
			# atténuation et à un autre instant, faisait un saut net à l'assise (retour d'utilisateur du 19/11/2026 :
			# « entre debout sur la marque stop et assis, le changement sonore est brutal alors que c'est pareil »)
			_sans_ambiance(delta)
		else:
			_ambiance(delta, lg, "tsd_" + zd, -2.0 if zd != "arrete" else 0.0)
		# (dès la gare : les compressions de sortie de gare sont passées avant le
		# début de la zone « ligne », leur prise arrivait trop tard — retour
		# d'utilisateur, 27/10/2026)
		_pylones_reels(lg, s, v, pref, zd != "arrete")
		return
	if pref == "tsf":
		var zt: String = "ligne" if z[0] == "ligne" else ("motrice" if z[0] == "gare_aval" else "arrivee")
		if zt == "ligne":
			_ambiance(delta, lg, pref + "_" + zt, -2.0)
		else:
			_sans_ambiance(delta)          # (la gare, en 3D : comme au TSD)
		# (dès la gare de départ, comme au TSD : la compression de sortie est à quelques mètres du nez)
		_pylones_reels(lg, s, v, pref, true)
		return
	if z[0] == "gare_aval":
		zone = "gare"
	elif z[0] == "gare_amont":
		zone = "motrice" if pref == "3s" else "gare"
	# coups : freinage en entrant en gare, accélération au début du lanceur de sortie
	var x: float = z[1] if z[0] != "ligne" else -1.0
	var l: float = z[2] if z[0] != "ligne" else 0.0
	# gares des Boisses : la même ambiance qu'aux Brévières (retour d'essai PC/PWA du 01/12/2026 : « aux Boisses
	# c'est merdique ») — la ligne et ses pylônes gardent leurs prises
	var pg: String = "tcd" if pref == "boisses" else pref
	# (Panoramic : pas de lanceur — cabines à pince fixe qui ralentissent avec tout le câble ; gare : sa machinerie)
	if pref != "pano" and _zone3s == "ligne" and zone != "ligne":
		_coup(lg, pg + "_lanceur_dec")
	if pref != "pano" and x >= 0.0 and _x3s_prec >= 0.0 and _x3s_prec < l - LigneRemontee.L_FREIN - 1.0 and x >= l - LigneRemontee.L_FREIN - 1.0:
		_coup(lg, pg + "_lanceur_acc")
		if pref == "3s" and z[0] == "gare_aval":
			_annonce_depart(lg)
	_x3s_prec = x
	_zone3s = zone
	if pref in PREFS_QUAI:
		_portes_a_bord(lg, z, v, pref == "tcdm")
	# boucle d'ambiance : changement de prise en fondu ; abaissée pendant les coups
	var son: String = (pg if zone != "ligne" else pref) + "_" + zone
	if pref == "p74" and zone != "ligne":
		son = "p74_convoyage"             # (à bord, sur les tapis)
	if pref in PREFS_QUAI and zone != "ligne" and _portes_bord > 0.5:
		# portes ouvertes : on entend la gare elle-même (son 3D, le même qu'à pied : pas de saut à l'assise)
		_sans_ambiance(delta)
		return
	var cible: float = -4.0 + GAIN_AMBIANCE
	if _coup3s.playing or _coup3s_b.playing:
		cible = -18.0 + GAIN_AMBIANCE
	# la cabine vibre de plus en plus à l'approche d'un pylône (retour d'utilisateur,
	# 25/10/2026) : l'ambiance monte de 5 dB dans les 2 s qui précèdent
	cible += 5.0 * _approche
	cible += _accord_vitesse(lg, son)[0]
	var rv: float = _r_de(lg)
	# arrêté en ligne : le vent, la cabine qui grince — un plancher, pas un saut : au retour élastique du câble après
	# un arrêt d'urgence, la cabine repart à 0,5 m/s et le son ne doit pas retomber sous celui de l'arrêt (banc du 16/12)
	# (Panoramic : la boucle est le roulement lui-même — plancher plus bas, il se tait presque à l'arrêt)
	if zone == "ligne":
		cible = maxf(cible, (-32.0 if pref == "pano" else -24.0) + GAIN_AMBIANCE)
	if _ligne.stream != _sons[son]:
		_ligne.volume_db = move_toward(_ligne.volume_db, -50.0, delta * 80.0)
		if _ligne.volume_db <= -49.0 or not _ligne.playing:
			_ligne.stream = _sons[son]
			_ligne.play(randf() * 3.0)
	elif not _ligne.playing:
		_ligne.volume_db = -50.0
		_ligne.play(randf() * 3.0)
	else:
		_ligne.volume_db = move_toward(_ligne.volume_db, cible, delta * 20.0)
	_ligne.pitch_scale = _accord_vitesse(lg, son)[1] if zone != "ligne" or pref == "pano" else lerpf(1.0, _accord_vitesse(lg, son)[1], clampf(rv / 0.1, 0.0, 1.0))
	_galets_pulse(lg, zone, v, rv, pref)
	# pylônes : la prise démarre avant le pylône, au temps qu'il faut pour l'atteindre ; dès le lanceur de départ (les
	# compressions de sortie de gare sont à moins de 30 m du nez)
	if rv < 0.05 or v < 0.1:
		return
	var p: Vector3 = lg.point(s)[0]
	var d: float = -p.z
	var monte: bool = lg._cote(p) == signf(lg._x_brin(true))
	# (va-et-vient : un train garde sa voie dans les deux sens)
	var va_haut: bool = LigneRemontee.FunitelMarche.monte(lg, int(_a_bord_ou_funival()[1])) if lg.navette() else monte
	_galets_du_nez(lg, s, pref)
	_approche = 0.0
	for k in range(lg.pylones.size()):
		var dp: float = float(lg.pylones[k]["d"])
		var ecart: float = (dp - d) if va_haut else (d - dp)
		if ecart <= 0.0:
			continue
		if ecart / maxf(lg.vitesse * lg.regime(), 0.05) > 8.0:
			continue            # (la plus longue avance d'une prise : 6,15 s ; plus loin, rien à décider à cette image)
		var te: float = _temps_avant(lg, s, ecart) if not lg.navette() else ecart / v
		_approche = maxf(_approche, clampf(1.0 - te / 2.0, 0.0, 1.0))
		if te > 8.0:
			continue
		var cad: PyloneRemontee = _pylone_cadres(lg, dp)
		if cad != null:
			var cle_c: String = "%s_%d" % [lg.name, int(dp)]
			if (not _pyl3s.has(cle_c) or _t - float(_pyl3s[cle_c]) > 20.0) and _salve_cadres(lg, cad, dp, monte, va_haut, ecart, v, false, pref):
				_pyl3s[cle_c] = _t
			continue
		var pr: Array = _prise_pylone(lg, k, monte, pref)
		if String(pr[0]) == "":
			continue
		var cle: String = "%s_%d" % [lg.name, int(dp)]
		# télécabines : un choc réel par galet (comme _pylones_reels) ; le 3S garde sa prise (pas de chocs isolables)
		# (prises entières, telles que données : retour d'utilisateur du 14/11/2026, « pas les traiter comme ça ou on
		# entend plus rien » — plus de salve d'un choc extrait par galet)
		var liste: Array = []
		if not liste.is_empty():
			var pas: float = PAS_GALET
			var avance: float = (float(liste.size() - 1) * 0.5 * pas) / v + 0.05
			if te < avance and (not _pyl3s.has(cle) or _t - float(_pyl3s[cle]) > 20.0):
				_pyl3s[cle] = _t
				var t0: float = _t + maxf(te - avance + 0.05, 0.0)
				for j in range(liste.size()):
					_file.append([t0 + float(j) * pas / v, liste[j], false, Vector3.ZERO, randf_range(-6.0, -3.0), randf_range(0.95, 1.05)])
			continue
		# prise enregistrée à pleine vitesse : au ralenti, rejouée plus lentement (chocs des galets espacés comme sur le
		# câble), son choc d'autant plus tard
		# (au régime de la LIGNE, pas à la vitesse du véhicule : dans le lanceur il roule encore lentement, la prise
		# partait ralentie de moitié et son choc tombait bien après le pylône de compression de la sortie de gare —
		# retour d'utilisateur du 23/12/2026 : « en sortie de lanceur, les sons du pylône compression ne sont pas
		# synchronisés »)
		var hp: float = clampf(lg.regime(), 0.5, 1.0)
		if te < float(pr[1]) / hp:
			if not _pyl3s.has(cle) or _t - float(_pyl3s[cle]) > 20.0:
				_pyl3s[cle] = _t
				_coup(lg, pr[0], hp)


## Panoramic en gare (marche pulsée) : le chariot de la cabine roule sur le rail de demi-tour — un claquement de galet à
## chaque joint, au pas PAS_RAIL_PULSE (ESTIMÉ), d'autant plus serré, fort et aigu que la cabine va vite ; rien à l'arrêt.
## Joué sur les joueurs des chocs déjà là (_file) : aucune voix de plus.
const PAS_RAIL_PULSE: float = 3.0
var _rail_d: float = 0.0


func _galets_pulse(_lg: LigneRemontee, zone: String, v: float, rv: float, pref: String) -> void:
	if pref != "pano" or zone == "ligne" or v < 0.4:
		_rail_d = 0.0
		return
	_rail_d += v * get_process_delta_time()
	if _rail_d >= PAS_RAIL_PULSE:
		_rail_d = fmod(_rail_d, PAS_RAIL_PULSE)
		_file.append([_t, "galet_support", false, Vector3.ZERO, -14.0 + 20.0 * log(maxf(rv, 0.05)) / log(10.0), lerpf(0.8, 1.1, rv)])


func _maj_ruisseau(delta: float, lg: LigneRemontee, s: float) -> void:
	var proche: float = INF
	if lg.famille.begins_with("siege") and not lg.ruisseaux.is_empty() and lg.zone(s)[0] == "ligne":
		var d: float = -(lg.point(s)[0] as Vector3).z
		for dr in lg.ruisseaux:
			proche = minf(proche, absf(d - dr))
	var cible: float = -60.0
	if proche < PORTEE_RUISSEAU:
		cible = lerpf(-6.0, -40.0, proche / PORTEE_RUISSEAU)
		if not _ruisseau.playing:
			_ruisseau.stream = _sons["tsf_ruisseau"]
			_ruisseau.volume_db = -60.0
			_ruisseau.play(randf() * 4.0)
	_ruisseau.volume_db = move_toward(_ruisseau.volume_db, cible, delta * 15.0)
	if cible <= -59.0 and _ruisseau.volume_db <= -59.0 and _ruisseau.playing:
		_ruisseau.stop()


## Téléphérique : temps restant (s) jusqu'à l'arrêt au quai d'arrivée, s'il roule ; −1 sinon.
func _tph_reste(tp: Telepherique) -> float:
	if tp._phase != "route" or absf(tp._v) < 0.3:
		return -1.0
	var pr: Dictionary = tp._profil()
	var v: float = absf(tp._v)
	var but: float = tp._x_quai(false) if tp._sens > 0.0 else tp._x_quai(true)
	var reste: float = absf(but - tp._s)
	var a_f: float = maxf(float(pr["a_frein"]), 0.05)
	var v_pas: float = maxf(float(pr["v_pas"]), 0.3)
	var d_pas: float = float(pr["d_pas"])
	var d_fr: float = maxf(v * v - v_pas * v_pas, 0.0) / (2.0 * a_f)
	return maxf(reste - d_fr - d_pas, 0.0) / v + maxf(v - v_pas, 0.0) / a_f + d_pas / v_pas


## Téléphérique (va-et-vient) : prise réelle de la cabine, à quai comme en route.


func _a_bord_tph(delta: float, lg: LigneRemontee) -> void:
	var tp: Telepherique = lg as Telepherique
	# (tous les téléphériques va-et-vient, Grande Motte comprise depuis le 22/12/2026 — « on entend du vent » sur sa
	# prise de ligne : la prise réelle de la cabine en croisière, en route comme à quai, un seul son qui suit la vitesse
	# vraie de la cabine, sans bascule au départ ; à quai, la gare entendue par les portes : _maj_gares, _etouffe. Le
	# freinage s'y entend à la vitesse vraie : plus de prise de synthèse de l'approche, qui baissait l'ambiance de 14 dB)
	_ambiance(delta, lg, "tph_cabine", -2.0)
	# (croisement des deux cabines : plus de son à part. L'ancien, de synthèse, tranchait sur la prise réelle de la
	# cabine — retour d'utilisateur du 23/12/2026, « au croisement il y a encore le son d'avant »)


## Véhicule où est le skieur : assis (domaine.a_bord) ou debout dans un véhicule du Funival (retour d'utilisateur du
## 25/11/2026 : « aucun son du Funival » — a_bord ne vaut que pour les sièges et cabines, on n'est jamais assis au
## Funival, ses sons ne se jouaient pas).
func _a_bord_ou_funival() -> Array:
	if not domaine.a_bord.is_empty():
		return domaine.a_bord
	var fu: Funival = Funival.actif if Funival.actif != null and is_instance_valid(Funival.actif) else null
	if fu != null and domaine.skieur != null:
		var k: int = fu.vehicule_contenant(domaine.skieur.global_position)
		if k >= 0:
			return [fu, k]
	return []


## Funival à bord : ses propres sons, tirés de la vidéo de la montée vue de l'arrière (minutages donnés par un utilisateur,
## 25/11/2026 ; tools_sons_reels.py, profil funival) : à quai en bas, l'intérieur de la rame ; buzzer, fermeture des
## portes, buzzer de départ ; démarrage, croisière dehors puis dans le tunnel (et son entrée) ; ralentissement avant
## l'évitement, croisement, reprise ; ralentissement jusqu'à l'arrêt en gare (sa fin calée sur l'arrêt prévu) ; en gare
## du haut, compresseurs puis ouverture des portes. Le profil de marche du jeu n'est pas touché : les prises s'y calent.
## La salle des machines s'entend autour de la gare amont.
const SONS_FUNI: Array = [["funi_quai_bas", "remontees/funi_quai_bas", true], ["funi_gare_haut", "remontees/funi_gare_haut", true],
	["funi_dehors", "remontees/funi_dehors", true], ["funi_tunnel", "remontees/funi_tunnel", true],
	["funi_buzzer", "remontees/funi_buzzer", false], ["funi_portes", "remontees/funi_portes", false],
	["funi_buzzer_depart", "remontees/funi_buzzer_depart", false],
	["funi_entree_tunnel", "remontees/funi_entree_tunnel", false],
	["funi_croisement", "remontees/funi_croisement", false],
	["funi_compresseur", "remontees/funi_compresseur", false],
	["funi_ouverture", "remontees/funi_ouverture", false],
	["funi_quai_haut", "remontees/funi_quai_haut", true], ["funi_machines_repos", "remontees/funi_machines_repos", true], ["funi_machines_pleine", "remontees/funi_machines_pleine", true],
	["funi_buzzer_haut", "remontees/funi_buzzer_haut", false], ["funi_d_portes", "remontees/funi_d_portes", false],
	["funi_d_tunnel", "remontees/funi_d_tunnel", true], ["funi_d_sortie", "remontees/funi_d_sortie", false],
	["funi_d_dehors", "remontees/funi_d_dehors", true],
	["funi_d_ouverture", "remontees/funi_d_ouverture", false]]
const FUNI_BUZZER_HAUT: float = 3.0      # s : buzzer de départ en haut
const FUNI_BUZZER_DEPART: float = 6.0    # s : funi_buzzer_depart, fini à l'instant du départ
const FUNI_ENTREE_TUNNEL: float = 6.0    # s : dans funi_entree_tunnel, l'entrée sous la roche
const FUNI_EVIT_DEMI: float = 80.0       # m de part et d'autre du centre de l'évitement (20 s à 8 m/s)
var _funi_phase: String = ""
var _funi_t_arrivee: float = -100.0
var _funi_ouv_jouee: bool = false
var _funi_etapes: Dictionary = {}       # étapes déjà jouées du trajet ou du quai en cours


func _a_bord_funi(delta: float, lg: LigneRemontee) -> void:
	var tp: Telepherique = lg as Telepherique
	var v: float = absf(tp._v)
	var fv: Funival = lg as Funival
	var ab: Array = _a_bord_ou_funival()
	var i_v: int = int(ab[1]) if ab.size() > 1 else 0
	var d_v: float = float(tp._vehicules[i_v][1])
	var dedans: bool = fv != null and fv.dans_tunnel(d_v)
	var monte: bool = (tp._sens > 0.0) == (i_v == 0)
	if tp._phase != _funi_phase:
		if tp._phase == "quai":
			_funi_t_arrivee = _t
			_funi_ouv_jouee = false
			_coup(lg, "funi_compresseur")
		_funi_phase = tp._phase
		_funi_etapes.clear()
	# (départ, ralentissements, reprise : plus de prises à durée fixe, qui accéléraient à vitesse constante — retour
	# d'essai du 03/12/2026 ; la boucle de roulement, prise à vitesse constante, suit la vitesse vraie)
	if tp._phase == "quai":
		var en_bas: bool = d_v < lg.longueur_h() * 0.5
		_ambiance(delta, lg, "funi_quai_bas" if en_bas else "funi_gare_haut", -6.0)
		if not _funi_ouv_jouee and _t - _funi_t_arrivee >= Funival.T_OUVERTURE:
			_funi_ouv_jouee = true
			_coup(lg, "funi_ouverture" if not en_bas else "funi_d_ouverture")
		if tp.portes_manu:
			if tp.fermetures_manu != int(_funi_etapes.get("ferm", -1)):
				_funi_etapes["ferm"] = tp.fermetures_manu
				_coup(lg, "funi_buzzer")
				_coup(lg, "funi_portes")
			return
		_funi_etapes["ferm"] = tp.fermetures_manu
		# buzzer (2 s) juste avant que les portes bougent, la prise des portes avec elles (Funival.ouverture_portes :
		# fermeture de T_FERMETURE + T_PORTES à T_FERMETURE avant le départ), puis le buzzer de départ (6 s) jusqu'au départ
		var t_ferme: float = Funival.T_FERMETURE + Telepherique.T_PORTES
		_etape_funi(lg, "buzzer", tp._t_quai < t_ferme + 2.0)
		_etape_funi(lg, "portes" if en_bas else "d_portes", tp._t_quai < t_ferme)
		if en_bas:
			_etape_funi(lg, "buzzer_depart", tp._t_quai < FUNI_BUZZER_DEPART)
		else:
			_etape_funi(lg, "buzzer_haut", tp._t_quai < FUNI_BUZZER_HAUT)
		return
	if monte and v < 1.5 and fv != null and d_v > fv.longueur_h() * 0.5:
		_ambiance(delta, lg, "funi_gare_haut", -6.0)       # (accostage : on entend la gare)
	elif monte:
		_ambiance(delta, lg, "funi_tunnel" if dedans else "funi_dehors", -6.0)
	else:
		_ambiance(delta, lg, "funi_d_tunnel" if dedans else "funi_d_dehors", -6.0)
		# sortie du tunnel : 3 s avant le portail dans la prise
		if dedans and v > 8.0 and fv != null and (d_v - fv.portail_d) / v < 3.0:
			_etape_funi(lg, "d_sortie", true)
	# entrée du tunnel (en montant) : l'instant d'entrée de la prise sur le portail
	if fv != null and monte and not dedans and v > 8.0:
		var t_portail: float = (fv.portail_d - d_v) / v
		if t_portail > 0.0 and t_portail < FUNI_ENTREE_TUNNEL:
			_etape_funi(lg, "tunnel", true)
	# croisement : la prise suit la place du véhicule dans l'évitement, éteinte dès qu'il en sort ou qu'il s'arrête
	var ev: bool = fv != null and absf(d_v - fv.centre_evitement()) < FUNI_EVIT_DEMI and v > 4.0
	if ev and (d_v < fv.centre_evitement()) == monte:
		_etape_funi(lg, "crois", true)
	if not ev:
		for p in [_coup3s, _coup3s_b]:
			if p.playing and p.stream == _sons["funi_croisement"]:
				p.volume_db = move_toward(p.volume_db, -50.0, delta * 25.0)
				if p.volume_db <= -49.0:
					p.stop()


## Une étape du Funival, jouée une fois par trajet ou par quai, dès que sa condition est vraie.
func _etape_funi(lg: LigneRemontee, etape: String, ok: bool) -> void:
	if ok and not _funi_etapes.has(etape):
		_funi_etapes[etape] = true
		_coup(lg, {"buzzer": "funi_buzzer", "portes": "funi_portes", "buzzer_depart": "funi_buzzer_depart",
			"tunnel": "funi_entree_tunnel", "d_portes": "funi_d_portes", "buzzer_haut": "funi_buzzer_haut",
			"d_sortie": "funi_d_sortie", "crois": "funi_croisement"}[etape])


## Boucle d'ambiance à bord, changée en fondu ; abaissée pendant les coups,
## montée à l'approche d'un pylône.
## Ambiance de bord éteinte en douceur (la gare, en 3D, prend le relais).
func _sans_ambiance(delta: float) -> void:
	_ligne.volume_db = move_toward(_ligne.volume_db, -60.0, delta * 20.0)
	if _ligne.volume_db <= -59.0 and _ligne.playing:
		_ligne.stop()


func _ambiance(delta: float, lg: LigneRemontee, son: String, base: float) -> void:
	if _sons[son] == null:                # (prise absente : PRISES_PRIVEES)
		if _ligne.playing:
			_ligne.volume_db = move_toward(_ligne.volume_db, -50.0, delta * 80.0)
			if _ligne.volume_db <= -49.0:
				_ligne.stop()
		return
	var cible: float = base + GAIN_AMBIANCE
	if _coup3s.playing or _coup3s_b.playing:
		cible = base - 14.0
	cible += 5.0 * _approche
	cible += _accord_vitesse(lg, son)[0]
	# (boucles de quai du Funival : ce sont les sons de l'arrêt — éteintes à l'arrêt, le quai était muet)
	var a_l_arret: bool = son.ends_with("_arrete") or son in ["funi_quai_bas", "funi_gare_haut"]
	if _r_de(lg) < 0.02 and not a_l_arret:
		cible = base - 20.0
	if _ligne.stream != _sons[son]:
		_ligne.volume_db = move_toward(_ligne.volume_db, -50.0, delta * 80.0)
		if _ligne.volume_db <= -49.0 or not _ligne.playing:
			_ligne.stream = _sons[son]
			_ligne.play(randf() * 3.0)
	elif not _ligne.playing:
		_ligne.volume_db = -50.0
		_ligne.play(randf() * 3.0)
	else:
		_ligne.volume_db = move_toward(_ligne.volume_db, cible, delta * 20.0)
	_ligne.pitch_scale = _accord_vitesse(lg, son)[1]


## Ambiance qui suit la vitesse RÉELLE de l'installation (retour d'utilisateur du 11/11/2026 : « adapter le bruit
## ambiant des gares TS, TC, TK et 3S en fonction de la vitesse réelle ») : les prises sont enregistrées à pleine
## vitesse ; au cran réduit, au démarrage et au freinage, la machinerie et les pneus des lanceurs tournent moins vite —
## gares : plus grave (jusqu'à 0,6) et plus faible (20·log du régime) ; en ligne : un peu plus grave, un peu plus
## faible (vent, câble). [décalage de volume (dB), hauteur]
func _accord_vitesse(lg: LigneRemontee, son: String) -> Array:
	# (gare d'une télécabine moderne : ses mécanismes tournent à la vitesse du câble, pas à celle de la cabine au contour)
	if son.begins_with("tcdm_gare") or son == "3s_gare_dehors":
		return accord(son, clampf(_regime(lg), 0.0, 1.0))
	return accord(son, clampf(_r_de(lg), 0.0, 1.0))


## Courbe pure [décalage de volume (dB), hauteur] d'une prise au rapport r = vitesse vraie / nominale (lue par les bancs).
## Téléphériques : plus de prise à vitesse fixe (retour du 16/12/2026), la machinerie et la ligne suivent la cabine.
## Panoramic (pano_*, demande du 16/12/2026 : « le son ne suit pas la vitesse ») : la prise de ligne (roulement des
## galets, vent) en 20·log r comme le vent relatif (~v²) ; la machinerie de gare 20·log r jusqu'à −26 dB ; hauteur
## proportionnelle à la vitesse pour les deux (26/12/2026, voir plus bas). Pentes de niveau ESTIMÉES.
static func accord(son: String, r: float) -> Array:
	if son.ends_with("_arrete") or son == "tph_quai" or son in ["funi_quai_bas", "funi_gare_haut"]:
		return [0.0, 1.0]
	# (26/12/2026, « la boucle n'est pas bonne, pas asservie à la vitesse » : les boucles étaient prises dans un
	# démarrage et un passage de cabine ; refaites à vitesse constante — outils/sons_panoramic.py. Mesuré sur la piste :
	# la note du roulement vaut 150 Hz au sortir de la gare et 257 Hz à pleine vitesse, elle suit la vitesse : hauteur = r)
	if son == "pano_ligne":
		return [maxf(20.0 * log(maxf(r, 0.02)) / log(10.0), -26.0), clampf(r, 0.2, 1.1)]
	if son == "pano_gare":
		return [maxf(20.0 * log(maxf(r, 0.05)) / log(10.0), -26.0), clampf(r, 0.2, 1.1)]
	if son == "tph_cabine":
		# (mesuré dans la cabine, Meiringen-Reuti, freinage 7:00 → 7:26 : note 144 → ~100 Hz au pas d'entrée en gare,
		# niveau −22 dB ; hauteur 0,62 → 1 et 20·log r jusqu'à −24 dB rendent ces deux mesures)
		return [maxf(20.0 * log(maxf(r, 0.02)) / log(10.0), -24.0), lerpf(0.62, 1.0, r)]
	if son == "tph_quai_marche" or son == "tph_quai_effort":
		# (mesuré sur le quai, départ 3:03 → 3:19 : note 83 → 188 Hz, proportionnelle à la vitesse ; niveau +15 dB pour
		# un rapport de vitesse 0,44 → 1, soit 40·log r ; plancher −26 dB)
		return [maxf(40.0 * log(maxf(r, 0.02)) / log(10.0), -26.0), clampf(r, 0.2, 1.1)]
	if son.begins_with("tcdm_gare") or son == "3s_gare_dehors":
		# (mesuré sur la prise en accélération : la note suit la vitesse, 340 → 750 Hz ; le niveau change peu. Pente ESTIMÉE)
		return [maxf(10.0 * log(maxf(r, 0.02)) / log(10.0), -17.0), clampf(r, 0.15, 1.1)]
	if son.begins_with("tsft_"):
		# (raies de la prise toutes multiples de 39,8 Hz : hauteur proportionnelle à la vitesse ; niveau ESTIMÉ)
		return [maxf(10.0 * log(maxf(r, 0.02)) / log(10.0), -17.0), clampf(r, 0.15, 1.1)]
	if son.begins_with("funi_"):
		# (mesuré sur la vidéo, du freinage à l'arrêt : 20·log(v), −5 dB à 7 m/s, −9 à 4,5 m/s)
		return [maxf(20.0 * log(maxf(r, 0.02)) / log(10.0), -26.0), lerpf(0.8, 1.0, r)]
	if son.contains("gare") or son.contains("motrice") or son.contains("arrivee"):
		return [20.0 * log(maxf(r, 0.08)) / log(10.0), lerpf(0.6, 1.0, r)]
	return [10.0 * log(maxf(r, 0.1)) / log(10.0), lerpf(0.8, 1.0, r)]


## Temps (s) que met le véhicule en s à parcourir `ecart` mètres de ligne (horizontaux), au profil de vitesse
## de la boucle (lanceur compris) : à la sortie du lanceur, la vitesse du moment est encore faible et la prise du
## premier pylône partait bien trop tard (retour d'utilisateur du 19/11/2026, TCD Brévières : « le son du premier
## pylône compression à la sortie du lanceur arrive super tard, ça le fait pour les autres aussi »).
func _temps_avant(lg: LigneRemontee, s: float, ecart: float) -> float:
	var reg: float = maxf(lg.regime(), 0.05)
	if lg.zone(s)[0] == "ligne":
		var vl: float = lg.vitesse_en(s) * reg
		return ecart / maxf(vl, 0.05)
	var t: float = 0.0
	var fait: float = 0.0
	var pas: float = 1.0
	var d0: float = -(lg.point(s)[0] as Vector3).z
	var q: float = s
	var n: int = 0
	while fait < ecart and n < 400:
		var vq: float = maxf(lg.vitesse_en(fmod(q, lg.longueur_boucle)) * reg, 0.05)
		t += pas / vq
		q += pas
		n += 1
		if n % 4 == 0 or lg.zone(fmod(q, lg.longueur_boucle))[0] == "ligne":
			var d1: float = -(lg.point(fmod(q, lg.longueur_boucle))[0] as Vector3).z
			fait = absf(d1 - d0)
			if lg.zone(fmod(q, lg.longueur_boucle))[0] == "ligne":
				return t + maxf(ecart - fait, 0.0) / maxf(lg.vitesse * reg, 0.05)
		if t > 30.0:
			return t
	return t


## Prises des pylônes, déclenchées pour que leur choc tombe au droit du pylône.
func _pylones_reels(lg: LigneRemontee, s: float, v: float, pref: String, en_ligne: bool) -> void:
	_approche = 0.0
	if not en_ligne or v < 0.5:
		return
	_galets_du_nez(lg, s, pref)
	var p: Vector3 = lg.point(s)[0]
	var d: float = -p.z
	var monte: bool = lg._cote(p) == signf(lg._x_brin(true))
	for k in range(lg.pylones.size()):
		var dp: float = float(lg.pylones[k]["d"])
		var ecart: float = (dp - d) if monte else (d - dp)
		if ecart <= 0.0:
			continue
		if ecart / maxf(lg.vitesse * lg.regime(), 0.05) > 8.0:
			continue            # (la plus longue avance d'une prise : 6,15 s ; plus loin, rien à décider à cette image)
		var te: float = _temps_avant(lg, s, ecart)
		_approche = maxf(_approche, clampf(1.0 - te / 2.0, 0.0, 1.0))
		if te > 8.0:
			continue
		var pr: Array = _prise_pylone(lg, k, monte, pref)
		if String(pr[0]) == "":
			continue
		var cle: String = "%s_%d" % [lg.name, int(dp)]
		# un choc réel par galet du balancier, au pas des galets et à la vitesse du câble (retour d'utilisateur du
		# 11/11/2026 : « compter le nombre de galets passés et adapter le son en fonction des galets et de la vitesse ») ;
		# le premier galet est à la moitié du balancier avant l'axe du pylône
		var liste: Array = []          # (prises entières, retour d'utilisateur du 14/11/2026)
		if not liste.is_empty():
			var pas: float = PAS_GALET if not lg.teleski() else 0.36
			var avance: float = (float(liste.size() - 1) * 0.5 * pas) / v + 0.05
			if te < avance and (not _pyl3s.has(cle) or _t - float(_pyl3s[cle]) > 20.0):
				_pyl3s[cle] = _t
				var t0: float = _t + maxf(te - avance + 0.05, 0.0)
				for j in range(liste.size()):
					_file.append([t0 + float(j) * pas / v, liste[j], false, Vector3.ZERO, randf_range(-2.5, 0.5), randf_range(0.95, 1.05)])
			continue
		var hp: float = clampf(lg.regime(), 0.5, 1.0)        # (prise de pleine vitesse rejouée à la vitesse du câble)
		if te < float(pr[1]) / hp:
			if not _pyl3s.has(cle) or _t - float(_pyl3s[cle]) > 20.0:
				_pyl3s[cle] = _t
				_coup(lg, pr[0], hp)


## Galets de la sortie de gare (la batterie du nez, qui tient le câble avant le premier pylône) : ils ne sont pas dans la
## liste des pylônes et ne s'entendaient sur aucune remontée (retour d'utilisateur du 01/01/2027). Même prise que les
## pylônes de la ligne, compression ou support selon le sens où elle dévie le câble.
func _galets_du_nez(lg: LigneRemontee, s: float, pref: String) -> void:
	if lg.teleski() or lg.vaetvient() or lg.tricable() or lg.navette() or lg.pulsee():
		return
	var p: Vector3 = lg.point(s)[0]
	var monte: bool = lg._cote(p) == signf(lg._x_brin(true))
	var lo: float = lg.longueur_h()
	for aval in [true, false]:
		var h: float = float(lg._h_nez[0 if aval else 1])
		if h <= 0.0:
			continue
		var dn: float = h if aval else lo - h
		var ecart: float = (dn + p.z) if monte else (-p.z - dn)
		if ecart <= 0.0 or ecart > 60.0:
			continue
		var q: float = lg._pente_chainette(2.0 * h + 0.25, true) if aval else -lg._pente_chainette(lo - 2.0 * h - 0.25, true)
		var pr: Array = _prise_nez(pref, q > 0.0)
		var cle: String = "%s_nez%d%d" % [lg.name, int(aval), int(monte)]
		var hp: float = clampf(lg.regime(), 0.5, 1.0)
		if _temps_avant(lg, s, ecart) < float(pr[1]) / hp and (not _pyl3s.has(cle) or _t - float(_pyl3s[cle]) > 20.0):
			_pyl3s[cle] = _t
			_coup(lg, pr[0], hp)


static func _prise_nez(pref: String, compression: bool) -> Array:
	match pref:
		"tsd":
			return ["tsd_pyl_c", 0.9] if compression else ["tsd_pyl_s", 0.8]
		"tsf":
			return ["tsf_pyl_c", T_PYL_C_TSF] if compression else ["tsf_pyl_s", 1.65]
	return ["tcd_pyl_c1", 0.6] if compression else ["tcd_pyl_s", 0.4]


## Chocs de galets réels d'un pylône, dans l'ordre de passage : un par galet de chaque balancier du brin (porteur,
## compression ; un porteur-compresseur alterne les deux), pris dans la vidéo de l'appareil du même type (un choc net
## relevé dans le train de chocs d'un passage, spectrogramme du 11/11/2026). Vide : pas de chocs réels pour ce type.
func _galets_pylone(lg: LigneRemontee, k: int, montee: bool, pref: String) -> Array:
	var s_nom: String = pref + "_galet_s"
	var c_nom: String = pref + "_galet_c"
	if pref == "tke":
		s_nom = "tke_galet_c"
	elif pref == "boisses":
		c_nom = "tcd_galet_c"
	if not (_sons.has(s_nom) and _sons.has(c_nom)):
		return []
	var r: Array = []
	for g in lg.pylones[k].get("montee" if montee else "descente", []):
		var n: int = int(g[0]) if g[0] != null else 4
		var nat: String = String(g[1])
		for j in range(n if nat != "SC" else maxi(n / 2, 1)):
			r.append(c_nom if nat == "C" else (s_nom if nat == "S" else (s_nom if j % 2 == 0 else c_nom)))
	return r


var _approche: float = 0.0
var _tk_prec: LigneRemontee = null
var _tsf_prec: LigneRemontee = null
var _tsd_prec: LigneRemontee = null
const T_PYL_C_TSF: float = 2.8         # début du train de chocs (spectrogramme, 11/11/2026 ; 3,7 en tombait au milieu)


func _coup(_lg: LigneRemontee, nom: String, hauteur: float = 1.0) -> void:
	_coup_a(_lg, nom, 0.0, hauteur)


## Annonce de bord au départ, propre à un appareil : nom de ligne (en minuscules, contenu) → prise (DOSSIER, .ogg). Le
## tricâble de Grindelwald au glacier de l'Eiger : annonce de bienvenue réelle, en anglais puis en français (48 s), tirée
## d'une vidéo avec l'accord de son auteur (chaîne « AKSense - Zurich » ; outils/sons_jungfrau_reels.py). Jouée une fois,
## à la sortie de la gare aval (l'annonce donne le temps de montée), dans la cabine du joueur seulement.
const ANNONCES_DEPART: Dictionary = {"eiger express": "3s_annonce_eiger"}
const VOLUME_ANNONCE: float = -9.0        # dB : niveau modéré, sous l'ambiance de la gare (ESTIMÉ)
var _annonce: AudioStreamPlayer = null


## Prise d'annonce de la ligne ("" : aucune) — pur, lu par les bancs.
static func annonce_de(nom_ligne: String) -> String:
	var n: String = nom_ligne.to_lower()
	for cle in ANNONCES_DEPART:
		if n.contains(cle):
			return ANNONCES_DEPART[cle]
	return ""


func _annonce_depart(lg: LigneRemontee) -> void:
	var nom: String = annonce_de(lg.nom_ligne)
	if nom == "" or not ResourceLoader.exists(DOSSIER + nom + ".ogg"):
		return
	if _annonce == null:
		_annonce = _joueur()
	if _annonce.playing:
		return
	_annonce.stream = load(DOSSIER + nom + ".ogg")
	_annonce.volume_db = VOLUME_ANNONCE
	_annonce.play()


## Prise jouée à partir de `depuis` s (fin calée sur un instant prévu).
func _coup_a(_lg: LigneRemontee, nom: String, depuis: float, hauteur: float = 1.0) -> void:
	# deux joueurs : la prise la plus ancienne cède la place
	var p: AudioStreamPlayer = _coup3s
	if _coup3s.playing and not _coup3s_b.playing:
		p = _coup3s_b
	elif _coup3s.playing and _coup3s_b.playing:
		p = _coup3s if _coup3s.get_playback_position() > _coup3s_b.get_playback_position() else _coup3s_b
	p.stream = _sons[nom]
	p.volume_db = 0.0
	p.pitch_scale = hauteur
	p.play(clampf(depuis, 0.0, maxf(p.stream.get_length() - 0.1, 0.0)))


## Indice dans lg.pylones du pylône à l'abscisse d (m), −1 sinon.
func _indice_pylone(lg: LigneRemontee, d: float) -> int:
	for k in range(lg.pylones.size()):
		if absf(float(lg.pylones[k]["d"]) - d) < 1.0:
			return k
	return -1


## Grand pylône à cadres (PyloneCadres) de la ligne en dp, null si c'en est un autre.
func _pylone_cadres(lg: LigneRemontee, dp: float) -> PyloneRemontee:
	if not lg.funitel():
		return null
	for q in lg._pyl:
		if absf(float(q[1]) - dp) < 0.5 and q[0] is PyloneRemontee and not (q[0] as PyloneRemontee).roues_fixes.is_empty():
			return q[0]
	return null


## Long train courbe : un choc par galet, là où il est (la prise entière d'un pylône ordinaire, une poignée de galets,
## serait finie au tiers des vingt-trois mètres). Mêmes chocs réels que les autres pylônes. Rend vrai une fois la salve
## lancée, quand le véhicule arrive au premier galet ; `ecart` : m à l'horizontale jusqu'à l'axe du pylône.
func _salve_cadres(lg: LigneRemontee, py: PyloneRemontee, dp: float, montee: bool, va_haut: bool, ecart: float, v: float,
		en3d: bool, pref: String) -> bool:
	var chocs: Array = PyloneRemontee.Cadres.chocs(py, montee)
	if chocs.is_empty() or v < 0.2:
		return false
	var c: float = cos(py.pente)
	var premier: float = ecart / c + (float(chocs[0][0]) if va_haut else -float(chocs[-1][0]))
	if premier > v * 0.15 or premier < -2.0:
		return false
	for q in chocs:
		var s: float = float(q[0]) if va_haut else -float(q[0])
		var nom: String = pref + ("_galet_c" if String(q[1]) == "C" else "_galet_s")
		if not _sons.has(nom):
			nom = "galet_compression" if String(q[1]) == "C" else "galet_support"
		var dq: float = dp + float(q[0]) * c
		var pos: Vector3 = lg.global_transform * Vector3(lg._x_brin(montee), lg.y_cable(dq, montee), -dq) if en3d else Vector3.ZERO
		_file.append([_t + maxf(ecart / c + s, 0.0) / v, nom, en3d, pos, -14.0 - (10.0 if en3d else 0.0) + randf_range(-2.0, 1.0), randf_range(0.95, 1.05)])
	return true


## Salve de chocs au passage d'un balancier : un par galet, au pas des galets.
func _salve(lg: LigneRemontee, py: Node, montee: bool, v: float, en3d: bool, pos: Vector3) -> void:
	if v < 0.2:
		return
	# prise entière du passage de pylône de l'appareil, telle que donnée, jouée à partir de son choc (le véhicule est
	# au droit du pylône) — retour d'utilisateur du 14/11/2026
	var pref_p: String = _prises(lg)
	if pref_p != "" and pref_p != "3s" and pref_p != "funi" and pref_p != "tph" and py is Node3D:
		var k0: int = _indice_pylone(lg, -(py as Node3D).position.z)
		if k0 >= 0:
			var pr: Array = _prise_pylone(lg, k0, montee, pref_p)
			if String(pr[0]) != "" and _sons.has(pr[0]):
				var hp: float = clampf(lg.regime(), 0.5, 1.0)
				_file.append([_t, pr[0], en3d, pos, -4.0 if en3d else 0.0, hp, maxf(float(pr[1]) - 0.05, 0.0)])
				return
	var compo: Array = []
	if py is PyloneRemontee:
		compo = (py as PyloneRemontee).compo_montee if montee else (py as PyloneRemontee).compo_descente
	var liste: Array = []          # types de chocs, dans l'ordre
	for g in compo:
		var n: int = int(g[0]) if g[0] != null else 2
		var nat: String = String(g[1])
		for k in range(n if nat != "SC" else n / 2):
			liste.append("galet_compression" if nat == "C" else ("galet_support" if nat == "S" else ("galet_support" if k % 2 == 0 else "galet_compression")))
	# (chocs réels de l'appareil du même type quand il y en a, au lieu des chocs de synthèse)
	var pref_s: String = _prises(lg)
	var reel_s: String = (pref_s + "_galet_s") if pref_s != "tke" else "tke_galet_c"
	var reel_c: String = (pref_s + "_galet_c") if pref_s != "boisses" else "tcd_galet_c"
	if _sons.has(reel_s) and _sons.has(reel_c):
		liste = liste.map(func(n0: String) -> String: return reel_c if n0 == "galet_compression" else reel_s)
	if liste.is_empty():
		liste = ["galet_support", "galet_support", "galet_support", "galet_support"]
	var pas: float = PAS_GALET if not lg.teleski() else 0.36
	var dt: float = pas / v
	var cabine: bool = lg.famille.begins_with("cabine")
	var vol: float = (-14.0 if cabine else -6.0) - (10.0 if en3d else 0.0)
	var haut: float = 0.8 if cabine else 1.0
	for k in range(liste.size()):
		_file.append([_t + k * dt, liste[k], en3d, pos, vol + randf_range(-2.0, 1.0), haut * randf_range(0.93, 1.07)])


# --- pylône le plus proche (à pied ou à ski) ------------------------------------------

func _choisir_pylone(sk: Vector3) -> void:
	_proche = []
	if not domaine.a_bord.is_empty():
		return
	var meilleur: float = 70.0
	for e in domaine.lignes:
		var lg: LigneRemontee = e[0]
		if not lg.roule or lg.tricable() or lg.vaetvient():
			continue
		for q in lg._pyl:
			var py: Node3D = q[0]
			var d: float = py.global_position.distance_to(sk)
			if d < meilleur:
				meilleur = d
				_proche = [lg, py, float(q[1]), {}, {}]


func _pylone_proche() -> void:
	if _proche.is_empty() or not is_instance_valid(_proche[0]) or not is_instance_valid(_proche[1]) \
			or not (_proche[0] as LigneRemontee).roule:
		_proche = []
		return
	var lg: LigneRemontee = _proche[0]
	var py: Node3D = _proche[1]
	var dp: float = _proche[2]
	var prec: Dictionary = _proche[3]
	# un véhicule ne s'approche pas du pylône (en plan) de plus que le câble parcouru : tant que son écart au
	# pylône, au dernier calcul, dépasse 6 m plus ce chemin, il n'est pas recalculé (lg.point par véhicule et
	# par image : sr.pylone_proche, 0,12 ms par image en approche de gare)
	var vu: Dictionary = _proche[4]
	var cad: PyloneRemontee = _pylone_cadres(lg, dp)
	var marge: float = 6.0 if cad == null else 30.0
	for i in range(lg.nombre_vehicules()):
		var s: float = lg._vehicules[i][1]
		var e: Vector2 = vu.get(i, Vector2(INF, 0.0))
		if e.x != INF and absf(e.y - dp) - marge > absf(s - e.x):
			continue
		var p: Vector3 = lg.point(s)[0]
		var d: float = -p.z
		vu[i] = Vector2(s, d)
		if cad != null:
			if absf(d - dp) > marge:
				prec.erase(i)
			elif not prec.has(i):
				var brin_m: bool = lg._cote(p) == signf(lg._x_brin(true))
				var haut_c: bool = LigneRemontee.FunitelMarche.monte(lg, i) if lg.navette() else brin_m
				if _salve_cadres(lg, cad, dp, brin_m, haut_c, (dp - d) if haut_c else (d - dp), lg.vitesse_en(s) * lg.regime(), true, _prises(lg)):
					prec[i] = d
			continue
		if absf(d - dp) > 6.0:
			prec.erase(i)
			continue
		if prec.has(i) and (float(prec[i]) - dp) * (d - dp) <= 0.0 and d != float(prec[i]):
			var montee: bool = lg._cote(p) == signf(lg._x_brin(true))
			var tete: Vector3 = lg.global_transform * Vector3(p.x, p.y, -dp)
			_salve(lg, py, montee, lg.vitesse_en(s) * lg.regime(), true, tete)
		prec[i] = d


# --- arrêts d'urgence -------------------------------------------------------------------

func _arrets() -> void:
	var ab: Array = domaine.a_bord
	var ici: LigneRemontee = null
	if not ab.is_empty() and is_instance_valid(ab[0]):
		ici = ab[0]
	for e in _gares:
		if e[1] == null or not is_instance_valid(e[1]):
			continue
		var lg: LigneRemontee = e[1]
		if lg != ici:
			_surveiller(lg, false, (e[0] as Node3D).global_position)
	if ici != null:
		_surveiller(ici, true, Vector3.ZERO)


func _purger_etats() -> void:
	for k in _etats.keys():
		if not is_instance_valid(k):
			_etats.erase(k)


func _surveiller(lg: LigneRemontee, a_bord: bool, pos: Vector3) -> void:
	var avant: String = _etats.get(lg, lg.etat)
	_etats[lg] = lg.etat
	if _prises(lg) == "tsd" and a_bord:
		if (lg.etat == "arret_normal" or lg.etat == "urgence") and avant == "marche":
			_coup(lg, "tsd_arret")
		elif lg.etat == "marche" and avant != "marche":
			_redemarrage_tsd(lg)
	if _prises(lg) == "tsf":
		var nom: String = ""
		if lg.etat == "arret_normal" and avant == "marche":
			nom = "tsf_arret"
		elif lg.etat == "marche" and (avant == "arret" or avant == "arret_normal"):
			nom = "tsf_redemarrage"
		if nom != "":
			if a_bord:
				_coup(lg, nom)
			else:
				_file.append([_t, nom, true, pos, 0.0, 1.0])
	if lg.etat == "urgence" and avant != "urgence":
		if a_bord:
			_arret.volume_db = -4.0
			_arret.play()
		else:
			_file.append([_t, "arret_urgence", true, pos, -2.0, 1.0])


## Prise du redémarrage d'un télésiège débrayable (65 s) : la croisière y arrive à T_CROISIERE_PRISE. La ligne y arrive
## d'habitude plus tôt (LigneRemontee.a_demarrage) : on saute ce qu'il faut du milieu de la prise, d'un creux à l'autre
## (niveau mesuré : −45 dB de 3 à 15 s, −43 dB vers 30 s et 40 s), pour que les deux arrivent ensemble.
const T_CROISIERE_PRISE: float = 54.0
var _saut_tsd: Array = []                # [joueur, position où sauter (s), saut (s)]


## [position où sauter (s), durée du saut (s)] pour une montée en vitesse de `duree` secondes — pur, lu par les bancs.
static func saut_redemarrage(duree: float) -> Array:
	var saut: float = clampf(T_CROISIERE_PRISE - duree, 0.0, T_CROISIERE_PRISE - 3.0)
	return [maxf(30.0 - saut, 3.0), saut]


func _redemarrage_tsd(lg: LigneRemontee) -> void:
	_coup(lg, "tsd_redemarrage")
	var dv: float = maxf(lg.vitesse * lg._cible_regime() - lg.vitesse_reelle, 0.0)
	_saut_tsd = saut_redemarrage(dv / maxf(lg.a_demarrage(), 0.01))
	_saut_tsd.push_front(_coup3s if _coup3s.stream == _sons["tsd_redemarrage"] else _coup3s_b)


## Le saut dans la prise, une fois (rien si un autre son a pris sa place).
func _sauter_redemarrage() -> void:
	if _saut_tsd.is_empty():
		return
	var j: AudioStreamPlayer = _saut_tsd[0]
	if not j.playing or j.stream != _sons["tsd_redemarrage"]:
		_saut_tsd = []
	elif j.get_playback_position() >= float(_saut_tsd[1]):
		if float(_saut_tsd[2]) > 0.5:
			j.seek(j.get_playback_position() + float(_saut_tsd[2]))
		_saut_tsd = []


# --- file des chocs ----------------------------------------------------------------------

func _jouer_file() -> void:
	var reste: Array = []
	for c in _file:
		if float(c[0]) > _t:
			reste.append(c)
			continue
		if bool(c[2]):
			var p3: AudioStreamPlayer3D = _coups3d.pop_front()
			_coups3d.append(p3)
			p3.stream = _sons[c[1]]
			p3.global_position = c[3]
			p3.volume_db = c[4]
			p3.pitch_scale = c[5]
			p3.play(float(c[6]) if c.size() > 6 else 0.0)
		else:
			var p: AudioStreamPlayer = _coups.pop_front()
			_coups.append(p)
			p.stream = _sons[c[1]]
			p.volume_db = c[4]
			p.pitch_scale = c[5]
			p.play(float(c[6]) if c.size() > 6 else 0.0)
	_file = reste
