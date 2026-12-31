class_name DecorPC
extends Node3D
## Décors détaillés du PC (point 42 de la feuille de route : « routes, barrage du Chevril, bâtiments 3D des villes,
## selon les perfs ») : bâtiments, routes et barrages de l'IGN BD TOPO (tools_decor.py → data/decor/decor.bin,
## Licence Ouverte Etalab 2.0), posés sur le relief, par carrés de CARRE m (une surface par matière et par carré,
## portée de vue réglée). Chalets : soubassement de pierre, murs de mélèze, fenêtres, toit à deux pans enneigé ;
## immeubles et hôtels : crépi, bandeaux de fenêtres à chaque étage, toit plat ou à deux pans ; routes déneigées ;
## barrage du Chevril en béton, parapet sur la crête. Pas dans la PWA (fichier hors du paquet web).

const BatimentsReleves = preload("res://scripts/batiments_releves.gd")
const Eglises = preload("res://scripts/eglises.gd")
const RoutesDecor = preload("res://scripts/routes_decor.gd")
const FICHIER: String = "res://data/station/decor.bin"
## Côté des carrés de bâtiments. Page web : aucun fil de calcul, un carré se construit dans une image — petits, un par image.
static func cote_carre() -> float:
	return 120.0 if OS.has_feature("web") else CARRE


const CARRE: float = 600.0
const PORTEE_BATI: float = 2600.0
const PORTEE_ROUTES: float = 1600.0
const H_ETAGE: float = 2.9

var relief: ReliefBuilder = null
var pret: bool = false
var _n_tri: int = 0
var _n_surf: int = 0
var _mats: Dictionary = {}


static func disponible() -> bool:
	return decor_complet() or BatimentsReleves.disponible() or Eglises.disponible()


## Bâtiments de la carte, routes et barrages (decor.bin) : pas dans la page web, qui n'a que les bâtiments relevés.
static func decor_complet() -> bool:
	return not OS.has_feature("web") and FileAccess.file_exists(DonneesStation.chemin("decor.bin", FICHIER))


func _mat(nom: String) -> Material:
	if not _mats.has(nom):
		match nom:
			"f_bois", "f_vert", "f_pierre", "f_crepi", "f_neige", "f_poutre", "f_lauze", "f_gris", "f_vitre", "bord_neige":
				# façades procédurales (facade.gdshader) : [genre, teinte claire, teinte sombre] ; bois et enduit :
				# blancs, teintés par la couleur des sommets (_teintes)
				var fp: Array = {"f_bois": [0, Color.WHITE, Color(0.80, 0.77, 0.75)], "f_vert": [1, Color.WHITE, Color(0.80, 0.77, 0.75)],
					"f_pierre": [2, Color(0.56, 0.53, 0.48), Color(0.36, 0.34, 0.32)], "f_crepi": [3, Color.WHITE, Color.WHITE],
					"f_neige": [4, Color.WHITE, Color.WHITE], "f_poutre": [5, Color(0.30, 0.17, 0.09), Color(0.20, 0.11, 0.06)],
					"f_lauze": [6, Color(0.40, 0.39, 0.38), Color(0.24, 0.24, 0.25)], "f_gris": [3, Color(0.60, 0.58, 0.54), Color(0.5, 0.5, 0.5)],
					"f_vitre": [7, Color.WHITE, Color.WHITE], "bord_neige": [4, Color.WHITE, Color.WHITE]}[nom]
				var sm := ShaderMaterial.new()
				sm.shader = load("res://scripts/facade.gdshader")
				sm.set_shader_parameter("genre", fp[0])
				sm.resource_name = "facade_vitre" if fp[0] == 7 else "facade"
				sm.set_shader_parameter("teinte", fp[1])
				sm.set_shader_parameter("teinte2", fp[2])
				_mats[nom] = sm
			"f_mur":
				# murs, toits et boiseries des bâtiments en une seule surface par carré : le genre et la teinte
				# viennent des sommets (_st)
				var su := ShaderMaterial.new()
				su.shader = load("res://scripts/facade.gdshader")
				su.set_shader_parameter("genre", -1)
				su.resource_name = "facade_mur"
				_mats[nom] = su
			"f_halo":
				var mh := ShaderMaterial.new()
				mh.shader = load("res://scripts/halo_village.gdshader")
				_mats[nom] = mh
			"f_guirlande":
				var mg := ShaderMaterial.new()
				mg.shader = load("res://scripts/guirlande.gdshader")
				_mats[nom] = mg
			"route":
				_mats[nom] = _matiere_route()
			"bord_neige":
				var m2 := StandardMaterial3D.new()
				m2.albedo_color = Color(0.93, 0.94, 0.97)
				m2.roughness = 0.9
				_mats[nom] = m2
			_:
				_mats[nom] = RemonteeKit.mat(nom)
	return _mats[nom]


## Chaussées et bourrelets : la neige du terrain, avec ses réglages (hiver, photo, ombres portées), et l'enrobé par-dessus.
func _matiere_route() -> Material:
	var m: ShaderMaterial = relief._shader(RoutesDecor.code(ReliefBuilder.SHADER_TERRAIN))
	m.resource_name = "route"
	m.set_shader_parameter("ortho", relief._tex_ortho)
	m.set_shader_parameter("bloc", Vector4(ReliefDonnees.X_OUEST, ReliefDonnees.Z_NORD, ReliefDonnees.X_EST, ReliefDonnees.Z_SUD))
	relief._hiver_mat(m, true)
	return m


func construire(r: ReliefBuilder) -> void:
	relief = r
	releves = BatimentsReleves.new()
	releves.lire(BatimentsReleves.octets())
	# églises et chapelles modelées (eglises.json) : leur propre nœud ; le bâtiment de la carte à leur place est écarté
	eglises = Eglises.new()
	eglises.lire(Eglises.octets())
	add_child(eglises)
	eglises.construire(_sol)
	var f: FileAccess = FileAccess.open(DonneesStation.chemin("decor.bin", FICHIER), FileAccess.READ) if decor_complet() else null
	if f == null:
		if not releves.batiments.is_empty():
			_t_debut = Time.get_ticks_msec()
			_relever_gares()
			for b in releves.batiments:          # (rangés par carré, posés sur le sol quand le carré arrive à portée)
				var kb: Vector2i = Vector2i(((b["c"] as Vector2) / cote_carre()).floor())
				if not _carres_tous.has(kb):
					_carres_tous[kb] = []
				(_carres_tous[kb] as Array).append(b)
			_n_carres = _carres_tous.size()
			_t_lecture = maxi(1, Time.get_ticks_msec() - _t_debut)
			_routes_faites = true
			routes_pretes = true
			_lus = true
		elif not eglises.eglises.is_empty():      # (que des églises : rien d'autre à attendre)
			_routes_faites = true
			routes_pretes = true
			_lus = true
		return
	var tete: PackedByteArray = f.get_buffer(20)
	if tete.slice(0, 4).get_string_from_ascii() != "PNDC":
		return
	var nb: int = tete.decode_u32(8)
	var nr: int = tete.decode_u32(12)
	var nba: int = tete.decode_u32(16)
	var carres: Dictionary = {}           # Vector2i → {matière → SurfaceTool}
	var t0: int = Time.get_ticks_msec()
	var t_debut: int = t0
	_t_debut = t0
	var n_ecartes: int = 0
	_relever_gares()
	_relever_lieux()
	# contours et tri des bâtiments sur les gares : hors du fil principal (_trier_batiments) ; ici, ce qui lit le relief
	var debut_bati: int = f.get_position()
	var octets: PackedByteArray = f.get_buffer(f.get_length() - debut_bati)
	var offs: PackedInt32Array = offsets_batiments(octets, nb)
	f.seek(debut_bati + (offs[nb] if nb > 0 else 0))
	var tries: Array = await _trier_en_fond(octets, offs)
	t0 = Time.get_ticks_msec()
	for e in tries:
		if e == null:
			n_ecartes += 1
			continue
		var pts: PackedVector2Array = e[0]
		var style: int = e[1]
		var hm: float = e[2]
		var ht: float = e[3]
		var c: Vector2 = e[4]
		if _double_edifice(pts, c, hm, ht):
			n_ecartes += 1
			continue
		var sols: PackedFloat32Array = PackedFloat32Array()
		sols.resize(pts.size())
		var ys: Vector2 = Vector2(INF, -INF)
		for ip in range(pts.size()):
			sols[ip] = _sol(pts[ip])
			ys = Vector2(minf(ys.x, sols[ip]), maxf(ys.y, sols[ip]))
		if not sur_edifices.is_empty() and sur_edifices.back()[0] == c and float(sur_edifices.back()[4]) - float(sur_edifices.back()[3]) > 3.0:
			# (sur un rocher modelé, relevé au laser avec ce qu'il porte : la hauteur de la carte, comptée depuis le pied de la
			# paroi, faisait une tour de 27 m d'une construction dont la terrasse affleure, à 3 785 m, en haut du rocher)
			hm = 0.0
			ht = -1.0                    # (toit plat)
			ys.y -= 2.0                  # toit plat 0,5 m au-dessus du plus haut point du rocher sous elle
			sur_edifices.back()[2] = ys.y + 2.6 - float(sur_edifices.back()[4])
		# (les murs et les toits se calculent hors du fil principal, carré par carré, les plus proches d'abord —
		# _process ; ici, seulement ce qui lit le relief et les lignes)
		var kc: Vector2i = Vector2i(floori(c.x / CARRE), floori(c.y / CARRE))
		if not _bati_a_faire.has(kc):
			_bati_a_faire[kc] = []
		(_bati_a_faire[kc] as Array).append([pts, style, hm, ht, ys.x, ys.y, sols])
		var cd: Vector2i = Vector2i(floori(c.x / CASE_DET), floori(c.y / CASE_DET))
		if not _cases_det.has(cd):
			_cases_det[cd] = []
		(_cases_det[cd] as Array).append([pts, style, hm, ht, ys.x, ys.y, sols])
		if Time.get_ticks_msec() - t0 > tranche_ms:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	await _poser_releves()
	_n_bati = nb - n_ecartes + _n_releves
	_n_ecartes = n_ecartes
	_n_carres = _bati_a_faire.size()
	_t_lecture = Time.get_ticks_msec() - t_debut
	_lus = true
	var a_tracer: Array = []
	var contours: Array = []
	for b in releves.batiments:
		for co in b["corps"]:
			contours.append(co["pts"])
	contours.append_array(relief.contours_garages())      # (talus des gares enterrées : enneigés)
	_tache_abords = relief.calculer_abords(contours)
	for i2 in range(nr):
		var h2: PackedByteArray = f.get_buffer(4)
		var n2: int = h2.decode_u16(0)
		var larg: float = float(h2[2]) * 0.2
		var pts2: PackedVector2Array = _suite(f, n2)
		var prep: Array = _route_preparer(pts2, larg, int(h2[3]))
		if not prep.is_empty():
			a_tracer.append(prep)
		# (routes hors du domaine skiable seulement ; sur les pistes et en altitude, elles sont sous la neige — 02/12/2026)
		if Time.get_ticks_msec() - t0 > tranche_ms:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	for i3 in range(nba):
		var n3: int = f.get_buffer(1)[0]
		var pts3: PackedVector2Array = _suite(f, n3)
		_barrage(_sts(carres, _centre(pts3)), pts3)
	_poser(carres, "Barrage", PORTEE_BATI)
	_n_barrages = nba
	_t_routes = Time.get_ticks_msec() - t_debut
	routes_lues = a_tracer
	routes_pretes = true
	_routes = RoutesDecor.new()
	_routes_tache = WorkerThreadPool.add_task(_routes.preparer.bind(a_tracer, _entrees, CARRE))


## Bâtiments relevés (BatimentsReleves) : posés sur le sol affiché et rangés, corps par corps, avec ceux de la carte.
## Une entrée porte en plus le bâtiment et le numéro du corps.
var releves: BatimentsReleves = null
var eglises: Eglises = null
var _n_releves: int = 0
var _n_lampes: int = 0
var _lampes_case: Dictionary = {}
var _murs_case: Dictionary = {}                # case de CASE_MUR m → contours relevés qui la touchent, à 1,5 m près
const CASE_MUR: float = 16.0
var _n_releves_ecartes: int = 0
var _releves_ecartes: Array = []


