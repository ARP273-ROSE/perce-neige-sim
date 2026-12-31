class_name HUD
extends CanvasLayer
## HUD principal — assemble :
##   - CockpitPanel (bandeau bas, console Von Roll style)
##   - MachineRoomPanel (colonne droite, schéma cable + poulies + 3 moteurs)
##   - Panneau panne (haut droit, sur transition couleur sévérité)
##   - Status texte minimal en haut gauche (mode vue, langue, temps trip)
##   - Help bar (raccourcis)
## Bilingue FR/EN via OS locale.

var physics: TrainPhysics = null
var fault_manager: FaultManager = null
var lang: String = "fr"
var run_mode: String = "normal"   # normal | challenge | panne

@onready var _status_label: Label
@onready var _help_label: Label
@onready var _fault_panel: Panel
@onready var _fault_label: Label
@onready var _fault_severity_label: Label
@onready var _fault_timer_label: Label
@onready var _fault_what_label: Label
@onready var _fault_do_label: Label
@onready var _cockpit: CockpitPanel
@onready var _machine_room: MachineRoomPanel


func _ready() -> void:
	_detect_lang()
	_build_ui()
	set_process(true)


func _detect_lang() -> void:
	lang = "en" if "--langue=en" in OS.get_cmdline_user_args() else "fr"


func _t(en: String, fr: String) -> String:
	return fr if lang == "fr" else en


