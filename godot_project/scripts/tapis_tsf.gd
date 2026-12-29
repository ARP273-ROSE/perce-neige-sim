class_name TapisTsf
extends Node3D
## Tapis roulant d'embarquement d'un télésiège fixe (demande d'utilisateur du 21/12/2026 : « Certains tsf ont des tapis
## roulants au départ, implémente, est-ce que ils vont plus vite, synchro avec portillons et sièges et vitesse »).
## Posé seulement où la fiche de la ligne le dit (réglage « tapis_embarquement », outils/tapis_embarquement.json).
##
## La bande est entraînée en synchronisme avec le câble : v_bande = RAPPORT × v_câble, à tout instant. Tout se règle donc
## sur une seule grandeur, la distance d (m de câble) qui reste au siège avant la ligne d'embarquement : le skieur posé
## sur la bande est à z = z_assise + RAPPORT·d, et le portillon s'ouvre quand il reste au siège ce que la bande met à
## amener le rang. Ralenti, arrêt et reprise ne décalent rien ; en réseau, la phase vient des sièges, déjà calés sur l'hôte.
## La vitesse de la LIGNE ne change pas : le tapis ne fait que réduire l'écart de vitesse au moment de s'asseoir.
##
## Dessin d'après photos d'un télésiège fixe 4 places : bande orange à barrettes blanches, rives d'aluminium, caillebotis
## noirs, seuil clair ; un poteau galvanisé entre deux couloirs, bras à plaque blanche STOP et anse en tube. Cotes ESTIMÉES.

const RAPPORT: float = 1.0 / 3.0             # bande / câble (dossier télésiège de remontees-mecaniques.net : « environ un tiers »)
## Sièges serrés : le siège précédent dépasse le rang en route, à E·r / (1 − r) de la ligne ; il ne faut pas que ce soit
## dans l'axe. Sous 13,8 m d'écart, une bande qui part des portillons mènerait le rang dans son balayage : la bande est
## alors plus courte et le portillon s'ouvre plus tard, le rang rejoignant la bande en se poussant (_regler_longueur).
const DEGAGE: float = 0.60                   # m, au moins, entre l'emprise du siège précédent et l'axe d'un corps
const BANDE_MIN: float = 2.0
const V_POUSSEE: float = 1.3                 # m/s, moyenne en se poussant sur les bâtons — ESTIMÉ
const SEUIL: float = 0.35                    # m, seuil fixe entre les portillons et la bande — ESTIMÉ
const DEPASSE: float = 1.1                   # m de bande au-delà du point où l'on s'assoit — ESTIMÉ
const ATTENTE: float = 0.7                   # m, pieds du rang qui attend derrière les portillons
const T_BRAS: float = 0.4                    # s, le bras s'efface avant qu'on avance — ESTIMÉ
const T_POUSSEE: float = 1.0                 # s, du portillon à la bande en se poussant — ESTIMÉ
const MU: float = 0.30                       # semelle de ski sur bande de caoutchouc mouillée — ESTIMÉ
const JAMBES: float = 0.30                   # m, pieds devant l'assise quand le siège touche les jambes — ESTIMÉ
const OMEGA_BRAS: float = 9.0                # rad/s, bras rappelé vers sa consigne, amortissement critique — ESTIMÉ
const ANGLE_BRAS: float = 1.55                # rad, bras parallèle au couloir (0,24 m d'un corps au milieu de sa place)
const COURSE_BRAS: float = 0.75              # m après les portillons : rang hors du balayage des bras (bras 0,45 + corps 0,30)
const PORTEE: float = 120.0                  # m du skieur : au-delà, rien ne bouge
const PORTEE_CHOC: float = 60.0
const DEMI_CORPS: float = 0.35

## Bancs et sons : [instant (s de jeu de la ligne), événement, distance du siège (m de câble), ouverture].
static var journal: Array = []
static var journaliser: bool = false