func _poser_releves(liste: Array = releves.batiments, carre: Variant = null) -> void:
	var t0: int = Time.get_ticks_msec()
	var retires: Array = []
	for b in liste:
		b["gare"] = _releve_sur_gare(b)
		if b["gare"]:
			retires.append(b)
		if Time.get_ticks_msec() - t0 > tranche_ms:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	for b in liste:
		if eglises != null and eglises.couvre(b["c"]):      # (notre église à sa place ; sans elle, la sienne reste)
			continue
		if b["gare"]:
			_n_releves_ecartes += 1
			_releves_ecartes.append(Vector2i(b["c"]))
			continue
		_n_releves += 1
		for br in retires:
			if (b["c"] as Vector2).distance_squared_to(br["c"]) < 22500.0:
				BatimentsReleves.rouvrir(b, br)
		BatimentsReleves.poser(b, _sol)
		if b.has("entree"):
			_entrees.append(b["entree"])
		for j in range((b["corps"] as Array).size()):
			var co: Dictionary = b["corps"][j]
			var pts: PackedVector2Array = co["pts"]
			var c: Vector2 = _centre(pts)
			_ranger_mur(pts)
			var ys: Vector2 = Vector2(INF, -INF)
			for y in (co["sols"] as PackedFloat32Array):
				ys = Vector2(minf(ys.x, y), maxf(ys.y, y))
			var e: Array = [pts, int(b["style"]), maxf(BatimentsReleves.toit_en(b, co, c) - ys.y, 1.0), 0.0, ys.x, ys.y, co["sols"], b, j]
			for g in [[_bati_a_faire, cote_carre()], [_cases_det, CASE_DET]]:
				var k: Vector2i = Vector2i(floori(c.x / float(g[1])), floori(c.y / float(g[1])))
				if carre != null and is_same(g[0], _bati_a_faire):
					(_carres_prets[carre] as Array).append(e)
					continue          # (page web : le carré entier est rangé d'un coup, une fois tous ses murs connus)
				if not (g[0] as Dictionary).has(k):
					g[0][k] = []
				(g[0][k] as Array).append(e)
		if Time.get_ticks_msec() - t0 > tranche_ms:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	# (voisins cherchés par case de R_RECALER m : tout le village relu pour chaque maison coûtait des secondes aux 3 Vallées)
	var par_lieu: Dictionary = {}
	for b in liste:
		if b.has("y"):
			var kv: Vector2i = Vector2i(((b["c"] as Vector2) / R_RECALER).floor())
			if not par_lieu.has(kv):
				par_lieu[kv] = []
			(par_lieu[kv] as Array).append(b)
	for b in liste:
		if not b.has("y"):
			continue
		var pres: bool = false
		for pg in _gares_pres(b["c"]):
			pres = pres or (b["c"] as Vector2).distance_squared_to(pg) < R_RECALER * R_RECALER
		if pres:
			var autour: Array = []
			var k1: Vector2i = Vector2i(((b["c"] as Vector2) / R_RECALER).floor())
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					for b2 in par_lieu.get(k1 + Vector2i(dx, dz), []):
						if (b2["c"] as Vector2).distance_squared_to(b["c"]) < R_RECALER * R_RECALER:
							autour.append(b2)
			BatimentsReleves.recaler(b, autour)
		if Time.get_ticks_msec() - t0 > tranche_ms:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	# lampadaires, une fois tous les murs connus : un pour deux entrées proches (16 m)
	var lampes: Array = []
	var par_case: Dictionary = _lampes_case    # case de 16 m → lampes
	var libre: Callable = func(p: Vector2) -> bool:
		var kl: Vector2i = Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for q in par_case.get(kl + Vector2i(dx, dz), []):
					if p.distance_squared_to(q) < 256.0:
						return false
		for mur in _murs_case.get(Vector2i(floori(p.x / CASE_MUR), floori(p.y / CASE_MUR)), []):
			if _pres_contour(p, mur, 1.5):
				return false
		return not _pres_gare_case(p) and not (sur_piste.is_valid() and bool(sur_piste.call(p)))
	for b in liste:
		if b.has("y") and BatimentsReleves.eclairer(b, _sol, libre):
			var pl: Vector2 = b["mat"][0]
			var kp: Vector2i = Vector2i(floori(pl.x / 16.0), floori(pl.y / 16.0))
			lampes.append(pl)
			par_case[kp] = par_case.get(kp, []) + [pl]
		if Time.get_ticks_msec() - t0 > tranche_ms:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	_n_lampes += lampes.size()


## Range un contour relevé dans les cases qu'il touche, 1,5 m autour compris.
func _ranger_mur(pts: PackedVector2Array) -> void:
	var mi: Vector2 = Vector2(INF, INF)
	var ma: Vector2 = Vector2(-INF, -INF)
	for p in pts:
		mi = mi.min(p)
		ma = ma.max(p)
	var k0: Vector2i = Vector2i(((mi - Vector2(1.5, 1.5)) / CASE_MUR).floor())
	var k1: Vector2i = Vector2i(((ma + Vector2(1.5, 1.5)) / CASE_MUR).floor())
	for kx in range(k0.x, k1.x + 1):
		for kz in range(k0.y, k1.y + 1):
			var k: Vector2i = Vector2i(kx, kz)
			if not _murs_case.has(k):
				_murs_case[k] = []
			(_murs_case[k] as Array).append(pts)


static func _pres_contour(p: Vector2, pts: PackedVector2Array, r: float) -> bool:
	if Geometry2D.is_point_in_polygon(p, pts):
		return true
	for i in range(pts.size()):
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])) < r * r:
			return true
	return false


## Vrai si ce bâtiment est la gare réelle d'une de nos remontées (déjà dessinée) : plus du tiers de son emprise sur la gare,
## ou un corps de bâtiment dessiné avec elle. Ailleurs, un bâtiment relevé est à sa vraie place : il reste, même tout près.
func _releve_sur_gare(b: Dictionary) -> bool:
	var dessus: float = 0.0
	var tout: float = 0.0
	for co in b["corps"]:
		var pts: PackedVector2Array = co["pts"]
		var c: Vector2 = _centre(pts)
		var s: float = 0.0
		for i in range(pts.size()):
			s += pts[i].cross(pts[(i + 1) % pts.size()]) * 0.5
		s = absf(s)
		tout += s
		for pa in _proches(c)[1]:
			if c.distance_to(pa[0]) < 150.0 and not Geometry2D.intersect_polygons(pts, pa).is_empty():
				return true
		if _pres_gare_case(c):
			dessus += s
		else:
			for p in pts:
				if _pres_gare_case(p):
					dessus += 0.5 * s
					break
	return dessus > 0.33 * tout


const DEMI_GARE: float = 11.0                  # m, demi-largeur d'une gare dessinée — ESTIMÉ


func _pres_gare(q: Vector2, parmi: Array = _emprises) -> bool:
	for e in parmi:
		if q.distance_to(e[3]) > float(e[4]):
			continue
		var inv: Transform3D = e[0]
		var l: Vector3 = inv * Vector3(q.x, inv.origin.y, q.y)
		var lgare: float = float(e[2]) + 6.0
		if absf(l.x) < DEMI_GARE and ((-l.z > -lgare and -l.z < 8.0) or (-l.z > float(e[1]) - 8.0 and -l.z < float(e[1]) + lgare)):
			return true
	return false


## Gares et ailes à regarder dans une case de CASE_PRES m : [emprises, ailes] (fil principal seulement ; même réponse que
## _pres_gare, qui relisait les 160 remontées des 3 Vallées pour chaque coin de chaque maison, 29/12/2026).
const CASE_PRES: float = 32.0
var _cases_pres: Dictionary = {}


func _proches(q: Vector2) -> Array:
	var k: Vector2i = Vector2i(floori(q.x / CASE_PRES), floori(q.y / CASE_PRES))
	if _cases_pres.has(k):
		return _cases_pres[k]
	var c: Vector2 = (Vector2(k) + Vector2(0.5, 0.5)) * CASE_PRES
	var r: float = CASE_PRES * 0.75            # (demi-diagonale : 0,71)
	var gares: Array = []
	for e in _emprises:
		if c.distance_to(e[3]) > float(e[4]) + r:
			continue
		var inv: Transform3D = e[0]
		var l: Vector3 = inv * Vector3(c.x, inv.origin.y, c.y)
		var lgare: float = float(e[2]) + 6.0
		if absf(l.x) < DEMI_GARE + r and ((-l.z > -lgare - r and -l.z < 8.0 + r) or (-l.z > float(e[1]) - 8.0 - r and -l.z < float(e[1]) + lgare + r)):
			gares.append(e)
	var ailes: Array = []
	for pa in _ailes_gares:
		if c.distance_to(pa[0]) < 150.0 + r:
			ailes.append(pa)
	_cases_pres[k] = [gares, ailes]
	return _cases_pres[k]


func _pres_gare_case(q: Vector2) -> bool:
	return _pres_gare(q, _proches(q)[0])


## (fil de travail) Un élément des listes _bati_a_faire et _cases_det.
func _element(d: Dictionary, e: Array) -> void:
	if e.size() > 8:
		BatimentsReleves.corps(self, d, e[7], e[8], OS.has_feature("web"))
	else:
		_batiment(d, e[0], e[1], e[2], e[3], e[4], e[5], e[6])


## Routes dessinées, telles que _route_preparer les rend ([points, profil en long, gardés, largeur]) : les passages à
## niveau des trains (Cimes) se posent à leurs croisements avec la voie. `routes_pretes` : toutes lues.
var routes_lues: Array = []
var routes_pretes: bool = false
## Réseau dessiné (RoutesDecor) : préparé d'un coup dans un fil, puis carré par carré, à portée de vue seulement. Tout calculer
## au chargement coûtait 15 s de calcul et 5 millions de triangles gardés dans une grande vallée (29/12/2026).
var _routes: RoutesDecor = null
var _entrees: Array = []                       # portes des bâtiments relevés : [pied, direction vers la rue]
var _tache_abords: int = -1                    # neige au pied des bâtiments (ReliefBuilder.calculer_abords)
var _routes_tache: int = -1                    # préparation du réseau
var _routes_taches: Array = []                 # [identifiant, carré, boîte, triangles]
var _routes_posees: Dictionary = {}            # carré → instance, ou null (en cours, ou vide)
var _routes_lecture: Array = []                # [carré, points à lire, clés, rang atteint, hauteurs lues]
var _t_routes_vue: float = 0.0
const MARGE_ROUTES: float = 500.0              # carré gardé jusque-là au-delà de la portée


func _avancer_routes(delta: float) -> void:
	if _routes == null:
		return
	if _routes_tache >= 0:
		if not WorkerThreadPool.is_task_completed(_routes_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_routes_tache)
		_routes_tache = -1
	var t0: int = Time.get_ticks_usec()
	for i in range(_routes_taches.size() - 1, -1, -1):
		var t: Array = _routes_taches[i]
		if not WorkerThreadPool.is_task_completed(int(t[0])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(t[0]))
		_routes_taches.remove_at(i)
		if _routes_posees.has(t[1]):
			var avant: int = get_child_count()
			_poser_cuit("Routes", t[1], (t[2] as Array)[0], PORTEE_ROUTES)
			if get_child_count() > avant:
				_routes_posees[t[1]] = get_child(avant)
		if Time.get_ticks_usec() - t0 > tranche_ms * 500:
			return
	if not _routes_lecture.is_empty():
		# sol sous les bords, lu par tranches (fil principal)
		var cles: Array = _routes_lecture[2]
		while int(_routes_lecture[3]) < cles.size():
			var cle: int = cles[_routes_lecture[3]]
			var q: Array = _routes_lecture[1][cle]
			_routes_lecture[4][cle] = [_sol(q[0]), _sol(q[1])]
			_routes_lecture[3] += 1
			if int(_routes_lecture[3]) % 16 == 0 and Time.get_ticks_usec() - t0 > tranche_ms * 500:
				return
		var boite: Array = [null]
		_routes_taches.append([WorkerThreadPool.add_task(_routes.calculer.bind(_routes_lecture[0], _routes_lecture[4], boite)), _routes_lecture[0], boite])
		_routes_lecture = []
	if _routes_taches.size() >= taches_bati():
		return
	_t_routes_vue -= delta
	if _routes_faites and _t_routes_vue > 0.0:
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var c: Vector2 = Vector2(cam.global_position.x, cam.global_position.z) if cam != null else Vector2.ZERO
	for k in _routes_posees.keys():
		if _routes_posees[k] != null and _dist_carre(k, c) > PORTEE_ROUTES + MARGE_ROUTES:
			(_routes_posees[k] as Node).queue_free()
			_routes_posees.erase(k)
	var best: float = PORTEE_ROUTES + 150.0
	var choix: Variant = null
	var kc: Vector2i = Vector2i((c / CARRE).floor())
	var n: int = int(ceil(best / CARRE)) + 1
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var k2: Vector2i = kc + Vector2i(dx, dz)
			if _routes.carres.has(k2) and not _routes_posees.has(k2):
				var dk: float = _dist_carre(k2, c)
				if dk < best:
					best = dk
					choix = k2
	if choix != null:
		_routes_posees[choix] = null
		var lire: Dictionary = _routes.points_a_lire(choix)
		_routes_lecture = [choix, lire, lire.keys(), 0, {}]
		return
	_t_routes_vue = 0.5
	if not _routes_faites and _routes_taches.is_empty():
		_routes_faites = true
		_t_fin_routes = Time.get_ticks_msec()
		_finir()


