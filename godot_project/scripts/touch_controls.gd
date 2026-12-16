class_name TouchControls
extends CanvasLayer
## Contrôles tactiles pour l'export Web / tablette (iPad, Android).
##
## Les boutons de conduite émettent les MÊMES actions d'entrée que le
## clavier via Input.action_press / action_release → aucune modification
## de la logique de jeu. AUTO et PANNE appellent directement main (retour
## d'essai Android : la synthèse d'InputEventKey ne donnait aucun retour
## d'état — AUTO est maintenant un vrai bouton à bascule qui reflète
## l'état réel de l'exploitation automatique).
##
## Placement calé sur le HUD standalone : bande cockpit en bas (~210 px),
## panneau salle des machines à droite (~330 px) → la colonne des freins
## est décalée vers l'intérieur pour ne pas être recouverte.

const PANEL_ALPHA := 0.55
const BTN_FONT := 22
const BTN_FONT_BIG := 26

var _main: Node = null          # référence à Main (AUTO / PANNE / état)
var _b_loupe: Button = null     # loupe sur le pupitre (vue cabine)
var _b_auto: Button = null
var _drive_buttons: Array = []  # boutons de conduite, grisés quand AUTO actif
var _sync_accum: float = 0.0
var _fault_tap_time: float = -10.0   # double-tap PANNE (anti fausse manip)
var _announce_menu: Control = null   # panneau des annonces audio (diffusion manuelle)
var _b_mode: Button = null           # bascule NORMAL / DEFI / PANNES
var _b_fault: Button = null
var _b_restart: Button = null        # NOUVEAU VOYAGE après une catastrophe
var _b_tunnel: Button = null         # éclairage du tunnel (enfoncé = allumé)
var _b_lights: Button = null         # phares (enfoncé = allumés)
var _b_cabin: Button = null          # éclairage cabine (enfoncé = allumé)
var _b_doors: Button = null          # portes (enfoncé = ouvertes)
var _top: HBoxContainer = null     # barre du haut (réduite à la place disponible)
var _b_skieur: Button = null         # skieur jouable (enfoncé = actif)
var _col_gauche: Control = null      # colonnes de conduite (masquées en skieur)
var _col_droite: Control = null

# Libellé du bouton MODE selon le mode courant (sans accent : police par
# défaut des exports mobiles).
const MODE_LABEL: Dictionary = {
	# (« PARTIE » : « MODE » désigne désormais MODE SKIEUR / MODE CONDUITE, 24/11/2026)
	"normal": "PARTIE\nNORMALE",
	"challenge": "PARTIE\nDÉFI",
	"panne": "PARTIE\nPANNES",
}

# Menu des annonces diffusables à la demande : clé de groupe → libellé FR.
# (Ordre = ordre d'exploitation logique. brake_noise exclu : pas de MP3.)
const ANNOUNCE_MENU: Array = [
	["doors_close",     "Fermeture des portes"],
	["welcome",         "Accueil zone glacier"],
	["exit_left",       "Sortie côté gauche"],
	["exit_upstream",   "Sortie amont (Grande Motte)"],
	["exit_downstream", "Sortie aval (Val Claret)"],
	["minor_incident",  "Incident mineur (5-10 min)"],
	["tech_incident",   "Incident technique"],
	["long_repair",     "Réparation prolongée"],
	["stop_10min",      "Arret de 10 minutes"],
	["restart",         "Remise en route"],
	["dim_light",       "Diminution de l'eclairage"],
	["return_station",  "Retour en gare"],
	["evac",            "Evacuation du vehicule"],
	["evac_car2",       "Evacuation 2e wagon"],
]


func setup(main_node: Node) -> void:
	_main = main_node


