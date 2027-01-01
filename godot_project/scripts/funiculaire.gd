class_name Funiculaire
extends RefCounted
## Le funiculaire de la station (Perce-Neige) : son état et ce qui le construit, le fait marcher et l'exploite.
## Sorti de main.gd le 05/12/2026 sans changer une ligne de calcul : les nœuds restent posés sous `main`, aux mêmes
## noms, et main.gd garde pour chaque fonction un renvoi d'une ligne (les autres scripts ne changent pas).
## Ce qui appartient encore à main.gd est atteint par `main.` ; à réduire au fil des tranches suivantes.

const OuvertureJeu: GDScript = preload("res://scripts/ouverture_jeu.gd")
var main: Node3D = null

var physics: TrainPhysics = null
var tunnel: TunnelBuilder = null
var track: TrackBuilder = null
var stations: StationsBuilder = null
var station_halls: StationHalls = null
var machine_room: MachineRoomBuilder = null
var lights: TunnelLights = null
var cabin: Cabin = null
var cabin_ghost: Cabin = null
var audio: TrainAudio = null
var announcements: Announcements = null
var fault_manager: FaultManager = null
var auto_operator: AutoOperator = null
var exploitation_log: ExploitationLog = null
var challenge: Challenge = null
var challenge_panel: ChallengePanel = null
var fault_picker: FaultPicker = null
var sortie_secours: SortieSecours = null
var state_receiver: StateReceiver = null
var _physics_accum: float = 0.0
var _paused: bool = false
var _client_s: float = NAN        # position rendue lissée en mode client
var _t_funi_loin: float = 0.0
var _funi_loin: bool = false
var _t_souterrain: float = 0.0
var _souterrain_cles: String = ""
var _orbit_touches: Dictionary = {}
var _orbit_pinch_dist: float = 0.0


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
	main.add_child(tunnel)
	var p0: Vector3 = tunnel.path_points[0]
	var p10: Vector3 = tunnel.path_points[10]
	var plast: Vector3 = tunnel.path_points[tunnel.path_points.size() - 1]
	print("[Tunnel] %d rings, p0=%s, p10=%s, plast=%s" % [
		tunnel.path_points.size(), p0, p10, plast
	])


func _build_lights() -> void:
	lights = TunnelLights.new()
	lights.name = "TunnelLights"
	main.add_child(lights)
	lights.build(tunnel)


func _build_cabin() -> void:
	cabin = Cabin.new()
	cabin.name = "Cabin"
	cabin.is_ghost = false
	cabin.passing_side = -1.0  # rame 1 sur voie gauche au passing loop
	main.add_child(cabin)
	cabin.set_tunnel(tunnel)
	cabin.set_physics(physics)

	# Ghost (rame 2) — visible à s_ghost = MIROIR_S − physics.s, voie droite au passing loop
	cabin_ghost = Cabin.new()
	cabin_ghost.name = "CabinGhost"
	cabin_ghost.is_ghost = true
	cabin_ghost.passing_side = +1.0
	main.add_child(cabin_ghost)
	cabin_ghost.set_tunnel(tunnel)
	cabin_ghost.set_physics(physics)
	for r in [cabin, cabin_ghost]:
		r.set_pare_brise_simple(PerfManager.cran_courant >= 3)   # (réglé avant que les rames existent)

	# Vue « salle des machines » (O ×2 / bouton VUE) : caméra libre posée
	# dans la gare amont, elle ne suit pas la rame (demande du 2026-09-30).
	if machine_room != null:
		var cam_mr: MachineRoomCamera = MachineRoomCamera.new()
		cam_mr.name = "CameraSalleMachines"
		main.add_child(cam_mr)
		cam_mr.setup(machine_room)
		cabin.camera_machines = cam_mr
		cabin.machine_room = machine_room


func _build_track() -> void:
	track = TrackBuilder.new()
	track.name = "Track"
	main.add_child(track)
	track.build(tunnel)
	Cabin.tag_layer.call_deferred(track, Cabin.LAYER_VOIE)   # vue extérieure
	print("[Track] rails/dalle/câble construits (longueur=%.0fm)" % PNConstants.LENGTH)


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
		var p: Variant = main._centre_visuel(c)
		if p == null:
			continue
		var cible: Node3D = bas if (p as Vector3).distance_to(o_bas) < (p as Vector3).distance_to(o_haut) else haut
		(c as Node).reparent(cible, true)
	MeshMerge.merge(bas, [], "StationsBas")
	MeshMerge.merge(haut, [], "StationsHaut")


func _build_station_halls() -> void:
	station_halls = StationHalls.new()
	station_halls.name = "StationHalls"
	main.add_child(station_halls)
	station_halls.build(tunnel)
	print("[StationHalls] gare aval Val Claret (salle d'attente, cloison vitrée, façade 2018)")


func _build_machine_room() -> void:
	machine_room = MachineRoomBuilder.new()
	machine_room.name = "MachineRoom"
	main.add_child(machine_room)
	machine_room.build(tunnel)
	print("[MachineRoom] deux roues d'entraînement ∅ 4160 mm, câble en huit, 3 moteurs CC construits")


func _build_audio() -> void:
	audio = TrainAudio.new()
	audio.name = "TrainAudio"
	main.add_child(audio)
	audio.set_physics(physics)
	audio.present = main.avec_funiculaire


func _build_announcements() -> void:
	announcements = Announcements.new()
	announcements.name = "Announcements"
	main.add_child(announcements)
	_build_fault_manager()


func _build_auto_operator() -> void:
	auto_operator = AutoOperator.new()
	auto_operator.name = "AutoOperator"
	main.add_child(auto_operator)
	auto_operator.set_physics(physics)
	auto_operator.set_fault_manager(fault_manager)
	_build_exploitation_log()


func _build_exploitation_log() -> void:
	exploitation_log = ExploitationLog.new()
	exploitation_log.name = "ExploitationLog"
	main.add_child(exploitation_log)
	exploitation_log.set_physics(physics)
	_build_game_modes()


