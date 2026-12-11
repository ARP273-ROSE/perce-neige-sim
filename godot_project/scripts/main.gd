extends Node3D
## Orchestrateur principal — construit la scène 3D, gère les inputs,
## fait tourner la physique à 60 Hz fixe.

const PHYSICS_HZ: float = 60.0
const PHYSICS_DT: float = 1.0 / PHYSICS_HZ

# Annonce de sortie ("Sortie des passagers", amont/aval) jouée automatiquement
# à l'ouverture des portes en gare. Coupée par défaut : elle tombait toujours
# juste après le demi-tour auto et était perçue comme une annonce de panne.
# Disponible à la demande via le bouton ANNONCES.
const AUTO_EXIT_ANNOUNCE: bool = false

var physics: TrainPhysics = null
var tunnel: TunnelBuilder = null
var track: TrackBuilder = null
var stations: StationsBuilder = null
var station_halls: StationHalls = null
var relief: ReliefBuilder = null
var machine_room: MachineRoomBuilder = null
var sortie_secours: SortieSecours = null
var tunnel_piste: TunnelPiste = null
var lights: TunnelLights = null
var cabin: Cabin = null
var cabin_ghost: Cabin = null
var hud: HUD = null
var audio: TrainAudio = null
var announcements: Announcements = null
var fault_manager: FaultManager = null
var auto_operator: AutoOperator = null
var exploitation_log: ExploitationLog = null
var state_receiver: StateReceiver = null
var challenge: Challenge = null
var challenge_panel: ChallengePanel = null
var fault_picker: FaultPicker = null

# Mode de jeu — comme la version PC : normal | challenge (Défi) | panne.
var run_mode: String = "normal"
var _scenario_rame2: bool = false

# Mode CLIENT : démarré avec --client en arg projet, le sim Python pilote
# l'état via UDP. La physique locale + l'auto-op + les annonces auto sont
# désactivés. Le HUD est masqué (Python a son propre HUD).
var client_mode: bool = false

# Préréglage de rendu (--quality=low|medium|high en arg projet) :
#   high   (défaut) : SDFGI + fog volumétrique — machines Vulkan solides
#   medium          : SDFGI off (le poste GPU le plus cher, peu utile dans un
#                     tunnel éclairé aux omnis sans ombres)
#   low             : SDFGI + fog volumétrique — iGPU / fallback
var quality: String = "high"

# État précédent pour détection de transition (annonces)
var _prev_doors_open: bool = true
var _prev_trip_started: bool = false
var _prev_direction: int = 1
var _prev_announce_remaining: float = 0.0
var _welcome_played: bool = false
var _exit_announced_for_stop: bool = false
var _prev_fault_id: String = ""
var _prev_finished: bool = false

var _physics_accum: float = 0.0
var _paused: bool = false
var _light_cull_accum: float = 999.0   # force un 1er culling dès la frame 1
# Éclairage du tunnel (touche J, bouton TUNNEL, ou le sim PC) — demande du
# 03/10/2026 : « rajoute l'option de couper tous les éclairages du tunnel ».
var tunnel_lights_on: bool = true
var _client_s: float = NAN        # position rendue lissée en mode client
# Réglages graphiques selon la machine + ajustement en direct (PerfManager)
var perf_manager: PerfManager = null
var quality_mode: String = "auto"   # auto (détection + direct) | high | medium | low
var _ext_light: DirectionalLight3D = null   # vue extérieure seulement
var _compat: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
var _env: Environment = null
# Skieur jouable (07/10/2026) : construit au premier passage en vue skieur
var skieur: SkieurJoueur = null
var collisions: CollisionsJeu = null
var commandes_skieur: CommandesSkieur = null
var vues_remontee: VuesRemontee = null       # vues de la remontée où l'on est (touche T)
var mode_skieur: bool = false
## vue 3D embarquée dans le PC : sons du quai et du dehors (le PC joue ceux
## de la rame), dernier état du skieur envoyé au PC
var sons_skieur: SonsSkieur = null
## pistes balisées, fantôme des descentes d'un utilisateur (à ski)
var domaine: DomaineSkiable = null
var remontees: RemonteesDomaine = null    # remontées mécaniques posées sur le domaine
var _skiertest: int = 0                    # --skiertest : 1 = attendre le relief, 2 = fait
## la boucle toute seule (bouton AUTO du skieur, touche X)
var skieur_auto: SkieurAuto = null
var _skieur_en_attente: bool = false   # collisions en préparation : on entre dès qu'elles sont prêtes
var _t_skieur_attente: int = 0         # début de l'attente (ms)
var _t_skieur_prep_msg: float = 0.0    # dernier message d'avancement
var _chargement: ChargementJeu = null   # écran de chargement plein écran (lancement, première entrée à ski)


## Écran de chargement : pas sans écran (bancs) ni avec --sans-chargement (captures de contrôle).
func _avec_chargement() -> bool:
	return DisplayServer.get_name() != "headless" and not "--sans-chargement" in OS.get_cmdline_user_args()


## Message d'attente du skieur : HUD 3D (persistant) et PC (relais).
func _skieur_prep(texte: String, ms: int = -1) -> void:
	if texte != "":
		_flash(texte)
	if client_mode and state_receiver != null:
		state_receiver.envoyer({"skieur_prep": texte, "ms": ms})
var _paliers_en_gare: bool = true
var _seuils_fermes: int = -1            # seuils des portes en collision (portes fermées) ; -1 inconnu
var _skieur_etat_envoye: Array = []
# Télémesure du pupitre de la remontée vers le PC (_cuites/chantier_pupitres/SPEC.md) : ~5 paquets/s, catalogue des
# pannes à l'arrivée sur une ligne puis toutes les 5 s, {"remontee": null} quand on s'en éloigne
var _t_remontee: float = 0.0
# + un paquet léger ~30 fois par seconde (vitesse, puissance, véhicules du va-et-vient) : aiguilles fluides au PC
var _t_remontee_v: float = 0.0
var _t_catalogue: float = 0.0
var _remontee_envoyee: String = ""
var _skieur_place: bool = false        # déjà posé une fois (on le retrouve où on l'a laissé)
var _skieur_au_poste: bool = false     # assis au poste : la vue cabine est la sienne
var _skieur_voiture: Node3D = null     # voiture où il était en quittant la vue skieur
var _skieur_local: Vector3 = Vector3.ZERO
var _depart_haut: bool = false         # scénario parti d'en haut (sens descente)
const AMBIENT_ON: float = 0.40
const AMBIENT_OFF: float = 0.0        # noir total : seuls phares, cabine et gares éclairent
## Halls de gare en rendu Compatibility (PWA), voir _process
const AMBIENT_GARE_WEB: float = 0.40
const SOL_CIEL: Color = Color(0.55, 0.58, 0.62)    # sol du ciel physique (_build_environment)
const SOL_ROCHE: Color = Color(0.17, 0.17, 0.18)
## Skieur dehors : sous l'horizon du ciel, une brume claire (le bord du
## relief lointain n'y laisse plus une bande noire) ; soleil des gares
## (GareAmont.SOLEIL, comme l'ombrage du relief) ; ambiante forte (la neige
## renvoie la lumière).
const SOL_HIVER: Color = Color(0.78, 0.83, 0.90)
const AMBIENT_DEHORS: float = 1.0
## PWA : ambiante en couleur seule (70 % de celle du PC, la part hors ciel) ; skieur dehors, + la part du ciel du PC
## (30 %, moitié ciel bleu, moitié sol de neige SOL_HIVER)
const AMBIANCE_WEB: Color = Color(0.315, 0.35, 0.42, 1.0)
const AMBIANCE_WEB_NEIGE: Color = Color(0.17, 0.19, 0.22, 0.0)
var _sol_ext: int = 0                  # 0 ciel, 1 roche (vue extérieure), 2 hiver (skieur dehors)
var _soleil_skieur: bool = false
var _soleil_relief: DirectionalLight3D = null
var ombres_relief_permises: bool = true
const FOG_LIGHT_ON: float = 1.0
const FOG_LIGHT_OFF: float = 0.0      # le brouillard ne doit pas « éclairer » le fond
## Heure de jeu → jour, aube, crépuscule, nuit (19/11/2026, HeureJeu, AstroCiel, CycleJour) : soleil et Lune à leur
## vraie place, couleurs du ciel, du décor, du brouillard et de l'ambiante, ciel étoilé ; de nuit, éclairages des
## gares, frontales, dameuses (_maj_jour, _maj_nuit).
var etat_jour: Dictionary = {}
var _t_jour: float = 0.0
var _voute: VouteCeleste = null
var _ciel_sig: Array = []
var _decor_sol: Color = Color(1, 1, 1)
var _lumiere_dehors: float = 1.2      # énergie de la lumière du skieur dehors (Soleil ou Lune)
var eclairages_nuit: EclairagesNuit = null
var dameuses: Dameuses = null
var _frontale: Frontale = null
var _t_piste_nuit: float = 0.0
var _atlas_ombres: int = 0
var pn_jour: Vector3 = Vector3.ONE    # dernière teinte du décor publiée (bancs)
var villages: LumieresVillages = null
## Décors détaillés du PC (bâtiments 3D, routes, barrage : DecorPC), construits une fois le relief prêt.
var decor: DecorPC = null
var horizon: HorizonLointain = null
var _t_decor: float = 6.0
var _prechauffe: Node3D = null
var _prechauffe_n: int = 0
const FOG_COULEUR: Color = Color(0.55, 0.58, 0.65)
## Lumière ambiante la nuit dans une gare ou un véhicule de remontée : chaude, plus basse que celle du jour.
const AMBIENT_ABRI_NUIT: float = 0.32
const AMBIANCE_ABRI: Color = Color(0.78, 0.62, 0.44)
const AMBIANCE_ABRI_WEB: Color = Color(0.58, 0.44, 0.30)   # (plus chaude, moins grise : 21/11/2026)
const AMBIANCE_PC: Color = Color(0.45, 0.50, 0.60)
const AMBIENT_FUNI_SOUS: float = 0.9
const AMBIANCE_NEONS: Color = Color(0.62, 0.64, 0.66)
## 0 dehors, 1 abri à l'air libre (gare, véhicule de remontée), 2 souterrain ou rame du Perce-Neige (éclairage propre).
var lieu_lumiere: int = 2
const PROC_HAUT_JOUR: Color = Color(0.22, 0.42, 0.78)
const PROC_HORIZON_JOUR: Color = Color(0.70, 0.78, 0.88)
const STUDIO_ROTATION: Vector3 = Vector3(-0.6981317, 2.7925268, 0.0)     # (−40°, 160°)

# Contrôles
var speed_cmd_rate: float = 0.4    # variation par seconde du setpoint


func _ready() -> void:
	LigneRemontee.fermeture = false      # (une scène relancée dans le même processus)
	# tous les textes en 3D en police VECTORIELLE (PolicesJeu, MSDF) : ceux
	# déjà là et tous ceux créés ensuite (09/10/2026)
	get_tree().node_added.connect(func(nd: Node) -> void:
		if nd is Label3D:
			PolicesJeu.equiper(nd as Label3D))
	for l in get_tree().root.find_children("*", "Label3D", true, false):
		PolicesJeu.equiper(l as Label3D)
	# Détection du mode CLIENT (Godot piloté par le sim Python via UDP)
	for arg in OS.get_cmdline_user_args():
		if arg == "--client":
			client_mode = true
		elif arg.begins_with("--quality="):
			var q: String = arg.substr(10)
			if q in ["low", "medium", "high"]:
				quality = q
				quality_mode = q
			elif q == "auto":
				quality_mode = "auto"
			else:
				push_warning("[PerceNeige3D] --quality=%s inconnu — auto conservé" % q)
	if OS.has_feature("web"):
		# Export Web (iPad PWA) : la plateforme impose le rendu
		# Compatibility → SDFGI/fog volumétrique/SSR n'existent pas,
		# on force le préréglage low pour rester cohérent.
		quality = "low"
		# iPad Pro ProMotion : capper à 60 fps donnait une cadence
		# 1-vsync/2-vsync irrégulière (rails toujours saccadés, retour
		# d'essai 2026-07-12) → rendu au taux natif de l'écran (120 Hz),
		# et la facture GPU est payée par un rendu 3D à 70 % upscalé
		# bilinéaire (l'UI reste à la résolution native).
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().scaling_3d_scale = 0.6
	if client_mode:
		print("[PerceNeige3D] CLIENT MODE — physique pilotée par le sim Python")
	if quality != "high":
		print("[PerceNeige3D] Préréglage rendu : %s" % quality)

	print("[PerceNeige3D] Build starting…")
	MeshMerge.garder_chargement = not OS.has_feature("web") and not client_mode
	# (préparé en tâche de fond pendant le chargement, prêt à l'entrée en skieur ; pas sans fil : PWA, bancs sans écran)
	if LigneRemontee._fil_possible() and not client_mode:
		SkieurJoueur.precalculer_apparence()
		FantomeSki.precalculer()
		SonsRemontees.precharger()
	_build_environment()
	# Réglages selon la machine (cran de départ) puis ajustement en direct.
	# L'environnement est construit avec tous les effets (qualité haute) en
	# mode auto : le PerfManager retire ce que la machine ne tient pas.
	perf_manager = PerfManager.new()
	perf_manager.name = "PerfManager"
	add_child(perf_manager)
	perf_manager.setup(self, _env, quality_mode)
	_build_physics()
	_build_tunnel()
	_build_track()
	_build_stations()
	_build_station_halls()
	_build_relief()
	# écran de chargement plein écran jusqu'à ce que le relief soit posé (08/12/2026)
	if _avec_chargement():
		_chargement = ChargementJeu.ouvrir(self, "depart")
	_build_machine_room()
	if station_halls != null and machine_room != null:
		station_halls.build_amont(machine_room)
		_portees_gares_funi()
	# le relief s'écarte des gares (bâtiments, place, terrasse, quais)
	if relief != null and station_halls != null:
		for g in [station_halls.gare_aval, station_halls.gare_amont]:
			if g != null:
				relief.amenagements.append(g.amenagement_relief())
	if relief != null:
		relief.amenagements_poses = true
	if _compat:
		_remplissage_gares_web()
	_build_lights()
	_build_cabin()

	if client_mode:
		# Démarre directement la trip pour que la cabine se positionne
		# selon l'état reçu (sinon physics.s = START_S = 20m bloqué)
		physics.trip_started = true
		physics.doors_open = false
		_build_state_receiver()
		# météo et bandeau heure / météo aussi sur le PC (la 3D y est en mode client, sans HUD : en plein écran, ni
		# heure réelle ni heure de jeu ni conditions — retour d'essai PC du 01/12/2026)
		_build_meteo()
		# PAS de TrainAudio en mode client : le sim Python joue déjà les
		# versions réelles de TOUT (boucles d'ambiance crossfadées,
		# croisement, buzzers, portes, annonces) — les deux ensemble
		# donnaient un doublon phasé de chaque son pendant le trajet.
	else:
		_build_hud()
		_build_audio()
		_build_announcements()
		# Écran tactile (iPad) ou navigateur (PWA, même sur PC à la souris :
		# retour du 06/10/2026, « dans le navigateur du PC » il n'y avait
		# aucun bouton) : boutons à l'écran qui émettent les mêmes actions
		# que le clavier.
		# (--tactile : rendus de contrôle de la disposition iPad)
		if DisplayServer.is_touchscreen_available() or OS.has_feature("web") \
				or OS.get_cmdline_user_args().has("--tactile"):
			var touch: TouchControls = TouchControls.new()
			touch.name = "TouchControls"
			touch.setup(self)   # accès direct AUTO/PANNE + reflet d'état
			add_child(touch)
		# Web : le déverrouillage audio (reprise des AudioContext dans le
		# geste utilisateur + audioSession 'playback' anti-mode-silencieux
		# iPad) est géré par le hook JS injecté via html/head_include du
		# preset d'export — plus de voile ni de bip de test (retirés à la
		# demande d'un utilisateur, essai iPad 2026-07-12).
		if "--autotest" in OS.get_cmdline_user_args():
			auto_operator.enabled = true
			auto_operator._enter_initial_state()
			print("[Autotest] auto-exploitation forcée ON")
		elif "--drivetest" in OS.get_cmdline_user_args():
			_drivetest()
		elif "--skiertest" in OS.get_cmdline_user_args():
			# banc de fluidité de la PWA : vue skieur, puis au pied d'une remontée
			_apply_scenario(false, false, "normal")
			_skiertest = 1
		elif _cmdline_mode() != "":
			# --mode=normal|challenge|panne : démarrage direct dans un mode
			# donné, sans passer par le sélecteur (bancs headless).
			_apply_scenario(false, false, _cmdline_mode())
		else:
			# Sélecteur de scénario (gare de départ + rame + mode de jeu)
			var scen: ScenarioPanel = ScenarioPanel.new()
			scen.name = "ScenarioPanel"
			add_child(scen)
			scen.chosen.connect(_apply_scenario)
	_diag_masquer()
	print("[PerceNeige3D] Ready.")


## Allume ou coupe tout l'éclairage du tunnel (néons et leurs tubes). Pour
## une vraie nuit, la lumière ambiante et la teinte du brouillard baissent
## aussi : il ne reste que les phares, l'éclairage des gares, de la salle
## des machines et de la cabine.
func set_tunnel_lights(on: bool) -> void:
	tunnel_lights_on = on
	if lights != null:
		lights.set_enabled(on)
	if track != null:
		track.set_loop_lamps(on)     # réglettes de l'évitement
		if on:
			_light_cull_accum = 999.0      # rallumage dès l'image suivante
	if _env != null:
		_env.ambient_light_energy = AMBIENT_ON if on else AMBIENT_OFF
		_env.fog_light_energy = FOG_LIGHT_ON if on else FOG_LIGHT_OFF
		# Noir TOTAL (retour du 03/10 : « éclairages éteints le tunnel doit
		# être dans le noir total, là on le voit ») : le ciel, invisible
		# dans le tunnel, éclairait encore par ses reflets sur les parois
		# lisses ; en qualité haute (vue 3D du PC), l'illumination globale
		# SDFGI et le brouillard volumétrique réinjectaient aussi de la
		# lumière.
		_env.background_energy_multiplier = 1.0 if on else 0.0
		_env.sdfgi_energy = 1.0 if on else 0.0
		_env.volumetric_fog_gi_inject = 0.5 if on else 0.0
		# reflets spéculaires du ciel (pare-brise, rails, parois lisses) :
		# ciel à énergie nulle plutôt que source de reflets désactivée —
		# même effet, sans changer les shaders à chaud (iPad, 05/10/2026)
		_energie_ciel(1.0 if on else 0.0)
	print("[Tunnel] éclairage %s" % ["allumé" if on else "coupé"])


func _energie_ciel(e: float) -> void:
	if _env == null or _env.sky == null:
		return
	if _env.sky.sky_material is ShaderMaterial:
		(_env.sky.sky_material as ShaderMaterial).set_shader_parameter("energie", e)
	elif _env.sky.sky_material is PhysicalSkyMaterial:
		(_env.sky.sky_material as PhysicalSkyMaterial).energy_multiplier = e
	elif _env.sky.sky_material is ProceduralSkyMaterial:
		(_env.sky.sky_material as ProceduralSkyMaterial).sky_energy_multiplier = e
		(_env.sky.sky_material as ProceduralSkyMaterial).ground_energy_multiplier = e


func toggle_tunnel_lights() -> void:
	set_tunnel_lights(not tunnel_lights_on)


## Éclairage intérieur de la cabine (touche C, bouton CABINE) — comme le PC.
func toggle_cabin_lights() -> void:
	if physics == null:
		return
	physics.lights_cabin = not physics.lights_cabin
	print("[Cabine] éclairage %s" % ["allumé" if physics.lights_cabin else "éteint"])


# Diagnostic de performance : --masquer=hud,cabin,lights,voie/Nom… cache des
# groupes pour mesurer ce qu'ils coûtent dans l'export Web réel (banc
# tests/web_perf.py, Chromium sur GPU).
func _diag_masquer() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--masquer="):
			continue
		for nom in arg.substr(10).split(","):
			var n: Node = null
			if nom.begins_with("voie/"):
				n = track.get_node_or_null(nom.substr(5)) if track != null else null
			elif nom.begins_with("hud/"):
				n = hud.get_node_or_null(nom.substr(4)) if hud != null else null
			else:
				n = get(nom) as Node
			if n != null:
				n.set("visible", false)
				print("[Diag] masqué : ", nom)


# Applique le scénario choisi au démarrage : gare haute = départ en
# descente ; rame 2 = voie DROITE dans l'évitement (la rame 1 prend la
# gauche) — les deux cabines échangent leur voie.
func _apply_scenario(from_top: bool, rame2: bool, mode: String = "normal") -> void:
	set_run_mode(mode)
	if from_top:
		physics.s = PNConstants.STOP_S
		physics.s_prev_step = physics.s
		physics.s_render = physics.s
		physics.direction = -1
		# Re-tire la charge passagers pour un départ en DESCENTE (rame
		# quasi vide, contrepoids chargé) — le premier roll de
		# _build_physics supposait une montée.
		physics.roll_pax()
	apply_rame(rame2)
	_scenario_rame2 = rame2
	_depart_haut = from_top
	# consigne à 100 % dès le départ hors Défi (en Défi, c'est au conducteur)
	physics.speed_cmd = 0.0 if physics.challenge_mode else 1.0
	print("[Scenario] depart %s, rame %d, mode %s" % [
		"gare haute" if from_top else "gare basse", 2 if rame2 else 1, run_mode])


# Bascule de mode de jeu (sélecteur de départ, ou touche M en cours de
# partie). NORMAL = exploitation Von Roll classique ; DÉFI = conduite
# notée sans aucun filet ; PANNES = conduite manuelle avec incidents.
func _cmdline_mode() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			var m: String = arg.substr(7)
			if m in ["normal", "challenge", "panne"]:
				return m
	return ""


func set_run_mode(mode: String) -> void:
	if not mode in ["normal", "challenge", "panne"]:
		mode = "normal"
	run_mode = mode
	if physics != null:
		physics.challenge_mode = (mode == "challenge")
		# à quai, hors voyage : consigne du mode (100 % en Normal et en
		# Pannes, 0 en Défi) — en revenant du Défi, elle restait à 0
		if not physics.trip_started and absf(physics.v) < 0.1:
			physics.speed_cmd = 0.0 if mode == "challenge" else 1.0
	if fault_manager != null:
		fault_manager.scheduler_enabled = (mode == "panne")
		# Changer de mode remet la ligne en ordre de marche.
		if fault_manager.is_active():
			fault_manager.clear_active()
	if challenge != null:
		challenge.enabled = (mode == "challenge")
		challenge.reset_trip()
		challenge.clear_crash()
	# En Défi comme en Pannes, on CONDUIT : l'exploitation automatique est
	# coupée (elle écraserait la consigne du conducteur à chaque frame).
	if auto_operator != null and mode != "normal" and auto_operator.enabled:
		auto_operator.toggle()
	if hud != null:
		hud.set_run_mode(mode)
	if fault_picker != null and mode != "panne" and fault_picker.is_open():
		fault_picker.toggle()


# Applique le NUMÉRO de rame pilotée à tout ce qui en dépend. Extrait de
# _apply_scenario pour que le mode CLIENT (sim Python) puisse l'appeler à
# la réception du champ "rame2" : sans ça le viewer restait sur son défaut
# rame 1 et les deux cabines apparaissaient inversées par rapport à la 2D
# (retour d'essai 2026-08-03).
#
# La voie prise dans l'évitement est un côté FIXE de la ligne (l'aiguille
# Abt est passive : c'est le profil des boudins de chaque rame qui la
# renvoie toujours du même bord), donc passing_side ne dépend PAS du sens
# de marche — il est appliqué dans le repère du tunnel, pas dans celui du
# conducteur.
func apply_rame(rame2: bool) -> void:
	_scenario_rame2 = rame2         # (aussi en mode client : le mode réseau échange tout dans le repère de la rame 1)
	if cabin != null:
		cabin.passing_side = +1.0 if rame2 else -1.0
		cabin.set_train_number(2 if rame2 else 1)
	if cabin_ghost != null:
		cabin_ghost.passing_side = -1.0 if rame2 else +1.0
		cabin_ghost.set_train_number(1 if rame2 else 2)
	# Propage le choix de rame aux représentations liées à rame 1 par défaut :
	# le câble (quel brin suit la cabine) et le mini-profil de ligne (quelle
	# étiquette porte le point piloté).
	if track != null:
		track.driver_is_rame2 = rame2
	if hud != null:
		hud.set_driver_rame2(rame2)


# Banc : vérifie le chemin bouton tactile → Input.action_press →
# is_action_pressed → consigne → vitesse, en conduite MANUELLE.
func _drivetest() -> void:
	await get_tree().create_timer(1.0).timeout
	# PRÊT/DÉPART refuse une consigne à 0 (comme le PC) : on la monte avant
	physics.speed_cmd = 1.0
	var refus: String = physics.request_depart()
	print("[DriveTest] request_depart lancé%s" % ((" — refusé : " + refus) if refus != "" else ""))
	while not physics.trip_started:
		await get_tree().create_timer(0.5).timeout
	# --s=<m> : saute à cette abscisse (captures du tunnel en pleine ligne)
	# --vue=1 : vue extérieure (mesure du coût des passagers, tous dessinés)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--s="):
			physics.s = float(a.substr(4))
			physics.s_prev_step = physics.s
		elif a.begins_with("--vue=") and cabin != null:
			cabin.set_view(int(a.substr(6)))
	print("[DriveTest] trip démarré — action_press(speed_up) 6 s")
	Input.action_press("speed_up")
	await get_tree().create_timer(6.0).timeout
	Input.action_release("speed_up")
	print("[DriveTest] speed_cmd=%.2f v=%.2f (attendu : cmd>0.9, v>1)"
		% [physics.speed_cmd, physics.v])

	# Diagnostic : --mesh-stats en arg projet → imprime le nombre de vertices
	# par nœud et le total, puis continue normalement. Sert à vérifier que le
	# chunking/échantillonnage adaptatif tient ses promesses.
	if "--mesh-stats" in OS.get_cmdline_user_args():
		_print_mesh_stats()


func _print_mesh_stats() -> void:
	var totals: Dictionary = {"verts": 0, "meshes": 0, "mm_instances": 0}
	_collect_mesh_stats(self, totals)
	print("[MeshStats] %d MeshInstance3D, %d vertices, %d instances MultiMesh"
		% [totals["meshes"], totals["verts"], totals["mm_instances"]])


func _collect_mesh_stats(node: Node, totals: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var v: int = 0
		for si in range(node.mesh.get_surface_count()):
			var arrays: Array = node.mesh.surface_get_arrays(si)
			if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] != null:
				v += arrays[Mesh.ARRAY_VERTEX].size()
		totals["verts"] += v
		totals["meshes"] += 1
		if v > 20000:
			print("[MeshStats]   %-28s %8d verts" % [node.name, v])
	elif node is MultiMeshInstance3D and node.multimesh != null:
		totals["mm_instances"] += node.multimesh.instance_count
	for child in node.get_children():
		_collect_mesh_stats(child, totals)


