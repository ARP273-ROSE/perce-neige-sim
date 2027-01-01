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

const ArretUsager: GDScript = preload("res://scripts/arret_usager.gd")
## Le funiculaire : son état et ses fonctions sont dans Funiculaire ; les noms ci-dessous y renvoient.
var funi: Funiculaire = Funiculaire.new()
var physics: TrainPhysics:
	get: return funi.physics
	set(v): funi.physics = v
var tunnel: TunnelBuilder:
	get: return funi.tunnel
	set(v): funi.tunnel = v
var track: TrackBuilder:
	get: return funi.track
	set(v): funi.track = v
var stations: StationsBuilder:
	get: return funi.stations
	set(v): funi.stations = v
var station_halls: StationHalls:
	get: return funi.station_halls
	set(v): funi.station_halls = v
var relief: ReliefBuilder = null
var machine_room: MachineRoomBuilder:
	get: return funi.machine_room
	set(v): funi.machine_room = v
var sortie_secours: SortieSecours:
	get: return funi.sortie_secours
	set(v): funi.sortie_secours = v
var tunnel_piste: TunnelPiste = null
var lights: TunnelLights:
	get: return funi.lights
	set(v): funi.lights = v
var cabin: Cabin:
	get: return funi.cabin
	set(v): funi.cabin = v
var cabin_ghost: Cabin:
	get: return funi.cabin_ghost
	set(v): funi.cabin_ghost = v
var hud: HUD = null
var audio: TrainAudio:
	get: return funi.audio
	set(v): funi.audio = v
var announcements: Announcements:
	get: return funi.announcements
	set(v): funi.announcements = v
var fault_manager: FaultManager:
	get: return funi.fault_manager
	set(v): funi.fault_manager = v
var auto_operator: AutoOperator:
	get: return funi.auto_operator
	set(v): funi.auto_operator = v
var exploitation_log: ExploitationLog:
	get: return funi.exploitation_log
	set(v): funi.exploitation_log = v
var state_receiver: StateReceiver:
	get: return funi.state_receiver
	set(v): funi.state_receiver = v
var challenge: Challenge:
	get: return funi.challenge
	set(v): funi.challenge = v
var challenge_panel: ChallengePanel:
	get: return funi.challenge_panel
	set(v): funi.challenge_panel = v
var fault_picker: FaultPicker:
	get: return funi.fault_picker
	set(v): funi.fault_picker = v

# Mode de jeu — comme la version PC : normal | challenge (Défi) | panne.
var run_mode: String = "normal"
var _scenario_rame2: bool = false

# Mode CLIENT : démarré avec --client en arg projet, le sim Python pilote
# l'état via UDP. La physique locale + l'auto-op + les annonces auto sont
# désactivés. Le HUD est masqué (Python a son propre HUD).
var client_mode: bool = false
const PanneauSon: GDScript = preload("res://scripts/panneau_son.gd")
var _panneau_son: PanelContainer = null
var pupitre_funi: CanvasLayer = null      # pupitre du funiculaire dans une station Cimes (pupitre_funiculaire.gd)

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

var _physics_accum: float:
	get: return funi._physics_accum
	set(v): funi._physics_accum = v
var _paused: bool:
	get: return funi._paused
	set(v): funi._paused = v
var _light_cull_accum: float = 999.0   # force un 1er culling dès la frame 1
# Éclairage du tunnel (touche J, bouton TUNNEL, ou le sim PC) — demande du
# 03/10/2026 : « rajoute l'option de couper tous les éclairages du tunnel ».
var tunnel_lights_on: bool = true
var _client_s: float:
	get: return funi._client_s
	set(v): funi._client_s = v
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
## Faux : la station n'a pas de funiculaire (table FUNICULAIRE absente de ses données), rien de lui n'est construit et
## l'on arrive à ski. --sans-funiculaire : le même cas, pour les bancs, sur une station qui en a un.
var avec_funiculaire: bool = String((DonneesStation.table("FUNICULAIRE") as Dictionary).get("modele", "")) == "perce_neige" \
		and not "--sans-funiculaire" in OS.get_cmdline_user_args()
## vue 3D embarquée dans le PC : sons du quai et du dehors (le PC joue ceux
## de la rame), dernier état du skieur envoyé au PC
var sons_skieur: SonsSkieur = null
var sons_ski: SonsSki = null             # skis sur la neige, vent de dehors selon l'allure
## pistes balisées, fantôme des descentes d'un utilisateur (à ski)
var domaine: DomaineSkiable = null
var remontees: RemonteesDomaine = null    # remontées mécaniques posées sur le domaine
var traces_neige: TracesNeige = null     # neige fraîche : couloirs du décor, trace des skis
var _skiertest: int = 0                    # --skiertest : 1 = attendre le relief, 2 = fait
## la boucle toute seule (bouton AUTO du skieur, touche X)
var skieur_auto: SkieurAuto = null
var _skieur_en_attente: bool = false   # collisions en préparation : on entre dès qu'elles sont prêtes
var _t_skieur_attente: int = 0         # début de l'attente (ms)
var _t_skieur_prep_msg: float = 0.0    # dernier message d'avancement
## Écran de chargement plein écran du simulateur du funiculaire (scripts/chargement_jeu.gd : lancement, première entrée
## à ski), s'il est là ; jamais sans écran (bancs) ni avec --sans-chargement (captures de contrôle).
const CHARGEMENT_JEU: String = "res://scripts/chargement_jeu.gd"
var _chargement: Node = null


func _avec_chargement() -> bool:
	return DisplayServer.get_name() != "headless" and not "--sans-chargement" in OS.get_cmdline_user_args() \
		and ResourceLoader.exists(CHARGEMENT_JEU)


func _ouvrir_chargement(quel: String) -> void:
	if _avec_chargement() and (_chargement == null or not is_instance_valid(_chargement)):
		_chargement = (load(CHARGEMENT_JEU) as GDScript).call("ouvrir", self, quel)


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
var dameuse_pilote: DameusePilote = null     # la dameuse que le joueur conduit (E près d'une dameuse)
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
var _prechauffe_pas: int = 0
const FOG_COULEUR: Color = Color(0.55, 0.58, 0.65)
## Lumière ambiante la nuit dans une gare ou un véhicule de remontée : chaude, plus basse que celle du jour.
const AMBIENT_ABRI_NUIT: float = 0.32
const AMBIANCE_ABRI: Color = Color(0.78, 0.62, 0.44)
const AMBIANCE_ABRI_WEB: Color = Color(0.58, 0.44, 0.30)   # (plus chaude, moins grise : 21/11/2026)
const K_STRUCTURES_WEB: float = 0.65      # rendu de compatibilité : à 1, l'acier blanc passait la neige de moitié sans lune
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


func _init() -> void:
	funi.main = self


## Taille de l'interface d'après la taille PHYSIQUE de l'écran, pour le jeu lancé seul sur un ordinateur : un bouton
## de 64 unités de toile fait 12 mm, jamais plus (sur un grand écran 4K l'interface, étirée avec la fenêtre, était
## énorme — essai à l'écran du 06/12/2026). Même règle que la fenêtre du simulateur d'origine, qui l'envoyait au
## moteur ; ici le moteur la calcule lui-même. Rien sur le web ni piloté par une fenêtre (elle règle l'échelle).
const UI_BOUTON_MM: float = 12.0

static func facteur_interface(largeur_px: float, hauteur_px: float, dpi: float) -> float:
	if dpi < 50.0 or dpi > 600.0:
		return 1.0
	var k: float = maxf(0.2, minf(largeur_px / 1600.0, hauteur_px / 900.0))
	return clampf(UI_BOUTON_MM / (64.0 * k * 25.4 / dpi), 0.5, 1.0)


func _regler_interface() -> void:
	if client_mode or OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	var w: Window = get_tree().root
	var f: float = facteur_interface(float(w.size.x), float(w.size.y), float(DisplayServer.screen_get_dpi(w.current_screen)))
	if absf(w.content_scale_factor - f) > 0.005:
		w.content_scale_factor = f
		print("[Interface] échelle %.2f (fenêtre %d × %d, %d points par pouce)" % [f, w.size.x, w.size.y, DisplayServer.screen_get_dpi(w.current_screen)])


