class_name CollisionsJeu
extends Node3D
## Collisions du skieur jouable (demande d'un utilisateur du 07/10/2026 : « un
## skieur capable de monter les escaliers des gares et de marcher à
## l'intérieur sans passer au travers du plancher, des murs, des portes ou
## du wagon »). Construites une seule fois, au premier passage en vue
## skieur (rien ne coûte tant qu'on conduit), par petites tranches sur
## plusieurs images (BUDGET_US) : les gros maillages en triangles
## gelaient l'image une à plusieurs secondes sur iPad, son coupé.
##
##  - GARES : les VRAIS maillages (salles, quais en escalier, halls, salle
##    des machines, tunnel et voie près des gares), en triangles — ce qu'on voit
##    est ce qui arrête. Les pièces qui bougent (vantaux de la salle
##    d'attente, portes automatiques) ont leur propre corps, accroché à
##    elles.
##  - RAMES : des collisions SIMPLIFIÉES dans le repère de chaque voiture
##    (235 000 triangles par rame en vrai) : paroi du tube en pans, paliers,
##    bancs, porte-skis, pupitre, fonds ; aux portes, un panneau accroché
##    au vantail (il s'efface quand la porte s'ouvre).
##  - RELIEF : triangles tirés des altitudes du jeu (ReliefBuilder.hauteur),
##    fins près des gares (pièces de 2 m), sans les trous des bâtiments.

const COUCHE_DECOR: int = 1
const COUCHE_VEHICULE: int = 2
const COUCHE_SKIEUR: int = 4
const COUCHE_CAMERA: int = 8            # n'arrête que la caméra, pas le corps
const COUCHE_CAMERA_BORD: int = 16      # idem, seulement quand on est à bord
const COUCHE_RELIEF: int = 32           # sol au mètre, à part : le ski lit hauteur_sol et ne s'y arrête pas
const DEMI_ZONE_GARE: float = 160.0     # zone des gares (m) : maillages réels
const R_PAROI: float = 1.64             # rayon intérieur du tube des voitures

var pret: bool = false
var triangles: int = 0
const BUDGET_US: int = 7000
const BUDGET_FIN_US: int = 2000         # relief fin : ses sous-blocs (60 µs) n'ont pas besoin de plus, et 7 ms pleines s'ajoutaient aux images déjà chargées
## Bancs sans écran : collisions à la demande d'un bloc (le banc de fluidité
## les veut étalées comme en jeu).
var synchrone_sans_ecran: bool = true
var budget_us: int = BUDGET_US          # vue 3D du PC : 14 000 (le PC rend à part)
var _n_taches: int = 0                  # pour la progression
var _taches: Array = []                 # Callables à exécuter, dans l'ordre
var _t0: int = 0
var _decor: StaticBody3D = null
var _corps_relief: StaticBody3D = null
var _formes: Dictionary = {}            # Mesh → Shape3D (formes partagées)
var _morceaux: Dictionary = {}          # Mesh → [ConcavePolygonShape3D ou ses triangles], null si vide
## Nœuds dont le sous-arbre bouge : un corps à part, accroché à eux.
var mobiles: Array = []
var _main: Node = null
var _zones: Array = []                  # AABB déjà couverts (gares, galerie, à la demande)
var _zones_relief: Array = []           # Rect2 (x, z) du relief déjà en collision
var _deja: Dictionary = {}              # id de MeshInstance3D déjà en collision
var _deja_mm: Dictionary = {}           # id de MultiMeshInstance3D → PackedByteArray des instances faites
## Panneaux d'issue de secours des calottes : Cabin → CollisionShape3D[]
## (désactivés à l'évacuation, cf. set_issues)
var issues: Dictionary = {}


## Construit tout. `zones_terrain` : rectangles (Rect2 x, z) où poser le
## relief (le reste du massif n'a pas de sol).
func construire(main: Node, zones_terrain: Array, synchrone: bool = false) -> void:
	_t0 = Time.get_ticks_msec()
	MeshMerge.garder_chargement = false       # (ce qui se fusionne ensuite n'est pas lu ici)
	_main = main
	_decor = StaticBody3D.new()
	_decor.name = "Decor"
	_decor.collision_layer = COUCHE_DECOR
	_decor.collision_mask = 0
	add_child(_decor)
	mobiles = main.get_tree().get_nodes_in_group("collision_mobile")
	var tun: TunnelBuilder = main.get("tunnel")
	var zones: Array = []
	for s in ([0.0, PNConstants.LENGTH] if tun != null else []):      # (station sans funiculaire : aucune gare à lui)
		var o: Vector3 = tun.transform_at(s).origin
		zones.append(AABB(o - Vector3(DEMI_ZONE_GARE, 90.0, DEMI_ZONE_GARE),
			Vector3(2.0 * DEMI_ZONE_GARE, 180.0, 2.0 * DEMI_ZONE_GARE)))
	var ss: Node = main.get("sortie_secours")
	if ss != null and ss.get("pret"):
		zones.append(ss.zone_aabb())
	_zones = zones.duplicate()
	for nom in ["station_halls", "stations", "machine_room", "tunnel", "track", "sortie_secours"]:
		var racine: Node3D = main.get(nom) as Node3D
		if racine != null:
			_maillages(racine, zones)
	_n_taches = 0
	for m in mobiles:
		_taches.append(_corps_mobile.bind(m as Node3D))
	for nom2 in ["cabin", "cabin_ghost"]:
		var c: Cabin = main.get(nom2) as Cabin
		if c != null:
			_taches.append(_rame.bind(c))
	var relief: ReliefBuilder = main.get("relief")
	if relief != null and relief.has_signal("sol_modifie") and not relief.sol_modifie.is_connected(_sur_sol_modifie):
		relief.sol_modifie.connect(_sur_sol_modifie)
	if relief != null and relief.has_signal("volumes_modifies") and not relief.volumes_modifies.is_connected(_sur_volumes):
		relief.volumes_modifies.connect(_sur_volumes)
	if relief != null:
		for z in zones_terrain:
			_zones_relief.append(z as Rect2)
			_taches.append(_terrain.bind(relief, z as Rect2))
	_n_taches = _taches.size()
	if synchrone or DisplayServer.get_name() == "headless":
		_avancer(1 << 62)
	else:
		set_process(true)


