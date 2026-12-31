extends CanvasLayer
## Pupitre du funiculaire Perce-Neige, au dessin du pupitre des remontées (PosteRemontee) : à ski ou à pied près de lui et à
## bord, par le bouton PUPITRE ; en conduite, toujours à portée. Tout ce qui se commande est ici : service AUTO, consigne,
## freins, arrêts, portes, départ, sens, éclairages, klaxon, annonces en cinq langues, pannes, partie (normale, défi,
## pannes), gare et rame de départ, pilote auto d'un voyage, veille, journal des voyages, fiche de la vraie machine.
##
## En service AUTO, un bouton de conduite reprend la main (le service passe en manuel) : aucun bouton n'est mort.
## Posé par main.gd dans une station Cimes seulement ; le Simulateur Perce-Neige garde ses commandes.

const Poste = preload("res://scripts/poste_remontee.gd")
const OuvertureJeu: GDScript = preload("res://scripts/ouverture_jeu.gd")
const DOCUMENTS: String = "cimes/liens/documents_funiculaire"     # réglage du projet : aucune adresse dans le code
const VEILLE_S: float = 20.0             # s sans action avant l'arrêt de la veille (comme le programme PC)
const LANGUES: Array = [["fr", "FRANÇAIS"], ["en", "ENGLISH"], ["it", "ITALIANO"], ["de", "DEUTSCH"], ["es", "ESPAÑOL"]]
const ANNONCES: Array = [["doors_close", "Fermeture des portes", "Doors closing"], ["welcome", "Accueil, zone glacier", "Welcome, glacier area"],
	["exit_left", "Sortie côté gauche", "Exit on the left"], ["exit_upstream", "Sortie amont, Grande Motte", "Upper exit, Grande Motte"],
	["exit_downstream", "Sortie aval, Val Claret", "Lower exit, Val Claret"], ["minor_incident", "Incident, 5 à 10 min", "Incident, 5 to 10 min"],
	["tech_incident", "Incident technique", "Technical incident"], ["long_repair", "Réparation prolongée", "Long repair"],
	["stop_10min", "Arrêt de 10 minutes", "10-minute stop"], ["restart", "Remise en route", "Restarting"],
	["dim_light", "Éclairage réduit", "Dimmed lighting"], ["return_station", "Retour en gare", "Back to the station"],
	["evac", "Évacuation du véhicule", "Vehicle evacuation"], ["evac_car2", "Évacuation, 2e voiture", "Evacuation, 2nd car"]]
const FICHE: Array = ["Le plus long funiculaire souterrain de France, ouvert le 14 avril 1993 (Von Roll et CFD). Deux rames attelées au même câble se croisent au milieu d'une voie unique. "
	+ "Il a remplacé les télécabines Grande Motte A (1968) et B (1969), jusqu'au pied du glacier ; le téléphérique de la Grande Motte continue vers le sommet.\n\n"
	+ "Val Claret 2 111 m, Grande Motte 3 032 m. 12 m/s au plus.\n\nSources : Wikipédia, remontees-mecaniques.net, cfd.group, tignes.net",
	"The longest underground funicular in France, opened on 14 April 1993 (Von Roll and CFD). Two trains on the same cable pass each other halfway along a single track. "
	+ "It replaced the Grande Motte A (1968) and B (1969) gondolas up to the foot of the glacier; the Grande Motte cable car goes on towards the summit.\n\n"
	+ "Val Claret 2,111 m, Grande Motte 3,032 m. Up to 12 m/s.\n\nSources: Wikipedia, remontees-mecaniques.net, cfd.group, tignes.net"]

var main: Node = null
var panneau: PanelContainer
var pilote_auto: bool = false
var veille: bool = false
var _t_veille: float = 0.0
var _t_ap: float = 0.0
var _servi: bool = false
var _t_main: float = 0.0          # (à plusieurs) délai laissé à l'hôte pour accorder la main
var _barre: HBoxContainer
var _b_pupitre: Button
var _b_loupe: Button
var _titre: Label
var _b_auto: Button
var _cad_v: Control
var _cad_c: Control
var _etat: Label
var _trajet: Label
var _voie: Voie
var _consigne: Label
var _b_frein: Button
var _b_elec: Button
var _b_urgence: Button
var _b_portes: Button
var _b_pret: Button
var _b_inverser: Button
var _b_nouveau: Button
var _b_phares: Button
var _b_cabine: Button
var _b_tunnel: Button
var _b_pilote: Button
var _b_veille: Button
var _info: Label
var _t_info: float = 0.0
var _panne: Label
var _annexe: VBoxContainer
var _annexe_titre: Label
var _annexe_corps: VBoxContainer
var _onglets: Dictionary = {}
var _ouvert: String = ""
var _choix_haut: bool = false
var _choix_rame2: bool = false
var _action_tenue: Dictionary = {}


static func _dit(fr: String, en: String) -> String:
	return Poste._dit(fr, en)