func _build_ui() -> void:
	# --- Console cockpit (bandeau bas, full-width) ---
	var porte: Node = get_tree().root.get_node_or_null("CimesPorte")
	neuf = porte != null and porte.get("station") != null
	_cockpit = CockpitPanel.new()
	_cockpit.name = "CockpitPanel"
	add_child(_cockpit)

	# --- Panneau salle des machines (colonne droite) ---
	_machine_room = MachineRoomPanel.new()
	_machine_room.name = "MachineRoomPanel"
	add_child(_machine_room)
	cache_panel(_cockpit)
	cache_panel(_machine_room)

	# --- Petit status label haut-gauche (titre + état trip succinct) ---
	var top_panel: Panel = Panel.new()
	top_panel.name = "TopStatus"
	top_panel.position = Vector2(16, 16)
	top_panel.size = Vector2(280, 64)
	var top_style: StyleBoxFlat = StyleBoxFlat.new()
	top_style.bg_color = Color(0.06, 0.08, 0.12, 0.88)
	top_style.border_color = Color(0.95, 0.85, 0.20)
	top_style.border_width_left = 2
	top_style.border_width_top = 2
	top_style.border_width_right = 2
	top_style.border_width_bottom = 2
	top_style.corner_radius_top_left = 6
	top_style.corner_radius_top_right = 6
	top_style.corner_radius_bottom_left = 6
	top_style.corner_radius_bottom_right = 6
	top_panel.add_theme_stylebox_override("panel", fond_neuf() if neuf else top_style)
	add_child(top_panel)

	var top_vbox: VBoxContainer = VBoxContainer.new()
	top_vbox.position = Vector2(10, 6)
	top_vbox.size = Vector2(260, 50)
	top_vbox.add_theme_constant_override("separation", 2)
	top_panel.add_child(top_vbox)

	var title: Label = Label.new()
	title.text = "PERCE-NEIGE SIM 3D" if PNConstants.VERSION_APP == "dev" \
		else "PERCE-NEIGE SIM 3D · v" + PNConstants.VERSION_APP
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.30))
	title.add_theme_font_size_override("font_size", 14)
	top_vbox.add_child(title)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_status_label.add_theme_font_size_override("font_size", 12)
	top_vbox.add_child(_status_label)

	# --- Help bar (raccourcis CLAVIER — masquée sur écran tactile : les
	# boutons tactiles couvrent tout, et F1/F2… n'ont pas de sens) ---
	_help_label = Label.new()
	_help_label.visible = not neuf and not DisplayServer.is_touchscreen_available()
	_help_label.text = _t(
		"Up/Down Setpoint · Space Brake · Shift Emerg · Enter Depart · D Doors · I Reverse · H Headlights · C Cabin lights · J Tunnel lights · V View · M Mode · F Fault picker · R New trip · F1 Fault · F2 Clear · F3 Auto-op · K Skier",
		"Haut/Bas Consigne · Espace Frein · Shift Urgence · Entrée Départ · D Portes · I Inverser · H Phares · C Éclairage cabine · J Éclairage tunnel · V Vue · M Mode · F Choisir panne · R Nouveau voyage · F1 Panne · F2 Clear · F3 Exploitation auto · K Skieur · Molette Loupe pupitre"
	)
	# navigateur : les boutons à l'écran sont là aussi (main.gd) — la ligne
	# passe sous le bouton MODE, au-dessus de la colonne VITESSE
	_help_label.position = Vector2(20, 190 if OS.has_feature("web") else 218)
	_help_label.size = Vector2(1560, 22)
	_help_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.90))
	_help_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_help_label.add_theme_constant_override("outline_size", 3)
	_help_label.add_theme_font_size_override("font_size", 11)
	add_child(_help_label)

	# --- Panneau panne (haut droit, masqué par défaut) ---
	_fault_panel = Panel.new()
	_fault_panel.name = "FaultPanel"
	_fault_panel.position = Vector2(310, 16)
	_fault_panel.size = Vector2(680, 64)
	var fault_style: StyleBoxFlat = StyleBoxFlat.new()
	fault_style.bg_color = Color(0.10, 0.05, 0.05, 0.92)
	fault_style.border_color = Color(1.0, 0.30, 0.10)
	fault_style.border_width_left = 3
	fault_style.border_width_top = 3
	fault_style.border_width_right = 3
	fault_style.border_width_bottom = 3
	fault_style.corner_radius_top_left = 6
	fault_style.corner_radius_top_right = 6
	fault_style.corner_radius_bottom_left = 6
	fault_style.corner_radius_bottom_right = 6
	_fault_panel.add_theme_stylebox_override("panel", fault_style)
	_fault_panel.visible = false
	add_child(_fault_panel)

	var fault_vbox: VBoxContainer = VBoxContainer.new()
	fault_vbox.position = Vector2(12, 6)
	fault_vbox.size = Vector2(656, 50)
	fault_vbox.add_theme_constant_override("separation", 2)
	_fault_panel.add_child(fault_vbox)

	_fault_severity_label = Label.new()
	_fault_severity_label.add_theme_font_size_override("font_size", 16)
	_fault_severity_label.add_theme_color_override("font_color", Color(1.0, 0.30, 0.10))
	_fault_severity_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fault_severity_label.add_theme_constant_override("outline_size", 3)
	fault_vbox.add_child(_fault_severity_label)

	_fault_label = Label.new()
	_fault_label.add_theme_font_size_override("font_size", 14)
	_fault_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
	fault_vbox.add_child(_fault_label)

	_fault_timer_label = Label.new()
	_fault_timer_label.add_theme_font_size_override("font_size", 11)
	_fault_timer_label.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
	fault_vbox.add_child(_fault_timer_label)

	# Consigne d'exploitation (mode Pannes) : ce qui se passe, ce qu'il faut
	# faire, ce qui est bloqué. Sans ça, une panne n'est qu'un voyant rouge.
	_fault_what_label = Label.new()
	_fault_what_label.add_theme_font_size_override("font_size", 12)
	_fault_what_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	_fault_what_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fault_what_label.custom_minimum_size = Vector2(656, 0)
	fault_vbox.add_child(_fault_what_label)

	_fault_do_label = Label.new()
	_fault_do_label.add_theme_font_size_override("font_size", 12)
	_fault_do_label.add_theme_color_override("font_color", Color(0.60, 1.0, 0.70))
	_fault_do_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fault_do_label.custom_minimum_size = Vector2(656, 0)
	fault_vbox.add_child(_fault_do_label)