func _build_game_modes() -> void:
	challenge = Challenge.new()
	challenge.name = "Challenge"
	main.add_child(challenge)
	challenge.setup(physics, fault_manager)

	challenge_panel = ChallengePanel.new()
	challenge_panel.name = "ChallengePanel"
	main.add_child(challenge_panel)
	challenge_panel.setup(challenge)
	challenge_panel.restart_requested.connect(restart_trip)

	fault_picker = FaultPicker.new()
	fault_picker.name = "FaultPicker"
	main.add_child(fault_picker)
	fault_picker.setup(fault_manager)

	physics.crash_occurred.connect(_on_crash)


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
		await main.get_tree().create_timer(6.5).timeout
		if physics.crashed:
			announcements.play_now("evac")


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
	apply_rame(main._scenario_rame2)
	main._prev_finished = false
	main._prev_trip_started = false
	main._welcome_played = false


## Gares du funiculaire vues de loin : de Leissières ou Bellevarde, à 6-10 km, 65 000 primitives et
## 146 appels pour quelques pixels (relevés du 04/11/2026). Les quais et la salle des machines, sous
## terre, ne se voient jamais de plus loin que le tunnel n'est long.
func _portees_gares_funi() -> void:
	main._portee_sous(station_halls, 5000.0)
	main._portee_sous(stations, 4000.0)
	main._portee_sous(machine_room, 4000.0)


## Défi : pique au départ sauvage portes ouvertes (09/10/2026, « quelques
## petits commentaires sarcastiques adaptés à mes bêtises »).
func _pique_depart_sauvage() -> void:
	if physics == null or main.client_mode:
		return
	var d: bool = physics.depart_portes_ouvertes
	if d and not main._dep_sauvage_prec and PNQuips.libre():
		main._flash(PNQuips.pique("DEPART_SAUVAGE", challenge.lang if challenge != null else "fr"))
	main._dep_sauvage_prec = d


## Survitesse en ligne (chaque nouveau palier) et arrivée trop rapide en gare
## (il faudrait plus de 0,9 m/s² pour s'arrêter au repère) : une pique
## (retour d'utilisateur, 09/10/2026).
func _piques_survitesse() -> void:
	if physics == null or main.client_mode:
		return
	var lang: String = challenge.lang if challenge != null else "fr"
	if physics.overspeed_level > main._survitesse_prec and PNQuips.libre():
		main._flash(PNQuips.pique("SURVITESSE_LIGNE", lang))
	main._survitesse_prec = physics.overspeed_level
	if not physics.trip_started:
		main._arrivee_pique = false
		return
	if physics.finished or main._arrivee_pique:
		return
	var reste: float = (PNConstants.STOP_S - physics.s) if physics.direction > 0 \
		else (physics.s - PNConstants.START_S)
	var v: float = absf(physics.v)
	if reste > 0.0 and reste < 150.0 and v > 3.0 and v * v > 2.0 * 0.9 * reste:
		main._arrivee_pique = true
		if PNQuips.libre():
			main._flash(PNQuips.pique("SURVITESSE_ARRIVEE", lang))


## Portes à la demande (bouton PORTES / touche D). Refus affiché au HUD.
func toggle_doors() -> void:
	if main.client_mode or physics == null:
		return
	var ouvrait: bool = not physics.doors_open
	var v0: float = absf(physics.v)
	var msg: String = physics.toggle_doors()
	# Défi : ouverture en pleine voie, en roulant — une pique (09/10/2026)
	if msg == "" and ouvrait and physics.doors_open and v0 >= 2.0 \
			and physics.challenge_mode and not physics.at_station() and PNQuips.libre():
		main._flash(PNQuips.pique("OUVERTURE_EN_LIGNE", challenge.lang if challenge != null else "fr"))
	if msg != "":
		print("[Portes] " + msg)
		main._flash(msg)


## Embarqué dans le PC (client_mode) : le funiculaire mené par un autre joueur du salon est relayé au pupitre (~10 fois
## par seconde), qui le suit au lieu de rouler de son côté ; null quand ce n'est plus le cas. Sans ça le pupitre
## montrait sa propre rame et ses commandes restaient sans effet sur la 3D (lancement depuis Cimes, 11/12/2026).
var _t_pn_suivi: float = 0.0
var _pn_suivi_envoye: bool = false


func _relayer_pn_suivi(delta: float, suivi: bool) -> void:
	if not main.client_mode or state_receiver == null:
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


func _suivre_pn_reseau(delta: float) -> bool:
	if main.pn_reseau.is_empty() or physics == null:
		return false
	# (programme PC : le pupitre Python mène la rame ici ; la suivre aussi la faisait sauter entre deux positions)
	if main.client_mode:
		main.pn_reseau = {}
		return false
	if main.reseau == null or not main.reseau.connecte:
		main.pn_reseau = {}
		return false
	var age: float = main.reseau.maintenant() - float(main.pn_reseau["tc"])
	if age > 3.0:
		return false
	var v: float = float(main.pn_reseau["v"])
	var cible: float = float(main.pn_reseau["s"]) + v * clampf(age, 0.0, 0.5)
	if absf(cible - physics.s) > 5.0:
		physics.s = cible
	else:
		physics.s += v * delta
		physics.s += (cible - physics.s) * minf(1.0, delta / 0.2)
	physics.s_prev_step = physics.s
	physics.v = v
	physics.direction = int(main.pn_reseau["dir"])
	physics.doors_open = bool(main.pn_reseau["portes"])
	physics.emergency = bool(main.pn_reseau["urg"])
	physics.s_poulie_render = physics.s
	physics.s_render = physics.s
	_client_s = physics.s
	return true


## Commandes du funiculaire partagées en réseau (ReseauClient.PN_CMD) : 1 phares, 2 éclairage de la cabine, 4 éclairage
## du tunnel.
func pn_drapeaux() -> int:
	if physics == null:
		return -1
	return (1 if physics.lights_head else 0) | (2 if physics.lights_cabin else 0) | (4 if main.tunnel_lights_on else 0)


