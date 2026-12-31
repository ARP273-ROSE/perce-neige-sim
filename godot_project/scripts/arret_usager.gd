extends RefCounted
## Bouton d'arrêt d'urgence des usagers, à l'arrivée des téléskis à perches et à enrouleurs (21/12/2026, photos ;
## panneau : PanneauxRemontees._stop). « En cas de danger, appuyer pour un arrêt d'1 mn. Si le danger subsiste appuyer à
## nouveau. » Aucun mécanisme propre : c'est la commande « urgence » d'ExploitationRemontee, faite par un usager.

## Portée : 1,7 m et 1,5 m/s jusqu'au 30/12/2026 — le lâcher tourne le skieur dos au panneau, et au premier mouvement pour
## se retourner il était hors de portée ou trop vite (« impossible d'appuyer dessus »).
const PORTEE: float = 4.0                 # m, en plan
const V_MAX: float = 3.0                  # m/s : approche lente à ski ; on n'arrête pas une ligne en passant vite devant
const REPIT: float = 1.2                  # s après le lâcher : un E de trop pour lâcher la perche n'arrête pas la ligne
const COURSE: float = 0.02                # m : enfoncement du bouton
const MINUTE: float = 60.0                # s : panne (51 s), agent (4 s) et sonnerie (5 s) — PannesRemontees « arret_usager »
const NOM_BOUTON: String = "Panneaux_stop_bouton"


## Ligne dont le bouton est à portée de `p` (repère du monde), null sinon.
static func a_portee(rm: RemonteesDomaine, p: Vector3) -> LigneRemontee:
	if rm == null:
		return null
	for e in rm.lignes:
		var lg: LigneRemontee = e[0]
		if not is_instance_valid(lg) or not lg.pret or lg.panneaux.size() < 4:
			continue
		var l: Vector3 = lg.to_local(p)
		for q in (lg.panneaux[3] as PackedVector3Array):
			if Vector2(l.x - q.x, l.z - q.z).length() < PORTEE and absf(l.y - q.y) < 2.5:
				return lg
	return null


## Skieur arrêté devant un bouton : la ligne, null sinon.
static func du_skieur(rm: RemonteesDomaine, sk: SkieurJoueur) -> LigneRemontee:
	if sk == null or sk.embarque or sk.velocity.length() > V_MAX or (rm != null and not rm.a_bord.is_empty()):
		return null
	return a_portee(rm, sk.global_position)


## Centre du bouton rouge (monde), Vector3.INF sans panneau.
static func bouton(lg: LigneRemontee) -> Vector3:
	for e in lg.panneaux[0]:
		if e["genre"] == "stop":
			return lg.to_global((e["p"] as Vector3) + Vector3(0, -0.196, 0) + (e["n"] as Vector3) * 0.04)
	return Vector3.INF


## Clic ou doigt en `pos` (écran) sur le bouton rouge vu par `cam` : 26 pixels au moins autour de lui, le panneau au plus.
static func vise(lg: LigneRemontee, cam: Camera3D, pos: Vector2) -> bool:
	var b: Vector3 = bouton(lg)
	if cam == null or b == Vector3.INF or cam.is_position_behind(b):
		return false
	var c: Vector2 = cam.unproject_position(b)
	return c.distance_to(pos) < maxf(26.0, c.distance_to(cam.unproject_position(b + cam.global_basis.x * 0.12)))


## Boutons enfoncés : ligne → [secondes avant la remise en marche, place du bouton au repos].
static var _enfonces: Dictionary = {}


static func _enfoncer(lg: LigneRemontee) -> void:
	var b: Node3D = lg.get_node_or_null(NOM_BOUTON) as Node3D
	var repos: Vector3 = _enfonces[lg][1] if _enfonces.has(lg) else (b.position if b != null else Vector3.ZERO)
	_enfonces[lg] = [MINUTE, repos]
	if b == null or not b.is_inside_tree():
		return
	for e in lg.panneaux[0]:
		if e["genre"] == "stop":
			# (nouvel appui : il ressort à moitié puis replonge, on voit que l'appui a compté)
			b.position = repos - (e["n"] as Vector3) * COURSE * (0.4 if b.position != repos else 0.0)
			b.create_tween().tween_property(b, "position", repos - (e["n"] as Vector3) * COURSE, 0.12)