## De la caméra au centre du carré (comme la portée de vue de son instance).
static func _dist_carre(k: Vector2i, c: Vector2) -> float:
	return ((Vector2(k) + Vector2(0.5, 0.5)) * CARRE).distance_to(c)


## Bâtiments de base, hors du fil principal (08/12/2026) : ils étaient calculés sur le fil principal, 4 ms par image,
## et posés tous ensemble à la fin — dans une vallée de 18 000 bâtiments, une minute à 4 ms de moins par image, sans
## un seul bâtiment à l'écran. Ici : un carré de CARRE m par tâche, TACHES_BATI à la fois, le plus proche de la caméra
## d'abord, posé dès qu'il est prêt (un par image). Autant de tâches que de cœurs libres (16/12/2026 : 3 avant ;
## chaque carré est calculé seul, le même quel que soit le nombre de tâches), --decor-fils=N les impose.
## Trois au plus depuis le 28/12/2026 : au-delà les fils se gênent et ralentissent aussi le fil principal (vallée de
## Chamonix, 24 fils, décor en 12 et 14 s à trois tâches, 16 à quatre, 22 à six ou huit).
const TACHES_BATI_MAX: int = 3
static var taches_bati_imposees: int = -1


static func taches_bati() -> int:
	if taches_bati_imposees > 0:
		return taches_bati_imposees
	for mot in OS.get_cmdline_user_args():
		if mot.begins_with("--decor-fils="):
			return maxi(1, int(mot.trim_prefix("--decor-fils=")))
	return clampi(OS.get_processor_count() - 1, 1, TACHES_BATI_MAX)


var _bati_a_faire: Dictionary = {}             # Vector2i → [[contour, style, hm, ht, y_min, y_max], …]
var _bati_taches: Array = []                   # [identifiant de tâche, carré, [résultat]]
var _lus: bool = false
var _routes_faites: bool = false
var _n_bati: int = 0
var _n_ecartes: int = 0
var _n_carres: int = 0
var _n_barrages: int = 0
var _t_lecture: int = 0
var _t_routes: int = 0
var _t_debut_bati: int = 0
var _t_fin_bati: int = 0
var _t_fin_routes: int = 0
var _t_debut: int = 0


## Carrés prêts posés dans la même image tant que la pose a pris moins d'une demi-tranche (au moins un) : un seul par image
## laissait 733 carrés des 3 Vallées attendre leur tour 12 s à 60 images par seconde, les tâches déjà finies.
## (la moitié de la tranche : 2 ms en jeu)
## Part du fil principal prise à chaque image, en ms. L'écran de chargement (porte.gd, _tranche_ecran) l'élargit selon
## la durée des images : le décor, à 4 ms par image derrière un écran opaque, attendait surtout les images (28/12/2026).
const TRANCHE_MS: int = 4
var tranche_ms: int = TRANCHE_MS


## Page web et petites machines (sans decor.bin) : seuls les carrés à portée de vue sont construits, ceux que l'on quitte sont
## libérés. Avec tous les villages d'un grand domaine, tout garder prendrait des centaines de mégaoctets.
const MARGE_PROCHE: float = 250.0
const MARGE_LOIN: float = 900.0
var _carres_tous: Dictionary = {}
var _carres_poses: Dictionary = {}             # carré → instance (null : en cours, ou vide)
var _carres_prets: Dictionary = {}             # carré → murs posés sur le sol
var _carres_a_poser: Dictionary = {}           # carré à portée, pas encore posé → distance
var _pose_en_cours: bool = false
var _t_proches: float = 0.0


func _carres_proches() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var q: Vector2 = Vector2(cam.global_position.x, cam.global_position.z)
	for k in _carres_tous:
		var dk: float = ((Vector2(k) + Vector2(0.5, 0.5)) * cote_carre()).distance_to(q)
		if dk < PORTEE_BATI + MARGE_PROCHE and not _carres_poses.has(k):
			_carres_poses[k] = null
			if _carres_prets.has(k):
				_bati_a_faire[k] = _carres_prets[k]
			else:
				_carres_a_poser[k] = dk
		elif _carres_a_poser.has(k):
			_carres_a_poser[k] = dk
		elif dk > PORTEE_BATI + MARGE_LOIN and _carres_poses.has(k) and (_bati_a_faire.has(k) or _carres_poses[k] != null):
			if _carres_poses[k] != null:
				(_carres_poses[k] as Node).queue_free()
			_bati_a_faire.erase(k)
			_carres_poses.erase(k)


## Pose sur le sol, du plus proche au plus lointain, les bâtiments des carrés arrivés à portée : poser d'avance tous ceux
## d'un grand domaine prenait des minutes à 4 ms par image sur une petite machine.
func _poser_carres_proches() -> void:
	_pose_en_cours = true
	while not _carres_a_poser.is_empty():
		var k: Variant = null
		for kk in _carres_a_poser:
			if k == null or float(_carres_a_poser[kk]) < float(_carres_a_poser[k]):
				k = kk
		_carres_prets[k] = []
		await _poser_releves(_carres_tous[k], k)
		_carres_a_poser.erase(k)
		_bati_a_faire[k] = _carres_prets[k]
	_pose_en_cours = false


func _avancer_bati() -> void:
	var t_pose: int = Time.get_ticks_usec()
	for i in range(_bati_taches.size() - 1, -1, -1):
		var t: Array = _bati_taches[i]
		if Time.get_ticks_usec() - t_pose > tranche_ms * 500 or not WorkerThreadPool.is_task_completed(int(t[0])):
			continue
		WorkerThreadPool.wait_for_task_completion(int(t[0]))
		_bati_taches.remove_at(i)
		_poser_cuit("Bati", t[1], (t[2] as Array)[0], PORTEE_BATI)
	if _bati_a_faire.is_empty():
		if _bati_taches.is_empty():
			if _t_fin_bati == 0:
				_t_fin_bati = Time.get_ticks_msec()
			_finir()
		return
	if _t_debut_bati == 0:
		_t_debut_bati = Time.get_ticks_msec()
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var q: Vector2 = Vector2(cam.global_position.x, cam.global_position.z) if cam != null else Vector2.ZERO
	while _bati_taches.size() < (1 if OS.has_feature("web") else taches_bati()) and not _bati_a_faire.is_empty():
		var best: float = INF
		var choix: Vector2i = Vector2i.ZERO
		for k in _bati_a_faire:
			var dk: float = ((Vector2(k) + Vector2(0.5, 0.5)) * cote_carre()).distance_squared_to(q)
			if dk < best:
				best = dk
				choix = k
		var boite: Array = [null]
		_bati_taches.append([WorkerThreadPool.add_task(_calculer_carre.bind(choix, _bati_a_faire[choix], boite)), choix, boite])
		_bati_a_faire.erase(choix)


## (fil de travail) Un carré de bâtiments : tableaux de chaque matière, sommets relatifs au centre du carré.
func _calculer_carre(k: Vector2i, liste: Array, boite: Array) -> void:
	var d: Dictionary = {}
	for e in liste:
		_element(d, e)
	boite[0] = _cuire(k, d)


## Tableaux d'un carré [centre, [[matière, tableaux], …]] : sommets relatifs au centre du carré (la portée de vue se
## mesure depuis l'origine de l'instance).
func _cuire(k: Vector2i, surfaces: Dictionary) -> Array:
	var c: Vector3 = Vector3((float(k.x) + 0.5) * cote_carre(), 0.0, (float(k.y) + 0.5) * cote_carre())
	var y_moy: float = 0.0
	var out: Array = []
	for m in surfaces:
		if String(m).begins_with("#"):
			continue
		var st: SurfaceTool = surfaces[m]
		st.index()
		var arr: Array = st.commit_to_arrays()
		if arr[Mesh.ARRAY_VERTEX] == null:
			continue
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if vs.is_empty():
			continue
		if y_moy == 0.0:
			y_moy = vs[0].y
			c.y = y_moy
		for iv in range(vs.size()):
			vs[iv] -= c
		arr[Mesh.ARRAY_VERTEX] = vs
		out.append([String(m), arr])
	return [c, out]


func _poser_cuit(nom: String, k: Vector2i, cuit: Array, portee: float) -> void:
	var am := ArrayMesh.new()
	for e in cuit[1]:
		var arr: Array = e[1]
		_n_tri += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, _mat(String(e[0])))
	if am.get_surface_count() == 0:
		return
	_n_surf += am.get_surface_count()
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d_%d" % [nom, k.x, k.y]
	mi.mesh = am
	mi.layers = 1 | Cabin.LAYER_VOIE          # (le soleil n'éclaire que cette couche)
	mi.position = cuit[0]
	mi.visibility_range_end = portee
	mi.visibility_range_end_margin = 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if nom == "Bati" and _essai_mode != 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = not (nom == "Bati" and _essai_mode == 2)
	add_child(mi)
	if nom == "Bati" and _carres_poses.has(k):
		_carres_poses[k] = mi


func _finir() -> void:
	if pret or not _routes_faites or not _carres_a_poser.is_empty() or not _bati_a_faire.is_empty() or not _bati_taches.is_empty():
		return
	pret = true
	print("[Decor] triangles de base : %d en %d surfaces ; toits plats %d, à deux pans %d, à un pan %d" % [_n_tri, _n_surf, _n_formes[0], _n_formes[1], _n_formes[2]])
	print("[Decor] %d bâtiments (%d écartés : gares et lignes), %d barrages, %d carrés" % [_n_bati, _n_ecartes, _n_barrages, _n_carres])
	if releves != null and not releves.batiments.is_empty():
		print("[Decor] bâtiments relevés : %d posés, %d lampadaires, %d écartés (gares) : %s" % [_n_releves, _n_lampes, _n_releves_ecartes, _releves_ecartes.slice(0, 40)])
	print("[Decor] lecture %d ms, routes préparées à %d ms, bâtiments posés en %d ms, routes posées à %d ms, fin à %d ms" % [
		_t_lecture, _t_routes, _t_fin_bati - _t_debut_bati, _t_fin_routes - _t_debut, Time.get_ticks_msec() - _t_debut])


## Emprises de nos gares et couloirs des lignes [repère inverse, longueur, demi-largeur, longueur de gare] : la BD TOPO
## contient les gares réelles, qui se posaient sur les nôtres (retour d'essai PC/PWA du 02/12/2026).
var lignes: Array = []
var _emprises: Array = []
const MARGE_GARE: float = 22.0
## Rien à moins de R_GARE m d'un départ ou d'une arrivée (nos cabanes et nos gares y sont dessinées), ni des entrées du
## funiculaire ; pas de route à moins de R_ROUTE_GARE m (02/12/2026).
const R_GARE: float = 60.0
const R_ROUTE_GARE: float = 220.0
var points_gares: PackedVector2Array = PackedVector2Array()
const COULOIR: float = 7.0
const R_RECALER: float = 180.0              # autour d'une gare : murs recalés sur le toit réel du voisin


## Cases (R_ROUTE_GARE m) à portée d'un point de gare, et les points de chacune : la plupart des bâtiments et des
## routes d'une vallée sont loin de toute gare, et n'ont pas à être comparés à chacune (08/12/2026).
const _AUCUNE: Array = []
var _cases_gares: Dictionary = {}              # Vector2i → [Vector2, …]


func _gares_pres(p: Vector2) -> Array:
	return _cases_gares.get(Vector2i(floori(p.x / R_ROUTE_GARE), floori(p.y / R_ROUTE_GARE)), _AUCUNE)