func appliquer_pn_drapeaux(b: int) -> void:
	var cour: int = pn_drapeaux()
	if cour < 0 or cour == b:
		return
	var diff: int = cour ^ b
	if main.client_mode:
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


func _build_stations() -> void:
	stations = StationsBuilder.new()
	stations.name = "Stations"
	main.add_child(stations)
	stations.build(tunnel)
	stations.set_neons_alleges(PerfManager.cran_courant >= 3)   # (le PerfManager règle avant que les gares existent)
	if OS.has_feature("web") or "--fusion-gares" in OS.get_cmdline_user_args():       # 305 surfaces fixes, ~900 tampons WebGL (mesure 03/11/2026)
		_fusionner_gares()
	print("[Stations] Val Claret + Grande Motte construites")


func _build_fault_manager() -> void:
	fault_manager = FaultManager.new()
	fault_manager.name = "FaultManager"
	main.add_child(fault_manager)
	fault_manager.set_physics(physics)
	fault_manager.set_announcements(announcements)
	# Connecte le HUD pour qu'il affiche la panne courante
	if main.hud != null:
		main.hud.set_fault_manager(fault_manager)
	_build_auto_operator()


## Mises à jour visuelles du funiculaire (lumières, câble, galets).
func _maj_funiculaire(delta: float) -> void:
	if not main.avec_funiculaire:
		return
	# Culling des lumières du tunnel à 2 Hz (les ~230 OmniLight3D pèsent
	# sur le clustering Forward+ et le fog volumétrique même hors champ)
	main._light_cull_accum += delta
	if main._light_cull_accum >= 0.5:
		main._light_cull_accum = 0.0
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
	elif main.mode_skieur and main.skieur != null:
		# là où est le SKIEUR : dans la rame d'en face, l'attache de son câble
		# et le bout de câble jusqu'au premier galet restaient cachés (« trop
		# loin » de la rame pilotée) — retour d'utilisateur, 09/10/2026 : « le câble s'enlève
		# avant la rame devant, dans la rame opposée à celle choisie »
		s_cam = _s_du_skieur()
	track.update_galets_rames(physics.s_render, physics.ghost_s_render(), s_cam,
		delta, physics.cable_rupture)


## Le skieur (vue skieur, à l'air libre) est-il à plus de FUNI_LOIN m des
## deux gares ? On masque alors tout ce qui est sous terre.
func _regler_funi_loin() -> void:
	var loin: bool = false
	if main.mode_skieur and main.skieur != null and main.skieur.actif and main.skieur.support == null and not main._dans_tunnel \
			and tunnel != null and cabin != null and cabin.view_mode == Cabin.ViewMode.SKIEUR:
		var p: Vector3 = main.skieur.global_position
		var a: Vector3 = tunnel.transform_at(0.0).origin
		var b: Vector3 = tunnel.transform_at(PNConstants.LENGTH).origin
		loin = Vector2(p.x - a.x, p.z - a.z).length() > main.FUNI_LOIN and Vector2(p.x - b.x, p.z - b.z).length() > main.FUNI_LOIN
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


func _update_announcement_triggers() -> void:
	if announcements == null:
		return

	# Annonce « fermeture des portes » au DÉBUT de la séquence de départ
	# (phase 1 : annonce seule, portes encore ouvertes — la fermeture et
	# le buzzer suivent, chacun son tour).
	if physics.announce_phase_remaining > 0.0 and main._prev_announce_remaining <= 0.0:
		announcements.queue("doors_close")
	main._prev_announce_remaining = physics.announce_phase_remaining

	# Trip vient de démarrer (départ) → log + arme l'annonce d'approche
	if physics.trip_started and not main._prev_trip_started:
		main._welcome_played = false
		if exploitation_log != null:
			exploitation_log.start_trip(physics.direction)

	# Trip vient de se terminer (arrivée) → log
	if physics.finished and not main._prev_finished:
		if exploitation_log != null:
			exploitation_log.end_trip(true)
	main._prev_finished = physics.finished

	# Update des max du voyage en cours chaque frame
	if exploitation_log != null:
		exploitation_log.update_extremes()

	# Détecte nouvelle panne déclenchée pour la logger
	if fault_manager != null:
		var fid: String = fault_manager.get_active_id()
		if fid != "" and fid != main._prev_fault_id and exploitation_log != null:
			exploitation_log.record_fault(fid)
		main._prev_fault_id = fid

	# Portes viennent de s'ouvrir → annonce "sortie des passagers" (arrivée gare).
	# DÉSACTIVÉ (retour d'essai 2026-07-12) : les portes ne s'ouvrent qu'au
	# demi-tour automatique du terminus, donc cette annonce partait
	# systématiquement « juste après le demi-tour » — l'utilisateur l'entendait comme
	# une annonce de panne intempestive. Elle reste diffusable À LA DEMANDE
	# via le bouton ANNONCES (menu tactile). Repasser AUTO_EXIT_ANNOUNCE à
	# true pour restaurer le comportement automatique.
	if main.AUTO_EXIT_ANNOUNCE and physics.doors_open and not main._prev_doors_open:
		# Choix de l'annonce selon où on est arrivé
		if physics.s >= PNConstants.STOP_S - 5.0:
			# Arrivée Grande Motte (haut)
			announcements.queue("exit_upstream")
		elif physics.s <= PNConstants.START_S + 5.0:
			# Arrivée Val Claret (bas)
			announcements.queue("exit_downstream")
		else:
			announcements.queue("exit_left")
		main._exit_announced_for_stop = true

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
	var skieur_descend: bool = main.mode_skieur and main.skieur != null and main.skieur.support != null \
		and _rame_du_skieur() != null \
		and _rame_du_skieur() != (cabin if physics.direction > 0 else cabin_ghost)
	# (en conduite, seulement dans la rame pilotée qui monte)
	var ecoute_montante: bool = physics.direction > 0 or (main.mode_skieur and main.skieur != null
		and main.skieur.support != null and _rame_du_skieur() == cabin_ghost)
	if (physics.trip_started and not main._welcome_played and not skieur_descend and ecoute_montante
			and d_arret > 0.0 and d_arret <= PNConstants.ANNONCE_ARRIVEE_D):
		announcements.queue("welcome")
		main._welcome_played = true

	# Reset du flag exit_announced quand on quitte la station
	if not physics.doors_open and main._exit_announced_for_stop:
		main._exit_announced_for_stop = false

	# Sauvegarde l'état pour la frame suivante
	main._prev_doors_open = physics.doors_open
	main._prev_trip_started = physics.trip_started
	main._prev_direction = physics.direction