func _ready() -> void:
	# station authentique mais sans les données du moteur 3D (relief en image, lignes à son format) : on ne lance pas
	# un jeu à moitié décrit, le lanceur l'explique (code 4)
	var porte: Node = get_tree().root.get_node_or_null("CimesPorte")
	if porte != null and not String(porte.code_refus).is_empty():
		set_process(false)      # (station refusée : la porte arrête le moteur, on ne construit rien en attendant)
		return
	if porte != null and porte.station != null and not (porte.manques_3d as PackedStringArray).is_empty():
		print("CIMES_MOTEUR ", JSON.stringify({"ok": false, "code": "station_sans_3d", "manques": Array(porte.manques_3d)}))
		set_process(false)
		get_tree().quit(4)
		return
	LigneRemontee.fermeture = false      # (une scène relancée dans le même processus)
	# tous les textes en 3D en police VECTORIELLE (PolicesJeu, MSDF) : ceux
	# déjà là et tous ceux créés ensuite (09/10/2026)
	get_tree().node_added.connect(func(nd: Node) -> void:
		if nd is Label3D:
			PolicesJeu.equiper(nd as Label3D))
	for l in get_tree().root.find_children("*", "Label3D", true, false):
		PolicesJeu.equiper(l as Label3D)
	get_tree().root.size_changed.connect(_regler_interface)
	_regler_interface.call_deferred()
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
	funi._build_physics()
	if avec_funiculaire:
		funi._build_tunnel()
		funi._build_track()
		funi._build_stations()
		funi._build_station_halls()
	_build_relief()
	# écran de chargement plein écran jusqu'à ce que le relief soit posé (08/12/2026)
	_ouvrir_chargement("depart")
	if avec_funiculaire:
		funi._build_machine_room()
	if station_halls != null and machine_room != null:
		station_halls.build_amont(machine_room)
		funi._portees_gares_funi()
	# le relief s'écarte des gares (bâtiments, place, terrasse, quais)
	if relief != null and station_halls != null:
		for g in [station_halls.gare_aval, station_halls.gare_amont]:
			if g != null:
				relief.amenagements.append(g.amenagement_relief())
	if relief != null:
		relief.amenagements_poses = true
	if _compat:
		funi._remplissage_gares_web()
	if avec_funiculaire:
		funi._build_lights()
		funi._build_cabin()

	if client_mode:
		# Démarre directement la trip pour que la cabine se positionne
		# selon l'état reçu (sinon physics.s = START_S = 20m bloqué)
		physics.trip_started = true
		physics.doors_open = false
		funi._build_state_receiver()
		# météo et bandeau heure / météo aussi sur le PC (la 3D y est en mode client, sans HUD : en plein écran, ni
		# heure réelle ni heure de jeu ni conditions — retour d'essai PC du 01/12/2026)
		_build_meteo()
		# PAS de TrainAudio en mode client : le sim Python joue déjà les
		# versions réelles de TOUT (boucles d'ambiance crossfadées,
		# croisement, buzzers, portes, annonces) — les deux ensemble
		# donnaient un doublon phasé de chaque son pendant le trajet.
	else:
		_build_hud()
		funi._build_audio()
		funi._build_announcements()
		# Écran tactile (iPad) ou navigateur (PWA, même sur PC à la souris :
		# retour du 06/10/2026, « dans le navigateur du PC » il n'y avait
		# aucun bouton) : boutons à l'écran qui émettent les mêmes actions
		# que le clavier.
		# (--tactile : rendus de contrôle de la disposition iPad)
		# (ce sont les commandes de conduite du funiculaire : sans objet dans une station qui n'en a pas, où les
		# commandes du skieur suffisent — page web de la station de démonstration, 06/12/2026)
		if porte != null and porte.station != null:
			_poser_son()
		# station Cimes : le funiculaire a le même pupitre que les autres remontées (le Simulateur Perce-Neige, sans
		# CimesPorte, garde ses commandes de conduite)
		if avec_funiculaire and porte != null and porte.station != null:
			pupitre_funi = (load("res://scripts/pupitre_funiculaire.gd") as GDScript).new()
			pupitre_funi.main = self
			add_child(pupitre_funi)
		elif avec_funiculaire and (DisplayServer.is_touchscreen_available() or OS.has_feature("web") \
				or OS.get_cmdline_user_args().has("--tactile")):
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
			funi._drivetest()
		elif "--skiertest" in OS.get_cmdline_user_args():
			# banc de fluidité de la PWA : vue skieur, puis au pied d'une remontée
			_apply_scenario(false, false, "normal")
			_skiertest = 1
		elif _cmdline_mode() != "":
			# --mode=normal|challenge|panne : démarrage direct dans un mode
			# donné, sans passer par le sélecteur (bancs headless).
			_apply_scenario(false, false, _cmdline_mode())
		elif _depart_domaine or not avec_funiculaire:
			# on arrive à ski (lanceur de Cimes, ou station sans funiculaire) : pas de sélecteur de scénario du
			# funiculaire par-dessus le jeu (essai Windows du 05/12/2026 : il restait affiché devant le skieur)
			_apply_scenario(false, false, "normal")
		else:
			# Sélecteur de scénario (gare de départ + rame + mode de jeu)
			var scen: ScenarioPanel = ScenarioPanel.new()
			scen.name = "ScenarioPanel"
			add_child(scen)
			scen.chosen.connect(_apply_scenario)
	_diag_masquer()
	_prechauffer_rendu()
	print("[PerceNeige3D] Ready.")


func set_tunnel_lights(on: bool) -> void:
	funi.set_tunnel_lights(on)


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


func toggle_cabin_lights() -> void:
	funi.toggle_cabin_lights()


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
	funi._apply_scenario(from_top, rame2, mode)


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
	funi.set_run_mode(mode)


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
	funi.apply_rame(rame2)


# Banc : vérifie le chemin bouton tactile → Input.action_press →
# is_action_pressed → consigne → vitesse, en conduite MANUELLE.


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


# Modes DÉFI et PANNES : notation du trajet + écran de collision + le
# sélecteur de panne manuel. Les trois nœuds existent en permanence ;
# seul le mode courant les active (challenge.enabled / scheduler_enabled).


# Collision (mode Défi) : la physique se fige, l'écran tremble, la panique
# passe en annonce d'évacuation — c'est ChallengePanel qui affiche la
# pique et l'avis passager.


# Nouveau voyage après une collision (bouton NOUVEAU VOYAGE / touche R).
func restart_trip() -> void:
	funi.restart_trip()


## PWA (rendu Compatibility) : ni éclairage indirect, 8 lampes au plus par
## objet — les gares paraissaient dans le noir phares éteints (iPad,
## 07/10/2026). Leurs matériaux reçoivent une luminosité propre (un quart
## de leur couleur) : le hall s'éclaire sans surexposer la cabine, que des
## néons plus forts noyaient.
const REMPLISSAGE_GARE_WEB: float = 0.3


func _build_relief() -> void:
	var t0: int = Time.get_ticks_msec()
	relief = ReliefBuilder.new()
	relief.name = "Relief"
	add_child(relief)
	relief.amenageurs.append(funi._amenagement_sortie_secours)
	relief.amenageurs.append(_amenagement_tunnel_piste)
	relief.amenageurs.append(func() -> Dictionary: return TapisRoulant.amenagement_relief(relief))
	relief.build(tunnel, perf_manager.cran if perf_manager != null else 0)
	print("[Relief] relief de la station : lancé en %d ms"
		% (Time.get_ticks_msec() - t0))


## Tunnel de la piste noire du Tunnel (Pissaillas) : percé dans le relief.
func _amenagement_tunnel_piste() -> Dictionary:
	if tunnel_piste != null or relief == null or not TunnelPiste.prevu():
		return {}
	tunnel_piste = TunnelPiste.new()
	tunnel_piste.name = "TunnelPiste"
	add_child(tunnel_piste)
	return tunnel_piste.amenagement_relief(relief)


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


func _portee_sous(n: Node, d: float) -> void:
	if n is GeometryInstance3D and (n as GeometryInstance3D).visibility_range_end <= 0.0:
		(n as GeometryInstance3D).visibility_range_end = d
	for c in n.get_children():
		_portee_sous(c, d)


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


func _build_hud() -> void:
	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.set_physics(physics)
	if not avec_funiculaire:
		hud.visible = false       # (affichage de conduite du funiculaire : sans objet dans une station qui n'en a pas)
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
	var ns: Node3D = preload("res://scripts/neige_soufflee.gd").new()
	ns.main = self
	add_child(ns)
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