func _ready() -> void:
	name = "PupitreFuniculaire"
	layer = 91
	var racine: Control = Control.new()
	racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(racine)
	_construire_barre(racine)
	panneau = PanelContainer.new()
	panneau.name = "Pupitre"
	panneau.add_theme_stylebox_override("panel", Poste.fond_poste())
	panneau.position = Vector2(16.0, 140.0)
	panneau.visible = false
	racine.add_child(panneau)
	GlisserPanneau.activer(panneau)
	get_viewport().size_changed.connect(func() -> void:
		Poste.ajuster_textes(panneau)
		_recaler())
	var rang: HBoxContainer = HBoxContainer.new()
	rang.add_theme_constant_override("separation", 16)
	panneau.add_child(rang)
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(Poste.LARGEUR - 28.0, 0)
	col.add_theme_constant_override("separation", 8)
	rang.add_child(col)
	_construire(col)
	_annexe = VBoxContainer.new()
	_annexe.custom_minimum_size = Vector2(400, 0)
	_annexe.add_theme_constant_override("separation", 8)
	_annexe.visible = false
	rang.add_child(_annexe)
	_annexe_titre = Poste._texte(_annexe, 20, Color(1, 1, 1))
	_annexe_titre.add_theme_font_override("font", PolicesJeu.grasse())
	_annexe_corps = VBoxContainer.new()
	_annexe_corps.add_theme_constant_override("separation", 6)
	_annexe.add_child(_annexe_corps)


## En conduite : ce qui n'est pas du pupitre (se lever, caméra, loupe, quitter).
func _construire_barre(racine: Control) -> void:
	_barre = HBoxContainer.new()
	_barre.add_theme_constant_override("separation", 8)
	_barre.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_barre.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_barre.position = Vector2(-12.0, 12.0)
	racine.add_child(_barre)
	_barre.visible = not (main.mode_skieur or main._depart_domaine)
	var gris: Color = Color(0.16, 0.22, 0.32)
	_b_pupitre = Poste._bouton(_barre, _dit("PUPITRE", "PANEL"), gris, 46.0)
	_b_pupitre.toggle_mode = true
	_b_pupitre.toggled.connect(montrer)
	Poste._bouton(_barre, _dit("CAMÉRA", "CAMERA"), gris, 46.0).pressed.connect(func() -> void:
		if main.cabin != null:
			main.cabin.toggle_view())
	_b_loupe = Poste._bouton(_barre, _dit("LOUPE", "ZOOM"), gris, 46.0)
	_b_loupe.toggle_mode = true
	_b_loupe.toggled.connect(func(on: bool) -> void:
		if main.cabin != null:
			main.cabin.set_loupe(on))
	Poste._bouton(_barre, _dit("SON", "SOUND"), gris, 46.0).pressed.connect(func() -> void: main.ouvrir_son())
	Poste._bouton(_barre, _dit("MODE SKIEUR (F9)", "SKIER MODE (F9)"), Color(0.13, 0.42, 0.36), 46.0).pressed.connect(func() -> void:
		main.basculer_skieur())
	Poste._bouton(_barre, _dit("QUITTER", "QUIT"), Color(0.45, 0.16, 0.14), 46.0).pressed.connect(func() -> void:
		get_tree().quit())


