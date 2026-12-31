class_name SkieurJoueur
extends CharacterBody3D
## Le skieur jouable (demande d'un utilisateur du 07/10/2026 : « un skieur capable
## de monter les escaliers des gares et de marcher à l'intérieur sans passer
## au travers du plancher, des murs, des portes ou du wagon, qui peut
## marcher dans le wagon, voyager dans le funiculaire et aller au poste de
## pilotage »).
##
## Vu de dos (caméra au bout d'un bras qui se raccourcit contre les murs),
## ou à la première personne. Joystick à l'écran (CommandesSkieur) ou
## clavier : ZQSD / flèches pour marcher, Maj pour courir, souris (ou
## doigt sur la droite de l'écran) pour tourner la vue, molette pour
## l'éloigner.
##
## Il marche sur les collisions de CollisionsJeu : il monte une marche de
## 40 cm au plus (escaliers, contremarches des paliers, seuil de la rame),
## glisse le long des murs. Debout dans une voiture, il est EMPORTÉ avec
## elle : à chaque image on lui applique le déplacement de la voiture (sa
## position, et son cap), avant de le faire marcher.
## Repère du corps : jamais tourné (le cap ne s'applique qu'à l'apparence).

signal conduite_demandee
signal chute                          # tombé (mur ou roche à vive allure)
## Tombé hors du monde, remis sur la neige.
signal repeche
## Réseau (ReseauClient) : place à côté d'un autre joueur, ou INF.
static var pres_d_un_joueur: Callable = Callable()
signal hisse                          # monté sur un obstacle (Espace)
signal choc(v: float)                  # à ski, percuté un obstacle (vitesse contre lui, m/s)

const RAYON: float = 0.14              # de profil : il passe entre deux porte-skis
const TAILLE: float = 1.76
const MARCHE_MAX: float = 0.40
const GRIMPE_MAX: float = 1.25          # à pied hors des gares (`grimpe`) : on se
                                        # hisse sur un rebord — fosse entre les
                                        # rails : fond 70 cm sous la dalle, et le
                                        # rail à enjamber est à 1,04 m du fond
                                        # (retour d'utilisateur, 08/10/2026 : « coincé entre les
                                        # deux rails »)
const V_MARCHE: float = 1.45
const V_COURSE: float = 16.0 / 3.6     # 16 km/h (demande d'utilisateur du 24/11/2026 ; 3,3 m/s avant)
## Accélération à pied (retour d'essai PC du 29/11/2026 : « l'accélération à pied est toujours beaucoup trop forte » ;
## 7 m/s² avant : 16 km/h en 0,6 s) : un piéton en chaussures de ski démarre à ~2,5 m/s² (1,45 m/s en 0,6 s, 16 km/h
## en 1,8 s) et s'arrête plus vite qu'il ne démarre.
const ACCEL: float = 2.5
const DECEL: float = 4.0
const G: float = 9.81
const Y_YEUX: float = 1.62
const DIST_MIN: float = 1.2
const RALLONGE_BRAS: float = 3.0         # m/s
const X_BRAS_MAX: float = 1.20           # écart à l'axe de la voiture de l'origine du bras (m)
const BRAS_CORPS_MIN: float = 0.45       # en dessous, le corps est masqué (m)
const DIST_MAX: float = 18.0
const N_IMAGES: int = 8

var actif: bool = false
## Commande de marche : x vers la droite, y vers l'avant (−1…1).
var entree: Vector2 = Vector2.ZERO
## À pied : on court par défaut, Maj (ou COURIR relâché) pour marcher (24/11/2026, comme dans les jeux).
var course: bool = true
## À ski : schuss (bouton SCHUSS ou Maj tenue) ; distinct de la course, sinon on partait en schuss par défaut.
var schuss: bool = false
## Course du pilote (mode BOUCLE) en suivant `chemin` : il court quand
## l'embarquement est ouvert (retour d'utilisateur, 11/10/2026 : « il ne court pas s'il
## est en retard »).
var course_auto: bool = false
## Assis sur un banc (mode BOUCLE, en attendant la rame).
var assis: bool = false
## À bord d'une remontée (siège ou cabine) : posé chaque image par
## RemonteesDomaine, il ne marche ni ne glisse (retour d'utilisateur, 22/10/2026)
var embarque: bool = false
var _rame_exclue: Variant = null          # (caméra : caisses du train où l'on est, exclues du bras)
## Grande cabine où l'on marche (posé par RemonteesDomaine) ; pas voulu à bord (monde, m/s relatif), lu par lui.
var marche_a_bord: bool = false
var pas_a_bord: Vector3 = Vector3.ZERO
const Y_YEUX_ASSIS: float = 1.25          # yeux du passager assis, au-dessus des pieds
const COUPE_1RE_PERSONNE: float = 0.80    # 1re personne, debout : rien au-dessus des hanches (ni buste ni tête)
const RECUL_ASSIS: float = 0.42          # pieds devant le banc, bassin au-dessus de l'assise
var _image_assise: Mesh = null
## Touches de marche tenues dans le simulateur PC (vue 3D embarquée, le
## clavier reste au PC) : 1 avant, 2 arrière, 4 gauche, 8 droite, 16 courir
var touches_ext: int = 0
var cam_yaw: float = 0.0
var cam_pitch: float = -0.28
var cam_dist: float = 5.0
var premiere_personne: bool = false
## Descente à la corde (demande d'utilisateur du 21/11/2026 : « la caméra reste derrière le skieur en 3e personne et
## solidaire de la tête en 1re ; comme ça tout le décor tourne quand on fait la toupie, et on a le vertige si on
## regarde en bas ») : posés à chaque image par RemonteesDomaine pendant la descente — axe de la corde (de l'évacué
## à l'ancrage) et lacet du corps suspendu ; ZERO / NAN hors corde.
var corde_axe: Vector3 = Vector3.ZERO
var corde_lacet: float = NAN
var _corde_lacet_prec: float = NAN
var _tilt_corde: Quaternion = Quaternion.IDENTITY
const LISSAGE_TILT_CORDE: float = 12.0     # 1/s : très léger lissage du balancement (pas de tremblement)
const RETOUR_TILT_CORDE: float = 3.0       # 1/s : retour en douceur à la vue normale, au sol
## Voiture qui porte le skieur (nœud de la voiture), ou null.
var support: Node3D = null
var _support_xf: Transform3D = Transform3D.IDENTITY
var _ancre_support: Node3D = null    # voiture de train où il se tient immobile : sa place y est tenue (_porter)
var _ancre_loc: Vector3 = Vector3.ZERO
var _ancre_monde: Vector3 = Vector3.ZERO
var _cap: float = 0.0
var _phase: float = 0.0
var _chute: float = 0.0
var dernier_sol: Vector3 = Vector3.ZERO
var _depart_chute: Vector3 = Vector3.ZERO   # où la chute a commencé (repli si aucun sol sûr)
## Dernière image où il était sur un quai à bord gardé (GareTcdModerne.Garde) : on ne s'y hisse sur rien — il passait
## par-dessus la barrière, sur une cabine fermée (Grangettes, 21/12/2026).
var quai_garde: int = -100


func _sur_quai_garde() -> bool:
	return Engine.get_process_frames() - quai_garde <= 2


var grimpe: bool = false                 # posé par main : à pied hors des gares (tunnel, galerie, dehors)
var _sol_stable: float = 0.0           # temps passé sur un sol fixe
var _chutes: Array = []                # instants des derniers rattrapages
## Où le reposer s'il tombe trois fois de suite (posé par main.gd).
var refuge: Vector3 = Vector3.ZERO
## Points à rejoindre l'un après l'autre (bancs d'essai, mode AUTO).
var chemin: Array = []

var pivot: Node3D = null
var bras: SpringArm3D = null
var _decal_bras: Vector3 = Vector3.ZERO
var camera: Camera3D = null
var _visuel: Node3D = null
var _corps: MultiMeshInstance3D = null
var _skis: MultiMeshInstance3D = null
var _images: Array = []                # maillages de la marche (+ debout en 0)

# --- ski (retour d'utilisateur, 07/10/2026 : « arrivé en haut, il est capable de skier sur
# le décor pour redescendre ») -------------------------------------------------
const MU_NEIGE: float = 0.05            # frottement ski / neige damée
const MU_ARRET: float = 0.12            # immobile, il tient sur une pente douce (≈ 7°)
const K_AIR: float = 0.0032             # traînée ½ρ·Cx·S / m, debout (1/m), pour ρ = Meteo.RHO_REF
const K_AIR_SCHUSS: float = 0.0018      # recroquevillé (schuss)
## Air et vent sur le skieur (27/12/2026, « physique réelle partout » : avant, la traînée ne voyait que la vitesse du
## skieur, dans un air immobile et de masse volumique fixe). Force de traînée F = −½·ρ·Cx·S·|u|·u, u = vitesse du
## skieur − vent (air relatif, m/s) ; par kilo : a = −k·|u|·u, k = K_AIR · ρ / RHO_REF. Avec m = 80 kg (ESTIMÉ, skieur
## équipé) et ρ = 1 : Cx·S = 0,51 m² debout, 0,29 m² en schuss (ESTIMÉ ; un skieur debout mesuré en soufflerie fait
## 0,4 à 0,7 m² selon la tenue, 0,15 à 0,25 en position de recherche de vitesse — la position « schuss » du jeu est
## un simple fléchissement). Vent de face : freine ; de dos : pousse (et ne freine plus qu'au-delà de la vitesse du
## vent) ; de travers : la force en travers des skis est reprise par les carres (ADHERENCE), il reste une dérive et un
## surcroît de traînée (|u| grandit). Seule la part de la force dans le plan de la pente agit ; sa part normale
## (quelques newtons d'appui en plus ou en moins) est négligée. Vent : Meteo.vent_sol (à 1 m du sol, 0,72 du relevé).
static func acc_air(v: Vector3, vent: Vector3, k: float) -> Vector3:
	var u: Vector3 = v - vent
	return u * (-k * u.length())


## [vent là où est le skieur (m/s, monde), ρ / RHO_REF] ; bancs sans écran : air calme, ρ de référence.
func air_ici() -> Array:
	if not Meteo.actif:
		return [Vector3.ZERO, 1.0]
	var y: float = global_position.y
	return [Meteo.vent_sol(Meteo.horloge(), y), Meteo.rho(y) / Meteo.RHO_REF]


## Décélération de l'air le long de la vitesse à la dernière image (m/s², > 0 : freine ; < 0 : le vent pousse) : lue
## par SonsSki pour son bilan des pertes dans la neige.
var dec_air: float = 0.0
const OMEGA_SKI: float = 1.8            # rad/s : pivot des skis à basse vitesse (pilote)
## Direction du joueur (16/11/2026, retour d'utilisateur : « quand je demande à tourner avec le joystick ou le
## clavier, ça tourne mais de moins en moins jusqu'à aller tout droit alors que j'ai encore une instruction à
## tourner. Du coup quand je remets au neutre ça part en virage à l'envers, la vue fait n'importe quoi »).
## Gauche / droite (touches, joystick en x) commandent une VITESSE de rotation du cap, tenue tant que l'ordre est
## tenu ; au neutre le cap ne bouge plus. À ski, les skis pivotent à OMEGA_PIVOT, borné à haute vitesse par la
## latérale que tiennent les carres (A_PIVOT / v) ; la trajectoire suit les skis par l'adhérence des carres.
## À pied, le cap est celui de la vue : gauche / droite tournent la vue, avancer va là où l'on regarde.
## La caméra tourne exactement du même angle que le cap à chaque image (aucun ressort, aucun retard).
const OMEGA_PIVOT: float = 1.0           # rad/s (57 °/s) : pivot des skis commandé
const A_PIVOT: float = 16.0              # m/s² (1,6 g) : au-delà de 16 m/s, le pivot ralentit en a/v
const OMEGA_MARCHE: float = deg_to_rad(100.0)
const ECART_VUE_TAU: float = 0.8         # s : retour de la vue derrière les skis après une rotation à la main
var _pivot_vue: float = 0.0              # pivot commandé des skis depuis l'image précédente (la vue tourne d'autant)
## Carving du joueur (retour d'essai PC/PWA du 01/12/2026 : « mes skis ne carvent pas assez, soit je vais trop vite
## soit leur rayon de virage est trop grand, je n'arrive pas à prendre 4 g dans les virages de géant ») : avant, le
## pivot était borné à A_PIVOT / v (1,6 g, 30 m de rayon à 80 km/h) et la trace traînait derrière les skis.
## Ski taillé (Howe, « The Skier's Edge ») : rayon de la trace R = R_TAILLE · cos(angle de carre). Ski de géant FIS
## (rayon de taille ≥ 30 m) : carre à 70° → 10 m ; 22 m/s → 4,8 g de latérale, au-delà de ce que tiennent les
## jambes : le ski dérape au-delà de A_CARVE_MAX (3,9 g latéral ≈ 4 g en charge totale, pics mesurés en Coupe du
## monde de géant ~3-4 fois le poids : Gilgien et al., BJSM 2014 ; Spörri et al.). L'angle de carre suit la
## commande (joystick à fond, flèche tenue : CARRE_MAX), monte à VITESSE_CARRE ; la carre tient la trace.
const R_TAILLE: float = 30.0             # m : rayon de taille d'un ski de géant FIS
const CARRE_MAX: float = deg_to_rad(72.0)
const VITESSE_CARRE: float = deg_to_rad(300.0)   # rad/s : changement de carres en ~0,5 s
const A_CARVE_MAX: float = 38.0          # m/s² latérale (3,9 g ; 4 g avec le poids)
const ADHERENCE_CARVE: float = 14.0      # 1/s : carre engagée, la trace suit le ski
var _carre: float = 0.0                  # angle de carre courant (rad), signé comme cmd.x
var charge_g: float = 1.0                # facteur de charge (g), affiché
const A_VIRAGE: float = 8.5             # m/s² : accélération latérale d'un virage coupé (40°, 29/11/2026 : plus bas, plus serré)
const ADHERENCE: float = 5.0            # 1/s : la carre absorbe la vitesse en travers
const DEC_CHASSE: float = 3.2           # m/s² : chasse-neige à fond
const V_PAS: float = 3.0                # m/s : pas de patineur sur le plat (retour d'utilisateur : 3-4 m/s au départ)
const A_PAS: float = 2.0                # m/s² : poussée des bâtons
const V_MAX_SKI: float = 30.0
## Relief (posé par main.gd) : le sol de la glisse.
var relief: ReliefBuilder = null
var chausse: bool = false
## Vitesse visée par le pilote (bancs, mode AUTO) en suivant `chemin` à ski.
var vitesse_pilote: float = 12.0
var _v_ski: Vector3 = Vector3.ZERO
var _cap_ski: float = 0.0
var _penche: float = 0.0
var _n_vis: Vector3 = Vector3.UP          # normale du sol lissée, pour poser les skis sur la pente
var _vue_libre: float = 99.0            # s depuis le dernier glissé de la vue
## Pilote EXPERT (BOUCLE) : il carve « comme Odermatt » au lieu du
## chasse-neige à 40 km/h d'une première étoile (retour d'utilisateur, 12/10/2026) —
## virages coupés jusqu'à 1,6 g, carres qui tiennent, vitesse choisie sur
## les courbes à venir jusqu'à ~100 km/h, freinage en dérapage, posture de
## glisse inclinée ou de schuss, jamais le chasse-neige.
var pilote_expert: bool = false
const A_VIRAGE_EXPERT: float = 20.0      # m/s² (2 g, virage coupé de géant, bassin au ras de la neige)
const ADHERENCE_EXPERT: float = 9.0
const DEC_DERAPAGE: float = 4.5          # m/s² : freinage en dérapage contrôlé
const V_EXPERT: float = 27.5             # m/s (≈ 100 km/h)
const A_PLAN: float = 11.0               # m/s² : latérale visée en préparant un virage
var _pilote_schuss: bool = false
var _ski_prog_d: float = INF          # pilote à ski : meilleure distance au point visé
var _ski_prog_t: float = 0.0
var _joy_vise: bool = false             # (conservé pour compatibilité, plus utilisé)
## Repère du pouce (retour d'utilisateur, 12/10/2026 : « c'est infernal de diriger le
## skieur avec une vue qui bouge à chaque mouvement de joystick ou de
## virage ») : la direction du joystick ou des touches se lit dans le repère
## de la vue AU MOMENT où l'on pose le pouce, et ce repère reste FIGÉ tant
## qu'on ne le relâche pas (règle classique des caméras à la troisième
## personne : garder la matrice de la vue précédente tant que l'entrée est
## tenue). Avant, la caméra qui suivait les skis déplaçait la cible du
## pouce : on poursuivait une cible mobile, la vue tournait, le cap aussi.
var _ref_pouce: float = 0.0
var _pouce_tenu: bool = false
var _pouce_lache_t: float = 0.0
## Écran tactile : doigts posés (CommandesSkieur) et dernier contact. Tant
## qu'un doigt touche l'écran (et 0,6 s après), les événements « souris »
## sont ignorés : sur iPad, le glissé du pouce du joystick arrivait AUSSI en
## souris et tournait la vue — pouce vers l'avant = caméra par terre en
## 3e personne, regard au ciel en 1re (retour d'utilisateur, 12/10/2026).
var doigts: int = 0
var tactile_t: float = -10.0
## Caméra de poursuite à ski : ressort critique sur le cap des skis, vitesse
## de rotation bornée (pas de tournis), suspendue quand on tourne la vue à
## la main.
var _cam_v: float = 0.0                 # rad/s
const CAM_OMEGA: float = 1.6            # raideur du ressort (s⁻¹) : ~2 s pour se replacer
const CAM_V_MAX: float = deg_to_rad(50.0)
const VUE_MAIN_PAUSE: float = 2.0       # s sans suivi après une rotation à la main
var _pitch_sol: float = 0.0             # relèvement lissé contre le relief
var _batons: MultiMeshInstance3D = null
var _skis_pieds: Mesh = null
var _skis_main: Mesh = null
var _image_glisse: Mesh = null
var _image_schuss: Mesh = null
var _image_chasse: Mesh = null
var _images_poussee: Array = []          # cycle de poussée sur les bâtons (4 images)
var _poussee_t: float = 0.0
var _pousse: bool = false                # il pousse vraiment (relevé au pas précédent)
var _image_poussee: int = -1
var _skis_pieds_v: Mesh = null           # chasse-neige : skis en V
## Chaussé, debout : un ski par pied (chaussure prise dans la fixation), cuisses et bas de jambe posés chaque image
## (_poser_jambes) ; 2 instances chacun (gauche, droite).
var _skis_ch: MultiMeshInstance3D = null
var _cuisses: MultiMeshInstance3D = null
var _tibias: MultiMeshInstance3D = null
var _poses: Dictionary = {}              # maillage du corps chaussé → bassin, hanches, longueurs, écart, chasse-neige
var _mains_b: Array = [Vector3.ZERO, Vector3.ZERO]      # bâtons : main et pointe (repère du corps)
var _pointes_b: Array = [Vector3.ZERO, Vector3.ZERO]
var _posture: int = 0                    # 0 glisse, 1 schuss, 2 chasse-neige
## Chute (retour d'utilisateur, 07/10/2026 : « si je vais dans les décors trop vite on peut
## déchausser et s'exploser dans la neige, plus qu'à avoir une touche
## rechausser ») : un mur (bâtiment, quai) à plus de V_CHUTE_MUR, la roche
## (pente > 37°, là où la neige ne tient pas) à plus de V_CHUTE_ROCHE → à
## terre CHUTE_S secondes, skis déchaussés ; E (CHAUSSER) pour repartir.
const V_CHUTE_MUR: float = 6.0
const V_CHUTE_ROCHE: float = 8.0
const CHUTE_S: float = 2.5
## Retour d'utilisateur, 08/10/2026 : « je déchausse tout le temps, désactive ce truc » —
## le critère « roche » (pente > 37°) tombait sur toute piste raide. Gardé,
## éteint.
const CHUTES_ACTIVES: bool = false
const V_PIQUE_CHOC: float = 4.0          # m/s (14 km/h) contre l'obstacle : pique de choc
const Y_SKI: float = 0.10                # skis posés 10 cm au-dessus du sol calculé (sinon
										 # les tuiles du relief, maillées autrement, les cachent)
