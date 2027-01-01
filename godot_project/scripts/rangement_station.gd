extends Node
## Fermeture de la station entière, remise en route la nuit (docs/FERMETURE_STATION.md). Enfant de RemonteesDomaine. Rien ne
## ferme sans que le joueur le demande. `--sans-rangement` (ou `autorise` à faux avant la construction) retire la fonction.
## Commandes : fermer_station(), rallumer_tout(), fermer(lg), rallumer(lg), sortir_une(lg). Seul l'hôte d'un salon ferme ;
## chacun peut rallumer. Une ligne près du joueur se range en durée réelle ; loin de tous, elle prend d'un coup son
## état final. Les trains suivent leur horaire.

const Ligne = preload("res://scripts/rangement_ligne.gd")
const Calcul = preload("res://scripts/rangement_calcul.gd")
const Banderole = preload("res://scripts/banderole_fermee.gd")
const PERIODE: float = 0.25
const T_LOIN: float = 20.0               # s sans bouger devant le joueur avant de prendre l'état final d'un coup — ESTIMÉ
const D_COUP_PAR_PASSE: int = 2          # lignes lointaines mises d'un coup à leur état final, par relevé
const VUE_BANDEROLE: float = 180.0       # m : la banderole d'une remontée fermée est dessinée à cette distance
const SUITE: String = "_rg"              # entrée réseau d'une ligne (40 signes au plus avec son nom : relais)
const NOM_STATION: String = "station_rangement"

static var autorise: bool = not "--sans-rangement" in OS.get_cmdline_user_args()
static var actif: Node = null
static var fermeture_auto: bool = false  # réglage du joueur : ferme à l'heure choisie, rouvre à l'ouverture
static var heure_auto: float = OccupationRemontees.FERMETURE
const HEURE_MIN: float = 15.0
const HEURE_MAX: float = 22.0
const PREAVIS: float = 10.0 / 60.0       # h de jeu avant la fermeture — ESTIMÉ
const REGLAGE: String = "user://rangement.cfg"
static var _essai: Dictionary = {}       # --rangements=FICHIER.json (rangement_vehicules.json)

var domaine: RemonteesDomaine = null
var fermee: bool = false                 # vœu du salon : station fermée
var seq: int = 0                         # numéro du vœu : le plus grand l'emporte
var _t: float = 0.0
var _ouvert: int = -1                    # heures d'ouverture au dernier relevé ; −1 : pas suivi
var _prevenu: bool = false
var _a_fermer: Array = []
var _t_main: Dictionary = {}


static func poser(rd: RemonteesDomaine) -> void:
	if autorise and actif == null:
		var n: Node = load("res://scripts/rangement_station.gd").new()
		n.name = "RangementStation"
		n.domaine = rd
		rd.add_child(n)
		if rd.relief != null:
			rd.relief.sol_modifie.connect(n._sur_sol_modifie)


static func choisir_auto(oui: bool, heure: float = -1.0) -> void:
	fermeture_auto = oui
	if heure >= 0.0:
		heure_auto = clampf(snappedf(heure, 0.25), HEURE_MIN, HEURE_MAX)
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("rangement", "fermeture_auto", oui)
	cf.set_value("rangement", "heure", heure_auto)
	cf.save(REGLAGE)


static func dire_heure(h: float) -> String:
	var m: int = roundi(h * 60.0)
	if "--langue=en" in OS.get_cmdline_user_args():
		return "%d.%02d PM" % [m / 60 - 12, m % 60]
	return "%d h %02d" % [m / 60, m % 60]


func _enter_tree() -> void:
	actif = self
	OccupationRemontees.closes.clear()       # (autre station, ou la même rechargée : tout est ouvert jusqu'à nouvel ordre)
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(REGLAGE) == OK:
		fermeture_auto = cf.get_value("rangement", "fermeture_auto", false) == true
		var h: Variant = cf.get_value("rangement", "heure", heure_auto)
		if (h is float or h is int) and is_finite(float(h)):
			heure_auto = clampf(float(h), HEURE_MIN, HEURE_MAX)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rangements="):
			var fichier: String = a.trim_prefix("--rangements=")
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(fichier)) if FileAccess.file_exists(fichier) else null
			if not d is Dictionary:
				push_error("Rangement : fichier d'essai absent ou illisible : " + fichier)
			for st in (d as Dictionary).get("lignes", {}) if d is Dictionary else {}:
				_essai.merge(d["lignes"][st])


func _exit_tree() -> void:
	if actif == self:
		actif = null


func de(lg: LigneRemontee) -> Ligne:
	if lg.rangement == null:
		var ch: Array = lg.chaine() if lg.jumele() else [lg]
		var r: Ligne = Ligne.new(ch[0], _essai)
		for l in ch:
			l.rangement = r
	return lg.rangement