func _relever_gares() -> void:
	_emprises.clear()
	_ailes_gares.clear()
	_cases_pres.clear()
	for lg0 in lignes:
		if is_instance_valid(lg0):
			var xg: Transform3D = (lg0 as Node3D).global_transform
			var Lg: float = lg0.longueur_h()
			for zg in [0.0, float(lg0.l_gare), -Lg, -Lg - float(lg0.l_gare)]:
				var pg: Vector3 = xg * Vector3(0, 0, zg)
				points_gares.append(Vector2(pg.x, pg.z))
	for lg in lignes:
		if is_instance_valid(lg):
			# (+ centre et rayon, en plan, de la zone que _sur_gare refuse : l'image réciproque, par la même
			# transformation qu'elle, du rectangle « à MARGE_GARE m de l'axe, d'une gare à l'autre »)
			var inv0: Transform3D = (lg as Node3D).global_transform.affine_inverse()
			var Ll: float = float(lg.longueur_h())
			var m_a: Vector2 = Vector2(inv0.basis.x.x, inv0.basis.z.x)
			var m_b: Vector2 = Vector2(inv0.basis.x.z, inv0.basis.z.z)
			var det: float = m_a.x * m_b.y - m_a.y * m_b.x
			var centre: Vector2 = Vector2.ZERO
			var rayon0: float = INF
			if absf(det) > 1e-6:
				var sx: float = -(inv0.basis.y.x * inv0.origin.y + inv0.origin.x)
				var sz: float = -Ll * 0.5 - (inv0.basis.y.z * inv0.origin.y + inv0.origin.z)
				centre = Vector2(sx * m_b.y - m_a.y * sz, m_a.x * sz - sx * m_b.x) / det
				rayon0 = (Vector2(m_b.y, -m_b.x).length() * MARGE_GARE
					+ Vector2(-m_a.y, m_a.x).length() * (Ll * 0.5 + float(lg.l_gare) + 12.0)) / absf(det) + 1.0
			_emprises.append([inv0, Ll, float(lg.l_gare), centre, rayon0])
			# corps de bâtiment dessinés avec la gare (garage, accueil…) : ils remplacent les bâtiments relevés
			for ca in GareFunitel.contours_ailes(lg):
				var pa: PackedVector2Array = PackedVector2Array()
				for q in ca:
					var qm: Vector3 = (lg as Node3D).global_transform * (q as Vector3)
					pa.append(Vector2(qm.x, qm.z))
				_ailes_gares.append(pa)
	_cases_gares.clear()
	for pg2 in points_gares:
		var cg: Vector2i = Vector2i(floori(pg2.x / R_ROUTE_GARE), floori(pg2.y / R_ROUTE_GARE))
		for di in range(-1, 2):
			for dj in range(-1, 2):
				var kg: Vector2i = cg + Vector2i(di, dj)
				if not _cases_gares.has(kg):
					_cases_gares[kg] = []
				(_cases_gares[kg] as Array).append(pg2)


func _sur_gare(pts: PackedVector2Array, c: Vector2) -> bool:
	var rayon: float = 0.0
	for p0 in pts:
		rayon = maxf(rayon, p0.distance_to(c))
		for pg in _gares_pres(p0):
			if p0.distance_to(pg) < R_GARE:
				return true
	var tous: PackedVector2Array = pts.duplicate()
	tous.append(c)
	for e in _emprises:
		if c.distance_to(e[3]) > float(e[4]) + rayon:
			continue
		var inv: Transform3D = e[0]
		var L: float = e[1]
		var lgare: float = float(e[2]) + 12.0
		# (contour échantillonné : une gare peut tomber entre deux sommets d'un long bâtiment)
		for k in range(tous.size()):
			var a: Vector2 = tous[k]
			var b: Vector2 = tous[(k + 1) % tous.size()]
			var n: int = maxi(1, int(a.distance_to(b) / 5.0))
			for j in range(n):
				var q: Vector2 = a.lerp(b, float(j) / float(n))
				var l: Vector3 = inv * Vector3(q.x, inv.origin.y, q.y)
				var d: float = -l.z
				if absf(l.x) < COULOIR and d > -lgare and d < L + lgare:
					return true
				if absf(l.x) < MARGE_GARE and ((d > -lgare and d < 12.0) or (d > L - 12.0 and d < L + lgare)):
					return true
	for pa in _ailes_gares:
		if c.distance_to(pa[0]) < 150.0 and not Geometry2D.intersect_polygons(pts, pa).is_empty():
			return true
	return false


## Contours au sol (monde) des corps de bâtiment dessinés avec les gares de funitel.
var _ailes_gares: Array = []


func _suite(f: FileAccess, n: int) -> PackedVector2Array:
	return _suite_octets(f.get_buffer(8 + 4 * (n - 1)), 0, n)


static func _suite_octets(b: PackedByteArray, o: int, n: int) -> PackedVector2Array:
	var x: int = b.decode_s32(o)
	var z: int = b.decode_s32(o + 4)
	var out: PackedVector2Array = PackedVector2Array([Vector2(x, z) * 0.1])
	for k in range(n - 1):
		x += b.decode_s16(o + 8 + 4 * k)
		z += b.decode_s16(o + 10 + 4 * k)
		out.append(Vector2(x, z) * 0.1)
	return out


## Début de chaque bâtiment dans les octets qui suivent l'en-tête (nb + 1 valeurs : la dernière, début des routes).
static func offsets_batiments(b: PackedByteArray, nb: int) -> PackedInt32Array:
	var offs: PackedInt32Array = PackedInt32Array()
	offs.resize(nb + 1)
	var o: int = 0
	for i in range(nb):
		offs[i] = o
		o += 6 + 8 + 4 * (b[o] - 1)
	offs[nb] = o
	return offs


## (fil de travail ou fil principal) Bâtiments a..b-1 : [contour, style, hauteur des murs, du toit, centre], ou null
## pour un bâtiment sur une gare ou une ligne. Ne lit que les octets du fichier et les emprises des gares.
func _trier_batiments(b: PackedByteArray, offs: PackedInt32Array, a: int, fin: int, out: Array) -> void:
	for i in range(a, fin):
		var o: int = offs[i]
		var n: int = b[o]
		var pts: PackedVector2Array = _suite_octets(b, o + 6, n)
		var c: Vector2 = _centre(pts)
		if (releves != null and releves.dans_zone(c)) or (eglises != null and eglises.couvre(c)) or _sur_gare(pts, c):
			out.append(null)
		else:
			out.append([pts, int(b[o + 1]), float(b.decode_u16(o + 2)) * 0.1, float(b.decode_u16(o + 4)) * 0.1, c])


## Tri des bâtiments par bandes : sur les autres cœurs (une bande = un tableau, mises bout à bout dans l'ordre du
## fichier), ou par paquets de 4 ms sur le fil principal avec un seul fil. Même liste dans les deux cas (banc_decor_fils).
const BANDE_BATI: int = 256


func _trier_en_fond(b: PackedByteArray, offs: PackedInt32Array) -> Array:
	var nb: int = offs.size() - 1
	var nbandes: int = (nb + BANDE_BATI - 1) / BANDE_BATI
	var bandes: Array = []
	for k in range(nbandes):
		bandes.append([])
	if taches_bati() > 1 and nbandes > 1:
		var tache: int = WorkerThreadPool.add_group_task(func(k: int) -> void:
			_trier_batiments(b, offs, k * BANDE_BATI, mini(nb, (k + 1) * BANDE_BATI), bandes[k]),
			nbandes, taches_bati(), false, "décor : tri des bâtiments")
		_tache_tri = tache
		while not WorkerThreadPool.is_group_task_completed(tache):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(tache)
		_tache_tri = -1
	else:
		var t0: int = Time.get_ticks_msec()
		for k in range(nbandes):
			for a in range(k * BANDE_BATI, mini(nb, (k + 1) * BANDE_BATI), 16):
				_trier_batiments(b, offs, a, mini(mini(nb, (k + 1) * BANDE_BATI), a + 16), bandes[k])
				if Time.get_ticks_msec() - t0 > tranche_ms:
					await get_tree().process_frame
					t0 = Time.get_ticks_msec()
	var tout: Array = []
	for bd in bandes:
		tout.append_array(bd)
	return tout


var _tache_tri: int = -1


static func _centre(pts: PackedVector2Array) -> Vector2:
	var c: Vector2 = Vector2.ZERO
	for p in pts:
		c += p
	return c / float(maxi(pts.size(), 1))


func _sts(carres: Dictionary, c: Vector2) -> Dictionary:
	var k: Vector2i = Vector2i(floori(c.x / CARRE), floori(c.y / CARRE))
	if not carres.has(k):
		carres[k] = {}
	return carres[k]


## Genre du nuanceur et teinte par défaut des matières de mur : dans un bâtiment, elles vont toutes dans la surface
## « f_mur » (un appel de dessin par carré au lieu d'un par matière), la teinte dans la couleur des sommets et le genre
## dans son alpha. ATTENTION : deux noms rendent alors le même outil — le redemander avant chaque face.
const MURS: Dictionary = {"f_bois": [0, Color.WHITE], "f_vert": [1, Color.WHITE], "f_pierre": [2, Color(0.56, 0.53, 0.48)],
	"f_crepi": [3, Color.WHITE], "f_gris": [3, Color(0.60, 0.58, 0.54)], "f_neige": [4, Color.WHITE],
	"f_poutre": [5, Color(0.30, 0.17, 0.09)], "f_lauze": [6, Color(0.40, 0.39, 0.38)]}


func _st(d: Dictionary, nom: String) -> SurfaceTool:
	if d.has("#teinte") and MURS.has(nom):
		var co: Color = (d["#teinte"] as Dictionary).get(nom, MURS[nom][1])
		var g: int = MURS[nom][0]
		if g == 0 and co.a < 0.5:
			g = 8                                    # (tavaillons)
		co.a = (float(g) + 0.5) / 16.0
		nom = "f_mur"
		if not d.has(nom):
			var st0 := SurfaceTool.new()
			st0.begin(Mesh.PRIMITIVE_TRIANGLES)
			d[nom] = st0
		(d[nom] as SurfaceTool).set_color(co)
		return d[nom]
	if not d.has(nom):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		d[nom] = st
	return d[nom]


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	# (face avant de Godot : sens horaire vu de devant — dans l'autre ordre, les murs tournés vers l'extérieur étaient
	# éliminés et l'on voyait l'intérieur des murs du fond, fenêtres flottantes ; retour d'essai PC/PWA du 02/12/2026)
	for v in [a, c, b, a, d, c]:
		st.set_normal(n)
		st.add_vertex(v)


## Quadrilatère tourné vers le ciel, quel que soit l'ordre donné.
func _quad_haut(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if (b - a).cross(c - a).y < 0.0:
		_quad(st, a, d, c, b)
	else:
		_quad(st, a, b, c, d)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, vers_haut: bool = false) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	if vers_haut and n.y < 0.0:
		# (dessus : toujours tourné vers le ciel, quel que soit le sens de l'emprise)
		var t: Vector3 = b
		b = c
		c = t
		n = -n
	for v in [a, c, b]:
		st.set_normal(n)
		st.add_vertex(v)


func _sol(p: Vector2) -> float:
	return relief.hauteur_sol(p.x, p.y)


## Bâtiments de la carte sur le rocher ou le terrain posé par un édifice : [centre, surface, hauteur, relief dessous, sol
## posé, part de son emprise déjà bâtie par nos édifices, retiré]. Lu par banc_batiments_rocher.
var sur_edifices: Array = []
var _emprises_ed: Variant = null
const PART_DOUBLE: float = 0.25        # ESTIMÉ


## Le même bâtiment est-il déjà dans nos édifices ? Seulement sur le rocher d'un sommet modelé : là, celui de la carte
## était enfoui tant que le jeu n'en connaissait pas le dessus, et se poserait maintenant par-dessus le nôtre. Un
## bâtiment que nos édifices n'ont pas reste, posé sur le rocher.
func _double_edifice(pts: PackedVector2Array, c: Vector2, hm: float, ht: float) -> bool:
	if not relief.has_method("hauteur_relief"):
		return false
	var ys: float = relief.hauteur_sol(c.x, c.y)
	var yr: float = relief.hauteur_relief(c.x, c.y)
	var dessus: bool = absf(ys - yr) > 0.3
	for q in pts:
		dessus = dessus or absf(relief.hauteur_sol(q.x, q.y) - relief.hauteur_relief(q.x, q.y)) > 0.3
	if not dessus:
		return false
	if _emprises_ed == null:
		_emprises_ed = load("res://cimes/edifices_domaine.gd").emprises(_sol_xz) if ResourceLoader.exists("res://cimes/edifices_domaine.gd") else []
	var b: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		b = b.expand(q)
	var pas: float = maxf(0.5, maxf(b.size.x, b.size.y) / 40.0)
	var n: int = 0
	var pris: int = 0
	var x: float = b.position.x + pas * 0.5
	while x < b.end.x:
		var z: float = b.position.y + pas * 0.5
		while z < b.end.y:
			if Geometry2D.is_point_in_polygon(Vector2(x, z), pts):
				n += 1
				if _bati_edifice(Vector2(x, z)):
					pris += 1
			z += pas
		x += pas
	var part: float = float(pris) / maxi(n, 1)
	sur_edifices.append([c, n * pas * pas, hm + ht, yr, ys, part, part >= PART_DOUBLE])
	return part >= PART_DOUBLE