func _construire(col: VBoxContainer) -> void:
	var tete: HBoxContainer = Poste._rang(col)
	var noms: VBoxContainer = VBoxContainer.new()
	noms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noms.add_theme_constant_override("separation", 0)
	tete.add_child(noms)
	_titre = Poste._texte(noms, 22, Color(1, 1, 1), true)
	_titre.text = "Perce-Neige"
	Poste._texte(noms, 14, Color(0.78, 0.85, 0.94), true).text = _dit("Funiculaire · 12 m/s nominal · 2 rames", "Funicular · 12 m/s rated · 2 trains")
	_b_auto = Poste._bouton(tete, "AUTO", Color(0.13, 0.50, 0.27), 46.0)
	_b_auto.size_flags_horizontal = Control.SIZE_SHRINK_END
	_b_auto.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_b_auto.custom_minimum_size.x = 112.0
	_b_auto.toggle_mode = true
	_b_auto.pressed.connect(func() -> void:
		_la_main()
		pilote_auto = false
		main.auto_operator.toggle())
	var l_v: HBoxContainer = Poste._rang(col)
	_cad_v = Poste.Cadran.new()
	_cad_v.nom = _dit("VITESSE", "SPEED")
	_cad_v.unite = "m/s"
	l_v.add_child(_cad_v)
	_cad_c = Poste.Cadran.new()
	_cad_c.nom = _dit("CÂBLE", "CABLE")
	_cad_c.unite = "daN"
	_cad_c.decimales = 0
	l_v.add_child(_cad_c)
	_etat = Poste._texte(col, 19, Color(1, 1, 1), true)
	_etat.add_theme_font_override("font", PolicesJeu.grasse())
	_trajet = Poste._texte(col, 15, Color(1.0, 0.92, 0.55), true)
	_voie = Voie.new()
	col.add_child(_voie)
	# consigne
	var bleu: Color = Color(0.16, 0.40, 0.68)
	var l_c: HBoxContainer = Poste._rang(col)
	_tenir(Poste._bouton(l_c, "−", bleu, 44.0), "speed_down")
	_consigne = Poste._texte(l_c, 18, Color(1, 1, 1))
	_consigne.custom_minimum_size.x = 118.0
	_consigne.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tenir(Poste._bouton(l_c, "+", bleu, 44.0), "speed_up")
	Poste._bouton(l_c, _dit("ARRÊT", "STOP"), Color(0.66, 0.40, 0.04), 44.0).pressed.connect(func() -> void:
		conduire()
		main.physics.speed_cmd = 0.0)
	var l_f: HBoxContainer = Poste._rang(col)
	_b_frein = Poste._bouton(l_f, _dit("FREIN (MAINTENIR)", "BRAKE (HOLD)"), Color(0.66, 0.40, 0.04))
	_tenir(_b_frein, "brake")
	_b_elec = Poste._bouton(l_f, _dit("ARRÊT ÉLECTRIQUE", "ELECTRIC STOP"), Color(0.66, 0.40, 0.04))
	_b_elec.pressed.connect(func() -> void:
		conduire()
		main.physics.arret_elec = not main.physics.arret_elec
		_dire(_dit("Arrêt électrique engagé : un nouvel appui le relâche", "Electric stop on: press again to release") if main.physics.arret_elec
			else _dit("Arrêt électrique relâché", "Electric stop released")))
	_b_urgence = Poste._bouton(col, "", Color(0.78, 0.08, 0.08), 54.0)
	_b_urgence.add_theme_font_size_override("font_size", 20)
	_b_urgence.pressed.connect(_urgence)
	_info = Poste._texte(col, 16, Color(1.0, 0.86, 0.45), true)
	_info.visible = false
	_b_nouveau = Poste._bouton(col, _dit("NOUVEAU VOYAGE", "NEW TRIP"), Color(0.13, 0.50, 0.27))
	_b_nouveau.pressed.connect(func() -> void:
		_la_main()
		main.funi.restart_trip())
	_panne = Poste._texte(col, 15, Color(1.0, 0.82, 0.60), true)
	var l_p: HBoxContainer = Poste._rang(col)
	_b_portes = Poste._bouton(l_p, "", Color(0.22, 0.34, 0.56))
	_b_portes.pressed.connect(func() -> void:
		conduire()
		_refus(main.physics.toggle_doors()))
	_b_pret = Poste._bouton(l_p, _dit("PRÊT / DÉPART", "READY / START"), Color(0.13, 0.50, 0.27))
	_b_pret.pressed.connect(_pret)
	_b_inverser = Poste._bouton(l_p, _dit("INVERSER", "REVERSE"), Color(0.40, 0.30, 0.50))
	_b_inverser.pressed.connect(func() -> void:
		conduire()
		if absf(main.physics.v) >= 0.1:
			_dire(_dit("Inverser : rame à l'arrêt seulement", "Reverse: only when stopped"))
		else:
			main.funi.do_reverse())
	var g: GridContainer = GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	col.add_child(g)
	var jaune: Color = Color(0.46, 0.40, 0.12)
	_b_phares = _bascule(g, _dit("PHARES", "HEADLIGHTS"), jaune, func() -> void:
		main.physics.lights_head = not main.physics.lights_head
		main.cabin.set_headlights(main.physics.lights_head))
	_b_cabine = _bascule(g, _dit("ÉCL. CABINE", "CABIN LIGHTS"), jaune, func() -> void: main.toggle_cabin_lights())
	_b_tunnel = _bascule(g, _dit("ÉCL. TUNNEL", "TUNNEL LIGHTS"), jaune, func() -> void: main.toggle_tunnel_lights())
	var b_k: Button = Poste._bouton(g, _dit("KLAXON", "HORN"), jaune, 44.0)
	b_k.button_down.connect(_klaxon.bind(true))
	b_k.button_up.connect(_klaxon.bind(false))
	_b_pilote = _bascule(g, _dit("PILOTE AUTO", "AUTOPILOT"), bleu, _basculer_pilote)
	_b_pilote.tooltip_text = _dit("Un seul voyage tout seul : portes, départ, arrêt, portes, puis il rend la main", "A single trip on its own, then it hands over")
	_b_veille = _bascule(g, _dit("VEILLE", "VIGILANCE"), bleu, func() -> void:
		veille = not veille
		_t_veille = 0.0
		_dire(_dit("Veille en marche : une action toutes les 20 s, sinon la rame s'arrête", "Vigilance on: act every 20 s or the train stops") if veille
			else _dit("Veille coupée", "Vigilance off")))
	for o in [["annonces", "ANNONCES", "ANNOUNCEMENTS"], ["pannes", "PANNES", "FAULTS"], ["partie", "PARTIE", "GAME"], ["depart", "GARE ET RAME", "START"],
			["journal", "JOURNAL", "TRIP LOG"], ["fiche", "FICHE", "DATA SHEET"], ["vue", "VUE 2D", "2D VIEW"], ["manuel", "MANUEL", "MANUAL"]]:
		var nom_o: String = o[0]
		_onglets[nom_o] = _bascule(g, _dit(o[1], o[2]), Color(0.30, 0.36, 0.46), func() -> void: _ouvrir("" if _ouvert == nom_o else nom_o))


func _bascule(g: Control, t: String, c: Color, f: Callable) -> Button:
	var b: Button = Poste._bouton(g, t, c, 44.0)
	b.toggle_mode = true
	b.pressed.connect(func() -> void:
		_t_veille = 0.0
		_la_main()
		f.call())
	return b


## Bouton tenu : la même action que la touche du clavier, à ski comme au poste.
func _tenir(b: Button, action: String) -> void:
	b.button_down.connect(func() -> void:
		conduire()
		_action_tenue[action] = true)
	b.button_up.connect(func() -> void:
		_action_tenue.erase(action)
		if action == "brake":
			main.physics.manual_brake_held = false)