func _build_state_receiver() -> void:
	state_receiver = StateReceiver.new()
	state_receiver.name = "StateReceiver"
	add_child(state_receiver)
	state_receiver.set_physics(physics)
	state_receiver.cabin = cabin   # bascule de vue pilotée par le PC (O)
	state_receiver.main = self     # application du numéro de rame (1/2)
	# fault_manager peut être set après si besoin (en client mode minimal,
	# on ne le construit pas pour ne pas dupliquer la logique Python)


func _build_announcements() -> void:
	announcements = Announcements.new()
	announcements.name = "Announcements"
	add_child(announcements)
	_build_fault_manager()


func _build_fault_manager() -> void:
	fault_manager = FaultManager.new()
	fault_manager.name = "FaultManager"
	add_child(fault_manager)
	fault_manager.set_physics(physics)
	fault_manager.set_announcements(announcements)
	# Connecte le HUD pour qu'il affiche la panne courante
	if hud != null:
		hud.set_fault_manager(fault_manager)
	_build_auto_operator()


func _build_auto_operator() -> void:
	auto_operator = AutoOperator.new()
	auto_operator.name = "AutoOperator"
	add_child(auto_operator)
	auto_operator.set_physics(physics)
	auto_operator.set_fault_manager(fault_manager)
	_build_exploitation_log()


func _build_exploitation_log() -> void:
	exploitation_log = ExploitationLog.new()
	exploitation_log.name = "ExploitationLog"
	add_child(exploitation_log)
	exploitation_log.set_physics(physics)
	_build_game_modes()


# Modes DÉFI et PANNES : notation du trajet + écran de collision + le
# sélecteur de panne manuel. Les trois nœuds existent en permanence ;
# seul le mode courant les active (challenge.enabled / scheduler_enabled).
func _build_game_modes() -> void:
	challenge = Challenge.new()
	challenge.name = "Challenge"
	add_child(challenge)
	challenge.setup(physics, fault_manager)

	challenge_panel = ChallengePanel.new()
	challenge_panel.name = "ChallengePanel"
	add_child(challenge_panel)
	challenge_panel.setup(challenge)
	challenge_panel.restart_requested.connect(restart_trip)

	fault_picker = FaultPicker.new()
	fault_picker.name = "FaultPicker"
	add_child(fault_picker)
	fault_picker.setup(fault_manager)

	physics.crash_occurred.connect(_on_crash)


# Collision (mode Défi) : la physique se fige, l'écran tremble, la panique
# passe en annonce d'évacuation — c'est ChallengePanel qui affiche la
# pique et l'avis passager.
func _on_crash(kind: String, speed: float) -> void:
	physics.frozen = true
	if cabin != null:
		cabin.shake(1.4 if kind != "buffer" else 1.2,
			minf(0.55, 0.10 + speed / 22.0))
	# Bande-son de l'accident : fracas (impact ou déraillement), ambiance
	# coupée, puis sting de fin de service — cf. TrainAudio.play_crash.
	if audio != null:
		audio.play_crash(kind)
	if exploitation_log != null:
		exploitation_log.end_trip(false)
	# L'annonce d'évacuation vient APRÈS le sting (le quai réagit une fois
	# le fracas retombé) — sinon les trois se superposent.
	if announcements != null:
		await get_tree().create_timer(6.5).timeout
		if physics.crashed:
			announcements.play_now("evac")


# Nouveau voyage après une collision (bouton NOUVEAU VOYAGE / touche R).
func restart_trip() -> void:
	if physics == null:
		return
	physics.restart_after_crash()
	if fault_manager != null:
		fault_manager.clear_active(true)   # remise en service complète
	if challenge != null:
		challenge.clear_crash()
		challenge.reset_trip()
	if announcements != null:
		announcements.stop_all()
	if audio != null:
		audio.reset_crash()
	apply_rame(_scenario_rame2)
	_prev_finished = false
	_prev_trip_started = false
	_welcome_played = false


## PWA (rendu Compatibility) : ni éclairage indirect, 8 lampes au plus par
## objet — les gares paraissaient dans le noir phares éteints (iPad,
## 07/10/2026). Leurs matériaux reçoivent une luminosité propre (un quart
## de leur couleur) : le hall s'éclaire sans surexposer la cabine, que des
## néons plus forts noyaient.
const REMPLISSAGE_GARE_WEB: float = 0.3


func _remplissage_gares_web() -> void:
	var vus: Dictionary = {}
	for racine in [stations, station_halls, machine_room]:
		if racine == null:
			continue
		for n in (racine as Node).find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n
			var mats: Array = []
			if mi.material_override != null:
				mats.append(mi.material_override)
			if mi.mesh != null:
				for i in range(mi.mesh.get_surface_count()):
					var m: Material = mi.get_surface_override_material(i)
					mats.append(m if m != null else mi.mesh.surface_get_material(i))
			for m in mats:
				if not (m is StandardMaterial3D) or vus.has(m):
					continue
				vus[m] = true
				var sm: StandardMaterial3D = m
				if sm.emission_enabled or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
					continue
				sm.emission_enabled = true
				sm.emission = sm.albedo_color * REMPLISSAGE_GARE_WEB
				sm.emission_energy_multiplier = 1.0


func _build_machine_room() -> void:
	machine_room = MachineRoomBuilder.new()
	machine_room.name = "MachineRoom"
	add_child(machine_room)
	machine_room.build(tunnel)
	print("[MachineRoom] deux roues d'entraînement ∅ 4160 mm, câble en huit, 3 moteurs CC construits")


func _build_track() -> void:
	track = TrackBuilder.new()
	track.name = "Track"
	add_child(track)
	track.build(tunnel)
	Cabin.tag_layer.call_deferred(track, Cabin.LAYER_VOIE)   # vue extérieure
	print("[Track] rails/dalle/câble construits (longueur=%.0fm)" % PNConstants.LENGTH)


func _build_relief() -> void:
	var t0: int = Time.get_ticks_msec()
	relief = ReliefBuilder.new()
	relief.name = "Relief"
	add_child(relief)
	relief.amenageurs.append(_amenagement_sortie_secours)
	relief.amenageurs.append(_amenagement_tunnel_piste)
	relief.amenageurs.append(func() -> Dictionary: return TapisRoulant.amenagement_relief(relief))
	relief.build(tunnel, perf_manager.cran if perf_manager != null else 0)
	print("[Relief] massif 3D IGN (RGE ALTI + orthophoto) du lac de Tignes à la Grande Motte : lancé en %d ms"
		% (Time.get_ticks_msec() - t0))


## Galerie de secours, de la chambre du tunnel à la piste : dès que les
## altitudes du relief sont lues (son sol les suit), avant les pièces fines
## (son aire et son remblai en font partie).
func _amenagement_sortie_secours() -> Dictionary:
	if sortie_secours != null or tunnel == null or relief == null:
		return {}
	sortie_secours = SortieSecours.new()
	sortie_secours.name = "SortieSecours"
	add_child(sortie_secours)
	sortie_secours.construire(tunnel, relief)
	Cabin.tag_layer.call_deferred(sortie_secours, Cabin.LAYER_VOIE)
	print("[SortieSecours] galerie de %d points, portail à %.1f m" % [sortie_secours.sol.size(), sortie_secours.portail.y])
	return sortie_secours.amenagement_relief(relief)


## Tunnel de la piste noire du Tunnel (Pissaillas) : percé dans le relief.
func _amenagement_tunnel_piste() -> Dictionary:
	if tunnel_piste != null or relief == null:
		return {}
	tunnel_piste = TunnelPiste.new()
	tunnel_piste.name = "TunnelPiste"
	add_child(tunnel_piste)
	return tunnel_piste.amenagement_relief(relief)


func _build_stations() -> void:
	stations = StationsBuilder.new()
	stations.name = "Stations"
	add_child(stations)
	stations.build(tunnel)
	stations.set_neons_alleges(PerfManager.cran_courant >= 3)   # (le PerfManager règle avant que les gares existent)
	if OS.has_feature("web") or "--fusion-gares" in OS.get_cmdline_user_args():       # 305 surfaces fixes, ~900 tampons WebGL (mesure 03/11/2026)
		_fusionner_gares()
	print("[Stations] Val Claret + Grande Motte construites")


## Fusion des pièces fixes des quais (PWA), GARE PAR GARE (06/11/2026) : fusionnées ensemble, les
## deux gares donnaient des maillages de 3,3 km, écartés des collisions comme les panoramas
## (> 600 m) — sur iPad, on traversait le palier derrière la porte 2 de Val Claret jusqu'au sol du
## tunnel (retour d'utilisateur, 06/11/2026 : « je tombe toujours sur un plancher fantôme
## intermédiaire ») ; et un maillage de 3,3 km n'est jamais écarté par le champ de vue.
func _fusionner_gares() -> void:
	var o_bas: Vector3 = tunnel.transform_at(0.0).origin
	var o_haut: Vector3 = tunnel.transform_at(PNConstants.LENGTH).origin
	var bas: Node3D = Node3D.new()
	bas.name = "GareBasse"
	var haut: Node3D = Node3D.new()
	haut.name = "GareHaute"
	var enfants: Array = stations.get_children()
	stations.add_child(bas)
	stations.add_child(haut)
	for c in enfants:
		var p: Variant = _centre_visuel(c)
		if p == null:
			continue
		var cible: Node3D = bas if (p as Vector3).distance_to(o_bas) < (p as Vector3).distance_to(o_haut) else haut
		(c as Node).reparent(cible, true)
	MeshMerge.merge(bas, [], "StationsBas")
	MeshMerge.merge(haut, [], "StationsHaut")


## Centre du premier objet visible sous n (n compris), null s'il n'y en a pas.
func _centre_visuel(n: Node) -> Variant:
	if n is VisualInstance3D:
		var vi: VisualInstance3D = n
		return (vi.global_transform * vi.get_aabb()).get_center()
	for c in n.get_children():
		var p: Variant = _centre_visuel(c)
		if p != null:
			return p
	return null


## Gares du funiculaire vues de loin : de Leissières ou Bellevarde, à 6-10 km, 65 000 primitives et
## 146 appels pour quelques pixels (relevés du 04/11/2026). Les quais et la salle des machines, sous
## terre, ne se voient jamais de plus loin que le tunnel n'est long.
func _portees_gares_funi() -> void:
	_portee_sous(station_halls, 5000.0)
	_portee_sous(stations, 4000.0)
	_portee_sous(machine_room, 4000.0)


func _portee_sous(n: Node, d: float) -> void:
	if n is GeometryInstance3D and (n as GeometryInstance3D).visibility_range_end <= 0.0:
		(n as GeometryInstance3D).visibility_range_end = d
	for c in n.get_children():
		_portee_sous(c, d)


func _build_station_halls() -> void:
	station_halls = StationHalls.new()
	station_halls.name = "StationHalls"
	add_child(station_halls)
	station_halls.build(tunnel)
	print("[StationHalls] gare aval Val Claret (salle d'attente, cloison vitrée, façade 2018)")


func _build_audio() -> void:
	audio = TrainAudio.new()
	audio.name = "TrainAudio"
	add_child(audio)
	audio.set_physics(physics)


func _build_environment() -> void:
	var env: Environment = Environment.new()

	# --- Sky procédural (visible à travers les portails du tunnel) -------
	var sky: Sky = Sky.new()
	var sky_mat: PhysicalSkyMaterial = PhysicalSkyMaterial.new()
	sky_mat.rayleigh_coefficient = 2.0
	sky_mat.rayleigh_color = Color(0.50, 0.65, 1.0)
	sky_mat.mie_coefficient = 0.005
	sky_mat.mie_color = Color(0.90, 0.95, 1.0)
	sky_mat.mie_eccentricity = 0.80
	sky_mat.ground_color = SOL_CIEL
	sky_mat.sun_disk_scale = 1.0
	sky_mat.energy_multiplier = 1.0
	sky.sky_material = sky_mat
	# PWA (rendu Compatibility) : le ciel physique y sort NOIR — vue
	# extérieure, verrière et baies de la gare du haut (« il fait toujours
	# nuit dans la gare du haut », 07/10/2026), lumière ambiante tirée du
	# ciel. Un ciel procédural (dégradé bleu, horizon clair) le remplace.
	if _compat:
		var proc: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
		proc.sky_top_color = Color(0.22, 0.42, 0.78)
		proc.sky_horizon_color = Color(0.70, 0.78, 0.88)
		proc.ground_horizon_color = SOL_CIEL
		proc.ground_bottom_color = SOL_CIEL
		sky.sky_material = proc
	elif not "--ciel-physique" in OS.get_cmdline_user_args():
		sky.sky_material = CielAlpin.materiau(SOL_CIEL, GareAmont.SOLEIL)
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 1.0

	# --- Ambient : modéré (tunnel doit rester lisible sans être un faisceau aveuglant) ---
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.45, 0.50, 0.60)
	env.ambient_light_energy = AMBIENT_ON
	env.ambient_light_sky_contribution = 0.3
	# PWA : le ciel n'y éclairait pas (il sortait noir) et l'aspect du tunnel
	# a été réglé ainsi ; avec le ciel procédural, l'ambiante reste tirée
	# de la seule couleur, au même niveau (70 % : la part hors ciel)
	if _compat:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = AMBIANCE_WEB

	# --- SDFGI (global illumination) -------------------------------------
	# Le poste GPU le plus cher de tout le pipeline — coupé sous high.
	env.sdfgi_enabled = (quality == "high")
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 1.0
	env.sdfgi_read_sky_light = true

	# --- Brouillard (léger, tunnel feeling) ------------------------------
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.58, 0.65)
	env.fog_light_energy = 1.0
	env.fog_density = 0.004
	env.fog_height = 2500.0
	env.fog_height_density = 0.0
	env.fog_sky_affect = 0.5
	# Volumétrique plus subtil (coût froxels × lumières — coupé en low)
	env.volumetric_fog_enabled = (quality != "low")
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.85, 0.88, 0.95)
	env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.5

	# --- Tonemap + glow --------------------------------------------------
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_strength = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.5

	# --- SSR : retiré (décision du 02/11/2026, coût sans gain visible sur la neige) ---
	env.ssr_enabled = false

	# --- Ajustements couleur ---------------------------------------------
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.05

	_env = env
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	# (Pas de soleil — retour du 03/10 : « y a pas de soleil, c'est un
	# tunnel ». La lumière directionnelle, sans ombres, éclairait parois,
	# voie et pupitre même éclairage du tunnel coupé. Les halls de gare ont
	# leur propre lumière du jour.)
	# Seule exception : la vue extérieure (vue d'ensemble, parois
	# translucides) garde une lumière de « studio » qui n'éclaire QUE les
	# rames et la voie (couches Cabin.LAYER_RAME / LAYER_VOIE), allumée dans
	# cette vue seulement.
	_ext_light = DirectionalLight3D.new()
	_ext_light.name = "LumiereVueExterieure"
	_ext_light.light_color = Color(1.0, 0.96, 0.88)
	_ext_light.light_energy = 1.2
	_ext_light.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(160.0), 0.0)
	_ext_light.shadow_enabled = false
	_ext_light.light_cull_mask = Cabin.LAYER_RAME | Cabin.LAYER_VOIE
	_ext_light.visible = false
	add_child(_ext_light)
	# ombres portées sur la neige : un soleil pour le seul relief ; le décor reste éclairé comme
	# avant, sans quoi le toit d'une gare mettait son quai dans le noir (02/11/2026)
	_soleil_relief = DirectionalLight3D.new()
	_soleil_relief.name = "SoleilRelief"
	_soleil_relief.basis = Basis.looking_at(-GareAmont.SOLEIL.normalized(), Vector3.UP)
	_soleil_relief.shadow_enabled = true
	_soleil_relief.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_soleil_relief.directional_shadow_max_distance = 600.0
	_soleil_relief.light_cull_mask = Cabin.LAYER_RELIEF
	_soleil_relief.visible = false
	add_child(_soleil_relief)


func _build_physics() -> void:
	physics = TrainPhysics.new()
	physics.direction = 1           # départ Val Claret → Glacier
	physics.s = PNConstants.START_S
	physics.v = 0.0
	physics.doors_open = true
	physics.maint_brake = true
	physics.trip_started = false
	physics.lights_head = true      # phares ON au démarrage
	# Charge passagers initiale (montée chargée / contrepoids vide) — sans
	# ça dm = 0 : tension/puissance fausses et compteur pax à 0.
	physics.roll_pax()


func _build_tunnel() -> void:
	tunnel = TunnelBuilder.new()
	tunnel.name = "Tunnel"
	tunnel.ring_spacing = 3.0
	tunnel.ring_segments = 20
	tunnel.tunnel_radius = PNConstants.TUNNEL_RADIUS
	add_child(tunnel)
	var p0: Vector3 = tunnel.path_points[0]
	var p10: Vector3 = tunnel.path_points[10]
	var plast: Vector3 = tunnel.path_points[tunnel.path_points.size() - 1]
	print("[Tunnel] %d rings, p0=%s, p10=%s, plast=%s" % [
		tunnel.path_points.size(), p0, p10, plast
	])


func _build_lights() -> void:
	lights = TunnelLights.new()
	lights.name = "TunnelLights"
	add_child(lights)
	lights.build(tunnel)


func _build_cabin() -> void:
	cabin = Cabin.new()
	cabin.name = "Cabin"
	cabin.is_ghost = false
	cabin.passing_side = -1.0  # rame 1 sur voie gauche au passing loop
	add_child(cabin)
	cabin.set_tunnel(tunnel)
	cabin.set_physics(physics)

	# Ghost (rame 2) — visible à s_ghost = MIROIR_S − physics.s, voie droite au passing loop
	cabin_ghost = Cabin.new()
	cabin_ghost.name = "CabinGhost"
	cabin_ghost.is_ghost = true
	cabin_ghost.passing_side = +1.0
	add_child(cabin_ghost)
	cabin_ghost.set_tunnel(tunnel)
	cabin_ghost.set_physics(physics)
	for r in [cabin, cabin_ghost]:
		r.set_pare_brise_simple(PerfManager.cran_courant >= 3)   # (réglé avant que les rames existent)

	# Vue « salle des machines » (O ×2 / bouton VUE) : caméra libre posée
	# dans la gare amont, elle ne suit pas la rame (demande du 2026-09-30).
	if machine_room != null:
		var cam_mr: MachineRoomCamera = MachineRoomCamera.new()
		cam_mr.name = "CameraSalleMachines"
		add_child(cam_mr)
		cam_mr.setup(machine_room)
		cabin.camera_machines = cam_mr
		cabin.machine_room = machine_room


func _build_hud() -> void:
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.set_physics(physics)
	_build_meteo()


## Météo du jeu (Meteo : relevés réels, grand beau, jour de neige), flocons, et bandeau permanent en haut de l'écran :
## heure réelle à Tignes, heure de jeu, météo (demande d'un utilisateur du 29/11/2026).
var meteo_dehors: bool = false
var _bandeau: Label = null
var _t_bandeau: float = 0.0


func _build_meteo() -> void:
	add_child(Meteo.new())
	var mn: MeteoNeige = MeteoNeige.new()
	mn.main = self
	add_child(mn)
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "BandeauHeureMeteo"
	cl.layer = 90
	add_child(cl)
	_bandeau = Label.new()
	_bandeau.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bandeau.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bandeau.position.y = 2.0
	_bandeau.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bandeau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bandeau.add_theme_font_size_override("font_size", 13)
	# (blanc franc, contour noir épais : lisible aussi de jour sur la neige — retour d'essai du 05/12/2026)
	_bandeau.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_bandeau.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_bandeau.add_theme_constant_override("outline_size", 6)
	cl.add_child(_bandeau)
	_bandeau.text = Meteo.bandeau()


func _maj_bandeau(delta: float) -> void:
	if _bandeau == null:
		return
	_t_bandeau -= delta
	if _t_bandeau <= 0.0:
		_t_bandeau = 1.0
		var cam_b: Camera3D = get_viewport().get_camera_3d()
		Meteo.altitude_vue = cam_b.global_position.y if cam_b != null else NAN
		_bandeau.text = Meteo.bandeau()
		_placer_bandeau()


## Le bandeau descend sous les boutons et panneaux qu'il chevaucherait (retour d'essai PWA du 29/11/2026 : « tes infos
## d'heure et de météo sont masquées par les boutons » — rangées de boutons tactiles en haut à gauche et à droite).
## Boutons et panneaux de l'interface à l'écran. On ne descend pas dans les objets 3D : il n'y a pas d'interface à
## l'écran dessous, et les parcourir tous (trois recherches dans l'arbre entier, chaque seconde) coûtait 50 à 70 ms
## d'un bloc à Tignes — l'à-coup d'une image par seconde relevé par la session Cimes le 05/12/2026 (pire centième à 77 ms).
func _boutons_et_panneaux() -> Array:
	var trouves: Array = []
	var pile: Array = [get_tree().root]
	while not pile.is_empty():
		var n: Node = pile.pop_back()
		for e in n.get_children(true):       # (enfants internes compris, comme find_children)
			if e is Node3D and e != self:      # (la scène elle-même est un objet 3D : ses calques d'interface sont dessous)
				continue
			if e is Window:                    # (infobulles, menus déroulants : ils passent, le bandeau ne bouge pas pour eux)
				continue
			if e is BaseButton or e is PanelContainer or e is Panel:
				trouves.append(e)
			pile.append(e)
	return trouves


func _placer_bandeau() -> void:
	var y: float = 2.0
	var vh: float = get_viewport().get_visible_rect().size.y
	# taille gardée quand l'interface est réduite (4K : content_scale_factor < 1) ; PC plein écran : la barre de boutons Qt
	# recouvre le haut de la vue sans que Godot la connaisse → bandeau en bas (retour d'essai PC/PWA du 02/12/2026)
	var taille: int = roundi(18.0 / clampf(get_tree().root.content_scale_factor, 0.4, 1.0)) if client_mode else 13
	if _bandeau.get_theme_font_size("font_size") != taille:
		_bandeau.add_theme_font_size_override("font_size", taille)
	var ht: float = _bandeau.get_combined_minimum_size().y if client_mode else 18.0
	var obstacles: Array = []
	for c in _boutons_et_panneaux():
		var ct: Control = c
		# (pas les grands panneaux : menus, cartes ouvertes — le bandeau passerait sous l'écran)
		if ct.is_visible_in_tree() and ct != _bandeau and ct.get_global_rect().size.y < 0.3 * vh:
			obstacles.append(ct.get_global_rect())
	var w: float = _bandeau.get_combined_minimum_size().x
	var vw: float = get_viewport().get_visible_rect().size.x
	var x0: float = (vw - w) * 0.5
	if client_mode:
		var yb: float = vh - ht - 6.0
		for _passe2 in range(4):
			var r2: Rect2 = Rect2(x0, yb, w, ht)
			var y3: float = yb
			for o2 in obstacles:
				if (o2 as Rect2).intersects(r2):
					y3 = minf(y3, (o2 as Rect2).position.y - ht - 4.0)
			if y3 == yb:
				break
			yb = y3
		_bandeau.position = Vector2(x0, maxf(yb, 0.5 * vh))
		return
	for _passe in range(4):
		var r: Rect2 = Rect2(x0, y, w, 18.0)
		var y2: float = y
		for o in obstacles:
			if (o as Rect2).intersects(r):
				y2 = maxf(y2, (o as Rect2).end.y + 4.0)
		if y2 == y:
			break
		y = y2
	_bandeau.position.y = minf(y, 0.5 * vh)


# ---------------------------------------------------------------------------
# Boucle principale — physique à pas fixe 60 Hz
# ---------------------------------------------------------------------------

var _dep_sauvage_prec: bool = false


## Défi : pique au départ sauvage portes ouvertes (09/10/2026, « quelques
## petits commentaires sarcastiques adaptés à mes bêtises »).
func _pique_depart_sauvage() -> void:
	if physics == null or client_mode:
		return
	var d: bool = physics.depart_portes_ouvertes
	if d and not _dep_sauvage_prec and PNQuips.libre():
		_flash(PNQuips.pique("DEPART_SAUVAGE", challenge.lang if challenge != null else "fr"))
	_dep_sauvage_prec = d


var _survitesse_prec: int = 0
var _arrivee_pique: bool = false


## Survitesse en ligne (chaque nouveau palier) et arrivée trop rapide en gare
## (il faudrait plus de 0,9 m/s² pour s'arrêter au repère) : une pique
## (retour d'utilisateur, 09/10/2026).
func _piques_survitesse() -> void:
	if physics == null or client_mode:
		return
	var lang: String = challenge.lang if challenge != null else "fr"
	if physics.overspeed_level > _survitesse_prec and PNQuips.libre():
		_flash(PNQuips.pique("SURVITESSE_LIGNE", lang))
	_survitesse_prec = physics.overspeed_level
	if not physics.trip_started:
		_arrivee_pique = false
		return
	if physics.finished or _arrivee_pique:
		return
	var reste: float = (PNConstants.STOP_S - physics.s) if physics.direction > 0 \
		else (physics.s - PNConstants.START_S)
	var v: float = absf(physics.v)
	if reste > 0.0 and reste < 150.0 and v > 3.0 and v * v > 2.0 * 0.9 * reste:
		_arrivee_pique = true
		if PNQuips.libre():
			_flash(PNQuips.pique("SURVITESSE_ARRIVEE", lang))


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("main", t0_prof)
	else:
		_process_corps(delta)


## Dehors, loin des deux gares du funiculaire, rien de ce qui est sous terre ou
## dans la rame ne se voit (Godot ne masque pas ce qui est derrière la
## montagne) : lampes du tunnel, voie, salle des machines, rames — ~1 300
## objets et autant d'appels de dessin en moins à chaque image (relevés de
## l'iPad du 27/10/2026 : le dessin y coûte 12 à 13 ms).
const SOUTERRAIN_LOIN: float = 30.0
const RAME_LOIN: float = 150.0
## Rames et tube du tunnel : cachés dehors à plus de RAME_GARE m des deux gares. Diagnostic du 16/11/2026, rames
## retirées tout autour des deux gares de 15 à 150 m (cran 1, bruit d'image soustrait) : au-delà de 35 m, plus un
## pixel de rame ; seule la règle des 150 m les gardait — 1 077 appels de dessin et 0,45 ms de préparation du rendu
## devant la gare de Val Claret, pour rien.
const RAME_GARE: float = 60.0
var _t_souterrain: float = 0.0
var _souterrain_cles: String = ""


