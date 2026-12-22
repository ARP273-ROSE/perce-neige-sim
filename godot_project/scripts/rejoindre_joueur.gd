## REJOINDRE (demande d'utilisateur du 16/12/2026) : se poser à côté d'un autre joueur du salon, où qu'il soit.
##   - sur la neige : à 2,5 m sur le côté (à droite, sinon à gauche, sinon un peu plus loin), au sol, skis chaussés,
##     même cap ;
##   - à bord d'une remontée (RemonteesDomaine.rejoindre_a_bord) : la place libre de son siège ou de sa cabine, sinon
##     le véhicule suivant ; au téléski, la perche suivante (la place libre d'un archet biplace) ; impossible (ligne
##     pas encore construite chez nous…) : sur le quai de la gare aval ;
##   - dans une rame de train ou du funiculaire : dans la même voiture, un mètre plus loin, porté par elle ;
##   - au poste d'une dameuse, ou passager : à une place passager de sa dameuse (DameusePilote.monter_passager) ;
##     pleine : à côté d'elle, au sol.
## Ce que publie chaque joueur suffit (ReseauClient.etat_local : ligne, véhicule, abscisse, place dans le véhicule,
## dameuse) : le relais n'a pas changé.
## Un seul autre joueur : on le rejoint ; plusieurs : une liste de leurs noms (même allure que PanneauReseau).
extends RefCounted
## (sans class_name : chargé par preload — une classe globale neuve n'est connue qu'après un import de l'éditeur)

const ECART_COTE: float = 2.5
const ECART_DAMEUSE: float = 4.5
const AGE_MAX: float = 5.0               # s : un état plus vieux, le joueur est parti ou figé
const DECALAGE_VOITURE: float = 0.9      # m le long de la voiture (train, funiculaire)


## Autres joueurs qu'on peut rejoindre : [[id, nom], …] (état reçu il y a moins de AGE_MAX).
static func cibles(rc: ReseauClient) -> Array:
	var out: Array = []
	if rc == null or not rc.connecte:
		return out
	for id in rc.pairs:
		var sn: Array = rc.pairs[id]["snaps"]
		if sn.is_empty() or rc.maintenant() - float(sn[sn.size() - 1]["tc"]) > AGE_MAX:
			continue
		out.append([int(id), String(rc.pairs[id]["nom"])])
	return out


## Touche P / bouton REJOINDRE : un seul autre joueur, on le rejoint ; plusieurs, la liste (sous `parent`). Message
## à afficher ("" : la liste est ouverte).
static func demander(main: Node, parent: Node) -> String:
	var rc: ReseauClient = main.get("reseau")
	var c: Array = cibles(rc)
	if c.is_empty():
		return "Personne à rejoindre"
	if c.size() == 1:
		return rejoindre(main, rc, int(c[0][0]))
	ouvrir_liste(parent, main, rc, c)
	return ""


## Se pose à côté du joueur `id` ; renvoie le message (où l'on est).
static func rejoindre(main: Node, rc: ReseauClient, id: int) -> String:
	var sk: SkieurJoueur = main.get("skieur")
	if sk == null or not sk.actif or rc == null or not rc.pairs.has(id):
		return "Impossible de rejoindre"
	var sn: Array = rc.pairs[id]["snaps"]
	if sn.is_empty():
		return "Impossible de rejoindre"
	var der: Dictionary = sn[sn.size() - 1]
	var nom: String = String(rc.pairs[id]["nom"])
	var rd: RemonteesDomaine = main.get("remontees")
	_sortir(main, sk, rd)
	var l: String = String(der.get("l", ""))
	# conducteur ou passager d'une dameuse : une place passager à côté de lui
	var dp: Node = main.get("dameuse_pilote")
	var id_cond: int = id if der.has("dam") else (l.trim_prefix(DameusePilote.PREFIXE_RESEAU).to_int()
		if l.begins_with(DameusePilote.PREFIXE_RESEAU) else -1)
	if dp != null and id_cond >= 0:
		var en: Dictionary = (dp.get("_distantes") as Dictionary).get(id_cond, {})
		if not en.is_empty() and bool(dp.call("monter_passager", en, id_cond)):
			return "Avec %s — passager de la dameuse" % nom
		if l.begins_with(DameusePilote.PREFIXE_RESEAU):
			l = ""                                  # (pleine : à côté, au sol)
	if l != "" and der.has("o"):
		var o: Vector3 = Vector3(der["o"][0], der["o"][1], der["o"][2])
		if l.begins_with(ReseauClient.PREFIXE_TRAIN) or l == ReseauClient.PN:
			var noeud: Node3D = _voiture(main, rc, l, int(der.get("i", 0)))
			if noeud != null:
				if sk.chausse:
					sk.basculer_ski()
				# (un mètre plus loin dans la voiture, vers son milieu)
				var q: Vector3 = noeud.global_transform * (o + Vector3(0.0, 0.05, -signf(o.z) * DECALAGE_VOITURE if o.z != 0.0 else DECALAGE_VOITURE))
				sk.activer(q, float(der["cap"]))
				sk.support = noeud
				sk._support_xf = noeud.global_transform
				return "Avec %s — à bord" % nom
		elif rd != null:
			var lg: LigneRemontee = rd._ligne_nommee(l)
			var n: String = rd.rejoindre_a_bord(lg, id) if lg != null else ""
			if n != "":
				return "Avec %s — %s" % [nom, n]
			if lg != null and lg.pret:
				# (son véhicule pas encore chez nous : le quai de la gare aval)
				sk.activer(lg.global_transform * lg.point_embarquement(true) + Vector3.UP * 0.1, sk.cam_yaw)
				return "Quai de %s — %s y est" % [lg.nom_ligne, nom]
	var e: Dictionary = rc.etat_pair(id, rc.maintenant())
	var p: Vector3 = e.get("p", Vector3(der["p"][0], der["p"][1], der["p"][2]))
	var cap: float = float(e.get("cap", der["cap"]))
	var q2: Vector3 = place_a_cote(main, p, cap, ECART_DAMEUSE if der.has("dam") or id_cond >= 0 else ECART_COTE,
		absf(float(rc.pairs[id].get("h_sol", 0.0))) > 1.0)
	if q2 == Vector3.INF:
		return "Pas de place à côté de %s" % nom
	sk.activer(q2, cap)
	if not sk.chausse:
		sk.basculer_ski(true)
	# (déjà chaussé : le cap de glisse est resté l'ancien)
	sk._cap_ski = cap
	sk._v_ski = Vector3.ZERO
	return "Avec %s" % nom