## Boutons et panneaux de l'interface à l'écran. On ne descend pas dans les objets 3D : il n'y a pas d'interface à
## l'écran dessous, et les parcourir tous (trois recherches dans l'arbre entier, chaque seconde) coûtait 50 à 70 ms
## d'un bloc à Tignes — l'à-coup d'une image par seconde relevé sur PC le 05/12/2026 (pire centième à 77 ms).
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


## Le bandeau descend sous les boutons et panneaux qu'il chevaucherait (retour d'essai PWA du 29/11/2026 : « tes infos
## d'heure et de météo sont masquées par les boutons » — rangées de boutons tactiles en haut à gauche et à droite).
func _placer_bandeau() -> void:
	var y: float = 2.0
	var vh: float = get_viewport().get_visible_rect().size.y
	# taille gardée quand l'interface est réduite (4K : content_scale_factor < 1) ; PC plein écran : la barre de boutons Qt
	# recouvre le haut de la vue sans que Godot la connaisse → bandeau en bas (retour d'essai PC/PWA du 02/12/2026)
	var taille: int = roundi(18.0 / clampf(get_tree().root.content_scale_factor, 0.4, 1.0)) if client_mode else PolicesJeu.lisible(13)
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


var _survitesse_prec: int = 0
var _arrivee_pique: bool = false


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
var _t_souterrain: float:
	get: return funi._t_souterrain
	set(v): funi._t_souterrain = v
var _souterrain_cles: String:
	get: return funi._souterrain_cles
	set(v): funi._souterrain_cles = v


func _maj_souterrain(delta: float) -> void:
	funi._maj_souterrain(delta)


## Cimes : le jeu s'ouvre sur le domaine, à ski (--depart=domaine, passé par le lanceur), et non dans la cabine
## d'un appareil en particulier. Les bancs, qui basculent eux-mêmes, ne passent pas l'option.
var _depart_domaine: bool = "--depart=domaine" in OS.get_cmdline_user_args()


func _process_corps(delta: float) -> void:
	if _depart_domaine and relief != null and relief.pret and ((tunnel != null and cabin != null) or not avec_funiculaire) and not client_mode:
		_depart_domaine = false
		if not mode_skieur:
			_entrer_skieur()
	if _skiertest == 1 and relief != null and relief.pret and not client_mode:
		_skiertest = 2
		basculer_skieur()
		if remontees != null and not remontees.lignes.is_empty():
			aller_a_remontee(remontees.lignes[remontees.lignes.size() - 1][0])
		print("[Skiertest] skieur au pied de la remontée")
	if not funi._avancer_funiculaire(delta):
		return
	_suite_process(delta)


var _t_funi_loin: float:
	get: return funi._t_funi_loin
	set(v): funi._t_funi_loin = v
var _funi_loin: bool:
	get: return funi._funi_loin
	set(v): funi._funi_loin = v
const FUNI_LOIN: float = 900.0          # m des deux gares du funiculaire


## Suite de _process (après le funiculaire).
func _suite_process(delta: float) -> void:
	if _ext_light != null and cabin != null:
		_ext_light.visible = cabin.view_mode == Cabin.ViewMode.EXTERIOR
	funi._funi_alarme()
	# relief 3D du massif (vue extérieure seulement), translucide le long
	# du tunnel
	# skieur : à l'air libre, c'est le jour (relief, ciel, soleil) ; dans
	# une rame en plein tunnel, le relief ne sert à rien
	var dehors: bool = mode_skieur and skieur != null and skieur.dehors(relief)
	# skieur dans une gare ou à bord d'un train, caméra dehors (orbite, 3e personne) : le jour et la brume du dehors,
	# pas le brouillard « tunnel » (0,004/m + volumétrique) qui voilait tout l'écran d'une teinte bleutée selon
	# l'angle (retour d'essai iPad du 15/12/2026). Pas dans les rames du funiculaire (Perce-Neige, Funival).
	if not dehors and mode_skieur and skieur != null and relief != null and relief.pret \
			and not (skieur.support != null and skieur.support.get_parent() is Cabin) and not _skieur_en_tunnel():
		var cam_d: Camera3D = get_viewport().get_camera_3d()
		if cam_d != null and SkieurJoueur.lieu_dehors(relief, cam_d.global_position):
			dehors = true
	_maj_jour(delta, dehors)
	if mode_skieur or (skieur != null and skieur.actif):
		_maj_nuit(delta, dehors)
	# (sauf caméra sous la roche du Funival : sa voie et ses véhicules ont la couche de la vue extérieure, que ce soleil
	# éclaire — le tube était 3 fois plus clair que celui du Perce-Neige, protocole du PC du 08/11/2026)
	# (ni dans la salle amont du Funival : le soleil y entrait de jour, pas de nuit — retour d'utilisateur du 19/11/2026)
	if _ext_light != null and dehors and not _camera_sous_funival():
		_ext_light.visible = maxf(_lumiere_dehors, float(etat_jour.get("poids_nuit", 0.0))) > 0.004 and not camera_souterrain_funival()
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
	if relief != null and (cabin != null or not avec_funiculaire):
		# (station sans funiculaire : pas de vue de conduite — le relief n'était jamais montré, sol invisible à
		# l'écran : essais Windows du 05/12/2026, « plan gris uniforme »)
		var vue_ext: bool = cabin != null and cabin.view_mode == Cabin.ViewMode.EXTERIOR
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
				# (skieur dehors : la visibilité du moment seule — le plancher de 0,0005 du tunnel voilait tout à 10 km,
				# retour d'essai du 09/12/2026 : « des Grands Montets une sorte de brume, on voit pas bien les Aiguilles
				# Rouges en face »)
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
	funi._funi_gares(delta)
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
		_appliquer_ambiante(amb, coul, ecl, delta)
	elif _env != null:
		_abri_sans_funiculaire(delta)
	funi._funi_salle_visible()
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
	funi._funi_fin_image(delta)


# Caméra orbitale (vue extérieure) : suivi des doigts pour le pincement.
var _orbit_touches: Dictionary:
	get: return funi._orbit_touches
	set(v): funi._orbit_touches = v
var _orbit_pinch_dist: float:
	get: return funi._orbit_pinch_dist
	set(v): funi._orbit_pinch_dist = v


# Pupitre de la vue cabine (06/10/2026, « faudrait pouvoir appuyer sur ces
# boutons ») : clic gauche ou doigt (émulé en souris) sur une commande. En
# _unhandled_input : les boutons tactiles de l'écran passent avant.
var _commande_tenue: String = ""


func _pupitre_clic(pos: Vector2, enfonce: bool) -> bool:
	return funi._pupitre_clic(pos, enfonce)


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
		# au poste de la dameuse : L lame, F fraise, T treuil, G gyrophare, H phares, B leviers, V caméra
		if mode_skieur and dameuse_pilote != null and (dameuse_pilote.a_bord or dameuse_pilote.passager) and dameuse_pilote.touche(event.keycode):
			get_viewport().set_input_as_handled()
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
		# P : rejoindre un autre joueur du salon (J allume le tunnel du funiculaire)
		if mode_skieur and event.keycode == KEY_P and commandes_skieur != null:
			commandes_skieur.rejoindre()
			return
		if event.keycode in [KEY_F7, KEY_F8] and _panneau_son != null:
			PanneauSon.regler(PanneauSon.niveau + (0.1 if event.keycode == KEY_F8 else -0.1))
			_flash(PanneauSon.dire())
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
		# N : descendre à la prochaine gare intermédiaire d'une ligne continue (ou rester à bord)
		if mode_skieur and event.keycode == KEY_N and remontees != null and remontees.descente_inter_possible():
			remontees.basculer_descente_inter()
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
		funi._touche_conduite(event as InputEventKey)


# --- Caméra orbitale : drag 1 doigt = angle, pincement = zoom, clic
# gauche maintenu = angle, molette = zoom. Dans _input (PAS
# _unhandled_input) : priorité maximale, aucun Control ne peut avaler le
# geste (retour d'essai Safari 2026-07-24 : « marche pas dans la PWA »).
# Actif uniquement en vue EXTÉRIEURE ; les taps sur les boutons tactiles
# restent fonctionnels (on ne consomme pas l'événement).
func _input(event: InputEvent) -> void:
	# (plantages 0xC0000005 du 11/12/2026, 0.2.10, Les 3 Vallées : pile _input → script → script → lecture d'une
	# propriété d'un objet libéré ; en version publiée, Godot ne vérifie pas un objet libéré — rien vers le
	# funiculaire quand la station n'en a pas)
	if avec_funiculaire and is_instance_valid(funi):
		funi._input(event)