func _maj_souterrain(delta: float) -> void:
	_t_souterrain -= delta
	if _t_souterrain > 0.0:
		return
	_t_souterrain = 0.3
	# [nœud, caché ?] : lampes, voie et salle des machines dehors à plus de 30 m
	# d'une gare ; chaque rame dehors à plus de 150 m d'elle (façades vitrées)
	var etat: Array = []
	var dehors: bool = false
	var c: Vector3 = Vector3.ZERO
	if mode_skieur and skieur != null and skieur.actif and tunnel != null and relief != null:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			c = cam.global_position
			dehors = c.y > relief.hauteur_sol(c.x, c.z) - 1.0
	var pres_gare: bool = false
	var pres_haut: bool = false
	var abords_gare: bool = false
	if dehors:
		for sg in [0.0, PNConstants.LENGTH]:
			var g: Vector3 = tunnel.transform_at(sg).origin
			var dg: float = Vector2(c.x - g.x, c.z - g.z).length()
			if dg < SOUTERRAIN_LOIN:
				pres_gare = true
				pres_haut = pres_haut or sg > 0.0
			abords_gare = abords_gare or dg < RAME_GARE
	for n in [lights, track, stations]:      # (quais : souterrains aussi, 355 appels)
		etat.append([n, dehors and not pres_gare])
	# la salle des machines est en haut : devant la gare de Val Claret, elle restait dessinée
	# (~310 appels de dessin, relevé du 06/11/2026)
	etat.append([machine_room, dehors and not pres_haut])
	for r in [cabin, cabin_ghost]:
		etat.append([r, dehors and r != null and (not abords_gare or (r as Node3D).global_position.distance_to(c) > RAME_LOIN)])
	etat.append([tunnel, dehors and not abords_gare])
	var cles: String = ""
	for e in etat:
		cles += "1" if e[1] else "0"
	if cles == _souterrain_cles:
		return
	_souterrain_cles = cles
	for e2 in etat:
		if e2[0] != null:
			(e2[0] as Node3D).visible = not bool(e2[1])


func _process_corps(delta: float) -> void:
	if _skiertest == 1 and relief != null and relief.pret and not client_mode:
		_skiertest = 2
		basculer_skieur()
		if remontees != null and not remontees.lignes.is_empty():
			aller_a_remontee(remontees.lignes[remontees.lignes.size() - 1][0])
		print("[Skiertest] skieur au pied de la remontée")
	if cabin_ghost != null:
		cabin_ghost.eclairer_passager(_rame_du_skieur() == cabin_ghost)
	_pique_depart_sauvage()
	_piques_survitesse()
	_maj_souterrain(delta)
	if _paused:
		return

	# Inputs continus (désactivés en mode client : Python pilote)
	var pn_suivi: bool = _suivre_pn_reseau(delta)
	_relayer_pn_suivi(delta, pn_suivi)
	if pn_suivi:
		pass
	elif not client_mode:
		_handle_continuous_input(delta)

		# Physique à pas fixe
		_physics_accum += delta
		var steps: int = 0
		while _physics_accum >= PHYSICS_DT and steps < 4:
			physics.step(PHYSICS_DT)
			_physics_accum -= PHYSICS_DT
			steps += 1
		# images longues à répétition (iPad ancien, navigateur) : le retard
		# est jeté, jamais rattrapé en rafale (rame à 4×, buzzers décalés)
		_physics_accum = minf(_physics_accum, PHYSICS_DT)
		# Position de RENDU interpolée entre les deux derniers états
		# physiques — supprime la saccade du défilement (rails/tunnel)
		# quand le rendu ne tombe pas pile sur les pas de 1/60 s.
		# + écart élastique de la rame au bout de son brin de câble (en
		# marche comme à l'arrêt : jusqu'à ~50 cm en bas, millimétrique en
		# haut — la longueur de câble déroulée fait le tri)
		# + affaissement d'embarquement (le brin s'allonge sous la charge
		# croissante à quai : la rame « descend doucement » en gare basse)
		physics.s_poulie_render = lerpf(physics.s_prev_step, physics.s,
			clampf(_physics_accum / PHYSICS_DT, 0.0, 1.0))
		physics.s_render = physics.s_poulie_render \
			+ physics.rebound_offset() + physics.boarding_sag_offset()
	else:
		# Mode client : l'état arrive du sim Python (s = poulie, el_x1 =
		# écart élastique de la rame). Retour du 04/10 : « sur un PC moins
		# puissant ça saccade » — le PC chargé envoie ses paquets à rythme
		# irrégulier et la rame avançait par sauts. Entre deux paquets, la
		# position avance avec la vitesse reçue, puis se recale en douceur
		# (0,12 s) sur la position envoyée ; un vrai saut (nouveau voyage,
		# demi-tour) est pris tel quel.
		var age: float = state_receiver.packet_age() if state_receiver != null else 0.0
		var cible: float = physics.s + physics.v * clampf(age, 0.0, 0.15)
		if is_nan(_client_s) or absf(cible - _client_s) > 5.0:
			_client_s = cible
		else:
			_client_s += physics.v * delta
			_client_s += (cible - _client_s) * minf(1.0, delta / 0.12)
		physics.s_poulie_render = _client_s
		physics.s_render = _client_s + physics.el_x1

	# Skieur loin du funiculaire : tunnel, voie, éclairage, machinerie et
	# rames (souterrains, invisibles de là) sont masqués, leur animation
	# suspendue ; la physique des rames continue (retour d'utilisateur, 23/10/2026)
	_t_funi_loin += delta
	if _t_funi_loin >= 1.0:
		_t_funi_loin = 0.0
		_regler_funi_loin()
	if _funi_loin:
		pass
	else:
		_maj_funiculaire(delta)
	if audio != null and cabin != null:
		audio.machine_view = cabin.view_mode == Cabin.ViewMode.MACHINES
		audio.gare_ecoute = _gare_ecoute()
		audio.gain_machinerie = _gain_machinerie()
	_suite_process(delta)


var _t_funi_loin: float = 0.0
var _funi_loin: bool = false
const FUNI_LOIN: float = 900.0          # m des deux gares du funiculaire


## Le skieur (vue skieur, à l'air libre) est-il à plus de FUNI_LOIN m des
## deux gares ? On masque alors tout ce qui est sous terre.
func _regler_funi_loin() -> void:
	var loin: bool = false
	if mode_skieur and skieur != null and skieur.actif and skieur.support == null and not _dans_tunnel \
			and tunnel != null and cabin != null and cabin.view_mode == Cabin.ViewMode.SKIEUR:
		var p: Vector3 = skieur.global_position
		var a: Vector3 = tunnel.transform_at(0.0).origin
		var b: Vector3 = tunnel.transform_at(PNConstants.LENGTH).origin
		loin = Vector2(p.x - a.x, p.z - a.z).length() > FUNI_LOIN and Vector2(p.x - b.x, p.z - b.z).length() > FUNI_LOIN
	if loin == _funi_loin:
		return
	_funi_loin = loin
	for n in [tunnel, track, lights, machine_room, cabin, cabin_ghost]:
		if n != null:
			(n as Node3D).visible = not loin
	# _maj_souterrain garde en mémoire ce qu'il a caché : sans cette remise à zéro, au retour près
	# des gares, tout restait affiché alors qu'il l'avait caché avant (VERS_GARE, ~1 600 appels de
	# voie, rames et salle des machines invisibles de dehors, relevé du 06/11/2026)
	_souterrain_cles = ""
	_t_souterrain = 0.0
	if machine_room != null:
		machine_room.set_process(not loin)
	print("[Funiculaire] %s" % ("loin : souterrain masqué, animation suspendue" if loin else "proche : affiché"))


## Mises à jour visuelles du funiculaire (lumières, câble, galets).
func _maj_funiculaire(delta: float) -> void:
	# Culling des lumières du tunnel à 2 Hz (les ~230 OmniLight3D pèsent
	# sur le clustering Forward+ et le fog volumétrique même hors champ)
	_light_cull_accum += delta
	if _light_cull_accum >= 0.5:
		_light_cull_accum = 0.0
		# en vue salle des machines, la rame qui compte est celle qui
		# approche de la gare amont, pilotée ou non
		var s_web: float = physics.s
		if cabin != null and cabin.view_mode == Cabin.ViewMode.MACHINES:
			var s_g: float = PNConstants.miroir(physics.s)
			if absf(PNConstants.LENGTH - s_g) < absf(PNConstants.LENGTH - physics.s):
				s_web = s_g
		lights.update_light_culling(physics.s, s_web)

	# Masquage dynamique des brins de câble selon la position des rames
	# (s_render : suit la cabine interpolée, sinon le câble « vibre »
	# d'une frame par rapport à la rame)
	track.update_cable_visibility(physics.s_render, physics.ghost_s_render())
	# Animation des torons (brin gauche = fixe par rapport à rame 1,
	# brin droite = défile à 2×v en référentiel rame 1)
	track.update_cable_phase(physics.s_render, physics.ghost_s_render(),
		-1.0 if physics.cable_rupture else physics.s_poulie_render)
	# Câble rompu : brèche, bouts rétractés, câble retombé sur la longrine
	track.update_cable_rupture(physics.cable_rupture, physics.s_render,
		physics.direction, physics.tension_dan, delta, physics.v)
	# Galets : tournent sous le câble (v / R de la bande), ralentissent
	# seuls une fois le culot passé ; animés autour de la caméra
	var s_cam: float = physics.s_render
	if cabin != null and cabin.view_mode == Cabin.ViewMode.MACHINES:
		s_cam = PNConstants.LENGTH - 20.0
	elif mode_skieur and skieur != null:
		# là où est le SKIEUR : dans la rame d'en face, l'attache de son câble
		# et le bout de câble jusqu'au premier galet restaient cachés (« trop
		# loin » de la rame pilotée) — retour d'utilisateur, 09/10/2026 : « le câble s'enlève
		# avant la rame devant, dans la rame opposée à celle choisie »
		s_cam = _s_du_skieur()
	track.update_galets_rames(physics.s_render, physics.ghost_s_render(), s_cam,
		delta, physics.cable_rupture)


## Suite de _process (après le funiculaire).
func _suite_process(delta: float) -> void:
	if _ext_light != null and cabin != null:
		_ext_light.visible = cabin.view_mode == Cabin.ViewMode.EXTERIOR
	# voyant « Alarmes » et bouton DÉFAUTS de l'écran du pupitre (PWA)
	if fault_manager != null and physics != null and not client_mode:
		physics.alarme_externe = fault_manager.is_active()
	# relief 3D du massif (vue extérieure seulement), translucide le long
	# du tunnel
	# skieur : à l'air libre, c'est le jour (relief, ciel, soleil) ; dans
	# une rame en plein tunnel, le relief ne sert à rien
	var dehors: bool = mode_skieur and skieur != null and skieur.dehors(relief)
	_maj_jour(delta, dehors)
	if mode_skieur or (skieur != null and skieur.actif):
		_maj_nuit(delta, dehors)
	# (sauf caméra sous la roche du Funival : sa voie et ses véhicules ont la couche de la vue extérieure, que ce soleil
	# éclaire — le tube était 3 fois plus clair que celui du Perce-Neige, protocole du PC du 08/11/2026)
	# (ni dans la salle amont du Funival : le soleil y entrait de jour, pas de nuit — retour d'utilisateur du 19/11/2026)
	if _ext_light != null and dehors and not _camera_sous_funival():
		_ext_light.visible = _lumiere_dehors > 0.004 and not camera_souterrain_funival()
	# éclairage indirect (SDFGI, qualité haute du PC) : il ne couvre que les abords du joueur ; dehors, la lumière changeait
	# au-delà (retour du 03/12/2026 : « sombre à 50 m autour de moi, plus clair au-delà »). Sous terre seulement.
	if _env != null and perf_manager != null and not _compat:
		var gi: bool = perf_manager.cran_courant <= 0 and not dehors
		if _env.sdfgi_enabled != gi and (_env.sdfgi_enabled or perf_manager.cran_courant <= 0):
			_env.sdfgi_enabled = gi
	if _ext_light != null and dehors != _soleil_skieur:
		_soleil_skieur = dehors
		if not dehors:
			# lumière de « studio » de la vue extérieure
			_ext_light.rotation = STUDIO_ROTATION
			_ext_light.light_energy = 1.2
			_ext_light.light_color = CycleJour.LUMIERE_JOUR
		_t_jour = 0.0                  # dehors : Soleil ou Lune réglés tout de suite (_maj_jour)
	if relief != null and _soleil_relief != null and perf_manager != null:
		var permises: bool = ombres_relief_permises and perf_manager.cran == 0 and not OS.has_feature("web") 			and RenderingServer.get_current_rendering_method() == "forward_plus"
		# ombres portées du Soleil, ou de la Lune assez haute et assez pleine ; aucune sinon
		var portee: bool = _lumiere_dehors > 0.03
		_soleil_relief.visible = permises and dehors and portee
		relief.set_ombres_portees(permises, permises and dehors and portee)
		# relief léger dès le cran 3 (PC) : son nuanceur pèse 30 à 40 % de la carte à ces crans (audit du moteur, 16/11/2026)
		relief.set_leger(not OS.has_feature("web") and perf_manager.cran >= 3)
	if relief != null and cabin != null:
		var vue_ext: bool = cabin.view_mode == Cabin.ViewMode.EXTERIOR
		var ext: bool = (vue_ext or dehors) and relief.pret
		relief.visible = (vue_ext or (mode_skieur and not _skieur_en_tunnel())) and relief.pret
		if domaine != null:
			domaine.visible = mode_skieur and relief.visible
		# trait du tunnel et noms des lieux : vue extérieure de conduite
		# seulement — pas pour le skieur (retour d'utilisateur, 09/10/2026 : « en mode
		# skieur on voit le trait orange du trajet du funi »)
		relief.montrer_trait(vue_ext and not mode_skieur)
		relief.montrer_lieux((vue_ext and not mode_skieur) or (mode_skieur and relief.visible), mode_skieur)
		# le tunnel se voit à travers le relief opaque (trait ambre) ; plus
		# de silhouette des rames (« enlève complètement cette silhouette
		# jaune, ça laisse des traces », 07/10/2026)
		if ext and physics != null:
			relief.set_rames(physics.s_render, physics.ghost_s_render())
		# le brouillard du tunnel (≈ 250 m de visibilité) noierait tout au
		# loin : en vue extérieure il s'éclaircit avec le recul de la caméra
		if _env != null:
			var k_f: float = (clampf(15.0 / cabin.orbit_dist, 0.0, 1.0) if vue_ext else 0.12) if ext else 1.0
			_env.fog_density = 0.004 * k_f
			# (dehors : la visibilité du moment — neige, brouillard, Meteo — : brouillard exponentiel, 1 % de contraste
			# à la visibilité, densité 4,6 / visibilité ; jamais plus léger qu'avant. Retour d'essai du 29/11/2026 en
			# jour de neige : « on voit les ombres des montagnes au loin » — à 3 / visibilité il en restait 5 %)
			if ext and Meteo.actif:
				# (skieur dehors : la visibilité du moment seule — le plancher de 0,0005 du tunnel voilait tout à 10 km ;
				# repris de Cimes 0.2.5, retour d'essai du 09/12/2026 : « une sorte de brume, on voit pas bien en face »)
				var d_meteo: float = Meteo.densite_voile() * (0.7 if vue_ext else 1.0)
				_env.fog_density = d_meteo if (dehors and not vue_ext) else maxf(_env.fog_density, d_meteo)
			_env.volumetric_fog_density = 0.008 * k_f if k_f > 0.3 else 0.0
			# ciel bleu dehors ; couvert, le brouillard voile aussi le ciel (sinon les crêtes lointaines s'y découpent)
			_env.fog_sky_affect = (Meteo.couverture() if ext else 0.5)
			# sous l'horizon du ciel : gris roche en vue extérieure (caméra
			# sous la montagne : on voit « la roche », pas un vide clair)
			var etat_sol: int = (2 if dehors else 1) if ext else 0
			if _env.sky != null and etat_sol != _sol_ext:
				_sol_ext = etat_sol
				var sol: Color = [SOL_CIEL, SOL_ROCHE, SOL_HIVER][etat_sol] * _decor_sol
				sol.a = 1.0
				if _env.sky.sky_material is ShaderMaterial:
					(_env.sky.sky_material as ShaderMaterial).set_shader_parameter("sol", Vector3(sol.r, sol.g, sol.b))
				elif _env.sky.sky_material is PhysicalSkyMaterial:
					(_env.sky.sky_material as PhysicalSkyMaterial).ground_color = sol
				elif _env.sky.sky_material is ProceduralSkyMaterial:
					var ps: ProceduralSkyMaterial = _env.sky.sky_material
					ps.ground_bottom_color = sol
					ps.ground_horizon_color = sol
				# PWA : l'ambiante n'y lit pas le ciel ; dehors, on lui rend la part que le PC tire du ciel et de la neige
				if _compat:
					_env.ambient_light_color = AMBIANCE_WEB + (AMBIANCE_WEB_NEIGE if etat_sol == 2 else Color(0, 0, 0, 0))
			# dehors il fait jour, même tunnel éteint ; et l'éclairage du tunnel du Perce-Neige ne coupe que lui : skieur
			# ailleurs (Funival, domaine), le ciel reste (retour d'utilisateur du 25/11/2026 : « tunnel éteint le soleil
			# dehors alors que c'est juste l'intérieur du tunnel à éteindre »)
			var ciel: float = 1.0 if (ext or tunnel_lights_on or (mode_skieur and not skieur_au_perce_neige())) else 0.0
			if _env.background_energy_multiplier != ciel:
				_env.background_energy_multiplier = ciel
				_env.sdfgi_energy = ciel
				_env.volumetric_fog_gi_inject = 0.5 * ciel
				_energie_ciel(ciel)
	# gare aval : portes coulissantes et panneau des départs
	if station_halls != null and physics != null:
		GareAval.evacuation = (cabin != null and cabin.issues_retirees) \
			or (cabin_ghost != null and cabin_ghost.issues_retirees)
		if station_halls.gare_aval != null and station_halls.gare_aval.auto_op == null:
			station_halls.gare_aval.auto_op = auto_operator
		station_halls.mettre_a_jour(delta, physics)
	# Halls de gare en rendu Compatibility (PWA) : 8 lampes au plus par
	# objet, les grands sols et murs du hall ne recevaient qu'une partie des
	# néons (« la gare du haut semble dans le noir », iPad 07/10/2026, phares
	# éteints) ; le PC, lui, a l'éclairage indirect. La lumière ambiante
	# monte quand la caméra cabine y entre.
	if _env != null and cabin != null and physics != null and tunnel != null:
		var amb: float = AMBIENT_ON if tunnel_lights_on else AMBIENT_OFF
		# (caméra sous la roche du Funival : l'ambiance du tunnel du Perce-Neige, même si le skieur est dehors — sinon
		# l'ambiance du jour blanchissait le tube, captures du PC du 08/11/2026)
		if mode_skieur and skieur != null and _soleil_skieur and not _camera_sous_funival():
			amb = AMBIENT_DEHORS * (pow(float(etat_jour.get("k_ambiance", 1.0)), 0.6) if _compat
				else float(etat_jour.get("k_ambiance", 1.0)))
		# (pas pour le skieur dehors : la rame à quai ramenait sinon tout le domaine à 0,40 — bardage du Funival presque
		# noir à l'ombre sur la PWA, captures du PC du 08/11/2026)
		if _compat and (cabin.view_mode == Cabin.ViewMode.FPV or cabin.view_mode == Cabin.ViewMode.SKIEUR) \
				and not (mode_skieur and _soleil_skieur):
			var sr: float = physics.s_render
			if sr > tunnel.station_high_start - 20.0 or sr < tunnel.station_low_end + 20.0:
				amb = AMBIENT_GARE_WEB
		# la nuit, dans une gare ou un véhicule de remontée (abri à l'air libre) : plus la lumière grise du jour, une
		# lumière intérieure chaude et plus basse (retour d'essai PWA du 19/11/2026 : « tout est blanc blafard »).
		# Tunnels et gares souterraines (Perce-Neige, Funival) : leur éclairage propre, le même à toute heure.
		var ecl: float = float(etat_jour.get("eclairage", 0.0))
		lieu_lumiere = _lieu_lumiere(_soleil_skieur)
		# (souterrain : l'éclairage propre du lieu, même si le skieur est dehors ailleurs — caméra détachée)
		if lieu_lumiere == 2 and mode_skieur:
			amb = AMBIENT_ON if tunnel_lights_on else AMBIENT_OFF
		var coul: Color = _ambiance_base()
		# salle et tube du Funival : néons, la même lumière jour et nuit (avant, le soleil du dehors y entrait le jour)
		if mode_skieur and camera_souterrain_funival():
			amb = AMBIENT_FUNI_SOUS
			coul = AMBIANCE_NEONS
		if lieu_lumiere == 1 and ecl > 0.0:
			# (dans une cabine fermée, la lumière vient de son plafonnier : plus forte ; la PWA n'a que l'ambiante)
			var a_nuit: float = AMBIENT_ABRI_NUIT * (9.0 if cabine_du_skieur() != null else 1.3) if _compat \
				else AMBIENT_ABRI_NUIT * (3.0 if cabine_du_skieur() != null else 1.2)
			amb = lerpf(amb, a_nuit, ecl)
			coul = coul.lerp(AMBIANCE_ABRI_WEB if _compat else AMBIANCE_ABRI, ecl)
		if not _env.ambient_light_color.is_equal_approx(coul):
			_env.ambient_light_color = coul
		_env.ambient_light_energy = move_toward(_env.ambient_light_energy, amb, delta * 1.5)
	if machine_room != null and cabin != null:
		# panorama photographié depuis la gare : vu des baies de la gare et
		# de la salle des machines seulement ; la vue extérieure a le relief
		machine_room.set_exterieur_lointain(false)
		var cam_e: Camera3D = get_viewport().get_camera_3d()
		var d_hall: float = machine_room.distance_au_hall(cam_e.global_position) \
			if cam_e != null else INF
		machine_room.set_exterieur_visible(cabin.view_mode != Cabin.ViewMode.EXTERIOR
			and not mode_skieur
			and (d_hall < 150.0 or (cabin.view_mode == Cabin.ViewMode.FPV and d_hall < 450.0)))
	if _skieur_en_attente and collisions != null:
		# (domaine et remontées se posent sur plusieurs images : on entre quand tout est là)
		if collisions.pret and domaine != null and domaine.pret and remontees != null and remontees.pret and skieur != null:
			_entrer_skieur()
		else:
			# pendant la préparation des collisions, une chose par image : posés
			# à l'entrée, domaine, remontées et skieur faisaient une image de
			# 450 ms sur le PC (relevés du 28/10/2026)
			if domaine == null:
				_poser_domaine()
			elif remontees == null:
				_poser_remontees()
			elif skieur == null:
				_creer_skieur()
			_t_skieur_prep_msg += delta
			if _t_skieur_prep_msg >= 1.0:
				_t_skieur_prep_msg = 0.0
				_skieur_prep("Préparation du décor du skieur… %d %% (%d s)" % [
					int(collisions.progres() * 100.0), (Time.get_ticks_msec() - _t_skieur_attente) / 1000])
	if mode_skieur:
		_maj_skieur()
		_maj_prechauffe()
	elif skieur_auto != null and skieur != null and skieur.actif:
		_maj_skieur()        # BOUCLE en coulisse : le skieur vit, l'exploitation l'attend
	# numéros des supports : rétroréfléchissants dans les phares (vue cabine)
	if track != null and cabin != null:
		track.set_retro(cabin.head_glow() if cabin.view_mode == Cabin.ViewMode.FPV else 0.0)
	# Rotation des roues motrices et défilement du câble de la salle. Le sens
	# de référence est celui de la rame 1 (son brin entre sur la roue aval
	# quand elle monte) : si l'on conduit la rame 2, la rame 1 descend.
	# Câble rompu : la machinerie freine jusqu'à l'arrêt (update_machine).
	physics.update_machine(track != null and track.driver_is_rame2, delta)
	machine_room.update_rotation(physics.machine_v, delta)
	# … et son câble se détend avec celui du tunnel (retombe sous les roues)
	machine_room.set_cable_slack(track.cable_slack())

	# Sync du plafond de vitesse imposé par la panne courante (s'il y en a une)
	if fault_manager != null:
		physics.speed_cap_external = fault_manager.get_speed_cap()

	# Annonces vocales + log : skip en mode client (Python s'en occupe)
	if not client_mode:
		_update_announcement_triggers()


func _update_announcement_triggers() -> void:
	if announcements == null:
		return

	# Annonce « fermeture des portes » au DÉBUT de la séquence de départ
	# (phase 1 : annonce seule, portes encore ouvertes — la fermeture et
	# le buzzer suivent, chacun son tour).
	if physics.announce_phase_remaining > 0.0 and _prev_announce_remaining <= 0.0:
		announcements.queue("doors_close")
	_prev_announce_remaining = physics.announce_phase_remaining

	# Trip vient de démarrer (départ) → log + arme l'annonce d'approche
	if physics.trip_started and not _prev_trip_started:
		_welcome_played = false
		if exploitation_log != null:
			exploitation_log.start_trip(physics.direction)

	# Trip vient de se terminer (arrivée) → log
	if physics.finished and not _prev_finished:
		if exploitation_log != null:
			exploitation_log.end_trip(true)
	_prev_finished = physics.finished

	# Update des max du voyage en cours chaque frame
	if exploitation_log != null:
		exploitation_log.update_extremes()

	# Détecte nouvelle panne déclenchée pour la logger
	if fault_manager != null:
		var fid: String = fault_manager.get_active_id()
		if fid != "" and fid != _prev_fault_id and exploitation_log != null:
			exploitation_log.record_fault(fid)
		_prev_fault_id = fid

	# Portes viennent de s'ouvrir → annonce "sortie des passagers" (arrivée gare).
	# DÉSACTIVÉ (retour d'essai 2026-07-12) : les portes ne s'ouvrent qu'au
	# demi-tour automatique du terminus, donc cette annonce partait
	# systématiquement « juste après le demi-tour » — l'utilisateur l'entendait comme
	# une annonce de panne intempestive. Elle reste diffusable À LA DEMANDE
	# via le bouton ANNONCES (menu tactile). Repasser AUTO_EXIT_ANNOUNCE à
	# true pour restaurer le comportement automatique.
	if AUTO_EXIT_ANNOUNCE and physics.doors_open and not _prev_doors_open:
		# Choix de l'annonce selon où on est arrivé
		if physics.s >= PNConstants.STOP_S - 5.0:
			# Arrivée Grande Motte (haut)
			announcements.queue("exit_upstream")
		elif physics.s <= PNConstants.START_S + 5.0:
			# Arrivée Val Claret (bas)
			announcements.queue("exit_downstream")
		else:
			announcements.queue("exit_left")
		_exit_announced_for_stop = true

	# Annonce « zone Grande Motte » (fichier 11) : comme dans la réalité et
	# le sim Python, elle passe en APPROCHE FINALE de la gare supérieure
	# (montée, à ANNONCE_ARRIVEE_D m de l'arrêt), une fois par trajet.
	# Retour d'essai Android 2026-07 : l'ancienne version la jouait à
	# l'allumage à quai puis TOUTES LES 30 s → annonce fantôme au boot.
	# RÉACTIVÉE (retour d'utilisateur 2026-07-24) : c'est LA bonne annonce d'accueil ; le
	# charabia « please do not leave… » venait d'une autre source
	# (ambiance de quai contaminée, corrigée) — approche finale gare haute,
	# une fois par trajet. Diffusable aussi via le bouton ANNONCES.
	# 🔴 06/10/2026 : 54,24 s d'annonce, rampement réduit à 35 m (≈ 49 s) →
	# coupée par l'arrêt ; déclenchée à ANNONCE_ARRIVEE_D de l'arrêt quelle
	# que soit la vitesse, elle finit 3 s avant (annonce_arrivee.sage).
	# … sur la rame qui MONTE, pilotée ou d'en face (retour d'utilisateur, 12/10/2026 :
	# « quand il est passager, on n'entend pas l'annonce d'accueil à
	# l'arrivée en haut » — dans la rame d'en face qui montait, elle ne
	# partait jamais) ; pas pour le skieur qui descend dans l'autre
	var s_montante: float = physics.s if physics.direction > 0 else physics.ghost_s_render()
	var d_arret: float = PNConstants.STOP_S - s_montante
	var skieur_descend: bool = mode_skieur and skieur != null and skieur.support != null \
		and _rame_du_skieur() != null \
		and _rame_du_skieur() != (cabin if physics.direction > 0 else cabin_ghost)
	# (en conduite, seulement dans la rame pilotée qui monte)
	var ecoute_montante: bool = physics.direction > 0 or (mode_skieur and skieur != null
		and skieur.support != null and _rame_du_skieur() == cabin_ghost)
	if (physics.trip_started and not _welcome_played and not skieur_descend and ecoute_montante
			and d_arret > 0.0 and d_arret <= PNConstants.ANNONCE_ARRIVEE_D):
		announcements.queue("welcome")
		_welcome_played = true

	# Reset du flag exit_announced quand on quitte la station
	if not physics.doors_open and _exit_announced_for_stop:
		_exit_announced_for_stop = false

	# Sauvegarde l'état pour la frame suivante
	_prev_doors_open = physics.doors_open
	_prev_trip_started = physics.trip_started
	_prev_direction = physics.direction


