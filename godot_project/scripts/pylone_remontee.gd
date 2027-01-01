class_name PyloneRemontee
extends Node3D
## Pylône de télésiège / télécabine débrayable, paramétrable, à poser partout.
##
## Repère local : X en travers de la ligne (vers la voie MONTÉE si le sens de
## montée est « Droite »), Y vers le haut, −Z vers l'amont. Le câble passe à
## y = hauteur_cable(), aux deux extrémités de la traverse (x = ±voie/2).
##
## Ce qui est modélisé (d'après les photos de lignes Doppelmayr / Poma des
## années 1990-2020) : massif béton et platine, fût tubulaire conique en
## tronçons boulonnés, échelle à crinoline, palier sous la tête, traverse
## caisson, passerelles en caillebotis avec garde-corps, et à chaque bout la
## TÊTE DE LIGNE : balancier au nombre réel de galets — S support (le câble
## passe dessus), C compression (dessous), SC (les deux) —, portique de
## levage au-dessus, ramasse-câble à l'extérieur, plaque du numéro.
##
## `compo_montee` / `compo_descente` : liste de groupes [nombre, "S"|"C"|"SC"]
## dans l'ordre de la ligne (ex. Col des Vés « 2S+12C+2S » →
## [[2,"S"],[12,"C"],[2,"S"]]), comme les tableaux des reportages.

@export var hauteur: float = 12.0          # du sol au DESSUS de la traverse
@export var voie: float = 6.1              # entraxe des deux brins (m)
@export var numero: int = 1
@export var pente: float = 0.0             # pente moyenne du câble au pylône (rad, > 0 : monte vers −Z)
@export var style: String = "doppelmayr"   # doppelmayr | poma | fixe | teleski | gare
## Téléski : 0 = potence en T (les deux brins) ; 1 = montée seule ; −1 =
## descente seule (virage : les deux brins ont chacun leur potence).
var cote: int = 0
## Virage du brin montée (rad) et côté de la corde (±1 en x local) : galets
## horizontaux de ce côté-là.
var virage: float = 0.0
var cote_corde: float = 0.0
@export var sens_montee_droite: bool = true
var compo_montee: Array = [[8, "S"]]
var compo_descente: Array = [[8, "S"]]
var contre_entre: bool = false             # contre-galets entre les galets de support, au-dessus (contre_galets_entre)
## Déviation du câble au pylône (rad) : pente côté aval − pente côté amont
## (> 0 : ligne convexe, en support). Les paires de galets se posent sur
## l'arc du câble (tangentes et hauteurs) au lieu d'une ligne droite.
var deviation: float = 0.0
## Au moins 4 galets sous le câble et 4 au-dessus quand il y en a : un train de 2 n'existe
## pas (retour d'utilisateur, 02/11/2026 ; lignes concernées : remontees_domaine.gd). « SC » compte moitié de chaque côté, donc 8.
static func compo_mini(compo: Array) -> Array:
	var c: Array = []
	var dessous: int = 0
	var dessus: int = 0
	for g in compo:
		var n: int = int(g[0]) if g[0] != null else 2
		var nat: String = String(g[1])
		c.append([n, nat])
		dessous += n if nat == "S" else (n / 2 if nat == "SC" else 0)
		dessus += n if nat == "C" else (n / 2 if nat == "SC" else 0)
	for e in c:
		var nat: String = e[1]
		if nat == "S" and dessous > 0 and dessous < 4:
			e[0] += 4 - dessous
			dessous = 4
		elif nat == "C" and dessus > 0 and dessus < 4:
			e[0] += 4 - dessus
			dessus = 4
		elif nat == "SC" and ((dessous > 0 and dessous < 4) or (dessus > 0 and dessus < 4)):
			var plus: int = maxi(4 - dessous, 4 - dessus)
			e[0] += plus * 2
			dessous += plus
			dessus += plus
	return c


## Paires de galets mobiles (à garder hors de la fusion des maillages) ; par
## brin : [nœud, position de repos, rotation de repos, z galet aval, z galet amont, s]
var mobiles: Array = []
var _paires: Dictionary = {true: [], false: []}
## Par brin (true : montée) : le câble, comme pour caler(), posé par la ligne avant construire().
var cable_repos: Dictionary = {}
## Brin → Callable(z) : écart latéral du câble à l'axe de la tête (repère de la tête), pour les pylônes et batteries d'une
## ligne coudée, où le câble s'arrondit en plan sur le train ; les paires y sont décalées et tournées d'autant.
var cable_lat: Dictionary = {}
## Pylône de virage d'une ligne à axe coudé (« galets_inclines » du dessin) : angle (rad, autour de la ligne) dont chaque
## train se penche pour pousser le câble dans le sens de la résultante, virage en plan et cassure verticale composés
## (LigneRemontee._pencher_galets). Les galets tournent autour du câble : la gorge ne le quitte pas.
var penche: Dictionary = {}
## Batterie de nez portée par la gare elle-même : ni massif ni fût.
var sans_fut: bool = false
## Batterie de nez sans fût : dessous de la traverse de la gare qui la porte, au-dessus du câble (m).
var y_porteuse: float = 1.1


func penche_galets(montee: bool) -> float:
	return float(penche.get(montee, 0.0))


## Bascule de `phi` autour du câble, dans le repère d'une paire (le câble passe à `s`·dist sous ou sur son axe).
func _bascule(phi: float, s: float) -> Transform3D:
	var c: Vector3 = Vector3(0, -s * (r_galet + R_CABLE + 0.11), 0)
	return Transform3D(Basis.IDENTITY, c) * Transform3D(Basis(Vector3.BACK, phi), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c)

const Matelas: GDScript = preload("res://scripts/matelas_pylone.gd")
const VirageTkd: GDScript = preload("res://scripts/virage_tkd.gd")
const R_GALET: float = 0.21                # Ø 420 mm, la norme des débrayables
const PAS_GALET: float = 0.52              # entraxe de deux galets d'un même balancier
const R_CABLE: float = 0.0235              # Ø 47 mm (Tufs)
const DESSUS_TRAVERSE_CABLE: float = 0.95  # du dessus de la traverse à l'axe du câble
const DESSUS_TRAVERSE_COMPRESSION: float = -0.35  # compression seule : le câble passe sous les galets, à hauteur de tête
const RETRAIT_TRAVERSE: float = 0.45       # bout de la traverse en dedans du câble
const H_PORTIQUE: float = 1.55             # poutre du portique au-dessus du câble
## Le pied est sur une piste : posé par la ligne avant construire().
var matelas: bool = false
## Modèle des retours photo d'un utilisateur (07/11/2026), pour les TCD, TSD et TSF : fût continu à
## embase raidie, échelle étroite à paliers, second étage de passerelles sous les trains relié par un cadre en
## trapèze ; rien au-dessus de la potence de tête (retour d'utilisateur, 07/11/2026 : « ya pas de haubanage ni de mât »).
var modele_2026: bool = false
## Télécabines : traverse remontée au pivot du train support — à 0,95 m,
## elle était à hauteur du toit et les cabines passaient au travers
## (retour d'utilisateur, 22/10/2026).
const DESSUS_TRAVERSE_CABINE: float = 0.62
var dessus_traverse: float = DESSUS_TRAVERSE_CABLE


var _construit: bool = false
## Fût incliné sur les fortes pentes, tête perpendiculaire au fût ; le massif, posé au sol,
## s'incline avec le fût ; le câble reste au même endroit. Règle ESTIMÉE sur une seule vue de côté (arête d'une ligne
## Garaventa, 3 pylônes : fût ≈ 0,8 à 1 × pente locale du câble) ; étendue à toutes les
## lignes à fût tubulaire, sans mesure sur les autres constructeurs.
const INCLI_FACTEUR: float = 0.9
const INCLI_MAX: float = deg_to_rad(25.0)
var inclinaison: float = 0.0      # rad ; > 0 : pied côté amont (−Z), tête côté aval
var pied: Vector3 = Vector3.ZERO  # pied du fût, au sol, dans le repère du pylône
var _n: Node3D = null             # conteneur des pièces en cours de pose
var _y_pied: float = 0.0          # pied du fût dans le repère du mât (y de la tête inchangé)
var _xf_tete: Transform3D = Transform3D.IDENTITY


static func inclinaison_pour(p_pente: float) -> float:
	return clampf(p_pente * INCLI_FACTEUR, -INCLI_MAX, INCLI_MAX)


## Construit à l'entrée dans l'arbre seulement si personne ne l'a fait : un
## appel explicite à construire() juste après add_child() le refaisait (tout
## en double, et des pièces effacées restaient dans les listes).
## La ligne le construit elle-même, après l'avoir posé : pas de construction à l'entrée dans l'arbre (sur le fil
## principal, chaque pylône de ligne était construit deux fois — 3,4 ms de perdues par pylône, relevé du 07/11/2026).
var construit_par_la_ligne: bool = false
## Funitel (deux tracteurs par voie, cabine au milieu) : écart des deux câbles d'une voie (m ; 0 : monocâble). Quatre
## trains de galets, chacun pendu du côté EXTÉRIEUR de son câble (la suspente de la cabine passe entre les deux) à une
## traverse qui passe au-dessus des deux voies (retour d'utilisateur du 11/12/2026 : « le pylône passe par-dessus les
## deux lignes pour aller attraper la ligne extérieure »). Cotes ESTIMÉES.
var ecart_funitel: float = 0.0
var _dx_train: float = 0.0           # décalage du train posé (funitel), en x
var _ext_train: float = 0.0          # côté de sa suspente (funitel ; 0 : extérieur de la voie)
const H_TRAVERSE_FUNITEL: float = 2.1        # de l'axe des câbles au milieu de la traverse haute
const X_SUSPENTE_FUNITEL: float = 0.40       # de l'axe d'un câble à sa suspente
## Funitel : fiche de dessin du pylône (réglage de ligne « dessin_pylones », PyloneFunitel.fiche) ; vide : formes communes.
var dessin: Dictionary = {}
const Funitel: GDScript = preload("res://scripts/pylone_funitel.gd")
## Grand pylône à cadres (PyloneCadres) : sol sous un point (x, z) du repère du pylône, galets fixes [centre, sens, brin]
## dessinés d'un bloc, et leur angle.
var sol_local: Callable = func(_x: float, _z: float) -> float: return 0.0
var roues_fixes: Array = []
var angle_roues: float = 0.0
var r_galet: float = R_GALET
const Cadres: GDScript = preload("res://scripts/pylone_cadres.gd")


func _ready() -> void:
	if not _construit and not construit_par_la_ligne:
		construire()


func hauteur_cable() -> float:
	return hauteur + dessus_traverse


## Position (locale) de l'axe du câble au droit du pylône, côté montée ou descente.
func point_cable(montee: bool) -> Vector3:
	return Vector3(_x_brin(montee), hauteur_cable(), 0.0)


func _x_brin(montee: bool) -> float:
	var s: float = 1.0 if montee == sens_montee_droite else -1.0
	return s * voie * 0.5


func construire() -> void:
	for f in _debut_construction():
		(f as Callable).call()


## construire() en phases, `pause` attendue entre deux (construction sur le fil principal : 3 à 7 ms par pylône
## d'un seul bloc, relevé du 07/11/2026).
func construire_par_tranches(pause: Callable) -> void:
	for f in _debut_construction():
		(f as Callable).call()
		await pause.call()


## Vide le pylône et pose ce qui est immédiat (téléski, nez de gare) ; pour un pylône de ligne, rend les
## phases qui restent à appeler dans l'ordre.
var _trains: Array = []     # (construction en phases) trains posés, en attente de leur structure


func _debut_construction() -> Array:
	_construit = true
	_tsd = false
	_trains.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_n = self
	mobiles.clear()
	_paires = {true: [], false: []}
	if style == "teleski":
		_construire_teleski()
		return []
	if ecart_funitel > 0.0 and style != "gare" and Cadres.forme(dessin):
		return Cadres.phases(self)
	if ecart_funitel > 0.0:
		return _phases_funitel()
	if style == "gare":
		# batterie de galets au nez d'une gare : le câble y passe de
		# l'horizontale de la gare à la pente de la ligne (retour d'utilisateur,
		# 22/10/2026 : « un angle entre la gare et le câble, et pas de
		# galets pour changer la pente »)
		# pylône de nez : comme en ligne, un fût central et une traverse qui
		# porte les deux trains (avant : un poteau sous chaque train, dans le
		# passage des sièges — retour d'utilisateur, 24/10/2026)
		# (compression comprise : sans poteau, ses galets restaient en lévitation au-dessus du sol)
		if not sans_fut:
			_massif(0.40)
			RemonteeKit.cylindre(self, 0.36, 0.32, hauteur - 0.4, Transform3D(Basis.IDENTITY, Vector3(0, (hauteur - 0.4) * 0.5, 0)), "peinture_gris", 18)
			RemonteeKit.boite_en(self, Vector3(voie + 0.55, 0.40, 0.42), Vector3(0, hauteur - 0.20, 0), "peinture_gris")
		for montee in [true, false]:
			_train(montee)
		return []
	if not PyloneTripode.forme(dessin).is_empty():
		return PyloneTripode.phases(self)
	# (modèle 3D acheté, s'il est là : _phases_tsd)
	_tsd = not sans_modele and Modeles3D.existe(MODELE_TSD)
	if _tsd:
		return _phases_tsd()
	var h: float = hauteur
	var r1: float = 0.40                              # rayon en tête
	var r0: float = r1 + 0.06 + h * 0.004             # tronçons plus gros vers le pied
	if modele_2026:
		# fût plus mince, à peine conique (photos)
		r1 = 0.34
		r0 = r1 + 0.03 + h * 0.002
	var y_tete: float = h - 0.75                      # dessous de la chaise de tête
	var base: Basis = Basis(Vector3.RIGHT, inclinaison)
	var haut: Vector3 = Vector3(0, h, 0)
	_xf_tete = Transform3D(base, haut - base * haut)
	_y_pied = h - pied.distance_to(haut) if inclinaison != 0.0 else 0.0
	var socle: Node3D = Node3D.new()
	socle.name = "Socle"
	socle.transform = Transform3D(base, pied)
	add_child(socle)
	var mat: Node3D = Node3D.new()
	mat.name = "Mat"
	mat.transform = _xf_tete
	add_child(mat)
	return [
		func() -> void:
			_n = socle
			_massif(r0)
			if matelas:
				# sur la piste : matelas de protection autour du pied
				Matelas.poser(_n, Vector3(0, 0.2, 0), r0 + 0.20, 2.4, "matelas_piste")
			_n = mat
			_fut(r0, r1, y_tete),
		func() -> void:
			_n = mat
			_echelle(r0, r1, y_tete),
		func() -> void:
			_n = mat
			_chaise_et_traverse(r1, y_tete),
		func() -> void:
			_n = self
			_trains.append(_train_galets(true)),
		func() -> void:
			_n = self
			_trains.append(_train_galets(false)),
		func() -> void:
			for t in _trains:
				_n = self
				_train_structure(t)
			_trains.clear(),
		func() -> void:
			_n = mat
			_portique()
			_plaques(r0, r1, y_tete)
			_n = self,
	]


## Massif béton affleurant, platine et tiges d'ancrage.
func _massif(r0: float) -> void:
	# En ligne, le béton descend plus bas : sur un dévers, un coin du massif se décolle du sol
	# (1,09 m au pire, mesuré sur toutes les lignes) ; la part enterrée ne se voit pas.
	var prof: float = 0.55 if style == "gare" else 1.75
	RemonteeKit.boite_en(_n, Vector3(2.0, 0.25 + prof, 2.0), Vector3(0, (0.25 - prof) * 0.5, 0), "beton")
	RemonteeKit.cylindre(_n, r0 + 0.28, r0 + 0.28, 0.06, Transform3D(Basis.IDENTITY, Vector3(0, 0.28, 0)), "galva_pylone", 28)
	for k in range(12):
		var a: float = TAU * (k + 0.5) / 12.0
		var q: Vector3 = Vector3(cos(a) * (r0 + 0.18), 0.34, sin(a) * (r0 + 0.18))
		RemonteeKit.cylindre(_n, 0.022, 0.022, 0.14, Transform3D(Basis.IDENTITY, q), "galva_patine", 6)
		RemonteeKit.cylindre(_n, 0.038, 0.038, 0.035, Transform3D(Basis.IDENTITY, q + Vector3(0, -0.02, 0)), "galva_patine", 6)
		# goussets de pied entre les tiges
		if k % 3 == 0:
			var d: Vector3 = Vector3(cos(a), 0, sin(a))
			RemonteeKit.poutre(_n, d * (r0 + 0.10) + Vector3(0, 0.31, 0), d * (r0 + 0.07) + Vector3(0, 0.75, 0), 0.02, 0.20,
				"galva_pylone", d)