var _chute_t: float = 0.0
var _capsule: CollisionShape3D = null    # la forme, inclinée avec la voiture qui porte


func _init() -> void:
	collision_layer = CollisionsJeu.COUCHE_SKIEUR
	collision_mask = CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_VEHICULE | CollisionsJeu.COUCHE_RELIEF
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = MARCHE_MAX + 0.05
	# on glisse le long d'un mur quel que soit l'angle d'attaque : à moins
	# de 15° de la normale (défaut), le corps s'arrêtait net contre un
	# porte-skis abordé presque de face et n'en sortait plus (07/10/2026)
	wall_min_slide_angle = 0.0
	floor_block_on_wall = false
	floor_stop_on_slope = true
	max_slides = 6
	safe_margin = 0.02
	process_priority = 100                 # après les rames (Cabin._process)


func _ready() -> void:
	add_to_group("skieur_joueur")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = RAYON
	cap.height = TAILLE
	cs.shape = cap
	_capsule = cs
	cs.position.y = TAILLE * 0.5
	add_child(cs)
	pivot = Node3D.new()
	pivot.name = "PivotCamera"
	pivot.position.y = Y_YEUX
	add_child(pivot)
	bras = SpringArm3D.new()
	var boule: SphereShape3D = SphereShape3D.new()
	boule.radius = 0.12
	bras.shape = boule
	bras.collision_mask = CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_VEHICULE | CollisionsJeu.COUCHE_RELIEF
	bras.margin = 0.05
	bras.add_excluded_object(get_rid())
	pivot.add_child(bras)
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 250000.0    # (horizon d'une station : silhouettes jusqu’à 190 km)
	camera.fov = 70.0
	bras.add_child(camera)
	_visuel = Node3D.new()
	_visuel.name = "Apparence"
	add_child(_visuel)
	_construire_apparence()
	visible = false
	set_process(false)


# --- apparence : un skieur de SkieurMesh, skis à la main ---------------------

func _mm(m: Mesh, couleurs: Color) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_custom_data(0, couleurs)
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 | Cabin.LAYER_VOIE       # éclairé par les gares et le jour
	_visuel.add_child(mi)
	return mi


var _mat_coupe: ShaderMaterial = null
static var _shader_coupe: Shader = null


## Le nuanceur des skieurs, coupé au-dessus de `coupe` (hauteur dans le repère du modèle, m).
static func _materiau_coupe() -> ShaderMaterial:
	if _shader_coupe == null:
		var code: String = (load("res://scripts/skieur.gdshader") as Shader).code
		code = code.replace("void vertex() {", "uniform float coupe = 1000.0;\nvarying float v_y_modele;\nvoid vertex() {\n\tv_y_modele = VERTEX.y;")
		code = code.replace("void fragment() {", "void fragment() {\n\tif (v_y_modele > coupe) {\n\t\tdiscard;\n\t}")
		_shader_coupe = Shader.new()
		_shader_coupe.code = code
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _shader_coupe
	return m


## Maillages du skieur précalculés sur un fil de travail dès le chargement (PC) : 144 ms d'un bloc sur le fil
## principal à l'entrée en skieur sinon (relevé du 10/11/2026). Mêmes appels, mêmes maillages.
static var _pre: Dictionary = {}
static var _pre_tache: int = -1


static func precalculer_apparence() -> void:
	if _pre_tache >= 0 or not _pre.is_empty():
		return
	FilPrincipal.brancher()
	_pre_tache = WorkerThreadPool.add_task(_calculer_apparence.bind(_pre), true, "apparence du skieur")


static func _calculer_apparence(d: Dictionary) -> void:
	var mat: Material = SkieurMesh.materiau()
	var images: Array = [SkieurMesh.passager("skis", "casque", mat)]
	for i in range(N_IMAGES):
		images.append(SkieurMesh.passager_squelette(_squelette_marche(TAU * i / N_IMAGES),
			"skis", "casque", mat))
	d["images"] = images
	d["skis_main"] = SkieurMesh.skis(mat)
	# chaussé : posture de glisse, skis aux pieds, deux bâtons
	# chaussé : corps sans jambes ni chaussures (elles sont avec les skis) ; bassin, hanches et longueurs notés
	var genoux: Array = []
	var chausses: Array = []
	var sq: Array = [SkieurMesh.squelette_glisse(), SkieurMesh.squelette_schuss(), SkieurMesh.squelette_chasse()]
	for k in range(4):
		sq.append(SkieurMesh.squelette_poussee(k))
	for s0 in sq:
		var s1: Dictionary = s0
		s1["sans_tibias"] = true
		chausses.append(SkieurMesh.passager_squelette(s1, "libre", "casque", mat))
		var po: Dictionary = SkieurMesh.pose_chaussee(s1)
		genoux.append(po)
	d["glisse"] = chausses[0]
	d["schuss"] = chausses[1]
	d["chasse"] = chausses[2]
	d["poussee"] = chausses.slice(3)
	d["genoux"] = genoux
	d["skis_pieds"] = SkieurMesh.skis_aux_pieds(mat, 0.0, false, false, true)
	d["skis_pieds_v"] = SkieurMesh.skis_aux_pieds(mat, SkieurMesh.CHASSE_ANGLE, false, false, true)
	d["ski_chausse"] = SkieurMesh.skis_aux_pieds(mat, 0.0, true, true, true)
	d["tibia"] = SkieurMesh.tibia(mat)
	d["cuisse"] = SkieurMesh.cuisse(mat)
	d["baton"] = SkieurMesh.baton(mat, true)


func _construire_apparence() -> void:
	var d: Dictionary = {}
	if _pre_tache >= 0:
		FilPrincipal.attendre(_pre_tache)
		_pre_tache = -1
	if not _pre.is_empty():
		d = _pre.duplicate()
		_pre.clear()             # (une apparence d'avance : un second skieur recalcule la sienne)
	else:
		_calculer_apparence(d)
	# graines de couleurs : veste rouge, casque blanc… (fixes)
	var graine: Color = Color(0.21, 0.63, 0.37, 1.0)
	_images.append_array(d["images"])
	_corps = _mm(_images[0], graine)
	_skis_main = d["skis_main"]
	_skis = _mm(_skis_main, Color(0.55, 0.30, 0.80, 1.0))
	# première personne : on voit ses jambes et ses skis, pas l'intérieur de sa tête (matériau à lui : les
	# autres skieurs gardent le nuanceur commun, sans « discard »)
	_mat_coupe = _materiau_coupe()
	_corps.material_override = _mat_coupe
	_skis.material_override = _mat_coupe
	_skis.position = SkieurMesh.ANCRE_SKIS
	_image_glisse = d["glisse"]
	_image_schuss = d["schuss"]
	_image_chasse = d["chasse"]
	_images_poussee.append_array(d["poussee"])
	_skis_pieds = d["skis_pieds"]
	_skis_pieds_v = d["skis_pieds_v"]
	var imgs: Array = [_image_glisse, _image_schuss, _image_chasse] + _images_poussee
	for i in range(imgs.size()):
		_poses[imgs[i]] = d["genoux"][i]
	_skis_ch = _mm(d["ski_chausse"], Color(0.55, 0.30, 0.80, 1.0))
	_cuisses = _mm(d["cuisse"], graine)
	_tibias = _mm(d["tibia"], graine)
	for mm in [_skis_ch, _cuisses, _tibias]:
		var mi: MultiMeshInstance3D = mm
		var c0: Color = mi.multimesh.get_instance_custom_data(0)
		mi.multimesh.instance_count = 2
		for k2 in range(2):
			mi.multimesh.set_instance_custom_data(k2, c0)
		mi.material_override = _mat_coupe
		mi.visible = false
	_batons = _mm(d["baton"], Color(0.55, 0.30, 0.80, 1.0))
	_batons.multimesh.instance_count = 2
	_poser_batons(0)
	for k in range(2):
		_batons.multimesh.set_instance_custom_data(k, Color(0.55, 0.30, 0.80, 1.0))
	_batons.visible = false


## Squelette de la marche à la phase `ph` : jambes en ciseaux, bras gauche
## qui balance à contretemps (le droit tient les skis).
static func _squelette_marche(ph: float) -> Dictionary:
	var s: Dictionary = SkieurMesh.squelette("skis")
	var a: float = sin(ph)
	for c in ["g", "d"]:
		var sg: float = a if c == "g" else -a
		var leve: float = maxf(0.0, (cos(ph) if c == "g" else -cos(ph))) * 0.07
		s["genou_" + c] = (s["genou_" + c] as Vector3) + Vector3(0.0, leve * 0.6, -0.13 * sg - leve * 0.4)
		s["cheville_" + c] = (s["cheville_" + c] as Vector3) + Vector3(0.0, leve, -0.20 * sg)
	for k in ["coude_g", "poignet_g", "main_g"]:
		var f: float = {"coude_g": 0.05, "poignet_g": 0.13, "main_g": 0.16}[k]
		s[k] = (s[k] as Vector3) + Vector3(0.0, 0.0, f * a)
	return s


# --- activation ------------------------------------------------------------------

const SAUT_LOIN: float = 20.0


func activer(position_depart: Vector3, regard: float) -> void:
	if sur_echelle():
		_echelle_bas = Vector3.ZERO
		_echelle_haut = Vector3.ZERO
		embarque = false
	_poser_sans_balayage(position_depart)
	velocity = Vector3.ZERO
	cam_yaw = regard
	_cap = regard
	if dernier_sol == Vector3.ZERO:
		dernier_sol = position_depart
	support = null
	lever()
	actif = true
	visible = true
	set_process(true)
	camera.make_current()


## Saut lointain du corps. Le moteur physique étire la boîte d'un corps cinématique sur tout son déplacement
## jusqu'au pas suivant : après 2 km depuis l'origine, chaque test_move ramassait des milliers de formes (12 ms
## pièce, une image de 280 ms à l'entrée). Repasser par le mode statique rend le prochain placement immédiat.
func _poser_sans_balayage(p: Vector3) -> void:
	if p.distance_squared_to(global_position) > SAUT_LOIN * SAUT_LOIN and not OS.has_feature("web"):
		PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	global_position = p


func desactiver(rester_visible: bool = false) -> void:
	actif = false
	# à pied (sur le quai, dans la gare, dehors), il reste où on l'a laissé,
	# visible (retour d'utilisateur, 11/10/2026 : « mon skieur attend la rame au bord
	# du quai ; quand je quitte le mode skieur pour la conduire, il a
	# disparu ») ; à bord, il se fond dans les passagers
	visible = rester_visible and support == null
	set_process(false)
	chemin.clear()


## Chausser ou déchausser (bouton CHAUSSER, touche E) : renvoie la raison
## d'un refus, ou "".
func basculer_ski(forcer: bool = false) -> String:
	# assis en remontée : on ne chausse ni ne déchausse (il se retrouvait
	# debout sur le siège — retour d'utilisateur, 23/10/2026)
	if embarque:
		return "Pas pendant la remontée"
	lever()
	if _chute_t > 0.0:
		_chute_t = 0.0
		_relever()
	if chausse:
		chausse = false
		_v_ski = Vector3.ZERO
		en_vol = false
		velocity = Vector3.ZERO
		_penche = 0.0
		dernier_sol = global_position
		_apparence_ski()
		return ""
	if relief == null or not relief.pret or support != null:
		return "On chausse dehors, sur la neige"
	if not relief.dans_le_bloc(global_position.x, global_position.z):
		return "Hors du domaine"
	if not forcer and not dehors(relief):
		# dans un bâtiment : non ; SOUS la surface (on a traversé la montagne
		# à pied, là où le relief n'avait pas encore de collision) : on
		# remonte sur la neige (retour d'utilisateur, 08/10/2026 : « il croit que je suis
		# dedans et m'empêche de chausser »)
		var tp: Array = relief.terrain_piece(global_position.x, global_position.z)
		if not is_nan(float(tp[0])) and bool(tp[1]):
			return "On chausse dehors, sur la neige"
		global_position.y = relief.hauteur_sol(global_position.x, global_position.z) + 0.05
		velocity = Vector3.ZERO
	chausse = true
	chemin.clear()
	_cap_ski = _cap
	_pivot_vue = 0.0
	_v_ski = Vector3.ZERO
	en_vol = false
	# le sol sous les pieds, quai de gare compris : sur le relief, on passait
	# SOUS un quai surélevé et le siège ne nous prenait plus (Leissières en
	# haut — retour d'utilisateur, 25/10/2026)
	global_position.y = float(_sol_ski(global_position.x, global_position.z, global_position.y)[0])
	_apparence_ski()
	return ""