func _handle_continuous_input(delta: float) -> void:
	if mode_skieur:
		# le clavier fait marcher le skieur (ZQSD, flèches, Maj) : rien de
		# la conduite ; V bascule 1re / 3e personne
		if Input.is_action_just_pressed("toggle_view") and commandes_skieur != null:
			commandes_skieur.basculer_vue()
		if Input.is_action_just_pressed("pause"):
			_paused = not _paused
		return
	if Input.is_action_pressed("speed_up"):
		physics.speed_cmd = clampf(physics.speed_cmd + speed_cmd_rate * delta, 0.0, 1.0)
	if Input.is_action_pressed("speed_down"):
		physics.speed_cmd = clampf(physics.speed_cmd - speed_cmd_rate * delta, 0.0, 1.0)

	# Frein service : tant que bouton enfoncé. On lève le flag
	# manual_brake_held → le régulateur coupe le couple et met le frein à
	# fond (il ne tire plus contre le frein). Le relâchement rend la main
	# au régulateur (qui redescend brake). Comme le PC (:8499), le frein
	# tenu ABAISSE aussi la consigne (0,8/s) : relâché, la rame ne
	# réaccélère plus toute seule vers la consigne d'avant (audit
	# 07/10/2026 : FREIN 5 s à 12 m/s → 7 m/s, puis retour à 12 tout seul).
	physics.manual_brake_held = Input.is_action_pressed("brake")
	if physics.manual_brake_held:
		physics.speed_cmd = maxf(0.0, physics.speed_cmd - 0.8 * delta)

	# Urgence : latch sur press
	if Input.is_action_just_pressed("emergency"):
		physics.emergency = true
		physics.speed_cmd = 0.0

	if Input.is_action_just_pressed("toggle_headlights"):
		physics.lights_head = not physics.lights_head
		cabin.set_headlights(physics.lights_head)
		print("[Headlights] %s" % ["ON" if physics.lights_head else "OFF"])

	if Input.is_action_just_pressed("ready_depart"):
		if physics.arret_elec:
			_flash("Arrêt électrique engagé : le relâcher d'abord")
		elif physics.emergency and not (fault_manager != null
				and fault_manager.is_active_catastrophic()):
			# urgence relâchée par PRÊT/DÉPART — sauf voyage terminé par
			# une panne catastrophique (seul R relance, comme le PC)
			physics.release_emergency()
			print("[Emergency released]")
		elif not physics.trip_started:
			# Séquence réelle : annonce, portes, confirmation de l'autre
			# rame puis buzzer 6-8 s, la traction ne colle qu'à la fin.
			# Refus (urgence, panne catastrophique, défaut porte, consigne
			# à 0…) affiché au HUD, comme les messages du PC.
			var refus: String = physics.request_depart()
			if refus != "":
				_flash(refus)
			else:
				print("[Departure sequence] portes puis buzzer")

	if Input.is_action_just_pressed("pause"):
		_paused = not _paused
		print("[Paused] %s" % _paused)

	if Input.is_action_just_pressed("toggle_view"):
		cabin.toggle_view()
		_orbit_touches.clear()   # plus de doigt fantôme d'une vue à l'autre
		_orbit_pinch_dist = 0.0


# Caméra orbitale (vue extérieure) : suivi des doigts pour le pincement.
var _orbit_touches: Dictionary = {}
var _orbit_pinch_dist: float = 0.0


# Pupitre de la vue cabine (06/10/2026, « faudrait pouvoir appuyer sur ces
# boutons ») : clic gauche ou doigt (émulé en souris) sur une commande. En
# _unhandled_input : les boutons tactiles de l'écran passent avant.
var _commande_tenue: String = ""


func _pupitre_clic(pos: Vector2, enfonce: bool) -> bool:
	if not enfonce:
		if _commande_tenue == "":
			return false
		_commande_pupitre(_commande_tenue, false)
		_commande_tenue = ""
		return true
	if cabin == null or cabin.view_mode != Cabin.ViewMode.FPV:
		return false
	var nom: String = cabin.pupitre_commande_sous(pos)
	if nom == "":
		return false
	if _commande_tenue != "":
		_commande_pupitre(_commande_tenue, false)
	_commande_tenue = nom
	_commande_pupitre(nom, true)
	return true


## Touches que la vue 3D embarquée passe au PC (tout sauf F9 = skieur et
## O = vue, gérées ici) : lettres, chiffres, flèches, espace, F1–F8.
func _relayer_touche_pc(event: InputEventKey) -> bool:
	var kc: int = event.keycode
	if kc == KEY_F9 or kc == KEY_O:
		return false
	var nom: String = ""
	if (kc >= KEY_A and kc <= KEY_Z) or (kc >= KEY_0 and kc <= KEY_9):
		nom = OS.get_keycode_string(kc)
	elif kc >= KEY_F1 and kc <= KEY_F8:
		nom = OS.get_keycode_string(kc)
	elif kc in [KEY_F11, KEY_F12, KEY_TAB]:
		# plein écran (F11), vue 3D plein cadre (F12), pupitre en surimpression (Tab) : aussi en conduite, le clavier
		# étant dans la fenêtre 3D (retour d'utilisateur du 19/11/2026 : « le plein écran marche en skieur, pas en
		# conduite du Perce-Neige »)
		nom = {KEY_F11: "F11", KEY_F12: "F12", KEY_TAB: "Tab"}[kc]
	else:
		nom = {KEY_UP: "Up", KEY_DOWN: "Down", KEY_LEFT: "Left", KEY_RIGHT: "Right",
			KEY_SPACE: "Space", KEY_SHIFT: "Shift", KEY_PLUS: "Plus",
			KEY_MINUS: "Minus", KEY_EQUAL: "Equal"}.get(kc, "")
	if nom == "":
		return false
	if state_receiver != null:
		state_receiver.envoyer({"cle": nom, "enfonce": event.pressed})
	return true


## Action d'une commande du pupitre. Embarqué dans le PC (client_mode), la
## rame est pilotée par le PC : seul le geste est montré.
func _commande_pupitre(nom: String, enfonce: bool) -> void:
	if nom == "marche" and enfonce and not client_mode and physics != null \
			and cabin.pupitre_en_marche() and absf(physics.v) > 0.05:
		_flash("Commutateur général : rame en marche")
		return
	cabin.pupitre_appuyer(nom, enfonce)
	if client_mode:
		# embarqué dans le PC : c'est le PC qui pilote la rame, on lui
		# transmet l'appui (« sur le PC les boutons marchent mais il ne se
		# passe rien ensuite », retour d'utilisateur, 07/10/2026) ; clé EN MARCHE sur
		# arrêt : MONTÉE refusée, comme dans la PWA
		var refuse: bool = nom == "montee" and enfonce and not cabin.pupitre_en_marche()
		if state_receiver != null and not refuse:
			state_receiver.envoyer({"pupitre": nom, "enfonce": enfonce})
		return
	if physics == null:
		return
	if nom == "klaxon":
		physics.horn = enfonce
		if audio != null:
			audio.set_horn(enfonce)
		return
	if nom == "rouge_1":
		# URGENCE (gros coup-de-poing) : comme E-STOP ; un nouvel appui le
		# déverrouille
		if enfonce:
			if physics.emergency:
				physics.release_emergency()
			else:
				Input.action_press("emergency")
		else:
			Input.action_release("emergency")
		return
	if nom == "rouge_2":
		# ARRÊT ÉLEC (petit coup-de-poing) : arrêt de service verrouillé,
		# un nouvel appui le relâche
		if enfonce:
			physics.arret_elec = not physics.arret_elec
			_flash("Arrêt électrique engagé" if physics.arret_elec else "Arrêt électrique relâché")
		return
	if nom.begins_with("vite_"):
		# sélecteur −VITE/+VITE : comme les boutons de consigne, tant qu'on
		# le tient
		var action: String = "speed_down" if nom == "vite_moins" else "speed_up"
		if enfonce:
			Input.action_press(action)
		else:
			Input.action_release(action)
		return
	if nom == "montee":
		# MONTÉE = « on est prêt » : comme le bouton PRÊT/DÉPART (relâche
		# l'urgence, sinon lance la séquence de départ) ; allume PRÊT
		if enfonce and not cabin.pupitre_en_marche():
			_flash("Commutateur général sur arrêt")
			return
		if enfonce and physics.arret_elec:
			_flash("Arrêt électrique engagé : le relâcher d'abord")
			return
		if enfonce:
			Input.action_press("ready_depart")
		else:
			Input.action_release("ready_depart")
		return
	if not enfonce:
		return
	match nom:
		# PORTES 1 à 6 = côté gauche en regardant vers le haut (bit 0),
		# 7 à 12 = côté droit (bit 1) — chaque groupe ne commande que son
		# côté ; le dernier côté fermé lance la vraie séquence de fermeture
		"ouverture_0", "ouverture_1":
			var bit: int = 1 << int(nom.right(1))
			if not physics.doors_open:
				physics.portes_cotes = bit
				toggle_doors()
			elif physics.announce_phase_remaining <= 0.0 \
					and physics.door_phase_remaining <= 0.0:
				physics.portes_cotes |= bit
		"fermeture_0", "fermeture_1":
			var bit: int = 1 << int(nom.right(1))
			if physics.doors_open and (physics.portes_cotes & bit) != 0:
				if physics.portes_cotes == bit:
					toggle_doors()
				else:
					physics.portes_cotes &= ~bit
		"cabine", "compartiment":
			toggle_cabin_lights()


## Fenêtre fermée : les fils de construction cessent d'attendre des images qui ne viendront plus.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		LigneRemontee.fermeture = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if _pupitre_clic(event.position, event.pressed):
			get_viewport().set_input_as_handled()
			return
	# Vue 3D du PC, hors skieur : c'est le PC qui conduit. Le clavier reste
	# souvent dans la fenêtre 3D (clic pour regarder en mode skieur) : toutes
	# les touches de conduite lui sont passées, appui ET relâché (retour d'utilisateur,
	# 09/10/2026 : « je repasse en mode conduite en exploitation auto, tout
	# est figé, je ne peux pas couper l'exploitation auto ni klaxonner ni
	# allumer les phares » — seules J et C passaient).
	if client_mode and not mode_skieur and event is InputEventKey and not event.echo \
			and _relayer_touche_pc(event):
		get_viewport().set_input_as_handled()
		return
	# Skieur dans la vue 3D du PC (le clavier est dans la fenêtre 3D) : les touches de l'écran du PC lui reviennent —
	# Tab replie le pupitre en surimpression, F12 / F11 / Échap règlent le plein écran (15/11/2026)
	if client_mode and mode_skieur and event is InputEventKey and not event.echo and state_receiver != null:
		var nom_ecran: String = {KEY_TAB: "Tab", KEY_F12: "F12", KEY_F11: "F11", KEY_ESCAPE: "Escape"}.get(
			(event as InputEventKey).keycode, "")
		if nom_ecran != "":
			state_receiver.envoyer({"cle": nom_ecran, "enfonce": event.pressed})
			get_viewport().set_input_as_handled()
			return
	# heure de jeu : Page haut / Page bas (19/11/2026)
	if event is InputEventKey and event.pressed and not event.echo \
			and ((event as InputEventKey).keycode == KEY_PAGEUP or (event as InputEventKey).keycode == KEY_PAGEDOWN):
		decaler_heure(3600.0 if (event as InputEventKey).keycode == KEY_PAGEUP else -3600.0)
		get_viewport().set_input_as_handled()
		return
	# Pannes + auto-exploitation + inversion de sens
	if event is InputEventKey and event.pressed and not event.echo:
		# K dans la PWA ; F9 dans la vue 3D du PC (K y est le klaxon)
		# F9 partout ; K aussi dans la PWA pour ENTRER en skieur (en skieur, K est le klaxon du véhicule où l'on est)
		if event.keycode == KEY_F9 or (not client_mode and not mode_skieur and event.keycode == KEY_K):
			basculer_skieur()
			return
		if mode_skieur and event.keycode == KEY_E:
			agir()
			return
		if mode_skieur and event.keycode == KEY_M and commandes_skieur != null:
			commandes_skieur.basculer_carte()       # M : carte, comme dans les jeux
			return
		if mode_skieur and event.keycode in [KEY_H, KEY_C, KEY_K]:
			commande_vehicule({KEY_H: "phares", KEY_C: "eclairage", KEY_K: "klaxon"}[event.keycode])
			return
		if mode_skieur and event.keycode == KEY_G:
			basculer_echelle()
			return
		if event.keycode == KEY_F10 and perf_manager != null:
			perf_manager.releve()
			return
		# X = exploitation auto partout, comme sur le PC ; B = BOUCLE du skieur
		# (retour d'utilisateur, 09/10/2026 : « il y a un problème entre la touche X et le
		# bouton EXPLOIT. du mode skieur » — X lançait la boucle)
		if mode_skieur and event.keycode == KEY_X:
			var actif: bool = _exploitation_pc if client_mode else (auto_operator != null and auto_operator.enabled)
			basculer_exploitation(not actif)
			return
		if mode_skieur and event.keycode == KEY_B:
			basculer_skieur_auto()
			return
		# zoom de la carte des pistes (à ski)
		if mode_skieur and commandes_skieur != null and commandes_skieur.carte != null \
				and commandes_skieur.carte.visible and event.keycode in [KEY_PLUS, KEY_KP_ADD, KEY_EQUAL, KEY_MINUS, KEY_KP_SUBTRACT]:
			commandes_skieur.carte.zoomer(1.4 if event.keycode in [KEY_PLUS, KEY_KP_ADD, KEY_EQUAL] else 1.0 / 1.4)
			return
		if mode_skieur and event.keycode == KEY_T:     # T : vues de la remontée où l'on est
			basculer_vue_ligne()
			return
		if mode_skieur and event.keycode == KEY_U:     # U : issUe de secours (I = inverser le sens)
			evacuer()
			return
		# R : nouveau voyage après un accident, aussi en skieur (retour d'utilisateur,
		# 09/10/2026 : « il faut quitter le mode skieur pour appuyer dessus ») ;
		# vue 3D du PC : c'est le PC qui relance
		if mode_skieur and event.keycode == KEY_R and client_mode:
			if state_receiver != null:
				state_receiver.envoyer({"cle": "R", "enfonce": true})
				state_receiver.envoyer({"cle": "R", "enfonce": false})
			return
		if mode_skieur and not (event.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_J, KEY_C, KEY_R]):
			return                # les lettres font marcher le skieur
		if event.keycode == KEY_F1 and fault_manager != null:
			fault_manager.trigger_random()
		elif event.keycode == KEY_F2 and fault_manager != null:
			fault_manager.clear_active()
		elif event.keycode == KEY_F3 and auto_operator != null:
			auto_operator.toggle()
		elif event.keycode == KEY_I:
			do_reverse()
		elif event.keycode == KEY_D:
			toggle_doors()
		elif event.keycode == KEY_M:
			# Rotation des modes, comme la touche M du PC.
			var order: Array = ["normal", "challenge", "panne"]
			var idx: int = order.find(run_mode)
			set_run_mode(order[(maxi(idx, 0) + 1) % order.size()])
			print("[Mode] %s" % run_mode)
		elif event.keycode == KEY_F and run_mode == "panne" \
				and fault_picker != null:
			fault_picker.toggle()
		elif event.keycode == KEY_R:
			# Nouveau voyage — UNIQUEMENT quand le service est terminé :
			# après une collision (mode Défi) ou une panne catastrophique.
			# Sinon un R malencontreux annulerait un trajet en cours.
			if physics.crashed or (fault_manager != null
					and fault_manager.is_active_catastrophic()):
				restart_trip()
			else:
				print("[R] ignoré — trajet en cours (R sert après une collision "
					+ "ou une panne catastrophique)")
		elif event.keycode == KEY_J or event.keycode == KEY_C:
			# vue 3D du PC : c'est le PC qui tient ces états (le paquet suivant
			# écraserait une bascule locale) → on lui passe la touche
			if client_mode:
				if state_receiver != null:
					state_receiver.envoyer({"touche": "J" if event.keycode == KEY_J else "C"})
			elif event.keycode == KEY_J:
				toggle_tunnel_lights()
			else:
				toggle_cabin_lights()
		elif event.keycode == KEY_O and cabin != null:
			# Cycle cabine → extérieure → salle des machines (aussi piloté
			# par la touche O du sim PC via le state dict "view3d").
			cabin.toggle_view()
		_orbit_touches.clear()   # plus de doigt fantôme d'une vue à l'autre
		_orbit_pinch_dist = 0.0