## Fût tubulaire galvanisé : manchon conique au pied, tronçons de ~6 m d'un diamètre chacun, plus gros vers le bas,
## reliés par une couronne boulonnée et un court chanfrein.
func _fut(r0: float, r1: float, y_tete: float) -> void:
	var y0: float = _y_pied + 0.31
	if modele_2026:
		# un seul tube légèrement conique, sans couronnes ; embase à raidisseurs triangulaires
		RemonteeKit.cylindre(_n, r0, r1, y_tete - y0, Transform3D(Basis.IDENTITY, Vector3(0, (y0 + y_tete) * 0.5, 0)), "galva_pylone", 24)
		for k in range(8):
			var a: float = TAU * (k + 0.5) / 8.0
			var d: Vector3 = Vector3(cos(a), 0, sin(a))
			RemonteeKit.poutre(_n, d * (r0 + 0.16) + Vector3(0, y0 + 0.02, 0), d * (r0 - 0.01) + Vector3(0, y0 + 0.62, 0), 0.025, 0.24, "galva_pylone", d)
		return
	var manchon: float = minf(1.6, (y_tete - y0) * 0.25)
	RemonteeKit.cylindre(_n, r0 + 0.10, r0, manchon, Transform3D(Basis.IDENTITY, Vector3(0, y0 + manchon * 0.5, 0)), "galva_pylone", 24)
	var y1: float = y0 + manchon
	var n: int = maxi(1, int(ceil((y_tete - y1) / 6.0)))
	for i in range(n):
		var ya: float = y1 + (y_tete - y1) * float(i) / n
		var yb: float = y1 + (y_tete - y1) * float(i + 1) / n
		var r: float = lerpf(r0, r1, float(i) / maxf(n - 1, 1))
		var r_bas: float = lerpf(r0, r1, float(i - 1) / maxf(n - 1, 1)) if i > 0 else r
		var ch: float = 0.18 if i > 0 else 0.0
		if ch > 0.0:
			RemonteeKit.cylindre(_n, r_bas, r, ch, Transform3D(Basis.IDENTITY, Vector3(0, ya + ch * 0.5, 0)), "galva_pylone", 24)
		RemonteeKit.cylindre(_n, r, r, yb - ya - ch, Transform3D(Basis.IDENTITY, Vector3(0, (ya + ch + yb) * 0.5, 0)), "galva_pylone", 24)
		RemonteeKit.cylindre(_n, r_bas + 0.035, r_bas + 0.035, 0.09, Transform3D(Basis.IDENTITY, Vector3(0, ya, 0)), "acier", 24)


## Échelle droite à montants (pas de crinoline sur les lignes récentes : un
## rail antichute), sur pattes boulonnées au fût, côté aval.
## Échelle praticable (bouton GRIMPER, déchaussé) : bas et haut, repère du pylône, et sa face (+Z du mât).
var a_echelle: bool = false
var echelle_bas: Vector3 = Vector3.ZERO
var echelle_haut: Vector3 = Vector3.ZERO
var echelle_face: float = 1.0                # côté du grimpeur : +1 aval, −1 amont


## Point de l'échelle, ou de son prolongement vers le pied du mât (fût incliné), à l'altitude y.
func echelle_a_hauteur(y: float) -> Vector3:
	var b: Vector3 = global_transform * echelle_bas
	var u: Vector3 = (global_transform * echelle_haut) - b
	return b + u * minf((y - b.y) / maxf(u.y, 0.01), 0.0)


func _echelle(r0: float, r1: float, y_tete: float) -> void:
	var y0: float = _y_pied + 1.9
	var y1: float = hauteur - 0.05
	var zr := func(y: float) -> float:
		return lerpf(r0, r1, clampf((y - _y_pied - 0.31) / (y_tete - _y_pied - 0.31), 0.0, 1.0)) + 0.24
	a_echelle = true
	echelle_bas = _xf_tete * Vector3(0, y0, zr.call(y0))
	echelle_haut = _xf_tete * Vector3(0, y1, zr.call(y1))
	var lx: float = 0.15 if modele_2026 else 0.21
	for sx in [-lx, lx]:
		RemonteeKit.poutre(_n, Vector3(sx, y0, zr.call(y0)), Vector3(sx, y1, zr.call(y1)), 0.06, 0.012, "galva_pylone", Vector3.BACK)
	var y: float = y0 + 0.14
	while y < y1 - 0.1:
		RemonteeKit.barre(_n, Vector3(-lx, y, zr.call(y)), Vector3(lx, y, zr.call(y)), 0.013, "galva_pylone", 6)
		y += 0.28
	if modele_2026:
		# paliers de repos tous les 6 m : plateau ajouré sur le côté de l'échelle, garde-corps en arceau
		var yq: float = y0 + 6.0
		while yq < y_tete - 2.0:
			var zq: float = zr.call(yq)
			_passerelle(Vector3(0.48, yq, zq - 0.05), Vector3(0.6, 0.0, 0.55))
			RemonteeKit.barre(_n, Vector3(0.78, yq, zq - 0.32), Vector3(0.78, yq + 1.0, zq - 0.32), 0.018, "galva_pylone", 6)
			RemonteeKit.barre(_n, Vector3(0.78, yq + 1.0, zq - 0.32), Vector3(0.78, yq + 1.0, zq + 0.22), 0.018, "galva_pylone", 6)
			RemonteeKit.barre(_n, Vector3(0.78, yq, zq + 0.22), Vector3(0.78, yq + 1.0, zq + 0.22), 0.018, "galva_pylone", 6)
			yq += 6.0
	# rail antichute au milieu
	RemonteeKit.poutre(_n, Vector3(0, y0, zr.call(y0) + 0.01), Vector3(0, y1, zr.call(y1) + 0.01), 0.035, 0.02, "galva_patine", Vector3.BACK)
	# pattes de fixation tous les 1,5 m
	var yp: float = y0 + 0.4
	while yp < y_tete:
		var rr: float = zr.call(yp) - 0.24
		for sx in [-0.21, 0.21]:
			RemonteeKit.poutre(_n, Vector3(sx * 0.6, yp, rr - 0.02), Vector3(sx, yp, zr.call(yp)), 0.04, 0.012, "galva_pylone")
		yp += 1.5


## Chaise de tête (caisson sur le fût) et traverse : deux poutres en I
## parallèles jusqu'au droit des câbles, caillebotis de part et d'autre,
## garde-corps en arceaux.
func _chaise_et_traverse(r1: float, y_tete: float) -> void:
	var h: float = hauteur
	# chaise cylindrique en haut du fût, sous la traverse
	RemonteeKit.cylindre(_n, r1 + 0.04, r1 + 0.04, 0.09, Transform3D(Basis.IDENTITY, Vector3(0, y_tete, 0)), "acier", 24)
	RemonteeKit.cylindre(_n, r1 + 0.02, r1 + 0.02, h - 0.40 - y_tete, Transform3D(Basis.IDENTITY, Vector3(0, (y_tete + h - 0.40) * 0.5, 0)), "galva_pylone", 24)
	# la traverse s'arrête en dedans des câbles : les trains de galets
	# pendent en porte-à-faux au-delà de ses bouts, sous leur console (photo
	# Commons « Laterns-Gapfohl … pylons », vue dans l'axe ; retour d'utilisateur,
	# 25/10/2026 : « les galets sont à l'extérieur des pylônes »)
	var xe: float = voie * 0.5 - RETRAIT_TRAVERSE
	# traverse en caisson, renforts en biseau de la chaise jusqu'au milieu de chaque bras
	RemonteeKit.boite_en(_n, Vector3(2.0 * xe, 0.42, 0.62), Vector3(0, h - 0.21, 0), "galva_pylone")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(_n, Vector3(0.03, 0.46, 0.90), Vector3(sx * (xe + 0.015), h - 0.21, 0), "galva_pylone")
		RemonteeKit.poutre(_n, Vector3(sx * r1 * 0.6, y_tete + 0.10, 0), Vector3(sx * xe * 0.62, h - 0.42, 0), 0.50, 0.12, "galva_pylone", Vector3.UP)
	# caillebotis : bande centrale de part et d'autre de la traverse
	# (modèle 2026, compression : la traverse est au niveau des galets, sans garde-corps — trois étages de
	# garde-corps faisaient une cage autour du train ; on y travaille depuis le caillebotis sous le train)
	var rambardes: bool = not (modele_2026 and dessus_traverse < 0.0)
	for sz in [-1.0, 1.0]:
		_passerelle(Vector3(0, h + 0.02, sz * 0.80), Vector3(2.0 * xe - 1.2, 0.0, 0.72))
		if rambardes:
			_rambarde(Vector3(-xe + 0.6, h + 0.02, sz * 1.14), Vector3(xe - 0.6, h + 0.02, sz * 1.14))
	# garde-corps refermé aux deux bouts, échelle courte du caisson à la traverse (photos)
	for sx in [-1.0, 1.0]:
		if rambardes:
			_rambarde(Vector3(sx * (xe - 0.6), h + 0.02, -1.14), Vector3(sx * (xe - 0.6), h + 0.02, 1.14))
	for sx in [-0.17, 0.17]:
		RemonteeKit.barre(_n, Vector3(sx, y_tete, r1 + 0.05), Vector3(sx, h + 1.05, 1.18), 0.016, "galva_pylone", 6)


## Portique de levage sur toute la largeur : poutre haute au-dessus des câbles, deux jambes obliques jusqu'à la
## traverse, échelle au centre et plaque de numéro au milieu de la poutre.
func _portique() -> void:
	var xe: float = voie * 0.5 - RETRAIT_TRAVERSE
	var xb: float = voie * 0.5 + 0.25
	var yb: float = hauteur_cable() + H_PORTIQUE
	var h: float = hauteur
	RemonteeKit.poutre(_n, Vector3(-xb, yb, 0), Vector3(xb, yb, 0), 0.24, 0.20, "galva_pylone")
	for sx in [-1.0, 1.0]:
		RemonteeKit.poutre(_n, Vector3(sx * xe * 0.62, h, 0), Vector3(sx * xb * 0.84, yb - 0.08, 0), 0.14, 0.14, "galva_pylone", Vector3.BACK)
		RemonteeKit.barre(_n, Vector3(sx * 0.21, h, 0.33), Vector3(sx * 0.21, yb, 0.12), 0.022, "galva_pylone", 6)
	var y: float = h + 0.25
	while y < yb - 0.1:
		var z: float = lerpf(0.33, 0.12, (y - h) / (yb - h))
		RemonteeKit.barre(_n, Vector3(-0.21, y, z), Vector3(0.21, y, z), 0.012, "galva_pylone", 5)
		y += 0.30
	RemonteeKit.boite_en(_n, Vector3(0.44, 0.28, 0.02), Vector3(0, yb + 0.24, 0.0), "blanc_plaque")
	# (texte figé, calculé sur le fil de construction : un Label3D y renvoyait sa mise en forme au fil principal)
	var lab: MeshInstance3D = RemonteeKit.texte_fige(_n, "%02d" % numero, 90, 0.0024, Color(0.05, 0.05, 0.05))
	lab.position = Vector3(0, yb + 0.24, 0.012)
	lab.name = "NumeroPortique"


## Passerelle ajourée, à plat, dans le sens le plus long de `taille` : deux longerons et des
## barreaux. Une plaque pleine se voyait de loin comme un rectangle gris à côté des galets.
func _passerelle(c: Vector3, taille: Vector3) -> void:
	var sens_x: bool = taille.x >= taille.z
	var lo: float = taille.x if sens_x else taille.z
	var la: float = taille.z if sens_x else taille.x
	for k in [-0.5, 0.5]:
		var q: Vector3 = c + (Vector3(0, 0, k * la) if sens_x else Vector3(k * la, 0, 0))
		RemonteeKit.boite_en(_n, Vector3(lo, 0.05, 0.04) if sens_x else Vector3(0.04, 0.05, lo), q, "galva_pylone")
	var n: int = maxi(2, int(lo / 0.45))
	for i in range(n + 1):
		var u: float = (float(i) / n - 0.5) * lo
		var q2: Vector3 = c + (Vector3(u, 0, 0) if sens_x else Vector3(0, 0, u))
		RemonteeKit.boite_en(_n, Vector3(0.03, 0.03, la) if sens_x else Vector3(la, 0.03, 0.03), q2, "caillebotis")


## Poutre en I de a à b (âme verticale).
func _poutre_i(a: Vector3, b: Vector3, ht: float, larg: float) -> void:
	var m: String = "galva_pylone"
	RemonteeKit.poutre(_n, a + Vector3(0, ht * 0.5, 0), b + Vector3(0, ht * 0.5, 0), larg, 0.022, m)
	RemonteeKit.poutre(_n, a - Vector3(0, ht * 0.5, 0), b - Vector3(0, ht * 0.5, 0), larg, 0.022, m)
	RemonteeKit.poutre(_n, a, b, 0.016, ht, m)


## Garde-corps : montants, lisse haute et sous-lisse, arceaux aux bouts.
func _rambarde(a: Vector3, b: Vector3, ht: float = 1.05) -> void:
	var l: float = a.distance_to(b)
	var n: int = maxi(1, int(ceil(l / 1.1)))
	for k in range(n + 1):
		var p: Vector3 = a.lerp(b, float(k) / n)
		RemonteeKit.barre(_n, p, p + Vector3(0, ht, 0), 0.02, "galva_pylone", 6)
	RemonteeKit.barre(_n, a + Vector3(0, ht, 0), b + Vector3(0, ht, 0), 0.024, "galva_pylone", 8)
	RemonteeKit.barre(_n, a + Vector3(0, ht * 0.52, 0), b + Vector3(0, ht * 0.52, 0), 0.018, "galva_pylone", 6)
	# plinthe dans le sens de la rambarde (posée toujours en X, elle dépassait en travers des trains de galets)
	var en_x: bool = absf(b.x - a.x) >= absf(b.z - a.z)
	RemonteeKit.boite_en(_n, Vector3(l, 0.10, 0.01) if en_x else Vector3(0.01, 0.10, l), (a + b) * 0.5 + Vector3(0, 0.07, 0), "galva_pylone")


## Train de galets d'un brin, au nombre réel (groupes [n, "S"|"C"|"SC"]) :
## galets par paires entre deux flasques boulonnées sur les axes ; les
## paires s'articulent sur des palonniers, puis sur la poutre maîtresse qui
## pivote sur sa console (support : sous le câble, posée sur la traverse ;
## compression : au-dessus, pendue au portique). Ramasse-câbles le long, à
## l'extérieur ; portique de levage au-dessus ; caillebotis autour.
func _train(montee: bool) -> void:
	_train_structure(_train_galets(montee))