# Inversion du sens de marche (touche I / bouton INVERSER) — cas d'usage :
# panne en plein tunnel, on fait demi-tour pour revenir à la gare. Comme le
# PC : arrêt total requis, annonce « retour en gare », puis PRÊT/DÉPART
# relance (sans buzzer en tunnel). En mode AUTO, l'automate se recale et
# relance le départ tout seul.
func toggle_doors() -> void:
	funi.toggle_doors()


func _flash(msg: String) -> void:
	# (à ski l'affichage de conduite est masqué : le message passe par les commandes du skieur — « relevé envoyé »
	# ou « gardé sur cette machine » ne se voyaient pas, essai à l'écran du 06/12/2026)
	if mode_skieur and commandes_skieur != null:
		commandes_skieur.message(msg, 4.0)
	elif hud != null and hud.has_method("flash"):
		hud.flash(msg)


func do_reverse() -> void:
	funi.do_reverse()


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
	if not avec_funiculaire:
		# station sans funiculaire : il n'y a pas de cabine où revenir, on est à ski et on le reste
		if not mode_skieur:
			_entrer_skieur()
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


## Panneau du son (bouton SON), à ski comme au poste.
func ouvrir_son() -> void:
	if _panneau_son != null:
		_panneau_son.visible = not _panneau_son.visible


## Son réglé par le jeu lui-même : partout sauf dans la fenêtre du programme PC.
func _poser_son() -> void:
	PanneauSon.charger()
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "Son"
	cl.layer = 95
	var fond: Control = Control.new()
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(fond)
	_panneau_son = PanneauSon.new()
	_panneau_son.visible = false
	fond.add_child(_panneau_son)
	_panneau_son.position = Vector2(620.0, 60.0)
	add_child(cl)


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
		commandes_skieur.message("BOUCLE : il fait la boucle tout seul (touche B pour reprendre la main)", 4.0)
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
	# (lignes à plusieurs tronçons : en bas du premier)
	while lg.lien(true) != null and lg.lien(true) != lg:
		lg = lg.lien(true)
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
	# (télésiège : à 3,50 m du bord du siège et non du câble — au Bollin les sièges frôlaient la caméra, essai à
	# l'écran du 05/12/2026 ; 0,55 m par place)
	if lg.famille.begins_with("siege"):
		ecart += 0.275 * float(VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 6, ""])[1])
	# (hors des gares des AUTRES lignes : à côté du quai, sinon plus loin le long de la gare, puis dans l'axe derrière la
	# poulie, puis de l'autre côté s'il n'y a pas de chalet — Plan Checrouit, 17/12/2026 : sous le quai de la gare voisine)
	var x_dep: float = cote * (lg.voie * 0.5 + ecart)
	var z_fond: float = lg.z_poulie(true) + lg.voie * 0.5
	var essais: Array = [Vector3(x_dep, 0.0, 6.0), Vector3(x_dep, 0.0, z_fond + 3.0), Vector3(0.0, 0.0, z_fond + 5.0)]
	if not (lg.famille.begins_with("cabine") and lg.style_gare() != "bmf" and not lg.vaetvient()):
		essais.append(Vector3(-x_dep, 0.0, 6.0))
	# (puis de plus en plus loin du premier, en couronnes de 4 m)
	for r in [4.0, 8.0, 12.0, 16.0, 20.0, 24.0]:
		for k in range(8):
			essais.append(essais[0] + Vector3(cos(k * TAU / 8.0), 0.0, sin(k * TAU / 8.0)) * r)
	var p: Vector3 = _depose_hors_gares(lg, xf, essais)
	# funiculaire tout souterrain : devant la bouche de la galerie de la gare aval (la gare est sous le relief)
	if lg is FuniSouterrain:
		p = (lg as FuniSouterrain).depose_a_pied()
	# 3S : la gare (machinerie, fosse du contrepoids) s'étend jusqu'à FOND_GARE derrière le demi-tour ; à 6 m,
	# à côté de la voie, le skieur tombait dans le bâtiment, sous son plancher (essai à l'écran du 09/12/2026,
	# départ des Grands Montets) : déposé derrière la gare, dans l'axe
	if lg.famille == "cabine_3s":
		p = xf * Vector3(0.0, 0.0, Machinerie3S.FOND_GARE + 6.0)
	if lg.teleski():
		# téléski : au bout du couloir de départ, derrière le tapis (à côté de
		# la gare, on tombait dans la tour du téléski voisin — Signal 1 et 2)
		var qd: Vector3 = lg.point_depart_teleski() if not lg._zones.is_empty() \
			else Vector3(lg._x_brin(true), 0.0, LigneRemontee.l_gare_pour(lg.famille))
		# (la file d'attente est à côté de l'axe du départ, où pendent le magasin des perches ou la boucle des enrouleurs)
		p = xf * (TeleskiGare.place_file(lg, 6.6) if not lg._zones.is_empty() else qd + Vector3(signf(qd.x) * (TeleskiGare.decale_file(lg) + 1.0), 0.0, 11.0))
	var amont: Vector3 = -xf.basis.z
	# (gare à l'étage : au pied de la rampe d'accès, tourné vers elle — GareSocle)
	var pied_rampe: Vector3 = GareSocle.acces(lg)
	if pied_rampe != Vector3.INF:
		p = xf * pied_rampe
		amont = -amont
	p.y = relief.hauteur_sol(p.x, p.z) + 0.1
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
	if remontees != null:
		remontees.deposer_vers(lg, p)
	commandes_skieur.message("Au pied de : %s" % lg.nom_ligne, 4.0)
	# la gare se construit à l'approche : une fois prête, il est posé sur son
	# quai (le terrassement domine souvent le relief — il était dedans)
	_depose_remontee = lg
	_derniere_depose = lg
	_point_depose = p


var _depose_remontee: LigneRemontee = null


## Premier des points `essais` (repère de la ligne `lg`, xf) qui ne tombe sur la gare d'aucune autre ligne ; à défaut le premier.
func _depose_hors_gares(lg: LigneRemontee, xf: Transform3D, essais: Array) -> Vector3:
	for e in essais:
		var w: Vector3 = xf * (e as Vector3)
		w.y = relief.hauteur_sol(w.x, w.z) + 0.1
		var libre: bool = true
		if remontees != null:
			for l in remontees.lignes:
				var autre: LigneRemontee = l[0]
				if autre != lg and is_instance_valid(autre) and autre.sous_terrassement(w):
					libre = false
					break
		if libre:
			if e != essais[0]:
				print("[Dépose] %s : point de dépose hors de la gare voisine (essai %d)" % [lg.name, essais.find(e) + 1])
			return xf * (e as Vector3)
	return xf * (essais[0] as Vector3)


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
	var dep: Array = gare.point_terrasse() if amont else gare.point_depart()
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


## Points de départ des édifices de la station (pièce « depart » de l'annexe des édifices) : [[position, cap, nom]…].
func departs_edifices() -> Array:
	var ed: Node = get_node_or_null("Edifices")
	return (ed.get("departs") as Array) if ed != null and ed.get("departs") is Array else []


## Points de départ des trains de la station : un par arrêt de chaque ligne, sur son quai (TrainsDomaine.departs).
## Carte : un clic sur un point de départ d'édifice ou sur un arrêt de train y dépose le skieur, à pied (demande du 13/12/2026 : un point de
## départ au sommet d'un édifice, hors de toute gare aval).
func departs_trains() -> Array:
	var tr: Node = get_node_or_null("Trains")
	return (tr.call("departs") as Array) if tr != null and tr.has_method("departs") and bool(tr.get("pret")) else []


func aller_a_point(p: Vector3, cap: float, nom: String) -> void:
	if skieur == null or not mode_skieur:
		return
	if skieur_auto != null:
		skieur_auto.arreter()
		skieur_auto = null
		commandes_skieur.set_auto(false)
	if remontees != null:
		remontees.quitter()
	if collisions != null:
		collisions.assurer_autour(p)
	p = _sol_d_arrivee(p, p.y)
	skieur.activer(p, cap)
	if skieur.chausse:
		skieur.basculer_ski()
	skieur.support = null
	skieur.refuge = p
	skieur.dernier_sol = p
	_depose_remontee = null
	_derniere_depose = null
	_point_depose = p
	_t_depose = 0.0
	commandes_skieur.message(nom, 4.0)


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
	_deposer_quai_pulse(lg)
	_remonter_skieur()
	_assainir_depose()
	_regard_libre()


