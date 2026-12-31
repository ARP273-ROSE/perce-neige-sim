class_name DomaineSkiable
extends Node3D
## Le domaine skiable du skieur jouable (07/10/2026) : jalons des pistes
## d'OpenStreetMap (PistesDonnees), nom de la piste où l'on est, et le
## fantôme des descentes d'un utilisateur (FantomesDonnees).
## Retour d'utilisateur : « tu as balisé les pistes ? » ; « je t'ai mis mes trajectoires
## GPX, si jamais ça peut t'aider ».
##
## Jalons : un de chaque côté de la piste tous les PAS_JALON mètres, de la
## couleur de la piste (verte, bleue, rouge, noire) ; regroupés par cases
## de 1 km pour n'afficher que ceux d'à côté.

const PAS_JALON: float = 40.0
const H_JALON: float = 1.6
const CASE: float = 1000.0
const COULEURS: Array = [Color(0.10, 0.58, 0.22), Color(0.10, 0.33, 0.85),
	Color(0.85, 0.12, 0.10), Color(0.06, 0.06, 0.07), Color(0.96, 0.80, 0.12), Color(0.13, 0.12, 0.12)]
## Un fantôme part quand le skieur chaussé bouge à moins de R_DEPART de son
## départ ; arrivée : à moins de R_ARRIVEE de la gare de Val Claret.
## Panneaux ronds des bords de piste (retour d'utilisateur, 07/10/2026 : « rajoute les
## panneaux ronds des bords de piste de la couleur adéquate avec marqué
## Tignes et le nom de la piste, sinon je suis perdu ») : un disque de la
## couleur de la piste sur un poteau, à droite en descendant, au départ et
## tous les PAS_PANNEAU mètres, « TIGNES » et le nom de la piste.
const PAS_PANNEAU: float = 250.0
const H_POTEAU: float = 2.2
const ENFONCE: float = 1.2                # le poteau descend 1,2 m sous le sol calculé : le sol
                                           # AFFICHÉ (maille 25 m) s'en écarte, et le panneau
                                           # « flottait dans l'air » (retour d'utilisateur, 08/10/2026)
const R_DISQUE: float = 0.45
const MARGE_JALON_BATI: float = 0.6    # m, au-delà de l'emprise des gares et des édifices (demi-disque)
var n_panneaux: int = 0
var n_panneaux_directions: int = 0
const PanneauxSecurite: GDScript = preload("res://scripts/panneaux_securite.gd")
var n_panneaux_securite: Dictionary = {}      # genre → nombre
## Enneigement de culture : canons déplaçables et perches fixes (Enneigement).
var enneigement: Enneigement = null
const PanneauxDirections: GDScript = preload("res://scripts/panneaux_directions.gd")
const AmbiancePistes: GDScript = preload("res://scripts/ambiance_pistes.gd")
var ambiance: Node3D = null             # piste fermée, bord de crête (AmbiancePistes)
const PlanPistesPanneau: GDScript = preload("res://scripts/plan_pistes_panneau.gd")
var plan_pistes: Node3D = null          # panneaux lumineux de plan des pistes (PlanPistesPanneau)
## Pistes fermées par réglage (indices de PistesDonnees.PISTES) : `fermer_piste`, `--pistes-fermees=Nom;Nom`. Le jeu
## n'avait d'état ouvert / fermé que pour les pistes des tracés de course (SkieursPistes.pistes_fermees) : les deux
## s'ajoutent dans `pistes_fermees()`.
var fermees_reglage: Dictionary = {}
var _piquets: Dictionary = {}           # piste → [côté −, côté +] : [[pied, tangente de l'axe]…]
const R_DEPART: float = 40.0
const R_ARRIVEE: float = 200.0
## Les N_DESCENTES_PN premières descentes vont de la gare du glacier à Val Claret (arrivée : la gare) ; les suivantes,
## partout sur le domaine (traces GPS d'un utilisateur, 01/12/2026), arrivent au bout de leur trace.
const N_DESCENTES_PN: int = 5
const R_ARRIVEE_TRACE: float = 50.0

var relief: ReliefBuilder = null
var fantome: FantomeSki = null
## Un skieur particulier croisé sur les pistes (SkieursPistes.croise) : main en fait une pique.
signal skieur_croise(type: String)
var skieurs: SkieursPistes = null
var courses: TracesCourse = null
## Faune autour de la caméra (marmottes, chamois, chocards, gypaète barbu, dahu) ; ses piques passent par skieur_croise.
var faune: Faune = null
## Manche du joueur sur un tracé de course : annonces [fr, en] ; position du joueur fournie par main.
signal course_annonce(fr: String, en: String)
var position_joueur: Callable = Callable()
var _construit: bool = false
## Construction finie (avec écran, elle s'étale sur plusieurs images : 100 ms d'un bloc à l'entrée en skieur,
## relevé du 10/11/2026 ; sans écran, d'un trait).
var pret: bool = false
var _t_tranche: int = 0
## Part de l'image prise par la construction ; l'écran de chargement l'élargit (porte.gd, _tranche_ecran).
const TRANCHE_US: int = 4000
var tranche_us: int = TRANCHE_US


func _tranche() -> void:
	if _abandon:
		return
	if (DisplayServer.get_name() != "headless" or ReliefBuilder.tranches_forcees) and Time.get_ticks_usec() - _t_tranche > tranche_us:
		await _attendre_image(false)
		_t_tranche = Time.get_ticks_usec()


## Attente de l'image suivante (process_frame, ou frame_post_draw pour relire les faces dessinées) par un signal du
## domaine relayé : à la fermeture, _exit_tree le déclenche et la construction s'arrête là. Une chaîne de coroutines
## suspendue à la libération de son nœud fuit dans Godot 4.6 (frame_post_draw : le RenderingServer survit même à la
## scène), et la sortie du jeu plantait sous Windows — 0xC0000005 en fermant la fenêtre peu après l'entrée en
## skieur (17/11/2026).
signal _image
signal _dessin
var _abandon: bool = false
var _attentes: Array = [0, 0]          # [images, dessins] attendus (la pose des faces et la suite vont de front)


func _attendre_image(apres_dessin: bool) -> void:
	if _abandon:
		return
	# (relais permanent tant qu'on attend, qui se retire ensuite de lui-même : deux chaînes vont de front, un relais
	# à un coup partagé échouait — « already connected » — et laissait l'une en plan ; deux signaux, la relecture des
	# faces doit suivre le dessin)
	var k: int = 1 if apres_dessin else 0
	var src: Signal = RenderingServer.frame_post_draw if apres_dessin else get_tree().process_frame
	var cb: Callable = _relayer_dessin if apres_dessin else _relayer_image
	if not src.is_connected(cb):
		src.connect(cb)
	_attentes[k] += 1
	if apres_dessin:
		await _dessin
	else:
		await _image
	_attentes[k] -= 1


func _relayer_image() -> void:
	if int(_attentes[0]) == 0:
		get_tree().process_frame.disconnect(_relayer_image)
	else:
		_image.emit.call_deferred()        # (en différé : hors de l'émission du signal relayé)


func _relayer_dessin() -> void:
	if int(_attentes[1]) == 0:
		RenderingServer.frame_post_draw.disconnect(_relayer_dessin)
	else:
		_dessin.emit.call_deferred()


func _exit_tree() -> void:
	if RenderingServer.frame_post_draw.is_connected(_relayer_dessin):
		RenderingServer.frame_post_draw.disconnect(_relayer_dessin)
	if get_tree().process_frame.is_connected(_relayer_image):
		get_tree().process_frame.disconnect(_relayer_image)
	if int(_attentes[0]) + int(_attentes[1]) > 0:
		_abandon = true
		_image.emit()
		_dessin.emit()
