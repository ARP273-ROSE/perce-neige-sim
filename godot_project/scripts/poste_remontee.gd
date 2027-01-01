class_name PosteRemontee
extends PanelContainer
## Poste de commande d'une remontée (retour d'utilisateur, 23/10/2026 : « un poste
## de conduite spécifique à chaque remontée qui change quand on en change,
## avec des arrêts et redémarrages possibles, réglage petite, moyenne, grande
## vitesse, grande par défaut ») — d'après les pupitres réels : vitesse du
## câble, puissance, freins de service et de poulie, marche, arrêt, arrêt
## d'urgence, réarmement, référence de vitesse.

## Un seul dessin pour toutes les remontées et toutes les stations (le même que le pupitre des trains, cimes/poste_train.gd) :
## cadrans, état, profil, vitesses, marche, arrêt, urgence, puis le reste. Bouton allumé : sa couleur vive, cadre blanc ; au
## repos : sa couleur, texte blanc ; indisponible : gris, et il dit pourquoi quand on le presse. Aucun texte n'est coupé : un
## bouton n'est jamais plus étroit que son texte, le panneau s'élargit.

const LARGEUR: float = 460.0
const DUREE_INFO: float = 7.0            # s d'affichage d'un refus

var ligne: LigneRemontee = null
var _titre: Label
var _sous_titre: Label
signal voisine_demandee
var choisie: LigneRemontee = null       # remontée voisine choisie au pupitre, tant qu'on reste près d'elle
var _voisine: LigneRemontee = null
var _b_autre: Button
var _cad_v: Cadran
var _cad_kw: Cadran
var _etat: Label
var _freins: Label
var _crans: Array = []
var _b_marche: Button
var _b_arret: Button
var _b_urgence: Button
var _b_rearmer: Button
var _b_auto: Button
var _b_secours: Button
var _b_remise: Button
var _b_reparer: Button
var _b_portes: Button
var _b_acquitter: Button
var _b_fermeture: Button
var _rangement: Control
var _panne: Label
var _journal: Label
var _info: Label
var _t_info: float = 0.0
var _trajet: Label
var _fiche: Label
var _b_separe: Button
var _profil: ProfilLigne
var _voyants: Dictionary = {}
var _b_veh: Dictionary = {}
var _l_funi: HBoxContainer
var _consigne: Label
var _b_evac: Button
var _liste_pannes: OptionButton
var _pannes_de: String = ""
var _kw_max: Dictionary = {}             # ligne → plus forte puissance vue (kW)
var _fiche_de: LigneRemontee = null
var _d_prec: float = NAN
var _descend: bool = false
var _long_cache: Dictionary = {}     # [ligne, montée] → abscisses et longueurs cumulées le long du câble


## Fond des postes de commande (celui-ci, et le pupitre des trains d'une station : cimes/poste_train.gd).
static func fond_poste() -> StyleBoxFlat:
	var fond: StyleBoxFlat = StyleBoxFlat.new()
	fond.bg_color = Color(0.05, 0.07, 0.10, 0.95)
	fond.border_color = Color(0.55, 0.75, 1.0, 0.8)
	fond.set_border_width_all(2)
	fond.set_corner_radius_all(14)
	fond.set_content_margin_all(14)
	return fond