## Performance (retour du 30/09 : le tunnel saccade toujours sur iPad) :
## les deux grands panneaux dessinés à la main coûtaient ~220 appels de
## dessin et ~1 500 éléments 2D À CHAQUE IMAGE, alors qu'ils ne changent
## qu'à 15 Hz. Chacun est rendu dans une SubViewport à la résolution réelle
## de l'écran, que l'écran réaffiche comme une simple texture ; elle n'est
## redessinée que lorsque le panneau se redessine (redraw_at_15hz).
func cache_panel(p: Control) -> TextureRect:
	var idx: int = p.get_index()
	var tr: TextureRect = TextureRect.new()
	tr.name = String(p.name) + "Cache"
	for prop in ["anchor_left", "anchor_top", "anchor_right", "anchor_bottom",
			"offset_left", "offset_top", "offset_right", "offset_bottom"]:
		tr.set(prop, p.get(prop))
	tr.mouse_filter = p.mouse_filter
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	var sv: SubViewport = SubViewport.new()
	sv.name = "Rendu"
	sv.transparent_bg = true
	sv.disable_3d = true
	sv.gui_disable_input = true
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	remove_child(p)
	sv.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.add_child(sv)
	add_child(tr)
	move_child(tr, idx)
	tr.texture = sv.get_texture()
	tr.resized.connect(_fit_cache.bind(tr, sv))
	# fenêtre redimensionnée au même rapport (plein écran…) : la taille
	# virtuelle ne change pas, la densité de pixels si
	get_viewport().size_changed.connect(func() -> void: _fit_cache(tr, sv))
	_fit_cache(tr, sv)
	return tr


## Station de Cimes : instruments agrandis quand l'interface est réduite (leurs textes tombaient à 6 points d'écran en
## 1080p), dans la hauteur de l'écran.
func _zoom_panneaux(hauteur: float) -> float:
	return clampf(minf(0.9 / PolicesJeu.echelle(), (hauteur - MachineRoomPanel.HAUT - 24.0) / 880.0), 1.0, 1.6) if neuf else 1.0


## Taille de la SubViewport = taille du panneau × facteur d'étirement de
## l'écran (1,7 sur un iPad) : le texte reste net.
func _fit_cache(tr: TextureRect, sv: SubViewport) -> void:
	var virt: Vector2 = tr.get_viewport_rect().size
	var z: float = _zoom_panneaux(virt.y)
	if neuf:
		tr.offset_left = -CockpitPanel.LARGEUR * z
		if tr.name == &"MachineRoomPanelCache":
			tr.offset_bottom = MachineRoomPanel.HAUT + MachineRoomPanel.HAUTEUR * z
		else:
			tr.offset_top = MachineRoomPanel.HAUT + MachineRoomPanel.HAUTEUR * z + 8.0
	var win: Vector2 = Vector2(DisplayServer.window_get_size())
	var k: float = 1.0
	if virt.x > 1.0 and win.x > 1.0:
		k = maxf(win.x / virt.x, 1.0)
	var sz: Vector2 = tr.size
	if sz.x < 1.0 or sz.y < 1.0:
		return
	sv.size = Vector2i(ceili(sz.x * k), ceili(sz.y * k))
	sv.size_2d_override = Vector2i(roundi(sz.x / z), roundi(sz.y / z))
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE


## Redessine `c` à 15 Hz, au créneau décalé de `phase` (fraction de
## créneau), et rafraîchit sa SubViewport de cache. Renvoie le créneau.
##
## Rien n'est redessiné si le panneau est caché ou si `signature_affichage()`
## n'a pas changé : en rendu OpenGL, chaque cercle ou trait épais recrée ses
## tampons graphiques (144 créés puis détruits par dessin des instruments).
## Le cache d'une SubViewport se rend même quand son parent est caché.
static func redraw_at_15hz(c: CanvasItem, last_slot: int, phase: float, diviseur: int = 1) -> int:
	var slot: int = int(floor(float(Time.get_ticks_msec()) * 0.015 / diviseur + phase))
	if slot == last_slot:
		return last_slot
	var vp: Viewport = c.get_viewport()
	if vp is SubViewport:
		var porteur: CanvasItem = vp.get_parent() as CanvasItem
		if porteur != null and not porteur.is_visible_in_tree():
			return slot
	if c.has_method("signature_affichage"):
		var h: int = c.call("signature_affichage")
		if c.has_meta("_sig") and int(c.get_meta("_sig")) == h:
			return slot
		c.set_meta("_sig", h)
	c.queue_redraw()
	if vp is SubViewport:
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
	return slot


static var _tex_disque: ImageTexture = null