func _sol_xz(x: float, z: float) -> float:
	return relief.hauteur_sol(x, z)


## Une pièce bâtie de nos édifices, qui sort du sol d'au moins 1,5 m, couvre-t-elle ce point ?
func _bati_edifice(q: Vector2) -> bool:
	for e in _emprises_ed:
		if q.distance_to(e[0]) > float(e[1]):
			continue
		for r in e[2]:
			var d: Vector2 = q - (r[0] as Vector2)
			var ax: Vector2 = r[1]
			if absf(d.dot(ax)) <= float(r[2]) and absf(d.dot(Vector2(-ax.y, ax.x))) <= float(r[3]) \
					and float(r[5]) > relief.hauteur_sol(q.x, q.y) + 1.5:
				return true
	return false



## Sens trigonométrique vu de dessus (repère x est, z sud) : pour des faces tournées vers l'extérieur.
static func _orienter(pts: PackedVector2Array) -> PackedVector2Array:
	var s: float = 0.0
	for i in range(pts.size()):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		s += a.x * b.y - b.x * a.y
	if s > 0.0:
		var r: PackedVector2Array = pts.duplicate()
		r.reverse()
		return r
	return pts


func _sols(pts: PackedVector2Array) -> Vector2:
	var v: Vector2 = Vector2(INF, -INF)
	for p in pts:
		var y: float = _sol(p)
		v = Vector2(minf(v.x, y), maxf(v.y, y))
	return v


# --- détails de près ----------------------------------------------------------------------------------------------
## Charpente, encadrements, volets, barreaux, chevrons : des milliers de faces par bâtiment, calculées sur un autre fil
## pour les seuls carrés de CASE_DET m autour de la caméra, et rendues quand on s'éloigne.
const CASE_DET: float = 150.0
const PORTEE_DET: float = 330.0
const PORTEE_DET_LENTE: float = 200.0         # (machine lente : puce intégrée, ou qualité baissée d'elle-même)
var _cases_det: Dictionary = {}                # Vector2i → [[contour, style, hm, ht, y_min, y_max], …]
var _det_pose: Dictionary = {}                 # Vector2i → MeshInstance3D
var _tache: int = -1
var _case_tache: Vector2i = Vector2i.ZERO
var _res_tache: Array = []
var _t_det: float = 0.0


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("decor_pc", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	if _lus and not _carres_tous.is_empty():
		_t_proches -= delta
		if _t_proches <= 0.0:
			_t_proches = 0.5
			_carres_proches()
		if not _pose_en_cours and not _carres_a_poser.is_empty():
			_poser_carres_proches()
	if _lus and (not pret or not _bati_a_faire.is_empty() or not _bati_taches.is_empty()):
		_avancer_bati()
	if _lus:
		_avancer_routes(delta)
		if _tache_abords >= 0 and WorkerThreadPool.is_task_completed(_tache_abords):
			WorkerThreadPool.wait_for_task_completion(_tache_abords)
			_tache_abords = -1
			relief.poser_abords()
	if _cases_det.is_empty() or OS.has_feature("web"):
		return
	# (les murs d'abord : linteaux et garde-corps posés avant eux flottaient dans le vide au début du jeu)
	if _tache < 0 and not (_bati_a_faire.is_empty() and _bati_taches.is_empty()):
		return
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_poser_detail()
		return
	_t_det -= delta
	if _t_det > 0.0:
		return
	_t_det = 0.25
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var q: Vector2 = Vector2(cam.global_position.x, cam.global_position.z)
	var portee: float = PORTEE_DET_LENTE if PerfManager.allege or PerfManager.cran_courant >= 3 else PORTEE_DET
	for k in _det_pose.keys():
		if ((Vector2(k) + Vector2(0.5, 0.5)) * CASE_DET).distance_to(q) > portee + 180.0:
			(_det_pose[k] as Node).queue_free()
			_det_pose.erase(k)
	var best: float = portee
	var choix: Variant = null
	for k2 in _cases_det:
		var dk: float = ((Vector2(k2) + Vector2(0.5, 0.5)) * CASE_DET).distance_to(q)
		if dk < best and not _det_pose.has(k2):
			best = dk
			choix = k2
	if choix != null:
		_case_tache = choix
		_tache = WorkerThreadPool.add_task(_calculer_detail.bind(_cases_det[choix]))


func _calculer_detail(liste: Array) -> void:
	var d: Dictionary = {"#detail": true}
	for e in liste:
		_element(d, e)
	var out: Array = []
	for m in d:
		if not String(m).begins_with("#"):
			# (indexé : 4 sommets par face au lieu de 6)
			(d[m] as SurfaceTool).index()
			out.append([String(m), (d[m] as SurfaceTool).commit_to_arrays()])
	_res_tache = out


func _poser_detail() -> void:
	var am := ArrayMesh.new()
	for e in _res_tache:
		var arr: Array = e[1]
		if arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, _mat(String(e[0])))
	_res_tache = []
	var mi := MeshInstance3D.new()
	mi.name = "Det_%d_%d" % [_case_tache.x, _case_tache.y]
	mi.mesh = am
	mi.layers = 1 | Cabin.LAYER_VOIE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.visible = _essai_mode != 3
	_det_pose[_case_tache] = mi


func _exit_tree() -> void:
	if _tache_tri >= 0:
		FilPrincipal.attendre_groupe(_tache_tri)
		_tache_tri = -1
	_bati_a_faire.clear()
	for t in _bati_taches:
		FilPrincipal.attendre(int(t[0]))
	_bati_taches.clear()
	if _tache_abords >= 0:
		FilPrincipal.attendre(_tache_abords)
		_tache_abords = -1
	if _routes_tache >= 0:
		FilPrincipal.attendre(_routes_tache)
		_routes_tache = -1
	for t in _routes_taches:
		FilPrincipal.attendre(int(t[0]))
	_routes_taches.clear()
	if _tache >= 0:
		FilPrincipal.attendre(_tache)
		_tache = -1


## Caractère bâti de quelques lieux [latitude, longitude, rayon (m), caractère] — centres et rayons ESTIMÉS sur la
## carte ; ailleurs, 0. 0 village de montagne (pierre, bois, enduit, toits à deux pans) · 1 station tout en
## tavaillons (toits à un pan, murs montant en biais) · 2 chalets de bois bruni sur socle chaulé, toits peu pentus
## très débordants · 3 station d'altitude en immeubles (enduit, balcons filants, toits plats).
const LIEUX: Array = [
	[46.192, 6.774, 900.0, 1],        # Avoriaz
	[46.60, 7.96, 16000.0, 2],        # Oberland : Wengen, Grindelwald, Mürren, Lauterbrunnen
	[46.02, 7.75, 7000.0, 2],         # Zermatt
	[45.469, 6.906, 1100.0, 3],       # Tignes le Lac, Le Lavachet
	[45.457, 6.900, 800.0, 3],        # Val Claret
	[45.324, 6.538, 1200.0, 3],       # Les Menuires
	[45.297, 6.582, 1000.0, 3],       # Val Thorens
	[45.507, 6.677, 900.0, 3],        # Plagne Centre
	[45.572, 6.829, 900.0, 3],        # Arc 2000
	[45.092, 6.068, 1300.0, 3],       # Alpe d'Huez
]
var _essai_car: int = -1
var _essai_style: int = -1
var _essai_mode: int = 0                       # (mesures : 1 bâtiments sans ombre, 2 bâtiments cachés, 3 sans détail)
var _lieux: Array = []                         # [[centre (repère du jeu), rayon, caractère], …]
var _n_formes: PackedInt32Array = PackedInt32Array([0, 0, 0])      # toits plats, à deux pans, à un pan (carrés de base)
var _mutex_formes: Mutex = Mutex.new()


func _relever_lieux() -> void:
	_lieux.clear()
	# (bancs : `--bati-essai=caractère,style`, −1 pour ne pas forcer — voir un caractère ou un style partout)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bati-essai="):
			var v: PackedFloat64Array = arg.get_slice("=", 1).split_floats(",")
			_essai_car = int(v[0]) if v.size() > 0 else -1
			_essai_style = int(v[1]) if v.size() > 1 else -1
			_essai_mode = int(v[2]) if v.size() > 2 else 0
	var m_lat: float = 111320.0
	var m_lon: float = m_lat * cos(deg_to_rad(DonneesStation.latitude))
	for l in LIEUX:
		var p: Vector2 = Vector2((float(l[1]) - DonneesStation.longitude) * m_lon, -(float(l[0]) - DonneesStation.latitude) * m_lat)
		if p.length() < 80000.0:
			_lieux.append([p, float(l[2]), int(l[3])])


func _caractere(c: Vector2) -> int:
	if _essai_car >= 0:
		return _essai_car
	for l in _lieux:
		if c.distance_squared_to(l[0]) < float(l[1]) * float(l[1]):
			return int(l[2])
	return 0


## Valeur 0..1 qui varie lentement avec le lieu (cases de `pas` m, raccordées) : un village a sa dominante, sans
## damier d'un bâtiment à l'autre.
static func _grain(c: Vector2, pas: float, sel: int) -> float:
	var q: Vector2 = c / pas
	var i: Vector2i = Vector2i(floori(q.x), floori(q.y))
	var f: Vector2 = q - Vector2(i)
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var h := func(dx: int, dz: int) -> float:
		return float(posmod(hash(Vector3i(i.x + dx, i.y + dz, sel)), 1000)) / 999.0
	var v: float = lerpf(lerpf(h.call(0, 0), h.call(1, 0), f.x), lerpf(h.call(0, 1), h.call(1, 1), f.x), f.y)
	return clampf((v - 0.5) * 1.9 + 0.5, 0.0, 1.0)


static func _gamme(t: float, g: Array) -> Color:
	var x: float = clampf(t, 0.0, 0.999) * float(g.size() - 1)
	return (g[int(x)] as Color).lerp(g[int(x) + 1], x - floorf(x))


const BOIS_VILLAGE: Array = [Color(0.31, 0.19, 0.12), Color(0.43, 0.28, 0.17), Color(0.50, 0.36, 0.23), Color(0.44, 0.38, 0.32)]
const BOIS_BRUNI: Array = [Color(0.20, 0.13, 0.09), Color(0.29, 0.19, 0.12), Color(0.36, 0.25, 0.16)]
const BOIS_TAVAILLON: Array = [Color(0.36, 0.23, 0.15), Color(0.42, 0.30, 0.21), Color(0.42, 0.36, 0.31)]
const ENDUITS: Array = [Color(0.84, 0.80, 0.72), Color(0.82, 0.73, 0.58), Color(0.74, 0.71, 0.65), Color(0.85, 0.78, 0.69)]
const VOLETS: Array = [Color(0.27, 0.15, 0.08), Color(0.13, 0.25, 0.18), Color(0.36, 0.11, 0.09), Color(0.33, 0.20, 0.10)]


## Teintes d'un bâtiment (matière → couleur portée par les sommets) : dominante du lieu, petite variation propre.
func _teintes(c: Vector2, car: int, tir: int) -> Dictionary:
	var v: float = 0.90 + 0.20 * float(posmod(tir / 7, 100)) / 99.0
	var tb: float = _grain(c, 650.0, 1)
	var bois: Color = _gamme(tb, BOIS_BRUNI if car == 2 else (BOIS_TAVAILLON if car == 1 else BOIS_VILLAGE)) * v
	# (a < 0,5 : le nuanceur dessine des tavaillons au lieu de planches)
	bois.a = 0.0 if car == 1 else 1.0
	var enduit: Color = (Color(0.82, 0.80, 0.74) if car == 2 else _gamme(_grain(c, 500.0, 2), ENDUITS)) * (0.96 + 0.04 * v)
	enduit.a = 1.0
	var te: float = _grain(c, 420.0, 3)
	var volet: Color = bois * 0.8 if car == 1 else (VOLETS[int(te * 3.99)] as Color)
	volet.a = 1.0
	var bv: Color = bois
	bv.a = 1.0
	return {"f_bois": bois, "f_vert": bv, "f_crepi": enduit, "#volet": volet, "#bois": bv}