var _axes: Array = []                  # axes des pistes (PackedVector2Array)
var _cadres: Array = []                # leur emprise (Rect2), pour ne tester que les voisines
var _t_piste: float = 0.0
var _piste: Array = ["", -1]
## Chrono du skieur depuis le départ du fantôme (−1 : pas de course).
var chrono: float = -1.0
## Dernier résultat d'une course contre le fantôme (texte), "" sinon.
var resultat: String = ""


func construire(r: ReliefBuilder) -> void:
	relief = r
	if _construit or relief == null or not relief.pret:
		return
	_construit = true
	_t_tranche = Time.get_ticks_usec()
	var cases: Dictionary = {}          # Vector3i(case x, case z, couleur) → [Transform3D]
	_axes.clear()
	_cadres.clear()
	for i in range(PistesDonnees.PISTES.size()):
		var a: PackedVector2Array = PistesDonnees.axe(i)
		_axes.append(a)
		var cadre: Rect2 = Rect2(a[0], Vector2.ZERO)
		for v in a:
			cadre = cadre.expand(v)
		_cadres.append(cadre.grow(PistesDonnees.LARGEUR))
	_indexer_axes()
	var directions: RefCounted = PanneauxDirections.new(self)
	for ip in range(PistesDonnees.PISTES.size()):
		var c: int = PistesDonnees.PISTES[ip][1]
		if c < 0 or c == PistesDonnees.HAUTE_MONTAGNE:      # (haute montagne : non balisée, pas de jalons)
			continue
		var pts: PackedVector2Array = _axes[ip]
		var reste: float = PAS_JALON * 0.5
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var l: float = a.distance_to(b)
			if l < 1e-3:
				continue
			var t: Vector2 = (b - a) / l
			var nrm: Vector2 = Vector2(-t.y, t.x)
			var u: float = reste
			while u < l:
				var q: Vector2 = a + t * u
				for sg in [-1.0, 1.0]:
					var j: Vector2 = q + nrm * sg * (PistesDonnees.LARGEUR * 0.5)
					if not relief.dans_le_bloc(j.x, j.y):
						continue
					# (ni jalon ni panneau rond dans une gare ou un édifice : l'axe de la carte traverse parfois le bâtiment —
					# un panneau de la piste Isards sortait des marches du pavillon d'entrée du Sancy, 27/12/2026)
					if directions.dans_bati(j, MARGE_JALON_BATI):
						continue
					# (sol sans la fenêtre fine de la PWA : la repose suit, _sur_sol_modifie)
					var y: float = relief.hauteur_sol_ref(j.x, j.y) if relief.has_method("hauteur_sol_ref") else relief.hauteur_sol(j.x, j.y)
					if not _piquets.has(ip):
						_piquets[ip] = [[], []]
					(_piquets[ip][0 if sg < 0.0 else 1] as Array).append([Vector3(j.x, y, j.y), t])
					var cle: Vector3i = Vector3i(int(floor(j.x / CASE)), int(floor(j.y / CASE)), c)
					if not cases.has(cle):
						cases[cle] = []
					(cases[cle] as Array).append(Transform3D(Basis.IDENTITY, Vector3(j.x, y + H_JALON * 0.5, j.y)))
				u += PAS_JALON
			reste = u - l
		await _tranche()
		if _abandon:
			return
	await _construire_panneaux()
	if _abandon:
		return
	# flèches indicatrices aux départs et aux croisements (photos du 15/12/2026)
	await directions.construire()
	if _abandon:
		return
	# croisements, téléskis qui traversent, ralentir, débutants, hors-piste (21/12/2026)
	var securite: RefCounted = PanneauxSecurite.new(directions)
	await securite.construire()
	if _abandon:
		return
	n_panneaux_securite = securite.compte
	set_meta("mats", directions.mats)             # (bancs)
	set_meta("securite", securite.poses)
	# piste fermée (filet, banderole, plaque à chaîne) et bords de crête (25/12/2026)
	ambiance = AmbiancePistes.new()
	ambiance.name = "AmbiancePistes"
	add_child(ambiance)
	await ambiance.construire(self, directions)
	if _abandon:
		return
	# panneaux lumineux de plan des pistes, voyants ouvert / fermé (25/12/2026)
	plan_pistes = PlanPistesPanneau.new()
	plan_pistes.name = "PlanPistes"
	add_child(plan_pistes)
	await plan_pistes.construire(self, directions)
	if _abandon:
		return
	# canons à neige et perches en bord des pistes basses (22/12/2026)
	enneigement = Enneigement.new()
	enneigement.name = "Enneigement"
	add_child(enneigement)
	await enneigement.construire(self, directions)
	if _abandon:
		return
	await _tranche()
	if _abandon:
		return
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.028
	mesh.bottom_radius = 0.034
	mesh.height = H_JALON
	mesh.radial_segments = 6
	# (12 triangles au lieu de 36 : ni bouts ni anneau, invisibles sur un piquet de 6 cm ; plus de 500 000
	# triangles à l'écran à chaque endroit, relevés du 04/11/2026)
	mesh.rings = 0
	mesh.cap_top = false
	mesh.cap_bottom = false
	var mats: Array = []
	for col in COULEURS:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.6
		mats.append(m)
	var n: int = 0
	for cle in cases:
		var xs: Array = cases[cle]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xs.size()
		for k in range(xs.size()):
			mm.set_instance_transform(k, xs[k])
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.name = "Jalons"
		mi.multimesh = mm
		_lots_sol.append([Rect2(Vector2((cle as Vector3i).x, (cle as Vector3i).y) * CASE, Vector2.ONE * CASE), mm, xs])
		mi.material_override = mats[(cle as Vector3i).z]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 900.0   # jalons : lots par case de terrain, portée mesurée à leur centre
		mi.layers = 1 | Cabin.LAYER_VOIE
		add_child(mi)
		n += xs.size()
		await _tranche()
		if _abandon:
			return
	fantome = FantomeSki.new()
	fantome.name = "Fantome"
	fantome.relief = relief
	add_child(fantome)
	await _tranche()
	if _abandon:
		return
	# (la main rendue entre chacun : skieurs, courses et faune d'un trait figeaient l'image 0,7 s — 28/12/2026)
	# skieurs sur les pistes autour de la caméra (affluence selon l'heure)
	var sp: SkieursPistes = SkieursPistes.new()
	sp.name = "SkieursPistes"
	var t0: int = Time.get_ticks_usec()
	sp.preparer(relief)
	_chrono("domaine skieurs", t0)
	skieurs = sp
	skieurs.fermees_reglage = fermees_reglage
	skieurs.pistes_fermees = fermees_reglage.duplicate()
	add_child(skieurs)
	skieurs.croise.connect(func(t: String) -> void: skieur_croise.emit(t))
	await _tranche()
	if _abandon:
		return
	# tracés de Coupe du monde (Face de Bellevarde, OK) : portes, départ, arrivée ; coureurs à dossard
	t0 = Time.get_ticks_usec()
	courses = TracesCourse.new()
	courses.name = "TracesCourse"
	add_child(courses)
	courses.position_joueur = position_joueur
	courses.annonce.connect(func(f: String, e: String) -> void: course_annonce.emit(f, e))
	courses.preparer(relief, skieurs)
	_chrono("domaine courses", t0)
	await _tranche()
	if _abandon:
		return
	t0 = Time.get_ticks_usec()
	var fa: Faune = Faune.new()
	fa.name = "Faune"
	fa.hors_piste = hors_piste
	fa.preparer(relief)
	faune = fa
	add_child(faune)
	_chrono("domaine faune", t0)
	faune.croise.connect(func(t: String) -> void: skieur_croise.emit(t))
	print("[Domaine] %d jalons, %d panneaux, %d mâts de directions, sécurité %s, %d fantômes" % [n, n_panneaux, n_panneaux_directions, n_panneaux_securite, FantomesDonnees.DESCENTES.size()])
	pret = true
	# (graphe des itinéraires de la BOUCLE, en fond : il coûtait 80 ms d'un bloc au départ de la descente)
	await _preparer_graphe()