## Avancement de la construction (0-1).
func progres() -> float:
	if _n_taches <= 0:
		return 1.0
	return 1.0 - float(_taches.size()) / float(_n_taches)


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("collisions_jeu", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(_delta: float) -> void:
	_pieces_sous_les_pieds()
	var relief: ReliefBuilder = _main.get("relief") if _main != null else null
	_avancer(Time.get_ticks_usec() + (mini(budget_us, BUDGET_FIN_US) if relief != null and relief.fin != null else budget_us))


## Exécute les tâches jusqu'à l'échéance ; prêt quand il n'en reste plus.
func _avancer(fin_us: int) -> void:
	while not _taches.is_empty():
		var c: Callable = _taches.pop_front()
		c.call()
		if Time.get_ticks_usec() > fin_us:
			return
	_avancer_pieces()
	if _piece_tache >= 0 or not _taches.is_empty():
		return
	set_process(false)
	if not pret:
		pret = true
		MeshMerge.oublier_chargement()
		print("[Collisions] %d triangles de décor, %d ms" % [triangles, Time.get_ticks_msec() - _t0])


## Collisions à la demande autour d'un point — évacuation à pied dans le
## tunnel (parois, voie, escalier de service) : une zone de ±80 m, par
## tranches, dès que le point sort des zones déjà couvertes (à 40 m du bord).
func assurer_autour(p: Vector3) -> void:
	if _main == null:
		return
	# le relief, partout où l'on marche dehors (retour d'utilisateur, 08/10/2026 : « je passe
	# quasi partout au travers de la montagne ») : un carré de 400 m, dès
	# qu'on arrive à 80 m du bord de ce qui est déjà couvert
	var relief: ReliefBuilder = _main.get("relief")
	if relief != null and relief.pret:
		var couvert: bool = false
		if relief.fin != null and relief.fin.hd:
			_sol_autour(relief, p)
		for r in _zones_relief:
			if (r as Rect2).grow(-80.0).has_point(Vector2(p.x, p.z)):
				couvert = true
				break
		if not couvert:
			var r2: Rect2 = Rect2(p.x - 200.0, p.z - 200.0, 400.0, 400.0)
			_zones_relief.append(r2)
			# par blocs, sur plusieurs images : le carré entier prenait 26 ms d'un coup, à ski
			for bi in range(4):
				for bj in range(4):
					var bloc: Rect2 = Rect2(r2.position + r2.size * 0.25 * Vector2(bi, bj), r2.size * 0.25)
					# (relief fin : 25 fois plus de triangles, bloc redécoupé pour tenir dans le budget)
					if relief.fin != null and relief.fin.hd:
						pass                  # (le sol autour du joueur, _sol_autour)
					elif relief.fin != null:
						for bk in range(16):
							var sb: Rect2 = Rect2(bloc.position + bloc.size * 0.25 * Vector2(bk % 4, bk / 4), bloc.size * 0.25)
							_taches.append(_terrain.bind(relief, sb, TERRAIN_GRILLE))
					else:
						_taches.append(_terrain.bind(relief, bloc, TERRAIN_GRILLE))
			_taches.append(_terrain.bind(relief, r2, TERRAIN_PIECES))
			if synchrone_sans_ecran and DisplayServer.get_name() == "headless":
				_avancer(1 << 62)
			else:
				set_process(true)
	for z in _zones:
		# (une zone de moins de 80 m — la galerie de secours — ne se rétrécit
		# pas : AABB.grow négatif y donnerait une taille négative)
		var zi: AABB = (z as AABB).grow(-minf(40.0, 0.45 * (z as AABB).size[(z as AABB).size.min_axis_index()]))
		if zi.has_point(p):
			return
	var zone: AABB = AABB(p - Vector3(80.0, 40.0, 80.0), Vector3(160.0, 80.0, 160.0))
	# sur la neige, le tunnel ne sert à rien, si près qu'il passe : à ski, une nouvelle zone toutes
	# les 1 à 3 s, et chaque grande pièce de tunnel coûtait 25 à 31 ms (relevé 4K, 02/11/2026)
	if not _souterrain_a_portee(p, zone):
		return
	_zones.append(zone)
	for nom in ["tunnel", "track", "sortie_secours"]:
		var racine: Node3D = _main.get(nom) as Node3D
		if racine != null:
			_maillages(racine, [zone])
	if not _taches.is_empty():
		if synchrone_sans_ecran and DisplayServer.get_name() == "headless":
			_avancer(1 << 62)
		else:
			set_process(true)


var _ab_galerie: AABB = AABB()
const MARGE_SOUTERRAIN: float = 40.0


## Sous le relief (tunnel, gares) ou près de la galerie de secours, qui sort à l'air libre ?
func _souterrain_a_portee(p: Vector3, zone: AABB) -> bool:
	# à ski, jamais : on ne chausse pas dans le tunnel du funiculaire, et le tunnel à ski a les siennes
	var sk: SkieurJoueur = _main.get("skieur") as SkieurJoueur
	if sk != null and sk.chausse:
		return false
	var relief: ReliefBuilder = _main.get("relief")
	if relief == null or not relief.pret or p.y < relief.hauteur_sol(p.x, p.z) - 1.0:
		return true
	var galerie: Node3D = _main.get("sortie_secours") as Node3D
	if galerie == null:
		return false
	if _ab_galerie.size == Vector3.ZERO:
		for mi in galerie.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			_ab_galerie = ab if _ab_galerie.size == Vector3.ZERO else _ab_galerie.merge(ab)
	return zone.grow(MARGE_SOUTERRAIN).intersects(_ab_galerie)


## Panneaux d'issue de secours d'une rame : retirés (plus de collision) ou
## remis.
## Pans bas des flancs, devant les issues : fermés hors évacuation
var pans_issues: Dictionary = {}


func set_issues(c: Cabin, retirees: bool) -> void:
	for cs in issues.get(c, []) + pans_issues.get(c, []):
		if is_instance_valid(cs):
			(cs as CollisionShape3D).disabled = retirees


# --- gares : maillages réels -----------------------------------------------------

func _maillages(racine: Node3D, zones: Array) -> void:
	var pile: Array = [racine]
	while not pile.is_empty():
		var n: Node = pile.pop_back()
		if n in mobiles:
			continue
		if n is Node3D and not (n as Node3D).visible and n != racine:
			continue
		for c in n.get_children():
			pile.append(c)
		if n is MultiMeshInstance3D:
			_taches.append(_multimesh.bind(n as MultiMeshInstance3D, zones))
			continue
		if not (n is MeshInstance3D):
			continue
		var mi: MeshInstance3D = n
		if mi.mesh == null or mi.has_meta("sans_collision") or _deja.has(mi.get_instance_id()):
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.size.length() > 600.0:
			continue              # panoramas, fonds lointains
		var dedans: bool = false
		for z in zones:
			if (z as AABB).intersects(ab):
				dedans = true
				break
		if not dedans:
			continue
		_deja[mi.get_instance_id()] = true
		_taches.append(_ajouter_forme.bind(_decor, mi.mesh, mi.global_transform,
			"%s_%s" % [mi.get_parent().name if mi.get_parent() else "", mi.name]))


## Pièces répétées qui portent leurs positions en méta « instances » (les
## marches des quais) : une forme par instance (une boîte pour une
## BoxMesh). Les autres MultiMesh (galets, numéros…) n'arrêtent personne.
## (Le moteur sans affichage des bancs ne rend pas les positions d'un
## MultiMesh : d'où la méta.)
func _multimesh(mmi: MultiMeshInstance3D, zones: Array) -> void:
	var mm: MultiMesh = mmi.multimesh
	if mm == null or mm.mesh == null or not mmi.has_meta("instances"):
		return
	var inst: Array = mmi.get_meta("instances")
	var ab_m: AABB = mm.mesh.get_aabb()
	var id: int = mmi.get_instance_id()
	if not _deja_mm.has(id):
		var faits: PackedByteArray = PackedByteArray()
		faits.resize(inst.size())
		_deja_mm[id] = faits
	var deja: PackedByteArray = _deja_mm[id]
	for i in range(inst.size()):
		if deja[i] != 0:
			continue
		var xf: Transform3D = mmi.global_transform * (inst[i] as Transform3D)
		var ab: AABB = xf * ab_m
		var dedans: bool = false
		for z in zones:
			if (z as AABB).intersects(ab):
				dedans = true
				break
		if not dedans:
			continue
		deja[i] = 1
		if mm.mesh is BoxMesh or mm.mesh.has_meta(MeshMerge.PRIM_BOITE):
			if not _formes.has(mm.mesh):
				var b: BoxShape3D = BoxShape3D.new()
				# (boîtes de RemonteeKit : ArrayMesh, taille en meta)
				b.size = (mm.mesh as BoxMesh).size if mm.mesh is BoxMesh else mm.mesh.get_meta(MeshMerge.PRIM_BOITE)
				_formes[mm.mesh] = b
				triangles += 12
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = _formes[mm.mesh]
			cs.transform = xf
			cs.name = mmi.name
			_decor.add_child(cs)
		else:
			_ajouter_forme(_decor, mm.mesh, xf, mmi.name)


func _ajouter_forme(corps: CollisionObject3D, m: Mesh, xf: Transform3D, nom: String = "") -> void:
	if not _morceaux.has(m):
		# triangles lus côté processeur (create_trimesh_shape relisait la carte
		# graphique : relevés du PC du 26/10/2026)
		var tri: PackedVector3Array = MeshMerge.faces(m)
		if tri.size() < 3:
			_morceaux[m] = null
			return
		# par morceaux de RELIEF_MORCEAU triangles, chacun dans sa tâche (06/11/2026 : un
		# maillage de gare faisait une tâche de 26 ms d'un seul tenant) ; formes partagées
		# entre les instances du même maillage, construites à la première
		var liste: Array = []
		var nv: int = RELIEF_MORCEAU * 3
		var k: int = 0
		while k < tri.size():
			liste.append(tri.slice(k, mini(k + nv, tri.size())))
			k += nv
		_morceaux[m] = liste
		triangles += tri.size() / 3
	var e: Variant = _morceaux[m]
	if e == null:
		return
	for i in range((e as Array).size() - 1, 0, -1):
		_taches.push_front(_poser_morceau.bind(corps, m, i, xf, nom))
	_poser_morceau(corps, m, 0, xf, nom)


func _poser_morceau(corps: CollisionObject3D, m: Mesh, i: int, xf: Transform3D, nom: String) -> void:
	var liste: Array = _morceaux[m]
	if liste[i] is PackedVector3Array:
		var f: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		f.set_faces(liste[i])
		f.backface_collision = true
		liste[i] = f
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = liste[i]
	cs.transform = xf
	if nom != "":
		cs.name = (nom if i == 0 else "%s_%d" % [nom, i]).replace("@", "").replace("/", "_").replace(":", "_")
	corps.add_child(cs)


## Corps accroché à un nœud qui bouge (vantail, porte automatique) : ses
## maillages, dans son repère.
func _corps_mobile(n: Node3D) -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionMobile"
	corps.collision_layer = COUCHE_DECOR
	corps.collision_mask = 0
	n.add_child(corps)
	var inv: Transform3D = n.global_transform.affine_inverse()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh != null:
			_ajouter_forme(corps, m.mesh, inv * m.global_transform, "Mobile_" + n.name + "_" + m.name)


# --- rames : collisions simplifiées ---------------------------------------------

## Paliers de quai des portes (3,66 m : jusqu'au bord du quai), actifs en
## gare seulement — en tunnel, on descend de la porte sur la passerelle.
var paliers_quai: Array = []


func set_paliers_quai(en_gare: bool) -> void:
	for cs in paliers_quai:
		if is_instance_valid(cs) and (cs as CollisionShape3D).disabled == en_gare:
			(cs as CollisionShape3D).disabled = not en_gare


## Seuils des portes (x 1,18-1,70) : en collision portes FERMÉES seulement.
## Le vantail fermé est à 1,50 m de l'axe et le palier s'arrête à 1,20 :
## en s'appuyant sur une porte fermée en tunnel, on tombait par la fente
## (0,30 m, la largeur du skieur) sous la rame — « passer dans une faille
## spatio-temporelle » (retour d'utilisateur, 08/10/2026). Portes ouvertes, rien : de la
## porte on descend sur la passerelle (sortie de secours) ou le quai.
var seuils: Array = []
var _seuils_fermes: bool = true


func set_seuils(fermes: bool) -> void:
	_seuils_fermes = fermes
	for s in seuils:
		(s as CollisionShape3D).disabled = not fermes


func _boite(parent: Node3D, taille: Vector3, xf: Transform3D, couche: int = COUCHE_VEHICULE) -> CollisionShape3D:
	var corps: StaticBody3D = parent.get_node_or_null("CollisionRame") as StaticBody3D
	if corps == null:
		corps = StaticBody3D.new()
		corps.name = "CollisionRame"
		corps.collision_layer = couche
		corps.collision_mask = 0
		corps.set_meta("vehicule", parent)
		parent.add_child(corps)
	var b: BoxShape3D = BoxShape3D.new()
	b.size = taille
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = b
	cs.transform = xf
	cs.name = "Rame_%.2fx%.2fx%.2f" % [taille.x, taille.y, taille.z]
	corps.add_child(cs)
	return cs


## Plafond intérieur (2,4 m au-dessus du plancher), pour la caméra seule. Sans lui,
## le bras de la vue de dos le traversait dans la rame : on regardait le dos du panneau,
## tout le trajet (écran brun à rayures dans le tunnel, relevé du 02/11/2026).
func _plafond_camera(voiture: Node3D, car_len: float) -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "PlafondCamera"
	corps.collision_layer = COUCHE_CAMERA
	corps.collision_mask = 0
	var b: BoxShape3D = BoxShape3D.new()
	b.size = Vector3(3.6, 0.30, car_len)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = b
	cs.position.y = TrainBodyBuilder.Y_FLOOR + 2.4 + 0.15
	corps.add_child(cs)
	voiture.add_child(corps)
	# flancs de la caisse : à quai, le bras sortait par les portes ouvertes, et la vue
	# sautait dehors (relevé du 02/11/2026 : 1,7 m en une image). Actifs seulement à bord,
	# pour qu'on puisse rester dos à la rame sur le quai.
	var flancs: StaticBody3D = StaticBody3D.new()
	flancs.name = "FlancsCamera"
	flancs.collision_layer = COUCHE_CAMERA_BORD
	flancs.collision_mask = 0
	# la caisse est un tube : un mur droit laissait la caméra ressortir près du plafond
	# (x 1,56 à y 1,33, tube à 1,32) et l'on regardait la rame à travers le dos d'une
	# vitre, en grand aplat de ciel ou de noir. Facettes tangentes au tube.
	var r_cam: float = TrainBodyBuilder.R_BODY - 0.17
	for cote in [-1.0, 1.0]:
		for pas_a in range(8):
			var a: float = deg_to_rad(30.0 + pas_a * 15.0)
			var bf: BoxShape3D = BoxShape3D.new()
			bf.size = Vector3(0.10, 2.0 * r_cam * tan(deg_to_rad(7.5)) + 0.06, car_len)
			var csf: CollisionShape3D = CollisionShape3D.new()
			csf.shape = bf
			csf.position = Vector3(cote * (r_cam + 0.05) * sin(a), TrainBodyBuilder.Y_CENTER + (r_cam + 0.05) * cos(a), 0.0)
			csf.rotation.z = -cote * (PI * 0.5 - a)
			flancs.add_child(csf)
	voiture.add_child(flancs)


func _rame(c: Cabin) -> void:
	var car_len: float = c.train_length / float(c.car_count)
	var pas: float = TrainBodyBuilder.PANEL_L + TrainBodyBuilder.RIB_W
	var tilt: float = -atan(Cabin.FLOOR_GRADE)
	var y_palier: float = TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT
	var y_haut_porte: float = TrainBodyBuilder.Y_CENTER \
		+ TrainBodyBuilder.R_BODY * cos(deg_to_rad(TrainBodyBuilder.DOOR_TOP_T))
	for idx in range(c.car_count):
		var voiture: Node3D = c._interior_cars[idx]
		voiture.set_meta("vehicule", voiture)
		_plafond_camera(voiture, car_len)
		var z_c: float = (float(idx) - (c.car_count - 1) * 0.5) * car_len
		var z0: float = -car_len * 0.5 + 0.30
		var z1: float = car_len * 0.5 - 0.30
		# paliers (pas de jour sous les contremarches)
		var portes: Array = []
		for k in range(TrainBodyBuilder.N_PANNEAUX):
			var zc: float = c._panel_center(idx, k) - z_c
			var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0.0, y_palier, zc))
			# au droit des portes, le seuil va jusqu'au bord du quai (1,85 m)
			# au droit des portes, le plancher s'arrête au seuil (x 1,20) : en
			# tunnel on en descend sur la passerelle (x 0,80-1,24), juste
			# dessous ; en gare le palier de quai (3,66 m) couvre le vide
			var larg: float = 2.4 if TrainBodyBuilder.KINDS[k] == "door" else 2.5
			# 15 cm d'épaisseur : couvre la contremarche (12 cm) sans dépasser
			# sous la caisse (on passe dessous, dans la fosse de la gare basse)
			_boite(voiture, Vector3(larg, 0.15, pas + 0.02), xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.0)))
			if TrainBodyBuilder.KINDS[k] == "door":
				paliers_quai.append(_boite(voiture, Vector3(3.66, 0.15, pas + 0.02),
					xf * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, 0.0))))
				# d'un tenant du bord du plancher (1,20 m) à la face intérieure
				# du vantail fermé (1,68 m) : le seuil d'origine (1,38-1,50)
				# laissait deux fentes de 18 cm (plancher-seuil, et seuil-vantail
				# depuis que le vantail est au nu de la caisse, 12/10/2026) où
				# le skieur tombait sous la rame, puis le rattrapage de chute le
				# reposait sur le quai — « passé à travers la cloison, portes
				# fermées » (retour d'utilisateur, 13/10/2026). Il ne dépasse
				# pas de la caisse : la passerelle reste libre
				for side_s in [-1.0, 1.0]:
					# … et sur toute la longueur de la baie (± 8 cm de tolérance),
					# sinon on tombait au bout du seuil, au bord de la baie
					var seuil: CollisionShape3D = _boite(voiture, Vector3(0.52, 0.15, pas + 0.18),
						xf * Transform3D(Basis.IDENTITY, Vector3(side_s * 1.44, -0.05, 0.0)))
					seuil.disabled = not _seuils_fermes
					seuils.append(seuil)
			if TrainBodyBuilder.KINDS[k] == "door":
				# baie de joint à joint (le vantail emporte ses joints), plus
				# 8 cm de tolérance de chaque côté : avec 18 panneaux la baie
				# (0,78 m) ne laissait que 11 cm à la capsule (0,56 m), qui
				# accrochait le montant en sortant sur la passerelle
				var demi_baie: float = (TrainBodyBuilder.PANEL_L + TrainBodyBuilder.RIB_W) * 0.5 + 0.08
				portes.append([zc - demi_baie, zc + demi_baie])
			# bancs et porte-skis, dans le repère de leur palier
			var pal: Node3D = voiture.get_node_or_null("Amenagement%d_%d" % [idx + 1, k]) as Node3D
			if pal != null:
				# boîtes DROITES dans le repère de la voiture (le palier est
				# incliné de la pente des gares) : une face qui surplombe de
				# 5° n'est plus un mur le long duquel le corps glisse, et le
				# skieur s'arrêtait net contre un porte-skis (07/10/2026)
				var xp: Transform3D = Transform3D(Basis.IDENTITY, pal.position)
				# bancs : l'assise (0,73-1,13 m) et le dossier, pas la lèvre
				# avant ; porte-skis : 5 cm de moins de chaque côté que l'arceau.
				# Retour d'utilisateur, 07/10/2026 : « bloqué par les derniers porte-skis, je
				# ne peux pas accéder à l'avant » — le couloir entre porte-skis
				# (0,41) et banc (0,70) ne faisait que 28 cm, la largeur du
				# skieur ; il fait maintenant 39 cm
				if TrainBodyBuilder.KINDS[k] == "win":
					# bancs d'extrémité : 45 cm de moins vers le bout — sinon
					# le banc et le pupitre (ou la calotte) se chevauchent de
					# 20 cm le long de la voiture et l'on ne passe pas vers
					# les issues de secours
					var l_banc: float = TrainBodyBuilder.PANEL_L - 0.10
					var dz_banc: float = 0.0
					if idx == 0 and k == 0:
						l_banc -= 0.45
						dz_banc = 0.225
					elif idx == c.car_count - 1 and k == TrainBodyBuilder.N_PANNEAUX - 1:
						l_banc -= 0.45
						dz_banc = -0.225
					for side in [-1.0, 1.0]:
						_boite(voiture, Vector3(0.80, 0.50, l_banc),
							xp * Transform3D(Basis.IDENTITY, Vector3(side * 1.13, 0.25, dz_banc)))
				# porte-skis : PLUS de collision (retour d'utilisateur, 08/10/2026 : « c'est la
				# galère de marcher dans le funi, permets de passer au travers
				# des porte-skis orange ») — on les traverse
		# paroi du tube en pans de 12°, du plafond au plancher ; au droit des
		# portes, ouverte sous le haut des vantaux (le vantail la ferme)
		var th_sol: float = acos(clampf((TrainBodyBuilder.Y_FLOOR - TrainBodyBuilder.Y_CENTER) / R_PAROI, -1.0, 1.0))
		var n_pans: int = int(ceil(th_sol / deg_to_rad(12.0)))
		for side in [-1.0, 1.0]:
			for i in range(n_pans):
				var ta: float = th_sol * float(i) / n_pans
				var tb: float = th_sol * float(i + 1) / n_pans
				var tm: float = (ta + tb) * 0.5
				var corde: float = 2.0 * R_PAROI * sin((tb - ta) * 0.5) + 0.06
				var centre: Vector3 = Vector3(side * sin(tm) * (R_PAROI + 0.07),
					TrainBodyBuilder.Y_CENTER + cos(tm) * (R_PAROI + 0.07), 0.0)
				var base: Basis = Basis(Vector3.BACK, -side * tm)
				var y_bas: float = TrainBodyBuilder.Y_CENTER + cos(tb) * R_PAROI
				var sous_portes: bool = y_bas < y_haut_porte - 0.05
				var trous: Array = portes if sous_portes else []
				# issues de secours des calottes : les pans du bas (sous 60 cm)
				# s'arrêtent 1,1 m avant les extrémités de rame, sinon le D
				# (0,16 m de large au ras du plancher, rabattu sur ρ ≤ 1,62) est
				# infranchissable pour la capsule (0,28 m)
				if y_bas < TrainBodyBuilder.Y_FLOOR + 0.6:
					trous = trous.duplicate()
					if idx == 0:
						trous.append([z0 - 0.1, z0 + 1.1])
					if idx == c.car_count - 1:
						trous.append([z1 - 1.1, z1 + 0.1])
				var morceaux: Array = [[z0, z1]]
				if not trous.is_empty():
					morceaux = _hors(z0, z1, trous)
				# … mais FERMÉS hors évacuation : pans à part, ôtés avec les D
				# par set_issues — on sortait par là de la rame, en gare,
				# portes fermées (13/10/2026)
				if y_bas < TrainBodyBuilder.Y_FLOOR + 0.6 and (idx == 0 or idx == c.car_count - 1):
					if not pans_issues.has(c):
						pans_issues[c] = []
					var bouts: Array = []
					if idx == 0:
						bouts.append([z0, z0 + 1.1])
					if idx == c.car_count - 1:
						bouts.append([z1 - 1.1, z1])
					for bo in bouts:
						(pans_issues[c] as Array).append(_boite(voiture, Vector3(corde, 0.14, float(bo[1]) - float(bo[0])),
							Transform3D(base, centre + Vector3(0.0, 0.0, (float(bo[0]) + float(bo[1])) * 0.5))))
				for mo in morceaux:
					var l: float = float(mo[1]) - float(mo[0])
					if l < 0.02:
						continue
					# pan TANGENT au tube (largeur = corde, épaisseur 0,14 dans
					# le rayon) — jusqu'au 12/10/2026 les deux étaient inversés :
					# des ailettes radiales qui dépassaient de la caisse jusqu'à
					# 1,88 m de l'axe, où le skieur qui longeait la rame
					# s'accrochait au bord de chaque baie
					_boite(voiture, Vector3(corde, 0.14, l),
						Transform3D(base, centre + Vector3(0.0, 0.0, (float(mo[0]) + float(mo[1])) * 0.5)))
		# fonds : calotte à l'extrémité de rame (avec ses deux issues de
		# secours), cloison à l'attelage
		for e in [-1.0, 1.0]:
			var ze: float = (z0 - 0.05) if e < 0.0 else (z1 + 0.05)
			if (idx == 0 and e < 0.0) or (idx == c.car_count - 1 and e > 0.0):
				_calotte(c, voiture, e * (car_len * 0.5 - 0.45))   # devant le pupitre, sous le pare-brise
			else:
				# cloison d'attelage PERCÉE de la baie d'intercirculation : on
				# passe d'une voiture à l'autre (09/10/2026)
				var dl: float = TrainBodyBuilder.PASSAGE_DEMI_L
				var y_bh: float = TrainBodyBuilder.Y_FLOOR + TrainBodyBuilder.PASSAGE_HAUT
				var lat: float = 1.7 - dl
				for sx in [-1.0, 1.0]:
					_boite(voiture, Vector3(lat, 3.4, 0.10), Transform3D(Basis.IDENTITY,
						Vector3(sx * (dl + lat * 0.5), TrainBodyBuilder.Y_CENTER, ze)))
				var y_top: float = TrainBodyBuilder.Y_CENTER + 1.7
				_boite(voiture, Vector3(2.0 * dl, y_top - y_bh, 0.10), Transform3D(Basis.IDENTITY,
					Vector3(0.0, (y_bh + y_top) * 0.5, ze)))
				# plancher du bout de voiture, du dernier palier (38 cm avant
				# la cloison) à la cloison : on y tombait sous la rame
				var y_pal: float = TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT
				_boite(voiture, Vector3(2.5, 0.15, 0.60), Transform3D(Basis(Vector3.RIGHT, tilt),
					Vector3(0.0, y_pal - 0.05, ze - e * 0.30)))
				# dans l'intervalle (côté arrière de la voiture) : plancher et
				# parois du soufflet, sinon on tombait sur la voie
				if e > 0.0:
					var zg: float = car_len * 0.5
					var lg: float = 2.0 * (car_len * 0.5 - z1) + 0.2
					_boite(voiture, Vector3(2.0 * dl + 0.2, 0.12, lg), Transform3D(Basis.IDENTITY,
						Vector3(0.0, TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT - 0.06, zg)))
					for sx2 in [-1.0, 1.0]:
						_boite(voiture, Vector3(0.10, 2.2, lg), Transform3D(Basis.IDENTITY,
							Vector3(sx2 * (dl + 0.05), TrainBodyBuilder.Y_FLOOR + 1.1, zg)))
		# plafond (on ne grimpe pas sur les porte-skis)
		_boite(voiture, Vector3(2.6, 0.10, z1 - z0), Transform3D(Basis.IDENTITY,
			Vector3(0.0, TrainBodyBuilder.Y_CENTER + R_PAROI - 0.10, (z0 + z1) * 0.5)))
	# postes de conduite : pupitre et siège, à l'avant (voiture 1) et à
	# l'arrière (dernière voiture, poste tourné de 180° — va-et-vient)
	if not c._interior_cars.is_empty():
		var postes: Array = [[c.interior_root, c._interior_cars[0]],
			[c.interior_root_ar, c._interior_cars[c.car_count - 1]]]
		for po in postes:
			var racine: Node3D = po[0]
			var vp: Node3D = po[1]
			if racine == null:
				continue
			var xr: Transform3D = racine.transform     # repère du poste → voiture
			var z_l: float = -c.train_length * 0.5     # avant de la rame, repère du poste
			var seat: Node3D = racine.get_node_or_null("DriverSeatBase") as Node3D
			var y_seat: float = seat.position.y if seat != null else -0.40
			_boite(vp, Vector3(1.30, 0.70, 0.45), xr * Transform3D(Basis.IDENTITY,
				Vector3(0.0, y_seat + 0.15, z_l + 0.62)))
			if seat != null:
				_boite(vp, Vector3(0.55, 0.55, 0.55), xr * Transform3D(Basis.IDENTITY,
					Vector3(0.0, y_seat - 0.22, seat.position.z)))
	# vantaux des portes : un panneau par porte, accroché au vantail
	var car_len2: float = car_len
	for d in c._doors:
		var vantail: Node3D = d["node"]
		var voit: Node3D = vantail.get_parent() as Node3D
		var idx2: int = c._car_roots.find(voit)
		if idx2 < 0:
			continue
		var z_c2: float = (float(idx2) - (c.car_count - 1) * 0.5) * car_len2
		var y_bas2: float = TrainBodyBuilder.Y_FLOOR
		for k2 in range(TrainBodyBuilder.N_PANNEAUX):
			if TrainBodyBuilder.KINDS[k2] != "door":
				continue
			var zc2: float = c._panel_center(idx2, k2) - z_c2
			var base_v: Vector3 = d["base"]
			# au nu de la caisse (face extérieure des pans à R + 0,14) : 0,18 m
			# en retrait, la porte fermée faisait un renfoncement où le skieur
			# qui longeait la rame sur le quai se coinçait (retour d'utilisateur,
			# 12/10/2026)
			var x2: float = float(d["side"]) * (R_PAROI + 0.09)
			# toute la baie de collision (joint à joint + 8 cm de chaque côté) :
			# au pas du panneau seul, il restait une fente de 10 cm de chaque
			# côté où la tête du skieur qui longeait la rame se coinçait
			_boite(vantail, Vector3(0.10, y_haut_porte - y_bas2,
				TrainBodyBuilder.PANEL_L + TrainBodyBuilder.RIB_W + 0.18),
				Transform3D(Basis.IDENTITY, Vector3(x2, (y_bas2 + y_haut_porte) * 0.5, zc2) - base_v))
		var corps_v: Node = vantail.get_node_or_null("CollisionRame")
		if corps_v != null:
			corps_v.set_meta("vehicule", voit)