var lg: LigneRemontee = null
var places: int = 4
var larg: float = 2.2
var degagement: float = 9.0                  # m, marge retenue par _regler_longueur (bancs)
var _d_ferm: float = 0.0
var x: float = 0.0                           # axe de la bande (repère de la ligne)
var y: float = 0.0
var z_portes: float = 0.0
var z_debut: float = 0.0
var z_fin: float = 0.0
var z_ligne: float = 0.0                     # ligne d'embarquement (LigneRemontee.x_arret)
var ouv: float = 0.0                         # 0 fermé, 1 ouvert
var evenements: Array = []                   # sons à jouer : "ouvre", "ferme"
var chocs: Dictionary = {}                   # véhicule → [angle, vitesse angulaire, base, écrit]
var v_entr: float = 0.0                      # vitesse que la bande a communiquée au joueur (m/s)
var porte: bool = false                      # le joueur est sur la bande
var dernier_choc: Array = []                 # [vitesse relative, perte de vitesse du siège, énergie dissipée (J)]
var dernier_z: float = 0.0                   # pieds du joueur quand le siège l'a pris (repère de la ligne)
var _v_ouv: float = 0.0
var _mat: StandardMaterial3D = null
var _bras: Array = []
var _formes: Array = []
var _proches: PackedInt32Array = PackedInt32Array()
var _t_proches: float = 0.0
var _t: float = 0.0
var _loin: bool = true
var _d_prec: Dictionary = {}
var _z_place: float = -0.42
var _bord_prec: int = -1


static func _leger() -> bool:
	return PerfManager.allege or OS.has_feature("web")


static func voulu(l: LigneRemontee, aval: bool) -> bool:
	return aval and l.famille.begins_with("siege_fixe") and l.role == "" and bool(l.reglage("tapis_embarquement", false))


# --- construction --------------------------------------------------------------------------------------------------

## Portillons, bande et abords de la gare aval, à la place de ceux des autres lignes (LigneRemontee._portillons).
static func construire(l: LigneRemontee, g: Node3D, n_places: int, w: float) -> void:
	var t: TapisTsf = TapisTsf.new()
	t.name = "TapisTsf"
	t.lg = l
	t.places = n_places
	t.larg = w
	t.process_priority = 10                  # après la ligne (0), avant l'embarquement (50) et le skieur (100)
	var q: Vector3 = l.point_embarquement(true)
	var p: Vector3 = l.position_portillons(true)
	t.x = p.x
	t.y = p.y
	t.z_portes = p.z
	t.z_ligne = q.z
	t._mesurer()
	l._enfant(t)
	l.tapis = t
	t._poser_bande()
	await l._pause("tapis : bande")
	t._poser_portillons(g)
	await l._pause("tapis : portillons")
	var ent: Node3D = Node3D.new()
	ent.name = "Portique"
	ent.position = Vector3(0, 0, 3.0)
	g.add_child(ent)
	await PortiqueEntree.construire(ent, l, w * 0.5 + 0.9, l._pause.bind("tapis : portique"))
	await l._pause("tapis : portique")
	l._portillons_gares.append([true, t._bras, t._formes, 99.0, 0.0])


## Fin de bande : au-delà du point où l'assise de CE siège touche les jambes.
func _mesurer() -> void:
	if not lg._vehicules.is_empty():
		_z_place = (lg._vehicules[0][0] as VehiculeRemontee).place_assise(0).z
	z_fin = z_assise() - DEPASSE
	_regler_longueur()


## Pieds du skieur quand le siège, à la ligne d'embarquement, touche ses jambes.
func z_assise() -> float:
	return z_ligne + _z_place - JAMBES


## La plus longue bande, depuis les portillons, qui laisse passer le siège précédent à DEGAGE m du rang ; puis l'instant de
## fermeture. Trajectoire vraie du siège (câble de la gare), emprise de son assise à son dossier.
func _regler_longueur() -> void:
	var ecart: float = lg.longueur_boucle / lg.nombre_vehicules() if lg.nombre_vehicules() > 0 else lg.espacement
	var s0: float = lg.s_gare(true, lg.x_arret(lg.longueur_zone(true)))
	var poses: Array = []                    # [distance du siège, place, sens de marche]
	for k in range(-20, 160):
		var pc: Array = lg._point_cable(s0 - 0.1 * k)
		var m: Vector3 = pc[1]
		poses.append([0.1 * k, Vector2((pc[0] as Vector3).x, (pc[0] as Vector3).z), Vector2(m.x, m.z).normalized()])
	var pleine: float = z_portes - SEUIL - z_assise()
	var l: float = pleine
	while true:
		z_debut = z_assise() + l
		degagement = _marge(poses, ecart)
		if degagement >= DEGAGE or l - 0.15 < BANDE_MIN:
			break
		l -= 0.15
	_d_ferm = d_ouverture()
	while _d_ferm > 0.0 and z_rang(_d_ferm) > z_portes - COURSE_BRAS:
		_d_ferm -= 0.02