## Place au sol à `ecart` m sur le côté de `p` (cap `cap`) : à droite, à gauche, puis un peu plus loin ; la pente
## entre les deux ne dépasse pas 1,5 m. `perche` (quai, toit) : à sa hauteur. INF sans place.
static func place_a_cote(main: Node, p: Vector3, cap: float, ecart: float, perche: bool = false) -> Vector3:
	var rel: ReliefBuilder = main.get("relief")
	if rel == null or not rel.pret:
		return Vector3.INF
	# (avant du skieur : −Z tourné de `cap` ; sa droite : +X tourné de même)
	var droite: Vector3 = Vector3(cos(cap), 0.0, -sin(cap))
	var y0: float = rel.hauteur_sol(p.x, p.z)
	for f in [1.0, -1.0, 1.3, -1.3, 0.6, -0.6]:
		var q: Vector3 = p + droite * ecart * float(f)
		if perche:
			return Vector3(q.x, p.y + 0.05, q.z)
		var y: float = rel.hauteur_sol(q.x, q.z)
		if is_finite(y) and (not is_finite(y0) or absf(y - y0) < 1.5):
			return Vector3(q.x, y + 0.05, q.z)
	return Vector3.INF


## Voiture (nœud) du train ou rame du funiculaire où est le joueur : `l` nom réseau, `i` son numéro publié.
static func _voiture(main: Node, rc: ReseauClient, l: String, i: int) -> Node3D:
	if l == ReseauClient.PN:
		return rc._rame_locale(i)
	var tr: Node = main.get_node_or_null("Trains")
	var lt: Dictionary = rc._ligne_train(l)
	if tr == null or lt.is_empty():
		return null
	var rang: int = 0
	for r in tr.get("rames"):
		if not is_same(r["ligne"], lt):
			continue
		if rang == i / 2:
			var voitures: Array = r["voitures"]
			return voitures[i % 2]["noeud"] if i % 2 < voitures.size() else null
		rang += 1
	return null


## Quitte ce qui nous tient (siège, perche, cabine, poste de dameuse, voiture) sans pique.
static func _sortir(main: Node, sk: SkieurJoueur, rd: RemonteesDomaine) -> void:
	var dp: Node = main.get("dameuse_pilote")
	if dp != null and bool(dp.get("a_bord")):
		dp.call("descendre")
	if dp != null and bool(dp.get("passager")):
		dp.call("descendre_passager", "")
	if rd != null:
		rd._muet = true
		rd.quitter()
		rd._muet = false
		rd._repos = 1.0
	sk.embarque = false
	sk.support = null
	sk.set_physics_process(true)


## Liste des joueurs (plusieurs dans le salon) : un bouton par nom, FERMER.
static func ouvrir_liste(parent: Node, main: Node, rc: ReseauClient, c: Array) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.name = "PanneauRejoindre"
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
	boite.add_child(PanneauHeure.etiquette("REJOINDRE UN JOUEUR", 16))
	for e in c:
		var id: int = int(e[0])
		var b: Button = PanneauReseau._gros_bouton(String(e[1]), Vector2(420, 64))
		var col: Variant = rc.pairs[id].get("c") if rc.pairs.has(id) else null
		if col is Color:
			b.add_theme_color_override("font_color", col)
		b.pressed.connect(func() -> void:
			var m: String = rejoindre(main, rc, id)
			if parent.has_method("message"):
				parent.call("message", m, 3.0)
			cl.queue_free())
		boite.add_child(b)
	var b_f: Button = PanneauHeure.bouton("FERMER", Vector2(170, 56))
	b_f.name = "Fermer"
	b_f.toggle_mode = false
	b_f.pressed.connect(func() -> void:
		cl.queue_free())
	boite.add_child(b_f)
	parent.add_child(cl)
	return cl