func do_reverse() -> void:
	if main.client_mode or physics == null:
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
	if main.run_mode == "challenge" and challenge != null:
		challenge.result_lines = [PNQuips.pique("REVERSE", challenge.lang)]
		challenge.last_score = -1.0
		challenge.review = {}
		challenge.result_t = 6.0
		challenge.result_ready.emit({"quip_only": true})
	if auto_operator != null and auto_operator.enabled:
		auto_operator._enter_initial_state()


## Action d'une commande du pupitre. Embarqué dans le PC (client_mode), la
## rame est pilotée par le PC : seul le geste est montré.
func _commande_pupitre(nom: String, enfonce: bool) -> void:
	if nom == "marche" and enfonce and not main.client_mode and physics != null \
			and cabin.pupitre_en_marche() and absf(physics.v) > 0.05:
		main._flash("Commutateur général : rame en marche")
		return
	cabin.pupitre_appuyer(nom, enfonce)
	if main.client_mode:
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
	# (station Cimes : une commande de conduite de la cabine reprend la main au service AUTO, comme au pupitre)
	if enfonce and main.pupitre_funi != null and (nom.begins_with("rouge_") or nom.begins_with("vite_") or nom == "montee" \
			or nom.begins_with("ouverture_") or nom.begins_with("fermeture_")):
		main.pupitre_funi.conduire()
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
			main._flash("Arrêt électrique engagé" if physics.arret_elec else "Arrêt électrique relâché")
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
			main._flash("Commutateur général sur arrêt")
			return
		if enfonce and physics.arret_elec:
			main._flash("Arrêt électrique engagé : le relâcher d'abord")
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


func set_run_mode(mode: String) -> void:
	if not mode in ["normal", "challenge", "panne"]:
		mode = "normal"
	main.run_mode = mode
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
	if main.hud != null:
		main.hud.set_run_mode(mode)
	if fault_picker != null and mode != "panne" and fault_picker.is_open():
		fault_picker.toggle()


func apply_rame(rame2: bool) -> void:
	main._scenario_rame2 = rame2         # (aussi en mode client : le mode réseau échange tout dans le repère de la rame 1)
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
	if main.hud != null:
		main.hud.set_driver_rame2(rame2)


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
	main._scenario_rame2 = rame2
	main._depart_haut = from_top
	# consigne à 100 % dès le départ hors Défi (en Défi, c'est au conducteur)
	physics.speed_cmd = 0.0 if physics.challenge_mode else 1.0
	print("[Scenario] depart %s, rame %d, mode %s" % [
		"gare haute" if from_top else "gare basse", 2 if rame2 else 1, main.run_mode])


func _drivetest() -> void:
	await main.get_tree().create_timer(1.0).timeout
	# PRÊT/DÉPART refuse une consigne à 0 (comme le PC) : on la monte avant
	physics.speed_cmd = 1.0
	var refus: String = physics.request_depart()
	print("[DriveTest] request_depart lancé%s" % ((" — refusé : " + refus) if refus != "" else ""))
	while not physics.trip_started:
		await main.get_tree().create_timer(0.5).timeout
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
	await main.get_tree().create_timer(6.0).timeout
	Input.action_release("speed_up")
	print("[DriveTest] speed_cmd=%.2f v=%.2f (attendu : cmd>0.9, v>1)"
		% [physics.speed_cmd, physics.v])

	# Diagnostic : --mesh-stats en arg projet → imprime le nombre de vertices
	# par nœud et le total, puis continue normalement. Sert à vérifier que le
	# chunking/échantillonnage adaptatif tient ses promesses.
	if "--mesh-stats" in OS.get_cmdline_user_args():
		main._print_mesh_stats()


func _build_state_receiver() -> void:
	state_receiver = StateReceiver.new()
	state_receiver.name = "StateReceiver"
	main.add_child(state_receiver)
	state_receiver.set_physics(physics)
	state_receiver.cabin = cabin   # bascule de vue pilotée par le PC (O)
	state_receiver.main = main     # application du numéro de rame (1/2)
	# fault_manager peut être set après si besoin (en client mode minimal,
	# on ne le construit pas pour ne pas dupliquer la logique Python)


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
				sm.emission = sm.albedo_color * main.REMPLISSAGE_GARE_WEB
				sm.emission_energy_multiplier = 1.0


## Galerie de secours, de la chambre du tunnel à la piste : dès que les
## altitudes du relief sont lues (son sol les suit), avant les pièces fines
## (son aire et son remblai en font partie).
func _amenagement_sortie_secours() -> Dictionary:
	if sortie_secours != null or tunnel == null or main.relief == null:
		return {}
	sortie_secours = SortieSecours.new()
	sortie_secours.name = "SortieSecours"
	main.add_child(sortie_secours)
	sortie_secours.construire(tunnel, main.relief)
	Cabin.tag_layer.call_deferred(sortie_secours, Cabin.LAYER_VOIE)
	print("[SortieSecours] galerie de %d points, portail à %.1f m" % [sortie_secours.sol.size(), sortie_secours.portail.y])
	return sortie_secours.amenagement_relief(main.relief)