func toutes() -> Array:
	var out: Array = []
	for e in domaine.lignes:
		var r: Ligne = de(e[0])
		if not r in out:
			out.append(r)
	return out


func _hote() -> bool:
	var r: ReseauClient = _reseau()
	return r == null or not r.connecte or r.hote_id == r.mon_id


func _reseau() -> ReseauClient:
	var m: Node = get_tree().current_scene if is_inside_tree() else null
	if m == null or m.get("reseau") == null:
		m = domaine.get_parent()
	return m.get("reseau") as ReseauClient if m != null else null


# --- commandes -------------------------------------------------------------------------------------------
func fermer_station() -> bool:
	if not _hote():
		return false
	_voeu(true, seq + 1)
	return true


func rallumer_tout() -> void:
	_voeu(false, seq + 1)
	if domaine.skieur != null and domaine.skieur.actif and not OccupationRemontees.embarque(null):
		var lg: LigneRemontee = domaine.ligne_courante(domaine.skieur.global_position)
		if lg != null:
			domaine.pique.emit("RANG_STATION_RALLUMEE_POUR_UN_SEUL", lg)


func fermer(lg: LigneRemontee) -> bool:
	if not _hote():
		return false
	if LigneRemontee.sur_geste.is_valid():
		for l in de(lg).lignes():
			LigneRemontee.sur_geste.call(l, "", null)       # (la main sur la ligne : son état fera foi)
	de(lg).fermer()
	return true


func rallumer(lg: LigneRemontee) -> void:
	_a_fermer.erase(de(lg))
	de(lg).allumer()


func sortir_une(lg: LigneRemontee) -> void:
	de(lg).allumer(true)


func tourner_a_vide(lg: LigneRemontee) -> void:
	de(lg).tourner_a_vide(not (de(lg).vide and lg.etat == "marche"))


## Pupitre du programme PC (télémesure de la remontée, StateReceiver) : état et ordres.
static func telemesure(lg: LigneRemontee) -> Dictionary:
	if actif == null:
		return {}
	var r: Ligne = actif.de(lg)
	var n: int = 0
	var f: int = 0
	for q in actif.toutes():
		n += 1
		f += int(q.etat() == Calcul.ARRETEE)
	var cabine: bool = lg.famille.begins_with("cabine") or lg.tricable() or lg.vaetvient()
	return {"etat": Calcul.NOMS[r.etat()], "ranges": r.c.ranges(), "nombre": r.c.nombre(), "range": r.fine and r.c.sait_ranger(),
		"cabine": cabine, "station": actif.fermee, "fermees": f, "total": n, "hote": actif._hote()}


static func ordre_pc(lg: LigneRemontee, quoi: String) -> void:
	if actif == null or not quoi in ["fermer", "rallumer", "une", "fermer_station", "rallumer_tout"]:
		return
	var fait: Variant = null
	match quoi:
		"fermer":
			fait = actif.fermer(lg)
		"rallumer":
			actif.rallumer(lg)
		"une":
			if actif.de(lg).etat() == Calcul.ARRETEE:
				actif.sortir_une(lg)
		"fermer_station":
			fait = actif.fermer_station()
		"rallumer_tout":
			actif.rallumer_tout()
	if fait == false:
		actif.domaine.message.emit(_dit(SEUL_L_HOTE[0], SEUL_L_HOTE[1]))


const SEUL_L_HOTE: Array = ["Seul celui qui a créé le salon peut fermer. Tout le monde peut rallumer.",
	"Only the player who created the room can close. Anyone can turn things on."]


func _voeu(f: bool, n: int) -> void:
	if f and not fermee:
		domaine.message.emit(_dit("La station ferme : plus personne ne monte, les remontées se vident",
			"The resort is closing: no more boarding, the lifts are emptying"))
	fermee = f
	seq = n
	_a_fermer = toutes() if f else []
	if f:
		# (toutes d'un coup : en attendant que celles du haut soient vides, celles du bas chargeaient encore du monde)
		for r in _a_fermer:
			r.annoncer_au_public(false)
			r.t_voeu = Time.get_ticks_msec() * 0.001
		_ordre()
	else:
		for r in toutes():
			if r.ouverte():
				r.annoncer_au_public(true)
			if not r.ouverte():
				r.ordre_demarrer(false)
				for l in r.lignes():
					if not l.exploitation().miroir and l.exploitation().refus_depart() == "":
						l.demarrer()