## Marche pulsée (Panoramic) : la ligne prête, le skieur passe sur le quai de départ, à 1,8 m de la voie au droit du
## point d'arrêt — déposé à côté de la gare, de l'autre côté de la voie, il était à 14 m du quai derrière les parois de
## la gare de la Pointe Helbronner, sans passage (banc_station du 16/12/2026).
func _deposer_quai_pulse(lg: LigneRemontee) -> void:
	if not (lg.pulsee() and lg.famille.begins_with("cabine") and not lg.vaetvient()) or skieur.embarque:
		return
	var pe: Vector3 = lg.point_embarquement(true)
	var q: Vector3 = lg.global_transform * (pe + Vector3(signf(pe.x) * lg.ecart_quai() if absf(pe.x) > 0.05 else 1.8, 0.0, 0.0))
	if collisions != null:
		collisions.assurer_autour(q)
	q = _sol_d_arrivee(q, q.y)
	skieur.global_position = q
	skieur.velocity = Vector3.ZERO
	skieur.refuge = q
	skieur.dernier_sol = q
	_point_depose = q
	if remontees != null:
		remontees.deposer_vers(lg, q)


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
	# (marche pulsée : posé exprès sur le quai, DANS la gare — l'écarter le mettait 5 ou 15 m dehors, sans passage vers
	# les cabines, banc du 25/12/2026 ; on ne choisit que le regard)
	var sur_quai: bool = lg0 != null and lg0.pulsee() and lg0.famille.begins_with("cabine") and not lg0.vaetvient()
	if int(r[1]) >= 100 and lg0 != null and not parti and not sur_quai:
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
				remontees.deposer_vers(lg0, q)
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
	# (au niveau du quai de sa remontée, il n'est pas perché, même loin au-dessus du relief)
	var y_q: float = _y_quai_depose()
	var perche: bool = p.y - relief.hauteur_sol(p.x, p.z) > PERCHE_MAX and (is_nan(y_q) or absf(p.y - y_q) > 1.0)
	# (dans un mur, ou sans la place de tenir debout là où il est : la tête dans le sol du dessus)
	var dedans: bool = skieur.enferme() or (skieur.is_on_floor() and skieur.sols_debout(p.x, p.z, p.y + 0.5, p.y - 0.5, TETE_LIBRE).is_empty())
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


## Hauteur d'arrivée d'une téléportation en (p.x, p.z), quand plusieurs sols se superposent (relief, plancher d'édifice,
## quai, toit) : parmi ceux où le skieur tient debout, la tête libre de TETE_LIBRE m (SkieurJoueur.sols_debout), le plus
## proche de la hauteur visée `y_vise`, cherché de y_haut à y_bas. Avant, le premier sol
## trouvé sous un plafond de 3 m était pris sans regarder la place au-dessus : arrivé entre deux sols, la tête dans
## celui du haut, on restait coincé (retour d'essai à l'écran du 13/12/2026). Vector3.INF si aucun sol ne convient.
const TETE_LIBRE: float = 0.3          # m (ESTIMÉ : de quoi marcher sans se cogner)


func _sol_debout(p: Vector3, y_haut: float, y_bas: float, y_vise: float) -> Vector3:
	var mieux: float = INF
	for y in skieur.sols_debout(p.x, p.z, y_haut, y_bas, TETE_LIBRE):
		if absf(y - y_vise) < absf(mieux - y_vise):
			mieux = y
	return Vector3(p.x, mieux + 0.1, p.z) if mieux != INF else Vector3.INF


## Point d'arrivée d'une téléportation visée en p, à la hauteur y_ref : le sol qui convient à la verticale
## (_sol_debout, à 3 m près), sinon le plus proche autour, dans 30 m ; à défaut p.
func _sol_d_arrivee(p: Vector3, y_ref: float) -> Vector3:
	for r in [0.0, 1.5, 3.0, 4.5, 6.0, 8.0, 10.0, 13.0, 16.0, 20.0, 25.0, 30.0]:
		var n: int = 1 if r == 0.0 else 16
		for k in range(n):
			var a: float = k * TAU / n
			var q: Vector3 = _sol_debout(p + Vector3(cos(a) * r, 0.0, sin(a) * r), y_ref + 3.0, y_ref - 3.0, y_ref)
			if q != Vector3.INF:
				return q
	return p


## Altitude du quai aval de la remontée au pied de laquelle on vient d'être déposé (NAN : aucune, ou pas encore prête).
func _y_quai_depose() -> float:
	var lg: LigneRemontee = _derniere_depose if is_instance_valid(_derniere_depose) else null
	if lg == null or not lg.pret:
		return NAN
	return (lg.global_transform * Vector3(0.0, lg.terrain(0.0), 0.0)).y


func _remonter_skieur() -> void:
	var p: Vector3 = skieur.global_position
	# parmi les sols praticables à sa verticale (jamais plus bas que ses pieds) : le plus haut à moins de 3 m — au-delà,
	# c'est un toit ou le dessus d'un mur, pas le sol sur lequel il aurait dû être posé (linteau d'une porte du Funival
	# amont, 7 m plus haut, puis chute ; toit du chalet de Solaise — sonde de parcours du 16/11/2026) ; déposé au pied
	# d'une remontée dont le quai est plus haut que lui, le plus proche du niveau de ce quai, jusqu'à 3 m au-dessus (un
	# quai bâti à plus de 3 m du relief passait pour un toit : on restait dessous, entre le relief et lui — Helbronner,
	# retour d'essai à l'écran du 13/12/2026)
	var haut: float = p.y + 3.0
	var vise: float = haut
	var y_q: float = _y_quai_depose()
	if not is_nan(y_q) and y_q > p.y + 0.15:
		haut = y_q + 3.0
		vise = y_q
	var q: Vector3 = _sol_debout(p, haut, p.y - 2.0, vise)
	if q != Vector3.INF and q.y - 0.1 > p.y + (0.15 if _depose_remontee == null else -0.05):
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
	if dameuse_pilote != null and dameuse_pilote.a_bord:
		dameuse_pilote.descendre()
		return
	if dameuse_pilote != null and dameuse_pilote.passager:
		dameuse_pilote.descendre_passager()
		return
	if remontees != null and remontees.sur_perche():
		basculer_ski()
		return
	# assis dans une cabine à quai, portes pas encore en fermeture : on en ressort (refus poli sinon)
	if remontees != null and remontees.ressortir_cabine() != "":
		return
	if commandes_skieur != null and commandes_skieur.vient_de_lacher():
		return
	if arret_usager():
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
	if dameuse_pilote != null and dameuse_pilote.peut_monter():
		dameuse_pilote.monter()
		return
	basculer_ski()


## Bouton d'arrêt d'urgence des usagers, s'il est à portée (touche E, bouton STOP).
func arret_usager() -> bool:
	var lg: LigneRemontee = ArretUsager.du_skieur(remontees, skieur)
	if lg == null:
		return false
	var m: String = ArretUsager.appuyer(lg, [
		domaine.skieurs.a_terre if domaine != null and domaine.skieurs != null else [],
		reseau.dessin.a_terre if reseau != null and reseau.dessin != null else []])
	if commandes_skieur != null:
		commandes_skieur.message(m, 4.0)
	return true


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
	if dameuse_pilote != null and (dameuse_pilote.a_bord or dameuse_pilote.passager):
		return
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
	return funi._rame_du_skieur()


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
	if sons_ski != null:
		sons_ski.domaine = domaine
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
	if tunnel != null:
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
	sons_ski = SonsSki.new()
	sons_ski.name = "SonsSki"
	sons_ski.skieur = skieur
	sons_ski.domaine = domaine
	add_child(sons_ski)
	traces_neige = TracesNeige.new()
	traces_neige.preparer(self)
	add_child(traces_neige)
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
	if not avec_funiculaire:
		commandes_skieur.retirer_funiculaire()
	if not mode_skieur:
		commandes_skieur.visible = false
	vues_remontee = VuesRemontee.new()
	vues_remontee.name = "VuesRemontee"
	vues_remontee.main = self
	vues_remontee.skieur = skieur
	add_child(vues_remontee)