## Première moitié de _train (les paires de galets, posées sur le câble : le plus long) ; rend ce qu'il faut à
## _train_structure.
func _train_galets(montee: bool) -> Array:
	var x: float = _x_brin(montee) + _dx_train
	var compo: Array = compo_montee if montee else compo_descente
	var tete: Node3D = Node3D.new()
	tete.name = "TeteMontee" if montee else "TeteDescente"
	tete.position = Vector3(x, hauteur_cable(), 0)
	tete.rotation.x = pente
	add_child(tete)
	var dessous: Array = []     # z des galets sous le câble (support)
	var dessus: Array = []      # au-dessus (compression)
	var n_pos: int = 0
	for g in compo:
		var nat: String = String(g[1])
		var n: int = int(g[0]) if g[0] != null else 2
		n_pos += 0 if contre_entre and nat == "C" and compo.size() > 1 else n if nat != "SC" else n / 2
	var L: float = maxf(1, n_pos - 1) * PAS_GALET
	var z: float = L * 0.5
	for g in compo:
		var nat: String = String(g[1])
		var n: int = int(g[0]) if g[0] != null else 2
		if contre_entre and nat == "C" and not dessous.is_empty():
			dessus = contre_galets_entre(n, dessous)
			continue
		for k in range(n if nat != "SC" else n / 2):
			if nat in ["S", "SC"]:
				dessous.append(z)
			if nat in ["C", "SC"]:
				dessus.append(z)
			z -= PAS_GALET
	var dy: float = R_GALET + R_CABLE
	var ext: float = _ext_train if _ext_train != 0.0 else (signf(x) if x != 0.0 else 1.0)    # extérieur de la voie
	for liste in [[dessous, -1.0], [dessus, 1.0]]:
		var zs: Array = liste[0]
		var s: float = liste[1]
		if zs.is_empty():
			continue
		var y_axe: float = s * dy
		# paires de galets : chacune pivote sur son axe de palonnier, posée
		# sur l'arc du câble (courbure κ = déviation / longueur du train)
		var kappa: float = deviation / maxf(L, 0.5)
		var pivots: Array = []
		var k2: int = 0
		while k2 < zs.size():
			var za: float = zs[k2]
			var zb: float = zs[mini(k2 + 1, zs.size() - 1)]
			# (contre-galets entre les supports : en face de creux voisins, ou de part et d'autre du milieu)
			var seul: bool = s > 0.0 and absf(za - zb) > PAS_GALET * (2.1 if contre_entre else 1.5)
			if seul:
				zb = za
			var zp: float = (za + zb) * 0.5
			var piv: Node3D = Node3D.new()
			piv.name = "Paire%s%d" % ["S" if s < 0.0 else "C", k2 / 2]
			var base_pos: Vector3 = Vector3(0, y_axe + s * 0.11 - kappa * zp * zp * 0.5, zp)
			var base_rot: float = kappa * zp
			# posée sur le câble lui-même quand la ligne le donne (les têtes sont penchées, et les deux
			# brins n'ont pas la même chaînette : l'arc ci-dessus s'en écartait jusqu'à 20 cm)
			var cable_brin: Callable = cable_repos.get(montee, Callable())
			if cable_brin.is_valid():
				var pose: Array = _pose_paire(tete.rotation.x, zp, s, cable_brin, absf(za - zb) * 0.5)
				base_pos = pose[0]
				base_rot = pose[1]
			var lat: Callable = cable_lat.get(montee, Callable())
			if lat.is_valid():
				base_pos.x = float(lat.call(zp))
				piv.rotation.y = atan((float(lat.call(zp + 0.1)) - float(lat.call(zp - 0.1))) / 0.2)
			piv.position = base_pos
			piv.rotation.x = base_rot
			tete.add_child(piv)
			var phi: float = penche_galets(montee)
			# même écartement, même sens : même maillage, partagé (MeshMerge.poser_partage)
			var cle_p: String = "paire|%.1f|%.3f|%d|%.0f|%d" % [s, zb - za, int(modele_2026), ext, int(contre_entre)]
			if phi != 0.0:
				cle_p += "|%.4f" % phi
				piv.set_meta("penche", phi)
			if not MeshMerge.poser_partage(piv, cle_p):
				RemonteeKit.galet(piv, Vector3(0, -s * 0.11, za - zp), R_GALET, 0.10, "moyeu", "garniture", modele_2026)
				if zb != za:
					RemonteeKit.galet(piv, Vector3(0, -s * 0.11, zb - zp), R_GALET, 0.10, "moyeu", "garniture", modele_2026)
				if modele_2026:
					_flasques_2026(piv, s, za - zp, zb - zp, "galva_sombre")
				else:
					# flasques de part et d'autre des joues (comme les fourches du funiculaire)
					var fy: float = RollerMesh.FLASQUE_Y * R_GALET / RollerMesh.R_BANDE
					for sx in [-fy, fy]:
						RemonteeKit.poutre(piv, Vector3(sx, -s * 0.11, za - zp + 0.14), Vector3(sx, -s * 0.11, zb - zp - 0.14), 0.016, 0.13, "galva_patine")
				# ramasse-câbles : plaque échancrée à l'extérieur, entre les galets, portée par la paire, son sommet SOUS le
				# bord du galet (posée sur la tête, qui ne suit pas le câble, elle dépassait et la pince l'aurait arrachée —
				# retour d'essai du 03/12/2026)
				# (pas au-dessus du câble de 1974 : ses pinces y passent)
				if zb != za and not (contre_entre and s > 0.0):
					RemonteeKit.boite_en(piv, Vector3(0.012, 0.26, 0.10), Vector3(ext * 0.15, -s * 0.11 + s * 0.06, 0.0), "galva_patine")
					RemonteeKit.boite_en(piv, Vector3(0.10, 0.012, 0.10), Vector3(ext * 0.20, -s * 0.11 - s * 0.07, 0.0), "galva_patine")
				RemonteeKit.cylindre(piv, 0.035, 0.035, 0.26, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), "acier_noir", 8)
				if phi != 0.0:
					for q in piv.get_children():
						(q as Node3D).transform = _bascule(phi, s) * (q as Node3D).transform
			mobiles.append(piv)
			(_paires[montee] as Array).append([piv, base_pos, base_rot, za, zb, s])
			pivots.append(zp)
			k2 += 1 if seul else 2
		var porte_tr: Node3D = tete
		if penche_galets(montee) != 0.0:
			porte_tr = Node3D.new()                # (palonniers et détails : penchés avec leurs galets)
			porte_tr.name = "Penche"
			porte_tr.rotation.z = penche_galets(montee)
			tete.add_child(porte_tr)
		if ecart_funitel > 0.0 and style != "gare":
			_piv_funitel[s] = _palonniers_funitel(tete, (_paires[montee] as Array).slice(-pivots.size()), s, ext)
		elif s > 0.0 and contre_entre and not dessous.is_empty():
			_bras_contre_galets(porte_tr, pivots, y_axe, ext)
		else:
			_palonniers(porte_tr, pivots, y_axe, s)
		if modele_2026 and s > 0.0:
			_details_compression(porte_tr, zs, y_axe, s, ext, (_paires[montee] as Array).slice(-pivots.size()))
	return [x, tete, dessous, dessus, dy, ext, L]


## Funitel : en ligne, fût central jusqu'à une traverse haute au-dessus des quatre câbles ; au nez d'une gare,
## portique à deux jambes hors des voies. Quatre trains, chacun pendu à sa suspente.
func _phases_funitel() -> Array:
	var h: float = hauteur
	var yc: float = hauteur_cable()
	var yb: float = yc + H_TRAVERSE_FUNITEL
	var xb: float = voie * 0.5 + ecart_funitel * 0.5 + X_SUSPENTE_FUNITEL + 0.45
	var base: Basis = Basis(Vector3.RIGHT, inclinaison)
	var haut: Vector3 = Vector3(0, h, 0)
	_xf_tete = Transform3D(base, haut - base * haut)
	_y_pied = h - pied.distance_to(haut) if inclinaison != 0.0 else 0.0
	var mat: Node3D = Node3D.new()
	mat.name = "Mat"
	mat.transform = _xf_tete
	add_child(mat)
	var phases: Array = []
	phases.append(func() -> void:
		if style == "gare":
			# portique : deux jambes hors des voies, du sol à la traverse
			for sx in [-1.0, 1.0]:
				RemonteeKit.boite_en(self, Vector3(1.2, 0.5, 1.2), Vector3(sx * xb, 0.0, 0), "beton")
				RemonteeKit.boite_en(self, Vector3(0.45, yb, 0.45), Vector3(sx * xb, yb * 0.5, 0), "galva_pylone")
		elif not dessin.is_empty() and String(dessin["forme"]) != "portique":
			if bool(dessin["matelas"]):
				Matelas.poser(mat, Vector3(0, _y_pied + 0.2, 0), float(dessin["rayon"]) + 0.45, 2.2, "matelas_piste")
			Funitel.fut(mat, dessin, _y_pied, yb - 0.15, yc, voie)
		elif yb <= H_PORTIQUE_FUNITEL or not dessin.is_empty():
			_n = mat
			_portique_bas_funitel(xb, yb)
			_n = self
		else:
			_n = mat
			_tour_funitel(yb)
			_n = self)
	phases.append(func() -> void:
		_n = mat if style != "gare" else self
		if style == "gare":
			# traverse en caisson
			RemonteeKit.boite_en(_n, Vector3(2.0 * xb + 0.5, 0.70, 0.75), Vector3(0, yb, 0), "galva_pylone")
		elif not dessin.is_empty():
			Funitel.traverse(_n, dessin, xb, yb)
		else:
			_traverse_treillis_funitel(xb, yb)
		# passerelle et garde-corps sur la traverse
		for sz in ([-1.0, 1.0] if dessin.is_empty() or style == "gare" else []):
			_passerelle(Vector3(0, yb + 0.37, sz * 0.75), Vector3(2.0 * xb, 0.0, 0.70))
			_rambarde(Vector3(-xb, yb + 0.37, sz * 1.10), Vector3(xb, yb + 0.37, sz * 1.10))
		_n = self)
	for montee in [true, false]:
		for k in [-1.0, 1.0]:
			phases.append(func() -> void:
				_n = self
				var x_voie: float = _x_brin(montee)
				# côté extérieur du câble par rapport au milieu de sa voie (la cabine pend entre les deux)
				_dx_train = k * ecart_funitel * 0.5
				_ext_train = k
				var c: Array = _train_galets(montee)
				_dx_train = 0.0
				_ext_train = 0.0
				_structure_funitel(c, x_voie, yb))
	return phases


## Pylônes de ligne des funitels (photos de l'utilisateur, Val Thorens, 14/12/2026) : bas, un portique à quatre jambes
## tubulaires (deux cadres, jambes extérieures droites, jambes intérieures en V depuis le milieu) ; haut, une tour à
## quatre membrures tubulaires entretoisées en croix. En tête, une large poutre en treillis à passerelle. Cotes ESTIMÉES.
const H_PORTIQUE_FUNITEL: float = 18.0       # (m) traverse plus basse : portique ; au-dessus : tour
const R_JAMBE_FUNITEL: float = 0.28


## Acier d'un pylône de funitel : celui de sa fiche s'il est galvanisé, sinon le galvanisé commun.
func _acier_funitel() -> String:
	var m: String = String(dessin.get("matiere", ""))
	return m if m.begins_with("galva") else "galva_pylone"


func _portique_bas_funitel(xb: float, yb: float) -> void:
	var y0: float = _y_pied
	var yt: float = yb - 0.55                 # dessous de la membrure basse de la traverse
	var xo: float = xb - 0.35
	var xi: float = minf(xb * 0.42, voie * 0.5 - 1.6)     # (jambes en V hors du gabarit des cabines)
	for sz in [-1.0, 1.0]:
		var z: float = sz * 1.25
		for sx in [-1.0, 1.0]:
			# jambe extérieure, à peine inclinée vers le dedans ; jambe intérieure en V depuis le milieu
			RemonteeKit.boite_en(_n, Vector3(1.3, 0.6, 1.3), Vector3(sx * (xo + 0.25), y0 + 0.05, z), "beton")
			RemonteeKit.barre(_n, Vector3(sx * (xo + 0.25), y0 + 0.3, z), Vector3(sx * xo, yt, z), R_JAMBE_FUNITEL, _acier_funitel(), 12)
			RemonteeKit.boite_en(_n, Vector3(1.1, 0.6, 1.1), Vector3(sx * 1.0, y0 + 0.05, z), "beton")
			RemonteeKit.barre(_n, Vector3(sx * 1.0, y0 + 0.3, z), Vector3(sx * xi, yt, z), R_JAMBE_FUNITEL * 0.9, _acier_funitel(), 12)
		# entretoise à mi-hauteur, d'une jambe extérieure à l'autre
		var ym: float = lerpf(y0, yt, 0.55)
		# (sous le plancher des cabines, balancement compris ; pas de tube sur un pylône trop bas pour lui)
		ym = minf(ym, hauteur_cable() - 4.6)
		if ym < y0 + 0.8:
			continue
		RemonteeKit.barre(_n, Vector3(-xo - 0.1, ym, z), Vector3(xo + 0.1, ym, z), 0.11, _acier_funitel(), 8)
	# liaisons entre les deux cadres, en tête et à mi-hauteur
	for sx in [-1.0, 1.0]:
		for x in [sx * xo, sx * xi]:
			RemonteeKit.barre(_n, Vector3(x, yt - 0.3, -1.25), Vector3(x, yt - 0.3, 1.25), 0.10, _acier_funitel(), 8)
	# (entre les deux voies : à côté de la jambe intérieure, elle est dans le passage des cabines)
	_echelle_funitel(y0, yt, 0.0)


func _tour_funitel(yb: float) -> void:
	var y0: float = _y_pied
	var yt: float = yb - 0.55
	var h: float = yt - y0
	var a0: float = 1.1 + h * 0.035           # demi-largeur au pied (en travers)
	var a1: float = 0.75                      # en tête
	var b0: float = 0.9 + h * 0.025           # demi-profondeur au pied (le long de la ligne)
	var b1: float = 0.65
	var coin := func(sx: float, sz: float, t: float) -> Vector3:
		return Vector3(sx * lerpf(a0, a1, t), lerpf(y0 + 0.3, yt, t), sz * lerpf(b0, b1, t))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(_n, Vector3(1.2, 0.6, 1.2), Vector3(sx * a0, y0 + 0.05, sz * b0), "beton")
			RemonteeKit.barre(_n, coin.call(sx, sz, 0.0), coin.call(sx, sz, 1.0), R_JAMBE_FUNITEL, "galva_pylone", 12)
	# panneaux : ceinture horizontale et croix de Saint-André sur les quatre faces
	var n: int = maxi(2, int(round(h / 4.5)))
	for i in range(n + 1):
		var t: float = float(i) / n
		for f in [[1.0, 1.0, -1.0, 1.0], [1.0, -1.0, -1.0, -1.0], [1.0, 1.0, 1.0, -1.0], [-1.0, 1.0, -1.0, -1.0]]:
			var pa: Vector3 = coin.call(f[0], f[1], t)
			var pb: Vector3 = coin.call(f[2], f[3], t)
			if i > 0:
				RemonteeKit.barre(_n, pa, pb, 0.09, "galva_pylone", 8)
			if i < n:
				var t2: float = float(i + 1) / n
				RemonteeKit.barre(_n, pa, coin.call(f[2], f[3], t2), 0.07, "galva_pylone", 6)
				RemonteeKit.barre(_n, pb, coin.call(f[0], f[1], t2), 0.07, "galva_pylone", 6)
	_echelle_funitel(y0, yt, 0.0)


## Échelle de service, au milieu du pylône, côté +z (de la base à la traverse).
func _echelle_funitel(y0: float, yt: float, x: float) -> void:
	for sx in [-0.22, 0.22]:
		RemonteeKit.boite_en(_n, Vector3(0.05, yt - y0, 0.05), Vector3(x + sx, (y0 + yt) * 0.5, 1.45), _acier_funitel())
	var k: int = int((yt - y0) / 0.3)
	for i in range(1, k):
		RemonteeKit.boite_en(_n, Vector3(0.44, 0.03, 0.03), Vector3(x, y0 + i * 0.3, 1.45), _acier_funitel())


## Traverse haute en treillis : deux poutres (z = ±0,55), membrures haute et basse, montants et diagonales.
func _traverse_treillis_funitel(xb: float, yb: float) -> void:
	var L: float = 2.0 * xb + 0.5
	var yh: float = yb + 0.25
	var ybas: float = yb - 0.55
	var n: int = maxi(4, int(round(L / 1.6)))
	for sz in [-1.0, 1.0]:
		var z: float = sz * 0.55
		RemonteeKit.boite_en(_n, Vector3(L, 0.22, 0.22), Vector3(0, yh, z), _acier_funitel())
		RemonteeKit.boite_en(_n, Vector3(L, 0.24, 0.24), Vector3(0, ybas, z), _acier_funitel())
		for i in range(n + 1):
			var x: float = -L * 0.5 + L * float(i) / n
			RemonteeKit.boite_en(_n, Vector3(0.10, yh - ybas, 0.10), Vector3(x, (yh + ybas) * 0.5, z), _acier_funitel())
			if i < n:
				var x2: float = -L * 0.5 + L * float(i + 1) / n
				var montant: bool = (i < n / 2)
				RemonteeKit.barre(_n, Vector3(x if montant else x2, ybas, z), Vector3(x2 if montant else x, yh, z), 0.05, _acier_funitel(), 6)
	# entretoises entre les deux poutres
	for i in range(0, n + 1, 2):
		var x: float = -L * 0.5 + L * float(i) / n
		RemonteeKit.boite_en(_n, Vector3(0.10, 0.10, 1.10), Vector3(x, ybas, 0), _acier_funitel())


## Suspente d'un train de funitel : montant de la traverse haute jusque sous le train (côté extérieur du câble), bras
## jusqu'au pivot de la poutre maîtresse, sous le câble (support) ou au-dessus (compression).
func _structure_funitel(c: Array, _x_voie: float, yb: float) -> void:
	var tete: Node3D = c[1]
	var dessous: Array = c[2]
	var dessus: Array = c[3]
	var dy: float = c[4]
	var ext: float = c[5]
	var L: float = c[6]
	var xs: float = ext * X_SUSPENTE_FUNITEL
	var y_haut: float = yb - hauteur_cable() - 0.30          # dessous de la traverse, repère de la tête
	var p_s: float = float(_piv_funitel.get(-1.0, -dy - 0.36)) if style != "gare" else -dy - 0.36
	var p_c: float = float(_piv_funitel.get(1.0, dy + 0.36)) if style != "gare" else dy + 0.36
	var y_bas: float = p_s if not dessous.is_empty() else p_c
	RemonteeKit.boite_en(tete, Vector3(0.24, y_haut - y_bas + 0.20, 0.34), Vector3(xs, (y_haut + y_bas) * 0.5, 0), _acier_funitel())
	for y_piv in ([p_s] if not dessous.is_empty() else []) + ([p_c] if not dessus.is_empty() else []):
		RemonteeKit.poutre(tete, Vector3(xs, y_piv, 0), Vector3(-ext * 0.05, y_piv, 0), 0.24, 0.30, _acier_funitel(), Vector3.UP)
		RemonteeKit.cylindre(tete, 0.07, 0.07, 0.28, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(ext * 0.07, y_piv, 0)), "acier_noir", 12)
	if not dessin.is_empty() and style != "gare":
		Funitel.balcon(tete, dessin, ext, signf(_x_voie) == signf(ext), L, y_haut)
	# poutre maîtresse le long du train, des deux côtés du pivot (long train : courbe, elle s'arrête aux palonniers du milieu)
	RemonteeKit.boite_en(tete, Vector3(0.10, 0.22, maxf(1.2, L + 0.4) if L < 5.0 else L * 0.55), Vector3(xs * 0.5, y_bas, 0), _acier_funitel())