# --- commandes ----------------------------------------------------------------------------------------------
## À plusieurs, la rame est à celui qui la commande.
func _la_main() -> void:
	if main.get("reseau") != null:
		main.reseau.demander_pn()
		_t_main = 2.5


## Distance (m) à la plus proche des portes et des quais du funiculaire.
func distance(p: Vector3) -> float:
	if main.station_halls == null or main.tunnel == null:
		return INF
	var d: float = INF
	for g in [main.station_halls.gare_aval, main.station_halls.gare_amont]:
		if g != null:
			d = minf(d, p.distance_to(g.point_depart()[0]))
	for s in [PNConstants.START_S, PNConstants.STOP_S]:
		d = minf(d, p.distance_to(main.tunnel.transform_at(s).origin))
	return d


func tient(action: String) -> bool:
	return _action_tenue.has(action)


## Un bouton de conduite : la main est au conducteur, le service automatique s'arrête.
func conduire(garder_pilote: bool = false) -> void:
	_t_veille = 0.0
	_la_main()
	if not garder_pilote:
		pilote_auto = false
	if main.auto_operator != null and main.auto_operator.enabled:
		main.auto_operator.toggle()
		_dire(_dit("Conduite en manuel : AUTO est coupé", "Manual driving: AUTO is off"))


func _dire(t: String) -> void:
	_info.text = t
	_info.visible = t != ""
	_t_info = Poste.DUREE_INFO


func _refus(t: String) -> void:
	if t != "":
		_dire(t)


func _urgence() -> void:
	var ph: TrainPhysics = main.physics
	if ph.emergency:
		_la_main()
		if main.fault_manager != null and main.fault_manager.is_active_catastrophic():
			_dire(_dit("Voyage terminé par la panne : NOUVEAU VOYAGE", "Trip ended by the fault: NEW TRIP"))
			return
		ph.release_emergency()
		_dire(_dit("Arrêt d'urgence relâché : PRÊT / DÉPART pour repartir", "Emergency stop released: READY / START to go"))
		return
	conduire()
	ph.emergency = true
	ph.speed_cmd = 0.0


func _pret(garder_pilote: bool = false) -> void:
	conduire(garder_pilote)
	var ph: TrainPhysics = main.physics
	if ph.emergency:
		_dire(_dit("Arrêt d'urgence engagé : le relâcher d'abord", "Emergency stop on: release it first"))
		return
	if ph.finished:
		_refus(_dit("À quai : la rame repart dans l'autre sens après le demi-tour", "At the platform: it leaves the other way after turnaround"))
	_refus(ph.request_depart())


func _klaxon(on: bool) -> void:
	_t_veille = 0.0
	main.physics.horn = on
	if main.audio != null:
		main.audio.set_horn(on)


func _basculer_pilote() -> void:
	if pilote_auto:
		pilote_auto = false
		return
	if main.physics.crashed or main.fault_manager != null and main.fault_manager.is_active():
		_dire(_dit("Pilote auto refusé : panne en cours", "Autopilot refused: fault in progress"))
		return
	conduire()
	pilote_auto = true
	_t_ap = 0.0
	_dire(_dit("Pilote auto : un voyage, puis il rend la main", "Autopilot: one trip, then it hands over"))


## Un voyage complet comme un conducteur : départ (portes, confirmation, buzzer), 100 %, arrêt, portes, puis il rend la main.
func _avancer_pilote(delta: float) -> void:
	var ph: TrainPhysics = main.physics
	if main.auto_operator.enabled or ph.emergency or ph.arret_elec or ph.manual_brake_held or ph.crashed \
			or main.fault_manager != null and main.fault_manager.is_active():
		pilote_auto = false
		_dire(_dit("Pilote auto rendu au conducteur", "Autopilot handed over to the driver"))
		return
	_t_ap += delta
	if ph.trip_started and not ph.finished:
		_t_ap = -1.0                          # (voyage en cours : l'arrivée comptera à partir de là)
		ph.speed_cmd = 1.0
	elif _t_ap < 0.0 or get_meta("arrive", false):
		if not get_meta("arrive", false):
			set_meta("arrive", true)
			_t_ap = 0.0
		if not ph.doors_open and _t_ap > 3.0 and (ph.rebound_envelope() < 0.02 or _t_ap > 30.0):
			ph.toggle_doors()
		if ph.doors_open or _t_ap > 40.0:
			remove_meta("arrive")
			pilote_auto = false
			_dire(_dit("Arrivée : le pilote auto rend la main", "Arrived: autopilot hands over"))
	elif _t_ap > 2.0:
		_t_ap = 0.0
		ph.speed_cmd = 1.0
		var r: String = ph.request_depart()
		if r != "":
			pilote_auto = false
			_dire(r)


func _avancer_veille(delta: float) -> void:
	var ph: TrainPhysics = main.physics
	if main.auto_operator.enabled or absf(ph.v) < 0.2 or ph.arret_elec:
		_t_veille = 0.0
		return
	_t_veille += delta
	if _t_veille > VEILLE_S:
		_t_veille = 0.0
		pilote_auto = false
		ph.arret_elec = true
		_dire(_dit("Veille : pas de réponse, arrêt automatique. ARRÊT ÉLECTRIQUE le relâche", "Vigilance: no answer, automatic stop. ELECTRIC STOP releases it"))


func _input(event: InputEvent) -> void:
	if veille and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_t_veille = 0.0


