class_name PinceCable
extends RefCounted
## Pinces de câble : cinématique et dessin (chantier « mécanismes réels », étapes 1 et 2).
##
## Repère de la pince (celui de VehiculeRemontee) : câble à l'origine le long de z, corps du côté x+, y en haut.
##
## Pince débrayable (toutes les lignes débrayables, dessin d'après les pinces à levier et galet de came des
## grands constructeurs) : UNE pièce articulée en bas du corps porte le mors mobile côté câble et, de
## l'autre côté, le bras qui remonte jusqu'au galet de came. En gare, le rail d'ouverture appuie sur le galet : la
## pièce tourne de ANGLE_MAX autour de l'articulation, le mors mobile se soulève du câble (OUVERTURE_MORS au droit
## du câble) et les deux ressorts, entre une coupelle portée par le bras et une coupelle fixe sur le corps, se
## compriment le long de leur axe. Ordres de grandeur (plan du chantier, § 2 ; ESTIMÉS) : course du galet 50 à 150 mm,
## ouverture du mors 10 à 15 mm, compression des ressorts 15 à 25 %.
## Le rail est dessiné depuis galet() : le galet reste au contact du rail sur toute sa longueur, par construction.
## La consigne t (0 serrée, 1 ouverte) vient de LigneRemontee.ouverture_pince (et du noyau C++, même formule) ;
## elle ne dépend que de la place du véhicule dans la gare : même pose quels que soient la vitesse, la charge, un
## freinage normal ou un arrêt d'urgence.
##
## Pince fixe : deux demi-coquilles boulonnées autour du câble, jamais ouvertes (aucune commande en gare).

## Articulation de la pièce mobile (en bas du corps, au niveau du câble).
const ARTICULATION: Vector2 = Vector2(0.10, 0.0)
## Centre du galet de came, pince fermée (0,43 m le long du bras depuis l'articulation).
const ROUE: Vector2 = Vector2(0.2930, 0.3144)
const R_ROUE: float = 0.07
## Rotation de la pièce mobile, pince grande ouverte : 0,15 rad (8,6°) → mors soulevé de 15 mm au droit du câble
## (0,10 m de l'articulation), galet descendu de 65 mm (0,43 m). ESTIMÉ (ordres de grandeur du § 2 du plan).
const ANGLE_MAX: float = 0.15
## Bras : direction depuis l'articulation et coupelle haute des ressorts, à 0,40 m le long du bras.
const DIR_BRAS: Vector2 = Vector2(0.6815, 0.7316)
const L_COUPELLE: float = 0.40
## Coupelle basse (fixe, sur le corps) : l'axe des ressorts fait ~35° avec le bras, du côté où la coupelle haute
## descend quand la pince s'ouvre → 34 mm de compression à l'ouverture (17 %). Longueur pince fermée L_RESSORT.
const L_RESSORT: float = 0.20
const R_RESSORT: float = 0.055
const Z_RESSORTS: float = 0.125


static func _tourne(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))


## Rotation de la pièce mobile (rad, sens horaire vu de z+) pour une consigne t.
static func angle(t: float) -> float:
	return ANGLE_MAX * clampf(t, 0.0, 1.0)


## Centre du galet de came pour une consigne t (repère de la pince).
static func galet(t: float) -> Vector2:
	return ARTICULATION + _tourne(ROUE, -angle(t))


## Coupelle haute (sur le bras) pour une consigne t.
static func coupelle(t: float) -> Vector2:
	return ARTICULATION + _tourne(DIR_BRAS * L_COUPELLE, -angle(t))


## Coupelle basse (fixe) : sur l'axe à ~35° du bras, à L_RESSORT de la coupelle haute pince fermée.
static func pied() -> Vector2:
	var tg: Vector2 = Vector2(DIR_BRAS.y, -DIR_BRAS.x)            # sens où la coupelle haute descend
	var u: Vector2 = (DIR_BRAS * cos(0.61) - tg * sin(0.61)).normalized()
	return coupelle(0.0) - u * L_RESSORT


## Longueur des ressorts entre leurs coupelles.
static func longueur_ressort(t: float) -> float:
	return (coupelle(t) - pied()).length()


## Soulèvement du mors mobile au droit du câble (m).
static func ouverture_mors(t: float) -> float:
	return ARTICULATION.x * sin(angle(t))