func _ready() -> void:
	add_theme_stylebox_override("panel", fond_poste())
	get_viewport().size_changed.connect(func() -> void: ajuster_textes(self))
	custom_minimum_size = Vector2(LARGEUR, 0)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	# en-tête : la remontée, et son service (automatique ou manuel)
	var l_t: HBoxContainer = _rang(col)
	var noms: VBoxContainer = VBoxContainer.new()
	noms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noms.add_theme_constant_override("separation", 0)
	l_t.add_child(noms)
	_titre = _texte(noms, 22, Color(1, 1, 1), true)
	_sous_titre = _texte(noms, 14, Color(0.78, 0.85, 0.94), true)
	_b_auto = _bouton(l_t, "AUTO", Color(0.13, 0.50, 0.27), 46.0)
	_b_auto.size_flags_horizontal = Control.SIZE_SHRINK_END
	_b_auto.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_b_auto.custom_minimum_size.x = 112.0
	_b_auto.toggle_mode = true
	_b_auto.pressed.connect(func() -> void:
		_cmd("mode", "auto" if _b_auto.button_pressed else "manuel"))
	# plusieurs gares côte à côte : le pupitre passe à la remontée voisine (sans quoi seule la plus proche se commandait)
	_b_autre = _bouton(col, "", Color(0.22, 0.34, 0.56), 34.0)
	_b_autre.add_theme_font_size_override("font_size", 14)
	_b_autre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_b_autre.visible = false
	_b_autre.pressed.connect(func() -> void:
		if _voisine != null and is_instance_valid(_voisine):
			choisie = _voisine
			voisine_demandee.emit())
	# cadrans
	var l_v: HBoxContainer = _rang(col)
	_cad_v = Cadran.new()
	_cad_v.nom = _dit("VITESSE", "SPEED")
	_cad_v.unite = "m/s"
	l_v.add_child(_cad_v)
	_cad_kw = Cadran.new()
	_cad_kw.nom = _dit("PUISSANCE", "POWER")
	_cad_kw.unite = "kW"
	_cad_kw.decimales = 0
	l_v.add_child(_cad_kw)
	_etat = _texte(col, 19, Color(1, 1, 1), true)
	_etat.add_theme_font_override("font", PolicesJeu.grasse())
	_trajet = _texte(col, 15, Color(1.0, 0.92, 0.55), true)
	_freins = _texte(col, 14, Color(0.78, 0.85, 0.94), true)
	# vue de profil : relief, câble, pylônes, véhicules, nous (toutes les remontées)
	_profil = ProfilLigne.new()
	col.add_child(_profil)
	_profil.custom_minimum_size.y = 112.0
	var fl: HFlowContainer = HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 5)
	fl.add_theme_constant_override("v_separation", 4)
	col.add_child(fl)
	for v in [["cable", "Câble", "Cable"], ["pince", "Pinces", "Grips"], ["vent", "Vent", "Wind"], ["secu_ligne", "Sécurité ligne", "Line safety"],
			["moteur", "Moteur", "Drive"], ["frein", "Frein", "Brake"], ["portes", "Portes", "Doors"]]:
		var p: Label = _texte(fl, 13, Color(0.80, 0.86, 0.94))
		p.text = _dit(v[1], v[2])
		_voyants[v[0]] = p
	# référence de vitesse
	var l_c: HBoxContainer = _rang(col)
	for k in range(LigneRemontee.CRANS.size()):
		var b: Button = _bouton(l_c, _nom_cran(k), Color(0.16, 0.40, 0.68), 44.0)
		b.toggle_mode = true
		var kk: int = k
		b.pressed.connect(func() -> void:
			_cmd("cran", kk))
		_crans.append(b)
	# marche, arrêt, réarmement
	var l_m: HBoxContainer = _rang(col)
	_b_marche = _bouton(l_m, _dit("DÉMARRER", "START"), Color(0.13, 0.50, 0.27))
	_b_marche.pressed.connect(func() -> void:
		_cmd("demarrer"))
	_b_arret = _bouton(l_m, _dit("ARRÊT", "STOP"), Color(0.66, 0.40, 0.04))
	_b_arret.pressed.connect(func() -> void:
		_cmd("arreter"))
	_b_rearmer = _bouton(l_m, _dit("RÉARMER", "RESET"), Color(0.30, 0.36, 0.46))
	_b_rearmer.pressed.connect(func() -> void:
		_cmd("rearmer"))
	_b_urgence = _bouton(col, _dit("ARRÊT D'URGENCE", "EMERGENCY STOP"), Color(0.78, 0.08, 0.08), 54.0)
	_b_urgence.add_theme_font_size_override("font_size", 20)
	_b_urgence.pressed.connect(func() -> void:
		_cmd("urgence"))
	# refus et consignes, à la place où l'on regarde
	_info = _texte(col, 16, Color(1.0, 0.86, 0.45), true)
	_info.visible = false
	# un seul bouton pour tout solder et repartir (« c'est la galère pour réarmer les pannes », 16/11/2026)
	_b_reparer = _bouton(col, _dit("TOUT RÉPARER ET REPARTIR", "REPAIR ALL AND RESTART"), Color(0.13, 0.50, 0.27))
	_b_reparer.pressed.connect(func() -> void:
		_cmd("depanner"))
	_b_remise = _bouton(col, _dit("REMISE EN SERVICE", "NEW SERVICE"), Color(0.13, 0.42, 0.36))
	_b_remise.pressed.connect(func() -> void:
		_cmd("remise_service"))
	_b_evac = _bouton(col, _dit("ÉVACUER", "EVACUATE"), Color(0.72, 0.22, 0.06))
	_b_evac.pressed.connect(func() -> void:
		_cmd("evacuer"))
	_panne = _texte(col, 15, Color(1.0, 0.82, 0.60), true)
	# le reste, trois par rangée
	var g: GridContainer = GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	col.add_child(g)
	_bouton(g, _dit("PANNE", "FAULT"), Color(0.50, 0.27, 0.07), 44.0).pressed.connect(func() -> void:
		_cmd("panne_hasard"))
	_b_secours = _bouton(g, _dit("SECOURS", "BACK-UP"), Color(0.45, 0.35, 0.10), 44.0)
	_b_secours.pressed.connect(func() -> void:
		_cmd("secours"))
	_b_acquitter = _bouton(g, _dit("ACQUITTER", "CLEAR"), Color(0.30, 0.36, 0.46), 44.0)
	_b_acquitter.pressed.connect(func() -> void:
		var p: Dictionary = _acquittable()
		if p.is_empty():
			_dire(_dit("Rien à acquitter", "Nothing to clear"))
		else:
			_cmd("acquitter", String(p["id"])))
	# portes à la main (téléphériques, Funival : à quai, en manuel)
	_b_portes = _bouton(g, _dit("OUVRIR PORTES", "OPEN DOORS"), Color(0.22, 0.34, 0.56), 44.0)
	_b_portes.pressed.connect(func() -> void:
		if ligne != null and is_instance_valid(ligne) and ligne.has_method("ouverture_portes"):
			_cmd("portes", "fermer" if float(ligne.call("ouverture_portes")) > 0.5 else "ouvrir"))
	# comme au pupitre du Perce-Neige (demande du 03/12/2026) : phares, éclairages, klaxon, sens, consigne fine
	for c in [["eclairage", "ÉCL. CABINE", "CABIN LIGHTS"], ["phares", "PHARES", "HEADLIGHTS"], ["ecl_tunnel", "ÉCL. TUNNEL", "TUNNEL LIGHTS"],
			["klaxon", "KLAXON", "HORN"]]:
		var bv: Button = _bouton(g, _dit(c[1], c[2]), Color(0.46, 0.40, 0.12), 44.0)
		bv.toggle_mode = String(c[0]) != "klaxon"
		var nom_c: String = String(c[0])
		bv.pressed.connect(func() -> void:
			_cmd(nom_c))
		_b_veh[nom_c] = bv
	# Bollin–Fresse : mixé (par défaut) ou séparé, lignes arrêtées
	_b_separe = _bouton(g, _dit("MODE SÉPARÉ", "SPLIT MODE"), Color(0.35, 0.30, 0.50), 44.0)
	_b_separe.pressed.connect(func() -> void:
		if ligne != null and is_instance_valid(ligne) and ligne.jumelee != null:
			var r: String = ligne.regler_separe(not ligne.separe)
			_dire(r if r != "" else (_dit("Lignes séparées", "Lines split") if ligne.separe else _dit("Lignes mixées", "Lines joined"))))
	_b_fermeture = _bouton(g, _dit("FERMETURE", "CLOSING"), Color(0.30, 0.36, 0.46), 44.0)
	_b_fermeture.toggle_mode = true
	_b_fermeture.toggled.connect(func(on: bool) -> void:
		if _rangement != null:
			_rangement.visible = on)
	# fiche de la vraie remontée (demande du 02/12/2026)
	var b_f: Button = _bouton(g, _dit("FICHE", "DATA SHEET"), Color(0.22, 0.34, 0.56), 44.0)
	b_f.toggle_mode = true
	b_f.toggled.connect(func(on: bool) -> void:
		_fiche.visible = on
		_fiche_de = null)
	_l_funi = _rang(col)
	for pas in [["− 5 %", -0.05], ["+ 5 %", 0.05]]:
		var bc: Button = _bouton(_l_funi, String(pas[0]), Color(0.16, 0.40, 0.68), 44.0)
		var dv: float = float(pas[1])
		bc.pressed.connect(func() -> void:
			_cmd("consigne", ligne.exploitation().consigne + dv))
		if dv < 0.0:
			_consigne = _texte(_l_funi, 18, Color(1, 1, 1))
	_bouton(_l_funi, _dit("INVERSER", "REVERSE"), Color(0.40, 0.30, 0.50), 44.0).pressed.connect(func() -> void:
		_cmd("inverser"))
	_liste_pannes = OptionButton.new()
	_liste_pannes.focus_mode = Control.FOCUS_NONE
	_liste_pannes.custom_minimum_size = Vector2(0, 42)
	_liste_pannes.fit_to_longest_item = false
	_liste_pannes.add_theme_font_size_override("font_size", 16)
	_habiller(_liste_pannes, Color(0.30, 0.36, 0.46))
	_liste_pannes.item_selected.connect(func(i: int) -> void:
		if i > 0:
			_cmd("panne", String(_liste_pannes.get_item_metadata(i)))
			_liste_pannes.select(0))
	col.add_child(_liste_pannes)
	# fermeture et rangement (option) : FERMER, RALLUMER, UNE CABINE, et l'état en clair
	_rangement = (load("res://scripts/panneau_rangement.gd") as GDScript).poser(col, func() -> LigneRemontee: return ligne)
	if _rangement != null:
		_rangement.visible = false
	else:
		_b_fermeture.visible = false
	_fiche = _texte(col, 15, Color(0.92, 0.95, 1.0), true)
	_fiche.visible = false
	_journal = _texte(col, 14, Color(0.78, 0.85, 0.94), true)