func _handle_continuous_input(delta: float) -> void:
	if main.mode_skieur:
		# le clavier fait marcher le skieur (ZQSD, flèches, Maj) : rien de
		# la conduite ; V bascule 1re / 3e personne
		if Input.is_action_just_pressed("toggle_view") and main.commandes_skieur != null:
			main.commandes_skieur.basculer_vue()
		# (pas de pause ici : P y est REJOINDRE, et le jeu mis en pause ne lisait plus aucune touche — il restait figé ;
		# banc_aide, 22/12/2026)
		return
	if main.pupitre_funi != null:
		for ac in ["speed_up", "speed_down", "brake", "emergency", "ready_depart"]:
			if Input.is_action_just_pressed(ac):
				main.pupitre_funi.conduire()
	if Input.is_action_pressed("speed_up"):
		physics.speed_cmd = clampf(physics.speed_cmd + main.speed_cmd_rate * delta, 0.0, 1.0)
	if Input.is_action_pressed("speed_down"):
		physics.speed_cmd = clampf(physics.speed_cmd - main.speed_cmd_rate * delta, 0.0, 1.0)

	# Frein service : tant que bouton enfoncé. On lève le flag
	# manual_brake_held → le régulateur coupe le couple et met le frein à
	# fond (il ne tire plus contre le frein). Le relâchement rend la main
	# au régulateur (qui redescend brake). Comme le PC (:8499), le frein
	# tenu ABAISSE aussi la consigne (0,8/s) : relâché, la rame ne
	# réaccélère plus toute seule vers la consigne d'avant (audit
	# 07/10/2026 : FREIN 5 s à 12 m/s → 7 m/s, puis retour à 12 tout seul).
	physics.manual_brake_held = Input.is_action_pressed("brake") or main.pupitre_funi != null and main.pupitre_funi.tient("brake")
	if physics.manual_brake_held:
		physics.speed_cmd = maxf(0.0, physics.speed_cmd - 0.8 * delta)

	# Urgence : latch sur press
	if Input.is_action_just_pressed("emergency"):
		physics.emergency = true
		physics.speed_cmd = 0.0
		if main.pupitre_funi != null:
			main.pupitre_funi.conduire()          # (le service AUTO la relâchait comme une urgence parasite et repartait)

	if Input.is_action_just_pressed("toggle_headlights"):
		physics.lights_head = not physics.lights_head
		cabin.set_headlights(physics.lights_head)
		print("[Headlights] %s" % ["ON" if physics.lights_head else "OFF"])

	if Input.is_action_just_pressed("ready_depart"):
		if physics.arret_elec:
			main._flash("Arrêt électrique engagé : le relâcher d'abord")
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
				main._flash(refus)
			else:
				print("[Departure sequence] portes puis buzzer")

	if Input.is_action_just_pressed("pause"):
		_paused = not _paused
		print("[Paused] %s" % _paused)

	if Input.is_action_just_pressed("toggle_view"):
		cabin.toggle_view()
		_orbit_touches.clear()   # plus de doigt fantôme d'une vue à l'autre
		_orbit_pinch_dist = 0.0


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


func _s_du_skieur() -> float:
	var r: Cabin = _rame_du_skieur()
	if r == cabin:
		return physics.s_render
	if r == cabin_ghost:
		return physics.ghost_s_render()
	main._t_s_skieur += main.get_process_delta_time()
	if main._t_s_skieur > 0.5 and tunnel != null:
		main._t_s_skieur = 0.0
		var p: Vector3 = main.skieur.global_position
		var best: float = INF
		var s: float = 0.0
		while s <= PNConstants.LENGTH:
			var d: float = tunnel.transform_at(s).origin.distance_squared_to(p)
			if d < best:
				best = d
				main._s_skieur_cache = s
			s += 20.0
	return main._s_skieur_cache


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
		return main.skieur.global_position
	var car_len: float = cabin.train_length / float(cabin.car_count)
	if cabin.poste_ar:
		var vd: Node3D = cabin._interior_cars[cabin.car_count - 1]
		return vd.global_transform * Vector3(0.0, TrainBodyBuilder.Y_FLOOR + 0.3, car_len * 0.5 - 2.4)
	var v0: Node3D = cabin._interior_cars[0]
	return v0.global_transform * Vector3(0.0, TrainBodyBuilder.Y_FLOOR + 0.3, -car_len * 0.5 + 2.4)


## Gare où se trouve l'auditeur, pour les buzzers de quai (cf. TrainAudio.
## gare_ecoute) : skieur à pied → sa gare ; skieur dans une rame → la gare
## où cette rame est à quai ; vue salle des machines → la gare haute ;
## sinon (conduite) la gare où la rame pilotée est à quai.
func _gare_ecoute() -> int:
	if main.mode_skieur and main.skieur != null and main.skieur.actif:
		if main.skieur.support == null:
			return main._gare_skieur
		var s_r: float = physics.s
		if cabin_ghost != null and cabin_ghost.is_ancestor_of(main.skieur.support):
			s_r = physics.ghost_s_render()
		if s_r <= PNConstants.START_S + 5.0:
			return 1
		return 2 if s_r >= PNConstants.STOP_S - 5.0 else 0
	if cabin != null and cabin.view_mode == Cabin.ViewMode.MACHINES:
		return 2
	if physics.s <= PNConstants.START_S + 5.0:
		return 1
	return 2 if physics.s >= PNConstants.STOP_S - 5.0 else 0


func _rame_du_skieur() -> Cabin:
	if main.skieur == null or main.skieur.support == null:
		return null
	if cabin != null and cabin.is_ancestor_of(main.skieur.support):
		return cabin
	if cabin_ghost != null and cabin_ghost.is_ancestor_of(main.skieur.support):
		return cabin_ghost
	return null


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
			if main.collisions != null:
				main.collisions.set_issues(c, false)


func _pupitre_clic(pos: Vector2, enfonce: bool) -> bool:
	if not enfonce:
		if main._commande_tenue == "":
			return false
		_commande_pupitre(main._commande_tenue, false)
		main._commande_tenue = ""
		return true
	if cabin == null or cabin.view_mode != Cabin.ViewMode.FPV:
		return false
	var nom: String = cabin.pupitre_commande_sous(pos)
	if nom == "":
		return false
	if main._commande_tenue != "":
		_commande_pupitre(main._commande_tenue, false)
	main._commande_tenue = nom
	_commande_pupitre(nom, true)
	return true