## Seconde moitié de _train : console, suspente, passerelles et garde-corps.
func _train_structure(c: Array) -> void:
	var x: float = c[0]
	var tete: Node3D = c[1]
	var dessous: Array = c[2]
	var dessus: Array = c[3]
	var dy: float = c[4]
	var ext: float = c[5]
	var L: float = c[6]
	# console : de la traverse au pivot de la poutre maîtresse (support)
	var y_trav: float = hauteur - hauteur_cable()           # dessus de traverse, repère de la tête
	var x_cons: float = -ext * (RETRAIT_TRAVERSE - 0.11)
	var pen: Basis = Basis(Vector3.BACK, penche_galets(signf(x) == signf(_x_brin(true))))
	if sans_fut:
		y_trav = y_porteuse                              # (pendue à la charpente de la gare, au-dessus du câble)
	if _tsd:
		# (tête du modèle : consoles jusqu'au pivot du bout de sa traverse)
		var P: Vector3 = tete.transform.affine_inverse() * (_xf_tete * _tsd_bras(tete, _y_h_tsd))
		y_trav = P.y
		x_cons = P.x
	if not dessous.is_empty():
		# console en équerre : montant au bout de la traverse (côté intérieur),
		# bras jusqu'au pivot sous le câble
		var y_piv: float = -dy - 0.36
		var xc: float = x_cons
		RemonteeKit.boite_en(tete, Vector3(0.22, absf(y_trav - y_piv) + 0.10, 0.30), Vector3(xc, (y_trav + y_piv) * 0.5, 0), "galva_pylone")
		RemonteeKit.poutre(tete, Vector3(xc, y_piv, 0), pen * Vector3(ext * 0.05, y_piv, 0), 0.24, 0.30, "galva_pylone", Vector3.UP)
		if not sans_fut:
			RemonteeKit.poutre(tete, Vector3(xc, y_trav + 0.05, 0), pen * Vector3(-ext * 0.05, y_piv - 0.10, 0), 0.10, 0.20, "galva_pylone")
		RemonteeKit.cylindre(tete, 0.07, 0.07, 0.36, Transform3D(pen * Basis(Vector3.FORWARD, PI * 0.5), pen * Vector3(0, y_piv, 0)), "acier_noir", 12)
	var demi: float = maxf(0.7, L * 0.5 + 0.25)
	# (batterie de nez de gare, compression comprise : accrochée comme en ligne — avant, une suspente qui montait au-dessus
	# du câble jusqu'à un portique inexistant, et le poteau s'arrêtait sous le câble ; retour d'essai PWA du 01/12/2026 :
	# « le support des galets départ est trop bas et ne sert à rien »)
	if not dessus.is_empty():
		# train de compression accroché comme le train porteur, depuis le bout de la traverse : montant qui monte au
		# pivot au-dessus du câble, bras jusqu'à l'axe (retour d'essai PC du 29/11/2026 : « les galets de compression,
		# toi tu les accroches depuis le haut de la potence alors que non, ils sont accrochés depuis le même endroit
		# que les galets porteurs » — avant, suspente depuis le portique de levage)
		var y_pc: float = dy + 0.36
		var xc2: float = x_cons
		RemonteeKit.boite_en(tete, Vector3(0.22, absf(y_pc - y_trav) + 0.10, 0.30), Vector3(xc2, (y_trav + y_pc) * 0.5, 0), "galva_pylone")
		RemonteeKit.poutre(tete, Vector3(xc2, y_pc, 0), pen * Vector3(ext * 0.05, y_pc, 0), 0.24, 0.30, "galva_pylone", Vector3.UP)
		RemonteeKit.poutre(tete, Vector3(xc2, y_trav - 0.05, 0), pen * Vector3(-ext * 0.05, y_pc + 0.10, 0), 0.10, 0.20, "galva_pylone")
		RemonteeKit.cylindre(tete, 0.07, 0.07, 0.36, Transform3D(pen * Basis(Vector3.FORWARD, PI * 0.5), pen * Vector3(0, y_pc, 0)), "acier_noir", 12)
	if style == "gare":
		return
	_passerelle_train(tete, dessous, dessus, dy, ext, L, y_trav)
	_n = self


## Passerelle de service d'un train, côté intérieur (vers le fût), dans le repère de la tête (elle suit la pente du
## train) : EXACTEMENT la longueur du train (du bord du premier galet au bord du dernier) et AU NIVEAU des galets — dessus
## du caillebotis au bas des galets porteurs, ou juste sous le câble pour un train de compression seul —, garde-corps
## du côté intérieur et aux deux bouts, deux suspentes jusqu'à la traverse (retour d'utilisateur du 22/12/2026, iPad,
## télécabine de Lognan, d'après ses photos de pylônes de télécabine : avant, 0,6 m plus longue que le train et posée sur
## la traverse ; sur le modèle acheté, celles du modèle, 7 m de long et 1,45 m sous le câble, au niveau du toit des
## cabines). Largeur 0,75 m et jeu de 0,22 m aux galets : ESTIMÉS sur les photos.
func _passerelle_train(tete: Node3D, dessous: Array, dessus: Array, dy: float, ext: float, L: float, y_trav: float) -> void:
	var lc: float = maxf(L, 0.0) + 2.0 * R_GALET
	var y_p: float = -(dy + R_GALET) if not dessous.is_empty() else -0.25
	# tête du modèle : caillebotis sous la traverse, qui est au niveau du train (photos), garde-corps interrompu devant elle
	var sous: bool = _tsd and not dessous.is_empty() and dessus.is_empty()
	if sous:
		y_p = minf(y_p, y_trav - 0.02 * _k_tsd - 0.06)
	var xo: float = -ext * 0.22                  # bord côté galets
	var xi: float = -ext * 0.97                  # bord côté fût
	var nv: Node3D = _n
	_n = tete
	_passerelle(Vector3((xo + xi) * 0.5, y_p, 0), Vector3(absf(xi - xo), 0.0, lc))
	var z_t: float = 0.46 * _k_tsd               # demi-longueur de la traverse, le long du câble
	if not sous:
		_rambarde(Vector3(xi, y_p, -lc * 0.5), Vector3(xi, y_p, lc * 0.5), 1.0)
	elif lc * 0.5 > z_t + 0.25:
		for sz in [-1.0, 1.0]:
			_rambarde(Vector3(xi, y_p, sz * z_t), Vector3(xi, y_p, sz * lc * 0.5), 1.0)
	for sz in [-1.0, 1.0]:
		_rambarde(Vector3(xi, y_p, sz * lc * 0.5), Vector3(-ext * 0.40, y_p, sz * lc * 0.5), 1.0)
	# suspentes : du bord intérieur à la traverse (dessous de la traverse du modèle ; dessus de la traverse dessinée)
	var y_s: float = y_trav - (0.02 if _tsd else 0.0)
	for sz in [-1.0, 1.0]:
		RemonteeKit.boite_en(tete, Vector3(0.06, absf(y_s - y_p), 0.06), Vector3(xi + ext * 0.03, (y_s + y_p) * 0.5, sz * minf(0.35, lc * 0.4)), "galva_pylone")
	_n = nv


## Train de compression du modèle 2026 (photos d'un utilisateur, P1 devant la gare) : selle en V entre deux paires (la
## pince y passe), corne relevée à chaque bout du train, plaque rattrape-câble pendue sous le câble aux bouts.
func _details_compression(tete: Node3D, zs: Array, y_axe: float, s: float, ext: float, paires: Array) -> void:
	var z_haut: float = float(zs[0]) + R_GALET + 0.08
	var z_bas: float = float(zs[zs.size() - 1]) - R_GALET - 0.08
	var y_c: float = y_axe - s * (R_GALET + R_CABLE)          # axe du câble, repère de la tête
	# selles en V entre les paires
	# (écart de chaque paire à sa place théorique : elle est posée sur le câble, pas ces pièces)
	var ecart := func(k: int) -> float: return (paires[clampi(k, 0, paires.size() - 1)][1] as Vector3).y - (y_axe + s * 0.11)
	var y_c0: float = y_c
	for k in range(1, zs.size() - 1, 2):
		var zm: float = (float(zs[k]) + float(zs[k + 1])) * 0.5
		y_c = y_c0 + (float(ecart.call((k - 1) / 2)) + float(ecart.call((k + 1) / 2))) * 0.5
		for sz in [-1.0, 1.0]:
			RemonteeKit.poutre(tete, Vector3(0, y_c + s * 0.05, zm), Vector3(0, y_c + s * 0.24, zm + sz * 0.15), 0.10, 0.012, "galva_sombre", Vector3.RIGHT)
	for e in [[z_haut, 1.0], [z_bas, -1.0]]:
		var zb: float = e[0]
		var dz: float = e[1]
		y_c = y_c0 + float(ecart.call(0 if dz > 0.0 else paires.size() - 1))
		# corne relevée : la pince entre et sort du train sans accrocher
		RemonteeKit.poutre(tete, Vector3(0, y_c + s * 0.06, zb), Vector3(0, y_c + s * 0.42, zb + dz * 0.32), 0.12, 0.014, "galva_sombre", Vector3.RIGHT)
		# rattrape-câble : plaque pendue sous le câble, côté extérieur
		RemonteeKit.boite_en(tete, Vector3(0.012, 0.32, 0.34), Vector3(ext * 0.07, y_c - s * 0.20, zb - dz * 0.10), "galva_sombre")
		# (funitel : rien du côté de la cabine)
		var fu: bool = ecart_funitel > 0.0
		RemonteeKit.boite_en(tete, Vector3(0.07 if fu else 0.14, 0.012, 0.34), Vector3(ext * 0.035 if fu else 0.0, y_c - s * 0.36, zb - dz * 0.10), "galva_sombre")


## Palonniers d'un train de funitel, d'un étage à l'autre jusqu'au pivot du train : chacun joint les axes de ses deux enfants
## là où le câble les met (un long train est courbe). Rien ne dépasse de plus de 7 cm du câble du côté de la cabine : les
## mors et le cadre y passent. Rend la hauteur du pivot du train (repère de la tête).
var _piv_funitel: Dictionary = {}


func _palonniers_funitel(tete: Node3D, paires: Array, s: float, ext: float) -> float:
	var niv: Array = []
	for p in paires:
		niv.append(Vector2((p[1] as Vector3).z, (p[1] as Vector3).y))
	while niv.size() > 1:
		var suiv: Array = []
		for j in range(0, niv.size(), 2):
			if j + 1 >= niv.size():
				suiv.append(niv[j])
				continue
			var a: Vector2 = niv[j]
			var b: Vector2 = niv[j + 1]
			var m: Vector2 = (a + b) * 0.5 + Vector2(0.0, s * 0.13)
			for sx in [-0.055, 0.10]:
				for q in [a, b]:
					RemonteeKit.poutre(tete, Vector3(ext * sx, q.y, q.x), Vector3(ext * sx, m.y, m.x), 0.016, 0.15, _acier_funitel())
			RemonteeKit.cylindre(tete, 0.04, 0.04, 0.20, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(ext * 0.03, m.y, m.x)), "acier_noir", 8)
			suiv.append(m)
		niv = suiv
	var y0: float = (niv[0] as Vector2).y
	var y_piv: float = s * maxf(R_GALET + R_CABLE + 0.36, absf(y0) + 0.06)
	RemonteeKit.boite_en(tete, Vector3(0.14, absf(y_piv - y0) + 0.06, 0.24), Vector3(ext * 0.02, (y_piv + y0) * 0.5, (niv[0] as Vector2).x), _acier_funitel())
	return y_piv


## Palonniers au-dessus des paires (2, 4, 8 paires…), jusqu'à la poutre
## maîtresse ; `s` = −1 pour un train support (structure sous les axes), +1
## pour une compression (au-dessus). `niveaux` : z des pivots des paires.
func _palonniers(tete: Node3D, niveaux: Array, y_axe: float, s: float) -> void:
	var y: float = y_axe + s * 0.11
	while niveaux.size() > 1:
		var suivants: Array = []
		var j: int = 0
		y += s * 0.13
		while j < niveaux.size():
			var a: float = niveaux[j]
			var b: float = niveaux[mini(j + 1, niveaux.size() - 1)]
			for sx in [-0.10, 0.10]:
				RemonteeKit.poutre(tete, Vector3(sx, y - s * 0.06, a + 0.06), Vector3(sx, y - s * 0.06, b - 0.06), 0.016, 0.16, "galva_pylone")
			var zp2: float = (a + b) * 0.5
			RemonteeKit.cylindre(tete, 0.04, 0.04, 0.26, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, y, zp2)), "acier_noir", 8)
			suivants.append(zp2)
			j += 2
		niveaux = suivants
	var y_piv: float = s * (R_GALET + R_CABLE + 0.36)
	RemonteeKit.boite_en(tete, Vector3(0.20, absf(y_piv - y) + 0.06, 0.24), Vector3(0, (y_piv + y) * 0.5, niveaux[0]), "galva_pylone")


## Contre-galets d'un train de support (télécabine de 1974, photos) : chaque paire tenue par un bras court fixé au train, du côté du
## fût, hors du passage des pinces.
func _bras_contre_galets(tete: Node3D, pivots: Array, y_axe: float, ext: float) -> void:
	var x: float = -ext * 0.17
	for zc in pivots:
		var haut: Vector3 = Vector3(x, y_axe + 0.11, zc)
		var bas: Vector3 = Vector3(x, -y_axe - 0.05, zc)
		RemonteeKit.poutre(tete, bas, haut, 0.022, 0.13, "galva_pylone")
		RemonteeKit.barre(tete, haut, Vector3(-x * 0.7, haut.y, zc), 0.05, "acier_noir", 8)
		RemonteeKit.barre(tete, bas, Vector3(-x * 0.7, bas.y, bas.z), 0.05, "acier_noir", 8)


## Fiche « 6S / 2C » d'un pylône de cette époque : les contre-galets ne sont pas à la suite des autres mais au-dessus du câble,
## par paires, chacun en face du creux entre deux galets de support (photos P7 et P10 : deux contre-galets à 1 m l'un de
## l'autre). Rend leurs z ; `dessous` : ceux des supports. La répartition de quatre contre-galets est ESTIMÉE.
static func contre_galets_entre(n: int, dessous: Array) -> Array:
	var creux: Array = []
	for k in range(1, dessous.size()):
		creux.append((float(dessous[k - 1]) + float(dessous[k])) * 0.5)
	var m: int = creux.size()
	var r: Array = []
	if n % 2 == 1:
		r.append(creux[m / 2])
	for k in range(n / 2):
		var c: int = (m - 1) / 2 - 1 - k if n == 2 or n % 2 == 1 else k
		r.append(creux[maxi(c, 0)])
		r.append(creux[m - 1 - maxi(c, 0)])
	r.sort()
	r.reverse()
	return r


# --- passage d'une pince --------------------------------------------------------

## Surépaisseur de la pince sur le câble à la distance u de son centre : le
## corps (0,03 m) puis les gaines noires qui s'amincissent jusqu'à ZÉRO à
## leur bout — c'est ce qui fait monter (compression) ou descendre (support)
## les galets en douceur.
static func surepaisseur(u: float) -> float:
	var a: float = absf(u)
	if a < 0.31:
		return 0.03
	if a < 0.65:
		return 0.03 * (0.65 - a) / 0.34
	return 0.0


## Une pince passe à la position u (le long du train, +z vers l'aval) sur le
## brin montée ou descente : chaque paire se déplace et bascule selon la
## surépaisseur sous ses deux galets.
func passage(montee: bool, u: float) -> void:
	_hors_repos[montee] = true
	for e in _paires[montee]:
		var sgn: float = e[5]
		# (support : le câble et la pince passent DESSUS, rien ne pousse les galets — retour d'essai du 03/12/2026 ;
		# seuls ceux de compression, au-dessus du câble, sont soulevés par la pince)
		# (support : la paire suit quand même son calage sur le câble — sautée, elle restait figée tant qu'une pince
		# était à moins de 6 m, et le câble allégé décollait des galets ~2 s avant qu'ils ne le rejoignent d'un coup ;
		# retour d'utilisateur du 08/12/2026, TCD, TSF, TSD)
		var da: float = 0.0 if sgn < 0.0 else surepaisseur(float(e[3]) - u)
		var db: float = 0.0 if sgn < 0.0 else surepaisseur(float(e[4]) - u)
		# (paire déjà posée ainsi — le plus souvent au repos, la pince est loin :
		# rien à refaire ; un nouveau calage efface cet état)
		var etat: Vector2 = Vector2(da, db)
		if e.size() < 7:
			e.append(null)
		elif e[6] == etat:
			continue
		e[6] = etat
		var n: Node3D = e[0]
		var b: Array = _base_paire(e)
		n.position = (b[0] as Vector3) + Vector3(0, sgn * (da + db) * 0.5, 0)
		var dz: float = float(e[3]) - float(e[4])
		n.rotation.x = float(b[1]) - (sgn * (da - db) / dz if dz > 0.01 else 0.0)


## Plus de pince sur le brin : les paires reviennent au repos.
## (Rien à faire si elles y sont déjà et que le calage n'a pas bougé : la
## ligne appelle repos() à chaque image pour tous les pylônes calés.)
func repos(montee: bool) -> void:
	if not _hors_repos[montee]:
		return
	_hors_repos[montee] = false
	for e in _paires[montee]:
		var b: Array = _base_paire(e)
		(e[0] as Node3D).position = b[0]
		(e[0] as Node3D).rotation.x = b[1]
		if e.size() < 7:
			e.append(null)
		e[6] = Vector2.ZERO


## Paires d'un brin pas (ou plus) à leur position de repos : un passage, ou
## un nouveau calage, les en a écartées.
var _hors_repos: Dictionary = {true: true, false: true}