## Pose d'un ressort (nœud à la coupelle basse, ressort dessiné le long de son y local sur L_RESSORT) : son axe
## vise la coupelle haute, sa longueur suit l'écart des coupelles.
static func poser_ressort(r: Node3D, t: float) -> void:
	var v: Vector2 = coupelle(t) - pied()
	var l: float = v.length()
	var y: Vector2 = v / l
	r.basis = Basis(Vector3(y.y, -y.x, 0), Vector3(y.x, y.y, 0) * (l / L_RESSORT), Vector3.BACK)


## Pièces de la pince à levier du modèle acheté (hors dépôt, Cimes-modeles : pince_levier.glb, tirée d'une cabine
## achetée), chacune dans son repère canonique (m12_pince_levier.py) : ressort (base à l'origine, axe +y, longueur
## MOD_L_RESSORT, rayon MOD_R_RESSORT), galets (centre à l'origine, axe x), levier (articulation à l'origine, galet de
## came en MOD_GALET). Posées sur le gabarit de la pince du moteur (rail, pneus, guides de gare inchangés), à l'échelle.
## Sans le modèle : le dessin du moteur.
const MODELE_LEVIER: String = "pince_levier"
const MOD_L_RESSORT: float = 0.3284
const MOD_R_RESSORT: float = 0.0746
const MOD_R_ROULEMENT: float = 0.1027
const MOD_GALET: Vector2 = Vector2(0.3709, 0.3694)
static var _mod: Dictionary = {}
static var _mod_verrou: Mutex = Mutex.new()


## Maillages habillés du modèle (ressorts à la couleur `rc`) ; {} sans le modèle.
static func pieces_levier(rc: String) -> Dictionary:
	if not Modeles3D.existe(MODELE_LEVIER):
		return {}
	_mod_verrou.lock()
	var deja: Dictionary = _mod.get(rc, {})
	_mod_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var src: Dictionary = Modeles3D.maillages(MODELE_LEVIER)
	for k in src:
		res[k] = Modeles3D.habiller(src[k], func(n: String) -> Material: return RemonteeKit.mat(rc if n == "ressort" else n))
	_mod_verrou.lock()
	if not _mod.has(rc):
		_mod[rc] = res
	res = _mod[rc]
	_mod_verrou.unlock()
	return res


## Pinces à pièces séparées du dépôt (moteur/modeles/{complet,leger}/pince_a|b|c|fixe.glb, outils/pinces_pieces.py,
## modélisation originale) : corps (détail de près) et corps_loin (silhouette, toujours dessinée), levier (origine à
## l'articulation), galet_came, ressort (base au pied, axe +y, longueur L_RESSORT), galet_roulement (axe x), au gabarit
## exact de cette cinématique. Famille par constructeur (formes ESTIMÉES) ; sans le fichier : le dessin du moteur.
const PORTEE_DETAIL: float = 60.0
static var _glb: Dictionary = {}


static func nom_glb(constructeur: String) -> String:
	match constructeur:
		"fixe":
			return "pince_fixe"
		"poma":
			return "pince_c"
		"leitner", "bartholet":
			return "pince_b"
	return "pince_a"


## {pièce : maillage habillé} (ressorts à la couleur `rc`) ; {} sans le fichier.
static func pieces_glb(nom: String, rc: String) -> Dictionary:
	if not Modeles3D.existe(nom):
		return {}
	var cle: String = nom + "|" + rc
	_mod_verrou.lock()
	var deja: Dictionary = _glb.get(cle, {})
	_mod_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var src: Dictionary = Modeles3D.pieces(nom)
	for k in src:
		if src[k][0] != null:
			res[k] = Modeles3D.habiller(src[k][0], func(n: String) -> Material: return RemonteeKit.mat(rc if n == "ressort" else n))
	_mod_verrou.lock()
	if not _glb.has(cle):
		_glb[cle] = res
	res = _glb[cle]
	_mod_verrou.unlock()
	return res


static func _corps_glb(p: Node3D, g: Dictionary) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = g["corps"]
	mi.visibility_range_end = PORTEE_DETAIL
	p.add_child(mi)
	if g.has("corps_loin"):
		_piece(p, g["corps_loin"], Transform3D.IDENTITY)


