## Panneau RÉSEAU (mode réseau, ReseauClient), sans clavier (retour d'utilisateur du 21/11/2026 : « impossible de
## rentrer le code, ni sur la PWA Android, ni sur l'iPad, ni sur Firefox au PC, ni dans l'appli PC : fais un truc
## simple ») : CRÉER UN SALON, puis un bouton par salon ouvert (« Rejoindre <hôte> (<n> joueurs) »), liste
## redemandée au relais toutes les 3 s tant que le panneau est ouvert ; couleur au bouton, nom facultatif
## (« Skieur » par défaut) ; le code reste affiché et peut encore être tapé, en secours. QUITTER LE SALON, FERMER.
## Même allure que PanneauHeure.
class_name PanneauReseau
extends RefCounted

const COULEURS: Array = [Color(0.85, 0.15, 0.12), Color(0.10, 0.35, 0.85), Color(0.95, 0.75, 0.10),
	Color(0.15, 0.60, 0.25), Color(0.90, 0.45, 0.05), Color(0.55, 0.20, 0.65), Color(0.92, 0.92, 0.90)]
const SALONS_AFFICHES: int = 6


static func _champ(texte: String, indice: String, largeur: float) -> LineEdit:
	var e: LineEdit = LineEdit.new()
	e.text = texte
	e.placeholder_text = indice
	e.custom_minimum_size = Vector2(largeur, 52)
	e.add_theme_font_size_override("font_size", 22)
	e.virtual_keyboard_enabled = true
	return e


static func _gros_bouton(texte: String, taille: Vector2) -> Button:
	var b: Button = PanneauHeure.bouton(texte, taille)
	b.toggle_mode = false
	b.add_theme_font_size_override("font_size", 24)
	return b


static func _texte_salon(e: Dictionary) -> String:
	var n: int = int(e.get("n", 1))
	return "Rejoindre %s  (%d joueur%s)" % [String(e.get("hote", "?")), n, "s" if n > 1 else ""]