# --- affichage ----------------------------------------------------------------------------------------------
func montrer(on: bool) -> void:
	panneau.visible = on
	_b_pupitre.set_pressed_no_signal(on)
	if on:
		_recaler()


## Vue de conduite : la barre, et le pupitre ouvert d'office.
func set_mode_skieur(on: bool) -> void:
	_barre.visible = not on
	montrer(not on)


func _exit_tree() -> void:
	_action_tenue.clear()


func _process(delta: float) -> void:
	if main == null or main.physics == null or main.auto_operator == null:
		return
	delta = minf(delta, 0.1)
	# (l'ancien cartouche d'état, au même endroit, se lisait à travers le pupitre)
	var cartouche: CanvasItem = main.hud.get_node_or_null("TopStatus") if main.hud != null else null
	if cartouche != null:
		cartouche.visible = not main.mode_skieur and not panneau.visible
	# à la levée de l'écran de chargement, en arrivant à ski : service automatique, comme les autres remontées
	if not _servi and not OuvertureJeu.fermee:
		_servi = true
		if main._depart_domaine and main.run_mode == "normal" and not main.auto_operator.enabled:
			main.auto_operator.toggle()
	var ph: TrainPhysics = main.physics
	if _action_tenue.has("speed_up"):
		ph.speed_cmd = clampf(ph.speed_cmd + main.speed_cmd_rate * delta, 0.0, 1.0)
	if _action_tenue.has("speed_down"):
		ph.speed_cmd = clampf(ph.speed_cmd - main.speed_cmd_rate * delta, 0.0, 1.0)
	if _action_tenue.has("brake"):
		ph.manual_brake_held = true
		ph.speed_cmd = maxf(0.0, ph.speed_cmd - 0.8 * delta)
	if _t_main > 0.0:
		_t_main -= delta
		var rc: ReseauClient = main.reseau
		if _t_main <= 0.0 and rc != null and rc.connecte and rc.pilote_de(ReseauClient.PN) != rc.mon_id:
			pilote_auto = false
			_dire(_dit("Un autre joueur tient les commandes : elles se libèrent une minute après son dernier geste",
				"Another player has the controls: they are freed one minute after their last action"))
	if pilote_auto:
		_avancer_pilote(delta)
	if veille:
		_avancer_veille(delta)
	if _t_info > 0.0:
		_t_info -= delta
		if _t_info <= 0.0:
			_info.visible = false
	if not panneau.visible:
		return
	_relire(ph)


func _relire(ph: TrainPhysics) -> void:
	var auto: bool = main.auto_operator.enabled
	var v: float = Poste._fini(absf(ph.v))
	_b_auto.set_pressed_no_signal(auto)
	_b_auto.text = "AUTO" if auto else _dit("MANUEL", "MANUAL")
	_cad_v.regler(v, 14.0, PNConstants.V_MAX * ph.speed_cmd)
	_cad_c.regler(absf(Poste._fini(ph.tension_dan_disp)), 40000.0, -1.0)
	var e: Array = _dire_etat(ph)
	Poste._ecrire(_etat, e[0])
	_etat.add_theme_color_override("font_color", e[1])
	var f: float = clampf(ph.s / PNConstants.LENGTH, 0.0, 1.0)
	var fait: float = ph.s if ph.direction > 0 else PNConstants.LENGTH - ph.s
	Poste._ecrire(_trajet, _dit("%s · %d m sur %d · alt. %d m · %d pers.", "%s · %d m of %d · alt. %d m · %d pax") % [
		_dit("Montée", "Up") if ph.direction > 0 else _dit("Descente", "Down"), roundi(clampf(fait, 0.0, PNConstants.LENGTH)), roundi(PNConstants.LENGTH),
		roundi(lerpf(PNConstants.ALT_LOW, PNConstants.ALT_HIGH, f)), ph.pax()])
	_voie.regler(f, clampf(PNConstants.miroir(ph.s) / PNConstants.LENGTH, 0.0, 1.0), bool(main._scenario_rame2))
	_consigne.text = _dit("Consigne %d %%", "Setpoint %d %%") % roundi(ph.speed_cmd * 100.0)
	Poste._allumer(_b_elec, ph.arret_elec)
	Poste._allumer(_b_urgence, ph.emergency)
	_b_urgence.text = _dit("RELÂCHER L'URGENCE", "RELEASE EMERGENCY") if ph.emergency else _dit("ARRÊT D'URGENCE", "EMERGENCY STOP")
	_b_portes.text = _dit("FERMER PORTES", "CLOSE DOORS") if ph.doors_open else _dit("OUVRIR PORTES", "OPEN DOORS")
	Poste._dispo(_b_portes, v < 0.2 and ph.at_station() or ph.challenge_mode)
	Poste._dispo(_b_inverser, v < 0.1)
	Poste._dispo(_b_pret, not (ph.trip_started and not ph.finished))
	var fm: FaultManager = main.fault_manager
	_b_nouveau.visible = ph.crashed or fm != null and fm.is_active_catastrophic() and v < 0.1
	Poste._ecrire(_panne, "" if fm == null or not fm.is_active() else "⚠ %s — %s\n%s\n%s" % [fm.get_active_label(), fm.get_active_severity_label(),
		fm.get_active_what(), fm.get_active_do()])
	_b_phares.set_pressed_no_signal(ph.lights_head)
	_b_cabine.set_pressed_no_signal(ph.lights_cabin)
	_b_tunnel.set_pressed_no_signal(bool(main.tunnel_lights_on))
	_b_pilote.set_pressed_no_signal(pilote_auto)
	_b_veille.set_pressed_no_signal(veille)
	if main.cabin != null:
		_b_loupe.set_pressed_no_signal(main.cabin.loupe_cible > 0.5)
	for k in _onglets:
		(_onglets[k] as Button).set_pressed_no_signal(k == _ouvert)