static func _chrono(nom: String, t0: int) -> void:
	if Prof.actif:
		Prof.ajouter(nom, t0)


## Panneaux ronds : poteaux et disques en MultiMesh par couleur ; face
## dessinée par piste (PanneauPiste : nom en arc, TIGNES en arc) et numéro de
## balise en Label3D ; visibles à 350 m.
func _construire_panneaux() -> void:
	var poteau: CylinderMesh = CylinderMesh.new()
	poteau.top_radius = 0.055
	poteau.bottom_radius = 0.065
	poteau.height = H_POTEAU + ENFONCE
	poteau.radial_segments = 8
	poteau.rings = 1
	var disque: CylinderMesh = CylinderMesh.new()
	disque.top_radius = R_DISQUE
	disque.bottom_radius = R_DISQUE
	disque.height = 0.035
	disque.radial_segments = 28
	disque.rings = 0
	# liseré blanc : un disque un peu plus grand, juste derrière
	var cercle: CylinderMesh = CylinderMesh.new()
	cercle.top_radius = R_DISQUE + 0.06
	cercle.bottom_radius = R_DISQUE + 0.06
	cercle.height = 0.03
	cercle.radial_segments = 28
	cercle.rings = 0
	var m_cercle: StandardMaterial3D = StandardMaterial3D.new()
	m_cercle.albedo_color = Color(0.96, 0.96, 0.94)
	m_cercle.roughness = 0.5
	var m_pot: StandardMaterial3D = StandardMaterial3D.new()
	m_pot.albedo_color = Color(0.35, 0.36, 0.38)
	m_pot.roughness = 0.7
	var par_couleur: Dictionary = {}          # couleur → [[xf poteau, xf disque], …]
	var textes: Array = []                    # [position, normale, nom, couleur, n° de balise, piste]
	# Au SOMMET d'un piquet de bord de piste sur trois, du côté droit en
	# descendant ; numéros DÉCROISSANTS vers la plaine (le plus grand en haut,
	# 1 en bas) — retour d'utilisateur, 09/10/2026 : « les panneaux c'est décroissant vers le
	# bas, et ça ne flotte pas en lévitation : sur les piquets de bord de
	# piste, tous les 3 piquets un panneau au sommet ». Le sens d'un tracé OSM
	# n'est pas garanti : la descente se lit à l'altitude de ses deux bouts.
	for ip in _piquets:
		await _tranche()
		if _abandon:
			return
		var c: int = PistesDonnees.PISTES[ip][1]
		var nom: String = PistesDonnees.PISTES[ip][0]
		if c < 0 or nom == "":
			continue
		var pts: PackedVector2Array = _axes[ip]
		var h0: float = relief.hauteur_sol(pts[0].x, pts[0].y)
		var h1: float = relief.hauteur_sol(pts[pts.size() - 1].x, pts[pts.size() - 1].y)
		var descend: bool = h0 >= h1          # l'axe va-t-il vers le bas ?
		# droite en descendant : nrm (+) si l'axe descend, sinon l'autre côté
		var cote: Array = _piquets[ip][1 if descend else 0]
		var ordre: Array = cote.duplicate()
		if not descend:
			ordre.reverse()
		var choisis: Array = []
		for k in range(ordre.size()):
			if k % 3 == 1:
				choisis.append(ordre[k])
		var total: int = choisis.size()
		for k in range(total):
			var pied: Vector3 = choisis[k][0]
			var t: Vector2 = choisis[k][1]
			var t_desc: Vector2 = t if descend else -t
			# le disque fait face au skieur qui descend (normale vers l'amont)
			var nz: Vector3 = Vector3(-t_desc.x, 0.0, -t_desc.y)
			var nx: Vector3 = Vector3.UP.cross(nz).normalized()
			var base: Basis = Basis(nx, Vector3.UP, nz)
			# (6 cm devant le piquet : son sommet et son manchon ne passent plus sur le bas du disque)
			var centre: Vector3 = pied + Vector3.UP * (H_JALON + R_DISQUE * 0.85) + nz * 0.06
			if not par_couleur.has(c):
				par_couleur[c] = []
			(par_couleur[c] as Array).append([
				Transform3D(Basis.IDENTITY, pied + Vector3.UP * (H_JALON * 0.5)),
				Transform3D(base * Basis(Vector3.RIGHT, PI * 0.5), centre),
				Transform3D(base * Basis(Vector3.RIGHT, PI * 0.5), centre - nz * 0.012)])
			textes.append([centre, nz, nom, c, total - k, ip])
	for c in par_couleur:
		var xs: Array = par_couleur[c]
		for k in range(1, 3):        # le piquet de bord de piste sert de poteau
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = [poteau, disque, cercle][k]
			mm.instance_count = xs.size()
			# pleine définition autour du joueur seulement : voir _maj_panneaux
			mm.visible_instance_count = 0
			mm.custom_aabb = AABB(Vector3(-60000.0, -1000.0, -60000.0), Vector3(120000.0, 8000.0, 120000.0))
			var xk: Array = []
			for x0 in xs:
				xk.append(x0[k])
			_pan_enregistrer(mm, null, xk)
			var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mi.name = "Panneaux%s" % ["Poteaux", "Disques", "Cercles"][k]
			mi.multimesh = mm
			if k == 0:
				mi.material_override = m_pot
			elif k == 2:
				mi.material_override = m_cercle
			else:
				var m: StandardMaterial3D = StandardMaterial3D.new()
				m.albedo_color = COULEURS[c]
				m.roughness = 0.55
				mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 0.0   # (MultiMesh : la portée se mesure au CENTRE du lot, à l'échelle du domaine — les panneaux disparaissaient par moments, 11/10/2026)
			mi.layers = 1 | Cabin.LAYER_VOIE
			add_child(mi)
			if k == 1:
				_poser_panneaux_loin(xs, COULEURS[c])
	var racine: Node3D = Node3D.new()
	racine.name = "PanneauxTextes"
	add_child(racine)
	# faces : une texture par piste (nom et secteur en arc), posée sur chaque panneau ; au centre, le numéro de balise
	var par_piste: Dictionary = {}            # ip → [nom, couleur, [Transform3D…]]
	for e in textes:
		var pos: Vector3 = e[0]
		var nz: Vector3 = e[1]
		var nx: Vector3 = Vector3.UP.cross(nz).normalized()
		var ip2: int = e[5]
		if not par_piste.has(ip2):
			par_piste[ip2] = [e[2], e[3], []]
		(par_piste[ip2][2] as Array).append(Transform3D(Basis(nx, Vector3.UP, nz), pos + nz * 0.021))
		n_panneaux += 1
		# (Label3D posés près de la caméra seulement, quelques-uns par image : _process)
		var xf_num: Transform3D = Transform3D(Basis(nx, Vector3.UP, nz), pos + nz * 0.026)
		var c_num: Vector2i = _case_numero(xf_num.origin)
		if not _numeros.has(c_num):
			_numeros[c_num] = []
		(_numeros[c_num] as Array).append([xf_num, str(e[4]), xf_num, PanneauPiste.encre_de(COULEURS[int(e[3])])])
	_racine_numeros = racine
	set_process(true)
	if relief != null and relief.has_signal("sol_modifie"):
		relief.sol_modifie.connect(_sur_sol_modifie)
		if relief.has_method("rect_fenetre") and relief.rect_fenetre().has_area():
			_sur_sol_modifie(relief.rect_fenetre())
		if relief.has_method("rects_sols_edifices"):
			for re in relief.rects_sols_edifices():
				_sur_sol_modifie(re)
	if DisplayServer.get_name() != "headless" and faces_panneaux:
		_faces_panneaux.call_deferred(par_piste)