## Disque plein sans draw_circle() : en rendu OpenGL, chaque draw_circle crée
## ses 2 tampons graphiques à chaque dessin ; un rectangle texturé n'en crée aucun.
static func disque(c: CanvasItem, centre: Vector2, r: float, couleur: Color) -> void:
	if _tex_disque == null:
		const T: int = 64
		var img: Image = Image.create_empty(T, T, false, Image.FORMAT_RGBA8)
		var o: float = (T - 1) * 0.5
		for y in T:
			for x in T:
				var bord: float = clampf(o - Vector2(x - o, y - o).length(), 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, bord))
		img.generate_mipmaps()
		_tex_disque = ImageTexture.create_from_image(img)
	c.draw_texture_rect(_tex_disque, Rect2(centre - Vector2(r, r), Vector2(r, r) * 2.0), false, couleur)


## Trait droit sans draw_line() : épais, il crée lui aussi ses tampons à chaque dessin.
static func segment(c: CanvasItem, a: Vector2, b: Vector2, couleur: Color, largeur: float = 1.0) -> void:
	var n: Vector2 = (b - a).normalized().orthogonal() * maxf(largeur, 1.0) * 0.5
	c.draw_primitive(PackedVector2Array([a + n, b + n, b - n, a - n]),
		PackedColorArray([couleur]), PackedVector2Array())


## Station de Cimes : les panneaux de conduite prennent l'habillage du pupitre des remontées (PosteRemontee). Le Simulateur
## Perce-Neige garde le sien.
static var neuf: bool = false
static var _fonds: Array = []


static func fond_neuf() -> StyleBoxFlat:
	if _fonds.is_empty():
		var a: StyleBoxFlat = PosteRemontee.fond_poste()
		var b: StyleBoxFlat = StyleBoxFlat.new()
		b.bg_color = Color(0.03, 0.05, 0.08)
		b.set_corner_radius_all(6)
		_fonds = [a, b]
	return _fonds[0]


static func cadre(ci: CanvasItem, r: Rect2, bord: Color) -> void:
	if neuf:
		fond_neuf()
		ci.draw_style_box(_fonds[1], r)
	else:
		ci.draw_rect(r, Color(0.04, 0.05, 0.07), true)
		contour(ci, r, bord, 1.2)


static func police() -> Font:
	return PolicesJeu.reguliere() if neuf else ThemeDB.fallback_font


## Contour de rectangle sans draw_rect(…, false) : même raison que segment().
static func contour(c: CanvasItem, r: Rect2, couleur: Color, largeur: float = 1.0) -> void:
	var m: float = maxf(largeur, 1.0) * 0.5
	var x0: Vector2 = r.position
	var x1: Vector2 = r.end
	segment(c, Vector2(x0.x - m, x0.y), Vector2(x1.x + m, x0.y), couleur, largeur)
	segment(c, Vector2(x0.x - m, x1.y), Vector2(x1.x + m, x1.y), couleur, largeur)
	segment(c, Vector2(x0.x, x0.y), Vector2(x0.x, x1.y), couleur, largeur)
	segment(c, Vector2(x1.x, x0.y), Vector2(x1.x, x1.y), couleur, largeur)


## Commandes au clavier du poste de conduite (volet MANUEL du pupitre dans une station de Cimes).
func aide_clavier() -> String:
	return _help_label.text if _help_label != null else ""


## Vue skieur : les instruments de conduite (colonne de droite) s'effacent.
func set_mode_skieur(on: bool) -> void:
	if _help_label != null:
		_help_label.visible = not on and not neuf and not DisplayServer.is_touchscreen_available()
	for nom in ["TopStatus", "CockpitPanelCache", "MachineRoomPanelCache"]:
		var n: CanvasItem = get_node_or_null(nom) as CanvasItem
		if n != null:
			n.visible = not on


func set_physics(p: TrainPhysics) -> void:
	physics = p
	if _cockpit != null:
		_cockpit.setup(p, fault_manager)
	if _machine_room != null:
		_machine_room.setup(p, fault_manager)


func set_driver_rame2(rame2: bool) -> void:
	if _cockpit != null:
		_cockpit.driver_is_rame2 = rame2
	if _machine_room != null:
		_machine_room.driver_rame2 = rame2


func set_run_mode(mode: String) -> void:
	run_mode = mode


func set_fault_manager(fm: FaultManager) -> void:
	fault_manager = fm
	if _cockpit != null and physics != null:
		_cockpit.setup(physics, fm)
	if _machine_room != null and physics != null:
		_machine_room.setup(physics, fm)