## Pente écrite au bandeau (demande du 01/01/2027), sans signe : train, celle de la voie en degrés (une décimale) et ‰ ;
## remontée, celle du câble (funiculaire : de la voie) là où l'on est, en degrés et % ; à ski, celle de la neige sous soi.
func _texte_pente(ligne: LigneRemontee, pente_train: float) -> String:
	if not is_nan(pente_train):
		return (" · %.1f° (%d ‰)" % [rad_to_deg(atan(absf(pente_train))), roundi(absf(pente_train) * 1000.0)]).replace(".", ",")
	var t: float = NAN
	if ligne != null:
		var i: int = int(remontees.a_bord[1]) if not remontees.a_bord.is_empty() else -1
		t = ligne.pente_locale(i, skieur.global_position)
	elif skieur.support != null and _rame_du_skieur() != null:
		# (funiculaire du Perce-Neige : la caisse suit la voie)
		var z: Vector3 = skieur.support.global_basis.z.normalized()
		t = z.y / maxf(Vector2(z.x, z.z).length(), 0.001)
	elif skieur.chausse and relief != null and relief.pret:
		var n: Vector3 = relief.normale_sol(skieur.global_position.x, skieur.global_position.z, 1.0)
		t = Vector2(n.x, n.z).length() / maxf(n.y, 0.001)
	if not is_finite(t):
		return ""
	return " · %d° (%d %%)" % [roundi(rad_to_deg(atan(absf(t)))), roundi(absf(t) * 100.0)]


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
	elif Meteo.visibilite() < 800.0:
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
	var vent: float = Meteo.a_altitude("vent", p.y)
	var air_dehors: float = (v_monde - Meteo.vent_monde(float(ms) / 1000.0, p.y)).length()
	var air: float = 0.0 if abri in ["cabine", "bulle", "tunnel"] else air_dehors
	var res: float = Meteo.ressenti(temp, air)
	var neige: bool = Meteo.a_altitude("neige", p.y) > 0.3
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
	elif Meteo.a_altitude("nuages", p.y) < 0.2 and temp > -10.0 and float(etat_jour.get("h_soleil", 90.0)) > 5.0:   # (pas de grand soleil la nuit)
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
			if absf(l.x - lg.decalage_axe(-l.z)) > 30.0 or -l.z < -40.0 or -l.z > lg.longueur_h() + 40.0:
				continue
			for py in lg.pylones:
				if absf(-l.z - float(py["d"])) < 4.0 and absf(l.x - float((py as Dictionary).get("x", 0.0))) < 4.0:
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


func pn_drapeaux() -> int:
	return funi.pn_drapeaux()


func appliquer_pn_drapeaux(b: int) -> void:
	funi.appliquer_pn_drapeaux(b)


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
		# (« STOP_… » : réponse à un appui du joueur sur le bouton d'arrêt d'urgence, dite sans attendre le délai des piques)
		if not commandes_skieur.pique(String(paire[1]) if lang == "en" else String(paire[0]), 6.0, evt.begins_with("STOP_") and evt != "STOP_REPRISE"):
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
		collisions.construire(self, funi.zones_collisions())
	if not collisions.pret:
		# par tranches sur quelques images (pas de gel) : on entre dès que
		# c'est prêt (_process) ; le message reste affiché, avec
		# l'avancement, et le PC le reçoit (retour d'utilisateur, 08/10/2026 : « on ne sait
		# pas si ça marche ou pas, il n'y a pas de message »)
		if not _skieur_en_attente:
			_skieur_en_attente = true
			_t_skieur_attente = Time.get_ticks_msec()
			_skieur_prep("Préparation du décor du skieur…")
			_ouvrir_chargement("skieur")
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
		# voiture du poste de tête (va-et-vient : arrière à la descente)
		funi.poser_skieur_au_poste(skieur)
	elif not _skieur_place and station_halls != null and station_halls.gare_aval != null:
		# départ d'en bas : sur la place ; d'en haut : à table sur la terrasse
		var dep: Array = funi.depart_en_gare()
		skieur.activer(dep[0], dep[1])
		skieur.refuge = dep[0]
		_skieur_place = true
	elif not _skieur_place and not avec_funiculaire:
		# station sans funiculaire : on arrive au point de départ de la station, à défaut au pied de sa première remontée
		var dep_s: Array = _depart_sans_funiculaire()
		skieur.activer(dep_s[0], dep_s[1])
		skieur.refuge = dep_s[0]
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
	if cabin != null:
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


const DEPART_DEVANT: Vector2 = Vector2(42.0, 14.0)      # m devant la gare, m à droite de la ligne


## Point d'arrivée du skieur dans une station sans funiculaire : [position, cap]. Table DEPART_SKIEUR de la station
## (lat, lon, cap en degrés) ; sans elle, 12 m à côté du départ de la première remontée, face à elle.
func _depart_sans_funiculaire() -> Array:
	var d: Dictionary = DonneesStation.table("DEPART_SKIEUR")
	var w: Vector2 = Vector2.ZERO
	var cap: float = deg_to_rad(float(d.get("cap", 0.0)))
	if d.has("lat") and d.has("lon"):
		w = RemonteesDomaine.monde(float(d["lat"]), float(d["lon"]))
	elif not RemonteesDonnees.LIGNES.is_empty():
		var D: Dictionary = RemonteesDonnees.LIGNES[0]
		# (remontée en plusieurs versions : même départ avec l'ancienne qu'avec l'actuelle)
		for cle_v in VersionsRemontees.posees.values().slice(0, 1):
			for l_v in RemonteesDonnees.LIGNES:
				if String(l_v.get("cle", "")) == String(cle_v):
					D = l_v
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		var u: Vector2 = (b - a).normalized()
		w = a - u * 12.0 + Vector2(-u.y, u.x) * 12.0
		cap = atan2(-u.x, -u.y)
		# (cabines : la gare est un bâtiment, et à côté d'elle on commençait dans la halle ou contre un mur ; devant, sur la
		# neige, sous le départ de la ligne, face à la gare)
		if String(D.get("famille", "")).begins_with("cabine"):
			w = a + u * DEPART_DEVANT.x + Vector2(-u.y, u.x) * DEPART_DEVANT.y
			var vue: Vector2 = (a - w).normalized()
			cap = atan2(-vue.x, -vue.y)
	return [Vector3(w.x, relief.hauteur_sol(w.x, w.y) + 0.3, w.y), cap]


## `garder_boucle` : la BOUCLE (skieur automatique) continue en coulisse —
## le skieur reste actif et visible, portes automatiques, retenue de
## l'exploitation et garde-fous compris ; seuls la vue, le HUD et l'écoute
## reviennent à la cabine. On le retrouve où il en est en revenant.
func _sortir_skieur(garder_boucle: bool = false) -> void:
	mode_skieur = false
	var boucle: bool = garder_boucle and skieur_auto != null and skieur != null
	if not boucle:
		funi._maj_issues(true)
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
		funi.liberer_apres_skieur()
		_voie_occupee = false
		_dans_tunnel = false
	if _bogies_caches != null and is_instance_valid(_bogies_caches):
		_bogies_caches.set_bogies_visibles(true)
	_bogies_caches = null
	if sons_skieur != null:
		sons_skieur.ecoute = 0
	funi.couper_ecoute_skieur()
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
	if pupitre_funi != null:
		pupitre_funi.set_mode_skieur(on)


## Abscisse (le long de la ligne) du skieur, recalculée toutes les 0,5 s.
var _s_skieur_cache: float = 0.0
var _t_s_skieur: float = 9.0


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