## Bâtiment de montagne. De loin (carrés de base) : murs en bandes (socle, enduit ou bois), fenêtres à volets et portes
## dessinées par le nuanceur, balcons filants côté soleil (dalle et garde-corps de planches), toit et neige, cheminée.
## De près (cases de détail) : poteaux, lisses, linteaux et appuis, corbeaux, mains courantes, chevrons, pannes.
## Toutes les cotes (étages, débords, balcons, fenêtres, neige) sont ESTIMÉES.
## `sols` : sol sous chaque point de l'emprise (les étages bas d'un bâtiment dans la pente ont leurs fenêtres).
func _batiment(d: Dictionary, pts0: PackedVector2Array, style: int, hm: float, ht: float, y_min: float = INF, y_max: float = -INF,
		sols0: PackedFloat32Array = PackedFloat32Array()) -> void:
	var pts: PackedVector2Array = _orienter(pts0)
	var n: int = pts.size()
	if n < 3:
		return
	if _essai_style >= 0 and hash(Vector2i(roundi(pts[0].x), roundi(pts[0].y))) % 6 == 0:
		style = _essai_style
	if y_max < y_min:
		var ys0: Vector2 = _sols(pts)
		y_min = ys0.x
		y_max = ys0.y
	var sols: PackedFloat32Array = sols0.duplicate()
	if sols.size() != n:
		sols.resize(n)
		sols.fill(y_max)
	elif pts[0] != pts0[0] or pts[1] != pts0[1]:
		sols.reverse()
	var det: bool = bool(d.get("#detail", false))
	var base: bool = not det
	var y0: float = y_min - 0.6
	var ro: Array = _rect_oriente(pts)
	var W: float = ro[2]
	var surf: float = 0.0
	for i0 in range(n):
		surf += pts[i0].cross(pts[(i0 + 1) % n]) * 0.5
	surf = absf(surf)
	var tir: int = hash(Vector2i(roundi(pts[0].x), roundi(pts[0].y)))
	var car: int = _caractere(ro[0])
	var tt: Dictionary = _teintes(ro[0], car, tir)
	d["#teinte"] = tt
	# forme du toit : 0 plat, 1 deux pans (emprise qui remplit presque son rectangle, largeur de chalet ou de
	# résidence), 2 un pan
	var plein: bool = surf > 0.72 * 4.0 * float(ro[1]) * W
	var forme: int = 1 if (plein and W < 11.0) else 0
	if style == 4:
		forme = 1
	elif style == 3 or car == 1:
		forme = 2
	elif ht < 0.0 or (car == 3 and style != 0):
		forme = 0
	ht = maxf(ht, 0.0)
	if base:
		_mutex_formes.lock()
		_n_formes[forme] += 1
		_mutex_formes.unlock()
	# (hauteurs LiDAR depuis le sol le plus bas)
	var y1: float = maxf(y_min + hm, y_max + (2.4 if style == 0 else 2.8))
	if style == 4:
		ht = clampf(ht, 0.65 * W, 0.90 * W)
	elif forme == 1:
		ht = clampf(ht, 0.30 * W, 0.42 * W) if car == 2 else clampf(ht, 0.45 * W, 0.62 * W)
	# toit à un pan : le haut des murs suit le plan du toit (murs en biais)
	var dir: Vector2 = ro[3]
	dir = Vector2(-dir.y, dir.x) * (1.0 if tir % 2 == 0 else -1.0)
	if car == 1 and (tir / 2) % 3 == 0:
		dir = ro[3]
	var ext: Array = _etendues(pts, dir)
	var R: float = (float(ext[1]) - float(ext[0])) * 0.5
	var mi: float = (float(ext[1]) + float(ext[0])) * 0.5
	var pente: float = 0.0
	if forme == 2:
		pente = 0.10 if style == 3 else minf(0.38 + 0.25 * float(posmod(tir / 11, 10)) / 9.0, 6.5 / maxf(2.0 * R, 1.0))
		if car == 1:
			y1 = maxf(y1 - pente * R, y_max + 2.6)
	var haut := func(p: Vector2) -> float:
		return y1 + pente * (p.dot(dir) - mi + R)
	var long_max: float = 0.0
	for i1 in range(n):
		long_max = maxf(long_max, pts[i1].distance_to(pts[(i1 + 1) % n]))
	var socle: String = "f_crepi" if car == 2 or (car == 0 and style == 0 and _grain(ro[0], 380.0, 4) > 0.62) else ("f_gris" if car == 3 and style != 0 else "f_pierre")
	var porte_faite: bool = false
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var lg: float = a.distance_to(b)
		if lg < 0.05:
			continue
		var ya: float = haut.call(a)
		var yb1: float = haut.call(b)
		var y_h: float = minf(ya, yb1)
		# premier plancher au-dessus du sol de ce mur, sur la grille d'étages commune au bâtiment
		var yg: float = maxf(sols[i], sols[(i + 1) % n])
		var e_min: int = ceili((yg - y_max) / H_ETAGE - 0.15)
		var y_rdc: float = y_max + float(e_min) * H_ETAGE
		# bandes du mur : socle, corps, dernier niveau de bois
		var y_p: float = y0
		var y_b: float = y0
		var corps: String = "f_bois"
		if style == 3:
			corps = "f_vert"
		elif style == 4:
			y_p = y_rdc + 0.72
			y_b = y1 + 100.0
			corps = "f_crepi"
		elif car == 1:
			pass
		elif style == 0:
			y_p = y_rdc + (H_ETAGE - 0.25 if y1 - y_rdc > 2.0 * H_ETAGE - 0.4 else 0.72)
			y_b = y_p
		elif car == 3:
			y_p = y_rdc + 0.7
			y_b = y1 + 100.0
			corps = "f_crepi"
		else:
			y_p = y_rdc + H_ETAGE - 0.2
			y_b = y1 - H_ETAGE if y1 - y_p > 2.0 * H_ETAGE else y_p
			corps = "f_crepi"
		y_p = clampf(y_p, y0, y_h - 1.2)
		y_b = clampf(y_b, y_p, y_h)
		if base:
			var yc: float = y0
			if y_p > y0 + 0.01:
				_quad(_st(d, socle), _v3(a, y0), _v3(b, y0), _v3(b, y_p), _v3(a, y_p))
				yc = y_p
			if y_b > yc + 0.01 and corps != "f_bois":
				_quad(_st(d, corps), _v3(a, yc), _v3(b, yc), _v3(b, y_b), _v3(a, y_b))
				yc = y_b
			if corps == "f_bois" or y_b < y_h - 0.01 or absf(ya - yb1) > 0.01:
				_quad(_st(d, "f_bois" if corps != "f_vert" else corps), _v3(a, yc), _v3(b, yc), _v3(b, yb1), _v3(a, ya))
		var t: Vector2 = (b - a) / lg
		var nm: Vector2 = Vector2(-t.y, t.x)             # vers l'extérieur
		if style == 3 or lg < 2.2:
			continue
		# guirlande sous l'avant-toit (un bâtiment sur trois), dessinée par le nuanceur, la nuit seulement
		if style == 4:
			# église : porte de bois sur un petit côté, hautes baies sur les longs — cotes ESTIMÉES
			if lg < 3.0:
				continue
			if not porte_faite and lg < 0.7 * long_max:
				porte_faite = true
				_porte(d, a + t * lg * 0.5, t, nm, y_rdc, 0)
			elif y_h - y_rdc > 4.4:
				var nv: int = maxi(1, int(lg / 4.2))
				for kv in range(nv):
					_fenetre(d, a + t * (float(kv) + 0.5) * lg / float(nv), t, nm, y_rdc + 1.6, 0.42, minf(2.6, y_h - y_rdc - 2.4), false, tir + kv)
			continue
		if base and posmod(tir, 3) == 0 and lg > 3.0 and forme != 2:
			_guirlande(d, a, b, nm, y1 - 0.45)
		# poutres : d'angle, sous le toit, et au-dessus du socle
		if (car == 0 or car == 2 or style == 0) and style != 4:
			_poutre(d, a, nm, t, y_p - 0.1, ya, 0.30)
			_lisse(d, a, b, nm, y_p - 0.12, 0.26, 0.03)
			if forme != 2:
				_lisse(d, a, b, nm, y1 - 0.26, 0.26, 0.12)
		if lg < 3.0:
			continue
		var nf: int = maxi(1, int(lg / (2.9 if style == 0 else 3.1)))
		var soleil: bool = nm.y > -0.25                  # (z vers le sud : façades de l'est à l'ouest par le sud)
		var volets: bool = car != 1 and car != 3 and (style == 0 or tir % 2 == 0)
		var e: int = e_min - 1
		while true:
			e += 1
			var yb: float = y_max + 0.95 + float(e) * H_ETAGE
			if yb + 1.15 > y_h - 0.35:
				break
			var balcon: bool = lg > 5.5 and e > e_min and soleil
			if e > e_min:
				_lisse(d, a, b, nm, yb - 1.10, 0.20, 0.07)
			for k in range(nf):
				var u: float = (float(k) + 0.5) * lg / float(nf)
				if e == e_min and not porte_faite and lg > 0.75 * long_max and k == nf / 2:
					porte_faite = true
					_porte(d, a + t * u, t, nm, yb - 0.95, style)
					continue
				_fenetre(d, a + t * u, t, nm, yb - (0.75 if balcon else 0.0), 0.52 if style == 0 else (0.85 if balcon else 0.70), 1.15 + (0.75 if balcon else 0.0),
					volets and not balcon, hash(Vector3i(tir & 0xfffffff, i * 64 + k, e)))
			if balcon:
				_balcon(d, a + t * 0.35, b - t * 0.35, nm, yb - 0.80, 1.25, car == 3 or car == 1)
	match forme:
		1:
			_toit_deux_pans(d, pts, y1, ht, style, tir, car)
			if style == 4:
				_clocher(d, ro, y0, y1, ht, tir)
		2:
			_toit_plan(d, pts, y1, dir, pente, mi - R, tir, car, style)
		_:
			_toit_plan(d, pts, y1, dir, 0.0, mi - R, tir, car, style)
			if surf > 320.0 and base and Geometry2D.is_point_in_polygon(ro[0], pts):
				# édicule de machinerie sur les grands toits plats — cotes ESTIMÉES
				var axe: Vector2 = ro[3]
				var trav: Vector2 = Vector2(-axe.y, axe.x)
				var o: Vector2 = (ro[0] as Vector2) - axe * 2.0 - trav * 1.5
				_boite(d, "f_gris" if car == 3 else "f_crepi", _v3(o, y1 + 0.3), _v3(axe * 4.0, 0.0), _v3(trav * 3.0, 0.0), Vector3(0, 2.6, 0), false, 0)
				_boite(d, "f_neige", _v3(o - (axe + trav) * 0.15, y1 + 2.9), _v3(axe * 4.3, 0.0), _v3(trav * 3.3, 0.0), Vector3(0, 0.35, 0), false, 0)


## Clocher d'église : tour carrée d'enduit contre le pignon ouest, baies d'abat-son, flèche à quatre pans couverte
## de lauze — cotes et place ESTIMÉES (les données ne portent que l'emprise). Tout est de loin.
func _clocher(d: Dictionary, ro: Array, y0: float, y1: float, ht: float, tir: int) -> void:
	if bool(d.get("#detail", false)):
		return
	var ax: Vector2 = ro[3]
	var nr: Vector2 = Vector2(-ax.y, ax.x)
	var cote: float = clampf(1.1 * float(ro[2]), 3.2, 5.5)
	var su: float = -1.0 if ax.x > 0.0 else 1.0
	var c: Vector2 = (ro[0] as Vector2) + ax * su * (float(ro[1]) + cote * 0.5 - 0.4)
	var yt: float = y1 + ht + 1.3 * cote + 2.0
	var yf: float = yt + 1.7 * cote
	var h: float = cote * 0.5
	for q in [[ax, nr], [nr, -ax], [-ax, -nr], [-nr, ax]]:
		var nm: Vector2 = q[0]
		var t: Vector2 = q[1]
		var a: Vector2 = c + nm * h - t * h
		var b: Vector2 = c + nm * h + t * h
		_quad_vers(_st(d, "f_crepi"), _v3(a, y0), _v3(b, y0), _v3(b, yt), _v3(a, yt), _v3(nm, 0.0))
		_vitre(d, c + nm * h, t, nm, yt - 2.7, 0.45, 1.9, false, tir + 5, true)
		var e: float = h + 0.35
		_tri_vers(_st(d, "f_lauze"), _v3(c + nm * e - t * e, yt), _v3(c + nm * e + t * e, yt), _v3(c, yf), _v3(nm, 0.4))
	var st: SurfaceTool = _st(d, "f_poutre")
	var e2: float = h + 0.35
	_quad_vers(st, _v3(c - ax * e2 - nr * e2, yt), _v3(c + ax * e2 - nr * e2, yt), _v3(c + ax * e2 + nr * e2, yt), _v3(c - ax * e2 + nr * e2, yt), Vector3.DOWN)