# --- Caméra orbitale : drag 1 doigt = angle, pincement = zoom, clic
# gauche maintenu = angle, molette = zoom. Dans _input (PAS
# _unhandled_input) : priorité maximale, aucun Control ne peut avaler le
# geste (retour d'essai Safari 2026-07-24 : « marche pas dans la PWA »).
# Actif uniquement en vue EXTÉRIEURE ; les taps sur les boutons tactiles
# restent fonctionnels (on ne consomme pas l'événement).
func _input(event: InputEvent) -> void:
	if cabin == null:
		return
	# 🔴 Le suivi des doigts se fait dans TOUS les modes de vue. Un doigt posé
	# en vue extérieure et relâché en vue cabine — le bouton VUE lui-même,
	# qui bascule sur l'appui — restait mémorisé : le drag suivant passait
	# pour un pincement à deux doigts et ne tournait plus rien (« en gare ça
	# tourne, en ligne plus possible », retour 2026-09-26).
	if event is InputEventScreenTouch:
		if event.pressed:
			_orbit_touches[event.index] = event.position
		else:
			_orbit_touches.erase(event.index)
		_orbit_pinch_dist = 0.0
		return
	var mr_view: bool = cabin.view_mode == cabin.ViewMode.MACHINES \
		and cabin.camera_machines != null
	if cabin.view_mode == cabin.ViewMode.FPV and not mode_skieur:
		# loupe sur le pupitre : molette ou pincement (cf. Cabin.loupe)
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				cabin.loupe_molette(1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				cabin.loupe_molette(-1)
		elif event is InputEventMagnifyGesture:
			cabin.loupe_molette(1 if event.factor > 1.0 else -1)
		return
	if cabin.view_mode != cabin.ViewMode.EXTERIOR and not mr_view:
		return
	if event is InputEventScreenDrag:
		_orbit_touches[event.index] = event.position
		if _orbit_touches.size() == 1:
			_view_rotate(mr_view, event.relative.x, event.relative.y)
		elif _orbit_touches.size() >= 2:
			var pts: Array = _orbit_touches.values()
			var d: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _orbit_pinch_dist > 1.0 and d > 1.0:
				_view_zoom(mr_view, _orbit_pinch_dist / d)
			_orbit_pinch_dist = d
			# salle des machines : deux doigts qui glissent ensemble =
			# déplacer le point visé (chaque doigt compte pour moitié)
			if mr_view:
				cabin.camera_machines.pan_by(event.relative.x * 0.5, event.relative.y * 0.5)
	elif event is InputEventMagnifyGesture:
		# Safari/iPadOS et trackpads livrent parfois le pincement en
		# geste de magnification plutôt qu'en deux ScreenTouch.
		_view_zoom(mr_view, 1.0 / maxf(event.factor, 0.01))
	elif event is InputEventPanGesture:
		_view_rotate(mr_view, event.delta.x * 2.0, event.delta.y * 2.0)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_view_zoom(mr_view, 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_view_zoom(mr_view, 1.1)
	elif event is InputEventMouseMotion and _orbit_touches.is_empty():
		# Souris réelle uniquement : sur tactile, Godot émet AUSSI des
		# événements souris émulés — le dict de touches actives les
		# neutralise (pas de double rotation).
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_view_rotate(mr_view, event.relative.x, event.relative.y)
		elif mr_view and event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			cabin.camera_machines.pan_by(event.relative.x, event.relative.y)


func _view_rotate(mr_view: bool, dx: float, dy: float) -> void:
	if mr_view:
		cabin.camera_machines.rotate_by(dx, dy)
	else:
		cabin.orbit_rotate(dx, dy)


func _view_zoom(mr_view: bool, factor: float) -> void:
	if mr_view:
		cabin.camera_machines.zoom(factor)
	else:
		cabin.orbit_zoom(factor)


# Inversion du sens de marche (touche I / bouton INVERSER) — cas d'usage :
# panne en plein tunnel, on fait demi-tour pour revenir à la gare. Comme le
# PC : arrêt total requis, annonce « retour en gare », puis PRÊT/DÉPART
# relance (sans buzzer en tunnel). En mode AUTO, l'automate se recale et
# relance le départ tout seul.
## Portes à la demande (bouton PORTES / touche D). Refus affiché au HUD.
func toggle_doors() -> void:
	if client_mode or physics == null:
		return
	var ouvrait: bool = not physics.doors_open
	var v0: float = absf(physics.v)
	var msg: String = physics.toggle_doors()
	# Défi : ouverture en pleine voie, en roulant — une pique (09/10/2026)
	if msg == "" and ouvrait and physics.doors_open and v0 >= 2.0 \
			and physics.challenge_mode and not physics.at_station() and PNQuips.libre():
		_flash(PNQuips.pique("OUVERTURE_EN_LIGNE", challenge.lang if challenge != null else "fr"))
	if msg != "":
		print("[Portes] " + msg)
		_flash(msg)


func _flash(msg: String) -> void:
	if hud != null and hud.has_method("flash"):
		hud.flash(msg)


func do_reverse() -> void:
	if client_mode or physics == null:
		return
	var en_gare: bool = physics.at_station()
	if not physics.reverse_trip():
		print("[Reverse] refusé — rame pas à l'arrêt (v=%.2f m/s)" % physics.v)
		return
	# « Retour en gare » : SEULEMENT en plein tunnel (situation anormale),
	# comme le PC (reverse_trip : « reversing at a terminus is the normal
	# turnaround and silently flips the direction ») — retour d'un utilisateur du
	# 07/10/2026 : « quand j'inverse en gare après un trajet normal, j'ai
	# l'annonce anormale »
	if announcements != null:
		announcements.stop_all()
		if not en_gare:
			announcements.play_now("return_station")
	if exploitation_log != null:
		exploitation_log.end_trip(false)
	# En Défi, le demi-tour vaut une remarque des passagers (port des
	# REVERSE_QUIPS du PC) — affichée dans le bandeau de résultat.
	if run_mode == "challenge" and challenge != null:
		challenge.result_lines = [PNQuips.pique("REVERSE", challenge.lang)]
		challenge.last_score = -1.0
		challenge.review = {}
		challenge.result_t = 6.0
		challenge.result_ready.emit({"quip_only": true})
	if auto_operator != null and auto_operator.enabled:
		auto_operator._enter_initial_state()


# --- Skieur jouable (07/10/2026) ---------------------------------------------------
# « un skieur capable de monter les escaliers des gares et de marcher à
# l'intérieur sans passer au travers du plancher, des murs, des portes ou du
# wagon, qui peut marcher dans le wagon, voyager dans le funiculaire et
# aller au poste de pilotage » (retour d'utilisateur). Bouton SKIEUR, touche K.

## Bascule conduite ↔ skieur. Dans la vue 3D du PC, c'est le PC qui décide
## (touche F9, bouton SKIEUR) : on le lui demande.
func basculer_skieur() -> void:
	if client_mode:
		if state_receiver != null:
			state_receiver.envoyer({"skieur_basculer": true})
		return
	if tunnel == null or cabin == null:
		return
	if mode_skieur:
		# la BOUCLE continue en coulisse quand on quitte la vue skieur pour
		# changer de vue (retour d'utilisateur, 09/10/2026 : « le mode boucle se désactive si
		# je quitte le mode skieur afin de changer de vue, il ne faudrait pas »)
		_sortir_skieur(skieur_auto != null)
	else:
		_entrer_skieur()


## Exploitation automatique depuis le HUD du skieur (retour d'utilisateur, 07/10/2026 :
## « rajoute la possibilité d'activer / désactiver le mode auto même en mode
## skieur ») : sur la version Web l'automate local, sur le PC la touche X du
## PC (c'est lui qui tient l'exploitation).
func basculer_exploitation(on: bool) -> void:
	if client_mode:
		if state_receiver != null and on != _exploitation_pc:
			state_receiver.envoyer({"touche": "X"})
		return
	if auto_operator != null and auto_operator.enabled != on and run_mode == "normal":
		auto_operator.toggle()


## AUTO du skieur (bouton AUTO, touche X) : la boucle complète toute seule.
func basculer_skieur_auto() -> void:
	if skieur == null or not mode_skieur or domaine == null:
		return
	if skieur_auto == null:
		# la boucle a besoin du funiculaire en exploitation automatique :
		# c'est le seul cas où le skieur l'enclenche lui-même
		if client_mode:
			if state_receiver != null and not _exploitation_pc:
				state_receiver.envoyer({"touche": "X"})
		elif auto_operator != null and not auto_operator.enabled:
			auto_operator.toggle()
		skieur_auto = SkieurAuto.new()
		skieur_auto.demarrer(self)
		commandes_skieur.message("AUTO : il fait la boucle tout seul (AUTO pour reprendre la main)", 4.0)
	else:
		skieur_auto.arreter()
		skieur_auto = null
	commandes_skieur.set_auto(skieur_auto != null)


## « Aller à » depuis la carte des pistes (retour d'utilisateur, 22/10/2026 : « mais
## j'y vais comment, à ces deux remontées de démo ? ») : le skieur est posé
## sur la neige à côté de la gare aval de la ligne, tourné vers l'amont.
func aller_a_remontee(lg: LigneRemontee) -> void:
	if skieur == null or not mode_skieur or lg == null:
		return
	# tronçon haut d'un appareil jumelé (Fresse) : on embarque en bas (Bollin)
	if lg.role == "haut" and lg.jumelee != null:
		lg = lg.jumelee
	if skieur_auto != null:
		skieur_auto.arreter()
		skieur_auto = null
		commandes_skieur.set_auto(false)
	# tiré par une perche ou assis : on descend d'abord (sinon la perche le
	# gardait — banc du 24/10/2026)
	if remontees != null:
		remontees.quitter()
	var xf: Transform3D = lg.global_transform
	var cote: float = signf(lg._x_brin(true))
	# télécabine à chalet de gare (GareCarenage.emprise_batiment, côté embarquement) : déposé de l'autre côté du quai
	# — de ce côté, la dépose tombait 0,95 m dans le chalet, et le rayon de dépose le posait sur son toit (chute de
	# 4 m au départ de Solaise, sonde de parcours du 16/11/2026)
	if lg.famille.begins_with("cabine") and lg.style_gare() != "bmf" and not lg.vaetvient():
		cote = -cote
	# (téléski : plus à l'écart de la trace, sinon la perche suivante
	# l'emmène aussitôt déposé)
	var ecart: float = 7.0 if lg.teleski() else 3.5
	var p: Vector3 = xf * Vector3(cote * (lg.voie * 0.5 + ecart), 0.0, 6.0)
	if lg.teleski():
		# téléski : au bout du couloir de départ, derrière le tapis (à côté de
		# la gare, on tombait dans la tour du téléski voisin — Signal 1 et 2)
		var qd: Vector3 = lg.point_depart_teleski() if not lg._zones.is_empty() \
			else Vector3(lg._x_brin(true), 0.0, LigneRemontee.l_gare_pour(lg.famille))
		# (TKD : la file d'attente est à côté de l'axe du départ, sous lequel pend le magasin des perches)
		var dx_file: float = signf(qd.x) * (TeleskiGare.DECALE_FILE_TKD + 1.0) if lg.famille == "perche_debrayable" else 0.0
		p = xf * Vector3(qd.x + dx_file, 0.0, qd.z + 11.0)
	p.y = relief.hauteur_sol(p.x, p.z) + 0.1
	var amont: Vector3 = -xf.basis.z
	# collisions du relief autour du point d'arrivée (elles se construisent à
	# la demande), et sol « sûr » mis à jour : sinon le rattrapage de chute le
	# renvoyait 3 s plus tard à son ancien dernier sol
	if collisions != null:
		collisions.assurer_autour(p)
	skieur.activer(p, atan2(-amont.x, -amont.z))
	# déposé à pied, skis à l'épaule : chaussé sur une pente, il glissait
	# loin de la gare (on rechausse d'office au portillon ou au tapis du téléski)
	if skieur.chausse:
		skieur.basculer_ski()
	skieur.support = null
	skieur.refuge = p
	skieur.dernier_sol = p
	commandes_skieur.message("Au pied de : %s" % lg.nom_ligne, 4.0)
	# la gare se construit à l'approche : une fois prête, il est posé sur son
	# quai (le terrassement domine souvent le relief — il était dedans)
	_depose_remontee = lg
	_derniere_depose = lg
	_point_depose = p


var _depose_remontee: LigneRemontee = null


## Carte : un clic sur une gare du funiculaire y dépose le skieur, à pied (devant la gare aval, sur la terrasse de la
## gare amont). Avant, le clic prenait la remontée la plus proche (essai à l'écran du 05/12/2026).
func aller_a_gare_funiculaire(amont: bool) -> void:
	if skieur == null or not mode_skieur or station_halls == null:
		return
	var gare: Node = station_halls.gare_amont if amont else station_halls.gare_aval
	if gare == null:
		return
	if skieur_auto != null:
		skieur_auto.arreter()
		skieur_auto = null
		commandes_skieur.set_auto(false)
	if remontees != null:
		remontees.quitter()
	var dep: Array = gare.point_depart()
	var p: Vector3 = dep[0]
	if collisions != null:
		collisions.assurer_autour(p)
	skieur.activer(p, dep[1])
	if skieur.chausse:
		skieur.basculer_ski()
	skieur.support = null
	skieur.refuge = p
	skieur.dernier_sol = p
	commandes_skieur.message("Funiculaire : gare %s" % ("amont" if amont else "aval"), 4.0)


## Après aller_a_remontee : la ligne prête, le skieur passe sur la surface
## de la gare (quai, talus) s'il était sous elle.
func _poser_sur_gare() -> void:
	# quelques secondes après la dépose, les lignes VOISINES se construisent
	# à leur tour (talus d'une gare d'arrivée à côté du départ des Signal) :
	# pris dedans, le skieur ne touchait plus le sol — on le remonte dessus
	if _t_depose > 0.0 and skieur != null:
		_t_depose -= get_process_delta_time()
		# (seulement s'il ne touche plus le sol : le rayon part de 40 m au-dessus, et passer
		# sous un auvent dans ces 10 s le posait sur le toit, refuge compris)
		if skieur.support == null and not skieur.embarque and not skieur.is_on_floor():
			_remonter_skieur()
		# (les gares voisines viennent de se construire : l'une d'elles peut enfermer la caméra)
		if _t_depose <= 0.0:
			_assainir_depose()
			_regard_libre(true)
	var lg: LigneRemontee = _depose_remontee
	if lg == null or not is_instance_valid(lg) or not lg.pret or skieur == null:
		return
	_depose_remontee = null
	_t_depose = 10.0
	_remonter_skieur()
	_assainir_depose()
	_regard_libre()


var _t_depose: float = 0.0
var _derniere_depose: LigneRemontee = null
var _point_depose: Vector3 = Vector3.ZERO
## Au-delà de cette distance horizontale du point de dépose, le joueur a déjà marché : on ne l'écarte plus,
## on tourne seulement la caméra (sonde de parcours du 16/11/2026 : entré dans la gare de la Grande Motte
## dans les 10 s, il était écarté de 5 m à travers un mur, de 10 m au Fornet).
const REGARD_ECART_MAX: float = 2.0


## Après une dépose : la caméra, 5 m derrière le skieur, tombait dans le bâtiment de la gare, sans
## collision à cet endroit (écran tout gris ou brun à Tichot, aux Merles). On garde le premier des
## quatre regards dont la caméra et la vue sont hors des gares ; sinon, le moins gêné.
var _yaw_regard: float = INF


func _regard_libre(expiration: bool = false) -> void:
	var lg0: LigneRemontee = _derniere_depose if is_instance_valid(_derniere_depose) else null
	if skieur == null or remontees == null or skieur.embarque or skieur.support != null:
		return
	var boites: Array = []
	var p: Vector3 = skieur.global_position
	for e in remontees.lignes:
		var lg: LigneRemontee = e[0]
		if lg.pret and lg.visible and lg.global_position.distance_to(p) < 800.0:
			for nom in ["GareAval", "GareAmont"]:
				var g: Node = lg.get_node_or_null(nom)
				if g != null:
					_boites_sous(g, p, boites)
	# (à l'expiration des 10 s : si le joueur a tourné la vue depuis la dépose et qu'elle n'est pas dans un
	# bâtiment, on la lui laisse — elle était remise d'office, sa rotation annulée)
	if expiration and _yaw_regard != INF and absf(angle_difference(skieur.cam_yaw, _yaw_regard)) > 0.05 \
			and int(_note_regard(p, skieur.cam_yaw, boites)) < 100:
		return
	var r: Array = _meilleur_regard(p, boites)
	# (il a quitté le point de dépose : c'est lui qui marche, on ne le déplace plus)
	var base: Vector3 = _point_depose if _point_depose != Vector3.ZERO else p
	var parti: bool = Vector2(p.x - base.x, p.z - base.z).length() > REGARD_ECART_MAX
	# même le meilleur regard est dans un bâtiment : le skieur en est trop près, on l'écarte
	# (candidats comptés depuis le point de dépose, pas depuis là où il est arrivé)
	if int(r[1]) >= 100 and lg0 != null and not parti:
		var cote: Vector3 = lg0.global_transform.basis.x * signf(lg0._x_brin(true))
		for d in [5.0, 10.0, 15.0, 20.0]:
			var q: Vector3 = base + cote * float(d)
			q.y = relief.hauteur_sol(q.x, q.z) + 0.1
			var r2: Array = _meilleur_regard(q, boites)
			if int(r2[1]) < 100:
				skieur.global_position = q
				skieur.velocity = Vector3.ZERO
				skieur.refuge = q
				skieur.dernier_sol = q
				# (c'est désormais là qu'il a été déposé : à l'expiration des 10 s, l'écart se compte d'ici)
				_point_depose = q
				if collisions != null:
					collisions.assurer_autour(q)
				r = r2
				break
	skieur.cam_yaw = r[0]
	_yaw_regard = r[0]


## [regard, note] : 100 par boîte autour de la caméra, 1 par boîte sur la vue, à 8 et 16 m devant.
func _meilleur_regard(p: Vector3, boites: Array) -> Array:
	var meilleur: float = skieur.cam_yaw
	var mini_n: int = 1 << 30
	for da in [0.0, PI * 0.5, -PI * 0.5, PI]:
		var y: float = skieur.cam_yaw + da
		var n: int = _note_regard(p, y, boites)
		if n < mini_n:
			mini_n = n
			meilleur = y
		if n == 0:
			break
	return [meilleur, mini_n]


## Note d'un regard de cap y : 100 par boîte autour de la caméra, 1 par boîte sur la vue à 8 et 16 m devant.
func _note_regard(p: Vector3, y: float, boites: Array) -> int:
	var yeux: Vector3 = p + Vector3.UP * SkieurJoueur.Y_YEUX
	var ry: Basis = Basis(Vector3.UP, y)
	var q: Vector3 = yeux + ry * (Basis(Vector3.RIGHT, skieur.cam_pitch) * Vector3(0.0, 0.0, skieur.cam_dist))
	var devant1: Vector3 = yeux + ry * Vector3(0.0, 0.0, -8.0)
	var devant2: Vector3 = yeux + ry * Vector3(0.0, 0.0, -16.0)
	var n: int = 0
	for b in boites:
		var ab: AABB = b
		if ab.has_point(q):
			n += 100
		if ab.has_point(devant1):
			n += 1
		if ab.has_point(devant2):
			n += 1
	return n


func _boites_sous(n: Node, p: Vector3, o: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var ab: AABB = (n as Node3D).global_transform * (n as GeometryInstance3D).get_aabb()
		if ab.grow(40.0).has_point(p):
			o.append(ab.grow(0.3))
	for c in n.get_children():
		_boites_sous(c, p, o)


## Dernier contrôle d'une téléportation (retour d'utilisateur du 24/11/2026 : « quand je me téléporte, j'atterris
## souvent dans un mur ou sur un toit ») : la gare et ses voisines construites, si le skieur est DANS quelque chose
## (capsule en contact de tous côtés) ou PERCHÉ (plus de 2,5 m au-dessus du relief : toit, auvent, haut d'un mur), il
## est reposé à la place libre la plus proche, au niveau du sol (quai ou neige), dans 30 m.
const PERCHE_MAX: float = 2.5


func _assainir_depose() -> void:
	if skieur == null or relief == null or skieur.embarque or skieur.support != null:
		return
	var p: Vector3 = skieur.global_position
	# (il a déjà marché depuis la dépose — sur le pont du Funival, dans une gare en hauteur : c'est lui, on n'y touche pas)
	if _point_depose != Vector3.ZERO and Vector2(p.x - _point_depose.x, p.z - _point_depose.z).length() > REGARD_ECART_MAX:
		return
	var perche: bool = p.y - relief.hauteur_sol(p.x, p.z) > PERCHE_MAX
	var dedans: bool = skieur.enferme()
	if not perche and not dedans:
		return
	var q: Vector3 = skieur.place_au_sol(relief, PERCHE_MAX, 30.0)
	if q == Vector3.INF:
		return
	if collisions != null:
		collisions.assurer_autour(q)
	skieur.global_position = q
	skieur.velocity = Vector3.ZERO
	skieur.refuge = q
	skieur.dernier_sol = q
	_point_depose = q
	print("[Dépose] %s : reposé %.1f m plus loin, au sol" % ["perché" if perche else "dans un mur", Vector2(q.x - p.x, q.z - p.z).length()])


func _remonter_skieur() -> void:
	var p: Vector3 = skieur.global_position
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		p + Vector3(0, 40, 0), p + Vector3(0, -2, 0), CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
	# pas plus de 3 m au-dessus des pieds : au-delà, c'est un toit ou le dessus d'un mur, pas le sol sur lequel il
	# aurait dû être posé (posé sur le linteau d'une porte du Funival amont, 7 m plus haut, puis chute ; sur le toit
	# du chalet de Solaise — sonde de parcours du 16/11/2026). Le premier impact au-dessous de cette hauteur.
	if not hit.is_empty() and (hit["position"] as Vector3).y > p.y + 3.0:
		var rq2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			p + Vector3(0, 3.0, 0), p + Vector3(0, -2, 0), CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF)
		hit = get_world_3d().direct_space_state.intersect_ray(rq2)
	if not hit.is_empty() and (hit["position"] as Vector3).y > p.y + (0.15 if _depose_remontee == null else -0.05):
		var q: Vector3 = (hit["position"] as Vector3) + Vector3(0, 0.1, 0)
		skieur.global_position = q
		skieur.velocity = Vector3.ZERO
		skieur.refuge = q
		skieur.dernier_sol = q


## Chausser / déchausser (bouton CHAUSSER, touche E ; E du PC relayée).
## Échelle du pylône voisin (bouton GRIMPER, touche G), à pied : monte jusqu'en haut ;
## sur l'échelle, repart dans l'autre sens ; arrivé en bas, on lâche.
## E : AGIR, comme dans les jeux (24/11/2026) — l'action qui a un sens là où l'on est, dans l'ordre : lâcher la perche,
## prendre les commandes (Perce-Neige, va-et-vient), descendre à la corde, évacuer la rame, l'échelle, chausser.
## Les anciennes touches (G, U) restent.
func agir() -> void:
	if skieur == null or not mode_skieur:
		return
	if remontees != null and remontees.sur_perche():
		basculer_ski()
		return
	var cs: CommandesSkieur = commandes_skieur
	if cs != null and cs.pilotage_possible():
		piloter()
		return
	if remontees != null and remontees.corde_possible():
		remontees.descendre_corde()
		return
	if evacuation_possible():
		evacuer()
		return
	if skieur.sur_echelle() or (not skieur.chausse and remontees != null and not skieur.embarque
			and remontees.echelle_proche(skieur.global_position) != null):
		basculer_echelle()
		return
	basculer_ski()


## PILOTER : prendre les commandes — au poste du Perce-Neige, on s'y assoit et on conduit ; à bord d'un va-et-vient
## (Funival, téléphériques), son pupitre passe en manuel et s'ouvre (« S'ASSEOIR n'est pas clair », 24/11/2026).
func piloter() -> void:
	if commandes_skieur != null and commandes_skieur.conduite_pn:
		skieur.conduite_demandee.emit()
		return
	var lg: LigneRemontee = commandes_skieur.ligne_pilotable() if commandes_skieur != null else null
	if lg == null:
		return
	lg.exploitation().commande("mode", "manuel")
	commandes_skieur.ouvrir_poste()
	commandes_skieur.message("Aux commandes : " + lg.nom_ligne + " (mode manuel)", 3.0)


## Commande du véhicule où l'on est (H phares, C éclairage, K klaxon ; boutons du pupitre) : la remontée où l'on est,
## sinon le Perce-Neige si l'on y est, sinon rien (24/11/2026 : « pas le Perce-Neige quand je n'y suis pas »).
func commande_vehicule(nom: String) -> void:
	var vs: Array = remontees.vehicule_du_skieur() if remontees != null else []
	if not vs.is_empty():
		var r: String = (vs[0] as LigneRemontee).exploitation().commande(nom)
		if r != "" and commandes_skieur != null:
			commandes_skieur.message(r, 2.5)
		return
	if skieur_au_perce_neige():
		var t: String = {"phares": "H", "eclairage": "C", "klaxon": "K"}.get(nom, "")
		if client_mode:
			if state_receiver != null and t != "":
				state_receiver.envoyer({"touche": t})
		elif nom == "eclairage":
			toggle_cabin_lights()
		elif nom == "phares" and has_method("toggle_headlights"):
			call("toggle_headlights")
		return
	if commandes_skieur != null:
		commandes_skieur.message({"phares": "Pas de phares ici", "eclairage": "Pas d'éclairage à commander ici",
			"klaxon": "Pas de klaxon ici"}.get(nom, ""), 2.0)


func basculer_echelle() -> void:
	if skieur == null or not mode_skieur or remontees == null:
		return
	if remontees.toit_possible():
		remontees.basculer_toit()
		return
	if skieur.sur_echelle():
		skieur.sens_echelle()
		return
	if skieur.embarque or skieur.support != null or skieur.assis:
		return
	var py: Node3D = remontees.echelle_proche(skieur.global_position)
	if py == null:
		return
	if skieur.chausse:
		commandes_skieur.message("Pas à ski : déchausse d'abord")
		return
	skieur.prendre_echelle(py)


func basculer_ski() -> void:
	# sur une perche de téléski : E (ou LÂCHER) lâche la perche
	if remontees != null and remontees.sur_perche():
		remontees.lacher_perche()
		commandes_skieur.set_chausse(skieur.chausse)
		return
	# la BOUCLE en coulisse chausse aussi hors de la vue skieur (09/10/2026 :
	# « il fait demi-tour tout le temps, allers-retours sans fin, ne chausse
	# jamais » — refusé ici, l'étape SKI retombait sur VERS_DEPART)
	if skieur == null or not (mode_skieur or skieur_auto != null):
		return
	var refus: String = skieur.basculer_ski()
	commandes_skieur.set_chausse(skieur.chausse)
	if refus != "":
		commandes_skieur.message(refus)
	elif skieur.chausse:
		commandes_skieur.message("Joystick : pointez où aller (haut = tout droit), vers vous = chasse-neige ; glisser à droite de l'écran = regarder"
			if DisplayServer.is_touchscreen_available() else
			"Q / D pour tourner, Z pour pousser, S chasse-neige, Maj schuss", 4.0)


## Issues de secours de la face (retour d'utilisateur, 07/10/2026 : « de part et d'autre
## de la vitre frontale, les parties jaunes cerclées de noir sont des issues
## de secours et ça s'en va en cas d'évacuation. Donc en cas d'arrêt dans le
## tunnel, rajoute la possibilité d'enlever ces parties, de marcher sur
## l'escalier en partie droite du tunnel quand on regarde vers le haut et
## ensuite de retourner en gare à pied ou de sortir par la sortie de
## secours au milieu »). Possible dans une rame ARRÊTÉE EN TUNNEL ; on passe
## par le trou, on descend sur la voie, l'escalier de service ramène en
## gare ou à la galerie (bouton ÉVACUER, touche U — I est « inverser »).
func evacuation_possible() -> bool:
	if not mode_skieur or skieur == null or not skieur.actif or skieur.support == null:
		return false
	var c: Cabin = _rame_du_skieur()
	if c == null or c.issues_retirees or absf(physics.v) > 0.05:
		return false
	return _skieur_en_tunnel()


func _rame_du_skieur() -> Cabin:
	if skieur == null or skieur.support == null:
		return null
	if cabin != null and cabin.is_ancestor_of(skieur.support):
		return cabin
	if cabin_ghost != null and cabin_ghost.is_ancestor_of(skieur.support):
		return cabin_ghost
	return null


func evacuer() -> void:
	if not evacuation_possible():
		if commandes_skieur != null:
			commandes_skieur.message("Issues de secours : seulement dans une rame arrêtée en tunnel")
		return
	var c: Cabin = _rame_du_skieur()
	c.retirer_issues(true)
	if collisions != null:
		collisions.set_issues(c, true)
		collisions.assurer_autour(skieur.global_position)
	if commandes_skieur != null:
		commandes_skieur.message("Issues de secours retirées : par le trou, sur la voie ; l'escalier de droite ramène en gare ou à la galerie du milieu", 7.0)
	_pique_skieur("SKIEUR_EVACUATION", 1.0, 2.0)


## Une pique du mode skieur, si le moment s'y prête (cf. PIQUE_ECART).
func _pique_skieur(nom: String, proba: float, delai: float = 0.0) -> void:
	if not mode_skieur or skieur_auto != null or commandes_skieur == null:
		return
	if _pique_attente > 0.0 or not _pique_en_retard.is_empty() or randf() > proba:
		return
	_pique_attente = PIQUE_ECART
	_pique_en_retard = [nom, delai]


## Occasions de piques, chaque image : hors-piste prolongé, rame partie sans
## lui alors qu'il attendait sur le quai, promenade sur la voie.
func _piques_occasions(dt: float, en_gare: bool, a_pied_tunnel: bool) -> void:
	_pique_attente = maxf(0.0, _pique_attente - dt)
	if not _pique_en_retard.is_empty():
		_pique_en_retard[1] = float(_pique_en_retard[1]) - dt
		if float(_pique_en_retard[1]) <= 0.0:
			commandes_skieur.pique(PNQuips.pique(str(_pique_en_retard[0]), "fr"), 7.0)
			_pique_en_retard = []
	if not mode_skieur or skieur_auto != null or skieur == null:
		return
	# hors-piste : 4 s d'affilée à ski, hors de toute piste, en mouvement
	if skieur.chausse and not _sur_piste and skieur.vitesse_ski() > 3.0:
		_hors_piste_t += dt
		if _hors_piste_t > 4.0:
			_hors_piste_t = -30.0          # pas avant 30 s de plus
			_pique_skieur("SKIEUR_HORS_PISTE", 0.7)
	elif _hors_piste_t > 0.0:
		_hors_piste_t = 0.0
	elif _hors_piste_t < 0.0:
		_hors_piste_t = minf(0.0, _hors_piste_t + dt)
	# funiculaire raté : il attendait à pied sur le quai (20 s au moins) et
	# les rames partent sans lui
	_en_gare_t = (_en_gare_t + dt) if (en_gare and skieur.support == null and not skieur.chausse) else 0.0
	var a_quai: bool = physics != null and (physics.s <= PNConstants.START_S + 5.0
		or physics.s >= PNConstants.STOP_S - 5.0)
	if _rames_a_quai and not a_quai and _en_gare_t > 20.0:
		_pique_skieur("SKIEUR_RATE", 0.7, 0.5)
	_rames_a_quai = a_quai
	# à pied sur la voie : une fois de temps en temps, après le message d'état
	if a_pied_tunnel and randf() < dt / 45.0:
		_pique_skieur("SKIEUR_VOIE", 0.6, 4.5)


## Issues remises quand la rame est de nouveau à quai, portes ouvertes
## (ou quand on quitte le skieur).
func _maj_issues(forcer: bool = false) -> void:
	for c in [cabin, cabin_ghost]:
		if c == null or not c.issues_retirees:
			continue
		var s_r: float = physics.s if c == cabin else physics.ghost_s_render()
		var a_quai: bool = s_r <= PNConstants.START_S + 5.0 or s_r >= PNConstants.STOP_S - 5.0
		if forcer or (a_quai and physics.doors_open):
			c.retirer_issues(false)
			if collisions != null:
				collisions.set_issues(c, false)


## Vue 3D du PC : le PC allume ou éteint le mode skieur (StateReceiver).
func skieur_externe(on: bool) -> void:
	if tunnel == null or cabin == null:
		return
	if on and not mode_skieur:
		_entrer_skieur()
		if not mode_skieur and not _skieur_en_attente and state_receiver != null:
			state_receiver._last_skieur = -1     # relief pas prêt : on réessaiera
	elif not on and mode_skieur:
		_sortir_skieur()


## L'hiver : neige, relief ombré, pistes damées et balisées.
func _poser_domaine() -> void:
	if domaine != null:
		return
	domaine = DomaineSkiable.new()
	domaine.name = "DomaineSkiable"
	add_child(domaine)
	# piques quand on croise un moniteur ESF et ses élèves, un compétiteur, un débutant, un skieur à terre
	domaine.skieur_croise.connect(func(t: String) -> void:
		if not mode_skieur or commandes_skieur == null:
			return
		var paire: Array = PiquesSkieurs.pique(t)
		if paire.is_empty():
			return
		var lang: String = challenge.lang if challenge != null else "fr"
		commandes_skieur.pique(String(paire[1]) if lang == "en" else String(paire[0])))
	domaine.position_joueur = func() -> Variant:
		return skieur.global_position if mode_skieur and skieur != null and is_instance_valid(skieur) else null
	domaine.course_annonce.connect(func(f: String, e: String) -> void:
		if not mode_skieur or commandes_skieur == null:
			return
		var lang: String = challenge.lang if challenge != null else "fr"
		commandes_skieur.pique(e if lang == "en" else f, 7.0, true))
	# emprise de la gare du haut (relief évidé sous le bâtiment) : les
	# itinéraires à ski l'évitent — la BOUCLE partie de la terrasse y
	# tombait (retour d'utilisateur, 13/10/2026) ; posée avant la construction, qui en prépare le graphe
	var xh: Transform3D = tunnel.transform_at(PNConstants.LENGTH)
	var ax: Vector2 = Vector2(-xh.basis.z.x, -xh.basis.z.z).normalized()
	domaine.zones_interdites = [[Vector2(xh.origin.x, xh.origin.z), ax, 55.0, 32.0]]
	domaine.construire(relief)


## Skieur (invisible et immobile jusqu'à activer()) et ses commandes à
## l'écran (cachées jusqu'à l'entrée en vue skieur).
func _creer_skieur() -> void:
	if skieur != null:
		return
	skieur = SkieurJoueur.new()
	skieur.name = "Skieur"
	add_child(skieur)
	skieur.relief = relief
	skieur.conduite_demandee.connect(_skieur_conduit)
	skieur.chute.connect(func() -> void:
		if commandes_skieur != null:
			commandes_skieur.message("Chute ! CHAUSSER (E) pour rechausser", 5.0))
	skieur.choc.connect(_pique_choc)
	skieur.repeche.connect(func() -> void:
		if collisions != null:
			collisions.assurer_autour(skieur.global_position)
		_dire_pique("phys_trou_noir"))
	skieur.chute.connect(func() -> void:
		_pique_phys("phys_newton", 0.6))
	skieur.hisse.connect(func() -> void:
		if randf() < 0.35:
			_dire_pique("hisser"))
	commandes_skieur = CommandesSkieur.new()
	commandes_skieur.name = "CommandesSkieur"
	commandes_skieur.skieur = skieur
	commandes_skieur.main = self
	add_child(commandes_skieur)
	if not mode_skieur:
		commandes_skieur.visible = false
	vues_remontee = VuesRemontee.new()
	vues_remontee.name = "VuesRemontee"
	vues_remontee.main = self
	vues_remontee.skieur = skieur
	add_child(vues_remontee)


## Piques de physique, au moment qui convient (demande du 03/12/2026) : grande vitesse, saut, tunnel, sommet d'une
## remontée, grand froid, brouillard. Chaque genre au plus une fois toutes les 4 min, deux piques à 40 s d'écart au moins.
var _ms_phys: Dictionary = {}
var _ms_phys_dernier: int = -100000
var _t_vol: float = 0.0
var _t_vite: float = 0.0
var _t_phys: float = 0.0
var _etait_a_bord: bool = false


func _pique_phys(cle: String, proba: float = 1.0) -> bool:
	var ms: int = Time.get_ticks_msec()
	if ms - _ms_phys_dernier < 40000 or ms - int(_ms_phys.get(cle, -1000000)) < 240000 or randf() > proba:
		return false
	_ms_phys_dernier = ms
	_ms_phys[cle] = ms
	_dire_pique(cle)
	return true


func _piques_physique(dt: float, dans_tunnel: bool) -> void:
	if skieur == null or not skieur.actif:
		return
	var v: float = skieur._v_ski.length() if skieur.chausse else 0.0
	_t_vite = _t_vite + dt if v > 25.0 else 0.0
	if _t_vite > 2.0:
		_t_vite = -60.0
		_pique_phys("phys_vitesse", 0.8)
	var h: float = skieur.global_position.y - relief.hauteur_sol(skieur.global_position.x, skieur.global_position.z) if relief != null and relief.pret else 0.0
	_t_vol = _t_vol + dt if skieur.chausse and not skieur.embarque and h > 0.8 and h < 60.0 and v > 5.0 else 0.0
	if _t_vol > 1.0:
		_t_vol = -30.0
		_pique_phys("phys_apesanteur", 0.8)
	if _t_vite < 0.0:
		_t_vite = minf(0.0, _t_vite + dt)
	var a_bord: bool = remontees != null and not remontees.a_bord.is_empty()
	if _etait_a_bord and not a_bord and skieur.global_position.y > 2700.0:
		_pique_phys("phys_sommet", 0.35)
	_etait_a_bord = a_bord
	_t_phys += dt
	if _t_phys < 20.0:
		return
	_t_phys = 0.0
	if dans_tunnel and skieur.support == null:
		_pique_phys("phys_tunnel", 0.5)
	elif float(Meteo.cond.get("visibilite", 60000.0)) < 800.0:
		_pique_phys("phys_brouillard", 0.25)
	elif Meteo.temperature_a(skieur.global_position.y) < -12.0 and _abri_joueur() in ["", "siege", "perche", "toit"]:
		_pique_phys("phys_froid", 0.15)
	else:
		_pique_meteo()


## Où est le joueur face au temps qu'il fait : "" dehors, « cabine » (cabine fermée, funiculaire), « bulle » (siège à
## bulle baissée), « siege », « perche », « toit » (sur le toit d'une cabine de téléphérique).
func _abri_joueur() -> String:
	if not mode_skieur or skieur == null:
		return "cabine"
	if _dans_tunnel:
		return "tunnel"
	if remontees == null:
		return ""
	if remontees.sur_toit:
		return "toit"
	for e in remontees.lignes:
		if e[0] is Funival and (e[0] as Funival).pret and (e[0] as Funival).skieur_dedans(skieur.global_position):
			return "cabine"
	if remontees.a_bord.is_empty() or not is_instance_valid(remontees.a_bord[0]):
		return ""
	var lg: LigneRemontee = remontees.a_bord[0]
	if lg.teleski():
		return "perche"
	var i: int = int(remontees.a_bord[1])
	if i < 0 or i >= lg._vehicules.size():
		return "siege"
	var v: VehiculeRemontee = lg._vehicules[i][0]
	if v.cabine or lg.vaetvient():
		return "cabine"
	return "bulle" if v._bulle != null and v._etat_anim[2] > 0.5 else "siege"


## Piques du temps qu'il fait (demande du 07/12/2026 : « des piques fonction de la température, des conditions météo, du
## vent, de la vitesse, à l'extérieur ou sous la bulle, dans une cabine, sur le toit d'un téléphérique »). L'air qui
## passe sur le joueur : sa vitesse dans le monde moins le vent, nul à l'abri. Mêmes écarts que les piques de physique.
var _pos_meteo: Vector3 = Vector3.INF
var _ms_meteo: int = 0


func _pique_meteo() -> void:
	var ms: int = Time.get_ticks_msec()
	var p: Vector3 = skieur.global_position
	var dt: float = float(ms - _ms_meteo) / 1000.0
	var v_monde: Vector3 = (p - _pos_meteo) / dt if _pos_meteo.is_finite() and dt > 1.0 and dt < 60.0 else Vector3.ZERO
	_pos_meteo = p
	_ms_meteo = ms
	if v_monde.length() > 60.0:            # (déplacement instantané : carte, repêchage)
		return
	var abri: String = _abri_joueur()
	var temp: float = Meteo.temperature_a(p.y)
	var vent: float = float(Meteo.cond.get("vent", 0.0))
	var air_dehors: float = (v_monde - Meteo.vent_monde(float(ms) / 1000.0)).length()
	var air: float = 0.0 if abri in ["cabine", "bulle", "tunnel"] else air_dehors
	var res: float = Meteo.ressenti(temp, air)
	var neige: bool = float(Meteo.cond.get("neige", 0.0)) > 0.3
	var cle: String = ""
	if abri == "toit":
		cle = "meteo_toit"
	elif abri == "cabine":
		cle = "meteo_cabine" if temp < 0.0 or vent > 8.0 or neige else ""
	elif abri == "bulle":
		cle = "meteo_bulle"
	elif abri == "siege" or abri == "perche":
		cle = "meteo_siege_vent" if vent > 10.0 else ("meteo_siege_froid" if res < -12.0 else ("meteo_siege_neige" if neige else ""))
	elif abri == "tunnel":
		cle = ""
	elif skieur.chausse and v_monde.length() > 14.0 and res < -14.0:
		cle = "meteo_vitesse_froid"
	elif vent > 12.0:
		cle = "meteo_vent"
	elif neige:
		cle = "meteo_neige"
	elif temp > 3.0:
		cle = "meteo_doux"
	elif float(Meteo.cond.get("nuages", 0.0)) < 0.2 and temp > -10.0:
		cle = "meteo_beau"
	if cle == "":
		return
	var ms_phys: int = Time.get_ticks_msec()
	if ms_phys - _ms_phys_dernier < 40000 or ms_phys - int(_ms_phys.get(cle, -1000000)) < 240000 or randf() > 0.2:
		return
	var paire: Array = PiquesSkieurs.pique(cle)
	if paire.is_empty() or commandes_skieur == null:
		return
	_ms_phys_dernier = ms_phys
	_ms_phys[cle] = ms_phys
	var lang: String = challenge.lang if challenge != null else "fr"
	commandes_skieur.pique(texte_meteo(String(paire[1]) if lang == "en" else String(paire[0]), temp, res, air_dehors, p.y))


## Remplit les valeurs d'une pique du temps : {t} température, {r} ressentie, {v} air sur le joueur (km/h), {a} altitude.
static func texte_meteo(modele: String, temp: float, res: float, air: float, altitude: float) -> String:
	return modele.replace("{t}", "%+d" % roundi(temp)).replace("{r}", "%+d" % roundi(res)) \
		.replace("{v}", "%d" % roundi(air * 3.6)).replace("{a}", "%d" % roundi(altitude))


## Pique à l'entrée d'une piste d'une autre couleur, à ski et lancé, au plus une toutes les 3 min (02/12/2026).
var _couleur_piste: int = -1
var _ms_pique_piste: int = -100000


func _dire_pique(cle: String) -> void:
	var paire: Array = PiquesSkieurs.pique(cle)
	if not paire.is_empty() and commandes_skieur != null:
		var lang: String = challenge.lang if challenge != null else "fr"
		commandes_skieur.pique(String(paire[1]) if lang == "en" else String(paire[0]))


func _pique_piste(coul: int) -> void:
	if coul < 0 or coul > 3 or skieur == null or not skieur.chausse or skieur._v_ski.length() < 2.0 or coul == _couleur_piste:
		return
	_couleur_piste = coul
	var ms: int = Time.get_ticks_msec()
	if ms - _ms_pique_piste > 180000:
		_ms_pique_piste = ms
		_dire_pique("piste_%d" % coul)


## Le skieur s'écrase : pylône (fût à moins de 4 m), portillons d'une gare (embarquement à moins de 14 m), ou autre.
var _ms_choc: int = -100000


func _pique_choc(_v: float) -> void:
	var ms: int = Time.get_ticks_msec()
	if ms - _ms_choc < 6000 or skieur == null:
		return
	_ms_choc = ms
	var p: Vector3 = skieur.global_position
	var cle: String = "choc"
	if remontees != null:
		for e in remontees.lignes:
			var lg: LigneRemontee = e[0]
			if not is_instance_valid(lg) or not lg.pret:
				continue
			var l: Vector3 = lg.to_local(p)
			if absf(l.x) > 30.0 or -l.z < -40.0 or -l.z > lg.longueur_h() + 40.0:
				continue
			for py in lg.pylones:
				if absf(-l.z - float(py["d"])) < 4.0 and absf(l.x) < 4.0:
					cle = "choc_pylone"
			if cle == "choc" and not lg.vaetvient():
				for aval in [true, false]:
					if Vector2(l.x, l.z).distance_to(Vector2(lg.point_embarquement(aval).x, lg.point_embarquement(aval).z)) < 14.0:
						cle = "choc_portillon"
	if cle == "choc" and randf() < 0.5:
		cle = "phys_antimatiere"
	var paire: Array = PiquesSkieurs.pique(cle)
	if not paire.is_empty() and commandes_skieur != null:
		var lang: String = challenge.lang if challenge != null else "fr"
		commandes_skieur.pique(String(paire[1]) if lang == "en" else String(paire[0]))


## Mode réseau : client du relais, créé à la première ouverture du panneau RÉSEAU (rien hors réseau).
var reseau: ReseauClient = null
## Mode réseau : état du funiculaire chez son pilote (un autre joueur du salon) — {s, v, dir, portes, urg, tc} ;
## vide quand c'est nous qui le menons (ou hors réseau). Rame posée là, sa physique locale suspendue.
var pn_reseau: Dictionary = {}


func _suivre_pn_reseau(delta: float) -> bool:
	if pn_reseau.is_empty() or physics == null:
		return false
	if reseau == null or not reseau.connecte:
		pn_reseau = {}
		return false
	var age: float = reseau.maintenant() - float(pn_reseau["tc"])
	if age > 3.0:
		return false
	var v: float = float(pn_reseau["v"])
	var cible: float = float(pn_reseau["s"]) + v * clampf(age, 0.0, 0.5)
	if absf(cible - physics.s) > 5.0:
		physics.s = cible
	else:
		physics.s += v * delta
		physics.s += (cible - physics.s) * minf(1.0, delta / 0.2)
	physics.s_prev_step = physics.s
	physics.v = v
	physics.direction = int(pn_reseau["dir"])
	physics.doors_open = bool(pn_reseau["portes"])
	physics.emergency = bool(pn_reseau["urg"])
	physics.s_poulie_render = physics.s
	physics.s_render = physics.s
	_client_s = physics.s
	return true


## Embarqué dans le PC (client_mode) : le funiculaire mené par un autre joueur du salon est relayé au pupitre (~10 fois
## par seconde), qui le suit au lieu de rouler de son côté ; null quand ce n'est plus le cas. Sans ça le pupitre
## montrait sa propre rame et ses commandes restaient sans effet sur la 3D (lancement depuis Cimes, 11/12/2026).
var _t_pn_suivi: float = 0.0
var _pn_suivi_envoye: bool = false


func _relayer_pn_suivi(delta: float, suivi: bool) -> void:
	if not client_mode or state_receiver == null:
		return
	if suivi:
		_t_pn_suivi -= delta
		if _t_pn_suivi <= 0.0:
			_t_pn_suivi = 0.1
			_pn_suivi_envoye = true
			state_receiver.envoyer({"pn_suivi": {"s": physics.s, "v": physics.v, "dir": physics.direction,
				"portes": physics.doors_open, "urg": physics.emergency}})
	elif _pn_suivi_envoye:
		_pn_suivi_envoye = false
		_t_pn_suivi = 0.0
		state_receiver.envoyer({"pn_suivi": null})


## Commandes du funiculaire partagées en réseau (ReseauClient.PN_CMD) : 1 phares, 2 éclairage de la cabine, 4 éclairage
## du tunnel.
func pn_drapeaux() -> int:
	if physics == null:
		return -1
	return (1 if physics.lights_head else 0) | (2 if physics.lights_cabin else 0) | (4 if tunnel_lights_on else 0)


func appliquer_pn_drapeaux(b: int) -> void:
	var cour: int = pn_drapeaux()
	if cour < 0 or cour == b:
		return
	var diff: int = cour ^ b
	if client_mode:
		# (au PC, c'est le simulateur qui tient ces états : ses touches H, C, J)
		if state_receiver == null:
			return
		if diff & 1:
			state_receiver.envoyer({"cle": "H", "enfonce": true})
			state_receiver.envoyer({"cle": "H", "enfonce": false})
		if diff & 2:
			state_receiver.envoyer({"touche": "C"})
		if diff & 4:
			state_receiver.envoyer({"touche": "J"})
		return
	if diff & 1:
		physics.lights_head = (b & 1) != 0
		if cabin != null:
			cabin.set_headlights(physics.lights_head)
	if diff & 2:
		physics.lights_cabin = (b & 2) != 0
	if diff & 4:
		set_tunnel_lights((b & 4) != 0)


func reseau_client() -> ReseauClient:
	if reseau == null:
		reseau = ReseauClient.new()
		reseau.main = self
		reseau.charger_reglages()
		add_child(reseau)
	return reseau


## Vue suivante sur la remontée où l'on est assis (bouton VUE LIGNE, touche T).
func basculer_vue_ligne() -> void:
	if vues_remontee == null or commandes_skieur == null:
		return
	var n: String = vues_remontee.suivante()
	if n == "":
		commandes_skieur.message("Vues de la ligne : seulement à bord d'une remontée", 3.0)
	else:
		commandes_skieur.message("Vue : " + n.to_lower(), 2.0)


## Remontées mécaniques du domaine (lignes exportées du dossier des
## remontées, à leur place réelle) ; le skieur leur est donné à l'entrée.
func _poser_remontees() -> void:
	if remontees != null:
		return
	remontees = RemonteesDomaine.new()
	remontees.name = "Remontees"
	add_child(remontees)
	if station_halls != null:
		remontees.gare_amont = station_halls.gare_amont
	remontees.construire(relief)
	remontees.message.connect(func(t: String) -> void: commandes_skieur.message(t, 3.0))
	remontees.pique.connect(func(evt: String, lg: LigneRemontee) -> void:
		var paire: Array = PiquesRemontees.pique_paire(evt, lg)
		if paire.is_empty():
			return
		var lang: String = challenge.lang if challenge != null else "fr"
		if not commandes_skieur.pique(String(paire[1]) if lang == "en" else String(paire[0])):
			return
		# le pupitre du PC l'affiche aussi, dans sa langue (les deux sont envoyées)
		if state_receiver != null and state_receiver.has_method("envoyer"):
			_n_pique += 1
			state_receiver.envoyer({"pique_remontee": {"n": _n_pique, "evt": evt, "ligne": lg.nom_ligne,
				"fr": paire[0], "en": paire[1]}}))


var _n_pique: int = 0


func _entrer_skieur() -> void:
	if relief == null or not relief.pret:
		_flash("Le relief se prépare encore : réessayer dans un instant")
		return
	if collisions == null:
		collisions = CollisionsJeu.new()
		collisions.name = "Collisions"
		collisions.budget_us = 14000 if client_mode else CollisionsJeu.BUDGET_US
		add_child(collisions)
		var zones: Array = []
		for s in [0.0, PNConstants.LENGTH]:
			var o: Vector3 = tunnel.transform_at(s).origin
			zones.append(Rect2(o.x - 250.0, o.z - 250.0, 500.0, 500.0))
		if sortie_secours != null and sortie_secours.pret:
			zones.append(sortie_secours.rect_terrain())
		collisions.construire(self, zones)
	if not collisions.pret:
		# par tranches sur quelques images (pas de gel) : on entre dès que
		# c'est prêt (_process) ; le message reste affiché, avec
		# l'avancement, et le PC le reçoit (retour d'utilisateur, 08/10/2026 : « on ne sait
		# pas si ça marche ou pas, il n'y a pas de message »)
		if not _skieur_en_attente:
			_skieur_en_attente = true
			_t_skieur_attente = Time.get_ticks_msec()
			_skieur_prep("Préparation du décor du skieur…")
			if _avec_chargement() and (_chargement == null or not is_instance_valid(_chargement)):
				_chargement = ChargementJeu.ouvrir(self, "skieur")
		return
	if _skieur_en_attente:
		var ms: int = Time.get_ticks_msec() - _t_skieur_attente
		print("[Skieur] décor prêt en %d ms" % ms)
		_skieur_prep("", ms)
	_skieur_en_attente = false
	var t_entree: int = Time.get_ticks_usec()
	_creer_skieur()
	if skieur_auto != null and skieur.actif:
		# la BOUCLE tournait en coulisse : on le retrouve où il en est
		var sup: Node3D = skieur.support
		skieur.activer(skieur.global_position, skieur.cam_yaw)
		if sup != null and is_instance_valid(sup):
			skieur.support = sup
			skieur._support_xf = sup.global_transform
	elif _skieur_au_poste:
		# il se lève du siège du conducteur — DANS la voiture de tête, où
		# qu'elle soit rendue (retour d'utilisateur, 08/10/2026 : « en repassant en mode
		# skieur à l'arrivée, le skieur est tout seul au milieu du tunnel » :
		# le nœud du siège, fusionné avec l'intérieur, n'existait plus et
		# l'on retombait sur l'ancienne position monde)
		_skieur_au_poste = false
		skieur.activer(_position_poste(), cabin.global_transform.basis.get_euler().y)
		if not cabin._interior_cars.is_empty():
			# voiture du poste de tête (va-et-vient : arrière à la descente)
			skieur.support = cabin._interior_cars[cabin.car_count - 1 if cabin.poste_ar else 0]
			skieur._support_xf = skieur.support.global_transform
	elif not _skieur_place and station_halls != null and station_halls.gare_aval != null:
		if client_mode:
			_depart_haut = physics.s > PNConstants.LENGTH * 0.5   # rame du PC en haut
		# départ d'en bas : sur la place ; d'en haut : à table sur la terrasse
		var gare: Node = station_halls.gare_amont if _depart_haut and station_halls.gare_amont != null \
			else station_halls.gare_aval
		var dep: Array = gare.point_depart()
		skieur.activer(dep[0], dep[1])
		skieur.refuge = dep[0]
		_skieur_place = true
	elif _skieur_voiture != null and is_instance_valid(_skieur_voiture):
		# il était dans une rame : on le repose à sa place dans la voiture,
		# où qu'elle soit rendue (« je suis revenu au skieur et je suis tombé
		# sous le tunnel », retour d'utilisateur, 07/10/2026)
		skieur.activer(_skieur_voiture.global_transform * _skieur_local, skieur.cam_yaw)
		skieur.support = _skieur_voiture
		skieur._support_xf = _skieur_voiture.global_transform
	else:
		skieur.activer(skieur.global_position, skieur.cam_yaw)
	_skieur_voiture = null
	if client_mode and sons_skieur == null:
		sons_skieur = SonsSkieur.new()
		sons_skieur.name = "SonsSkieur"
		add_child(sons_skieur)
		sons_skieur.physics = physics
	_skieur_etat_envoye = []
	# commandes de conduite tenues au moment de la bascule (FREIN, +VITESSE,
	# Espace…) : relâchées, sinon elles restent « tenues » tout le mode skieur
	physics.manual_brake_held = false
	for a in ["brake", "speed_up", "speed_down", "emergency"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)
	_poser_domaine()
	_poser_remontees()
	if remontees.skieur == null:
		remontees.skieur = skieur
	relief.set_hiver(1.0)
	commandes_skieur.set_chausse(skieur.chausse)
	mode_skieur = true
	cabin.set_view(Cabin.ViewMode.SKIEUR)
	skieur.camera.make_current()
	commandes_skieur.visible = true
	# Passer en skieur NE TOUCHE PAS à l'exploitation : automatique ou non,
	# on reste comme avant (retour d'utilisateur, 08/10/2026 : « dès que je passe en mode
	# skieur ça repasse en exploitation auto, du coup pendant l'évacuation
	# le funi redémarre et m'écrase » ; auparavant, 07/10 : « le mode auto
	# est forcé et se déclenche alors que je suis encore dehors »). Seule
	# aide : à quai portes fermées, hors voyage, on les ouvre pour monter.
	if not client_mode and physics.at_station() and not physics.trip_started \
			and not physics.doors_open:
		toggle_doors()
	_mode_skieur_ui(true)
	_prechauffer_nuit.call_deferred()
	_flash("Skieur : joystick ou ZQSD pour marcher, glisser pour regarder")
	# (le reste de la première image en vue skieur est du rendu : à comparer
	# aux [Gel3D] et aux images lentes des relevés)
	print("[Skieur] entrée : %.0f ms de script" % ((Time.get_ticks_usec() - t_entree) / 1000.0))


## `garder_boucle` : la BOUCLE (skieur automatique) continue en coulisse —
## le skieur reste actif et visible, portes automatiques, retenue de
## l'exploitation et garde-fous compris ; seuls la vue, le HUD et l'écoute
## reviennent à la cabine. On le retrouve où il en est en revenant.
func _sortir_skieur(garder_boucle: bool = false) -> void:
	mode_skieur = false
	var boucle: bool = garder_boucle and skieur_auto != null and skieur != null
	if not boucle:
		_maj_issues(true)
		if skieur_auto != null:
			skieur_auto.arreter()
			skieur_auto = null
			if commandes_skieur != null:
				commandes_skieur.set_auto(false)
		PorteAuto.presences = []
	# dans une rame : on retient sa place dans la voiture (pas en boucle : il
	# bouge pendant qu'on regarde ailleurs)
	_skieur_voiture = null
	if not boucle and skieur != null and skieur.support != null:
		_skieur_voiture = skieur.support
		_skieur_local = skieur.support.global_transform.affine_inverse() * skieur.global_position
	if not boucle:
		if auto_operator != null:
			auto_operator.retenue = false
			auto_operator.a_bord = false
			auto_operator.bloque = false
		_voie_occupee = false
		if physics != null:
			physics.voie_occupee = false
		_dans_tunnel = false
	if _bogies_caches != null and is_instance_valid(_bogies_caches):
		_bogies_caches.set_bogies_visibles(true)
	_bogies_caches = null
	if audio != null:
		audio.ecoute = 0
	if sons_skieur != null:
		sons_skieur.ecoute = 0
	if announcements != null:
		announcements.set_ecoute_skieur(0)
	if audio != null:
		audio.rame_en_face = false
		audio.quai_rame = false
	if relief != null:
		relief.set_hiver(0.0)
	if domaine != null:
		domaine.visible = false
	if skieur != null:
		skieur.touches_ext = 0
		if not boucle:
			skieur.desactiver(true)
	if commandes_skieur != null:
		commandes_skieur.visible = false
	cabin.set_view(Cabin.ViewMode.FPV)
	_mode_skieur_ui(false)


func _mode_skieur_ui(on: bool) -> void:
	if hud != null and hud.has_method("set_mode_skieur"):
		hud.set_mode_skieur(on)
	var touch: Node = get_node_or_null("TouchControls")
	if touch != null and touch.has_method("set_mode_skieur"):
		touch.set_mode_skieur(on)


## Garde-fous du skieur (08/10/2026). (1) À pied, une rame EN MARCHE qui
## l'atteint le percute : retour au refuge — pas « embarqué » par la caisse
## (« je me suis pris l'autre rame en pleine tête, ça m'a fait monter à
## bord »). (2) À bord, passé sous le plancher (fente, pénétration), il est
## reposé dessus. (3) À bord, roues et châssis de bogie de SA rame sont
## cachés : ils dépassent dans la voiture.
func _securite_skieur() -> void:
	if cabin == null or skieur == null:
		return
	var car_len: float = cabin.train_length / float(cabin.car_count)
	if skieur.support == null:
		if absf(physics.v) > 0.3:
			for c in [cabin, cabin_ghost]:
				if c == null:
					continue
				for ci in range(c._car_roots.size()):
					var car: Node3D = c._car_roots[ci]
					var loc: Vector3 = car.global_transform.affine_inverse() * skieur.global_position
					if absf(loc.x) < 1.70 and absf(loc.z) < car_len * 0.5 + 0.3 \
							and loc.y > -2.8 and loc.y < 2.2:
						# DEDANS (entre deux voitures, contre la cloison : le
						# rayon sous ses pieds a pu manquer le plancher) : on le
						# rattache à la voiture, ce n'est pas un choc (retour d'utilisateur,
						# 09/10/2026 : « arrivé à la cloison qui sépare les deux
						# wagons, il me dit que je me suis fait percuter »)
						# Portes fermées, il est forcément DANS la caisse (jusqu'au
						# vantail, 1,68 m) : glissé un peu sous le plancher par une
						# fente, on le repose dedans au lieu de le « percuter » et
						# de l'envoyer en gare (retour d'utilisateur, 13/10/2026)
						var fermees: bool = not (physics.door_leaves_open if c == cabin
							else physics.ghost_doors_open())
						if (absf(loc.x) < 1.45 or fermees) and loc.y > TrainBodyBuilder.Y_FLOOR - 0.6 \
								and loc.y < TrainBodyBuilder.Y_CENTER + 1.4 \
								and ci < c._interior_cars.size():
							var v: Node3D = c._interior_cars[ci]
							if loc.y < TrainBodyBuilder.Y_FLOOR - 0.10:
								var lv: Vector3 = v.global_transform.affine_inverse() * skieur.global_position
								lv.x = clampf(lv.x, -1.35, 1.35)
								lv.y = TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT + 0.12
								skieur.global_position = v.global_transform * lv
								skieur.velocity = Vector3.ZERO
								print("[Skieur] glissé sous le plancher, portes fermées : reposé dans la voiture")
							skieur.support = v
							skieur._support_xf = v.global_transform
							return
						_skieur_percute()
						return
	elif is_instance_valid(skieur.support):
		var loc2: Vector3 = skieur.support.global_transform.affine_inverse() * skieur.global_position
		# portes fermées, jusqu'au vantail (1,68 m) : sinon on tombait par la
		# baie d'une porte, sous la rame, sur le quai (13/10/2026)
		var r_sup: Cabin = cabin if cabin != null and cabin._interior_cars.has(skieur.support) else cabin_ghost
		var x_max: float = 1.15
		if r_sup != null and not (physics.door_leaves_open if r_sup == cabin else physics.ghost_doors_open()):
			x_max = 1.70
		if loc2.y < TrainBodyBuilder.Y_FLOOR - 0.10 and loc2.y > TrainBodyBuilder.Y_FLOOR - 1.0 \
				and absf(loc2.x) < x_max and absf(loc2.z) < car_len * 0.5 - 0.3:
			loc2.x = clampf(loc2.x, -1.35, 1.35)
			loc2.y = TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT + 0.12
			skieur.global_position = skieur.support.global_transform * loc2
			skieur.velocity = Vector3.ZERO
			print("[Skieur] passé sous le plancher : reposé (x %.2f, z %.2f)" % [loc2.x, loc2.z])
	var r: Cabin = _rame_du_skieur()
	for c2 in [cabin, cabin_ghost]:
		if c2 != null:
			c2.skieur_a_bord = mode_skieur and c2 == r
	if audio != null:
		audio.rame_en_face = mode_skieur and r != null and r == cabin_ghost
	if r != _bogies_caches:
		if _bogies_caches != null and is_instance_valid(_bogies_caches):
			_bogies_caches.set_bogies_visibles(true)
		_bogies_caches = r
		if r != null:
			r.set_bogies_visibles(false)


## À moins de 4,5 m de l'axe du tunnel (balayage tous les 25 m puis au
## mètre) ou de 3 m du sol de la galerie de secours.
func _pres_du_tunnel(p: Vector3) -> bool:
	if tunnel != null:
		var best: float = INF
		var sb: float = 0.0
		var s: float = 0.0
		while s <= PNConstants.LENGTH:
			var d: float = tunnel.transform_at(s).origin.distance_squared_to(p)
			if d < best:
				best = d
				sb = s
			s += 25.0
		s = maxf(0.0, sb - 25.0)
		var s1: float = minf(PNConstants.LENGTH, sb + 25.0)
		while s <= s1:
			var d2: float = tunnel.transform_at(s).origin.distance_squared_to(p)
			if d2 < best:
				best = d2
				sb = s
			s += 1.0
		# les 80 m aux deux bouts sont les gares (quais, salles, terrasse :
		# « en sortant de la gare du haut, à la porte de la terrasse, il croit
		# que je suis dans le tunnel », retour d'utilisateur, 08/10/2026) : pas le tunnel
		if best < 4.5 * 4.5 and sb > 80.0 and sb < PNConstants.LENGTH - 80.0:
			return true
	if sortie_secours != null and sortie_secours.pret and sortie_secours.sol.size() > 1:
		for i in range(1, sortie_secours.sol.size()):
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(p, sortie_secours.sol[i - 1], sortie_secours.sol[i])
			if q.distance_to(p) < 3.0:
				return true
	return false


## Abscisse (le long de la ligne) du skieur, recalculée toutes les 0,5 s.
var _s_skieur_cache: float = 0.0
var _t_s_skieur: float = 9.0


func _s_du_skieur() -> float:
	var r: Cabin = _rame_du_skieur()
	if r == cabin:
		return physics.s_render
	if r == cabin_ghost:
		return physics.ghost_s_render()
	_t_s_skieur += get_process_delta_time()
	if _t_s_skieur > 0.5 and tunnel != null:
		_t_s_skieur = 0.0
		var p: Vector3 = skieur.global_position
		var best: float = INF
		var s: float = 0.0
		while s <= PNConstants.LENGTH:
			var d: float = tunnel.transform_at(s).origin.distance_squared_to(p)
			if d < best:
				best = d
				_s_skieur_cache = s
			s += 20.0
	return _s_skieur_cache


func _skieur_percute() -> void:
	var ou: Vector3 = skieur.refuge if skieur.refuge != Vector3.ZERO else skieur.dernier_sol
	if ou == Vector3.ZERO:
		return
	skieur.global_position = ou + Vector3(0.0, 0.3, 0.0)
	skieur.velocity = Vector3.ZERO
	skieur.support = null
	if commandes_skieur != null:
		commandes_skieur.message("Percuté par la rame ! Retour en gare", 6.0)
	print("[Skieur] percuté par une rame en marche (v %.1f m/s)" % physics.v)


## CONDUIRE : il s'assied au poste de la rame qu'il occupe.
func _skieur_conduit() -> void:
	_skieur_au_poste = true
	_sortir_skieur()
	if client_mode and state_receiver != null:
		# le PC sort du mode skieur et rend la conduite (fin de son AUTO)
		state_receiver.envoyer({"skieur_conduire": true})
	# l'exploitation auto reste comme elle était (retour d'utilisateur, 09/10/2026 : elle
	# se coupait en passant au poste) — X / EXPLOIT. la coupe
	_flash("Au poste de conduite — SKIEUR pour se lever")


## Devant le siège du conducteur, dans la voiture de tête de la rame
## pilotée (le nœud du siège s'il existe encore, sinon 2,4 m derrière le
## nez de la voiture, au milieu).
func _position_poste() -> Vector3:
	# poste de TÊTE : l'avant à la montée, l'arrière à la descente (la rame
	# fait un va-et-vient, elle ne se retourne pas)
	var racine: Node3D = cabin.interior_root_ar if cabin.poste_ar else cabin.interior_root
	var seat: Node3D = null
	if racine != null:
		seat = racine.get_node_or_null("DriverSeatBase") as Node3D
	if seat != null:
		return seat.global_position + seat.global_transform.basis.z * 0.7
	if cabin._interior_cars.is_empty():
		return skieur.global_position
	var car_len: float = cabin.train_length / float(cabin.car_count)
	if cabin.poste_ar:
		var vd: Node3D = cabin._interior_cars[cabin.car_count - 1]
		return vd.global_transform * Vector3(0.0, TrainBodyBuilder.Y_FLOOR + 0.3, car_len * 0.5 - 2.4)
	var v0: Node3D = cabin._interior_cars[0]
	return v0.global_transform * Vector3(0.0, TrainBodyBuilder.Y_FLOOR + 0.3, -car_len * 0.5 + 2.4)


## Le skieur est dans une gare : salle, quais, couloirs (pas sur la place,
## la terrasse ou la neige). 0 : non, 1 : gare basse, 2 : gare haute.
var _zones_gare: Array = [[0.0, -32.0, 46.0, 15.0],
	[PNConstants.LENGTH, -50.0, MachineRoomBuilder.HALL_DEPTH + 0.3, 7.6]]
var _gare_skieur: int = 0                 # mis à jour par _maj_skieur
var _t_zone: float = 0.0                  # collisions à la demande (tunnel à pied)
var _exploitation_pc: bool = false        # exploitation auto du PC (état reçu)
var _voie_occupee: bool = false           # skieur à pied sur la voie : rame immobilisée
var _dans_tunnel: bool = false            # à moins de 4,5 m de l'axe du tunnel ou de 3 m de la galerie
var _t_dans_tunnel: float = 9.0           # recalculé toutes les secondes (balayage de l'axe)
var _bogies_caches: Cabin = null          # rame dont roues et bogies sont cachés (skieur à bord)
var _gain_mach_envoye: float = -1.0       # dernier gain machinerie envoyé au PC


## Gare où se trouve l'auditeur, pour les buzzers de quai (cf. TrainAudio.
## gare_ecoute) : skieur à pied → sa gare ; skieur dans une rame → la gare
## où cette rame est à quai ; vue salle des machines → la gare haute ;
## sinon (conduite) la gare où la rame pilotée est à quai.
func _gare_ecoute() -> int:
	if mode_skieur and skieur != null and skieur.actif:
		if skieur.support == null:
			return _gare_skieur
		var s_r: float = physics.s
		if cabin_ghost != null and cabin_ghost.is_ancestor_of(skieur.support):
			s_r = physics.ghost_s_render()
		if s_r <= PNConstants.START_S + 5.0:
			return 1
		return 2 if s_r >= PNConstants.STOP_S - 5.0 else 0
	if cabin != null and cabin.view_mode == Cabin.ViewMode.MACHINES:
		return 2
	if physics.s <= PNConstants.START_S + 5.0:
		return 1
	return 2 if physics.s >= PNConstants.STOP_S - 5.0 else 0


## Gain (0-1) de la salle des machines entendu par le skieur à pied en gare
## haute : −6 dB par doublement de la distance à la machinerie au-delà de
## 4 m, plancher −24 dB (audit_physique/son_gare_haute.sage).
func _gain_machinerie() -> float:
	# gare réverbérante : −3 dB par doublement au-delà de 6 m, plancher
	# −15 dB ; couloir et sortie de la porte Génépy : −6 dB de plus, jusqu'à
	# 45 m (retour d'utilisateur, 11/10/2026 ; audit_physique/son_gare_haute.sage)
	if not (mode_skieur and skieur != null and skieur.actif and skieur.support == null) \
			or machine_room == null:
		return 0.0
	var d: float = machine_room.distance_au_hall(skieur.global_position)
	var g: float = clampf(sqrt(6.0 / maxf(d, 6.0)), 0.178, 1.0)
	if _gare_skieur == 2:
		return g
	return g * 0.501 if d < 45.0 else 0.0
var _presence: Array = [Vector3.ZERO]
var _seat: Node3D = null
var _t_info: float = 1.0
# Piques du mode skieur (retour d'utilisateur, 09/10/2026 : hors-piste, funiculaire raté,
# évacuation… « avec parcimonie, sinon on se lasse ») : au plus une toutes
# les PIQUE_ECART secondes (« mes descentes font deux minutes […] une toutes
# les 40 secondes c'est bon »), AU MOMENT de l'événement (« si c'est une
# minute après ça ne sert à rien »), et pas à chaque occasion.
const PIQUE_ECART: float = 40.0
var _pique_attente: float = 10.0
var _pique_en_retard: Array = []          # [nom, délai] : affichée après le message d'état
var _sur_piste: bool = true
var _hors_piste_t: float = 0.0
var _rames_a_quai: bool = true
var _en_gare_t: float = 0.0


func _skieur_en_gare() -> bool:
	return _gare_du_skieur() > 0


## Le skieur est au Perce-Neige : dans une de ses gares ou à bord d'une rame (retour d'utilisateur du 16/11/2026 :
## « arrivé en haut du funi Perce-Neige pour descendre avec, il croyait que j'étais dans le TSD Vanoise à côté » —
## le poste prenait la remontée la plus proche, la gare du Vanoise étant à quelques dizaines de mètres).
func skieur_au_perce_neige() -> bool:
	# (au Funival, voisin du Perce-Neige à Val Claret : c'est lui, ses phares et son pupitre — retour d'utilisateur du
	# 25/11/2026 : « sur le Funival, PHARES n'éteint pas les phares », c'étaient ceux de la rame)
	if skieur != null and remontees != null and remontees.funival_ou(skieur.global_position) != null:
		return false
	return _skieur_en_gare() or _rame_du_skieur() != null


func _gare_du_skieur() -> int:
	if skieur == null or tunnel == null:
		return 0
	var p: Vector3 = skieur.global_position
	for k in range(_zones_gare.size()):
		var e: Array = _zones_gare[k]
		var xf: Transform3D = tunnel.transform_at(e[0])
		var rel: Vector3 = p - xf.origin
		var le_long: float = rel.dot(-xf.basis.z)
		if le_long > e[1] and le_long < e[2] and absf(rel.dot(xf.basis.x)) < e[3] \
				and absf(rel.dot(xf.basis.y) - le_long * 0.08) < 9.0:
			return 0 if skieur.dehors(relief) else k + 1
	return 0


## Le skieur est dans une rame en plein tunnel (loin des deux gares).
func _camera_sous_funival() -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return Funival.actif != null and is_instance_valid(Funival.actif) and cam != null \
		and Funival.actif.sous_la_roche(cam.global_position)


func _skieur_en_tunnel() -> bool:
	# tunnel du Funival : caméra dans son tube ou sa salle amont
	var cam_f: Camera3D = get_viewport().get_camera_3d()
	if Funival.actif != null and is_instance_valid(Funival.actif) and cam_f != null and Funival.actif.sous_la_roche(cam_f.global_position):
		return true
	# rames du Perce-Neige : le skieur porté par une autre (Funival, cabine) n'y est pas — la rame fantôme du PN, prise
	# par défaut, cachait le relief pendant tout le trajet du Funival dès qu'elle était dans son tunnel (18/11/2026)
	var rame: Cabin = _rame_du_skieur()
	if rame == null:
		return false
	var s_r: float = physics.s_render if rame == cabin else physics.ghost_s_render()
	return s_r > 80.0 and s_r < PNConstants.LENGTH - 80.0


## |x| dans le repère de la voiture sous lequel le skieur est « dedans » :
## paroi du tube à 1,64 m, vantaux contre elle, capsule de 0,14 m
const SKIEUR_DEDANS_X: float = 1.25


func _maj_skieur() -> void:
	if skieur == null or commandes_skieur == null:
		return
	# carte des pistes : ses données dès que le domaine existe
	var carte: CartePistes = commandes_skieur.carte
	if carte != null and carte.domaine == null and domaine != null:
		carte.domaine = domaine
		carte.skieur = skieur
		if tunnel != null:
			carte.gares = [tunnel.transform_at(0.0).origin, tunnel.transform_at(PNConstants.LENGTH).origin]
			# vrai tracé du tunnel (tous les 25 m) et rames en direct
			var trace: PackedVector2Array = PackedVector2Array()
			var s_t: float = 0.0
			while s_t < PNConstants.LENGTH:
				var o_t: Vector3 = tunnel.transform_at(s_t).origin
				trace.append(Vector2(o_t.x, o_t.z))
				s_t += 25.0
			var o_f: Vector3 = tunnel.transform_at(PNConstants.LENGTH).origin
			trace.append(Vector2(o_f.x, o_f.z))
			carte.trace_funi = trace
			carte.main = self
	# portes automatiques : elles s'ouvrent devant le skieur
	_presence[0] = skieur.global_position
	PorteAuto.presences = _presence
	# l'automate attend le skieur qui est en gare sans être monté, et ferme
	# les portes dès qu'il est dedans — passé la ligne des portes : debout
	# dans l'embrasure, il est encore « en gare »
	if skieur_auto != null:
		skieur_auto.tick(get_process_delta_time())
	# paliers de quai des portes : en gare seulement (en tunnel, de la porte
	# on descend sur la passerelle — sortie de secours)
	if collisions != null and physics != null:
		var rames_en_gare: bool = physics.s < PNConstants.START_S + 60.0 or physics.s > PNConstants.STOP_S - 60.0
		if rames_en_gare != _paliers_en_gare:
			_paliers_en_gare = rames_en_gare
			collisions.set_paliers_quai(rames_en_gare)
		# seuils des portes : portes fermées seulement
		var fermes: int = 0 if physics.doors_open else 1
		if fermes != _seuils_fermes:
			_seuils_fermes = fermes
			collisions.set_seuils(fermes == 1)
	# vue skieur : vitesse et altitude TOUJOURS (à pied, à ski, en remontée),
	# puis la remontée où l'on est, sinon la piste, et la course contre le
	# fantôme (texte à 5 Hz) — retour d'utilisateur, 23/10/2026
	if skieur.actif and domaine != null:
		var dt: float = get_process_delta_time()
		if skieur.chausse:
			domaine.suivre(skieur, dt)
		_t_info += dt
		if _t_info >= 0.2:
			_t_info = 0.0
			var v_ms: float = skieur.vitesse_ski() if skieur.chausse else Vector2(skieur.velocity.x, skieur.velocity.z).length()
			var ligne: LigneRemontee = null
			if remontees != null and not remontees.a_bord.is_empty():
				ligne = remontees.a_bord[0]
				v_ms = ligne.vitesse_en(ligne._vehicules[int(remontees.a_bord[1])][1]) * ligne.regime()
			elif remontees != null:
				# Funival : dans une rame, la vitesse de la rame (on y monte à pied, sans `a_bord`)
				var fu: LigneRemontee = remontees.funival_ou(skieur.global_position, true)
				if fu != null:
					ligne = fu
					v_ms = absf(fu.vitesse_reelle)
			var info: String = "%d km/h · %d m" % [roundi(v_ms * 3.6), roundi(skieur.global_position.y)]
			# (charge en virage, à ski au-delà de 1,3 g : « je n'arrive pas à prendre 4 g en géant », 01/12/2026)
			if ligne == null and skieur.chausse and skieur.charge_g > 1.3:
				info += " · %.1f g" % skieur.charge_g
			if ligne != null:
				info += " · %s" % ligne.nom_ligne
			else:
				var pi: Array = domaine.piste_sous(skieur.global_position, 1.0)
				_sur_piste = not domaine.hors_piste(skieur.global_position)
				_pique_piste(int(pi[1]))
				if str(pi[0]) != "":
					info += " · %s%s" % [pi[0], (" (%s)" % PistesDonnees.NOMS_COULEURS[pi[1]]) if int(pi[1]) >= 0 else ""]
				elif int(pi[1]) >= 0:
					info += " · piste %s" % PistesDonnees.NOMS_COULEURS[pi[1]]
			if skieur.chausse and domaine.chrono >= 0.0:
				info += " · %s" % DomaineSkiable._mmss(domaine.chrono)
			commandes_skieur.set_info(info)
		if domaine.resultat != "":
			commandes_skieur.message(domaine.resultat, 8.0)
			domaine.resultat = ""
	if _depose_remontee != null or _t_depose > 0.0:
		_poser_sur_gare()
	_gare_skieur = _gare_du_skieur()
	var en_gare: bool = _gare_skieur > 0
	var dedans: bool = false
	# porté par un siège, une cabine ou une perche d'une AUTRE remontée : ni
	# dans la rame ni à l'écoute du funiculaire (l'exploitation du PC le
	# croyait à bord et la sono de la rame le suivait sur un télésiège)
	var sur_rame: bool = skieur.support != null and _rame_du_skieur() != null
	if sur_rame:
		var loc: Vector3 = skieur.support.global_transform.affine_inverse() * skieur.global_position
		dedans = absf(loc.x) < SKIEUR_DEDANS_X
	# à pied dans le tunnel (évacuation) : la rame reste là tant qu'il n'a
	# pas rejoint une gare ou la piste ; les collisions suivent ses pas.
	# « Dans le tunnel » = à moins de 4,5 m de l'axe du tunnel ou de 3 m de
	# la galerie de secours, À PIED — plus « sous la surface » : à ski, le
	# relief traversé par endroits disait « dans le tunnel » et immobilisait
	# le funi (retour d'utilisateur, 08/10/2026 : « ce qui est faux »)
	if skieur.support != null or skieur.chausse:
		_dans_tunnel = false
		_t_dans_tunnel = 9.0
	else:
		_t_dans_tunnel += get_process_delta_time()
		if _t_dans_tunnel > 1.0:
			_t_dans_tunnel = 0.0
			_dans_tunnel = _pres_du_tunnel(skieur.global_position)
	var a_pied_tunnel: bool = skieur.support == null and not skieur.chausse and not en_gare and _dans_tunnel
	if skieur.support == null and collisions != null:
		_t_zone += get_process_delta_time()
		# (à pied, loin du sol au mètre : tout de suite, il passerait au travers avant la seconde)
		if _t_zone > 1.0 or (not skieur.chausse and collisions.sol_depasse(skieur.global_position)):
			_t_zone = 0.0
			collisions.assurer_autour(skieur.global_position)
	# à pied sur la voie (tunnel, galerie) : la rame est IMMOBILISÉE, sans
	# limite de temps — l'exploitation automatique attend, tout départ est
	# refusé, le régulateur tient (retour d'utilisateur, 08/10/2026 : « le funi ne devrait
	# pas pouvoir repartir une fois l'évacuation lancée ; il est reparti, je
	# me suis pris l'autre rame en pleine tête »)
	# hors des gares, à pied : il peut se hisser sur un rebord (GRIMPE_MAX)
	skieur.grimpe = skieur.support == null and not en_gare
	# (ni dans les gares du Funival : quais en gradins à garde-corps, salle amont)
	if skieur.grimpe and Funival.actif != null and is_instance_valid(Funival.actif) and Funival.actif.zone_gare(skieur.global_position):
		skieur.grimpe = false
	if a_pied_tunnel != _voie_occupee:
		# sorti du tunnel à pied, au grand air (galerie de secours) : une pique
		if not a_pied_tunnel and skieur.support == null and not en_gare and skieur.dehors(relief):
			_pique_skieur("SKIEUR_SORTIE", 1.0, 4.5)
		_voie_occupee = a_pied_tunnel
		if not client_mode:
			physics.voie_occupee = a_pied_tunnel
		commandes_skieur.message("Skieur sur la voie : la rame est immobilisée" if a_pied_tunnel
			else "Voie libre : la rame peut repartir", 4.0)
	_maj_issues()
	_piques_occasions(get_process_delta_time(), en_gare, a_pied_tunnel)
	_piques_physique(get_process_delta_time(), _dans_tunnel)
	_securite_skieur()
	commandes_skieur.set_evacuation_possible(evacuation_possible())
	# chaussé ou déchaussé sans le bouton (boucle auto, lâcher de perche, chute, arrivée en gare…) : le
	# bouton suit l'état réel (retour d'utilisateur, 14/11/2026 : « le bouton ne change pas tout seul »)
	if commandes_skieur.chausse_affiche() != skieur.chausse:
		commandes_skieur.set_chausse(skieur.chausse)
	if vues_remontee != null:
		commandes_skieur.set_vue_ligne(vues_remontee.nom() if vues_remontee.possible() else "")
	commandes_skieur.set_exploitation(_exploitation_pc if client_mode else (auto_operator != null and auto_operator.enabled))
	var retenue: bool = (not dedans and (skieur.support != null or en_gare)) \
		or a_pied_tunnel or (skieur_auto != null and skieur_auto.descend())
	# (réseau : on est à bord et un autre joueur est tout près, pas encore monté — on l'attend, 02/12/2026)
	if dedans and not retenue and RemonteesDomaine.autres_joueurs.is_valid() and _gare_skieur > 0:
		for j in RemonteesDomaine.autres_joueurs.call():
			if String(j[1]) != ReseauClient.PN and (j[0] as Vector3).distance_to(skieur.global_position) < Telepherique.R_GROUPE:
				retenue = true
	# ce qu'il entend : 0 rame, 1 gare basse, 2 dehors, 3 gare haute, 4 tunnel
	var ec: int = 0
	if skieur.support != null and not sur_rame:
		ec = 2
	elif skieur.support == null:
		ec = 4 if a_pied_tunnel else (3 if _gare_skieur == 2 else (1 if _gare_skieur == 1 else 2))
	if auto_operator != null:
		auto_operator.a_bord = dedans
		auto_operator.retenue = retenue
		auto_operator.bloque = a_pied_tunnel
	if not mode_skieur:
		ec = 0           # boucle en coulisse : on écoute depuis la cabine
	if audio != null:
		audio.ecoute = ec
	if sons_skieur != null:
		sons_skieur.ecoute = ec
	# la sono de la rame pilotée : dans cette rame, atténuée sur le quai de
	# la gare où elle est, coupée ailleurs (dehors, tunnel, autre rame)
	if announcements != null and mode_skieur:
		var gare_rame: int = 1 if physics.s <= PNConstants.START_S + 5.0 \
			else (2 if physics.s >= PNConstants.STOP_S - 5.0 else 0)
		var e_ann: int = 2
		# dans l'une OU l'autre rame : les deux ont leur sono, qui dit la même
		# chose (retour d'utilisateur, 09/10/2026 : « dans la rame non choisie pour piloter,
		# pas d'annonces »)
		if skieur.support != null and _rame_du_skieur() != null:
			e_ann = 0
		elif skieur.support == null and (ec == 1 or ec == 3) and gare_rame != 0:
			e_ann = 1            # sur le quai, une rame à quai (l'une ou l'autre)
		announcements.set_ecoute_skieur(e_ann)
		if audio != null:
			audio.quai_rame = skieur.support == null and (ec == 1 or ec == 3) and gare_rame != 0
	if client_mode and state_receiver != null:
		# même règle d'attente et de départ pour l'exploitation AUTO du PC,
		# et le gain de la machinerie (quais du haut), au 1/20 près
		var gm: float = snappedf(_gain_machinerie(), 0.05)
		var etat: Array = [dedans, retenue, ec, gm, a_pied_tunnel, skieur_auto != null,
			skieur.support != null and _rame_du_skieur() == cabin_ghost]
		if etat != _skieur_etat_envoye:
			_skieur_etat_envoye = etat
			state_receiver.envoyer({"skieur_etat": etat})
		_envoyer_remontee(get_process_delta_time())
	# CONDUIRE : à côté du siège du poste de la rame pilotée
	var pres: bool = false
	if skieur.support != null and cabin.is_ancestor_of(skieur.support):
		pres = skieur.global_position.distance_to(_position_poste()) < 1.8
	commandes_skieur.set_conduite_possible(pres)


func _envoyer_remontee(delta: float) -> void:
	_t_remontee -= delta
	_t_catalogue -= delta
	_t_remontee_v -= delta
	var lg: LigneRemontee = commandes_skieur.ligne_suivie if commandes_skieur != null and mode_skieur else null
	if _t_remontee > 0.0:
		if _t_remontee_v <= 0.0 and _remontee_envoyee != "" and lg != null and is_instance_valid(lg) and lg.pret \
				and String(lg.name) == _remontee_envoyee:
			_t_remontee_v = 1.0 / 30.0
			state_receiver.envoyer({"remontee_v": lg.exploitation().etat_rapide()})
		return
	_t_remontee = 0.2
	_t_remontee_v = 1.0 / 30.0
	if lg == null or not is_instance_valid(lg) or not lg.pret:
		if _remontee_envoyee != "":
			_remontee_envoyee = ""
			state_receiver.envoyer({"remontee": null})
		return
	var id: String = String(lg.name)
	var cat: bool = id != _remontee_envoyee or _t_catalogue <= 0.0
	if cat:
		_t_catalogue = 5.0
	_remontee_envoyee = id
	var a_bord: bool = remontees != null and lg in remontees.a_bord
	var etat: Dictionary = lg.exploitation().etat_pupitre(a_bord, cat)
	var po: PosteRemontee = commandes_skieur.poste
	if po != null and po.ligne == lg:
		etat["trajet"] = po.texte_trajet()
	state_receiver.envoyer({"remontee": etat})


# --- heure de jeu : jour, aube, crépuscule, nuit (19/11/2026) ------------------------------------------------------

## Toutes les 0,25 s : état du ciel à l'heure de jeu (CycleJour), appliqué au décor non éclairé (paramètres
## globaux des nuanceurs), au ciel, au brouillard, à la lumière du skieur dehors et à ses ombres, à la voûte
## étoilée. De jour (Soleil à +10° et plus), couleurs et intensités sont celles d'avant ; seule la direction du
## Soleil est la vraie.
func _maj_jour(delta: float, dehors: bool) -> void:
	_maj_bandeau(delta)
	_t_jour -= delta
	var cam: Camera3D = get_viewport().get_camera_3d()
	if _t_jour <= 0.0 or etat_jour.is_empty():
		_t_jour = 0.25
		var t: float = HeureJeu.unix_utc()
		etat_jour = CycleJour.etat(t)
		Meteo.modifier_etat(etat_jour)          # (nuages : soleil voilé, ciel gris — météo du jeu)
		var decor: Color = etat_jour["decor"]
		RenderingServer.global_shader_parameter_set("pn_soleil", etat_jour["dir_lumiere"])
		# (rendu de compatibilité : ses nuanceurs relèvent les tons par γ = 0,625 au lieu de la courbe sRGB, bien plus
		# sombre dans les noirs — décor relevé d'autant la nuit, identique de jour)
		pn_jour = Vector3(decor.r, decor.g, decor.b)
		# (caméra dans le tube ou la salle du Funival : ses parois de roche sont du relief, éclairées à toute heure)
		if camera_souterrain_funival():
			pn_jour = Vector3.ONE
		elif _compat:
			pn_jour = Vector3(pow(decor.r, 0.78), pow(decor.g, 0.78), pow(decor.b, 0.78))
		RenderingServer.global_shader_parameter_set("pn_jour", pn_jour)
		# brume du temps sur le relief et la forêt (leurs nuanceurs n'ont pas le brouillard de Godot) : 4,6 / visibilité,
		# couleur de l'horizon du moment (le nuanceur la multiplie ensuite par pn_jour : on l'en divise)
		var hz_m: Color = etat_jour["ciel_horizon"]
		var brume_m: Vector3 = Vector3(hz_m.r / maxf(pn_jour.x, 0.05), hz_m.g / maxf(pn_jour.y, 0.05), hz_m.b / maxf(pn_jour.z, 0.05))
		brume_m = brume_m.clamp(Vector3.ZERO, Vector3(1.5, 1.5, 1.5)).lerp(Vector3(0.80, 0.82, 0.86), 1.0 - Meteo.couverture())
		RenderingServer.global_shader_parameter_set("pn_meteo", Vector4(Meteo.densite_voile() if Meteo.actif else 0.0,
			brume_m.x, brume_m.y, brume_m.z))
		# matériaux non éclairés à couleurs de sommets (véhicules lointains, lignes cuites de la PWA)
		var sous_funi: bool = camera_souterrain_funival()
		var ext_vue: bool = (dehors and not sous_funi) or (cabin != null and cabin.view_mode == Cabin.ViewMode.EXTERIOR)
		meteo_dehors = not sous_funi and ((dehors and lieu_lumiere != 2) or (cabin != null and cabin.view_mode == Cabin.ViewMode.EXTERIOR))
		var teinte: Color = Color(decor.r, decor.g, decor.b).linear_to_srgb()
		# (sous terre, ces couleurs cuites sont celles d'un tunnel éclairé, sans heure : tube et rames du Funival)
		if (lieu_lumiere == 2 and not ext_vue) or sous_funi:
			teinte = Color(1, 1, 1)
		# reflets du ciel : pas sous la roche du Funival (le ciel du jour s'y reflétait, pas celui de la nuit)
		if _env != null:
			var refl: int = Environment.REFLECTION_SOURCE_DISABLED if sous_funi else Environment.REFLECTION_SOURCE_BG
			if _env.reflected_light_source != refl:
				_env.reflected_light_source = refl
		# véhicules (cabines, sièges) en version allégée : couleurs cuites, sans lumière ; la nuit, une lueur chaude
		# s'y ajoute (cabines éclairées de l'intérieur, vues de dehors ou de dedans — retour d'essai du 19/11/2026)
		var ecl0: float = float(etat_jour.get("eclairage", 0.0))
		# remontées (pylônes, galets, sièges, cabines, gares cuites) : la nuit, la teinte bleue et très sombre du décor
		# les rendait toutes du même gris (retour d'essai PWA 1.76.0 du 21/11/2026 : « les sièges sont monochromes,
		# les pneus et tout, les pylônes aussi ») — teinte neutralisée et plancher de luminosité, couleurs lisibles
		var deco_rm: Color = CycleJour.teinte_remontees(decor, float(etat_jour.get("nuit", 0.0)))
		var teinte_rm: Color = teinte if teinte == Color(1, 1, 1) else deco_rm.linear_to_srgb()
		var t_veh: Color = deco_rm + Color(0.42, 0.33, 0.22) * ecl0
		VehiculesLod.materiau_pylones().albedo_color = teinte_rm
		VehiculesLod.materiau_ouverts().albedo_color = teinte_rm
		# ligne construite (pièces éclairées) : métaux ternis la nuit, comme sa version cuite (RemonteeKit.regler_nuit)
		RemonteeKit.regler_nuit(float(etat_jour.get("nuit", 0.0)) if teinte != Color(1, 1, 1) else 0.0)
		VehiculesLod.materiau().albedo_color = teinte if teinte == Color(1, 1, 1) else Color(minf(t_veh.r, 1.0),
			minf(t_veh.g, 1.0), minf(t_veh.b, 1.0)).linear_to_srgb()
		LigneCuite._verrou.lock()
		for m in LigneCuite._materiaux_communs.values():
			if m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
					and (m as StandardMaterial3D).vertex_color_use_as_albedo:
				(m as StandardMaterial3D).albedo_color = teinte_rm
		LigneCuite._verrou.unlock()
		_appliquer_ciel(decor, ext_vue)
		var dsol: Color = Color(decor.r, decor.g, decor.b, 1.0)
		if absf(dsol.r - _decor_sol.r) + absf(dsol.g - _decor_sol.g) + absf(dsol.b - _decor_sol.b) > 0.01:
			_decor_sol = dsol
			_sol_ext = -1                # le sol du ciel est repris par _suite_process
		# brouillard : sa lumière suit le décor dehors (vue extérieure ou skieur), pas dans le tunnel
		if _env != null:
			_env.fog_light_color = FOG_COULEUR * (dsol if ext_vue else Color(1, 1, 1))
			# ciel couvert dehors : le brouillard prend la couleur de l'horizon gris (même teinte que la brume du relief)
			if ext_vue and Meteo.couverture() > 0.0:
				_env.fog_light_color = _env.fog_light_color.lerp(etat_jour["ciel_horizon"] as Color, Meteo.couverture())
		# lumière du skieur dehors : le Soleil, sinon la Lune ; ses ombres portées
		var es: float = etat_jour["energie_soleil"]
		var el: float = etat_jour["energie_lune"]
		var d_l: Vector3 = (etat_jour["dir_soleil"] if es >= el else etat_jour["dir_lune"]) as Vector3
		d_l = Vector3(d_l.x, maxf(d_l.y, 0.07), d_l.z).normalized()       # au moins 4° (ombres rasantes)
		_lumiere_dehors = es + el
		if dehors and _ext_light != null:
			_ext_light.basis = Basis.looking_at(-d_l, Vector3.UP)
			_ext_light.light_energy = _lumiere_dehors
			_ext_light.light_color = (etat_jour["couleur_soleil"] if es >= el else CycleJour.LUMIERE_LUNE) as Color
		if _soleil_relief != null:
			_soleil_relief.basis = Basis.looking_at(-d_l, Vector3.UP)
			_regler_ombres()
		# ciel étoilé et Lune
		var n: float = etat_jour["nuit"]
		if n > 0.003:
			if _voute == null:
				_voute = VouteCeleste.new()
				add_child(_voute)
			_voute.visible = true
			_voute.regler(t, n, etat_jour["dir_soleil"])
		elif _voute != null:
			_voute.visible = false
	if _voute != null and _voute.visible and cam != null:
		_voute.suivre(cam)


## Ombres portées selon la machine (PerfManager) : carte dédiée, 4 tranches sur 600 m (comme avant) ; puce
## intégrée ou machine allégée, 2 tranches sur 350 m et une carte d'ombres de 2 048 px. Le soleil qui les porte
## n'est allumé qu'au cran 0 du PC (Vulkan), comme avant.
func _regler_ombres() -> void:
	var petite: bool = PerfManager.allege or PerfManager.type_gpu == "integre"
	_soleil_relief.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if petite \
		else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_soleil_relief.directional_shadow_max_distance = 350.0 if petite else 600.0
	var atlas: int = 2048 if petite else 4096
	if atlas != _atlas_ombres and not OS.has_feature("web"):
		_atlas_ombres = atlas
		RenderingServer.directional_shadow_atlas_set_size(atlas, true)


## Couleurs du ciel (seulement quand elles changent : le ciel du PC refait ses reflets à chaque réglage).
func _appliquer_ciel(decor: Color, ext_vue: bool) -> void:
	if _env == null or _env.sky == null:
		return
	var ds: Vector3 = etat_jour["dir_soleil"]
	var haut: Color = etat_jour["ciel_haut"]
	var hor: Color = etat_jour["ciel_horizon"]
	if not _ciel_sig.is_empty() and (_ciel_sig[0] as Vector3).dot(ds) > 0.99999 \
			and (_ciel_sig[1] as Color).is_equal_approx(hor) and (_ciel_sig[2] as Color).is_equal_approx(haut) \
			and bool(_ciel_sig[3]) == ext_vue:
		return
	_ciel_sig = [ds, hor, haut, ext_vue]
	var mat: Material = _env.sky.sky_material
	if mat is ShaderMaterial:
		var sm: ShaderMaterial = mat
		sm.set_shader_parameter("haut", Vector3(haut.r, haut.g, haut.b))
		sm.set_shader_parameter("horizon", Vector3(hor.r, hor.g, hor.b))
		# (part de l'ambiante lue dans le ciel : de nuit dehors seulement ; dans un tunnel ou une gare, la même à toute
		# heure — retour d'utilisateur du 19/11/2026)
		var amb: Color = etat_jour["ambiance_ciel"] if ext_vue else CycleJour.AMBIANCE_CIEL_JOUR
		sm.set_shader_parameter("ambiance", Vector3(amb.r, amb.g, amb.b))
		sm.set_shader_parameter("soleil", ds)
		var lu: Color = etat_jour["lueur"]
		sm.set_shader_parameter("lueur", Vector3(lu.r, lu.g, lu.b))
		var cs: Color = etat_jour["couleur_soleil"]
		sm.set_shader_parameter("teinte_soleil", Vector3(cs.r / CycleJour.LUMIERE_JOUR.r, cs.g / CycleJour.LUMIERE_JOUR.g,
			cs.b / CycleJour.LUMIERE_JOUR.b) * smoothstep(-0.02, 0.02, ds.y))
		sm.set_shader_parameter("teinte_nuages", Vector3(decor.r, decor.g, decor.b))
		# (nuages effacés du crépuscule civil à la nuit : ciel dégagé pour les étoiles, retour d'utilisateur du 19/11/2026)
		sm.set_shader_parameter("nuages_jour", smoothstep(-0.12, -0.02, ds.y))
	elif mat is ProceduralSkyMaterial:
		# PWA : mêmes rapports que le ciel du PC, appliqués à son ciel procédural
		var ps: ProceduralSkyMaterial = mat
		var rh: Color = Color(haut.r / CycleJour.CIEL_HAUT_JOUR.r, haut.g / CycleJour.CIEL_HAUT_JOUR.g, haut.b / CycleJour.CIEL_HAUT_JOUR.b)
		var rz: Color = Color(hor.r / CycleJour.CIEL_HORIZON_JOUR.r, hor.g / CycleJour.CIEL_HORIZON_JOUR.g,
			hor.b / CycleJour.CIEL_HORIZON_JOUR.b)
		# (rapports appliqués en linéaire, puis repassés en sRGB : les couleurs du ciel procédural sont en sRGB)
		var ph: Color = PROC_HAUT_JOUR.srgb_to_linear()
		var pz: Color = PROC_HORIZON_JOUR.srgb_to_linear()
		ps.sky_top_color = Color(ph.r * rh.r, ph.g * rh.g, ph.b * rh.b).linear_to_srgb()
		ps.sky_horizon_color = Color(pz.r * rz.r, pz.g * rz.g, pz.b * rz.b).linear_to_srgb()
		# ciel couvert (Meteo) : les rapports gardaient le bleu du ciel procédural — gris de la couche nuageuse
		var kn: float = Meteo.couverture()
		if kn > 0.01:
			var lz: float = ps.sky_horizon_color.get_luminance()
			var gris: Color = Color(0.86, 0.88, 0.91) * clampf(lz * 1.1, 0.0, 1.0)
			ps.sky_top_color = ps.sky_top_color.lerp(gris * 0.95, kn)
			ps.sky_horizon_color = ps.sky_horizon_color.lerp(gris, kn)
	elif mat is PhysicalSkyMaterial:
		(mat as PhysicalSkyMaterial).energy_multiplier = clampf(decor.g, 0.02, 1.0)


## La nuit, en vue skieur : éclairages des gares et des cabines, dameuses et leur câble de treuil, frontales,
## skieurs nocturnes, piques. Rien de tout ça ne se crée de jour (sauf les dameuses au soir, encore clair l'été).
func _maj_nuit(delta: float, dehors: bool) -> void:
	if etat_jour.is_empty() or relief == null:
		return
	var ecl: float = etat_jour["eclairage"]
	var cam: Camera3D = get_viewport().get_camera_3d()
	var pc: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	# éclairage intérieur forcé à la main (ÉCLAIRAGE du pupitre, véhicule où l'on est ; Funival à part)
	var vs_ecl: Array = remontees.vehicule_du_skieur() if remontees != null and remontees.pret and mode_skieur else []
	var n_plaf: float = (vs_ecl[0] as LigneRemontee).exploitation().eclairage_effectif(ecl) if not vs_ecl.is_empty() else -1.0
	var fu_ecl: Funival = Funival.actif if Funival.actif != null and is_instance_valid(Funival.actif) else null
	var n_funi: float = fu_ecl.exploitation().eclairage_effectif(ecl) if fu_ecl != null else ecl
	if eclairages_nuit == null and (ecl > 0.0 or n_plaf > 0.0 or n_funi > 0.0) and remontees != null and remontees.pret:
		eclairages_nuit = EclairagesNuit.new()
		add_child(eclairages_nuit)
		eclairages_nuit.construire(relief, remontees)
	if eclairages_nuit != null:
		var sup: Node3D = skieur.support if skieur != null and (skieur.assis or skieur.embarque) else null
		var tete: Vector3 = skieur.global_position + Vector3(0.0, 1.3, 0.0) if skieur != null else Vector3.ZERO
		var sup2: Node3D = cabine_du_skieur()
		if sup2 != null:
			tete = pc                  # (la caméra est dans la cabine : le plafonnier au-dessus d'elle)
		if sup2 == null:
			sup2 = skieur.support if skieur != null and skieur.support != null else sup
		eclairages_nuit.dans_rame = remontees != null and (remontees.funival_ou(pc, true) != null
			or (skieur != null and remontees.funival_ou(skieur.global_position + Vector3(0, 1.0, 0), true) != null)) \
			or (skieur != null and eclairages_nuit.sous_un_toit(skieur.global_position + Vector3(0, 1.0, 0)))
		eclairages_nuit.regler(ecl if mode_skieur else 0.0, pc, delta, sup2, tete, n_plaf if mode_skieur else -1.0)
		eclairages_nuit.regler_funival(n_funi if mode_skieur else 0.0)
	var damage: bool = mode_skieur and CycleJour.heure_damage(HeureJeu.heure())
	if dameuses == null and damage and domaine != null and domaine.pret:
		dameuses = Dameuses.new()
		add_child(dameuses)
		dameuses.preparer(relief)
	if dameuses != null:
		dameuses.actives = damage
		dameuses.niveau_feux = ecl
		# (PWA : pas de vraies lumières, voir Frontale.lumiere_reelle ; les phares éclairent la neige par LampesDecor)
		dameuses.phares_max = (1 if PerfManager.allege else 2) if Frontale.lumiere_reelle() else 0
	# horizon lointain (mont Blanc), PC et PWA
	if horizon == null and relief != null and relief.pret and HorizonLointain.disponible():
		horizon = HorizonLointain.new()
		horizon.name = "HorizonLointain"
		add_child(horizon)
		horizon.construire()
	# décors détaillés du PC (point 42), quelques secondes après le relief (le relief fin du pack HD arrive ensuite)
	if decor == null and relief != null and relief.pret and DecorPC.disponible():
		_t_decor -= delta
		if _t_decor <= 0.0:
			decor = DecorPC.new()
			decor.name = "DecorPC"
			add_child(decor)
			# entrées du Perce-Neige (bas, haut)
			for s_pn in [0.0, PNConstants.LENGTH]:
				var x_pn: Vector3 = tunnel.transform_at(s_pn).origin
				decor.points_gares.append(Vector2(x_pn.x, x_pn.z))
			if domaine != null:
				decor.hors_piste = func(q: Vector2) -> bool: return domaine.sur_piste(q, DecorPC.R_PISTE) == q and domaine.hors_piste(Vector3(q.x, 0.0, q.y))
			if remontees != null:
				for e_d in remontees.lignes:
					decor.lignes.append(e_d[0])
			decor.construire(relief)
	# fenêtres des villages et des chalets
	if villages == null and ecl > 0.0:
		villages = LumieresVillages.new()
		add_child(villages)
		villages.construire(relief)
	if villages != null:
		villages.regler(ecl, HeureJeu.heure())
	if domaine != null and domaine.skieurs != null:
		domaine.skieurs.nuit = ecl
	if domaine != null and domaine.skieurs != null and not domaine.skieurs.lignes.is_valid() and remontees != null:
		# (flux des skieurs selon le débit réel des remontées proches, point 40)
		domaine.skieurs.lignes = func() -> Array:
			var l: Array = []
			for e in remontees.lignes:
				l.append(e[0])
			return l
	if domaine != null and domaine.faune != null:
		domaine.faune.nuit = ecl
		if not domaine.faune.gares.is_valid() and remontees != null:
			# (chocards : autour des gares des remontées, bouts aval et amont de chaque ligne)
			domaine.faune.gares = func() -> Array:
				var l: Array = []
				for e in remontees.lignes:
					var lg: LigneRemontee = e[0]
					if is_instance_valid(lg) and lg.is_inside_tree():
						l.append(lg.global_transform * Vector3(0, lg.terrain(0.0), 0))
						l.append(lg.global_transform * Vector3(0, lg.terrain(lg.longueur_h()), -lg.longueur_h()))
				return l
	# frontale du joueur : la nuit, à l'air libre
	if skieur != null:
		var on: bool = ecl > 0.35 and skieur.actif and dehors and cabine_du_skieur() == null
		if on and _frontale == null:
			_frontale = Frontale.new(true)
			_frontale.top_level = true
			skieur.add_child(_frontale)
		if _frontale != null:
			_frontale.allumer(on)
			if on:
				_frontale.global_transform = skieur._visuel.global_transform.translated_local(
					Vector3(0.0, Frontale.HAUTEUR, -0.13))
				_frontale.lentille.visible = not skieur.premiere_personne
	_publier_lampes(ecl, pc)
	if not mode_skieur or skieur == null or not skieur.actif or skieur.support != null:
		return
	var lang: String = challenge.lang if challenge != null else "fr"
	# câble de treuil : le toucher, c'est la chute ; s'en approcher, une pique
	if dameuses != null and not skieur.a_terre():
		var pied: Vector3 = skieur.global_position + Vector3(0.0, 0.25, 0.0)
		var dc: float = dameuses.distance_cable(pied)
		if dc < 0.45:
			skieur._chuter()
			if commandes_skieur != null:
				commandes_skieur.pique(PNQuips.pique("NUIT_CABLE_TOUCHE", lang), 7.0)
				commandes_skieur.message("Câble de treuil ! CHAUSSER (E) pour rechausser", 5.0)
			_pique_attente = PIQUE_ECART
		elif dc < 9.0:
			_pique_skieur("NUIT_CABLE_PRES", 1.0)
		var dd: float = dameuses.distance_dameuse(skieur.global_position)
		if dd < 0.25 and skieur.vitesse_ski() > 1.0:
			skieur._chuter()
			if commandes_skieur != null:
				commandes_skieur.pique(PNQuips.pique("NUIT_DAMEUSE_TOUCHE", lang), 7.0)
			_pique_attente = PIQUE_ECART
		elif dd < 28.0:
			_pique_skieur("NUIT_DAMEUSE", 0.8)
	# à ski sur une piste, la nuit : pistes fermées
	if ecl > 0.6 and skieur.chausse and _sur_piste and skieur.vitesse_ski() > 4.0:
		_t_piste_nuit += delta
		if _t_piste_nuit > 6.0:
			_t_piste_nuit = -60.0
			_pique_skieur("NUIT_PISTE_FERMEE", 0.9)
	elif _t_piste_nuit > 0.0:
		_t_piste_nuit = 0.0
	elif _t_piste_nuit < 0.0:
		_t_piste_nuit = minf(0.0, _t_piste_nuit + delta)


## Page haut / Page bas : une heure de jeu de plus ou de moins (l'heure choisie avance ensuite normalement).
func decaler_heure(s: float) -> void:
	HeureJeu.avancer(s)
	_t_jour = 0.0
	var txt: String = "Heure de jeu : " + HeureJeu.libelle()
	if mode_skieur and commandes_skieur != null:
		commandes_skieur.message(txt, 3.0)
	else:
		_flash(txt)


## Lampes qui éclairent la neige (LampesDecor) : frontale du joueur, phares des dameuses, frontales des skieurs
## nocturnes, candélabres des gares ; les plus proches de la caméra d'abord.
func _publier_lampes(ecl: float, pc: Vector3) -> void:
	var l: Array = []
	# phares du Funival, de jour comme de nuit (le tube de la PWA les reçoit par son nuanceur)
	if mode_skieur and Funival.actif != null and is_instance_valid(Funival.actif):
		for e0 in Funival.actif._vehicules:
			var vf: Node3D = e0[0]
			if is_instance_valid(vf) and vf is VehiculeFunival and vf.is_inside_tree() and vf.global_position.distance_to(pc) < 260.0:
				for sp0 in (vf as VehiculeFunival)._phares_l:
					if is_instance_valid(sp0) and (sp0 as SpotLight3D).is_inside_tree() and (sp0 as SpotLight3D).visible:
						l.append(LampesDecor.depuis_projecteur(sp0 as SpotLight3D, 0.8))
	if ecl > 0.02 and mode_skieur:
		if _frontale != null and _frontale.visible and _frontale.lampe != null:
			l.append(LampesDecor.depuis_projecteur(_frontale.lampe))
		if dameuses != null:
			for e in dameuses.engins:
				for sp in e["phares"]:
					l.append(LampesDecor.depuis_projecteur(sp as SpotLight3D))
		if domaine != null and domaine.skieurs != null:
			for fr in domaine.skieurs._frontales:
				if (fr as Frontale).visible and (fr as Frontale).lampe != null and (fr as Frontale).eclaire:
					l.append(LampesDecor.depuis_projecteur((fr as Frontale).lampe))
		if eclairages_nuit != null:
			l.append_array(eclairages_nuit.lampes_decor(pc))
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["p"] as Vector3).distance_squared_to(pc) < (b["p"] as Vector3).distance_squared_to(pc))
	if l.is_empty() and LampesDecor._publiees == 0:
		return
	LampesDecor.publier(l)