func _position_poste() -> Vector3:
	return funi._position_poste()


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
		carte.main = self      # (avec ou sans funiculaire : c'est par lui que la carte dépose le skieur)
		# vrai tracé du tunnel (tous les 25 m) et rames en direct
		funi.decrire_sur_carte(carte)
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
	# seuils des portes : portes fermées seulement
	funi.regler_quais(collisions)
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
			# dans une rame de train (on y monte à pied, elle le porte) : la vitesse de la rame, pas celle de ses pas dans
			# la voiture — « quand le train avance, en haut il y a marqué 0 km/h » (retour d'essai du 13/12/2026)
			var nom_train: String = ""
			var pente_train: float = NAN
			var trains: Node = get_node_or_null("Trains")
			if ligne == null and trains != null and trains.has_method("rame_de"):
				var rame: Dictionary = trains.call("rame_de", skieur)
				if not rame.is_empty():
					v_ms = absf(float((rame["etat"] as Dictionary).get("v", 0.0)))
					nom_train = String(rame["ligne"]["nom"])
					pente_train = trains.call("pente_rame", rame)
			var info: String = "%d km/h · %d m" % [roundi(v_ms * 3.6), roundi(skieur.global_position.y)]
			info += _texte_pente(ligne, pente_train)
			# (charge en virage, à ski au-delà de 1,3 g : « je n'arrive pas à prendre 4 g en géant », 01/12/2026)
			if ligne == null and skieur.chausse and skieur.charge_g > 1.3:
				info += " · %.1f g" % skieur.charge_g
			if ligne != null:
				info += " · %s" % ligne.nom_ligne
			elif nom_train != "":
				info += " · %s" % nom_train
			else:
				var pi: Array = domaine.piste_sous(skieur.global_position, 1.0)
				_sur_piste = not domaine.hors_piste(skieur.global_position)
				_pique_piste(int(pi[1]))
				if str(pi[0]) != "":
					info += " · %s%s" % [pi[0], (" (%s)" % PistesDonnees.NOMS_COULEURS[pi[1]]) if int(pi[1]) >= 0 else ""]
				elif int(pi[1]) >= 0:
					info += (" · piste %s" if int(pi[1]) < PistesDonnees.ITINERAIRE else " · %s") % PistesDonnees.NOMS_COULEURS[pi[1]]
			if skieur.chausse and domaine.chrono >= 0.0:
				info += " · %s" % DomaineSkiable._mmss(domaine.chrono)
			commandes_skieur.set_info(info)
			commandes_skieur.masquer_pique(nom_train != "")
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
			_dans_tunnel = funi._pres_du_tunnel(skieur.global_position)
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
	funi._maj_issues()
	_piques_occasions(get_process_delta_time(), en_gare, a_pied_tunnel)
	_piques_physique(get_process_delta_time(), _dans_tunnel)
	funi._securite_skieur()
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
	# la sono de la rame pilotée : dans cette rame, atténuée sur le quai de
	# la gare où elle est, coupée ailleurs (dehors, tunnel, autre rame)
	# dans l'une OU l'autre rame : les deux ont leur sono, qui dit la même
	# chose (retour d'utilisateur, 09/10/2026 : « dans la rame non choisie pour piloter,
	# pas d'annonces »)
	if not mode_skieur:
		ec = 0           # boucle en coulisse : on écoute depuis la cabine
	if sons_skieur != null:
		sons_skieur.ecoute = ec
	funi.suivre_skieur(skieur, dedans, retenue, a_pied_tunnel, ec)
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
	if cabin != null and skieur.support != null and cabin.is_ancestor_of(skieur.support):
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
		_noms_visibles(4.6 / maxf(Meteo.densite_voile(), 1e-6) if Meteo.actif else INF)
		# matériaux non éclairés à couleurs de sommets (véhicules lointains, lignes cuites de la PWA)
		var sous_funi: bool = camera_souterrain_funival()
		var ext_vue: bool = (dehors and not sous_funi) or (cabin != null and cabin.view_mode == Cabin.ViewMode.EXTERIOR)
		meteo_dehors = not sous_funi and ((dehors and lieu_lumiere != 2) or (cabin != null and cabin.view_mode == Cabin.ViewMode.EXTERIOR))
		Meteo.dehors = meteo_dehors          # (à l'abri — gare, tunnel — le vent ne pousse pas le skieur : Meteo.vent_sol)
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
		# inscriptions et peintures dessinées sans ombrage : la nuit dehors, éclairées comme leur support
		var peint_nuit: bool = float(etat_jour["poids_nuit"]) > 0.5 and teinte != Color(1, 1, 1)
		RemonteeKit.suivre_peintures(VehiculeRemontee._mats_texte)
		if peint_nuit != RemonteeKit.peintures_ombrees:
			for lab in get_tree().get_nodes_in_group(RemonteeKit.GROUPE_PEINT):
				(lab as Label3D).shaded = peint_nuit
		RemonteeKit.eclairer_peintures(peint_nuit, Color(1, 1, 1) if teinte == Color(1, 1, 1) else decor)
		LigneCuite._verrou.lock()
		for m in LigneCuite._materiaux_communs.values():
			if m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
					and (m as StandardMaterial3D).vertex_color_use_as_albedo:
				(m as StandardMaterial3D).albedo_color = teinte_rm
			elif m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
					and not m.has_meta(&"peinture"):
				m.set_meta(&"peinture", true)       # (inscriptions des lignes cuites)
				RemonteeKit.peinture(m, RemonteeKit.PEINT_TEINTE)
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
				# jour blanc : ciel et objets se fondent dans la teinte exacte de la brume du relief, qui se compte en
				# lumière linéaire (Godot convertit la sienne) — sinon les crêtes se découpent sur un ciel plus sombre
				var g_b: float = relief._gamma() if relief != null else 1.0
				var blanc: Color = Color(pow(brume_m.x * pn_jour.x, g_b), pow(brume_m.y * pn_jour.y, g_b), pow(brume_m.z * pn_jour.z, g_b)).linear_to_srgb()
				_env.fog_light_color = _env.fog_light_color.lerp(blanc, Meteo.couverture() * smoothstep(4.6 / 4000.0, 4.6 / 1500.0, Meteo.densite_voile()))
		# lumière du skieur dehors : le Soleil, sinon la Lune ; ses ombres portées
		var es: float = etat_jour["energie_soleil"]
		var el: float = etat_jour["energie_lune"]
		var d_l: Vector3 = (etat_jour["dir_soleil"] if es >= el else etat_jour["dir_lune"]) as Vector3
		d_l = Vector3(d_l.x, maxf(d_l.y, 0.07), d_l.z).normalized()       # au moins 4° (ombres rasantes)
		_lumiere_dehors = es + el
		if dehors and _ext_light != null:
			_ext_light.basis = Basis.looking_at(-d_l, Vector3.UP)
			# (Soleil couché : la lumière du relief, à sa direction et à sa force — CycleJour.DIRECTE_RELIEF)
			var wn: float = etat_jour["poids_nuit"]
			var c_l: Color = (etat_jour["couleur_soleil"] if es >= el else CycleJour.LUMIERE_LUNE) as Color
			if wn > 0.0:
				var nuit_l: Color = Color(pn_jour.x, pn_jour.y, pn_jour.z) * (CycleJour.DIRECTE_RELIEF * _k_structures())
				var ce: Array = CycleJour.couleur_energie((c_l.srgb_to_linear() * _lumiere_dehors).lerp(nuit_l, wn))
				if wn > 0.5:
					_ext_light.basis = Basis.looking_at(-(etat_jour["dir_lumiere"] as Vector3), Vector3.UP)
				_ext_light.light_color = ce[0]
				_ext_light.light_energy = ce[1]
			else:
				_ext_light.light_energy = _lumiere_dehors
				_ext_light.light_color = c_l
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


## Noms des lieux et des sommets : plus au-delà de la visibilité (ils flottaient dans le jour blanc).
var _portee_noms: float = -1.0
func _noms_visibles(vis: float) -> void:
	var portee: float = vis if vis < 30000.0 else 0.0
	if absf(portee - _portee_noms) <= 0.05 * _portee_noms:
		return
	_portee_noms = portee
	for l in get_tree().get_nodes_in_group("relief_lieux"):
		(l as GeometryInstance3D).visibility_range_end = portee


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
	# (aussi le jour : dameuses garées, pilotables — DameusePilote)
	if dameuses == null and mode_skieur and domaine != null and domaine.pret:
		dameuses = Dameuses.new()
		add_child(dameuses)
		dameuses.preparer(relief)
		dameuse_pilote = DameusePilote.new()
		add_child(dameuse_pilote)
		dameuse_pilote.preparer(self)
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
			for s_pn in ([0.0, PNConstants.LENGTH] if tunnel != null else []):
				var x_pn: Vector3 = tunnel.transform_at(s_pn).origin
				decor.points_gares.append(Vector2(x_pn.x, x_pn.z))
			# gares des trains d'une station (Cimes) : pas de bâtiment de la carte par-dessus
			if ResourceLoader.exists("res://cimes/trains_donnees.gd"):
				decor.points_gares.append_array(load("res://cimes/trains_donnees.gd").points_gares())
			if domaine != null:
				decor.hors_piste = func(q: Vector2) -> bool: return domaine.sur_piste(q, DecorPC.R_PISTE) == q and domaine.hors_piste(Vector3(q.x, 0.0, q.y))
				decor.sur_piste = func(q: Vector2) -> bool: return domaine.sur_piste(q, 20.0) != q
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
						if lg.d_crete > 0.0:
							l.append(lg.global_transform * Vector3(0, lg.terrain(lg.d_crete), -lg.d_crete))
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
	if dameuses != null and not skieur.a_terre() and not (dameuse_pilote != null and (dameuse_pilote.a_bord or dameuse_pilote.passager)):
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
	if cabine_du_skieur() != null or _dans_un_train():
		return 1
	# sous le toit d'une gare ouverte (21/11/2026, gare du 3S la nuit sur iPad : « blafard ») : un abri
	if dehors and eclairages_nuit != null and eclairages_nuit.sous_un_toit(skieur.global_position + Vector3(0, 1.0, 0)):
		return 1
	return 0 if dehors else 1