func _dire_etat(ph: TrainPhysics) -> Array:
	var vert: Color = Color(0.55, 1.0, 0.65)
	var orange: Color = Color(1.0, 0.78, 0.30)
	var rouge: Color = Color(1.0, 0.45, 0.42)
	if ph.crashed:
		return [_dit("COLLISION", "COLLISION"), rouge]
	if ph.cable_rupture:
		return [_dit("CÂBLE ROMPU", "CABLE SNAPPED"), rouge]
	if ph.emergency or ph.emergency_brake:
		return [_dit("ARRÊT D'URGENCE", "EMERGENCY STOP"), rouge]
	if ph.arret_elec:
		return [_dit("ARRÊT ÉLECTRIQUE", "ELECTRIC STOP"), orange]
	if ph.voie_occupee:
		return [_dit("SKIEUR SUR LA VOIE", "SKIER ON THE TRACK"), rouge]
	if absf(ph.v) > 0.1:
		return [_dit("EN MARCHE", "RUNNING"), vert]
	if ph.doors_open:
		return [_dit("À QUAI, PORTES OUVERTES", "AT THE PLATFORM, DOORS OPEN"), Color(1, 1, 1)]
	if ph.at_station():
		return [_dit("À QUAI", "AT THE PLATFORM") if not (ph.departure_buzzer_remaining > 0.0 or ph.confirmation_autre_remaining > 0.0)
			else _dit("DÉPART IMMINENT", "ABOUT TO LEAVE"), Color(1, 1, 1)]
	return [_dit("ARRÊTÉE EN LIGNE", "STOPPED ON THE LINE"), orange]


# --- volet de droite ----------------------------------------------------------------------------------------
func _ouvrir(quoi: String) -> void:
	_ouvert = quoi
	for n in _annexe_corps.get_children():
		_annexe_corps.remove_child(n)
		n.queue_free()
	_annexe.visible = quoi != ""
	match quoi:
		"annonces": _volet_annonces()
		"pannes": _volet_pannes()
		"partie": _volet_partie()
		"depart": _volet_depart()
		"journal": _volet_journal()
		"vue": _volet_vue()
		"manuel": _volet_manuel()
		"fiche":
			_annexe_titre.text = _dit("La vraie machine", "The real machine")
			_long(FICHE[1] if _dit("fr", "en") == "en" else FICHE[0])
	_recaler()


## Taille au plus juste, puis dans l'écran. (Un texte replié ne connaît sa hauteur qu'une fois sa largeur posée : deux images.)
func _recaler() -> void:
	for i in range(2):
		await get_tree().process_frame
		panneau.reset_size()
	GlisserPanneau.borner(panneau)


func _long(t: String) -> Label:
	var l: Label = Poste._texte(_annexe_corps, 15, Color(0.92, 0.95, 1.0), true)
	l.custom_minimum_size.x = 400.0      # (sans largeur connue, un texte replié se mesure un mot par ligne)
	l.text = t
	return l


func _grille(n: int) -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = n
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_annexe_corps.add_child(g)
	return g


func _petit(g: Control, t: String, c: Color, f: Callable) -> Button:
	var b: Button = Poste._bouton(g, t, c, 38.0)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func() -> void:
		_t_veille = 0.0
		f.call())
	return b


func _volet_annonces() -> void:
	_annexe_titre.text = _dit("Annonces", "Announcements")
	var a: Announcements = main.announcements
	if a == null:
		_long(_dit("Sonorisation absente", "No public address"))
		return
	var g: GridContainer = _grille(3)
	for l in LANGUES:
		var code: String = l[0]
		var b: Button = _petit(g, l[1], Color(0.16, 0.40, 0.68), func() -> void:
			a.set_lang(code)
			_ouvrir("annonces"))
		b.toggle_mode = true
		b.set_pressed_no_signal(a.lang == code)
	_petit(g, _dit("COUPER", "STOP"), Color(0.66, 0.40, 0.04), func() -> void: a.stop_all())
	var g2: GridContainer = _grille(2)
	for x in ANNONCES:
		var cle: String = x[0]
		_petit(g2, _dit(x[1], x[2]), Color(0.22, 0.28, 0.38), func() -> void:
			if a.comms_loss and not cle in Announcements.QUAI:
				_dire(_dit("Sonorisation du tunnel en panne", "Tunnel public address out of order"))
			elif a.ecoute_skieur == 2:
				_dire(_dit("Annonce faite dans la rame : on ne l'entend pas d'ici", "Played in the train: not heard from here"))
			a.play_now(cle))