static func _dit(fr: String, en: String) -> String:
	return en if ExploitationRemontee.lang_pc == "en" or "--langue=en" in OS.get_cmdline_user_args() else fr


static func _nom_cran(k: int) -> String:
	return _dit(LigneRemontee.NOMS_CRANS[k], ["LOW", "MEDIUM", "FULL"][k] if k < 3 else LigneRemontee.NOMS_CRANS[k])


## Commande de la remontée ; un refus s'affiche sur le pupitre.
func _cmd(nom: String, arg: Variant = null) -> void:
	if ligne == null or not is_instance_valid(ligne):
		return
	var r: String = ligne.exploitation().commande(nom, arg)
	if r != "" and r != "?":
		_dire(r)
	else:
		_info.visible = false


func _dire(r: String) -> void:
	_info.text = r
	_info.visible = true
	_t_info = DUREE_INFO


func _acquittable() -> Dictionary:
	if ligne != null and is_instance_valid(ligne):
		for p in ligne.exploitation().pannes:
			if p["resolue"] or PannesRemontees.P.get(p["id"], {}).get("grav", "") == "avis":
				return p
	return {}


static func _fini(x: float) -> float:
	return clampf(x, -1e7, 1e7) if is_finite(x) else 0.0


static func _rang(parent: Control) -> HBoxContainer:
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r