## Éclairage intérieur de la cabine (touche C, bouton CABINE) — comme le PC.
func toggle_cabin_lights() -> void:
	if physics == null:
		return
	physics.lights_cabin = not physics.lights_cabin
	print("[Cabine] éclairage %s" % ["allumé" if physics.lights_cabin else "éteint"])


## Allume ou coupe tout l'éclairage du tunnel (néons et leurs tubes). Pour
## une vraie nuit, la lumière ambiante et la teinte du brouillard baissent
## aussi : il ne reste que les phares, l'éclairage des gares, de la salle
## des machines et de la cabine.
func set_tunnel_lights(on: bool) -> void:
	main.tunnel_lights_on = on
	if lights != null:
		lights.set_enabled(on)
	if track != null:
		track.set_loop_lamps(on)     # réglettes de l'évitement
		if on:
			main._light_cull_accum = 999.0      # rallumage dès l'image suivante
	if main._env != null:
		main._env.ambient_light_energy = main.AMBIENT_ON if on else main.AMBIENT_OFF
		main._env.fog_light_energy = main.FOG_LIGHT_ON if on else main.FOG_LIGHT_OFF
		# Noir TOTAL (retour du 03/10 : « éclairages éteints le tunnel doit
		# être dans le noir total, là on le voit ») : le ciel, invisible
		# dans le tunnel, éclairait encore par ses reflets sur les parois
		# lisses ; en qualité haute (vue 3D du PC), l'illumination globale
		# SDFGI et le brouillard volumétrique réinjectaient aussi de la
		# lumière.
		main._env.background_energy_multiplier = 1.0 if on else 0.0
		main._env.sdfgi_energy = 1.0 if on else 0.0
		main._env.volumetric_fog_gi_inject = 0.5 if on else 0.0
		# reflets spéculaires du ciel (pare-brise, rails, parois lisses) :
		# ciel à énergie nulle plutôt que source de reflets désactivée —
		# même effet, sans changer les shaders à chaud (iPad, 05/10/2026)
		main._energie_ciel(1.0 if on else 0.0)
	print("[Tunnel] éclairage %s" % ["allumé" if on else "coupé"])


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


## Garde-fous du skieur (08/10/2026). (1) À pied, une rame EN MARCHE qui
## l'atteint le percute : retour au refuge — pas « embarqué » par la caisse
## (« je me suis pris l'autre rame en pleine tête, ça m'a fait monter à
## bord »). (2) À bord, passé sous le plancher (fente, pénétration), il est
## reposé dessus. (3) À bord, roues et châssis de bogie de SA rame sont
## cachés : ils dépassent dans la voiture.
func _securite_skieur() -> void:
	if cabin == null or main.skieur == null:
		return
	var car_len: float = cabin.train_length / float(cabin.car_count)
	if main.skieur.support == null:
		if absf(physics.v) > 0.3:
			for c in [cabin, cabin_ghost]:
				if c == null:
					continue
				for ci in range(c._car_roots.size()):
					var car: Node3D = c._car_roots[ci]
					var loc: Vector3 = car.global_transform.affine_inverse() * main.skieur.global_position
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
								var lv: Vector3 = v.global_transform.affine_inverse() * main.skieur.global_position
								lv.x = clampf(lv.x, -1.35, 1.35)
								lv.y = TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT + 0.12
								main.skieur.global_position = v.global_transform * lv
								main.skieur.velocity = Vector3.ZERO
								print("[Skieur] glissé sous le plancher, portes fermées : reposé dans la voiture")
							main.skieur.support = v
							main.skieur._support_xf = v.global_transform
							return
						main._skieur_percute()
						return
	elif is_instance_valid(main.skieur.support):
		var loc2: Vector3 = main.skieur.support.global_transform.affine_inverse() * main.skieur.global_position
		# portes fermées, jusqu'au vantail (1,68 m) : sinon on tombait par la
		# baie d'une porte, sous la rame, sur le quai (13/10/2026)
		var r_sup: Cabin = cabin if cabin != null and cabin._interior_cars.has(main.skieur.support) else cabin_ghost
		var x_max: float = 1.15
		if r_sup != null and not (physics.door_leaves_open if r_sup == cabin else physics.ghost_doors_open()):
			x_max = 1.70
		if loc2.y < TrainBodyBuilder.Y_FLOOR - 0.10 and loc2.y > TrainBodyBuilder.Y_FLOOR - 1.0 \
				and absf(loc2.x) < x_max and absf(loc2.z) < car_len * 0.5 - 0.3:
			loc2.x = clampf(loc2.x, -1.35, 1.35)
			loc2.y = TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT + 0.12
			main.skieur.global_position = main.skieur.support.global_transform * loc2
			main.skieur.velocity = Vector3.ZERO
			print("[Skieur] passé sous le plancher : reposé (x %.2f, z %.2f)" % [loc2.x, loc2.z])
	var r: Cabin = _rame_du_skieur()
	for c2 in [cabin, cabin_ghost]:
		if c2 != null:
			c2.skieur_a_bord = main.mode_skieur and c2 == r
	if audio != null:
		audio.rame_en_face = main.mode_skieur and r != null and r == cabin_ghost
	if r != main._bogies_caches:
		if main._bogies_caches != null and is_instance_valid(main._bogies_caches):
			main._bogies_caches.set_bogies_visibles(true)
		main._bogies_caches = r
		if r != null:
			r.set_bogies_visibles(false)