## Fond de calotte : plein au milieu et autour des deux issues de secours
## (D jaunes de part et d'autre du pare-brise, x 0,98-1,62 m, du plancher
## au haut du D) ; les panneaux des issues sont des formes à part, que
## set_issues désactive à l'évacuation — on passe alors par le trou et l'on
## descend sur la voie.
func _calotte(c: Cabin, voiture: Node3D, ze: float) -> void:
	var yc: float = TrainBodyBuilder.Y_CENTER
	var x0: float = TrainBodyBuilder.DOOR_X0
	var x1: float = TrainBodyBuilder.DOOR_RHO
	var y_bas: float = TrainBodyBuilder.Y_FLOOR - 0.10
	var y_haut: float = yc + TrainBodyBuilder._face_y(TrainBodyBuilder.DOOR_TOP_REAL)
	# plancher du poste jusqu'au fond (les paliers s'arrêtent à 1,25 m de
	# l'axe : devant les issues, à 0,98-1,62 m, on marchait sur rien)
	_boite(voiture, Vector3(3.3, 0.15, 1.8), Transform3D(Basis.IDENTITY,
		Vector3(0.0, TrainBodyBuilder.Y_FLOOR + Cabin.STEP_LIFT - 0.05, ze - signf(ze) * 0.9)))
	_boite(voiture, Vector3(2.0 * x0, 3.4, 0.10), Transform3D(Basis.IDENTITY, Vector3(0.0, yc, ze)))
	if not issues.has(c):
		issues[c] = []
	for side in [-1.0, 1.0]:
		var xm: float = side * (x0 + x1) * 0.5
		_boite(voiture, Vector3(0.40, 3.4, 0.10), Transform3D(Basis.IDENTITY, Vector3(side * (x1 + 0.20), yc, ze)))
		_boite(voiture, Vector3(x1 - x0, yc + 1.7 - y_haut, 0.10),
			Transform3D(Basis.IDENTITY, Vector3(xm, (y_haut + yc + 1.7) * 0.5, ze)))
		_boite(voiture, Vector3(x1 - x0, y_bas - (yc - 1.7), 0.10),
			Transform3D(Basis.IDENTITY, Vector3(xm, (y_bas + yc - 1.7) * 0.5, ze)))
		(issues[c] as Array).append(_boite(voiture, Vector3(x1 - x0, y_haut - y_bas, 0.10),
			Transform3D(Basis.IDENTITY, Vector3(xm, (y_bas + y_haut) * 0.5, ze))))