static func _texte(parent: Control, taille: int, couleur: Color, retour: bool = false) -> Label:
	var l: Label = Label.new()
	l.set_meta("taille", taille)
	l.add_theme_font_size_override("font_size", PolicesJeu.lisible(taille))
	l.add_theme_color_override("font_color", couleur)
	if retour:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


## L'échelle de l'interface change (fenêtre, autre écran) : les petits textes restent lisibles.
static func ajuster_textes(racine: Control) -> void:
	for n in racine.find_children("*", "Control", true, false):
		if n.has_meta("taille"):
			var t: int = PolicesJeu.lisible(int(n.get_meta("taille")))
			if (n as Control).get_theme_font_size("font_size") != t:
				(n as Control).add_theme_font_size_override("font_size", t)
		elif n is Cadran or n is ProfilLigne:
			(n as Control).queue_redraw()


static func _bouton(parent: Control, texte: String, couleur: Color, haut: float = 50.0) -> Button:
	var b: Button = Button.new()
	b.text = texte
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, haut)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_font_override("font", PolicesJeu.grasse())
	_habiller(b, couleur)
	parent.add_child(b)
	return b


static func _habiller(b: Button, couleur: Color) -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = couleur
	sb.border_color = couleur.lightened(0.30)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	var survol: StyleBoxFlat = sb.duplicate()
	survol.bg_color = couleur.lightened(0.10)
	survol.border_color = Color(1, 1, 1, 0.7)
	var actif: StyleBoxFlat = sb.duplicate()
	actif.bg_color = couleur.lightened(0.62)
	actif.border_color = Color(1, 1, 1)
	actif.set_border_width_all(3)
	var eteint: StyleBoxFlat = sb.duplicate()
	eteint.bg_color = Color(0.11, 0.13, 0.16)
	eteint.border_color = Color(0.28, 0.32, 0.38)
	b.set_meta("styles", [sb, survol, eteint])
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", actif)
	b.add_theme_stylebox_override("hover_pressed", actif)
	b.add_theme_stylebox_override("disabled", eteint)
	for nom in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(nom, Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(0.03, 0.06, 0.10))
	b.add_theme_color_override("font_hover_pressed_color", Color(0.03, 0.06, 0.10))
	b.add_theme_color_override("font_disabled_color", GRIS)


const GRIS: Color = Color(0.62, 0.68, 0.76)


## Bouton utile ou non en ce moment : gris, il reste pressable, et la remontée répond pourquoi.
static func _dispo(b: Button, oui: bool) -> void:
	if b.get_meta("dispo", true) == oui:
		return
	b.set_meta("dispo", oui)
	var st: Array = b.get_meta("styles")
	b.add_theme_stylebox_override("normal", st[0] if oui else st[2])
	b.add_theme_stylebox_override("hover", st[1] if oui else st[2])
	for nom in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(nom, Color(1, 1, 1) if oui else GRIS)


## Bouton d'action montré allumé (marche, arrêt, urgence) : l'état de la remontée se lit sur les boutons.
static func _allumer(b: Button, oui: bool) -> void:
	if b.get_meta("allume", false) == oui:
		return
	b.set_meta("allume", oui)
	var st: Array = b.get_meta("styles")
	var fond: StyleBox = b.get_theme_stylebox("pressed") if oui else st[0]
	b.add_theme_stylebox_override("normal", fond)
	b.add_theme_stylebox_override("hover", fond if oui else st[1])
	for nom in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(nom, Color(0.03, 0.06, 0.10) if oui else Color(1, 1, 1))