## Position et bascule d'une paire dont le pivot est au z `zp` de la tête, contre le câble. `cable` : recul
## horizontal le long de la ligne (+ vers l'aval) → hauteur du câble au-dessus de l'axe de la tête.
## La tête est penchée : son z n'est pas ce recul, l'écart valait le sinus de la pente sur tout le train.
func _pose_paire(pente_tete: float, zp: float, sgn: float, cable: Callable, demi: float) -> Array:
	var cp: float = cos(pente_tete)
	var sp: float = sin(pente_tete)
	var zw: float = zp * cp
	var yw: float = float(cable.call(zw))
	# point du câble dont le z, dans le repère de la tête, est celui de la paire
	for _i in range(3):
		zw = (zp + yw * sp) / maxf(cp, 0.2)
		yw = float(cable.call(zw))
	# la corde sous les deux galets de la paire : tous deux touchent, même sur un arc serré
	# (les galets sont à ± demi LE LONG de la paire : à l'horizontale, moins sur un câble raide)
	var e: float = maxf(demi, 0.05)
	var y1: float = float(cable.call(zw + e))
	var y2: float = float(cable.call(zw - e))
	for _j in range(2):
		var e2: float = maxf(demi, 0.05) * cos(atan2(y2 - y1, 2.0 * e))
		y1 = float(cable.call(zw + e2))
		y2 = float(cable.call(zw - e2))
		e = e2
	if demi > 0.05:
		yw = (y1 + y2) * 0.5
	var y_loc: float = yw * cp + zw * sp
	var pente_loc: float = atan2(y2 - y1, 2.0 * e) - pente_tete
	var dist: float = r_galet + R_CABLE + 0.11
	return [Vector3(0, y_loc + sgn * dist * cos(pente_loc), zp + sgn * dist * sin(pente_loc)), pente_loc]


## Près du point de vue seulement : la roue de la paire devient un nœud qui tourne (loin, elle est fusionnée et
## fixe, ses bras cachés par un disque). 16 à 30 roues par pylône, moins de 3 pylônes à la fois.
static var _maillage_roue: ArrayMesh = null
static var _maillage_roue_ligne: ArrayMesh = null


## Flasques d'une paire, modèle 2026 (photos du 07/11/2026) : deux tôles sombres hautes, décalées du côté
## opposé au câble (elles couvrent les axes, le bas des galets reste à nu), bouts effilés au-delà des axes.
func _flasques_2026(n: Node3D, s: float, z0: float, z1: float, m: String) -> void:
	var yc: float = -s * 0.11 + s * 0.07
	for sx in [-0.105, 0.105]:          # (écartées pour les galets de 18 cm, RollerMesh.DEMI_LARG_LIGNE)
		RemonteeKit.poutre(n, Vector3(sx, yc, z0), Vector3(sx, yc, z1), 0.016, 0.22, m)
		RemonteeKit.poutre(n, Vector3(sx, yc + s * 0.03, z0), Vector3(sx, yc + s * 0.03, z0 - 0.17), 0.016, 0.12, m)
		RemonteeKit.poutre(n, Vector3(sx, yc + s * 0.03, z1), Vector3(sx, yc + s * 0.03, z1 + 0.17), 0.016, 0.12, m)
var _roues: Array = []                     # [nœud, sens de rotation autour de l'axe du galet]


func roues_tournantes(actif: bool) -> void:
	if actif != _roues.is_empty():
		return
	Cadres.poser_roues(self, actif)
	if modele_2026 and _maillage_roue_ligne == null:
		_maillage_roue_ligne = RollerMesh.build_galet_ligne(true)
	elif not modele_2026 and _maillage_roue == null:
		_maillage_roue = RollerMesh.build_galet(true)
	var k: float = r_galet / RollerMesh.R_BANDE
	for montee in [true, false]:
		for e in _paires[montee]:
			var piv: Node3D = e[0]
			var s: float = e[5]
			var ancien: Node = piv.get_node_or_null("Roues")
			for c in piv.get_children():
				if c is MeshInstance3D:
					(c as MeshInstance3D).visible = not actif
			if not actif:
				if ancien != null:
					ancien.queue_free()
				continue
			var demi: float = (float(e[4]) - float(e[3])) * 0.5
			var n: Node3D = Node3D.new()
			n.name = "Roues"
			piv.add_child(n)
			if piv.has_meta("penche"):
				n.transform = _bascule(float(piv.get_meta("penche")), s)
			# le cadre de la paire, sans ses roues
			var cadre: Node3D = Node3D.new()
			n.add_child(cadre)
			if not MeshMerge.poser_partage(cadre, "cadre|%.1f|%.3f|%d" % [s, demi, int(modele_2026)]):
				if modele_2026:
					_flasques_2026(cadre, s, -demi, demi, "galva_sombre")
				else:
					var fy: float = RollerMesh.FLASQUE_Y * R_GALET / RollerMesh.R_BANDE
					for sx in [-fy, fy]:
						RemonteeKit.poutre(cadre, Vector3(sx, -s * 0.11, -demi + 0.14), Vector3(sx, -s * 0.11, demi - 0.14), 0.016, 0.13, "acier_noir", Vector3.RIGHT)
				RemonteeKit.cylindre(cadre, 0.035, 0.035, 0.26, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), "acier_noir", 10)
				MeshMerge.fusion_partagee(cadre, "Cadre")
			for dz in ([-demi, demi] if absf(demi) > 0.001 else [0.0]):
				var mi: MeshInstance3D = MeshInstance3D.new()
				mi.mesh = _maillage_roue_ligne if modele_2026 else _maillage_roue
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(k, k, k)), Vector3(0, -s * 0.11, dz))
				n.add_child(mi)
				# le câble file vers l'amont (−Z) sur le brin montant, et touche le haut d'une roue dessous, le bas
				# d'une roue dessus
				_roues.append([mi, s if montee else -s])
	if not actif:
		_roues.clear()


## Le câble a parcouru R·dphi.
func tourner_roues(dphi: float) -> void:
	if not roues_fixes.is_empty():
		Cadres.tourner(self, dphi)
	for r in _roues:
		(r[0] as Node3D).rotate_object_local(Vector3.UP, float(r[1]) * dphi)
	# poulies des TKD (retour d'utilisateur du 26/11/2026 : « les roues des pylônes des TKD ne tournent pas »)
	for p in _poulies_tkd:
		if is_instance_valid(p[0]):
			(p[0] as Node3D).rotate_object_local(Vector3.RIGHT, float(p[1]) * dphi * R_GALET / float(p[2]))
	# galets des trains de téléski (retour du 27/11/2026 : « aucune poulie de TKD ne tourne ») : axe = Y du maillage
	for g in _galets_tk:
		if is_instance_valid(g[0]):
			(g[0] as Node3D).rotate_object_local(Vector3.UP, float(g[1]) * dphi)


var _poulies_tkd: Array = []          # [roue, sens, rayon] des poulies de ligne d'un TKD (et de leurs galets détecteurs)
var _galets_tk: Array = []            # [galet, sens × R_GALET / r] des trains de galets des téléskis


## Paires calées sur le câble TEL QU'IL EST AFFICHÉ (flèche sous les
## véhicules, onde aux arrêts) : le câble rentrait dans les galets aux bouts
## des balanciers (retour d'utilisateur, 25/10/2026). `cable` : z local du
## train → hauteur du câble au-dessus de l'axe de la tête (repère du monde,
## m). Posé par la ligne, à chaque image près du point de vue.
var _cales: Dictionary = {}           # paire (Node3D) → [position, rotation]


func caler(montee: bool, cable: Callable) -> void:
	var tete: Node3D = get_node_or_null("TeteMontee" if montee else "TeteDescente")
	if tete == null:
		return
	for e in _paires[montee]:
		var n: Node3D = e[0]
		var pose: Array = _pose_paire(tete.rotation.x, (e[1] as Vector3).z, e[5], cable, absf(float(e[3]) - float(e[4])) * 0.5)
		_cales[n] = [Vector3((e[1] as Vector3).x, (pose[0] as Vector3).y, (pose[0] as Vector3).z), pose[1]]
		if e.size() >= 7:
			e[6] = null
	_hors_repos[montee] = true


## Calage venu du noyau C++ (LigneRemontee._caler_galets) : [y, z, pente] par paire, brin montant puis
## descendant, dans l'ordre de _paires ; même effet que caler().
func appliquer_calage(r: PackedFloat32Array) -> void:
	var o: int = 0
	for montee in [true, false]:
		var tete: Node3D = get_node_or_null("TeteMontee" if montee else "TeteDescente")
		if tete == null:
			o += 3 * _paires[montee].size()
			continue
		for e in _paires[montee]:
			if o + 2 >= r.size():
				return
			_cales[e[0]] = [Vector3((e[1] as Vector3).x, r[o], r[o + 1]), r[o + 2]]
			o += 3
			if e.size() >= 7:
				e[6] = null
		_hors_repos[montee] = true


func _base_paire(e: Array) -> Array:
	return _cales.get(e[0], [e[1], e[2]])


## Plaque bleue du numéro (comme sur les lignes Doppelmayr) et panneaux de
## consignes sous la tête, face aval.
func _plaques(_r0: float, r1: float, y_tete: float) -> void:
	# (en ligne : numéro et consignes posés par PanneauxRemontees, d'après la place du pylône et le côté de la montée)
	if construit_par_la_ligne and ecart_funitel <= 0.0:
		return
	var yp: float = y_tete - 1.0
	var z: float = r1 + 0.012
	RemonteeKit.boite_en(_n, Vector3(0.36, 0.30, 0.02), Vector3(0.42, yp, z - 0.06), "plaque_bleue")
	var lab: MeshInstance3D = RemonteeKit.texte_fige(_n, str(numero), 110, 0.0022, Color(1, 1, 1))
	lab.position = Vector3(0.42, yp, z - 0.045)
	lab.name = "Numero"


## Pylône de téléski en potence (photos Commons « Plan du Jeu POMA ») : fût
## tubulaire HORS de la trace, côté descente, bras horizontal au-dessus des
## deux brins avec sa jambe de force en triangle, trains de galets pendus
## sous le bras ; le câble roule sur les galets. Virage : potence d'un seul
## côté (cote ≠ 0). `hauteur` : du sol au dessus du bras.
var haut_fut: float = 0.0       # dessus du fût d'un téléski (repère du pylône)
var x_fut: float = 0.0          # position du fût (repère du pylône)
## Pylône en T (fût entre les deux brins, traverse des deux côtés) : téléskis
## autres que Poma (vidéos des Montets et du Col du Palet) ; sinon potence.
var en_t: bool = false
## Dernier pylône avant le départ d'un TKD : le train du brin retour est incliné (rad, autour de l'axe du câble)
## pour le rentrer vers la petite poulie motrice (LigneRemontee.decalage_descente).
var incline_descente: float = 0.0
## Pylône de TKD (photos du Chardonnet) : fût rond qui dépasse au-dessus du bras, bras en treillis, jambe de
## force, trains pendus sous le bras, mousse orange.
var tkd: bool = false
## TKD : brin retour plus haut que la montée au droit du pylône (m), et directions (repère du pylône) du câble
## de chaque brin en arrivant et en repartant [entrée, sortie], pour mettre chaque poulie dans le plan du câble.
var dy_retour: float = 0.0
var dirs_cable: Dictionary = {}
## Téléskis : roues de chaque brin et câble qui les enroule (PouliesTk.preparer), repère du pylône ; rayon du câble (m).
var appuis_tk: Dictionary = {}
var r_cable: float = 0.010
const DESSUS_BRAS_TELESKI: float = 0.75   # bras au-dessus du câble
## TKD dessiné d'après les photos du 15/12/2026 (LigneRemontee.tkd_dessin_2026) : détails du fût en plus.
var tkd_2026: bool = false


## Pylône de TKD d'après des photos prises sur place (15/12/2026) : fût galvanisé en sections emboîtées (bagues aux
## emboîtements), platine boulonnée sur le massif, échelle le long du fût, une passerelle grillagée sous chaque bras
## (entre le fût et la poulie, hors du chemin des perches). Le fût finit net : les deux crosses en demi-cercle posées dessus
## n'existent sur aucune photo (demande d'utilisateur du 30/12/2026, téléskis du Ferrand Sud et de la Dore 1). Cotes ESTIMÉES.
func _details_tkd_2026(h_fut: float) -> void:
	# sections emboîtées : la section du bas, plus grosse, recouvre le pied du fût ; bagues aux deux emboîtements
	RemonteeKit.cylindre(self, 0.20, 0.19, h_fut * 0.38, Transform3D(Basis.IDENTITY, Vector3(x_fut, h_fut * 0.19, 0)), "galva", 14)
	for f in [0.38, 0.70]:
		var r: float = lerpf(0.17, 0.13, f) + 0.04
		RemonteeKit.cylindre(self, r, r - 0.02, 0.22, Transform3D(Basis.IDENTITY, Vector3(x_fut, h_fut * f, 0)), "galva", 14)
	# platine boulonnée
	RemonteeKit.boite_en(self, Vector3(0.62, 0.05, 0.62), Vector3(x_fut, 0.175, 0), "galva")
	for k in range(8):
		var a: float = TAU * (k + 0.5) / 8.0
		RemonteeKit.cylindre(self, 0.025, 0.025, 0.09, Transform3D(Basis.IDENTITY, Vector3(x_fut + cos(a) * 0.26, 0.22, sin(a) * 0.26)), "acier", 6)
	# échelle côté amont du fût (−z), de 2 m jusqu'au-dessus de la plus haute passerelle
	var y_haut: float = 2.6
	for mt in [true, false]:
		if (cote == 0 or mt == (cote == 1)) and genre_poulie_tkd(mt) != "":
			y_haut = maxf(y_haut, _y_centre_poulie_tkd(mt) - 1.0 + 1.1)
	for dx in [-0.19, 0.19]:
		RemonteeKit.barre(self, Vector3(x_fut + dx, 2.0, -0.32), Vector3(x_fut + dx, y_haut, -0.32), 0.018, "galva", 5)
	var y: float = 2.2
	while y < y_haut - 0.1:
		RemonteeKit.barre(self, Vector3(x_fut - 0.19, y, -0.32), Vector3(x_fut + 0.19, y, -0.32), 0.013, "galva", 4)
		y += 0.30
	for yf in [2.4, (2.0 + y_haut) * 0.5, y_haut - 0.3]:
		RemonteeKit.barre(self, Vector3(x_fut, yf, -0.15), Vector3(x_fut, yf, -0.32), 0.02, "galva", 4)
	# passerelles grillagées, une par poulie, garde-corps sur trois côtés
	for mt in [true, false]:
		if (cote != 0 and mt != (cote == 1)) or genre_poulie_tkd(mt) == "":
			continue
		var xb: float = _x_brin(mt)
		var s: float = signf(xb - x_fut) if absf(xb - x_fut) > 0.01 else 1.0
		var x1: float = xb - s * 0.45
		if absf(x1 - x_fut) < 0.5:
			continue
		var yp: float = _y_centre_poulie_tkd(mt) - 1.0
		var xm: float = (x_fut + x1) * 0.5
		var lx: float = absf(x1 - x_fut)
		RemonteeKit.boite_en(self, Vector3(lx, 0.04, 0.9), Vector3(xm, yp, 0), "caillebotis")
		RemonteeKit.boite_en(self, Vector3(lx, 0.08, 0.06), Vector3(xm, yp - 0.06, 0.45), "galva")
		RemonteeKit.boite_en(self, Vector3(lx, 0.08, 0.06), Vector3(xm, yp - 0.06, -0.45), "galva")
		RemonteeKit.poutre(self, Vector3(x_fut, yp - 0.9, 0), Vector3(lerpf(x_fut, x1, 0.75), yp - 0.08, 0), 0.06, 0.06, "galva")
		for z in [-0.45, 0.45]:
			RemonteeKit.barre(self, Vector3(x_fut + s * 0.2, yp + 1.0, z), Vector3(x1, yp + 1.0, z), 0.018, "galva", 5)
			RemonteeKit.barre(self, Vector3(x1, yp, z), Vector3(x1, yp + 1.0, z), 0.018, "galva", 5)
		RemonteeKit.barre(self, Vector3(x1, yp + 1.0, -0.45), Vector3(x1, yp + 1.0, 0.45), 0.018, "galva", 5)


const BRAS_TKD: float = 0.45      # hauteur du treillis du bras des TKD (membrure basse sous le dessus)


## Bras en treillis d'un pylône de TKD : membrures haute et basse en tubes carrés, montants aux bouts et
## au droit de chaque brin, diagonales en zigzag, jambe de force du fût au bras.
func _bras_treillis_tkd(h: float, bout: float, xs: Array) -> void:
	var m: String = "galva"
	var x0: float = x_fut + signf(bout - x_fut) * 0.15
	var yb: float = h - BRAS_TKD
	RemonteeKit.poutre(self, Vector3(x0, h - 0.04, 0), Vector3(bout, h - 0.04, 0), 0.08, 0.08, m)
	RemonteeKit.poutre(self, Vector3(x0, yb, 0), Vector3(bout, yb, 0), 0.08, 0.08, m)
	var montants: Array = [x0, bout]
	for x in xs:
		montants.append(float(x) - signf(float(x) - x_fut) * 0.12)
	montants.sort()
	for k in range(montants.size()):
		var xm: float = montants[k]
		RemonteeKit.poutre(self, Vector3(xm, yb, 0), Vector3(xm, h - 0.04, 0), 0.06, 0.06, m)
		if k > 0:
			var xp: float = montants[k - 1]
			if absf(xm - xp) > 0.3:
				var haut_gauche: bool = k % 2 == 0
				RemonteeKit.barre(self, Vector3(xp, yb if haut_gauche else h - 0.04, 0), Vector3(xm, h - 0.04 if haut_gauche else yb, 0), 0.025, m, 5)
	# jambe de force : du fût, 1,4 m sous le bras, aux deux tiers du bras
	var xj: float = lerpf(x_fut, bout, 0.92)
	RemonteeKit.poutre(self, Vector3(x_fut + signf(bout - x_fut) * 0.14, yb - 1.4, 0), Vector3(xj, yb, 0), 0.07, 0.07, m)
	# platines de fixation au fût
	for y in [yb, h - 0.04]:
		RemonteeKit.boite_en(self, Vector3(0.32, 0.14, 0.30), Vector3(x_fut, y, 0), m)