## S'asseoir sur un banc (mode BOUCLE) : debout devant l'assise, regard
## `cap` ; le corps recule au-dessus du banc, skis posés (cachés).
## Siège d'une remontée (VehiculeRemontee.pose_assise, echelle_assise, skis_assis) : même pose que les passagers
## dessinés du siège — goutte et T : pieds ramenés derrière le repose-pieds, skis dessous (22/12/2026).
var skis_assis_xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -RECUL_ASSIS))
var _images_assises: Dictionary = {}


func asseoir(cap: float, skis_aux_pieds: bool = false, pose: String = "assis", xf_corps: Transform3D = Transform3D.IDENTITY,
		skis_xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -RECUL_ASSIS))) -> void:
	if assis or (chausse and not skis_aux_pieds):
		return
	if _image_assise == null:
		_image_assise = SkieurMesh.passager("assis", "casque", SkieurMesh.materiau())
	var image: Mesh = _image_assise
	if pose != "assis":
		if not _images_assises.has(pose):
			_images_assises[pose] = SkieurMesh.passager_squelette(VehiculeRemontee.squelette_assis(pose), "assis", "casque",
					SkieurMesh.materiau())
		image = _images_assises[pose]
	assis = true
	_cap = cap
	cam_yaw = cap                  # la vue face à la marche, une fois assis
	cam_pitch = 0.10               # regard vers l'amont (la pente remplissait l'écran)
	velocity = Vector3.ZERO
	_corps.multimesh.mesh = image
	_corps.transform = xf_corps
	skis_assis_xf = skis_xf
	# au télésiège, chaussé : skis aux pieds, sous les pieds pendants (ils
	# disparaissaient — retour d'utilisateur, 23/10/2026) ; sinon posés
	_skis.visible = chausse
	if chausse:
		_skis.multimesh.mesh = _skis_pieds
		_skis.transform = skis_xf
	_visuel.rotation = Vector3(0.0, cap, 0.0)
	_skis.basis = Basis.IDENTITY
	_visuel.position = Vector3(sin(cap), 0.0, cos(cap)) * RECUL_ASSIS
	_poser_jambes()


func lever() -> void:
	if not assis:
		return
	assis = false
	_skis.visible = true
	_visuel.position = Vector3(0.0, Y_SKI if chausse else 0.0, 0.0)
	_visuel.rotation = Vector3.ZERO
	_skis.basis = Basis.IDENTITY
	_corps.multimesh.mesh = _image_glisse if chausse else _images[0]
	_skis.multimesh.mesh = _skis_main
	_apparence_ski()


## Vitesse de glisse (m/s), 0 à pied.
func vitesse_ski() -> float:
	return _v_ski.length() if chausse else 0.0


func _apparence_ski() -> void:
	_posture = 0
	_image_poussee = -1
	_corps.multimesh.mesh = _image_glisse if chausse else _images[0]
	_poser_batons(0)
	_corps.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, SkieurMesh.Y_CHAUSSURE if chausse else 0.0, 0.0))
	_skis.multimesh.mesh = _skis_main
	_skis.position = SkieurMesh.ANCRE_SKIS
	_skis.visible = not chausse
	_batons.visible = chausse
	_visuel.rotation = Vector3(0.0, _cap, 0.0)
	_skis.basis = Basis.IDENTITY
	_poser_jambes()
	_visuel.position.y = Y_SKI if chausse else 0.0


## Claquement sec d'un pas en chaussures de ski (retour d'utilisateur, 09/10/2026 : « quand
## je marche sur les escaliers le long du quai sans les skis, rajoute un
## claquement sec à chaque pas ») : sons de tools_sons_skieur.py, trois
## variantes au hasard, hauteur légèrement variée, son POSITIONNEL (on
## l'entend aussi en vue extérieure, plus faible au loin).
var _pas: AudioStreamPlayer3D = null
var _sons_pas: Array = []


func _claquer() -> void:
	if _pas == null:
		for k in range(3):
			var st: AudioStream = load("res://sounds/pas_chaussure_%d.wav" % (k + 1))
			if st != null:
				_sons_pas.append(st)
		_pas = AudioStreamPlayer3D.new()
		_pas.volume_db = -4.0
		_pas.unit_size = 4.0
		_pas.max_distance = 40.0
		if PNConstants.safari_web():
			_pas.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(_pas)
		_pas.position = Vector3(0.0, 0.1, 0.0)
	if _sons_pas.is_empty():
		return
	_pas.stream = _sons_pas[randi() % _sons_pas.size()]
	_pas.pitch_scale = randf_range(0.92, 1.08)
	_pas.play()


## Posture de glisse : 0 glisse, 1 schuss (recroquevillé), 2 chasse-neige
## (skis en V).
func _poser_posture(p: int) -> void:
	if p == _posture:
		return
	_posture = p
	_image_poussee = -1
	_corps.multimesh.mesh = [_image_glisse, _image_schuss, _image_chasse][p]
	_poser_batons(p)
	_poser_jambes()


## Image k du cycle de poussée : corps et bâtons (posture 3).
func _poser_poussee(k: int) -> void:
	if _posture == 3 and k == _image_poussee:
		return
	_posture = 3
	_image_poussee = k
	_corps.multimesh.mesh = _images_poussee[k]
	for b in range(2):
		var sx: float = -1.0 if b == 0 else 1.0
		var m: Vector3 = SkieurMesh.POUSSEE_MAINS[k]
		var t: Vector3 = SkieurMesh.POUSSEE_POINTES[k]
		_poser_un_baton(b, Vector3(sx * m.x, m.y, m.z), Vector3(sx * t.x, t.y, t.z))
	_poser_jambes()


## Bâton k de la main à la pointe (repère du corps) : chaussé debout, la main suit le haut du corps (_corps : buste
## et bassin inclinés au virage) et une pointe basse reste sur la neige.
func _poser_un_baton(k: int, main_p: Vector3, pointe: Vector3) -> void:
	_mains_b[k] = main_p
	_pointes_b[k] = pointe
	_baton_vers(k, main_p, pointe)


func _baton_vers(k: int, main_p: Vector3, pointe: Vector3) -> void:
	var ax: Vector3 = main_p - pointe
	var y: Vector3 = ax.normalized()
	var x: Vector3 = (Vector3.RIGHT - y * y.x).normalized()
	var z: Vector3 = x.cross(y)
	_batons.multimesh.set_instance_transform(k, Transform3D(
		Basis(x, y * (ax.length() / SkieurMesh.LONG_BATON), z), pointe))


## Bâtons selon la posture : en glisse et en chasse-neige plantés de part et
## d'autre ; en SCHUSS, poignées dans les mains devant le visage, bâtons
## serrés sous les bras, pointes vers l'arrière et un peu en l'air (retour d'utilisateur,
## 09/10/2026 : « en schuss les bâtons, c'est pas ça »).
func _poser_batons(p: int) -> void:
	for k in range(2):
		var sx: float = -1.0 if k == 0 else 1.0
		var main_p: Vector3 = Vector3(sx * 0.27, 0.945, -0.31)
		var pointe: Vector3 = Vector3(sx * 0.36, 0.0, 0.22)
		if p == 1:
			main_p = Vector3(sx * 0.15, 0.70, -0.46)
			pointe = Vector3(sx * 0.24, 0.86, 0.66)
		elif p == 2:
			main_p = Vector3(sx * 0.32, 0.84, -0.15)
			pointe = Vector3(sx * 0.52, 0.0, 0.30)
		_poser_un_baton(k, main_p, pointe)


## Tombé : skis déchaussés, à terre sur le dos CHUTE_S secondes.
func _chuter() -> void:
	chausse = false
	_v_ski = Vector3.ZERO
	en_vol = false
	velocity = Vector3.ZERO
	_penche = 0.0
	dernier_sol = global_position
	_chute_t = CHUTE_S
	_apparence_ski()
	_visuel.rotation = Vector3(-1.35, _cap, 0.25)
	_skis.basis = Basis.IDENTITY
	_visuel.position.y = 0.30
	chute.emit()


func _relever() -> void:
	_visuel.rotation = Vector3(0.0, _cap, 0.0)
	_skis.basis = Basis.IDENTITY
	_visuel.position.y = 0.0


## À terre ?
func a_terre() -> bool:
	return _chute_t > 0.0


# --- entrées -----------------------------------------------------------------------

var _retour_fenetre_ms: int = -100000
var _glisser_vue: bool = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_retour_fenetre_ms = Time.get_ticks_msec()


func _unhandled_input(event: InputEvent) -> void:
	if not actif:
		return
	# souris émulée à partir du premier doigt (iPad) : la vue se tourne au
	# doigt par CommandesSkieur, sinon le joystick la ferait tourner aussi
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouse and (doigts > 0 or Time.get_ticks_msec() / 1000.0 - tactile_t < 0.6):
		return
	# (premier déplacement d'un glisser : ignoré — il peut porter un saut du curseur fait bouton levé, et la vue
	# plongeait à la verticale sur un glisser horizontal ; essais à l'écran du 05/12/2026)
	if event is InputEventMouse and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) == 0:
		_glisser_vue = false
	elif event is InputEventMouseMotion and not _glisser_vue:
		_glisser_vue = true
		return
	if event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) != 0:
		# (fenêtre revenue au premier plan : le premier déplacement peut porter tout le chemin du curseur fait
		# ailleurs, la vue basculait à la verticale — essais à l'écran du 05/12/2026)
		if Time.get_ticks_msec() - _retour_fenetre_ms < 400:
			return
		tourner_vue(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomer(0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomer(1.0 / 0.88)


## Rotation de la vue (glissé de souris ou de doigt, en pixels).
func tourner_vue(d: Vector2) -> void:
	_vue_libre = 0.0
	_cam_v = 0.0
	_ecart_a_reprendre = true
	cam_yaw -= d.x * 0.006
	cam_pitch = clampf(cam_pitch - d.y * 0.005, _pitch_min(), _pitch_max())
	_vue_main_ski = chausse


## Regard vers le haut borné : en 3e personne, au-delà de ~14° la caméra
## passe sous les épaules et rase le sol (« la caméra se retrouve par
## terre ») ; en 1re personne, regard jusqu'à la verticale (retour d'utilisateur, 04/11/2026).
const PITCH_MIN: float = -1.20
const PITCH_VERTICALE: float = 1.55
func _pitch_min() -> float:
	return -PITCH_VERTICALE if premiere_personne else PITCH_MIN


func _pitch_max() -> float:
	return PITCH_VERTICALE if premiere_personne else 0.25


## Zoom de la 3e personne : rapport de distance (molette, pincement).
func zoomer(rapport: float) -> void:
	cam_dist = clampf(cam_dist * rapport, DIST_MIN, DIST_MAX)


## La vue revient DERRIÈRE le skieur qui marche (retour d'utilisateur, 16/11/2026, iPad : « quand je pivote à l'arrêt
## la caméra ne suit pas, au bout d'un moment j'avance de travers avec la caméra qui regarde pas où va le skieur,
## du coup je me prends des murs ou j'arrive pas à monter des escaliers »). Avant, elle gardait l'angle qu'elle
## avait avec la marche au départ : pouce poussé de côté, il marchait de côté, la vue restait à 90° pour toujours.
## Pas de suivi pendant VUE_MAIN_PAUSE après une rotation à la main (on regarde où l'on veut), ni quand il
## marche vers la caméra (elle ferait un demi-tour).
const SUIVI_RAIDEUR: float = 3.0        # s⁻¹
const SUIVI_V_MAX: float = deg_to_rad(90.0)
var _ecart_vue: float = 0.0
var _ecart_a_reprendre: bool = true
var _vue_main_ski: bool = false


const SUIVI_DEMI_TOUR: float = deg_to_rad(125.0)


func _suivre_marche(delta: float, dir: Vector3) -> void:
	if dir.length() < 0.08 or _vue_libre < VUE_MAIN_PAUSE:
		return
	var cap_marche: float = atan2(-dir.x, -dir.z)
	var e: float = wrapf(cap_marche - cam_yaw, -PI, PI)
	if absf(e) > SUIVI_DEMI_TOUR:
		return
	cam_yaw += clampf(e * minf(1.0, delta * SUIVI_RAIDEUR), -SUIVI_V_MAX * delta, SUIVI_V_MAX * delta)


# --- échelle des pylônes (demande d'utilisateur, 03/11/2026) -------------------------

const VITESSE_ECHELLE: float = 0.8    # m/s, à la main
const RECUL_ECHELLE: float = 0.32     # du corps à l'échelle
var _echelle_bas: Vector3 = Vector3.ZERO
var _echelle_haut: Vector3 = Vector3.ZERO
var _echelle_s: float = 0.0
var _echelle_auto: float = 0.0        # +1 monte, −1 descend tout seul (bouton), 0 : joystick


func sur_echelle() -> bool:
	return _echelle_haut != _echelle_bas


func echelle_en_haut() -> bool:
	return sur_echelle() and _echelle_s >= _echelle_bas.distance_to(_echelle_haut) - 0.01


## Prend l'échelle là où l'on est et monte, dans l'axe de l'échelle.
func prendre_echelle(py) -> void:    # PyloneRemontee ou PyloneTreillis (même contrat d'échelle)
	var n: Vector3 = (py.global_transform.basis.z * Vector3(1, 0, 1)).normalized() * RECUL_ECHELLE * (py.echelle_face if py is PyloneRemontee else 1.0)
	_echelle_haut = (py.global_transform * py.echelle_haut) + n
	_echelle_bas = py.echelle_a_hauteur(global_position.y) + n
	_echelle_s = 0.0
	_echelle_auto = 1.0
	lever()
	chemin.clear()
	support = null
	embarque = true
	velocity = Vector3.ZERO
	_cap = atan2(n.x, n.z)
	_visuel.rotation = Vector3(0.0, _cap, 0.0)
	_skis.basis = Basis.IDENTITY


## GRIMPER / DESCENDRE sur l'échelle : repart dans l'autre sens.
func sens_echelle() -> void:
	_echelle_auto = -1.0 if _echelle_auto > 0.0 or echelle_en_haut() else 1.0


func _grimper(delta: float) -> void:
	velocity = Vector3.ZERO
	var k: Vector2 = _clavier()
	var cmd: float = k.y if k.y != 0.0 else entree.y
	if absf(cmd) > 0.15:
		_echelle_auto = 0.0
	else:
		cmd = _echelle_auto
	var L: float = _echelle_bas.distance_to(_echelle_haut)
	_echelle_s = clampf(_echelle_s + cmd * VITESSE_ECHELLE * delta, 0.0, L)
	global_position = _echelle_bas.lerp(_echelle_haut, _echelle_s / maxf(L, 0.01))
	if _echelle_s <= 0.0 and cmd < 0.0:
		# revenu en bas : on lâche, un pas en arrière
		_echelle_bas = Vector3.ZERO
		_echelle_haut = Vector3.ZERO
		_echelle_auto = 0.0
		embarque = false
		dernier_sol = global_position


func _clavier() -> Vector2:
	var v: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	v += Vector2(float((touches_ext >> 3) & 1) - float((touches_ext >> 2) & 1),
		float(touches_ext & 1) - float((touches_ext >> 1) & 1))
	return v.limit_length(1.0)


# --- boucle --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("skieur_joueur", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	if not actif:
		return
	delta = minf(delta, 0.05)
	_porter()
	_aligner_capsule()
	if sur_echelle():
		_grimper(delta)
		_camera()
		return
	if embarque:
		# grande cabine (téléphériques, 3S) : on y marche (retour d'utilisateur du 25/11/2026 : « on ne peut pas se
		# déplacer à l'intérieur du 3S ni des téléphériques une fois embarqué ») ; RemonteesDomaine applique le pas
		pas_a_bord = Vector3.ZERO
		if marche_a_bord:
			var cmd_b: Vector2 = entree
			var k_b: Vector2 = _clavier()
			if k_b.length() > 0.0:
				cmd_b = k_b
			if absf(cmd_b.x) > 0.08:
				cam_yaw -= cmd_b.x * OMEGA_MARCHE * delta
			pas_a_bord = _direction(cmd_b)
			if pas_a_bord.length() > 0.05 and assis:
				lever()
		velocity = Vector3.ZERO
		_camera()
		return
	if _chute_t > 0.0:
		_chute_t -= delta
		if _chute_t <= 0.0:
			_relever()
		_camera()
		return
	var cmd: Vector2 = entree
	var k: Vector2 = _clavier()
	if k.length() > 0.0:
		cmd = k
	# repère figé pour le JOYSTICK tactile seulement : au clavier, Z avance
	# là où regarde la vue et la souris dirige, comme dans tous les jeux PC
	# — figé aussi au clavier, le skieur gardait l'ancienne direction quand
	# on tournait la vue à la souris en marchant (retour d'utilisateur, 15/10/2026 :
	# « sur le programme PC, c'est la galère entre les touches, la souris
	# et la vue, le skieur ne va pas où il faut »)
	_maj_pouce(delta, entree if k.length() == 0.0 else Vector2.ZERO)
	var maj: bool = Input.is_physical_key_pressed(KEY_SHIFT) or (touches_ext & 16) != 0
	# à pied : course par défaut, Maj inverse (marcher) ; joystick à fond : on court ; à ski : SCHUSS ou Maj
	var vite: bool = (course != maj) or entree.length() > 0.92
	if chausse:
		vite = schuss or maj or entree.length() > 0.92
		if not chemin.is_empty():
			if pilote_expert:
				cmd = _pilote_expert()
				vite = _pilote_schuss
			else:
				cmd = _pilote_ski()
		elif k.length() == 0.0 and entree.length() > 0.12:
			cmd = _cmd_joystick_ski()
		_glisser(delta, cmd, vite)
		_anti_piege(delta, cmd.length() > 0.05)
		_vue_libre += delta
		_camera_ski(delta)
		_camera()
		return
	if assis:
		if chemin.is_empty() and cmd.length() < 0.08:
			velocity = Vector3.ZERO
			_camera()
			return
		lever()
	if chemin.is_empty():
		cam_yaw -= cmd.x * OMEGA_MARCHE * delta
	var dir: Vector3 = _direction(cmd)
	# horizon : en marchant, la vue revient doucement à l'horizontale 3 s
	# après qu'on l'a tournée à la main
	_vue_libre += delta
	if cmd.length() > 0.08 and _vue_libre > 3.0:
		cam_pitch = move_toward(cam_pitch, -0.10 if premiere_personne else -0.28, delta * 0.35)
	if not chemin.is_empty():
		dir = _suivre_chemin()
		vite = course_auto
	# à bord du Funival : le pas de l'image, mesuré dans la caisse, borné à l'allure de la marche
	var sup_f: Node3D = support if support != null and support.has_meta("funival") else null
	var loc_f0: Vector3 = sup_f.global_transform.affine_inverse() * global_position if sup_f != null else Vector3.ZERO
	_marcher(delta, dir, vite)
	# Espace : se hisser sur l'obstacle devant soi (demande du 02/12/2026 : « remonter sur le quai du 3S »)
	var esp: bool = Input.is_physical_key_pressed(KEY_SPACE) or (touches_ext & 32) != 0
	if esp and not _espace_prec:
		hisser()
	_espace_prec = esp
	_anti_piege(delta, dir.length() > 0.05)
	if sup_f != null and support == sup_f:
		_borner_pas_bord(sup_f, loc_f0, delta)
	_trouver_support()
	_animer(delta, dir)
	_camera()


## Repère du pouce : pris sur la vue quand on pose le pouce (ou qu'on
## appuie sur une touche), figé tant qu'on tient, relâché après 0,2 s sans
## entrée.
func _maj_pouce(delta: float, cmd: Vector2) -> void:
	if cmd.length() > 0.08:
		if not _pouce_tenu:
			_ref_pouce = cam_yaw
			_pouce_tenu = true
		_pouce_lache_t = 0.0
	elif _pouce_tenu:
		_pouce_lache_t += delta
		if _pouce_lache_t > 0.2:
			_pouce_tenu = false


## Direction voulue (monde, horizontale) d'après la commande et la vue —
## celle du moment où l'on a posé le pouce (_maj_pouce).
func _direction(cmd: Vector2) -> Vector3:
	if absf(cmd.y) < 0.08:
		return Vector3.ZERO
	return Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)) * clampf(cmd.y, -1.0, 1.0)