## Remontées à portée de pupitre, dans l'ordre des distances : le bouton propose la suivante.
func proposer(proches: Array) -> void:
	_voisine = null
	if proches.size() > 1 and ligne != null:
		var k: int = proches.find(ligne)
		_voisine = proches[(k + 1) % proches.size()]
	_b_autre.visible = _voisine != null
	if _voisine != null:
		_ecrire_b(_b_autre, _dit("PUPITRE DE : %s", "PANEL OF: %s") % _voisine.nom_ligne)


static func _ecrire_b(b: Button, t: String) -> void:
	if b.text != t:
		b.text = t


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("poste_remontee", t0_prof)
	else:
		_process_corps(delta)


## Écrit seulement ce qui change : la mise en page d'un texte coûte.
static func _ecrire(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t
	l.visible = t != ""


func _process_corps(delta: float) -> void:
	if not visible or ligne == null or not is_instance_valid(ligne):
		return
	if _t_info > 0.0:
		_t_info -= delta
		if _t_info <= 0.0:
			_info.visible = false
	var ex: ExploitationRemontee = ligne.exploitation()
	_ecrire(_titre, ligne.nom_ligne)
	_ecrire(_sous_titre, _dit("%s · %.1f m/s nominal · %d véhicules", "%s · %.1f m/s rated · %d vehicles") % [ligne.description(), ligne.vitesse, ligne.nombre_vehicules()])
	# (une valeur non finie convertie en entier fait planter la version web : tout est borné avant affichage)
	var v: float = _fini(maxf(ligne.vitesse_reelle, 0.0))
	var kw: float = _fini(ligne.puissance_kw())
	var cle: String = String(ligne.name)
	_kw_max[cle] = maxf(float(_kw_max.get(cle, 100.0)), absf(kw) * 1.25)
	_cad_v.regler(v, maxf(ligne.vitesse, 0.1) * 1.2, ligne.vitesse_cran(ligne.cran) * ex.consigne)
	_cad_kw.regler(absf(kw), _rond(float(_kw_max[cle])), -1.0, kw < -1.0)
	var etats: Dictionary = {"marche": [_dit("EN MARCHE", "RUNNING"), Color(0.55, 1.0, 0.65)],
		"arret_normal": [_dit("ARRÊT EN COURS", "STOPPING"), Color(1.0, 0.78, 0.30)],
		"arret": [_dit("ARRÊTÉE", "STOPPED"), Color(0.90, 0.92, 0.95)],
		"urgence": [_dit("ARRÊT D'URGENCE", "EMERGENCY STOP"), Color(1.0, 0.45, 0.42)]}
	var e: Array = etats.get(ligne.etat, ["?", Color.WHITE])
	var refus: String = ex.refus_depart()
	_ecrire(_etat, String(e[0]) + (_dit(" · vent %.0f km/h (raf. %.0f)", " · wind %.0f km/h (gusts %.0f)") % ligne.vent_affiche())
		+ (_dit(" · départ impossible : ", " · cannot start: ") + refus if refus != "" and ligne.etat != "marche" else ""))
	_etat.add_theme_color_override("font_color", e[1])
	var fs: bool = ligne.etat != "marche" and v <= 0.0
	_ecrire(_trajet, _texte_trajet())
	_ecrire(_freins, _dit("Frein de service %s · frein de poulie %s", "Service brake %s · bullwheel brake %s") % [
		_dit("SERRÉ", "ON") if fs or ligne.etat == "arret_normal" else _dit("desserré", "off"),
		_dit("SERRÉ", "ON") if ligne.etat == "urgence" else _dit("desserré", "off")])
	var vo: Dictionary = ex.voyants()
	for k_o in _voyants:
		_voyant(_voyants[k_o], bool(vo.get(k_o, false)))
	(_voyants["portes"] as Label).visible = ex.groupe in ["tcd", "3s", "tph", "funival"]
	_b_separe.visible = ligne.jumelee != null
	_b_separe.text = _dit("MODE MIXÉ", "JOINED MODE") if ligne.separe else _dit("MODE SÉPARÉ", "SPLIT MODE")
	if _fiche.visible and _fiche_de != ligne:
		_fiche_de = ligne
		_fiche.text = FichesRemontees.texte(ligne)
	for k in range(_crans.size()):
		(_crans[k] as Button).set_pressed_no_signal(k == ligne.cran)
		(_crans[k] as Button).visible = ligne.marches.is_empty() or k > 0
		_ecrire_b(_crans[k], _nom_cran(k) if ligne.marches.is_empty() else "%s\n%s m/s" % [
			_dit(ligne.nom_cran(k), "LOW SPEED" if k < 2 else "HIGH SPEED"), _dit(("%.1f" % ligne.vitesse_cran(k)).replace(".", ","), "%.1f" % ligne.vitesse_cran(k))])
	_allumer(_b_marche, ligne.etat == "marche")
	_allumer(_b_arret, ligne.etat in ["arret", "arret_normal"])
	_allumer(_b_urgence, ligne.etat == "urgence")
	_dispo(_b_rearmer, ligne.etat == "urgence" and v <= 0.0)
	_b_auto.set_pressed_no_signal(ex.mode == "auto")
	_b_auto.text = "AUTO" if ex.mode == "auto" else _dit("MANUEL", "MANUAL")
	_allumer(_b_secours, ex.secours)
	if not ex.secours:
		_dispo(_b_secours, _a_coupure(ex))
	_dispo(_b_acquitter, not _acquittable().is_empty())
	_b_remise.visible = ex.hors_service()
	_b_reparer.visible = not ex.pannes.is_empty() or (ex.mode == "manuel" and ligne.etat != "marche")
	_b_reparer.text = _dit("TOUT RÉPARER ET REPARTIR", "REPAIR ALL AND RESTART") if not ex.pannes.is_empty() \
		else _dit("REPARTIR EN AUTO", "RESTART IN AUTO")
	_profil.ligne = ligne
	var cv: Array = ex.commandes_vehicule()
	for k_v in _b_veh:
		(_b_veh[k_v] as Button).visible = k_v in cv
	(_b_veh["eclairage"] as Button).set_pressed_no_signal(ex.eclairage_effectif(EclairagesNuit.niveau_courant) > 0.02)
	(_b_veh["phares"] as Button).set_pressed_no_signal(ligne.has_method("phares_allumes") and bool(ligne.call("phares_allumes")))
	(_b_veh["ecl_tunnel"] as Button).set_pressed_no_signal(Funival.tunnel_allume)
	_l_funi.visible = ex.groupe == "funival" or ligne.has_method("inverser_sens")      # (téléphériques : 01/01/2027)
	_consigne.text = " %d %% " % roundi(ex.consigne * 100.0)
	_b_evac.visible = ex.evacuable()
	if _pannes_de != ex.groupe:
		_pannes_de = ex.groupe
		_liste_pannes.clear()
		_liste_pannes.add_item(_dit("Choisir une panne…", "Choose a fault…"))
		for idp in PannesRemontees.du_groupe(ex.groupe).filter(func(x: String) -> bool: return not PhysiquePannes.mesure_seule(x)):
			_liste_pannes.add_item(ex._tr(PannesRemontees.P[idp]["nom"]))
			_liste_pannes.set_item_metadata(_liste_pannes.item_count - 1, String(idp))
	_b_portes.visible = ligne.has_method("ouverture_portes")
	if _b_portes.visible:
		_b_portes.text = _dit("FERMER PORTES", "CLOSE DOORS") if float(ligne.call("ouverture_portes")) > 0.5 else _dit("OUVRIR PORTES", "OPEN DOORS")
		_dispo(_b_portes, ligne.get("_phase") == "quai")
	var t_p: String = ""
	for p in ex.pannes:
		var dp: Dictionary = PannesRemontees.P.get(p["id"], {})
		if dp.is_empty():
			continue
		t_p += "⚠ %s — %s\n%s\n" % [ex._tr(dp["nom"]), ex._tr(PannesRemontees.LIBELLES_GRAVITE[dp["grav"]]), ex.quoi(p) + "\n" + ex._tr(dp["faire"])]
		var rs: float = ex._reste(p)
		if ex.mode == "auto" and rs > 0.0:
			t_p += _dit("   (auto : réglé dans %d s)\n", "   (auto: fixed in %d s)\n") % ceili(rs)
	if ex.secours:
		t_p += _dit("Moteur de secours : %d %%\n", "Back-up engine: %d %%\n") % roundi(ex.cap_secours() * 100.0)
	_ecrire(_panne, t_p.strip_edges())
	_ecrire(_journal, String(ex._evts[-1][3]) if not ex._evts.is_empty() else "")
	# (un texte qui raccourcit laissait le cadre à son ancienne hauteur, vide en bas)
	if size.y > get_combined_minimum_size().y + 1.0:
		reset_size()
		GlisserPanneau.borner(self)


static func _rond(x: float) -> float:
	var p: float = pow(10.0, floorf(log(maxf(x, 1.0)) / log(10.0)))
	return ceilf(x / p * 2.0) * 0.5 * p


static func _voyant(l: Label, allume: bool) -> void:
	if l.get_meta("allume", -1) == int(allume):
		return
	l.set_meta("allume", int(allume))
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.72, 0.20) if allume else Color(0.13, 0.17, 0.23)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 7.0
	sb.content_margin_right = 7.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	l.add_theme_stylebox_override("normal", sb)
	l.add_theme_color_override("font_color", Color(0.08, 0.05, 0.0) if allume else Color(0.80, 0.86, 0.94))