## Poulies de ligne des TKD (remontees-mecaniques.net, « Le téléski à perches découplables » : « le diamètre de la poulie
## est de l'ordre de 1 m » au pylône support ; en support-compression, la poulie de compression est la plus petite).
const R_POULIE_PYL_TKD: float = 0.50
const R_POULIE_COMP_TKD: float = 0.40


## Du centre d'une grande poulie à l'axe du câble posé au fond de sa gorge.
func _r_axe_cable(R: float) -> float:
	return R + LigneRemontee.PouliesTk.FOND_TKD + r_cable


static func r_poulie_tkd(compression: bool) -> float:
	return R_POULIE_COMP_TKD if compression else R_POULIE_PYL_TKD


## TKD : rien que de grandes poulies, jamais les petits galets des téléskis (retour d'utilisateur du 27/11/2026 :
## « les TKD n'ont pas les petits galets des TKE sur les pylônes, que des grosses poulies »). Le coude du câble
## décide comme aux trains : sommet → poulie porteuse sous le câble ("S"), creux → poulie de compression dessus
## ("C") ; le brin retour passe libre au-dessus d'un petit creux, sans poulie (""), et n'est tenu par une compression que là où
## il monterait trop haut (LigneRemontee.HAUT_RETOUR_LIBRE, 30/12/2026 ; jamais auparavant).
var retour_libre: bool = false


func genre_poulie_tkd(montee: bool) -> String:
	if not montee and retour_libre:
		return ""
	if dirs_cable.has(montee):
		var di: Vector3 = dirs_cable[montee][0]
		var do_: Vector3 = dirs_cable[montee][1]
		var q_av: float = di.y / di.z if absf(di.z) > 1e-4 else 0.0
		var q_am: float = do_.y / do_.z if absf(do_.z) > 1e-4 else 0.0
		if q_av > q_am + 1e-4:
			return "C"
	return "S"


## Brin d'un TKD posé sur une poulie porteuse (le câble dessus : guides de perche).
func _poulie_tkd_porteuse(montee: bool) -> bool:
	return genre_poulie_tkd(montee) == "S" and not virage_tkd.has(montee)


## Grande poulie de pylône d'un TKD sous le câble (point d'appui `c`), dans le plan vertical de la ligne,
## inclinée de `tilt` autour du câble (rentrée du brin retour au premier pylône) ; chape jusqu'au bras en `y_bras`.
func _grande_poulie_tkd(c: Vector3, tilt: float, y_bras: float, montee: bool = true) -> void:
	var R: float = R_POULIE_PYL_TKD
	var n: Node3D = Node3D.new()
	n.name = "PoulieTKD"
	n.transform = Transform3D(Basis(Vector3.BACK, tilt), c)
	add_child(n)
	var o: Vector3 = Vector3(0, -_r_axe_cable(R), 0)          # centre : le câble repose au fond de la gorge
	_monture_poulie_tkd(n, o, y_bras, montee)


## Poulie de pylône d'un TKD sous le point d'appui `c` : son axe est perpendiculaire au câble qui arrive (`e`)
## et à celui qui repart (`s`), son centre du côté où le câble tourne, à R sous la gorge ; le câble l'enroule
## sur l'angle de sa déviation, tangent des deux côtés.
func _poulie_tkd_dans_le_plan(c: Vector3, e: Vector3, s: Vector3, y_bras: float, montee: bool = true, dessus: bool = false) -> void:
	var R: float = r_poulie_tkd(dessus)
	var ra: float = _r_axe_cable(R)
	if appuis_tk.has(montee):
		# roue calculée avec le tracé du câble (PouliesTk) : le câble est au fond de sa gorge, tangent des deux côtés
		var q: Array = appuis_tk[montee]["roues"][0]
		var y_r: Vector3 = -(q[1] as Vector3)
		var x_r: Vector3 = (q[2] as Vector3).cross(q[1]).normalized()
		var nr: Node3D = Node3D.new()
		nr.name = "PoulieTKD"
		nr.transform = Transform3D(Basis(x_r, y_r, x_r.cross(y_r).normalized()), (q[0] as Vector3) + y_r * ra)
		add_child(nr)
		_sortie_tkd = nr.transform.basis.inverse() * (s.normalized() if montee else -e.normalized())
		_monture_poulie_tkd(nr, Vector3(0, -ra, 0), y_bras, montee, not dessus)
		_sortie_tkd = Vector3.ZERO
		return
	e = e.normalized()
	s = s.normalized()
	var axe: Vector3 = e.cross(s)
	var vers_centre: Vector3 = s - e
	if axe.length() < 1e-4 or vers_centre.length() < 1e-4:
		axe = Vector3.RIGHT
		vers_centre = Vector3.DOWN
	axe = axe.normalized()
	vers_centre = (vers_centre - axe * vers_centre.dot(axe)).normalized()
	# (compression : centre au-dessus du câble, support : dessous — même si le coude est à peine marqué)
	# (coude à l'envers : le câble ne fait qu'y reposer — creux sur une poulie porteuse, retour du 1er pylône aval de
	# la Combe Folle. Le plan tiré de e × s y penchait l'axe de 26° du mauvais côté : « la dernière poulie […] est
	# inclinée du mauvais côté », 28/11/2026. Plan du câble et de la verticale, penché seulement de son coude latéral,
	# vers l'intérieur.)
	if (vers_centre.y > 0.0) != dessus:
		var t: Vector3 = (e + s).normalized()
		var dn: Vector3 = Vector3.UP if dessus else Vector3.DOWN
		dn = (dn - t * t.dot(dn)).normalized()
		var lat: Vector3 = t.cross(Vector3.UP).normalized()
		vers_centre = (dn + lat * lat.dot(s - e)).normalized()
		axe = t.cross(vers_centre).normalized()
	# repère de la poulie : X = axe, Y = du centre vers le point d'appui
	var yv: Vector3 = -vers_centre
	var zv: Vector3 = axe.cross(yv).normalized()
	var n: Node3D = Node3D.new()
	n.name = "PoulieTKD"
	n.transform = Transform3D(Basis(axe, yv, zv), c)
	add_child(n)
	# sortie du câble (repère de la poulie) : il file vers l'amont au brin montant (s), vers l'aval au retour (−e)
	_sortie_tkd = n.transform.basis.inverse() * (s if montee else -e)
	_monture_poulie_tkd(n, Vector3(0, -ra, 0), y_bras, montee, not dessus)
	_sortie_tkd = Vector3.ZERO


## Hauteur (repère du pylône) du centre de la poulie du brin : R sous le câble en support, au-dessus en compression.
func _y_centre_poulie_tkd(montee: bool) -> float:
	var yc: float = hauteur - DESSUS_BRAS_TELESKI + (0.0 if montee else dy_retour)
	var comp: bool = genre_poulie_tkd(montee) == "C"
	return yc + _r_axe_cable(r_poulie_tkd(comp)) * (1.0 if comp else -1.0)


## Poulie de ligne d'un TKD et sa monture (retour d'utilisateur du 26/11/2026 : « la roue est reliée au pylône par
## une potence et un axe horizontal, pas un mécanisme qui ressemble à une roue de puits ; pour passer les pylônes, des
## guides écartent la perche à l'extérieur de la roue, sinon ça ne marche pas ») : roue à flasque plein garnie de
## caoutchouc, en porte-à-faux sur un axe horizontal dans l'axe de la potence (retour du 26/11/2026 : « la poulie est
## dans l'axe de la potence, pas en dessous ») : le bras du pylône arrive à la hauteur du centre de la roue, côté fût,
## et l'axe le prolonge jusqu'au moyeu (platine au bout du bras). Côté extérieur, rien au-dessus de la gorge — la pince y passe — et deux guides courbes, tenus par
## une traverse sous la roue, écartent la perche de la jante avant le pylône et la ramènent après.
## `n` : repère de la poulie (X = axe), `o` : centre de la roue, `y_bras` : dessous du bras (repère du pylône).
var _sortie_tkd: Vector3 = Vector3.ZERO     # (passée de _poulie_tkd_dans_le_plan à _securite_poulie_tkd)


func _monture_poulie_tkd(n: Node3D, o: Vector3, y_bras: float, montee: bool = true, guides: bool = true) -> void:
	var R: float = r_poulie_tkd(not guides)
	# côté fût dans le repère de la poulie
	var vers_fut: Vector3 = n.transform.basis.inverse() * Vector3(signf(x_fut - n.position.x) if absf(x_fut - n.position.x) > 0.01 else 1.0, 0, 0)
	var si: float = signf(vers_fut.x) if absf(vers_fut.x) > 1e-3 else 1.0
	var axe_x: Transform3D = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	# roue (nœud à part, qui tourne : tourner_roues), d'après les photos de pylônes Poma (remontees-mecaniques.net,
	# « Le téléski à perches découplables » ; demande d'utilisateur du 27/11/2026 : « fais le design d'une vraie
	# poulie de téléski ») : jante en U galvanisée, garniture caoutchouc noire au fond de la gorge, deux joues
	# évasées, six rayons plats rivés à un moyeu à flasques, roulement sous un chapeau
	var roue: Node3D = Node3D.new()
	roue.name = "Roue"
	roue.position = o
	n.add_child(roue)
	dessiner_roue_tkd(roue, R)
	# sens : le point d'appui (+Y du repère) file comme le câble — vers l'amont (−Z du pylône) au brin montant
	var file: Vector3 = n.transform.basis.inverse() * Vector3(0, 0, -1.0 if montee else 1.0)
	var sens: float = signf(file.z) if absf(file.z) > 1e-3 else 1.0
	_poulies_tkd.append([roue, sens, R])
	# chapeau de roulement, côté extérieur (graisseur)
	RemonteeKit.cylindre(n, 0.05, 0.04, 0.06, Transform3D(axe_x.basis, o + Vector3(-si * 0.11, 0, 0)), "galva", 12)
	RemonteeKit.cylindre(n, 0.008, 0.008, 0.03, Transform3D(axe_x.basis, o + Vector3(-si * 0.155, 0, 0)), "jaune_securite", 6)
	_securite_poulie_tkd(n, o, R, si, sens, guides)
	# axe horizontal en porte-à-faux, côté fût, et sa platine
	var la: float = 0.30
	RemonteeKit.cylindre(n, 0.035, 0.035, la, Transform3D(axe_x.basis, o + Vector3(si * (0.065 + la * 0.5), 0, 0)), "acier_noir", 10)
	var xp: float = si * (0.065 + la)
	RemonteeKit.boite_en(n, Vector3(0.03, 0.26, 0.24), o + Vector3(xp, 0.02, 0), "galva")
	# guides de perche, côté extérieur (retour du 27/11/2026 : la perche les traversait) : traverse sous la roue,
	# montants, deux lisses cintrées aux hauteurs du levier de l'attache, qui s'écartent de la jante vers le pylône ;
	# l'attache pivote autour du câble pour passer dehors (LigneRemontee.ecart_guides_tkd)
	if not guides:
		# (compression : la roue est au-dessus du câble, la perche pend dessous, loin d'elle)
		return
	var yt: float = o.y - R - 0.10
	var xe: float = -si * LigneRemontee.GUIDE_TKD_X1
	RemonteeKit.barre(n, Vector3(xp, o.y, 0), Vector3(xp, yt, 0), 0.025, "galva", 6)
	RemonteeKit.barre(n, Vector3(xp, yt, 0), Vector3(xe, yt, 0), 0.025, "galva", 6)
	var y_l: Array = []
	for hy in LigneRemontee.GUIDE_TKD_Y:
		y_l.append(-float(hy))
	for zm in [-(R + 0.12), R + 0.12]:
		RemonteeKit.barre(n, Vector3(xe, yt, 0), Vector3(xe, yt + 0.05, zm), 0.02, "galva", 5)
		RemonteeKit.barre(n, Vector3(xe, yt + 0.05, zm), Vector3(xe, float(y_l[0]), zm), 0.02, "galva", 5)
	for yl in y_l:
		var pts: PackedVector3Array = PackedVector3Array()
		for k in range(17):
			var z: float = lerpf(LigneRemontee.GUIDE_TKD_L, -LigneRemontee.GUIDE_TKD_L, k / 16.0)
			pts.append(Vector3(-si * LigneRemontee.x_guide_tkd(z), float(yl), z))
		RemonteeKit.tube(n, pts, 0.018, "galva", 6)


## Roue de poulie de TKD autour de l'axe local X, centrée sur l'origine de `roue` (pylônes ; poulies verticales des
## gares de départ, retour d'essai PWA du 01/12/2026 : « mets le design poulie pylône aux deux poulies verticales des
## gares de départ »). Le câble, au fond de la gorge, est à R + 0,012 du centre.
static func dessiner_roue_tkd(roue: Node3D, R: float) -> void:
	var axe_x: Transform3D = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	var arc_r := func(r: float, dx: float) -> PackedVector3Array:
		return RemonteeKit.arc(Vector3(dx, 0, 0), Vector3.BACK, Vector3.UP, r, 0.0, TAU, 40)
	# (câble de ~16 mm posé au fond : son axe à R + 0,012 du centre, la garniture affleure sous lui)
	RemonteeKit.tube(roue, arc_r.call(R - 0.012, 0.0), 0.014, "caoutchouc", 8)          # garniture
	for dx0 in [-0.035, 0.0, 0.035]:
		RemonteeKit.tube(roue, arc_r.call(R - 0.03, dx0), 0.016, "galva", 6)             # fond de la jante
	for dx in [-0.05, 0.05]:
		RemonteeKit.tube(roue, arc_r.call(R + 0.012, dx), 0.012, "galva", 6)            # joues
		RemonteeKit.tube(roue, arc_r.call(R + 0.034, dx * 1.25), 0.010, "galva", 6)     # lèvres évasées
		RemonteeKit.tube(roue, arc_r.call(R - 0.05, dx * 0.6), 0.014, "galva", 6)       # rebord intérieur
	var r_moy: float = 0.10
	for k in range(6):
		var a: float = TAU * k / 6.0
		var u: Vector3 = Vector3(0, sin(a), cos(a))
		# rayon plat (fer de 60 × 14), du moyeu à la jante (Y local du fer selon u)
		RemonteeKit.boite(roue, Vector3(0.014, R - 0.06 - r_moy, 0.06), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - a), u * (0.5 * (R - 0.06 + r_moy))), "galva")
		for rr in [R - 0.07, r_moy + 0.03]:
			RemonteeKit.cylindre(roue, 0.012, 0.012, 0.03, Transform3D(axe_x.basis, u * rr), "acier_noir", 6)   # rivets
	RemonteeKit.cylindre(roue, r_moy + 0.02, r_moy + 0.02, 0.03, Transform3D(axe_x.basis, Vector3(0.03, 0, 0)), "galva", 16)
	RemonteeKit.cylindre(roue, r_moy + 0.02, r_moy + 0.02, 0.03, Transform3D(axe_x.basis, Vector3(-0.03, 0, 0)), "galva", 16)
	RemonteeKit.cylindre(roue, 0.065, 0.065, 0.16, axe_x, "galva", 14)
	for b in range(6):
		var ab: float = TAU * (b + 0.5) / 6.0
		RemonteeKit.cylindre(roue, 0.010, 0.010, 0.09, Transform3D(axe_x.basis, Vector3(0, sin(ab), cos(ab)) * 0.085), "acier_noir", 6)  # boulons