func _marge(poses: Array, ecart: float) -> float:
	var m: float = 9.0
	for e in poses:
		var z: float = z_rang(float(e[0]) + ecart)
		for k in range(places):
			var v: Vector2 = Vector2(x + (k - 0.5 * (places - 1)) * 0.50, z) - (e[1] as Vector2)
			var av: float = v.dot(e[2])
			var tr: float = absf(v.dot((e[2] as Vector2).orthogonal()))
			m = minf(m, Vector2(maxf(tr - larg * 0.5, 0.0), maxf(absf(av) - absf(_z_place), 0.0)).length())
	return m


## Du portillon à la bande, en se poussant.
func t_poussee() -> float:
	return maxf(T_POUSSEE, (z_portes + ATTENTE - z_debut) / V_POUSSEE)


static func _image_bande() -> Image:
	# un pas de 0,5 m sur toute la largeur d'un couloir : rainures fines, une barrette blanche interrompue
	var im: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for j in range(64):
		for i in range(64):
			var c: Color = Color(0.90, 0.50, 0.13) if j % 4 < 3 else Color(0.74, 0.39, 0.09)
			if (j % 32) < 6 and i > (6 if j < 32 else 22) and i < (42 if j < 32 else 58):
				c = Color(0.90, 0.89, 0.84)
			im.set_pixel(i, j, c)
	im.generate_mipmaps()
	return im


static var _texture: ImageTexture = null
static var _verrou: Mutex = Mutex.new()


func _poser_bande() -> void:
	_verrou.lock()
	if _texture == null:
		_texture = ImageTexture.create_from_image(_image_bande())
	_verrou.unlock()
	_mat = FilPrincipal.demander(func() -> StandardMaterial3D:
		var mb: StandardMaterial3D = StandardMaterial3D.new()
		mb.albedo_texture = _texture
		mb.roughness = 0.85
		mb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return mb)
	var l: float = z_debut - z_fin
	var qm: PlaneMesh = PlaneMesh.new()
	qm.size = Vector2(larg, l)
	_mat.uv1_scale = Vector3(float(places), l / 0.5, 1.0)
	var bande: MeshInstance3D = MeshInstance3D.new()
	bande.name = "Bande"
	bande.mesh = qm
	bande.material_override = _mat
	bande.position = Vector3(x, y + 0.035, (z_debut + z_fin) * 0.5)
	bande.visibility_range_end = 250.0
	add_child(bande)
	# abords immobiles : rives, caillebotis, seuils, poteaux de bois et cordes — fusionnés par matériau
	var fixe: Node3D = Node3D.new()
	fixe.name = "Abords"
	fixe.position = Vector3(x, y, 0.0)
	add_child(fixe)
	var zm: float = (z_debut + z_fin) * 0.5
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(fixe, Vector3(0.05, 0.12, l), Vector3(sx * (larg * 0.5 + 0.025), 0.0, zm), "alu_pince")
		var lc: float = 0.55
		# (dessus à 5 cm du sol, pied dessous : à 2,7 cm la neige lui disputait l'affichage — banc_sols_gares, 28/12/2026)
		RemonteeKit.boite_en(fixe, Vector3(lc, 0.12, l), Vector3(sx * (larg * 0.5 + 0.05 + lc * 0.5), -0.01, zm), "gris_noir")
	RemonteeKit.boite_en(fixe, Vector3(larg, 0.12, SEUIL), Vector3(0, -0.01, z_debut + SEUIL * 0.5), "blanc_plaque")
	RemonteeKit.boite_en(fixe, Vector3(larg, 0.12, 0.5), Vector3(0, -0.01, z_fin - 0.25), "blanc_plaque")
	# cordes entre poteaux de bois, du portillon vers la file, des deux côtés
	for sx in [-1.0, 1.0]:
		var xa: float = sx * (larg * 0.5 + 0.12)
		var xb: float = sx * (larg * 0.5 + 0.75)
		RemonteeKit.barre(fixe, Vector3(xb, 0.0, z_portes + 1.7), Vector3(xb, 1.15, z_portes + 1.7), 0.09, "bois_meleze", 8)
		for h in [0.55, 0.92]:
			var prec: Vector3 = Vector3(xa, h, z_portes)
			var n_c: int = 2 if _leger() else 4
			for k in range(1, n_c + 1):
				var u: float = float(k) / n_c
				var s: Vector3 = Vector3(lerpf(xa, xb, u), h - 0.10 * 4.0 * u * (1.0 - u), z_portes + 1.7 * u)
				RemonteeKit.barre(fixe, prec, s, 0.018, "blanc_plaque", 5)
				prec = s
	MeshMerge.merge(fixe, [], "Abords")
	for mi in fixe.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = 250.0