## Stations sans le Perce-Neige (ni rame, ni tunnel, ni physique du funiculaire) : le bloc de l'ambiante ci-dessus
## n'y tourne pas. Avant le 22/12/2026, l'ambiante y restait figée à AMBIENT_ON (0,40) de jour comme de nuit et
## `lieu_lumiere` à 2 : intérieurs des cabines et des gares sous l'ambiante grise la nuit (banc_nuit_vehicules :
## Chamonix, 3 Vallées, Portes du Soleil), journées plus sombres qu'à Tignes. Même règle qu'à Tignes, sans ce qui
## tient au Perce-Neige : dehors, AMBIENT_DEHORS selon la lumière du jour ; à l'abri, AMBIENT_ON ; la nuit, sous un
## toit ou dans une cabine, l'ambiante chaude d'abri.
func _abri_sans_funiculaire(delta: float) -> void:
	var ecl: float = float(etat_jour.get("eclairage", 0.0)) if not etat_jour.is_empty() else 0.0
	lieu_lumiere = _lieu_lumiere(_soleil_skieur)
	var amb: float = AMBIENT_ON
	if mode_skieur and skieur != null and _soleil_skieur and not _camera_sous_funival():
		amb = AMBIENT_DEHORS * (pow(float(etat_jour.get("k_ambiance", 1.0)), 0.6) if _compat
			else float(etat_jour.get("k_ambiance", 1.0)))
	var coul: Color = _ambiance_base()
	if lieu_lumiere == 2 and mode_skieur and camera_souterrain_funival():
		amb = AMBIENT_FUNI_SOUS
		coul = AMBIANCE_NEONS
	_appliquer_ambiante(amb, coul, ecl, delta)


## Pose l'ambiante. Dehors, Soleil couché (poids_nuit), c'est celle du relief (CycleJour.AMBIANTE_RELIEF), sans la part lue
## dans le ciel : une structure non éclairée n'est pas plus claire que la neige. À l'abri la nuit (cabine, voiture de
## train, gare couverte), la lumière chaude de l'intérieur n'éclaire que l'abri (LumiereAbri) ; le dehors, vu de là, reste
## à l'ambiante de la nuit.
const LumiereAbri: GDScript = preload("res://scripts/lumiere_abri.gd")
var _abri: Node3D = null
var _ciel_ambiante: float = -1.0           # part de l'ambiante lue dans le ciel, réglage de jour


func _appliquer_ambiante(amb: float, coul: Color, ecl: float, delta: float) -> void:
	var cle: Variant = null
	var racines: Array = []
	var emprise: Array = []
	if lieu_lumiere == 1 and ecl > 0.0:
		var cab: Node3D = cabine_du_skieur()
		if cab != null or _dans_un_train():
			cle = cab if cab != null else skieur.support
			racines = [cle]
		elif eclairages_nuit != null:
			emprise = eclairages_nuit.gare_autour(skieur.global_position + Vector3(0, 1.0, 0))
			if not emprise.is_empty():
				cle = emprise
				racines = [emprise[5], get_node_or_null("Edifices")]
		# (dans une cabine fermée, la lumière vient de son plafonnier : plus forte ; la PWA n'a que celle-ci)
		var a_nuit: float = AMBIENT_ABRI_NUIT * (9.0 if cab != null else 1.3) if _compat \
			else AMBIENT_ABRI_NUIT * (3.0 if cab != null else 1.2)
		var c_nuit: Color = AMBIANCE_ABRI_WEB if _compat else AMBIANCE_ABRI
		if cle != null:
			racines.append(skieur)              # (le joueur n'est pas une pièce de sa cabine : il y restait noir sur la PWA)
			if _abri == null:
				_abri = LumiereAbri.new()
				add_child(_abri)
			_abri.regler(cle, a_nuit * ecl * (1.0 if _compat else 0.7), c_nuit, racines, delta, emprise)
		else:
			amb = lerpf(amb, a_nuit, ecl)
			coul = coul.lerp(c_nuit, ecl)
	if cle == null and _abri != null:
		_abri.eteindre()
	# dehors, ou à l'abri mais le dehors en vue
	var part_ciel: float = 1.0
	var w: float = float(etat_jour.get("poids_nuit", 0.0)) if not etat_jour.is_empty() else 0.0
	if w > 0.0 and mode_skieur and skieur != null and (cle != null or (lieu_lumiere == 0 and _soleil_skieur)):
		if cle != null and not _soleil_skieur:
			amb = AMBIENT_DEHORS * float(etat_jour.get("k_ambiance", 1.0))
		var jour: Color = coul.srgb_to_linear() * amb
		var nuit: Color = Color(pn_jour.x, pn_jour.y, pn_jour.z) * (CycleJour.AMBIANTE_RELIEF * _k_structures())
		var ce: Array = CycleJour.couleur_energie(jour.lerp(nuit, w))
		coul = ce[0]
		amb = ce[1]
		part_ciel = 1.0 - w
	if _ciel_ambiante < 0.0:
		_ciel_ambiante = _env.ambient_light_sky_contribution
	var pc: float = _ciel_ambiante * part_ciel
	if absf(_env.ambient_light_sky_contribution - pc) > 0.001:
		_env.ambient_light_sky_contribution = pc
	if not _env.ambient_light_color.is_equal_approx(coul):
		_env.ambient_light_color = coul
	_env.ambient_light_energy = move_toward(_env.ambient_light_energy, amb, delta * 1.5)


## Rendu de compatibilité : le relief y sort par sa propre courbe (γ, ReliefBuilder.GAMMA_WEB) et non par celle du moteur ;
## facteur qui remet une structure à la clarté du relief (mesuré : banc_nuit_structures).
func _k_structures() -> float:
	return K_STRUCTURES_WEB if _compat else 1.0


## Le piéton est porté par une voiture de train (22/12/2026, banc_nuit_vehicules : de nuit, il y était « dehors »,
## sous l'ambiante de la nuit, l'intérieur noir hors du plafonnier). Abri, à l'ambiante d'une gare couverte (celle d'une
## cabine, triple, blanchissait le plafond de la voiture, déjà éclairé par ses réglettes).
func _dans_un_train() -> bool:
	return skieur != null and skieur.support != null and is_instance_valid(skieur.support) \
		and skieur.support.has_meta("rame_de_train")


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
	# (avec un écran, la dameuse et la voûte étoilée se construisent chacune dans son image : ensemble, 0,4 s d'un bloc)
	if _prechauffe_pas < 2 and DisplayServer.get_name() != "headless":
		var t0: int = Time.get_ticks_usec()
		if _prechauffe_pas == 0:
			Dameuses.modele()
		elif _voute == null:
			_voute = VouteCeleste.new()
			add_child(_voute)
			_voute.construire()
		if Prof.actif:
			Prof.ajouter("préchauffe %d" % _prechauffe_pas, t0)
		_prechauffe_pas += 1
		get_tree().process_frame.connect(_prechauffer_nuit, CONNECT_ONE_SHOT)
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


## Station sans funiculaire : aucune caméra tant que le skieur n'est pas créé, et la première image 3D (éclairage
## indirect, brouillard en volume, nuanceurs du décor) figeait alors l'écran 1,3 s. Une vue de 64 points du même monde la
## fait pendant que le relief se prépare dans ses fils (28/12/2026).
func _prechauffer_rendu() -> void:
	if avec_funiculaire or _compat or DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	var sv := SubViewport.new()
	sv.name = "PrechauffeRendu"
	sv.size = Vector2i(64, 64)
	sv.msaa_3d = get_viewport().msaa_3d
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.add_child(Camera3D.new())
	add_child(sv)
	get_tree().create_timer(0.5).timeout.connect(sv.queue_free)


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