## Sécurités de déraillement d'une poulie de TKD (remontees-mecaniques.net, « Le téléski à perches découplables ») :
## au support, « une petite roue » jaune en contact permanent avec le câble en sortie du pylône, au bout d'un levier
## dont le pivot porte le contacteur — si le câble déraille, elle tombe et arrête l'installation ; en compression,
## le câble qui déraille part vers le haut et soulève une tige (rouge) qui actionne un contacteur.
## `sens` : +1 si le câble file vers +Z du repère de la poulie (le câble sort de ce côté-là).
func _securite_poulie_tkd(n: Node3D, o: Vector3, R: float, si: float, sens: float, support: bool) -> void:
	var xp: float = si * (0.065 + 0.30)
	var axe_x: Basis = Basis(Vector3.BACK, PI * 0.5)
	# le câble quitte la roue tangent à la sortie : point de tangence T (normale `nr`, à l'opposé du centre), puis droit
	var so: Vector3 = _sortie_tkd if _sortie_tkd != Vector3.ZERO else Vector3(0, 0, sens)
	so = Vector3(0, so.y, so.z).normalized()
	var nr: Vector3 = Vector3(0, so.z, -so.y)
	if nr.y < 0.0:
		nr = -nr
	var T: Vector3 = o + nr * _r_axe_cable(R)
	var p_sortie: Vector3 = T + so * 0.32
	if support:
		var rg: float = 0.075
		var galet: Node3D = Node3D.new()
		galet.name = "Detecteur"
		galet.position = p_sortie + nr * (r_cable + rg)
		n.add_child(galet)
		RemonteeKit.cylindre(galet, rg, rg, 0.065, Transform3D(axe_x, Vector3.ZERO), "jaune_securite", 16)
		RemonteeKit.cylindre(galet, 0.022, 0.022, 0.08, Transform3D(axe_x, Vector3.ZERO), "galva", 8)
		# (le bas du galet touche le câble : il tourne à l'envers de la poulie)
		_poulies_tkd.append([galet, -sens, rg])
		var piv: Vector3 = galet.position + nr * 0.26 - so * 0.30 + Vector3(si * 0.10, 0, 0)
		var bout: Vector3 = galet.position + Vector3(si * 0.045, 0, 0)
		RemonteeKit.barre(n, bout, piv, 0.014, "acier_noir", 6)
		RemonteeKit.barre(n, bout, bout - Vector3(si * 0.045, 0, 0), 0.012, "galva", 6)
		# contacteur : boîtier rond noir au pivot, câble électrique jusqu'à la platine
		RemonteeKit.cylindre(n, 0.085, 0.085, 0.05, Transform3D(axe_x, piv + Vector3(si * 0.03, 0, 0)), "acier_noir", 18)
		RemonteeKit.barre(n, piv + Vector3(si * 0.055, 0, 0), Vector3(xp, piv.y, piv.z), 0.02, "galva", 6)
		RemonteeKit.barre(n, Vector3(xp, piv.y, piv.z), Vector3(xp, o.y + 0.12, 0.0), 0.02, "galva", 6)
	else:
		# tige au-dessus du câble en sortie, en travers, et contacteur côté fût
		# (côté roue du câble : là où il partirait en déraillant)
		var pt: Vector3 = p_sortie - nr * 0.06
		RemonteeKit.barre(n, Vector3(-si * 0.12, pt.y, pt.z), Vector3(xp, pt.y, pt.z), 0.009, "mousse_rouge", 6)
		RemonteeKit.boite_en(n, Vector3(0.06, 0.09, 0.07), Vector3(xp, pt.y, pt.z), "acier_noir")
		RemonteeKit.barre(n, Vector3(xp, pt.y, pt.z), Vector3(xp, o.y, 0.0), 0.02, "galva", 6)


## Pylône de virage d'un TKD (VirageTkd.preparer) : poulie de déviation par brin (true : montée) ; vide : pylône ordinaire.
var virage_tkd: Dictionary = {}


func _construire_teleski() -> void:
	if not virage_tkd.is_empty():
		VirageTkd.construire(self)
		return
	var h: float = hauteur
	var yc: float = h - DESSUS_BRAS_TELESKI        # câble
	if cote == 0 and not en_t and not tkd:
		var xd: float = _x_brin(false)
		x_fut = xd + signf(xd) * 0.9
	elif cote == 0 and tkd:
		# TKD (retour d'utilisateur du 16/11/2026 : « les pylônes sont entre le câble de montée et le câble de
		# descente, et la ligne de descente est plus haute ») : fût au milieu des deux brins, un bras de chaque
		# côté, celui du retour plus haut de dy_retour
		# (photos du Chardonnet, pylône 1 vu de la piste : le fût est juste en dedans du brin retour, qui passe
		# haut contre lui ; le long bras en treillis va jusqu'au brin de montée)
		# (retour d'essai PC du 29/11/2026 : « les pylônes des TKD ne sont pas exactement entre les deux câbles de
		# montée et descente ») : fût AU MILIEU des deux brins, deux bras égaux
		x_fut = (_x_brin(false) + _x_brin(true)) * 0.5
	else:
		x_fut = 0.0
	RemonteeKit.boite_en(self, Vector3(1.0, 0.5, 1.0), Vector3(x_fut, -0.1, 0), "beton")
	var h_fut: float = h
	if tkd:
		# (bras dans l'axe des poulies : le fût s'arrête 0,6 m au-dessus du plus haut)
		h_fut = 0.0
		for mt in [true, false]:
			if (cote == 0 or mt == (cote == 1)) and genre_poulie_tkd(mt) != "":
				h_fut = maxf(h_fut, _y_centre_poulie_tkd(mt) + 0.02 + BRAS_TKD + 0.6)
		h_fut = maxf(h_fut, 2.6)
	if not tkd:
		# (enrouleurs : caisson effilé, photos du 21/12/2026)
		RetourTeleski.caisson(self, Vector3(x_fut, 0, 0), Vector3(x_fut, h_fut, 0), Vector2(0.30, 0.36), Vector2(0.24, 0.26), "galva")
	if tkd:
		RemonteeKit.cylindre(self, 0.17, 0.13, h_fut, Transform3D(Basis.IDENTITY, Vector3(x_fut, h_fut * 0.5, 0)), "galva", 14)
		RemonteeKit.cylindre(self, 0.14, 0.14, 0.04, Transform3D(Basis.IDENTITY, Vector3(x_fut, h_fut + 0.02, 0)), "galva", 14)
		RemonteeKit.boite_en(self, Vector3(0.14, 0.14, 0.01), Vector3(x_fut, h - 1.3, -0.16), "jaune_securite")
		if tkd_2026:
			_details_tkd_2026(h_fut)
	var y: float = 2.2
	while y < h - 0.4 and not tkd:
		RemonteeKit.barre(self, Vector3(x_fut - 0.18, y, 0.19), Vector3(x_fut + 0.18, y, 0.19), 0.012, "galva", 5)
		y += 0.32
	# bras jusqu'au-delà du brin le plus loin, jambe de force en triangle
	var xs: Array = []
	for montee in [true, false]:
		if cote == 0 or montee == (cote == 1):
			xs.append(_x_brin(montee))
	var x_loin: float = x_fut
	for x in xs:
		if absf(x - x_fut) > absf(x_loin - x_fut):
			x_loin = x
	# mousse de protection au pied du fût (vidéos de la ligne)
	if tkd:
		Matelas.lace(self, Vector3(x_fut, 0.10, 0), 0.20 if tkd_2026 else 0.17, 1.95, "matelas_piste" if tkd_2026 else "mousse_orange")
	else:
		Matelas.ouvert(self, Vector3(x_fut, 0.0, 0), 0.32, 1.8, "matelas_piste")
	if tkd:
		# un bras par poulie, de part et d'autre du fût (celui du retour plus haut), aucun là où le retour passe
		# libre ; poulie dans l'axe de la potence : le bras s'arrête au bout de l'axe, côté fût, son milieu au
		# centre de la roue (_monture_poulie_tkd) — sous le câble en support, au-dessus en compression
		for mt in [true, false]:
			if (cote != 0 and mt != (cote == 1)) or genre_poulie_tkd(mt) == "":
				continue
			var xb: float = _x_brin(mt)
			_bras_treillis_tkd(_y_centre_poulie_tkd(mt) + 0.02 + BRAS_TKD * 0.5, xb + signf(x_fut - xb) * (0.065 + 0.30), [])
	if tkd and not construit_par_la_ligne:
		# panneau rond d'interdiction sur le fût, face à la montée (en ligne : PanneauxRemontees)
		RemonteeKit.cylindre(self, 0.20, 0.20, 0.015, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x_fut, 2.35, 0.16)), "blanc_plaque", 20)
		RemonteeKit.tube(self, RemonteeKit.arc(Vector3(x_fut, 2.35, 0.17), Vector3.RIGHT, Vector3.UP, 0.18, 0.0, TAU, 24), 0.018, "mousse_rouge", 5)
	if tkd:
		pass
	elif cote == 0 and en_t:
		# traverse en T, des deux côtés du fût, au-delà des deux brins
		var xt: float = voie * 0.5 + 0.25
		RemonteeKit.boite_en(self, Vector3(2.0 * xt, 0.16, 0.16), Vector3(0, h - 0.08, 0), "galva")
		for sx in [-1.0, 1.0]:
			RemonteeKit.poutre(self, Vector3(0, h - 1.0, 0), Vector3(sx * xt * 0.6, h - 0.16, 0), 0.06, 0.06, "galva")
	else:
		var bout: float = x_loin + signf(x_loin - x_fut) * 0.25
		RemonteeKit.boite_en(self, Vector3(absf(bout - x_fut) + 0.15, 0.16, 0.16), Vector3((bout + x_fut) * 0.5, h - 0.08, 0), "galva")
		var lb: float = absf(bout - x_fut)
		RemonteeKit.poutre(self, Vector3(x_fut, h - 0.2 - lb * 0.75, 0), Vector3(lerpf(x_fut, bout, 0.8), h - 0.16, 0), 0.08, 0.08, "galva")
		RemonteeKit.poutre(self, Vector3(lerpf(x_fut, bout, 0.4), h - 0.16, 0), Vector3(x_fut, h - 0.2 - lb * 0.75 * 0.5, 0), 0.06, 0.06, "galva")
	for montee in [true, false]:
		if cote != 0 and montee != (cote == 1):
			continue
		var x: float = _x_brin(montee)
		# (TKD : jamais ces petits galets — la grande poulie, posée dans le plan du câble, prend aussi le virage ;
		# retour d'essai PC du 29/11/2026 : « dernier pylône du TKD 3000, il y a un résidu de petits galets de TKE »)
		if montee and virage > 0.02 and cote_corde != 0.0 and not tkd:
			# virage : galets à axe vertical côté corde, sur un arc ; le câble
			# s'appuie contre eux à la hauteur de la ligne
			var nv: int = clampi(int(virage / 0.04) + 2, 3, 10)
			var lv: float = (nv - 1) * 0.36
			var yv: float = h + dessus_traverse
			if appuis_tk.has(true):
				# (galets du tracé, dans le plan des deux portées : à plat, penchés de ce qu'il faut pour porter aussi le câble)
				nv = (appuis_tk[true]["roues"] as Array).size()
				lv = (nv - 1) * 0.36
				_galets_enroules(true)
			else:
				for k in range(nv):
					var z: float = lv * 0.5 - k * 0.36
					var c: Vector3 = Vector3(x + cote_corde * (0.14 + 0.03), yv, z)
					RemonteeKit.galet(self, c, 0.14, 0.06)
					var g: MeshInstance3D = get_child(get_child_count() - 1)
					g.transform.basis = Basis.IDENTITY.scaled(Vector3.ONE * 0.14 / RollerMesh.R_BANDE)
			RemonteeKit.boite_en(self, Vector3(0.10, 0.10, lv + 0.3), Vector3(x + cote_corde * 0.17, yv + 0.20, 0), "galva")
			RemonteeKit.boite_en(self, Vector3(0.10, yv + 0.25 - h, 0.10), Vector3(x + cote_corde * 0.17, h + (yv + 0.25 - h) * 0.5, 0), "galva")
			continue
		var compo: Array = compo_montee if montee else compo_descente
		var n: int = 0
		var dessus: bool = false
		var genres: Array = []           # S (sous le câble) ou C (dessus), galet par galet, de l'aval vers l'amont
		for g in compo:
			var ng: int = int(g[0]) if g[0] != null else 2
			n += ng
			dessus = dessus or String(g[1]) == "C"
			for _j in range(ng):
				genres.append(String(g[1]))
		n = maxi(n, 2)
		while genres.size() < n:
			genres.append("C" if dessus else "S")
		var Lt: float = (n - 1) * 0.36
		var dyb: float = dy_retour if (tkd and not montee) else 0.0
		var yc2: float = h - DESSUS_BRAS_TELESKI + dyb
		var tilt: float = incline_descente if not montee else 0.0
		if tkd:
			# TKD (photos du Chardonnet) : une grande poulie par brin, dans l'axe de la potence ; posée dans le plan
			# que font le câble qui arrive et celui qui repart (retour d'utilisateur du 16/11/2026 : « les angles des
			# câbles sur les poulies ne sont pas physiquement corrects ») ; rien sur le retour qui passe libre
			var gp: String = genre_poulie_tkd(montee)
			if gp == "":
				continue
			if dirs_cable.has(montee):
				_poulie_tkd_dans_le_plan(Vector3(x, yc2, 0), dirs_cable[montee][0], dirs_cable[montee][1], h + dyb - BRAS_TKD, montee, gp == "C")
			else:
				_grande_poulie_tkd(Vector3(x, yc2, 0), tilt, h + dyb - BRAS_TKD, montee)
			continue
		# hauteur du câble le long du train (z > 0 vers l'aval) : droit de part et d'autre du pylône, selon le câble
		# qui arrive et celui qui repart (LigneRemontee : dirs_cable)
		var q_av: float = 0.0
		var q_am: float = 0.0
		if dirs_cable.has(montee):
			var di: Vector3 = dirs_cable[montee][0]
			var do_: Vector3 = dirs_cable[montee][1]
			q_av = di.y / di.z if absf(di.z) > 1e-4 else 0.0
			q_am = do_.y / do_.z if absf(do_.z) > 1e-4 else 0.0
		# un train est tout support ou tout compression, jamais mélangé (retour d'utilisateur du 18/11/2026 :
		# « c'est 4 supports ou 4 compressions ») : le coude du câble décide — sommet (pente amont > pente aval,
		# z > 0 vers l'aval) : il appuie dessus, galets dessous ; creux : il tire vers le haut, galets dessus
		if dirs_cable.has(montee):
			dessus = q_av > q_am + 1e-4
		if appuis_tk.has(montee):
			n = (appuis_tk[montee]["roues"] as Array).size()
			Lt = (n - 1) * 0.36
		for k in range(genres.size()):
			genres[k] = "C" if dessus else "S"
		var yg: float = yc2 + (0.14 if dessus else -0.14)
		var y_c := func(z: float) -> float: return yc2 + z * (q_av if z > 0.0 else q_am)
		if appuis_tk.has(montee):
			_galets_enroules(montee)
		for k in range(0 if appuis_tk.has(montee) else n):
			var zk: float = Lt * 0.5 - k * 0.36
			var cg: Vector3 = Vector3(x, float(y_c.call(zk)) + (0.14 if String(genres[k]) == "C" else -0.14), zk)
			if tilt != 0.0:
				# galet incliné sous le câble : le point d'appui reste sous lui, la normale penche vers l'extérieur
				cg = Vector3(x, float(y_c.call(zk)), cg.z) - Vector3(-sin(tilt), cos(tilt), 0.0) * 0.14
			RemonteeKit.galet(self, cg, 0.14, 0.06)
			var gi: Node3D = get_child(get_child_count() - 1)
			if tilt != 0.0:
				gi.transform.basis = Basis(Vector3.BACK, tilt) * gi.transform.basis
			# sous le câble, le haut du galet file avec lui (vers −Z au brin montant) : rotation négative autour de +X
			var sg: float = (1.0 if String(genres[k]) == "C" else -1.0) * (1.0 if montee else -1.0)
			# (dans un nœud porteur : la fusion du pylône, en C++, ne laisse de côté que des nœuds, pas un maillage seul)
			var porteur: Node3D = Node3D.new()
			porteur.name = "GaletTk"
			add_child(porteur)
			remove_child(gi)
			porteur.add_child(gi)
			_galets_tk.append([gi, sg * R_GALET / 0.14, porteur])
		# flasques du train (penchées comme le câble) et suspente côté intérieur, jusqu'au bras
		var xi: float = x - signf(x - x_fut) * 0.12 if absf(x - x_fut) > 0.01 else x + 0.12
		var pente_t: float = atan(0.5 * (q_av + q_am))
		RemonteeKit.boite_en(self, Vector3(0.04, 0.22, Lt + 0.3), Vector3(xi, yg, 0), "galva")
		var fl: Node3D = get_child(get_child_count() - 1)
		fl.rotation.x = -pente_t
		var y_bras: float = h + dyb - BRAS_TKD if tkd else h - 0.16
		RemonteeKit.boite_en(self, Vector3(0.08, y_bras - (yg - 0.1), 0.10), Vector3(xi, (y_bras + yg - 0.1) * 0.5, 0), "galva")
	haut_fut = h_fut                  # (le numéro se pose en tête de fût : PanneauxRemontees)


## Galets d'un téléski à enrouleurs, aux places du tracé (PouliesTk.enrouler) : le câble au fond de chaque gorge ; chacun tourne
## avec le câble qui le touche.
func _galets_enroules(montee: bool) -> void:
	for q in appuis_tk[montee]["roues"]:
		var axe: Vector3 = (q[2] as Vector3).cross(q[1]).normalized()
		var y_r: Vector3 = -(q[1] as Vector3)
		RemonteeKit.galet(self, q[0], LigneRemontee.PouliesTk.R_TKE, 0.06)
		var gi: Node3D = get_child(get_child_count() - 1)
		gi.transform.basis = Basis(axe, y_r, axe.cross(y_r).normalized()) * gi.transform.basis
		# (le point qui touche le câble, +y_r du centre, file vers l'amont au brin montant : ω × y_r = ±dir, ω porté par l'axe)
		var sg: float = signf(axe.cross(y_r).dot(q[2])) * (1.0 if montee else -1.0)
		var porteur: Node3D = Node3D.new()
		porteur.name = "GaletTk"
		add_child(porteur)
		remove_child(gi)
		porteur.add_child(gi)
		_galets_tk.append([gi, sg * R_GALET / LigneRemontee.PouliesTk.R_TKE, porteur])


# --- pylône d'après le modèle 3D acheté --------------------------------------------------------------------------