var _pt_prec: Vector3 = Vector3.ZERO     # dernier point atteint (pour reculer)
## Rayon où un point de `chemin` est atteint (serré pour entrer dans une
## porte de rame : la baie ne laisse que 11 cm de chaque côté)
var tolerance_chemin: float = 0.35
var _prog_d: float = INF                 # meilleure distance au point visé
var _prog_t: float = 0.0                 # temps sans progrès


func _suivre_chemin() -> Vector3:
	var cible: Vector3 = chemin[0]
	var d: Vector3 = cible - global_position
	d.y = 0.0
	var dist: float = d.length()
	if dist < tolerance_chemin:
		_pt_prec = chemin.pop_front()
		_prog_d = INF
		_prog_t = 0.0
		return Vector3.ZERO
	# bloqué (un vantail qui s'ouvre, un coin) : après 2,5 s sans avancer,
	# on recule au point précédent et l'on réessaie
	if dist < _prog_d - 0.15:
		_prog_d = dist
		_prog_t = 0.0
	else:
		_prog_t += get_process_delta_time()
		if _prog_t > 2.5 and _pt_prec != Vector3.ZERO:
			chemin.push_front(_pt_prec)
			_pt_prec = Vector3.ZERO
			_prog_d = INF
			_prog_t = 0.0
			return Vector3.ZERO
	return d.normalized()


## Aide au contournement (retour d'utilisateur, 12/10/2026 : « quand le skieur sur
## le quai marche trop près du funi, il reste coincé contre ») : bloqué de
## face contre un angle (bout d'un pan de caisse au bord d'une baie de
## porte, chambranle, poteau), le glissement le long du mur ne donne rien —
## on essaie la marche voulue tournée de ±30°, ±50°, ±75°, et l'on prend la
## première direction libre, de préférence celle qui s'écarte de l'obstacle.
func _contourner(voulu: Vector3, nm: Vector3) -> void:
	# d'abord ressortir du renfoncement : 2 cm le long des normales de
	# contact (au bord d'une baie de porte ouverte, le bout du pan d'un côté,
	# le fond de la baie de l'autre : leur somme pointe vers le quai)
	var sortie: Vector3 = Vector3.ZERO
	for i in range(get_slide_collision_count()):
		var nk: Vector3 = get_slide_collision(i).get_normal()
		nk.y = 0.0
		sortie += nk
	var vn: Vector3 = Vector3(voulu.x, 0.0, voulu.z).normalized()
	if sortie.length() > 1e-3:
		sortie = sortie.normalized()
		if sortie.dot(vn) < -0.7:
			# obstacle pile en face (bout d'un pan au bord d'une baie) : on
			# s'écarte de 3 cm du côté OPPOSÉ à la poussée latérale — c'est
			# elle qui l'avait fait entrer de 3 cm dans l'embrasure
			var lat: Vector3 = vn - sortie * vn.dot(sortie)
			var cote: Vector3 = Vector3(-vn.z, 0.0, vn.x)
			if lat.length() > 1e-3 and lat.dot(cote) > 0.0:
				cote = -cote
			elif lat.length() <= 1e-3:
				cote = cote if not test_move(global_transform.translated(Vector3.UP * 0.02), cote * 0.05) else -cote
			if not test_move(global_transform.translated(Vector3.UP * 0.02), cote * 0.03):
				global_position += cote * 0.03
				return
		elif not test_move(global_transform.translated(Vector3.UP * 0.02), sortie * 0.02):
			global_position += sortie * 0.02
	var depart: Transform3D = global_transform.translated(Vector3.UP * 0.02)
	for a in [0.52, 0.87, 1.31]:
		var meilleur: Vector3 = Vector3.ZERO
		var score: float = -INF
		for sg in [1.0, -1.0]:
			var c: Vector3 = voulu.rotated(Vector3.UP, a * sg)
			if test_move(depart, c):
				continue
			var sc: float = c.normalized().dot(nm)
			if sc > score:
				score = sc
				meilleur = c
		if meilleur != Vector3.ZERO:
			global_position += meilleur
			return


var _pos_marche_prec: Vector3 = Vector3.ZERO
var _avance_moy: float = 0.0
var _marche_t: float = 0.0


## À la course (16 km/h depuis le 24/11/2026), le pas de physique est découpé : 7 cm par image, il ne montait plus
## l'escalier de la gare (0,6 m sur 1,9, bench_conduite) — la marche est détectée pas à pas, comme à 1,45 m/s.
var _frac_pas: float = 1.0        # part du pas du moteur faite par ce sous-pas (move_and_slide prend le pas du moteur)
## La course à 16 km/h, c'est dehors, sur le relief ; sur un sol bâti (gares, quais, escaliers, cabines) on court à
## l'allure d'avant : lancé à 16 km/h contre le limon d'un escalier de gare, il glissait le long et passait à côté
## (bench_conduite, 24/11/2026) — et on ne sprinte pas dans une gare.
const V_COURSE_BATI: float = 3.3
var sol_terrain: bool = true
var nom_sol: String = ""             # (diagnostic : corps ou forme du sol touché)


## Ouvrage devant (mur, escalier, quai, gare) dans les ~5 m : on ralentit AVANT d'y arriver, à l'allure du bâti
## (demande d'utilisateur du 24/11/2026 : « réduis la vitesse de course aux endroits critiques et à leur approche »).
var approche_bati: bool = false


func _ouvrage_devant(dir: Vector3) -> bool:
	if dir.length() < 0.05:
		return false
	var d: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized() * (2.5 + V_COURSE * 0.6)
	var espace: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for h in [0.35, 1.2]:
		var o: Vector3 = global_position + Vector3.UP * h
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(o, o + d, collision_mask, [get_rid()])
		var hit: Dictionary = espace.intersect_ray(rq)
		if hit.is_empty():
			continue
		var co: CollisionObject3D = hit["collider"] as CollisionObject3D
		if co == null or co.name == "SolAuMetre":
			continue
		var own: Object = co.shape_owner_get_owner(co.shape_find_owner(int(hit["shape"])))
		if own != null and (own as Node).has_meta("relief"):
			continue                   # (le relief qui monte devant : une pente, pas un ouvrage)
		return true
	return false


var _espace_prec: bool = false
const HISSER_MAX: float = 2.2