# --- suite -----------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	_t += delta
	if _t < PERIODE or domaine == null or not domaine.pret:
		return
	var dt: float = _t
	_t = 0.0
	_horaire()
	_ordre()
	_suivre_banderoles()
	var d_un_coup: int = 0
	for r in toutes():
		r.preparer()
		if r.ouverte():
			if not OccupationRemontees.embarque(null) and _visible(r) and r.lg.etat == "marche" and seq > 0:
				r.surveiller_oubli(dt)
			continue
		if _visible(r):
			r.t_loin = 0.0
			r.avancer(dt, true)
			continue
		# (chaîne tout juste reconstruite devant le joueur : ses tronçons ne tournent qu'un instant plus tard)
		r.t_loin += dt
		if r.t_loin < T_LOIN and domaine.skieur != null and domaine.skieur.actif and r.pres(domaine.skieur.global_position):
			continue
		if d_un_coup < D_COUP_PAR_PASSE and r.etat() != Calcul.ARRETEE and not _autre_pres(r):
			d_un_coup += 1
			if r.etat() in [Calcul.DERNIERE, Calcul.SE_VIDE, Calcul.RANGE, Calcul.SORT_UN]:
				r.poser_d_un_coup(true)
			elif r.etat() == Calcul.REMET:
				r.poser_d_un_coup(false)


func _visible(r: Ligne) -> bool:
	if domaine.skieur != null and domaine.skieur.actif and r.attend_pres(domaine.skieur.global_position):
		return true
	return r.lignes().any(func(l: LigneRemontee) -> bool: return l.pret and l.is_processing())


## Un autre joueur du salon est sur la ligne ou assez près pour la voir : elle n'est pas rangée d'un coup.
func _autre_pres(r: Ligne) -> bool:
	if not RemonteesDomaine.autres_joueurs.is_valid():
		return false
	for j in RemonteesDomaine.autres_joueurs.call():
		for l in r.lignes():
			if String(j[1]) == String(l.name) or domaine._distance_ligne(l, j[0]) < domaine.VEHICULES_JUSQUA:
				return true
	return false


## Fermeture automatique : au passage de l'heure choisie (temps accéléré ou heure changée à la main compris), jamais à
## l'activation du réglage ni à l'entrée dans le jeu ; ce que le joueur rallume ensuite reste allumé.
func _horaire() -> void:
	if not fermeture_auto or not _hote():
		_ouvert = -1
		return
	var h: float = OccupationRemontees.heure()
	var avant: int = _ouvert
	_ouvert = int(h >= OccupationRemontees.OUVERTURE and h < heure_auto)
	if _ouvert == 0:
		_prevenu = false
		if avant == 1 and not fermee:
			fermer_station()
	elif avant == 0 and fermee:
		_voeu(false, seq + 1)
	elif h >= heure_auto - PREAVIS and not _prevenu and not fermee:
		_prevenu = true
		domaine.message.emit(_dit("La station ferme à %s", "The resort closes at %s") % dire_heure(heure_auto))


static func _dit(fr: String, en: String) -> String:
	return en if "--langue=en" in OS.get_cmdline_user_args() else fr


func _haut(r: Ligne) -> Vector3:
	var l: LigneRemontee = r.lignes()[-1]
	return l.global_transform * Vector3(0.0, l.terrain(l.longueur_h()), -l.longueur_h())


## Toutes ensemble : plus personne n'entre nulle part dès l'ordre, chaque ligne se vide puis s'arrête à son rythme. Ceux qui
## sont en haut redescendent à ski ; un joueur peut toujours en rallumer une.
func _ordre() -> void:
	if _a_fermer.is_empty():
		return
	for r in _a_fermer.duplicate():
		if r.ouverte() or r.etat() == Calcul.REMET:
			if r.lg.exploitation().miroir:
				_prendre_la_main(r.lg)      # (menée par une version sans rangement : elle n'enverra jamais d'état)
			else:
				r.fermer()
		elif r.etat() in [Calcul.RANGE, Calcul.ARRETEE]:
			_a_fermer.erase(r)


# --- banderoles « FERMÉ » ----------------------------------------------------------------------------------------
var _tendues: Dictionary = {}            # [nom de la ligne, aval ?] → banderole