## Boîte (o : un coin ; x, y, z : arêtes), faces tournées vers l'extérieur ; `sauf` : face omise (0 : celle de z = 0,
## 1 : z entier, 2 : x = 0, 3 : x entier, 4 : y = 0, 5 : y entier), pour une face collée ou cachée.
func _boite(d: Dictionary, mat: String, o: Vector3, x: Vector3, y: Vector3, z: Vector3, det: bool = false, sauf: int = -1) -> void:
	if det != bool(d.get("#detail", false)):
		return
	var st: SurfaceTool = _st(d, mat)
	var c: Vector3 = o + (x + y + z) * 0.5
	var faces: Array = [[o, x, y], [o + z, x, y], [o, y, z], [o + x, y, z], [o, z, x], [o + y, z, x]]
	for i in range(6):
		if i == sauf:
			continue
		var p: Vector3 = faces[i][0]
		var e1: Vector3 = faces[i][1]
		var e2: Vector3 = faces[i][2]
		var nf: Vector3 = e1.cross(e2)
		if nf.dot(p + (e1 + e2) * 0.5 - c) > 0.0:
			_quad(st, p, p + e1, p + e1 + e2, p + e2)
		else:
			_quad(st, p, p + e2, p + e1 + e2, p + e1)


static func _v3(q: Vector2, y: float) -> Vector3:
	return Vector3(q.x, y, q.y)


## Quadrilatère ou triangle dont la face regarde vers `dehors`.
func _quad_vers(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, e: Vector3, dehors: Vector3) -> void:
	if (b - a).cross(c - a).dot(dehors) < 0.0:
		_quad(st, a, e, c, b)
	else:
		_quad(st, a, b, c, e)


func _tri_vers(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, dehors: Vector3) -> void:
	if (b - a).cross(c - a).dot(dehors) < 0.0:
		_tri(st, a, c, b)
	else:
		_tri(st, a, b, c)


## Bande où le nuanceur dessine une guirlande (UV.y de 0 en haut à 1 en bas), des deux côtés.
func _guirlande(d: Dictionary, a: Vector2, b: Vector2, nm: Vector2, y: float) -> void:
	var st: SurfaceTool = _st(d, "f_guirlande")
	var o: Vector2 = nm * 0.30
	var p: Array = [[_v3(a + o, y), Vector2(0, 0)], [_v3(b + o, y), Vector2(1, 0)], [_v3(b + o, y - 0.5), Vector2(1, 1)], [_v3(a + o, y - 0.5), Vector2(0, 1)]]
	for k in [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]:
		st.set_normal(_v3(nm, 0.0))
		st.set_uv(p[k][1])
		st.add_vertex(p[k][0])


## Poteau d'angle.
func _poutre(d: Dictionary, p: Vector2, nm: Vector2, t: Vector2, y0: float, y1: float, l: float) -> void:
	_boite(d, "f_poutre", _v3(p - t * l * 0.5 - nm * 0.05, y0), _v3(t * l, 0.0), Vector3(0, y1 - y0, 0), _v3(nm * 0.16, 0.0), true)


## Poutre horizontale le long du mur.
func _lisse(d: Dictionary, a: Vector2, b: Vector2, nm: Vector2, y: float, h: float, ep: float) -> void:
	_boite(d, "f_poutre", _v3(a - nm * 0.02, y), _v3(b - a, 0.0), Vector3(0, h, 0), _v3(nm * ep, 0.0), true)


## Vitrage : un seul rectangle où le nuanceur dessine le dormant, les petits bois, les rideaux, la lumière du soir et,
## de part et d'autre, les volets ouverts (UV.x de 0 à 1 sur la vitre, −0,5 à 1,5 avec les volets ; UV2 : deux tirages
## propres à la fenêtre ; couleur : celle des volets, a = 0 pour une porte vitrée).
func _vitre(d: Dictionary, p: Vector2, t: Vector2, nm: Vector2, y: float, w: float, h: float, volets: bool, tir: int, baie: bool = false) -> void:
	if bool(d.get("#detail", false)):
		return
	var st: SurfaceTool = _st(d, "f_vitre")
	var q: Vector2 = p + nm * 0.035
	var wt: float = w * (2.0 if volets else 1.0)
	var u0: float = -0.5 if volets else 0.0
	var co: Color = (d["#teinte"] as Dictionary)["#volet"]
	co.a = 0.0 if baie else 1.0
	var r: Vector2 = Vector2(float(posmod(tir, 251)) / 250.0, float(posmod(tir / 251, 241)) / 240.0)
	var s: Array = [[_v3(q - t * wt, y), Vector2(u0, 1.0)], [_v3(q + t * wt, y), Vector2(1.0 - u0, 1.0)],
		[_v3(q + t * wt, y + h), Vector2(1.0 - u0, 0.0)], [_v3(q - t * wt, y + h), Vector2(u0, 0.0)]]
	var no: Vector3 = _v3(nm, 0.0)
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_normal(no)
		st.set_color(co)
		st.set_uv(s[k][1])
		st.set_uv2(r)
		st.add_vertex(s[k][0])


## Fenêtre : vitrage (de loin), linteau et appui de bois (de près).
func _fenetre(d: Dictionary, p: Vector2, t: Vector2, nm: Vector2, y: float, w: float, h: float, volets: bool, tir: int = 0) -> void:
	_vitre(d, p, t, nm, y, w, h, volets, tir)
	_boite(d, "f_poutre", _v3(p - t * (w + 0.16), y + h), _v3(t * (2.0 * w + 0.32), 0.0), Vector3(0, 0.16, 0), _v3(nm * 0.13, 0.0), true)
	_boite(d, "f_poutre", _v3(p - t * (w + 0.16), y - 0.12), _v3(t * (2.0 * w + 0.32), 0.0), Vector3(0, 0.10, 0), _v3(nm * 0.18, 0.0), true)


## Porte sous son auvent : pleine pour un chalet, vitrée pour un immeuble.
func _porte(d: Dictionary, p: Vector2, t: Vector2, nm: Vector2, y: float, style: int) -> void:
	var w: float = 0.55 if style == 0 else 0.95
	if style == 0:
		_teinter(d, "f_vert", "#volet")
		_panneau(d, "f_vert", p + nm * 0.05, t, w, y, y + 2.15)
		_teinter(d, "f_vert", "#bois")
	else:
		_vitre(d, p, t, nm, y, w, 2.15, false, 77, true)
	for sx in [-1.0, 1.0]:
		_boite(d, "f_poutre", _v3(p + t * (float(sx) * (w + 0.07) - 0.08), y), _v3(t * 0.16, 0.0), Vector3(0, 2.25, 0), _v3(nm * 0.14, 0.0), true)
	_boite(d, "f_poutre", _v3(p - t * (w + 0.5), y + 2.35), _v3(t * (2.0 * w + 1.0), 0.0), Vector3(0, 0.12, 0), _v3(nm * 1.1, 0.0), true)
	_boite(d, "f_neige", _v3(p - t * (w + 0.5), y + 2.47), _v3(t * (2.0 * w + 1.0), 0.0), Vector3(0, 0.20, 0), _v3(nm * 1.1, 0.0), true)


## Teinte courante de la matière `mat` : celle de l'entrée `cle` des teintes du bâtiment.
func _teinter(d: Dictionary, mat: String, cle: String) -> void:
	if d.has("#teinte"):
		(d["#teinte"] as Dictionary)[mat] = (d["#teinte"] as Dictionary)[cle]


func _panneau(d: Dictionary, mat: String, p: Vector2, t: Vector2, w: float, y0: float, y1: float, det: bool = false) -> void:
	if det != bool(d.get("#detail", false)):
		return
	var a: Vector2 = p - t * w
	var b: Vector2 = p + t * w
	_quad(_st(d, mat), Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))


## Balcon filant. De loin : dalle et garde-corps plein de planches (ou du bardage du mur, `plein`). De près : corbeaux,
## poteaux, main courante, neige sur la lisse.
func _balcon(d: Dictionary, a: Vector2, b: Vector2, nm: Vector2, y: float, prof: float, plein: bool = false) -> void:
	var l: float = a.distance_to(b)
	if l < 0.5:
		return
	var t: Vector2 = (b - a) / l
	_boite(d, "f_poutre", _v3(a, y - 0.14), _v3(b - a, 0.0), Vector3(0, 0.14, 0), _v3(nm * prof, 0.0), false, 0)
	if not bool(d.get("#detail", false)):
		var mg: String = "f_bois" if plein else "f_vert"
		var g0: Vector2 = a + nm * (prof - 0.05)
		var g1: Vector2 = b + nm * (prof - 0.05)
		var yh: float = y + (1.02 if plein else 0.96)
		_quad(_st(d, mg), _v3(g0, y), _v3(g1, y), _v3(g1, yh), _v3(g0, yh))
		_quad(_st(d, mg), _v3(g1, y), _v3(g0, y), _v3(g0, yh), _v3(g1, yh))
		return
	var nc: int = maxi(2, int(l / 2.6))
	for k in range(nc + 1):
		var q: Vector2 = a + t * (l * float(k) / float(nc) - 0.08)
		_boite(d, "f_poutre", _v3(q, y - 0.36), _v3(t * 0.16, 0.0), Vector3(0, 0.22, 0), _v3(nm * (prof - 0.15), 0.0), true)
		if not plein:
			_boite(d, "f_poutre", _v3(q + nm * (prof - 0.12), y), _v3(t * 0.12, 0.0), Vector3(0, 1.02, 0), _v3(nm * 0.12, 0.0), true)
	_boite(d, "f_poutre", _v3(a + nm * (prof - 0.11), y + 0.96), _v3(b - a, 0.0), Vector3(0, 0.10, 0), _v3(nm * 0.12, 0.0), true)
	_boite(d, "f_neige", _v3(a + nm * (prof - 0.12), y + 1.06), _v3(b - a, 0.0), Vector3(0, 0.07, 0), _v3(nm * 0.14, 0.0), true, 0)


## Rectangle orienté de l'emprise (axe du plus long côté) : [centre, demi-longueur, demi-largeur, axe].
static func _rect_oriente(pts: PackedVector2Array) -> Array:
	var best: float = 0.0
	var ax: Vector2 = Vector2.RIGHT
	for i in range(pts.size()):
		var e: Vector2 = pts[(i + 1) % pts.size()] - pts[i]
		if e.length() > best:
			best = e.length()
			ax = e.normalized()
	var ext: Array = _etendues(pts, ax)
	if float(ext[3]) - float(ext[2]) > float(ext[1]) - float(ext[0]):
		# (le faîtage suit la plus grande dimension)
		ax = Vector2(-ax.y, ax.x)
		ext = _etendues(pts, ax)
	var nr: Vector2 = Vector2(-ax.y, ax.x)
	var c: Vector2 = ax * (float(ext[0]) + float(ext[1])) * 0.5 + nr * (float(ext[2]) + float(ext[3])) * 0.5
	return [c, (float(ext[1]) - float(ext[0])) * 0.5, (float(ext[3]) - float(ext[2])) * 0.5, ax]


static func _etendues(pts: PackedVector2Array, ax: Vector2) -> Array:
	var nr: Vector2 = Vector2(-ax.y, ax.x)
	var a0: float = INF
	var a1: float = -INF
	var b0: float = INF
	var b1: float = -INF
	for p in pts:
		a0 = minf(a0, p.dot(ax))
		a1 = maxf(a1, p.dot(ax))
		b0 = minf(b0, p.dot(nr))
		b1 = maxf(b1, p.dot(nr))
	return [a0, a1, b0, b1]


## Épaisseur de neige d'un toit (m) : propre au bâtiment, plus mince au soleil (face tournée vers le sud) — ESTIMÉ.
static func _neige_toit(tir: int, vers: Vector2) -> float:
	var e: float = 0.34 + 0.34 * float(posmod(tir / 13, 50)) / 49.0
	return e * (1.0 - 0.40 * clampf(vers.y, 0.0, 1.0))


