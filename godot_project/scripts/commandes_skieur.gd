class_name CommandesSkieur
extends CanvasLayer
## Commandes à l'écran du skieur jouable (PWA, iPad) : un joystick en bas à
## gauche pour marcher, le doigt glissé sur le reste de l'écran pour tourner
## la vue, et des boutons en bas à droite (COURIR, VUE 1re/3e personne,
## CONDUIRE près du poste de pilotage, QUITTER). Plusieurs doigts à la
## fois : on marche en tournant la vue. Au clavier : ZQSD / flèches, Maj,
## souris (SkieurJoueur).

const R_BASE: float = 92.0
const R_BOUTON: float = 40.0

const ArretUsager: GDScript = preload("res://scripts/arret_usager.gd")
var skieur: SkieurJoueur = null
var main: Node = null
var poste: PosteRemontee = null
var _b_poste: Button = null
## Près du funiculaire de la station, ou à son bord : le bouton PUPITRE ouvre le sien (pupitre_funiculaire.gd).
var _au_funiculaire: bool = false
## Pupitre des trains de la station (cimes/poste_train.gd), s'il y en a : à bord d'une rame ou sur un quai, le bouton
## PUPITRE l'ouvre à la place du poste de remontée.
var poste_train: PanelContainer = null
## Remontée du pupitre (celle où l'on est, ou la plus proche) : lue par main.gd pour la télémesure du PC.
var ligne_suivie: LigneRemontee = null
var _t_poste: float = 0.0
var _racine: Control = null
var _joy: Control = null
var _centre: Vector2 = Vector2.ZERO
var _doigt_joy: int = -1
var _doigt_vue: int = -1
var _doigt_zoom: int = -1
var _pos_zoom: Vector2 = Vector2.ZERO
var _doigts: Dictionary = {}             # doigts posés (index)
var _pos_vue: Vector2 = Vector2.ZERO
var _bouton_pos: Vector2 = Vector2.ZERO
var _pos_joy_defaut: Vector2 = Vector2.ZERO   # base du joystick au repos (bas à gauche)
var _b_conduire: Button = null
var _b_stop: Button = null              # arrêt d'urgence des usagers, à portée de main (ArretUsager)
var _t_stop: float = 0.0
var _ms_perche: int = -100000            # dernier instant sur une perche (ArretUsager.REPIT)
static var _stop_dit: bool = false       # la phrase d'explication : une fois par partie
var _decompte: String = ""


## Perche lâchée à l'instant : E n'arrête pas la ligne et ne déchausse pas.
func vient_de_lacher() -> bool:
	return Time.get_ticks_msec() - _ms_perche < int(ArretUsager.REPIT * 1000.0)


## Clic ou doigt sur le bouton rouge du panneau lui-même.
func _clic_stop(event: InputEvent) -> bool:
	var pos: Vector2 = Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pos = event.position
	if pos == Vector2.INF or main == null or _sur_un_bouton(pos):
		return false
	var lg: LigneRemontee = ArretUsager.du_skieur(main.get("remontees"), skieur)
	return lg != null and ArretUsager.vise(lg, get_viewport().get_camera_3d(), pos) and main.arret_usager()
var _b_courir: Button = null
var _b_vue: Button = null
var _b_vue_ligne: Button = null         # vues de la remontée (touche T), à bord seulement
var _b_ski: Button = null
var _b_echelle: Button = null
var _b_hisser: Button = null
var _n_hisser: int = 0
var _b_mesure: Button = null
var _b_auto: Button = null
var _b_evac: Button = null
var _b_corde: Button = null
var _b_inter: Button = null
var _b_exploit: Button = null
var _boutons: Array = []
var _info: Label = null                 # vitesse et piste, à ski
var _msg: Label = null                  # message passager (refus, chrono)
var _pique: Label = null                # pique sarcastique : sa propre ligne, jamais écrasée
var _t_pique: float = 0.0
var pique_coupee: bool = false          # (banc_capture : aucune pique sur les captures)
var _pique_masquee: bool = false        # à bord d'un train : ni pique ni ligne par-dessus les écrans voyageurs
var _t_msg: float = 0.0
var carte: CartePistes = null           # carte des pistes (à ski)
var _carte_masquee: bool = false
## À pied : la carte n'est montrée que si on la demande (bouton CARTE) — elle
## sert à rejoindre une remontée (« aller à », retour d'utilisateur, 22/10/2026)
var _carte_a_pied: bool = false
var _chausse: bool = false
var _b_carte: Button = null
var _b_rejoindre: Button = null
const Rejoindre = preload("res://scripts/rejoindre_joueur.gd")
const Aide = preload("res://scripts/panneau_aide.gd")


## Touche P, bouton REJOINDRE (RejoindreJoueur).
func rejoindre() -> void:
	if main == null:
		return
	var m: String = Rejoindre.demander(main, self)
	if m != "":
		message(m, 3.0)
## Station sans funiculaire : ni service automatique, ni retour à la conduite.
## (QUITTER d'une station Cimes lancée seule reste : il ramène au lanceur.)
func retirer_funiculaire() -> void:
	var garder: bool = _b_quitter != null and _b_quitter.has_meta("lanceur")
	# (retirés aussi de _boutons : _sur_un_bouton y lisait `visible` d'un bouton libéré au premier doigt posé — plantage
	# 0xC0000005 de la version publiée, où Godot ne vérifie pas les objets libérés ; 0.2.8 à 0.2.11, Chamonix et
	# Les 3 Vallées, reproduit le 11/12/2026 en tournant la vue au doigt)
	for b in [_b_exploit, null if garder else _b_quitter]:
		if b != null:
			_boutons.erase(b)
			b.queue_free()
	_b_exploit = null
	if not garder:
		_b_quitter = null


var _b_quitter: Button = null           # caché sur le PC : la barre de la fenêtre a CONDUIRE (même geste)