## Morceaux de [z0, z1] hors des intervalles `trous`.
static func _hors(z0: float, z1: float, trous: Array) -> Array:
	var out: Array = []
	var a: float = z0
	var tri: Array = trous.duplicate()
	tri.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	for t in tri:
		if float(t[0]) > a:
			out.append([a, minf(float(t[0]), z1)])
		a = maxf(a, float(t[1]))
	if a < z1:
		out.append([a, z1])
	return out


# --- relief ------------------------------------------------------------------------

## Sol du relief sur le rectangle `r` (x, z, largeur, profondeur) : les
## triangles mêmes du bloc affiché (nœuds de sa grille, même diagonale),
## sauf dans les pièces fines des gares, maillées à 2 m sans les trous des
## bâtiments.
var _pieces_faites: Dictionary = {}
const TERRAIN_TOUT: int = 0
const TERRAIN_GRILLE: int = 1
const TERRAIN_PIECES: int = 2


func _mailles_fines(relief: ReliefBuilder, m: Rect2, faces: PackedVector3Array) -> void:
	var rf: ReliefFin = relief.fin
	var j0: int = int(round((m.position.x - ReliefFin.X0) / ReliefFin.PX))
	var i0: int = int(round((m.position.y - ReliefFin.Z0) / ReliefFin.PZ))
	for i in range(i0, i0 + ReliefFin.K):
		for j in range(j0, j0 + ReliefFin.K):
			var a: Vector3 = rf.noeud(i, j)
			var b: Vector3 = rf.noeud(i, j + 1)
			var c: Vector3 = rf.noeud(i + 1, j)
			var d: Vector3 = rf.noeud(i + 1, j + 1)
			faces.append_array([a, b, c, b, d, c])


