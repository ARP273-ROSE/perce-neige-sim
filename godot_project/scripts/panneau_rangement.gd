extends VBoxContainer
## Boutons de la fermeture et du rangement (docs/FERMETURE_STATION.md §5), les mêmes sur PC et tablette : la remontée
## (posés aussi dans son poste de commande), et la station entière, dans un panneau ouvert par le bouton FERMETURE du
## skieur. Rien n'est posé si l'option est coupée.

const Station = preload("res://scripts/rangement_station.gd")
const Calcul = preload("res://scripts/rangement_calcul.gd")

var ligne_de: Callable = Callable()       # rend la remontée visée, ou null
var station: bool = false                 # partie « station entière »
var _titre: Label
var _etat: Label
var _b_fermer: Button
var _b_rallumer: Button
var _b_une: Button
var _b_vide: Button
var _etat_st: Label
var _b_auto: Button
var _t: float = 0.0


static func _dit(fr: String, en: String) -> String:
	return en if "--langue=en" in OS.get_cmdline_user_args() else fr


## Boutons d'une remontée, dans `dans` ; null si la fonction est retirée.
static func poser(dans: Control, ligne: Callable) -> Control:
	if not Station.autorise:
		return null
	var p: Control = load("res://scripts/panneau_rangement.gd").new()
	p.ligne_de = ligne
	dans.add_child(p)
	return p


## Panneau de la station, par-dessus le jeu.
static func ouvrir(parent: Node, ligne: Callable) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.name = "FermetureStation"
	cl.layer = 96
	var voile: ColorRect = ColorRect.new()
	voile.color = Color(0.0, 0.0, 0.0, 0.55)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(voile)
	var p: Control = load("res://scripts/panneau_rangement.gd").new()
	p.station = true
	p.ligne_de = ligne
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	voile.add_child(p)
	var b: Button = PanneauHeure.bouton(_dit("REVENIR AU JEU", "BACK TO THE GAME"), Vector2(260, 56))
	b.toggle_mode = false
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(cl.queue_free)
	parent.add_child(cl)
	p.add_child(b)
	return cl


func _enter_tree() -> void:
	if _etat != null:
		return
	add_theme_constant_override("separation", 12)
	if station:
		add_child(PanneauHeure.etiquette(_dit("TOUTE LA STATION", "THE WHOLE RESORT"), 16))
		_etat_st = PanneauHeure.etiquette("", 22)
		add_child(_etat_st)
		var rs: HBoxContainer = _rang()
		_b(rs, _dit("FERMER LA STATION", "CLOSE THE RESORT"), 270).pressed.connect(func() -> void:
			if Station.actif != null and not Station.actif.fermer_station():
				_seul_l_hote())
		_b(rs, _dit("TOUT RALLUMER", "TURN EVERYTHING ON"), 270).pressed.connect(func() -> void:
			if Station.actif != null:
				Station.actif.rallumer_tout())
		var ra: HBoxContainer = _rang()
		_b(ra, "−", 56).pressed.connect(func() -> void: _regler_heure(-0.25))
		_b_auto = PanneauHeure.bouton("", Vector2(400, 56))
		_b_auto.set_pressed_no_signal(Station.fermeture_auto)
		_b_auto.toggled.connect(func(oui: bool) -> void: Station.choisir_auto(oui))
		ra.add_child(_b_auto)
		_b(ra, "+", 56).pressed.connect(func() -> void: _regler_heure(0.25))
		_regler_heure(0.0)
	_titre = PanneauHeure.etiquette("", 16)
	add_child(_titre)
	_etat = PanneauHeure.etiquette("", 20)
	add_child(_etat)
	var r: HBoxContainer = _rang()
	var l: int = 270 if station else 130
	_b_rallumer = _b(r, _dit("RALLUMER CETTE REMONTÉE", "TURN THIS LIFT ON") if station else _dit("RALLUMER", "TURN ON"), 300 if station else l)
	_b_rallumer.pressed.connect(_sur.bind("rallumer"))
	_b_une = _b(r, "", l)
	_b_une.pressed.connect(_sur.bind("sortir_une"))
	_b_fermer = _b(r, _dit("FERMER CETTE REMONTÉE", "CLOSE THIS LIFT") if station else _dit("FERMER", "CLOSE"), l)
	_b_fermer.pressed.connect(_sur.bind("fermer"))
	_b_vide = _b(_rang(), "", 420 if station else 270)
	_b_vide.pressed.connect(_sur.bind("tourner_a_vide"))
	relire()


func _rang() -> HBoxContainer:
	var r: HBoxContainer = HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 14 if station else 8)
	add_child(r)
	return r


func _b(r: Control, texte: String, large: int) -> Button:
	var b: Button = PanneauHeure.bouton(texte, Vector2(large, 56))
	b.toggle_mode = false
	r.add_child(b)
	return b