static func ouvrir(parent: Node, client: ReseauClient) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.name = "PanneauReseau"
	cl.layer = 96
	var voile: ColorRect = ColorRect.new()
	voile.color = Color(0.0, 0.0, 0.0, 0.6)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(voile)
	var boite: VBoxContainer = VBoxContainer.new()
	boite.name = "Boite"
	boite.set_anchors_preset(Control.PRESET_CENTER)
	boite.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boite.grow_vertical = Control.GROW_DIRECTION_BOTH
	boite.add_theme_constant_override("separation", 12)
	voile.add_child(boite)
	boite.add_child(PanneauHeure.etiquette("SKIER À PLUSIEURS (PC et tablette dans le même salon)", 16))
	var etat: Label = PanneauHeure.etiquette(client.statut + ("  ·  " + client.qualite() if client.qualite() != "" else ""), 22)
	etat.add_theme_color_override("font_color", Color(1, 1, 1))
	boite.add_child(etat)
	# couleur (boutons) ; nom facultatif
	var l_nom: HBoxContainer = HBoxContainer.new()
	l_nom.alignment = BoxContainer.ALIGNMENT_CENTER
	l_nom.add_theme_constant_override("separation", 8)
	boite.add_child(l_nom)
	var e_nom: LineEdit = _champ(client.nom, "nom (facultatif)", 220)
	e_nom.max_length = 16
	l_nom.add_child(e_nom)
	for col in COULEURS:
		var bc: Button = PanneauHeure.bouton("", Vector2(44, 44))
		bc.toggle_mode = false
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(22)
		sb.border_color = Color(1, 1, 1)
		sb.set_border_width_all(3 if col.is_equal_approx(client.couleur) else 0)
		bc.add_theme_stylebox_override("normal", sb)
		bc.add_theme_stylebox_override("hover", sb)
		bc.add_theme_stylebox_override("pressed", sb)
		bc.pressed.connect(func() -> void:
			client.couleur = col
			client.garder_reglages()
			for b2 in l_nom.get_children():
				if b2 is Button:
					var s2: StyleBoxFlat = (b2 as Button).get_theme_stylebox("normal")
					s2.set_border_width_all(3 if s2.bg_color.is_equal_approx(col) else 0))
		l_nom.add_child(bc)
	var e_url: LineEdit = null
	if client.url == "" or not Serveurs.admise(client.url):
		var l_url: HBoxContainer = HBoxContainer.new()
		l_url.alignment = BoxContainer.ALIGNMENT_CENTER
		l_url.add_theme_constant_override("separation", 8)
		boite.add_child(l_url)
		l_url.add_child(PanneauHeure.etiquette("Relais", 18))
		e_url = _champ(client.url, "wss://…/reseau", 520)
		l_url.add_child(e_url)
	var regler := func() -> void:
		var n: String = e_nom.text.strip_edges().substr(0, 16)
		client.nom = n if n != "" else "Skieur"
		var u: String = e_url.text.strip_edges() if e_url != null else ""
		if u != "":
			client.url = u
		# (une adresse refusée n'est pas gardée : au lancement suivant le champ, masqué dès qu'une adresse est connue,
		# n'aurait plus permis de la corriger)
		client.garder_reglages(u if Serveurs.admise(u) else "")
	var b_creer: Button = _gros_bouton("CRÉER UN SALON", Vector2(420, 64))
	b_creer.name = "Creer"
	b_creer.pressed.connect(func() -> void:
		regler.call()
		client.quitter()
		client.creer())
	boite.add_child(b_creer)
	boite.add_child(PanneauHeure.etiquette("ou touchez un salon ouvert :", 18))
	var liste: VBoxContainer = VBoxContainer.new()
	liste.name = "Salons"
	liste.alignment = BoxContainer.ALIGNMENT_CENTER
	liste.add_theme_constant_override("separation", 8)
	boite.add_child(liste)
	# (sans relais réglé, rien n'est cherché : le dire, au lieu d'une recherche qui ne finit pas — essai du 06/12/2026)
	var aucun: Label = PanneauHeure.etiquette("Recherche des salons ouverts…" if client.url != "" else "Aucun relais réglé : pas de salons à montrer", 18)
	aucun.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	liste.add_child(aucun)
	var remplir := func(salons: Array) -> void:
		if not is_instance_valid(liste):
			return
		for c in liste.get_children():
			if c is Button:
				c.queue_free()
		var vus: int = 0
		for e in salons:
			if vus >= SALONS_AFFICHES:
				break
			if client.connecte and String(e["code"]) == client.code:
				continue
			vus += 1
			var b: Button = _gros_bouton(_texte_salon(e), Vector2(420, 60))
			var c_s: String = String(e["code"])
			b.pressed.connect(func() -> void:
				regler.call()
				client.rejoindre_salon(c_s))
			liste.add_child(b)
		aucun.visible = vus == 0
		aucun.text = "Aucun autre salon ouvert pour l'instant" if vus == 0 else ""
	client.liste_recue.connect(remplir)
	if not client.salons_ouverts.is_empty():
		remplir.call(client.salons_ouverts)
	# secours : le code tapé (claviers qui marchent) — le code du salon où l'on est s'y affiche
	var l_code: HBoxContainer = HBoxContainer.new()
	l_code.alignment = BoxContainer.ALIGNMENT_CENTER
	l_code.add_theme_constant_override("separation", 10)
	boite.add_child(l_code)
	var e_code: LineEdit = _champ(ReseauClient.code_lisible(client.code), "ou un code", 200)
	e_code.max_length = 9
	l_code.add_child(e_code)
	var b_rej: Button = PanneauHeure.bouton("REJOINDRE CE CODE", Vector2(250, 52))
	b_rej.toggle_mode = false
	b_rej.pressed.connect(func() -> void:
		regler.call()
		client.arreter_liste()
		client.quitter()
		client.rejoindre(e_code.text))
	l_code.add_child(b_rej)
	var bas: HBoxContainer = HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_theme_constant_override("separation", 14)
	boite.add_child(bas)
	var b_q: Button = PanneauHeure.bouton("QUITTER LE SALON", Vector2(250, 56))
	b_q.toggle_mode = false
	b_q.pressed.connect(func() -> void:
		client.quitter()
		client.lister())
	bas.add_child(b_q)
	var b_f: Button = PanneauHeure.bouton("FERMER", Vector2(170, 56))
	b_f.name = "Fermer"
	b_f.toggle_mode = false
	b_f.pressed.connect(func() -> void:
		regler.call()
		cl.queue_free())
	bas.add_child(b_f)
	var maj := func(t: String) -> void:
		if is_instance_valid(etat):
			etat.text = t
		if is_instance_valid(e_code) and client.code != "":
			e_code.text = ReseauClient.code_lisible(client.code)
	client.change.connect(maj)
	cl.tree_exiting.connect(func() -> void:
		client.arreter_liste()
		if client.change.is_connected(maj):
			client.change.disconnect(maj)
		if client.liste_recue.is_connected(remplir):
			client.liste_recue.disconnect(remplir))
	parent.add_child(cl)
	client.lister()
	return cl