## Pince débrayable d'après le modèle à pièces : rend [pièce mobile, ressorts, galets de roulement], ou [] sans le
## modèle. Mors (au rayon du câble) et gaines : dessin du moteur, comme avant.
static func debrayable_glb(v: VehiculeRemontee, p: Node3D, corps_m: String, rc: String) -> Array:
	var g: Dictionary = pieces_glb(nom_glb(v.constructeur()), rc)
	if not (g.has("corps") and g.has("levier") and g.has("ressort") and g.has("galet_roulement")):
		return []
	var L: float = 0.30
	_corps_glb(p, g)
	v._mors(p, -1.0, Vector3.ZERO, corps_m)
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(p, Vector3(0, 0, sz * L * 0.5), Vector3(0, 0, sz * (L * 0.5 + 0.34)), 0.055, 0.0245, "noir_mat", 12)
	var h: Vector3 = Vector3(ARTICULATION.x, ARTICULATION.y, 0)
	var mach: Node3D = Node3D.new()
	mach.name = "MachoireMobile"
	mach.position = h
	p.add_child(mach)
	v._mors(mach, 1.0, -h, corps_m)
	_piece(mach, g["levier"], Transform3D.IDENTITY)
	if g.has("galet_came"):
		_piece(mach, g["galet_came"], Transform3D(Basis.IDENTITY, Vector3(ROUE.x, ROUE.y, 0)))
	var ressorts: Array = []
	var pd: Vector2 = pied()
	for sz in [-1.0, 1.0]:
		var r: Node3D = Node3D.new()
		r.position = Vector3(pd.x, pd.y, sz * Z_RESSORTS)
		p.add_child(r)
		_piece(r, g["ressort"], Transform3D.IDENTITY)
		poser_ressort(r, 0.0)
		ressorts.append(r)
	var galets: Array = []
	for sz in [-1.0, 1.0]:
		var gr: Node3D = Node3D.new()
		gr.position = Vector3(VehiculeRemontee.A108_X_GALET, VehiculeRemontee.A108_Y_GALET, sz * 0.19)
		gr.set_meta("r", VehiculeRemontee.A108_R_GALET)
		p.add_child(gr)
		_piece(gr, g["galet_roulement"], Transform3D.IDENTITY)
		galets.append(gr)
	return [mach, ressorts, galets]


## Tête du bras de suspente du modèle (œil sur l'axe de la suspente, épaule jusqu'à la tige) dans `t` (partie
## suspendue, repère de la pince) ; false sans le modèle.
static func epaule(v: VehiculeRemontee, t: Node3D) -> bool:
	var g: Dictionary = pieces_glb(nom_glb(v.constructeur()), "")
	if not g.has("epaule"):
		return false
	_piece(t, g["epaule"], Transform3D.IDENTITY)
	return true


## Pince fixe d'après le modèle (corps à pièces boulonnées) ; false sans le modèle. Mors et gaines : dessin du moteur.
static func fixe_glb(v: VehiculeRemontee, p: Node3D) -> bool:
	var g: Dictionary = pieces_glb("pince_fixe", "")
	if not g.has("corps"):
		return false
	_corps_glb(p, g)
	for sz in [-0.5, 0.5]:
		v._mors(p, -1.0, Vector3(0, 0, sz * 0.13), "galva")
		v._mors(p, 1.0, Vector3(0, 0, sz * 0.13), "galva")
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(p, Vector3(0, 0, sz * 0.15), Vector3(0, 0, sz * 0.41), 0.05, 0.0245, "noir_mat", 12)
	return true


static func _piece(parent: Node3D, m: Mesh, xf: Transform3D) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.transform = xf
	parent.add_child(mi)


## Galets de roulement de la pince (rail de gare) : pivot à part, tourné par VehiculeRemontee.rouler.
static func galet_roulant(parent: Node3D, centre: Vector3, r: float, ep: float, m: String, mod: Dictionary = {}) -> Node3D:
	var g: Node3D = Node3D.new()
	g.position = centre
	g.set_meta("r", r)
	parent.add_child(g)
	if mod.has("galet_roulement"):
		_piece(g, mod["galet_roulement"], Transform3D(Basis.from_scale(Vector3.ONE * (r / MOD_R_ROULEMENT)), Vector3.ZERO))
		return g
	RemonteeKit.cylindre(g, r, r, ep, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), m, 16)
	# moyeu sombre : la rotation se voit
	RemonteeKit.boite_en(g, Vector3(ep + 0.004, r * 1.2, 0.022), Vector3.ZERO, "noir_mat")
	return g