func _ready() -> void:
	# (commandes masquées : les doigts posés ne seront pas vus se lever)
	visibility_changed.connect(func() -> void:
		if not visible:
			oublier_doigts())
	layer = 91
	_racine = Control.new()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	# (captures du manuel : l'image seule, sans boutons ni textes)
	_racine.visible = not "--sans-commandes" in OS.get_cmdline_user_args()
	_joy = Control.new()
	_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy.position = Vector2(40, -40 - 2.0 * R_BASE)
	_joy.size = Vector2(2.0 * R_BASE, 2.0 * R_BASE)
	_joy.draw.connect(_dessiner_joy)
	# joystick seulement sur écran tactile (PC à la souris : ZQSD, retour d'utilisateur du 24/11/2026) ; un premier
	# toucher le fait paraître (PC à écran tactile mal détecté)
	_joy.visible = DisplayServer.is_touchscreen_available()
	_racine.add_child(_joy)
	# colonne de boutons en bas à droite, qui passe sur une 2e colonne (à sa gauche) quand la hauteur manque : une
	# seule colonne grandissait vers le haut et sortait de l'écran, CORDE en tête (retour d'utilisateur du 24/11/2026)
	var col: VFlowContainer = VFlowContainer.new()
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = -174.0
	col.offset_right = -24.0
	col.offset_top = 112.0               # (sous la barre du haut et la ligne d'info)
	col.offset_bottom = -24.0
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.alignment = FlowContainer.ALIGNMENT_END          # chaque colonne calée en bas
	col.set("reverse_fill", true)                        # la 1re colonne à droite
	col.add_theme_constant_override("v_separation", 14)
	col.add_theme_constant_override("h_separation", 14)
	_racine.add_child(col)
	_col = col
	_b_conduire = _bouton("PILOTER", "Prendre les commandes : au poste du funiculaire, s'asseoir et conduire ; à bord d'un téléphérique ou d'un funiculaire en marche, son pupitre en manuel (touche E)", "E")
	_b_conduire.visible = false
	_b_conduire.pressed.connect(func() -> void:
		if main != null:
			main.piloter())
	col.add_child(_b_conduire)
	_b_stop = _bouton("STOP", "Arrêt d'urgence des usagers, devant le panneau vert à l'arrivée d'un téléski : la remontée s'arrête une minute ; appuyer à nouveau la prolonge (touche E)", "E")
	_b_stop.visible = false
	_b_stop.custom_minimum_size = Vector2(170, 92)
	_b_stop.add_theme_font_size_override("font_size", 28)
	for etat in ["normal", "hover"]:
		var sb_s: StyleBoxFlat = _b_stop.get_theme_stylebox("normal").duplicate()
		sb_s.bg_color = Color(0.78, 0.06, 0.06, 0.92)
		sb_s.border_color = Color(1, 1, 1, 0.95)
		_b_stop.add_theme_stylebox_override(etat, sb_s)
	_b_stop.pressed.connect(func() -> void:
		if main != null:
			main.arret_usager())
	col.add_child(_b_stop)
	_b_evac = _bouton("ÉVACUER", "Rame arrêtée en tunnel : enlever les issues de secours de la face et descendre sur la voie (touche U)", "U")
	_b_evac.visible = false
	_b_evac.pressed.connect(func() -> void:
		if main != null:
			main.evacuer())
	col.add_child(_b_evac)
	_b_corde = _bouton("CORDE", "Évacuation : remontée à l'arrêt en ligne, descendre à la corde du siège ou de la cabine jusqu'au sol (touche E)", "E")
	_b_corde.visible = false
	_b_corde.pressed.connect(func() -> void:
		var rm_c: RemonteesDomaine = main.get("remontees") if main != null else null
		if rm_c != null:
			rm_c.descendre_corde())
	col.add_child(_b_corde)
	# ligne continue (Olympe, Saulire Express, Pas du Lac) : descendre à la prochaine gare intermédiaire au lieu de la
	# traverser (demande du 11/12/2026 ; touche N)
	_b_inter = _bouton("DESCENDRE ICI", "Ligne à plusieurs tronçons : descendre à la prochaine gare intermédiaire (sinon on reste à bord) — touche N", "N")
	_b_inter.visible = false
	_b_inter.pressed.connect(func() -> void:
		var rm_i: RemonteesDomaine = main.get("remontees") if main != null else null
		if rm_i != null:
			rm_i.basculer_descente_inter())
	col.add_child(_b_inter)
	_b_exploit = _bouton("SERVICE AUTO", "Service automatique du funiculaire : embarquements et départs enchaînés sans conducteur, même en skieur (touche X ; Web : aussi F3)", "X")
	_b_exploit.toggle_mode = true
	_b_exploit.toggled.connect(func(on: bool) -> void:
		if main != null:
			main.basculer_exploitation(on))
	col.add_child(_b_exploit)
	# carte des pistes en surimpression (à ski), en haut à droite
	carte = CartePistes.new()
	carte.name = "CartePistes"
	carte.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	carte.visible = false
	_racine.add_child(carte)
	# à gauche de la colonne de boutons, qu'elle recouvrait, CARTE compris : une fois
	# ouverte, plus moyen de la fermer (retour d'utilisateur, 02/11/2026)
	var placer_carte: Callable = func() -> void:
		var bord: float = col.size.x + 24.0 + 12.0
		carte.offset_left = -CartePistes.TAILLE.x - bord
		carte.offset_right = -bord
		carte.offset_top = 96.0
		carte.offset_bottom = 96.0 + CartePistes.TAILLE.y
	col.resized.connect(placer_carte)
	placer_carte.call()
	_b_carte = _bouton("CARTE", "Carte des pistes autour de soi : + / − ou molette pour zoomer, glisser pour la déplacer ; toucher une remontée pour y aller (touche M)", "M")
	_b_carte.toggle_mode = true
	_b_carte.button_pressed = true
	_b_carte.visible = false
	_b_carte.toggled.connect(func(on: bool) -> void:
		if _chausse:
			_carte_masquee = not on
		else:
			_carte_a_pied = on
		_maj_carte())
	col.add_child(_b_carte)
	_b_ski = _bouton("CHAUSSER", "Chausser ou déchausser les skis, dehors sur la neige ; sur une perche de téléski, la lâcher ; dans une cabine à quai, en ressortir tant que les portes sont ouvertes (touche E)", "E")
	_b_ski.pressed.connect(func() -> void:
		if main != null:
			# (SORTIR : assis dans une cabine à quai, comme la touche E)
			var rm0: Node = main.get("remontees")
			if rm0 != null and int(rm0.call("ressortie_cabine")) > 0:
				main.agir()
			else:
				main.basculer_ski())
	col.add_child(_b_ski)
	_b_echelle = _bouton("GRIMPER", "Monter à l'échelle du pylône, déchaussé ; de nouveau pour repartir dans l'autre sens ; à bord d'un téléphérique, monter sur le toit ou en redescendre (touche G ; joystick : haut, bas)", "G")
	_b_echelle.visible = false
	_b_echelle.pressed.connect(func() -> void:
		if main != null:
			main.basculer_echelle())
	col.add_child(_b_echelle)
	# (Espace sur le PC ; sur tablette, ce bouton — 02/12/2026)
	_b_hisser = _bouton("SE HISSER", "À pied : monter sur l'obstacle devant soi, quai ou rebord jusqu'à 2,20 m (touche Espace)", "Espace")
	_b_hisser.visible = false
	_b_hisser.pressed.connect(func() -> void:
		if skieur != null and not skieur.hisser():
			message("Rien à escalader devant soi", 1.5))
	col.add_child(_b_hisser)
	_b_auto = _bouton("BOUCLE", "BOUCLE : le skieur fait la boucle tout seul — gare, rame, terrasse, ski, retour (touche B) ; il enclenche l'exploitation auto pour son trajet", "B")
	_b_auto.toggle_mode = true
	# retiré de l'écran le 24/11/2026 (« BOUCLE ça sert à rien, mais garde le code ») : touche B toujours là
	_b_auto.visible = false
	_b_auto.toggled.connect(func(on: bool) -> void:
		if main != null and (main.skieur_auto != null) != on:
			main.basculer_skieur_auto())
	col.add_child(_b_auto)
	_b_courir = _bouton("COURIR", "Courir (par défaut, 16 km/h ; Maj tenue pour marcher) ; à ski : schuss (ou Maj tenue)", "Maj")
	_b_courir.toggle_mode = true
	_b_courir.button_pressed = true          # (course par défaut à pied, 24/11/2026)
	_b_courir.toggled.connect(func(on: bool) -> void:
		if skieur != null:
			if _chausse:
				skieur.schuss = on
			else:
				skieur.course = on)
	col.add_child(_b_courir)
	# poste de commande de la remontée où l'on est (ou de la plus proche)
	_b_poste = _bouton("PUPITRE", "Pupitre de la remontée où l'on est (ou de la plus proche) : marche, arrêt, arrêt d'urgence, vitesse, portes, éclairage")
	_b_poste.toggle_mode = true
	_b_poste.visible = false
	_b_poste.toggled.connect(func(on: bool) -> void:
		if _au_funiculaire:
			main.pupitre_funi.montrer(on)
		elif poste_train != null and not (poste_train.get("ligne") as Dictionary).is_empty():
			poste_train.visible = on
		else:
			poste.visible = on)
	col.add_child(_b_poste)
	poste = PosteRemontee.new()
	poste.name = "PosteRemontee"
	poste.voisine_demandee.connect(func() -> void: _t_poste = 0.0)
	poste.set_anchors_preset(Control.PRESET_TOP_LEFT)
	poste.position = Vector2(16.0, 140.0)
	poste.visible = false
	_racine.add_child(poste)
	# déplaçable, borné à l'écran, et un seul poste de conduite à la fois sur le PC (retour d'utilisateur du
	# 19/11/2026, plein écran 4K : « tu me mets deux postes de conduite, les fenêtres je peux pas les déplacer ») :
	# ouvert, il replie le pupitre en surimpression du PC ; déplier celui-ci le ferme (fermer_poste)
	GlisserPanneau.activer(poste)
	poste.visibility_changed.connect(_poste_affiche)
	if ResourceLoader.exists("res://cimes/poste_train.gd"):
		poste_train = (load("res://cimes/poste_train.gd") as GDScript).new()
		poste_train.name = "PosteTrain"
		poste_train.set_anchors_preset(Control.PRESET_TOP_LEFT)
		poste_train.position = Vector2(16.0, 140.0)
		poste_train.visible = false
		_racine.add_child(poste_train)
		GlisserPanneau.activer(poste_train)
	_b_mesure = _bouton("MESURE", "Relevé de fluidité : une minute de mesures (images par seconde, à-coups), envoyé au développeur pour optimiser le jeu sur cet appareil (touche F10)", "F10")
	_b_mesure.pressed.connect(func() -> void:
		var pm: Node = main.get("perf_manager") if main != null else null
		if pm != null:
			pm.call("releve"))
	col.add_child(_b_mesure)
	# heure de jeu, en jeu (retour d'essai du 19/11/2026 : sur iPad, pas de clavier pour Page haut / Page bas)
	var b_h: Button = _bouton("HEURE DU JEU", "Heure de jeu : heure réelle ou choisie, jour, accélération ; −1 h / +1 h (touches Page haut / Page bas)")
	b_h.pressed.connect(func() -> void:
		PanneauHeure.ouvrir(self, func() -> void:
			if main != null:
				main.set("_t_jour", 0.0)
				message("Heure de jeu : " + HeureJeu.libelle(), 3.0)))
	col.add_child(b_h)
	# mode réseau : skier à plusieurs (PWA et PC dans le même salon)
	var b_r: Button = _bouton("MULTIJOUEUR", "Jouer à plusieurs (PC et iPad) : créer un salon (un code à donner) ou en rejoindre un")
	b_r.pressed.connect(func() -> void:
		if main != null:
			PanneauReseau.ouvrir(self, main.reseau_client()))
	col.add_child(b_r)
	# se poser à côté d'un autre joueur du salon (16/12/2026) : visible en salon, avec au moins un autre joueur
	_b_rejoindre = _bouton("REJOINDRE", "Se poser à côté d'un autre joueur du salon, où qu'il soit — sur la piste, dans son siège, sa cabine, sa rame (touche P)", "P")
	_b_rejoindre.pressed.connect(rejoindre)
	_b_rejoindre.visible = false
	col.add_child(_b_rejoindre)
	_b_vue = _bouton("CAMÉRA", "Changer de caméra : par les yeux du skieur, ou derrière lui (touche V)", "V")
	_b_vue.pressed.connect(basculer_vue)
	col.add_child(_b_vue)
	_b_vue_ligne = _bouton("VUE LIGNE", "À bord d'une remontée : vue orbitale, depuis le pylône, depuis la gare, travelling, drone (touche T) ; glisser et molette en orbite", "T")
	_b_vue_ligne.visible = false
	_b_vue_ligne.pressed.connect(func() -> void:
		if main != null:
			main.basculer_vue_ligne())
	col.add_child(_b_vue_ligne)
	var b_son: Button = _bouton("SON", "Volume général, couper ou rendre le son (F7 moins fort, F8 plus fort)")
	b_son.pressed.connect(func() -> void:
		if main != null:
			main.ouvrir_son())
	b_son.visible = main == null or not bool(main.get("client_mode"))
	col.add_child(b_son)
	# toutes les commandes, par rubriques (sur tablette, les info-bulles ne se voient pas)
	var b_aide: Button = _bouton("AIDE", "Toutes les commandes : à pied, à ski, remontées, dameuse, carte, jeu à plusieurs")
	b_aide.pressed.connect(func() -> void:
		if get_node_or_null(Aide.NOM) == null:
			Aide.ouvrir(self, "", main != null and bool(main.get("avec_funiculaire"))))
	col.add_child(b_aide)
	# station Cimes lancée seule (sans le pupitre du programme PC) : ce bouton ferme le jeu et rend la main au lanceur
	# (retour d'utilisateur du 10/12/2026 : « il faut un bouton quitter pour revenir au panneau de lancement »)
	var porte: Node = get_tree().root.get_node_or_null("CimesPorte") if is_inside_tree() else null
	var cimes_seul: bool = porte != null and porte.get("station") != null
	var b_q: Button = _bouton("QUITTER", "Fermer la station et revenir au lanceur de Cimes") if cimes_seul \
			else _bouton("MODE CONDUITE", "Quitter le skieur et revenir à la conduite du Perce-Neige", "F9")
	_b_quitter = b_q
	if cimes_seul:
		b_q.set_meta("lanceur", true)
	b_q.pressed.connect(func() -> void:
		if cimes_seul and (main == null or not bool(main.get("client_mode"))):
			get_tree().quit()
		elif main != null:
			main.basculer_skieur())
	col.add_child(b_q)
	if cimes_seul and main != null and main.get("pupitre_funi") != null:
		var b_mc: Button = _bouton("MODE CONDUITE", "Prendre le poste de conduite du funiculaire Perce-Neige", "F9")
		b_mc.pressed.connect(func() -> void: main.basculer_skieur())
		col.add_child(b_mc)
	# remontées en plusieurs versions (ancienne ou actuelle) : seulement dans une station qui en porte ; après
	# QUITTER, pour ne déplacer aucun des boutons habituels
	if not VersionsRemontees.groupes.is_empty():
		var en_v: bool = "--langue=en" in OS.get_cmdline_user_args()
		var b_v: Button = _bouton("PAST LIFTS" if en_v else "REMONTÉES\nD'ÉPOQUE", "Choose between a lift of the past and the one that replaced it" if en_v \
			else "Choisir entre une remontée d'autrefois et celle qui l'a remplacée")
		b_v.pressed.connect(func() -> void: PanneauHeure.ouvrir_versions(self))
		b_v.add_theme_font_size_override("font_size", 17)
		col.add_child(b_v)
	# fermeture de la station et rangement des véhicules (rangement_station.gd ; `--sans-rangement` : sans bouton)
	if (load("res://scripts/rangement_station.gd") as GDScript).autorise:
		var en_f: bool = "--langue=en" in OS.get_cmdline_user_args()
		var b_f: Button = _bouton("CLOSING" if en_f else "FERMETURE", "Close the resort or one lift, turn it back on, send one cabin out" if en_f \
			else "Fermer la station ou une remontée, la rallumer, sortir une seule cabine")
		b_f.pressed.connect(func() -> void:
			if get_node_or_null("FermetureStation") == null:
				(load("res://scripts/panneau_rangement.gd") as GDScript).ouvrir(self, func() -> LigneRemontee: return poste.ligne))
		col.add_child(b_f)
	# (en dernier : quand il apparaît, il ne déplace aucun autre bouton sous le doigt — un clic sur CAMÉRA était
	# parti sur MULTIJOUEUR, essai à l'écran du 05/12/2026)
	col.move_child(_b_hisser, -1)
	for k in range(2):
		var l: Label = Label.new()
		l.set_anchors_preset(Control.PRESET_CENTER_TOP if k == 0 else Control.PRESET_CENTER)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.offset_top = 18.0 if k == 0 else -120.0
		l.add_theme_font_size_override("font_size", 26 if k == 0 else 30)
		l.add_theme_color_override("font_color", Color(1, 1, 1))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_racine.add_child(l)
		if k == 0:
			# sous la barre de boutons du haut (elle descend à ~66) et sur un
			# fond sombre : il passait par-dessus les boutons, illisible
			# (retour d'utilisateur, 23/10/2026)
			l.offset_top = 76.0
			var fond: StyleBoxFlat = StyleBoxFlat.new()
			fond.bg_color = Color(0.05, 0.07, 0.10, 0.55)
			fond.set_corner_radius_all(10)
			fond.content_margin_left = 14.0
			fond.content_margin_right = 14.0
			fond.content_margin_top = 4.0
			fond.content_margin_bottom = 4.0
			l.add_theme_stylebox_override("normal", fond)
			_info = l
		else:
			_msg = l
	# ligne des piques, sous les messages (09/10/2026 : une seule pique vue
	# pendant toute une descente — les messages d'état l'effaçaient)
	_pique = Label.new()
	_pique.set_anchors_preset(Control.PRESET_CENTER)
	_pique.offset_left = -520.0
	_pique.offset_right = 520.0
	_pique.offset_top = -70.0
	_pique.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pique.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pique.add_theme_font_size_override("font_size", 24)
	_pique.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_pique.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_pique.add_theme_constant_override("outline_size", 6)
	_pique.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (fond du bandeau du haut : en jaune sur la neige, elle ne se lisait pas)
	var fond_p: StyleBoxFlat = (_info.get_theme_stylebox("normal") as StyleBoxFlat).duplicate()
	_pique.add_theme_stylebox_override("normal", fond_p)
	_pique.visible = false
	_racine.add_child(_pique)