## Un obstacle à hauteur de genou dans le mètre devant lui (bouton SE HISSER des tablettes).
func obstacle_devant() -> bool:
	if not is_inside_tree() or not is_on_floor():
		return false
	var av: Vector3 = Vector3(-sin(_cap), 0.0, -cos(_cap))
	var a: Vector3 = global_position + Vector3.UP * (MARCHE_MAX + 0.08)
	var rq := PhysicsRayQueryParameters3D.create(a, a + av * 1.1, collision_mask, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(rq).is_empty()


## À pied, au sol : se hisse sur l'obstacle devant (là où il regarde), de la plus petite hauteur qui passe jusqu'à
## HISSER_MAX, gares comprises. Rien si le dessus n'est pas plat ou si la tête cogne. Vrai s'il est monté.
func hisser(essai: bool = false) -> bool:
	if chausse or embarque or assis or support != null or not is_on_floor() or _sur_quai_garde():
		return false
	var av: Vector3 = Vector3(-sin(_cap), 0.0, -cos(_cap))
	for h in [0.5, 0.8, 1.1, 1.4, 1.7, 2.0, HISSER_MAX]:
		for l in [0.30, 0.55, 0.85]:
			var y0: float = global_position.y
			var p0: Vector3 = global_position
			if _monter_marche(av * float(l), float(h), 0.85):
				if global_position.y > y0 + 0.12:
					if essai:                  # (bouton SE HISSER : seulement si l'on monterait vraiment)
						global_position = p0
						return true
					velocity = Vector3.ZERO
					dernier_sol = global_position
					hisse.emit()
					return true
				global_position = p0
	return false


func _marcher(delta: float, dir: Vector3, vite: bool) -> void:
	# (au départ, le sol est relu sous les pieds : arrêté, aucun contact ne le met à jour, et sol_terrain restait celui
	# d'avant — dans une gare on partait à 16 km/h, puis le premier contact du quai ramenait à 3,3 ; retour
	# d'utilisateur du 25/11/2026 : « en gare, quand on commence à avancer, il part à la vitesse de la lumière puis
	# ralentit »)
	if Vector2(velocity.x, velocity.z).length() < 1.0 and dir.length() > 0.05:
		_sonder_sol()
	approche_bati = vite and sol_terrain and support == null and _ouvrage_devant(dir)
	var n: int = clampi(ceili((V_COURSE if vite else V_MARCHE) * delta / 0.03), 1, 4)
	_frac_pas = 1.0 / n
	for _k in range(n):
		_marcher_pas(delta / n, dir, vite)
	_frac_pas = 1.0


## Sol juste sous les pieds, par un rayon : relief ou ouvrage (même règle que _lire_sol).
func _sonder_sol() -> void:
	var o: Vector3 = global_position + Vector3.UP * 0.3
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 1.5, collision_mask, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return
	var co: CollisionObject3D = hit["collider"] as CollisionObject3D
	if co == null:
		return
	if co.name == "SolAuMetre":
		sol_terrain = true
		return
	var own: Object = co.shape_owner_get_owner(co.shape_find_owner(int(hit["shape"])))
	sol_terrain = own != null and (own as Node).has_meta("relief")


## Sol sous les pieds : le relief (dehors) ou un ouvrage (gare, escalier, quai…) ; gardé tant qu'on ne touche rien.
func _lire_sol() -> void:
	for ic in range(get_slide_collision_count()):
		var c: KinematicCollision3D = get_slide_collision(ic)
		if c.get_normal().y < 0.7:
			continue
		var o: Object = c.get_collider()
		if o == null:
			continue
		nom_sol = String((o as Node).name)
		if (o as Node).name == "SolAuMetre":
			sol_terrain = true
			return
		var co: CollisionObject3D = o as CollisionObject3D
		if co == null:
			sol_terrain = false
			return
		var own: Object = co.shape_owner_get_owner(co.shape_find_owner(c.get_collider_shape_index()))
		if own != null:
			nom_sol += "/" + String((own as Node).name)
		sol_terrain = own != null and (own as Node).has_meta("relief")
		return


## Pas d'une image dans un véhicule du Funival qui roule, borné dans le plan de la caisse (x, z) à 1,25 × V_MARCHE : les
## « marches montées » (_monter_marche, +0,2 m par sous-pas) et les contournements, sur une caisse penchée et déplacée à
## chaque image, le faisaient filer de 4 à 5 m/s vers le bas de la caisse, par bonds de 0,6 m (bench_funival_3d,
## 17/12/2026). La hauteur (marches) n'est pas bornée.
func _borner_pas_bord(sup: Node3D, loc0: Vector3, delta: float) -> void:
	var xf: Transform3D = sup.global_transform
	var loc1: Vector3 = xf.affine_inverse() * global_position
	var pas: Vector2 = Vector2(loc1.x - loc0.x, loc1.z - loc0.z)
	var maxi: float = V_MARCHE * 1.25 * delta
	if pas.length() <= maxi:
		return
	pas = pas.normalized() * maxi
	global_position = xf * Vector3(loc0.x + pas.x, loc1.y, loc0.z + pas.y)


var _vh_bord: Vector3 = Vector3.ZERO      # pas à bord du Funival : vitesse horizontale voulue (sans le plaquage)
var _vn_bord: float = 0.0                 # et vitesse le long de la normale du plancher


func _marcher_pas(delta: float, dir: Vector3, vite: bool) -> void:
	# (immobile sur le plancher du Funival, porté par son véhicule : pas de pas de physique — le sol en gradins, vu de la
	# capsule inclinée, le faisait glisser vers les portes ouvertes et il restait sur le quai — 09/11/2026)
	if support != null and support.has_meta("funival") and dir.length() < 0.05 and is_on_floor():
		velocity = Vector3.ZERO
		_vh_bord = Vector3.ZERO
		return
	# (immobile dans une voiture de train : pas de pas de physique non plus, et sa place dans la voiture est tenue — sur
	# une voie en pente, chaque pas le remontait d'une fraction de millimètre vers le haut de la pente : 0,2 à 0,4 m par
	# tronçon du Montenvers, à la montée comme à la descente, rien sur le plat — banc des trains, tour de ligne, 14/12/2026)
	if support != null and support.has_meta("rame_de_train") and dir.length() < 0.05 and is_on_floor() and velocity.y <= 0.0:
		velocity = Vector3.ZERO
		if _ancre_support != support or global_position != _ancre_monde:
			_ancre_support = support
			_ancre_loc = support.global_transform.affine_inverse() * global_position
			_ancre_monde = global_position
		return
	_ancre_support = null
	# (dans un véhicule du Funival, au pas : on ne court pas dans une caisse en gradins qui roule)
	var v_cible: Vector3 = dir * ((V_COURSE if sol_terrain and support == null and not approche_bati else V_COURSE_BATI)
		if vite and not (support != null and support.has_meta("funival")) else V_MARCHE)
	var vh0: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if support != null and support.has_meta("funival"):
		vh0 = _vh_bord
	# la vitesse (norme) monte à ACCEL et descend à DECEL ; la direction suit la commande vite (un piéton tourne sur
	# place, il ne dérape pas) ; demi-tour : il freine d'abord
	var s0: float = vh0.length()
	var s1: float = v_cible.length()
	var vh: Vector3
	if s0 < 0.05 or s1 < 0.05:
		vh = vh0.move_toward(v_cible, (ACCEL if s1 > s0 else DECEL) * delta)
	elif vh0.dot(v_cible) < -0.3 * s0 * s1:
		vh = vh0.move_toward(Vector3.ZERO, DECEL * delta)
	else:
		# rotation dans le plan horizontal par l'angle (Vector3.slerp de deux directions presque parallèles
		# donne un axe mal normalisé en simple précision : « axis must be normalized »)
		var a: float = lerp_angle(atan2(vh0.x, vh0.z), atan2(v_cible.x, v_cible.z), minf(1.0, 10.0 * delta))
		var u: Vector3 = Vector3(sin(a), 0.0, cos(a))
		vh = u * move_toward(s0, s1, (ACCEL if s1 > s0 else DECEL) * delta)
	velocity.x = vh.x
	velocity.z = vh.z
	if is_on_floor():
		velocity.y = minf(velocity.y, 0.0) - G * delta * 0.1
	else:
		velocity.y -= G * delta
	# dans un véhicule du Funival (incliné de 15 à 25° en ligne) : le pas se fait dans le plan du plancher, plaqué contre
	# lui ; la pesanteur du monde, glissée le long des paliers penchés, le faisait filer vers le bas de la caisse
	# (15 m en 3 s au lieu de 4 à reculons) ou le retenait au pied d'une volée en montant (bench_funival_3d, 17/12/2026)
	if support != null and support.has_meta("funival"):
		var up_v: Vector3 = up_direction.normalized()
		# (plan du sol sous les pieds — palier penché ou volée — et non celui de la caisse : dans le plan de la caisse, le
		# piéton butait au bord d'un palier en descendant)
		var n_sol: Vector3 = get_floor_normal() if is_on_floor() else up_v
		var vp: Vector3 = vh - n_sol * vh.dot(n_sol)
		if vp.length() > 1e-4:
			vp = vp.normalized() * vh.length()
		velocity = vp + (n_sol * -0.3 if is_on_floor() else up_v * (minf(_vn_bord, 0.0) - G * delta))
		_vn_bord = velocity.dot(up_v)
	else:
		_vn_bord = 0.0
	_vh_bord = vh
	var avant: Vector3 = global_position
	velocity *= _frac_pas
	move_and_slide()
	velocity /= _frac_pas
	_lire_sol()
	# contremarche : bloqué par un « mur » alors qu'on avance → monter
	var fait: Vector3 = global_position - avant
	fait.y = 0.0
	var voulu: Vector3 = v_cible * delta
	# progression NETTE dans la direction voulue (moyenne sur ~0,3 s) : contre
	# un angle, il avançait de 2 cm puis était repoussé de 2 cm, image après
	# image — immobile sans jamais paraître bloqué
	if voulu.length() > 1e-4:
		var net: Vector3 = global_position - _pos_marche_prec
		net.y = 0.0
		_avance_moy = lerpf(_avance_moy, net.dot(voulu.normalized()) / maxf(delta, 1e-3), minf(1.0, delta * 4.0))
		# (seuil plafonné : à la course, 16 km/h, les marches ralentissent au-delà du quart de la vitesse et il
		# « contournait » l'escalier au lieu de le monter — 24/11/2026)
		if _avance_moy < minf(0.25 * v_cible.length(), 0.5) and _marche_t > 0.4:
			# (une marche devant se monte avant de se contourner : il oscillait de 3 cm de côté devant la 6e marche de la
			# gare du funiculaire, sans fin — bench_conduite, 02/12/2026)
			if _monter_marche_au_mieux(voulu):
				velocity.x = v_cible.x
				velocity.z = v_cible.z
			else:
				_contourner(voulu, _normale_obstacle())
		_marche_t += delta
	else:
		_avance_moy = 0.0
		_marche_t = 0.0
	_pos_marche_prec = global_position
	if voulu.length() > 1e-4 and fait.length() < voulu.length() * 0.5:
		# marche montée par le haut ; si la tête cogne, de moins en moins haut (les
		# marches du quai font 7 cm) — contre la rame, soulevé de 40 cm, il heurtait
		# le flanc bombé de la caisse et restait coincé devant chaque marche (retour
		# d'utilisateur, 12/10/2026). Plus de condition « contre un mur » : la tête
		# qui touche ne compte pas comme un mur, et il s'arrêtait net (02/11/2026)
		var monte: bool = _monter_marche_au_mieux(voulu)
		if monte:
			# (la contremarche heurtée avait annulé la vitesse : marche montée, on garde l'allure — sans quoi, avec
			# l'accélération d'un piéton, chaque marche repartait de zéro)
			velocity.x = v_cible.x
			velocity.z = v_cible.z
		if not monte \
				and not (grimpe and not _sur_quai_garde() and support == null and not chausse and _monter_marche(voulu, GRIMPE_MAX, 0.6)):
			# pas une marche : on glisse le long du mur (porte-skis abordé
			# presque de face, contremarche, chambranle) — move_and_slide
			# s'arrêtait net quand le mur était presque perpendiculaire à la
			# marche ; second passage avec la vitesse projetée sur le mur
			var nm: Vector3 = _normale_obstacle()
			if nm.length() > 1e-4:
				var glisse: Vector3 = voulu - nm * voulu.dot(nm)
				glisse.y = 0.0
				# pas de côté kinématique (un move_and_slide de plus restait
				# collé : déjà en contact, le balayage s'arrête à t = 0) ;
				# l'essai se fait 2 cm au-dessus du sol, sinon le contact au
				# sol compte déjà comme un obstacle
				# glissement qui n'avance presque pas (mur de face : il ne
				# reste que la poussée de côté, qui l'enfonçait dans le
				# renfoncement d'une porte) → contournement
				if glisse.length() >= voulu.length() * 0.5 \
						and not test_move(global_transform.translated(Vector3.UP * 0.02), glisse):
					global_position += glisse
				else:
					_contourner(voulu, nm)
	if is_on_floor():
		_chute = 0.0
		if support == null and get_floor_normal().y > 0.9:
			_sol_stable += delta
			if _sol_stable > 0.6:
				dernier_sol = global_position     # sol fixe depuis un moment
		else:
			_sol_stable = 0.0
	else:
		_sol_stable = 0.0
		if _chute == 0.0:
			_depart_chute = global_position
		_chute += delta
		if _chute > 2.5 and global_position.distance_to(_depart_chute) < 0.5:
			# « en chute » sans avoir bougé : pris dans le décor, pas dans le vide. Il repartait
			# au dernier sol sûr, parfois à 3 km : on le repose à côté s'il y a de la place
			var a_cote: Vector3 = _place_libre()
			if a_cote != Vector3.ZERO:
				global_position = a_cote
				velocity = Vector3.ZERO
				support = null
				_chute = 0.0
				degagements += 1
				return
		if _chute > 2.5:
			# tombé dans un trou (fosse, vide) : retour au dernier sol sûr ;
			# au troisième rattrapage en 30 s, au refuge (gare)
			var t: float = Time.get_ticks_msec() / 1000.0
			_chutes = _chutes.filter(func(x): return t - float(x) < 30.0)
			_chutes.append(t)
			var ou: Vector3 = dernier_sol if dernier_sol != Vector3.ZERO else refuge
			if _chutes.size() >= 3 and refuge != Vector3.ZERO:
				ou = refuge
				_chutes.clear()
			# (en réseau : à côté d'un autre joueur, sur notre neige, plutôt qu'au dernier endroit, qui peut retomber dans le
			# même trou — demande du 03/12/2026)
			if pres_d_un_joueur.is_valid():
				var pj: Vector3 = pres_d_un_joueur.call(global_position)
				if pj != Vector3.INF:
					ou = pj
					dernier_sol = pj
			if ou == Vector3.ZERO:
				ou = _depart_chute      # ni sol sûr ni refuge : là où la chute a commencé
				                        # (avant : l'origine du monde, la gare basse)
			global_position = ou + Vector3(0.0, 0.3, 0.0)
			velocity = Vector3.ZERO
			support = null
			_chute = 0.0
			repeche.emit()


## Normale horizontale de ce qui gêne (mur, marche, tête qui touche) : ZERO si rien.
func _normale_obstacle() -> Vector3:
	var somme: Vector3 = Vector3.ZERO
	for i in range(get_slide_collision_count()):
		var n: Vector3 = get_slide_collision(i).get_normal()
		if n.y < 0.7:
			somme += Vector3(n.x, 0.0, n.z)
	return somme.normalized() if somme.length() > 1e-3 else Vector3.ZERO


func _monter_marche_au_mieux(voulu: Vector3) -> bool:
	for h in [MARCHE_MAX, 0.30, 0.22, 0.15, 0.08]:
		if _monter_marche(voulu, h):
			return true
	return false


## Le filet : on commande un déplacement, il n'a pas bougé de 10 cm en 1,2 s, et aucune
## des 8 directions n'est libre, ni au sol ni à hauteur de marche (corps pris dans le décor,
## par exemple une plateforme de gare construite autour de lui). Contre un simple mur, une
## direction reste libre : rien ne se passe. Il est reposé à l'endroit libre le plus proche.
## Jamais de renvoi lointain tout de suite (il sautait à 3 km) : au-delà de REPLI_PROCHE, on
## reste là et on le signale ; le refuge seulement après PIEGE_REFUGE_S de commande sans
## issue, faute de quoi le joueur devrait relancer la partie.
const PIEGE_S: float = 1.2
const REPLI_PROCHE: float = 5.0
const PIEGE_REFUGE_S: float = 6.0
var _piege_t: float = 0.0
var _piege_long: float = 0.0
var _piege_p: Vector3 = Vector3.ZERO
var degagements: int = 0
var pieges_sans_issue: int = 0


func _anti_piege(delta: float, commande: bool) -> void:
	if not commande or global_position.distance_to(_piege_p) > 0.10:
		_piege_t = 0.0
		_piege_long = 0.0
		_piege_p = global_position
		return
	_piege_t += delta
	if _piege_t < PIEGE_S:
		return
	_piege_long += _piege_t
	_piege_t = 0.0
	# (corps enfoncé dans un ouvrage : les essais ci-dessous passent, la marche non)
	if not _corps_enfonce():
		for h in [0.02, MARCHE_MAX]:
			var ici: Transform3D = global_transform.translated(Vector3.UP * h)
			if test_move(ici, Vector3.ZERO):
				continue
			for k in range(8):
				var a: float = k * TAU / 8.0
				if not test_move(ici, Vector3(cos(a), 0.0, sin(a)) * 0.06):
					return
	var ou: Vector3 = _place_libre()
	if ou == Vector3.ZERO and dernier_sol != Vector3.ZERO and global_position.distance_to(dernier_sol) > 0.3 			and global_position.distance_to(dernier_sol) < REPLI_PROCHE:
		ou = dernier_sol
	if ou == Vector3.ZERO and _piege_long >= PIEGE_REFUGE_S:
		ou = refuge
	if ou == Vector3.ZERO:
		pieges_sans_issue += 1
		push_warning("[Skieur] coincé sans place libre proche en %s" % global_position)
		return
	global_position = ou
	velocity = Vector3.ZERO
	support = null
	_piege_long = 0.0
	degagements += 1


## Le corps, aminci de 5 cm et relevé de 15 cm (ni le sol ni un mur longé ne comptent), touche-t-il encore ?
func _corps_enfonce() -> bool:
	var c: CapsuleShape3D = CapsuleShape3D.new()
	c.radius = RAYON - 0.05
	c.height = maxf(TAILLE - 0.15, c.radius * 2.0)
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (0.15 + c.height * 0.5))
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Sols superposés à la verticale de (x, z), de y_haut à y_bas (relief, plancher d'édifice, quai, toit…), du plus haut au
## plus bas : ceux où le skieur tient debout, le corps hors de tout et `libre` m sans rien au-dessus de la tête.
func sols_debout(x: float, z: float, y_haut: float, y_bas: float, libre: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var espace: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var c: CapsuleShape3D = CapsuleShape3D.new()
	# (aminci de 5 cm, comme _corps_enfonce : un mur longé ne compte pas)
	c.radius = RAYON - 0.05
	c.height = TAILLE + libre - 0.12
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	var y: float = y_haut
	for _k in range(32):
		if y <= y_bas:
			break
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, y_bas, z), collision_mask, [get_rid()])
		# (une plateforme de gare a sa face utile tournée vers le bas ; elle porte quand même)
		rq.hit_back_faces = true
		var h: Dictionary = espace.intersect_ray(rq)
		if h.is_empty():
			break
		var sol: Vector3 = h["position"]
		y = sol.y - 0.05
		if (h["normal"] as Vector3).y < 0.7:
			continue
		# (capsule relevée de 12 cm : ni le sol ni sa pente ne comptent)
		q.transform = Transform3D(Basis.IDENTITY, sol + Vector3.UP * (0.12 + c.height * 0.5))
		if espace.intersect_shape(q, 1).is_empty():
			out.append(sol.y)
	return out


## Dans quelque chose : la capsule touche dès qu'on la bouge de 5 cm, de tous côtés (un mur d'un seul côté n'y suffit pas).
func enferme() -> bool:
	var xf: Transform3D = global_transform.translated(Vector3.UP * 0.08)
	for d in [Vector3(0.05, 0, 0), Vector3(-0.05, 0, 0), Vector3(0, 0, 0.05), Vector3(0, 0, -0.05), Vector3.UP * 0.05]:
		if not test_move(xf, d):
			return false
	return true


## Place libre au niveau du sol (au plus `haut_max` au-dessus du relief : quai, neige ; pas un toit), la plus proche,
## dans `rayon` m ; Vector3.INF si aucune.
func place_au_sol(relief: Node, haut_max: float, rayon: float) -> Vector3:
	var p: Vector3 = global_position
	var espace: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for r in [0.0, 1.5, 3.0, 4.5, 6.0, 8.0, 10.0, 13.0, 16.0, 20.0, 25.0, 30.0]:
		if r > rayon:
			break
		var n: int = 1 if r == 0.0 else 16
		for k in range(n):
			var a: float = k * TAU / n
			var x: float = p.x + cos(a) * r
			var z: float = p.z + sin(a) * r
			var g: float = float(relief.call("hauteur_sol", x, z))
			# (le rayon part SOUS le plafond admis : un toit plus haut n'est jamais vu)
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				Vector3(x, g + haut_max, z), Vector3(x, g - 1.0, z), collision_mask, [get_rid()])
			rq.hit_back_faces = true
			var h: Dictionary = espace.intersect_ray(rq)
			if h.is_empty() or (h["normal"] as Vector3).y < 0.7:
				continue
			var sur: Vector3 = (h["position"] as Vector3) + Vector3.UP * 0.05
			var xf: Transform3D = Transform3D(global_transform.basis, sur + Vector3.UP * 0.08)
			# (et la tête libre : pas sous un plancher plus bas que lui)
			if not test_move(xf, Vector3.UP * 0.01) and not test_move(xf, Vector3(0.05, 0.0, 0.0)) \
					and not test_move(xf, Vector3(-0.05, 0.0, 0.0)) and not test_move(xf, Vector3(0.0, 0.0, 0.05)) \
					and not sols_debout(x, z, sur.y + 0.3, sur.y - 0.3, 0.3).is_empty():
				return sur
	return Vector3.INF