func _volet_pannes() -> void:
	_annexe_titre.text = _dit("Pannes", "Faults")
	var fm: FaultManager = main.fault_manager
	if fm == null:
		return
	var g: GridContainer = _grille(2)
	_petit(g, _dit("AU HASARD", "RANDOM"), Color(0.50, 0.27, 0.07), func() -> void:
		if fm.is_active():
			_dire(_dit("Une panne est déjà en cours", "A fault is already in progress"))
		else:
			_la_main()
			fm.trigger_random())
	_petit(g, _dit("RÉPARER", "REPAIR"), Color(0.13, 0.50, 0.27), func() -> void:
		_la_main()
		if not fm.is_active():
			_dire(_dit("Aucune panne en cours", "No fault in progress"))
		elif fm.is_active_catastrophic():
			_dire(_dit("Panne grave : NOUVEAU VOYAGE une fois la rame arrêtée", "Serious fault: NEW TRIP once stopped"))
		else:
			fm.clear_active())
	var g2: GridContainer = _grille(2)
	for id in FaultManager.FAULTS:
		var f: String = id
		var b: Button = _petit(g2, fm.label_of(f), Color(0.22, 0.28, 0.38), func() -> void:
			_la_main()
			if not fm.trigger(f):
				_dire(fm.dernier_refus))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(190, 38)
		(b.get_meta("styles")[0] as StyleBoxFlat).border_color = fm.severity_color_of(f)
		(b.get_meta("styles")[0] as StyleBoxFlat).border_width_left = 5


func _volet_partie() -> void:
	_annexe_titre.text = _dit("Partie", "Game")
	for m in [["normal", "NORMALE", "NORMAL", "Exploitation, toutes les sécurités en service.", "Operation with every safety working."],
			["challenge", "DÉFI", "CHALLENGE", "Conduite notée : douceur, arrêt au repère. Aucune sécurité ne vous retient.", "Driving is scored: smoothness, stopping on the mark. No safety holds you back."],
			["panne", "PANNES", "FAULTS", "Des pannes arrivent au hasard, à vous de les traiter.", "Faults come at random; deal with them."]]:
		var cle: String = m[0]
		var b: Button = Poste._bouton(_annexe_corps, _dit(m[1], m[2]), Color(0.16, 0.40, 0.68), 44.0)
		b.toggle_mode = true
		b.set_pressed_no_signal(main.run_mode == cle)
		b.pressed.connect(func() -> void:
			_la_main()
			pilote_auto = false
			main.set_run_mode(cle)
			_ouvrir("partie"))
		_long(_dit(m[3], m[4]))


func _volet_depart() -> void:
	_annexe_titre.text = _dit("Gare et rame de départ", "Starting station and train")
	var bleu: Color = Color(0.16, 0.40, 0.68)
	var g: GridContainer = _grille(2)
	for c in [["VAL CLARET", false], ["GRANDE MOTTE", true]]:
		var haut: bool = c[1]
		var b: Button = _petit(g, c[0], bleu, func() -> void:
			_choix_haut = haut
			_ouvrir("depart"))
		b.toggle_mode = true
		b.set_pressed_no_signal(_choix_haut == haut)
	for c2 in [[_dit("RAME 1", "TRAIN 1"), false], [_dit("RAME 2", "TRAIN 2"), true]]:
		var r2: bool = c2[1]
		var b2: Button = _petit(g, c2[0], bleu, func() -> void:
			_choix_rame2 = r2
			_ouvrir("depart"))
		b2.toggle_mode = true
		b2.set_pressed_no_signal(_choix_rame2 == r2)
	Poste._bouton(_annexe_corps, _dit("COMMENCER ICI", "START HERE"), Color(0.13, 0.50, 0.27), 46.0).pressed.connect(_commencer)
	_long(_dit("La rame choisie est posée à quai, portes ouvertes. Refusé quand vous êtes à bord ou quand la rame roule.",
		"The chosen train is set at the platform, doors open. Refused while you are on board or while it is moving."))


func _commencer() -> void:
	var ph: TrainPhysics = main.physics
	if absf(ph.v) > 0.1:
		_dire(_dit("Rame en marche : attendre l'arrêt", "Train moving: wait for the stop"))
		return
	if main.mode_skieur and main.skieur != null and main.skieur.support != null:
		_dire(_dit("Vous êtes à bord : descendez d'abord", "You are on board: get off first"))
		return
	conduire()
	main._scenario_rame2 = _choix_rame2
	ph.direction = 1 if _choix_haut else -1        # (restart_trip repart de la gare vers laquelle on allait)
	main.funi.restart_trip()
	main.funi._apply_scenario(_choix_haut, _choix_rame2, main.run_mode)
	_dire(_dit("Rame à quai", "Train at the platform"))


func _volet_vue() -> void:
	_annexe_titre.text = _dit("Le funiculaire vu en coupe et en plan", "The funicular in section and plan")
	var v: Control = (load("res://scripts/vue_funiculaire.gd") as GDScript).new()
	v.main = main
	var g: GridContainer = _grille(4)
	var bleu: Color = Color(0.16, 0.40, 0.68)
	_petit(g, _dit("COUPE", "SECTION"), bleu, func() -> void: v.en_plan = false)
	_petit(g, "PLAN", bleu, func() -> void: v.en_plan = true)
	_petit(g, "ZOOM −", bleu, func() -> void: v.grossir(0.7))
	_petit(g, "ZOOM +", bleu, func() -> void: v.grossir(1.45))
	_annexe_corps.add_child(v)