## `g` : repère des portillons (X en travers, −Z vers la ligne d'embarquement), comme les autres lignes.
func _poser_portillons(g: Node3D) -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	g.add_child(corps)
	var pot: Node3D = Node3D.new()
	pot.name = "Poteaux"
	g.add_child(pot)
	for k in range(places + 1):
		var xp: float = -larg * 0.5 + 0.10 + 0.50 * k
		RemonteeKit.cylindre(pot, 0.035, 0.035, 1.12, Transform3D(Basis.IDENTITY, Vector3(xp, 0.56, 0)), "galva_pylone", 8)
	MeshMerge.merge(pot, [], "Poteaux")
	for k in range(places):
		var droite: bool = k >= (places + 1) / 2
		var sens: float = -1.0 if droite else 1.0
		var b: Node3D = Node3D.new()
		b.name = "Bras%d" % k
		b.position = Vector3(-larg * 0.5 + 0.10 + 0.50 * (k + (1 if droite else 0)), 0, 0)
		b.set_meta("sens", sens)
		g.add_child(b)
		RemonteeKit.coussin(b, Vector3(0.40, 0.17, 0.03), Transform3D(Basis.IDENTITY, Vector3(sens * 0.23, 1.00, 0)), "blanc_plaque", 0.014)
		var pts: Array = [Vector3(sens * 0.03, 0.86, 0), Vector3(sens * 0.24, 0.84, 0), Vector3(sens * 0.33, 0.76, 0),
			Vector3(sens * 0.33, 0.62, 0), Vector3(sens * 0.24, 0.54, 0), Vector3(sens * 0.03, 0.62, 0)]
		for j in range(pts.size() - 1):
			RemonteeKit.barre(b, pts[j], pts[j + 1], 0.016, "galva_pylone", 6)
		MeshMerge.merge(b, [], "Bras", true)
		# (allégé : l'inscription seulement du côté de la file)
		for sz in ([1.0] if _leger() else [-1.0, 1.0]):
			var stop: MeshInstance3D = RemonteeKit.texte_fige(b, "STOP", 64, 0.0016, Color(0.78, 0.05, 0.06))
			stop.position = Vector3(sens * 0.23, 1.00, sz * 0.017)
			stop.rotation.y = 0.0 if sz > 0.0 else PI
		for mi in b.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).visibility_range_end = 60.0 if _leger() else 120.0
		_bras.append(b)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bo: BoxShape3D = BoxShape3D.new()
		bo.size = Vector3(0.47, 1.0, 0.08)
		cs.shape = bo
		cs.position = b.position + Vector3(sens * 0.23, 0.5, 0)
		corps.add_child(cs)
		_formes.append(cs)


# --- cinématique : tout en fonction de d, distance de câble du siège à la ligne d'embarquement -----------------------

func d_bande() -> float:
	return (z_debut - z_assise()) / RAPPORT