## Une image du funiculaire : entrées, physique à pas fixe, position de rendu, animation. Faux en pause.
func _avancer_funiculaire(delta: float) -> bool:
	delta = OuvertureJeu.pas(delta)
	if cabin_ghost != null:
		cabin_ghost.eclairer_passager(_rame_du_skieur() == cabin_ghost)
	_pique_depart_sauvage()
	_piques_survitesse()
	_maj_souterrain(delta)
	if _paused:
		# (P encore : la touche n'était plus lue une fois en pause, on n'en sortait pas ; banc_aide, 22/12/2026)
		if not main.client_mode and Input.is_action_just_pressed("pause"):
			_paused = false
		return false

	# Inputs continus (désactivés en mode client : Python pilote)
	var pn_suivi: bool = _suivre_pn_reseau(delta)
	_relayer_pn_suivi(delta, pn_suivi)
	if pn_suivi:
		pass
	elif not main.client_mode:
		_handle_continuous_input(delta)

		# Physique à pas fixe
		_physics_accum += delta
		var steps: int = 0
		while _physics_accum >= main.PHYSICS_DT and steps < 4:
			physics.step(main.PHYSICS_DT)
			_physics_accum -= main.PHYSICS_DT
			steps += 1
		# images longues à répétition (iPad ancien, navigateur) : le retard
		# est jeté, jamais rattrapé en rafale (rame à 4×, buzzers décalés)
		_physics_accum = minf(_physics_accum, main.PHYSICS_DT)
		# Position de RENDU interpolée entre les deux derniers états
		# physiques — supprime la saccade du défilement (rails/tunnel)
		# quand le rendu ne tombe pas pile sur les pas de 1/60 s.
		# + écart élastique de la rame au bout de son brin de câble (en
		# marche comme à l'arrêt : jusqu'à ~50 cm en bas, millimétrique en
		# haut — la longueur de câble déroulée fait le tri)
		# + affaissement d'embarquement (le brin s'allonge sous la charge
		# croissante à quai : la rame « descend doucement » en gare basse)
		physics.s_poulie_render = lerpf(physics.s_prev_step, physics.s,
			clampf(_physics_accum / main.PHYSICS_DT, 0.0, 1.0))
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
		audio.gain_machinerie = main._gain_machinerie()
	return true


## Alarme extérieure de la physique : une panne en cours.
func _funi_alarme() -> void:
	# voyant « Alarmes » et bouton DÉFAUTS de l'écran du pupitre (PWA)
	if fault_manager != null and physics != null and not main.client_mode:
		physics.alarme_externe = fault_manager.is_active()


## Gares du funiculaire : évacuation, automate, animation.
func _funi_gares(delta: float) -> void:
	# gare aval : portes coulissantes et panneau des départs
	if station_halls != null and physics != null:
		GareAval.evacuation = (cabin != null and cabin.issues_retirees) \
			or (cabin_ghost != null and cabin_ghost.issues_retirees)
		if station_halls.gare_aval != null and station_halls.gare_aval.auto_op == null:
			station_halls.gare_aval.auto_op = auto_operator
		station_halls.mettre_a_jour(delta, physics)


## Salle des machines : extérieur montré ou non selon la vue.
func _funi_salle_visible() -> void:
	if machine_room != null and cabin != null:
		# panorama photographié depuis la gare : vu des baies de la gare et
		# de la salle des machines seulement ; la vue extérieure a le relief
		machine_room.set_exterieur_lointain(false)
		var cam_e: Camera3D = main.get_viewport().get_camera_3d()
		var d_hall: float = machine_room.distance_au_hall(cam_e.global_position) \
			if cam_e != null else INF
		machine_room.set_exterieur_visible(cabin.view_mode != Cabin.ViewMode.EXTERIOR
			and not main.mode_skieur
			and (d_hall < 150.0 or (cabin.view_mode == Cabin.ViewMode.FPV and d_hall < 450.0)))


## Fin d'image du funiculaire : rétroéclairage de la voie, machinerie, plafond de vitesse des pannes, annonces.
func _funi_fin_image(delta: float) -> void:
	# numéros des supports : rétroréfléchissants dans les phares (vue cabine)
	if track != null and cabin != null:
		track.set_retro(cabin.head_glow() if cabin.view_mode == Cabin.ViewMode.FPV else 0.0)
	# Rotation des roues motrices et défilement du câble de la salle. Le sens
	# de référence est celui de la rame 1 (son brin entre sur la roue aval
	# quand elle monte) : si l'on conduit la rame 2, la rame 1 descend.
	# Câble rompu : la machinerie freine jusqu'à l'arrêt (update_machine).
	physics.update_machine(track != null and track.driver_is_rame2, delta)
	if machine_room != null and track != null:
		machine_room.update_rotation(physics.machine_v, delta)
		# … et son câble se détend avec celui du tunnel (retombe sous les roues)
		machine_room.set_cable_slack(track.cable_slack())

	# Sync du plafond de vitesse imposé par la panne courante (s'il y en a une)
	if fault_manager != null:
		physics.speed_cap_external = fault_manager.get_speed_cap()

	# Annonces vocales + log : skip en mode client (Python s'en occupe)
	if not main.client_mode:
		_update_announcement_triggers()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(cabin) or not is_instance_valid(main):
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
	if cabin.view_mode == cabin.ViewMode.FPV and not main.mode_skieur:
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
	if main.mode_skieur and main.skieur != null and main.skieur.actif and tunnel != null and main.relief != null:
		var cam: Camera3D = main.get_viewport().get_camera_3d()
		if cam != null:
			c = cam.global_position
			dehors = c.y > main.relief.hauteur_sol(c.x, c.z) - 1.0
	var pres_gare: bool = false
	var pres_haut: bool = false
	var abords_gare: bool = false
	if dehors:
		for sg in [0.0, PNConstants.LENGTH]:
			var g: Vector3 = tunnel.transform_at(sg).origin
			var dg: float = Vector2(c.x - g.x, c.z - g.z).length()
			if dg < main.SOUTERRAIN_LOIN:
				pres_gare = true
				pres_haut = pres_haut or sg > 0.0
			abords_gare = abords_gare or dg < main.RAME_GARE
	for n in [lights, track, stations]:      # (quais : souterrains aussi, 355 appels)
		etat.append([n, dehors and not pres_gare])
	# la salle des machines est en haut : devant la gare de Val Claret, elle restait dessinée
	# (~310 appels de dessin, relevé du 06/11/2026)
	etat.append([machine_room, dehors and not pres_haut])
	for r in [cabin, cabin_ghost]:
		etat.append([r, dehors and r != null and (not abords_gare or (r as Node3D).global_position.distance_to(c) > main.RAME_LOIN)])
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