## Les documents du programme PC, ouverts dans le lecteur du système (ou le navigateur).
func _volet_manuel() -> void:
	_annexe_titre.text = _dit("Documents (PDF)", "Documents (PDF)")
	for d in [["MANUEL DU CONDUCTEUR", "DRIVER'S MANUAL", _dit("manuel-fr.pdf", "manuel-en.pdf")], ["GUIDE RAPIDE ILLUSTRÉ", "QUICK GUIDE (FRENCH)", "guide-rapide.pdf"],
			["GUIDE THÉORIQUE", "THEORY GUIDE (FRENCH)", "guide_theorique.pdf"]]:
		var nom: String = d[2]
		Poste._bouton(_annexe_corps, _dit(d[0], d[1]), Color(0.16, 0.40, 0.68), 44.0).pressed.connect(func() -> void:
			var base: String = str(ProjectSettings.get_setting(DOCUMENTS, ""))
			if not base.begins_with("https://") or OS.shell_open(base + nom) != OK:
				_dire(_dit("Aucun lecteur pour ouvrir ce document", "No reader to open this document")))
	# (le clavier du poste de conduite : cette ligne courait en travers de l'image, au-dessus de la voie)
	if main.hud != null and not DisplayServer.is_touchscreen_available():
		_long(_dit("Clavier : ", "Keyboard: ") + main.hud.aide_clavier())
	_long(_dit("Ces documents s'ouvrent hors du jeu, avec une connexion Internet.", "These documents open outside the game and need an Internet connection."))


func _volet_journal() -> void:
	_annexe_titre.text = _dit("Journal des voyages", "Trip log")
	var j: ExploitationLog = main.exploitation_log
	if j == null:
		return
	var s: Dictionary = j.get_stats()
	_long(_dit("%d voyages, %d terminés · %.1f km · %d passagers · %d pannes", "%d trips, %d completed · %.1f km · %d passengers · %d faults") % [
		s["n_trips"], s["n_completed"], s["total_distance_km"], s["total_pax"], s["total_faults"]])
	var t: String = ""
	for k in range(j.trips.size() - 1, maxi(-1, j.trips.size() - 13), -1):
		var v: Dictionary = j.trips[k]
		t += "%s  %s  %s  %.1f m/s  %d pers.%s\n" % [String(v.get("start_iso", "")).replace("T", " ").left(16),
			_dit("montée", "up") if int(v.get("direction", 1)) > 0 else _dit("descente", "down"),
			"%d min %02d" % [int(v.get("duration_s", 0.0)) / 60, int(v.get("duration_s", 0.0)) % 60], float(v.get("max_v_ms", 0.0)), int(v.get("pax", 0)),
			"" if bool(v.get("completed", false)) else _dit(" · interrompu", " · cut short")]
	_long(t if t != "" else _dit("Aucun voyage pour l'instant", "No trip yet"))


## Schéma de la voie : les deux rames, l'évitement au milieu.
class Voie extends Control:
	var _a: float = 0.0
	var _b: float = 1.0
	var _rame2: bool = false

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 58)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func regler(a: float, b: float, rame2: bool) -> void:
		if absf(a - _a) + absf(b - _b) < 0.0008 and rame2 == _rame2:
			return
		_a = a
		_b = b
		_rame2 = rame2
		queue_redraw()

	func _draw() -> void:
		var f: Font = PolicesJeu.reguliere()
		draw_style_box(_fond(), Rect2(Vector2.ZERO, size))
		var x0: float = 26.0
		var x1: float = size.x - 26.0
		var y: float = 24.0
		var xm: float = (x0 + x1) * 0.5
		var rail: Color = Color(0.62, 0.70, 0.82)
		draw_line(Vector2(x0, y), Vector2(xm - 26.0, y), rail, 2.0, true)
		draw_line(Vector2(xm + 26.0, y), Vector2(x1, y), rail, 2.0, true)
		for sg in [-1.0, 1.0]:
			draw_polyline(PackedVector2Array([Vector2(xm - 26.0, y), Vector2(xm - 14.0, y + 7.0 * sg), Vector2(xm + 14.0, y + 7.0 * sg), Vector2(xm + 26.0, y)]), rail, 2.0, true)
		draw_string(f, Vector2(8.0, 52.0), "Val Claret", HORIZONTAL_ALIGNMENT_LEFT, 150.0, PolicesJeu.lisible(13), Color(0.80, 0.86, 0.94))
		draw_string(f, Vector2(size.x - 158.0, 52.0), "Grande Motte", HORIZONTAL_ALIGNMENT_RIGHT, 150.0, PolicesJeu.lisible(13), Color(0.80, 0.86, 0.94))
		for k in range(2):
			var p: float = _b if k == 0 else _a
			var x: float = lerpf(x0, x1, p)
			var dy: float = (-7.0 if k == 0 else 7.0) if absf(x - xm) < 20.0 else 0.0
			var r: Rect2 = Rect2(x - 13.0, y + dy - 8.0, 26.0, 16.0)
			draw_rect(r, Color(1.0, 0.85, 0.30) if k == 1 else Color(0.55, 0.75, 0.98))
			var num: String = ("2" if _rame2 else "1") if k == 1 else ("1" if _rame2 else "2")
			draw_string(PolicesJeu.grasse(), Vector2(r.position.x, r.position.y + 13.0), num, HORIZONTAL_ALIGNMENT_CENTER, 26.0, 13, Color(0.03, 0.05, 0.08))

	func _fond() -> StyleBoxFlat:
		var s: StyleBoxFlat = StyleBoxFlat.new()
		s.bg_color = Color(0.03, 0.05, 0.08)
		s.set_corner_radius_all(6)
		return s