## Message bref à la place de l'état (refus d'une commande : portes…).
var _flash_text: String = ""
var _flash_t: float = 0.0


func flash(text: String, seconds: float = 3.0) -> void:
	_flash_text = text
	_flash_t = seconds


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("hud", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(_delta: float) -> void:
	if physics == null:
		return
	_flash_t = maxf(0.0, _flash_t - _delta)
	_status_label.text = _flash_text if _flash_t > 0.0 else _status_text()
	_update_fault_panel()


func _status_text() -> String:
	var prefix: String = ""
	if run_mode == "challenge":
		prefix = _t("CHALLENGE - ", "DEFI - ")
	elif run_mode == "panne":
		prefix = _t("FAULTS - ", "PANNES - ")
	return prefix + _status_core()


func _status_core() -> String:
	if physics.crashed:
		return _t("COLLISION - new trip (R)", "COLLISION - nouveau voyage (R)")
	if physics.cable_rupture:
		return _t("CABLE SNAPPED - runaway", "CABLE ROMPU - emballement")
	if physics.emergency or physics.emergency_brake:
		return _t("EMERGENCY BRAKE", "FREIN URGENCE")
	if physics.finished:
		return _t("ARRIVED", "ARRIVÉ")
	if not physics.trip_started:
		return _t("READY — press Enter to depart", "PRÊT — Entrée pour départ")
	if absf(physics.v) < 0.1:
		return _t("Stopped at station", "Arrêté en gare")
	# (pas de flèches ni glyphes exotiques : la police par défaut des
	# exports mobiles les rend en carrés — retour d'essai iPad 2026-07-12)
	if physics.direction > 0:
		return _t("Climbing to Glacier", "Montee vers le Glacier")
	return _t("Descending to Val Claret", "Descente vers Val Claret")


var _fault_cle: String = ""
var _fault_rem_prec: int = -1


func _update_fault_panel() -> void:
	if fault_manager == null or not fault_manager.is_active():
		_fault_panel.visible = false
		return
	_fault_panel.visible = true
	# textes, couleur et taille : seulement quand la panne ou le mode change
	# (chaque image, le Label se remettait en forme et le panneau se redessinait)
	var cle: String = fault_manager.get_active_id() + "|" + run_mode + "|" + lang
	if cle != _fault_cle:
		_fault_cle = cle
		_fault_rem_prec = -1
		var sev_color: Color = fault_manager.get_active_severity_color()
		var style: StyleBoxFlat = _fault_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null:
			style.border_color = sev_color
		_fault_severity_label.text = "[%s] %s" % [fault_manager.get_active_severity_label(), fault_manager.get_active_id().to_upper()]
		_fault_severity_label.add_theme_color_override("font_color", sev_color)
		_fault_label.text = fault_manager.get_active_label()
		# Le mode d'emploi n'a de sens qu'en mode Pannes (conduite manuelle) —
		# ailleurs, la panne reste un simple voyant.
		var show_proc: bool = run_mode == "panne"
		_fault_what_label.visible = show_proc
		_fault_do_label.visible = show_proc
		if show_proc:
			_fault_what_label.text = fault_manager.get_active_what()
			_fault_do_label.text = _t("ACTION : ", "ACTION : ") \
				+ fault_manager.get_active_do()
			_fault_panel.size = Vector2(680, 168)
		else:
			_fault_panel.size = Vector2(680, 64)
	var rem: float = fault_manager.get_active_remaining()
	var rem_i: int = -2 if (is_inf(rem) or rem <= 0.0) else int(ceil(rem))
	if rem_i == _fault_rem_prec:
		return
	_fault_rem_prec = rem_i
	if rem_i == -2 and not fault_manager.is_active_catastrophic():
		# durée 0 non catastrophique (mode 2/3 moteurs) : maintenance à quai
		_fault_timer_label.text = _t("Cleared on arrival at the station",
			"Levée à l'arrivée en gare")
	elif rem_i == -2:
		_fault_timer_label.text = _t("Manual intervention required (R for new trip)",
			"Intervention requise (R pour nouveau voyage)")
	else:
		_fault_timer_label.text = _t("Auto-clear in %ds", "Auto-clear dans %ds") % rem_i