## --- Repose sur le sol de la fenêtre fine (PWA) ---------------------------------------------------------------
## Jalons et panneaux sont posés au chargement sur le sol de référence ; quand la fenêtre fine change le sol affiché
## (ReliefBuilder.sol_modifie), chacun est reposé depuis sa position d'origine, décalé de ReliefBuilder.ecart_sol —
## sinon ils s'enfonçaient sous le sol à 25 m ou flottaient au-dessus (essai du 16/11/2026). Par tranches.
const REPOSE_US: int = 1500
var _lots_sol: Array = []                 # [Rect2 de la case (vide : instance par instance), MultiMesh, [Transform3D d'origine]]
var _repose: Array = []                   # étapes en cours : [genre, …]
var repose_max_us: int = 0


func _sur_sol_modifie(rect: Rect2) -> void:
	var r: Rect2 = rect.grow(5.0)
	for lot in _lots_sol:
		if not (lot[0] as Rect2).has_area() or (lot[0] as Rect2).intersects(r):
			_repose.append(["mm", r, lot[1], lot[2], 0])
	_repose.append(["pan", r, null, 0])
	_repose.append(["num", r, null, 0])
	set_process(true)


func _cases_dans(cases: Dictionary, r: Rect2) -> Array:
	var l: Array = []
	for q in cases:
		if Rect2(Vector2(q) * CASE_NUMERO, Vector2.ONE * CASE_NUMERO).intersects(r):
			l.append(q)
	return l


func _decale(xf: Transform3D) -> Transform3D:
	return xf.translated(Vector3(0.0, relief.ecart_sol(xf.origin.x, xf.origin.z), 0.0))


func _reposer_pas(fin_us: int) -> void:
	var t0: int = Time.get_ticks_usec()
	while not _repose.is_empty():
		var e: Array = _repose[0]
		var r: Rect2 = e[1]
		match String(e[0]):
			"mm":
				var mm: MultiMesh = e[2]
				var xs: Array = e[3]
				while int(e[4]) < xs.size():
					var k: int = e[4]
					e[4] = k + 1
					var xf: Transform3D = xs[k]
					if r.has_point(Vector2(xf.origin.x, xf.origin.z)):
						mm.set_instance_transform(k, _decale(xf))
					if k % 32 == 0 and Time.get_ticks_usec() > fin_us:
						break
				if int(e[4]) < xs.size():
					break
			"pan":
				# panneaux près de la caméra (faces comprises) : transformation d'origine gardée en 3e place ; case par case
				if e[2] == null:
					e[2] = _cases_dans(_pan_cases, r)
				while int(e[3]) < (e[2] as Array).size():
					var q = e[2][e[3]]
					e[3] = int(e[3]) + 1
					for p in _pan_cases[q]:
						if (p as Array).size() < 3:
							(p as Array).append(p[1])
						p[1] = _decale(p[2])
					_pan_sale = true
					if Time.get_ticks_usec() > fin_us:
						break
				if int(e[3]) < (e[2] as Array).size():
					break
			"num":
				if e[2] == null:
					e[2] = _cases_dans(_numeros, r)
				while int(e[3]) < (e[2] as Array).size():
					var q2 = e[2][e[3]]
					e[3] = int(e[3]) + 1
					for n in _numeros[q2]:
						n[0] = _decale(n[2])
					# numéros déjà posés : refaits au prochain passage
					if _cases_posees.has(q2):
						for l in _cases_posees[q2]:
							(l as Node).queue_free()
						_cases_posees.erase(q2)
						_case_cam = Vector2i(1 << 30, 0)
					if Time.get_ticks_usec() > fin_us:
						break
				if int(e[3]) < (e[2] as Array).size():
					break
		_repose.pop_front()
		if Time.get_ticks_usec() > fin_us:
			break
	repose_max_us = maxi(repose_max_us, Time.get_ticks_usec() - t0)


## PWA : les numéros de balise ne vivent que près de la caméra. Chaque Label3D coûte
## 4 tampons WebGL (3 maillage, 1 matériau) : les 1 669 du domaine en faisaient 6 700,
## le tiers des 19 000 tampons en mode skieur (mesure WebKit, 03/11/2026).
const CASE_NUMERO: float = 350.0
const NUMEROS_PAR_IMAGE: int = 6
var _numeros: Dictionary = {}             # case → [[Transform3D, texte, Transform3D d'origine, encre], …]
var _racine_numeros: Node3D = null
var _cases_posees: Dictionary = {}        # case → [Label3D, …]
var _cases_a_poser: Array = []            # [case, indice suivant]
var _case_cam: Vector2i = Vector2i(1 << 30, 0)
var _pan_mm: Array = []                   # MultiMesh de panneaux tenus à jour autour de la caméra
var _pan_mi: Array = []                   # (leur instance quand elle se cache à vide : faces, une par piste)
var _pan_n: PackedInt32Array = PackedInt32Array()
var _pan_cases: Dictionary = {}           # case → [[indice du MultiMesh, Transform3D], …]
var _pan_sale: bool = false
static var maj_panneaux_max_us: int = 0   # bancs


## Panneaux de loin : un disque à 10 triangles, à l'intérieur du disque complet (qui le cache de près).
## 340 000 triangles dessinés en permanence sinon, relevés du 04/11/2026 ; à plus de 350 m, ce disque
## fait moins de 10 pixels et son liseré blanc moins d'un.
func _poser_panneaux_loin(xs: Array, col: Color) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, 11):
		for a in [0.0, TAU * float(i) / 12.0, TAU * float(i + 1) / 12.0]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(cos(a) * R_DISQUE, 0.0, sin(a) * R_DISQUE))
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = xs.size()
	var xl: Array = []
	for i in range(xs.size()):
		mm.set_instance_transform(i, xs[i][1])
		xl.append(xs[i][1])
	_lots_sol.append([Rect2(), mm, xl])        # (Rect2 vide : instance par instance)
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "PanneauxLoin"
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1 | Cabin.LAYER_VOIE
	add_child(mi)


## Range les panneaux d'un MultiMesh par case de terrain, une fois pour toutes.
func _pan_enregistrer(mm: MultiMesh, mi: MultiMeshInstance3D, xs: Array) -> void:
	var idx: int = _pan_mm.size()
	_pan_mm.append(mm)
	_pan_mi.append(mi)
	_pan_n.append(0)
	for xf in xs:
		var q: Vector2i = _case_numero((xf as Transform3D).origin)
		if not _pan_cases.has(q):
			_pan_cases[q] = []
		(_pan_cases[q] as Array).append([idx, xf])
	_pan_sale = true