## Où est la caméra du skieur pour la lumière (voir lieu_lumiere). Hors vue skieur : 2 (vues du funiculaire).
func _lieu_lumiere(dehors: bool) -> int:
	if not mode_skieur or skieur == null:
		return 2
	if _camera_sous_funival() or skieur_au_perce_neige() or _skieur_en_tunnel():
		return 2
	# tube et salle amont du Funival (souterraine, éclairée à toute heure)
	if camera_souterrain_funival():
		return 2
	if cabine_du_skieur() != null:
		return 1
	# sous le toit d'une gare ouverte (21/11/2026, gare du 3S la nuit sur iPad : « blafard ») : un abri
	if dehors and eclairages_nuit != null and eclairages_nuit.sous_un_toit(skieur.global_position + Vector3(0, 1.0, 0)):
		return 1
	return 0 if dehors else 1


## Cabine fermée (télécabine, 3S, téléphérique, Funival) où le skieur est à bord, sinon null. (À bord, le skieur n'a
## pas de « support » : c'est RemonteesDomaine qui le porte, a_bord = [ligne, véhicule, …].)
func cabine_du_skieur() -> Node3D:
	if remontees == null or remontees.a_bord.is_empty():
		return null
	var lg: LigneRemontee = remontees.a_bord[0]
	if not is_instance_valid(lg) or not (lg.famille.begins_with("cabine") or lg.vaetvient() or lg.tricable()):
		return null
	var i: int = int(remontees.a_bord[1])
	if i < 0 or i >= lg._vehicules.size() or not is_instance_valid(lg._vehicules[i][0]):
		return null
	return lg._vehicules[i][0]