## Pylône monotube d'après un modèle 3D acheté (Modeles3D « pylone_tsd », res://modeles_prives/, hors dépôt ; sans lui,
## ou avec --sans-pylone-modele, le dessin ci-dessus) : télésièges et télécabines monocâbles, débrayables ou fixes.
## Du modèle (script m24_pylone_tsd.py du dépôt des modèles) : tête (traverse, portique, chaise, passerelles,
## garde-corps, échelle de tête), fût en tronçons cylindriques étirés en long seulement (tronçon haut, tronçons bas,
## brides boulonnées entre eux), pied et massif, échelle (montants, échelons). Les trains de galets restent ceux du
## moteur (galets, paires, palonniers, poutre maîtresse, roues tournantes ; retour d'utilisateur du 17/12/2026 :
## « garde nos galets »), posés sur le câble comme avant ; leurs consoles montent au pivot du bout de la traverse.
## Tête à l'échelle de la voie (voie du modèle 6,30 m, hauteur et longueur de 0,7 à 1,4 fois), au niveau des trains.
const MODELE_TSD: String = "pylone_tsd"
static var sans_modele: bool = "--sans-pylone-modele" in OS.get_cmdline_user_args()
## Cotes du modèle (m, après mise à l'échelle ; sorties de m24_pylone_tsd.py).
const TSD_VOIE: float = 6.2951              # entraxe des plans des galets
const TSD_PIVOT_X: float = 2.7922           # pivots des trains au bout de la traverse (repère de la tête)
const TSD_HAUT_FUT: float = -0.0226         # haut du fût sous l'origine de la tête
const TSD_H_TUBE_HAUT: float = 6.3150
const TSD_H_TUBE_BAS: float = 5.6026
const TSD_R_TUBE_BAS: float = 0.5417         # rayon au pied du tronçon bas
const TSD_R_TUBE_HAUT: float = 0.4226
const TSD_JOINT: float = 0.0904              # du haut d'un tronçon bas au bas du suivant (bride)
const TSD_PIED: float = 0.0452               # du dessus du massif au bas du fût
const TSD_ECH_PAS: float = 0.3409
const TSD_ECH_X: float = 0.1972
const TSD_ECH_JEU: float = 0.0825            # du fût (au pied) au bord des montants
const TSD_ECH_PROF: float = 0.2013
const TSD_ECH_ECHELON: float = 0.0431
var _tsd: bool = false
var _k_tsd: float = 1.0
var _y_h_tsd: float = 0.0        # origine de la tête du modèle (pivots des trains), repère du mât
## Traverse au niveau des trains de galets, son pivot dans l'axe de la poutre maîtresse : sous le câble pour un train
## porteur, au-dessus pour un train de compression, le portique de levage au-dessus du tout (retour d'essai du
## 30/12/2026, siège bloqué par la console : « remonte le support des galets au niveau de la tête horizontale des
## pylônes, et pas accroché en dessous, regarde les photos » ; photos de reportages Poma — avant, tête au-dessus du
## câble, 0,15 m, le train pendu à sa console). --tsd-pivot=H pour essayer une autre hauteur (m au-dessus du câble).
static var TSD_PIVOT_SUPPORT: float = _arg_flottant("--tsd-pivot=", -(R_GALET + R_CABLE + 0.36))
## Point le plus écarté de la tête du modèle, et son retrait en dedans du câble : à côté du train de galets (axes compris,
## 0,18 m de demi-épaisseur), jamais dedans (retour d'essai du 30/12/2026 : « ton support traverse les galets »).
const TSD_BOUT_X: float = 3.11
const TSD_RETRAIT: float = 0.28
var _kx: float = 1.0


static func _arg_flottant(cle: String, defaut: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(cle):
			return float(a.trim_prefix(cle))
	return defaut

static var _tsd_mailles: Dictionary = {}
static var _tsd_verrou: Mutex = Mutex.new()


## Copie habillée d'une pièce du modèle (matière m pour la structure), copie processeur retenue pour la fusion.
static func _tsd_maille(nom: String, m: String) -> ArrayMesh:
	var cle: String = nom + "|" + m
	_tsd_verrou.lock()
	var r: ArrayMesh = _tsd_mailles.get(cle)
	_tsd_verrou.unlock()
	if r != null:
		return r
	var src: Mesh = Modeles3D.maillages(MODELE_TSD).get(nom)
	if src == null:
		return null
	r = ArrayMesh.new()
	for si in range(src.get_surface_count()):
		var a: Array = src.surface_get_arrays(si)
		if nom == "tete":
			a = _tete_sans_passerelles(a)
		r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var m0: Material = src.surface_get_material(si)
		var nm: String = m0.resource_name if m0 != null else ""
		r.surface_set_material(si, RemonteeKit.mat(nm if nm in ["beton", "garniture", "moyeu"] else m))
		MeshMerge.retenir(r, si, a)
	_tsd_verrou.lock()
	if not _tsd_mailles.has(cle):
		_tsd_mailles[cle] = r
	r = _tsd_mailles[cle]
	_tsd_verrou.unlock()
	return r




## Tête du modèle sans ses passerelles ni le bout de traverse qui dépasse au-delà des consoles (retour d'utilisateur du
## 22/12/2026, Lognan) : pièces connexes (sommets confondus au 1/10 de mm) retirées, repère de la tête du modèle —
##   - passerelles : longerons, caillebotis, garde-corps, suspentes et diagonales, tout entières dans la bande
##     1,78 ≤ |x| ≤ 2,66 m et descendant sous la traverse (y < −0,15) : 7 m de long, 1,3 m sous les pivots (relevé du .glb) ;
##     remplacées par celles du moteur, à la longueur et au niveau de chaque train (_passerelle_train) ;
##   - bout de traverse au-delà de |x| = 3,02 m (sous le portique, y < 1) : il dépassait au-dessus du câble, hors des
##     consoles des trains, qui pendent du bout de traverse (|x| = 2,79 m).
## La moitié des triangles de la tête en moins.
## Pièce connexe de chaque triangle (sommets confondus au 1/10 de mm : un maillage importé dédouble les sommets aux
## arêtes vives) : numéro de pièce par triangle. Sert aussi à VehiculeRemontee (caisse de l'Omega V).
static func composantes(V: PackedVector3Array, I: PackedInt32Array) -> PackedInt32Array:
	var cle: Dictionary = {}
	var par: Array = []
	par.resize(V.size())
	for i in range(V.size()):
		var k: Vector3i = Vector3i((V[i] * 10000.0).round())
		par[i] = cle.get(k, i)
		if not cle.has(k):
			cle[k] = i
	for t in range(0, I.size() - 2, 3):
		var r0: int = _racine(par, I[t])
		for j in [1, 2]:
			var rj: int = _racine(par, I[t + j])
			if rj != r0:
				par[rj] = r0
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(I.size() / 3)
	for t in range(0, I.size() - 2, 3):
		out[t / 3] = _racine(par, I[t])
	return out


static func _racine(par: Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


static func _tete_sans_passerelles(a: Array) -> Array:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
	var comp: PackedInt32Array = composantes(V, I)
	var boites: Dictionary = {}
	for t in range(0, I.size() - 2, 3):
		var g: int = comp[t / 3]
		for j in range(3):
			var q: Vector3 = V[I[t + j]]
			var bx: AABB = boites.get(g, AABB(q, Vector3.ZERO))
			boites[g] = bx.expand(q)
	var retirer: Dictionary = {}
	for g in boites:
		var b: AABB = boites[g]
		var x0: float = b.position.x
		var x1: float = b.end.x
		var bande: bool = (x0 >= 1.78 and x1 <= 2.66) or (x1 <= -1.78 and x0 >= -2.66)
		if (bande and b.position.y < -0.15) or ((x0 >= 3.02 or x1 <= -3.02) and b.end.y < 1.0):
			retirer[g] = true
	# triangles gardés, sommets renumérotés (les sommets des pièces retirées ne restent pas dans le maillage)
	var neuf: PackedInt32Array = PackedInt32Array()
	neuf.resize(V.size())
	neuf.fill(-1)
	var garde: PackedInt32Array = PackedInt32Array()
	var J: PackedInt32Array = PackedInt32Array()
	for t in range(0, I.size() - 2, 3):
		if retirer.has(comp[t / 3]):
			continue
		for j in range(3):
			var i0: int = I[t + j]
			if neuf[i0] < 0:
				neuf[i0] = garde.size()
				garde.append(i0)
			J.append(neuf[i0])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for c in range(Mesh.ARRAY_MAX):
		var e: Variant = a[c]
		if e == null or c == Mesh.ARRAY_INDEX:
			continue
		var n_par: int = (e.size() / V.size()) if V.size() > 0 else 1      # (tangentes : 4 flottants par sommet)
		var f: Variant = e.duplicate()
		f.resize(garde.size() * n_par)
		for k in range(garde.size()):
			for q in range(n_par):
				f[k * n_par + q] = e[garde[k] * n_par + q]
		out[c] = f
	out[Mesh.ARRAY_INDEX] = J
	return out


func _tsd_mi(parent: Node3D, mesh: Mesh, xf: Transform3D, nom: String = "") -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	if nom != "":
		mi.name = nom
	parent.add_child(mi)
	return mi



## Phases du pylône d'après le modèle : trains (galets du moteur), tête posée au-dessus, fût jusqu'à elle, consoles.
func _phases_tsd() -> Array:
	_k_tsd = clampf(voie / TSD_VOIE, 0.7, 1.4)
	var base: Basis = Basis(Vector3.RIGHT, inclinaison)
	var haut: Vector3 = Vector3(0, hauteur, 0)
	_xf_tete = Transform3D(base, haut - base * haut)
	_y_pied = hauteur - pied.distance_to(haut) if inclinaison != 0.0 else 0.0
	var mat: Node3D = Node3D.new()
	mat.name = "Mat"
	mat.transform = _xf_tete
	add_child(mat)
	return [
		func() -> void:
			_n = self
			_trains.append(_train_galets(true)),
		func() -> void:
			_n = self
			_trains.append(_train_galets(false)),
		func() -> void:
			_tete_tsd(mat),
		func() -> void:
			for t in _trains:
				_n = self
				_train_structure(t)
			_trains.clear()
			_n = self,
	]


## Échelle de la tête en travers : à la voie de la ligne, sans borne (l'échelle bornée laissait la traverse d'une voie
## étroite dépasser de 25 cm au-delà du câble, dans le passage des sièges).
func _kx_tsd() -> float:
	return _kx


func _caler_kx_tsd() -> void:
	# (ligne coudée : paires décalées vers le fût)
	var dec: float = 0.0
	for montee in [true, false]:
		for e in _paires[montee]:
			dec = maxf(dec, -signf(_x_brin(montee)) * (e[1] as Vector3).x)
	_kx = (voie * 0.5 - TSD_RETRAIT - dec) / TSD_BOUT_X


## Pivot du bout de traverse du côté de la tête `tete`, repère du mât.
func _tsd_bras(tete: Node3D, y_h: float) -> Vector3:
	return Vector3(signf(tete.position.x) * TSD_PIVOT_X * _kx_tsd(), y_h, 0.0)


## Tête du modèle à la hauteur où chaque pivot de bout de traverse est au moins à celle du pivot de son train, puis le fût.
func _tete_tsd(mat: Node3D) -> void:
	var k: float = _k_tsd
	_caler_kx_tsd()
	var y_h: float = hauteur_cable() + 0.5
	for _it in range(5):
		var manque: float = -INF
		for t in _trains:
			var tete: Node3D = t[1]
			var P: Vector3 = tete.transform.affine_inverse() * (_xf_tete * _tsd_bras(tete, y_h))
			var besoin: float = TSD_PIVOT_SUPPORT
			if not (t[3] as Array).is_empty():
				besoin = float(t[4]) + 0.36
			manque = maxf(manque, besoin - P.y)
		if manque == -INF:
			break
		y_h += manque
	_y_h_tsd = y_h
	_tsd_mi(mat, _tsd_maille("tete", "galva_pylone"), Transform3D(Basis.from_scale(Vector3(_kx_tsd(), k, k)), Vector3(0, y_h, 0)), "TeteModele")
	_fut_tsd(mat, y_h + TSD_HAUT_FUT * k)


## Fût du pied au haut y1 (repère du mât) : massif, pied, tronçons bas étirés en long (au plus ~6,5 m, bride au-dessus de
## chacun), tronçon haut ; échelle côté aval, plaque du numéro.
func _fut_tsd(mat: Node3D, y1: float) -> void:
	var k: float = _k_tsd
	var m: String = "galva_pylone"
	var kk: Basis = Basis.from_scale(Vector3(k, k, k))
	var y_sol: float = _y_pied + 0.25
	_tsd_mi(mat, _tsd_maille("massif", m), Transform3D(kk, Vector3(0, y_sol, 0)))
	if matelas:
		Matelas.poser(mat, Vector3(0, _y_pied + 0.2, 0), TSD_R_TUBE_BAS * k + 0.30, 2.4, "matelas_piste")
	var y0: float = y_sol + TSD_PIED * k
	_tsd_mi(mat, _tsd_maille("pied", m), Transform3D(kk, Vector3(0, y0, 0)))
	var L: float = y1 - y0
	var h_haut: float = TSD_H_TUBE_HAUT * k
	var tubes: Array = []                    # [pièce, bas, longueur]
	if L <= h_haut + 1.5:
		tubes.append(["tube_haut", y0, L])
	else:
		var lb: float = L - h_haut - TSD_JOINT * k
		var n: int = maxi(1, ceili(lb / 6.5))
		for i in range(n):
			tubes.append(["tube_bas", y0 + i * (lb / n), lb / n - (TSD_JOINT * k if i < n - 1 else 0.0)])
		tubes.append(["tube_haut", y1 - h_haut, h_haut])
	for t in tubes:
		var h0: float = TSD_H_TUBE_HAUT if t[0] == "tube_haut" else TSD_H_TUBE_BAS
		_tsd_mi(mat, _tsd_maille(t[0], m), Transform3D(Basis.from_scale(Vector3(k, float(t[2]) / h0, k)), Vector3(0, t[1], 0)), "Fut")
		if t[0] == "tube_bas":
			_tsd_mi(mat, _tsd_maille("bride", m), Transform3D(kk, Vector3(0, float(t[1]) + float(t[2]), 0)))
	# échelle (une seule pièce : montants étirés, échelons empilés), pattes au fût tous les 1,5 m
	var ze: float = (TSD_R_TUBE_BAS + TSD_ECH_JEU) * k
	var ya: float = y0 + 1.9
	var yb: float = y1 - 0.2
	a_echelle = true
	echelle_bas = _xf_tete * Vector3(0, ya, ze + TSD_ECH_PROF * k)
	echelle_haut = _xf_tete * Vector3(0, yb, ze + TSD_ECH_PROF * k)
	var mont: ArrayMesh = _tsd_maille("montant", m)
	for sx in [-1.0, 1.0]:
		_tsd_mi(mat, mont, Transform3D(Basis.from_scale(Vector3(k, yb - ya, k)), Vector3(sx * TSD_ECH_X * k, ya, ze)))
	var ech: Array = MeshMerge.tableaux(_tsd_maille("echelon", m), 0)
	var V0: PackedVector3Array = ech[Mesh.ARRAY_VERTEX]
	var N0: PackedVector3Array = ech[Mesh.ARRAY_NORMAL]
	var I0: PackedInt32Array = ech[Mesh.ARRAY_INDEX]
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var I: PackedInt32Array = PackedInt32Array()
	var y: float = ya + 0.15
	while y < yb - 0.1:
		var b0: int = V.size()
		for i in range(V0.size()):
			V.append(V0[i] * k + Vector3(0, y, ze + TSD_ECH_ECHELON * k))
			N.append(N0[i])
		for j in I0:
			I.append(b0 + j)
		y += TSD_ECH_PAS * k
	if not V.is_empty():
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = V
		arr[Mesh.ARRAY_NORMAL] = N
		arr[Mesh.ARRAY_INDEX] = I
		var am: ArrayMesh = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, RemonteeKit.mat(m))
		MeshMerge.retenir(am, 0, arr)
		_tsd_mi(mat, am, Transform3D.IDENTITY, "Echelons")
	_n = mat
	var yp: float = ya + 0.4
	while yp < y1 - 0.3:
		var rr: float = lerpf(TSD_R_TUBE_BAS * k, TSD_R_TUBE_HAUT * k, clampf((yp - y0) / maxf(L, 1.0), 0.0, 1.0))
		for sx in [-1.0, 1.0]:
			RemonteeKit.poutre(_n, Vector3(sx * TSD_ECH_X * k * 0.6, yp, rr - 0.03), Vector3(sx * TSD_ECH_X * k, yp, ze + 0.02), 0.04, 0.012, m)
		yp += 1.5
	# plaque du numéro, face aval sous la tête (en ligne : PanneauxRemontees)
	if not construit_par_la_ligne:
		var y_pl: float = y1 - 1.2
		var r_pl: float = TSD_R_TUBE_HAUT * k + 0.012
		RemonteeKit.boite_en(mat, Vector3(0.36, 0.30, 0.02), Vector3(0.42, y_pl, r_pl - 0.06), "plaque_bleue")
		var lab: MeshInstance3D = RemonteeKit.texte_fige(mat, str(numero), 110, 0.0022, Color(1, 1, 1))
		lab.position = Vector3(0.42, y_pl, r_pl - 0.045)
		lab.name = "Numero"
	_n = self