## Deux au plus par remontée, seulement devant celles qui sont fermées et proches. Station ouverte : rien.
func _suivre_banderoles() -> void:
	if OccupationRemontees.closes.is_empty() and _tendues.is_empty():
		return
	var j: Node3D = domaine.skieur if domaine.skieur != null and domaine.skieur.actif else null
	var cam: Camera3D = domaine.get_viewport().get_camera_3d() if domaine.is_inside_tree() else null
	var oeil: Vector3 = j.global_position if j != null else (cam.global_position if cam != null else Vector3.INF)
	for r in toutes():
		var ls: Array = r.lignes()
		for aval in [true, false]:
			var l: LigneRemontee = ls[0] if aval else ls[-1]
			var cle: Array = [l.name, aval]
			var la: bool = false
			if r.barree() and Banderole.construite(l):
				var g: Vector3 = l.global_transform * Vector3(0.0, l.terrain(0.0 if aval else l.longueur_h()), 0.0 if aval else -l.longueur_h())
				la = g.distance_to(oeil) < VUE_BANDEROLE * (1.15 if _tendues.has(cle) else 1.0)
			if la and not _tendues.has(cle):
				var e: Array = Banderole.entree(l, aval)
				if e.is_empty():
					continue
				var b: Node3D = Banderole.new()
				b.name = "BanderoleFermee"
				add_child(b)
				b.poser(l, e, _sol_de(l))
				b.insiste = r.banderole_forcee
				_tendues[cle] = b
			elif not la and _tendues.has(cle):
				_tendues[cle].queue_free()
				_tendues.erase(cle)
			if _tendues.has(cle):
				_tendues[cle].suivre(j)


## Hauteur de ce qui porte, quai ou neige, en (x, z) dans le repère de la ligne.
func _sol_de(l: LigneRemontee) -> Callable:
	var esp: PhysicsDirectSpaceState3D = domaine.get_world_3d().direct_space_state
	return func(x: float, z: float) -> float:
		var p: Vector3 = l.global_transform * Vector3(x, 0.0, z)
		# (hauteur_sol : le terrain posé par une gare bâtie compris ; l'essai des lignes n'a pas toujours de relief)
		var y0: float = l._sol(x, z) if domaine.relief == null else (l.global_transform.affine_inverse() * Vector3(p.x, domaine.relief.hauteur_sol(p.x, p.z), p.z)).y
		var h: Vector3 = l.global_transform * Vector3(x, y0 + 1.6, z)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(h, h + Vector3.DOWN * 6.0, CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF)
		var t: Dictionary = esp.intersect_ray(q)
		return y0 if t.is_empty() else (l.global_transform.affine_inverse() * (t["position"] as Vector3)).y


## Une gare bâtie vient de poser son terrain : les banderoles qui s'y trouvent sont reposées dessus.
func _sur_sol_modifie(rect: Rect2) -> void:
	for cle in _tendues.keys():
		var g: Vector3 = _tendues[cle].global_position
		if rect.grow(5.0).has_point(Vector2(g.x, g.z)):
			_tendues[cle].queue_free()
			_tendues.erase(cle)


func banderoles(lg: LigneRemontee) -> Array:
	var noms: Array = de(lg).lignes().map(func(l: LigneRemontee) -> StringName: return l.name)
	return _tendues.keys().filter(func(k: Array) -> bool: return k[0] in noms).map(func(k: Array) -> Node3D: return _tendues[k])


func n_banderoles(lg: LigneRemontee) -> int:
	return banderoles(lg).size()


func _prendre_la_main(lg: LigneRemontee) -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	if not _hote() or t - float(_t_main.get(lg.name, t - 5.0)) < 10.0:
		_t_main[lg.name] = _t_main.get(lg.name, t)
		return
	_t_main[lg.name] = t
	if LigneRemontee.sur_geste.is_valid():
		for l in de(lg).lignes():
			LigneRemontee.sur_geste.call(l, "", null)


# --- réseau (ReseauClient) : entrées à part, que les versions d'avant ignorent -----------------------------
static func entree_station() -> Array:
	if actif == null or actif.seq == 0:
		return []
	return [NOM_STATION, 0.0, 0.0, 0.0, 0, 0, 0.0, [1.0 if actif.fermee else 0.0, float(actif.seq)]]


static func entree_ligne(lg: LigneRemontee) -> Array:
	if actif == null or lg.rangement == null or lg.rangement.lg != lg or String(lg.name).length() + SUITE.length() > 40:
		return []
	var r: Ligne = lg.rangement
	if r.ouverte() and not r.publie:
		return []
	r.publie = true
	return [String(lg.name) + SUITE, 0.0, 0.0, clampf(lg.regime(), 0.0, 1.5), 0, 0, 0.0, r.etat_reseau()]


## Entrée reçue : vrai si elle était pour nous.
static func recevoir(e: Array, hote: bool, age: float, pilote: Callable) -> bool:
	var n: String = String(e[0])
	var x: Array = e[7]
	if n == NOM_STATION:
		if actif != null and x.size() >= 2 and int(x[1]) > actif.seq and (hote or float(x[0]) < 0.5):
			actif._voeu(float(x[0]) > 0.5, int(x[1]))
		return true
	if not n.ends_with(SUITE):
		return false
	var nl: String = n.trim_suffix(SUITE)
	if actif != null and pilote.call(nl):
		var lg: LigneRemontee = actif.domaine._ligne_nommee(nl)
		if lg != null:
			actif.de(lg).recevoir(x, float(e[3]), age)
	return true