## Sol au mètre : un seul morceau de collision, les mêmes triangles que l'affichage, autour du joueur,
## préparé sur un fil de travail quand il s'est éloigné du centre.
const SOL_DEMI: int = 32               # mailles de part et d'autre
const SOL_SAUT: int = 12
var _sol_forme: CollisionShape3D = null
var _sol_centre: Vector2i = Vector2i(-1073741824, 0)
var _sol_tache: int = -1
var _sol_nouvelle: ConcavePolygonShape3D = null
var _hd_outil: RefCounted = null
var _sol_rects: PackedFloat32Array = PackedFloat32Array()


## Le point est-il sorti du sol au mètre déjà posé ? (saut, ou skis retirés loin de lui)
func sol_depasse(p: Vector3) -> bool:
	var relief: ReliefBuilder = _main.get("relief")
	if relief == null or not relief.pret or relief.fin == null or not relief.fin.hd:
		return false
	var c: Vector2i = Vector2i(int((p.x - ReliefFin.X0) / ReliefFin.PX), int((p.z - ReliefFin.Z0) / ReliefFin.PZ))
	return absi(c.x - _sol_centre.x) > SOL_DEMI - 4 or absi(c.y - _sol_centre.y) > SOL_DEMI - 4


func _sol_autour(relief: ReliefBuilder, p: Vector3) -> void:
	# à ski et en remontée, personne ne marche : le sol vient de hauteur_sol. Remplacer la forme
	# coûtait 31 ms, une fois par seconde à ski (relevé 4K du 04/11/2026)
	var sk: SkieurJoueur = _main.get("skieur") as SkieurJoueur
	if sk != null and _sol_forme != null and (sk.chausse or sk.get("support") != null):
		return
	if _sol_tache >= 0 and WorkerThreadPool.is_task_completed(_sol_tache):
		WorkerThreadPool.wait_for_task_completion(_sol_tache)
		_sol_tache = -1
		_poser_sol()
	var c: Vector2i = Vector2i(int((p.x - ReliefFin.X0) / ReliefFin.PX), int((p.z - ReliefFin.Z0) / ReliefFin.PZ))
	var loin: bool = absi(c.x - _sol_centre.x) > SOL_SAUT or absi(c.y - _sol_centre.y) > SOL_SAUT
	if not loin:
		return
	var tres_loin: bool = absi(c.x - _sol_centre.x) > SOL_DEMI - 4 or absi(c.y - _sol_centre.y) > SOL_DEMI - 4
	if _hd_outil == null:
		_hd_outil = ClassDB.instantiate("ReliefHD")
		# (mailles à 25 m qui touchent une pièce fine : la pièce y a son propre maillage de collision)
		for pc in relief._rects_pieces + relief._rects_masque + relief._rects_couloirs:
			var r: Rect2 = pc
			var ax: float = ReliefDonnees.X_OUEST + floor((r.position.x - ReliefDonnees.X_OUEST) / ReliefFin.L_X) * ReliefFin.L_X
			var az: float = ReliefDonnees.Z_NORD + floor((r.position.y - ReliefDonnees.Z_NORD) / ReliefFin.L_Z) * ReliefFin.L_Z
			var bx: float = ReliefDonnees.X_OUEST + ceil((r.end.x - ReliefDonnees.X_OUEST) / ReliefFin.L_X) * ReliefFin.L_X
			var bz: float = ReliefDonnees.Z_NORD + ceil((r.end.y - ReliefDonnees.Z_NORD) / ReliefFin.L_Z) * ReliefFin.L_Z
			_sol_rects.append_array(PackedFloat32Array([ax, az, bx, bz]))
	if _sol_tache >= 0:
		if tres_loin:
			WorkerThreadPool.wait_for_task_completion(_sol_tache)
			_sol_tache = -1
			_poser_sol()
		else:
			return
	var demande: Vector2i = c
	_sol_centre = c
	var grille: PackedFloat32Array = relief.fin.noeuds_grille()
	var vols: Array = relief.volumes_sans_sol()
	var calcul: Callable = func() -> void:
		var faces: PackedVector3Array = _hd_outil.call("facettes", grille, ReliefFin.NJ, ReliefFin.NI, demande.x - SOL_DEMI, demande.y - SOL_DEMI, 2 * SOL_DEMI,
			ReliefFin.X0, ReliefFin.Z0, ReliefFin.PX, ReliefFin.PZ, _sol_rects)
		faces = hors_volumes(faces, vols)
		var f: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		f.set_faces(faces)
		f.backface_collision = true
		_sol_nouvelle = f
	# (saut, écart au sol du joueur : tout de suite, le joueur ne doit pas passer au travers)
	if tres_loin or (synchrone_sans_ecran and DisplayServer.get_name() == "headless"):
		calcul.call()
		_poser_sol()
	else:
		_sol_tache = WorkerThreadPool.add_task(calcul, true, "sol au mètre")   # courte et attendue : jamais derrière une construction (4 fils = 1 tâche de basse priorité à la fois)


func _poser_sol() -> void:
	if _sol_nouvelle == null:
		return
	if _corps_relief == null:
		_corps_relief = StaticBody3D.new()
		_corps_relief.name = "SolAuMetre"
		_corps_relief.collision_layer = COUCHE_RELIEF
		_corps_relief.collision_mask = 0
		add_child(_corps_relief)
		_sol_forme = CollisionShape3D.new()
		_sol_forme.name = "Sol"
		_corps_relief.add_child(_sol_forme)
	_sol_forme.shape = _sol_nouvelle
	_sol_nouvelle = null