## Panneaux complets et faces des 9 cases autour de la caméra.
func _maj_panneaux(c: Vector2i) -> void:
	var t0: int = Time.get_ticks_usec()
	_pan_n.fill(0)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var liste: Variant = _pan_cases.get(c + Vector2i(dx, dz))
			if liste == null:
				continue
			for e in liste:
				var idx: int = e[0]
				(_pan_mm[idx] as MultiMesh).set_instance_transform(_pan_n[idx], e[1])
				_pan_n[idx] += 1
	for i in range(_pan_mm.size()):
		(_pan_mm[i] as MultiMesh).visible_instance_count = _pan_n[i]
		if _pan_mi[i] != null:
			(_pan_mi[i] as Node3D).visible = _pan_n[i] > 0
	_pan_sale = false
	maj_panneaux_max_us = maxi(maj_panneaux_max_us, Time.get_ticks_usec() - t0)


func _case_numero(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CASE_NUMERO), floori(p.z / CASE_NUMERO))


func _label_numero(xf: Transform3D, texte: String, encre: Color = Color.WHITE) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = texte
	l.font_size = 160
	l.pixel_size = 0.0021          # (plus petit : place pour le nom et la station)
	l.modulate = encre
	RemonteeKit.etiquette_peinte(l)
	l.outline_size = 0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.visibility_range_end = 350.0
	l.layers = 1 | Cabin.LAYER_VOIE
	l.transform = xf
	return l


func _process(_delta: float) -> void:
	if not _repose.is_empty():
		_reposer_pas(Time.get_ticks_usec() + REPOSE_US)
	if _racine_numeros == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var c: Vector2i = _case_numero(cam.global_position)
	if _pan_sale and c == _case_cam:
		_maj_panneaux(c)
	if c != _case_cam:
		_case_cam = c
		_maj_panneaux(c)
		for k in _cases_posees.keys():
			if absi((k as Vector2i).x - c.x) > 1 or absi((k as Vector2i).y - c.y) > 1:
				for l in _cases_posees[k]:
					(l as Node).queue_free()
				_cases_posees.erase(k)
		_cases_a_poser = _cases_a_poser.filter(func(e: Array) -> bool:
			return absi((e[0] as Vector2i).x - c.x) <= 1 and absi((e[0] as Vector2i).y - c.y) <= 1)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var k2: Vector2i = c + Vector2i(dx, dz)
				if _numeros.has(k2) and not _cases_posees.has(k2):
					_cases_posees[k2] = []
					_cases_a_poser.append([k2, 0])
	var budget: int = NUMEROS_PAR_IMAGE
	while budget > 0 and not _cases_a_poser.is_empty():
		var e: Array = _cases_a_poser[0]
		var liste: Array = _numeros[e[0]]
		if int(e[1]) >= liste.size():
			_cases_a_poser.pop_front()
			continue
		var n: Array = liste[int(e[1])]
		var l2: Label3D = _label_numero(n[0], n[1], n[3])
		_racine_numeros.add_child(l2)
		(_cases_posees[e[0]] as Array).append(l2)
		e[1] = int(e[1]) + 1
		budget -= 1


## Bancs : faces dessinées des panneaux (nom de la piste en arc) ou non.
static var faces_panneaux: bool = true


## Disque plat de rayon r face à +Z, UV de la texture carrée qui l'inscrit.
static func _disque_texture(r: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 40
	var rr: float = r * 0.995
	for i in range(n):
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		for p in [Vector2.ZERO, Vector2(cos(a1), sin(a1)) * rr, Vector2(cos(a0), sin(a0)) * rr]:
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(0.5 + p.x / (2.0 * r), 0.5 - p.y / (2.0 * r)))
			st.add_vertex(Vector3(p.x, p.y, 0.0))
	return MeshMerge.valider_indexe(st)


## Dessine les faces (une SubViewport par piste, rendue une fois, copiée en
## texture puis libérée) et les pose en MultiMesh, une par piste.
const LOT_FACES: int = 6                 # par image : 24 faces créées d'un coup prenaient 95 ms


func _faces_panneaux(par_piste: Dictionary) -> void:
	var px: int = 192 if OS.has_feature("web") else 256
	# un DISQUE opaque, plus un carré découpé par transparence : de loin, les
	# mipmaps moyennaient l'alpha sous le seuil et le panneau devenait
	# transparent (retour d'utilisateur, 09/10/2026 : « tes panneaux de piste ont tendance à
	# devenir transparents, surtout vus de dos, mais de face aussi »)
	var quad: ArrayMesh = _disque_texture(R_DISQUE + 0.06)
	if OS.has_feature("web") or atlas_force:
		await _faces_atlas(par_piste, quad)
		return
	var lot: Array = []
	for ip in par_piste:
		var sv: SubViewport = SubViewport.new()
		sv.size = Vector2i(px, px)
		sv.transparent_bg = true
		sv.disable_3d = true
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		var f: PanneauPiste = face_piste(int(ip), String(par_piste[ip][0]), int(par_piste[ip][1]))
		f.size = Vector2(px, sv.size.y)
		sv.add_child(f)
		add_child(sv)
		lot.append([ip, sv])
		if lot.size() >= LOT_FACES:
			await _poser_faces(lot, par_piste, quad)
			if _abandon:
				return
			lot = []
	if not lot.is_empty():
		await _poser_faces(lot, par_piste, quad)
		if _abandon:
			return


## Face de la piste ip : couleur, nom, secteur.
static func face_piste(ip: int, nom: String, couleur: int) -> PanneauPiste:
	var f: PanneauPiste = PanneauPiste.new()
	f.couleur = COULEURS[couleur]
	f.nom = nom
	f.station = station_de_piste(ip)
	return f


const _PETITS_MOTS: Array = ["de", "du", "des", "la", "le", "les", "di", "del", "della", "et", "à", "au", "aux", "en", "sur", "d", "l"]


## Nom en minuscules à capitales initiales, comme sur les panneaux (« Point de Vue ») : chaque mot prend sa capitale,
## sauf les petits mots hors du premier ; un nom tout en capitales est d'abord mis en minuscules.
static func nom_affiche(nom: String) -> String:
	var t: String = nom.strip_edges()
	if t == t.to_upper():
		t = t.to_lower()
	var mots: PackedStringArray = t.split(" ", false)
	for k in range(mots.size()):
		var m: String = mots[k]
		if m == "" or (k > 0 and _PETITS_MOTS.has(m.to_lower())):
			continue
		var a: int = m.find("'")
		if a >= 0 and a < m.length() - 1 and a <= 1:      # (d'Isère, l'Index)
			m = m.left(a + 1) + m.substr(a + 1, 1).to_upper() + m.substr(a + 2)
		else:
			m = m.left(1).to_upper() + m.substr(1)
		mots[k] = m
	return " ".join(mots)


## Secteur écrit en bas des faces (16/12/2026, retour d'utilisateur : le nom court du secteur, pas « VALLÉE DE CHAMONIX –
## COUR. ») : Tignes – Val d'Isère, la commune de la piste (StationsPistes ; 09/10/2026 : « sur le domaine de Val
## d'Isère, tu mets Val d'Isère ») ; ailleurs, le secteur du bout de remontée le plus proche du milieu de la piste
## (secteurs.json de la station : [[nom, x, z], …], outils/completer_station.py) ; à défaut, le nom de la station.
static var _secteurs: Variant = null


static func _points_secteurs() -> Array:
	if _secteurs == null:
		_secteurs = []
		var brut: PackedByteArray = DonneesStation.octets("secteurs.json", "")
		if not brut.is_empty() and brut.size() <= 1048576:
			var lu: Variant = JSON.parse_string(brut.get_string_from_utf8())
			if lu is Array:
				for e in (lu as Array):
					if e is Array and (e as Array).size() == 3 and e[0] is String and (e[0] as String).length() <= 24 \
							and (e[1] is float or e[1] is int) and (e[2] is float or e[2] is int):
						(_secteurs as Array).append([String(e[0]), Vector2(float(e[1]), float(e[2]))])
	return _secteurs