func _place_libre() -> Vector3:
	var p: Vector3 = global_position
	var espace: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for r in [0.2, 0.4, 0.6, 0.9, 1.3, 1.8, 2.5]:
		for k in range(16):
			var a: float = k * TAU / 16.0
			for dy in [0.0, 0.4, 0.8, -0.4, 1.3, 1.8, 2.4, 3.0]:
				var c: Vector3 = p + Vector3(cos(a) * r, dy, sin(a) * r)
				var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					c + Vector3.UP * 0.3, c + Vector3.DOWN * 0.6, collision_mask, [get_rid()])
				# (une plateforme de gare a sa face utile tournée vers le bas ; elle porte quand même)
				rq.hit_back_faces = true
				var h: Dictionary = espace.intersect_ray(rq)
				if h.is_empty() or (h["normal"] as Vector3).y < 0.7:
					continue
				var sur: Vector3 = (h["position"] as Vector3) + Vector3.UP * 0.03
				# testé un peu au-dessus : sur une pente, le moindre pas de côté touche le sol
				var xf: Transform3D = Transform3D(global_transform.basis, sur + Vector3.UP * 0.08)
				if not test_move(xf, Vector3.UP * 0.01) and not test_move(xf, Vector3(0.05, 0.0, 0.0)) \
						and not test_move(xf, Vector3(-0.05, 0.0, 0.0)):
					return sur
	return Vector3.ZERO


## Monte une marche (≤ MARCHE_MAX) : soulever, avancer, reposer.
var debug_marche: String = ""


func _monter_marche(pas: Vector3, haut_max: float = MARCHE_MAX, plat_min: float = 0.9) -> bool:
	var xf: Transform3D = global_transform
	var haut: Vector3 = Vector3.UP * haut_max
	var col_p: KinematicCollision3D = KinematicCollision3D.new()
	if test_move(xf, haut, col_p):
		debug_marche = "plafond"
		if OS.is_debug_build() and col_p.get_collider() != null:
			var op: Object = col_p.get_collider()
			var ownp: Object = (op as CollisionObject3D).shape_owner_get_owner(
				(op as CollisionObject3D).shape_find_owner(col_p.get_collider_shape_index()))
			debug_marche += " (%s, y %.2f)" % [(ownp as Node).name if ownp else "?",
				col_p.get_position().y - global_position.y]
		return false
	# assez loin pour que le centre soit au-dessus de la marche
	var av: Vector3 = pas.normalized() * maxf(pas.length(), RAYON + 0.06)
	var xf_h: Transform3D = xf.translated(haut)
	var col_h: KinematicCollision3D = KinematicCollision3D.new()
	if test_move(xf_h, av, col_h):
		debug_marche = "bloqué en haut"
		if OS.is_debug_build() and col_h.get_collider() != null:
			var o: Object = col_h.get_collider()
			var own: Object = (o as CollisionObject3D).shape_owner_get_owner(
				(o as CollisionObject3D).shape_find_owner(col_h.get_collider_shape_index()))
			debug_marche += " (%s, n %.2f, y %.2f)" % [(own as Node).name if own else "?",
				col_h.get_normal().y, col_h.get_position().y - global_position.y]
		return false
	var xf_a: Transform3D = xf_h.translated(av)
	var col: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(xf_a, Vector3.DOWN * (haut_max + 0.02), col):
		debug_marche = "rien dessous"
		return false
	# sol plat à l'aplomb du centre (pas une paroi de rame en pente, pas
	# le dessus d'une main courante)
	var bas: Vector3 = xf_a.origin + col.get_travel()
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		bas + Vector3.UP * 0.30, bas + Vector3.DOWN * 0.15, collision_mask, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
	if hit.is_empty() or (hit["normal"] as Vector3).y < plat_min:
		debug_marche = "pas de sol plat"
		return false
	debug_marche = "ok"
	global_position = xf_a.origin + col.get_travel()
	return true


## Emporté par la voiture : on lui applique le déplacement de la voiture
## depuis l'image précédente (position et cap). Y compris le RETOURNEMENT
## de la rame au changement de sens en gare (le simulateur la fait pivoter
## de 180° pour mettre la cabine de conduite à l'avant) : il reste à sa
## place dans sa voiture. Un grand saut (rame replacée ailleurs, nouveau
## voyage) ne l'emporte pas.
func _porter() -> void:
	if not is_instance_valid(support):
		support = null
		return
	var xf: Transform3D = support.global_transform
	# immobile dans une voiture de train (_marcher_pas) : reposé à sa place dans la voiture, sans cumul d'une image à
	# l'autre ; déplacé par autre chose entre-temps (point de départ, banc), il n'y est plus tenu
	if _ancre_support == support and global_position == _ancre_monde and xf.origin.distance_to(_support_xf.origin) < 60.0:
		var dl0: float = wrapf(atan2((xf.basis * _support_xf.basis.inverse()).z.x, (xf.basis * _support_xf.basis.inverse()).z.z), -PI, PI)
		if is_finite(dl0):
			cam_yaw += dl0
			_cap += dl0
		global_position = xf * _ancre_loc
		_ancre_monde = global_position
		_support_xf = xf
		return
	_ancre_support = null
	# (par différences au support : à 5 km de l'origine, comme le Funival, composer les transformées en flottants 32 bits
	# faisait dériver le skieur immobile de 2,5 cm/s vers les portes)
	var d: Transform3D = Transform3D(xf.basis * _support_xf.basis.inverse(), Vector3.ZERO)
	var p: Vector3 = xf.origin + d.basis * (global_position - _support_xf.origin)
	if p.distance_to(global_position) < 60.0:
		global_position = p
		var dl: float = wrapf(atan2(d.basis.z.x, d.basis.z.z), -PI, PI)
		if is_finite(dl):
			cam_yaw += dl
			_cap += dl
	else:
		support = null
	_support_xf = xf


## Dans une voiture, la capsule prend l'INCLINAISON de la voiture, et le
## « haut » de la marche aussi (08/10/2026) : à mi-tunnel la caisse penche de
## 16,7° (pente 30 %) ; porte-skis et bancs, fixés au plancher, penchent avec
## elle. Une capsule verticale dans le monde avait son haut décalé de 50 cm
## vers le bas de la pente et accrochait le haut des porte-skis — « bloqué
## par les derniers porte-skis, je ne peux pas accéder à l'avant ».
func _aligner_capsule() -> void:
	if _capsule == null:
		return
	var b: Basis = Basis.IDENTITY
	if support != null and is_instance_valid(support):
		b = support.global_transform.basis.orthonormalized()
	_capsule.transform = Transform3D(b, b * Vector3(0.0, TAILLE * 0.5, 0.0))
	up_direction = b.y.normalized()


## Le sol sous ses pieds (rayon vertical : immobile, il n'y a pas de
## contact de glissement) : une voiture, ou le décor.
func _trouver_support() -> void:
	if not is_on_floor():
		return
	var p: Vector3 = global_position
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		p + Vector3.UP * 0.30, p + Vector3.DOWN * 0.35, collision_mask, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return
	var trouve: Node3D = null
	var o: Object = hit["collider"]
	if o != null and o is Node and (o as Node).has_meta("vehicule") \
			and is_instance_valid((o as Node).get_meta("vehicule")):
		trouve = (o as Node).get_meta("vehicule") as Node3D
	else:
		# le quai est au niveau du plancher de la rame : dans la baie d'une
		# porte, le rayon touchait la rampe du quai un peu au-dessus du
		# seuil → plus de support, la rame repartait sans lui ou le
		# « percutait » (retour d'utilisateur, 13/10/2026 : « passé à travers
		# la cloison, portes fermées, coincé dans le quai »). Une voiture
		# juste sous ses pieds, et lui dans sa caisse, reste son support
		rq.collision_mask = CollisionsJeu.COUCHE_VEHICULE
		var hv: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
		if not hv.is_empty() and (hv["position"] as Vector3).y > (hit["position"] as Vector3).y - 0.15:
			var ov: Object = hv["collider"]
			if ov != null and ov is Node and (ov as Node).has_meta("vehicule") \
					and is_instance_valid((ov as Node).get_meta("vehicule")):
				var vv: Node3D = (ov as Node).get_meta("vehicule") as Node3D
				if absf((vv.global_transform.affine_inverse() * p).x) < 1.70:
					trouve = vv
	# dans une voiture de train, il reste porté tant qu'il est dans sa caisse, quoi que touche le rayon (banc des trains
	# du 11/12/2026 : au départ du Montenvers, le rayon touchait le quai, le piéton perdait son support et la rame
	# repartait sans lui, 49 m après l'arrêt)
	if trouve == null and support != null and is_instance_valid(support) and support.has_meta("rame_de_train"):
		var loc_t: Vector3 = support.global_transform.affine_inverse() * p
		if absf(loc_t.x) < 1.70 and loc_t.y > -0.5 and loc_t.y < 3.0:
			trouve = support
	# de même dans la caisse d'un véhicule du Funival : en marchant au départ de la gare aval, le rayon touchait
	# parfois autre chose que la caisse, le support tombait, Funival._garde_plancher le remettait APRÈS le déplacement
	# de l'image — perdu à chaque image : le piéton restait sur place dans le monde, filait vers le bout de la caisse à
	# la vitesse du véhicule (19 à 26 m en 3 s au lieu de 10) et en sortait dans le tunnel (bench_funival_3d, 17/12/2026)
	if trouve == null and support != null and is_instance_valid(support) and support.has_meta("funival"):
		var loc_f: Vector3 = support.global_transform.affine_inverse() * p
		if absf(loc_f.x) < VehiculeFunival.DEMI_LARGEUR + 0.1 and absf(loc_f.z) < VehiculeFunival.DEMI_L \
				and loc_f.y > -0.5 and loc_f.y < VehiculeFunival.H_TOIT:
			trouve = support
	if trouve != support:
		if trouve != null and support == null and _cabine_fermee(trouve):
			_sortir_cabine_fermee(trouve)
			return
		if support != null:
			_support_quitte = support
			_support_quitte_ms = Time.get_ticks_msec()
		support = trouve
		if support != null:
			_support_xf = support.global_transform


## Cabine de remontée aux portes fermées où il n'était pas : il en a traversé la paroi (6 cm, poussé contre le bord du
## quai par une cabine qui tourne). Elle devenait son support et l'emmenait en ligne, debout, sans qu'il soit compté à
## bord (Grangettes, télécabine de 10 places ; 400 m une fois). Il n'y entre plus : reposé dehors.
var _support_quitte: Node3D = null
var _support_quitte_ms: int = -100000
var cabines_refusees: int = 0


func _cabine_fermee(c: Node3D) -> bool:
	if not c.has_meta("portes"):
		return false
	# (en gare seulement : en ligne, on n'y est que parce qu'on y est monté ; téléphérique : on y est debout, libre)
	var lg: LigneRemontee = c.get_parent() as LigneRemontee
	if lg == null or lg.vaetvient() or lg.zone_vehicule(int(String(c.name).trim_prefix("Corps_"))) == "ligne":
		return false
	for cs in c.get_meta("portes"):
		if (cs as CollisionShape3D).disabled:
			return false
	# (il y était l'instant d'avant : un rayon a touché autre chose, il y reste)
	if is_instance_valid(_support_quitte) and _support_quitte == c and Time.get_ticks_msec() - _support_quitte_ms < 1500:
		return false
	# (sur le toit : ce n'est pas une entrée)
	return _dans_cabine(c, global_position)


func _dans_cabine(c: Node3D, p: Vector3) -> bool:
	var porte: CollisionShape3D = (c.get_meta("portes") as Array)[0]
	var t: Vector3 = (porte.shape as BoxShape3D).size
	var l: Vector3 = c.global_transform.affine_inverse() * p
	return absf(l.x) < absf(porte.position.x) and absf(l.z) < t.z * 0.5 and l.y > porte.position.y - t.y * 0.5 - 0.3 \
			and l.y < porte.position.y


func _sortir_cabine_fermee(c: Node3D) -> void:
	cabines_refusees += 1
	velocity = Vector3.ZERO
	if dernier_sol != Vector3.ZERO and dernier_sol.distance_to(global_position) < 4.0 and not _dans_cabine(c, dernier_sol):
		global_position = dernier_sol
		return
	# (pas de sol sûr tout près : devant la porte)
	var porte: CollisionShape3D = (c.get_meta("portes") as Array)[0]
	var l: Vector3 = c.global_transform.affine_inverse() * global_position
	l.x = signf(porte.position.x) * (absf(porte.position.x) + RAYON + 0.10)
	global_position = c.global_transform * l


# --- glisse ---------------------------------------------------------------------------

## Un pas de glisse. `cmd` : x virage (droite +), y + pousser / − chasse-neige.
## Le skieur reste posé sur le sol affiché (ReliefBuilder.hauteur_sol) ; sa
## vitesse est dans le plan de la pente : la pesanteur la tire vers le bas,
## les carres absorbent ce qui part en travers des skis, la neige et l'air
## la freinent.
## Chasse-neige automatique (s) : posé à l'arrêt au lâcher d'une perche, il
## tient sur la pente tant que le joueur ne commande rien.
var frein_auto: float = 0.0


## Sauts (retour d'essai PC du 29/11/2026 : « faut suivre la physique quand on skie : si j'arrive trop vite sur une
## bosse, ça décolle avec les lois physiques ») : sur le sol, la vitesse est dans le plan de la pente ; si le point
## balistique au bout du pas (p + v·dt − g·dt²/2) passe au-dessus du sol d'arrivée de plus de DECOLLAGE, la neige ne
## peut plus le retenir (il faudrait une réaction négative : v² κ > g cos α) — il décolle avec sa vitesse. En l'air :
## chute libre et freinage de l'air, cap tenu ; à l'atterrissage, la composante normale à la pente est absorbée par
## les jambes, il repart avec la composante parallèle.
const SAUTS_ACTIFS: bool = true
const DECOLLAGE: float = 0.06            # m au-dessus du sol au bout d'un pas (sous ce seuil : les facettes du relief)
const V_DECOLLAGE_MIN: float = 5.0       # m/s
var en_vol: bool = false
var _vy: float = 0.0
var vols: int = 0                        # (bancs)
var hauteur_vol_max: float = 0.0


func _voler(delta: float, cmd: Vector2) -> void:
	var p: Vector3 = global_position
	var vh: Vector3 = Vector3(_v_ski.x, 0.0, _v_ski.z)
	var vit: float = sqrt(vh.length_squared() + _vy * _vy)
	# (air : traînée dans le vent relatif, sur les trois axes)
	var air: Array = air_ici()
	var a_air: Vector3 = acc_air(Vector3(vh.x, _vy, vh.z), air[0], K_AIR * float(air[1]))
	dec_air = -a_air.dot(Vector3(vh.x, _vy, vh.z)) / maxf(vit, 0.1)
	vh += Vector3(a_air.x, 0.0, a_air.z) * delta
	_vy += (a_air.y - G) * delta
	var q: Vector3 = p + vh * delta
	q.y = p.y + _vy * delta
	var mur: Vector3 = _mur_devant(p, Vector3(vh.x, 0.0, vh.z) * delta)
	if mur != Vector3.ZERO and vh.dot(mur) < 0.0:
		vh -= mur * vh.dot(mur)
		q = Vector3(p.x, q.y, p.z) + vh * delta
	if not relief.dans_le_bloc(q.x, q.z):
		q = Vector3(p.x, q.y, p.z)
		vh = Vector3.ZERO
	var sol: Array = _sol_ski(q.x, q.z, p.y)
	hauteur_vol_max = maxf(hauteur_vol_max, q.y - float(sol[0]))
	var n2: Vector3 = sol[1]
	if q.y <= float(sol[0]):
		q.y = float(sol[0])
		var V: Vector3 = Vector3(vh.x, _vy, vh.z)
		V -= n2 * V.dot(n2)
		en_vol = false
		_vy = 0.0
		_v_ski = V
		velocity = V
	else:
		_v_ski = vh
		velocity = Vector3(vh.x, _vy, vh.z)
	global_position = q
	_penche = lerpf(_penche, 0.0, minf(1.0, delta * 3.0))
	_cap = _cap_ski
	poser_skis(n2 if not en_vol else Vector3.UP, delta)
	if not premiere_personne:
		_visuel.visible = true