## Cadran : arc gradué, aiguille, valeur en clair ; repère de la consigne. Redessiné quand la valeur affichée change.
class Cadran extends Control:
	var nom: String = ""
	var unite: String = ""
	var decimales: int = 1
	var _v: float = 0.0
	var _max: float = 1.0
	var _but: float = -1.0

	func _ready() -> void:
		custom_minimum_size = Vector2(150, 122)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	var _rend: bool = false                   # (puissance négative : la ligne entraîne le moteur, qui la retient)

	func regler(v: float, maxi_: float, but: float, rend: bool = false) -> void:
		if rend != _rend:
			_rend = rend
			queue_redraw()
		if absf(v - _v) < maxi_ * 0.002 and maxi_ == _max and absf(but - _but) < 0.005:
			return
		_v = v
		_max = maxi_
		_but = but
		queue_redraw()

	func _angle(x: float) -> float:
		return deg_to_rad(150.0 + 240.0 * clampf(x / maxf(_max, 0.001), 0.0, 1.0))

	func _draw() -> void:
		var r: float = minf(size.x * 0.5 - 6.0, 66.0)
		var c: Vector2 = Vector2(size.x * 0.5, r + 6.0)
		draw_circle(c, r, Color(0.05, 0.07, 0.10), true, -1.0, true)
		draw_arc(c, r - 3.0, _angle(0.0), _angle(_max), 48, Color(0.30, 0.38, 0.50), 6.0, true)
		if _v > 0.0:
			draw_arc(c, r - 3.0, _angle(0.0), _angle(_v), 48, Color(0.35, 0.65, 1.0) if _rend else Color(0.35, 0.85, 0.50), 6.0, true)
		for k in range(11):
			var d: Vector2 = Vector2.from_angle(_angle(_max * float(k) / 10.0))
			draw_line(c + d * (r - 8.0), c + d * (r - (16.0 if k % 5 == 0 else 12.0)), Color(0.75, 0.83, 0.93), 2.0, true)
		if _but >= 0.0:
			var b: Vector2 = Vector2.from_angle(_angle(_but))
			draw_line(c + b * (r - 9.0), c + b * (r + 2.0), Color(1.0, 0.80, 0.30), 4.0, true)
		var a: Vector2 = Vector2.from_angle(_angle(_v))
		draw_line(c, c + a * (r - 14.0), Color(1.0, 0.92, 0.45), 3.0, true)
		draw_circle(c, 5.0, Color(1.0, 0.92, 0.45), true, -1.0, true)
		var f: Font = PolicesJeu.grasse()
		var t: String = String.num(_v, decimales) if decimales > 0 else "%d" % roundi(_v)
		if decimales > 0 and not t.contains("."):
			t += ".0"
		draw_string(f, Vector2(c.x - r, c.y + r * 0.50), t, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 24, Color(1, 1, 1))
		draw_string(f, Vector2(c.x - r, c.y + r * 0.76), unite, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, PolicesJeu.lisible(13), Color(0.80, 0.86, 0.94))
		draw_string(f, Vector2(0.0, c.y - r * 0.26), nom, HORIZONTAL_ALIGNMENT_CENTER, size.x, mini(PolicesJeu.lisible(11), 16), Color(0.80, 0.86, 0.94))