func _exit_tree() -> void:
	_pieces_attente.clear()
	if _piece_tache >= 0:
		LigneRemontee.fermeture = true
		LigneRemontee.attendre_fil(_piece_tache)
		_piece_tache = -1
	if _sol_tache >= 0:
		LigneRemontee.fermeture = true
		LigneRemontee.attendre_fil(_sol_tache)
		_sol_tache = -1


## Module C++ des collisions du décor (NoyauDecor), pièces des gares chargées ; null sans le
## module (PWA) ou avec --sans-noyau-decor : chemin GDScript.
var _nd: RefCounted = null
var _nd_pieces: int = -1


func _noyau_decor(relief: ReliefBuilder) -> RefCounted:
	if not ClassDB.class_exists("NoyauDecor") or "--sans-noyau-decor" in OS.get_cmdline_user_args():
		return null
	if _nd == null:
		_nd = ClassDB.instantiate("NoyauDecor")
	if _nd_pieces != relief._pieces.size():
		_nd_pieces = relief._pieces.size()
		var liste: Array = []
		for pc in relief._pieces:
			var img: Image = pc[4]
			if img.get_format() != Image.FORMAT_L8:
				img = img.duplicate()
				img.convert(Image.FORMAT_L8)
			liste.append([pc[0], pc[1], pc[2], pc[3], img.get_data(), img.get_width(), img.get_height()])
		_nd.set_pieces(liste)
	return _nd


func _terrain(relief: ReliefBuilder, r: Rect2, quoi: int = TERRAIN_TOUT) -> void:
	if quoi != TERRAIN_PIECES and relief.fin != null and relief.fin.hd:
		_terrain(relief, r, TERRAIN_PIECES)   # (le reste : _sol_autour)
		return
	if quoi != TERRAIN_PIECES:
		_poser_relief("G%d|%s" % [quoi, r], [quoi, r], _faces_grille(relief, r, quoi), false)
	if quoi == TERRAIN_GRILLE:
		return
	# pièces fines des gares (2 m), étendues aux mailles du bloc qu'elles
	# touchent (hors de la pièce : les triangles du bloc, échantillonnés)
	for pc3 in relief._rects_pieces + relief._rects_masque + relief._rects_couloirs:
		var pr: Rect2 = pc3 as Rect2
		if not pr.intersects(r) or _pieces_faites.has(pr):
			continue
		# (une seule fois : chaque carré qui la touchait la refaisait en entier, en double, 26 à 54 ms)
		_pieces_faites[pr] = true
		if _pieces_en_fil(pr):
			_pieces_attente.append(pr)
			continue
		_poser_relief("P|%s" % pr, [TERRAIN_PIECES, pr], _faces_piece(relief, pr), false)


## Pièces fines calculées par un fil, une à la fois, la plus proche du joueur d'abord : d'un trait sur le fil principal,
## celles d'un carré de 400 m arrêtaient l'image 0,15 à 0,4 s à chaque nouveau carré, à ski (relevé du 30/12/2026).
## Celle où se tient le joueur à pied reste faite sur-le-champ : il ne doit pas passer au travers.
var _pieces_attente: Array = []
var _piece_tache: int = -1
var _piece_en_cours: Rect2 = Rect2()
var _piece_perimee: bool = false
var _piece_faces: PackedVector3Array = PackedVector3Array()
const PIECE_PRES: float = 30.0


## Joueur à pied (skis ôtés, déposé par la carte, descendu d'une cabine) près d'une pièce qui attend son tour : faite tout de suite.
func _pieces_sous_les_pieds() -> void:
	if _pieces_attente.is_empty() and _piece_tache < 0:
		return
	if _piece_tache >= 0 and not _pieces_en_fil(_piece_en_cours):
		_poser_piece()
	for i in range(_pieces_attente.size() - 1, -1, -1):
		var pr: Rect2 = _pieces_attente[i]
		if not _pieces_en_fil(pr):
			_pieces_attente.remove_at(i)
			_poser_relief("P|%s" % pr, [TERRAIN_PIECES, pr], _faces_piece(_main.get("relief"), pr), true)


## Pièce du fil : attendue si elle n'est pas finie, puis posée (les volumes sans sol sont retirés à la pose). Refaite si le
## sol a changé pendant le calcul.
func _poser_piece() -> void:
	WorkerThreadPool.wait_for_task_completion(_piece_tache)
	_piece_tache = -1
	if _piece_perimee:
		_piece_perimee = false
		_pieces_attente.append(_piece_en_cours)
	else:
		_poser_relief("P|%s" % _piece_en_cours, [TERRAIN_PIECES, _piece_en_cours], _piece_faces, not _pieces_en_fil(_piece_en_cours))
	_piece_faces = PackedVector3Array()


func _pieces_en_fil(pr: Rect2) -> bool:
	if not pret or DisplayServer.get_name() == "headless" and not ReliefBuilder.tranches_forcees or not LigneRemontee._fil_possible():
		return false
	var sk: SkieurJoueur = _main.get("skieur") as SkieurJoueur
	return sk == null or sk.chausse or not pr.grow(PIECE_PRES).has_point(Vector2(sk.global_position.x, sk.global_position.z))


func _avancer_pieces() -> void:
	if _piece_tache >= 0:
		if not WorkerThreadPool.is_task_completed(_piece_tache):
			return
		_poser_piece()
	if _pieces_attente.is_empty():
		return
	var relief: ReliefBuilder = _main.get("relief")
	var sk: Node3D = _main.get("skieur") as Node3D
	var ici: Vector2 = Vector2(sk.global_position.x, sk.global_position.z) if sk != null else Vector2.ZERO
	var k: int = 0
	for i in range(1, _pieces_attente.size()):
		if (_pieces_attente[i] as Rect2).get_center().distance_squared_to(ici) < (_pieces_attente[k] as Rect2).get_center().distance_squared_to(ici):
			k = i
	var pr: Rect2 = _pieces_attente.pop_at(k)
	_piece_en_cours = pr
	_noyau_decor(relief)                 # (chargé ici : le fil ne fait que le lire)
	_piece_tache = WorkerThreadPool.add_task(func() -> void: _piece_faces = _faces_piece(relief, pr), true, "sol des gares")


## Triangles du relief (grille du bloc, au pas affiché) dans `r`, hors des pièces fines.
func _faces_grille(relief: ReliefBuilder, r: Rect2, quoi: int) -> PackedVector3Array:
	var faces: PackedVector3Array = PackedVector3Array()
	# (gares de plain-pied comprises ; et les traces damées des TKD, relevées par leur couloir)
	var pieces: Array = relief._rects_pieces + relief._rects_masque + relief._rects_couloirs
	# bloc : nœuds de la grille (pas d'affichage _pas)
	var dx: float = relief._dx * relief._pas
	var dz: float = relief._dz * relief._pas
	var j0: int = maxi(int(floor((r.position.x - ReliefDonnees.X_OUEST) / dx)), 0)
	var j1: int = mini(int(ceil((r.end.x - ReliefDonnees.X_OUEST) / dx)), (ReliefDonnees.NX - 1) / relief._pas)
	var i0: int = maxi(int(floor((r.position.y - ReliefDonnees.Z_NORD) / dz)), 0)
	var i1: int = mini(int(ceil((r.end.y - ReliefDonnees.Z_NORD) / dz)), (ReliefDonnees.NZ - 1) / relief._pas)
	var n: int = ReliefDonnees.NX
	var p: int = relief._pas
	if quoi == TERRAIN_PIECES:
		i1 = i0
	for i in range(i0, i1):
		for j in range(j0, j1):
			var x0: float = ReliefDonnees.X_OUEST + j * dx
			var z0: float = ReliefDonnees.Z_NORD + i * dz
			var maille: Rect2 = Rect2(x0, z0, dx, dz)
			# (un bloc d'une maille en touche quatre : chacune à un seul bloc, celui de son centre)
			if quoi == TERRAIN_GRILLE and relief.fin != null and not r.has_point(maille.get_center()):
				continue
			var dans_piece: bool = false
			for pc in pieces:
				if (pc as Rect2).intersects(maille):
					dans_piece = true     # recouverte par la pièce fine (ci-dessous)
					break
			if dans_piece:
				continue
			# relief fin : ses triangles, le sol que voit et que skie le joueur
			if relief.fin != null and relief.fin.fine_ici(x0 + dx * 0.5, z0 + dz * 0.5):
				_mailles_fines(relief, maille, faces)
				continue
			if relief.raffine_maille(i, j):
				# maille redécoupée à 25 m autour d'une gare (le sol affiché)
				var ex: float = relief._dx
				var ez: float = relief._dz
				for si in range(p):
					for sj in range(p):
						var ki: int = i * p + si
						var kj: int = j * p + sj
						var qa: Vector3 = Vector3(x0 + sj * ex, relief._h[ki * n + kj], z0 + si * ez)
						var qb: Vector3 = Vector3(x0 + (sj + 1) * ex, relief._h[ki * n + kj + 1], z0 + si * ez)
						var qc: Vector3 = Vector3(x0 + sj * ex, relief._h[(ki + 1) * n + kj], z0 + (si + 1) * ez)
						var qd: Vector3 = Vector3(x0 + (sj + 1) * ex, relief._h[(ki + 1) * n + kj + 1], z0 + (si + 1) * ez)
						faces.append_array([qa, qb, qc, qb, qd, qc])
				continue
			var pa: Vector3 = Vector3(x0, relief._h[(i * p) * n + j * p], z0)
			var pb: Vector3 = Vector3(x0 + dx, relief._h[(i * p) * n + (j + 1) * p], z0)
			var pc2: Vector3 = Vector3(x0, relief._h[((i + 1) * p) * n + j * p], z0 + dz)
			var pd: Vector3 = Vector3(x0 + dx, relief._h[((i + 1) * p) * n + (j + 1) * p], z0 + dz)
			# même découpe que les tuiles : (a, b, c) puis (b, d, c)
			faces.append_array([pa, pb, pc2, pb, pd, pc2])
	return faces