## Toit à deux pans, faîtage selon la plus grande dimension de l'emprise. De loin : voliges débordantes, manteau de
## neige à bord arrondi qui dépasse de l'égout (plus mince côté soleil), pignons de planches verticales avec leur
## lucarne, souche de cheminée coiffée de neige. De près : chevrons, pannes débordantes, entraits, couronnement.
func _toit_deux_pans(d: Dictionary, pts: PackedVector2Array, y1: float, ht: float, style: int, tir: int, car: int) -> void:
	var r: Array = _rect_oriente(pts)
	var c: Vector2 = r[0]
	var L: float = r[1]
	var W: float = r[2]
	var deb: float = (1.25 if style == 0 else 0.9) + (0.4 if car == 2 else 0.0)
	var hl: float = L + deb
	var hw: float = W + deb
	var ax: Vector2 = r[3]
	var nr: Vector2 = Vector2(-ax.y, ax.x)
	var yr: float = y1 + ht
	var pente: float = ht / maxf(W, 0.5)
	var ye: float = y1 - deb * pente
	var P := func(u: float, v: float, y: float) -> Vector3:
		var q: Vector2 = c + ax * u + nr * v
		return Vector3(q.x, y, q.y)
	var det: bool = bool(d.get("#detail", false))
	var ep: float = 0.22
	var nfa: float = 0.5 * (_neige_toit(tir, nr) + _neige_toit(tir, -nr))
	for s in [-1.0, 1.0]:
		var bas: Vector3 = P.call(-hl, s * hw, ye)
		var haut: Vector3 = P.call(-hl, 0.0, yr)
		var lon: Vector3 = (P.call(hl, 0.0, yr) as Vector3) - haut
		var S: Vector3 = haut - bas
		# voligeage (dessous, rives, égout ; le dessus est sous la neige)
		_boite(d, "f_poutre", bas, lon, S, Vector3(0, ep, 0), false, 1)
		if not det:
			var st: SurfaceTool = _st(d, "f_neige")
			var ne: float = _neige_toit(tir, nr * float(s))
			var dehors: Vector3 = _v3(nr * float(s), 0.0)
			var o: Vector3 = bas + Vector3(0, ep, 0)
			var e0: Vector3 = o - S * 0.05
			var e1: Vector3 = e0 + Vector3(0, ne * 0.55, 0)
			var e2: Vector3 = o + S * 0.07 + Vector3(0, ne, 0)
			var rf: Vector3 = o + S + Vector3(0, nfa, 0)
			_quad_vers(st, e0, e0 + lon, e1 + lon, e1, dehors)
			_quad_vers(st, e1, e1 + lon, e2 + lon, e2, dehors + Vector3.UP)
			_quad_vers(st, e2, e2 + lon, rf + lon, rf, Vector3.UP)
			for k in [0.0, 1.0]:
				var dl: Vector3 = lon * float(k)
				var cote: Vector3 = lon * (float(k) - 0.5)
				_tri_vers(st, e0 + dl, e1 + dl, e2 + dl, cote)
				_quad_vers(st, e0 + dl, e2 + dl, rf + dl, o + S + dl, cote)
		# chevrons sous l'égout
		var nch: int = int(2.0 * hl / 1.1)
		for k2 in range(nch + 1 if det else 0):
			var u: float = lerpf(-hl + 0.15, hl - 0.15, float(k2) / float(nch))
			var p0: Vector3 = P.call(u - 0.06, s * hw, ye - 0.14)
			var p1: Vector3 = P.call(u - 0.06, s * (W - 0.1), ye - 0.14 + (deb + 0.1) * pente)
			_boite(d, "f_poutre", p0, _v3(ax * 0.12, 0.0), p1 - p0, Vector3(0, 0.14, 0), true)
	# (le pignon le mieux exposé porte le balcon)
	var su_soleil: float = 1.0 if ax.y > 0.0 else -1.0
	for su in [-1.0, 1.0]:
		# pannes qui dépassent des pignons, faîtière comprise
		for v in [0.0, -0.5 * W, 0.5 * W, -W, W]:
			var yv: float = yr - absf(v) * pente - 0.30
			var o2: Vector3 = P.call(su * (L - 0.2), float(v) - 0.11, yv)
			_boite(d, "f_poutre", o2, _v3(ax * su * (deb + 0.1), 0.0), _v3(nr * 0.22, 0.0), Vector3(0, 0.28, 0), true)
		# pignon
		var g0: Vector3 = P.call(su * L, -W, y1)
		var g1: Vector3 = P.call(su * L, W, y1)
		var g2: Vector3 = P.call(su * L, 0.0, yr)
		if not det:
			_tri_vers(_st(d, "f_vert"), g0, g1, g2, _v3(ax * float(su), 0.0))
		# lucarne du pignon et entrait
		var nm: Vector2 = ax * su
		var t: Vector2 = Vector2(nm.y, -nm.x)
		var pc: Vector2 = c + ax * (su * L)
		_boite(d, "f_poutre", P.call(su * (L + 0.02), -W, y1 - 0.05), _v3(nr * 2.0 * W, 0.0), Vector3(0, 0.28, 0), _v3(nm * 0.14, 0.0), true)
		if ht > 2.0:
			_fenetre(d, pc, t, nm, y1 + 0.55, 0.45, minf(1.0, ht - 1.3), car != 1 and car != 3 and W > 3.0, tir + int(su))
			if style == 0 and W > 3.5 and su == su_soleil:
				_balcon(d, pc - t * W * 0.45, pc + t * W * 0.45, nm, y1 - 0.02, 1.1)
	# cheminée : souche près du faîtage, coiffée
	if style == 0 or tir % 3 == 0:
		var pu: float = (0.35 if tir % 2 == 0 else -0.3) * L
		var pv: float = 0.25 * W
		var yc: float = yr - pv * pente
		var hc: float = pv * pente + 0.9
		var ms: String = "f_crepi" if car == 2 else "f_pierre"
		_boite(d, ms, P.call(pu - 0.4, pv - 0.35, yc - 0.2), _v3(ax * 0.8, 0.0), _v3(nr * 0.7, 0.0), Vector3(0, hc + 0.2, 0), false, 0)
		var ych: float = yc + hc
		_boite(d, "f_neige", P.call(pu - 0.5, pv - 0.45, ych + 0.30), _v3(ax * 1.0, 0.0), _v3(nr * 0.9, 0.0), Vector3(0, 0.22, 0), false, 0)
		_boite(d, "f_poutre", P.call(pu - 0.55, pv - 0.5, ych + 0.22), _v3(ax * 1.1, 0.0), _v3(nr * 1.0, 0.0), Vector3(0, 0.09, 0), true)
		for sq in [[-0.36, -0.31], [0.26, -0.31], [-0.36, 0.21], [0.26, 0.21]]:
			_boite(d, ms, P.call(pu + float(sq[0]), pv + float(sq[1]), ych), _v3(ax * 0.12, 0.0), _v3(nr * 0.12, 0.0), Vector3(0, 0.23, 0), true)


## Toit en un plan, plat (pente 0) ou à un pan qui monte dans le sens `dir` depuis l'abscisse `u0` : rive de bois en
## débord, dessous, manteau de neige sur l'emprise élargie. Tout est de loin (carrés de base).
func _toit_plan(d: Dictionary, pts: PackedVector2Array, y1: float, dir: Vector2, pente: float, u0: float, tir: int, car: int, style: int) -> void:
	if bool(d.get("#detail", false)):
		return
	var q: PackedVector2Array = pts
	var larges: Array = Geometry2D.offset_polygon(pts, 0.25 if style == 3 else (0.9 if car == 1 else 0.5), Geometry2D.JOIN_MITER)
	if larges.size() == 1 and (larges[0] as PackedVector2Array).size() >= 3:
		q = _orienter(larges[0])
	var n: int = q.size()
	var ne: float = _neige_toit(tir, dir * (-1.0 if pente > 0.2 else 0.0)) * (1.25 if pente < 0.05 else 1.0)
	var rive: String = "f_gris" if car == 3 and style != 0 else "f_poutre"
	var hr: float = 0.34
	var Y := func(p: Vector2) -> float:
		return y1 + pente * (p.dot(dir) - u0) - 0.08
	for i in range(n):
		var a: Vector2 = q[i]
		var b: Vector2 = q[(i + 1) % n]
		if a.distance_to(b) < 0.05:
			continue
		var ya: float = Y.call(a)
		var yb: float = Y.call(b)
		_quad(_st(d, rive), _v3(a, ya), _v3(b, yb), _v3(b, yb + hr), _v3(a, ya + hr))
		_quad(_st(d, "f_neige"), _v3(a, ya + hr), _v3(b, yb + hr), _v3(b, yb + hr + ne), _v3(a, ya + hr + ne))
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(q)
	for k in range(0, tri.size(), 3):
		var a2: Vector2 = q[tri[k]]
		var b2: Vector2 = q[tri[k + 1]]
		var c2: Vector2 = q[tri[k + 2]]
		_tri(_st(d, "f_neige"), _v3(a2, float(Y.call(a2)) + hr + ne), _v3(b2, float(Y.call(b2)) + hr + ne), _v3(c2, float(Y.call(c2)) + hr + ne), true)
		_tri_vers(_st(d, rive), _v3(a2, Y.call(a2)), _v3(b2, Y.call(b2)), _v3(c2, Y.call(c2)), Vector3.DOWN)


## Route déneigée des villages et des accès : chaussée bombée, bas-côtés, bourrelets de neige du chasse-neige, ligne
## blanche sur les grandes. Seulement hors du domaine skiable : ni à moins de R_PISTE m d'une piste, ni au-dessus de
## Z_ROUTES (cols fermés l'hiver), ni les chemins (importance 6).
const R_PISTE: float = 80.0
const Z_ROUTES: float = 2160.0
var sur_piste: Callable = Callable()           # (Vector2) → sur une piste, à la lettre ?
var hors_piste: Callable = Callable()          # (Vector2) → loin des pistes ?
var y_mer: float = 0.0                         # altitude du zéro du relief


## Route : ce qui lit le relief et les pistes (fil principal). Rend [points, profil en long, gardés, largeur, importance], ou [].
func _route_preparer(pts: PackedVector2Array, larg: float, importance: int) -> Array:
	if importance >= 6:
		return []
	var fin: PackedVector2Array = PackedVector2Array()
	for k in range(pts.size() - 1):
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n: int = maxi(1, int(ceil(a.distance_to(b) / 3.0)))
		for i in range(n):
			fin.append(a.lerp(b, float(i) / float(n)))
	fin.append(pts[pts.size() - 1])
	var ok: Array = []
	var ys: PackedFloat32Array = PackedFloat32Array()
	var libre: bool = true
	for kp in range(fin.size()):
		var p: Vector2 = fin[kp]
		var y: float = _sol(p)
		ys.append(y)
		# (piste cherchée tous les 12 m seulement : c'est le plus long)
		if kp % 4 == 0 and y + y_mer < Z_ROUTES:
			libre = true
			for pg in _gares_pres(p):
				if p.distance_to(pg) < R_ROUTE_GARE:
					libre = false
					break
			libre = libre and (not hors_piste.is_valid() or bool(hors_piste.call(p)))
		ok.append(y + y_mer < Z_ROUTES and libre)
	# profil en long lissé : une route ne suit pas chaque bosse
	var yl: PackedFloat32Array = PackedFloat32Array()
	for k2 in range(ys.size()):
		var s0: float = 0.0
		var nb: int = 0
		for j in range(maxi(k2 - 3, 0), mini(k2 + 3, ys.size() - 1) + 1):
			s0 += ys[j]
			nb += 1
		yl.append(maxf(s0 / float(nb), ys[k2] - 0.05) + 0.12)
	if not true in ok:
		return []
	return [fin, yl, ok, larg, importance]


## Barrage : voile de béton extrudé sur son emprise, du fond de la vallée à la crête (le relief est un MNT : la
## retenue et le parement aval y sont du terrain), dessus en route de crête, parapets.
func _barrage(d: Dictionary, pts0: PackedVector2Array) -> void:
	var pts: PackedVector2Array = _orienter(pts0)
	var y_min: float = INF
	var y_max: float = -INF
	for p in pts:
		y_min = minf(y_min, _sol(p))
		y_max = maxf(y_max, _sol(p))
	var y1: float = y_max + 1.5
	var n: int = pts.size()
	d["#teinte"] = {}
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		_quad(_st(d, "beton"), Vector3(a.x, minf(_sol(a), y_min) - 2.0, a.y), Vector3(b.x, minf(_sol(b), y_min) - 2.0, b.y),
			Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))
		_quad(_st(d, "beton"), Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y1 + 1.1, b.y), Vector3(a.x, y1 + 1.1, a.y))
	_toit_plan(d, pts, y1, Vector2.RIGHT, 0.0, 0.0, 0, 0, 0)


func _poser(carres: Dictionary, nom: String, portee: float) -> void:
	for k in carres:
		_poser_cuit(nom, k, _cuire(k, carres[k]), portee)