## Décompte des lignes arrêtées, toutes les `dt` secondes : la phrase à montrer au skieur en `p` (à moins de 30 m), "" sinon.
static func suivre(dt: float, p: Vector3) -> String:
	var texte: String = ""
	for lg in _enfonces.keys():
		if not is_instance_valid(lg):
			_enfonces.erase(lg)
			continue
		var ex: ExploitationRemontee = lg.exploitation()
		var e: Array = _enfonces[lg]
		e[0] = maxf(e[0] - dt * (0.0 if ex.mode != "auto" else 1.0), 0.0)
		var autre: bool = false
		for q in ex.pannes:
			if q["id"] == "arret_usager":
				if not q["resolue"]:
					e[0] = MINUTE - float(q["t"])
			else:
				autre = true
		var repart: bool = lg.etat == "marche" and lg.vitesse_reelle > 0.05
		if repart:
			var b: Node3D = lg.get_node_or_null(NOM_BOUTON) as Node3D
			if b != null and b.is_inside_tree():
				b.create_tween().tween_property(b, "position", e[1], 0.15)
			_enfonces.erase(lg)
		var pied: PackedVector3Array = lg.panneaux[3]
		if pied.is_empty() or lg.to_global(pied[0]).distance_to(p) > 30.0:
			continue
		if repart:
			texte = ex._tr(["%s repart", "%s is running again"]) % lg.nom_ligne
		elif ex.mode != "auto":
			texte = ex._tr(["%s arrêtée : à redémarrer au pupitre", "%s stopped: restart it at the desk"]) % lg.nom_ligne
		elif autre:
			texte = ex._tr(["%s arrêtée : une autre panne est en cours", "%s stopped: another fault is in progress"]) % lg.nom_ligne
		else:
			texte = ex._tr(["Arrêt d'urgence : %s repart dans %d s", "Emergency stop: %s restarts in %d s"]) % [lg.nom_ligne, ceili(e[0])]
	return texte


const ZONE_DANGER: float = 15.0           # m autour du bouton : skieur tombé dans la zone de lâcher
const FENETRE_CHAINE: float = 180.0       # s : au troisième appui dans ce temps, c'est de l'abus
const DUREE: float = 62.0                 # s : l'arrêt précédent court encore (sonnerie comprise)


## Ce que l'appui mérite (piques de PiquesRemontees). o : {danger, deja, skieurs, depuis (s depuis le dernier appui, INF),
## recents (appuis dans la fenêtre, celui-ci compris), rang (compte de tous les appuis)}.
static func evenement(o: Dictionary) -> String:
	if o["danger"]:
		return "STOP_JUSTE"
	if int(o["recents"]) >= 3:
		return "STOP_CHAINE"
	if float(o["depuis"]) < DUREE:
		return "STOP_ENCORE"
	if o["deja"]:
		return "STOP_DEJA"
	# (il y a presque toujours du monde sur la ligne : une fois sur deux on parle d'eux, l'autre du bouton)
	return "STOP_SKIEURS" if o["skieurs"] and int(o["rang"]) % 2 == 1 else "STOP_ABUS"


## Skieur à terre près du bouton : ceux des pistes et les autres joueurs (dessinés à cette image).
static func skieur_a_terre(lg: LigneRemontee, listes: Array) -> bool:
	for l in listes:
		for p in l:
			for q in (lg.panneaux[3] as PackedVector3Array):
				if (p as Vector3).distance_to(lg.to_global(q)) < ZONE_DANGER:
					return true
	return false


## Appui : la ligne s'arrête une minute (ou la minute repart). `a_terre` : listes de positions de skieurs tombés.
## Texte à montrer au joueur ; la pique part par le chemin des autres piques de remontées, avec leur délai.
static func appuyer(lg: LigneRemontee, a_terre: Array = []) -> String:
	var ex: ExploitationRemontee = lg.exploitation()
	var t: float = Time.get_ticks_msec() / 1000.0 if temps_banc < 0.0 else temps_banc
	var depuis: float = t - ex.appuis[-1] if not ex.appuis.is_empty() else INF
	ex.appuis.append(t)
	ex.n_appuis += 1
	ex.appuis = ex.appuis.filter(func(x: float) -> bool: return t - x < FENETRE_CHAINE)
	var evt: String = evenement({"danger": skieur_a_terre(lg, a_terre), "deja": lg.etat != "marche", "depuis": depuis,
		"skieurs": lg.occupation(true) > 0.02, "recents": ex.appuis.size(), "rang": ex.n_appuis})
	ex.commande("urgence", "usager")
	_enfoncer(lg)
	if ex.sur_pique.is_valid():
		ex.sur_pique.call(evt)
	return "Arrêt d'urgence : %s arrêtée pour 1 minute%s" % [lg.nom_ligne, "" if ex.mode == "auto" else " (pupitre en manuel : à redémarrer au poste)"]


static var temps_banc: float = -1.0       # horloge imposée par le banc (s)


static func regler_temps_banc(t: float) -> void:
	temps_banc = t