static func station_de_piste(ip: int) -> String:
	var id: String = DonneesStation.id_station
	if id == "" or id == "tignes-val-disere":
		return "VAL D'ISÈRE" if StationsPistes.VAL_DISERE.has(ip) else "TIGNES"
	var pts: Array = _points_secteurs()
	if not pts.is_empty() and ip >= 0 and ip < PistesDonnees.PISTES.size():
		var axe: PackedVector2Array = PistesDonnees.axe(ip)
		var long: float = 0.0
		for k in range(axe.size() - 1):
			long += axe[k].distance_to(axe[k + 1])
		var milieu: Vector2 = axe[0]
		var fait: float = 0.0
		for k in range(axe.size() - 1):
			var d: float = axe[k].distance_to(axe[k + 1])
			if fait + d >= long * 0.5:
				milieu = axe[k].lerp(axe[k + 1], (long * 0.5 - fait) / maxf(d, 0.001))
				break
			fait += d
		var mieux: String = ""
		var d_min: float = INF
		for e in pts:
			var dd: float = (e[1] as Vector2).distance_squared_to(milieu)
			if dd < d_min:
				d_min = dd
				mieux = e[0]
		return mieux
	var nom: String = DonneesStation.nom_station
	return (nom if nom != "" else id.replace("-", " ")).to_upper()


## PWA : toutes les faces de la station dessinées d'un coup en grille dans UNE SubViewport, relue une fois en UNE
## texture, puis libérée (16/12/2026). Une SubViewport et une relecture par piste créaient ~1 900 textures de passage
## et l'iPad perdait son contexte WebGL ; l'atlas fabriqué d'avance qui les avait remplacées ne valait que pour
## Tignes : ailleurs, ses cases donnaient les faces de Tignes (bleues, mauvais noms). Ici : une cible de rendu et une
## texture, quel que soit le nombre de pistes. Bancs : atlas_force le prend aussi hors de la page web.
static var atlas_force: bool = false
static var atlas_textures: int = 0            # textures créées par le dernier atlas (bancs)
static var atlas_taille: Vector2i = Vector2i.ZERO
const ATLAS_MAX: int = 4096                   # côté sûr d'une texture WebGL
const ATLAS_PX: int = 128


func _faces_atlas(par_piste: Dictionary, quad: Mesh) -> void:
	var n: int = par_piste.size()
	if n == 0:
		return
	var colonnes: int = int(ceil(sqrt(float(n))))
	var lignes: int = int(ceil(float(n) / colonnes))
	var px: int = mini(ATLAS_PX, ATLAS_MAX / colonnes)
	var sv: SubViewport = SubViewport.new()
	sv.size = Vector2i(colonnes * px, lignes * px)
	sv.disable_3d = true
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var fond: ColorRect = ColorRect.new()
	fond.color = Color(0.94, 0.94, 0.92)          # (couleur du liseré : les mipmaps ne mêlent pas les cases voisines)
	fond.size = Vector2(sv.size)
	sv.add_child(fond)
	var rang: Dictionary = {}
	for ip in par_piste:
		var k: int = rang.size()
		rang[ip] = k
		var f: PanneauPiste = face_piste(int(ip), String(par_piste[ip][0]), int(par_piste[ip][1]))
		f.position = Vector2((k % colonnes) * px, (k / colonnes) * px)
		f.size = Vector2(px, px)
		sv.add_child(f)
	add_child(sv)
	await _attendre_image(true)
	await _attendre_image(true)
	if _abandon:
		sv.queue_free()
		return
	var img: Image = sv.get_texture().get_image()
	sv.queue_free()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGB8)                # (face opaque : aucun alpha à moyenner)
	img.generate_mipmaps()
	var atlas: ImageTexture = ImageTexture.create_from_image(img)
	atlas_textures = 2                            # la cible de rendu (libérée) et l'atlas
	atlas_taille = sv.size
	for ip in par_piste:
		var k2: int = rang[ip]
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_texture = atlas
		m.uv1_scale = Vector3(1.0 / colonnes, 1.0 / lignes, 1.0)
		m.uv1_offset = Vector3(float(k2 % colonnes) / colonnes, float(k2 / colonnes) / lignes, 0.0)
		_poser_face(ip, par_piste, quad, m)


func _poser_faces(lot: Array, par_piste: Dictionary, quad: Mesh) -> void:
	await _attendre_image(true)
	await _attendre_image(true)
	if _abandon:
		return
	for e in lot:
		var sv: SubViewport = e[1]
		var img: Image = sv.get_texture().get_image()
		sv.queue_free()
		if img == null or img.is_empty():
			continue
		img.generate_mipmaps()
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		_poser_face(e[0], par_piste, quad, m)


func _poser_face(ip: int, par_piste: Dictionary, quad: Mesh, m: StandardMaterial3D) -> void:
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# face réfléchissante, non ombrée comme le numéro : à contre-jour, le
	# bleu virait au noir et le nom disparaissait (retour d'utilisateur, 23/10/2026)
	# (la nuit, elle ne luit pas : lumière du moment et frontale)
	m.resource_name = "texte_peint"
	RemonteeKit.peinture(m)
	var xs: Array = par_piste[ip][2]
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = xs.size()
	# (de loin, le disque seul : ces faces, une par piste, coûtaient ~180 appels partout, relevés du 04/11/2026)
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-60000.0, -1000.0, -60000.0), Vector3(120000.0, 8000.0, 120000.0))
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "PanneauxFaces"
	mi.visible = false
	_pan_enregistrer(mm, mi, xs)
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 0.0   # (MultiMesh : la portée se mesure au CENTRE du lot, à l'échelle du domaine — les panneaux disparaissaient par moments, 11/10/2026)
	mi.layers = 1 | Cabin.LAYER_VOIE
	add_child(mi)


## Hors de toute piste (bord de piste + 1 m) : plus strict que piste_sous,
## dont la marge de 6 m sert à l'affichage (09/10/2026 : en hors-piste
## entre les pistes, le skieur passait pour « sur une piste »).
## Pistes par case de CASE_AXES m (08/12/2026) : hors_piste et sur_piste parcouraient toutes les pistes du domaine
## à chaque appel — des centaines de cadres pour un point qui n'en touche aucun. Chaque case liste, dans l'ordre, les
## pistes dont le cadre élargi de MARGE_AXES m la recouvre : mêmes réponses, pour les rayons jusqu'à MARGE_AXES.
const CASE_AXES: float = 250.0
const MARGE_AXES: float = 100.0
const _SANS_AXE: Array = []
var _cases_axes: Dictionary = {}       # Vector2i → [rang de piste, …]


func _indexer_axes() -> void:
	_cases_axes.clear()
	for k in range(_axes.size()):
		# (segment par segment : le cadre entier d'un itinéraire de haute montagne de 16 km couvrait la moitié du domaine)
		var pts: PackedVector2Array = _axes[k]
		for s in range(maxi(1, pts.size() - 1) if not pts.is_empty() else 0):
			var b: Vector2 = pts[mini(s + 1, pts.size() - 1)]
			var c: Rect2 = Rect2(pts[s], Vector2.ZERO).expand(b).grow(MARGE_AXES)
			for i in range(floori(c.position.x / CASE_AXES), floori(c.end.x / CASE_AXES) + 1):
				for j in range(floori(c.position.y / CASE_AXES), floori(c.end.y / CASE_AXES) + 1):
					var cle: Vector2i = Vector2i(i, j)
					if not _cases_axes.has(cle):
						_cases_axes[cle] = [k]
					elif _cases_axes[cle][-1] != k:
						(_cases_axes[cle] as Array).append(k)


