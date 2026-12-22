extends RefCounted
## Bouton d'arrêt d'urgence des usagers, à l'arrivée des téléskis à perches et à enrouleurs (21/12/2026, photos ;
## panneau : PanneauxRemontees._stop). « En cas de danger, appuyer pour un arrêt d'1 mn. Si le danger subsiste appuyer à
## nouveau. » Aucun mécanisme propre : c'est la commande « urgence » d'ExploitationRemontee, faite par un usager.

const PORTEE: float = 1.7                 # m, bras tendu depuis le skieur
const V_MAX: float = 1.5                  # m/s : on n'arrête pas une ligne en passant devant à ski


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
			if absf(l.z - q.z) < PORTEE and Vector2(l.x - q.x, l.z - q.z).length() < PORTEE and absf(l.y - q.y) < 2.5:
				return lg
	return null


## Skieur arrêté devant un bouton : la ligne, null sinon.
static func du_skieur(rm: RemonteesDomaine, sk: SkieurJoueur) -> LigneRemontee:
	if sk == null or sk.embarque or sk.velocity.length() > V_MAX or (rm != null and not rm.a_bord.is_empty()):
		return null
	return a_portee(rm, sk.global_position)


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
	if ex.sur_pique.is_valid():
		ex.sur_pique.call(evt)
	return "Arrêt d'urgence : %s arrêtée pour 1 minute%s" % [lg.nom_ligne, "" if ex.mode == "auto" else " (pupitre en manuel : à redémarrer au poste)"]


static var temps_banc: float = -1.0       # horloge imposée par le banc (s)


static func regler_temps_banc(t: float) -> void:
	temps_banc = t