## Couleur de l'ambiante hors nuit : celle du PC, ou celle de la PWA (avec la part de la neige dehors).
func _ambiance_base() -> Color:
	if _compat:
		return AMBIANCE_WEB + (AMBIANCE_WEB_NEIGE if _sol_ext == 2 else Color(0, 0, 0, 0))
	return AMBIANCE_PC


## Préchauffe des nuanceurs de la nuit (19/11/2026, relevé de fluidité de la PWA 1.75.0 : gels de 4,2 s et 3,4 s
## à la première image de nuit, « après le script », compilation de nuanceurs). À l'entrée en vue skieur, de jour
## comme de nuit (l'heure accélérée peut faire tomber la nuit en cours de partie) : un exemplaire minuscule de chaque
## matériau de la nuit est dessiné devant la caméra pendant quelques images, l'émission des vitres est activée (à 0),
## la voûte étoilée construite. Les compilations ont lieu pendant la préparation du skieur, plus à la tombée de la nuit.
func _prechauffer_nuit() -> void:
	if _prechauffe != null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	_prechauffe = Node3D.new()
	_prechauffe.name = "PrechauffeNuit"
	_prechauffe.top_level = true
	add_child(_prechauffe)
	var mats: Array = []
	# matériaux des dameuses (corps : une surface par matériau), flèche, ancrage, câble
	var dm: ArrayMesh = Dameuses.modele()
	var meshes: Array = [dm, Dameuses._maillage_fleche, Dameuses._maillage_ancre, Dameuses._cyl_cable]
	# lentille de frontale, points lumineux (villages, dameuses lointaines), têtes de candélabres
	Frontale.materiau_lentille()
	var sph := SphereMesh.new()
	sph.radius = 0.05
	sph.height = 0.1
	sph.radial_segments = 4
	sph.rings = 2
	mats.append(Frontale._mat_lentille)
	mats.append(PointsLumineux.materiau())
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats.append(mt)
	# vitres : émission activée (à 0) tout de suite
	var vitres: Array = [VehiculeFunival.vitre_funi()]
	for nom in EclairagesNuit.VITRES:
		if nom != "#funi":
			vitres.append(RemonteeKit.mat(nom))
	for v in vitres:
		var sm: StandardMaterial3D = v
		if not sm.emission_enabled:
			sm.emission_enabled = true
			sm.emission = EclairagesNuit.COULEUR
			sm.emission_energy_multiplier = 0.0
		mats.append(sm)
	var kk: Array = [0]
	var poser := func(m: Mesh, mat: Material) -> void:
		var k: int = kk[0]
		var mi := MeshInstance3D.new()
		mi.mesh = m
		if mat != null:
			mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * 0.0002
		mi.position = Vector3(float(k % 8) * 0.0005 - 0.002, float(k / 8) * 0.0005, 0.0)
		kk[0] = k + 1
		_prechauffe.add_child(mi)
	for m2 in meshes:
		if m2 != null:
			poser.call(m2, null)
	for m3 in mats:
		poser.call(sph, m3)
	# voûte étoilée : construite et dessinée une fois (nuit = 1, invisible derrière le reste un instant)
	if _voute == null:
		_voute = VouteCeleste.new()
		add_child(_voute)
	_voute.construire()
	_voute.visible = true
	_prechauffe_n = 4
	_prechauffe.global_transform = cam.global_transform.translated_local(Vector3(0.0, 0.0, -0.3))
	print("[Nuit] préchauffe des nuanceurs de nuit : %d pièces" % int(kk[0]))


func _maj_prechauffe() -> void:
	if _prechauffe == null or _prechauffe_n <= 0:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		_prechauffe.global_transform = cam.global_transform.translated_local(Vector3(0.0, 0.0, -0.3))
	_prechauffe_n -= 1
	if _prechauffe_n == 0:
		_prechauffe.visible = false
		for c in _prechauffe.get_children():
			c.queue_free()
		_t_jour = 0.0              # la voûte reprend son état (cachée de jour)


## Caméra dans le tube ou la salle amont du Funival (souterrains, éclairés à toute heure).
func camera_souterrain_funival() -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam != null and Funival.actif != null and is_instance_valid(Funival.actif) and Funival.actif.pret \
		and Funival.actif.souterrain(cam.global_position)