## Triangles d'une pièce fine (2 m) étendue aux mailles du bloc qu'elle touche.
func _faces_piece(relief: ReliefBuilder, pr: Rect2) -> PackedVector3Array:
	var faces: PackedVector3Array = PackedVector3Array()
	var dx: float = relief._dx * relief._pas
	var dz: float = relief._dz * relief._pas
	if true:
		var gx0: float = ReliefDonnees.X_OUEST + floor((pr.position.x - ReliefDonnees.X_OUEST) / dx) * dx
		var gx1: float = ReliefDonnees.X_OUEST + ceil((pr.end.x - ReliefDonnees.X_OUEST) / dx) * dx
		var gz0: float = ReliefDonnees.Z_NORD + floor((pr.position.y - ReliefDonnees.Z_NORD) / dz) * dz
		var gz1: float = ReliefDonnees.Z_NORD + ceil((pr.end.y - ReliefDonnees.Z_NORD) / dz) * dz
		var rp: Rect2 = Rect2(gx0, gz0, gx1 - gx0, gz1 - gz0)
		var pas: float = ReliefBuilder.PAS_PIECE
		var nx: int = int(ceil(rp.size.x / pas))
		var nz: int = int(ceil(rp.size.y / pas))
		var nd: RefCounted = _noyau_decor(relief)
		if nd != null:
			# en C++ (NoyauDecor, 06/11/2026) : 12 à 28 ms d'un seul tenant en GDScript ;
			# hors des pièces, la hauteur du bloc (_hauteur_tri, relief fin compris)
			var g: Array = nd.piece_grille(rp, pas, nx, nz)
			var fin: ReliefFin = relief.fin
			var ct: Array = nd.completer_tri(g[0], g[2], rp, pas, nx, relief._h, ReliefDonnees.NX, ReliefDonnees.NZ,
				ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD, relief._dx, relief._dz, relief._pas,
				fin._fine if fin != null else PackedByteArray(), ReliefFin.NCX, ReliefFin.NCZ, ReliefFin.L_X, ReliefFin.L_Z)
			var hc: PackedFloat32Array = ct[0]
			for k in (ct[1] as PackedInt32Array):
				hc[k] = relief._hauteur_tri(rp.position.x + (k % (nx + 1)) * pas, rp.position.y + (k / (nx + 1)) * pas)
			# maille à 50 m (crans bas) : le module triangule la grille au pas affiché, sans voir les mailles redécoupées
			# à 25 m autour des gares, sous les lignes et sur les traces des TKD — là, le sol du ski (hauteur_sol) est à
			# 25 m : jusqu'à 2,6 m d'écart sous un TKE, 3,7 m sur une trace de TKD (retour d'essai du 29/11/2026 : « ces
			# doubles sols sur les tracés des TKD et TKE, on est entre deux mondes » ; sonde _sonde_sols)
			if relief._pas > 1 and not relief._raffine.is_empty():
				for k2 in (g[2] as PackedInt32Array):
					var xk: float = rp.position.x + (k2 % (nx + 1)) * pas
					var zk: float = rp.position.y + (k2 / (nx + 1)) * pas
					if relief.raffine_ici(xk, zk):
						hc[k2] = relief._hauteur_tri(xk, zk)
			if relief.couloirs != null:
				relief.couloirs.relever_grille(rp, pas, nx, nz, hc)
			faces.append_array(nd.piece_faces(rp, pas, nx, nz, hc, g[1]))
			_bords_trous(relief, rp, pas, nx, nz, hc, g[1], faces)
			return faces
		var h: PackedFloat32Array = PackedFloat32Array()
		h.resize((nx + 1) * (nz + 1))
		var trou: PackedByteArray = PackedByteArray()
		trou.resize((nx + 1) * (nz + 1))
		for jj in range(nz + 1):
			for ii in range(nx + 1):
				var x: float = rp.position.x + ii * pas
				var z: float = rp.position.y + jj * pas
				var tp: Array = relief.terrain_piece(x, z)
				var hh: float = float(tp[0])
				if is_nan(hh):
					hh = relief._hauteur_tri(x, z)
				h[jj * (nx + 1) + ii] = hh
				trou[jj * (nx + 1) + ii] = 1 if bool(tp[1]) else 0
		if relief.couloirs != null:
			relief.couloirs.relever_grille(rp, pas, nx, nz, h)
		for jj in range(nz):
			for ii in range(nx):
				var a: int = jj * (nx + 1) + ii
				var b: int = a + 1
				var c3: int = a + nx + 1
				var d: int = c3 + 1
				var xa: float = rp.position.x + ii * pas
				var za: float = rp.position.y + jj * pas
				# maille retirée si son centre est dans un bâtiment (pas dès
				# qu'un coin y touche : sinon 2 m de vide devant les portes)
				if trou[a] + trou[b] + trou[c3] + trou[d] > 0 \
						and bool(relief.terrain_piece(xa + pas * 0.5, za + pas * 0.5)[1]):
					continue
				faces.append_array([Vector3(xa, h[a], za), Vector3(xa + pas, h[b], za),
					Vector3(xa, h[c3], za + pas), Vector3(xa + pas, h[b], za),
					Vector3(xa + pas, h[d], za + pas), Vector3(xa, h[c3], za + pas)])
		_bords_trous(relief, rp, pas, nx, nz, h, trou, faces)
	return faces


## Formes du relief posées, par clé (bloc de grille ou pièce) : [génération, [CollisionShape3D…]] ; et ce qu'il faut
## pour les refaire : clé → [quoi, rect].
var _relief_formes: Dictionary = {}
var _relief_cles: Dictionary = {}
var _relief_gen: int = 0
## Formes du relief refaites parce que le sol affiché a changé (bancs).
var refaits: int = 0


## Pose (ou remplace) les formes d'une clé. Par morceaux de RELIEF_MORCEAU triangles, un par tâche (06/11/2026) : une
## seule forme de 22 000 triangles faisait 10 ms de set_faces puis 15 ms d'entrée dans le monde physique, d'un seul
## tenant (image figée à l'entrée du skieur). `d_un_coup` : tous les morceaux tout de suite, et les anciennes formes
## retirées dans la même image (jamais de trou pendant le remplacement).
## Volumes percés où le relief ne porte pas (ReliefBuilder.percer_volume, `sans_sol`) : les triangles du relief qui y
## tombent sont retirés — on marchait sur le relief de la station, non dessiné, au-dessus de la tranchée d'un édifice.
## Triangle à cheval sur le bord : redécoupé en quatre jusqu'à COTE_BORD m de côté, chaque morceau gardé si son centre
## est dehors (le relief dépasse ou manque d'autant au bord du volume, au plus).
const COTE_BORD: float = 0.5


static func hors_volumes(faces: PackedVector3Array, vols: Array) -> PackedVector3Array:
	if vols.is_empty():
		return faces
	var out: PackedVector3Array = PackedVector3Array()
	for k in range(0, faces.size() - 2, 3):
		_tri_hors_volumes(faces[k], faces[k + 1], faces[k + 2], vols, out)
	return out


static func _tri_hors_volumes(a: Vector3, b: Vector3, c: Vector3, vols: Array, out: PackedVector3Array) -> void:
	var touche: bool = false
	for inv in vols:
		var la: Vector3 = (inv as Transform3D) * a
		var lb: Vector3 = (inv as Transform3D) * b
		var lc: Vector3 = (inv as Transform3D) * c
		var mini: Vector3 = la.min(lb).min(lc)
		var maxi: Vector3 = la.max(lb).max(lc)
		# (tout entier d'un même côté d'une face de la boîte : dehors)
		if mini.x > 1.0 or mini.y > 1.0 or mini.z > 1.0 or maxi.x < -1.0 or maxi.y < -1.0 or maxi.z < -1.0:
			continue
		# (trois sommets dans la boîte, convexe : dedans tout entier)
		if mini.x >= -1.0 and mini.y >= -1.0 and mini.z >= -1.0 and maxi.x <= 1.0 and maxi.y <= 1.0 and maxi.z <= 1.0:
			return
		touche = true
	if not touche:
		out.append_array([a, b, c])
		return
	if maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) <= COTE_BORD:
		var g: Vector3 = (a + b + c) / 3.0
		for inv in vols:
			var lg: Vector3 = ((inv as Transform3D) * g).abs()
			if lg.x <= 1.0 and lg.y <= 1.0 and lg.z <= 1.0:
				return
		out.append_array([a, b, c])
		return
	var ab: Vector3 = (a + b) * 0.5
	var bc: Vector3 = (b + c) * 0.5
	var ca: Vector3 = (c + a) * 0.5
	_tri_hors_volumes(a, ab, ca, vols, out)
	_tri_hors_volumes(ab, b, bc, vols, out)
	_tri_hors_volumes(ca, bc, c, vols, out)
	_tri_hors_volumes(ab, bc, ca, vols, out)