func _ready() -> void:
	layer = 90
	_build()


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("touch_controls", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	# Reflète l'état réel de l'auto-exploitation sur le bouton AUTO
	# (il peut aussi être basculé au clavier F3).
	_sync_accum += delta
	if _sync_accum < 0.25:
		return
	_sync_accum = 0.0
	if _b_loupe != null and _main != null and _main.cabin != null:
		var loupe_on: bool = _main.cabin.loupe_cible > 0.5
		if _b_loupe.button_pressed != loupe_on:
			_b_loupe.set_pressed_no_signal(loupe_on)
	if _main == null:
		return
	# Reflet du mode courant (il peut être changé au clavier M, ou par le
	# sélecteur de scénario au démarrage).
	var mode: String = str(_main.run_mode)
	if _b_mode != null:
		_b_mode.text = MODE_LABEL.get(mode, "MODE")
	if _b_fault != null:
		_b_fault.text = "PANNES" if mode == "panne" else "PANNE"
	# reflet des trois éclairages (clavier H / C / J, automate ou sim PC) :
	# enfoncé = allumé
	if _b_tunnel != null:
		_b_tunnel.set_pressed_no_signal(bool(_main.tunnel_lights_on))
	if _main.physics != null:
		if _b_lights != null:
			_b_lights.set_pressed_no_signal(bool(_main.physics.lights_head))
		if _b_cabin != null:
			_b_cabin.set_pressed_no_signal(bool(_main.physics.lights_cabin))
		if _b_doors != null:
			_b_doors.set_pressed_no_signal(bool(_main.physics.doors_open))
	# Après une panne catastrophique, rame immobilisée : sans clavier il
	# n'y avait AUCUN moyen de relancer un voyage (retour d'essai iPad
	# 2026-09-27) — le bouton NOUVEAU VOYAGE apparaît au centre. (Après une
	# collision en Défi, l'écran de fin a déjà le sien.)
	if _b_restart != null and _main.physics != null:
		var wrecked: bool = (_main.fault_manager != null
			and _main.fault_manager.is_active_catastrophic()
			and absf(_main.physics.v) < 0.1 and not _main.physics.crashed)
		# Collision hors Défi (butoir, autre rame — tous modes depuis
		# l'audit du 07/10/2026) : pas d'écran de fin, le bouton suffit.
		if _main.physics.crashed and mode != "challenge":
			wrecked = true
		_b_restart.visible = wrecked
	if _b_auto != null and _main.auto_operator != null:
		# DÉFI et PANNES se conduisent à la main : l'exploitation
		# automatique y est sans objet (elle écraserait la consigne).
		_b_auto.disabled = (mode != "normal")
		_b_auto.modulate.a = 0.35 if _b_auto.disabled else 0.92
		var auto_on: bool = _main.auto_operator.enabled
		_b_auto.set_pressed_no_signal(auto_on)
		# En AUTO, l'automate écrase la consigne chaque frame → les
		# boutons de conduite sont sans effet : les griser pour que ce
		# soit lisible (retour d'essai iPad : « les contrôles vitesse ne
		# marchent pas » — AUTO était actif).
		for b: Button in _drive_buttons:
			b.disabled = auto_on
			b.modulate.a = 0.35 if auto_on else 0.92


func _mk_button(text: String, tip: String, big: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",
		BTN_FONT_BIG if big else BTN_FONT)
	b.modulate = Color(1, 1, 1, 0.92)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.13, 0.20, PANEL_ALPHA)
	sb.border_color = Color(0.55, 0.75, 1.0, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(12)
	b.add_theme_stylebox_override("normal", sb)
	var sbp: StyleBoxFlat = sb.duplicate()
	sbp.bg_color = Color(0.20, 0.65, 0.30, 0.90)   # vert = actif/pressé
	b.add_theme_stylebox_override("pressed", sbp)
	b.add_theme_stylebox_override("hover", sb)
	return b


# Bouton "maintien" → action maintenue tant que le doigt est posé.
func _bind_hold(b: Button, action: String) -> void:
	b.button_down.connect(func() -> void: Input.action_press(action))
	b.button_up.connect(func() -> void: Input.action_release(action))


# Bouton "impulsion" → un front pressé/relâché (just_pressed côté jeu).
func _bind_tap(b: Button, action: String) -> void:
	b.button_down.connect(func() -> void: Input.action_press(action))
	b.button_up.connect(func() -> void: Input.action_release(action))


## Espace entre deux blocs de boutons d'une même rangée.
func _spacer(w: float) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(w, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _build() -> void:
	var root: Control = Control.new()
	root.name = "TouchRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- Colonne GAUCHE : consigne de vitesse (maintien) -----------------
	# (Libellés ASCII : les glyphes ▲▼ manquent de la police par défaut
	# et s'affichaient en carrés sur Android.)
	# (07/10/2026 : PORTES et PRÊT/DÉPART descendus dans cette colonne —
	# au centre bas, ils masquaient l'écran du pupitre en vue cabine)
	var left: VBoxContainer = VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left.position = Vector2(14, -217)
	left.add_theme_constant_override("separation", 18)
	root.add_child(left)
	_col_gauche = left

	var b_up: Button = _mk_button("+\nVITESSE", "Augmenter la consigne (maintenir)", true)
	b_up.custom_minimum_size = Vector2(132, 112)
	_bind_hold(b_up, "speed_up")
	left.add_child(b_up)
	_drive_buttons.append(b_up)

	var b_dn: Button = _mk_button("-\nVITESSE", "Réduire la consigne (maintenir)", true)
	b_dn.custom_minimum_size = Vector2(132, 112)
	_bind_hold(b_dn, "speed_down")
	left.add_child(b_dn)
	_drive_buttons.append(b_dn)

	# --- Colonne DROITE : freins — décalée à GAUCHE du panneau salle des
	# machines (~330 px) qui recouvrait les boutons au bord droit.
	var right: VBoxContainer = VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	right.position = Vector2(-490, -180)
	right.add_theme_constant_override("separation", 18)
	root.add_child(right)
	_col_droite = right

	var b_brake: Button = _mk_button("FREIN", "Frein de service (maintenir)", true)
	b_brake.custom_minimum_size = Vector2(132, 112)
	_bind_hold(b_brake, "brake")
	right.add_child(b_brake)
	_drive_buttons.append(b_brake)

	var b_emerg: Button = _mk_button("URGENCE", "Arrêt d'urgence", true)
	b_emerg.custom_minimum_size = Vector2(132, 112)
	var sbr: StyleBoxFlat = b_emerg.get_theme_stylebox("normal").duplicate()
	sbr.bg_color = Color(0.45, 0.08, 0.08, 0.70)
	sbr.border_color = Color(1.0, 0.35, 0.30, 0.9)
	b_emerg.add_theme_stylebox_override("normal", sbr)
	_bind_tap(b_emerg, "emergency")
	right.add_child(b_emerg)

	# --- PORTES puis PRÊT / DÉPART, sous la consigne (colonne gauche) ---
	# PORTES (retour du 06/10/2026 : « un bouton pour les portes dans la
	# PWA », comme la touche D du PC) : ouvre à quai, ferme (annonce →
	# buzzer → clip) sans partir ; enfoncé = portes ouvertes. Refus (en
	# marche, hors station) au HUD.
	_b_doors = _mk_button("PORTES",
		"Ouvrir / fermer les portes à l'arrêt (touche D) — enfoncé = ouvertes", true)
	_b_doors.custom_minimum_size = Vector2(132, 78)
	_b_doors.toggle_mode = true
	_b_doors.pressed.connect(func() -> void:
		if _main != null:
			_main.toggle_doors()
			_b_doors.set_pressed_no_signal(bool(_main.physics.doors_open)))
	left.add_child(_b_doors)

	var b_go: Button = _mk_button("PRÊT /\nDÉPART",
		"Fermer les portes et partir (relâche aussi l'urgence)", true)
	b_go.custom_minimum_size = Vector2(132, 78)
	_bind_tap(b_go, "ready_depart")
	left.add_child(b_go)

	# --- NOUVEAU VOYAGE (centre, caché ; visible après une catastrophe) ---
	_b_restart = _mk_button("NOUVEAU\nVOYAGE",
		"Repartir d'une gare après une panne catastrophique (touche R)", true)
	_b_restart.custom_minimum_size = Vector2(240, 100)
	_b_restart.set_anchors_preset(Control.PRESET_CENTER)
	_b_restart.position = Vector2(-120, -50)
	var sb_restart: StyleBoxFlat = _b_restart.get_theme_stylebox("normal").duplicate()
	sb_restart.bg_color = Color(0.45, 0.10, 0.08, 0.92)
	sb_restart.border_color = Color(1.0, 0.55, 0.35, 0.95)
	_b_restart.add_theme_stylebox_override("normal", sb_restart)
	_b_restart.add_theme_stylebox_override("hover", sb_restart)
	_b_restart.visible = false
	_b_restart.pressed.connect(func() -> void:
		if _main != null and _main.has_method("restart_trip"):
			_main.restart_trip())
	root.add_child(_b_restart)
	# PRÊT / DÉPART reste ACTIF même en mode auto : sans clavier (« Entrée »),
	# c'est le seul moyen de forcer le départ sans attendre les 30 s d'arrêt
	# en gare. L'automate détecte la séquence lancée et embraye (cf.
	# AutoOperator.WAITING_AT_STATION). → volontairement PAS dans _drive_buttons.

	# --- Rangée haut-droite : boutons secondaires, PAR BLOCS -------------
	# (demande du 2026-10-03 : « mets tout ce qui se rapporte aux lumières
	# ensemble, fais un tri des boutons pour que tout soit cohérent ») :
	#   conduite : INVERSER, AUTO | lumières : PHARES, CABINE, TUNNEL |
	#   affichage et son : VUE, ANNONCES
	# Les trois boutons de lumière sont des bascules : enfoncés = allumé.
	var top: HBoxContainer = HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# ancrée par son bord DROIT et grandissant vers la gauche : la largeur
	# réelle dépend du texte des boutons (ANNONCES débordait de l'écran)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_right = -6.0
	top.offset_left = -6.0
	top.offset_top = 10.0
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)
	_top = top
	# (iPad 4:3, 24/11/2026 : « les boutons sont trop gros et se chevauchent » — la barre, plus longue avec les noms
	# clarifiés, passait sous PANNE à gauche) : réduite à la place qui reste à droite de PANNE
	get_viewport().size_changed.connect(_ajuster_barre)
	top.resized.connect(_ajuster_barre)

	# INVERSER : demi-tour sur place (rame à l'arrêt total, à quai ou en
	# plein tunnel — cas panne : on redescend chercher la gare). Appel
	# direct de main.do_reverse(), qui joue l'annonce « retour en gare ».
	var b_rev: Button = _mk_button("INVERSER",
		"Inverser le sens de marche (rame à l'arrêt) — retour vers la gare")
	b_rev.custom_minimum_size = Vector2(112, 56)
	b_rev.pressed.connect(func() -> void:
		if _main != null:
			_main.do_reverse())
	top.add_child(b_rev)

	# AUTO : appel DIRECT du jeu (pas de synthèse clavier — plus fiable
	# sur web) ; vrai bouton à bascule, vert quand l'exploitation
	# automatique est active.
	_b_auto = _mk_button("SERVICE AUTO",
		"SERVICE AUTO (F3) : tout le service — embarquement ~30 s puis " +
		"départ, trajets enchaînés. Vert = actif. (Le PILOTE AUTO d'un seul " +
		"voyage n'existe que sur le PC ; la BOUCLE est celle du skieur.)")
	_b_auto.custom_minimum_size = Vector2(150, 56)
	_b_auto.toggle_mode = true
	_b_auto.toggled.connect(func(_on: bool) -> void:
		if _main != null and _main.auto_operator != null:
			_main.auto_operator.toggle())
	top.add_child(_b_auto)

	top.add_child(_spacer(14))

	_b_lights = _mk_button("PHARES", "Phares avant (touche H) — enfoncé = allumés")
	_b_lights.custom_minimum_size = Vector2(102, 56)
	_b_lights.toggle_mode = true
	_bind_tap(_b_lights, "toggle_headlights")
	top.add_child(_b_lights)

	_b_cabin = _mk_button("ÉCLAIRAGE", "Éclairage de la cabine (touche C) — enfoncé = allumé")
	_b_cabin.custom_minimum_size = Vector2(102, 56)
	_b_cabin.toggle_mode = true
	_b_cabin.pressed.connect(func() -> void:
		if _main != null:
			_main.toggle_cabin_lights())
	top.add_child(_b_cabin)

	# TUNNEL : coupe / rallume tout l'éclairage du tunnel (touche J)
	_b_tunnel = _mk_button("TUNNEL", "Éclairage du tunnel (touche J) — enfoncé = allumé")
	_b_tunnel.custom_minimum_size = Vector2(102, 56)
	_b_tunnel.toggle_mode = true
	_b_tunnel.pressed.connect(func() -> void:
		if _main != null:
			_main.toggle_tunnel_lights())
	top.add_child(_b_tunnel)

	top.add_child(_spacer(14))

	var b_view: Button = _mk_button("CAMÉRA", "Caméra : cabine → extérieure → salle des machines (touche O)")
	b_view.custom_minimum_size = Vector2(102, 56)
	_bind_tap(b_view, "toggle_view")
	top.add_child(b_view)

	# LOUPE (08/10/2026) : zoom sur le pupitre et l'écran Pro-face en vue
	# cabine (molette ou pincement font pareil)
	_b_loupe = _mk_button("LOUPE", "Zoom sur le pupitre et l'écran Pro-face, en vue cabine (molette ou pincement)")
	_b_loupe.custom_minimum_size = Vector2(102, 56)
	_b_loupe.toggle_mode = true
	_b_loupe.toggled.connect(func(on: bool) -> void:
		if _main != null and _main.cabin != null:
			_main.cabin.set_loupe(on))
	top.add_child(_b_loupe)

	# SKIEUR (07/10/2026) : le skieur jouable — on marche dans les gares,
	# on prend le funiculaire, on va au poste (touche K)
	_b_skieur = _mk_button("MODE SKIEUR", "Mode skieur : marcher et skier sur le domaine (touche F9 ou K)")
	_b_skieur.custom_minimum_size = Vector2(112, 56)
	_b_skieur.toggle_mode = true
	_b_skieur.pressed.connect(func() -> void:
		if _main != null:
			_main.basculer_skieur()
			_b_skieur.set_pressed_no_signal(bool(_main.mode_skieur)))
	top.add_child(_b_skieur)

	# ANNONCES : ouvre/ferme le menu des annonces audio à diffuser à la
	# demande (appel direct du système d'annonces, pas de synthèse clavier).
	var b_ann: Button = _mk_button("ANNONCES", "Diffuser une annonce audio")
	b_ann.custom_minimum_size = Vector2(120, 56)
	b_ann.pressed.connect(_toggle_announce_menu)
	top.add_child(b_ann)

	# PANNE : isolé en HAUT-GAUCHE, loin d'AUTO — un doigt qui ratait
	# AUTO déclenchait une panne (dont l'annonce « évacuation », retour
	# d'essai iPad 2026-07-12) ; et DOUBLE-TAP requis (< 1,5 s) pour
	# déclencher, un seul tap suffit pour la lever.
	var b_fault: Button = _mk_button("PANNE",
		"DOUBLE-TAP : déclencher une panne aléatoire — un tap : la lever. " +
		"En mode PANNES : ouvre la liste des 15 pannes.")
	b_fault.custom_minimum_size = Vector2(102, 56)
	b_fault.set_anchors_preset(Control.PRESET_TOP_LEFT)
	b_fault.position = Vector2(320, 10)   # à droite du panneau status
	b_fault.pressed.connect(func() -> void:
		if _main == null or _main.fault_manager == null:
			return
		# Mode PANNES : le bouton ouvre le SÉLECTEUR (les 15 pannes, avec
		# leur sévérité) — c'est le dialogue F du sim PC. Ailleurs, on
		# garde le double-tap historique (panne aléatoire / un tap = lever).
		if _main.run_mode == "panne" and _main.fault_picker != null:
			_main.fault_picker.toggle()
			return
		if _main.fault_manager.is_active():
			_main.fault_manager.clear_active()
			return
		var now: float = Time.get_ticks_msec() / 1000.0
		if now - _fault_tap_time < 1.5:
			_main.fault_manager.trigger_random()
			_fault_tap_time = -10.0
		else:
			_fault_tap_time = now)
	root.add_child(b_fault)
	_b_fault = b_fault

	# MODE : rotation NORMAL → DÉFI → PANNES (touche M au clavier). Sur
	# iPad il n'y a pas de clavier : c'est le seul moyen de changer de mode
	# sans relancer la page.
	_b_mode = _mk_button("PARTIE\nNORMALE",
		"Changer de mode : NORMAL (exploitation), DEFI (conduite notee), " +
		"PANNES (incidents a gerer)")
	_b_mode.custom_minimum_size = Vector2(126, 62)
	_b_mode.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_b_mode.position = Vector2(16, 88)   # sous le panneau status
	_b_mode.pressed.connect(func() -> void:
		if _main == null:
			return
		var order: Array = ["normal", "challenge", "panne"]
		var idx: int = order.find(_main.run_mode)
		_main.set_run_mode(order[(maxi(idx, 0) + 1) % order.size()]))
	root.add_child(_b_mode)

	# MODE SKIEUR en bout de rangée, dans le coin : il reste au même endroit quand la rangée s'efface à ski (un
	# second appui au même endroit tombait sur ANNONCES — essai de la page web du 06/12/2026)
	if _top != null and _b_skieur != null:
		_top.move_child(_b_skieur, -1)
	# Menu des annonces (masqué par défaut, superposé au centre)
	_build_announce_menu(root)


## Vue skieur : les commandes de conduite s'effacent (le skieur a les
## siennes, CommandesSkieur).
func set_mode_skieur(on: bool) -> void:
	for c in [_col_gauche, _col_droite]:
		if c != null:
			(c as Control).visible = not on
	# (toute la rangée de conduite du funiculaire s'efface aussi : à ski il ne reste que MODE SKIEUR, pour revenir
	# au pupitre — elle restait affichée par-dessus le domaine, essai de la page web du 06/12/2026)
	if _top != null:
		for b in _top.get_children():
			if b is Control and b != _b_skieur:
				(b as Control).visible = not on
	for b2 in [_b_fault, _b_mode]:
		if b2 != null:
			(b2 as Control).visible = not on
	if _b_skieur != null:
		_b_skieur.set_pressed_no_signal(on)
	if on and _announce_menu != null:
		_announce_menu.visible = false


# ---------------------------------------------------------------------------
# Menu des annonces audio — diffusion manuelle à la demande.
# ---------------------------------------------------------------------------

func _build_announce_menu(root: Control) -> void:
	# Voile semi-opaque plein écran + panneau centré avec un bouton par
	# annonce. Chaque bouton appelle Announcements.play_now(clé) → coupe
	# l'annonce en cours et diffuse tout de suite (pas de cooldown).
	var overlay: Panel = Panel.new()
	overlay.name = "AnnounceMenu"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	var ov_style: StyleBoxFlat = StyleBoxFlat.new()
	ov_style.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	overlay.add_theme_stylebox_override("panel", ov_style)
	root.add_child(overlay)
	_announce_menu = overlay

	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 620)
	panel.position = Vector2(-280, -310)
	var p_style: StyleBoxFlat = StyleBoxFlat.new()
	p_style.bg_color = Color(0.08, 0.11, 0.17, 0.97)
	p_style.border_color = Color(0.55, 0.75, 1.0, 0.85)
	p_style.set_border_width_all(2)
	p_style.set_corner_radius_all(16)
	p_style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", p_style)
	overlay.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "ANNONCES AUDIO"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# Liste défilante des annonces
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(528, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for entry: Array in ANNOUNCE_MENU:
		var key: String = entry[0]
		var label: String = entry[1]
		var b: Button = _mk_button(label, "Diffuser : " + label)
		b.custom_minimum_size = Vector2(508, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_play_announcement.bind(key))
		list.add_child(b)

	# Pied : STOP (couper) + FERMER
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(footer)

	var b_stop: Button = _mk_button("STOP", "Couper l'annonce en cours")
	b_stop.custom_minimum_size = Vector2(240, 56)
	var sb_stop: StyleBoxFlat = b_stop.get_theme_stylebox("normal").duplicate()
	sb_stop.bg_color = Color(0.45, 0.20, 0.08, 0.75)
	sb_stop.border_color = Color(1.0, 0.60, 0.30, 0.9)
	b_stop.add_theme_stylebox_override("normal", sb_stop)
	b_stop.pressed.connect(func() -> void:
		if _main != null and _main.announcements != null:
			_main.announcements.stop_all())
	footer.add_child(b_stop)

	var b_close: Button = _mk_button("FERMER", "Fermer le menu")
	b_close.custom_minimum_size = Vector2(240, 56)
	b_close.pressed.connect(_toggle_announce_menu)
	footer.add_child(b_close)


func _toggle_announce_menu() -> void:
	if _announce_menu != null:
		_announce_menu.visible = not _announce_menu.visible


func _play_announcement(key: String) -> void:
	if _main != null and _main.announcements != null:
		_main.announcements.play_now(key)


## Barre du haut : réduite (même proportion) pour tenir entre le bouton PANNE (x 320 + 102) et le bord droit.
func _ajuster_barre() -> void:
	if _top == null:
		return
	var w: float = _top.get_combined_minimum_size().x
	var dispo: float = _top.get_viewport_rect().size.x - 6.0 - (320.0 + 102.0 + 12.0)
	var e: float = clampf(dispo / maxf(w, 1.0), 0.5, 1.0)
	_top.pivot_offset = Vector2(_top.size.x, 0.0)
	_top.scale = Vector2(e, e)