func _axes_pres(q: Vector2) -> Array:
	return _cases_axes.get(Vector2i(floori(q.x / CASE_AXES), floori(q.y / CASE_AXES)), _SANS_AXE)


## Ouvre ou ferme une piste par son nom (brut ou affiché, tous ses tronçons) : les skieurs l'évitent, sa barrière se pose
## (AmbiancePistes). Renvoie le nombre de tronçons touchés.
func fermer_piste(nom: String, ferme: bool = true) -> int:
	var n: int = 0
	var cle: String = nom.strip_edges().to_lower()
	for i in range(PistesDonnees.PISTES.size()):
		var brut: String = String(PistesDonnees.PISTES[i][0])
		if brut == "" or (brut.to_lower() != cle and nom_affiche(brut).to_lower() != cle):
			continue
		n += 1
		if ferme:
			fermees_reglage[i] = true
			if skieurs != null:
				skieurs.pistes_fermees[i] = true
		else:
			fermees_reglage.erase(i)
			if skieurs != null:
				skieurs.pistes_fermees.erase(i)
	return n


## État du jeu : indices des pistes fermées (réglage, et celles que les skieurs tiennent pour fermées).
func pistes_fermees() -> Dictionary:
	var f: Dictionary = fermees_reglage.duplicate()
	if skieurs != null:
		f.merge(skieurs.pistes_fermees)
	return f


func piste_fermee(i: int) -> bool:
	return fermees_reglage.has(i) or (skieurs != null and skieurs.pistes_fermees.has(i))


func hors_piste(p: Vector3) -> bool:
	var q: Vector2 = Vector2(p.x, p.z)
	var lim: float = PistesDonnees.LARGEUR * 0.5 + 1.0
	for k in _axes_pres(q):
		if not (_cadres[k] as Rect2).has_point(q):
			continue
		var pts: PackedVector2Array = _axes[k]
		for i in range(pts.size() - 1):
			if Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1]).distance_to(q) < lim:
				return false
	return true


## Point ramené SUR la piste la plus proche (à moins de r_max) : gardé tel
## quel s'il y est déjà, sinon rentré à 4 m du bord (retour d'utilisateur, 12/10/2026 :
## le skieur de la BOUCLE suivait une trace GPS hors de nos pistes la moitié
## du temps — « il est toujours dans le décor »). Sans piste proche : q.
func sur_piste(q: Vector2, r_max: float = 80.0) -> Vector2:
	var best_d: float = INF
	var best: Vector2 = q
	for k in (_axes_pres(q) if r_max <= MARGE_AXES else range(_axes.size())):
		if not (_cadres[k] as Rect2).grow(r_max).has_point(q):
			continue
		var pts: PackedVector2Array = _axes[k]
		for i in range(pts.size() - 1):
			var c: Vector2 = Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])
			var d: float = c.distance_to(q)
			if d < best_d:
				best_d = d
				best = c
	if best_d > r_max:
		return q
	var lim: float = PistesDonnees.LARGEUR * 0.5 - 4.0
	if best_d <= lim:
		return q
	return best + (q - best).limit_length(lim)


## Itinéraire À SKI sur le réseau des pistes balisées, de `depart` à
## `arrivee` (retour d'utilisateur, 12/10/2026 : le skieur de la BOUCLE « ne sait même
## pas suivre une piste, il est toujours dans le décor » — les traces GPS
## réelles sortent de nos pistes de 34 à 58 % du temps). Graphe : les points
## des axes (tous les ≤ 20 m), reliés le long de chaque piste et, d'une piste
## à l'autre, quand ils sont à moins de 35 m ; coût = longueur, ×25 en
## montée (on ne remonte pas une piste) ; Dijkstra. Renvoie les points
## (x, z), vide si aucun chemin.
## Zones à éviter : [centre, axe (unitaire), demi-longueur le long de l'axe,
## demi-largeur] (emprise de la gare du haut, posée par main).
var zones_interdites: Array = []


func _interdit(q: Vector2) -> bool:
	for z in zones_interdites:
		var d: Vector2 = q - (z[0] as Vector2)
		var ax: Vector2 = z[1]
		if absf(d.dot(ax)) < float(z[2]) and absf(d.dot(Vector2(-ax.y, ax.x))) < float(z[3]):
			return true
	return false


## Graphe des pistes de l'itinéraire, fait une fois (il ne dépend que des axes et des zones interdites) :
## 80 ms d'un bloc à chaque itinéraire, au départ de la descente de la BOUCLE (relevé du cœur, 17/11/2026).
var _graphe_itin: Array = []
var _graphe_cle: String = ""


func _graphe_cle_actuelle() -> String:
	return "%d|%s" % [_axes.size(), str(zones_interdites)]


func _graphe_itineraire() -> Array:
	var cle: String = _graphe_cle_actuelle()
	if cle == _graphe_cle and not _graphe_itin.is_empty():
		return _graphe_itin
	# (pas encore préparé en fond : d'un trait)
	var g: Dictionary = _graphe_debut()
	_graphe_axe(g, 0, _axes.size())
	_graphe_grille(g)
	_graphe_liens(g, 0, (g["pos"] as PackedVector2Array).size())
	return _graphe_fin(g, cle)


## Le même graphe, préparé par tranches à la fin de la construction du domaine (4 ms par image au plus).
func _preparer_graphe() -> void:
	var cle: String = _graphe_cle_actuelle()
	var g: Dictionary = _graphe_debut()
	for k in range(_axes.size()):
		_graphe_axe(g, k, k + 1)
		await _tranche()
		if _abandon:
			return
	_graphe_grille(g)
	var n: int = 0
	var nb: int = (g["pos"] as PackedVector2Array).size()
	while n < nb:
		_graphe_liens(g, n, mini(n + 400, nb))
		n += 400
		await _tranche()
		if _abandon:
			return
	if cle == _graphe_cle_actuelle():
		_graphe_fin(g, cle)


func _graphe_debut() -> Dictionary:
	return {"pos": PackedVector2Array(), "haut": PackedFloat32Array(), "voisins": [], "grille": {}}


func _graphe_axe(g: Dictionary, k0: int, k1: int) -> void:
	var pos: PackedVector2Array = g["pos"]
	var haut: PackedFloat32Array = g["haut"]
	var voisins: Array = g["voisins"]
	for k in range(k0, k1):
		if int(PistesDonnees.PISTES[k][1]) == PistesDonnees.HAUTE_MONTAGNE:
			continue                     # (réseau des pistes balisées seulement)
		var pts: PackedVector2Array = _axes[k]
		var prec: int = -1
		for i in range(pts.size()):
			var sous: Array = [pts[0]]
			if i > 0:
				sous = []
				var segs: int = maxi(1, int(ceil(pts[i - 1].distance_to(pts[i]) / 20.0)))
				for j in range(1, segs + 1):
					sous.append(pts[i - 1].lerp(pts[i], float(j) / segs))
			for q in sous:
				if _interdit(q):
					prec = -1         # la piste est coupée dans l'emprise
					continue
				pos.append(q)
				haut.append(relief.hauteur(q.x, q.y) if relief != null else 0.0)
				voisins.append([])
				var n: int = pos.size() - 1
				if prec >= 0:
					voisins[prec].append(n)
					voisins[n].append(prec)
				prec = n
	g["pos"] = pos
	g["haut"] = haut