## Touches de la conduite du funiculaire (pannes, automate, sens, portes, mode de jeu, éclairages, vue).
func _touche_conduite(event: InputEventKey) -> void:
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
		var idx: int = order.find(main.run_mode)
		set_run_mode(order[(maxi(idx, 0) + 1) % order.size()])
		print("[Mode] %s" % main.run_mode)
	elif event.keycode == KEY_F and main.run_mode == "panne" \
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
		if main.client_mode:
			if state_receiver != null:
				state_receiver.envoyer({"touche": "J" if event.keycode == KEY_J else "C"})
		elif event.keycode == KEY_J:
			main.toggle_tunnel_lights()
		else:
			toggle_cabin_lights()
	elif event.keycode == KEY_O and cabin != null:
		# Cycle cabine → extérieure → salle des machines (aussi piloté
		# par la touche O du sim PC via le state dict "view3d").
		cabin.toggle_view()
	_orbit_touches.clear()   # plus de doigt fantôme d'une vue à l'autre
	_orbit_pinch_dist = 0.0


## Emprises (x, z) où le skieur a besoin de collisions fines autour du funiculaire : 500 m autour de chaque gare, et le
## terrain de la sortie de secours.
func zones_collisions() -> Array:
	var zones: Array = []
	for s in ([0.0, PNConstants.LENGTH] if tunnel != null else []):
		var o: Vector3 = tunnel.transform_at(s).origin
		zones.append(Rect2(o.x - 250.0, o.z - 250.0, 500.0, 500.0))
	if sortie_secours != null and sortie_secours.pret:
		zones.append(sortie_secours.rect_terrain())
	return zones


## Le skieur qui quitte la vue du conducteur se retrouve debout à son poste, porté par la voiture de tête
## (va-et-vient : la voiture arrière à la descente).
func poser_skieur_au_poste(skieur: SkieurJoueur) -> void:
	skieur.activer(_position_poste(), cabin.global_transform.basis.get_euler().y)
	if not cabin._interior_cars.is_empty():
		skieur.support = cabin._interior_cars[cabin.car_count - 1 if cabin.poste_ar else 0]
		skieur._support_xf = skieur.support.global_transform


## Point de départ du skieur dans la gare du funiculaire où se trouve la rame : [position, cap].
func depart_en_gare() -> Array:
	if main.client_mode:
		main._depart_haut = physics.s > PNConstants.LENGTH * 0.5   # rame du PC en haut
	var gare: Node = station_halls.gare_amont if main._depart_haut and station_halls.gare_amont != null \
		else station_halls.gare_aval
	return gare.point_depart()


## Le joueur quitte le skieur : l'automate et la voie ne l'attendent plus.
func liberer_apres_skieur() -> void:
	if auto_operator != null:
		auto_operator.retenue = false
		auto_operator.a_bord = false
		auto_operator.bloque = false
	if physics != null:
		physics.voie_occupee = false


## Le joueur quitte le skieur : les sons du funiculaire ne s'écoutent plus de sa place.
func couper_ecoute_skieur() -> void:
	if audio != null:
		audio.ecoute = 0
	if announcements != null:
		announcements.set_ecoute_skieur(0)
	if audio != null:
		audio.rame_en_face = false
		audio.quai_rame = false


## Carte des pistes : les deux gares et le tracé du tunnel, un point tous les 25 m.
func decrire_sur_carte(carte: CartePistes) -> void:
	if tunnel == null:
		return
	carte.gares = [tunnel.transform_at(0.0).origin, tunnel.transform_at(PNConstants.LENGTH).origin]
	var trace: PackedVector2Array = PackedVector2Array()
	var s_t: float = 0.0
	while s_t < PNConstants.LENGTH:
		var o_t: Vector3 = tunnel.transform_at(s_t).origin
		trace.append(Vector2(o_t.x, o_t.z))
		s_t += 25.0
	var o_f: Vector3 = tunnel.transform_at(PNConstants.LENGTH).origin
	trace.append(Vector2(o_f.x, o_f.z))
	carte.trace_funi = trace


## Collisions des quais selon les rames : paliers quand elles sont en gare, seuils des portes quand elles sont fermées.
func regler_quais(collisions: CollisionsJeu) -> void:
	if collisions == null or physics == null:
		return
	var rames_en_gare: bool = physics.s < PNConstants.START_S + 60.0 or physics.s > PNConstants.STOP_S - 60.0
	if rames_en_gare != main._paliers_en_gare:
		main._paliers_en_gare = rames_en_gare
		collisions.set_paliers_quai(rames_en_gare)
	var fermes: int = 0 if physics.doors_open else 1
	if fermes != main._seuils_fermes:
		main._seuils_fermes = fermes
		collisions.set_seuils(fermes == 1)


## Ce que le funiculaire sait du skieur à chaque image : à bord ou non, à retenir, sur la voie ; et d'où il écoute
## (`ec` : 0 cabine, 1 gare basse, 2 dehors ou autre appareil, 3 gare haute, 4 à pied dans le tunnel).
func suivre_skieur(skieur: SkieurJoueur, dedans: bool, retenue: bool, a_pied_tunnel: bool, ec: int) -> void:
	if auto_operator != null:
		auto_operator.a_bord = dedans
		auto_operator.retenue = retenue
		auto_operator.bloque = a_pied_tunnel
	if audio != null:
		audio.ecoute = ec
	if announcements != null and main.mode_skieur:
		var gare_rame: int = 1 if physics.s <= PNConstants.START_S + 5.0 \
			else (2 if physics.s >= PNConstants.STOP_S - 5.0 else 0)
		var e_ann: int = 2
		if skieur.support != null and _rame_du_skieur() != null:
			e_ann = 0
		elif skieur.support == null and (ec == 1 or ec == 3) and gare_rame != 0:
			e_ann = 1            # sur le quai, une rame à quai (l'une ou l'autre)
		announcements.set_ecoute_skieur(e_ann)
		if audio != null:
			audio.quai_rame = skieur.support == null and (ec == 1 or ec == 3) and gare_rame != 0