func _a_coupure(ex: ExploitationRemontee) -> bool:
	for p in ex.pannes:
		if PannesRemontees.P.get(p["id"], {}).get("secours", false) and not p["resolue"]:
			return true
	return false


## Trajet pour la télémesure du PC (son pupitre remplace ce poste) : "" sans ligne.
func texte_trajet() -> String:
	return _texte_trajet() if ligne != null and is_instance_valid(ligne) else ""


## Distance parcourue et restante sur la remontée, le long du câble, d'après notre position (demande d'utilisateur du
## 19/11/2026) : à bord, celle du véhicule ; à pied ou à ski, le skieur projeté sur l'axe de la ligne.
func _texte_trajet() -> String:
	var dom: Node = ligne.get_parent()
	var sk: Node3D = dom.get("skieur") if dom != null else null
	var L: float = ligne.longueur_h()
	if L < 1.0:
		return ""
	var d: float = NAN
	var montee: bool = true
	var ab: Array = dom.get("a_bord") if dom != null else []
	if not ab.is_empty() and ab[0] == ligne and int(ab[1]) < ligne.nombre_vehicules():
		if ligne.vaetvient():
			# (va-et-vient : abscisse du véhicule = d ; le sens, d'après son déplacement)
			d = float(ligne._vehicules[int(ab[1])][1])
			if not is_nan(_d_prec) and absf(d - _d_prec) > 0.01:
				_descend = d < _d_prec
			_d_prec = d
			montee = not _descend
		else:
			var p: Vector3 = ligne.point(float(ligne._vehicules[int(ab[1])][1]))[0]
			d = -p.z
			montee = LigneRemontee.FunitelMarche.monte(ligne, int(ab[1])) if ligne.navette() else ligne._cote(p) == signf(ligne._x_brin(true))
	elif sk != null:
		var q: Vector3 = ligne.to_local(sk.global_position)
		if absf(q.x) > 60.0 or -q.z < -60.0 or -q.z > L + 60.0:
			return "Trajet : %s le long du câble" % _m(_longueur(true, L))
		d = -q.z
	if is_nan(d) or not is_finite(d):
		return ""
	d = clampf(d, 0.0, L)
	var brin: bool = true if ligne.vaetvient() else montee
	var fait: float = _longueur(brin, d)
	var tout: float = _longueur(brin, L)
	if ligne.d_crete > 0.0:
		# (crête : le trajet finit au quai du sommet, des deux côtés)
		if ab.is_empty() or ab[0] != ligne:
			montee = d < ligne.d_crete
		var som: float = _longueur(brin, ligne.d_crete + (-1.0 if montee else 1.0) * float(LigneRemontee.TelesiegeCrete.RECUL_QUAI))
		if not montee:
			fait -= som
		tout = som if montee else tout - som
	if not montee:
		fait = tout - fait
	var txt: String = "Parcouru %s · reste %s (sur %s)" % [_m(fait), _m(maxf(tout - fait, 0.0)), _m(tout)]
	if not ab.is_empty() and ab[0] == ligne:
		txt += _arrivee(maxf(tout - fait, 0.0), d, montee)
	return txt