## Volume percé posé ou retiré après les collisions du relief : les formes qui touchent son emprise sont refaites, le
## sol au mètre l'est au prochain passage à pied (_sol_autour).
func _sur_volumes(rect: Rect2) -> void:
	_sol_centre = Vector2i(-1073741824, 0)
	for cle in _relief_cles.keys():
		if (_relief_cles[cle][1] as Rect2).intersects(rect):
			_refaire_relief(String(cle))


func _poser_relief(cle: String, info: Array, faces: PackedVector3Array, d_un_coup: bool) -> void:
	var rel_v: ReliefBuilder = _main.get("relief") if _main != null else null
	if rel_v != null:
		faces = hors_volumes(faces, rel_v.volumes_sans_sol())
	_relief_cles[cle] = info
	_relief_gen += 1
	var gen: int = _relief_gen
	var anciennes: Array = (_relief_formes[cle][1] as Array) if _relief_formes.has(cle) else []
	_relief_formes[cle] = [gen, []]
	var nv: int = RELIEF_MORCEAU * 3
	var k: int = 0
	var morceaux: Array = []
	while k < faces.size():
		morceaux.append(faces.slice(k, mini(k + nv, faces.size())))
		k += nv
	if d_un_coup:
		for m in morceaux:
			_forme_relief(m, cle, gen)
	elif not morceaux.is_empty():
		for i in range(morceaux.size() - 1, 0, -1):
			_taches.push_front(_forme_relief.bind(morceaux[i], cle, gen))
		_forme_relief(morceaux[0], cle, gen)
	for cs in anciennes:
		if is_instance_valid(cs):
			triangles -= ((cs as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces().size() / 3
			(cs as CollisionShape3D).queue_free()


## Sol affiché changé (fenêtre fine de la PWA, ReliefBuilder.sol_modifie) : les formes du relief qui le touchent sont
## refaites sur le nouveau sol. Sinon le sol de collision restait celui d'avant — jusqu'à 37 m sous la neige affichée
## au col au nord du Montet (retour d'essai du 21/11/2026 : à pied vers les gorges du Malpasset, le joueur « passe au
## travers » puis est téléporté ; sonde _sonde_malpasset_trous). Celles à moins de PROCHE m du joueur tout de suite,
## les autres par tâches, les plus proches d'abord.
const PROCHE: float = 120.0
## Plus grand écart entre deux sols affichés (fenêtre fine ou non) sous un joueur qui y était posé (m).
const SOL_MONTE_MAX: float = 40.0
## Joueurs reposés sur un sol monté (bancs).
var reposes: int = 0


func _sur_sol_modifie(rect: Rect2) -> void:
	var relief: ReliefBuilder = _main.get("relief") if _main != null else null
	if relief == null or (relief.fin != null and relief.fin.hd):
		return
	if _piece_tache >= 0 and _piece_en_cours.intersects(rect):
		_piece_perimee = true
	var sk: Node3D = _main.get("skieur") as Node3D
	var ici: Vector2 = Vector2(sk.global_position.x, sk.global_position.z) if sk != null else rect.get_center()
	var a_faire: Array = []
	for cle in _relief_cles:
		var r: Rect2 = _relief_cles[cle][1]
		if r.intersects(rect):
			var d: float = 0.0 if r.has_point(ici) else ici.distance_to(Vector2(clampf(ici.x, r.position.x, r.end.x),
				clampf(ici.y, r.position.y, r.end.y)))
			a_faire.append([d, cle])
	a_faire.sort_custom(func(a, b) -> bool: return float(a[0]) < float(b[0]))
	var plus_tard: Array = []
	for e in a_faire:
		if float(e[0]) < PROCHE:
			_refaire_relief(String(e[1]))
		else:
			plus_tard.append(String(e[1]))
	for i in range(plus_tard.size() - 1, -1, -1):
		_taches.push_front(_refaire_relief.bind(plus_tard[i]))
	# sol monté sous un joueur à pied, dehors : il était posé sur l'ancien, il se retrouvait dessous (1,5 m au col,
	# bench_col_malpasset_3d) et tombait jusqu'au rattrapage — reposé sur le nouveau
	var sj: SkieurJoueur = sk as SkieurJoueur
	if sj != null and sj.actif and not sj.chausse and sj.support == null and not sj.embarque \
			and rect.has_point(ici) and is_nan(float(relief.terrain_piece(ici.x, ici.y)[0])):
		var hs: float = relief.hauteur_sol(ici.x, ici.y)
		var y: float = sj.global_position.y
		if y < hs + 0.05 and y > hs - SOL_MONTE_MAX:
			sj.global_position.y = hs + 0.05
			sj.velocity.y = maxf(sj.velocity.y, 0.0)
			reposes += 1
	if not plus_tard.is_empty():
		if synchrone_sans_ecran and DisplayServer.get_name() == "headless":
			_avancer(1 << 62)
		else:
			set_process(true)


func _refaire_relief(cle: String) -> void:
	var relief: ReliefBuilder = _main.get("relief")
	var info: Array = _relief_cles.get(cle, [])
	if relief == null or info.is_empty():
		return
	var faces: PackedVector3Array = _faces_piece(relief, info[1]) if int(info[0]) == TERRAIN_PIECES \
		else _faces_grille(relief, info[1], int(info[0]))
	_poser_relief(cle, info, faces, true)
	refaits += 1


## Mailles de 2 m retirées parce que leur centre est dans un bâtiment, mais qui débordent du bâtiment : la part
## hors du bâtiment restait sans aucun sol, jusqu'à 1 m au pied des murs (triangles vides le long des murs en
## biais de la gare aval du téléphérique de la Grande Motte : chute sans fin du skieur, sonde de parcours du
## 16/11/2026). Ces mailles sont redécoupées en carreaux de 25 cm (le pas du masque des bâtiments), gardés quand leur centre est hors du bâtiment.
const SOUS_MAILLES: int = 8


func _bords_trous(relief: ReliefBuilder, rp: Rect2, pas: float, nx: int, nz: int, h: PackedFloat32Array,
		trou: PackedByteArray, faces: PackedVector3Array) -> void:
	var e: float = pas / SOUS_MAILLES
	for jj in range(nz):
		for ii in range(nx):
			var a: int = jj * (nx + 1) + ii
			var b: int = a + 1
			var c3: int = a + nx + 1
			var d: int = c3 + 1
			var nt: int = trou[a] + trou[b] + trou[c3] + trou[d]
			if nt == 0:
				continue
			var xa: float = rp.position.x + ii * pas
			var za: float = rp.position.y + jj * pas
			if not bool(relief.terrain_piece(xa + pas * 0.5, za + pas * 0.5)[1]):
				continue                     # maille gardée entière
			for sj in range(SOUS_MAILLES):
				for si in range(SOUS_MAILLES):
					var x0: float = xa + si * e
					var z0: float = za + sj * e
					# gardé dès qu'un coin ou le centre est hors du bâtiment : le masque (25 cm) n'est pas calé sur ces
					# carreaux, un carreau à moitié dehors pouvait avoir son centre dedans (fentes de 25 à 50 cm au pied
					# du hall de Val Claret, bench_sol_sans_trou) ; le mur du bâtiment arrête le skieur
					var dedans: bool = true
					for cq in [Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
						if not bool(relief.terrain_piece(x0 + e * cq.x, z0 + e * cq.y)[1]):
							dedans = false
							break
					if dedans:
						continue
					var u0: float = float(si) / SOUS_MAILLES
					var u1: float = float(si + 1) / SOUS_MAILLES
					var v0: float = float(sj) / SOUS_MAILLES
					var v1: float = float(sj + 1) / SOUS_MAILLES
					var y00: float = lerpf(lerpf(h[a], h[b], u0), lerpf(h[c3], h[d], u0), v0)
					var y10: float = lerpf(lerpf(h[a], h[b], u1), lerpf(h[c3], h[d], u1), v0)
					var y01: float = lerpf(lerpf(h[a], h[b], u0), lerpf(h[c3], h[d], u0), v1)
					var y11: float = lerpf(lerpf(h[a], h[b], u1), lerpf(h[c3], h[d], u1), v1)
					faces.append_array([Vector3(x0, y00, z0), Vector3(x0 + e, y10, z0), Vector3(x0, y01, z0 + e),
						Vector3(x0 + e, y10, z0), Vector3(x0 + e, y11, z0 + e), Vector3(x0, y01, z0 + e)])


const RELIEF_MORCEAU: int = 3000


func _forme_relief(faces: PackedVector3Array, cle: String = "", gen: int = -1) -> void:
	# (morceau d'une pose remplacée depuis : il ne vaut plus rien)
	if cle != "" and (not _relief_formes.has(cle) or int(_relief_formes[cle][0]) != gen):
		return
	var f: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	f.set_faces(faces)
	f.backface_collision = true
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Relief"
	cs.set_meta("relief", true)       # (le nom ne tient pas : Godot renomme les doublons ; lu par le skieur, sol_terrain)
	cs.shape = f
	_decor.add_child(cs)
	triangles += faces.size() / 3
	if cle != "":
		(_relief_formes[cle][1] as Array).append(cs)
