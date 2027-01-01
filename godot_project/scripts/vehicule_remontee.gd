class_name VehiculeRemontee
extends Node3D
## Véhicule de remontée (siège ou cabine) avec sa pince, par famille de
## constructeur — l'échantillon à poser ensuite sur toutes les lignes.
##
## Repère local : origine sur l'AXE DU CÂBLE, −Z vers l'amont (sens de
## marche), X vers l'extérieur de la voie (côté opposé au fût des pylônes),
## Y vers le haut. Le véhicule pend sous le câble.
##
## Pièces animées (fonctions publiques, t ∈ [0, 1]) :
##   ouvrir_pince(t)   0 = mâchoires serrées sur le câble, 1 = ouvertes (gare)
##   garde_corps(t)    0 = relevé (embarquement), 1 = baissé (en ligne)
##   bulle(t)          0 = ouverte (relevée sur le dossier), 1 = fermée
##   portes(t)         0 = fermées, 1 = ouvertes (cabines)
##
## La pince : corps posé sur le câble, mâchoire fixe et mâchoire mobile
## serrées par des ressorts ; en gare, une CAME pousse le galet du levier, le
## levier comprime les ressorts et la mâchoire mobile s'écarte — le véhicule
## roule alors sur le RAIL par ses galets de roulement, et les PNEUS de la
## gare l'entraînent par sa plaque de friction.

@export var famille: String = "siege_doppelmayr_e98_6"

var _machoire: Node3D
var _ressorts: Array = []
## (funitel : les mâchoires mobiles des quatre pinces ; ailleurs, _machoire seule)
var _machoires: Array = []
var _galets_roul: Array = []      # galets du chariot du 3S (axe local X)
var _demi_chariots: Array = []    # 3S : demi-chariots avant et arrière (balanciers et galets), articulés en gare
var _chariot_articule: bool = false
## 3S d'après le modèle acheté (Chariot3S) : pièces animées des deux pinces, [levier, ressort, porte-galets, mors] × 2.
var _pieces_3s: Array = []


## 3S : pose des deux demi-chariots dans le repère du chariot (« Pince ») : [Transform3D, Transform3D] dans
## l'ordre de _demi_chariots ; vide = chariot droit (en ligne).
func articuler_chariot(poses: Array) -> void:
	if _demi_chariots.size() != 2:
		return
	if poses.is_empty():
		if not _chariot_articule:
			return
		_chariot_articule = false
		for k0 in range(2):
			(_demi_chariots[k0] as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, z_demi_chariot(k0)))
		return
	_chariot_articule = true
	for k in range(2):
		(_demi_chariots[k] as Node3D).transform = poses[k]


## Abscisse nominale (repère du chariot) du demi-chariot k.
func z_demi_chariot(k: int) -> float:
	return -Z_BALANCIER_3S if k == 0 else Z_BALANCIER_3S
## Rayon de roulement du galet du 3S, au fond de la gorge ; flasques à R_FLASQUE_CHARIOT : galets du modèle de la
## cabine 3S à l'échelle du chariot (Chariot3S.S, ESTIMÉE ; 0,19 et 0,22 estimés sur photo avant).
const R_GALET_CHARIOT: float = Chariot3S.R_GORGE_M * Chariot3S.S
const R_FLASQUE_CHARIOT: float = Chariot3S.R_FLASQUE_M * Chariot3S.S


## Le chariot a avancé de `ds` m sur les porteurs : ses galets tournent.
func rouler(ds: float) -> void:
	if _galets_roul.is_empty() or ds == 0.0:
		return
	for g in _galets_roul:
		(g as Node3D).rotate_object_local(Vector3.RIGHT, -ds / float(g.get_meta("r", R_GALET_CHARIOT)))
var _ressort_l0: float = 0.32
var _gc: Node3D
## Véhicule posé en miroir sur sa ligne (ligne qui monte à gauche) : les
## numéros sont contre-inversés pour rester lisibles.
var miroir: bool = false
## Livrée de la station (« Val d'Isère » : aigle et nom sur les caisses des
## télécabines et du 3S — photo d'une cabine de l'Olympique, retour d'utilisateur,
## 25/10/2026). Posée par la ligne.
var livree: String = ""
## Lieu inscrit sur les cabines hors Tignes et Val d'Isère (secteur de la ligne, LigneRemontee.quartier : « Val Thorens »,
## « Méribel »…) ; vide : rien d'écrit. Le nom seul, en lettres, jamais un logo.
var lieu: String = ""
## Logos relevés sur les photos de la ligne (LogosRemontees.liste) : [[logo, où, largeur], …], posés sur la caisse ou le siège.
var logos: Array = []
const Logos: GDScript = preload("res://scripts/logos_remontees.gd")
## Siège d'après un modèle 3D acheté (Modeles3D, res://modeles_prives/), choisi par la ligne (constructeur, année) :
## "" : le siège dessiné. Sans le fichier, le siège dessiné aussi.
var modele_siege: String = ""
## Caisse de télécabine d'après un modèle 3D acheté (« telecabine_oeuf »), choisie par la ligne ; "" : la dessinée.
var modele_cabine: String = ""
## Télécabine moderne dessinée (CabineModerne, choisie par la ligne) : skis debout dans les fentes du plancher.
const CabineModerne: GDScript = preload("res://scripts/cabine_moderne.gd")
const Cabine1974: GDScript = preload("res://scripts/cabine_1974.gd")
var skis_fentes: MultiMeshInstance3D = null
var pince_a108: bool = false            # pince A-108 (Tommeuses, Bollin, Fresse)
var teinte: String = ""                # caisse propre à la ligne : "gris", "noire" (sinon, celle de la famille)
var _skis_ranges: Array = []
var _etat_anim: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0, -1.0, -1.0])   # pince, garde-corps, bulle, portes    # skis au porte-skis des cabines (un par vantail)
var numero: int = 0
var _gc_releve: float = 2.40     # angle du garde-corps relevé (rad)
var _bulle: Node3D
var _portes: Array = []        # [nœud, position fermée, déplacement à l'ouverture]
## Commandes de gare (CommandesGare) : pièces mobiles (levier et tige des portes) et géométrie du galet, lue par la
## ligne pour dessiner les cames de ses gares.
var _commandes: Array = []
var commande: Dictionary = {}
var places: int = 6
var cabine: bool = false
## Dessus de la plaque de friction de la pince débrayable, au-dessus de
## l'axe du câble (les pneus du lanceur y appuient), et son décalage latéral.
## Partie SUSPENDUE (suspente + siège / caisse) : un pendule articulé sous la
## pince, en `pivot` (repère du véhicule). Balancement longitudinal (φ) et
## transversal (ψ) entretenu par les accélérations de la pince — freinage et
## lancement en gare, changements de pente aux pylônes, demi-tour sur la
## poulie — et amorti selon la masse (articulation, air).
var pivot: Vector3 = Vector3.ZERO
## Funitel : écart des deux tracteurs (m ; 0 : autre véhicule). Caisse de la grande cabine (famille « cabine_3s »),
## pendue au milieu par un cadre à quatre pinces, deux sur chaque câble (LigneRemontee.funitel).
var ecart_funitel: float = 0.0
## Funitel à va-et-vient : barres de liaison du cadre vers la cabine de devant (x) et de derrière (y) du même train,
## demi-écart des deux cabines (m) ; 0 : pas de voisine, ou train sans liaison (CabineFunitel.cadre).
var lien: Vector2 = Vector2.ZERO
## Couleur des ressorts de pince imposée par la cabine de funitel (CabineFunitel.FICHES) ; vide : celle du constructeur.
var ressort_pince: String = ""
## Cabine sans tige de guidage ni roulement (télécabine pulsée : pince fixe sous le chariot, LigneRemontee.chariot_pulse).
var sans_tige: bool = false
## Petite cabine de la télécabine pulsée (Panoramic Mont-Blanc) : Omega III de 4 places d'après photographies, caisse
## de l'Omega IV réduite dans le plan (plancher et quai inchangés) ; deux banquettes de 2 places face à face. Places :
## 4 (remontees-mecaniques.net, reportage 2451 : 12 trains de 3 cabines de 4 places). Réduction ESTIMÉE sur photos.
## Les occupants (passagers dessinés, joueur assis) se posent dans la caisse réduite (banc_modele --passagers) : ils
## étaient placés comme dans l'Omega IV de 10 places, jusqu'à 0,30 m hors des flancs (retour d'utilisateur du 11/12/2026).
const ECH_CAISSE_PULSE: Vector3 = Vector3(0.78, 1.0, 0.82)
const PLACES_PULSE: int = 4
## Largeur d'une place assise de cabine (m).
const PAS_PLACE_CABINE: float = 0.46
## Places de la fiche d'une télécabine des stations ouvertes par la porte (réglage « places_cabine » de la ligne ;
## 0 : la caisse de 10 places de la famille, comme à Tignes et Val d'Isère). La caisse est alors mise à la taille
## (echelle_places) : banquettes de places/2, caisse plus ou moins longue en travers du câble, plus large au-delà de
## 10 places (retour d'utilisateur du 15/12/2026 : « leur capacité n'est pas toujours la même »).
var places_cabine: int = 0
var masse: float = 650.0
var longueur_pendule: float = 2.6
## Pince → toit de la télécabine, mesuré en vidéo : Daille 1,46, Tovière 1,45, Solaise 1,65.
const H_SUSP_CABINE: float = 1.50
## Lignes à suspente plus longue (pince → toit, m) : Planpraz (retour d'essai 0.2.21, 19/12/2026 : « la cabine touche
## presque le câble » sur la forte pente du bas) : 2,20, longueur du bras du modèle Diamond (2,2 m), ESTIMÉ ; câble en
## gare relevé d'autant (LigneRemontee._reglages_trace), plancher au niveau du quai.
const H_SUSP_CABINE_LIGNES: Dictionary = {"tcd10_planpraz": 2.20}
## Pince → toit de cette télécabine (H_SUSP_CABINE, ou celle de sa ligne).
var h_susp_cabine: float = H_SUSP_CABINE


## Diamond de 8 et 10 places : 2,35 m, mesuré sur des photos presque de profil (retour d'essai du 21/12/2026) : du
## câble au haut des montants d'angle, 0,77 fois (0,73 à 0,79) la hauteur de la caisse du modèle, montants compris
## (2,65 m, montants 0,40 m au-dessus de l'origine de la caisse) ; bras du modèle à 0,9 fois sa longueur environ.
const H_SUSP_DIAMOND: float = 2.35


static func h_susp_cabine_ligne(nom: String, fam: String = "", places: int = 0) -> float:
	if nom not in OEUF_LIGNES and ((fam == "cabine_sigma_diamond" and places in [8, 10])
			or (fam == "cabine_diamond" and places in [0, 10])):
		return H_SUSP_DIAMOND
	return float(H_SUSP_CABINE_LIGNES.get(nom, H_SUSP_CABINE))


## Vantaux sans porte-skis (on embarque avec ses skis), avec des barres de garde : table SANS_PORTE_SKIS de la station.
var sans_porte_skis: bool = false


## Lignes à télécabines « œuf » 4 places (modèle acheté telecabine_oeuf), quelles que soient famille, année et places
## (demande d'utilisateur du 19/12/2026, « pas grave si ce n'est pas conforme ») : Chenus (Courchevel) et les TCD6 des
## Portes du Soleil Super Morzine, Panthiaz, Abondance (Essert) et Grande Terche. Caisse de 4 places dessinées
## (4 passagers au plus) ; débit de la ligne inchangé.
const OEUF_LIGNES: Array = ["tcd10_chenus", "tcd6_super_morzine", "tcd6_panthiaz", "tcd6_essert", "tcd6_grande_terche"]
var _susp: Node3D = null
var _pince: Node3D = null
var phi: float = 0.0
var psi: float = 0.0
## Équilibre du balancement latéral sous une charge excentrée. Tirage : passagers du brin montant ;
## joueur : NAN s'il n'est pas à bord. psi0 et limite_psi sont posés par la ligne avant balancer().
var psi0_tire: float = 0.0
var psi0_joueur: float = NAN
var psi0: float = 0.0
var limite_psi: float = INF
## Rappel du roulis d'un cadre tenu par deux câbles écartés (N·m/rad, LigneRemontee.raideur_roulis) ; 0 : un seul câble.
var raideur_psi: float = 0.0
## Air sur la ligne : vent dans le repère de la ligne (m/s) et ½·ρ·Cx·S du véhicule (kg/m), posés par la ligne avant
## balancer() (k_aire nul en gare : abrité). La traînée de l'air relatif (vent − vitesse du véhicule − vitesse du
## balancement) entre dans le pendule : penche sous le vent de travers ET de face, rafales, amortissement
## aérodynamique (quadratique, d'autant plus fort que le balancement est grand).
var vent_ligne: Vector3 = Vector3.ZERO
var k_aire: float = 0.0
## ½·ρ·Cx·S de travers (kg/m) ; < 0 : le même que k_aire (qui est alors celui de face ET de travers, comme avant le
## 27/12/2026). Un siège offre bien moins de prise de profil que de face.
var k_travers: float = -1.0


## Prise au vent du véhicule : Vector2(Cx·S de travers, Cx·S de face), en m², avec `pax` passagers. Force de traînée
## sur chaque axe : F = ½·ρ·Cx·S·u·|u| (u : air relatif sur cet axe, m/s ; ρ : Meteo.rho à l'altitude de la ligne).
## Aucune mesure en soufflerie publiée trouvée : surfaces tirées des cotes du jeu, Cx de corps non profilés (1,0 à
## 1,2 : plaque, cylindre, caisse à arêtes vives, Hoerner, Fluid-Dynamic Drag, 1965, ch. 3) — tout est ESTIMÉ.
##  - siège sans bulle, vide : de profil 0,6 m² (suspente, flanc de l'assise et du dossier, repose-pieds) ; de face
##    0,30 + 0,28 par place (dossier et assise ajourés, garde-corps, 0,25 m² × Cx 1,1 par place, plus la suspente) ;
##    par passager assis, skis aux pieds : + 0,35 de face (0,45 m² × Cx 1,0, moins le dossier qu'il cache) ; de profil
##    la rangée ne compte que pour un : + 0,5 dès le premier ;
##  - siège à bulle (fermée en ligne) : un corps plein, passagers ou non : de face 1,5 m de haut × (0,55 m par place
##    + 0,3) × Cx 1,0 ; de profil 1,3 m² × Cx 1,15 = 1,5 ;
##  - télécabine : caisse d'environ 2,0 × 2,1 m de flanc, Cx 1,05, plus la suspente : 4,4 à 10 places (la valeur
##    d'avant), 2,4 + 0,2 par place ; presque carrée en plan : la même de face ;
##  - cabine de 3S ou de funitel (≈ 3,6 m de long × 2,9 de large × 2,6 de haut, Cx 1,0) : 9,0 de travers (la valeur
##    d'avant), 7,5 de face ;
##  - benne de téléphérique : plancher de 1/6 m² par personne (norme des cabines debout), deux fois plus long que
##    large, 2,5 m de haut, Cx 1,1, plus suspente et chariot (2 m² de travers, 1 de face) : à 80 places, 16,2 m² de
##    travers et 8,1 de face ; à 150 places : 21,4 et 10,7 ;
##  - perche de téléski : PercheMeca.K_VENT (pendule à part).
func cxs_vent(pax: int = 0) -> Vector2:
	if famille.begins_with("perche"):
		return Vector2.ZERO
	if famille == "cabine_tph":
		return cxs_benne(places_benne if places_benne > 0 else places)
	if famille == "cabine_3s":
		return Vector2(9.0, 7.5)
	if cabine or famille.begins_with("cabine"):
		var s_c: float = 2.4 + 0.2 * float(clampi(places, 2, 16))
		return Vector2(s_c, s_c)
	if _bulle != null:
		return Vector2(1.5, 1.5 * (0.55 * float(places) + 0.3))
	return Vector2(0.6 + (0.5 if pax > 0 else 0.0), 0.30 + 0.28 * float(places) + 0.35 * float(mini(pax, places)))


## Benne de téléphérique de `n` places (voir cxs_vent). places_benne : capacité réelle, posée par Telepherique.
var places_benne: int = 0
static func cxs_benne(n: int) -> Vector2:
	var long: float = sqrt(maxf(float(n), 4.0) / 6.0 * 2.0)
	return Vector2(long * 2.5 * 1.1 + 2.0, long * 0.5 * 2.5 * 1.1 + 1.0)


## Pose l'air du moment avant balancer() : vent dans le repère de la ligne, masse volumique de l'air, passagers ;
## `abrite` (en gare) : pas de vent.
func poser_air(vent: Vector3, rho: float, pax: int, abrite: bool) -> void:
	vent_ligne = vent
	if abrite:
		k_aire = 0.0
		k_travers = 0.0
		return
	var c: Vector2 = cxs_vent(pax)
	k_travers = 0.5 * rho * c.x
	k_aire = 0.5 * rho * c.y
## Secousse de la pince débrayable (m/s, écart de vitesse câble / pneus du lanceur ou du ralentisseur quand la pince se
## ferme ou s'ouvre) ; 0 : pince fixe, pulsée. Posée par la ligne (DV_PINCE).
var dv_pince: float = 0.0
var _gare_prec: int = -1
var _dphi: float = 0.0
## Téléphérique : la suspente est articulée sur un axe en travers au flanc du chariot (retour d'essai du 15/12/2026 :
## « rigide, elle arrache tout ; elle doit pivoter sur un axe ») ; le frottement de l'axe l'entraîne un peu quand le
## chariot bascule sur le sabot d'un pylône, puis elle balance d'elle-même. Amortissement réduit de ce couplage : ESTIMÉ.
const COUPLAGE_AXE_TPH: float = 0.35
var _rx_prec: float = NAN
var _dpsi: float = 0.0
var _p_prec: Vector3 = Vector3.ZERO
var _v_prec: Vector3 = Vector3.ZERO
var _a_f: Vector3 = Vector3.ZERO
var _n_mes: int = 0

const DESCRIPTIONS: Dictionary = {
	"siege_doppelmayr_e98_6": ["Doppelmayr / Études de Transports E98, 6 places", 6, "doppelmayr"],
	"siege_doppelmayr_e98_8": ["Doppelmayr 8 places (Tommeuses)", 8, "doppelmayr"],
	"siege_doppelmayr_e98_4": ["Doppelmayr / Études de Transports E98, 4 places", 4, "doppelmayr"],
	"siege_doppelmayr_e98_4_bulle": ["E98 4 places à bulle (Lanches)", 4, "doppelmayr"],
	"siege_poma_ocr6": ["Poma OCR, 6 places", 6, "poma"],
	"siege_poma_arceau4": ["Poma « Arceau », 4 places", 4, "poma"],
	"siege_garaventa_sk6": ["Garaventa SK6, 6 places", 6, "garaventa"],
	"siege_bartholet_6": ["BMF-Bartholet, 6 places", 6, "bartholet"],
	"siege_leitner_4": ["Leitner, 4 places", 4, "leitner"],
	"siege_fixe_4": ["4 places à pince fixe", 4, "fixe"],
	"siege_fixe_3": ["3 places à pince fixe", 3, "fixe"],
	"siege_fixe_2": ["Biplace à pince fixe (arceau de rénovation)", 2, "fixe"],
	"cabine_omega4": ["CWA Omega IV, 8-10 places (pince Doppelmayr)", 10, "doppelmayr"],
	"cabine_diamond": ["Sigma Diamond EVO, 10 places (pince Poma)", 10, "poma"],
	"cabine_symphony": ["Sigma Symphony, 10 places (pince Poma)", 10, "poma"],
	# (stations de la porte : formes propres, 4 à 12 places — VehiculeRemontee.places_cabine)
	"cabine_sigma_diamond": ["Sigma Diamond, 4-12 places (pince Poma)", 10, "poma"],
	"cabine_sigma_symphony": ["Sigma Symphony, 4-10 places (pince Poma)", 10, "poma"],
	"cabine_ancienne": ["Cabine de 4-6 places des années 1970-1990 (pince débrayable)", 6, "poma"],
	"cabine_3s": ["CWA Zeta, 30 places (3S Doppelmayr)", 30, "3s"],
	"cabine_tph": ["Cabine de téléphérique va-et-vient (Von Roll), 80-115 places", 80, "tph"],
	"perche_enrouleur": ["Perche à enrouleur (téléski TKE)", 1, "fixe"],
	"perche_tbar": ["Perche biplace en T à enrouleur", 2, "fixe"],
	"perche_debrayable": ["Perche à assiette débrayable (TKD)", 1, "tkd"],
}


var _construit: bool = false


## Construit à l'entrée dans l'arbre seulement si personne ne l'a fait : un
## appel explicite à construire() juste après add_child() le refaisait (tout
## en double, et des pièces effacées restaient dans les listes).
## La ligne le construit elle-même après l'avoir posé : pas de construction à l'entrée dans l'arbre (sur le fil
## principal, chaque véhicule était construit deux fois, relevé du 07/11/2026).
var construit_par_la_ligne: bool = false


func _ready() -> void:
	if not _construit and not construit_par_la_ligne:
		construire()


func constructeur() -> String:
	return DESCRIPTIONS.get(famille, ["", 6, "doppelmayr"])[2]


## Pince de ce véhicule (PinceCable.nom_glb) : celle de son constructeur ; œuf du kit complet : la sienne.
func cle_pince() -> String:
	return "oeuf" if oeuf_complet() and Modeles3D.existe("pince_d") else constructeur()


## Modèles : un véhicule coûtait ~33 ms à fabriquer (pièces, fusion des
## maillages) — une image entière, et des centaines à l'approche des lignes
## (audit de fluidité, 26/10/2026). Chaque type (famille, miroir, livrée) a
## VARIANTES modèles numérotés au hasard, fabriqués une fois ; les autres
## véhicules en sont des copies, qui partagent les maillages.
const VARIANTES: int = 8
static var _numeros: Dictionary = {}      # type → numéros des variantes
static var _modeles: Dictionary = {}      # type|numéro → [Node3D hors arbre, références, valeurs]
## Caches partagés par tous les véhicules (_numeros, _modeles, _px_textes, _mats_texte, _cache_cabines) : remplis pendant
## la construction des lignes, qui tourne sur un fil par ligne (LigneRemontee.construction_en_fond) pendant que le fil
## principal en bâtit d'autres. Deux écritures à la fois dans un dictionnaire le corrompent : lu et écrit sous ce verrou,
## pour la seule recherche ou insertion (et le tirage des numéros : rien d'autre n'est appelé dessous, aucun autre verrou
## pris, aucune attente).
static var _caches_verrou: Mutex = Mutex.new()
## (_caisse_tph : sans elle, la caisse ronde d'un véhicule copié d'un modèle ne tournait pas — seule la première ligne
## bâtie d'une même livrée tournait, pas le second tronçon)
const REFS: Array = ["_machoire", "_gc", "_bulle", "_susp", "_pince", "_corde", "_perche_tige", "_bras", "_assiette",
	"_ressort_tkd", "_bas_tkd", "_attache_tkd", "_levier_tkd", "_anneaux_tkd", "_caisse_tph", "skis_fentes"]
const LISTES: Array = ["_ressorts", "_galets_roul", "_skis_ranges", "_coulisses", "_demi_chariots", "_paires_tph", "_machoires",
	"_commandes", "_pieces_3s"]
const VALEURS: Array = ["ecart_tkd", "places", "cabine", "pivot", "masse", "longueur_pendule", "_gc_releve", "_ressort_l0", "_etat_anim",
	"commande"]


## Modèles libérés en quittant le jeu.
static func vider_modeles() -> void:
	_caches_verrou.lock()
	var l: Array = _modeles.values()
	_modeles.clear()
	_caches_verrou.unlock()
	for md in l:
		((md as Array)[0] as Node).free()


## Range le modèle fabriqué ; une autre ligne a rangé le même type entre-temps (fil) : le sien est gardé, celui-ci libéré.
static func _ranger_modele(cle: String, md: Array) -> void:
	_caches_verrou.lock()
	var deja: bool = _modeles.has(cle)
	if not deja:
		_modeles[cle] = md
	_caches_verrou.unlock()
	if deja:
		(md[0] as Node).free()


## (tout réglage qui change le dessin entre dans la clé : sans « 1p » et « nacelle », la nacelle de service de l'Aiguille du
## Midi pouvait copier la cabine à deux porteurs d'une autre ligne construite avant elle, à 35 cm de son câble — 30/12/2026)
func _type() -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%s" % [famille, str(miroir), livree, teinte, str(pince_a108), style_tph, str(cote_tph), lieu] \
		+ ("|pulse" if sans_tige else "") + ("|%d" % places_cabine if places_cabine > 0 else "") + ("|2e" if deux_etages else "") \
		+ ("|hs%.2f" % h_susp_cabine if h_susp_cabine != H_SUSP_CABINE else "") \
		+ ("|sans_porte_skis" if sans_porte_skis else "") \
		+ ("|sans_inscription" if famille == "cabine_tph" and not inscription_tph else "") \
		+ ("|midi:" + ",".join(midi_altitudes) if not midi_altitudes.is_empty() else "") \
		+ ("|1p" if porteur_unique else "") + ("|nacelle" if nacelle_service else "") + ("|ch:" + style_chariot if style_chariot != "" else "") \
		+ ("|mono:" + str(mono_altitudes) if not mono_altitudes.is_empty() else "") \
		+ ("|" + modele_siege if not modele_siege.is_empty() else "") \
		+ ("|" + modele_cabine if not modele_cabine.is_empty() else "") \
		+ ("|logos%d" % hash(logos) if not logos.is_empty() else "") \
		+ ("|funitel%.2f|%s" % [ecart_funitel, lien] if ecart_funitel > 0.0 else "")       # (sans elle, un funitel copiait la cabine du 3S fabriquée avant lui)


func construire() -> void:
	var cle: String = _debut_construction()
	if cle == "":
		return
	for f in _phases_fabrication():
		(f as Callable).call()
	_ranger_modele(cle, _modele())


## construire() en étapes (pince, corps, fin et fusion), `pause` attendue entre deux : la fabrication d'un modèle
## faisait 7 à 11 ms d'un bloc sur le fil principal (relevé du 07/11/2026). Une copie de modèle reste d'un trait.
func construire_par_tranches(pause: Callable) -> void:
	var cle: String = _debut_construction()
	if cle == "":
		return
	for f in _phases_fabrication():
		(f as Callable).call()
		await pause.call()
	_ranger_modele(cle, _modele())


## Vide le véhicule, tire son numéro ; copie le modèle s'il existe (rend ""), sinon rend la clé du modèle à fabriquer.
## Bancs (empreintes) : numéros non tirés au sort (tous 1). Le modèle des véhicules lointains reprend le premier
## véhicule de la ligne, numéro compris : tiré au sort, il changeait l'empreinte d'une passe à l'autre.
static var NUMEROS_FIXES: bool = false


func _debut_construction() -> String:
	_construit = true
	for c in get_children():
		remove_child(c)
		c.queue_free()
	# un seul numéro par véhicule, sur la pince comme sur le siège (la pince
	# en portait un autre — retour d'utilisateur, 23/10/2026 : « numéro fantôme »)
	if numero <= 0 and NUMEROS_FIXES:
		numero = 1
	if numero <= 0:
		var ty: String = _type()
		_caches_verrou.lock()
		if not _numeros.has(ty):
			var l: Array = []
			for k in range(VARIANTES):
				l.append(randi() % {"siege_bartholet_6": 81, "cabine_3s": 24}.get(famille, 120) + 1)
			_numeros[ty] = l
		var nums: Array = _numeros[ty]
		_caches_verrou.unlock()
		numero = nums.pick_random()
	# (le numéro n'entre plus dans le modèle : il est posé à part, véhicule par véhicule — poser_numero)
	var cle: String = "%s|%d" % [_type(), 0]
	_caches_verrou.lock()
	var md: Array = _modeles.get(cle, [])
	_caches_verrou.unlock()
	if not md.is_empty():
		_copier(md)
		return ""
	return cle


## Numéro du véhicule sur ses plaques (retour d'essai PC/PWA du 01/12/2026 : « les numéros de siège se suivent dans
## l'ordre croissant », la ligne les distribue : LigneRemontee._numeroter_vehicules) : les maillages de texte marqués
## par _numero, hors fusion, refaits au nouveau numéro (partagés par texte et taille).
func poser_numero(n: int) -> void:
	numero = n
	var pile: Array = [self]
	while not pile.is_empty():
		var nd: Node = pile.pop_back()
		pile.append_array(nd.get_children())
		if nd is MeshInstance3D and nd.has_meta("numero_format"):
			var tp: Array = nd.get_meta("numero_taille")
			(nd as MeshInstance3D).mesh = RemonteeKit.maillage_texte(String(nd.get_meta("numero_format")) % n, int(tp[0]), float(tp[1]), 2.0)


## Copie détachée des pièces, et où retrouver les références.
func _modele() -> Array:
	var m: Node3D = Node3D.new()
	for c in get_children():
		m.add_child(c.duplicate())
	var refs: Dictionary = {}
	for r in REFS:
		var n: Node = get(r)
		if n != null:
			refs[r] = _indices(n)
	for r in LISTES:
		refs[r] = (get(r) as Array).map(func(n: Node) -> PackedInt32Array: return _indices(n))
	refs["_portes"] = _portes.map(func(e: Array) -> Array: return [_indices(e[0]), e[1], e[2]])
	var val: Dictionary = {}
	for r in VALEURS:
		val[r] = get(r)
	return [m, refs, val]


func _copier(md: Array) -> void:
	for c in (md[0] as Node3D).get_children():
		add_child(c.duplicate())
	var refs: Dictionary = md[1]
	for r in REFS:
		set(r, _par_indices(refs[r]) if refs.has(r) else null)
	for r in LISTES:
		set(r, (refs[r] as Array).map(func(ix: PackedInt32Array) -> Node: return _par_indices(ix)))
	_portes = (refs["_portes"] as Array).map(func(e: Array) -> Array: return [_par_indices(e[0]), e[1], e[2]])
	var val: Dictionary = md[2]
	for r in VALEURS:
		var x: Variant = val[r]
		set(r, (x as PackedFloat32Array).duplicate() if x is PackedFloat32Array else x)


## Place d'un nœud dans l'arbre du véhicule (rangs des enfants) : les nœuds
## sans nom en reçoivent un autre à chaque copie, les rangs restent.
func _indices(n: Node) -> PackedInt32Array:
	var ix: PackedInt32Array = PackedInt32Array()
	while n != self and n != null:
		ix.insert(0, n.get_index())
		n = n.get_parent()
	return ix


func _par_indices(ix: PackedInt32Array) -> Node:
	var n: Node = self
	for k in ix:
		n = n.get_child(k)
	return n


## Fabrication complète (le premier véhicule de chaque variante), en trois étapes : pince, corps, fin.
## (fusion en trois étapes, et la Zeta du 3S en deux : 24 ms d'un bloc pour sa fabrication, relevé du 08/11/2026)
func _phases_fabrication() -> Array:
	var corps: Array = [CabineFunitel.cadre.bind(self) if ecart_funitel > 0.0 else _zeta_chariot, _zeta_caisse] if famille == "cabine_3s" \
		else [_fabriquer_corps]
	return [_fabriquer_pince] + _phases_caisse() + corps + [_fabriquer_fin, _poser_logos, _fusion_pince, _fusion_suspendu, _fusion_pieces]


## Caches de la caisse calculés d'avance, chacun dans sa propre étape : maillage de la caisse, numéro, nom de la
## station, aigle. Le premier modèle d'une ligne les faisait dans la même tranche que la caisse (26,7 ms d'un bloc
## pour la première cabine de la Daille, relevé du 10/11/2026 ; un texte seul : 5 à 9 ms). Rien n'est posé ici :
## les pièces viennent ensuite des mêmes caches, à l'identique.
func _phases_caisse() -> Array:
	if not famille.begins_with("cabine") or famille == "cabine_tph":
		return []
	var ph: Array = [_maillage_cabine.bind(famille, teinte)]
	var px_no: float = 0.0034 if famille == "cabine_3s" else 0.0018
	ph.append(RemonteeKit.maillage_texte.bind(("%d" if famille == "cabine_3s" else "%02d") % numero, 56, px_no, 2.0))
	if not logos.is_empty() or (livree != "Val d'Isère" and livree != "Tignes"):
		return ph
	var nom: String = "TIGNES" if livree == "Tignes" else "Val d'Isère"
	for e in logo_elements(famille, livree, -1.0):
		if String(e[0]) == "nom":
			ph.append(RemonteeKit.maillage_texte.bind(nom, 64, _px_pour(nom, e[4]), 2.0))
		elif String(e[0]) == "aigle":
			ph.append(_aigle)
	return ph


func _fabriquer_pince() -> void:
	_ressorts.clear()
	_galets_roul.clear()
	_demi_chariots.clear()
	_paires_tph.clear()
	_machoires.clear()
	_portes.clear()
	_skis_ranges.clear()
	skis_fentes = null
	_commandes.clear()
	_pieces_3s.clear()
	commande = {}
	_etat_anim = PackedFloat32Array([-1.0, -1.0, -1.0, -1.0])
	places = DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	cabine = famille.begins_with("cabine")
	if petite_cabine():
		places = PLACES_PULSE
	elif cabine and places_cabine > 0:
		places = places_cabine
	if famille.begins_with("perche") or famille == "cabine_3s" or famille == "cabine_tph":
		return
	if constructeur() == "fixe":
		_pince_fixe()
	elif Cabine1974.est(modele_cabine):
		Cabine1974.pince(self)
	else:
		_pince_debrayable()


func _fabriquer_corps() -> void:
	if famille.begins_with("perche"):
		_perche()
	elif famille == "cabine_3s" or famille == "cabine_tph":
		_grande_cabine()
	elif cabine:
		_cabine()
	else:
		_siege()


func _fabriquer_fin() -> void:
	# partie suspendue sous le pivot
	_pince = get_node_or_null("Pince") as Node3D
	_susp = Node3D.new()
	_susp.name = "Suspendu"
	_susp.position = pivot
	var enfants: Array = get_children()
	add_child(_susp)
	for c in enfants:
		if c == _pince or not (c is Node3D):
			continue
		remove_child(c)
		_susp.add_child(c)
		(c as Node3D).position -= pivot
	# masse à vide (pince comprise) et longueur du pendule jusqu'au centre de gravité
	if cabine or famille == "cabine_3s" or famille == "cabine_tph":
		# masse : la même que pour le câble (TPH 4 500 kg, Telepherique.masse_vehicule) ; longueur jusqu'au
		# centre de gravité du pendule composé (suspente + demi-caisse + giration, audit du 14/11/2026)
		masse = 2950.0 if famille == "cabine_3s" else (4500.0 if famille == "cabine_tph" else 850.0)
		longueur_pendule = 4.36 if famille == "cabine_3s" else (7.0 if famille == "cabine_tph" else 3.0)
		if ecart_funitel > 0.0:
			# (quatre pinces sur deux câbles : la cabine balance à peine ; suspente plus longue, balancement plus lent)
			longueur_pendule = 0.75 + CabineFunitel.suspente(teinte) * 0.65
			masse = float(CabineFunitel.fiche(teinte).get("masse", masse))
		if _a_deux_etages():
			# cabine à deux niveaux : sa masse et son pendule
			masse = CabineDeuxEtages.MASSE_VIDE
			longueur_pendule = CabineDeuxEtages.LONGUEUR_PENDULE
		elif famille == "cabine_tph":
			longueur_pendule += h_susp_tph() - H_SUSP_TPH      # (suspente plus courte, balancement plus vif)
	elif famille.begins_with("perche"):
		masse = 25.0
		longueur_pendule = 1.6
	else:
		masse = 95.0 * places + 80.0
		longueur_pendule = _haut_suspente() + 0.75
	ouvrir_pince(0.0)
	garde_corps(1.0)
	bulle(1.0)
	portes(0.0)


## Pièces animées, gardées hors de la fusion des pièces fixes.
func _a_garder() -> Array:
	var garder: Array = []
	for n in [_machoire, _gc, _bulle, _corde, _perche_tige]:
		if n != null:
			garder.append(n)
	for r in _ressorts + _machoires:
		garder.append(r)
	# (pince des œufs : les galets de levier roulent sur la rampe, GareOeuf)
	for m in _machoires + [_machoire]:
		if m != null and (m as Node3D).get_meta("geo", {}).has("z_leviers") and m.has_node("GaletCame"):
			garder.append(m.get_node("GaletCame"))
	for g in _galets_roul:
		garder.append(g)
	for dc in _demi_chariots:
		garder.append(dc)
	for pt in _paires_tph + _demi_tph:
		garder.append(pt)
	for p in _portes:
		garder.append(p[0])
	for c in _commandes + _pieces_3s:
		garder.append(c)
	# (caisse ronde : elle tourne d'un bloc, portes comprises ; fusionnée dans les pièces fixes, seules les portes tournaient)
	if _caisse_tph != null and is_instance_valid(_caisse_tph):
		garder.append(_caisse_tph)
	# perche télescopique du TKD : chaque élément coulisse dans le précédent, l'assiette au bout
	for c in _coulisses:
		garder.append(c)
	if _assiette != null:
		garder.append(_assiette)
	# (enrouleur : bras, boîtier et goulotte tournent avec la perche)
	for n2 in [_ressort_tkd, _bas_tkd, _attache_tkd, _levier_tkd, _anneaux_tkd, _bras if _corde != null else null]:
		if n2 != null:
			garder.append(n2)
	return garder


## Fusion des pièces fixes (un appel de dessin par matériau) ; les pièces
## animées restent à part, chacune fusionnée en elle-même.
func _fusion_pince() -> void:
	if _pince != null:
		MeshMerge.merge(_pince, _a_garder(), "Pince", true)


func _fusion_suspendu() -> void:
	MeshMerge.merge(_susp, _a_garder(), "Vehicule", true)


func _fusion_pieces() -> void:
	var gardees: Array = _a_garder()
	for n in gardees:
		# (skis rangés : affichés à la demande ; les autres pièces gardées qu'elle contient restent à part —
		# les éléments emboîtés de la perche télescopique)
		var garde_n: Array = _skis_ranges.duplicate()
		for g2 in gardees:
			if g2 != n:
				garde_n.append(g2)
		MeshMerge.merge(n, garde_n, "Piece", true)
	for n in _skis_ranges:
		MeshMerge.merge(n, [], "Skis", true)
	# pièces de détail, invisibles de loin (audit de fluidité, 26/10/2026 : 36 000
	# objets à dessiner au pied des pistes, 7 sur 10 par siège sont ces pièces) ;
	# les portes et la bulle restent : sans elles, la cabine serait trouée
	for n in [_machoire, _gc] + _machoires + _ressorts + _galets_roul + _skis_ranges + _commandes:
		if n != null:
			(n as Node).set_meta("detail", true)


# --- pinces ---------------------------------------------------------------------

func _couleur_ressorts() -> String:
	match constructeur():
		"bartholet":
			# pince BMF du Marmottes Express (2008) : un gros ressort rouge à
			# chaque bout (photos de la ligne) ; les K3 Bartholet récentes ont
			# deux ressorts jaunes
			return "rouge_ressort"
		"garaventa":
			return "bleu_ressort"        # « deux ressorts bleus » (AK 460)
		"poma":
			return "acier_noir"
		_:
			return "rouge_ressort"


## Pince débrayable, d'après les pinces Doppelmayr D-Line et A108 (photos de
## maquettes à l'échelle 1) : un corps en aluminium coulé qui enserre le câble
## par-dessus, prolongé aux deux bouts par des gaines noires coniques ; deux
## paquets de gros ressorts hélicoïdaux (un à chaque bout, deux ressorts
## côte à côte) qui serrent les mâchoires ; le bras du levier d'ouverture et
## son galet ; deux galets de roulement en polyuréthane blanc (rail de gare),
## un galet de guidage ; la longue plaque de friction noire crantée sur
## laquelle appuient les pneus de la gare. La suspente part du côté
## extérieur (X+). Couleurs des ressorts selon le constructeur.
## Pince débrayable, sur le modèle de la Doppelmayr A-108 (toutes les lignes débrayables, sur demande de l'utilisateur, 03/11/2026), d'après les photos de l'utilisateur et
## son explication (02/11/2026) : corps gris COURT, qui ne descend pas sous le câble ; une pièce
## articulée en bas du corps pince le câble d'un côté et, de l'autre, remonte vers l'arrière où
## DEUX ressorts bleus, derrière le corps et sans le traverser, la poussent vers le haut.
## Repère : câble à l'origine le long de Z, suspente à X+, patin à A108_Y_PATIN (pneus du lanceur).
## Patin décalé vers les ressorts : au-dessus du câble, il passerait sous les galets de
## compression (retour d'utilisateur, 03/11/2026) ; assez haut pour rester au-dessus d'eux.
const A108_X_PATIN: float = 0.17
const A108_Y_PATIN: float = 0.26
## Galets de roulement sur le rail de gare, plus petits et plus bas, sous les ressorts.
const A108_X_GALET: float = 0.22
const A108_Y_GALET: float = 0.05
const A108_R_GALET: float = 0.065
## Articulation et roue de came, en position fermée (repère de la pince).
const A108_ARTICULATION: Vector2 = PinceCable.ARTICULATION
const A108_ROUE: Vector3 = Vector3(0.2930, 0.3144, 0)    # 0,43 m le long du bras, depuis l'articulation (PinceCable.ROUE)
const A108_R_ROUE: float = PinceCable.R_ROUE
const A108_OUVERTURE: float = PinceCable.ANGLE_MAX       # rad (0,45 avant le 16/12/2026 : mors soulevé de 4,4 cm)
## Articulation du bras de suspente : à la hauteur du mors, du côté opposé. Au-dessus du rail de gare, qui
## passe entre elle et le corps : le siège et le rail ne bougent pas, seul le centre du balancement descend.
const A108_PIVOT: Vector3 = Vector3(0.30, 0.03, 0)
## Roulement au bout de la tige, derrière l'articulation : axe le long de la tige, il entre dans le guide
## évasé de l'entrée de gare, qui ramène le balancement latéral à zéro avant le débrayage.
const A108_X_ROULEMENT: float = 0.79
const A108_R_ROULEMENT: float = 0.08


func _pince_debrayable() -> void:
	var p: Node3D = Node3D.new()
	p.name = "Pince"
	add_child(p)
	_machoire = _pince_debrayable_dans(p)


## Une pince débrayable (câble à l'origine, le long de z ; corps du côté +x) bâtie dans `p` ; rend sa mâchoire mobile.
## Sert seule (télésièges, télécabines) et quatre fois sur le cadre du funitel.
func _pince_debrayable_dans(p: Node3D) -> Node3D:
	var corps_m: String = "acier_noir" if constructeur() == "poma" else "alu_pince"
	var rc: String = "bleu_ressort" if pince_a108 else _couleur_ressorts()
	if rc == "rouge_ressort" and constructeur() != "bartholet":
		rc = "ressort_gris"
	if ressort_pince != "":
		rc = ressort_pince                # (funitels : couleur relevée ligne par ligne)
	# pince à pièces séparées du dépôt (PinceCable.debrayable_glb) ; sans le fichier, le dessin ci-dessous
	var pg: Array = PinceCable.debrayable_glb(self, p, corps_m, rc)
	if not pg.is_empty():
		_ressorts.append_array(pg[1])
		_galets_roul.append_array(pg[2])
		if pg.size() > 3:
			_machoires.append_array(pg[3])
		return pg[0]
	var L: float = 0.30
	var travers: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	# corps : au-dessus et derrière le câble, rien sous sa génératrice basse
	# au droit du câble, seulement les mors et une semelle mince : le gros du corps est à côté
	# (x > 0,09), hors de la largeur des galets de compression, qui appuient sur le câble
	RemonteeKit.boite_en(p, Vector3(0.08, 0.075, L), Vector3(0.13, 0.055, 0), corps_m)
	RemonteeKit.boite_en(p, Vector3(0.135, 0.016, 0.23), Vector3(0.0225, 0.034, 0), corps_m)
	_mors(p, -1.0, Vector3.ZERO, corps_m)          # mors fixe
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(p, Vector3(0, 0, sz * L * 0.5), Vector3(0, 0, sz * (L * 0.5 + 0.34)), 0.055, 0.0245, "noir_mat", 12)
	# pièce articulée en bas du corps : côté câble le mors mobile, côté arrière le bras
	# qui remonte entre les deux ressorts jusqu'au galet de came
	var h: Vector3 = Vector3(A108_ARTICULATION.x, A108_ARTICULATION.y, 0)
	RemonteeKit.cylindre(p, 0.018, 0.018, 0.26, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), h), "acier_noir", 10)
	var mach: Node3D = Node3D.new()
	mach.name = "MachoireMobile"
	mach.position = h
	p.add_child(mach)
	_mors(mach, 1.0, -h, corps_m)
	RemonteeKit.poutre(mach, Vector3(-0.06, 0.0, 0), Vector3(0.0, 0.0, 0), 0.04, 0.03, corps_m, Vector3.BACK)
	# pinces Poma / Leitner (hors A-108) : levier, galets et ressorts de la pince du modèle acheté s'il est là
	var mod: Dictionary = PinceCable.pieces_levier(rc) if constructeur() in ["poma", "leitner"] and not pince_a108 else {}
	# bras et galet de came ; deux ressorts côte à côte, de la coupelle du bras à une coupelle fixe sur le dos du
	# corps : ils se compriment le long de leur axe quand le rail pousse le galet (PinceCable, « mécanismes réels »)
	PinceCable.bras(mach, mod)
	_ressorts.append_array(PinceCable.mecanisme(p, mach, corps_m, rc, mod))
	# chape du bras de suspente : du bas du corps à l'articulation, au niveau du mors et au-dessus du rail
	RemonteeKit.boite_en(p, Vector3(0.20, 0.05, 0.13), Vector3(0.20, A108_PIVOT.y, 0), "acier_noir")
	RemonteeKit.cylindre(p, 0.028, 0.028, 0.17, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), A108_PIVOT), "acier", 10)
	# galets de roulement sur le rail de gare, en tête et en queue
	for sz in [-1.0, 1.0]:
		RemonteeKit.cylindre(p, 0.016, 0.016, 0.12, Transform3D(travers, Vector3(A108_X_GALET - 0.05, A108_Y_GALET, sz * 0.19)), corps_m, 8)
		# (pivot à part : ils tournent sur le rail de gare, PinceCable.rouler_en_gare)
		_galets_roul.append(PinceCable.galet_roulant(p, Vector3(A108_X_GALET, A108_Y_GALET, sz * 0.19), A108_R_GALET, 0.03, "polyurethane", mod))
	# patin noir au-dessus de la pince, le long du câble : les pneus du lanceur roulent dessus
	# et font avancer le siège (et non au-dessus des ressorts ; retour d'utilisateur, 02/11/2026)
	RemonteeKit.boite_en(p, Vector3(0.07, A108_Y_PATIN - 0.09, 0.05), Vector3(A108_X_PATIN, (A108_Y_PATIN + 0.09) * 0.5, 0.0), corps_m)
	RemonteeKit.boite_en(p, Vector3(0.10, 0.025, 0.72), Vector3(A108_X_PATIN, A108_Y_PATIN - 0.0125, 0), "noir_mat")
	for sz in [-1.0, 1.0]:
		RemonteeKit.poutre(p, Vector3(A108_X_PATIN, A108_Y_PATIN - 0.03, sz * 0.36), Vector3(A108_X_PATIN, 0.06, sz * 0.52), 0.07, 0.015, "noir_mat", Vector3.UP)
	return mach


## Mors de la pince (retour d'essai du 03/12/2026 : « la pince est ronde pour matcher pile avec le diamètre du câble, et
## elle ne serre pas le bas, rien ne dépasse sous le câble ») : demi-coquille au rayon du câble, du dessus jusqu'à 15° de
## part et d'autre du bas, coupée à plat au ras de la génératrice basse.
const MORS_R: float = 0.0235
const MORS_R_EXT: float = 0.044
const MORS_L: float = 0.23
const MORS_OUVERT: float = PI / 12.0
static var _mors_mailles: Dictionary = {}


func _mors(parent: Node3D, cote: float, c: Vector3, matiere: String) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	RemonteeKit.verrou.lock()
	if not _mors_mailles.has(cote):
		_mors_mailles[cote] = _maille_mors(cote)
	mi.mesh = _mors_mailles[cote]
	RemonteeKit.verrou.unlock()
	mi.material_override = RemonteeKit.mat(matiere)
	mi.position = c
	parent.add_child(mi)


static func _maille_mors(cote: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 10
	var y_bas: float = -MORS_R * cos(MORS_OUVERT)
	var sec: Array = []           # [intérieur, extérieur], du bas vers le dessus
	for k in range(n + 1):
		var a: float = lerpf(MORS_OUVERT, PI - 0.05, float(k) / float(n))
		var u: Vector2 = Vector2(cote * sin(a), -cos(a))
		var e: Vector2 = u * MORS_R_EXT
		if e.y < y_bas:
			e = Vector2(cote * sqrt(MORS_R_EXT * MORS_R_EXT - y_bas * y_bas), y_bas)
		sec.append([u * MORS_R, e])
	var z: float = MORS_L * 0.5
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for v in ([a, b, c, a, c, d] if cote < 0.0 else [a, c, b, a, d, c]):
			st.add_vertex(v)
	for k2 in range(n):
		var i0: Vector2 = sec[k2][0]
		var e0: Vector2 = sec[k2][1]
		var i1: Vector2 = sec[k2 + 1][0]
		var e1: Vector2 = sec[k2 + 1][1]
		quad.call(Vector3(e0.x, e0.y, -z), Vector3(e0.x, e0.y, z), Vector3(e1.x, e1.y, z), Vector3(e1.x, e1.y, -z))
		quad.call(Vector3(i0.x, i0.y, z), Vector3(i0.x, i0.y, -z), Vector3(i1.x, i1.y, -z), Vector3(i1.x, i1.y, z))
		quad.call(Vector3(i0.x, i0.y, -z), Vector3(e0.x, e0.y, -z), Vector3(e1.x, e1.y, -z), Vector3(i1.x, i1.y, -z))
		quad.call(Vector3(e0.x, e0.y, z), Vector3(i0.x, i0.y, z), Vector3(i1.x, i1.y, z), Vector3(e1.x, e1.y, z))
	var ib: Vector2 = sec[0][0]
	var eb: Vector2 = sec[0][1]
	quad.call(Vector3(ib.x, ib.y, -z), Vector3(ib.x, ib.y, z), Vector3(eb.x, eb.y, z), Vector3(eb.x, eb.y, -z))
	st.generate_normals()
	return st.commit()


## Milieu de la suspente (repère du véhicule, axe de la barre) : levier de commande des portes ou du garde-corps
## (CommandesGare), posé par chaque dessin de suspente ; Vector3.INF : sur la pince, comme avant.
var _mi_suspente: Vector3 = Vector3.INF


## Levier de commande au milieu de la suspente : axe 6 cm dehors de la barre, dans son plan (décalé en travers, le
## balancement longitudinal le levait ou le baissait de ~1 cm sur la came : banc_commandes, siège à bulle).
func _pivot_levier_mi() -> Vector3:
	var m: Vector3 = _mi_suspente
	return Vector3(m.x + 0.06, m.y, m.z)


## Attache de la suspente sous une pince débrayable : celle du modèle du vendeur (PinceCable.attache_suspente, sous le
## corps) ; sans le modèle, A108_PIVOT. C'est aussi le centre du balancement (pivot).
func _attache_debrayable() -> Vector3:
	var t: Vector3 = PinceCable.attache_suspente(cle_pince())
	return t if t.is_finite() else A108_PIVOT


## Haut du bras dans la pince du modèle (PinceCable.attache_suspente : axe au milieu de la pièce qui le reçoit) : œil du
## bras de part et d'autre de cette pièce, autour de l'axe du balancement (le long du câble), et l'axe qui le traverse ;
## pièces de la partie suspendue (elles balancent avec le bras). Œil Ø 90 mm, axe Ø 36 mm : ESTIMÉS (photos de
## pinces de télécabine, bras serré dans la pince par un axe traversant). Rien sans le modèle (dessin du moteur : chape
## et axe A108_PIVOT) ni pour l'œuf (douille du bras dans le prolongement de la poutre de pince_d).
func _oeil_bras() -> void:
	var g: Dictionary = PinceCable.geo(cle_pince())
	if not g.has("suspente") or cle_pince() == "oeuf" or constructeur() == "fixe":
		return
	var leger: bool = OS.has_feature("web") or PerfManager.allege
	var le_long: Basis = Basis(Vector3.RIGHT, PI * 0.5)
	RemonteeKit.cylindre(self, 0.045, 0.045, 0.12, Transform3D(le_long, pivot), "acier_noir", 8 if leger else 14)
	RemonteeKit.cylindre(self, 0.018, 0.018, 0.17, Transform3D(le_long, pivot), "acier", 6 if leger else 10)


## Sur la partie suspendue : épaule du bras, tige galvanisée vers l'extérieur, peigne noir et roulement.
## Fusionnée avec le reste du véhicule : aucun objet à dessiner de plus.
func _tige_guidage() -> void:
	if PinceCable.geo(cle_pince()).has("pivot"):
		return          # (pince du modèle privé : son bras va jusqu'à la tête de suspente, rien du dessin du moteur par-dessus)
	var t: Node3D = Node3D.new()
	t.name = "Tige"
	add_child(t)
	var y: float = A108_PIVOT.y
	var travers: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	# épaule : tête forgée du modèle de pince s'il est là (PinceCable.epaule), sinon un bloc
	if not PinceCable.epaule(self, t):
		RemonteeKit.boite_en(t, Vector3(0.19, 0.17, 0.13), Vector3(0.45, y - 0.045, 0), "noir_mat")
	RemonteeKit.cylindre(t, 0.042, 0.03, 0.22, Transform3D(travers, Vector3(0.645, y, 0)), "galva_pylone", 10)
	RemonteeKit.cylindre(t, 0.056, 0.056, 0.025, Transform3D(travers, Vector3(0.555, y, 0)), "galva_pylone", 10)
	# peigne de contact, juste derrière le roulement : semelle et dents pointées vers le bas
	RemonteeKit.boite_en(t, Vector3(0.03, 0.05, 0.13), Vector3(0.735, y - 0.05, 0), "noir_mat")
	for k in range(5):
		RemonteeKit.boite_en(t, Vector3(0.016, 0.05, 0.012), Vector3(0.735, y - 0.10, -0.052 + k * 0.026), "noir_mat")
	RemonteeKit.cylindre(t, A108_R_ROULEMENT, A108_R_ROULEMENT, 0.06, Transform3D(travers, Vector3(A108_X_ROULEMENT, y, 0)), "polyurethane", 16)


## Numéro lisible À L'ENDROIT : une étiquette d'un seul côté (vue de dos,
## elle s'effaçait en miroir — retour d'utilisateur, 23/10/2026), contre-
## inversée sur les véhicules en miroir ; `rot` oriente sa face (autour de Y).
func _numero(parent: Node3D, texte: String, pos: Vector3, rot: float, taille: int, px: float, coul: Color, incl: float = 0.0,
		format_no: String = "") -> void:
	# maillage de texte (TextMesh), partagé par texte et taille, fusionné avec
	# le véhicule : des centaines de Label3D qui bougent coûtaient ~25 ms par
	# image au pied de Solaise
	# (figé en ArrayMesh sur le fil de construction : un TextMesh gardé renvoyait sa mise en forme au fil
	# principal, un appel différé par numéro, relevé du 07/11/2026)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = RemonteeKit.maillage_texte(texte, taille, px, 2.0)
	mi.material_override = _mat_texte(coul)
	mi.position = pos
	mi.rotation = Vector3(incl, rot, 0)
	if miroir:
		# le miroir du véhicule (x → −x) garde la face au bon endroit mais
		# inverse le texte : une seconde symétrie en x le remet à l'endroit
		mi.scale = Vector3(-1, 1, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if format_no != "":
		# numéro du véhicule : hors de la fusion et du modèle partagé, il est reposé par véhicule (poser_numero)
		mi.set_meta("numero_format", format_no)
		mi.set_meta("numero_taille", [taille, px])
		mi.set_meta(MeshMerge.SANS_FUSION, true)
		mi.visibility_range_end = 70.0
	parent.add_child(mi)


## Aigle héraldique (silhouette générique, ailes déployées) et nom de la
## station sur la caisse : face opposée aux portes et faces avant/arrière,
## au milieu du panneau sous les vitres.
static var _tex_aigle: ImageTexture = null
## (caches statiques remplis depuis les fils de construction : sous verrou — relevé du simulateur du funiculaire,
## 15/12/2026, en plus de ceux de l'audit I2 ; aucun await ni autre verrou dessous)
static var _aigle_verrou: Mutex = Mutex.new()
static var _pax_verrou: Mutex = Mutex.new()


static func _aigle() -> ImageTexture:
	_aigle_verrou.lock()
	var t: ImageTexture = _tex_aigle
	if t == null:
		t = _aigle_fabriquer()
		_tex_aigle = t
	_aigle_verrou.unlock()
	return t


static func _aigle_fabriquer() -> ImageTexture:
	var n: int = 128
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))      # (blanc transparent : pas de liseré sombre une fois adouci)
	# polygones en coordonnées 0..1 (y vers le bas), symétriques
	var formes: Array = []
	var aile: PackedVector2Array = PackedVector2Array([Vector2(0.50, 0.30), Vector2(0.38, 0.22), Vector2(0.20, 0.12),
		Vector2(0.04, 0.10), Vector2(0.10, 0.20), Vector2(0.03, 0.24), Vector2(0.11, 0.32), Vector2(0.05, 0.38),
		Vector2(0.15, 0.44), Vector2(0.10, 0.50), Vector2(0.22, 0.54), Vector2(0.20, 0.60), Vector2(0.34, 0.60), Vector2(0.50, 0.55)])
	formes.append(aile)
	var miroir_aile: PackedVector2Array = PackedVector2Array()
	for q in aile:
		miroir_aile.append(Vector2(1.0 - q.x, q.y))
	formes.append(miroir_aile)
	# corps, tête et bec, queue en éventail, serres
	formes.append(PackedVector2Array([Vector2(0.44, 0.24), Vector2(0.56, 0.24), Vector2(0.58, 0.56), Vector2(0.50, 0.64), Vector2(0.42, 0.56)]))
	formes.append(PackedVector2Array([Vector2(0.45, 0.12), Vector2(0.53, 0.10), Vector2(0.60, 0.14), Vector2(0.56, 0.17), Vector2(0.55, 0.24), Vector2(0.45, 0.24)]))
	formes.append(PackedVector2Array([Vector2(0.44, 0.60), Vector2(0.56, 0.60), Vector2(0.64, 0.84), Vector2(0.56, 0.80), Vector2(0.50, 0.88), Vector2(0.44, 0.80), Vector2(0.36, 0.84)]))
	for sx in [-1.0, 1.0]:
		var x0: float = 0.5 + sx * 0.07
		formes.append(PackedVector2Array([Vector2(x0, 0.58), Vector2(x0 + sx * 0.10, 0.70), Vector2(x0 + sx * 0.14, 0.69), Vector2(x0 + sx * 0.05, 0.57)]))
	for j in range(n):
		for i in range(n):
			var q2: Vector2 = Vector2((i + 0.5) / n, (j + 0.5) / n)
			for f in formes:
				if Geometry2D.is_point_in_polygon(q2, f):
					img.set_pixel(i, j, Color.WHITE)
					break
	# agrandi en interpolation cubique : bords adoucis (en 128 px nets, l'aigle du Funival était crénelé de près)
	img.resize(512, 512, Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Panneau sous les vitres, au milieu du premier tronçon de caisse (repère de
## la caisse) : [demi-largeur x, demi-longueur z, y, pente x, pente z, rayon
## d'angle, hauteur du tronçon]. Les pentes font épouser la coque au logo.
static func _dims_panneau(fam: String, _H: float) -> Array:
	var profil: Array = _profil_cabine(fam)
	for i in range(profil.size() - 1):
		var r0: Array = profil[i]
		var r1: Array = profil[i + 1]
		if String(r0[4]) != "caisse":
			continue
		var y0: float = r0[0]
		var y1: float = r1[0]
		var dy: float = maxf(y0 - y1, 1e-4)
		return [(float(r0[1]) + float(r1[1])) * 0.5, (float(r0[2]) + float(r1[2])) * 0.5, (y0 + y1) * 0.5,
			(float(r0[1]) - float(r1[1])) / dy, (float(r0[2]) - float(r1[2])) / dy,
			(float(r0[3]) + float(r1[3])) * 0.5, dy]
	return [1.0, 1.0, -_CAB_H * 0.7, 0.0, 0.0, 0.3, 0.3]


## Largeur de pixel pour qu'un texte occupe `largeur` m (TextMesh de taille 64).
static var _px_textes: Dictionary = {}


static func _px_pour(texte: String, largeur: float) -> float:
	_caches_verrou.lock()
	var px: Variant = _px_textes.get(texte)
	_caches_verrou.unlock()
	if px == null:
		var tm: TextMesh = TextMesh.new()
		tm.text = texte
		tm.font_size = 64
		tm.pixel_size = 0.01
		tm.depth = 0.0
		var l: float = tm.get_aabb().size.x
		px = l / 0.01 if l > 0.001 else 40.0 * texte.length()
		_caches_verrou.lock()
		_px_textes[texte] = px
		_caches_verrou.unlock()
	return largeur / float(px)


## Emplacement de chaque élément du logo sur la coque : [genre, point, rotation
## y, inclinaison, largeur, hauteur]. Genres : "aigle", "nom", "plaque".
## La face sans portes est en x = fx ; le reste suit la coque.
static func logo_elements(fam: String, livree_: String, fx: float) -> Array:
	var dp: Array = _dims_panneau(fam, _h_cab(fam))
	var a: float = dp[0]
	var b: float = dp[1]
	var y: float = dp[2]
	var h: float = dp[6]
	var inc_x: float = atan(float(dp[3]))
	var inc_z: float = atan(float(dp[4]))
	var utile_x: float = 2.0 * maxf(b - float(dp[5]), 0.2) * 0.96     # partie droite de la face sans portes
	var utile_z: float = 2.0 * maxf(a - float(dp[5]), 0.2) * 0.96     # partie droite des bouts
	var rot_x: float = fx * PI * 0.5
	var el: Array = []
	if livree_ == "Tignes":
		var lp: float = minf(minf(utile_x, utile_z), 0.90)
		var hp: float = minf(h * 0.85, 0.22)
		var lt: float = minf(lp * 0.86, hp * 4.3)
		el.append(["plaque", Vector3(fx * (a + 0.004), y, 0), rot_x, inc_x, lp, hp])
		el.append(["nom", Vector3(fx * (a + 0.007), y, 0), rot_x, inc_x, lt, hp * 0.8])
		for sz in [1.0, -1.0]:
			var rot: float = 0.0 if sz > 0.0 else PI
			el.append(["plaque", Vector3(0, y, sz * (b + 0.004)), rot, inc_z, lp, hp])
			el.append(["nom", Vector3(0, y, sz * (b + 0.007)), rot, inc_z, lt, hp * 0.8])
		return el
	if livree_ == "Val d'Isère":
		var t: float = clampf(minf(utile_x * 0.30, h * 1.45), 0.16, 0.55)     # côté de l'aigle
		var ln: float = minf(utile_x - t - 0.03, t * 2.6)
		var w: float = t + 0.03 + ln
		el.append(["aigle", Vector3(fx * (a + 0.005), y, -fx * (w * 0.5 - t * 0.5)), rot_x, inc_x, t, t])
		el.append(["nom", Vector3(fx * (a + 0.006), y, fx * (w * 0.5 - ln * 0.5)), rot_x, inc_x, ln, ln * 0.2])
		for sz in [1.0, -1.0]:
			var rz: float = 0.0 if sz > 0.0 else PI
			if fam == "cabine_3s":
				# aigle et nom sur les bouts aussi (photo à quai)
				el.append(["aigle", Vector3(-sz * (w * 0.5 - t * 0.5), y, sz * (b + 0.005)), rz, inc_z, t, t])
				el.append(["nom", Vector3(sz * (w * 0.5 - ln * 0.5), y, sz * (b + 0.006)), rz, inc_z, ln, ln * 0.2])
			else:
				el.append(["nom", Vector3(0, y, sz * (b + 0.006)), rz, inc_z, minf(utile_z * 0.6, ln), ln * 0.2])
	elif livree_ == "lieu":
		# nom du lieu seul (retour d'essai du 14/12/2026 : « les bonnes inscriptions sur les cabines en fonction du
		# lieu ») : sur la face sans portes et sur les deux bouts, sous les vitres
		var ln2: float = clampf(utile_x * 0.75, 0.5, 1.6)
		el.append(["nom", Vector3(fx * (a + 0.006), y, 0), rot_x, inc_x, ln2, ln2 * 0.16])
		for sz in [1.0, -1.0]:
			var rz2: float = 0.0 if sz > 0.0 else PI
			var lz: float = clampf(utile_z * 0.7, 0.4, 1.4)
			el.append(["nom", Vector3(0, y, sz * (b + 0.006)), rz2, inc_z, lz, lz * 0.16])
	return el


## Logos de la ligne sur la caisse finie ; un logo qui tombe sur une porte suit son vantail. (Funitels, et lignes
## LogosRemontees.a_part : posés par leur propre modèle.)
func _poser_logos() -> void:
	if logos.is_empty() or ecart_funitel > 0.0 or Cabine1974.est(modele_cabine):
		return
	if not cabine:
		# siège : « bulle », en bas de la vitre, vu de devant, et solidaire d'elle ; « dossier », au dos (côté ESTIMÉ)
		var dos: Array = []
		var vitre: Array = []
		for l in logos:
			if String(l[1]) == "bulle":
				vitre.append([l[0], "vitre_bout_av_bas", l[2]])
			else:
				dos.append([l[0], "bout_ar", l[2]])
		if _bulle != null and not vitre.is_empty() and Logos.station() != "tignes-val-disere":
			Logos.habiller(_bulle, vitre)
		var siege: Node3D = find_child("Siege", true, false)
		if siege != null and not dos.is_empty():
			Logos.habiller(siege, dos, [_bulle] if _bulle != null else [])
		return
	var cab: Node3D = find_child("Caisse", true, false)
	if cab != null:
		Logos.habiller(cab, logos, _portes.map(func(e: Array) -> Node3D: return e[0]), miroir, 1.0, famille == "cabine_tph")


func _logo_station(cab: Node3D, face_portes: float) -> void:
	if not logos.is_empty():
		return                    # (vrais logos : _poser_logos)
	if livree != "Val d'Isère" and livree != "Tignes":
		if lieu.is_empty():
			return
		var encre_l: Color = Color(0.93, 0.93, 0.93) if teinte == "noire" or est_diamond(famille) or famille == "cabine_ancienne" \
			else Color(0.08, 0.10, 0.16)
		for e in logo_elements(famille, "lieu", -face_portes):
			_numero(cab, lieu, e[1], e[2], 64, _px_pour(lieu, e[4]), encre_l, e[3])
		return
	var nom: String = "TIGNES" if livree == "Tignes" else "Val d'Isère"
	# encre : rouge à Tignes ; à Val d'Isère, claire sur les caisses noires (photos de Solaise et de la Daille)
	var clair: bool = teinte == "noire" or famille == "cabine_diamond"
	var encre: Color = Color(0.82, 0.08, 0.07) if livree == "Tignes" else (Color(0.93, 0.93, 0.93) if clair else Color(0.05, 0.05, 0.06))
	for e in logo_elements(famille, livree, -face_portes):
		if String(e[0]) == "nom":
			_numero(cab, nom, e[1], e[2], 64, _px_pour(nom, e[4]), encre, e[3])
			continue
		var aigle: Texture2D = _aigle() if String(e[0]) == "aigle" else null
		var m: StandardMaterial3D = FilPrincipal.demander(func() -> StandardMaterial3D:
			var mo: StandardMaterial3D = StandardMaterial3D.new()
			RemonteeKit.peinture(mo)          # (la nuit, un logo peint ne luit pas)
			mo.cull_mode = BaseMaterial3D.CULL_BACK
			mo.albedo_color = encre if aigle != null else Color(0.05, 0.05, 0.06)
			if aigle != null:
				mo.albedo_texture = aigle
				mo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mo.alpha_scissor_threshold = 0.5
			return mo)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _quad_logo(Vector2(e[4], e[5]))
		mi.material_override = m
		mi.position = e[1]
		mi.rotation = Vector3(e[3], e[2], 0)
		if miroir:
			mi.scale = Vector3(-1, 1, 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cab.add_child(mi)


static var _quads: Dictionary = {}


## QuadMesh partagé par taille (une mise à jour différée par taille, plus une par élément de logo).
static func _quad_logo(t: Vector2) -> QuadMesh:
	var k: String = "%.4f|%.4f" % [t.x, t.y]
	RemonteeKit.verrou.lock()
	var q: QuadMesh = _quads.get(k)
	if q == null:
		q = QuadMesh.new()
		q.size = t
		_quads[k] = q
	RemonteeKit.verrou.unlock()
	return q
static var _mats_texte: Dictionary = {}


static func _mat_texte(c: Color) -> StandardMaterial3D:
	var k: String = c.to_html()
	_caches_verrou.lock()
	var deja: StandardMaterial3D = _mats_texte.get(k)
	_caches_verrou.unlock()
	if deja != null:
		return deja
	var m: StandardMaterial3D = FilPrincipal.demander(func() -> StandardMaterial3D:
		var mt: StandardMaterial3D = StandardMaterial3D.new()
		mt.albedo_color = c
		RemonteeKit.peinture(mt)              # (la nuit, un lettrage peint ne luit pas)
		return mt)
	# (deux fils l'ont fabriqué à la fois : le premier rangé sert à tous)
	_caches_verrou.lock()
	if not _mats_texte.has(k):
		_mats_texte[k] = m
	var res: StandardMaterial3D = _mats_texte[k]
	_caches_verrou.unlock()
	return res


func _pince_fixe() -> void:
	var p: Node3D = Node3D.new()
	p.name = "Pince"
	add_child(p)
	# monopince fixe : deux demi-coquilles boulonnées, jamais ouvertes, pas de galets de roulement (PinceCable, étape 2) ;
	# gaines comme sur les débrayables : demi-cônes ouverts par-dessous, grand diamètre contre la pince (retour
	# d'utilisateur, 23/10/2026)
	PinceCable.construire_fixe(self, p)
	_machoire = Node3D.new()
	p.add_child(_machoire)


## 0 : serrée sur le câble ; 1 : ouverte (en gare, levier poussé par la came).
func ouvrir_pince(t: float) -> void:
	# (rien à faire si rien ne bouge : des centaines de véhicules par image)
	if t == _etat_anim[0]:
		return
	_etat_anim[0] = t
	if _pince != null and _pince.has_meta("pince_vis") or not _machoires.is_empty() and (_machoires[0] as Node3D).has_meta("z"):
		Cabine1974.animer(_machoires, t)          # (pinces à vis de 1974)
		return
	# pièce mobile (mors et bras) tournée autour de l'articulation ; ressorts entre leurs coupelles (PinceCable)
	# (pince fixe : rien ne bouge ; gabarit de la famille sur la pièce mobile, PinceCable.geo)
	var mm: Node3D = _machoire if _machoire != null or _machoires.is_empty() else _machoires[0]
	var a: float = PinceCable.angle(t, mm.get_meta("geo", {}) if mm != null else {}) if not _ressorts.is_empty() or (_pince != null and _pince.has_meta("pince_vis")) else 0.0
	if _machoire != null:
		_machoire.rotation.z = -a
	for m in _machoires:
		(m as Node3D).rotation.z = -a
	for r in _ressorts:
		PinceCable.poser_ressort(r as Node3D, t)
	if not _pieces_3s.is_empty():
		Chariot3S.poser(_pieces_3s, t)


# --- suspente et siège -------------------------------------------------------------

## Hauteur du câble au-dessus du quai d'embarquement : l'assise arrive à
## 0,48 m du sol (siège), le plancher au niveau du quai (cabine).
static func hauteur_cable_gare(fam: String) -> float:
	if fam == "cabine_tph":
		return H_SUSP_TPH + 0.08 + 2.70 - 0.12
	if fam == "cabine_funitel":
		return CabineFunitel.HS_COMMUN + 0.08 + _h_cab("cabine_3s") - 0.22      # (livrée d'un funitel : LigneRemontee._reglages_trace)
	if fam == "cabine_3s":
		# chariot → plancher de la Zeta (suspente, caisse, plancher à 0,20 m)
		# (+ quai de 25 cm : les cabines passent dans une tranchée, le quai est
		# au niveau de leur plancher — retour d'utilisateur, 25/10/2026)
		return H_SUSP_3S + 0.08 + _h_cab("cabine_3s") - 0.22 + Machinerie3S.H_QUAI
	if fam.begins_with("cabine"):
		return H_SUSP_CABINE + 0.10 + 2.25 - 0.07 + 0.02
	if fam.begins_with("perche"):
		return 4.2          # rondelle à ~2,4 m du sol, perche rentrée
	var pl: int = DESCRIPTIONS.get(fam, ["", 6, ""])[1]
	var hs: float = 2.85 if pl >= 8 else (2.35 if pl >= 6 else 2.05)
	return hs + 0.12 + 0.98 - 0.045 + 0.48


## Balancement de la partie suspendue, en repère monde (identité si elle n'existe pas).
func balancement_monde() -> Basis:
	if _susp == null:
		return Basis.IDENTITY
	var b: Basis = global_transform.basis.orthonormalized()
	return b * _susp.basis.orthonormalized() * b.inverse()


## Point du repère du véhicule (au repos) porté par la partie suspendue,
## en coordonnées monde (suit le balancement).
## Comme vers_monde, mais la cabine AU REPOS, sans son balancement : le point que vise la caméra orbitale (elle suivait
## le skieur, qui balance avec la cabine, et tout le décor — câbles compris — semblait osciller : vidéo iPad du
## 24/11/2026, Olympique). Le balancement reste visible : c'est la cabine qui bouge dans l'image, pas le monde.
func vers_monde_repos(p: Vector3) -> Vector3:
	if _susp == null:
		return global_transform * p
	return global_transform * (_susp.position + (p - pivot))


func vers_monde(p: Vector3) -> Vector3:
	if _susp == null:
		return global_transform * p
	return _susp.global_transform * (p - pivot)


## La pince suit la pente du câble (rad, > 0 : le câble monte vers −Z).
func inclinaison(a: float) -> void:
	if _pince != null:
		_pince.rotation.x = a
		if ecart_funitel > 0.0 and _susp != null:
			_susp.position = Basis.from_euler(Vector3(a, 0.0, _pince.rotation.z)) * pivot      # (l'axe de la cabine est porté par le cadre)
	elif _levier_tkd != null and not is_equal_approx(a, _pente_tkd):
		_pente_tkd = a
		poser_attache_tkd()


## Remet le pendule au repos (véhicule posé, nouvelle ligne).
func pendule_repos() -> void:
	phi = 0.0
	psi = 0.0
	_dphi = 0.0
	_dpsi = 0.0
	_n_mes = 0
	_gare_prec = -1
	_rx_prec = NAN
	if _susp != null:
		_poser_suspente()


## Un pas du pendule. L'accélération de la pince est mesurée sur sa
## trajectoire (dérivée seconde de la position, lissée) ; dans le repère du
## véhicule : φ'' = −(g'/L) sin φ − (a_avant/L) cos φ − 2ζω₀ φ', idem en
## travers ; g' = g + accélération verticale. Amortissement réduit ζ ∝ 1/masse
## (le frottement de l'articulation et l'air pèsent moins sur un véhicule
## lourd) ; `en_gare` : véhicule guidé, fortement amorti.
func balancer(dt: float, en_gare: bool, libre: bool = false) -> void:
	# (perches de téléski : leur pendule est celui de PercheMeca ; celui-ci s'y ajoutait et les couchait de 40° en gare)
	if _susp == null or famille.begins_with("perche"):
		return
	# repère de la LIGNE (parent) : immobile, et tourné seulement autour de
	# la verticale — la gravité y reste selon −Y
	var p: Vector3 = position
	if dt <= 0.0 or _n_mes == 0:
		_p_prec = p
		_n_mes = 1
		return
	var v: Vector3 = (p - _p_prec) / dt
	_p_prec = p
	if _n_mes == 1:
		_v_prec = v
		_n_mes = 2
		return
	var a: Vector3 = ((v - _v_prec) / dt).limit_length(25.0)
	_v_prec = v
	# accélération lissée — davantage en gare : la boucle y est un polygone,
	# chaque sommet de l'arc de la poulie donnait une secousse au balancier
	_a_f = _a_f.lerp(a, minf(1.0, dt * (3.0 if en_gare else 15.0)))
	var la: Vector3 = transform.basis.inverse() * _a_f
	# air relatif au point d'attache, dans le repère du véhicule (vent − vitesse du véhicule) ; borné comme
	# l'accélération : la vitesse mesurée saute quand la ligne n'a pas posé le véhicule à chaque image
	var air: Vector3 = (transform.basis.inverse() * (vent_ligne - v)).limit_length(AIR_MAX) if k_aire > 0.0 else Vector3.ZERO
	var g2: float = 9.81 + _a_f.y
	var L: float = longueur_pendule
	var w0: float = sqrt(9.81 / L)
	# amortissement propre (articulation) ; l'air s'y ajoute plus bas (zeta_propre)
	var zeta: float = 0.7 if en_gare and not libre else zeta_en_marche(v.length())
	# pince qui s'ouvre (arrivée : les pneus du ralentisseur reprennent le véhicule un peu moins vite que le câble) ou
	# se ferme (départ : le câble, un peu plus rapide que le lanceur, l'emporte) : échelon de vitesse dv_pince au point
	# d'attache, soit dphi = ± dv / L ; le lissage de l'accélération (3 /s en gare) l'effaçait
	var g_now: int = 1 if en_gare else 0
	if _gare_prec >= 0 and g_now != _gare_prec and dv_pince > 0.0 and not libre:
		_dphi += (dv_pince if en_gare else -dv_pince) / longueur_pendule
	_gare_prec = g_now
	var n: int = maxi(1, int(ceil(dt / 0.008)))
	var h: float = dt / n
	# (téléphérique : vitesse de bascule du chariot, qui entraîne la suspente par le frottement de son axe)
	var dth: float = 0.0
	var k_axe: float = 0.0
	if famille == "cabine_tph" and _pince != null and not en_gare:
		if not is_nan(_rx_prec):
			dth = clampf((_pince.rotation.x - _rx_prec) / dt, -1.0, 1.0)
			k_axe = COUPLAGE_AXE_TPH
		_rx_prec = _pince.rotation.x
	else:
		_rx_prec = NAN
	# (mêmes opérations, dans le même ordre : facteurs constants du pas sortis de la boucle, état en variables locales)
	var g_l: float = g2 / L
	var az_l: float = -la.z / L
	var ax_l: float = la.x / L
	var c_z: float = 2.0 * zeta * w0
	var c_a: float = 2.0 * k_axe * w0
	var k_ml: float = k_aire / (masse * L)
	var k_mlx: float = k_ml if k_travers < 0.0 else k_travers / (masse * L)
	var r_psi: float = raideur_psi / (masse * L * L)
	var p0: float = psi0 + psi_sol
	var ph: float = phi
	var ps: float = psi
	var dph: float = _dphi
	var dps: float = _dpsi
	for k in range(n):
		var ddphi: float = -g_l * sin(ph) - az_l * cos(ph) - c_z * dph - c_a * (dph - dth)
		var ddpsi: float = -g_l * sin(ps - p0) - r_psi * ps - ax_l * cos(ps) - c_z * dps
		if k_ml > 0.0:
			# traînée de l'air relatif à la caisse (phi > 0 : caisse vers −z ; psi > 0 : vers +x)
			var ux: float = air.x - L * dps * cos(ps)
			var uz: float = air.z + L * dph * cos(ph)
			ddpsi += k_mlx * ux * absf(ux) * cos(ps)
			ddphi -= k_ml * uz * absf(uz) * cos(ph)
		dph += ddphi * h
		dps += ddpsi * h
		ph += dph * h
		ps += dps * h
	_dphi = dph
	_dpsi = dps
	phi = clampf(ph, -0.6, 0.6)
	psi = clampf(ps, -0.6, 0.6)
	# le roulement touche le guide : il garde sa place, et sa vitesse tombe
	if absf(psi) > limite_psi:
		psi = clampf(psi, -limite_psi, limite_psi)
		_dpsi = 0.0
	_poser_suspente()


## Dessous de la caisse posé sur un tapis roulant (GareTapis) : l'appui arrête le balancement en un quart de seconde.
func caler_sur_tapis(dt: float) -> void:
	var k: float = exp(-dt / 0.08)
	_dphi *= k
	_dpsi *= k
	phi *= k
	psi *= k
	if _susp != null:
		_poser_suspente()


## Funitel : la cabine n'est articulée sur son cadre que dans le sens de la marche. En travers, cadre et cabine penchent
## d'un bloc autour du plan des câbles, et ce sont les deux câbles qui cèdent (raideur_psi, CadreFunitel.devers) — retour
## d'utilisateur du 01/01/2027.
func _poser_suspente() -> void:
	_susp.rotation = Vector3(phi, 0.0, psi)
	if ecart_funitel > 0.0 and _pince != null:
		_pince.rotation.z = psi
		_susp.position = Basis.from_euler(Vector3(_pince.rotation.x, 0.0, psi)) * pivot


## Décalage d'équilibre (rad) posé par PhysiquePannes : rafale locale ou passagers qui se balancent.
var psi_sol: float = 0.0


## Numérateur de ζ = k / masse : sièges 40, cabines (télécabines, 3S, téléphériques) 90 — gardé pour les cabines de
## téléphérique et de 3S (zeta_propre).
func amortissement() -> float:
	return 90.0 if cabine or famille.begins_with("cabine") else 40.0


## Amortissement propre du balancement (articulation de la suspente), sans l'air (traînée calculée à part dans
## balancer) :
##  - télécabine : 0,0035, mesuré au lâcher sur une cabine de 10 places de 650 kg pendue à un point fixe, à
##    0,262 Hz (Matsuhisa et Yasuda, « Dynamic absorber for ropeway gondola using Coriolis force », Vietnam Journal of
##    Mechanics 30-4, 2008, § 4 ; leur figure 13 : de 19° à 10° en 100 s sans amortisseur). Avant : 90 / masse, 0,06
##    à 0,14 — une télécabine se calmait en 2 ou 3 balancements au lieu d'une vingtaine ;
##  - siège : 0,01 (ESTIMÉ : articulation de suspente à rotule, pas de mesure publiée trouvée ; les passagers
##    exposés à l'air ajoutent la plus grosse part, par la traînée) ;
##  - cabines de téléphérique et de 3S : inchangé, clamp(90 / masse, 0,02, 0,30) (pas de mesure trouvée ; chariots
##    à plusieurs galets et freins de balancement selon les installations).
const ZETA_TELECABINE: float = 0.0035
## Télécabine en marche (câble qui défile, pince sur ses galets, air) : 0,03. La mesure de 0,0035 est faite pendue à un
## point fixe ; en marche, aucune mesure publiée trouvée. 0,03 : la plus petite valeur, par pas de 0,005, qui
## garde l'amortissement demandé par le retour d'utilisateur du 22/10/2026 (« se balance et s'amortit selon sa
## masse », bench_remontee_dynamique_3d : −30 % en 20 s pour la TCD10 de 850 kg, malgré les pylônes). Avec 0,0035 en
## marche, la cabine gardait 7,8° 20 s après le lanceur (6,8° à la sortie). Le passage de l'un à l'autre suit la
## vitesse du véhicule (V_ZETA_MARCHE) : à l'arrêt d'urgence et au lâcher, câble arrêté, on retrouve la mesure.
const ZETA_TELECABINE_MARCHE: float = 0.03
const V_ZETA_MARCHE: float = 3.0     # m/s : en dessous, ζ passe linéairement de la valeur en marche à celle au repos
const AIR_MAX: float = 45.0          # m/s, air relatif pris en compte au plus (30 avant le 27/12/2026 : une tempête de
                                     # 30 m/s de face sur un véhicule à 6 m/s était rabotée) ; donné au noyau C++, set_air_vehicules
const ZETA_SIEGE: float = 0.01


func zeta_propre() -> float:
	var z: float = zeta_fixe()
	return z if z >= 0.0 else clampf(amortissement() / masse, 0.02, 0.30)


## ζ en marche pour un véhicule qui va à `vitesse` m/s (télécabines : de ZETA_TELECABINE à l'arrêt à
## ZETA_TELECABINE_MARCHE dès V_ZETA_MARCHE ; les autres : zeta_propre). Même calcul dans le noyau C++.
func zeta_en_marche(vitesse: float) -> float:
	var z: float = zeta_propre()
	var zm: float = zeta_marche()
	if zm < 0.0:
		return z
	return lerpf(z, zm, clampf(vitesse / V_ZETA_MARCHE, 0.0, 1.0))


## ζ des télécabines en marche ; -1 : sans objet (passé au noyau C++).
func zeta_marche() -> float:
	if zeta_fixe() == ZETA_TELECABINE:
		return ZETA_TELECABINE_MARCHE
	return -1.0


## ζ propre indépendant de la masse ; -1 : selon la masse (téléphérique, 3S). Passé tel quel au noyau C++.
func zeta_fixe() -> float:
	if famille == "cabine_tph" or famille.begins_with("cabine_3s"):
		return -1.0
	# perches de téléski : selon la masse comme avant (ζ 0,30 pour 25 kg) — à 0,01, la perche du TKD, pendue au
	# balancier, oscillait jusqu'à 0,13 rad et l'assiette quittait le skieur tiré de 0,6 m (bench_charge_remontees_3d,
	# 17/12/2026)
	if famille.begins_with("perche"):
		return -1.0
	if cabine or famille.begins_with("cabine"):
		return ZETA_TELECABINE
	return ZETA_SIEGE


## Inclinaison d'équilibre pour `n` passagers de 80 kg dont la somme des abscisses vaut `somme_x` :
## le centre de gravité revient sous l'articulation, atan(m·x / ((M + m)·L)), du côté opposé à la charge.
func psi_charge(somme_x: float, n: int = 1) -> float:
	return -atan(80.0 * somme_x / ((masse + 80.0 * n) * longueur_pendule))


## Le joueur à la place k (pour un siège, sa moitié de banquette ; dans une cabine, là où il se tient).
func psi_place(k: int, avant: bool = false) -> float:
	return psi_charge(place_assise(k, avant).x)


## Passagers tirés au sort, de façon reproductible (mêmes chances que la charge moyenne de la ligne).
func tirer_charge(graine: int) -> void:
	if cabine or famille.begins_with("perche") or places <= 1:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = graine
	var somme: float = 0.0
	var n: int = 0
	for k in range(places):
		if rng.randf() < 0.7:
			somme += place_assise(k).x
			n += 1
	psi0_tire = psi_charge(somme, n) if n > 0 else 0.0


## Passagers dessinés (16/11/2026, retour d'utilisateur : « on met des gens que dans le funi Perce-Neige et nulle
## part ailleurs ») : sous la suspente qui balance, un MultiMesh par maillage (passager assis ou debout, casque ou
## bonnet, skis), toutes les places préparées une fois, dans un ordre mélangé ; seul le nombre affiché change
## (visible_instance_count) quand la ligne tire les passagers du véhicule. Rien au-delà de portee_passagers().
## Sièges : skis aux pieds ; cabines : assis sur les banquettes, face à face ; 3S : banquettes puis debout ;
## téléphérique : debout, skis à la main.
static var _pax_maillages: Dictionary = {}
var _pax_mmi: Dictionary = {}           # clé de maillage → MultiMeshInstance3D
var _pax_pre: Dictionary = {}           # clé → [nombre d'instances parmi les k premières places]
var _pax_n: int = -1
var _pax_places: int = 0


static func _maillages_passagers() -> Dictionary:
	_pax_verrou.lock()
	var d: Dictionary = _pax_maillages
	_pax_verrou.unlock()
	if not d.is_empty():
		return d
	var mat: ShaderMaterial = SkieurMesh.materiau()          # (demandée sans tenir le verrou : voir FilPrincipal)
	# (fabriqués verrou rendu : la lecture du modèle des skis attend elle aussi le fil principal)
	var neufs: Dictionary = _maillages_passagers_fabriquer(mat)
	_pax_verrou.lock()
	if _pax_maillages.is_empty():
		_pax_maillages = neufs
	d = _pax_maillages
	_pax_verrou.unlock()
	return d


static func _maillages_passagers_fabriquer(mat: ShaderMaterial) -> Dictionary:
	var m: Dictionary = {}
	for pose in ["assis", "skis"]:
		for coiffe in ["casque", "bonnet", "casque_f", "bonnet_f"]:
			m["p:%s:%s" % [pose, coiffe]] = SkieurMesh.passager(pose, coiffe, mat)
	for coiffe in ["casque", "bonnet", "casque_f", "bonnet_f"]:
		m["p:assis_g:%s" % coiffe] = SkieurMesh.passager_squelette(squelette_goutte(), "assis", coiffe, mat)
		m["p:assis_t:%s" % coiffe] = SkieurMesh.passager_squelette(squelette_t(), "assis", coiffe, mat)
	m["g:skis_pieds"] = SkieurMesh.skis_aux_pieds(mat)
	m["g:skis"] = SkieurMesh.skis(mat)
	return m


## Passager assis sur la goutte (banquette de 1,54 m pour 3, garde-corps du modèle : bras à 0,634 m du milieu, tiges
## du repose-pieds à 0,21-0,24 m, repose-pieds 0,56 m devant le bassin, au ras des semelles) : bras serrés
## (coudes au corps, mains sur les cuisses), genoux rapprochés, pieds ramenés de 0,18 m sous le siège (pointes des
## chaussures derrière le repose-pieds) ; corps à KX_GOUTTE en largeur, places à PAS_GOUTTE_2/3. Skis sous le
## repose-pieds (4 cm), pas posés dessus : posés dessus, il les traverserait en se relevant (banc_mecanismes).
const KX_GOUTTE: float = 0.85
const PAS_GOUTTE_2: float = 0.36          # (0,38 avant le 19/12/2026 : arceaux resserrés, bras du garde-corps à 0,39 côté x− depuis 0.2.22)
const PAS_GOUTTE_3: float = 0.42
const SKIS_GOUTTE: Vector3 = Vector3(0.0, 0.06, -0.20)


## Passager des sièges à repose-pieds en T dessinés (Doppelmayr E98, Poma OCR 6 : _garde_corps_bmf ; T 4,5 à 8,8 cm
## sous les semelles, 0,42 à 0,55 m devant le bassin) : même solution que la goutte (décision du 17/12/2026). Le T
## se relève vers l'avant et le haut ; posés dessus (skis inclinés de 14°), les skis étaient forcément traversés
## (banc_mecanismes, 5 à 10° de relevage). Pieds ramenés de 0,21 m et descendus de 8 cm (genoux 8 cm plus bas) :
## pointes des chaussures derrière le T ; skis inclinés de 29°, la semelle 4 cm sous le T là où il passe.
const SKIS_T: Vector3 = Vector3(0.0, -0.02, -0.17)
const INCL_SKIS_T: float = 0.50


static func squelette_t() -> Dictionary:
	var s: Dictionary = SkieurMesh.squelette("assis")
	for sx in [-1.0, 1.0]:
		var c: String = "d" if sx > 0.0 else "g"
		s["genou_" + c] = Vector3(sx * 0.105, 0.46, -0.38)
		s["cheville_" + c] = Vector3(sx * 0.11, 0.03, -0.22)
	return s


## Pose assise des occupants d'un siège ou d'une cabine, passagers dessinés ET joueur (22/12/2026, banc_posture : le
## joueur gardait la pose ordinaire sur les gouttes — pieds et skis à travers le repose-pieds) : squelette (« assis_g »
## goutte, « assis_t » T dessiné, « assis »), échelle du corps, skis aux pieds (repère du corps).
func pose_assise() -> String:
	if cabine:
		var r: int = _recul_pieds_cabine()
		return ("assis_c%d" % r) if r != 0 else "assis"
	if (famille == "siege_leitner_4" or modele_siege == "siege_4") and Modeles3D.existe("siege_4"):
		return "assis_c%d" % RECUL_PIEDS_SIEGE_4
	if est_goutte():
		return "assis_g"
	return "assis_c%d" % RECUL_PIEDS_T if pieds_sous_t() else "assis"


## Pose des pieds en cabine (banc_posture du 22/12/2026) : [recul des chevilles (cm, pose « assis_c… »)] — plancher
## plus haut que les semelles de la pose ordinaire (Omega V du modèle : 2,5 cm), pointes des pieds dans le bas de la
## banquette d'en face (œuf) ; au-delà de 13 cm, les tibias entrent dans le socle des banquettes (7 cm à 17 cm de recul,
## Omega V) — allongées de 15 cm, les pointes entrent de 7 cm dans celui d'en face. Ailleurs, pose ordinaire : reculés, les talons entraient dans le
## socle des banquettes (0,16 à 0,21 m devant le bassin). Pieds de deux passagers face à face : _creer_passagers.
func _recul_pieds_cabine() -> int:
	if famille == "cabine_tph":
		return 0
	return int((POSE_PIEDS_CABINE.get(_cle_pose_cabine(), [0]) as Array)[0])


func _cle_pose_cabine() -> String:
	if famille == "cabine_3s":
		return "funitel" if ecart_funitel > 0.0 else ("3s_modele" if _caisse_3s_modele() else "3s")
	if not _glb_caisse().is_empty():
		return _glb_caisse()
	if oeuf_complet():
		return "oeuf"
	if petite_cabine():
		return "pulse"
	return famille


const POSE_PIEDS_CABINE: Dictionary = {"telecabine_omega5": [13], "oeuf": [13], "cabine_moderne_10": [8]}


## Corps assis renversé en arrière autour des fesses (rad) : aucun pour l'instant (essayé sur la goutte et le siège 4
## places du modèle le 22/12/2026 : le bas du dos s'enfonçait dans le dossier).
func inclinaison_assise() -> float:
	return 0.0


## Repère du corps assis dans celui de sa place (taille `t`) : échelle (largeur de la goutte) et inclinaison autour des
## fesses. Passagers dessinés et joueur.
func xf_assise(t: float = 1.0) -> Transform3D:
	return Transform3D(Basis.IDENTITY, FESSES) * Transform3D(Basis(Vector3.RIGHT, inclinaison_assise())
			* Basis.IDENTITY.scaled(echelle_assise() * t), -FESSES)


func echelle_assise() -> Vector3:
	return Vector3(KX_GOUTTE, 1.0, 1.0) if not cabine and est_goutte() else Vector3.ONE


## Skis aux pieds (repère du corps, après son échelle) : ceux des passagers dessinés (_creer_passagers).
func skis_assis() -> Transform3D:
	var pose: String = pose_assise()
	if pose.begins_with("assis_c"):
		# (pieds reculés : skis à plat sous les nouvelles chevilles)
		var d: Vector3 = (squelette_assis(pose)["cheville_d"] as Vector3) - (SkieurMesh.squelette("assis")["cheville_d"] as Vector3)
		return Transform3D(Basis.IDENTITY, Vector3(0.0, d.y, -SkieurJoueur.RECUL_ASSIS + d.z))
	if est_goutte():
		return Transform3D(Basis(Vector3.RIGHT, -0.25), SKIS_GOUTTE)
	# (à plat sous les semelles, comme le joueur : relevés de 6 cm et inclinés, ceux des passagers traversaient le
	# garde-corps baissé de tous les sièges dessinés — banc_posture du 22/12/2026)
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -SkieurJoueur.RECUL_ASSIS))


## Squelette d'une pose assise de pose_assise().
static func squelette_assis(pose: String) -> Dictionary:
	if pose == "assis_g":
		return squelette_goutte()
	if pose == "assis_t":
		return squelette_t()
	var s: Dictionary = SkieurMesh.squelette("assis")
	if pose.begins_with("assis_c"):
		# jambes plus fléchies : chevilles reculées de N cm sous le genou, tibia de même longueur (les pieds remontent)
		var r: float = float(pose.trim_prefix("assis_c")) / 100.0
		for c in ["g", "d"]:
			var g: Vector3 = s["genou_" + c]
			var ch: Vector3 = s["cheville_" + c]
			var lt: float = Vector2(g.y - ch.y, g.z - ch.z).length()
			var dz: float = ch.z + r - g.z
			var y: float = g.y - sqrt(maxf(lt * lt - dz * dz, 0.0))
			s["cheville_" + c] = Vector3(ch.x, y, ch.z + r)
			s["dy_pieds"] = y - ch.y            # (chaussures remontées d'autant : SkieurMesh._chaussure)
	return s


## Maillages des passagers d'une pose assise hors des poses de base (« assis_c… ») : [clé « p:pose:coiffe » → maillage],
## faits à la première demande.
static var _pax_poses: Dictionary = {}


static func _maillages_pose(pose: String) -> Dictionary:
	_pax_verrou.lock()
	var d: Dictionary = _pax_poses.get(pose, {})
	_pax_verrou.unlock()
	if not d.is_empty():
		return d
	var mat: ShaderMaterial = SkieurMesh.materiau()          # (demandée sans tenir le verrou : voir FilPrincipal)
	_pax_verrou.lock()
	d = _pax_poses.get(pose, {})
	if d.is_empty():
		for coiffe in ["casque", "bonnet", "casque_f", "bonnet_f"]:
			d["p:%s:%s" % [pose, coiffe]] = SkieurMesh.passager_squelette(squelette_assis(pose), "assis", coiffe, mat)
		_pax_poses[pose] = d
	_pax_verrou.unlock()
	return d


## Repose-pieds en T dessiné (pas de garde-corps de modèle) : jambes fléchies, chevilles reculées de RECUL_PIEDS_T cm
## (pose « assis_c… » ; négatif : jambes allongées vers l'avant) ; skis à plat au-dessus du T baissé. Compromis NON
## RÉSOLU (22/12/2026) : le garde-corps relevé à 80° veut les pieds à plus de 1 cm (banc_mecanismes : 0,2 cm à 4 cm de
## recul, touché de −6 à −10, libre à 12) ; le tablier incliné de l'OCR 6 veut les tibias en avant (banc_posture : rien
## à −6 et −10, tibias dedans de 2,8 cm à 4, 8,2 cm à 12, place du bout). 12 : banc_mecanismes passe. (Pose squelette_t jusqu'au 22/12/2026 : pieds descendus de 8 cm, les tibias traversaient le tablier incliné
## sous l'assise de l'OCR 6, 7 à 14 cm — banc_posture.)
const RECUL_PIEDS_T: int = 12
## Siège 4 places du modèle : jambes allongées de 10 cm vers l'avant — tombant droit, les tibias frottaient le bord
## avant de l'assise et ses supports (7 cm, banc_posture du 22/12/2026).
const RECUL_PIEDS_SIEGE_4: int = -10
func pieds_sous_t() -> bool:
	return not cabine and famille in ["siege_doppelmayr_e98", "siege_poma_ocr6"] and _gc_modele().is_empty() \
			and not est_goutte()


static func squelette_goutte() -> Dictionary:
	var s: Dictionary = SkieurMesh.squelette("assis")
	for sx in [-1.0, 1.0]:
		var c: String = "d" if sx > 0.0 else "g"
		s["genou_" + c] = Vector3(sx * 0.085, 0.54, -0.40)
		s["cheville_" + c] = Vector3(sx * 0.09, 0.11, -0.25)
		s["epaule_" + c] = Vector3(sx * 0.17, 1.035, 0.03)
		s["coude_" + c] = Vector3(sx * 0.17, 0.80, -0.04)
		s["poignet_" + c] = Vector3(sx * 0.15, 0.63, -0.26)
		s["main_" + c] = Vector3(sx * 0.12, 0.61, -0.35)
	return s


## Distance d'affichage des passagers (m) : moins loin sur les petites machines et le Web.
static func portee_passagers() -> float:
	if PerfManager.allege or OS.has_feature("web"):
		return 70.0
	if PerfManager.cran_courant >= 5:
		return 100.0
	return 160.0


## Places dessinées : [transformée (repère du véhicule, origine aux pieds), assis].
func _places_passagers() -> Array:
	var out: Array = []
	if famille.begins_with("perche"):
		return out
	if has_method("places_debout"):
		return call("places_debout")
	if famille == "cabine_tph" and nacelle_service:
		var yn: float = -H_CABLE_NACELLE
		for iz in range(3):
			out.append([Transform3D(Basis.IDENTITY, Vector3(0.0, yn, -0.55 + 0.55 * iz)), false])
		return out
	if _a_deux_etages():
		return CabineDeuxEtages.places(DY_DEBOUT)
	if famille == "cabine_tph":
		var yt: float = -h_susp_tph() - 0.08 - 2.70 + 0.12
		var ronde2: bool = est_ronde(teinte)
		# (rangées en travers resserrées dans une caisse plus étroite : même marge de 0,52 m au bord)
		var kx: float = (demi_largeur_tph(teinte) - 0.52) / (DEMI_LARGEUR_TPH - 0.52)
		# (rangs de 0,42 m, 0,60 m au moins dans le rang : épaules et main qui tient les skis ; hors du pupitre (z < −2,1)
		# et des barres de maintien (x 0, z ±1,26) ; en carré de 0,40 m jusqu'au 22/12/2026, ils se traversaient —
		# banc_posture)
		var demi: float = 0.88 * kx
		var n: int = int(floor(2.0 * demi / 0.60)) + 1
		var pas: float = 2.0 * demi / float(maxi(n - 1, 1))
		# (caisse plus courte, CabineMonoporteur : moins de rangs, au même pas)
		var kz: float = CabineMonoporteur.echelle(teinte).z
		var z_r: float = -1.0 if ronde2 else -1.75 - 2.8 * (kz - 1.0)
		for iz in range(6 if ronde2 else maxi(int((2.03 - z_r) / 0.42 - 2.8 * (1.0 - kz) / 0.42) + 1, 2)):
			for ix in range(n):
				var q: Vector3 = Vector3(-demi + pas * ix, yt + DY_DEBOUT, z_r + 0.42 * iz)
				if ronde2 and Vector2(q.x, q.z).length() > R_RONDE - 0.30:
					continue
				if not ronde2 and absf(q.x) < 0.35 and absf(q.z) > 0.90:
					continue                 # (barres de maintien au milieu, z ±1,26 et au-delà : la tête y entrait de 10 cm)
				out.append([Transform3D(Basis.IDENTITY, q), false])
		return out
	if famille == "cabine_3s":
		var f20: bool = ecart_funitel > 0.0 and int(CabineFunitel.fiche(teinte).get("assis", 6)) == 5
		if debout():
			var yd3: float = -_hs3() - 0.08 - _h_cab("cabine_3s") + 0.22 + DY_DEBOUT
			for q3 in CabineFunitel.places_debout(teinte):
				out.append([Transform3D(Basis.IDENTITY, Vector3((q3 as Vector2).x, yd3, (q3 as Vector2).y)), false])
			return out
		for avant in [false, true]:
			for i in range(5 if f20 else 6):
				out.append([Transform3D(Basis(Vector3.UP, PI) if avant else Basis.IDENTITY, place_assise(i, avant)), true])
		var yp: float = -_hs3() - 0.08 - _h_cab("cabine_3s") + 0.22 + (DY_DEBOUT if ecart_funitel > 0.0 else 0.0)
		# debout entre les banquettes (3 × 6 à 0,34 m jusqu'au 22/12/2026 : ils se traversaient, banc_posture) : deux rangs
		# de trois à 0,95 m, hors des barres de maintien (x ±0,5, z ±0,30) et des pieds des assis. Caisse du modèle :
		# personne debout, une banquette dos à dos occupe le milieu (x ±1,0, z ±0,57).
		if _caisse_3s_modele():
			return out
		# (cabine de 20 places : 10 assis dessinés ; les 10 debout de la fiche ne tiennent pas entre les banquettes à la
		# taille des corps du jeu — deux rangs de cinq se traversaient de 5 à 12 cm, de face comme de profil, et deux
		# rangs de trois touchaient encore les pieds des assis, qui avancent jusqu'à 0,34 m de l'axe (banc_posture du
		# 26/12/2026 : 6 sommets, 4,5 cm). Entre les pieds il reste une bande de 0,68 m : un seul rang de cinq, en
		# travers comme dans les télécabines de 15 places, au pas de 0,42 m des rangs du téléphérique — 15 dessinés
		# sur 20, la capacité de la fiche reste celle du débit)
		if f20:
			# (cinq : aux bouts du rang de six, les pieds entraient dans les pans rentrants du bas de caisse)
			for ix in range(5):
				out.append([Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.84 + 0.42 * ix, yp, 0.0)), false])
			return out
		for iz in range(2):
			for ix in range(3):
				out.append([Transform3D(Basis.IDENTITY, Vector3(-0.95 + 0.95 * ix, yp, -0.18 + 0.36 * iz)), false])
		return out
	if cabine:
		var nb: int = places_banquette()
		for avant in [false, true]:
			for i in range(nb):
				out.append([Transform3D(Basis(Vector3.UP, PI) if avant else Basis.IDENTITY, place_assise(i, avant)), true])
		# (15-16 places : le reste debout entre les banquettes, en travers)
		var debout: int = places - 2 * nb
		for k in range(maxi(0, debout)):
			var yd: float = -h_susp_cabine - 0.10 - 2.25 + 0.15
			out.append([Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3((float(k) - (debout - 1) * 0.5) * 0.42, yd, 0.0)), false])
		return out
	for k in range(places):
		out.append([Transform3D(Basis.IDENTITY, place_assise(k)), true])
	return out


func _creer_passagers(graine: int) -> void:
	var places_d: Array = _places_passagers()
	_pax_places = places_d.size()
	if places_d.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = graine
	for i in range(places_d.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: Array = places_d[i]
		places_d[i] = places_d[j]
		places_d[j] = t
	# (pas deux passagers face à face tant qu'il reste des places : leurs pieds se croisaient au milieu de la cabine
	# — 0,66 m de jambes devant chaque bassin, banquettes à moins de 0,66 m du milieu ; banc_posture du 22/12/2026)
	var vus: Dictionary = {}
	var seuls: Array = []
	var en_face: Array = []
	for pl in places_d:
		var q: Vector3 = (pl[0] as Transform3D).origin
		var k: Vector2i = Vector2i(roundi(q.x * 20.0), roundi(q.y * 20.0)) if bool(pl[1]) and (cabine or famille == "cabine_3s") else Vector2i(-99999, seuls.size() + en_face.size())
		if vus.has(k):
			en_face.append(pl)
		else:
			vus[k] = true
			seuls.append(pl)
	places_d = seuls + en_face
	var maill: Dictionary = _maillages_passagers()
	if not maill.has("p:%s:casque" % pose_assise()):
		maill = maill.duplicate()
		maill.merge(_maillages_pose(pose_assise()))
	var xf: Dictionary = {}
	var cu: Dictionary = {}
	for cle in maill:
		xf[cle] = []
		cu[cle] = []
		_pax_pre[cle] = [0]
	var siege: bool = not cabine
	for pl in places_d:
		var t0: Transform3D = pl[0]
		t0.origin -= pivot if _susp != null else Vector3.ZERO
		var assis: bool = pl[1]
		if assis:
			# (place_assise : les pieds, 0,42 m devant le bassin ; le corps recule d'autant, comme le skieur assis)
			t0.origin += t0.basis * Vector3(0.0, 0.0, SkieurJoueur.RECUL_ASSIS)
		var taille: float = rng.randf_range(0.94, 1.06)
		if assis:
			taille = 1.0 + (taille - 1.0) * 0.5       # (assis : ±3 %, pieds au plancher à ±1,4 cm)
		# (même diversité que sur les pistes : moniteurs ESF, élèves, compétiteurs — SkieursPistes.CODE)
		var rt: float = rng.randf()
		var code: float = 2.0 if rt < 0.05 else (4.0 if rt < 0.15 else (3.0 if rt < 0.19 else 1.0))
		if code == 4.0 and siege:
			taille = 0.74
		var base: Transform3D = t0 * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * taille), Vector3.ZERO)
		if assis:
			# (assis : grandi ou rapetissé autour des fesses, posées sur l'assise — autour des pieds, les grands
			# flottaient de 2 à 3 cm et les petits s'enfonçaient, banc_posture du 22/12/2026)
			base = t0 * xf_assise(taille)
		if not assis:
			# (peu tourné : les skis tenus à la main, 0,34 m sur le côté, ne doivent pas sortir des parois)
			base = base * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3.ZERO)
		var cle_p: String = "p:%s:%s" % [pose_assise() if assis else "skis", ("casque" if rng.randf() < 0.72 or code > 1.5 else "bonnet") + ("_f" if rng.randf() < 0.45 else "")]
		(xf[cle_p] as Array).append(base)
		(cu[cle_p] as Array).append(Color(rng.randf(), rng.randf(), rng.randf(), code))
		var g_mat: Color = Color(rng.randf(), rng.randf(), rng.randf(), 1.0)
		if siege:
			# skis aux pieds, sous le siège (chevilles du skieur assis : 0,11 m de haut, 0,43 m devant)
			# (goutte : pieds en retrait, skis sous le repose-pieds baissé : SKIS_GOUTTE)
			(xf["g:skis_pieds"] as Array).append(base * skis_assis())
			(cu["g:skis_pieds"] as Array).append(g_mat)
		elif not assis and rng.randf() < 0.75:
			(xf["g:skis"] as Array).append(base * Transform3D(Basis.IDENTITY, SkieurMesh.ANCRE_SKIS))
			(cu["g:skis"] as Array).append(g_mat)
		for cle2 in maill:
			(_pax_pre[cle2] as Array).append((xf[cle2] as Array).size())
	var parent: Node3D = _susp if _susp != null else self
	var noeud := Node3D.new()
	noeud.name = "Passagers"
	parent.add_child(noeud)
	var fin: float = portee_passagers()
	for cle3 in maill:
		var liste: Array = xf[cle3]
		if liste.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = maill[cle3]
		mm.instance_count = liste.size()
		for k in range(liste.size()):
			mm.set_instance_transform(k, liste[k])
			mm.set_instance_custom_data(k, cu[cle3][k])
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = cle3.replace(":", "_")
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = fin
		mi.visibility_range_end_margin = 10.0
		noeud.add_child(mi)
		_pax_mmi[cle3] = mi
		_pax_xf[cle3] = liste


## Passagers dessinés écartés du skieur (retour d'utilisateur du 21/11/2026, vidéo iPad, dans la rame du Funival :
## « un bloc obscurcit la vue vers l'aval ») : on entre à pied dans la rame, où les passagers dessinés occupent leurs
## places ; ceux qui tombaient sur le skieur ou la caméra remplissaient l'écran de grands aplats (blouson, skis,
## visage vus à 10 cm). Ceux à moins de `r` m (au sol, repère du véhicule) des points `pts` sont repliés ; les
## autres reprennent leur place. r = 0 : tous à leur place.
var _pax_xf: Dictionary = {}            # clé → transformées des places (repère du nœud des passagers)
var _pax_replies: Dictionary = {}       # clé → indices repliés
const XF_REPLIE: Transform3D = Transform3D(Basis(Vector3(1e-4, 0, 0), Vector3(0, 1e-4, 0), Vector3(0, 0, 1e-4)), Vector3.ZERO)


func degager_passagers(pts: Array, r: float) -> void:
	for cle in _pax_mmi:
		var mm: MultiMesh = (_pax_mmi[cle] as MultiMeshInstance3D).multimesh
		var liste: Array = _pax_xf.get(cle, [])
		var avant: PackedInt32Array = _pax_replies.get(cle, PackedInt32Array())
		var apres: PackedInt32Array = PackedInt32Array()
		if r > 0.0:
			for k in range(mini(mm.visible_instance_count, liste.size())):
				var o: Vector3 = (liste[k] as Transform3D).origin
				for q in pts:
					var ql: Vector3 = q
					if Vector2(o.x - ql.x, o.z - ql.z).length() < r and absf(o.y - ql.y) < 2.5:
						apres.append(k)
						break
		if apres == avant:
			continue
		for k2 in avant:
			if k2 < liste.size() and not apres.has(k2):
				mm.set_instance_transform(k2, liste[k2])
		for k3 in apres:
			if not avant.has(k3):
				var x: Transform3D = XF_REPLIE
				x.origin = (liste[k3] as Transform3D).origin
				mm.set_instance_transform(k3, x)
		_pax_replies[cle] = apres


## Passagers dessinés pas encore créés (leurs MultiMesh se font au premier poser_passagers).
func passagers_a_creer() -> bool:
	return not famille.begins_with("perche") and _pax_mmi.is_empty() and _pax_places == 0


## `n` passagers à bord (au-delà des places dessinées : toutes affichées).
func poser_passagers(n: int, graine: int) -> void:
	if famille.begins_with("perche"):
		return
	if _pax_mmi.is_empty() and _pax_places == 0:
		_creer_passagers(graine)
	n = clampi(n, 0, _pax_places)
	if n == _pax_n:
		return
	_pax_n = n
	for cle in _pax_mmi:
		(_pax_mmi[cle] as MultiMeshInstance3D).multimesh.visible_instance_count = int(_pax_pre[cle][n])
	if skis_fentes != null or not _skis_ranges.is_empty() and cabine and oeuf_complet():
		_maj_skis_ranges()


## Où poser le skieur assis (repère du véhicule) : origine aux pieds, 0,42 m
## devant le bassin (convention de SkieurJoueur.asseoir), tourné vers −Z.
## Siège : place `i` ; cabine : banquette arrière, face à l'amont.
## `avant` : banquette avant d'une cabine, face à l'arrière (+Z).
## Funitel où tout le monde voyage debout (CabineFunitel.FICHES).
func debout() -> bool:
	return famille == "cabine_3s" and ecart_funitel > 0.0 and CabineFunitel.debout(teinte)


func place_assise(i: int = -1, avant: bool = false) -> Vector3:
	if famille == "cabine_tph" and nacelle_service:
		return Vector3(0.0, -H_CABLE_NACELLE, (clampf(float(i if i >= 0 else 1), 0.0, 2.0) - 1.0) * 0.55)
	if famille == "cabine_tph":
		# debout, au milieu de la cabine (on tient la barre)
		var yp2: float = -h_susp_tph() - 0.08 - 2.70 + 0.12 + DY_DEBOUT
		if _a_deux_etages():
			yp2 = CabineDeuxEtages.y_plancher(niveau_joueur) + DY_DEBOUT
		var zi: float = (clampf(float(i if i >= 0 else 2), 0.0, 4.0) - 2.0) * (0.4 if est_ronde(teinte) else 1.0)
		return Vector3(0.6, yp2, zi)
	if famille == "cabine_3s":
		# banquettes de 6 places face à face (z = ±0,95), plancher 0,20 m
		# au-dessus du bas de la caisse
		var yp: float = -_hs3() - 0.08 - _h_cab("cabine_3s") + 0.22
		# (caisse du modèle, à l'échelle 0,70 du chariot : places de 0,43 m, assise à 0,45 m du plancher, banquettes à
		# 1,10 m du milieu, mesurés dans le modèle)
		var g3: bool = _caisse_3s_modele()
		# (modèle : places de 0,41 m — à 0,43, les pieds des places du bout entraient de 6 à 10 cm dans la coque ; bassins
		# 4 et 1,5 cm plus avant que mesuré : le bas du dos entrait dans l'angle du dossier — banc_posture du 22/12/2026)
		var xi: float = (clampf(float(i if i >= 0 else 2), 0.0, 5.0) - 2.5) * (0.41 if g3 else 0.45)
		if debout():
			# (tout le monde debout : cinq places en travers, au milieu de la caisse)
			return Vector3((clampf(float(i if i >= 0 else 2), 0.0, 4.0) - 2.0) * 0.45, yp + DY_DEBOUT, 0.0)
		if ecart_funitel > 0.0 and CabineFunitel.forme(teinte) != "":
			var ff: Dictionary = CabineFunitel.fiche(teinte)
			var nb3: int = int(ff["assis"])
			xi = (clampf(float(i if i >= 0 else 2), 0.0, float(nb3 - 1)) - (nb3 - 1) * 0.5) * float(ff["pas"])
			if CabineFunitel.avec_modele(teinte):
				yp += CabineFunitel.DY_PIEDS_MODELE - 0.035
		var zs: float = _z_place_cabine()
		return Vector3(xi, yp + 0.44 + 0.045 - 0.45 + (DY_ASSISE_3S if g3 else 0.0), -zs if avant else zs)
	if cabine:
		# (petite cabine du pulsé : 2 places par banquette, banquettes rapprochées avec la caisse réduite)
		var hs: float = h_susp_cabine
		var y_banc: float = -hs - 0.10 - 2.25 + 0.15 + 0.46
		var nb: int = places_banquette()
		var xi: float = (clampf(float(i if i >= 0 else nb / 2), 0.0, float(nb - 1)) - (nb - 1) * 0.5) * pas_place() + _x0_places()
		var zs: float = _z_place_cabine()
		if not _glb_caisse().is_empty():
			y_banc += float(_cotes_glb().dy) + float(_cotes_glb().get("dy_place", 0.0))
		elif oeuf_complet():
			y_banc += OEUF_DY_BANC
		return Vector3(xi, y_banc - 0.45, -zs if avant else zs)
	var W: float = _largeur_siege()
	var k: int = i if i >= 0 else maxi(0, places / 2 - 1)
	var cx: float = -W * 0.5 + (0.10 + 0.50 * (k + 0.5)) * _ech_siege()
	if est_goutte():
		cx = (k - (places - 1) * 0.5) * (PAS_GOUTTE_2 if places <= 2 else PAS_GOUTTE_3)
	var y_assise: float = -_haut_suspente() - 0.12 - 0.98 + 0.045
	var cale: Vector2 = _cale_assise()
	return Vector3(cx, y_assise - 0.45 + cale.x, -0.42 + _dz_siege() + cale.y)


## Debout sur le plancher du téléphérique et du funitel : semelles 1,5 cm dessous jusqu'au 22/12/2026 (banc_posture).
const DY_DEBOUT: float = 0.016


## Fesses du passager assis (repère de son corps : sous le bassin, au contact de l'assise).
const FESSES: Vector3 = Vector3(0.0, 0.45, 0.03)
## Calage des places sur les assises des modèles 3D (banc_posture du 22/12/2026 : profils mesurés sous la place 1,
## repère du corps) : [en hauteur, vers l'arrière] (m). Goutte : assise creusée, 0,44 m au bord avant, 0,33-0,39 m au
## bassin (plus bas, les mollets entrent dans le bord avant). Siège 4 places du modèle : assise inclinée vers l'arrière
## (0,36 m à 0,25 m devant le bassin, 0,27 m au bassin), dossier incliné à 0,32 m derrière le bassin (0,40 m à hauteur de
## poitrine) — le corps flottait 17 à 20 cm au-dessus, loin du dossier.
const CALE_GOUTTE: Vector2 = Vector2(-0.04, -0.015)
const CALE_SIEGE_4: Vector2 = Vector2(-0.10, 0.15)


func _cale_assise() -> Vector2:
	if est_goutte():
		return CALE_GOUTTE
	if (famille == "siege_leitner_4" or modele_siege == "siege_4") and Modeles3D.existe("siege_4"):
		return CALE_SIEGE_4
	return Vector2.ZERO


## Distance (repère du véhicule, valeur absolue) des pieds de la pose ordinaire au milieu, banquette arrière : bassin
## 0,42 m derrière.
func _z_place_cabine() -> float:
	if famille == "cabine_3s":
		if ecart_funitel > 0.0 and CabineFunitel.avec_modele(teinte):
			return CabineFunitel.BANC_Z_MODELE + 0.04 - 0.42 + DZ_PLACE_DIAMOND
		return (1.06 if _caisse_3s_modele() else 1.035) - 0.42
	# (bassin au-dessus de l'assise : 4 cm au-delà de son milieu jusqu'au 22/12/2026 ; depuis, 1 cm avant, 1,5 cm dans
	# la petite cabine : le bas du dos entrait de 3 à 6 cm dans l'angle de la banquette et du dossier — banc_posture)
	var zs: float = BANC_Z * echelle_caisse().z + (-0.015 if petite_cabine() else -0.01) - 0.42
	if not _glb_caisse().is_empty():
		zs = float(_cotes_glb().banc_z) + 0.04 - 0.42 + float(_cotes_glb().get("dz_place", 0.0))
	elif oeuf_complet():
		zs += OEUF_DZ_PLACE
	return zs


## Cabine galbée de 6 places d'un téléphérique par trains, sur la suspente droite et le chariot sombre d'origine (reportage :
## caisses Sigma EVO6 de 2019, deux banquettes de trois places face à face). Forme voisine, celle de la Symphony : ESTIMÉE.
const EVO6: String = "evo6"


## Petite cabine de télécabine pulsée (caisse réduite, PLACES_PULSE places).
func petite_cabine() -> bool:
	return sans_tige and famille.begins_with("cabine") and famille != "cabine_3s" and famille != "cabine_tph" and not Cabine1974.est(modele_cabine) and modele_cabine != EVO6


## Échelle de la caisse dans le repère du véhicule (1 sauf la petite cabine du pulsé et les places de la fiche).
func echelle_caisse() -> Vector3:
	if petite_cabine():
		return ECH_CAISSE_PULSE
	if not _glb_caisse().is_empty():
		return Vector3.ONE                      # (le modèle est déjà à ses places)
	if cabine and places_cabine > 0:
		return echelle_places(places_cabine)
	return Vector3.ONE


## Caisse d'une télécabine de `n` places, relative à celle de 10 places (Omega V : 2,46 m en travers du câble, 1,68 m
## dans son sens, 2,25 m de haut ; banquettes de 5 places de 46 cm). La hauteur ne change pas (plancher au niveau du
## quai) ; en travers, la longueur des banquettes (n/2 places de PAS_PLACE_CABINE et le jeu des bouts) ; dans le sens
## du câble, l'espace entre les banquettes. Cotes ESTIMÉES (pas de cotes publiées trouvées, 15/12/2026 :
## documentation de travail hors du dépôt) : 4 places comme l'Omega III du pulsé (photos), 12 places à banquettes de
## 6, 15-16 places « presque carrées » (CWA : 10 assis, 5 debout) — banquettes de 5, caisse élargie pour les debout.
static func echelle_places(n: int) -> Vector3:
	if n <= 0:
		return Vector3.ONE
	if n <= 10 and n >= 9:
		return Vector3(1.02, 1.0, 1.0)          # (les coudes des places des bouts touchaient les flancs)
	if n <= 4:
		return Vector3(0.66, 1.0, 0.80)
	if n <= 6:
		return Vector3(0.78, 1.0, 0.86)
	if n <= 8:
		return Vector3(0.90, 1.0, 0.93)
	if n <= 12:
		return Vector3(1.23, 1.0, 1.08)
	return Vector3(1.06, 1.0, 1.36)


## Places par banquette d'une télécabine (5 ; 2 dans la petite cabine du pulsé ; 6 au 3S ; la moitié des places de
## la fiche, arrondie au-dessus — 5 places : 3 + 3 —, 5 au-delà de 12 : le reste debout).
func places_banquette() -> int:
	if famille == "cabine_3s":
		return 6
	if cabine and places_cabine > 0 and not petite_cabine():
		return 5 if places > 12 else maxi(1, (places + 1) / 2)
	return maxi(1, places / 2)


## Sigma Diamond (Tignes : « cabine_diamond » ; stations de la porte : « cabine_sigma_diamond »).
static func est_diamond(fam: String) -> bool:
	return fam == "cabine_diamond" or fam == "cabine_sigma_diamond"


## Formes de caisse propres aux stations de la porte (Tignes et Val d'Isère gardent les leurs).
static func forme_propre(fam: String) -> bool:
	return fam == "cabine_sigma_diamond" or fam == "cabine_sigma_symphony" or fam == "cabine_ancienne"


## Demi-largeurs (x en travers, z dans le sens du câble) de la coque à `d` m sous le toit, entre deux anneaux.
static func _demi_coque(fam: String, d: float) -> Vector2:
	var pr: Array = _profil_cabine(fam)
	for i in range(pr.size() - 1):
		var d0: float = -float(pr[i][0])
		var d1: float = -float(pr[i + 1][0])
		if d >= d0 and d <= d1:
			var t: float = (d - d0) / maxf(d1 - d0, 1e-4)
			return Vector2(lerpf(float(pr[i][1]), float(pr[i + 1][1]), t), lerpf(float(pr[i][2]), float(pr[i + 1][2]), t))
	return Vector2(float(pr[pr.size() - 1][1]), float(pr[pr.size() - 1][2]))


## Face extérieure (x) du vantail fermé d'une caisse dessinée, à `d` m sous le toit : la coque, 3 cm au-dehors.
static func _face_vantail(fam: String, d: float) -> float:
	return _demi_coque(fam, d).x + 0.03


## Pour CommandesGare.glissieres : (face du vantail, demi-largeur du vantail, demi-largeur de la caisse) à `d` m sous le toit.
static func _forme_vantail(d: float, fam: String) -> Vector3:
	var pr: Array = _profil_cabine(fam)
	var i: int = 0
	while i < pr.size() - 1 and -float(pr[i][0]) < d - 0.005:
		i += 1
	return Vector3(_face_vantail(fam, d), _s_porte(fam) * (float(pr[i][2]) - float(pr[i][3])), float(pr[i][2]))


## Place (rang sur la banquette) la plus proche de l'abscisse `x` (m, en travers, repère du véhicule) d'une
## télécabine : places de PAS_PLACE_CABINE centrées sur l'axe (rang impair : une place au milieu).
func place_cabine(x: float) -> int:
	var nb: int = places_banquette()
	var u: float = (x - _x0_places()) / pas_place()
	if nb % 2 == 1:
		return clampi(int(round(u)) + nb / 2, 0, nb - 1)
	return clampi(int(floor(u)) + nb / 2, 0, nb - 1)


## Pas des places d'une banquette de télécabine (m) : celui des banquettes du modèle 3D de la caisse s'il est là.
func pas_place() -> float:
	return float(_cotes_glb().get("pas", PAS_PLACE_CABINE)) if not _glb_caisse().is_empty() else PAS_PLACE_CABINE


func _x0_places() -> float:
	return float(_cotes_glb().get("x0", 0.0)) if not _glb_caisse().is_empty() else 0.0


## Formes de collision (repère NON MIROIR du véhicule, extérieur de la
## boucle du côté `cote_ext` = ±1 en x) : assise et dossier d'un siège ;
## plancher, toit et parois d'une cabine, la paroi côté portes à part (on
## l'active portes fermées). [[taille, centre, est_porte]…]
func formes_collision(cote_ext: float) -> Array:
	var f: Array = []
	if famille.begins_with("perche"):
		return f
	if famille == "cabine_tph" and nacelle_service:
		# nacelle : plancher, toit, parois pleines jusqu'à la lisse ; portillon du côté du quai
		var yn: float = -H_CABLE_NACELLE
		f.append([Vector3(L_NACELLE_X, 0.10, L_NACELLE_Z), Vector3(0, yn - 0.05, 0), false])
		f.append([Vector3(L_NACELLE_X, 0.08, L_NACELLE_Z), Vector3(0, yn + H_NACELLE, 0), false])
		for sz in [-1.0, 1.0]:
			f.append([Vector3(L_NACELLE_X, 1.10, 0.06), Vector3(0, yn + 0.55, sz * L_NACELLE_Z * 0.5), false])
		f.append([Vector3(0.06, 1.10, L_NACELLE_Z), Vector3(cote_ext * L_NACELLE_X * 0.5, yn + 0.55, 0), false])
		f.append([Vector3(0.06, 1.10, L_NACELLE_Z), Vector3(-cote_ext * L_NACELLE_X * 0.5, yn + 0.55, 0), true])
		return f
	if _a_deux_etages():
		return CabineDeuxEtages.formes()
	if famille == "cabine_tph":
		var yt: float = -h_susp_tph() - 0.08 - 2.70 + 0.12
		var lz: float = 3.0 if est_ronde(teinte) else 5.6 * CabineMonoporteur.echelle(teinte).z          # (caisse ronde : boîte au diamètre de la caisse)
		var dl: float = demi_largeur_tph(teinte) - 0.01           # (parois : 1,51 m ; Aiguille du Midi : 1,30 m)
		var lx: float = 2.0 * dl - 0.02
		f.append([Vector3(lx, 0.15, lz), Vector3(0, yt - 0.075, 0), false])
		f.append([Vector3(lx, 0.10, lz), Vector3(0, CabineAiguilleRouge.Y_TOIT - 0.04 if CabineAiguilleRouge.est(teinte) else -h_susp_tph() - 0.12, 0), false])
		f.append([Vector3(lx, 2.5, 0.06), Vector3(0, yt + 1.25, -lz * 0.5 + 0.01), false])
		f.append([Vector3(lx, 2.5, 0.06), Vector3(0, yt + 1.25, lz * 0.5 - 0.01), false])
		f.append([Vector3(0.06, 2.5, lz), Vector3(-cote_ext * dl, yt + 1.25, 0), true])      # (portes des deux côtés)
		# (ancienne cabine du Sancy : le flanc extérieur ne s'ouvre pas)
		f.append([Vector3(0.06, 2.5, lz), Vector3(cote_ext * dl, yt + 1.25, 0), CabineMonoporteur.forme(teinte) != "rivetee"])
		return f
	if famille == "cabine_3s":
		var yb: float = -_hs3() - 0.08 - _h_cab("cabine_3s") + 0.22
		f.append([Vector3(2.9, 0.15, 2.8), Vector3(0, yb - 0.075, 0), false])           # plancher
		f.append([Vector3(2.8, 0.10, 2.7), Vector3(0, -_hs3() - 0.10, 0), false])    # toit
		# (caisse du modèle : 3,02 × 2,93 m, banquettes de 0,45 m de haut ; caisse dessinée : 2,93 × 2,83 m)
		var k3: float = 1.033 if _caisse_3s_modele() else 1.0
		var hb3: float = 0.45 if _caisse_3s_modele() else 0.42
		f.append([Vector3(2.9, 2.45, 0.06), Vector3(0, yb + 1.22, -1.44 * k3), false])
		f.append([Vector3(2.9, 2.45, 0.06), Vector3(0, yb + 1.22, 1.44 * k3), false])
		f.append([Vector3(0.06, 2.45, 2.8), Vector3(-cote_ext * 1.50 * k3, yb + 1.22, 0), false])
		f.append([Vector3(0.06, 2.45, 2.8), Vector3(cote_ext * 1.50 * k3, yb + 1.22, 0), true])     # côté portes
		if debout():
			return f
		f.append([Vector3(2.7, hb3, 0.40), Vector3(0, yb + hb3 * 0.5, 1.09 * k3), false])
		f.append([Vector3(2.7, hb3, 0.40), Vector3(0, yb + hb3 * 0.5, -1.09 * k3), false])
		return f
	if cabine:
		var hs: float = h_susp_cabine
		var yb: float = -hs - 0.10 - 2.25
		f.append([Vector3(2.3, 0.15, 1.5), Vector3(0, yb + 0.075, 0), false])           # plancher
		f.append([Vector3(2.0, 0.10, 1.0), Vector3(0, -hs - 0.15, 0), false])           # toit
		f.append([Vector3(2.3, 2.2, 0.06), Vector3(0, yb + 1.15, -0.80), false])        # face avant
		f.append([Vector3(2.3, 2.2, 0.06), Vector3(0, yb + 1.15, 0.80), false])         # face arrière
		f.append([Vector3(0.06, 2.2, 1.6), Vector3(-cote_ext * 1.17, yb + 1.15, 0), false])  # côté plein
		f.append([Vector3(0.06, 2.2, 1.6), Vector3(cote_ext * 1.17, yb + 1.15, 0), true])    # côté portes
		f.append([Vector3(2.2, 0.45, 0.40), Vector3(0, yb + 0.37, BANC_Z), false])      # banquettes
		f.append([Vector3(2.2, 0.45, 0.40), Vector3(0, yb + 0.37, -BANC_Z), false])
		var ech: Vector3 = echelle_caisse()
		if not _glb_caisse().is_empty():
			# (caisse du modèle : 2,28 ou 2,71 m en travers, 2,05 m dans le sens du câble, banquettes à ±0,59 m)
			var cg: Dictionary = _cotes_glb()
			ech = cg.ech
			f[6][1] = Vector3(0, yb + 0.37 + float(cg.dy), float(cg.banc_z) / ech.z)
			f[7][1] = Vector3(0, yb + 0.37 + float(cg.dy), -float(cg.banc_z) / ech.z)
		if ech != Vector3.ONE:
			# (caisse réduite ou agrandie dans le plan : parois et banquettes avec elle)
			for e in f:
				e[0] = (e[0] as Vector3) * ech
				e[1] = (e[1] as Vector3) * ech
		return f
	var W: float = _largeur_siege()
	var y_s: float = -_haut_suspente() - 0.12 - 0.98
	f.append([Vector3(W, 0.12, 0.50), Vector3(0, y_s, -0.08), false])
	f.append([Vector3(W, 0.60, 0.08), Vector3(0, y_s + 0.36, 0.22), false])
	return f


func _largeur_siege() -> float:
	return (0.50 * places + 0.20) * _ech_siege()


## Siège « goutte d'eau » d'après le modèle 3D (kit à l'échelle G, 1/22,5, posé à cette seule échelle) : pince → haut
## de l'assise (136 − 8,5) mm × 22,5 = 2,87 m, soit une suspente HS_GOUTTE (0,235 m de moins que les sièges dessinés
## de 2 à 4 places : câble en gare abaissé d'autant, LigneRemontee._reglages_trace) ; places de 0,462 m (banquette de
## 3 places : 1,54 m).
const HS_GOUTTE: float = 1.815
const ECH_GOUTTE: float = 22.5 / 24.35
## Milieu de la plaque en losange du modèle (repère Siege), 2 et 3 places ; plaque épaisse de 27 mm.
const NO_GOUTTE_2: Vector3 = Vector3(0.245, 0.47, 0.0205)
const NO_GOUTTE_3: Vector3 = Vector3(0.35, 0.47, 0.0205)


func est_goutte() -> bool:
	return modele_siege.begins_with("siege_goutte") and Modeles3D.existe(modele_siege)


func _ech_siege() -> float:
	return ECH_GOUTTE if est_goutte() else 1.0


func _haut_suspente() -> float:
	# pince → assise mesuré en vidéo : TSD4 3,1 m, TSD6 3,2 m, TSD8 3,9 m (±0,4)
	if est_goutte() or modele_siege == "siege_fixe_2_cintre":
		return HS_GOUTTE
	return 2.85 if places >= 8 else (2.35 if places >= 6 else 2.05)


func _siege() -> void:
	# un seul siège pour toutes les lignes : celui mis au point sur le
	# Marmottes Express (« le but de faire les tests sur Marmottes c'est
	# d'utiliser les mêmes sièges partout » — retour d'utilisateur, 24/10/2026) ;
	# seules les couleurs, le nombre de places et la bulle changent
	if famille == "siege_leitner_4" and Modeles3D.existe("siege_4"):
		_siege_glb("siege_4")
		return
	if not modele_siege.is_empty() and Modeles3D.existe(modele_siege):
		_siege_glb(modele_siege)
		return
	if modele_siege == "siege_fixe_4b":
		_siege_fixe_4b()
		return
	if modele_siege == "siege_fixe_2_cintre":
		_siege_fixe_2_cintre()
		return
	if famille.begins_with("siege"):
		_siege_bmf()
		if famille.ends_with("_bulle"):
			_bulle_siege(get_node("Siege"), _largeur_siege())
		return
	var fixe: bool = constructeur() == "fixe"
	var x0: float = 0.10 if not fixe else 0.07     # attache de la suspente sous la pince
	var hs: float = _haut_suspente()
	var sus_m: String = "acier_noir" if constructeur() in ["poma", "leitner"] else "galva"
	# suspente : sort de la pince vers l'extérieur, descend, puis revient au
	# droit du câble au-dessus du dossier (le véhicule pend sous le câble)
	var pts: PackedVector3Array = PackedVector3Array()
	# attache sous le bras de la pince (débrayable) ou sous la monopince (fixe)
	var x_att: float = A108_PIVOT.x if not fixe else x0 + 0.10
	var y_att: float = A108_PIVOT.y if not fixe else 0.02
	pivot = Vector3(x_att, y_att, 0)
	if not fixe:
		_tige_guidage()
	pts.append(Vector3(x_att, y_att, 0))
	pts.append(Vector3(0.46, y_att - 0.04, 0))
	pts.append(Vector3(0.52, -0.25, 0))
	pts.append(Vector3(0.50, -hs + 0.70, 0))
	for p in RemonteeKit.arc(Vector3(0.10, -hs + 0.70, 0), Vector3.RIGHT, Vector3.DOWN, 0.40, 0.0, PI * 0.5, 8):
		pts.append(p)
	RemonteeKit.tube(self, pts, 0.05 if not fixe else 0.045, sus_m, 12)
	var siege: Node3D = Node3D.new()
	siege.name = "Siege"
	siege.position = Vector3(0.0, -hs - 0.12, 0)
	add_child(siege)
	var W: float = _largeur_siege()
	_ossature_moderne(siege, W, sus_m)
	_garde_corps(siege, W, sus_m)
	if famille.ends_with("_bulle"):
		_bulle_siege(siege, W)


## Siège 4 places d'après un modèle 3D acheté, s'il est là (Modeles3D « siege_4 », res://modeles_prives/) : assise, dossier, cadre en C et
## suspente, étirée par l'export de son coude jusqu'au pivot de la pince ; pince, tige de guidage et garde-corps animé
## du moteur. Mêmes cotes que les autres sièges (haut de l'assise, places, garde-corps : place_assise, _garde_corps_bmf).
func _siege_glb(nom: String) -> void:
	var hs: float = _haut_suspente()
	var dz: float = _dz_siege()
	if constructeur() == "fixe":
		pivot = Vector3(0.17, 0.02, 0)          # (monopince, comme _siege_bmf)
	else:
		_tige_guidage()
		pivot = _attache_debrayable()
		if not pivot.is_equal_approx(A108_PIVOT):
			# (la suspente du modèle s'arrête à x 0,28, z 0,18, derrière le câble ; la pince la reçoit à x 0,50, z 0 :
			# col de cygne entre les deux — il manquait, banc_pinces du 28/12/2026 ; tracé ESTIMÉ)
			_oeil_bras()
			RemonteeKit.tube(self, PackedVector3Array([Vector3(0.281, -0.16, 0.183), Vector3(0.300, -0.11, 0.165),
				Vector3(0.400, -0.09, 0.090), Vector3(0.480, -0.07, 0.020), Vector3(pivot.x, -0.03, 0), pivot]), 0.036, "acier_noir", 10)
		_mi_suspente = Vector3(0.26, (A108_PIVOT.y - hs - 0.12 + 0.30) * 0.5, 0.17)     # (montant droit du modèle, x 0,21–0,31)
	var siege: Node3D = Node3D.new()
	siege.name = "Siege"
	siege.position = Vector3(0.0, -hs - 0.12, dz)
	add_child(siege)
	var mm: Dictionary = _maillages_glb(nom, famille, teinte)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Ossature"
	mi.mesh = mm.get("siege")
	siege.add_child(mi)
	if nom.begins_with("siege_goutte"):
		# goutte : numéro bleu dans un ovale blanc, au milieu de la plaque en losange du haut de la goutte, des deux côtés
		# (retour d'utilisateur du 27/12/2026 : il flottait dans le vide ; photos de reportage)
		var c: Vector3 = NO_GOUTTE_2 if places <= 2 else NO_GOUTTE_3
		for cote in [-1.0, 1.0]:
			RemonteeKit.cylindre(siege, 1.0, 1.0, 1.0, Transform3D(Basis(Vector3(0.088, 0, 0), Vector3(0, 0, 0.004 * cote),
				Vector3(0, -0.058 * cote, 0)), Vector3(c.x, c.y, c.z + cote * 0.0145)), "blanc_plaque", 24)
			_numero(siege, str(numero), Vector3(c.x, c.y, c.z + cote * 0.0185), PI if cote < 0.0 else 0.0, 52, 0.0016,
				Color(0.07, 0.16, 0.46), 0.0, "%d")
	else:
		# numéro sur la traverse haute du cadre, des deux côtés
		_numero(siege, str(numero), Vector3(0.0, -0.10, 0.12), PI, 52, 0.0016, Color(0.93, 0.93, 0.93), 0.0, "%d")
		_numero(siege, str(numero), Vector3(0.0, -0.10, 0.28), 0.0, 52, 0.0016, Color(0.93, 0.93, 0.93), 0.0, "%d")
	_garde_corps(siege, _largeur_siege(), "acier_noir")


## Siège 4 places du modèle sur une ligne à pinces fixes : le haut de sa suspente est à 0,17 m derrière l'axe de la
## pince (z 0,14 à 0,20, bras de la pince débrayable), à côté du collier de la pince fixe, posé à z = 0 ; le siège
## (passagers et garde-corps compris) avance d'autant pour que la suspente monte dans l'oreille du collier.
const DZ_SIEGE_4_FIXE: float = -0.17


func _dz_siege() -> float:
	return DZ_SIEGE_4_FIXE if not cabine and constructeur() == "fixe" and modele_siege == "siege_4" and Modeles3D.existe("siege_4") else 0.0


## Siège BMF 6 places du Marmottes Express, d'après les photos de la ligne
## (reportage remontees-mecaniques.net, 2011) : la suspente se cintre et
## tombe au milieu d'une POUTRE DE TÊTE en treillis qui court sur toute la
## largeur (numéro du siège dessus) ; à chaque bout, un gros cadre tubulaire
## descend derrière le dossier et se cintre en grand rayon sous l'assise ;
## dossier bas et peu incliné (« un angle du dossier et de l'assise moins
## incliné », la marque BMF) ; six coussins noirs sur un grand carénage
## aluminium sous l'assise. Mêmes cotes d'assise que les autres sièges.
func _siege_bmf() -> void:
	var hs: float = _haut_suspente()
	var m_alu: String = "alu_pince"
	var fixe: bool = constructeur() == "fixe"
	var att: Vector3 = _attache_debrayable() if not fixe else Vector3(0.17, 0.02, 0)      # bras de la pince, ou monopince
	var x_att: float = att.x
	var y_att: float = att.y
	if not fixe:
		_tige_guidage()
	pivot = Vector3(x_att, y_att, 0)
	_oeil_bras()
	# siège à bulle (Lanches) : arceau à ~1,55 m au-dessus de l'assise (vidéos
	# de la ligne), la bulle ouverte se loge dessous → poutre remontée
	var dp: float = 0.55 if famille.ends_with("_bulle") else 0.0
	var pts: PackedVector3Array = PackedVector3Array()
	pts.append(Vector3(x_att, y_att, 0))
	pts.append(Vector3(maxf(0.44, x_att + 0.04), y_att - 0.06, 0))
	pts.append(Vector3(0.50, -0.30, 0))
	pts.append(Vector3(0.50, -hs + 0.75 + dp, 0))
	if not fixe:
		_mi_suspente = Vector3(0.50, (-0.30 - hs + 0.75 + dp) * 0.5, 0)
	# (le bas revient vers l'arrière, jusque dans l'attache de la poutre de tête, posée à z = 0,18 derrière le
	# câble : tombé tout droit, le bras s'arrêtait 8 cm devant elle, sans la toucher)
	var arc_bas: PackedVector3Array = RemonteeKit.arc(Vector3(0.12, -hs + 0.75 + dp, 0), Vector3.RIGHT, Vector3.DOWN, 0.38, 0.0, PI * 0.5, 8)
	var z_att: float = 0.18
	for i in range(arc_bas.size()):
		var q: Vector3 = arc_bas[i]
		q.z = z_att * 0.6 * float(i) / (arc_bas.size() - 1)
		pts.append(q)
	pts.append(Vector3(0.0, -hs + 0.15 + dp, z_att))
	RemonteeKit.tube(self, pts, 0.05, m_alu, 12)
	var siege: Node3D = Node3D.new()
	siege.name = "Siege"
	siege.position = Vector3(0.0, -hs - 0.12, 0)
	add_child(siege)
	var W: float = _largeur_siege()
	var xb: float = W * 0.5 + 0.03
	# poutre de tête (gros plans de la ligne) : UNE tôle verticale, pleine au
	# milieu (attache de la suspente, plaque du numéro) et aux deux bouts,
	# ajourée de triangles entre les deux ; posée sur un longeron inférieur
	# en caisson, sous lequel sortent les cadres latéraux
	var yb0: float = 0.05 + dp
	var yb1: float = 0.21 + dp
	var zb: float = 0.18
	var ep: float = 0.022
	var hp: float = yb1 - yb0
	var plein_c: float = 0.36                   # demi-largeur pleine au milieu
	var plein_b: float = 0.30                   # longueur pleine à chaque bout
	# sièges Études de Transports (photos de Bollin-Fresse) : pas de treillis, une tôle
	# pleine sur toute la largeur, percée de quelques trous ronds de part et d'autre du numéro
	var et: bool = famille.begins_with("siege_doppelmayr_e98")
	# 8 places de Tommeuses (photos de la ligne) : fronton triangulaire ajouré sur la
	# poutre, dossier d'une pièce bleu marine percé de 7 lumières, assise bleue
	var d8: bool = famille == "siege_doppelmayr_e98_8"
	if d8:
		_fronton_d8(siege, xb, yb0, yb1, zb, ep, m_alu)
	elif et:
		RemonteeKit.boite_en(siege, Vector3(2.0 * xb, hp, ep), Vector3(0, (yb0 + yb1) * 0.5, zb), m_alu)
	else:
		RemonteeKit.boite_en(siege, Vector3(2.0 * plein_c, hp, ep), Vector3(0, (yb0 + yb1) * 0.5, zb), m_alu)
	for sx in [-1.0, 1.0]:
		if d8:
			pass
		elif et:
			for u in [0.38, 0.72]:
				RemonteeKit.cylindre(siege, 0.042, 0.042, ep + 0.004, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * xb * u, (yb0 + yb1) * 0.5, zb)), "noir_mat", 10)
		else:
			RemonteeKit.boite_en(siege, Vector3(plein_b, hp, ep), Vector3(sx * (xb - plein_b * 0.5), (yb0 + yb1) * 0.5, zb), m_alu)
			# zone ajourée : membrures haute et basse, diagonales en zigzag
			var xa: float = plein_c
			var xz: float = xb - plein_b
			for y in [yb1 - 0.02, yb0 + 0.02]:
				RemonteeKit.boite_en(siege, Vector3(xz - xa, 0.04, ep), Vector3(sx * (xa + xz) * 0.5, y, zb), m_alu)
			var nd: int = 5
			for k in range(nd):
				var x0: float = lerpf(xa, xz, float(k) / nd)
				var x1: float = lerpf(xa, xz, float(k + 1) / nd)
				var haut: bool = k % 2 == 0
				RemonteeKit.poutre(siege, Vector3(sx * x0, yb0 + 0.02 if haut else yb1 - 0.02, zb), Vector3(sx * x1, yb1 - 0.02 if haut else yb0 + 0.02, zb),
					0.045, ep, m_alu, Vector3.BACK)
		# boulons des chapes de bout
		for dy in [-0.04, 0.04]:
			RemonteeKit.cylindre(siege, 0.012, 0.012, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * (xb - 0.10), (yb0 + yb1) * 0.5 + dy, zb)), "acier", 6)
	# longeron inférieur en caisson, sur toute la largeur
	RemonteeKit.boite_en(siege, Vector3(2.0 * xb - 0.10, 0.06, 0.12), Vector3(0, yb0 - 0.03, zb + 0.01), m_alu)
	# plaque du numéro au milieu de la tôle, et attache de la suspente
	RemonteeKit.boite_en(siege, Vector3(0.20, 0.10, 0.01), Vector3(0.0, (yb0 + yb1) * 0.5, zb - ep * 0.5 - 0.006), "blanc_plaque")
	# (81 sièges sur la ligne) ; plaque des deux côtés de la tôle
	var no: String = str(numero)
	RemonteeKit.boite_en(siege, Vector3(0.20, 0.10, 0.01), Vector3(0.0, (yb0 + yb1) * 0.5, zb + ep * 0.5 + 0.006), "blanc_plaque")
	_numero(siege, no, Vector3(0.0, (yb0 + yb1) * 0.5, zb - ep * 0.5 - 0.013), PI, 64, 0.0018, Color(0.05, 0.05, 0.06), 0.0, "%d")
	_numero(siege, no, Vector3(0.0, (yb0 + yb1) * 0.5, zb + ep * 0.5 + 0.013), 0.0, 64, 0.0018, Color(0.05, 0.05, 0.06), 0.0, "%d")
	RemonteeKit.boite_en(siege, Vector3(0.16, 0.08, 0.10), Vector3(0.0, yb1 + 0.04, zb), m_alu)
	# cadres latéraux en tube rond : ils sortent horizontalement sous le bout
	# de la poutre, plongent en grand rayon derrière le dossier, puis se
	# cintrent sous l'assise
	for sx in [-1.0, 1.0]:
		var x: float = sx * xb
		var yc: float = yb0 - 0.09
		var cad: PackedVector3Array = PackedVector3Array([Vector3(sx * (xb - 0.42), yc, zb)])
		for p in RemonteeKit.arc(Vector3(sx * (xb - 0.16), yc - 0.16, zb), Vector3.UP, Vector3.RIGHT * sx, 0.16, 0.0, PI * 0.5, 6):
			cad.append(p)
		cad.append(Vector3(x, -0.20, 0.25))
		cad.append(Vector3(x, -0.66, 0.29))
		for p in RemonteeKit.arc(Vector3(x, -0.66, 0.02), Vector3.BACK, Vector3.DOWN, 0.27, 0.0, PI * 0.5, 8):
			cad.append(p)
		cad.append(Vector3(x, -0.93, -0.32))
		RemonteeKit.tube(siege, cad, 0.042, m_alu, 10)
		# collier qui serre le cadre sous le longeron
		RemonteeKit.boite_en(siege, Vector3(0.10, 0.07, 0.12), Vector3(sx * (xb - 0.36), yc + 0.02, zb), m_alu)
	# carénage aluminium sous l'assise, lèvre avant plus sombre
	var t_assise: Basis = Basis(Vector3.RIGHT, 0.06)
	RemonteeKit.coussin(siege, Vector3(2.0 * xb - 0.02, 0.12, 0.58), Transform3D(t_assise, Vector3(0, -1.08, -0.05)), m_alu, 0.045)
	RemonteeKit.coussin(siege, Vector3(2.0 * xb - 0.06, 0.05, 0.05), Transform3D(t_assise, Vector3(0, -1.06, -0.35)), "noir_mat", 0.02)
	# six coussins d'assise et un dossier bas, peu incliné, sur sa coque
	var dossier_h: float = 0.48
	var t_dos: Basis = Basis(Vector3.RIGHT, -0.10)
	var y_dos: float = -0.98 + dossier_h * 0.5 + 0.07
	if d8:
		_dossier_d8(siege, W, dossier_h + 0.08, Transform3D(t_dos, Vector3(0, y_dos, 0.235)))
		for sx in [-1.0, 1.0]:
			RemonteeKit.coussin(siege, Vector3(0.09, 0.14, 0.52), Transform3D(t_assise, Vector3(sx * (W * 0.5 + 0.0), -0.98, -0.07)), "noir_mat", 0.03)
	else:
		RemonteeKit.coussin(siege, Vector3(W - 0.02, dossier_h + 0.06, 0.05), Transform3D(t_dos, Vector3(0, y_dos, 0.245)), "coque_siege", 0.022)
	var couleurs: Array = _couleurs_assise()
	for i in range(places):
		var cx: float = -W * 0.5 + 0.10 + 0.50 * (i + 0.5)
		var coul: String = couleurs[i % couleurs.size()]
		var a: MeshInstance3D = RemonteeKit.coussin(siege, Vector3(0.48, 0.085, 0.48),
			Transform3D(t_assise, Vector3(cx, -0.975, -0.08)), coul, 0.035)
		a.name = "Assise%d" % i
		if not d8:
			RemonteeKit.coussin(siege, Vector3(0.48, dossier_h, 0.08), Transform3D(t_dos, Vector3(cx, y_dos, 0.20)), coul, 0.035)
	# attaches du dossier sous la poutre
	for sx in [-1.0, 1.0]:
		RemonteeKit.barre(siege, Vector3(sx * W * 0.25, yb0, zb), Vector3(sx * W * 0.25, y_dos + dossier_h * 0.5, 0.25), 0.028, m_alu, 8)
	_garde_corps(siege, W, m_alu)


## Siège fixe 4 places « 4b » (photos de lignes à pinces fixes du 21/12/2026 et précisions de l'utilisateur du 22/12 ;
## rapports en largeur d'assise = 1, ESTIMÉS) : grand arceau fermé en tube galvanisé cintré, dans le plan du MILIEU de
## la profondeur de l'assise (le siège est accroché au cadre en son milieu, pas derrière) : 1,14 de large hors tout,
## haut plat 0,60 au-dessus de l'assise, angles du haut de rayon 0,21 ; ses côtés descendent de part et d'autre de
## l'assise, qui y est fixée, et se referment dessous. Suspente de la longueur des autres sièges (pince → assise 1,54 ;
## 1,1 sur les photos : raccourcie à 2,40 m le 22/12/2026, le câble abaissé en gare dégradait le profil des lignes —
## banc_audit_pylones, garde de 2,7 à 1,8 m après le 2e pylône de Chéry Nord), presque droite,
## écartée de 0,20, crochet serré (rayon 0,05) dans le bloc noir boulonné au milieu du haut de l'arceau (plaque blanche
## du numéro). Dossier ajouré (3 lisses sur 5 montants) ; deux montants arrière portent l'axe bas du
## garde-corps ; assise en tôle à boudin avant ; accoudoirs en boucle sur l'arceau. Mêmes cotes d'assise et de dossier
## que le siège dessiné (_siege_bmf) : postures, places et skis inchangés.
const Z_ARCEAU_4B: float = -0.08         # plan de l'arceau : milieu de la profondeur de l'assise
const Y_ARCEAU_4B: float = 0.28          # haut plat de l'arceau (repère Siege) : assise (−0,93) + 0,60 × 2,02 m
const R_ARCEAU_4B: float = 0.42          # rayon des angles du haut : 0,21 × 2,02 m
const Y_BAS_4B: float = -1.13            # bas de l'arceau, sous l'assise (0,20 sous elle)
const Z_MONTANTS_4B: float = 0.24        # montants arrière du dossier, porteurs de l'axe du garde-corps


func _siege_fixe_4b() -> void:
	var hs: float = _haut_suspente()
	var m: String = "galva"
	pivot = Vector3(0.17, 0.02, 0)          # (monopince, comme _siege_bmf)
	var y_s: float = -hs - 0.12               # repère Siege dans le véhicule
	var za: float = Z_ARCEAU_4B
	var yt: float = Y_ARCEAU_4B
	# suspente : presque droite, elle s'écarte de la pince vers le côté jusqu'au plan de l'arceau, puis un crochet serré
	# la ramène dans le haut du bloc
	var y_cr: float = y_s + yt + 0.22
	var pts: PackedVector3Array = PackedVector3Array([pivot, Vector3(0.24, -0.08, 0.0), Vector3(0.40, y_cr, za + 0.02)])
	for p in RemonteeKit.arc(Vector3(0.30, y_cr, za), Vector3.RIGHT, Vector3.DOWN, 0.10, 0.0, PI * 0.5, 6):
		pts.append(p)
	pts.append(Vector3(0.06, y_s + yt + 0.12, za))
	RemonteeKit.tube(self, pts, 0.045, m, 12)
	var siege: Node3D = Node3D.new()
	siege.name = "Siege"
	siege.position = Vector3(0.0, y_s, 0)
	add_child(siege)
	var W: float = _largeur_siege()
	var xb: float = W * 0.5 + 0.03
	var rc: float = R_ARCEAU_4B
	var yb: float = Y_BAS_4B
	var rb: float = 0.22
	# arceau fermé, dans le plan z = za : haut plat, côtés, bas sous l'assise
	var arc_pts: PackedVector3Array = PackedVector3Array()
	arc_pts.append_array(RemonteeKit.arc(Vector3(-xb + rc, yt - rc, za), Vector3.LEFT, Vector3.UP, rc, 0.0, PI * 0.5, 10))
	arc_pts.append_array(RemonteeKit.arc(Vector3(xb - rc, yt - rc, za), Vector3.UP, Vector3.RIGHT, rc, 0.0, PI * 0.5, 10))
	arc_pts.append_array(RemonteeKit.arc(Vector3(xb - rb, yb + rb, za), Vector3.RIGHT, Vector3.DOWN, rb, 0.0, PI * 0.5, 6))
	arc_pts.append_array(RemonteeKit.arc(Vector3(-xb + rb, yb + rb, za), Vector3.DOWN, Vector3.LEFT, rb, 0.0, PI * 0.5, 6))
	arc_pts.append(arc_pts[0])
	RemonteeKit.tube(siege, arc_pts, 0.03, m, 10)
	# bloc noir boulonné au milieu de l'arceau, plaque blanche du numéro des deux côtés
	RemonteeKit.boite_en(siege, Vector3(0.22, 0.16, 0.11), Vector3(0.0, yt + 0.03, za), "acier_noir")
	for dx in [-0.07, 0.07]:
		for dz in [-1.0, 1.0]:
			RemonteeKit.cylindre(siege, 0.012, 0.012, 0.02, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(dx, yt + 0.09, za + dz * 0.06)), "acier", 6)
	var no: String = str(numero)
	for dz in [-1.0, 1.0]:
		RemonteeKit.boite_en(siege, Vector3(0.17, 0.09, 0.008), Vector3(0.0, yt + 0.01, za + dz * 0.059), "blanc_plaque")
		_numero(siege, no, Vector3(0.0, yt + 0.01, za + dz * 0.066), PI if dz < 0.0 else 0.0, 64, 0.0016, Color(0.05, 0.05, 0.06), 0.0, "%d")
	# assise : tôle fixée aux côtés de l'arceau (pattes), sur deux longerons ; boudin noir au bord avant
	var t_assise: Transform3D = Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0, -0.975, -0.08))
	var a: MeshInstance3D = RemonteeKit.coussin(siege, Vector3(W - 0.18, 0.03, 0.48), t_assise * Transform3D(Basis(), Vector3(0, 0.0275, 0)), "peinture_gris", 0.01)
	a.name = "Assise0"
	RemonteeKit.cylindre(siege, 0.025, 0.025, W - 0.16, t_assise * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.0175, -0.245)), "caoutchouc", 10)
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(siege, Vector3(xb - (W * 0.5 - 0.09) + 0.02, 0.05, 0.10), Vector3(sx * (xb + W * 0.5 - 0.09) * 0.5, -0.985, za), m)
	for z in [-0.24, 0.10]:
		RemonteeKit.barre(siege, Vector3(-xb + 0.02, -1.0, z), Vector3(xb - 0.02, -1.0, z), 0.018, m, 8)
	for sx in [-1.0, 1.0]:
		RemonteeKit.barre(siege, Vector3(sx * (xb - 0.02), -1.0, -0.24), Vector3(sx * (xb - 0.02), -1.0, 0.10), 0.018, m, 8)
	# montants arrière : du haut du dossier à l'axe du garde-corps (arrière de l'assise), puis au longeron arrière
	var zm: float = Z_MONTANTS_4B
	for sx in [-1.0, 1.0]:
		RemonteeKit.tube(siege, PackedVector3Array([Vector3(sx * xb, -0.45, zm), Vector3(sx * xb, GC_AXE_4B.y, GC_AXE_4B.z),
			Vector3(sx * xb, -1.0, GC_AXE_4B.z)]), 0.02, m, 8)
	# dossier ajouré : 3 lisses fines devant 5 montants, dans le plan du dossier dessiné (face avant z 0,16 au milieu,
	# incliné de −0,10 rad) ; lisses arrêtées aux montants du bout (le bras du garde-corps passe derrière en se relevant)
	var y_dos: float = -0.67
	for y in [-0.76, -0.645, -0.53]:
		var zl: float = 0.16 - 0.0998 * (y - y_dos) + 0.016
		RemonteeKit.barre(siege, Vector3(-0.99, y, zl), Vector3(0.99, y, zl), 0.016, m, 8)
	for x in [-0.95, -0.475, 0.0, 0.475, 0.95]:
		var z1: float = 0.16 - 0.0998 * (-0.45 - y_dos) + 0.048
		var z2: float = 0.16 - 0.0998 * (-0.95 - y_dos) + 0.048
		RemonteeKit.tube(siege, PackedVector3Array([Vector3(x, -0.45, z1), Vector3(x, -0.95, z2), Vector3(x, -1.0, 0.10)]), 0.016, m, 6)
	# accoudoirs en boucle, de l'arceau vers l'avant et retour sur l'arceau au ras de l'assise
	for sx in [-1.0, 1.0]:
		var acc: PackedVector3Array = PackedVector3Array([Vector3(sx * xb, -0.62, za), Vector3(sx * xb, -0.66, -0.16)])
		acc.append_array(RemonteeKit.arc(Vector3(sx * xb, -0.80, -0.20), Vector3.UP, Vector3.FORWARD, 0.14, 0.0, PI, 8))
		acc.append(Vector3(sx * xb, -0.96, za - 0.04))
		RemonteeKit.tube(siege, acc, 0.02, m, 8)
	_garde_corps(siege, W, m)


## Garde-corps du siège « 4b » (précisions de l'utilisateur du 22/12/2026 : accroché à l'arrière du siège et articulé
## là ; ouvert, les repose-skis touchent le haut du cadre) : UN corps rigide, cadre en U (barre et deux bras) et deux
## tiges coudées portant les repose-skis en T, qui tourne autour d'un axe bas à l'arrière de l'assise. Géométrie résolue
## dans le plan du profil (repère Siege, y, z ; corps des passagers : tête, épaules, mains, buste, genoux) pour deux
## conditions : baissé, barre 0,23 au-dessus de l'assise devant les genoux et T sous l'avant des chaussures ; relevé
## (rotation GC_RELEVE_4B), T posés sur la barre haute de l'arceau (1,3 cm), barre derrière le haut du dossier. Le
## cadre ne peut pas être « debout dans l'arceau » une fois relevé : avec un axe bas, sa barre passerait dans les têtes
## (rayon 0,75 m autour de l'axe ; tête à 0,72 m). Bras en dedans de l'arceau et des montants arrière.
const GC_AXE_4B: Vector3 = Vector3(0.0, -0.70, 0.10)
const GC_RELEVE_4B: float = 2.164        # 124°
const GC_BARRE_4B: Vector3 = Vector3(0.0, 0.0, -0.75)       # barre ventrale, baissée (repère de l'axe)
const GC_COUDE_4B: Vector3 = Vector3(0.0, -0.50, -1.10)     # coude des tiges
const GC_T_4B: Vector3 = Vector3(0.0, -0.76, -0.71)         # repose-skis en T (sous les skis, comme _garde_corps_bmf)


## Siège 2 places à pinces fixes posé en rénovation sur une ancienne ligne (photo de face d'un reportage, cotes mesurées
## dessus à l'échelle de deux places de 0,55 m : ESTIMÉ) : suspente d'un seul tube au MILIEU du siège, courbée en S sous la
## pince ; petite traverse sombre au bas du S, plaque du numéro dessous ; deux dossiers noirs à trois fentes, deux coussins
## gris foncé à gros bord ; garde-corps d'un seul tube clair aux coins ronds, articulé aux côtés du dossier, qui se couche
## contre la butée noire de la suspente une fois relevé. Pas de repose-pieds.
const X_CINTRE: float = 0.545                                   # demi-largeur (axe du garde-corps)
const GC_AXE_CINTRE: Vector3 = Vector3(0.0, -0.685, 0.20)       # repère Siege
const GC_BARRE_CINTRE: Vector3 = Vector3(0.0, -0.04, -0.655)    # barre baissée, repère de l'axe


func _siege_fixe_2_cintre() -> void:
	var m: String = "galva"
	pivot = Vector3(0.17, 0.02, 0)
	var y_s: float = -_haut_suspente() - 0.12
	var z_d: float = 0.235                         # suspente derrière les dossiers
	# le S : écarté vers l'extérieur sous la pince, ramené au milieu, puis droit jusque sous l'assise
	var gros: PackedVector3Array = PackedVector3Array([pivot, Vector3(0.20, -0.25, 0.02), Vector3(0.30, -0.70, 0.08), Vector3(0.355, -0.98, 0.12),
		Vector3(0.30, -1.20, 0.16), Vector3(0.13, -1.37, 0.20), Vector3(0.02, -1.52, 0.225), Vector3(0.0, -1.75, z_d), Vector3(0.0, y_s - 0.95, z_d)])
	var fins: PackedVector3Array = PackedVector3Array([pivot])
	for i in range(gros.size() - 1):
		for k in range(1, 5 if i in range(1, 7) else 2):
			var n: float = 4.0 if i in range(1, 7) else 1.0
			fins.append(gros[i].cubic_interpolate(gros[i + 1], gros[maxi(i - 1, 0)], gros[mini(i + 2, gros.size() - 1)], k / n))
	RemonteeKit.tube(self, fins, 0.032, m, 12)
	RemonteeKit.barre(self, Vector3(-0.275, -1.43, 0.215), Vector3(0.275, -1.43, 0.215), 0.016, "acier_noir", 8)
	var siege: Node3D = Node3D.new()
	siege.name = "Siege"
	siege.position = Vector3(0.0, y_s, 0)
	add_child(siege)
	# numéro sous la traverse, lisible des deux côtés ; butée du garde-corps
	for dz in [-1.0, 1.0]:
		RemonteeKit.boite_en(siege, Vector3(0.20, 0.075, 0.008), Vector3(-0.03, 0.245, z_d + dz * 0.040), "blanc_plaque")
		_numero(siege, str(numero), Vector3(-0.03, 0.245, z_d + dz * 0.047), PI if dz < 0.0 else 0.0, 64, 0.0013, Color(0.05, 0.05, 0.06), 0.0, "%d")
	RemonteeKit.cylindre(siege, 0.043, 0.043, 0.10, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.02, z_d)), "caoutchouc", 12)
	# châssis : deux longerons en travers, deux bras sous l'assise, flasques des côtés jusqu'à l'axe du garde-corps
	for z in [-0.20, 0.12]:
		RemonteeKit.barre(siege, Vector3(-X_CINTRE, -1.02, z), Vector3(X_CINTRE, -1.02, z), 0.017, m, 8)
	for x in [-0.12, 0.12]:
		RemonteeKit.tube(siege, PackedVector3Array([Vector3(x, -1.04, -0.20), Vector3(x, -1.075, 0.0), Vector3(x * 0.4, -1.06, z_d)]), 0.02, "acier_noir", 6)
	for sx in [-1.0, 1.0]:
		RemonteeKit.tube(siege, PackedVector3Array([Vector3(sx * X_CINTRE, GC_AXE_CINTRE.y + 0.03, GC_AXE_CINTRE.z), Vector3(sx * X_CINTRE, -0.99, 0.14),
			Vector3(sx * X_CINTRE, -1.02, 0.10), Vector3(sx * X_CINTRE, -1.02, -0.20)]), 0.02, m, 8)
	# assises et dossiers, un par place
	for sx in [-1.0, 1.0]:
		var xc: float = sx * 0.262
		var a: MeshInstance3D = RemonteeKit.coussin(siege, Vector3(0.495, 0.07, 0.46), Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(xc, -0.970, -0.07)), "assise_noire", 0.03)
		a.name = "Assise%d" % (0 if sx < 0.0 else 1)
		RemonteeKit.cylindre(siege, 0.045, 0.045, 0.49, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(xc, -0.990, -0.285)), "coque_siege", 12)
		# dossier incliné de 0,10 rad : cadre et lames, trois fentes entre elles
		var td: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(xc, -0.755, 0.185))
		for x in [-0.215, 0.215]:
			RemonteeKit.coussin(siege, Vector3(0.065, 0.30, 0.03), td * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), "assise_noire", 0.008)
		RemonteeKit.coussin(siege, Vector3(0.05, 0.30, 0.03), td, "assise_noire", 0.008)
		for y in [-0.127, -0.045, 0.045, 0.127]:
			RemonteeKit.coussin(siege, Vector3(0.44, 0.052, 0.028), td * Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), "assise_noire", 0.008)
		RemonteeKit.barre(siege, Vector3(sx * 0.03, -0.70, z_d - 0.02), Vector3(sx * X_CINTRE, -0.70, z_d - 0.02), 0.014, m, 6)
	_garde_corps(siege, _largeur_siege(), m)


func _garde_corps_2_cintre(siege: Node3D) -> void:
	_gc.position = GC_AXE_CINTRE
	_gc_releve = PI * 0.5 + 0.03
	var b: Vector3 = GC_BARRE_CINTRE
	var r: float = 0.11
	var pts: PackedVector3Array = PackedVector3Array([Vector3(-X_CINTRE, 0, 0)])
	var u: Vector3 = b.normalized()
	for a in range(0, 7):
		var t: float = PI * 0.5 * a / 6.0
		pts.append(Vector3(-X_CINTRE + r * (1.0 - cos(t)), 0, 0) + u * (b.length() - r + r * sin(t)))
	for a in range(6, -1, -1):
		var t: float = PI * 0.5 * a / 6.0
		pts.append(Vector3(X_CINTRE - r * (1.0 - cos(t)), 0, 0) + u * (b.length() - r + r * sin(t)))
	pts.append(Vector3(X_CINTRE, 0, 0))
	RemonteeKit.tube(_gc, pts, 0.014, "galva", 8)
	for sx in [-1.0, 1.0]:
		RemonteeKit.cylindre(siege, 0.024, 0.024, 0.06, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), GC_AXE_CINTRE + Vector3(sx * X_CINTRE, 0, 0)), "acier_noir", 10)


func _garde_corps_4b(siege: Node3D, W: float, m: String) -> void:
	var axe: Vector3 = GC_AXE_4B
	_gc.position = axe
	_gc_releve = GC_RELEVE_4B
	var xb: float = W * 0.5 + 0.03
	var xe: float = xb - 0.06
	var xi: float = xe - 0.25
	for sx in [-1.0, 1.0]:
		RemonteeKit.cylindre(siege, 0.028, 0.028, xb - xe + 0.06, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), axe + Vector3(sx * (xe + xb) * 0.5, 0, 0)), "acier_noir", 10)
	var b: Vector3 = GC_BARRE_4B
	for sx in [-1.0, 1.0]:
		# bras : de l'axe vers l'avant, angle arrondi vers la barre (U renversé)
		RemonteeKit.tube(_gc, PackedVector3Array([Vector3(sx * xe, 0, 0), Vector3(sx * xe, -0.01, -0.40), Vector3(sx * xe, -0.01, b.z + 0.20),
			Vector3(sx * (xe - 0.06), 0.0, b.z + 0.06), Vector3(sx * (xe - 0.16), 0.0, b.z + 0.005), Vector3(sx * xi, 0.0, b.z)]), 0.022, m, 8)
	RemonteeKit.barre(_gc, Vector3(-xi, b.y, b.z), Vector3(xi, b.y, b.z), 0.024, m, 10)
	var t: Vector3 = GC_T_4B
	var c: Vector3 = GC_COUDE_4B
	var demi_t: float = 0.25
	for cx in [-0.50, 0.50]:
		# tige coudée entre les skis de deux places voisines : de la barre vers l'avant et le bas, puis vers le T
		RemonteeKit.tube(_gc, PackedVector3Array([Vector3(cx, b.y, b.z), Vector3(cx, c.y + 0.10, c.z + 0.06), Vector3(cx, c.y, c.z),
			Vector3(cx, c.y - 0.08, c.z + 0.08), Vector3(cx, t.y, t.z)]), 0.018, m, 6)
		RemonteeKit.barre(_gc, Vector3(cx - demi_t, t.y, t.z), Vector3(cx + demi_t, t.y, t.z), 0.02, "noir_mat", 8)
		RemonteeKit.boite_en(_gc, Vector3(demi_t * 2.0 - 0.04, 0.02, 0.12), Vector3(cx, t.y + 0.02, t.z + 0.01), "caoutchouc")
		for sx in [-1.0, 1.0]:
			RemonteeKit.barre(_gc, Vector3(cx + sx * demi_t, t.y, t.z), Vector3(cx + sx * demi_t, t.y + 0.07, t.z - 0.02), 0.014, "noir_mat", 6)


## Fronton du 8 places : tôle en triangle au-dessus de la poutre, deux grandes
## lumières triangulaires de part et d'autre de l'attache de la suspente.
func _fronton_d8(g: Node3D, xb: float, yb0: float, yb1: float, zb: float, ep: float, m: String) -> void:
	var y_sommet: float = yb1 + 0.20
	var x_pied: float = xb * 0.62
	RemonteeKit.boite_en(g, Vector3(2.0 * xb, 0.05, ep), Vector3(0, yb0 + 0.025, zb), m)
	RemonteeKit.boite_en(g, Vector3(0.44, y_sommet - yb0, ep), Vector3(0, (yb0 + y_sommet) * 0.5, zb), m)
	for sx in [-1.0, 1.0]:
		RemonteeKit.poutre(g, Vector3(sx * x_pied, yb0 + 0.03, zb), Vector3(sx * 0.18, y_sommet - 0.02, zb), 0.07, ep, m, Vector3.BACK)
		RemonteeKit.poutre(g, Vector3(sx * x_pied * 0.60, yb0 + 0.03, zb), Vector3(sx * 0.20, yb0 + 0.09, zb), 0.05, ep, m, Vector3.BACK)
		# bouts de la poutre
		RemonteeKit.boite_en(g, Vector3(0.14, 0.10, ep), Vector3(sx * (xb - 0.07), yb0 + 0.05, zb), m)


## Dossier d'une pièce du 8 places : 7 vraies lumières aux angles abattus.
func _dossier_d8(g: Node3D, W: float, h: float, xf: Transform3D) -> void:
	var d: Node3D = Node3D.new()
	d.name = "Dossier"
	d.transform = xf
	g.add_child(d)
	var mat: String = "assise_bleue"
	var e: float = 0.035
	var n: int = 7
	var pas: float = (W - 0.02) / float(n)
	var lt: float = pas * 0.50                # largeur d'une lumière
	var ht: float = minf(h * 0.32, 0.17)      # hauteur d'une lumière
	var y_t: float = h * 0.08
	var haut: float = h * 0.5 - (y_t + ht * 0.5)
	var bas: float = (y_t - ht * 0.5) + h * 0.5
	RemonteeKit.boite_en(d, Vector3(W - 0.02, haut, e), Vector3(0, h * 0.5 - haut * 0.5, 0), mat)
	RemonteeKit.boite_en(d, Vector3(W - 0.02, bas, e), Vector3(0, -h * 0.5 + bas * 0.5, 0), mat)
	var biais: ArrayMesh = RemonteeKit.maillage_boite(Vector3(0.05, 0.05, e), RemonteeKit.mat(mat))
	for i in range(n + 1):
		var xm: float = -(W - 0.02) * 0.5 + pas * i
		var l: float = pas - lt
		if i == 0 or i == n:
			l *= 0.5
			xm += (l * 0.5) * (1.0 if i == 0 else -1.0)
		RemonteeKit.boite_en(d, Vector3(l, ht, e), Vector3(xm, y_t, 0), mat)
	for i in range(n):
		var xc: float = -(W - 0.02) * 0.5 + pas * (i + 0.5)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var mi: MeshInstance3D = MeshInstance3D.new()
				mi.mesh = biais
				mi.position = Vector3(xc + sx * lt * 0.5, y_t + sy * ht * 0.5, 0)
				mi.rotation.z = PI * 0.25
				d.add_child(mi)


## Ossature des sièges débrayables et fixes récents, d'après les photos des
## lignes du domaine (reportages remontees-mecaniques.net : Palafour
## Doppelmayr, Marais Poma OCR, Laisinant Garaventa SK6, Almes GMM) :
## - poutre de tête en caisson sur toute la largeur, plaque du numéro ;
## - à chaque bout, un cadre latéral en boucle arrondie : il descend
##   derrière le dossier, passe sous l'assise, remonte à l'avant jusqu'à
##   l'accoudoir, qui revient vers l'arrière ;
## - assise rembourrée sur un carénage aluminium à grosse lèvre arrondie
##   (Doppelmayr, Garaventa), dossier en coques individuelles ajourées
##   (Doppelmayr) ou pleines, plus haut sur les sièges fixes ;
## - repose-pieds sur le garde-corps (voir _garde_corps).
func _ossature_moderne(siege: Node3D, W: float, m: String) -> void:
	var c: String = constructeur()
	var fixe: bool = c == "fixe"
	var xb: float = W * 0.5 + 0.03
	# poutre de tête : caisson, plaque du numéro au milieu
	var yh: float = 0.10
	var zh: float = 0.20
	RemonteeKit.coussin(siege, Vector3(2.0 * xb, 0.12, 0.16), Transform3D(Basis.IDENTITY, Vector3(0, yh, zh)), m, 0.03)
	RemonteeKit.boite_en(siege, Vector3(0.16, 0.30, 0.14), Vector3(0.10, yh + 0.18, zh), m)
	RemonteeKit.boite_en(siege, Vector3(0.18, 0.09, 0.01), Vector3(0.0, yh, zh - 0.085), "blanc_plaque")
	_numero(siege, str(numero), Vector3(0.0, yh, zh - 0.092), PI, 52, 0.0016, Color(0.05, 0.05, 0.06), 0.0, "%d")
	_numero(siege, str(numero), Vector3(0.0, yh, zh + 0.092), 0.0, 52, 0.0016, Color(0.05, 0.05, 0.06), 0.0, "%d")
	# cadres latéraux en boucle arrondie
	var r: float = 0.14
	for sx in [-1.0, 1.0]:
		var x: float = sx * xb
		var boucle: PackedVector3Array = PackedVector3Array([Vector3(x, yh, zh)])
		var y_bas: float = -1.07
		var z_ar: float = 0.27
		var z_av: float = -0.36
		var y_acc: float = -0.66
		boucle.append(Vector3(x, -0.25, z_ar))
		for p in RemonteeKit.arc(Vector3(x, y_bas + r, z_ar - r), Vector3.BACK, Vector3.DOWN, r, 0.0, PI * 0.5, 5):
			boucle.append(p)
		for p in RemonteeKit.arc(Vector3(x, y_bas + r, z_av + r), Vector3.DOWN, Vector3.FORWARD, r, 0.0, PI * 0.5, 5):
			boucle.append(p)
		for p in RemonteeKit.arc(Vector3(x, y_acc - r, z_av + r), Vector3.FORWARD, Vector3.UP, r, 0.0, PI * 0.5, 5):
			boucle.append(p)
		boucle.append(Vector3(x, y_acc, 0.10))
		boucle.append(Vector3(x, y_acc + 0.02, z_ar - 0.02))
		RemonteeKit.tube(siege, boucle, 0.032, m, 10)
		RemonteeKit.coussin(siege, Vector3(0.07, 0.045, 0.34), Transform3D(Basis.IDENTITY, Vector3(x - sx * 0.01, y_acc + 0.04, -0.07)), "coque_siege", 0.02)
	# assise : coussins sur un bac, lèvre avant arrondie (carénage alu)
	var assises: Array = _couleurs_assise()
	var t_assise: Basis = Basis(Vector3.RIGHT, 0.08)
	RemonteeKit.coussin(siege, Vector3(W, 0.07, 0.52), Transform3D(t_assise, Vector3(0, -1.04, -0.06)), "alu_pince" if not fixe else m, 0.03)
	if c in ["doppelmayr", "garaventa"]:
		RemonteeKit.cylindre(siege, 0.075, 0.075, W, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, -1.03, -0.33)), "alu_pince", 18)
	var dossier_h: float = 0.42 if famille == "siege_poma_ocr6" else (0.70 if fixe else 0.56)
	var t_dos: Basis = Basis(Vector3.RIGHT, -0.16)
	var y_dos: float = -0.98 + dossier_h * 0.5 + 0.07
	for i in range(places):
		var cx: float = -W * 0.5 + 0.10 + 0.50 * (i + 0.5)
		var mc: String = assises[i % assises.size()]
		var a: MeshInstance3D = RemonteeKit.coussin(siege, Vector3(0.47, 0.08, 0.46),
			Transform3D(t_assise, Vector3(cx, -0.975, -0.08)), mc, 0.035)
		a.name = "Assise%d" % i
		if c == "doppelmayr":
			# coque de dossier individuelle, ajourée (deux jours ovales)
			RemonteeKit.coussin(siege, Vector3(0.46, dossier_h, 0.06), Transform3D(t_dos, Vector3(cx, y_dos, 0.21)), "noir_mat", 0.04)
			RemonteeKit.coussin(siege, Vector3(0.40, dossier_h * 0.55, 0.05), Transform3D(t_dos, Vector3(cx, y_dos - dossier_h * 0.18, 0.18)), mc, 0.03)
			for dz in [-0.11, 0.11]:
				RemonteeKit.cylindre(siege, 0.05, 0.05, 0.065, Transform3D(t_dos * Basis(Vector3.RIGHT, PI * 0.5), Vector3(cx + dz, y_dos + dossier_h * 0.28, 0.215)), "joint", 12)
		else:
			RemonteeKit.coussin(siege, Vector3(0.47, dossier_h, 0.07), Transform3D(t_dos, Vector3(cx, y_dos, 0.20)),
				"cabine_blanche" if fixe else mc, 0.03)
	# attaches du dossier sous la poutre de tête
	for sx2 in [-1.0, 1.0]:
		RemonteeKit.barre(siege, Vector3(sx2 * W * 0.25, yh, zh), Vector3(sx2 * W * 0.25, y_dos + dossier_h * 0.5, 0.26), 0.022, m, 8)


func _couleurs_assise() -> Array:
	match famille:
		"siege_poma_ocr6":
			return ["assise_bleue", "assise_noire"]
		"siege_garaventa_sk6":
			return ["assise_bleue"]
		"siege_bartholet_6":
			return ["assise_noire"]
		"siege_doppelmayr_e98_8":
			return ["assise_bleue"]
		"siege_doppelmayr_e98_6":
			return ["assise_noire", "assise_bleue"]
		"siege_fixe_4", "siege_fixe_3", "siege_fixe_2":
			return ["assise_bleue"]          # dossiers blancs (Almes)
		_:
			return ["assise_noire"]


## Garde-corps : pivote autour d'un axe transversal au-dessus de l'arceau ;
## relevé il passe au-dessus des têtes, baissé il tombe devant le ventre
## avec ses repose-pieds (et les tenons de sécurité des Poma OCR).
func _garde_corps(siege: Node3D, W: float, m: String) -> void:
	_gc = Node3D.new()
	_gc.name = "GardeCorps"
	_gc.position = Vector3(0, 0.10, 0.20)          # axe sur l'arceau
	siege.add_child(_gc)
	# géométrie dessinée en position BAISSÉE (repère du pivot) : bras vers
	# l'avant et le bas, barre ventrale devant le ventre, repose-pieds sous
	# les chaussures ; relevé = rotation de 2,4 rad autour de l'axe
	var ventre: Vector3 = Vector3(0, -0.73, -0.75)
	var pied: Vector3 = Vector3(0, -1.50, -0.62)
	var xe: float = W * 0.5 - 0.06
	if modele_siege == "siege_fixe_4b":
		_garde_corps_4b(siege, W, m)
		return
	if modele_siege == "siege_fixe_2_cintre":
		_garde_corps_2_cintre(siege)
		return
	if famille.begins_with("siege"):
		_garde_corps_bmf(siege, W, m, xe)
		return
	for sx in [-1.0, 1.0]:
		RemonteeKit.tube(_gc, PackedVector3Array([Vector3(sx * xe, 0, 0), Vector3(sx * xe, -0.20, -0.42),
			Vector3(sx * xe, ventre.y, ventre.z)]), 0.022, m, 8)
	RemonteeKit.barre(_gc, Vector3(-xe, ventre.y, ventre.z), Vector3(xe, ventre.y, ventre.z), 0.025, m, 8)
	for sx in [-1.0, 1.0]:
		var x: float = sx * W * 0.22
		RemonteeKit.barre(_gc, Vector3(x, ventre.y, ventre.z), Vector3(x, pied.y, pied.z), 0.02, m, 6)
	RemonteeKit.barre(_gc, Vector3(-W * 0.5 + 0.15, pied.y, pied.z), Vector3(W * 0.5 - 0.15, pied.y, pied.z), 0.022, m, 8)
	RemonteeKit.boite_en(_gc, Vector3(W - 0.4, 0.02, 0.16), Vector3(0, pied.y - 0.01, pied.z + 0.04), "caoutchouc")
	# tenons de sécurité (un par place, devant chaque assise)
	if famille in ["siege_poma_ocr6", "siege_bartholet_6", "siege_doppelmayr_e98_6", "siege_doppelmayr_e98_8"]:
		for i in range(places):
			var cx: float = -W * 0.5 + 0.10 + 0.50 * (i + 0.5)
			RemonteeKit.barre(_gc, Vector3(cx, ventre.y, ventre.z), Vector3(cx, ventre.y - 0.30, ventre.z + 0.05), 0.016, m, 6)


## Garde-corps BMF : son axe est juste au-dessus du dossier, en arrière, et
## il bascule vers le haut (retour d'utilisateur, 23/10/2026). Compact : bras
## courts au-dessus des accoudoirs, barre ventrale près du ventre ; trois
## repose-pieds (un pour deux places), chacun tenu par UNE seule tige
## (gros plans de la ligne) et terminé par un patin en T.
func _garde_corps_bmf(siege: Node3D, W: float, m: String, xe: float) -> void:
	# garde-corps du modèle 3D du siège s'il est là (pièce séparée, axe réel) ; sinon le dessin ci-dessous
	# axe : au ras du haut du dossier (siège : y −0,43), derrière lui
	var axe: Vector3 = Vector3(0, -0.40, 0.31)
	_gc.position = axe
	_gc_releve = 1.40
	# levier de commande sur la suspente (rampe de gare, CommandesGare) ; pinces fixes : à la main
	if constructeur() != "fixe":
		# (au milieu de la suspente s'il y en a un : retour d'utilisateur du 17/12/2026)
		if _mi_suspente.is_finite():
			commande.merge(CommandesGare.levier_gc(self, self, siege.position.y, _commandes, _pivot_levier_mi(), _mi_suspente))
		else:
			commande.merge(CommandesGare.levier_gc(self, get_node("Pince"), siege.position.y, _commandes))
	var gcm: String = _gc_modele()
	if not gcm.is_empty():
		_garde_corps_glb(siege, gcm, xe)
		return
	for sx in [-1.0, 1.0]:
		# chape de l'axe sur la coque du dossier
		RemonteeKit.boite_en(siege, Vector3(0.06, 0.10, 0.09), axe + Vector3(sx * (xe + 0.02), -0.02, -0.02), m)
		RemonteeKit.cylindre(siege, 0.03, 0.03, 0.08, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), axe + Vector3(sx * (xe + 0.02), 0, 0)), "acier_noir", 10)
	# repère de l'axe : barre ventrale 0,34 m au-dessus de l'assise, 0,32 m
	# devant son milieu ; patins 0,17 m sous l'assise, juste devant son nez
	var ventre: Vector3 = Vector3(0, -0.24, -0.71)
	# repose-skis au niveau des pieds du passager assis (0,45 m sous
	# l'assise) : les skis reposent dessus au lieu de pendre dessous
	# (sous l'avant des chaussures, -0,98 et non -0,80 : relevé, le patin ne touche plus les semelles)
	var pied: Vector3 = Vector3(0, -1.06, -0.98)
	for sx in [-1.0, 1.0]:
		RemonteeKit.tube(_gc, PackedVector3Array([Vector3(sx * xe, 0, 0), Vector3(sx * xe, 0.02, -0.28),
			Vector3(sx * xe, -0.10, -0.56), Vector3(sx * xe, ventre.y, ventre.z)]), 0.022, m, 8)
	RemonteeKit.barre(_gc, Vector3(-xe, ventre.y, ventre.z), Vector3(xe, ventre.y, ventre.z), 0.026, m, 10)
	# 3 places (photos des lignes) : deux T séparés, symétriques, aux limites entre places, traverse noire de
	# 0,45 m (avec un repose-pieds pour deux places, le seul T tombait à 0,25 m de l'axe et la 3e place n'avait rien)
	var trois: bool = places == 3
	var demi_t: float = 0.225 if trois else 0.40
	var m_t: String = "noir_mat" if trois else m
	var centres: Array = [-W / 6.0, W / 6.0] if trois else []
	if not trois:
		for k in range(places / 2):
			centres.append(-W * 0.5 + 0.10 + 1.0 * (k + 0.5))
	for cx in centres:
		# une seule tige, légèrement coudée, de la barre au repose-pieds
		RemonteeKit.tube(_gc, PackedVector3Array([Vector3(cx, ventre.y, ventre.z), Vector3(cx, (ventre.y + pied.y) * 0.5, ventre.z - 0.10),
			Vector3(cx, pied.y, pied.z)]), 0.017, m, 6)
		# patin en T : traverse et semelle caoutchouc, pour deux paires de skis
		RemonteeKit.poutre(_gc, Vector3(cx - demi_t, pied.y, pied.z), Vector3(cx + demi_t, pied.y, pied.z), 0.05, 0.025, m_t)
		RemonteeKit.boite_en(_gc, Vector3(demi_t * 2.0 - 0.02, 0.02, 0.13), Vector3(cx, pied.y + 0.02, pied.z + 0.01), "caoutchouc")


## Garde-corps d'après le modèle du siège (pièce séparée « garde_corps », baissée, origine à son axe : Cimes-modeles,
## m13_garde_corps.py), s'il est là ; "" : le dessin.
func _gc_modele() -> String:
	var nom: String = ""
	if est_goutte():
		nom = "garde_corps_" + modele_siege.trim_prefix("siege_")
	elif (famille == "siege_leitner_4" or modele_siege == "siege_4" or famille.begins_with("siege_doppelmayr_e98")
			or famille == "siege_bartholet_6") and Modeles3D.existe("siege_4"):
		nom = "garde_corps_siege_4"          # (débrayables : à l'échelle de la banquette, _garde_corps_glb)
	return nom if not nom.is_empty() and Modeles3D.existe(nom) else ""


## Goutte : cadre de tube FERMÉ, aux coins ronds, articulé aux deux coins hauts du dossier (retour d'essai du 30/12/2026 :
## « le garde-corps n'est pas accroché si haut, corrige sa forme et son point d'accroche » ; photos de reportages : gros
## plan de l'axe, sièges vides de face, de côté et de dessous). Il passe entre les deux montants. Baissé : la barre devant
## le ventre, l'autre bout du cadre derrière les dos. Relevé : la barre au-dessus du siège, l'autre bout derrière et sous
## l'assise. Du milieu de la barre part UNE tige à embase, terminée par une traverse gainée de noir (repose-pieds), et un
## embout noir de l'autre côté. Baissés : cotes du modèle acheté, barre 5 cm plus en avant pour passer devant les casques (0,18 m au-dessus de
## l'assise, 0,42 m dessous), les corps assis sont calés dessus. Rayon des tubes, 3 places : ESTIMÉ.
const GC_AXE_GOUTTE: Vector3 = Vector3(0.0, -0.64, 0.30)                  # repère Siege, assise à y −0,935
const GC_BARRE_GOUTTE: Vector3 = Vector3(0.0, -0.111, -0.700)             # barre baissée, repère de l'axe
const GC_PIED_GOUTTE: Vector3 = Vector3(0.0, -0.713, -0.880)              # traverse du repose-pieds, repère de l'axe
const GC_ARRIERE_GOUTTE: float = 0.50                                     # de l'axe au bout arrière du cadre
const GC_COIN_GOUTTE: float = 0.08                                        # rayon des coins
const GC_RELEVE_GOUTTE: float = 1.92                                      # 110° : cadre relevé penché de 10° en arrière
## 4 places : le modèle n'a ni bras ni axe (barre et repose-pieds seuls, posés au ras de l'assise dans l'original,
## à travers les cuisses). Axe du dessin (tube du cadre en C, 0,54 m au-dessus de l'assise), barre 0,30 m au-dessus
## de l'assise et 0,50 m devant le bassin (repose-pieds 0,12 m sous l'assise, 0,72 m devant : devant les tibias, les
## montants passent devant les genoux) ; bras dessinés hors du cadre (à 0,10 m de lui, sinon ils le traversaient
## entre 70° et 95° de relevage), coudés vers les bouts de la barre.
const GC4_BARRE: Vector3 = Vector3(0.0, -0.24, -0.81)          # milieu de la barre, repère de l'axe
const GC4_BARRE_MODELE: Vector3 = Vector3(0.0, -0.025, -0.665) # le même dans le repère du modèle
const GC4_DEMI_BARRE: float = 0.82


func _garde_corps_goutte(siege: Node3D) -> void:
	const M: String = "peinture_gris"
	_gc.position = GC_AXE_GOUTTE
	_gc_releve = GC_RELEVE_GOUTTE
	var xb: float = 0.67 if places >= 3 else 0.44             # (entre les montants : faces à 0,48 et 0,71)
	var av: Vector3 = GC_BARRE_GOUTTE
	var u: Vector3 = av.normalized()
	var ar: Vector3 = -u * GC_ARRIERE_GOUTTE
	var pts: PackedVector3Array = PackedVector3Array()
	# coins, dans l'ordre : [bout, côté, sens le long du cadre] ; le tour part et finit au milieu de la barre
	pts.append(av)
	for e in [[av, 1.0, 1.0], [ar, 1.0, -1.0], [ar, -1.0, -1.0], [av, -1.0, 1.0]]:
		var c: Vector3 = (e[0] as Vector3) - u * GC_COIN_GOUTTE * float(e[2]) + Vector3(float(e[1]) * (xb - GC_COIN_GOUTTE), 0, 0)
		for k in range(5):
			# (de la barre vers le bras aux coins d'indice pair, du bras vers la barre aux autres)
			var t: float = PI * 0.5 * k / 4.0
			if float(e[1]) * float(e[2]) < 0.0:
				t = PI * 0.5 - t
			pts.append(c + u * GC_COIN_GOUTTE * float(e[2]) * cos(t) + Vector3(float(e[1]) * GC_COIN_GOUTTE * sin(t), 0, 0))
	pts.append(av)
	RemonteeKit.tube(_gc, pts, 0.015, M, 8)
	# repose-pieds : embase en patte d'oie sous la barre, tige, traverse gainée ; embout de l'autre côté de la barre
	# (3 places : deux tiges entre les places — ESTIMÉ — ; une seule au milieu passait dans le casque de la place centrale)
	var v: Vector3 = (GC_PIED_GOUTTE - av).normalized()
	for x in ([-0.21, 0.21] if places >= 3 else [0.0]):
		var dx: Vector3 = Vector3(float(x), 0, 0)
		for sx in [-1.0, 1.0]:
			RemonteeKit.barre(_gc, av + dx + Vector3(sx * 0.05, 0, 0), av + dx + v * 0.07, 0.009, M, 6)
		RemonteeKit.barre(_gc, av + dx, GC_PIED_GOUTTE + dx, 0.013, M, 8)
		RemonteeKit.barre(_gc, av + dx - v * 0.012, av + dx - v * 0.055, 0.017, "caoutchouc", 8)
	var demi: float = 0.50 if places >= 3 else 0.28
	RemonteeKit.barre(_gc, GC_PIED_GOUTTE - Vector3(demi, 0, 0), GC_PIED_GOUTTE + Vector3(demi, 0, 0), 0.018, "caoutchouc", 8)
	# axes : du coin haut du dossier au cadre
	for sx in [-1.0, 1.0]:
		var xd: float = xb - 0.055
		RemonteeKit.barre(siege, Vector3(sx * xd, -0.66, 0.235), Vector3(sx * xd, GC_AXE_GOUTTE.y, GC_AXE_GOUTTE.z), 0.014, M, 8)
		RemonteeKit.cylindre(siege, 0.021, 0.021, 0.075, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), GC_AXE_GOUTTE + Vector3(sx * (xb - 0.02), 0, 0)), M, 10)


func _garde_corps_glb(siege: Node3D, nom: String, xe: float) -> void:
	if est_goutte():
		_garde_corps_goutte(siege)
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "GardeCorpsModele"
	mi.mesh = _maillages_glb(nom, famille, teinte).get("garde_corps")
	_gc.add_child(mi)
	# pièce à l'échelle de la banquette (retour d'essai 0.2.20 : barre de 1,64 m sur toutes les banquettes) : siège du
	# modèle, bras hors du cadre en C (xe + 0,10) et barre jusqu'à 0,14 m du bord ; siège dessiné (6 et 8 places, bulle),
	# bras dans le plan du garde-corps dessiné (xe, en dedans des cadres latéraux) et barre jusqu'à eux
	var sur_modele: bool = siege.get_node_or_null("Ossature") != null
	var xb: float = xe + 0.10 if sur_modele else xe
	var demi: float = xe - 0.08 if sur_modele else xe
	mi.scale = Vector3(demi / GC4_DEMI_BARRE, 1.0, 1.0)
	if famille.ends_with("_bulle"):
		# (tiges droites et 8 cm plus longues, patins sous le bandeau comme sur la photo : penchées vers l'avant, elles
		# perçaient le bandeau de la bulle ; cotes ESTIMÉES)
		mi.scale.y = 1.2
		mi.scale.z = 0.2
	mi.position = GC4_BARRE - GC4_BARRE_MODELE * mi.scale
	for sx in [-1.0, 1.0]:
		# axe : broche du tube du cadre au bras
		RemonteeKit.cylindre(siege, 0.03, 0.03, 0.14, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), _gc.position + Vector3(sx * (xe + 0.05), 0, 0)), "acier_noir", 10)
		RemonteeKit.tube(_gc, PackedVector3Array([Vector3(sx * xb, 0, 0), Vector3(sx * xb, GC4_BARRE.y, GC4_BARRE.z + 0.11),
			Vector3(sx * demi, GC4_BARRE.y, GC4_BARRE.z)]), 0.022, "acier_noir", 8)


## 0 : relevé (au-dessus des têtes) ; 1 : baissé.
func garde_corps(t: float) -> void:
	# (cache comparé à l'angle réel : un siège copié d'un modèle pouvait garder un cache « relevé » avec la pièce
	# baissée, et ne plus jamais la relever — sièges vides garde-corps relevé, 24/11/2026)
	var a: float = lerpf(_gc_releve, 0.0, clampf(t, 0.0, 1.0))
	if t == _etat_anim[1] and (_gc == null or absf(_gc.rotation.x - a) < 1e-4):
		return
	_etat_anim[1] = t
	if _gc != null:
		_gc.rotation.x = a
	# levier de commande sur la suspente et sa tige (CommandesGare)
	for c in _commandes:
		var n: Node3D = c
		match String(n.get_meta("cmd", "")):
			"gc_rz":
				n.rotation.z = CommandesGare.angle_gc(t)


## Bulle des Lanches (sièges Études de Transports, pinces ET-106), refaite
## entièrement d'après les vidéos et les photos de la ligne (retours
## d'utilisateur, 28/10/2026 : « ton design de bulle c'est à refaire depuis
## 0 ») : 2,50 m de large ; de profil une coque en « D » ; de face un rectangle aux coins arrondis, extrémités en calottes
## bombées, face avant verticale et toit presque plat ; fermée,
## sommet à 1,15 m au-dessus de l'assise et bord ~0,12 m
## dessous ; moyeu de chaque côté à ~0,25 m au-dessus de l'assise, à
## l'aplomb du dossier ; elle bascule de 90° vers l'ARRIÈRE et se loge
## au-dessus et derrière le dossier. Bandeau bas sombre de 0,35 m portant
## une plaque blanche « TIGNES » (rouge) au milieu et un carré blanc au
## logo bleu à chaque bout, deux sangles noires de préhension ;
## polycarbonate fumé gris.
var _bulle_l: float = 2.50           # largeur hors tout (2,50 m mesurés ; selon le siège)
const BULLE_AVANT: float = 0.85      # moyeu → face avant, à plat (retour d'utilisateur, 02/11/2026 : « va moins loin devant »)
const BULLE_HAUT: float = 0.90       # moyeu → toit : assise + 1,15 m (le casque est à assise + 0,94 ; il dépassait du toit à + 0,90)
const BULLE_BAS: float = 0.37        # moyeu → bord du bandeau, en dessous (bord ~0,12 m sous l'assise)
const BULLE_S_FACE: float = 0.80     # abscisse s où commence la face avant droite
const BULLE_BANDEAU: float = 0.35


## Point de la coque (repère de la bulle : moyeu à l'origine, bulle fermée) ;
## s : de 0 (moyeu) à 1 (bord du bandeau) ; t : de -1 à 1 sur la largeur.
## Fermée, de profil : une arche du moyeu au haut de la face avant, puis une
## face avant VERTICALE, qui ne déverse pas (retour d'utilisateur, 02/11/2026).
func _bulle_point(s: float, t: float) -> Vector3:
	var p: Vector2                                                     # (z, y)
	if s < BULLE_S_FACE:
		# demi-superellipse : flancs raides, toit presque plat
		var th: float = PI * s / BULLE_S_FACE
		var cs: float = cos(th)
		var u: float = signf(cs) * pow(absf(cs), 2.0 / 3.5)
		p = Vector2(-BULLE_AVANT * 0.5 * (1.0 - u), BULLE_HAUT * pow(sin(th), 2.0 / 3.5))
	else:
		p = Vector2(-BULLE_AVANT, -BULLE_BAS * (s - BULLE_S_FACE) / (1.0 - BULLE_S_FACE))
	# calottes : le bombé tombe à zéro aux extrémités, sur la droite moyeu → bord
	var k: float = pow(maxf(0.0, 1.0 - pow(absf(t), 4.0)), 0.25)
	var corde: Vector2 = Vector2(-BULLE_AVANT, -BULLE_BAS) * s
	p = corde.lerp(p, k)
	return Vector3(t * _bulle_l * 0.5, p.y, p.x)


func _bulle_siege(siege: Node3D, W: float) -> void:
	_bulle = Node3D.new()
	_bulle.name = "Bulle"
	_bulle_l = W + 0.22
	# moyeu : ~0,25 m au-dessus de l'assise (-0,93), sur le coude du cadre
	# latéral, à l'aplomb du dossier
	_bulle.position = Vector3(0, -0.68, 0.27)
	siege.add_child(_bulle)
	var ns: int = 28
	var nt: int = 24
	# abscisse s du haut du bandeau (0,35 m de coque mesurés depuis le bord)
	var s_b: float = 1.0
	var l_: float = 0.0
	for i in range(200, 0, -1):
		var a: Vector3 = _bulle_point(float(i) / 200.0, 0.0)
		var b: Vector3 = _bulle_point(float(i - 1) / 200.0, 0.0)
		l_ += a.distance_to(b)
		if l_ >= BULLE_BANDEAU:
			s_b = float(i - 1) / 200.0
			break
	# coque (polycarbonate) et bandeau (blanc), même nappe
	for part in [[0.0, s_b, "bulle"], [s_b, 1.0, "acier_noir"]]:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_: int = ns if part[2] == "bulle" else 6
		for i in range(n_):
			var s0: float = lerpf(part[0], part[1], float(i) / n_)
			var s1: float = lerpf(part[0], part[1], float(i + 1) / n_)
			for j in range(nt):
				var t0: float = lerpf(-1.0, 1.0, float(j) / nt)
				var t1: float = lerpf(-1.0, 1.0, float(j + 1) / nt)
				var q: Array = [_bulle_point(s0, t0), _bulle_point(s0, t1), _bulle_point(s1, t1), _bulle_point(s1, t0)]
				for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
					st.add_vertex(v)
		st.generate_normals()
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = MeshMerge.valider(st)
		var m_: StandardMaterial3D = RemonteeKit.mat(part[2])
		if part[2] != "bulle":
			m_ = FilPrincipal.copie(m_, {"cull_mode": BaseMaterial3D.CULL_DISABLED})      # (nappe vue des deux côtés)
		mi.mesh.surface_set_material(0, m_)
		mi.name = "Coque" if part[2] == "bulle" else "Bandeau"
		_bulle.add_child(mi)
	# joncs : noir sur le haut du bandeau et le long du bord, alu sur les côtés
	var haut_b: PackedVector3Array = PackedVector3Array()
	var bord: PackedVector3Array = PackedVector3Array()
	for j in range(nt + 1):
		var t: float = lerpf(-1.0, 1.0, float(j) / nt)
		haut_b.append(_bulle_point(s_b, t))
		bord.append(_bulle_point(1.0, t))
	RemonteeKit.tube(_bulle, haut_b, 0.015, "alu_pince", 6)
	RemonteeKit.tube(_bulle, bord, 0.035, "noir_mat", 6)
	for sx in [-1.0, 1.0]:
		RemonteeKit.tube(_bulle, PackedVector3Array([_bulle_point(0.0, sx), _bulle_point(1.0, sx)]), 0.018, "alu_pince", 6)
		# moyeu (disque ~12 cm) sur le coude de la suspente
		RemonteeKit.cylindre(_bulle, 0.06, 0.06, 0.05, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * (W * 0.5 + 0.06), 0, 0)), "acier_noir", 12)
		# sangle noire de préhension, du polycarbonate vers le bandeau
		var sangle: PackedVector3Array = PackedVector3Array()
		for k in range(6):
			var pt: Vector3 = _bulle_point(lerpf(s_b - 0.30, s_b, float(k) / 5.0), sx * 0.42)
			sangle.append(pt + (pt - _bulle_point(s_b * 0.5, sx * 0.42)).normalized() * 0.012)
		RemonteeKit.tube(_bulle, sangle, 0.03, "noir_mat", 5)
	# (Tignes – Val d'Isère seulement : cette plaque se voyait sur les bulles de toutes les stations, 30/12/2026)
	if DonneesStation.id_station != "" and DonneesStation.id_station != "tignes-val-disere":
		return
	# décor du bandeau (photo de la ligne) : trois plaques blanches séparées par les sangles, « TIGNES » rouge au milieu,
	# vignette STGM à chaque bout
	for e in [["tignes", -0.38, 0.38, 0.62, 0.46], ["stgm", -0.90, -0.46, 0.96, 0.24], ["stgm", 0.46, 0.90, 0.96, 0.24]]:
		var bas: float = lerpf(s_b, 1.0, e[3])
		_plaque_bulle(e[1], e[2], lerpf(s_b, 1.0, 0.08), bas)
		var sm: float = lerpf(lerpf(s_b, 1.0, 0.08), bas, 0.5)
		var t: float = clampf((float(e[1]) + float(e[2])) * 0.5, -0.65, 0.65)
		var nrm: Vector3 = _normale_bulle(sm, t)
		Logos.poser(_bulle, e[0], _bulle_point(sm, t) + nrm * 0.016, nrm, float(e[4]), nrm.cross(Vector3.UP.cross(nrm)).normalized())


## Normale de la bulle, vers l'extérieur.
func _normale_bulle(s: float, t: float) -> Vector3:
	var n: Vector3 = (_bulle_point(s, t + 0.02) - _bulle_point(s, t - 0.02)).cross(_bulle_point(s + 0.02, t) - _bulle_point(s - 0.02, t)).normalized()
	return -n if n.dot(_bulle_point(s, t) - _bulle_point(0.4, 0.0) * 0.5) < 0.0 else n


## Plaque blanche collée au bandeau de la bulle, qui en suit la courbe.
func _plaque_bulle(t0: float, t1: float, s0: float, s1: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(6):
		var a: float = lerpf(t0, t1, j / 6.0)
		var b: float = lerpf(t0, t1, (j + 1) / 6.0)
		var q: Array = [[s0, a], [s0, b], [s1, b], [s0, a], [s1, b], [s1, a]]
		for c in q:
			var n: Vector3 = _normale_bulle(c[0], c[1])
			st.set_normal(n)
			st.add_vertex(_bulle_point(c[0], c[1]) + n * 0.008)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshMerge.valider(st)
	mi.mesh.surface_set_material(0, FilPrincipal.copie(RemonteeKit.mat("blanc_plaque"), {"cull_mode": BaseMaterial3D.CULL_DISABLED}))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Plaque"
	_bulle.add_child(mi)


## 0 : ouverte (relevée sur le dossier) ; 1 : fermée devant les passagers.
func bulle(t: float) -> void:
	if t == _etat_anim[2]:
		return
	_etat_anim[2] = t
	if _bulle != null:
		_bulle.rotation.x = lerpf(PI * 0.5, 0.0, clampf(t, 0.0, 1.0))   # bascule de 90° vers l'arrière


# --- cabines -------------------------------------------------------------------------

func _cabine() -> void:
	pivot = _attache_debrayable() if not sans_tige or Cabine1974.est(_glb_caisse()) else A108_PIVOT
	if not sans_tige:
		_tige_guidage()
		_oeil_bras()
	var sus_m: String = "acier_noir" if famille != "cabine_omega4" else "galva"
	var hs: float = h_susp_cabine
	# suspente (plans CWA de l'Omega V, Wikimedia Commons) : de la pince elle
	# descend à l'extérieur, se cintre vers l'intérieur et finit en poutre
	# horizontale posée sur le toit par deux pieds
	if sans_tige and (Cabine1974.est(_glb_caisse()) or modele_cabine == EVO6):
		pivot = Vector3(Cabine1974.X_TUBE, 0.0, 0)
		Cabine1974.suspente(self, hs)
	elif sans_tige:
		# pince fixe du pulsé (Panoramic) : bras en C, tube gris clair cintré — il part du côté de la pince, s'écarte du
		# câble en arc de cercle et revient au milieu du toit (vidéos de la ligne, 11/12/2026 : le C laisse passer le
		# sabot du pylône suspendu entre la cabine et le câble ; ESTIMÉ : rayon, section)
		var arc_c: PackedVector3Array = PackedVector3Array()
		var c0: Vector3 = Vector3(0.10, -0.08, 0)
		var c1: Vector3 = Vector3(0.62, -0.10, 0)
		var c2: Vector3 = Vector3(0.66, -hs + 0.05, 0)
		var c3: Vector3 = Vector3(0.10, -hs + 0.10, 0)
		for k in range(17):
			var t: float = float(k) / 16.0
			var w: float = 1.0 - t
			arc_c.append(c0 * w * w * w + c1 * 3.0 * w * w * t + c2 * 3.0 * w * t * t + c3 * t * t * t)
		RemonteeKit.tube(self, arc_c, 0.06, "peinture_gris", 12)
	elif _suspente_modele(hs):
		pass
	else:
		var arc: PackedVector3Array = PackedVector3Array()
		# (de l'attache du modèle du vendeur s'il est là : PinceCable.attache_suspente ; sinon de A108_PIVOT)
		var p0: Vector3 = pivot
		var p1: Vector3 = Vector3(0.66, -0.10, 0)
		var p2: Vector3 = Vector3(0.70, -hs + 0.05, 0)
		var p3: Vector3 = Vector3(0.22, -hs + 0.10, 0)
		for k in range(17):
			var t: float = float(k) / 16.0
			var u: float = 1.0 - t
			arc.append(p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t)
		RemonteeKit.tube(self, arc, 0.058, sus_m, 12)
		# levier de commande des portes (galet sur la came de gare) et boîtier du toit (CommandesGare)
		# (œuf du modèle 3D : seulement si ses demi-coques sont des pièces séparées, Cimes-modeles m23_porte_oeuf.py)
		var oeuf: bool = _glb_caisse().is_empty() and not modele_cabine.is_empty() and Modeles3D.existe(modele_cabine)
		if constructeur() != "fixe" and not oeuf_complet() and (not oeuf or Modeles3D.maillages(modele_cabine).has("coque_av")):
			# (au milieu de la suspente : retour d'utilisateur du 17/12/2026)
			_mi_suspente = arc[8]
			# (œuf : boîtier du toit sur les goupilles des charnières, fixe ; les coques tournent dessous)
			commande.merge(CommandesGare.levier_portes(self, self, _pivot_levier_mi(), -OEUF_HX if oeuf else 0.70, -hs - 0.10,
				_commandes, _mi_suspente))
	if sans_tige:
		sus_m = "peinture_gris"
	if not has_node("SuspenteModele"):
		RemonteeKit.poutre(self, Vector3(0.26, -hs + 0.10, 0), Vector3(-0.42, -hs + 0.12, 0), 0.12, 0.07, sus_m)
		for xp in [-0.30, 0.14]:
			RemonteeKit.boite_en(self, Vector3(0.07, 0.20, 0.10), Vector3(xp, -hs + 0.0, 0), sus_m)
	if not _glb_caisse().is_empty():
		_caisse_glb(_glb_caisse(), hs)
		return
	if not modele_cabine.is_empty() and Modeles3D.existe(modele_cabine):
		_caisse_oeuf(hs)
		return
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.10, 0)
	# (Omega III de 4 places du pulsé, photos ; caisse à la taille des places de la fiche : plancher et quai inchangés,
	# la hauteur ne change pas)
	cab.scale = echelle_caisse()
	add_child(cab)
	var H: float = _CAB_H
	var mailles: Dictionary = _maillage_cabine(famille, teinte)
	for cle in ["coque", "vitres"]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = cle.capitalize()
		mi.mesh = mailles[cle]
		cab.add_child(mi)
	_logo_station(cab, 1.0)
	# portes : deux vantaux découpés dans la face en œuf, qui coulissent
	# vers l'extérieur par-dessus les panneaux fixes
	for sz in [-1.0, 1.0]:
		var v: Node3D = Node3D.new()
		v.name = "Vantail%s" % ("Avant" if sz < 0 else "Arriere")
		cab.add_child(v)
		for cle in ["porte_coque", "porte_vitre"]:
			var mi2: MeshInstance3D = MeshInstance3D.new()
			mi2.mesh = mailles[cle + ("_p" if sz > 0 else "_m")]
			v.add_child(mi2)
		# poignée verticale près de la jonction des vantaux
		RemonteeKit.barre(v, Vector3(1.28, -H + 0.95, sz * 0.07), Vector3(1.28, -H + 1.45, sz * 0.07), 0.016, "acier", 8)
		for yp0 in [-H + 1.0, -H + 1.40]:
			var xp0: float = _face_vantail(famille, -yp0)
			RemonteeKit.boite_en(v, Vector3(1.29 - xp0, 0.02, 0.02), Vector3((1.27 + xp0) * 0.5, yp0, sz * 0.07), "acier")
		# porte-skis sur le vantail, à l'extérieur : deux berceaux en U et
		# la paire de skis du passager quand il l'y a rangée
		var zr: float = sz * 0.28
		if sans_porte_skis:
			# (barres de garde noires devant la vitre du vantail, quatre par vantail, photos)
			for yg in [-0.42, -0.72, -1.02, -1.50]:
				var fg: Vector3 = _forme_vantail(-yg, famille)
				RemonteeKit.boite_en(v, Vector3(0.05, 0.022, fg.y - 0.03), Vector3(_face_vantail(famille, -yg) + 0.018, yg, sz * fg.y * 0.5), "acier_noir")
			_portes.append([v, Vector3.ZERO, Vector3(0.06, 0, sz * PORTE_DEMI)])
			continue
		if famille == "cabine_ancienne" or modele_cabine == EVO6:
			# (photos de Super-Morzine, 15/12/2026 : panier de tôle à trois alvéoles au bas du vantail, ESTIMÉ 0,30 × 0,45 m)
			for xk in [1.31, 1.47]:
				RemonteeKit.boite_en(v, Vector3(0.02, 0.45, 0.32), Vector3(xk, -H + 0.32, zr), "acier")
			for k in range(4):
				RemonteeKit.boite_en(v, Vector3(0.18, 0.45, 0.015), Vector3(1.39, -H + 0.32, zr - 0.16 + k * 0.107), "acier")
			RemonteeKit.boite_en(v, Vector3(0.18, 0.02, 0.32), Vector3(1.39, -H + 0.10, zr), "acier")
			for yb in [-H + 0.18, -H + 0.48]:
				var xb: float = _face_vantail(famille, -yb)
				RemonteeKit.boite_en(v, Vector3(1.33 - xb, 0.03, 0.24), Vector3((1.31 + xb) * 0.5, yb, zr), "acier")
		else:
			for yk in [-H + 0.55, -H + 1.45]:
				# (du vantail, à sa face à cette hauteur, au bout du berceau : la caisse est bombée)
				var xv: float = _face_vantail(famille, -yk) - 0.02
				RemonteeKit.boite_en(v, Vector3(1.41 - xv, 0.04, 0.22), Vector3((1.41 + xv) * 0.5, yk, zr), "acier_noir")
				for dz in [-0.10, 0.10]:
					RemonteeKit.boite_en(v, Vector3(0.02, 0.10, 0.02), Vector3(1.40, yk + 0.05, zr + dz), "acier_noir")
		var sk: Node3D = Node3D.new()
		sk.name = "SkisRanges"
		sk.visible = false
		v.add_child(sk)
		for dz2 in [-0.04, 0.04]:
			RemonteeKit.boite_en(sk, Vector3(0.03, 1.55, 0.075), Vector3(1.38, -H + 1.0, zr + dz2), "assise_bleue")
		_skis_ranges.append(sk)
		_portes.append([v, Vector3.ZERO, Vector3(0.06, 0, sz * PORTE_DEMI)])
	CommandesGare.glissieres(cab, _portes.map(func(e: Array) -> Node3D: return e[0]), PORTE_DEMI, _forme_vantail.bind(famille))
	# tampons de caoutchouc aux quatre angles, à hauteur du bas des vitres
	# (formes propres des stations de la porte : posés sur la coque à cette hauteur)
	var ab_t: Vector2 = Vector2(1.18, 0.66) if not forme_propre(famille) else _demi_coque(famille, 1.12) + Vector2(0.03, -0.20)
	for sx in ([-1.0, 1.0] if modele_cabine != EVO6 else []):     # (EVO6 : aucun, photos)
		for sz2 in [-1.0, 1.0]:
			var tp: Vector3 = Vector3(sx * ab_t.x, -1.12, sz2 * ab_t.y)
			if famille == "cabine_ancienne":
				# (petites cabines Poma des années 1980, photos de Super-Morzine, 15/12/2026 : gros butoirs noirs en demi-boule
				# aux quatre coins ; ESTIMÉ : Ø 0,36 m)
				RemonteeKit.coussin(cab, Vector3(0.20, 0.36, 0.36), Transform3D(Basis.IDENTITY, tp + Vector3(sx * 0.04, 0, 0)), "noir_mat", 0.10)
			else:
				RemonteeKit.coussin(cab, Vector3(0.10, 0.42, 0.16), Transform3D(Basis.IDENTITY, tp), "noir_mat", 0.045)
	# intérieur : plancher, deux banquettes de 5 places (46 cm) face à face,
	# dossiers contre les faces longues, plafonnier
	var yp: float = -H + 0.15
	# (le fond se resserre : plancher et pieds de banquettes restent dans la coque)
	RemonteeKit.boite_en(cab, Vector3(2.00, 0.03, 0.95), Vector3(0, yp + 0.005, 0), "noir_mat")
	for k in range(-3, 4):
		RemonteeKit.boite_en(cab, Vector3(1.90, 0.012, 0.02), Vector3(0, yp + 0.025, k * 0.14), "acier")
	var sieges: String = "assise_grise" if not est_diamond(famille) else "assise_noire"
	if modele_cabine == EVO6:
		sieges = "assise_bleue"
	# (petite cabine du pulsé : 2 places par banquette, aux abscisses des occupants — place_assise —, coussins de
	# 0,44 m réels malgré la caisse réduite ; sinon 5 places de 46 cm)
	var ech: Vector3 = echelle_caisse()
	var nb: int = places_banquette()
	for sz in [-1.0, 1.0]:
		var zb: float = sz * BANC_Z
		RemonteeKit.boite_en(cab, Vector3(2.00, 0.34, 0.20), Vector3(0, yp + 0.18, sz * 0.40), "noir_mat")
		for i in range(nb):
			var xi: float = (i - (nb - 1) * 0.5) * PAS_PLACE_CABINE / ech.x
			var lc: float = 0.44 / ech.x
			# (profondeur réelle des coussins dans une caisse élargie : 15 places)
			var pz: float = 1.0 if ech.z <= 1.0 else ech.z
			RemonteeKit.coussin(cab, Vector3(lc, 0.09, 0.42 / pz), Transform3D(Basis(Vector3.RIGHT, -sz * 0.06), Vector3(xi, yp + 0.41, zb)), sieges, 0.035)
			RemonteeKit.coussin(cab, Vector3(lc, 0.50, 0.07 / pz), Transform3D(Basis(Vector3.RIGHT, sz * 0.12),
				Vector3(xi, yp + 0.76, sz * (BANC_Z + 0.22 / pz))), sieges, 0.03)
			# (équerre de l'assise au dossier : il ne tenait à rien)
			RemonteeKit.boite_en(cab, Vector3(lc * 0.6, 0.18, 0.03 / pz), Vector3(xi, yp + 0.47, sz * (BANC_Z + 0.20 / pz)), "noir_mat")
	RemonteeKit.boite_en(cab, Vector3(1.20, 0.02, 0.50), Vector3(0, -0.22, 0), "blanc_plaque")
	for sx in [-0.45, 0.45]:                 # (pattes du plafonnier au toit)
		RemonteeKit.boite_en(cab, Vector3(0.05, 0.27, 0.05), Vector3(sx, -0.085, 0), "acier_noir")
	if forme_propre(famille):
		# (longeron du plancher, d'une paroi à l'autre)
		RemonteeKit.boite_en(cab, Vector3(2.0 * _demi_coque(famille, -yp).x - 0.02, 0.05, 0.10), Vector3(0, yp - 0.02, 0), "noir_mat")
	# numéro de la cabine (le même que sur la pince), en blanc dans le cadre
	# noir sous le toit, sur les quatre faces (retour d'utilisateur, 23/10/2026 :
	# « pas de numéro sur les cabines »)
	var no: String = "%02d" % numero
	# (cadre noir entre le toit et le haut des vitres, au-dessus des portes)
	var ab_n: Vector2 = Vector2(1.005, 0.515) if not forme_propre(famille) else _demi_coque(famille, 0.16) + Vector2(0.02, 0.02)
	for f in [[Vector3(0, -0.16, ab_n.y), 0.0], [Vector3(0, -0.16, -ab_n.y), PI], [Vector3(ab_n.x, -0.16, 0.0), PI * 0.5],
			[Vector3(-ab_n.x, -0.16, 0.0), -PI * 0.5]]:
		_numero(cab, no, f[0], f[1], 56, 0.0018, Color(1, 1, 1), 0.0, "%02d")
	if est_diamond(famille):
		# porte-skis extérieurs sur la face opposée aux portes : deux paniers
		for sz in [-1.0, 1.0]:
			var zp: float = sz * 0.45
			for yk in [-H + 0.62, -H + 1.62]:
				RemonteeKit.boite_en(cab, Vector3(0.20, 0.06, 0.30), Vector3(-1.36, yk, zp), "acier_noir")
			for dz in [-0.12, 0.12]:
				RemonteeKit.barre(cab, Vector3(-1.45, -H + 0.62, zp + dz), Vector3(-1.45, -H + 1.62, zp + dz), 0.015, "acier_noir", 6)


## Caisse d'après un modèle 3D acheté, s'il est là (Modeles3D, res://modeles_prives/ : « telecabine_8 », « telecabine_10 » — cabine à facettes vitrée tout autour,
## 8 ou 10 places, modèle acheté, logo retiré ; 8 places : une place de moins par banquette, caisse raccourcie d'autant)
## pour les Sigma Diamond de 8 et 10 places ; "" sinon (caisse dessinée). Pince et suspente restent celles du moteur ;
## plancher au niveau de celui de la caisse dessinée (quais inchangés).
func _glb_caisse() -> String:
	var nom: String = ""
	if (CabineModerne.est(modele_cabine) or Cabine1974.est(modele_cabine)) and not petite_cabine():
		return modele_cabine
	if modele_cabine.begins_with("telecabine_omega") and not petite_cabine():
		nom = modele_cabine                     # (Omega V : choisie par la ligne, constructeur et année)
	elif famille == "cabine_sigma_diamond" and not petite_cabine() and places_cabine in [8, 10]:
		nom = "telecabine_%d" % places_cabine
	elif famille == "cabine_diamond" and not petite_cabine() and places_cabine in [0, 10]:
		nom = "telecabine_10"                   # (Diamond EVO de 10 places : Vallon de l'Iseran)
	# (modèle acheté, hors dépôt : absent, la caisse dessinée)
	return nom if not nom.is_empty() and Modeles3D.existe(nom) else ""


## Banquettes de la caisse du modèle : milieu des assises (de part et d'autre), assise 7 cm plus haute que la dessinée.
const BANC_Z_GLB: float = 0.59
const DY_ASSISE_GLB: float = 0.07
## Hauteur des inscriptions de la station sur la caisse du modèle (bandeau plein du bas, où le modèle portait le logo retiré ; repère de la caisse).
const Y_INSCRIPTION_GLB: float = -2.13


## Cotes de la caisse du modèle (repère de la caisse) : milieu des banquettes, surélévation de l'assise, échelle des
## formes de collision dessinées, demi-largeurs des faces (numéros, inscriptions), hauteurs du numéro et des
## inscriptions ; pas des places et milieu des banquettes en travers (pas, x0). Omega V : modèle à UNE échelle, 0,89
## (porte de 0,90 m de la brochure CWA ; caisse 2,40 × 1,70 × 2,27 m, plans CWA 2,46 × 1,68 × 2,25) : intérieur de
## 2,04 m en travers (paroi du fond à −1,12, vantaux à +0,92), banquettes de 1,90 m (x de −1,00 à +0,90), cinq places
## de 0,38 m, assise à 0,42 m du plancher, banquettes à ±0,49 m.
func _cotes_glb() -> Dictionary:
	if CabineModerne.est(_glb_caisse()):
		return CabineModerne.cotes(_glb_caisse())
	if Cabine1974.est(_glb_caisse()):
		return Cabine1974.cotes()
	match _glb_caisse():
		"telecabine_omega5":
			# (dz_place : dossier à 0,20-0,29 m derrière le bassin, dos à 14 cm — banc_posture du 22/12/2026)
			return {"banc_z": 0.49, "dy": -0.03, "ech": Vector3(0.957, 1.0, 0.978), "ax": 1.20, "az": 0.856, "y_no": -0.20,
				"y_ins": -1.98, "pas": 0.38, "x0": -0.05, "dz_place": 0.005,
				"dy_place": 0.006}
		"telecabine_8":
			return {"banc_z": BANC_Z_GLB, "dy": DY_ASSISE_GLB, "ech": Vector3(0.97, 1.0, 1.25), "ax": 1.16, "az": 1.045,
				"y_no": -0.04, "y_ins": Y_INSCRIPTION_GLB, "dy_place": DY_PLACE_DIAMOND, "dz_place": DZ_PLACE_DIAMOND}
	return {"banc_z": BANC_Z_GLB, "dy": DY_ASSISE_GLB, "ech": Vector3(1.16, 1.0, 1.25), "ax": 1.375, "az": 1.045,
		"y_no": -0.04, "y_ins": Y_INSCRIPTION_GLB, "dy_place": DY_PLACE_DIAMOND, "dz_place": DZ_PLACE_DIAMOND}


## Diamond du modèle : assise à 0,43 m (0,45 dessinée), plancher 7 cm sous les pieds (banc_posture du 22/12/2026).
const DY_PLACE_DIAMOND: float = -0.036
## (reculé de 2 cm : le dessous des cuisses entrait de 2 cm dans le bord avant de l'assise ; dos à 0,5 cm du dossier)
const DZ_PLACE_DIAMOND: float = 0.02


## Vantail du modèle du côté `sz` du câble (z de son milieu) : chaque vantail coulisse vers l'extérieur, sur la face
## de son côté. (Avant le 17/12/2026, « porte_m » / « porte_p » pris dans l'ordre : sur l'Omega V, dont le vantail
## « porte_m » est côté +z, les deux vantaux se croisaient au milieu de la baie et traversaient la caisse.)
## Jour entre le bord intérieur d'un vantail du modèle (côté `sz`) et le milieu de la baie (z = 0), 0 s'ils se croisent.
## Cabine 3S : 0,215 m (vantaux du modèle entrouverts) ; Diamond, Omega V : 0 à 2 mm près.
static func _jour_vantail(m: Mesh, sz: float) -> float:
	if m == null:
		return 0.0
	var bb: AABB = m.get_aabb()
	return maxf(bb.position.z if sz > 0.0 else -bb.end.z, 0.0)


static func _vantail_glb(mm: Dictionary, sz: float) -> Mesh:
	# (le plus du côté sz : avec une boîte englobante centrée — pièces rapportées qui gardaient tous les sommets de la
	# caisse —, le repli par le nom donnait le vantail d'en face : les deux vantaux se CROISAIENT à l'ouverture et la
	# porte paraissait fermée en gare ; retour d'utilisateur du 23/12/2026)
	var a: Mesh = mm.get("porte_m")
	var b: Mesh = mm.get("porte_p")
	if a == null or b == null:
		return a if a != null else b
	return a if (a.get_aabb().get_center().z - b.get_aabb().get_center().z) * sz > 0.0 else b


## Tableaux d'une surface réduits aux sommets des triangles `idx` (boîte englobante juste, rien d'inutile en mémoire).
static func _tableaux_reduits(a: Array, idx: PackedInt32Array) -> Array:
	var nouveau: Dictionary = {}
	var ordre: PackedInt32Array = PackedInt32Array()
	var j2: PackedInt32Array = PackedInt32Array()
	for i in idx:
		if not nouveau.has(i):
			nouveau[i] = ordre.size()
			ordre.append(i)
		j2.append(nouveau[i])
	var n0: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var b: Array = []
	b.resize(Mesh.ARRAY_MAX)
	for k in range(Mesh.ARRAY_MAX):
		var t: Variant = a[k]
		if t == null or k == Mesh.ARRAY_INDEX:
			continue
		var pas: int = int(t.size() / n0)          # (tangentes : 4 flottants par sommet)
		var r: Variant = t.duplicate()
		r.resize(ordre.size() * pas)
		for q in range(ordre.size()):
			for c in range(pas):
				r[q * pas + c] = t[ordre[q] * pas + c]
		b[k] = r
	b[Mesh.ARRAY_INDEX] = j2
	return b


## Omega V (modèle) : le bas du vantail court dans le rail du seuil (lèvre extérieure à 2,5 cm du vantail fermé) ;
## déboîté de 6,4 cm, il passe entre la lèvre et la caisse ; ouvert de 0,42 m (baie de 0,90 m : 3 cm de vantail
## restent dans la baie de chaque côté) : au-delà, le coin bas du vantail atteint le bas de caisse évasé.
## Depuis le 23/12/2026 (photo d'utilisateur d'une cabine de cette génération, portes ouvertes en gare) : les vantaux
## s'écartent nettement de la caisse (bras pivotants en haut et en bas) et dégagent toute la baie — 14 cm, 0,46 m.
const PORTE_OMEGA_DEBOITE: float = 0.14
const PORTE_OMEGA_COURSE: float = 0.46


func _caisse_glb(nom: String, hs: float) -> void:
	if CabineModerne.est(nom):
		CabineModerne.poser(self, nom, hs)
		return
	if Cabine1974.est(nom):
		Cabine1974.poser(self, hs)
		return
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.10, 0)
	add_child(cab)
	var mm: Dictionary = _maillages_glb(nom, famille, teinte)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Coque"
	mi.mesh = mm.get("caisse")
	cab.add_child(mi)
	# portes : deux vantaux qui coulissent vers l'extérieur, le long des faces (comme la caisse dessinée)
	for sz in [-1.0, 1.0]:
		var v: Node3D = Node3D.new()
		v.name = "Vantail%s" % ("Avant" if sz < 0 else "Arriere")
		cab.add_child(v)
		var mp: MeshInstance3D = MeshInstance3D.new()
		mp.mesh = _vantail_glb(mm, sz)
		v.add_child(mp)
		var omega: bool = nom.begins_with("telecabine_omega")
		if not mm.has("skis"):
			var sk: Node3D = Node3D.new()
			sk.name = "SkisRanges"
			sk.visible = false
			v.add_child(sk)
			for dz2 in [-0.04, 0.04]:
				RemonteeKit.boite_en(sk, Vector3(0.03, 1.55, 0.075), Vector3(1.24, -1.10, sz * 0.25 + dz2), "assise_bleue")
			_skis_ranges.append(sk)
		_portes.append([v, Vector3.ZERO, Vector3(PORTE_OMEGA_DEBOITE if omega else 0.06, 0,
			sz * (PORTE_OMEGA_COURSE if omega else PORTE_DEMI))])
	if mm.has("skis"):
		# (Omega V : fentes au milieu du plancher, talons dans le bas de caisse, 10 cm sous le plancher ; ESTIMÉ)
		_piece_mi(cab, "Fentes", mm["fentes"])
		CabineModerne.poser_skis(self, cab, 1.0, CabineModerne.Y_PL - 0.10, mm["skis"])
	# numéro sur le bandeau du haut, aux quatre faces
	var no: String = "%02d" % numero
	var cg: Dictionary = _cotes_glb()
	var ax: float = cg.ax
	var az: float = cg.az
	var yn: float = cg.y_no
	for f in [[Vector3(0, yn, az), 0.0], [Vector3(0, yn, -az), PI], [Vector3(ax, yn, 0.0), PI * 0.5],
			[Vector3(-ax, yn, 0.0), -PI * 0.5]]:
		_numero(cab, no, f[0], f[1], 56, 0.0018, Color(1, 1, 1), 0.0, "%02d")
	# nom de la station (livrée, lieu) : placé pour la caisse dessinée, reporté sur les faces droites du modèle
	var lg: Node3D = Node3D.new()
	lg.name = "Inscriptions"
	cab.add_child(lg)
	_logo_station(lg, 1.0)
	for c in lg.get_children():
		if c is Node3D:
			var n3: Node3D = c
			var p3: Vector3 = n3.position
			# (réduites à la hauteur du bandeau, 0,2 m)
			if absf(p3.x) > absf(p3.z):
				p3 = Vector3(signf(p3.x) * (ax + 0.012), float(cg.y_ins), p3.z * 0.55)
			else:
				p3 = Vector3(p3.x * 0.55, float(cg.y_ins), signf(p3.z) * (az - 0.005))
			n3.position = p3
			n3.rotation.x = 0.0
			n3.scale *= 0.55


## Télécabine « œuf » 4 places (Poma, années 1960-1970) d'après un modèle 3D (kit fourni, remis à l'échelle réelle :
## 2,2 m de haut, 1,65 m en travers, 2,0 m dans le sens du câble) : coque en deux demi-coques, vitrage, pare-chocs en
## anneau ; à l'intérieur, plancher et banquettes du moteur (places, passagers et collisions de la petite cabine).
## Pas de porte : ce sont les deux demi-coques entières qui s'ouvrent (articulation du kit : charnière verticale au
## bord du joint, côté x− opposé au quai, goupille qui dépasse du toit). Chacune pivote autour de son axe vertical
## (x = -OEUF_HX, z = ±OEUF_HZ, pièces « coque_av », « coque_ar » avec leur moitié de vitrage et leur branche du
## pare-chocs en U : Cimes-modeles, m23_porte_oeuf.py) de OEUF_OUVERTURE, de part et d'autre : la face du quai s'ouvre
## en grand, on entre, les coques se referment. Même minuterie que les vantaux (VehiculeRemontee.portes). Une coque
## convexe qui tourne autour d'un point de son bord ne balaie pas son intérieur : plancher, banquettes et passagers ne
## sont jamais traversés. Modèle sans ces pièces : coque immobile.
const OEUF_HX: float = 34.79 * 0.0225          # trou de goupille du kit (y -34,79 ; z 1,60 mm ; 1 mm = 22,5 mm)
const OEUF_HZ: float = 2.60 * 0.0225          # paumelles du gousset (±2,6 mm : 1 mm de jeu de chaque côté du joint)
const OEUF_OUVERTURE: float = deg_to_rad(30.0)
## Kit complet (Cimes-modeles, m39_oeuf_complet.py ; pièce « structure » du modèle) : montant côté charnière, gousset,
## paumelles, chape du toit, plancher, banquettes à dossier et leurs pieds, fixes ; sur chaque coque : joints, vitrage,
## branche du pare-chocs et porte-skis. (Maquette : pare-chocs et porte-skis tiennent au plancher et ne s'ouvrent pas ;
## à 30° les coques les traverseraient : ils suivent leur coque.) Levier vertical du toit : la came de gare pousse sa tête
## vers le dehors, deux biellettes ouvrent les coques. ESTIMÉ : course du levier. Assise 0,11 m plus haut que la banquette
## dessinée (cote du kit).
const OEUF_LEVIER: Vector3 = Vector3(-0.7268, -0.3218, 0.0)      # axe du levier (repère de la caisse)
const OEUF_LEVIER_L: float = 0.578                               # de l'axe à la gorge de la tête
const OEUF_LEVIER_A: float = 0.30
const OEUF_BIELLE_L: float = 0.315                               # trou oblong des biellettes, depuis l'axe
const OEUF_TROU: Vector3 = Vector3(0.02, 0.035, 0.115)           # attache sur la coque arrière (z miroir à l'avant)
const OEUF_DY_BANC: float = 0.11
## Œuf : banquette profonde (0,40 m d'assise plate), dossier à 0,33 m derrière le bassin — le corps assis au bord, le dos
## à 22 cm du dossier (banc_posture du 22/12/2026) : reculé de 0,18 m.
const OEUF_DZ_PLACE: float = 0.18
## Numéro : [point de la coque, normale], côté quai (coque arrière) et côté charnière (coque avant), sur le bandeau
## peint entre les baies et la ceinture (relevé sur la surface du modèle, m39).
const OEUF_NUMERO: Dictionary = {1.0: [Vector3(0.780, -1.143, 0.315), Vector3(0.969, -0.049, 0.241)],
	-1.0: [Vector3(-0.749, -1.142, -0.316), Vector3(-0.969, -0.048, -0.243)]}


## Télécabine « œuf » avec toutes les pièces du kit.
func oeuf_complet() -> bool:
	return modele_cabine == "telecabine_oeuf" and _glb_caisse().is_empty() and Modeles3D.existe(modele_cabine) \
		and Modeles3D.maillages(modele_cabine).has("structure")


static func _piece_mi(parent: Node3D, nom: String, m: Mesh, pos: Vector3 = Vector3.ZERO) -> void:
	if m == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom
	mi.mesh = m
	mi.position = pos
	parent.add_child(mi)


## Structure fixe, levier du toit et ses biellettes ; consigne de la came (CommandesGare, angle de repos : debout).
func _oeuf_structure(cab: Node3D, mm: Dictionary) -> void:
	_piece_mi(cab, "Structure", mm.get("structure"))
	var lev: Node3D = Node3D.new()
	lev.name = "LevierToit"
	lev.position = OEUF_LEVIER
	lev.rotation.z = PI * 0.5
	lev.set_meta("cmd", "oeuf_levier")
	_piece_mi(lev, "Levier", mm.get("levier"))
	cab.add_child(lev)
	_commandes.append(lev)
	for sz in [-1.0, 1.0]:
		var b: Node3D = Node3D.new()
		b.name = "Biellette"
		b.set_meta("cmd", "oeuf_bielle")
		b.set_meta("sz", sz)
		RemonteeKit.cylindre(b, 0.009, 0.009, 1.0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.5, 0, 0)), "acier", 6)
		cab.add_child(b)
		_poser_bielle(b, 0.0)
		_commandes.append(b)
	if constructeur() != "fixe":
		commande.merge({"portes": [cab.position + OEUF_LEVIER, OEUF_LEVIER_L, OEUF_LEVIER_A, PI * 0.5]})


static func _angle_coque(t: float) -> float:
	return OEUF_OUVERTURE * smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))


## Biellette tendue du trou oblong du levier à l'attache de sa coque.
func _poser_bielle(b: Node3D, t: float) -> void:
	var sz: float = float(b.get_meta("sz"))
	var a: float = PI * 0.5 + OEUF_LEVIER_A * clampf(t, 0.0, 1.0)
	var p: Vector3 = OEUF_LEVIER + Vector3(cos(a), sin(a), 0.0) * OEUF_BIELLE_L + Vector3(0, 0, sz * 0.035)
	var h: Vector3 = Vector3(-OEUF_HX, 0, sz * OEUF_HZ)
	var q: Vector3 = h + Basis(Vector3.UP, -sz * _angle_coque(t)) * (OEUF_TROU * Vector3(1, 1, sz) - h)
	var d: Vector3 = q - p
	var x: Vector3 = d.normalized()
	var z: Vector3 = x.cross(Vector3.UP).normalized()
	b.transform = Transform3D(Basis(d, z.cross(x), z), p)


func _caisse_oeuf(hs: float) -> void:
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.10, 0)
	add_child(cab)
	var mm: Dictionary = _maillages_glb(modele_cabine, famille, teinte)
	if mm.has("caisse"):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Coque"
		mi.mesh = mm.get("caisse")
		cab.add_child(mi)
	var complet: bool = oeuf_complet()
	for sz in [-1.0, 1.0]:
		var v: Node3D = Node3D.new()
		v.name = "Coque%s" % ("Avant" if sz < 0 else "Arriere")
		var mp: Mesh = mm.get("coque_av" if sz < 0 else "coque_ar")
		if mp != null:
			# (nœud sur la charnière, la coque dans le repère de la caisse)
			v.position = Vector3(-OEUF_HX, 0, sz * OEUF_HZ)
			v.set_meta("oeuf_sz", sz)
			var mv: MeshInstance3D = MeshInstance3D.new()
			mv.name = "Coque"
			mv.mesh = mp
			mv.position = -v.position
			v.add_child(mv)
			var nu: Array = OEUF_NUMERO[sz]
			var no: Vector3 = nu[1]
			_numero(v, "%02d" % numero, (nu[0] as Vector3) + no * 0.006 - v.position, atan2(no.x, no.z), 56, 0.0024,
				Color(0.95, 0.95, 0.95), asin(-no.y), "%02d")
			if complet:
				# attache de la biellette, sur le toit de la coque
				RemonteeKit.cylindre(v, 0.012, 0.012, 0.09, Transform3D(Basis.IDENTITY,
					OEUF_TROU * Vector3(1, 1, sz) - Vector3(0, 0.035, 0) - v.position), "acier", 6)
		cab.add_child(v)
		var sk: Node3D = Node3D.new()
		sk.name = "SkisRanges"
		sk.visible = false
		if complet:
			# deux paires debout dans le porte-skis de la coque
			_piece_mi(sk, "Skis", mm.get("skis_av" if sz < 0 else "skis_ar"), -v.position)
		v.add_child(sk)
		_skis_ranges.append(sk)
		_portes.append([v, v.position, Vector3.ZERO])
	if complet:
		_oeuf_structure(cab, mm)
		return
	var ech: Vector3 = echelle_caisse()
	var yp: float = -_CAB_H + 0.15
	# plancher remonté dans le fond arrondi de la coque (0,76 × 0,86 m à 0,26 m du bas) ; plancher et assises tiennent
	# dans la coque, ouverte ou fermée (avant les coques pivotantes, leurs coins la perçaient de 1 à 4 cm : mesuré sur
	# les sommets du modèle, coques tournées de 0 à 80°)
	var y_pl: float = -1.95
	RemonteeKit.boite_en(cab, Vector3(0.76, 0.03, 0.86), Vector3(0, y_pl, 0), "noir_mat")
	var nb: int = mini(places_banquette(), 2)
	for sz2 in [-1.0, 1.0]:
		for i in range(nb):
			var xi: float = (i - (nb - 1) * 0.5) * PAS_PLACE_CABINE
			RemonteeKit.coussin(cab, Vector3(0.40, 0.09, 0.32), Transform3D(Basis(Vector3.RIGHT, -sz2 * 0.06),
				Vector3(xi, yp + 0.41, sz2 * minf(BANC_Z * ech.z, 0.46))), "assise_grise", 0.035)
		var h_b: float = yp + 0.36 - y_pl
		# (pied de banquette en retrait : le fond de la coque se resserre)
		RemonteeKit.boite_en(cab, Vector3(0.70, h_b, 0.18), Vector3(0, y_pl + h_b * 0.5, sz2 * BANC_Z * ech.z * 0.80), "noir_mat")


## Suspente d'après le modèle acheté, s'il est là (Modeles3D, hors dépôt ; Cimes-modeles m26_suspente_diamond.py,
## m27_suspente_omega.py) : palonnier du toit tel quel (repère de la caisse) et bras du modèle (cintre, commande des
## portes) ramené du toit (y0) à l'attache de pince_c (pivot) : hauteur mise à l'échelle, haut décalé en x par un
## cisaillement nul au toit (le bras des modèles pend de 2,2 m (Diamond) ou 1,4 m (Omega) ; la caisse du moteur, 1,5 m
## sous le câble, H_SUSP_CABINE). Cotes (repère de la caisse) : [modèle, y0 bas du bras, y1 haut du bras, x du haut] ;
## (y1, x) = milieu de la face du bout du bras, posé sur l'attache (Diamond : bout biseauté de (0,216 ; 2,684) à
## (0,318 ; 2,77), lu dans le .glb ; avant, x d'un coin et y de l'autre laissaient un jour sous la pince).
## false : suspente dessinée.
const SUSP_MODELES: Dictionary = {
	"telecabine_10": ["suspente_diamond", 0.55, 2.727, 0.267],
	"telecabine_omega5": ["suspente_omega", 0.22, 1.63, 0.555],
}


func _suspente_modele(hs: float) -> bool:
	if CabineModerne.est(_glb_caisse()):
		CabineModerne.suspente(self, hs)
		return true
	if Cabine1974.est(_glb_caisse()):
		Cabine1974.suspente(self, hs)
		return true
	if oeuf_complet() and Modeles3D.existe("suspente_oeuf"):
		var mo: Mesh = _maillages_glb("suspente_oeuf", famille, teinte).get("bras")
		if mo == null:
			return false
		# (bras redessiné dans le repère du véhicule : douille boulonnée sur la poutre de pince_d, œil dans la chape du
		# toit, OEUF_HS sous le câble ; hauteur mise à l'échelle au-dessous de l'attache pour une autre suspente)
		var bk: MeshInstance3D = MeshInstance3D.new()
		bk.name = "SuspenteModele"
		bk.mesh = mo
		var ky: float = (hs + pivot.y) / (H_SUSP_CABINE + pivot.y)
		bk.transform = Transform3D(Basis.from_scale(Vector3(1, ky, 1)), Vector3(0, pivot.y * (1.0 - ky), 0))
		add_child(bk)
		PinceCable.habiller_suspente_oeuf(self, bk)      # (tube galvanisé, tête carrée, étriers, catadioptre)
		return true
	var c: Array = SUSP_MODELES.get(_glb_caisse(), [])
	if c.is_empty() or not Modeles3D.existe(c[0]):
		return false
	var mm: Dictionary = _maillages_glb(c[0], famille, teinte)
	if mm.get("palonnier") == null or mm.get("bras") == null:
		return false
	var y0: float = c[1]
	var n: Node3D = Node3D.new()
	n.name = "SuspenteModele"
	n.position = Vector3(0, -hs - 0.10, 0)
	add_child(n)
	var pal: MeshInstance3D = MeshInstance3D.new()
	pal.mesh = mm.get("palonnier")
	n.add_child(pal)
	var y_att: float = pivot.y + hs + 0.10                        # attache de la pince, repère de la caisse
	var k: float = (y_att - y0) / (float(c[2]) - y0)
	var sh: float = (pivot.x - float(c[3])) / (float(c[2]) - y0)   # décalage du haut, nul au toit
	var br: MeshInstance3D = MeshInstance3D.new()
	br.mesh = mm.get("bras")
	br.transform = Transform3D(Basis(Vector3.RIGHT, Vector3(sh, k, 0.0), Vector3.BACK), Vector3(-sh * y0, y0 * (1.0 - k), 0))
	n.add_child(br)
	# levier de commande des portes : sur le cintre du bras
	_mi_suspente = Vector3(0.70, -hs - 0.10 + y0 + (y_att - y0) * 0.38, 0)
	if constructeur() != "fixe":
		commande.merge(CommandesGare.levier_portes(self, self, _pivot_levier_mi(), 0.70, -hs - 0.10, _commandes, _mi_suspente))
	return true


## Maillages habillés du modèle (matières du moteur, livrée de la ligne), partagés par modèle, famille et teinte.
static func _maillages_glb(nom: String, fam: String, teinte_: String) -> Dictionary:
	if CabineModerne.est(nom):
		return CabineModerne.maillages(nom, fam, teinte_)
	if Cabine1974.est(nom):
		return Cabine1974.maillages(fam, teinte_, nom)
	var cle: String = "glb|" + nom + "|" + fam + "|" + teinte_
	_caches_verrou.lock()
	var deja: Dictionary = _cache_cabines.get(cle, {})
	_caches_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var src: Dictionary = Modeles3D.maillages(nom)
	var habit: Callable = func(k: String) -> Material:
		if k in ["caisse", "vitre", "toit", "cadre", "liseré"]:
			return _mat_cabine(k, fam, teinte_)
		return FilPrincipal.copie(RemonteeKit.mat(k if not k.is_empty() else "noir_mat"), {"cull_mode": BaseMaterial3D.CULL_DISABLED})
	for k in src:
		res[k] = Modeles3D.habiller(src[k], habit)
	if nom == "telecabine_omega5" and res.has("caisse"):
		_omega5_sans_porte_skis(res, src)
		_omega5_interieur(res)
	if nom == MODELE_CABINE_3S and res.has("caisse"):
		res["caisse"] = _fond_3s(res["caisse"], src["caisse"])
	_caches_verrou.lock()
	if not _cache_cabines.has(cle):
		_cache_cabines[cle] = res
	res = _cache_cabines[cle]
	_caches_verrou.unlock()
	return res


## 3S : la tôle blanche du dessous de la caisse n'était qu'à 7 mm du plancher sombre, et la bande sombre du pourtour à
## 1,5 cm de la tôle blanche : elles se disputaient l'affichage à quai (banc_sols_gares, 28/12/2026). La tôle descend
## de 5 cm, la bande de 3 cm (les tampons, plus bas, ne bougent pas) ; de même le plafond, à 2,5 cm du toit blanc.
static func _fond_3s(m: ArrayMesh, src: Mesh) -> ArrayMesh:
	var neuve: ArrayMesh = ArrayMesh.new()
	for si in range(m.get_surface_count()):
		var a: Array = m.surface_get_arrays(si)
		var m0: Material = src.surface_get_material(si)
		var nom_m: String = m0.resource_name if m0 != null else ""
		if nom_m == "caisse" or nom_m == "gris_noir":
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in range(V.size()):
				if nom_m == "caisse" and V[i].y < Y_FOND_3S:
					V[i].y -= 0.05
				elif nom_m == "gris_noir" and ((V[i].y < Y_BANDE_3S and V[i].y > Y_FOND_3S) or (V[i].y < -0.07 and V[i].y > -0.095)):
					V[i].y -= 0.03
			a[Mesh.ARRAY_VERTEX] = V
		neuve.add_surface_from_arrays(m.surface_get_primitive_type(si), a)
		neuve.surface_set_material(si, m.surface_get_material(si))
	return neuve


## Omega V du modèle acheté : sans porte-skis extérieurs, skis dans des fentes du plancher (retour d'utilisateur du
## 22/12/2026, Lognan, portes ouvertes en gare : « deux pièces en lévitation en haut devant l'ouverture, les porte-skis
## dans le passage » ; ses photos du jour d'une télécabine de 10 places de cette génération : aucun porte-skis dehors,
## skis debout dans une rangée de fentes au milieu du plancher). Retirés de la caisse : la surface « acier » (paniers du
## bas des vantaux, Ski_rack du modèle) et les deux crochets hauts des porte-skis (pièces de 50 triangles devant les
## vantaux, x 1,00 à 1,18, y −0,90 à −0,28) ; les deux barres du haut des vantaux (x 0,97 à 1,01, y ≈ −0,28), restées
## dans la caisse, passent sur leur vantail. Fentes et paires de skis : celles de CabineModerne.
static func _omega5_sans_porte_skis(res: Dictionary, src: Dictionary) -> void:
	var ca: ArrayMesh = res["caisse"]
	var sc: Mesh = src["caisse"]
	var neuve: ArrayMesh = ArrayMesh.new()
	var vers_porte: Dictionary = {-1.0: [], 1.0: []}          # signe de z → [[arrays, matière]…]
	for si in range(ca.get_surface_count()):
		var m0: Material = sc.surface_get_material(si)
		var nom_m: String = m0.resource_name if m0 != null else ""
		if nom_m == "acier":
			continue
		var a: Array = ca.surface_get_arrays(si)
		# (cadres, joints et liserés des VANTAUX : pièces entières du côté des portes, d'un seul côté du joint central et
		# dans la largeur d'un vantail — elles restaient sur la caisse, seules les vitres coulissaient et la porte
		# paraissait fermée en gare ; retour d'utilisateur du 23/12/2026, « les portes des cabines rondes restent fermées »)
		if nom_m in ["caisse", "cadre", "liseré", "noir_mat"]:
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
			var J: PackedInt32Array = PackedInt32Array()
			var j_m: PackedInt32Array = PackedInt32Array()
			var j_p: PackedInt32Array = PackedInt32Array()
			# (par pièce entière : boîte de chaque pièce connexe dans la boîte des crochets ou des barres)
			var comp: PackedInt32Array = PyloneRemontee.composantes(V, I)
			var boites: Dictionary = {}
			for t in range(0, I.size() - 2, 3):
				for j in range(3):
					var q: Vector3 = V[I[t + j]]
					var bx: AABB = boites.get(comp[t / 3], AABB(q, Vector3.ZERO))
					boites[comp[t / 3]] = bx.expand(q)
			var sorte: Dictionary = {}          # pièce → 1 crochet, 2 barre
			for g in boites:
				var bx: AABB = boites[g]
				var z0: float = minf(absf(bx.position.z), absf(bx.end.z))
				var z1: float = maxf(absf(bx.position.z), absf(bx.end.z))
				if signf(bx.position.z) != signf(bx.end.z):
					continue
				if nom_m == "caisse" and bx.position.x > 0.995 and bx.end.x < 1.19 and bx.position.y > -0.905 and bx.end.y < -0.27 and z0 > 0.04 and z1 < 0.425:
					sorte[g] = 1
				elif nom_m == "caisse" and bx.position.x > 0.955 and bx.end.x < 1.015 and bx.position.y > -0.30 and bx.end.y < -0.25 and z0 > 0.075 and z1 < 0.39:
					sorte[g] = 2
				elif bx.position.x > 0.90 and z1 < 0.456 and bx.position.y > -2.10 and bx.end.y < -0.16:
					sorte[g] = 2
			for t in range(0, I.size() - 2, 3):
				var so: int = sorte.get(comp[t / 3], 0)
				var tri: PackedInt32Array = PackedInt32Array([I[t], I[t + 1], I[t + 2]])
				if so == 1:
					continue
				elif so == 2:
					if V[I[t]].z < 0.0:
						j_m.append_array(tri)
					else:
						j_p.append_array(tri)
				else:
					J.append_array(tri)
			for e2 in [[-1.0, j_m], [1.0, j_p]]:
				if not (e2[1] as PackedInt32Array).is_empty():
					(vers_porte[e2[0]] as Array).append([_tableaux_reduits(a, e2[1]), ca.surface_get_material(si)])
			a[Mesh.ARRAY_INDEX] = J
		neuve.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		neuve.surface_set_material(neuve.get_surface_count() - 1, ca.surface_get_material(si))
	res["caisse"] = neuve
	for k in ["porte_m", "porte_p"]:
		var pm: ArrayMesh = res.get(k)
		if pm == null:
			continue
		var es: Array = vers_porte.get(signf(pm.get_aabb().get_center().z), [])
		if es.is_empty():
			continue
		var p2: ArrayMesh = pm.duplicate() as ArrayMesh
		for e in es:
			p2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0])
			p2.surface_set_material(p2.get_surface_count() - 1, e[1])
		res[k] = p2
	var leger: bool = OS.has_feature("web") or PerfManager.allege
	res["skis"] = CabineModerne._paire(leger)
	res["fentes"] = CabineModerne.fentes_seules(1.0)


## Omega V du modèle : intérieur lisible sous le plafonnier, la nuit (retour du 22/12/2026 : « presque noir, alors
## que les sièges du Vallon de l'Iseran sont lisibles sous la même lampe »). Le modèle n'a qu'une peau par paroi, vue
## des deux côtés en double face : dedans, on voyait le revers de la tôle peinte de la livrée (noire à Lognan,
## albédo 0,08) et de l'habillage. Chaque triangle de la coque (hors vitres) devient deux faces explicites, normales
## opposées, matières en simple face ; la face tournée vers le milieu de la caisse prend l'habillage intérieur (gris
## clair) pour la tôle de la livrée, du toit et des cadres, entre plancher et plafond ; assises et plancher gardent leur
## matière. (Contrôlé : banc_nuit_vehicules, Lognan, 21 h 30.)
static func _omega5_interieur(res: Dictionary) -> void:
	var ca: ArrayMesh = res["caisse"]
	var centre: Vector3 = ca.get_aabb().get_center()
	var bas_: float = ca.get_aabb().position.y          # (bas de caisse −2,22, plancher −2,08 ; toit 0,05, plafond −0,25)
	var haut_: float = ca.get_aabb().end.y
	var neuve: ArrayMesh = ArrayMesh.new()
	var doublure: StandardMaterial3D = FilPrincipal.copie(RemonteeKit.mat("peinture_gris"), {"cull_mode": BaseMaterial3D.CULL_BACK})
	for si in range(ca.get_surface_count()):
		var m0: Material = ca.surface_get_material(si)
		var a: Array = ca.surface_get_arrays(si)
		var nom_m: String = (m0.resource_name if m0 != null else "")
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var vitre: bool = nom_m.contains("vitre") or (m0 is StandardMaterial3D
				and (m0 as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
		if vitre or N.size() != V.size() or not (m0 is StandardMaterial3D):
			neuve.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			neuve.surface_set_material(neuve.get_surface_count() - 1, m0)
			continue
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
		var nv: int = V.size()
		var V2: PackedVector3Array = V.duplicate()
		V2.append_array(V)
		var N2: PackedVector3Array = N.duplicate()
		for k in range(nv):
			N2.append(-N[k])
		var simple: StandardMaterial3D = FilPrincipal.copie(m0, {"cull_mode": BaseMaterial3D.CULL_BACK})
		# (tôle de la livrée, toit, cadres : habillage dedans ; assises, plancher : même matière des deux côtés)
		var habille: bool = not (nom_m.contains("assise") or nom_m.contains("noir_mat"))
		var dehors: PackedInt32Array = PackedInt32Array()
		var dedans: PackedInt32Array = PackedInt32Array()
		for t in range(0, I.size() - 2, 3):
			var i0: int = I[t]
			var i1: int = I[t + 1]
			var i2: int = I[t + 2]
			var c: Vector3 = (V[i0] + V[i1] + V[i2]) / 3.0
			var nf: Vector3 = N[i0] + N[i1] + N[i2]
			var vers_milieu: bool = nf.dot(centre - c) > 0.0
			# (entre plancher et plafond seulement : l'anneau du bas de caisse et la lèvre du toit, vus de dehors,
			# virent au gris sinon)
			var dans: bool = c.y > bas_ + 0.14 and c.y < haut_ - 0.28
			var recto: PackedInt32Array = PackedInt32Array([i0, i1, i2])
			var verso: PackedInt32Array = PackedInt32Array([i2 + nv, i1 + nv, i0 + nv])
			if not dans:
				dehors.append_array(recto)
				dehors.append_array(verso)
				continue
			(dedans if vers_milieu else dehors).append_array(recto)
			(dehors if vers_milieu else dedans).append_array(verso)
		for e in [[dehors, simple], [dedans, doublure if habille else simple]]:
			if (e[0] as PackedInt32Array).is_empty():
				continue
			var b: Array = []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = V2
			b[Mesh.ARRAY_NORMAL] = N2
			b[Mesh.ARRAY_INDEX] = e[0]
			neuve.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			neuve.surface_set_material(neuve.get_surface_count() - 1, e[1])
	res["caisse"] = neuve


## Écart des deux câbles porteurs d'une voie du 3S (axe à axe) et hauteur
## du tracteur sous eux, dans le repère du chariot (origine : milieu des
## porteurs).
## Chariot du 3S : cotes du chariot du modèle de la cabine 3S, à l'échelle Chariot3S.S (ESTIMÉE ; voie 0,96 m, galets
## de gorge 0,104 m ; avant : 0,80 m et 0,19 m estimés sur photo) — mêmes cotes pour le chariot dessiné (sans modèle).
const E_PORTEURS_3S: float = 2.0 * Chariot3S.DEMI_VOIE_M * Chariot3S.S
## Téléphériques va-et-vient (Fornet, Grande Motte) : deux porteurs par voie (fiches RM.net) ; écart estimé
## sur les photos du chariot (deux rangées de galets, une poutre entre elles).
const E_PORTEURS_TPH: float = 0.70
## Caisse du Fornet (CWA, photos) : bouts à trois pans, coins coupés (rayon de la Grande Motte + 0,60 m, estimé sur photo).
const PANS_FORNET: String = "pans_fornet"
const R_PANS_FORNET: float = 0.60
const ENTRAXE_GALETS_3S: float = Chariot3S.ENTRAXE_M * Chariot3S.S
const Z_BALANCIER_3S: float = Chariot3S.Z_BALANCIER_M * Chariot3S.S        # du milieu du chariot au milieu d'un balancier
const Y_POUTRES_3S: float = 0.40
const X_PIVOT_3S: float = Chariot3S.ARTIC_M.x * Chariot3S.S
## Articulation de la suspente au niveau des axes des galets du chariot, entre les balanciers avant et arrière
## (retour d'utilisateur du 11/11/2026 : « le bras qui porte la cabine s'accroche au niveau des galets entre les deux
## de devant et les deux de derrière, et pas en dessous » ; elle était à 0,22 m sous le plan des porteurs).
const Y_PIVOT_3S: float = R_GALET_CHARIOT + 0.0285 + Chariot3S.ARTIC_M.y * Chariot3S.S
## Levier des portes sur le chariot (CommandesGare.levier_portes) : à sa place d'avant le chariot du modèle (came des
## gares inchangée).
const LEVIER_PORTES_3S: Vector3 = Vector3(0.98, 0.0185, 0.45)
## Pince du tracteur, remontée (retour d'utilisateur du 11/11/2026 : « diminue la longueur des bras du V de 2/5 pour
## remonter la pince d'accroche du tracteur, ça ira mieux pour passer au-dessus des galets ») : le V des poutres au
## corps, de Y_POUTRES_3S au corps, raccourci de 2/5 ; la pince soulève le tracteur d'autant au-dessus des galets.
## Tracteur posé sur ses galets (cavaliers, pylônes, gares) : 6 cm sous la pince (ESTIMÉ ; -0,42 avant le chariot du
## modèle, pince à -0,14).
const Y_TRACTEUR_3S: float = Y_PINCE_3S - 0.06
## Tracteur serré sous l'auge du chariot du modèle (pris par en dessous, comme sur les 3S réels ; avant : soulevé
## dans une pince au milieu du chariot) : il ne se lève que de quelques centimètres au-dessus de ses galets.
const Y_PINCE_3S: float = R_GALET_CHARIOT + 0.0285 + Chariot3S.Y_AUGE_M * Chariot3S.S - Chariot3S.R_TRACTEUR
const Y_CORPS_3S: float = 0.13          # corps de la pince, au-dessus du tracteur
## Du chariot (axe des porteurs) au toit de la cabine : suspente du modèle intacte, de l'articulation au toit
## (Chariot3S.SUSP_TOIT_M à l'échelle Chariot3S.S), moins le jeu de 0,08 m du toit (2,63 avant, mesuré en vidéo 2,6-2,7
## avec le chariot dessiné).
const H_SUSP_3S: float = Chariot3S.SUSP_TOIT_M * Chariot3S.S - Y_PIVOT_3S - 0.08


## Galet du chariot, axe X : deux flasques d'aluminium, bandage clair entre elles, moyeu, et de quoi le voir tourner.
## Aussi sur le chariot du modèle, à la place de ses galets (retour d'essai 0.2.21, 19/12/2026 : « l'ancien modèle de
## galets, qu'on voyait bien tourner ») : rayons du galet du modèle (gorge R_GALET_CHARIOT, flasques
## R_FLASQUE_CHARIOT) ; moyeu et fenêtres à l'échelle des flasques (dessinés pour des flasques de 0,22 m).
func _galet_chariot(n: Node3D) -> void:
	var tr: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var k: float = R_FLASQUE_CHARIOT / 0.22
	RemonteeKit.cylindre(n, R_GALET_CHARIOT, R_GALET_CHARIOT, 0.11, Transform3D(tr, Vector3.ZERO), "polyurethane", 20)
	for sx in [-1.0, 1.0]:
		RemonteeKit.cylindre(n, R_FLASQUE_CHARIOT, R_FLASQUE_CHARIOT, 0.016, Transform3D(tr, Vector3(sx * 0.063, 0, 0)), "alu_pince", 24)
		RemonteeKit.cylindre(n, 0.085 * k, 0.085 * k, 0.014, Transform3D(tr, Vector3(sx * 0.073, 0, 0)), "acier", 14)
		RemonteeKit.cylindre(n, 0.042 * k, 0.042 * k, 0.02, Transform3D(tr, Vector3(sx * 0.08, 0, 0)), "acier_noir", 10)
		# fenêtres sombres du moyeu, inégales : un motif symétrique se fige à l'écran
		for j in range(3):
			var a: float = TAU * j / 3.0
			var taille: float = (0.040 if j == 0 else 0.026) * k
			RemonteeKit.boite_en(n, Vector3(0.006, taille, taille), Vector3(sx * 0.073, cos(a) * 0.15 * k, sin(a) * 0.15 * k), "noir_mat")


## Véhicule du 3S de l'Olympique (photos de la ligne, reportage
## remontees-mecaniques.net) : chariot de 2×4 galets alu sur balanciers bleus,
## un train par câble porteur ; pince du tracteur au milieu, sous eux, avec
## ses ressorts ; suspente unique en caisson gris foncé, coudée ; cabine
## CWA Zeta 30 places (24 assises), portes coulissantes côté quai.
func _cabine_zeta() -> void:
	if ecart_funitel > 0.0:
		CabineFunitel.cadre(self)
	else:
		_zeta_chariot()
	_zeta_caisse()


func _hs3() -> float:
	return CabineFunitel.suspente(teinte) if ecart_funitel > 0.0 else H_SUSP_3S


func _zeta_chariot() -> void:
	# le chariot roule sur les porteurs (nœud « Pince », fixe) ; suspente et cabine balancent autour de la
	# grosse articulation, sur le flanc du corps et sous le plan des porteurs
	pivot = Vector3(X_PIVOT_3S, Y_PIVOT_3S, 0)
	var ch: Node3D = Node3D.new()
	ch.name = "Pince"
	add_child(ch)
	var gris: String = "peinture_anthracite"
	var e: float = E_PORTEURS_3S * 0.5
	var y_axe: float = R_GALET_CHARIOT + 0.0285
	# deux demi-chariots articulés, avant et arrière (retour d'utilisateur du 20/11/2026 : « le chariot du 3S
	# s'articule longitudinalement pour que les galets roulent dans le support courbe du demi-tour de la gare ») :
	# chacun porte les deux balanciers de son bout, un par porteur ; en gare, chacun suit la tangente du rail à sa
	# place (LigneRemontee._articuler_chariot_3s), le corps et la pince restent au milieu
	var demis: Dictionary = {}
	for bz0 in [-1.0, 1.0]:
		var dc: Node3D = Node3D.new()
		dc.name = "DemiChariot"
		dc.position = Vector3(0, 0, bz0 * Z_BALANCIER_3S)
		ch.add_child(dc)
		_demi_chariots.append(dc)
		demis[bz0] = dc
	if Chariot3S.existe():
		# chariot, balanciers, galets, pinces et articulation du modèle acheté ; poutres des pneus du lanceur et bras
		# de l'articulation : dessin du moteur (gabarit des gares inchangé)
		var r3: Array = Chariot3S.construire(ch, demis)
		# (galets : ceux du moteur, à la place de ceux du modèle — même axe, même centre)
		for g in r3[0]:
			for c in (g as Node3D).get_children():
				(g as Node3D).remove_child(c)
				c.free()
			_galet_chariot(g)
		_galets_roul.append_array(r3[0])
		_pieces_3s.append_array(r3[1])
		return
	# quatre balanciers bleus de deux galets : un à chaque bout de chaque porteur
	for sx in [-1.0, 1.0]:
		var x: float = sx * e
		for bz in [-1.0, 1.0]:
			var zb: float = bz * Z_BALANCIER_3S
			var hc: Node3D = demis[bz]
			var o: Vector3 = Vector3(0, 0, zb)
			for gz in [-0.5, 0.5]:
				var gn: Node3D = Node3D.new()
				gn.name = "GaletChariot"
				gn.position = Vector3(x, y_axe, gz * ENTRAXE_GALETS_3S)
				hc.add_child(gn)
				_galet_chariot(gn)
				_galets_roul.append(gn)
			# bras du balancier, côté extérieur et plus mince côté intérieur, avec la plaque qui monte au corps
			# (dans le repère du demi-chariot : origine au milieu du balancier, o retiré)
			var xb: float = x + sx * 0.105
			var tete: Vector3 = Vector3(xb, y_axe, zb + bz * ENTRAXE_GALETS_3S * 0.5 + bz * 0.20) - o
			var queue: Vector3 = Vector3(xb, y_axe, zb - bz * ENTRAXE_GALETS_3S * 0.5) - o
			RemonteeKit.poutre(hc, queue, Vector3(xb, y_axe + 0.03, 0), 0.03, 0.09, "bleu_doppelmayr")
			RemonteeKit.poutre(hc, Vector3(xb, y_axe + 0.03, 0), tete, 0.03, 0.09, "bleu_doppelmayr")
			RemonteeKit.poutre(hc, Vector3(x - sx * 0.105, y_axe, -ENTRAXE_GALETS_3S * 0.5), Vector3(x - sx * 0.105, y_axe, ENTRAXE_GALETS_3S * 0.5), 0.02, 0.06, "bleu_doppelmayr")
			RemonteeKit.boite_en(hc, Vector3(0.03, Y_POUTRES_3S - y_axe, 0.14), Vector3(xb, (Y_POUTRES_3S + y_axe) * 0.5, 0), "bleu_doppelmayr")
			RemonteeKit.cylindre(hc, 0.025, 0.025, 0.26, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x, y_axe, 0)), "acier", 8)
			# crosse d'extrémité rouge et blanche
			RemonteeKit.boite_en(hc, Vector3(0.20, 0.16, 0.035), tete + Vector3(-sx * 0.09, 0.0, bz * 0.02), "cabine_rouge")
			RemonteeKit.boite_en(hc, Vector3(0.11, 0.08, 0.012), tete + Vector3(-sx * 0.09, 0.0, bz * 0.043), "polyurethane")
			# traverse au-dessus du porteur, du corps au balancier
			RemonteeKit.boite_en(hc, Vector3(xb * sx - 0.10, 0.08, 0.12), Vector3(sx * (xb * sx + 0.10) * 0.5, Y_POUTRES_3S, 0), gris)
	# corps au-dessus du tracteur : rien ne descend sous lui que les mâchoires, à 3 cm sous son axe, la hauteur du
	# haut des galets des cavaliers et des pylônes (retour d'utilisateur du 06/11/2026 : la quille, 0,21 m sous le
	# câble, traversait les galets ; le câble n'est soulevé que de l'épaisseur des mâchoires)
	RemonteeKit.boite_en(ch, Vector3(0.26, 0.12, 1.10), Vector3(0, Y_PINCE_3S + Y_CORPS_3S, 0), gris)
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			RemonteeKit.poutre(ch, Vector3(sx * 0.15, Y_PINCE_3S + Y_CORPS_3S, sz * 0.50), Vector3(sx * 0.15, Y_POUTRES_3S, sz * 0.50), 0.09, 0.20, gris, Vector3.BACK)
			# cale claire en bout de poutre
			RemonteeKit.boite_en(ch, Vector3(0.13, 0.10, 0.10), Vector3(sx * 0.15, Y_POUTRES_3S + 0.03, sz * 0.92), "polyurethane")
	_poutres_pneus_3s(ch, gris)
	# mâchoires empilées autour du tracteur, entre les deux porteurs
	for k in range(3):
		var zm: float = (k - 1.0) * 0.27
		RemonteeKit.boite_en(ch, Vector3(0.19, 0.08, 0.23), Vector3(0, Y_PINCE_3S + 0.01, zm), "alu_pince")
		RemonteeKit.boite_en(ch, Vector3(0.09, 0.05, 0.20), Vector3(-0.055, Y_PINCE_3S + 0.07, zm), "alu_pince")
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(ch, Vector3(0, Y_PINCE_3S, sz * 0.40), Vector3(0, Y_PINCE_3S, sz * 0.68), 0.05, 0.028, "noir_mat", 12)
		# tige rouge en U autour du tracteur
		var u: PackedVector3Array = PackedVector3Array()
		for pt in [Vector3(-0.30, -0.02, 0), Vector3(-0.10, Y_PINCE_3S - 0.015, 0), Vector3(0.10, Y_PINCE_3S - 0.015, 0), Vector3(0.30, -0.02, 0)]:
			u.append((pt as Vector3) + Vector3(0, 0, sz * 0.68))
		RemonteeKit.tube(ch, u, 0.012, "cabine_rouge", 6)
		# petit amortisseur rouge
		RemonteeKit.boite_en(ch, Vector3(0.05, 0.22, 0.05), Vector3(0.21, 0.10, sz * 0.36), "cabine_rouge")
		RemonteeKit.cylindre(ch, 0.03, 0.03, 0.15, Transform3D(Basis.IDENTITY, Vector3(0.21, 0.10, sz * 0.36)), "noir_mat", 8)
	# leviers d'ouverture à galets blancs et ressorts : ceux du modèle, dessinés (même rail de gare)
	_pieces_3s.append_array(Chariot3S.pince_dessin(ch))
	# grosse articulation ronde, sur le flanc du corps, sous le plan du porteur
	RemonteeKit.poutre(ch, Vector3(0.10, Y_PINCE_3S + Y_CORPS_3S, 0), Vector3(X_PIVOT_3S, Y_PIVOT_3S, 0), 0.40, 0.14, gris, Vector3.BACK)
	RemonteeKit.cylindre(ch, 0.17, 0.17, 0.26, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(X_PIVOT_3S, Y_PIVOT_3S, 0)), gris, 18)
	RemonteeKit.cylindre(ch, 0.07, 0.07, 0.28, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(X_PIVOT_3S, Y_PIVOT_3S, 0)), "acier_noir", 12)


## Deux poutres carrées à semelle noire crantée : les pneus du lanceur roulent dessus.
func _poutres_pneus_3s(ch: Node3D, _gris: String) -> void:
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(ch, Vector3(0.11, 0.09, 1.80), Vector3(sx * 0.15, Y_POUTRES_3S + 0.03, 0), "alu_pince")
		RemonteeKit.boite_en(ch, Vector3(0.11, 0.02, 1.10), Vector3(sx * 0.15, 0.45, 0), "noir_mat")
		for k in range(7):
			RemonteeKit.boite_en(ch, Vector3(0.11, 0.012, 0.05), Vector3(sx * 0.15, 0.462, -0.48 + k * 0.16), "noir_mat")


## Suspente, caisse, intérieur et baies de la Zeta (après le chariot).
func _zeta_caisse() -> void:
	var gris: String = "peinture_anthracite"
	# suspente : caisson coudé, de l'articulation au toit ; elle s'écarte pour laisser passer les porteurs
	# puis revient au-dessus du centre de la cabine
	var hs: float = _hs3()
	var arc_z: PackedVector3Array = PackedVector3Array()
	var q0: Vector3 = Vector3(X_PIVOT_3S, Y_PIVOT_3S, 0)
	var q1: Vector3 = Vector3(1.05, Y_PIVOT_3S - 0.25, 0)
	var q2: Vector3 = Vector3(0.95, -hs + 0.30, 0)
	var q3: Vector3 = Vector3(0.0, -hs + 0.05, 0)
	for k in range(21):
		var t: float = float(k) / 20.0
		var w: float = 1.0 - t
		arc_z.append(q0 * w * w * w + q1 * 3.0 * w * w * t + q2 * 3.0 * w * t * t + q3 * t * t * t)
	if ecart_funitel <= 0.0:
		if Chariot3S.existe():
			Chariot3S.suspente(self, Vector3(X_PIVOT_3S, Y_PIVOT_3S, 0), -hs - 0.08)
		else:
			RemonteeKit.caisson(self, arc_z, 0.22, 0.30, 0.30, gris, Vector3.BACK)
			RemonteeKit.boite_en(self, Vector3(0.50, 0.12, 0.70), Vector3(0, -hs - 0.02, 0), gris)
		# levier de commande des portes sur la suspente, côté portes, 0,57 m sous l'articulation du balancement (la
		# cabine balance en travers dans la gare : plus bas, le galet quittait la came de 3 cm), tige jusqu'au toit
		# (CommandesGare)
		commande.merge(CommandesGare.levier_portes(self, get_node("Pince"), LEVIER_PORTES_3S, 1.10, -hs - 0.08, _commandes))
	if ecart_funitel <= 0.0 and Modeles3D.existe(MODELE_CABINE_3S):
		_caisse_3s_glb(hs)
		return
	# caisse
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.08, 0)
	add_child(cab)
	if ecart_funitel > 0.0 and CabineFunitel.forme(teinte) != "":
		# cabine de la ligne, choisie par la livrée : caisse, vantaux, intérieur, numéros
		CabineFunitel.caisse(self, cab)
		return
	var H: float = _h_cab(famille)
	var mailles: Dictionary = _maillage_cabine(famille, teinte)
	for cle in ["coque", "vitres"]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = cle.capitalize()
		mi.mesh = mailles[cle]
		cab.add_child(mi)
	_logo_station(cab, 1.0)
	for sz in [-1.0, 1.0]:
		var v: Node3D = Node3D.new()
		v.name = "Vantail%s" % ("Avant" if sz < 0 else "Arriere")
		cab.add_child(v)
		for cle2 in ["porte_coque", "porte_vitre"]:
			var mi2: MeshInstance3D = MeshInstance3D.new()
			mi2.mesh = mailles[cle2 + ("_p" if sz > 0 else "_m")]
			v.add_child(mi2)
		_portes.append([v, Vector3.ZERO, Vector3(0.06, 0, sz * 0.62)])
	# intérieur : 24 places sur des banquettes rouge et gris le long des
	# parois, barres de maintien (photo de l'intérieur)
	var yp: float = -H + 0.22
	# (plancher jusqu'aux parois, ±1,43 m : à 2,50 m de large, les pieds des places du bout pendaient 14 cm au-dessus du
	# fond de la coque — banc_posture du 22/12/2026)
	RemonteeKit.boite_en(cab, Vector3(2.86, 0.03, 2.40), Vector3(0, yp, 0), "noir_mat")
	for sz in [-1.0, 1.0]:
		for i in range(6):
			var xi: float = (i - 2.5) * 0.45
			RemonteeKit.coussin(cab, Vector3(0.42, 0.09, 0.44), Transform3D(Basis.IDENTITY, Vector3(xi, yp + 0.44, sz * 1.00)), "cabine_rouge" if i % 2 == 0 else "assise_grise", 0.035)
			RemonteeKit.coussin(cab, Vector3(0.42, 0.50, 0.07), Transform3D(Basis(Vector3.RIGHT, sz * 0.10), Vector3(xi, yp + 0.80, sz * 1.24)), "cabine_rouge" if i % 2 == 0 else "assise_grise", 0.03)
		RemonteeKit.boite_en(cab, Vector3(2.50, 0.40, 0.38), Vector3(0, yp + 0.20, sz * 1.02), "noir_mat")
	for sx in [-0.5, 0.5]:
		RemonteeKit.barre(cab, Vector3(sx, yp, 0.30), Vector3(sx, -0.30, 0.30), 0.02, "acier", 8)
		RemonteeKit.barre(cab, Vector3(sx, yp, -0.30), Vector3(sx, -0.30, -0.30), 0.02, "acier", 8)
	RemonteeKit.barre(cab, Vector3(-0.5, -0.30, 0.30), Vector3(0.5, -0.30, 0.30), 0.02, "acier", 8)
	RemonteeKit.barre(cab, Vector3(-0.5, -0.30, -0.30), Vector3(0.5, -0.30, -0.30), 0.02, "acier", 8)
	# numéro en bas de vitre, sur les quatre faces
	var no: String = "%d" % numero
	for f in [[Vector3(-0.55, -1.13, 1.415), 0.0], [Vector3(0.55, -1.13, -1.415), PI], [Vector3(1.465, -1.13, 0.55), PI * 0.5],
			[Vector3(-1.465, -1.13, -0.55), -PI * 0.5]]:
		if not logos.is_empty() and absf((f[0] as Vector3).z) > 1.2:
			continue             # (en bout, le logo tient la vitre : le numéro reste sur les deux flancs)
		_numero(cab, no, f[0], f[1], 56, 0.0034, Color(1, 1, 1), 0.0, "%d")
	_baies_zeta(cab)


## Cabine de 3S d'après un modèle 3D acheté (hors dépôt ; absent : la Zeta dessinée), posée sur toutes les lignes 3S
## (chariot et suspente du moteur). Remise à l'enveloppe de la caisse dessinée (2,93 × 2,83 × 2,30 m, portes côté X+),
## plancher et assises aux cotes dessinées : mêmes places, passagers et collisions. Livrée de la ligne : matières
## « caisse » (bandeau bas compris : les inscriptions s'y lisent) et « vitre » (_mat_cabine, teinte de TEINTES_CABINES) ; numéros et inscriptions du moteur.
const MODELE_CABINE_3S: String = "cabine_3s"
## Caisse du modèle (cabine_3s.glb, Cimes-modeles/outils/m20_cabine_3s.py) à UNE échelle, 0,70, celle du chariot
## (Chariot3S.S) : porte de 1,50 m (brochure CWA cabins 2023, Atria), caisse 3,02 × 2,93 × 2,20 m, plancher à 2,08 m
## sous le toit (comme la caisse dessinée : quais et gares inchangés), plafond 2,01 m au-dessus ; assises du modèle à
## 0,45 m du plancher (0,36 m à l'échelle 0,70, remontées de 0,09 m par m20_cabine_3s.py ; 0,48 m pour la caisse
## dessinée).
const DY_ASSISE_3S: float = -0.03
const Y_BANDE_3S: float = -2.045      # bande sombre du pourtour : −2,049 à −2,056
const Y_FOND_3S: float = -2.07        # tôle du dessous de la caisse du modèle : −2,079 à −2,086


func _caisse_3s_modele() -> bool:
	return famille == "cabine_3s" and ecart_funitel <= 0.0 and Modeles3D.existe(MODELE_CABINE_3S)


func _caisse_3s_glb(hs: float) -> void:
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.08, 0)
	add_child(cab)
	var mm: Dictionary = _maillages_glb(MODELE_CABINE_3S, famille, teinte)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Coque"
	mi.mesh = mm.get("caisse")
	cab.add_child(mi)
	_logo_station(cab, 1.0)
	for sz in [-1.0, 1.0]:
		var v: Node3D = Node3D.new()
		v.name = "Vantail%s" % ("Avant" if sz < 0 else "Arriere")
		cab.add_child(v)
		var mp: MeshInstance3D = MeshInstance3D.new()
		mp.mesh = _vantail_glb(mm, sz)
		v.add_child(mp)
		# (vantaux du modèle posés entrouverts : 0,43 m de jour au milieu de la baie, portes « jamais fermées ») : fermé,
		# chaque vantail ramené bord contre bord au milieu ; ouvert, à la même place qu'avant
		var dz: float = _jour_vantail(mp.mesh, sz)
		v.position = Vector3(0, 0, -sz * dz)
		_portes.append([v, v.position, Vector3(0.06, 0, sz * (0.64 + dz))])
	var no: String = "%d" % numero
	for f in [[Vector3(-0.57, -1.08, 1.485), 0.0], [Vector3(0.57, -1.08, -1.485), PI], [Vector3(1.53, -1.08, -0.98), PI * 0.5],
			[Vector3(-1.53, -1.08, -0.57), -PI * 0.5]]:
		if not logos.is_empty() and absf((f[0] as Vector3).z) > 1.2:
			continue             # (en bout, le logo tient la vitre : le numéro reste sur les deux flancs)
		_numero(cab, no, f[0], f[1], 56, 0.0034, Color(1, 1, 1), 0.0, "%d")


## Deux grandes baies par face (photo à quai) : montant central, poteaux d'angle,
## angles de baie abattus ; tampons noirs sur les flancs, en bas de la caisse.
func _baies_zeta(cab: Node3D) -> void:
	var y_h: float = -0.18
	var y_b: float = -1.24
	var yc: float = (y_h + y_b) * 0.5
	var hb: float = y_h - y_b
	var noir: Material = RemonteeKit.mat("cabine_noire")
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# coin de baie : triangle plein vers l'intérieur de la baie (vu des deux côtés)
	var coin = func(c: Vector3, dt: Vector3, dv: Vector3) -> void:
		for v in [c, c + dt, c + dv, c, c + dv, c + dt]:
			st.add_vertex(v)
	var d_c: float = 0.17
	# faces : [normale x, normale z, demi-largeur droite, cote de la face]
	for f in [[0.0, 1.0, 0.91, 1.415], [0.0, -1.0, 0.91, 1.415], [-1.0, 0.0, 0.86, 1.465]]:
		var n: Vector3 = Vector3(f[0], 0, f[1])
		var t: Vector3 = Vector3(f[1], 0, -f[0]).normalized()
		var hw: float = f[2]
		var o: Vector3 = n * float(f[3])
		var sz_m: Vector3 = Vector3(0.10, hb, 0.04) if absf(float(f[1])) > 0.5 else Vector3(0.04, hb, 0.10)
		RemonteeKit.boite_en(cab, sz_m, o + Vector3(0, yc, 0), "cabine_noire")
		for su in [-1.0, 1.0]:
			for sv in [-1.0, 1.0]:
				var yv: float = y_h if sv > 0.0 else y_b
				var vers_bas: Vector3 = Vector3(0, -sv * d_c, 0)
				coin.call(o + t * (su * 0.05) + Vector3(0, yv, 0), t * (su * d_c), vers_bas)
				coin.call(o + t * (su * hw) + Vector3(0, yv, 0), t * (-su * d_c), vers_bas)
	st.generate_normals()
	var mc: MeshInstance3D = MeshInstance3D.new()
	mc.mesh = MeshMerge.valider_indexe_retenu(st)
	mc.material_override = noir
	cab.add_child(mc)
	# poteaux d'angle, à 45°
	var pot: ArrayMesh = RemonteeKit.maillage_boite(Vector3(0.16, hb, 0.03), noir)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var mi2: MeshInstance3D = MeshInstance3D.new()
			mi2.mesh = pot
			mi2.position = Vector3(sx * 1.30, yc, sz * 1.25)
			mi2.rotation.y = atan2(sx, sz)
			cab.add_child(mi2)
	# tampons noirs
	for sx in [-1.0, 1.0]:
		for sz in [-0.85, 0.85]:
			RemonteeKit.boite_en(cab, Vector3(0.10, 0.20, 0.34), Vector3(sx * 1.45, -1.76, sz), "noir_mat")


## Téléphérique va-et-vient de la Grande Motte (Von Roll 1975, cabine Swoboda
## 1993 ; photos du reportage remontees-mecaniques.net) : chariot de 8 galets
## en deux bogies sur le câble porteur, attaches du tracteur aux deux bouts ;
## grande suspente pleine en coin ; cabine de 115 + 1 places (6,4 × 3,0 m),
## poste du conducteur à l'avant, barres de maintien, portes au milieu.
## Suspente de la cabine : celle de sa forme sur un porteur (CabineMonoporteur), sinon H_SUSP_TPH.
func h_susp_tph() -> float:
	if CabineAiguilleRouge.est(teinte):
		return CabineAiguilleRouge.H_SUSP
	return CabineMonoporteur.h_susp(teinte) if porteur_unique and style_tph != "fornet" else H_SUSP_TPH


const H_SUSP_TPH: float = 5.2         # mesuré en vidéo : Fornet 5,1, Grande Motte 5,7


var style_tph: String = ""
## Inscription sous les vitres : seulement sur les appareils dont la station donne le modèle de gares (les autres
## n'ont pas à porter le nom d'un autre lieu).
var inscription_tph: bool = true
## Livrée de l'Aiguille du Midi (caisse trapèze) : altitudes affichées à gauche et à droite de « AIGUILLE DU MIDI »
## (["1030 m", "3842 m"] ; vide : pas de livrée) — LivreeMidi.
var midi_altitudes: PackedStringArray = PackedStringArray()
## Côté (signe de x) du bras de suspente : vers l'extérieur de la ligne, posé par la ligne (retour
## d'utilisateur du 11/11/2026 : « support chariot vers cabine du mauvais côté »).
var cote_tph: float = 1.0


## Suspente des deux téléphériques (photos Commons « 2017-01 Grande Motte Tignes » et photos d'utilisateur du
## 11/11/2026 : cabine vue d'en dessous, chariot de près, gare aval ; retours « le support se fixe au droit du
## chariot et pas entre les deux câbles […] sinon ça ne passe pas le pylône », « au Fornet le bras a la même
## forme », « le bras est en V inversé », « branches concaves, pas sûr ») : un Λ de deux caissons DROITS rivetés,
## dans un plan vertical parallèle à la ligne, À L'EXTÉRIEUR de la paire de porteurs ; la tête (gousset riveté)
## est articulée au flanc du chariot ; les jambes s'écartent dès la tête jusqu'aux bouts du toit ; échelle le
## long d'une jambe, entretoise basse, longeron sur le toit.
func _suspente_tph(hs: float, m: String, m_chariot: String, zp: float, courbe: bool = false, mat_seul: bool = false, echelle: bool = false) -> void:
	var c: float = cote_tph
	# plan du Λ (|x|) : hors des sabots (±0,50) sur deux porteurs ; sur un seul, contre le longeron latéral du chariot
	var xa: float = 0.50 if porteur_unique else 0.85
	var x_in: float = 0.32 if porteur_unique else 0.48      # face du chariot où s'accrochent les flasques
	var y_axe: float = -0.10 if porteur_unique else 0.26    # axe du bras, en travers (au longeron, sur un porteur)
	var lf: float = 0.30                                  # épaisseur en travers
	var y_toit: float = -hs - 0.02
	var y_tete: float = 0.30
	if mat_seul:
		# un seul mât droit, de la poutre du chariot au milieu du toit (photos : cabines récentes, rondes ou à bouts
		# inclinés) ; chape sous la poutre, platine au toit, échelle sur la face aval
		var th: Vector3 = Vector3(0, -0.55, 0)
		var bas: Vector3 = Vector3(0, y_toit + 0.10, 0)
		RemonteeKit.boite_en(self, Vector3(0.50, 0.50, 0.56), Vector3(0, -0.72, 0), m)
		RemonteeKit.caisson(self, PackedVector3Array([th, bas]), 0.46, 0.40, lf + 0.06, m, Vector3.RIGHT)
		RemonteeKit.cylindre(self, 0.55, 0.62, 0.16, Transform3D(Basis.IDENTITY, Vector3(0, y_toit + 0.02, 0)), m, 20)
		if echelle:
			for sx in [-1.0, 1.0]:
				RemonteeKit.barre(self, th + Vector3(sx * 0.20, -0.6, 0.34), bas + Vector3(sx * 0.20, 0.3, 0.34), 0.022, "galva", 6)
			for k in range(int((th.y - bas.y - 1.0) / 0.30)):
				var yb: float = bas.y + 0.45 + k * 0.30
				RemonteeKit.barre(self, Vector3(-0.20, yb, 0.34), Vector3(0.20, yb, 0.34), 0.014, "galva", 6)
		return
	# tête : gousset riveté à hauteur du chariot, accroché à son flanc par deux flasques et l'axe
	RemonteeKit.boite_en(self, Vector3(lf + 0.04, 0.90, 0.80), Vector3(c * xa, y_tete - 0.30, 0), m)
	for sz in [-1.0, 1.0]:
		RemonteeKit.boite_en(self, Vector3(xa - lf * 0.5 - x_in, 0.40, 0.05), Vector3(c * (x_in + xa - lf * 0.5) * 0.5, y_axe, sz * 0.22), m_chariot)
	var l_axe: float = xa + lf * 0.5 - x_in + 0.16
	RemonteeKit.cylindre(self, 0.06, 0.06, l_axe, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(c * (x_in - 0.08 + l_axe * 0.5), y_axe, 0)), "acier", 12)
	# jambes droites, plus larges en tête qu'au pied
	var tete: Array = []
	var pied: Array = []
	var y_pied: float = y_toit + (0.50 if courbe else 0.14)       # Fornet : pieds sur un caisson de toit
	for sz in [-1.0, 1.0]:
		var t: Vector3 = Vector3(c * xa, y_tete - 0.40, sz * 0.18)
		var p: Vector3 = Vector3(c * xa, y_pied, sz * zp)
		tete.append(t)
		pied.append(p)
		var arc: PackedVector3Array = PackedVector3Array([t, p])
		if courbe:
			# jambe presque droite sous la tête, qui s'évase vers le pied (photos du Fornet)
			arc = PackedVector3Array()
			var q1: Vector3 = Vector3(c * xa, lerpf(t.y, p.y, 0.50), sz * 0.42)
			var q2: Vector3 = Vector3(c * xa, p.y + 0.85, sz * zp * 0.78)
			for k in range(15):
				var u: float = float(k) / 14.0
				var w: float = 1.0 - u
				arc.append(t * w * w * w + q1 * 3.0 * w * w * u + q2 * 3.0 * w * u * u + p * u * u * u)
		RemonteeKit.caisson(self, arc, 0.55, 0.36 if not courbe else 0.46, lf, m, Vector3.RIGHT)
		RemonteeKit.boite_en(self, Vector3(lf + 0.12, 0.14, 0.60), Vector3(c * xa, y_pied - 0.07, sz * zp), m)
	if courbe:
		RemonteeKit.boite_en(self, Vector3(0.70, 0.40, 2.0 * zp + 0.9), Vector3(c * xa * 0.85, y_toit + 0.22, 0), "galva_pylone")
	# entretoise basse, longeron sur le toit d'un pied à l'autre
	var u: float = 0.72 if not courbe else 0.45
	var ea: Vector3 = (tete[0] as Vector3).lerp(pied[0], u)
	var eb: Vector3 = (tete[1] as Vector3).lerp(pied[1], u)
	RemonteeKit.boite_en(self, Vector3(lf * 0.8, 0.16, absf(eb.z - ea.z)), Vector3(c * xa, ea.y, 0), m)
	RemonteeKit.boite_en(self, Vector3(lf, 0.10, 2.0 * zp), Vector3(c * xa, y_toit + 0.05, 0), m)
	# échelle le long de la jambe aval, côté extérieur (jambe droite seulement)
	if courbe:
		return
	var dir: Vector3 = ((pied[1] as Vector3) - (tete[1] as Vector3)).normalized()
	var ox: Vector3 = Vector3(c * (lf * 0.5 + 0.10), 0, 0)
	var ta: Vector3 = (tete[1] as Vector3) + dir * 0.5 + ox
	var pa: Vector3 = (pied[1] as Vector3) - dir * 0.3 + ox
	var n_b: int = int(ta.distance_to(pa) / 0.30)
	for sz2 in [-0.17, 0.17]:
		var o2: Vector3 = Vector3(0, -dir.z, dir.y).normalized() * sz2
		RemonteeKit.barre(self, ta + o2, pa + o2, 0.018, m, 6)
	for k in range(n_b + 1):
		var q: Vector3 = ta.lerp(pa, float(k) / n_b)
		var o3: Vector3 = Vector3(0, -dir.z, dir.y).normalized() * 0.17
		RemonteeKit.barre(self, q - o3, q + o3, 0.013, m, 6)


## Téléphérique : paires de galets sur leur balancier, articulées une à une (retour d'utilisateur du 24/11/2026 :
## « le chariot doit suivre l'arrondi du câble, les galets sont deux à deux, comme aux pylônes »). Sous une cabine
## pleine le porteur décrit un arc de ~35 m de rayon sur la longueur du chariot (calcul SageMath du 24/11/2026,
## physique_cables.sage) : chaque balancier se pose sur le porteur, ses deux galets en appui.
## Origine du nœud : sur l'axe du porteur, au milieu de la paire ; méta "x", "z" (place nominale), "e" (demi-écart
## des galets).
var _paires_tph: Array = []
## Demi-rampes du chariot de la cabine à deux niveaux (CabineDeuxEtages) : chacune suit ses paires de galets.
var _demi_tph: Array = []


func _paire_tph(ch: Node3D, x: float, z: float, e: float) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = "PaireGalets"
	n.position = Vector3(x, 0, z)
	n.set_meta("x", x)
	n.set_meta("z", z)
	n.set_meta("e", e)
	ch.add_child(n)
	_paires_tph.append(n)
	return n


## Galet de chariot de téléphérique, dans un nœud qui tourne (rouler) : celui du funiculaire, à rayons.
func _galet_tph(pere: Node3D, c: Vector3, r: float) -> void:
	var gn: Node3D = Node3D.new()
	gn.name = "GaletChariot"
	gn.position = c
	gn.set_meta("r", r)
	pere.add_child(gn)
	RemonteeKit.galet(gn, Vector3.ZERO, r)
	_galets_roul.append(gn)


## Galet plein du chariot à un porteur (photo d'utilisateur du 14/12/2026, chariot du 2e tronçon de l'Aiguille du
## Midi) : large bandage orange de part et d'autre d'une gorge sombre, voile clair percé de lumières en couronne,
## moyeu sombre. Diamètre hors bandage 1,28 r (même encombrement que RemonteeKit.galet) ; cotes ESTIMÉES sur la photo.
func _galet_plein_tph(pere: Node3D, c: Vector3, r: float) -> void:
	var gn: Node3D = Node3D.new()
	gn.name = "GaletChariot"
	gn.position = c
	gn.set_meta("r", r)
	pere.add_child(gn)
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var re: float = r * 1.28
	# bandage : deux couronnes orange ; le câble roule dans la gorge sombre entre elles
	for sg in [-1.0, 1.0]:
		RemonteeKit.cylindre(gn, re, re, 0.07, Transform3D(ax, Vector3(sg * 0.055, 0, 0)), "orange_sabot", 28)
	RemonteeKit.cylindre(gn, r, r, 0.042, Transform3D(ax, Vector3.ZERO), "noir_mat", 24)
	for sv in [-1.0, 1.0]:
		# voile clair, à peine rentré sous le bandage
		RemonteeKit.cylindre(gn, r * 1.08, r * 1.08, 0.012, Transform3D(ax, Vector3(sv * 0.094, 0, 0)), "alu_pince", 28)
		# six lumières sombres en couronne (décalées d'un rien : un motif parfaitement régulier se fige à l'écran)
		for k in range(6):
			var a: float = TAU * k / 6.0 + 0.11
			var rl: float = r * 0.68
			RemonteeKit.cylindre(gn, r * 0.17, r * 0.17, 0.004, Transform3D(ax, Vector3(sv * 0.101, cos(a) * rl, sin(a) * rl)), "noir_mat", 12)
		RemonteeKit.cylindre(gn, r * 0.26, r * 0.26, 0.02, Transform3D(ax, Vector3(sv * 0.104, 0, 0)), "peinture_anthracite", 16)
		RemonteeKit.cylindre(gn, r * 0.11, r * 0.11, 0.03, Transform3D(ax, Vector3(sv * 0.11, 0, 0)), "acier", 10)
	_galets_roul.append(gn)


## Nacelle de service : cage à claire-voie de 1,6 × 2,0 m, toit plat, portillon latéral ; petit chariot de deux paires
## de galets par porteur, longue suspente en barre unique (le plancher reste au niveau du quai des grandes cabines :
## les gares de la ligne sont celles d'un téléphérique). Dimensions ESTIMÉES : aucune cote publique trouvée.
const L_NACELLE_X: float = 1.6
const L_NACELLE_Z: float = 2.0
const H_NACELLE: float = 2.05
## Câble → plancher de la nacelle de service : courte suspente sous le chariot (retour d'essai du 15/12/2026 : « trop
## gros » ; elle pendait de 7,9 m comme un grand téléphérique). ESTIMÉ.
const H_CABLE_NACELLE: float = 3.6


func _nacelle_service_tph() -> void:
	pivot = Vector3.ZERO
	var ch: Node3D = Node3D.new()
	ch.name = "Pince"
	add_child(ch)
	var gris: String = "galva_pylone"
	var rg: float = 0.12
	var xr: float = 0.0 if porteur_unique else E_PORTEURS_TPH * 0.5
	for sx in ([0.0] if porteur_unique else [-1.0, 1.0]):
		for kz in [-1.0, 1.0]:
			var pg: Node3D = _paire_tph(ch, sx * xr, kz * 0.45, 0.17)
			for sj in [-1.0, 1.0]:
				_galet_tph(pg, Vector3(0, rg + PyloneRemontee.R_CABLE, sj * 0.17), rg)
			for sf in [-1.0, 1.0]:
				RemonteeKit.boite_en(pg, Vector3(0.02, 0.12, 0.50), Vector3(sf * 0.075, rg + PyloneRemontee.R_CABLE, 0), gris)
	# traverse du chariot au-dessus des câbles, et suspente : une barre, de la traverse au milieu du toit
	var y_tr: float = rg * 2.0 + PyloneRemontee.R_CABLE + 0.10
	RemonteeKit.boite_en(ch, Vector3(xr * 2.0 + 0.30, 0.10, 1.20), Vector3(0, y_tr, 0), gris)
	var yn: float = -H_CABLE_NACELLE
	var y_toit: float = yn + H_NACELLE
	var c: float = cote_tph
	var x_b: float = c * (xr + 0.30)
	RemonteeKit.boite_en(ch, Vector3(0.16, 0.10, 0.30), Vector3(x_b * 0.5, y_tr, 0), gris)
	RemonteeKit.barre(self, Vector3(x_b, y_tr, 0), Vector3(x_b, y_toit + 0.6, 0), 0.06, "peinture_anthracite", 10)
	RemonteeKit.barre(self, Vector3(x_b, y_toit + 0.6, 0), Vector3(0, y_toit + 0.05, -0.7), 0.04, "peinture_anthracite", 8)
	RemonteeKit.barre(self, Vector3(x_b, y_toit + 0.6, 0), Vector3(0, y_toit + 0.05, 0.7), 0.04, "peinture_anthracite", 8)
	# cage : cadre, toit, tôle basse, claire-voie en barreaux, portillon côté quai (les deux côtés : va-et-vient)
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	add_child(cab)
	var lx: float = L_NACELLE_X
	var lz: float = L_NACELLE_Z
	RemonteeKit.boite_en(cab, Vector3(lx, 0.10, lz), Vector3(0, yn - 0.05, 0), "galva")
	RemonteeKit.boite_en(cab, Vector3(lx + 0.10, 0.06, lz + 0.10), Vector3(0, y_toit, 0), "cabine_rouge")
	for sx2 in [-1.0, 1.0]:
		for sz2 in [-1.0, 1.0]:
			RemonteeKit.barre(cab, Vector3(sx2 * lx * 0.5, yn, sz2 * lz * 0.5), Vector3(sx2 * lx * 0.5, y_toit, sz2 * lz * 0.5), 0.035, "galva", 6)
	# bas de caisse plein (tôle) et lisse à 1,1 m ; barreaux entre les deux sur les bouts
	for sz3 in [-1.0, 1.0]:
		RemonteeKit.boite_en(cab, Vector3(lx, 0.45, 0.02), Vector3(0, yn + 0.225, sz3 * lz * 0.5), "cabine_rouge")
		RemonteeKit.barre(cab, Vector3(-lx * 0.5, yn + 1.10, sz3 * lz * 0.5), Vector3(lx * 0.5, yn + 1.10, sz3 * lz * 0.5), 0.025, "galva", 6)
		for k in range(1, 8):
			var xk: float = -lx * 0.5 + lx * k / 8.0
			RemonteeKit.barre(cab, Vector3(xk, yn + 0.45, sz3 * lz * 0.5), Vector3(xk, yn + 1.10, sz3 * lz * 0.5), 0.010, "galva", 4)
	for sx3 in [-1.0, 1.0]:
		RemonteeKit.barre(cab, Vector3(sx3 * lx * 0.5, yn + 1.10, -lz * 0.5), Vector3(sx3 * lx * 0.5, yn + 1.10, lz * 0.5), 0.025, "galva", 6)
		# portillon (bas plein + lisse), qui coulisse comme les portes des cabines
		var v: Node3D = Node3D.new()
		cab.add_child(v)
		RemonteeKit.boite_en(v, Vector3(0.02, 0.45, lz), Vector3(sx3 * lx * 0.5, yn + 0.225, 0), "cabine_rouge")
		RemonteeKit.barre(v, Vector3(sx3 * lx * 0.5, yn + 0.80, -lz * 0.5), Vector3(sx3 * lx * 0.5, yn + 0.80, lz * 0.5), 0.015, "galva", 4)
		_portes.append([v, Vector3.ZERO, Vector3(sx3 * 0.06, 0, 0.9)])


## Pose des balanciers (repère du chariot) ; vide = chariot droit.
func articuler_paires_tph(poses: Array) -> void:
	if poses.size() != _paires_tph.size():
		return
	for k in range(poses.size()):
		(_paires_tph[k] as Node3D).transform = poses[k]
	if not _demi_tph.is_empty():
		CabineDeuxEtages.articuler(self, poses)
	if CabineAiguilleRouge.est(teinte):
		CabineAiguilleRouge.suivre(self)


func _cabine_tph() -> void:
	if nacelle_service:
		_nacelle_service_tph()
		return
	if _a_deux_etages():
		CabineDeuxEtages.construire(self)
		return
	if CabineAiguilleRouge.est(teinte):
		CabineAiguilleRouge.monter(self)
		return
	pivot = Vector3(0, 0.0, 0)
	var ch: Node3D = Node3D.new()
	ch.name = "Pince"
	add_child(ch)
	var gris: String = "galva_pylone"
	var fornet: bool = style_tph == "fornet"
	var ronde: bool = est_ronde(teinte) and not fornet
	var trapeze: bool = est_trapeze(teinte) and not fornet
	# (un porteur, formes propres d'après photos : CabineMonoporteur)
	var mono: String = CabineMonoporteur.forme(teinte) if porteur_unique and not fornet else ""
	# Aiguille du Midi : chariot et suspente du modèle 3D de la cabine, s'il est là (ChariotMidi) ; balancement autour de
	# leur articulation
	var glb_chariot: bool = trapeze and porteur_unique and ChariotMidi.existe()
	# chariot (fiches RM.net) : deux porteurs par voie, une rangée de 12 galets sur chacun, et un frein par porteur, en amont des galets ; galets
	# par paires sur balanciers, joues de part et d'autre, poutre-caisson en travers des deux rangées,
	# attaches du tracteur aux deux bouts. Châssis rouge au Fornet (photos).
	# Grande Motte (photo d'utilisateur du 11/11/2026, chariot vu d'en dessous ; « 12 galets sur chaque câble
	# porteur ») : par porteur, 6 paires de galets jumelés sur petits balanciers, longeron-caisson par rangée,
	# vérin le long du longeron extérieur, projecteur en bout.
	# rayon au fond de la gorge ; joues à 1,28 r (RollerMesh) : Ø hors joues 0,31 / 0,26 m pour 0,42 / 0,37 m
	# d'entraxe (retour d'utilisateur du 24/11/2026 : « leur diamètre est trop grand, elles se touchent »)
	var rg: float = 0.12 if fornet else 0.10
	var n_g: int = 12
	var pas: float = 0.40 if fornet else 0.37
	var lr: float = (n_g / 2 * 0.84 + 0.3) if fornet else (n_g / 2 * 0.74 + 0.3)     # longueur d'une rangée
	var coul: String = "cabine_rouge" if fornet else gris
	var xr: float = 0.0 if porteur_unique else E_PORTEURS_TPH * 0.5
	for sx in ([] if mono != "" else ([1.0] if porteur_unique else [-1.0, 1.0])):
		# (plus de joues sur toute la longueur : elles cachaient les galets ; balanciers par paire, photos)
		if glb_chariot:
			pivot = ChariotMidi.poser(self, ch, style_chariot == "rouge", cote_tph)
			continue
		if porteur_unique:
			# chariot à un porteur (photo d'utilisateur du 2e tronçon de l'Aiguille du Midi, reportage technique) : UNE
			# rangée de huit grands galets à rayons garnis d'orange, par paires sur balanciers, les paires deux à deux
			# sur un palonnier ajouré ; poutre maîtresse, passerelle d'entretien en caillebotis sur le flanc, trompettes
			# jaunes du tracteur aux deux bouts. Châssis sombre, ou rouge à galets nus (1er tronçon).
			var rouge: bool = style_chariot == "rouge"
			# huit galets au MÊME pas d'un bout à l'autre, qui ne se touchent pas (photo d'utilisateur du 14/12/2026 :
			# « tes galets du chariot se touchent ») : les joues font 1,28 r, soit Ø 0,61 m pour 0,72 m d'entraxe —
			# 0,11 m de jour entre deux galets ; ils se recouvraient de 0,10 m (Ø 0,72 pour 0,62). Rayon et pas ESTIMÉS
			# sur la photo (le jour vaut un sixième du diamètre) ; longueur du chariot inchangée à 0,1 m près.
			var rgm: float = 0.24
			var e_g: float = 0.72
			var m_ch: String = "cabine_rouge" if rouge else "peinture_anthracite"
			var yg: float = rgm + PyloneRemontee.R_CABLE
			for km in range(4):
				var zm0: float = (km - 1.5) * 2.0 * e_g
				var pm: Node3D = _paire_tph(ch, 0.0, zm0, e_g)
				for sjm in [-1.0, 1.0]:
					if rouge:
						_galet_tph(pm, Vector3(0, yg, sjm * e_g * 0.5), rgm)
					else:
						_galet_plein_tph(pm, Vector3(0, yg, sjm * e_g * 0.5), rgm)
				# balancier : deux flasques ajourées en losange, plus hautes à l'axe d'articulation qu'aux galets
				for sfm in [-1.0, 1.0]:
					RemonteeKit.boite_en(pm, Vector3(0.025, 0.12, e_g + 0.16), Vector3(sfm * 0.125, yg - 0.05, 0), m_ch)
					RemonteeKit.boite_en(pm, Vector3(0.025, 0.14, 0.30), Vector3(sfm * 0.125, yg - 0.17, 0), m_ch)
				RemonteeKit.cylindre(pm, 0.05, 0.05, 0.30, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, yg - 0.17, 0)), "acier", 10)
			# (retour d'utilisateur du 14/12/2026 : « le bras est fixé sur le côté du chariot avec un axe, pas en dessous,
			# sinon ça ne passe pas aux pylônes ») : RIEN ne passe sous le porteur dans l'axe de la ligne — le sabot des
			# pylônes l'y porte. Palonniers en deux flasques de part et d'autre du câble, reliés au-dessus de lui ; la
			# charge descend par un longeron latéral, côté suspente, où le bras s'articule sur un axe en travers.
			for sp in [-1.0, 1.0]:
				for sfp in [-1.0, 1.0]:
					RemonteeKit.boite_en(ch, Vector3(0.03, 0.22, 2.0 * e_g + 0.40), Vector3(sfp * 0.14, yg - 0.32, sp * 2.0 * e_g), m_ch)
					RemonteeKit.cylindre(ch, 0.06, 0.06, 0.08, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sfp * 0.19, yg - 0.36, sp * 2.0 * e_g)), "acier", 10)
				# traverse du palonnier, au-dessus du câble, entre les deux paires
				RemonteeKit.cylindre(ch, 0.05, 0.05, 0.34, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, yg - 0.17, sp * 2.0 * e_g)), "acier", 10)
			# longeron latéral, côté suspente, hors du sabot : il porte les palonniers et l'axe du bras
			RemonteeKit.boite_en(ch, Vector3(0.10, 0.44, 4.0 * e_g + 0.50), Vector3(cote_tph * 0.27, yg - 0.46, 0), m_ch)
			RemonteeKit.boite_en(ch, Vector3(0.14, 0.12, 4.0 * e_g + 0.50), Vector3(cote_tph * 0.21, yg - 0.26, 0), m_ch)
			# passerelle d'entretien sur l'autre flanc (le bras occupe celui-ci) : caillebotis et lisse
			RemonteeKit.boite_en(ch, Vector3(0.70, 0.04, 1.30), Vector3(-cote_tph * 0.62, yg - 0.62, 0.2), "galva")
			for zl in [-0.45, 0.85]:
				RemonteeKit.barre(ch, Vector3(-cote_tph * 0.95, yg - 0.60, zl), Vector3(-cote_tph * 0.95, yg + 0.10, zl), 0.018, "galva", 6)
			RemonteeKit.barre(ch, Vector3(-cote_tph * 0.95, yg + 0.10, -0.45), Vector3(-cote_tph * 0.95, yg + 0.10, 0.85), 0.018, "galva", 6)
			RemonteeKit.boite_en(ch, Vector3(0.12, 0.04, 1.30), Vector3(-cote_tph * 0.21, yg - 0.62, 0.2), "galva")
			# frein de chariot, au-dessus du câble, en bout
			RemonteeKit.boite_en(ch, Vector3(0.30, 0.18, 0.50), Vector3(0, yg - 0.12, -2.95), m_ch)
			# trompettes du tracteur, de part et d'autre des mordaches
			for st in [-1.0, 1.0]:
				RemonteeKit.cylindre(ch, 0.035, 0.06, 0.55, Transform3D(Basis(Vector3.RIGHT, st * PI * 0.5),
					Vector3(0, -Telepherique.Y_TRACTEUR_TPH, st * 1.9)), "jaune_poulie", 12)
			continue
		if fornet:
			# photos d'utilisateur du 11/11/2026 : 6 paires de grands galets à rayons par porteur, chaque paire sur
			# un balancier rouge en U (deux flasques, axe central) ; pas de corps au-dessus des galets (retour
			# d'utilisateur du 18/11/2026 : la barre cylindrique n'existe pas)
			var n_pf: int = n_g / 2
			for kpf in range(n_pf):
				var zpf: float = (kpf - (n_pf - 1) * 0.5) * 0.84
				var pf: Node3D = _paire_tph(ch, sx * xr, zpf, 0.42)
				for sjf in [-1.0, 1.0]:
					_galet_tph(pf, Vector3(0, rg + PyloneRemontee.R_CABLE, sjf * 0.21), rg)
				for sfl in [-1.0, 1.0]:
					RemonteeKit.boite_en(pf, Vector3(0.03, 0.20, 0.74), Vector3(sfl * 0.10, rg + PyloneRemontee.R_CABLE, 0), "cabine_rouge")
				RemonteeKit.cylindre(pf, 0.07, 0.07, 0.30, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, rg + PyloneRemontee.R_CABLE + 0.02, 0)), "acier", 10)
		else:
			var n_p: int = n_g / 2
			for kp in range(n_p):
				var zp0: float = (kp - (n_p - 1) * 0.5) * 0.74
				var pg: Node3D = _paire_tph(ch, sx * xr, zp0, 0.37)
				for sj2 in [-1.0, 1.0]:
					_galet_tph(pg, Vector3(0, rg + PyloneRemontee.R_CABLE, sj2 * 0.185), rg)
				# balancier de la paire (son axe, au-dessus, ne tenait à rien depuis le retrait du longeron : retiré,
				# retour d'essai PC/PWA du 01/12/2026 « sur le chariot du TPH il y a des trucs en lévitation ou qui servent
				# à rien »)
				RemonteeKit.boite_en(pg, Vector3(0.26, 0.10, 0.56), Vector3(0, rg + PyloneRemontee.R_CABLE + rg + 0.08, 0), gris)
			# (pas de longeron au-dessus des balanciers : il n'existe pas, retour d'utilisateur du 18/11/2026)
		# frein de chariot : mâchoires sur le porteur, en amont
		RemonteeKit.boite_en(ch, Vector3(0.36, 0.30, 0.55), Vector3(sx * xr, rg * 0.5, -lr * 0.5 - 0.30), "peinture_anthracite")
	# (vérin et projecteur le long d'un longeron extérieur qui n'existe plus : ils flottaient, retirés le 01/12/2026)
	# poutre maîtresse entre les deux rangées (les galets restent visibles par-dessus, photos du Fornet)
	if not porteur_unique:
		RemonteeKit.boite_en(ch, Vector3(0.24, 0.36, lr * 0.85), Vector3(0, rg + 0.12, 0), coul)
	# (traverses entre les deux rangées ; les blocs d'attache aux deux bouts ne servaient plus — attache unique au
	# milieu depuis le 19/11 — retirés le 01/12/2026)
	for bz in ([] if porteur_unique else [-1.0, 1.0]):
		RemonteeKit.boite_en(ch, Vector3(E_PORTEURS_TPH + 0.30, 0.22, 0.30), Vector3(0, 0.25, bz * lr * 0.30), coul)
	# attache du tracteur : UNE, au milieu du chariot, sous la poutre centrale ; le tracteur passe juste sous elle
	# (retour d'utilisateur du 19/11/2026 : « il y a une attache, elle est au milieu, et c'est un peu plus haut »)
	var yt: float = -Telepherique.Y_TRACTEUR_TPH
	var y_haut: float = rg + 0.12 - 0.18
	if not glb_chariot and mono == "":
		RemonteeKit.boite_en(ch, Vector3(0.20, y_haut - (yt - 0.05), 0.50), Vector3(0, (y_haut + yt - 0.05) * 0.5, 0), gris)
		RemonteeKit.cylindre(ch, 0.055, 0.055, 0.60, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, yt, 0)), "acier", 10)
	var hs: float = h_susp_tph()
	if mono != "":
		CabineMonoporteur.monter(self, ch, mono, hs)
	elif not glb_chariot:
		_suspente_tph(hs, "peinture_anthracite" if ronde else ("peinture_gris" if trapeze else ("alu_pince" if fornet else gris)), coul,
		1.55 if fornet else (0.85 if ronde else 2.55), fornet, ronde or trapeze, trapeze)
	# caisse
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hs - 0.08, 0)
	add_child(cab)
	if ronde:
		_caisse_tph = cab
	var H: float = _h_cab(famille)
	var glb_midi: bool = trapeze and Modeles3D.existe("cabine_midi")
	var vantaux_midi: Dictionary = {}      # sz -> nœud des inscriptions du vantail du modèle (LivreeMidi)
	if glb_midi:
		# cabine de l'Aiguille du Midi d'après un modèle 3D fourni, s'il est là (res://modeles_prives/, hors dépôt) :
		# caisse de 5,60 × 2,62 × 2,70 m (largeur à l'échelle 0,40 du modèle, DEMI_LARGEUR_MIDI), couleurs de la livrée par bandes (toit, vitrage,
		# liseré bas, caisse) ; porte sur la face x− : deux vantaux du modèle (vantail_m, vantail_p, rangés ouverts de
		# part et d'autre de la baie) qui glissent le long de la caisse — fermés bord contre bord au milieu de la baie,
		# ouverts à leur place du modèle, 4 cm plus loin de la caisse (rail de la baie : 2,3 cm devant le dos du vantail)
		var mg: MeshInstance3D = MeshInstance3D.new()
		mg.name = "Coque"
		var mmid: Dictionary = _maillages_glb("cabine_midi", famille, teinte)
		mg.mesh = mmid.get("caisse")
		cab.add_child(mg)
		for sz in [-1.0, 1.0]:
			var mv: Mesh = mmid.get("vantail_m" if sz < 0 else "vantail_p")
			if mv == null:
				continue
			var v: Node3D = Node3D.new()
			v.name = "Vantail%s" % ("Avant" if sz < 0 else "Arriere")
			cab.add_child(v)
			var mp: MeshInstance3D = MeshInstance3D.new()
			mp.mesh = mv
			v.add_child(mp)
			var dz: float = _jour_vantail(mv, sz)
			v.position = Vector3(0, 0, -sz * dz)
			_portes.append([v, v.position, Vector3(-PORTE_MIDI_DEBOITE, 0, sz * dz)])
			# inscriptions de la livrée posées sur ce vantail (LivreeMidi) : repère de la caisse, vantail fermé
			var lv: Node3D = Node3D.new()
			lv.name = "LivreeVantail"
			lv.position = Vector3(0, 0, sz * dz)
			v.add_child(lv)
			vantaux_midi[sz] = lv
	var mailles: Dictionary = {} if glb_midi else _maillage_cabine(famille, PANS_FORNET if fornet else teinte)
	for cle in ([] if glb_midi else ["coque", "vitres"]):
		var mc: MeshInstance3D = MeshInstance3D.new()
		mc.mesh = mailles[cle]
		cab.add_child(mc)
	var vantaux: Dictionary = {}           # sz -> [vantail face X+, vantail face X−] (livrée de l'Aiguille du Midi)
	var sancy: bool = CabineSancy.est(mono)
	var course: float = CabineSancy.demi_porte_dessin(mono) + 0.02 if sancy else (0.40 if ronde else 0.75)
	# (ancienne cabine du Sancy : un seul quai, au milieu ; les vantaux du flanc extérieur restent fermés)
	var cote_ferme: float = cote_tph if mono == "rivetee" else 0.0
	for sz in ([] if glb_midi else [-1.0, 1.0]):
		var v: Node3D = Node3D.new()
		cab.add_child(v)
		vantaux[sz] = [v]
		for cle2 in ["porte_coque", "porte_vitre"]:
			var m2: MeshInstance3D = MeshInstance3D.new()
			m2.mesh = mailles[cle2 + ("_p" if sz > 0 else "_m")]
			v.add_child(m2)
		if cote_ferme <= 0.0:
			_portes.append([v, Vector3.ZERO, Vector3(0.06, 0, sz * course)])
		# face X− : les mêmes vantaux, en miroir
		var vm: Node3D = Node3D.new()
		vm.name = "PorteMiroir"
		if not sancy:
			vm.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(-1, 1, 1)), Vector3.ZERO)
		cab.add_child(vm)
		for cle3 in ["porte_coque", "porte_vitre"]:
			var m3: MeshInstance3D = MeshInstance3D.new()
			m3.mesh = mailles[cle3 + ("_p" if sz > 0 else "_m")]
			if sancy:
				m3.mesh = CabineSancy.miroir_x(m3.mesh)
			vm.add_child(m3)
		if cote_ferme >= 0.0:
			_portes.append([vm, Vector3.ZERO, Vector3(-0.06, 0, sz * course)])
		(vantaux[sz] as Array).append(vm)
	# deux cabines différentes (fiche RM.net) : la n° 1 Swoboda 1993, toit et
	# liseré bleus, vitrage bleuté ; la n° 2 CWA Varos 2003, liseré gris
	# argent, vitrage sombre
	if numero == 2 or fornet:
		for mc2 in cab.get_children():
			if mc2 is MeshInstance3D and (mc2 as MeshInstance3D).mesh != null:
				var mm: Mesh = (mc2 as MeshInstance3D).mesh
				for k in range(mm.get_surface_count()):
					var ma: Material = mm.surface_get_material(k)
					if ma == null:
						continue
					if ma.resource_name == "remontee_cabine_bleue":
						(mc2 as MeshInstance3D).set_surface_override_material(k, RemonteeKit.mat("peinture_anthracite" if fornet else "peinture_gris"))
					elif ma.resource_name == "remontee_vitre_bleue":
						(mc2 as MeshInstance3D).set_surface_override_material(k, RemonteeKit.mat("vitre_teintee"))
	# meneaux des grandes vitres (trois en façade, cinq sur les côtés)
	# Fornet (photos) : bouts à trois pans (meneau à chaque arête), quatre baies sur une face, trois et la
	# porte sur l'autre
	if fornet:
		var ap: float = 1.52 - 0.16 - R_PANS_FORNET
		var bp: float = 2.80 - 0.16 - R_PANS_FORNET
		for sz5 in [-1.0, 1.0]:
			for sx5 in [-1.0, 1.0]:
				RemonteeKit.boite_en(cab, Vector3(0.07, 1.35, 0.07), Vector3(sx5 * ap, -0.95, sz5 * 2.80), "cabine_blanche")
				RemonteeKit.boite_en(cab, Vector3(0.07, 1.35, 0.07), Vector3(sx5 * 1.52, -0.95, sz5 * bp), "cabine_blanche")
		for zm in [-bp * 0.62]:
			RemonteeKit.boite_en(cab, Vector3(0.04, 1.35, 0.06), Vector3(-1.52, -0.95, zm), "cabine_blanche")
		for zm2 in [-bp * 0.62]:
			RemonteeKit.boite_en(cab, Vector3(0.04, 1.35, 0.06), Vector3(1.52, -0.95, zm2), "cabine_blanche")
	for sz2 in ([] if fornet or ronde or trapeze or mono != "" else [-1.0, 1.0]):
		for xm in [-0.5, 0.5]:
			RemonteeKit.boite_en(cab, Vector3(0.06, 1.35, 0.04), Vector3(xm, -0.95, sz2 * 2.80), "cabine_blanche")
	for sx2 in ([] if fornet or ronde or trapeze or mono != "" else [-1.0, 1.0]):
		for k2 in range(-2, 3):
			if absf(k2) < 1:
				continue          # baie de la porte (une de chaque côté)
			RemonteeKit.boite_en(cab, Vector3(0.04, 1.35, 0.06), Vector3(sx2 * 1.52, -0.95, k2 * 0.95), "cabine_blanche")
	# Fornet (photos) : pas de garde-corps sur le toit (le châssis rouge plat sous le plancher est retiré, demande
	# d'utilisateur du 12/11/2026 : « enlève le rectangle sous la cabine »)
	# toit : plate-forme de service, garde-corps, trappe
	for sx3 in ([] if fornet or ronde or trapeze or mono != "" else [-1.0, 1.0]):
		RemonteeKit.barre(cab, Vector3(sx3 * 1.30, 0.55, -2.55), Vector3(sx3 * 1.30, 0.55, 2.55), 0.025, "galva", 6)
		for k3 in range(6):
			var zz: float = -2.55 + k3 * 1.02
			RemonteeKit.barre(cab, Vector3(sx3 * 1.30, 0.0, zz), Vector3(sx3 * 1.30, 0.55, zz), 0.02, "galva", 6)
	if ronde:
		# intérieur rond : plancher, main courante en couronne sous les vitres (ouverte aux deux portes), plafonnier
		var ypr: float = -H + 0.12
		RemonteeKit.cylindre(cab, R_RONDE - 0.10, R_RONDE - 0.10, 0.03, Transform3D(Basis.IDENTITY, Vector3(0, ypr, 0)), "tapis_fonce", 32)
		RemonteeKit.cylindre(cab, 0.45, 0.45, 0.04, Transform3D(Basis.IDENTITY, Vector3(0, -0.30, 0)), "blanc_plaque", 20)
		var rc: float = R_RONDE - 0.16
		for kc in range(24):
			var a0c: float = TAU * float(kc) / 24.0
			var a1c: float = TAU * float(kc + 1) / 24.0
			# (portes sur les faces ±x : la couronne s'ouvre devant elles)
			if absf(sin((a0c + a1c) * 0.5)) < 0.36:
				continue
			RemonteeKit.barre(cab, Vector3(rc * cos(a0c), ypr + 1.0, rc * sin(a0c)), Vector3(rc * cos(a1c), ypr + 1.0, rc * sin(a1c)), 0.022, "acier", 6)
	elif not glb_midi and not sancy:
		# (caisse du modèle de l'Aiguille du Midi : intérieur de LivreeMidi.interieur ; celui-ci, à la largeur de la caisse
		# dessinée — main courante à 1,38 m, plinthes et retours à 1,44, plancher de 2,85 m, échelle à 1,34 —, sortait
		# des flancs de la caisse de 2,62 m)
		RemonteeKit.boite_en(cab, Vector3(0.8, 0.06, 0.8), Vector3(-0.5, 0.03, -1.6), "galva_pylone")
		# la même trappe vue de dedans : cadre jaune, panneau, poignée, et l'échelle qui y mène (demande du 03/12/2026)
		RemonteeKit.boite_en(cab, Vector3(0.74, 0.02, 0.74), Vector3(-0.5, -0.30, -1.6), "galva_pylone")
		for et in [-0.40, 0.40]:
			RemonteeKit.boite_en(cab, Vector3(0.06, 0.04, 0.86), Vector3(-0.5 + et, -0.31, -1.6), "jaune_securite")
			RemonteeKit.boite_en(cab, Vector3(0.86, 0.04, 0.06), Vector3(-0.5, -0.31, -1.6 + et), "jaune_securite")
		RemonteeKit.boite_en(cab, Vector3(0.20, 0.03, 0.04), Vector3(-0.5, -0.34, -1.4), "noir_mat")
		for sxe in [-0.18, 0.18]:
			RemonteeKit.barre(cab, Vector3(-1.34, -H + 0.2, -1.6 + sxe), Vector3(-1.34, -0.34, -1.6 + sxe), 0.018, "acier", 6)
		for ke in range(7):
			RemonteeKit.barre(cab, Vector3(-1.34, -H + 0.45 + 0.28 * ke, -1.78), Vector3(-1.34, -H + 0.45 + 0.28 * ke, -1.42), 0.014, "acier", 6)
		# intérieur : plancher, poste du conducteur à l'avant, barres de maintien
		var yp: float = -H + 0.12
		# (bas de caisse rentré de CabineMonoporteur : plancher plus court, pas de plinthes, elles en sortaient)
		# (dessus 2 cm plus haut, 28/12/2026 : dans une gare de plain-pied, la neige sous la cabine affleurait le tapis à 1,5 cm)
		RemonteeKit.boite_en(cab, Vector3(2.85, 0.05, 5.4) if mono == "" else Vector3(2.70, 0.05, 4.95), Vector3(0, yp + 0.01, 0), "tapis_fonce")
		# main courante tout autour, sous les vitres, et plinthe sombre (photos d'intérieur des cabines Von Roll)
		var xi: float = 1.38
		var zi: float = 2.62
		var yh: float = yp + 1.0
		# (côté portes, +x : main courante et plinthe coupées au droit de la baie, entre ses deux montants à ±0,95 m —
		# retour d'utilisateur du 12/11/2026 : « la rambarde ne s'interrompt pas quand t'ouvres les portes »)
		var zb: float = 0.95
		for sxi in [-1.0, 1.0]:
			var trons: Array = [[-zi + 0.45, -zb], [zb, zi - 0.45]]          # (une porte de chaque côté)
			for tr in trons:
				RemonteeKit.barre(cab, Vector3(sxi * xi, yh, tr[0]), Vector3(sxi * xi, yh, tr[1]), 0.022, "acier", 6)
				var zp0: float = -zi + 0.05 if float(tr[0]) < -zi + 1.0 else float(tr[0])
				var zp1: float = zi - 0.05 if float(tr[1]) > zi - 1.0 else float(tr[1])
				if mono == "":
					RemonteeKit.boite_en(cab, Vector3(0.03, 0.16, zp1 - zp0), Vector3(sxi * (xi + 0.06), yp + 0.09, (zp0 + zp1) * 0.5), "peinture_anthracite")
			RemonteeKit.barre(cab, Vector3(-xi + 0.45, yh, sxi * zi), Vector3(xi - 0.45, yh, sxi * zi), 0.022, "acier", 6)
			if mono == "":
				RemonteeKit.boite_en(cab, Vector3(2.8, 0.16, 0.03), Vector3(0, yp + 0.09, sxi * (zi + 0.10)), "peinture_anthracite")
			for kz in range(4):
				var zz2: float = -zi + 0.6 + kz * (2.0 * zi - 1.2) / 3.0
				if absf(zz2) < zb:
					continue
				RemonteeKit.barre(cab, Vector3(sxi * xi, yh, zz2), Vector3(sxi * (xi + 0.06), yh, zz2), 0.015, "acier", 4)
			# bouts de la main courante coupée : retour vers la paroi
			for sz3 in [-1.0, 1.0]:
				RemonteeKit.barre(cab, Vector3(sxi * xi, yh, sz3 * zb), Vector3(sxi * (xi + 0.06), yh, sz3 * zb), 0.015, "acier", 4)
		# rampe lumineuse au plafond
		RemonteeKit.boite_en(cab, Vector3(0.25, 0.04, 4.6), Vector3(0, -0.30, 0), "blanc_plaque")
		RemonteeKit.boite_en(cab, Vector3(1.2, 1.0, 0.6), Vector3(-0.6, yp + 0.5, -2.35), "peinture_anthracite")
		RemonteeKit.boite_en(cab, Vector3(1.1, 0.04, 0.5), Vector3(-0.6, yp + 1.02, -2.35), "noir_mat")
		# barres de maintien : au plafond partout ; colonnes hors du passage entre les deux portes (retour d'utilisateur
		# du 16/11/2026 : « que la main courante ne soit pas au milieu du chemin » — une colonne était dans l'axe de la porte)
		for k in range(5):
			var z: float = -1.8 + k * 0.9
			RemonteeKit.barre(cab, Vector3(-1.2, -0.45, z), Vector3(1.2, -0.45, z), 0.02, "acier", 6)
		for z_col in [-1.9, -1.25, 1.25, 1.9]:
			RemonteeKit.barre(cab, Vector3(0, yp, z_col), Vector3(0, -0.45, z_col), 0.025, "acier", 6)
	if mono != "":
		cab.scale = CabineMonoporteur.echelle(teinte)      # (tout l'aménagement avec la caisse)
		if sancy:
			CabineSancy.habiller(cab, mono, vantaux, mono_altitudes, miroir)
			CabineSancy.interieur(cab, mono)
		else:
			CabineMonoporteur.habiller(cab)
	# inscription sous les vitres, sur les quatre faces (photos)
	# (slogan des flancs tout entier sur le panneau fixe, 30/12/2026 : il débordait sur la porte et y restait, ouverte ;
	# banc_portes_tph. « VAL D'ISÈRE », plus court, n'y touche pas)
	var zi: float = 1.2 if fornet else 1.72
	var ki: float = 0.8 if fornet else 0.62
	for f in ([[Vector3(0, -2.05, 2.815), 0.0, 1.0], [Vector3(0, -2.05, -2.815), PI, 1.0], [Vector3(1.535, -2.05, -zi), PI * 0.5, ki],
			[Vector3(-1.535, -2.05, zi), -PI * 0.5, ki]] if inscription_tph else []):
		var l: MeshInstance3D = RemonteeKit.texte_fige(cab, "VAL D'ISÈRE" if fornet else "CAPITALE DU SKI D'ÉTÉ", 80,
			0.0032 * float(f[2]), Color(0.12, 0.25, 0.60) if fornet else Color(0.75, 0.10, 0.12))
		l.visibility_range_end = 120.0
		l.position = f[0]
		l.rotation.y = f[1]
		if miroir:
			l.scale = Vector3(-1, 1, 1)
	if trapeze and midi_altitudes.size() == 2:
		LivreeMidi.poser(cab, vantaux, midi_altitudes, miroir, demi_largeur_tph(teinte) / DEMI_LARGEUR_TPH, vantaux_midi)
	if glb_midi:
		LivreeMidi.interieur(cab, demi_largeur_tph(teinte))


## Caisse d'après les plans CWA de l'Omega V (Wikimedia Commons, CC BY-SA) et
## des photos de cabines (Méribel, Orelle) : 2,46 m en travers du câble
## (banquettes de 5 places de 46 cm), 1,68 m dans le sens du câble, 2,25 m
## de haut ; face des portes en œuf, faces longues en trapèze arrondi ;
## grand vitrage de 0,30 à 1,35 m sous le toit ; porte de 0,90 m.
const PORTE_DEMI: float = 0.45          # demi-largeur de la baie de porte
const _CAB_H: float = 2.25
const BANC_Z: float = 0.50              # milieu des assises (de part et d'autre)


## Anneaux du toit au fond : [profondeur sous le toit, demi-largeur x
## (travers du câble), demi-longueur z (sens du câble), bande jusqu'à
## l'anneau suivant]. Les demi-dimensions sont lues sur les plans.
static func _h_cab(fam: String) -> float:
	return {"cabine_3s": 2.30, "cabine_tph": 2.70}.get(fam, _CAB_H)


## Demi-largeur réduite de la baie de porte sur le côté X+ (−1…1 du côté).
static func _s_porte(fam: String) -> float:
	return 0.28 if fam == "cabine_tph" else 0.75


static func _profil_cabine(fam: String) -> Array:
	var anneaux: Array = []
	if fam == "cabine_tph":
		# cabine du téléphérique de la Grande Motte (Swoboda 1993, photos) :
		# grande caisse rectangulaire à angles peu arrondis, toit bleu, bandeau
		# de vitres sombres en haut, caisse blanche à liseré bleu, fond
		# légèrement rentré
		# (photos Commons « 2017-01 Grande Motte Tignes ») : caisse blanche presque
		# parallélépipédique, toit plat blanc, très grand vitrage bleuté sur
		# toute la hauteur utile, soubassement blanc portant l'inscription
		for c in [
			[0.00, 1.42, 2.70, 0.12, "toit"],
			[0.08, 1.50, 2.78, 0.16, "caisse"],
			[0.22, 1.52, 2.80, 0.16, "cadre"],
			[0.27, 1.52, 2.80, 0.16, "vitre"],
			[1.62, 1.52, 2.80, 0.16, "cadre"],
			[1.68, 1.52, 2.80, 0.16, "caisse"],
			[2.42, 1.50, 2.78, 0.16, "jupe"],
			[2.62, 1.40, 2.68, 0.14, "jupe"],
			[2.70, 1.30, 2.58, 0.12, ""],
		]:
			anneaux.append([-float(c[0]), c[1], c[2], c[3], c[4]])
		return anneaux
	if fam == "cabine_3s":
		# CWA Zeta du 3S de l'Olympique, aux mesures des photos (2,3 m de haut,
		# 2,9 m de large, décision d'utilisateur, 02/11/2026) : chapeau blanc, deux
		# grandes baies par face, numéro en bas de vitre, bas blanc (aigle et nom),
		# jupe inclinée en tôle perforée blanche qui se resserre sous le plancher
		for c in [
			# d,    a,    b,    r,    bande
			[0.00, 1.12, 1.07, 0.42, "toit"],
			[0.05, 1.33, 1.28, 0.52, "toit"],
			[0.11, 1.40, 1.35, 0.54, "cadre"],
			[0.18, 1.42, 1.37, 0.54, "vitre"],
			[0.78, 1.45, 1.40, 0.54, "vitre"],
			[1.24, 1.45, 1.40, 0.54, "cadre"],
			[1.30, 1.45, 1.40, 0.54, "caisse"],
			[1.84, 1.42, 1.37, 0.54, "liseré"],
			[1.88, 1.41, 1.36, 0.54, "jupe"],
			[2.16, 1.31, 1.06, 0.47, "jupe"],
			[2.30, 1.21, 0.92, 0.42, ""],
		]:
			anneaux.append([-float(c[0]), c[1], c[2], c[3], c[4]])
		return anneaux
	if forme_propre(fam):
		for c in _cotes_propres(fam):
			anneaux.append([-float(c[0]), c[1], c[2], c[3], c[4]])
		return anneaux
	var cotes: Array = [
		# d,    a,    b,    bande
		[0.00, 0.80, 0.40, "toit"],
		[0.07, 0.90, 0.45, "liseré"],
		[0.13, 0.97, 0.48, "cadre"],
		[0.19, 1.00, 0.50, "vitre"],
		[0.30, 1.06, 0.58, "cadre"],
		[0.34, 1.08, 0.61, "vitre"],
		[0.60, 1.14, 0.70, "vitre"],
		[0.97, 1.19, 0.84, "vitre"],
		[1.33, 1.23, 0.84, "cadre"],
		[1.38, 1.23, 0.84, "caisse"],
		[1.66, 1.20, 0.80, "caisse"],
		[1.84, 1.16, 0.70, "caisse"],
		[1.97, 1.12, 0.62, "caisse"],
		[2.13, 1.06, 0.49, "caisse"],
		[2.25, 0.98, 0.41, ""],
	]
	if fam == "cabine_diamond" or fam == "cabine_symphony":
		# Sigma : vitrage plus bas (photos de Méribel)
		cotes[9][3] = "vitre"
		cotes[10][3] = "cadre"
	for c in cotes:
		var a: float = c[1]
		var b: float = c[2]
		anneaux.append([-float(c[0]), a, b, minf(0.34, b * 0.55), c[3]])
	return anneaux


## Formes propres aux stations de la porte (caisse de 10 places, mise ensuite à la taille : echelle_places), d'après
## photos et fiches de constructeurs (POMA, Sigma ; documentation de travail hors du dépôt). Cotes ESTIMÉES sur photos,
## même enveloppe que l'Omega (2,46 × 1,68 × 2,25 m) pour garder plancher, quai, porte et banquettes ; rayon d'angle
## limité aux portes (la baie est prise sur le pan droit de la face X+). Teintes neutres, sans marque.
##   Diamond (Sigma, depuis 2003) : coque à facettes (angles coupés en pans droits), flancs presque droits, vitrage
##     panoramique jusqu'à 0,6 m du plancher, toit plat débordant, caisse gris anthracite.
##   Symphony (Sigma, années 1990-2000) : coque ronde et bombée (ventre plus large que le toit et le fond), toit en
##     dôme clair, grandes vitres galbées, bas de caisse clair qui se resserre en coupelle.
##   Ancienne (années 1970-1990, toutes marques : Poma, Montaz Mautino, Gimar, Agudio…) : caisse anguleuse, flancs
##     droits, petits angles, toit plat clair à rebord, bandeau de vitres plus étroit, bas de caisse coloré.
static func _cotes_propres(fam: String) -> Array:
	match fam:
		"cabine_sigma_diamond":
			return [
				# d,    a,    b,    r,    bande
				[0.00, 1.02, 0.62, 0.20, "toit"],
				[0.07, 1.14, 0.74, 0.24, "toit"],
				[0.11, 1.12, 0.72, 0.24, "cadre"],
				[0.19, 1.13, 0.74, 0.26, "vitre"],
				[0.80, 1.19, 0.81, 0.30, "vitre"],
				[1.52, 1.23, 0.84, 0.32, "cadre"],
				[1.60, 1.23, 0.84, 0.32, "caisse"],
				[1.92, 1.17, 0.77, 0.30, "caisse"],
				[2.12, 1.06, 0.63, 0.24, "caisse"],
				[2.25, 0.94, 0.50, 0.18, ""],
			]
		"cabine_sigma_symphony":
			return [
				[0.00, 0.74, 0.38, 0.30, "toit"],
				[0.06, 0.92, 0.52, 0.34, "toit"],
				[0.13, 1.03, 0.63, 0.34, "cadre"],
				[0.19, 1.09, 0.69, 0.34, "vitre"],
				[0.50, 1.19, 0.79, 0.34, "vitre"],
				[0.95, 1.25, 0.86, 0.36, "vitre"],
				[1.30, 1.24, 0.85, 0.36, "cadre"],
				[1.36, 1.23, 0.84, 0.36, "liseré"],
				[1.42, 1.22, 0.83, 0.36, "caisse"],
				[1.75, 1.19, 0.79, 0.34, "caisse"],
				[2.00, 1.13, 0.70, 0.32, "caisse"],
				[2.17, 1.04, 0.56, 0.30, "caisse"],
				[2.25, 0.88, 0.44, 0.28, ""],
			]
		_:
			return [
				[0.00, 1.10, 0.74, 0.06, "toit"],
				[0.06, 1.20, 0.84, 0.08, "toit"],
				[0.14, 1.18, 0.82, 0.08, "cadre"],          # (numéros blancs sur le bandeau sombre)
				[0.24, 1.18, 0.82, 0.08, "cadre"],
				[0.30, 1.18, 0.82, 0.08, "vitre"],
				[1.12, 1.18, 0.82, 0.08, "cadre"],
				[1.18, 1.18, 0.82, 0.08, "caisse"],
				[2.02, 1.18, 0.82, 0.08, "caisse"],
				[2.15, 1.12, 0.76, 0.07, "caisse"],
				[2.25, 1.02, 0.66, 0.06, ""],
			]


## Points du contour (rectangle à coins arrondis), toujours dans le même
## ordre : [point, côté X+ ?, abscisse réduite s sur le côté X+ (−1…1),
## arête (milieu d'un angle) ?].
## `pans` : coins coupés en un pan droit (bouts à trois pans) au lieu d'un arc, mêmes points.
static func _contour(a: float, b: float, r: float, pans: bool = false) -> Array:
	var out: Array = []
	# subdivisions fines aux bords de la baie de porte (s = ±0,75) et au
	# milieu (jonction des vantaux)
	var cotes: Array = [-1.0, -0.86, -0.75, -0.70, -0.40, -0.28, -0.23, -0.06, 0.0, 0.06, 0.23, 0.28, 0.40, 0.70, 0.75, 0.86]
	var nc: int = 8
	var ca: Array = [[1.0, 1.0, 0.0], [-1.0, 1.0, PI * 0.5], [-1.0, -1.0, PI], [1.0, -1.0, PI * 1.5]]
	for c in range(4):
		for sv in cotes:
			var p: Vector3
			match c:
				0:
					p = Vector3(a, 0, sv * (b - r))
				1:
					p = Vector3(-sv * (a - r), 0, b)
				2:
					p = Vector3(-a, 0, -sv * (b - r))
				3:
					p = Vector3(sv * (a - r), 0, -b)
			out.append([p, c == 0, sv, false, c == 2])
		var cx: float = ca[c][0] * (a - r)
		var cz: float = ca[c][1] * (b - r)
		var th0: float = ca[c][2]
		for k in range(nc):
			var th: float = th0 + PI * 0.5 * float(k) / nc
			var q: Vector3 = Vector3(cx + r * cos(th), 0, cz + r * sin(th))
			if pans:
				var q0: Vector3 = Vector3(cx + r * cos(th0), 0, cz + r * sin(th0))
				var q1: Vector3 = Vector3(cx + r * cos(th0 + PI * 0.5), 0, cz + r * sin(th0 + PI * 0.5))
				q = q0.lerp(q1, float(k) / nc)
			out.append([q, false, 0.0, k == 3 or k == 4, false])
	return out


static var _cache_cabines: Dictionary = {}

## Cabine ronde d'un va-et-vient (livrée suivie de « /ronde ») : caisse presque circulaire au diamètre de la voie des
## quais (3,04 m), deux portes face à face, qui fait un tour sur elle-même pendant le trajet (tourner_caisse).
const SUFFIXE_BAS: String = "/bas"
const SUFFIXE_RONDE: String = "/ronde"
const R_RONDE: float = 1.52
const PLAT_RONDE: float = 0.45               # demi-largeur du pan droit qui porte une porte


static func est_ronde(teinte_: String) -> bool:
	return teinte_.ends_with(SUFFIXE_RONDE)


## Caisse à bouts inclinés (livrée suivie de « /trapeze », d'après photos de profil) : toit plus court que la ceinture,
## vitrage du toit à la ceinture, bas rentré, arêtes des bouts et filet bas à la couleur du liseré, sans meneaux
## rapportés ni garde-corps de toit.
const SUFFIXE_TRAPEZE: String = "/trapeze"


static func est_trapeze(teinte_: String) -> bool:
	return teinte_.ends_with(SUFFIXE_TRAPEZE)


## Caisse de l'Aiguille du Midi d'après le modèle 3D fourni (livrée trapèze, modèle présent dans res://modeles_prives/).
static func caisse_midi_modele(teinte_: String) -> bool:
	return est_trapeze(teinte_) and Modeles3D.existe("cabine_midi")


## Demi-largeur hors tout de la caisse d'un téléphérique (en travers de la voie, côtés des portes). Aiguille du Midi
## d'après le modèle : 1,31 m (modèle à l'échelle 0,40 en largeur, 2,62 m hors tout : bout de cabine mesuré sur
## photo, largeur / hauteur jusqu'au bandeau rouge 1,04-1,08, soit 2,3-2,75 m, ESTIMÉ) ; caisse dessinée : 1,52 m.
const DEMI_LARGEUR_TPH: float = 1.52
const DEMI_LARGEUR_MIDI: float = 1.31
## Vantaux du modèle de l'Aiguille du Midi : déboîtés de 4 cm vers l'extérieur avant de glisser (rail de la baie :
## 2,3 cm devant le dos du vantail fermé dans le complet, 3,2 cm dans le léger).
const PORTE_MIDI_DEBOITE: float = 0.04


static func demi_largeur_tph(teinte_: String) -> float:
	if CabineAiguilleRouge.est(teinte_):
		return CabineAiguilleRouge.DEMI_LARGEUR
	if CabineMonoporteur.forme(teinte_) != "":
		return DEMI_LARGEUR_TPH * CabineMonoporteur.echelle(teinte_).x
	return DEMI_LARGEUR_MIDI if caisse_midi_modele(teinte_) else DEMI_LARGEUR_TPH


var _caisse_tph: Node3D = null
## Altitudes peintes en bout de caisse (CabineMonoporteur) : [aval, amont], ou vide.
var mono_altitudes: Array = []
## Chariot à un porteur : "rouge" (châssis rouge, galets nus) ou "" (châssis gris, galets garnis d'orange).
var style_chariot: String = ""
## Chariot sur un seul porteur (Telepherique.porteur_unique) : les deux rangées de galets n'en font qu'une, dans l'axe.
var porteur_unique: bool = false
## Téléphérique de service (ligne de trois ou quatre places, Telepherique.places_cabine) : petite nacelle technique
## au lieu d'une grande cabine (retour d'utilisateur du 14/12/2026, ligne de service sous le 1er tronçon de
## l'Aiguille du Midi : « c'est un petit téléphérique avec une nacelle technique, pas un énorme truc »).
var nacelle_service: bool = false
## Cabine à deux niveaux (CabineDeuxEtages ; réglage de ligne « cabine » : "deux_etages") : un second niveau sous la
## caisse, chariot allongé. `niveau_joueur` : niveau où le skieur est à bord (0 : bas, 1 : haut).
var deux_etages: bool = false
var niveau_joueur: int = 0


func _a_deux_etages() -> bool:
	return deux_etages and famille == "cabine_tph" and not nacelle_service and style_tph != "fornet" \
		and not est_ronde(teinte) and not est_trapeze(teinte)


## Le skieur qui marche à la hauteur `y` (repère du véhicule) : son niveau, pour place_assise (sans effet sur une
## cabine à un niveau).
func choisir_niveau(y: float) -> void:
	if _a_deux_etages():
		niveau_joueur = CabineDeuxEtages.niveau_de(y)


## Tourne la caisse (pas le chariot ni la suspente) de `angle` radians autour de la verticale.
func tourner_caisse(angle: float) -> void:
	if _caisse_tph != null and is_instance_valid(_caisse_tph):
		_caisse_tph.rotation.y = angle


## Livrée propre à la ligne, donnée par la station : teinte « #caisse#liseré#toit » (trois couleurs en hexadécimal,
## les deux dernières facultatives : le liseré et le toit gardent alors ceux de la famille). Couleur de la pièce
## `nom`, ou null si la teinte n'est pas une livrée ou ne dit rien de cette pièce.
static func couleur_livree(teinte_: String, nom: String) -> Variant:
	if not teinte_.begins_with("#"):
		return null
	var rang: int = ["caisse", "liseré", "toit", "cadre"].find(nom)
	var parts: PackedStringArray = teinte_.get_slice("/", 0).substr(1).split("#")
	if rang < 0 or rang >= parts.size() or parts[rang].length() != 6 or not parts[rang].is_valid_hex_number():
		return null
	return Color.html(parts[rang])


## Couleurs : caisse (bas), cadre (pourtour noir), toit, liseré.
static func _mat_cabine(nom: String, fam: String, teinte_: String = "") -> Material:
	var cle: String = nom + "|" + fam + "|" + teinte_
	_caches_verrou.lock()
	var deja: Material = _cache_cabines.get(cle)
	_caches_verrou.unlock()
	if deja != null:
		return deja
	var base: String = nom
	match nom:
		"caisse":
			base = {"cabine_diamond": "cabine_noire", "cabine_symphony": "cabine_blanche", "cabine_3s": "cabine_blanche", "cabine_tph": "cabine_blanche",
				"cabine_sigma_diamond": "peinture_anthracite", "cabine_sigma_symphony": "cabine_blanche"}.get(fam, "cabine_rouge")
		"jupe":
			base = "blanc_plaque"                # tôle perforée de la jupe
		"liseré":
			base = {"cabine_diamond": "acier", "cabine_symphony": "cabine_bleue", "cabine_3s": "cabine_noire", "cabine_tph": "cabine_bleue",
				"cabine_sigma_diamond": "acier", "cabine_sigma_symphony": "peinture_gris", "cabine_ancienne": "cabine_blanche"}.get(fam, "cabine_rouge")
		"toit":
			base = "cabine_blanche" if fam in ["cabine_tph", "cabine_3s", "cabine_sigma_symphony", "cabine_ancienne"] else "cabine_noire"
		"cadre":
			base = "cabine_noire"
		"vitre":
			base = {"cabine_tph": "vitre_bleue", "cabine_3s": "vitre_bleu_clair", "cabine_ancienne": "vitre"}.get(fam, "vitre_teintee")
	if nom == "vitre" and fam == "cabine_tph" and teinte_.begins_with("#"):
		base = "vitre_teintee"                   # (livrée propre : vitrage sombre des cabines récentes, d'après photos)
	if teinte_ == "noire" and (nom == "caisse" or nom == "liseré" or nom == "toit"):
		base = "cabine_noire"
	elif teinte_ == "gris" and nom == "liseré":
		base = "cabine_noire"
	var m: Material = RemonteeKit.mat(base)
	if nom != "vitre":
		# double face : on voit l'intérieur de la caisse à travers les vitres
		var regl: Dictionary = {"cull_mode": BaseMaterial3D.CULL_DISABLED}
		var propre: Variant = couleur_livree(teinte_, nom)
		if propre != null:
			regl["albedo_color"] = propre
		if teinte_ == "gris" and (nom == "caisse" or nom == "toit"):
			# gris métal (photos de Tovière et des Brévières)
			regl["albedo_color"] = Color(0.60, 0.62, 0.64)
			regl["metallic"] = 0.75
			regl["roughness"] = 0.30
		m = FilPrincipal.copie(m, regl)
	# (deux fils l'ont fabriqué à la fois : le premier rangé sert à tous)
	_caches_verrou.lock()
	if not _cache_cabines.has(cle):
		_cache_cabines[cle] = m
	var res: Material = _cache_cabines[cle]
	_caches_verrou.unlock()
	return res


## Maillages (partagés par famille) de la caisse, de son vitrage et des deux
## vantaux : surfaces lissées par anneaux, bande par bande.
static func _maillage_cabine(fam: String, teinte_: String = "") -> Dictionary:
	var cle_m: String = fam + "#" + teinte_
	_caches_verrou.lock()
	var deja: Dictionary = _cache_cabines.get(cle_m, {})
	_caches_verrou.unlock()
	if not deja.is_empty():
		return deja
	var prof: Array = _profil_cabine(fam)
	var H: float = _h_cab(fam)
	var y_haut_porte: float = -0.19 if fam != "cabine_3s" else -0.15
	var y_bas_porte: float = -H + 0.12
	var anneaux: Array = []
	var pans: bool = teinte_ == PANS_FORNET
	var ronde: bool = fam == "cabine_tph" and est_ronde(teinte_)
	var s_porte: float = 0.86 if ronde else _s_porte(fam)
	if ronde:
		# (d'après photos : toit clair à bord arrondi, vitrage sombre du plancher au toit, fond en coupelle claire)
		prof = []
		for c in [[0.00, 0.90, "toit"], [0.05, 1.28, "toit"], [0.14, 1.46, "caisse"], [0.20, 1.51, "cadre"],
				[0.26, 1.52, "vitre"], [2.02, 1.52, "cadre"], [2.08, 1.51, "caisse"], [2.30, 1.40, "caisse"],
				[2.48, 1.20, "caisse"], [2.62, 0.92, "caisse"], [2.70, 0.60, ""]]:
			prof.append([-float(c[0]), c[1], c[1], 0.0, c[2]])
	var monop: bool = fam == "cabine_tph" and CabineMonoporteur.forme(teinte_) != ""
	if monop:
		prof = CabineMonoporteur.profil(CabineMonoporteur.forme(teinte_))
		if CabineSancy.est(CabineMonoporteur.forme(teinte_)):
			s_porte = CabineSancy.S_PORTE[CabineMonoporteur.forme(teinte_)]
			y_haut_porte = -0.13               # (la vitre du vantail s'ouvre avec lui : elle restait en place)
	if teinte_.ends_with(SUFFIXE_BAS) and not fam.begins_with("cabine_tph") and fam != "cabine_3s":
		# liseré en bas de caisse (« /bas » ; Omega III du Panoramic, photos) : le haut prend la couleur du toit
		for r in prof:
			if String(r[4]) == "liseré":
				r[4] = "toit"
			elif String(r[4]) == "caisse" and -float(r[0]) >= 1.80 and -float(r[0]) < 2.10:
				r[4] = "liseré"
	var trapeze: bool = fam == "cabine_tph" and est_trapeze(teinte_)
	if trapeze:
		prof = []
		for c in [[0.00, 1.42, 2.34, 0.12, "toit"], [0.08, 1.50, 2.42, 0.16, "toit"], [0.22, 1.52, 2.46, 0.16, "cadre"],
				[0.27, 1.52, 2.47, 0.16, "vitre"], [1.80, 1.52, 2.80, 0.16, "cadre"], [1.86, 1.52, 2.80, 0.16, "caisse"],
				[2.30, 1.51, 2.74, 0.16, "liseré"], [2.37, 1.50, 2.72, 0.16, "caisse"], [2.62, 1.40, 2.50, 0.14, "caisse"],
				[2.70, 1.30, 2.40, 0.12, ""]]:
			prof.append([-float(c[0]), c[1], c[2], c[3], c[4]])
	for r in prof:
		if ronde:
			# (pans droits gardés aux portes, qui doivent longer le quai)
			var rr: float = R_RONDE * float(r[1]) / 1.52
			anneaux.append(_contour(rr, rr, maxf(rr - PLAT_RONDE, 0.05)))
			continue
		anneaux.append(_contour(r[1], r[2], r[3] + (R_PANS_FORNET if pans else 0.0), pans or fam == "cabine_sigma_diamond"))
	var n: int = anneaux[0].size()
	var st: Dictionary = {}
	var st_porte: Dictionary = {1.0: {}, -1.0: {}}
	var quad = func(dico: Dictionary, mat: String, q: Array, dx: float) -> void:
		if not dico.has(mat):
			var s0: SurfaceTool = SurfaceTool.new()
			s0.begin(Mesh.PRIMITIVE_TRIANGLES)
			s0.set_smooth_group(0)
			dico[mat] = s0
		var s1: SurfaceTool = dico[mat]
		var d: Vector3 = Vector3(dx, 0, 0)
		for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			s1.add_vertex(v + d)
	# le fond est redécoupé : anneau supplémentaire au plancher pour la porte
	for i in range(prof.size() - 1):
		var mat_bande: String = prof[i][4]
		var y0: float = prof[i][0]
		var y1: float = prof[i + 1][0]
		for k in range(n):
			var k2: int = (k + 1) % n
			var a0: Array = anneaux[i][k]
			var a1: Array = anneaux[i][k2]
			var b0: Array = anneaux[i + 1][k]
			var b1: Array = anneaux[i + 1][k2]
			var q: Array = [(a0[0] as Vector3) + Vector3(0, y0, 0), (b0[0] as Vector3) + Vector3(0, y1, 0),
				(b1[0] as Vector3) + Vector3(0, y1, 0), (a1[0] as Vector3) + Vector3(0, y0, 0)]
			var mat: String = mat_bande
			# arêtes verticales : le cadre fait le tour de la caisse
			if mat == "vitre" and a0[3] and a1[3]:
				mat = "liseré" if trapeze else "cadre"
			# baie de porte : face X+ (en œuf), |s| < 0,75, du plancher au haut des vitres
			var s_mid: float = (float(a0[2]) + float(a1[2])) * 0.5
			var dans_baie: bool = a0[1] and a1[1] and absf(s_mid) < s_porte and y0 <= y_haut_porte + 0.001 \
				and y1 >= y_bas_porte - 0.001
			# téléphériques : la même baie sur la face X− (retour d'utilisateur du 16/11/2026 : « il faut que les portes
			# des TPH s'ouvrent des deux côtés ») ; ses vantaux sont ceux de la face X+, en miroir
			if fam == "cabine_tph" and a0[4] and a1[4] and absf(s_mid) < s_porte and y0 <= y_haut_porte + 0.001 \
					and y1 >= y_bas_porte - 0.001:
				continue
			if dans_baie:
				var cote: float = 1.0 if s_mid > 0.0 else -1.0
				var mp: String = "vitre" if y1 > -H + 0.45 else "cadre"
				if fam == "cabine_ancienne":
					# (vantaux à vitre haute et panneau bas à la couleur de la caisse, sous le bandeau de vitres)
					mp = "vitre" if y1 > -1.13 else "caisse"
				elif monop and mat_bande in ["caisse", "liseré", "vitre"]:
					mp = mat_bande                  # (vantail à la couleur de la caisse sous les vitres, photos)
				# montants des vantaux : bords de la baie et jonction centrale
				if absf(s_mid) > s_porte - 0.05 or absf(s_mid) < 0.06:
					mp = "cadre"
				quad.call(st_porte[cote], mp, q, 0.03)
				continue
			quad.call(st, mat, q, 0.0)
	# fond et toit fermés en éventail
	for bout in [[0, 1.0, "toit"], [prof.size() - 1, -1.0, "caisse"]]:
		var i3: int = bout[0]
		var y3: float = prof[i3][0]
		var c: Vector3 = Vector3(0, y3 + 0.03 * float(bout[1]), 0)
		for k in range(n):
			var p0: Vector3 = (anneaux[i3][k][0] as Vector3) + Vector3(0, y3, 0)
			var p1: Vector3 = (anneaux[i3][(k + 1) % n][0] as Vector3) + Vector3(0, y3, 0)
			quad.call(st, bout[2], [p0, p0.lerp(c, 0.5), c, p1] if bout[1] > 0.0 else [p0, p1, c, p0.lerp(c, 0.5)], 0.0)
	var res: Dictionary = {}
	res["coque"] = _assembler(st, fam, false, teinte_)
	res["vitres"] = _assembler(st, fam, true, teinte_)
	res["porte_coque_p"] = _assembler(st_porte[1.0], fam, false, teinte_)
	res["porte_vitre_p"] = _assembler(st_porte[1.0], fam, true, teinte_)
	res["porte_coque_m"] = _assembler(st_porte[-1.0], fam, false, teinte_)
	res["porte_vitre_m"] = _assembler(st_porte[-1.0], fam, true, teinte_)
	_caches_verrou.lock()
	if not _cache_cabines.has(cle_m):
		_cache_cabines[cle_m] = res
	res = _cache_cabines[cle_m]
	_caches_verrou.unlock()
	return res


static func _assembler(dico: Dictionary, fam: String, vitres: bool, teinte_: String = "") -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	for mat in dico.keys():
		if (mat == "vitre") != vitres:
			continue
		var s: SurfaceTool = dico[mat]
		var copie: SurfaceTool = SurfaceTool.new()
		copie.create_from_arrays(s.commit_to_arrays())
		copie.set_smooth_group(0)
		copie.index()
		copie.generate_normals()
		MeshMerge.valider(copie, mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_cabine(mat, fam, teinte_))
	return mesh


## Skis du passager au porte-skis (cabines) : affichés sur le premier vantail ; œuf du kit : deux paires par bac, selon
## le nombre de skieurs à bord (passagers dessinés et joueur).
var _skis_joueur: bool = false


func porte_skis(oui: bool) -> void:
	_skis_joueur = oui
	_maj_skis_ranges()


func _maj_skis_ranges() -> void:
	if skis_fentes != null:
		CabineModerne.maj_skis(self)
		return
	var bacs: bool = cabine and oeuf_complet()
	var n: int = (_pax_n if bacs else 0) + (1 if _skis_joueur else 0)
	for k in range(_skis_ranges.size()):
		(_skis_ranges[k] as Node3D).visible = n > 2 * k if bacs else _skis_joueur and k == 0


func portes(t: float) -> void:
	if t == _etat_anim[3]:
		return
	_etat_anim[3] = t
	# vantaux déboîtés puis coulissés ; levier de commande et sa tige (CommandesGare, « mécanismes réels »)
	for p in _portes:
		CommandesGare.poser_vantail(p[0] as Node3D, p[1] as Vector3, p[2] as Vector3, t)
		if (p[0] as Node3D).has_meta("oeuf_sz"):
			# (œuf : demi-coque qui pivote sur sa charnière, de son côté)
			(p[0] as Node3D).rotation.y = -float((p[0] as Node3D).get_meta("oeuf_sz")) * _angle_coque(t)
	for c in _commandes:
		var n: Node3D = c
		match String(n.get_meta("cmd", "")):
			"portes_rz":
				n.rotation.z = CommandesGare.angle_portes(t)
			"portes_rx":
				n.rotation.x = -CabineModerne.angle_levier(t)
			"oeuf_levier":
				n.rotation.z = PI * 0.5 + OEUF_LEVIER_A * clampf(t, 0.0, 1.0)
			"oeuf_bielle":
				_poser_bielle(n, t)


# --- téléskis ----------------------------------------------------------------------

var marche_loin: Vector3 = Vector3.ZERO      # m/s, au loin : marche du câble entre deux poses (LigneRemontee._etape_gdscript)
var z_tendue: Vector3 = Vector3.ZERO         # axe Z du véhicule + direction du skieur quand la perche a été tendue (PercheMeca.tendre_au_loin)
var _corde: Node3D               # enrouleur : corde et perche (s'étirent en montée)
## TKD : allongement maxi de la perche télescopique (ressort freiné + tube coulissant), en multiple de sa
## longueur au repos (3,25 m) : 5 m, un seul coulissant (perches Poma ; photo du Chardonnet : ~4,2 m tirée sous
## un câble à ~4,3 m). Le câble des TKD reste donc à 3,5-5,4 m de la trace (LigneRemontee.H_TKD, PLAFOND_TKD,
## pylônes intercalés) ; avant, il montait à 9 m et la perche à 10,4 m (17/11/2026).
## Depuis le relief LiDAR (25/11), le câble repasse par endroits à 6-10 m au-dessus des hanches (creux du terrain
## entre deux pylônes : Combe Folle 9,9 m vers d = 68, Chardonnet 8,6 m vers d = 782) et la perche, bloquée à 5 m,
## quittait le skieur (retour d'utilisateur du 27/11/2026, PWA) : 10,5 m tirée, le temps de recaler ces portées.
## Recalées le 28/11/2026 (la ligne prenait le relief à 25 m sur la trace, des bosses fantômes de 3 à 5 m : pylônes
## relevés à 6,5 m) : câble à 5 m au plus des hanches, 6,1 m à deux sorties de gare (Combe Folle, Col du Palet) ;
## perche de 5,75 m tirée (fût, tube et piston emboîtés), 5,97 m ressort étiré.
const PERCHE_TKD_MAX: float = 5.75 / 3.25
var _perche_tige: Node3D


## Perche de téléski. Enrouleur (TKE) : boîtier à tambour serré sur le câble,
## corde qui se déroule jusqu'au skieur, perche à rondelle (ou barre en T
## biplace). Débrayable (TKD) : douille auto-coinçante sur le câble, perche
## rigide télescopique à assiette.
func _perche() -> void:
	if famille == "perche_debrayable":
		_suspente_tkd()
		return
	# enrouleur (PercheDessin, d'après photos) : pince et manchon à la pente du câble (« Pince », comme les pinces des
	# sièges : inclinaison) ; le bras en C, son boîtier et la corde tournent d'un bloc sur l'axe de la pince : tirés,
	# ils s'inclinent vers le skieur (vidéo du Montet : corde et perche en biais, archet sous les fesses)
	var pi_: Node3D = Node3D.new()
	pi_.name = "Pince"
	add_child(pi_)
	PercheDessin.tke_pince(pi_)
	_bras = Node3D.new()
	_bras.name = "Bras"
	add_child(_bras)
	PercheDessin.tke_bras(_bras)
	_corde = Node3D.new()
	_corde.name = "Corde"
	_corde.position = Vector3(0, PercheDessin.TKE_Y_GOULOTTE + 0.05, 0)
	_bras.add_child(_corde)
	RemonteeKit.barre(_corde, Vector3.ZERO, Vector3(0, -1.0, 0), 0.0055, "corde_brune", 6)
	_perche_tige = Node3D.new()
	_perche_tige.name = "Perche"
	_bras.add_child(_perche_tige)
	PercheDessin.tke_poignee(_perche_tige)
	if famille == "perche_tbar":
		RemonteeKit.barre(_perche_tige, Vector3(0, 0.02, 0), Vector3(0, -1.17, 0), 0.0175, "orange_perche", 8)
		# archet biplace (Montet) : barre cintrée en arc, le milieu plus bas
		# que les bouts (retour d'utilisateur, 25/10/2026 : « inverser la courbure de
		# l'archet »), garnie de caoutchouc là où l'on s'appuie
		var arc: PackedVector3Array = PackedVector3Array()
		for k in range(13):
			var u: float = lerpf(-1.0, 1.0, float(k) / 12.0)
			arc.append(Vector3(u * 0.52, -1.18 + 0.10 * u * u, 0))
		RemonteeKit.tube(_perche_tige, arc, 0.028, "noir_mat", 8)     # barre noire, manche orange (vidéo des Montets)
		for sx in [-1.0, 1.0]:
			var a: Vector3 = Vector3(sx * 0.20, -1.18 + 0.10 * 0.15, 0)
			var b: Vector3 = Vector3(sx * 0.50, -1.18 + 0.10 * 0.92, 0)
			RemonteeKit.barre(_perche_tige, a, b, 0.04, "caoutchouc", 10)
	else:
		# (d'une ligne à l'autre : tube orange, ou jaune ; rondelles noires et rouges mêlées)
		PercheDessin.tke_perche(_perche_tige, "jaune_perche" if absi(hash(livree)) % 3 == 0 else "orange_perche", numero % 2 == 0)
	deroule(0.0)


## Suspente Poma de TKD (retour d'utilisateur du 27/11/2026 : « reprends le design complet d'une perche : le système
## d'accroche sur le câble fait un beau truc, ensuite c'est un ressort, ensuite une perche télescopique pour s'adapter
## au terrain ») d'après la documentation Poma reprise par remontees-mecaniques.net (« le téléski à perches
## découplables », vue éclatée de l'attache et coupe du ressort freiné) — quatre éléments, de haut en bas :
##   1. l'ATTACHE débrayable : une DOUILLE enfilée sur le câble (alésage, bagues aux bouts), son SUPPORT qui part
##      vers l'extérieur de la boucle (côté où les guides des pylônes écartent la perche), le TÉTON (goujon) que les
##      rails de gare prennent pour débrayer, le LEVIER plat ajouré qui pend du support — sous la traction de la
##      perche il fait arc-bouter la douille sur le câble — et trois ANNEAUX en chaîne (souplesse) ;
##   2. le RESSORT FREINÉ : ressort hélicoïdal apparent, embouts en haut (goupille) et en bas (chape), deux tringles
##      et le frein en caoutchouc à mi-hauteur dedans ; il encaisse l'à-coup quand la canne est tirée à fond ;
##   3. la CANNE TÉLESCOPIQUE (amortisseur pneumatique) : tube gris, coulissant(s) qui en sortent, bout cintré ;
##   4. la SELLETTE (assiette) noire au bout.
const TKD_ATTACHE: float = 0.45                 # de l'axe du câble à l'articulation sous les anneaux
const TKD_X_ATTACHE: float = 0.15               # guides en U des gares : écart de la perche au câble
const TKD_X_LEVIER: float = 0.045               # levier à 0,22 m sous le câble (guides des pylônes)
const TKD_BASCULE: float = 0.12                 # douille coincée en biais sous la traction (jeu de 28 mm sur 64 mm : 0,17 au plus)
const TKD_RESSORT_ETIRE: float = 0.22           # allongement maxi du ressort freiné (butée des tringles)
var _ressort_tkd: Node3D = null                 # spires du ressort (étirées en y)
var _bas_tkd: Node3D = null                     # embout bas, canne et coulissants (descendent avec le ressort)
var _attache_tkd: Node3D = null                 # douille, support, levier, anneaux : pivotent autour du câble
var _levier_tkd: Node3D = null                  # levier, d'équerre avec la douille : l'attache est d'un seul tenant
var _anneaux_tkd: Node3D = null                 # maillons et embout du ressort : dans l'axe de la perche
var _oeil_tkd: Vector3 = Vector3.ZERO           # œil du levier, où s'accrochent les anneaux (repère du véhicule)
var ecart_tkd: float = 0.0
var _pente_tkd: float = 0.0
var serrage_tkd: float = 0.0                    # 0 : douille droite sur le câble ; 1 : arc-boutée (skieur tiré)


## Au droit de la roue (attache tournée à fond), inclinaison la plus petite de la perche : elle passe devant la traverse
## des guides, à 1,1 m sous le câble et GUIDE_TKD_X1 dehors (4 cm de rayons). −INF ailleurs : rien ne la touche.
func butee_guide() -> float:
	if ecart_tkd < 0.9 * LigneRemontee.GUIDE_TKD_E or _bras == null:
		return -INF
	return atan((LigneRemontee.GUIDE_TKD_X1 + 0.04 - _bras.position.x) / (1.1 + _bras.position.y))


## Attache d'un seul tenant (30/12/2026, demande d'utilisateur : « entre la pièce qui s'accroche au câble et celle qui
## repart vers le bas il y a toujours un angle droit, ça s'articule sur les anneaux juste après » ; photos du téléski de la
## Dore 1 : le levier garde son angle avec le câble quand la perche penche) : douille à la pente du câble, levier d'équerre,
## arc-boutée par la traction, tournée autour du câble par les guides ou par l'effort (rouler_attache). La perche (_bras)
## s'articule sur les anneaux, à l'œil du levier. Avant, le levier suivait la perche.
func poser_attache_tkd() -> void:
	if _levier_tkd == null:
		return
	var r: float = ecart_tkd + roulis_tkd * (1.0 - clampf(ecart_tkd / LigneRemontee.GUIDE_TKD_E, 0.0, 1.0))
	_attache_tkd.basis = Basis(Vector3.RIGHT, _pente_tkd) * Basis(Vector3.BACK, r) * Basis(Vector3.RIGHT, -TKD_BASCULE * serrage_tkd)
	_levier_tkd.transform = Transform3D(_attache_tkd.basis, _attache_tkd.basis * PercheDessin.TKD_TOURILLON)
	_oeil_tkd = _levier_tkd.transform * PercheDessin.TKD_LEVIER_BOUT
	_bras.position = _oeil_tkd + _bras.basis * (Vector3.DOWN * PercheDessin.TKD_MAILLONS)
	_anneaux_tkd.transform = _bras.transform


## Douille autour du câble : l'effort de la perche ramène l'œil du levier dans son plan ; le frottement de l'alésage sur
## le câble la retient en deçà de ROULIS_JEU, plus fort quand la traction la coince (ESTIMÉ, comme TAU).
const ROULIS_TAU: float = 0.15
const ROULIS_JEU: Vector2 = Vector2(0.01, 0.05)          # rad : perche vide, douille arc-boutée
const ROULIS_MAX: float = 0.5
var roulis_tkd: float = 0.0


func rouler_attache(dt: float, libre: bool) -> void:
	if _levier_tkd == null:
		return
	var but: float = 0.0
	if libre:
		var d: Vector3 = Basis(Vector3.RIGHT, _pente_tkd).inverse() * (_bras.basis * Vector3.DOWN)
		but = clampf(atan2(d.x, maxf(-d.y, 0.2)), -ROULIS_MAX, ROULIS_MAX)
		var jeu: float = lerpf(ROULIS_JEU.x, ROULIS_JEU.y, serrage_tkd)
		but = roulis_tkd + signf(but - roulis_tkd) * maxf(absf(but - roulis_tkd) - jeu, 0.0)
	roulis_tkd += (but - roulis_tkd) * (1.0 - exp(-dt / ROULIS_TAU))


## Guides des pylônes (retour du 27/11/2026 : « les guides sont là pour écarter la perche de la poulie, pour
## l'instant elle les traverse ») : l'attache tourne autour du câble de `theta` (rad, vers l'extérieur X+) ;
## l'articulation de la perche suit, la perche reste dirigée vers le skieur (tendre_perche).
func ecarter_tkd(theta: float) -> void:
	if _attache_tkd == null or is_equal_approx(theta, ecart_tkd):
		return
	ecart_tkd = theta
	poser_attache_tkd()


## Balancement de la perche d'un TKD qui n'a pas de skieur (retour d'essai PC du 29/11/2026 : « respecte la physique
## de la perche qui descend : elle oscille sur elle-même après un pylône, et après avoir été écartée en haut pour
## passer la poulie ») : pendule rigide de PERCHE_L pendu à l'articulation, dans le plan perpendiculaire au câble
## (angle φ vers l'extérieur de la boucle, X+). Équilibre : l'inclinaison de la résultante pesanteur + centrifuge
## (`a_lat`, m/s², vers l'extérieur, dans le demi-tour d'une poulie) ; `air` : air relatif (repère horizontal du véhicule ; INF : à l'abri),
## traînée comme PercheMeca. φ'' = −ω²·sin(φ − φ_éq) − 2ζω·φ', ω² = 3g / 2L (tige pendue par un bout) : à la sortie d'un
## pylône ou d'une poulie, elle oscille (~3,1 s de période) et s'amortit.
## Guides de pylône (27/12/2026) : ils mènent le LEVIER de l'attache, pas la perche — son articulation s'écarte, le bas
## reste en arrière par inertie : φ' −= (3 / 2L)·cos φ·Δv, Δv la variation de vitesse en travers de l'articulation. Avant, la
## perche était posée D'UN COUP à l'angle du guide (1,5 m au bout en une image sur celles qui revenaient en balançant).
## Contacts (traverse des guides, `butee` ; tube du demi-tour, `plafond`), sans rebond : ramenée en CONTACT_TAU, à
## CONTACT_V au plus, accélération CONTACT_A au plus ; ce que le tube a poussé, il l'arrête aussi (choc mou : aucune énergie
## donnée au balancement).
const PERCHE_L: float = 3.6
const PERCHE_ZETA: float = 0.15               # ESTIMÉ : les mêmes anneaux que dans le plan du câble (ZETA_TKD_LONG ; 0,06 avant)
const CONTACT_TAU: float = 0.10               # s (ESTIMÉ)
const CONTACT_V: float = 0.8                  # rad/s (ESTIMÉ)
const CONTACT_A: float = 25.0                 # rad/s² (ESTIMÉ : ~90 m/s² au bout, choc d'un tube sur une perche de 15 kg)
var _phi_perche: float = 0.0
var _dphi_perche: float = 0.0
var _x_art: float = NAN                       # articulation en travers à l'image d'avant (m), et sa vitesse
var _vx_art: float = 0.0


var _pousse: bool = false                      # poussée par un tube


## Un pas de contact : vitesse voulue `voulu`, tube du côté opposé à `sens`.
func _contact(voulu: float, sens: float, h: float) -> void:
	if _pousse or _dphi_perche * sens < voulu * sens:
		_pousse = true
		_dphi_perche = move_toward(_dphi_perche, voulu, CONTACT_A * h)


## plafond : écart maximal vers l'extérieur (guides en U du demi-tour de la gare motrice : la perche s'y appuie).
func balancer_perche(dt: float, butee: float, a_lat: float, plafond: float = 1.2, air: Vector3 = Vector3.INF) -> void:
	if _bras == null or dt <= 0.0:
		return
	var w2: float = 3.0 * 9.81 / (2.0 * PERCHE_L)
	var w: float = sqrt(w2)
	var kv: float = PercheMeca.K_VENT * Meteo.rho(global_position.y) / PercheMeca.RHO_K_VENT if air.is_finite() else 0.0
	var n: int = clampi(int(ceil(dt / 0.01)), 1, 32)
	var h: float = dt / n
	# (marche de l'articulation étalée sur l'image)
	var vx: float = (_oeil_tkd.x - _x_art) / dt if not is_nan(_x_art) else 0.0
	var dv: float = 1.5 / PERCHE_L * (vx - _vx_art) / n
	_x_art = _oeil_tkd.x
	_vx_art = vx
	for k in range(n):
		_dphi_perche -= dv * cos(_phi_perche)
		var a_x: float = a_lat
		if kv > 0.0:
			var u: Vector2 = Vector2(air.x - PercheMeca.R_AIR * PERCHE_L * cos(_phi_perche) * _dphi_perche, air.z)
			a_x += u.x * u.length() * kv
		_dphi_perche += (-w2 * sin(_phi_perche - atan(a_x / 9.81)) - 2.0 * PERCHE_ZETA * w * _dphi_perche) * h
		if _phi_perche < butee:
			_contact(minf((butee - _phi_perche) / CONTACT_TAU, CONTACT_V), 1.0, h)
		elif _phi_perche > plafond:
			_contact(maxf((plafond - _phi_perche) / CONTACT_TAU, -CONTACT_V), -1.0, h)
		else:
			_pousse = false
		_phi_perche += _dphi_perche * h
	_phi_perche = clampf(_phi_perche, -1.2, 1.2)
	_bras.basis = Basis(Vector3.BACK, _phi_perche)
	poser_attache_tkd()


func _suspente_tkd() -> void:
	# (l'attache entière pivote autour du câble quand les guides des pylônes l'écartent : ecarter_tkd)
	var att: Node3D = Node3D.new()
	att.name = "Attache"
	add_child(att)
	_attache_tkd = att
	# 1. ATTACHE (PercheDessin, d'après photos) : douille et col de cygne sur le câble, levier d'équerre ; anneaux à part
	PercheDessin.tkd_douille(att)
	_levier_tkd = Node3D.new()
	_levier_tkd.name = "LevierTkd"
	add_child(_levier_tkd)
	PercheDessin.tkd_levier(_levier_tkd)
	_bras = Node3D.new()
	_bras.name = "Bras"
	add_child(_bras)
	_anneaux_tkd = Node3D.new()
	_anneaux_tkd.name = "AnneauxTkd"
	add_child(_anneaux_tkd)
	PercheDessin.tkd_anneaux(_anneaux_tkd)
	poser_attache_tkd()
	_perche_tige = Node3D.new()
	_perche_tige.name = "Perche"
	_bras.add_child(_perche_tige)
	# 2. ressort freiné : embout haut (goupille), spires jointives brunes
	RemonteeKit.cylindre(_anneaux_tkd, 0.016, 0.016, 0.07, Transform3D(Basis.IDENTITY, Vector3(0, -0.035, 0)), "galva", 8)
	RemonteeKit.cylindre(_anneaux_tkd, 0.006, 0.006, 0.05, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, -0.02, 0)), "acier_noir", 6)
	var l_sp: float = TKD_BOITIER - 0.14
	_ressort_tkd = Node3D.new()
	_ressort_tkd.name = "RessortFreine"
	_ressort_tkd.position = Vector3(0, -0.07, 0)
	_perche_tige.add_child(_ressort_tkd)
	PercheDessin.tkd_ressort(_ressort_tkd, l_sp)
	_bas_tkd = Node3D.new()
	_bas_tkd.name = "BasPerche"
	_perche_tige.add_child(_bas_tkd)
	# embout bas en chape, axe et goupille fendue
	RemonteeKit.cylindre(_bas_tkd, 0.016, 0.016, 0.07, Transform3D(Basis.IDENTITY, Vector3(0, -TKD_BOITIER + 0.035, 0)), "galva", 8)
	RemonteeKit.cylindre(_bas_tkd, 0.007, 0.007, 0.05, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, -TKD_BOITIER + 0.012, 0)), "acier", 6)
	# 3. canne télescopique, d'après la coupe Poma et les photos (remontees-mecaniques.net, tk3 / tk6 ; retour d'essai
	# PC du 29/11/2026 : « le fût et le piston de la perche, c'est l'inverse : ça sort par le haut et pas par le bas, et
	# il y a un arrondi de la perche en bas avant la pièce ronde ») : le FÛT gris, le plus gros, est EN BAS, côté
	# skieur, et porte la crosse et l'assiette ; de son haut sortent le tube intermédiaire puis la TIGE fine, pendue au
	# ressort. Éléments à plat sous _bas_tkd, posés par _telescoper (rentrés, leur bas reste dans le fût).
	_coulisses.clear()
	var n: int = nb_coulisses_tkd()
	for k in range(n + 1):
		var c := Node3D.new()
		c.name = "Fut" if k == 0 else ("Tige" if k == n else "Coulisse%d" % k)
		_bas_tkd.add_child(c)
		var lk: float = TKD_FUT if k == 0 else longueur_coulisse_tkd(k - 1)
		var r: float = 0.025 if k == 0 else maxf(0.019 - 0.0045 * float(k - 1), 0.010)
		RemonteeKit.barre(c, Vector3(0, 0, 0), Vector3(0, -lk, 0), r, "galva" if k < n else "acier", 10 if k == 0 else 8)
		# bague noire de guidage au haut de chaque logement (fût, tubes)
		if k < n:
			RemonteeKit.cylindre(c, r + 0.005, r + 0.005, 0.045, Transform3D(Basis.IDENTITY, Vector3(0, -0.0225, 0)), "noir_mat", 10)
		else:
			# embout haut de la tige dans la chape du ressort
			RemonteeKit.cylindre(c, r + 0.003, r + 0.003, 0.04, Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), "galva", 8)
		_coulisses.append(c)
	# 4. crosse en S sous le fût (le bas se déporte d'environ un diamètre d'assiette vers le skieur, +Z) et sellette
	# noire horizontale au bout d'un court segment vertical
	_assiette = Node3D.new()
	_assiette.name = "Assiette"
	_bas_tkd.add_child(_assiette)
	var cint: PackedVector3Array = PackedVector3Array()
	for k2 in range(13):
		var t2: float = float(k2) / 12.0
		var dz: float = TKD_DEPORT * (0.5 - 0.5 * cos(PI * t2))
		cint.append(Vector3(0, TKD_CROSSE - TKD_CROSSE * t2, dz))
	RemonteeKit.tube(_assiette, cint, 0.022, "galva", 8)
	RemonteeKit.cylindre(_assiette, 0.10, 0.09, 0.045, Transform3D(Basis.IDENTITY, Vector3(0, -0.02, TKD_DEPORT)), "noir_mat", 20)
	RemonteeKit.cylindre(_assiette, 0.028, 0.028, 0.03, Transform3D(Basis.IDENTITY, Vector3(0, 0.012, TKD_DEPORT)), "acier_noir", 10)
	_telescoper(TKD_REPOS)


## Enrouleur : 0 = corde rentrée (perche contre le boîtier), 1 = déroulée
## (skieur tracté, perche ~4 m sous le câble).
## Perche tirée jusqu'à `d` m sous la pince (rondelle ou barre au niveau
## des hanches du skieur tracté) ; d = 0 : perche au repos.
func longueur_perche(d: float) -> void:
	if _perche_tige == null:
		return
	if d <= 0.0 and meca_perche != null and meca_perche.anime():
		return              # lâchée près de la caméra : rappel amorti et balancement (PercheMeca), pas de repli d'un coup
	if d <= 0.0 and _bras != null:
		_bras.rotation = Vector3.ZERO
	_perche_tige.rotation = Vector3.ZERO
	if famille == "perche_debrayable":
		_telescoper(d if d > 0.0 else TKD_REPOS)
		return
	deroule_longueur(TKE_REPOS if d <= 0.0 else clampf(d - TKE_PERCHE, TKE_REPOS, 7.0))


var meca_perche: PercheMeca = null       # pendule et rappel de la perche (chantier « mécanismes réels », étape 6)


## Perche au repos d'un coup (PercheMeca.repos : au loin, au magasin).
func _poser_repos() -> void:
	if _bras != null:
		_bras.rotation = Vector3.ZERO
	if famille == "perche_debrayable":
		_telescoper(TKD_REPOS)
	else:
		_perche_tige.rotation = Vector3.ZERO
		deroule_longueur(TKE_REPOS)


## Enrouleur : perche à l (m) de l'axe de la pince (boîtier compris ; TKE_REPOS : rentrée, poignée dans la goulotte).
const TKE_REPOS: float = 1.09
const TKE_PERCHE: float = 1.15                  # de l'attache de la perche au bout (rondelle, archet)


func deroule_longueur(l: float) -> void:
	if _corde == null:
		return
	_corde.scale = Vector3(1, maxf(l - PercheDessin.TKE_H_POIGNEE + _corde.position.y, 0.001), 1)
	_perche_tige.position = Vector3(0, -l, 0)


## 0 : rentrée ; 1 : skieur tracté.
func deroule(t: float) -> void:
	deroule_longueur(lerpf(TKE_REPOS, 4.0, clampf(t, 0.0, 1.6)))


## Perche télescopique du TKD : ressort freiné de 0,80 m sous l'articulation ; en bas, le FÛT (1,72 m) et la crosse
## (0,45 m, déport TKD_DEPORT) ; entre les deux, la tige et le(s) tube(s) intermédiaire(s) qui sortent du HAUT du fût
## (29/11/2026, voir _suspente_tkd). 3,65 m de l'articulation à l'assiette au repos, rien n'est mis à l'échelle
## (fût allongé de 0,63 m le 01/12/2026, retour d'essai PWA : « les perches sont plus grandes, dans la gare de départ la
## perche qui part est à 10 cm du sol » — câble à H_CABLE_GARE = 4,2 m au nez, articulation 0,45 m dessous).
## Chaque élément sort au plus de sa longueur − TKD_RECOUVREMENT ; leur nombre suit la longueur maximale
## (3,25 × PERCHE_TKD_MAX).
const TKD_FUT: float = 2.35
const TKD_CROSSE: float = 0.45
const TKD_DEPORT: float = 0.18
const TKD_BOITIER: float = 0.80
const TKD_FIXE: float = TKD_FUT + TKD_BOITIER + TKD_CROSSE
const TKD_REPOS: float = 3.65                    # (= TKD_FIXE + TKD_SORTIE_MIN ; assiette à 0,10 m du quai au nez)
const TKD_RECOUVREMENT: float = 0.30
const TKD_SORTIE_MIN: float = 0.05               # tige visible au repos, sous la chape du ressort
var _coulisses: Array = []                 # [fût, tubes…, tige] (copiés : LISTES)
var _assiette: Node3D = null
var longueur_tkd: float = TKD_REPOS


## Éléments qui coulissent hors du fût (tubes intermédiaires et tige).
static func nb_coulisses_tkd() -> int:
	var reste: float = 3.25 * PERCHE_TKD_MAX - TKD_FIXE - TKD_SORTIE_MIN
	var k: int = 0
	while reste > 0.001 and k < 6:
		reste -= longueur_coulisse_tkd(k) - TKD_RECOUVREMENT
		k += 1
	return maxi(1, k)


## Élément k qui coulisse (0 : celui qui sort du fût) : 5 cm de moins que son logement, pour y rentrer en entier.
static func longueur_coulisse_tkd(k: int) -> float:
	return TKD_FUT - 0.05 * float(k + 1)


## Longueur de l'articulation à l'assiette (m), bornée au repos et à la longueur maximale.
func _telescoper(l: float) -> void:
	if _coulisses.is_empty():
		return
	# au-delà de la canne tirée à fond, le ressort freiné s'étire (jusqu'à la butée de ses tringles)
	var lmax: float = 3.25 * PERCHE_TKD_MAX
	var etire: float = clampf(l - lmax, 0.0, TKD_RESSORT_ETIRE)
	if _ressort_tkd != null:
		_ressort_tkd.scale = Vector3(1, 1.0 + etire / (TKD_BOITIER - 0.14), 1)
		_bas_tkd.position = Vector3(0, -etire, 0)
	l = clampf(l, TKD_REPOS, lmax)
	longueur_tkd = l + etire
	# repère de _bas_tkd : bas du ressort à −TKD_BOITIER ; assiette à −l
	var y_ass: float = -l
	_assiette.position = Vector3(0, y_ass, 0)          # (crosse de +TKD_CROSSE à 0, sellette dessous)
	var y_fut: float = y_ass + TKD_CROSSE + TKD_FUT          # haut du fût
	(_coulisses[0] as Node3D).position = Vector3(0, y_fut, 0)
	# sortie totale à répartir, de la tige (qui sort d'abord) vers le fût
	var n: int = _coulisses.size() - 1
	var e_tot: float = maxf(-TKD_BOITIER - y_fut, 0.0)
	var sorties: Array = []
	sorties.resize(n)
	sorties.fill(0.0)
	for k in range(n - 1, -1, -1):
		var e: float = minf(e_tot, longueur_coulisse_tkd(k) - TKD_RECOUVREMENT) if k > 0 else e_tot
		sorties[k] = e
		e_tot -= e
	var y_haut: float = y_fut
	for k2 in range(n):
		y_haut += float(sorties[k2])
		(_coulisses[k2 + 1] as Node3D).position = Vector3(0, y_haut, 0)


## Assiette dans le monde (bancs, skieurs tirés).
func assiette_monde() -> Vector3:
	return _assiette.global_position if _assiette != null else global_position


## Perche tendue vers `cible` (repère du véhicule) : la rondelle ou l'archet
## y arrive, corde et perche dans l'axe pince → cible.
var _bras: Node3D = null


## Bout de la perche au repos (rondelle, archet ou assiette ; repère du véhicule) : corde rentrée, ou canne télescopique
## rentrée, pendue sous son articulation.
func bout_perche_repos() -> Vector3:
	if _bras == null:
		return Vector3.ZERO
	return _bras.position + Vector3.DOWN * (TKD_REPOS if famille == "perche_debrayable" else TKE_REPOS + TKE_PERCHE)


## Bout de la perche là où elle est (balancée ou non ; repère du véhicule) : la prise part de là, sans la redresser d'un coup.
func bout_perche() -> Vector3:
	if _bras == null:
		return Vector3.ZERO
	if famille == "perche_debrayable":
		return _bras.transform * Vector3(0.0, -longueur_tkd, 0.0)
	return _bras.transform * (_perche_tige.transform * Vector3(0.0, -TKE_PERCHE, 0.0))


var bout_prise: Vector3 = Vector3.ZERO         # où était le bout quand le skieur tiré l'a prise


## Enrouleur : la perche (rigide) ne peut pas traverser le skieur ; passée entre les jambes, elle reste à ELEV_PERCHE au
## plus sur l'horizontale, et la corde repart de la poignée vers la pince, plus raide. `guidage` : 0, perche libre dans
## l'axe de la corde (prise, rail de lâcher) ; 1, tenue par le skieur.
const ELEV_PERCHE: float = deg_to_rad(45.0)
var traction: TractionTeleski = null            # skieur tiré par cette perche (dynamique)


## `cible` : l'appui (rondelle, archet) sous les fesses du skieur, repère du véhicule. C'est lui la référence.
func tendre_perche(cible: Vector3, guidage: float = 1.0) -> void:
	if _bras == null:
		return
	if _levier_tkd != null:
		var np: RefCounted = LigneRemontee.PerchesNatives.outil()
		if np != null and np.tendre(self, cible):
			return
		# douille arc-boutée ; anneaux et perche dans l'axe œil du levier → cible
		serrage_tkd = move_toward(serrage_tkd, 1.0, 0.05)
		poser_attache_tkd()
		var c: Vector3 = cible - _oeil_tkd
		var lc: float = c.length()
		if lc > 0.3:
			_bras.basis = Basis(Quaternion(Vector3.DOWN, c / lc))
			poser_attache_tkd()
			_telescoper(lc - PercheDessin.TKD_MAILLONS)
		return
	var v: Vector3 = cible - _bras.position
	var dist: float = v.length()
	if dist < 0.1:
		return
	# (virage de la ligne : le skieur n'est pas dans l'axe du véhicule ; tout se pose dans le plan vertical pince → appui)
	var lacet: float = 0.0
	if absf(v.x) > 1e-4:
		var sz: float = 1.0 if v.z >= 0.0 else -1.0
		lacet = atan2(v.x * sz, v.z * sz)
		v = Vector3(0.0, v.y, sz * Vector2(v.x, v.z).length())
	# élévation de la droite appui → pince, puis de la perche seule
	var el: float = atan2(-v.y, absf(v.z))
	var ep: float = lerpf(el, minf(el, ELEV_PERCHE), clampf(guidage, 0.0, 1.0))
	var tete: Vector3 = Vector3(0.0, v.y + TKE_PERCHE * sin(ep), v.z - (1.0 if v.z >= 0.0 else -1.0) * TKE_PERCHE * cos(ep))
	# la corde vise le HAUT de la poignée, TKE_H_POIGNEE au-dessus de l'attache dans l'axe de la perche : visée sur
	# l'attache, elle s'arrêtait dans le vide dès que la perche tenue par le skieur quittait son axe, poignée 0,3 m à
	# côté (« perche coupée en deux », capture d'écran du 23/12/2026)
	var hp: float = PercheDessin.TKE_H_POIGNEE
	var haut: Vector3 = tete + (tete - Vector3(0.0, v.y, v.z)).normalized() * hp
	var ab: float = -atan2(haut.z, -haut.y)
	_bras.basis = Basis(Vector3.UP, lacet) * Basis(Vector3.RIGHT, ab)
	var l_c: float = Vector2(haut.y, haut.z).length() + hp
	var l_b: float = clampf(l_c, TKE_REPOS, TKE_REPOS + TractionTeleski.CORDE_TKE + 0.3)
	deroule_longueur(l_b)
	if is_equal_approx(l_b, l_c):
		_perche_tige.position = Basis(Vector3.RIGHT, ab).inverse() * tete
	_perche_tige.rotation = Vector3(-atan2(v.z - tete.z, tete.y - v.y) - ab, 0.0, 0.0)


# --- grandes cabines : 3S et téléphérique -----------------------------------------

## Chariot roulant sur les câbles porteurs (galets en ligne), suspente
## rigide, grande caisse. 3S : cabine CWA Zeta 30 places (24 assises),
## chariot de 2 × 4 galets sur DEUX porteurs, pince sur le tracteur.
## Téléphérique : cabine de 80-115 places avec poste du conducteur, chariot
## de 8 galets par porteur.
func _grande_cabine() -> void:
	if famille == "cabine_3s":
		_cabine_zeta()
		return
	if famille == "cabine_tph":
		_cabine_tph()
		return
	var tph: bool = famille == "cabine_tph"
	var e_porteurs: float = 0.60 if not tph else 0.70     # écart des deux porteurs
	var n_g: int = 4 if not tph else 8
	var lc: float = 0.55 * n_g + 0.6
	# chariot : deux trains de galets (un par porteur) reliés par un châssis
	for sx in [-0.5, 0.5]:
		for k in range(n_g):
			RemonteeKit.galet(self, Vector3(sx * e_porteurs, -0.05 - 0.21 * 0.0 + 0.23, -lc * 0.5 + 0.3 + k * 0.55), 0.20, 0.08)
		RemonteeKit.boite_en(self, Vector3(0.06, 0.40, lc), Vector3(sx * e_porteurs + signf(sx) * 0.10, 0.25, 0), "galva")
	RemonteeKit.boite_en(self, Vector3(e_porteurs + 0.4, 0.22, lc * 0.7), Vector3(0, 0.58, 0), "acier_noir" if not tph else "peinture_gris")
	# pince / attache sur le câble tracteur (sous le chariot)
	RemonteeKit.boite_en(self, Vector3(0.18, 0.16, 0.6), Vector3(0, -0.25, 0), "acier")
	# suspente : deux bras jusqu'au toit
	var hc: float = 2.6 if not tph else 3.2
	for sz in [-1.0, 1.0]:
		RemonteeKit.tube(self, PackedVector3Array([Vector3(0, 0.5, sz * lc * 0.25), Vector3(0.0, -0.3, sz * lc * 0.25),
			Vector3(0, -hc + 0.2, sz * 0.8)]), 0.07, "acier_noir", 10)
	var cab: Node3D = Node3D.new()
	cab.name = "Caisse"
	cab.position = Vector3(0, -hc, 0)
	add_child(cab)
	var L: float = 3.6 if not tph else 6.0
	var Wc: float = 2.4 if not tph else 3.0
	var H: float = 2.5 if not tph else 2.6
	var c: String = "cabine_bleue" if not tph else "cabine_rouge"
	RemonteeKit.boite_en(cab, Vector3(Wc, 0.16, L), Vector3(0, -H, 0), c)
	RemonteeKit.boite_en(cab, Vector3(Wc, 0.20, L), Vector3(0, 0.0, 0), c)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(cab, Vector3(0.12, H, 0.12), Vector3(sx * (Wc * 0.5 - 0.06), -H * 0.5, sz * (L * 0.5 - 0.06)), c)
	var yv: float = -H + 0.95
	var hv: float = -0.10 - yv
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(cab, Vector3(0.04, yv + H, L - 0.24), Vector3(sx * (Wc * 0.5 - 0.02), (-H + yv) * 0.5, 0), c)
		RemonteeKit.boite_en(cab, Vector3(0.02, hv, L - 0.24), Vector3(sx * (Wc * 0.5 - 0.02), yv + hv * 0.5, 0), "vitre")
	for sz in [-1.0, 1.0]:
		RemonteeKit.boite_en(cab, Vector3(Wc - 0.24, yv + H, 0.04), Vector3(0, (-H + yv) * 0.5, sz * (L * 0.5 - 0.02)), c)
		RemonteeKit.boite_en(cab, Vector3(Wc - 0.24, hv, 0.02), Vector3(0, yv + hv * 0.5, sz * (L * 0.5 - 0.02)), "vitre")
	# portes : 3S une large porte coulissante de chaque côté ; TPH portes battantes côté quai
	for sx in [-1.0, 1.0]:
		var v: Node3D = Node3D.new()
		v.name = "Porte%s" % ("Droite" if sx > 0 else "Gauche")
		v.position = Vector3(sx * (Wc * 0.5 + 0.03), 0, 0)
		cab.add_child(v)
		RemonteeKit.boite_en(v, Vector3(0.03, H - 0.25, 1.2), Vector3(0, -H * 0.5 + 0.02, 0), c)
		RemonteeKit.boite_en(v, Vector3(0.02, hv, 1.05), Vector3(0.012 * sx, yv + hv * 0.5, 0), "vitre")
		_portes.append([v, v.position, Vector3(0.06 * sx, 0, 1.15)])
	# bancs (3S : 24 assises en deux banquettes face à face)
	if not tph:
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(cab, Vector3(Wc - 0.3, 0.08, 0.45), Vector3(0, -H + 0.55, sz * (L * 0.5 - 0.35)), "assise_noire")
			RemonteeKit.boite_en(cab, Vector3(Wc - 0.3, 0.5, 0.06), Vector3(0, -H + 0.85, sz * (L * 0.5 - 0.12)), "assise_noire")
	else:
		# poste du conducteur à l'avant, barres de maintien
		RemonteeKit.boite_en(cab, Vector3(0.9, 1.0, 0.5), Vector3(0, -H + 0.6, -L * 0.5 + 0.4), "peinture_anthracite")
		for k in range(4):
			RemonteeKit.barre(cab, Vector3(-Wc * 0.4, -0.45, -L * 0.3 + k * 1.0), Vector3(Wc * 0.4, -0.45, -L * 0.3 + k * 1.0), 0.02, "acier", 6)