## Bouton de la colonne. `touche` : son raccourci clavier, écrit entre parenthèses après le libellé sur le PC
## seulement (retour d'utilisateur du 24/11/2026) ; libellé changé ensuite par libeller(). Même dessin que la barre
## du haut du PC (BoutonHud de perce_neige_sim.py) : Liberation Sans grasse, blanc.
func _bouton(texte: String, aide: String, touche: String = "") -> Button:
	var b: Button = Button.new()
	b.set_meta("base", texte)
	b.set_meta("touche", touche)
	b.text = texte
	b.tooltip_text = aide
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(170, 64)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_font_override("font", PolicesJeu.grasse())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color(1, 1, 1))
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.13, 0.20, 0.55)
	sb.border_color = Color(0.55, 0.75, 1.0, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	var sbp: StyleBoxFlat = sb.duplicate()
	sbp.bg_color = Color(0.20, 0.65, 0.30, 0.90)
	b.add_theme_stylebox_override("pressed", sbp)
	_boutons.append(b)
	return b


## Libellé d'un bouton de la colonne, suivi de son raccourci sur le PC.
func libeller(b: Button, texte: String) -> void:
	b.set_meta("base", texte)
	var t: String = texte
	var k: String = String(b.get_meta("touche", ""))
	if k != "" and _au_clavier:
		t += " (%s)" % k
	if b.text != t:
		b.text = t


var _au_clavier: bool = false
var _col: VFlowContainer = null
const LARGEUR_PC: float = 236.0         # (= LARGEUR_BOUTON de BoutonHud, perce_neige_sim.py)


## PC (3D embarquée dans la fenêtre du simulateur) : raccourcis écrits sur les boutons.
func _suivre_clavier() -> void:
	var pc: bool = main != null and bool(main.get("client_mode"))
	if pc == _au_clavier:
		return
	_au_clavier = pc
	# (plus larges avec le raccourci : « SERVICE AUTO (X) » ; la barre du haut du PC prend la même largeur)
	var l: float = LARGEUR_PC if pc else 170.0
	if _col != null:
		_col.offset_left = -24.0 - l
	for b in _boutons:
		if not is_instance_valid(b):
			continue
		(b as Button).custom_minimum_size.x = l
		libeller(b, String((b as Button).get_meta("base", (b as Button).text)))


func basculer_vue() -> void:
	if skieur == null:
		return
	skieur.premiere_personne = not skieur.premiere_personne
	# (« 1re / 3e personne, c'est pas clair », 24/11/2026 : CAMÉRA, comme dans les jeux ; l'info-bulle dit laquelle)
	_b_vue.tooltip_text = ("Caméra : par les yeux du skieur — toucher pour passer derrière lui (touche V)" if skieur.premiere_personne
		else "Caméra : derrière le skieur — toucher pour voir par ses yeux (touche V)")


## Bouton EXPLOIT. enfoncé ou non (état de l'exploitation automatique).
func set_exploitation(on: bool) -> void:
	if _b_exploit != null and _b_exploit.button_pressed != on:
		_b_exploit.set_pressed_no_signal(on)


## Bouton AUTO enfoncé ou non (sans rappeler main).
func set_auto(on: bool) -> void:
	if _b_auto != null and _b_auto.button_pressed != on:
		_b_auto.set_pressed_no_signal(on)


## Chaussé ou pas : libellés CHAUSSER / DÉCHAUSSER, COURIR / SCHUSS.
func chausse_affiche() -> bool:
	return _chausse


func set_chausse(oui: bool) -> void:
	_chausse = oui
	_maj_carte()
	libeller(_b_ski, "DÉCHAUSSER" if oui else "CHAUSSER")
	libeller(_b_courir, "SCHUSS" if oui else "COURIR")
	if skieur != null:
		_b_courir.set_pressed_no_signal(skieur.schuss if oui else skieur.course)
	if not oui:
		_info.text = ""
		_info.visible = false


func _maj_carte() -> void:
	if carte != null:
		carte.visible = (_chausse and not _carte_masquee) or (not _chausse and _carte_a_pied)
	if _b_carte != null:
		_b_carte.visible = true
		_b_carte.set_pressed_no_signal(carte != null and carte.visible)


## Ligne du haut, à ski : vitesse et piste.
func set_info(t: String) -> void:
	if _info != null and _info.text != t:
		_info.text = t
		_info.visible = t != ""        # pas de fond vide


## Message au milieu de l'écran pendant `duree` secondes.
func message(t: String, duree: float = 3.0) -> void:
	if _msg != null:
		_msg.text = t
		_t_msg = duree


## Pique sarcastique, sur sa propre ligne.
## `info` : annonce de course (chrono…), affichée sans attendre (jamais à bord d'un train ni en banc_capture).Rend vrai si elle est affichée (une pique toutes les 15 s).
func pique(t: String, duree: float = 6.0, info: bool = false) -> bool:
	if _pique == null or t == "" or _pique_masquee or pique_coupee or not (PNQuips.libre() or info):
		return false
	_pique.text = t
	# (fond au ras du texte, 1 040 px au plus : au-delà il passe à la ligne)
	var l_t: float = _pique.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var demi: float = minf(l_t * 0.5 + 22.0, 520.0)
	_pique.offset_left = -demi
	_pique.offset_right = demi
	_pique.offset_bottom = _pique.offset_top              # (hauteur : celle du texte)
	_t_pique = duree
	return true


## Piques masquées pendant les vues train (à bord d'une rame) : la ligne des piques, au milieu de l'écran, recouvrait
## les écrans d'information voyageurs (retour d'utilisateur du 17/12/2026 : « Trou noir… » par-dessus la vue TMB).
func masquer_pique(m: bool) -> void:
	_pique_masquee = m


func _process(delta: float) -> void:
	if _pique != null:
		var vue: bool = _pique.text != "" and not (_pique_masquee or pique_coupee)
		if _pique.visible != vue:
			_pique.visible = vue
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("commandes_skieur", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	# poste de remontée : la remontée où l'on est, ou la plus proche (à
	# moins de 400 m d'une gare) ; le pupitre suit quand on en change
	_t_stop -= delta
	if _t_stop <= 0.0 and _b_stop != null and main != null and skieur != null:
		_t_stop = 0.25
		var rm_s: RemonteesDomaine = main.get("remontees")
		var a_lui: LigneRemontee = ArretUsager.du_skieur(rm_s, skieur)
		_b_stop.visible = a_lui != null
		if rm_s != null and rm_s.sur_perche():
			_ms_perche = Time.get_ticks_msec()
		if a_lui != null and not _stop_dit and not vient_de_lacher():
			_stop_dit = true
			message(a_lui.exploitation()._tr(["Arrêt d'urgence : touche E, STOP, ou clic sur le bouton rouge", "Emergency stop: E key, STOP, or click the red button"]), 6.0)
		var dit: String = ArretUsager.suivre(0.25, skieur.global_position)
		if dit != "" and (_t_msg <= 0.0 or _msg.text == _decompte):
			_decompte = dit
			message(dit, 2.5)
	_t_poste -= delta
	if _t_poste <= 0.0 and _b_poste != null and main != null and skieur != null:
		_t_poste = 0.5
		var rm: RemonteesDomaine = main.get("remontees")
		var lg: LigneRemontee = rm.ligne_courante(skieur.global_position) if rm != null else null
		# au Perce-Neige (gare ou rame), pas à bord d'une autre remontée : c'est lui, pas la voisine
		if lg != null and rm.a_bord.is_empty() and bool(main.call("skieur_au_perce_neige")):
			lg = null
		# PC : le pupitre de la fenêtre du simulateur est LE poste (cadrans, pannes au choix, évacuation) ; ce poste-ci
		# faisait doublon (retour d'utilisateur du 24/11/2026) — il reste suivi pour le trajet de la télémesure
		# train : à bord d'une rame, ou sur un quai (à 15 m d'un arrêt près d'une remontée, 60 m sinon), le pupitre est
		# celui de sa ligne — aussi sur le PC, dont la fenêtre n'a pas de pupitre de train
		var l_train: Dictionary = {}
		var trains: Node = main.get_node_or_null("Trains") if poste_train != null else null
		if trains != null and bool(trains.get("pret")) and trains.has_method("ligne_pupitre") and (rm == null or rm.a_bord.is_empty()):
			l_train = trains.call("ligne_pupitre", skieur, 15.0 if lg != null else 60.0)
		if not l_train.is_empty():
			lg = null
		if poste_train != null:
			poste_train.set("trains", trains)
			poste_train.set("skieur", skieur)
			poste_train.set("ligne", l_train)
			if l_train.is_empty() and poste_train.visible:
				poste_train.visible = false
				_b_poste.set_pressed_no_signal(false)
			if poste_train.visible:
				GlisserPanneau.borner(poste_train)
		var pf: CanvasLayer = main.get("pupitre_funi")
		# à pied : la remontée voisine choisie au pupitre, tant qu'elle est à portée
		var proches: Array = []
		if lg != null and rm.a_bord.is_empty() and rm.funival_ou(skieur.global_position) == null:
			proches = rm.lignes_proches(skieur.global_position)
			if poste.choisie != null and poste.choisie in proches:
				lg = poste.choisie
		if proches.is_empty() or not poste.choisie in proches:
			poste.choisie = null
		var au_f: bool = false
		if pf != null and l_train.is_empty() and (rm == null or rm.a_bord.is_empty()):
			# dans une gare ou une rame du funiculaire ; dehors, à sa porte (25 m), ou à 120 m s'il n'y a pas d'autre remontée
			au_f = bool(main.call("skieur_au_perce_neige")) or pf.distance(skieur.global_position) < (120.0 if lg == null else 25.0)
			if au_f:
				lg = null
		if au_f != _au_funiculaire:
			_au_funiculaire = au_f
			if not au_f and pf.panneau.visible:
				pf.montrer(false)
				_b_poste.set_pressed_no_signal(false)
		_b_poste.visible = (lg != null and not bool(main.get("client_mode"))) or not l_train.is_empty() or au_f
		poste.ligne = lg
		poste.proposer(proches if lg != null else [])
		# ligne suivie : pannes au hasard, télémesure vers le pupitre du PC
		if lg != ligne_suivie:
			if ligne_suivie != null and is_instance_valid(ligne_suivie):
				ligne_suivie.exploitation().suivie = false
			ligne_suivie = lg
			if lg != null:
				lg.exploitation().suivie = true
		var sur_e: bool = skieur.sur_echelle()
		# (il faut l'obstacle à deux relevés de suite, 0,5 s : un siège qui passe ou un mur balayé du regard faisait
		# surgir le bouton une fraction de seconde et décalait toute la colonne — essai à l'écran du 05/12/2026)
		var hisser_possible: bool = not skieur.chausse and not skieur.embarque and not skieur.assis and skieur.support == null and not sur_e and not _b_hisser.disabled and not bool(main.get("client_mode")) and skieur.obstacle_devant() and skieur.hisser(true)
		_n_hisser = _n_hisser + 1 if hisser_possible else 0
		_b_hisser.visible = _n_hisser >= 2
		var toit: bool = rm != null and rm.toit_possible()
		_b_echelle.visible = toit or sur_e or (rm != null and not skieur.chausse and not skieur.embarque and rm.echelle_proche(skieur.global_position) != null)
		if _b_echelle.visible:
			libeller(_b_echelle, ("DANS LA CABINE" if rm.sur_toit else "TOIT") if toit else ("DESCENDRE" if skieur._echelle_auto >= 0.0 or skieur.echelle_en_haut() else "GRIMPER") if sur_e else "GRIMPER")
		# MESURE : décompte pendant le relevé
		var pm2: Node = main.get("perf_manager")
		if pm2 != null and _b_mesure != null:
			var t_m: String = "MESURE…" if bool(pm2.call("releve_en_cours")) else "MESURE"
			libeller(_b_mesure, t_m)
		_b_corde.visible = rm != null and rm.corde_possible()
		var rj: bool = not Rejoindre.cibles(main.get("reseau")).is_empty()
		if _b_rejoindre != null and _b_rejoindre.visible != rj:
			_b_rejoindre.visible = rj
		var inter: bool = rm != null and rm.descente_inter_possible()
		if _b_inter.visible != inter:
			_b_inter.visible = inter
		if inter:
			libeller(_b_inter, "RESTER À BORD" if rm.descente_inter else "DESCENDRE ICI")
		# sur une perche, CHAUSSER devient LÂCHER (lâcher la perche en ligne)
		var perche: bool = rm != null and rm.sur_perche()
		var t_ski: String = "LÂCHER" if perche else ("DÉCHAUSSER" if _chausse else "CHAUSSER")
		if rm != null and rm.ressortie_cabine() > 0:
			t_ski = "SORTIR"
		libeller(_b_ski, t_ski)
		if lg == null and poste.visible:
			poste.visible = false
			_b_poste.set_pressed_no_signal(poste_train != null and poste_train.visible or _au_funiculaire and main.pupitre_funi.panneau.visible)
		if poste.visible:
			GlisserPanneau.borner(poste)       # (écran retaillé, plein écran)
		# boutons en double sur le PC (retour d'utilisateur du 19/11/2026) : QUITTER = CONDUIRE de la barre du PC
		if _b_quitter != null and _b_quitter.visible == bool(main.get("client_mode")):
			_b_quitter.visible = not bool(main.get("client_mode"))
		# SERVICE AUTO : sur le PC, le pupitre du Perce-Neige l'a déjà (EXPL. AUTO, X) quand c'est lui qui est affiché,
		# c'est-à-dire hors d'une remontée (retour d'utilisateur du 25/11/2026 : « boutons en doublon, fais le ménage »)
		if _b_exploit != null:
			var vis_x: bool = not bool(main.get("client_mode")) or ligne_suivie != null
			if _b_exploit.visible != vis_x:
				_b_exploit.visible = vis_x
		_suivre_clavier()
	if _t_pique > 0.0:
		_t_pique -= delta
		if _t_pique <= 0.0 and _pique != null:
			_pique.text = ""
	if _t_msg > 0.0:
		_t_msg -= delta
		if _t_msg <= 0.0 and _msg != null:
			_msg.text = ""


## Le bouton ÉVACUER n'apparaît que dans une rame arrêtée en tunnel.
## Bouton VUE LIGNE : nom de la vue en cours, caché hors remontée ("").
func set_vue_ligne(nom: String) -> void:
	if _b_vue_ligne == null:
		return
	var oui: bool = nom != ""
	if _b_vue_ligne.visible != oui:
		_b_vue_ligne.visible = oui
	var t: String = "VUE LIGNE" if nom == "" or nom == "SKIEUR" else nom
	if oui:
		libeller(_b_vue_ligne, t)


func set_evacuation_possible(oui: bool) -> void:
	if _b_evac != null and _b_evac.visible != oui:
		_b_evac.visible = oui


## Le bouton CONDUIRE n'apparaît qu'à côté du poste de pilotage.
## Au poste du Perce-Neige (main, chaque image).
var conduite_pn: bool = false


func set_conduite_possible(oui: bool) -> void:
	conduite_pn = oui
	var vis: bool = pilotage_possible()
	if _b_conduire != null and _b_conduire.visible != vis:
		_b_conduire.visible = vis


## Va-et-vient (Funival, téléphérique) où l'on est : on peut en prendre les commandes.
func ligne_pilotable() -> LigneRemontee:
	var rm: RemonteesDomaine = main.get("remontees") if main != null else null
	var vs: Array = rm.vehicule_du_skieur() if rm != null else []
	if vs.is_empty() or not (vs[0] as LigneRemontee).vaetvient():
		return null
	return vs[0]


func pilotage_possible() -> bool:
	return conduite_pn or ligne_pilotable() != null


## M : carte des pistes affichée ou cachée.
func basculer_carte() -> void:
	if _b_carte != null:
		_b_carte.button_pressed = not _b_carte.button_pressed


## PILOTER à bord d'un va-et-vient : le pupitre s'ouvre (PC : celui de la fenêtre du simulateur, déplié).
func ouvrir_poste() -> void:
	if main != null and bool(main.get("client_mode")):
		var sr: Node = main.get("state_receiver")
		if sr != null:
			sr.call("envoyer", {"pupitre_deplier": true})
	elif poste != null:
		poste.visible = true
		if _b_poste != null:
			_b_poste.set_pressed_no_signal(true)


## Poste montré ou caché : première fois placé en haut à gauche (sur le PC, sous la rangée de boutons de la fenêtre
## du simulateur), borné à l'écran ; le PC en est averti (un seul poste de conduite à la fois).
func _poste_affiche() -> void:
	var pc: bool = main != null and bool(main.get("client_mode"))
	if poste.visible:
		if not poste.has_meta("place"):
			poste.set_meta("place", true)
			poste.position = Vector2(16.0, 72.0 if pc else 140.0)
		(func() -> void: GlisserPanneau.borner(poste)).call_deferred()
	if pc and main.get("state_receiver") != null:
		main.state_receiver.envoyer({"poste_skieur": poste.visible})


## Le PC a déplié son pupitre en surimpression : notre poste se ferme.
func fermer_poste() -> void:
	if poste != null and poste.visible:
		poste.visible = false
		if _b_poste != null:
			_b_poste.set_pressed_no_signal(false)


func _dessiner_joy() -> void:
	var c: Vector2 = Vector2(R_BASE, R_BASE)
	_joy.draw_circle(c, R_BASE, Color(0.10, 0.13, 0.20, 0.35))
	_joy.draw_arc(c, R_BASE, 0.0, TAU, 48, Color(0.55, 0.75, 1.0, 0.7), 3.0)
	_joy.draw_circle(c + _bouton_pos, R_BOUTON, Color(0.55, 0.75, 1.0, 0.55))


func _sur_un_bouton(p: Vector2) -> bool:
	# panneau en plein écran ouvert (RÉSEAU, heure) : tous ses doigts sont pour lui — un doigt sur la moitié gauche
	# faisait naître le joystick et le bouton ou le champ dessous ne recevait rien (21/11/2026 : « impossible de rentrer
	# le code »)
	for c in get_children():
		if c is CanvasLayer and (c.name == "PanneauReseau" or c.name == "ReglageHeure" or c.name == Aide.NOM):
			return true
	# la carte se glisse au doigt : elle ne doit pas tourner la vue en même temps
	if carte != null and carte.is_visible_in_tree() and carte.get_global_rect().has_point(p):
		return true
	# le poste aussi (ses boutons, et on le tire par son fond) : un doigt posé dessus, à gauche, faisait naître le
	# joystick
	if poste != null and poste.is_visible_in_tree() and poste.get_global_rect().has_point(p):
		return true
	for b in _boutons:
		if is_instance_valid(b) and (b as Button).visible and (b as Button).get_global_rect().has_point(p):
			return true
	return false


## Doigt levé : son emplacement (joystick, vue, pincement) est libéré.
func _lacher(i: int) -> void:
	_doigts.erase(i)
	if skieur != null:
		skieur.doigts = _doigts.size()
	if i == _doigt_joy:
		_doigt_joy = -1
		_bouton_pos = Vector2.ZERO
		if skieur != null:
			skieur.entree = Vector2.ZERO
		if _pos_joy_defaut != Vector2.ZERO:
			_joy.position = _pos_joy_defaut
		_joy.queue_redraw()
	elif i == _doigt_vue:
		_doigt_vue = _doigt_zoom
		_pos_vue = _pos_zoom
		_doigt_zoom = -1
	elif i == _doigt_zoom:
		_doigt_zoom = -1


## Fenêtre qui perd ou reprend le premier plan : un doigt (ou un clic pris pour un doigt) dont le relâché tombe hors de
## la fenêtre restait « posé » — joystick affiché, souris ignorée par le skieur, plus aucune commande (essai à
## l'écran du 05/12/2026, fenêtre débordant de l'écran en session à distance).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if is_inside_tree() and not _doigts.is_empty() or _doigt_joy >= 0 or _doigt_vue >= 0 or _doigt_zoom >= 0:
			oublier_doigts()


## Tous les doigts oubliés (commandes masquées : on ne verra pas leur relâché).
func oublier_doigts() -> void:
	for i in _doigts.keys():
		_lacher(int(i))
	for i in [_doigt_joy, _doigt_vue, _doigt_zoom]:
		if i >= 0:
			_lacher(i)
	_doigts.clear()
	if skieur != null:
		skieur.doigts = 0


func _input(event: InputEvent) -> void:
	# (vue figée, retour d'utilisateur du 16/11/2026 : « au bout d'un certain temps impossible d'orienter la vue, elle
	# est restée figée à un angle ») : un doigt levé pendant que les commandes étaient masquées (remontée, carte, vue
	# changée) ou le skieur inactif n'était jamais vu — sa place « vue » restait prise, chaque doigt suivant devenait
	# le second d'un pincement et ne tournait plus la vue, et le skieur ignorait la souris (doigts > 0). Le relâché
	# est donc toujours pris en compte, et un doigt « reposé » sans avoir été levé repart de zéro.
	if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
		if (event as InputEventScreenTouch).index in _doigts or (event as InputEventScreenTouch).index in [_doigt_joy, _doigt_vue, _doigt_zoom]:
			if not is_instance_valid(skieur) or not skieur.actif or not visible:
				_lacher((event as InputEventScreenTouch).index)
				return
	if not is_instance_valid(skieur) or not skieur.actif or not visible:
		return
	if _clic_stop(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		var ir: int = (event as InputEventScreenTouch).index
		if ir in _doigts or ir in [_doigt_joy, _doigt_vue, _doigt_zoom]:
			_lacher(ir)
	if event is InputEventScreenTouch and not _joy.visible:
		_joy.visible = true
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		# le skieur ignore la « souris » tant qu'un doigt est posé (iPad :
		# le pouce du joystick arrivait aussi en souris et tournait la vue)
		skieur.tactile_t = Time.get_ticks_msec() / 1000.0
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			_doigts[t.index] = true
		skieur.doigts = _doigts.size()
		# comme dans les jeux (retour d'utilisateur, 08/10/2026 : « ça fait tourner la vue
		# en même temps, c'est le bazar ») : joystick FLOTTANT — il naît là
		# où le pouce se pose dans la moitié gauche de l'écran ; tout doigt
		# posé sur la moitié droite tourne la vue ; un doigt sur un bouton ne
		# fait ni l'un ni l'autre
		var moitie: float = get_viewport().get_visible_rect().size.x * 0.5
		if t.pressed:
			if _sur_un_bouton(t.position):
				return
			if _doigt_joy < 0 and t.position.x < moitie:
				_doigt_joy = t.index
				if _pos_joy_defaut == Vector2.ZERO:
					_pos_joy_defaut = _joy.position
				var ecran: Vector2 = get_viewport().get_visible_rect().size
				var centre: Vector2 = Vector2(clampf(t.position.x, R_BASE, ecran.x - R_BASE),
					clampf(t.position.y, R_BASE, ecran.y - R_BASE))
				_joy.position = centre - Vector2(R_BASE, R_BASE) - _racine.global_position
				_centre = centre
				_maj_joy(t.position)
				get_viewport().set_input_as_handled()
			elif _doigt_vue < 0:
				_doigt_vue = t.index
				_pos_vue = t.position
			elif _doigt_zoom < 0:
				# deuxième doigt sur la vue : pincer zoome la 3e personne
				_doigt_zoom = t.index
				_pos_zoom = t.position
		else:
			var etait_joy: bool = t.index == _doigt_joy
			_lacher(t.index)
			if etait_joy:
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == _doigt_joy:
			_maj_joy(d.position)
			get_viewport().set_input_as_handled()
		elif _doigt_zoom >= 0 and (d.index == _doigt_vue or d.index == _doigt_zoom):
			var avant: float = _pos_vue.distance_to(_pos_zoom)
			if d.index == _doigt_vue:
				_pos_vue = d.position
			else:
				_pos_zoom = d.position
			var apres: float = _pos_vue.distance_to(_pos_zoom)
			if avant > 10.0 and apres > 10.0:
				skieur.zoomer(avant / apres)      # écarter les doigts rapproche
		elif d.index == _doigt_vue:
			skieur.tourner_vue((d.position - _pos_vue) * 1.3)
			_pos_vue = d.position


func _maj_joy(p: Vector2) -> void:
	# la base SUIT le pouce quand il dépasse le cercle (joystick « dynamique »
	# des jeux mobiles) : on ne perd jamais le contrôle en glissant trop loin
	var d: Vector2 = p - _centre
	if d.length() > R_BASE:
		_centre += d - d.limit_length(R_BASE)
		_joy.position = _centre - Vector2(R_BASE, R_BASE) - _racine.global_position
		d = p - _centre
	_bouton_pos = d
	var v: Vector2 = d / R_BASE
	# zone morte de 12 %, puis réponse progressive
	var n: float = v.length()
	if n < 0.12:
		skieur.entree = Vector2.ZERO
	else:
		var k: float = (n - 0.12) / 0.88
		skieur.entree = Vector2(v.x, -v.y) / n * (0.12 + 0.88 * k)
	_joy.queue_redraw()