## Ouverture : le siège est encore à la bande entière, plus la poussée du rang et l'effacement des bras.
func d_ouverture() -> float:
	return d_bande() + lg.vitesse * (T_BRAS + t_poussee())


## Fermeture : le rang est sorti du balayage des bras.
func d_fermeture() -> float:
	return _d_ferm


## Pieds (z, repère de la ligne) du rang qui prendra le siège à d m : bande, puis poussée, puis attente au portillon.
func z_rang(d: float) -> float:
	var db: float = d_bande()
	if d <= db:
		return z_assise() + RAPPORT * maxf(d, 0.0)
	var z0: float = z_portes + ATTENTE
	var tp: float = clampf(1.0 - (d - db) / (lg.vitesse * t_poussee()), 0.0, 1.0)
	# départ arrêté, arrivée à la vitesse de la bande (Hermite)
	var course: float = z0 - z_debut
	var v1: float = RAPPORT * lg.vitesse * t_poussee() / course
	return z0 - course * (tp * tp * (3.0 - 2.0 * tp) + v1 * tp * tp * (tp - 1.0))


## File dessinée : [[rang dans `ordre`, z des pieds]…] ; `ordre` : [[d, véhicule]…] trié (SkieursPistes._file_aval).
func rangs(ordre: Array, attente_max: int) -> Array:
	var out: Array = []
	var ecart: float = lg.longueur_boucle / maxf(float(lg.nombre_vehicules()), 1.0)
	var d_o: float = d_ouverture()
	for r in range(ordre.size()):
		var d: float = float(ordre[r][0])
		if d <= d_o:
			out.append([r, z_rang(d)])
			continue
		# place dans la file : on avance d'une place quand le rang de devant est parti
		var q: float = (d - d_o) / ecart
		var n: int = int(ceil(q))
		var f: float = smoothstep(0.05, 0.45, float(n) - q)
		if n > attente_max:
			break
		var recul: float = SkieursPistes.PAS_RANG * (float(n) - f)
		if n == attente_max:
			if f <= 0.001:
				break
			recul += SkieursPistes.RECUL_ARRIVEE * (1.0 - f)
		out.append([r, z_portes + ATTENTE + recul])
	return out


## Le rang de ce siège est dans le balayage des bras.
func rang_dessous(d: float) -> bool:
	var z: float = z_rang(d)
	return d > 0.0 and z < z_portes + DEMI_CORPS and z > z_portes - COURSE_BRAS


func distance_siege(i: int) -> float:
	return fposmod(lg.s_gare(true, lg.x_arret(lg.longueur_zone(true))) - float(lg._vehicules[i][1]), lg.longueur_boucle)


func v_bande() -> float:
	return RAPPORT * lg.vitesse * lg.regime()


func _joueur() -> SkieurJoueur:
	var rd: Node = lg.get_parent()
	while rd != null and not rd is RemonteesDomaine:
		rd = rd.get_parent()
	return (rd as RemonteesDomaine).skieur if rd != null else null