func _ligne() -> LigneRemontee:
	var l: Variant = ligne_de.call() if ligne_de.is_valid() else null
	return l as LigneRemontee if l != null and is_instance_valid(l) else null


func _sur(quoi: String) -> void:
	var lg: LigneRemontee = _ligne()
	if lg == null or Station.actif == null:
		return
	if Station.actif.call(quoi, lg) == false:
		_seul_l_hote()
	relire()


func _seul_l_hote() -> void:
	Station.actif.domaine.message.emit(_dit(Station.SEUL_L_HOTE[0], Station.SEUL_L_HOTE[1]))


func _regler_heure(plus: float) -> void:
	if plus != 0.0:
		Station.choisir_auto(Station.fermeture_auto, Station.heure_auto + plus)
	_b_auto.text = _dit("FERMER CHAQUE SOIR À ", "CLOSE EVERY DAY AT ") + Station.dire_heure(Station.heure_auto).to_upper()


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.25 and is_visible_in_tree():
		_t = 0.0
		relire()


func relire() -> void:
	if Station.actif == null:
		return
	if station:
		var n: int = 0
		var fermees: int = 0
		for r in Station.actif.toutes():
			n += 1
			fermees += int(r.etat() == Calcul.ARRETEE)
		var fait: String = _dit("%d remontées sur %d arrêtées", "%d of %d lifts stopped") % [fermees, n]
		_etat_st.text = (_dit("Fermeture en cours : ", "Closing: ") if Station.actif.fermee and fermees < n else "") + fait
	var lg: LigneRemontee = _ligne()
	_titre.visible = station
	for c in [_etat, _b_rallumer, _b_une, _b_fermer, _b_vide]:
		c.visible = lg != null
	if lg == null:
		_titre.text = _dit("Approchez-vous d'une remontée pour la commander seule", "Get close to a lift to control it alone")
		return
	_titre.text = lg.nom_ligne
	var r: RefCounted = Station.actif.de(lg)
	_etat.text = dire_etat(r)
	var cabine: bool = lg.famille.begins_with("cabine") or lg.tricable() or lg.vaetvient()
	_b_une.text = (_dit("SORTIR UNE CABINE", "SEND ONE CABIN OUT") if cabine else _dit("SORTIR UN SIÈGE", "SEND ONE CHAIR OUT"))
	if not station:
		_b_une.text = _dit("UNE CABINE", "ONE CABIN") if cabine else _dit("UN SIÈGE", "ONE CHAIR")
	# (une seule cabine : seulement là où les autres sont rangées)
	_b_une.visible = r.fine and r.c.sait_ranger()
	_b_une.disabled = r.etat() != Calcul.ARRETEE
	# (fermée : le câble peut tourner seul, sans ressortir les véhicules)
	_b_vide.visible = r.etat() == Calcul.ARRETEE and r.sait_tourner_a_vide()
	_b_vide.text = _dit("ARRÊTER LE CÂBLE", "STOP THE CABLE") if r.vide and lg.etat == "marche" else _dit("CÂBLE À VIDE", "RUN THE CABLE EMPTY")
	_b_rallumer.disabled = r.etat() in [Calcul.OUVERTE, Calcul.REMET]
	_b_fermer.disabled = r.etat() in [Calcul.DERNIERE, Calcul.SE_VIDE, Calcul.RANGE, Calcul.ARRETEE]


## État d'une remontée, en mots simples, avec ce qui reste à faire.
static func dire_etat(r: RefCounted) -> String:
	var c: Calcul = r.c
	var compte: String = "" if r.compte() == "" else "\n" + String(r.compte())
	var sans: String = _dit("\nPas de garage connu : les véhicules restent en ligne", "\nNo known garage: the vehicles stay on the line") if r.sans_garage() else ""
	match c.etat:
		Calcul.DERNIERE, Calcul.SE_VIDE:
			if r.lg.teleski():
				return _dit("En fermeture, dernières perches", "Closing, last tows") + (" (%d)" % r.perches_dehors() if r.perches_dehors() > 0 else "")
			return _dit("En fermeture, elle se vide", "Closing, emptying") + (compte if c.ranges() > 0 else "") + sans
		Calcul.RANGE:
			return _dit("En fermeture, elle se range", "Closing, putting vehicles away") + compte if sans == "" else _dit("En fermeture", "Closing") + sans
		Calcul.ARRETEE:
			if r.vide and r.lg.etat == "marche":
				return _dit("Fermée, le câble tourne à vide", "Closed, the cable runs empty") + sans
			return _dit("Fermée, à l'arrêt", "Closed, stopped") + sans
		Calcul.SORT_UN:
			return _dit("Fermée au public, elle tourne pour vous", "Closed to the public, running for you")
		Calcul.REMET:
			return _dit("Ouverte, les véhicules ressortent", "Open, vehicles coming back out") + (
				" (%d / %d)" % [c.en_ligne(), c.nombre()] if r.fine else "")
	return _dit("Ouverte", "Open")