func _glisser(delta: float, cmd: Vector2, schuss: bool) -> void:
	if en_vol:
		_voler(delta, cmd)
		return
	if frein_auto > 0.0:
		frein_auto -= delta
		if cmd.length() < 0.1:
			cmd = Vector2(0.0, -1.0)
		else:
			frein_auto = 0.0
	var p: Vector3 = global_position
	var n: Vector3 = _sol_ski(p.x, p.z, p.y)[1]
	var v: Vector3 = _v_ski
	var vit: float = v.length()
	var vit0: float = vit
	# posture : chasse-neige dès qu'on freine, poussée animée quand il pousse
	# sur ses bâtons, schuss quand il file sans pousser
	var expert: bool = pilote_expert and not chemin.is_empty()
	if cmd.y < -0.2 and vit > 0.5 and not expert:
		_poser_posture(2)
	elif _pousse:
		_poussee_t += delta
		_poser_poussee(int(_poussee_t * 4.0 * 1.1) % 4)    # ~1,1 cycle par seconde
	else:
		_poussee_t = 0.0
		_poser_posture(1 if (schuss and vit > 3.0) else 0)
	# virage : les skis pivotent, d'autant moins vite qu'on va vite
	var omega: float = minf(OMEGA_SKI, (A_VIRAGE_EXPERT if expert else A_VIRAGE) / maxf(vit, 0.1))
	var carve: bool = false
	if chemin.is_empty():
		# carre : vers l'angle commandé ; virage = le plus serré du pivot (basse vitesse) et de la trace taillée
		var cible_c: float = cmd.x * CARRE_MAX
		_carre = move_toward(_carre, cible_c, VITESSE_CARRE * delta)
		var om_piv: float = minf(OMEGA_PIVOT, A_PIVOT / maxf(vit, 0.1)) * absf(cmd.x)
		var om_carve: float = 0.0
		if absf(_carre) > deg_to_rad(8.0) and vit > 4.0 and cmd.y > -0.2:
			om_carve = minf(vit / (R_TAILLE * cos(absf(_carre))), A_CARVE_MAX / vit)
			carve = om_carve >= om_piv
		var om: float = maxf(om_piv, om_carve) * signf(_carre if carve else cmd.x)
		_pivot_vue -= om * delta
		_cap_ski -= om * delta
		omega = absf(om)
	else:
		_cap_ski -= cmd.x * omega * delta
	var av_h: Vector3 = Vector3(-sin(_cap_ski), 0.0, -cos(_cap_ski))
	var d: Vector3 = (av_h - n * av_h.dot(n)).normalized()
	# pesanteur le long de la pente : g − (g·n) n
	var g_t: Vector3 = Vector3.DOWN * G + n * (G * n.y)
	v += g_t * delta
	# carres : la vitesse en travers des skis est absorbée
	var lat: Vector3 = v - d * v.dot(d)
	var m_av: float = v.length()
	v -= lat * minf(1.0, (ADHERENCE_EXPERT if expert else (ADHERENCE_CARVE if carve else ADHERENCE)) * delta)
	if carve and v.length() > 1e-3:
		# (la carre tourne la vitesse sans la manger : un virage coupé ne freine presque pas, 2 %/s)
		v = v.normalized() * m_av * (1.0 - 0.02 * delta)
	# neige et air ; chasse-neige
	# (air : traînée dans le vent relatif, part dans le plan de la pente — acc_air ; elle peut pousser)
	var air: Array = air_ici()
	var a_air: Vector3 = acc_air(v, air[0], (K_AIR_SCHUSS if schuss else K_AIR) * float(air[1]))
	a_air -= n * a_air.dot(n)
	dec_air = -a_air.dot(v) / maxf(v.length(), 0.1)
	v += a_air * delta
	vit = v.length()
	var dec: float = MU_NEIGE * G * n.y
	# (neige fraîche : le travail de tassement sous les skis, de l'enfoncement qui fait aussi la trace)
	if chemin.is_empty():
		dec += TracesNeige.deceleration
	if cmd.y < -0.2:
		dec += (DEC_DERAPAGE if expert else DEC_CHASSE) * minf(1.0, -cmd.y)
	if vit > 1e-3:
		v *= maxf(0.0, vit - dec * delta) / vit
	# immobile sur une pente douce : il tient
	if v.length() < 0.3 and (g_t + a_air).length() < MU_ARRET * G and cmd.y <= 0.2:
		v = Vector3.ZERO
	# pas de patineur, poussée des bâtons ; en montée, en canard, plus lent
	var v_av: float = v.dot(d)
	var v_pas: float = V_PAS * cmd.y * clampf(1.0 - 4.0 * d.y, 0.35, 1.0)
	_pousse = cmd.y > 0.2 and v_av < v_pas + 0.3
	if cmd.y > 0.2 and v_av < v_pas:
		v += d * minf(v_pas - v_av, A_PAS * delta)
	v = v.limit_length(V_MAX_SKI)
	# déplacement à l'horizontale, arrêté par les murs, puis posé sur le sol
	var dp: Vector3 = Vector3(v.x, 0.0, v.z) * delta
	var mur: Vector3 = _mur_devant(p, dp)
	# chute : un mur à vive allure, ou la roche (pente > 37°) — éteint
	if CHUTES_ACTIVES and ((mur != Vector3.ZERO and vit0 > V_CHUTE_MUR and dp.dot(mur) < 0.0) \
			or (n.y < 0.80 and vit0 > V_CHUTE_ROCHE)):
		_chuter()
		return
	if mur != Vector3.ZERO:
		# (piques quand on s'écrase, retour d'essai PC/PWA du 02/12/2026 : vitesse contre l'obstacle, de face)
		var v_choc: float = -v.dot(mur)
		if v_choc > V_PIQUE_CHOC and chemin.is_empty():
			choc.emit(v_choc)
		if dp.dot(mur) < 0.0:
			dp -= mur * dp.dot(mur)
		if v.dot(mur) < 0.0:
			v -= mur * v.dot(mur)
	var q: Vector3 = p + dp
	if not relief.dans_le_bloc(q.x, q.z):
		q = p
		v = Vector3.ZERO
	var sol: Array = _sol_ski(q.x, q.z, p.y)
	var y_b: float = p.y + v.y * delta - 0.5 * G * delta * delta
	if SAUTS_ACTIFS and y_b > float(sol[0]) + DECOLLAGE and vit0 > V_DECOLLAGE_MIN and support == null:
		en_vol = true
		vols += 1
		_vy = v.y - G * delta
		q.y = y_b
		global_position = q
		_v_ski = Vector3(v.x, 0.0, v.z)
		velocity = Vector3(v.x, _vy, v.z)
		_cap = _cap_ski
		return
	q.y = sol[0]
	global_position = q
	# vitesse remise dans le plan de la pente d'arrivée
	var n2: Vector3 = sol[1]
	var m: float = v.length()
	v -= n2 * v.dot(n2)
	if v.length() > 1e-4:
		v = v.normalized() * m
	# penché dans le virage (accélération latérale v·ω)
	# (expert : angulation jusqu'à ~57°, comme en géant)
	# (inclinaison d'équilibre : atan(a / g), la résultante poids + centrifuge passe par les carres)
	var lim_p: float = 1.12 if expert else (1.32 if chemin.is_empty() else 0.72)
	var sg_v: float = signf(_carre) if (carve and chemin.is_empty()) else cmd.x
	var a_lat: float = omega * m * (absf(sg_v) if not carve else 1.0)
	charge_g = lerpf(charge_g, sqrt(1.0 + pow(a_lat / G, 2.0)), minf(1.0, delta * 8.0))
	var cible: float = clampf(atan(-sg_v * omega * m / G), -lim_p, lim_p)
	_penche = lerpf(_penche, cible, minf(1.0, delta * 6.0))
	_v_ski = v
	velocity = v
	_cap = _cap_ski
	poser_skis(n2, delta)
	if not premiere_personne:
		_visuel.visible = true          # (1re personne : _camera() décide, jambes et skis visibles)


## Skis posés sur la pente (retours d'utilisateur du 26 et du 27/11/2026 : « les skis ne suivent pas la pente mais
## restent horizontaux ; les chevilles devraient faire un truc ? ») : les skis prennent la normale du sol, lissée ;
## le corps n'en prend qu'une part (il reste à peu près d'aplomb, comme un vrai skieur). `n` : normale du sol (monde).
const PART_CORPS_PENTE: float = 0.3

func poser_skis(n: Vector3, delta: float) -> void:
	_n_vis = _n_vis.lerp(n, minf(1.0, delta * 8.0)).normalized()
	# (part de l'arc vertical → normale par le quaternion : Vector3.slerp de deux directions presque parallèles — neige
	# plate — donne un axe mal normalisé en simple précision, « axis must be normalized » à chaque image)
	var qn: Quaternion = Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, _normale_bornee()).normalized(), PART_CORPS_PENTE)
	_visuel.basis = Basis(qn.normalized()) * Basis(Vector3.UP, _cap_ski)
	_poser_jambes()


func _normale_bornee() -> Vector3:
	var nv: Vector3 = _n_vis
	if nv.y < cos(deg_to_rad(50.0)):
		nv = Vector3(nv.x, 0.0, nv.z).normalized() * sin(deg_to_rad(50.0)) + Vector3.UP * cos(deg_to_rad(50.0))
	return nv


## Attitude en virage : SkieurMesh.poser_carve (commune avec les skieurs des pistes).
func _poser_jambes() -> void:
	if _skis_ch == null:
		return
	var po: Variant = _poses.get(_corps.multimesh.mesh)
	var debout: bool = po != null and chausse and not assis and _chute_t <= 0.0
	_skis_ch.visible = debout
	_cuisses.visible = debout
	_tibias.visible = debout
	if not debout:
		return
	var bi: Basis = _visuel.basis.inverse()
	var nl: Vector3 = (bi * _normale_bornee()).normalized()          # normale de la neige (repère du corps)
	var r: Dictionary = SkieurMesh.poser_carve(po, nl, (bi * Vector3.UP).normalized(), _penche)
	_corps.transform = r["corps"]
	for i in range(2):
		_skis_ch.multimesh.set_instance_transform(i, r["skis"][i])
		_cuisses.multimesh.set_instance_transform(i, r["cuisses"][i])
		_tibias.multimesh.set_instance_transform(i, r["tibias"][i])
	# bâtons : la main suit le corps ; une pointe basse reste sur la neige
	for k in range(2):
		var m: Vector3 = _corps.transform * (_mains_b[k] as Vector3)
		var pt: Vector3 = _pointes_b[k]
		var q: Vector3 = _corps.transform * pt
		if pt.y < 0.05:
			q -= nl * nl.dot(q)
		_baton_vers(k, m, q)


## Pose du skieur debout sur ses skis au sol en (sa position), cap `cap` : tiré par un téléski, en attente de perche.
func poser_skis_au_sol(cap: float, delta: float) -> void:
	_cap_ski = cap
	_penche = 0.0
	var p: Vector3 = global_position
	poser_skis(_sol_ski(p.x, p.z, p.y)[1], delta)