## Bras de la pièce mobile et galet de came (dans `mach`, origine à l'articulation).
static func bras(mach: Node3D, mod: Dictionary) -> void:
	var roue: Vector3 = Vector3(ROUE.x, ROUE.y, 0)
	if mod.has("levier") and mod.has("galet_came"):
		# levier du modèle tourné et mis à l'échelle : son galet de came sur celui du gabarit
		var k: float = ROUE.length() / MOD_GALET.length()
		var rot: float = ROUE.angle() - MOD_GALET.angle()
		_piece(mach, mod["levier"], Transform3D(Basis(Vector3.BACK, rot).scaled(Vector3.ONE * k), Vector3.ZERO))
		_piece(mach, mod["galet_came"], Transform3D(Basis(Vector3.BACK, rot), roue))
		return
	RemonteeKit.poutre(mach, Vector3.ZERO, Vector3(DIR_BRAS.x, DIR_BRAS.y, 0) * 0.45, 0.04, 0.035, "galva_pylone", Vector3.BACK)
	# au sommet, la roue cylindrique sur laquelle appuie le rail d'ouverture du lanceur ;
	# elle roule le long du câble (retour d'utilisateur, 02/11/2026)
	RemonteeKit.cylindre(mach, R_ROUE, R_ROUE, 0.11, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), roue), "polyurethane", 18)


## Ressorts et coupelles d'une pince débrayable (le reste : VehiculeRemontee._pince_debrayable_dans).
## `mach` : la pièce mobile (origine à l'articulation). Rend les nœuds des ressorts (PinceCable.poser_ressort).
static func mecanisme(p: Node3D, mach: Node3D, corps_m: String, rc: String, mod: Dictionary = {}) -> Array:
	var ressorts: Array = []
	var pd: Vector2 = pied()
	var q0: Vector2 = coupelle(0.0)
	var a: Vector3 = Vector3(ARTICULATION.x, ARTICULATION.y, 0)
	# coupelle haute : traverse du bras, une rondelle sous chaque ressort
	var u0: Vector2 = (q0 - pd).normalized()
	var qb: Vector3 = Vector3(q0.x, q0.y, 0) - a
	RemonteeKit.poutre(mach, qb - Vector3(0, 0, 0.18), qb + Vector3(0, 0, 0.18), 0.06, 0.02, corps_m, Vector3(-u0.y, u0.x, 0))
	# coupelles basses : deux flasques du dos du corps à la coupelle, de part et d'autre du bras, et un axe
	# d'articulation (l'axe du ressort pivote un peu quand le bras tourne)
	for sz in [-1.0, 1.0]:
		var z: float = sz * Z_RESSORTS
		RemonteeKit.poutre(p, Vector3(0.15, 0.08, z), Vector3(pd.x + 0.04, pd.y - 0.012, z), 0.035, 0.04, corps_m, Vector3.UP)
		RemonteeKit.cylindre(p, 0.016, 0.016, 0.07, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(pd.x, pd.y - 0.012, z)), "acier", 8)
		var r: Node3D = Node3D.new()
		r.position = Vector3(pd.x, pd.y, z)
		p.add_child(r)
		RemonteeKit.cylindre(r, R_RESSORT + 0.012, R_RESSORT + 0.012, 0.012, Transform3D(Basis.IDENTITY, Vector3(0, 0.006, 0)), corps_m, 12)
		if mod.has("ressort"):
			var e: Vector3 = Vector3(R_RESSORT / MOD_R_RESSORT, (L_RESSORT - 0.024) / MOD_L_RESSORT, R_RESSORT / MOD_R_RESSORT)
			_piece(r, mod["ressort"], Transform3D(Basis.from_scale(e), Vector3(0, 0.012, 0)))
		else:
			RemonteeKit.ressort(r, Vector3(0, 0.012, 0), Vector3.UP, L_RESSORT - 0.024, R_RESSORT, 0.011, 8, rc)
		RemonteeKit.cylindre(r, R_RESSORT + 0.012, R_RESSORT + 0.012, 0.012, Transform3D(Basis.IDENTITY, Vector3(0, L_RESSORT - 0.006, 0)), corps_m, 12)
		poser_ressort(r, 0.0)
		ressorts.append(r)
	return ressorts