## Un pas (LigneRemontee._maj_portillons, au rythme de la ligne).
func avancer(delta: float) -> void:
	_t += delta
	if _loin or delta <= 0.0:
		return
	_t_proches -= delta
	if _t_proches <= 0.0:
		_t_proches = 0.5
		_proches.clear()
		for i in range(lg.nombre_vehicules()):
			if distance_siege(i) < d_ouverture() + 6.0 + lg.vitesse:
				_proches.append(i)
	var consigne: float = 0.0
	var d_c: float = -1.0
	for i in _proches:
		var d: float = distance_siege(i)
		if d <= d_ouverture() and d >= d_fermeture():
			d_c = d
			# (ligne arrêtée : refermé, sauf si le rang est déjà sous les bras)
			if lg.regime() > 0.05 or rang_dessous(d):
				consigne = 1.0
		# siège arrivé au rang : ses passagers s'assoient, à la vitesse de la bande
		var dp: float = float(_d_prec.get(i, INF))
		if dp < 5.0 and d > lg.longueur_boucle * 0.5:
			var n: int = lg.passagers(i, true)
			if n > 0:
				_choquer(i, OccupationRemontees.PAX_KG * n, lg.vitesse * lg.regime() - v_bande())
		_d_prec[i] = d
	# quelqu'un sous les bras : ils restent effacés (cellule)
	if ouv > 0.1 and _occupe():
		consigne = 1.0
	var avant: float = ouv
	var n_pas: int = maxi(1, int(ceil(delta / 0.01)))
	var h: float = delta / n_pas
	for k in range(n_pas):
		_v_ouv += (OMEGA_BRAS * OMEGA_BRAS * (consigne - ouv) - 2.0 * OMEGA_BRAS * _v_ouv) * h
		ouv += _v_ouv * h
	if absf(ouv - consigne) < 0.002 and absf(_v_ouv) < 0.01:
		ouv = consigne
		_v_ouv = 0.0
	# bruit au décrochage du bras et à son retour en butée
	if avant < 0.03 and ouv >= 0.03 and consigne > 0.5:
		_dire("ouvre", d_c)
	elif avant > 0.05 and ouv <= 0.05:
		_dire("ferme", d_c)
	if ouv != avant:
		for b in _bras:
			(b as Node3D).rotation.y = ANGLE_BRAS * ouv * float((b as Node3D).get_meta("sens", 1.0))
		for cs in _formes:
			(cs as CollisionShape3D).disabled = ouv > 0.5
	_mat.uv1_offset.y = fposmod(_mat.uv1_offset.y - v_bande() * delta / 0.5, 1.0)


func _dire(quoi: String, d: float) -> void:
	evenements.append(quoi)
	if evenements.size() > 8:
		evenements.pop_front()
	if journaliser:
		journal.append([_t, quoi, d, ouv])


func _occupe() -> bool:
	var sk: SkieurJoueur = _joueur()
	if sk == null or not sk.actif or sk.embarque:
		return false
	var p: Vector3 = lg.to_local(sk.global_position)
	return absf(p.x - x) < larg * 0.5 + 0.2 and p.z < z_portes + 0.15 and p.z > z_portes - COURSE_BRAS and absf(p.y - y) < 1.5


# --- joueur porté, choc du siège ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var sk: SkieurJoueur = _joueur()
	if sk == null or lg == null or not lg.pret:
		_loin = true
		return
	var pl: Vector3 = lg.to_local(sk.global_position if sk.actif else lg.get_viewport().get_camera_3d().global_position)
	var d2: float = Vector2(pl.x - x, pl.z - z_debut).length()
	_loin = d2 > PORTEE
	if _loin:
		porte = false
		v_entr = 0.0
		return
	if sk.actif:
		_tenir(sk, pl)
		_porter(sk, pl, delta)
		_guetter_assis(sk)
	if not chocs.is_empty():
		_balancer(delta)


## La bande entraîne le skieur par frottement, jamais plus fort que MU·g : trop lent, elle le tire (v_entr) ; trop rapide
## (il pousse sur ses bâtons), elle le freine (_v_ski). Au bout, il repart avec la vitesse acquise. Jamais posé d'autorité.
func _porter(sk: SkieurJoueur, pl: Vector3, delta: float) -> void:
	if not sk.embarque:
		dernier_z = pl.z
	var sur: bool = not sk.embarque and absf(pl.x - x) < larg * 0.5 and pl.z < z_debut and pl.z > z_fin and absf(pl.y - y) < 0.6
	var av: Vector3 = lg.global_transform.basis * Vector3(0, 0, -1)
	if sur:
		porte = true
		var dv: float = MU * 9.81 * delta
		var propre: float = sk._v_ski.dot(av) if sk.chausse else 0.0
		var ecart: float = v_bande() - (propre + v_entr)
		if ecart >= 0.0:
			v_entr += minf(ecart, dv)
		elif propre > 0.0:
			sk._v_ski -= av * minf(minf(-ecart, dv), propre)
		else:
			v_entr -= minf(-ecart, dv)
		sk.global_position += av * (v_entr * delta)
	elif porte:
		porte = false
		if not sk.embarque and sk.chausse:
			sk._v_ski += av * v_entr
		if not sk.embarque:
			v_entr = 0.0