## Durée estimée jusqu'à l'arrivée, à bord seulement : reste à la vitesse du moment, ou pour le Funival selon sa courbe
## de vitesse (ralentis compris). Vide à l'arrêt. (Durée, plus une heure : retour d'essai du 03/12/2026.)
func _arrivee(reste: float, d: float, montee: bool) -> String:
	var v: float = ligne.vitesse_reelle
	if v < 0.5 or reste < 1.0:
		return ""
	var t: float = reste / v
	if ligne is Funival:
		var fu: Funival = ligne
		var but: float = fu.longueur_h() if montee else 0.0
		# (deux rames — Capucin : la seconde va à l'inverse de _sens, son temps restant ne s'affichait jamais)
		if fu._vehicules.size() < 2 and absf(float(fu._sens)) > 0.0 and not ((fu._sens > 0.0) == montee):
			return ""
		t = 0.0
		var sr: float = fu.s_de_d(d)
		var s_but: float = fu.s_de_d(but)
		var n: int = maxi(1, int(reste / 10.0))
		for k in range(n):
			t += (reste / float(n)) / maxf(fu._v_permise(lerpf(sr, s_but, (float(k) + 0.5) / float(n)), but), 0.5)
	var ts: int = roundi(t)
	return " · arrivée dans %d min %02d s" % [ts / 60, ts % 60] if ts >= 60 else " · arrivée dans %d s" % ts


func _m(x: float) -> String:
	return ("%d m" % roundi(x)) if x < 1000.0 else ("%.2f km" % (x / 1000.0)).replace(".", ",")


## Longueur de câble de la gare aval jusqu'à l'abscisse horizontale d (brin montant ou descendant), par pas de 5 m.
func _longueur(montee: bool, d: float) -> float:
	if ligne is Funival:
		# (le long des rails : son y_cable est une chaînette entre gares, 2 876 m affichés pour 2 281 m de voie — retour
		# d'essai PC/PWA du 02/12/2026)
		return absf((ligne as Funival).s_de_d(d) - (ligne as Funival).s_de_d(0.0))
	var cle: String = "%d|%s" % [ligne.get_instance_id(), montee]
	if not _long_cache.has(cle):
		var L: float = ligne.longueur_h()
		var cum: PackedFloat32Array = PackedFloat32Array([0.0])
		var y0: float = ligne.y_cable(0.0, montee)
		var x: float = 0.0
		while x < L:
			var x1: float = minf(x + 5.0, L)
			var y1: float = ligne.y_cable(x1, montee)
			cum.append(cum[cum.size() - 1] + Vector2(x1 - x, y1 - y0).length())
			x = x1
			y0 = y1
		_long_cache[cle] = cum
	var c: PackedFloat32Array = _long_cache[cle]
	var f: float = clampf(d / 5.0, 0.0, float(c.size() - 1))
	var i: int = mini(int(f), c.size() - 2)
	return lerpf(c[i], c[i + 1], f - i) if c.size() > 1 else 0.0