## Sol sous les skis en (x, z) : [hauteur, normale]. Le relief, ou plus
## haut une plate-forme de gare (quai, talus, rampe : collisions du décor)
## sur laquelle on glisse — avant, à ski, seul le relief comptait et le
## skieur qui se levait du télésiège passait sous la gare (retour
## d'utilisateur, 23/10/2026). `y_ref` : hauteur actuelle (on ne monte pas
## sur un toit : la plate-forme doit être à moins de 0,6 m au-dessus).
func _sol_ski(x: float, z: float, y_ref: float) -> Array:
	var h: float = relief.hauteur_sol(x, z)
	var n: Vector3 = relief.normale_sol(x, z)
	# le relief passe au-dessus des skis (tunnel de piste) : s'il y a un sol
	# du décor juste dessous, c'est lui — on ne grimpe pas sur la montagne
	# (le relief monte de quelques dizaines de cm par image à la tête du
	# tunnel : un seuil sur l'écart ne suffisait pas)
	if h > y_ref + 0.05:
		var rq0: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(x, y_ref + 0.6, z), Vector3(x, y_ref - 1.5, z), CollisionsJeu.COUCHE_DECOR, [get_rid()])
		var hit0: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq0)
		if not hit0.is_empty() and (hit0["normal"] as Vector3).y > 0.6 and h > (hit0["position"] as Vector3).y + 0.3:
			return [(hit0["position"] as Vector3).y, (hit0["normal"] as Vector3).normalized()]
	var haut: float = maxf(y_ref, h) + 0.6
	if haut > h + 0.05:
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(x, haut, z), Vector3(x, h, z), CollisionsJeu.COUCHE_DECOR, [get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.6:
			return [(hit["position"] as Vector3).y, (hit["normal"] as Vector3).normalized()]
	return [h, n]


## Mur devant (bâtiment, quai, porte : collisions des gares) dans le sens
## du déplacement : sa normale horizontale, ou ZERO.
func _mur_devant(p: Vector3, dp: Vector3) -> Vector3:
	var l: float = dp.length()
	if l < 1e-5:
		return Vector3.ZERO
	var dir: Vector3 = dp / l
	for h in [0.4, 1.2]:
		var a: Vector3 = p + Vector3.UP * h
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			a, a + dir * (l + RAYON + 0.15), CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_VEHICULE, [get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.5:
			var nm: Vector3 = hit["normal"]
			nm.y = 0.0
			return nm.normalized()
	return Vector3.ZERO


## Caméra de poursuite à ski : derrière les SKIS (le cap que l'on commande,
## pas la trajectoire qui dérape), par un ressort critique dont la vitesse
## de rotation est bornée à 50 °/s ; suspendue 2 s après une rotation de la
## vue à la main (« toujours honorer l'intention du joueur »), et sous 1,5 m/s
## (à l'arrêt, la vue ne bouge pas). Le relèvement contre le relief est
## lissé (avant : par à-coups).
func _camera_ski(delta: float) -> void:
	var vh: Vector3 = Vector3(_v_ski.x, 0.0, _v_ski.z)
	# la vue tourne du même angle que le pivot commandé des skis, à chaque image (joueur) : pas de retard, rien
	# après le neutre (un cap posé d'office — débarquement, perche lâchée — pose aussi la vue lui-même)
	if chemin.is_empty():
		cam_yaw += _pivot_vue
	_pivot_vue = 0.0
	# (à l'arrêt aussi quand on dirige : les skis pivotaient sous le pouce et la vue restait figée —
	# « quand je pivote à l'arrêt la caméra ne suit pas », 16/11/2026)
	var dirige: bool = entree.length() > 0.12 or _clavier().length() > 0.0
	if (vh.length() > 1.5 or dirige) and _vue_libre > VUE_MAIN_PAUSE:
		# (l'angle choisi à la main est gardé ; sans rotation à la main, juste derrière le skieur)
		if _ecart_a_reprendre:
			# (derrière les skis, toujours : l'angle choisi à la main n'est gardé que VUE_MAIN_PAUSE — 16/11/2026)
			_ecart_vue = 0.0
			_ecart_a_reprendre = false
		if chemin.is_empty():
			# écart pris à la main : il revient de lui-même, sans dépasser
			var ecart: float = wrapf(cam_yaw - _cap_ski, -PI, PI)
			cam_yaw -= ecart * (1.0 - exp(-delta / ECART_VUE_TAU))
		else:
			var e: float = wrapf(_cap_ski + _ecart_vue - cam_yaw, -PI, PI)
			_cam_v += (CAM_OMEGA * CAM_OMEGA * e - 2.0 * CAM_OMEGA * _cam_v) * delta
			_cam_v = clampf(_cam_v, -CAM_V_MAX, CAM_V_MAX)
			cam_yaw += _cam_v * delta
		cam_pitch = lerpf(cam_pitch, -0.30, minf(1.0, delta * 0.8))
	elif not chemin.is_empty():
		_cam_v = move_toward(_cam_v, 0.0, CAM_V_MAX * delta * 4.0)
		cam_yaw += _cam_v * delta
	# jamais sous la pente derrière lui (le relief n'a de collisions
	# qu'autour des gares) : on relève doucement, on redescend plus doucement
	# encore, avec une marge (sinon ça pompe)
	var sous_terre: bool = relief.hauteur_sol(global_position.x, global_position.z) > global_position.y + 1.0
	if not premiere_personne and not sous_terre:
		var cp: Vector3 = camera.global_position
		var marge: float = cp.y - (relief.hauteur_sol(cp.x, cp.z) + 0.7)
		if marge < 0.0:
			_pitch_sol = minf(_pitch_sol + delta * 0.9, 0.8)
		elif marge > 0.6:
			_pitch_sol = maxf(_pitch_sol - delta * 0.3, 0.0)


## Joystick à ski, comme dans les jeux (09/10/2026, retour d'utilisateur : « refonds le
## pilotage au joystick, c'est le binz ») : on POINTE le joystick là où l'on
## veut aller, par rapport à l'écran — haut = tout droit dans l'axe de la
## caméra, à droite = vers la droite de l'écran… Les skis tournent vers ce
## cap (virage plus ou moins serré selon l'inclinaison du joystick) et la
## caméra ne bouge pas tant qu'on vise de côté : on traverse la pente au
## lieu de tourner en rond (avant : le joystick était un volant et la
## caméra suivait, tenu à droite on faisait des cercles). Tiré vers soi :
## chasse-neige. Poussé vers le haut à l'arrêt : on pousse sur les bâtons.
func _cmd_joystick_ski() -> Vector2:
	var n: float = entree.length()
	if n < 0.12:
		return Vector2.ZERO
	var e: Vector2 = entree * (clampf((n - 0.12) / 0.88, 0.0, 1.0) / n)
	return Vector2(clampf(e.x, -1.0, 1.0), clampf(e.y, -1.0, 1.0))


## Pilote à ski (bancs, mode AUTO) : vise le point suivant de `chemin`,
## ralentit avant de tourner.
func _pilote_expert() -> Vector2:
	var p: Vector3 = global_position
	var vit: float = _v_ski.length()
	# points dépassés : à moins de 4 m, ou quand le suivant est plus proche
	while chemin.size() > 1:
		var d0: float = Vector2(chemin[0].x - p.x, chemin[0].z - p.z).length()
		var d1: float = Vector2(chemin[1].x - p.x, chemin[1].z - p.z).length()
		if d0 < 4.0 or d1 < d0:
			chemin.pop_front()
			_ski_prog_d = INF
			_ski_prog_t = 0.0
		else:
			break
	if chemin.size() == 1 and Vector2(chemin[0].x - p.x, chemin[0].z - p.z).length() < 4.0:
		chemin.pop_front()
		_pilote_schuss = false
		return Vector2.ZERO
	# pas de progrès depuis 6 s (creux, contre-pente) : point suivant
	var d_vise: float = Vector2(chemin[0].x - p.x, chemin[0].z - p.z).length()
	if d_vise < _ski_prog_d - 1.0:
		_ski_prog_d = d_vise
		_ski_prog_t = 0.0
	else:
		_ski_prog_t += get_process_delta_time()
		if _ski_prog_t > 6.0 and chemin.size() > 1:
			chemin.pop_front()
			_ski_prog_d = INF
			_ski_prog_t = 0.0
	# point visé à une distance qui croît avec la vitesse (poursuite pure)
	var l_vise: float = clampf(0.7 * vit + 6.0, 7.0, 28.0)
	var cible: Vector2 = Vector2(chemin[0].x, chemin[0].z)
	var acc: float = Vector2(p.x, p.z).distance_to(cible)
	var i: int = 0
	while acc < l_vise and i + 1 < chemin.size():
		var a2: Vector2 = Vector2(chemin[i].x, chemin[i].z)
		var b2: Vector2 = Vector2(chemin[i + 1].x, chemin[i + 1].z)
		var seg: float = a2.distance_to(b2)
		if acc + seg >= l_vise:
			cible = a2.lerp(b2, (l_vise - acc) / maxf(seg, 1e-3))
			acc = l_vise
			break
		acc += seg
		cible = b2
		i += 1
	var vers: Vector2 = cible - Vector2(p.x, p.z)
	var e: float = wrapf(atan2(-vers.x, -vers.y) - _cap_ski, -PI, PI)
	# vitesse permise par les courbes à venir (sur 90 m) : rayon local R,
	# v² ≤ A_PLAN·R, et le freinage possible d'ici là (v² ≤ v_lim² + 2·a·d)
	var v_lim: float = V_EXPERT
	var d_cum: float = 0.0
	var j: int = 0
	while j + 2 < chemin.size() and d_cum < 90.0:
		var q0: Vector2 = Vector2(chemin[j].x, chemin[j].z)
		var q1: Vector2 = Vector2(chemin[j + 1].x, chemin[j + 1].z)
		var q2: Vector2 = Vector2(chemin[j + 2].x, chemin[j + 2].z)
		var l1: float = q0.distance_to(q1)
		var l2: float = q1.distance_to(q2)
		d_cum += l1
		if l1 > 0.5 and l2 > 0.5:
			var dth: float = absf(wrapf((q2 - q1).angle() - (q1 - q0).angle(), -PI, PI))
			if dth > 0.01:
				var r_loc: float = (l1 + l2) * 0.5 / dth
				var v_loc: float = sqrt(A_PLAN * r_loc + 2.0 * DEC_DERAPAGE * 0.6 * d_cum)
				v_lim = minf(v_lim, v_loc)
		j += 1
	# fin du tracé (pied de la gare) : arrêt en douceur, pas à 80 km/h
	var d_reste: float = Vector2(p.x, p.z).distance_to(Vector2(chemin[0].x, chemin[0].z))
	for jj in range(chemin.size() - 1):
		d_reste += Vector2(chemin[jj].x, chemin[jj].z).distance_to(Vector2(chemin[jj + 1].x, chemin[jj + 1].z))
		if d_reste > 200.0:
			break
	if d_reste <= 200.0:
		v_lim = minf(v_lim, sqrt(2.0 * DEC_DERAPAGE * 0.6 * d_reste) + 1.5)
	# en virage serré (on tourne fort maintenant) : on ralentit aussi
	v_lim = minf(v_lim, lerpf(V_EXPERT, 9.0, clampf((absf(e) - 0.25) / 0.9, 0.0, 1.0)))
	var y: float = 0.0
	if vit > v_lim + 0.5:
		y = -clampf((vit - v_lim) / 4.0, 0.3, 1.0)
	elif vit < 3.0:
		y = 1.0
	_pilote_schuss = vit < v_lim - 2.0 and absf(e) < 0.12 and vit > 6.0
	return Vector2(clampf(-e * 2.6, -1.0, 1.0), y)


func _pilote_ski() -> Vector2:
	var cible: Vector3 = chemin[0]
	var vers: Vector3 = cible - global_position
	vers.y = 0.0
	if vers.length() < 14.0:
		chemin.pop_front()
		_ski_prog_d = INF
		_ski_prog_t = 0.0
		return Vector2.ZERO
	# pas de progrès vers ce point depuis 6 s (creux, point en contre-haut
	# qu'on n'atteint pas en poussant) : on vise le suivant — sinon il
	# oscillait sur place jusqu'à la fin du délai (09/10/2026, relief élargi)
	if vers.length() < _ski_prog_d - 1.0:
		_ski_prog_d = vers.length()
		_ski_prog_t = 0.0
	else:
		_ski_prog_t += get_process_delta_time()
		if _ski_prog_t > 6.0 and chemin.size() > 1:
			chemin.pop_front()
			_ski_prog_d = INF
			_ski_prog_t = 0.0
			return Vector2.ZERO
	var e: float = wrapf(atan2(-vers.x, -vers.z) - _cap_ski, -PI, PI)
	var vit: float = _v_ski.length()
	var v_but: float = lerpf(vitesse_pilote, 4.0, clampf(absf(e) / 1.2, 0.0, 1.0))
	var y: float = 0.0
	if vit > v_but:
		y = -clampf((vit - v_but) / 3.0, 0.3, 1.0)
	elif vit < 2.5:
		y = 1.0
	return Vector2(clampf(-e * 2.0, -1.0, 1.0), y)


# --- apparence et caméra -----------------------------------------------------------

func _animer(delta: float, dir: Vector3) -> void:
	var vh: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var vitesse: float = vh.length()
	if not chemin.is_empty():
		if dir.length() > 0.05:
			_cap = lerp_angle(_cap, atan2(-dir.x, -dir.z), minf(1.0, delta * 10.0))
	else:
		# (le cap à pied est celui de la vue ; à reculons il regarde devant lui)
		_cap = cam_yaw
	_visuel.rotation = Vector3(0.0, _cap, 0.0)
	_skis.basis = Basis.IDENTITY
	var image: int = 0
	if vitesse > 0.15 and is_on_floor():
		var demi_avant: int = int(_phase / PI)
		_phase = fmod(_phase + delta * vitesse / 0.62 * PI, TAU)
		# un pas à chaque demi-cycle : claquement des chaussures de ski sur
		# un sol dur (quais, escaliers, rames, terrasse) — pas dans la neige
		if int(_phase / PI) != demi_avant and not dehors(relief):
			_claquer()
		image = 1 + int(_phase / TAU * N_IMAGES) % N_IMAGES
	else:
		_phase = 0.0
	if _corps.multimesh.mesh != _images[image]:
		_corps.multimesh.mesh = _images[image]
	# skis portés à la main : soulevés en marchant
	_skis.position = SkieurMesh.ANCRE_SKIS + Vector3(0.0, 0.14 if image > 0 else 0.0, 0.0)
	if not premiere_personne:
		_visuel.visible = true          # (1re personne : _camera() décide, jambes et skis visibles)


func _camera() -> void:
	# (garde : un angle non fini — rotation d'un support dégénérée — figeait la vue pour toujours, NaN + x = NaN ;
	# retour d'utilisateur du 16/11/2026 : orientation de la vue perdue en marchant dans le Perce-Neige)
	if not is_finite(cam_yaw):
		cam_yaw = _cap if is_finite(_cap) else 0.0
	if not is_finite(_cap):
		_cap = cam_yaw
	if not is_finite(cam_pitch):
		cam_pitch = 0.0
	cam_pitch = clampf(cam_pitch, _pitch_min(), _pitch_max())
	# suspendu à la corde : la vue suit la toupie (lacet du corps ajouté tel quel, le joueur garde son regard relatif)
	# et le balancement (repère incliné le long de la corde, à peine lissé) ; au sol, retour en douceur
	var dt_c: float = get_process_delta_time()
	if corde_axe.length() > 0.3 and is_finite(corde_lacet):
		if is_nan(_corde_lacet_prec):
			cam_yaw = corde_lacet          # 3e personne : derrière son dos ; 1re : dans l'axe de son regard
		else:
			cam_yaw += wrapf(corde_lacet - _corde_lacet_prec, -PI, PI)
		_corde_lacet_prec = corde_lacet
		_tilt_corde = _tilt_corde.slerp(Quaternion(Vector3.UP, corde_axe.normalized()), 1.0 - exp(-LISSAGE_TILT_CORDE * dt_c))
	else:
		_corde_lacet_prec = NAN
		if not _tilt_corde.is_equal_approx(Quaternion.IDENTITY):
			_tilt_corde = _tilt_corde.slerp(Quaternion.IDENTITY, 1.0 - exp(-RETOUR_TILT_CORDE * dt_c))
	pivot.basis = Basis(_tilt_corde) * Basis.from_euler(Vector3(clampf(cam_pitch - _pitch_sol, _pitch_min(), _pitch_max()),
		cam_yaw, 0.0))
	# le bras se raccourcit aussitôt (il ne doit pas traverser les parois) mais ne se
	# rallonge qu'à RALLONGE_BRAS : dans la rame, passant devant une baie ou une barre,
	# il faisait des bonds de 0,7 à 1,8 m en une image
	var voulu: float = 0.0 if premiere_personne else cam_dist
	bras.spring_length = minf(voulu, bras.get_hit_length() + RALLONGE_BRAS * get_process_delta_time())
	# en remontée, la caméra de dos passe à travers le véhicule (vitré) :
	# arrêtée par ses parois, elle restait enfermée dans la cabine portes
	# fermées (retour d'utilisateur, 23/10/2026) ; dans le funiculaire, elle reste
	# dans la rame
	bras.collision_mask = CollisionsJeu.COUCHE_RELIEF | CollisionsJeu.COUCHE_CAMERA | (CollisionsJeu.COUCHE_DECOR if embarque else (CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_VEHICULE))
	if support != null and not embarque:
		bras.collision_mask |= CollisionsJeu.COUCHE_CAMERA_BORD
	pivot.position.y = Y_YEUX if premiere_personne else Y_YEUX - 0.05
	pivot.position.x = 0.0
	pivot.position.z = 0.0
	# à bord, arrêté sur le seuil ou contre la paroi : l'origine du bras reste dans la
	# rame, sinon le bras sortait par la porte (il partait de l'autre côté des flancs)
	# (véhicule d'une ligne démontée ou remplacée par sa version allégée : la référence
	# survit au nœud — « Trying to cast a freed object », contrôle des nuanceurs, 06/11/2026)
	# (un objet libéré vaut null à la comparaison : seul is_instance_valid le voit)
	if not is_instance_valid(support):
		support = null
	var sup_cam: Node3D = support as Node3D
	# à bord d'un train, la caméra en orbite sort de la voiture et tourne autour de la rame : les caisses de SA rame
	# sont exclues du bras (retour d'essai du 16/12/2026 : « la caméra reste coincée dans la voiture ») ; les autres
	# véhicules, le décor et le relief (tunnels) l'arrêtent toujours. Vue intérieure : la 1re personne.
	var rame_cam: Variant = sup_cam.get_meta("corps_rame") if sup_cam != null and sup_cam.has_meta("corps_rame") else null
	if rame_cam != _rame_exclue:
		bras.clear_excluded_objects()
		bras.add_excluded_object(get_rid())
		if rame_cam != null:
			for rid in rame_cam:
				bras.add_excluded_object(rid)
		_rame_exclue = rame_cam
	if rame_cam != null:
		bras.collision_mask &= ~CollisionsJeu.COUCHE_CAMERA_BORD
	var decal_voulu: Vector3 = Vector3.ZERO
	if sup_cam != null and not embarque and not premiere_personne:
		var x_loc: float = sup_cam.to_local(global_position).x
		var exces: float = absf(x_loc) - X_BRAS_MAX
		if exces > 0.0:
			decal_voulu = sup_cam.global_basis.x * (-signf(x_loc) * exces)
	_decal_bras = _decal_bras.move_toward(decal_voulu, 2.0 * get_process_delta_time())
	pivot.position += global_basis.inverse() * _decal_bras
	if premiere_personne:
		# en regardant vers le bas, on voit ses jambes et ses skis, comme dans les jeux ; le haut du corps
		# (tête, cou, épaules) est coupé : on ne voit pas l'intérieur de sa tête (retours d'utilisateur,
		# 23/10/2026 « à la première personne sur le TS je me vois » ; 14/11/2026 « je ne me vois pas ni
		# mes skis »)
		_visuel.visible = _chute_t <= 0.0
		if _mat_coupe != null:
			# (debout, coupé aux hanches : en glisse, schuss ou chasse-neige, le buste penché passait sous l'ancienne
			# coupe à 1,38 m et la tête apparaissait, énorme, devant la caméra — retour d'utilisateur PC du 19/11/2026 ;
			# on garde les jambes et les skis)
			_mat_coupe.set_shader_parameter("coupe", (Y_YEUX_ASSIS - 0.22) if assis else COUPE_1RE_PERSONNE)
		if assis:
			# yeux du passager assis : au-dessus du bassin (en arrière des
			# pieds), à 1,25 m au-dessus des pieds
			pivot.position = Vector3(_visuel.position.x * 0.9, Y_YEUX_ASSIS, _visuel.position.z * 0.9)
		# (suspendu : les yeux suivent l'inclinaison du corps le long de la corde)
		pivot.position = Basis(_tilt_corde) * pivot.position
	elif _chute_t <= 0.0:
		if _mat_coupe != null:
			_mat_coupe.set_shader_parameter("coupe", 1000.0)
		# caméra plaquée contre lui : on verrait l'intérieur de sa tête
		_visuel.visible = bras.get_hit_length() > BRAS_CORPS_MIN


## Le skieur est-il à l'air libre (ni dans une gare, ni dans le tunnel) ?
func dehors(relief: ReliefBuilder) -> bool:
	if relief == null or support != null:
		return false
	return lieu_dehors(relief, global_position)


## Ce point est-il à l'air libre (ni sous le relief, ni dans un bâtiment) ? Sert aussi pour la caméra : skieur dans
## une gare ou à bord d'un train, caméra en orbite dehors.
static func lieu_dehors(relief: ReliefBuilder, p: Vector3) -> bool:
	if relief == null:
		return false
	var h: float = relief.hauteur(p.x, p.z)
	var tp: Array = relief.terrain_piece(p.x, p.z)
	if not is_nan(float(tp[0])):
		if bool(tp[1]):
			return false          # dans un bâtiment
		h = float(tp[0])
	return p.y > h - 3.0 or relief.dans_salle(p)