## Arrêté derrière les portillons sans rien commander : il tient sur ses carres (la pente du quai le poussait dans les bras,
## qui restaient ouverts sur lui).
func _tenir(sk: SkieurJoueur, pl: Vector3) -> void:
	if sk.embarque or not sk.chausse or absf(pl.x - x) > larg * 0.5 + 0.3 or absf(pl.y - y) > 0.8:
		return
	if pl.z > z_portes + 0.10 and pl.z < z_portes + 2.5 and sk._v_ski.length() < 0.8 \
			and sk.entree.length() < 0.1 and sk._clavier().length() < 0.1:
		sk.frein_auto = maxf(sk.frein_auto, 0.3)


func _guetter_assis(sk: SkieurJoueur) -> void:
	var rd: RemonteesDomaine = null
	var n: Node = lg.get_parent()
	while n != null and rd == null:
		rd = n as RemonteesDomaine
		n = n.get_parent()
	var i: int = -1
	if rd != null and sk.embarque and not rd.a_bord.is_empty() and rd.a_bord[0] == lg:
		i = int(rd.a_bord[1])
	if i >= 0 and _bord_prec < 0 and distance_ligne(i) < 4.0:
		_choquer(i, OccupationRemontees.PAX_KG, lg.vitesse * lg.regime() - v_entr)
		v_entr = 0.0
	_bord_prec = i


## Écart (m de câble, sans signe) du siège i à la ligne d'embarquement.
func distance_ligne(i: int) -> float:
	var d: float = distance_siege(i)
	return minf(d, lg.longueur_boucle - d)


## Choc mou : les passagers (masse mp) prennent la vitesse du siège, le siège en perd mp/(mp+M)·v_rel ; il est pendu,
## l'écart part en balancement autour de la pince. Énergie dissipée : ½·mp·M/(mp+M)·v_rel².
func _choquer(i: int, mp: float, v_rel: float) -> void:
	var v: VehiculeRemontee = lg.vehicule(i)
	if v == null or v_rel <= 0.0 or not is_instance_valid(v):
		return
	var dv: float = mp / (mp + v.masse) * v_rel
	dernier_choc = [v_rel, dv, 0.5 * mp * v.masse / (mp + v.masse) * v_rel * v_rel]
	var sk: SkieurJoueur = _joueur()
	if sk == null or v.global_position.distance_to(sk.global_position) > PORTEE_CHOC:
		return
	var c: Array = chocs.get(i, [0.0, 0.0, 0.0, NAN])
	c[1] = float(c[1]) - dv / v.longueur_pendule             # (phi > 0 : assise vers l'avant ; le siège est retenu)
	chocs[i] = c


## Balancement du choc, ajouté à celui de la ligne (petits angles : les deux se superposent).
func _balancer(delta: float) -> void:
	for i in chocs.keys():
		var c: Array = chocs[i]
		var v: VehiculeRemontee = lg.vehicule(i) if i < lg.nombre_vehicules() else null
		if v == null or v._susp == null or not v.visible:
			chocs.erase(i)
			continue
		var r: Vector3 = v._susp.rotation
		if is_nan(float(c[3])) or not is_equal_approx(r.x, float(c[3])):
			c[2] = r.x                          # (la ligne vient de reposer le siège ; sinon, il porte encore notre angle)
		var w2: float = 9.81 / v.longueur_pendule
		var k_a: float = 2.0 * v.zeta_en_marche(lg.vitesse * lg.regime()) * sqrt(w2)
		var n: int = maxi(1, int(ceil(minf(delta, 0.1) / 0.008)))
		var h: float = minf(delta, 0.1) / n
		for k in range(n):
			c[1] = float(c[1]) + (-w2 * sin(float(c[0])) - k_a * float(c[1])) * h
			c[0] = float(c[0]) + float(c[1]) * h
		if absf(float(c[0])) < 0.002 and absf(float(c[1])) < 0.004:
			v._susp.rotation = Vector3(float(c[2]), r.y, r.z)
			chocs.erase(i)
			continue
		c[3] = float(c[2]) + float(c[0])
		v._susp.rotation = Vector3(float(c[3]), r.y, r.z)