## Pince fixe (étape 2) : deux demi-coquilles serrées sur le câble par quatre boulons traversants au-dessus de lui,
## rondelles élastiques (Belleville) sous les écrous du côté de la suspente ; oreille de la suspente en (0,17 ; 0,02) ;
## gaines coniques aux deux bouts. Rien sous la génératrice basse du câble (galets des pylônes). Cotes ESTIMÉES.
static func construire_fixe(v: VehiculeRemontee, p: Node3D) -> void:
	if fixe_glb(v, p):
		return
	var m: String = "galva"
	var travers: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var lz: float = 0.30
	# mors : les deux coquilles au rayon du câble (celles des pinces débrayables), sur toute la longueur
	for sz in [-0.5, 0.5]:
		v._mors(p, -1.0, Vector3(0, 0, sz * 0.13), m)
		v._mors(p, 1.0, Vector3(0, 0, sz * 0.13), m)
	# flasques des deux coquilles, du bas des mors au-dessus des boulons
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(p, Vector3(0.026, 0.115, lz), Vector3(sx * 0.057, 0.04, 0), m)
	# nervure haute (sur la coquille extérieure) et oreille de la suspente
	RemonteeKit.boite_en(p, Vector3(0.05, 0.03, lz - 0.04), Vector3(0.045, 0.105, 0), m)
	RemonteeKit.boite_en(p, Vector3(0.13, 0.05, 0.13), Vector3(0.13, 0.02, 0), m)
	RemonteeKit.cylindre(p, 0.022, 0.022, 0.15, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.17, 0.02, 0)), "acier", 8)
	# boulons traversants, écrous, rondelles élastiques
	for z in [-0.115, -0.04, 0.04, 0.115]:
		RemonteeKit.cylindre(p, 0.010, 0.010, 0.19, Transform3D(travers, Vector3(0, 0.07, z)), "acier", 6)
		RemonteeKit.cylindre(p, 0.020, 0.020, 0.016, Transform3D(travers, Vector3(-0.078, 0.07, z)), "acier_noir", 6)
		RemonteeKit.cylindre(p, 0.024, 0.024, 0.022, Transform3D(travers, Vector3(0.081, 0.07, z)), "acier", 8)
		RemonteeKit.cylindre(p, 0.020, 0.020, 0.016, Transform3D(travers, Vector3(0.100, 0.07, z)), "acier_noir", 6)
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(p, Vector3(0, 0, sz * lz * 0.5), Vector3(0, 0, sz * (lz * 0.5 + 0.26)), 0.05, 0.0245, "noir_mat", 12)


## Rampe de contrôle de serrage, à la sortie du rail d'ouverture (après la refermeture, galet au contact, pince
## serrée) : tronçon de rail séparé, posé sur deux pesons ; un boîtier de mesure et son câble. Principe : la réaction
## du galet, rapportée par le bras de levier, donne la force de serrage (brevets EP0582528, US4617829) ; un défaut
## arrêterait la ligne avant que le véhicule ne quitte la gare. Cotes ESTIMÉES. `pts` : points du rail (bout de
## sortie), `y_toit` : sous-face du carénage.
static func rampe_controle(parent: Node3D, pts: PackedVector3Array, y_toit: float) -> void:
	if pts.size() < 2:
		return
	for k in [0, pts.size() - 1]:
		var q: Vector3 = pts[k]
		RemonteeKit.boite_en(parent, Vector3(0.08, 0.07, 0.08), q + Vector3(0, 0.06, 0), "jaune_securite")
		RemonteeKit.barre(parent, q + Vector3(0, 0.095, 0), Vector3(q.x, y_toit, q.z), 0.016, "galva_pylone", 6)
	var mi: Vector3 = (pts[0] + pts[pts.size() - 1]) * 0.5
	var bt: Vector3 = Vector3(mi.x, minf(mi.y + 0.45, y_toit - 0.12), mi.z)
	RemonteeKit.boite_en(parent, Vector3(0.16, 0.20, 0.10), bt, "peinture_gris")
	RemonteeKit.tube(parent, PackedVector3Array([pts[0] + Vector3(0, 0.095, 0), bt + Vector3(0, -0.10, 0)]), 0.006, "noir_mat", 4)
	RemonteeKit.tube(parent, PackedVector3Array([pts[pts.size() - 1] + Vector3(0, 0.095, 0), bt + Vector3(0, -0.10, 0)]), 0.006, "noir_mat", 4)


## Galets de roulement des pinces débrayables : ils tournent sur le rail de gare, à la vitesse du véhicule (v/r),
## seulement en gare et sur une ligne proche (les deux chemins : boucle GDScript et noyau C++).
static func rouler_en_gare(l: LigneRemontee, dt: float) -> void:
	if dt <= 0.0 or not l._corps_proche or l.tricable() or l.fixe() or l.famille.begins_with("perche"):
		return
	var reg: float = l.regime()
	if reg == 0.0:
		return
	for i in range(l._vehicules.size()):
		var v: VehiculeRemontee = l._vehicules[i][0]
		if v == null or v._galets_roul.is_empty() or not v.visible:
			continue
		var s: float = float(l._vehicules[i][1])
		if String(l.zone(s)[0]) == "ligne":
			continue
		v.rouler(l.vitesse_en(s) * reg * dt)