## Liaisons entre pistes (grille de 35 m).
func _graphe_grille(g: Dictionary) -> void:
	var pos: PackedVector2Array = g["pos"]
	var grille: Dictionary = g["grille"]
	for n in range(pos.size()):
		var c: Vector2i = Vector2i(floori(pos[n].x / 35.0), floori(pos[n].y / 35.0))
		if not grille.has(c):
			grille[c] = []
		grille[c].append(n)


func _graphe_liens(g: Dictionary, n0: int, n1: int) -> void:
	var pos: PackedVector2Array = g["pos"]
	var voisins: Array = g["voisins"]
	var grille: Dictionary = g["grille"]
	for n in range(n0, n1):
		var c: Vector2i = Vector2i(floori(pos[n].x / 35.0), floori(pos[n].y / 35.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for m in grille.get(c + Vector2i(dx, dz), []):
					if m > n and pos[m].distance_to(pos[n]) < 35.0 and not m in voisins[n] 							and not _interdit((pos[m] + pos[n]) * 0.5):
						voisins[n].append(m)
						voisins[m].append(n)


func _graphe_fin(g: Dictionary, cle: String) -> Array:
	_graphe_itin = [g["pos"], g["haut"], g["voisins"]]
	_graphe_cle = cle
	return _graphe_itin


func itineraire(depart: Vector2, arrivee: Vector2) -> PackedVector2Array:
	var g: Array = _graphe_itineraire()
	var pos: PackedVector2Array = g[0]
	var haut: PackedFloat32Array = g[1]
	var voisins: Array = g[2]
	# extrémités : les nœuds les plus proches
	var i_dep: int = -1
	var i_arr: int = -1
	var d_dep: float = INF
	var d_arr: float = INF
	for n in range(pos.size()):
		var a1: float = pos[n].distance_to(depart)
		if a1 < d_dep:
			d_dep = a1
			i_dep = n
		var a2: float = pos[n].distance_to(arrivee)
		if a2 < d_arr:
			d_arr = a2
			i_arr = n
	if i_dep < 0 or i_arr < 0:
		return PackedVector2Array()
	# Dijkstra (tas binaire)
	var dist: PackedFloat32Array = PackedFloat32Array()
	dist.resize(pos.size())
	dist.fill(INF)
	var prec_n: PackedInt32Array = PackedInt32Array()
	prec_n.resize(pos.size())
	prec_n.fill(-1)
	dist[i_dep] = 0.0
	var tas: Array = [[0.0, i_dep]]
	while not tas.is_empty():
		var top: Array = _tas_pop(tas)
		var u: int = top[1]
		if float(top[0]) > dist[u]:
			continue
		if u == i_arr:
			break
		for w in voisins[u]:
			var l: float = pos[u].distance_to(pos[w])
			var monte: float = haut[w] - haut[u]
			var cout: float = l * (25.0 if monte > 1.5 else 1.0) + maxf(monte, 0.0) * 4.0
			if dist[u] + cout < dist[w]:
				dist[w] = dist[u] + cout
				prec_n[w] = u
				_tas_push(tas, [dist[w], w])
	if prec_n[i_arr] < 0 and i_arr != i_dep:
		return PackedVector2Array()
	var chemin_r: PackedVector2Array = PackedVector2Array()
	var x: int = i_arr
	while x >= 0:
		chemin_r.append(pos[x])
		x = prec_n[x]
	chemin_r.reverse()
	return chemin_r


static func _tas_push(t: Array, e: Array) -> void:
	t.append(e)
	var i: int = t.size() - 1
	while i > 0:
		var p: int = (i - 1) / 2
		if float(t[p][0]) <= float(e[0]):
			break
		t[i] = t[p]
		i = p
	t[i] = e


static func _tas_pop(t: Array) -> Array:
	var top: Array = t[0]
	var last: Array = t.pop_back()
	if t.is_empty():
		return top
	var i: int = 0
	var n: int = t.size()
	while true:
		var l: int = 2 * i + 1
		if l >= n:
			break
		var r: int = l + 1
		var c: int = l if (r >= n or float(t[l][0]) <= float(t[r][0])) else r
		if float(t[c][0]) >= float(last[0]):
			break
		t[i] = t[c]
		i = c
	t[i] = last
	return top


## Piste sous le skieur : [nom, couleur] ("", −1 hors piste). Recalculé
## deux fois par seconde.
func piste_sous(p: Vector3, delta: float) -> Array:
	_t_piste -= delta
	if _t_piste > 0.0:
		return _piste
	_t_piste = 0.5
	var q: Vector2 = Vector2(p.x, p.z)
	var best: float = PistesDonnees.LARGEUR * 0.5 + 6.0
	_piste = ["", -1]
	for k in _axes_pres(q):
		if not (_cadres[k] as Rect2).has_point(q):
			continue
		var pts: PackedVector2Array = _axes[k]
		for i in range(pts.size() - 1):
			var c: Vector2 = Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])
			var d: float = c.distance_to(q)
			if d < best:
				best = d
				_piste = [PistesDonnees.PISTES[k][0], PistesDonnees.PISTES[k][1]]
	return _piste


## À chaque image, skieur chaussé : départ du fantôme, chrono, arrivée.
func suivre(sk: SkieurJoueur, delta: float) -> void:
	if fantome == null or sk == null:
		return
	var q: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	if chrono >= 0.0:
		chrono += delta
		# (les descentes du glacier à Val Claret : à la gare ; les autres du domaine : au bout de leur trace)
		var fin: Vector2 = fantome.fin()
		if (q.length() < R_ARRIVEE) if fantome.numero < N_DESCENTES_PN else (q.distance_to(fin) < R_ARRIVEE_TRACE):
			var dt: float = chrono - fantome.duree
			resultat = "Arrivée : %s — fantôme %s (%s)" % [_mmss(chrono), _mmss(fantome.duree),
				("%+.0f s" % dt) if absf(dt) >= 1.0 else "à égalité"]
			chrono = -1.0
		elif chrono > fantome.duree + 900.0:
			chrono = -1.0                  # abandon
		return
	if not sk.chausse or sk.vitesse_ski() < 0.8:
		return
	var vq: Vector2 = Vector2(sk.velocity.x, sk.velocity.z)
	for k in range(FantomesDonnees.DESCENTES.size()):
		var f: Array = FantomesDonnees.DESCENTES[k][1]
		if Vector2(f[0], f[1]).distance_to(q) < R_DEPART:
			# (dans le sens de la trace : on ne part pas avec le fantôme d'une descente qu'on ne fait que croiser)
			var n2: int = mini(20, f.size() / 2 - 1) * 2
			var dir0: Vector2 = Vector2(f[n2] - f[0], f[n2 + 1] - f[1])
			if dir0.length() > 5.0 and vq.length() > 0.5 and vq.normalized().dot(dir0.normalized()) < 0.3:
				continue
			fantome.demarrer(k)
			chrono = 0.0
			resultat = ""
			return


## Points (monde) d'une descente réelle, pour le pilote à ski (bancs, mode
## AUTO) : un tous les `pas` points (secondes).
func chemin_descente(k: int, pas: int = 3) -> Array:
	var out: Array = []
	var pts: PackedVector2Array = FantomesDonnees.points(k)
	var i: int = 0
	while i < pts.size():
		out.append(Vector3(pts[i].x, relief.hauteur_sol(pts[i].x, pts[i].y), pts[i].y))
		i += pas
	out.append(Vector3(pts[pts.size() - 1].x, 0.0, pts[pts.size() - 1].y))
	return out


static func _mmss(t: float) -> String:
	return "%d min %02d s" % [int(t) / 60, int(t) % 60]
