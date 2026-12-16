class_name DecorPC
extends Node3D
## Décors détaillés du PC (point 42 de la feuille de route : « routes, barrage du Chevril, bâtiments 3D des villes,
## selon les perfs ») : bâtiments, routes et barrages de l'IGN BD TOPO (tools_decor.py → data/decor/decor.bin,
## Licence Ouverte Etalab 2.0), posés sur le relief, par carrés de CARRE m (une surface par matière et par carré,
## portée de vue réglée). Chalets : soubassement de pierre, murs de mélèze, fenêtres, toit à deux pans enneigé ;
## immeubles et hôtels : crépi, bandeaux de fenêtres à chaque étage, toit plat ou à deux pans ; routes déneigées ;
## barrage du Chevril en béton, parapet sur la crête. Pas dans la PWA (fichier hors du paquet web).

const FICHIER: String = "res://data/station/decor.bin"
const CARRE: float = 600.0
const PORTEE_BATI: float = 2600.0
const PORTEE_ROUTES: float = 1600.0
const H_ETAGE: float = 2.9

var relief: ReliefBuilder = null
var pret: bool = false
var _n_tri: int = 0
var _mats: Dictionary = {}


static func disponible() -> bool:
	return not OS.has_feature("web") and FileAccess.file_exists(DonneesStation.chemin("decor.bin", FICHIER))


func _mat(nom: String) -> Material:
	if not _mats.has(nom):
		match nom:
			"f_bois", "f_bois2", "f_bois3", "f_vert", "f_pierre", "f_crepi", "f_neige", "f_poutre", "f_lauze", "f_gris", "f_vitre", "bord_neige":
				# façades procédurales (facade.gdshader) : [genre, teinte claire, teinte sombre]
				var fp: Array = {"f_bois": [0, Color(0.56, 0.33, 0.16), Color(0.36, 0.19, 0.09)], "f_bois2": [0, Color(0.36, 0.20, 0.11), Color(0.20, 0.11, 0.06)],
					"f_bois3": [0, Color(0.47, 0.38, 0.29), Color(0.30, 0.24, 0.19)], "f_vert": [1, Color(0.50, 0.29, 0.14), Color(0.30, 0.16, 0.08)],
					"f_pierre": [2, Color(0.56, 0.53, 0.48), Color(0.36, 0.34, 0.32)], "f_crepi": [3, Color(0.88, 0.85, 0.78), Color(0.8, 0.78, 0.7)],
					"f_neige": [4, Color.WHITE, Color.WHITE], "f_poutre": [5, Color(0.30, 0.17, 0.09), Color(0.20, 0.11, 0.06)],
					"f_lauze": [6, Color(0.40, 0.39, 0.38), Color(0.24, 0.24, 0.25)], "f_gris": [3, Color(0.60, 0.58, 0.54), Color(0.5, 0.5, 0.5)],
					"f_vitre": [7, Color.WHITE, Color.WHITE], "bord_neige": [4, Color.WHITE, Color.WHITE]}[nom]
				var sm := ShaderMaterial.new()
				sm.shader = load("res://scripts/facade.gdshader")
				sm.set_shader_parameter("genre", fp[0])
				sm.set_shader_parameter("teinte", fp[1])
				sm.set_shader_parameter("teinte2", fp[2])
				_mats[nom] = sm
			"f_guirlande":
				var mg := ShaderMaterial.new()
				mg.shader = load("res://scripts/guirlande.gdshader")
				_mats[nom] = mg
			"route":
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.20, 0.20, 0.21)
				m.roughness = 0.95
				_mats[nom] = m
			"bord_neige":
				var m2 := StandardMaterial3D.new()
				m2.albedo_color = Color(0.93, 0.94, 0.97)
				m2.roughness = 0.9
				_mats[nom] = m2
			_:
				_mats[nom] = RemonteeKit.mat(nom)
	return _mats[nom]


func construire(r: ReliefBuilder) -> void:
	relief = r
	var f: FileAccess = FileAccess.open(DonneesStation.chemin("decor.bin", FICHIER), FileAccess.READ)
	if f == null:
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
		var ys: Vector2 = _sols(pts)
		# (les murs et les toits se calculent hors du fil principal, carré par carré, les plus proches d'abord —
		# _process ; ici, seulement ce qui lit le relief et les lignes)
		var kc: Vector2i = Vector2i(floori(c.x / CARRE), floori(c.y / CARRE))
		if not _bati_a_faire.has(kc):
			_bati_a_faire[kc] = []
		(_bati_a_faire[kc] as Array).append([pts, style, hm, ht, ys.x, ys.y])
		var cd: Vector2i = Vector2i(floori(c.x / CASE_DET), floori(c.y / CASE_DET))
		if not _cases_det.has(cd):
			_cases_det[cd] = []
		(_cases_det[cd] as Array).append([pts, style, hm, ht, ys.x, ys.y])
		if Time.get_ticks_msec() - t0 > 4:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	_n_bati = nb - n_ecartes
	_n_ecartes = n_ecartes
	_n_carres = _bati_a_faire.size()
	_t_lecture = Time.get_ticks_msec() - t_debut
	_lus = true
	var a_tracer: Array = []
	for i2 in range(nr):
		var h2: PackedByteArray = f.get_buffer(4)
		var n2: int = h2.decode_u16(0)
		var larg: float = float(h2[2]) * 0.2
		var pts2: PackedVector2Array = _suite(f, n2)
		var prep: Array = _route_preparer(pts2, larg, int(h2[3]))
		if not prep.is_empty():
			a_tracer.append(prep)
		# (routes hors du domaine skiable seulement ; sur les pistes et en altitude, elles sont sous la neige — 02/12/2026)
		if Time.get_ticks_msec() - t0 > 4:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	for i3 in range(nba):
		var n3: int = f.get_buffer(1)[0]
		var pts3: PackedVector2Array = _suite(f, n3)
		_barrage(_sts(carres, _centre(pts3)), pts3)
	_poser(carres, "Barrage", PORTEE_BATI)
	_n_barrages = nba
	_t_routes = Time.get_ticks_msec() - t_debut
	_routes_boite = [null]
	routes_lues = a_tracer
	routes_pretes = true
	_lancer_routes(a_tracer)


## Routes dessinées, telles que _route_preparer les rend ([points, profil en long, gardés, largeur]) : les passages à
## niveau des trains (Cimes) se posent à leurs croisements avec la voie. `routes_pretes` : toutes lues.
var routes_lues: Array = []
var routes_pretes: bool = false
var _routes_tache: int = -1
var _routes_boite: Array = [null]
var _routes_a_poser: Array = []                # [[carré, tableaux], …]


## (fil de travail) Routes des carrés `garder` (tous si vide), dans l'ordre du fichier, puis les tableaux de chaque
## carré. Un carré reçoit les mêmes tronçons, dans le même ordre, quel que soit le partage des carrés entre tâches.
func _calculer_routes(liste: Array, boite: Array, garder: Dictionary = {}) -> void:
	var routes: Dictionary = {}
	for prep in liste:
		_route_tracer(routes, prep, garder)
	var out: Array = []
	for k in routes:
		out.append([k, _cuire(k, routes[k])])
	boite[0] = out


## Routes sur plusieurs cœurs (16/12/2026 : une seule tâche, 15 s aux 3 Vallées) : carrés répartis entre
## taches_bati() tâches, chacune trace toutes les routes mais n'écrit que ses carrés ; tableaux remis dans l'ordre
## d'une seule tâche (banc_decor_fils).
var _routes_taches: Array = []                 # [[tâche, boîte], …]
var _routes_ordre: Array = []                  # carrés dans l'ordre où une seule tâche les crée


func _lancer_routes(liste: Array) -> void:
	var n: int = taches_bati()
	if n <= 1:
		_routes_tache = WorkerThreadPool.add_task(_calculer_routes.bind(liste, _routes_boite))
		return
	_routes_ordre = carres_routes(liste)
	var parts: Array = []
	for i in range(n):
		parts.append({})
	for j in range(_routes_ordre.size()):
		(parts[j % n] as Dictionary)[_routes_ordre[j]] = true
	for g in parts:
		if (g as Dictionary).is_empty():
			continue
		var b: Array = [null]
		_routes_taches.append([WorkerThreadPool.add_task(_calculer_routes.bind(liste, b, g)), b])
	if _routes_taches.is_empty():
		_routes_tache = WorkerThreadPool.add_task(_calculer_routes.bind(liste, _routes_boite))


## Carrés touchés par les routes, dans l'ordre où _route_tracer les crée.
func carres_routes(liste: Array) -> Array:
	var vus: Dictionary = {}
	for prep in liste:
		var fin: PackedVector2Array = prep[0]
		var ok: Array = prep[2]
		for k3 in range(fin.size() - 1):
			var m: Variant = _milieu_troncon(fin, ok, k3)
			if m != null:
				var k: Vector2i = Vector2i(floori(m.x / CARRE), floori(m.y / CARRE))
				if not vus.has(k):
					vus[k] = true
	return vus.keys()


## Milieu d'un tronçon de route dessiné (null s'il ne l'est pas : hors des parties gardées, ou sans direction).
static func _milieu_troncon(fin: PackedVector2Array, ok: Array, k3: int) -> Variant:
	if not ok[k3] or not ok[k3 + 1]:
		return null
	var pa: Vector2 = fin[k3]
	var pb: Vector2 = fin[k3 + 1]
	if (pb - fin[maxi(k3 - 1, 0)]).normalized() == Vector2.ZERO or (fin[mini(k3 + 2, fin.size() - 1)] - pa).normalized() == Vector2.ZERO:
		return null
	return (pa + pb) * 0.5


## Tâches des routes finies : leurs carrés remis dans l'ordre d'une seule tâche (null si elles tournent encore).
func _routes_finies() -> Variant:
	for t in _routes_taches:
		if not WorkerThreadPool.is_task_completed(int(t[0])):
			return null
	var par_carre: Dictionary = {}
	for t in _routes_taches:
		WorkerThreadPool.wait_for_task_completion(int(t[0]))
		for e in (t[1] as Array)[0]:
			par_carre[e[0]] = e
	_routes_taches.clear()
	var out: Array = []
	for k in _routes_ordre:
		if par_carre.has(k):
			out.append(par_carre[k])
	return out


func _avancer_routes() -> void:
	if not _routes_taches.is_empty():
		var fini: Variant = _routes_finies()
		if fini == null:
			return
		_routes_a_poser = fini
	elif _routes_tache >= 0:
		if not WorkerThreadPool.is_task_completed(_routes_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_routes_tache)
		_routes_tache = -1
		_routes_a_poser = _routes_boite[0]
		_routes_boite = [null]
	if not _routes_a_poser.is_empty():
		var t_pose: int = Time.get_ticks_usec()
		while not _routes_a_poser.is_empty() and Time.get_ticks_usec() - t_pose <= POSE_US:
			var e: Array = _routes_a_poser.pop_back()
			_poser_cuit("Routes", e[0], e[1], PORTEE_ROUTES)
		if _routes_a_poser.is_empty():
			_routes_faites = true
			_t_fin_routes = Time.get_ticks_msec()
			_finir()
	elif not _routes_faites:
		_routes_faites = true
		_t_fin_routes = Time.get_ticks_msec()
		_finir()


## Bâtiments de base, hors du fil principal (08/12/2026) : ils étaient calculés sur le fil principal, 4 ms par image,
## et posés tous ensemble à la fin — dans une vallée de 18 000 bâtiments, une minute à 4 ms de moins par image, sans
## un seul bâtiment à l'écran. Ici : un carré de CARRE m par tâche, TACHES_BATI à la fois, le plus proche de la caméra
## d'abord, posé dès qu'il est prêt (un par image). Autant de tâches que de cœurs libres (16/12/2026 : 3 avant ;
## chaque carré est calculé seul, le même quel que soit le nombre de tâches), --decor-fils=N les impose.
const TACHES_BATI_MAX: int = 8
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


## Carrés prêts posés dans la même image tant que la pose a pris moins de POSE_US (au moins un) : un seul par image
## laissait 733 carrés des 3 Vallées attendre leur tour 12 s à 60 images par seconde, les tâches déjà finies.
const POSE_US: int = 2000


func _avancer_bati() -> void:
	var t_pose: int = Time.get_ticks_usec()
	for i in range(_bati_taches.size() - 1, -1, -1):
		var t: Array = _bati_taches[i]
		if Time.get_ticks_usec() - t_pose > POSE_US or not WorkerThreadPool.is_task_completed(int(t[0])):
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
	while _bati_taches.size() < taches_bati() and not _bati_a_faire.is_empty():
		var best: float = INF
		var choix: Vector2i = Vector2i.ZERO
		for k in _bati_a_faire:
			var dk: float = ((Vector2(k) + Vector2(0.5, 0.5)) * CARRE).distance_squared_to(q)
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
		_batiment(d, e[0], e[1], e[2], e[3], e[4], e[5])
	boite[0] = _cuire(k, d)


## Tableaux d'un carré [centre, [[matière, tableaux], …]] : sommets relatifs au centre du carré (la portée de vue se
## mesure depuis l'origine de l'instance).
func _cuire(k: Vector2i, surfaces: Dictionary) -> Array:
	var c: Vector3 = Vector3((float(k.x) + 0.5) * CARRE, 0.0, (float(k.y) + 0.5) * CARRE)
	var y_moy: float = 0.0
	var out: Array = []
	for m in surfaces:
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
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d_%d" % [nom, k.x, k.y]
	mi.mesh = am
	mi.layers = 1 | Cabin.LAYER_VOIE          # (le soleil n'éclaire que cette couche)
	mi.position = cuit[0]
	mi.visibility_range_end = portee
	mi.visibility_range_end_margin = 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if nom == "Bati" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _finir() -> void:
	if pret or not _routes_faites or not _bati_a_faire.is_empty() or not _bati_taches.is_empty():
		return
	pret = true
	print("[Decor] triangles de base : %d" % _n_tri)
	print("[Decor] %d bâtiments (%d écartés : gares et lignes), %d barrages, %d carrés" % [_n_bati, _n_ecartes, _n_barrages, _n_carres])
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


## Cases (R_ROUTE_GARE m) à portée d'un point de gare, et les points de chacune : la plupart des bâtiments et des
## routes d'une vallée sont loin de toute gare, et n'ont pas à être comparés à chacune (08/12/2026).
const _AUCUNE: Array = []
var _cases_gares: Dictionary = {}              # Vector2i → [Vector2, …]


func _gares_pres(p: Vector2) -> Array:
	return _cases_gares.get(Vector2i(floori(p.x / R_ROUTE_GARE), floori(p.y / R_ROUTE_GARE)), _AUCUNE)


func _relever_gares() -> void:
	_emprises.clear()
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
	return false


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
		if _sur_gare(pts, c):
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
				if Time.get_ticks_msec() - t0 > 4:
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


func _st(d: Dictionary, nom: String) -> SurfaceTool:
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
	if _lus and not pret:
		_avancer_bati()
		if _routes_tache >= 0 or not _routes_taches.is_empty() or not _routes_a_poser.is_empty():
			_avancer_routes()
	if _cases_det.is_empty():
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
		_batiment(d, e[0], e[1], e[2], e[3], e[4], e[5])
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
	_det_pose[_case_tache] = mi


func _exit_tree() -> void:
	if _tache_tri >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_tache_tri)
		_tache_tri = -1
	_bati_a_faire.clear()
	for t in _bati_taches:
		WorkerThreadPool.wait_for_task_completion(int(t[0]))
	_bati_taches.clear()
	if _routes_tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_routes_tache)
		_routes_tache = -1
	for t in _routes_taches:
		WorkerThreadPool.wait_for_task_completion(int(t[0]))
	_routes_taches.clear()
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


## Bâtiment de montagne : soubassement de pierre, étages de planches, poutres d'angle et de plancher, fenêtres à petits
## bois et volets, porte, balcons à barreaux, toit épais à pannes débordantes, neige, cheminée.
func _batiment(d: Dictionary, pts0: PackedVector2Array, style: int, hm: float, ht: float, y_min: float = INF, y_max: float = -INF) -> void:
	var pts: PackedVector2Array = _orienter(pts0)
	var n: int = pts.size()
	if y_max < y_min:
		var ys0: Vector2 = _sols(pts)
		y_min = ys0.x
		y_max = ys0.y
	var y0: float = y_min - 0.6
	var ro: Array = _rect_oriente(pts)
	var surf: float = 0.0
	for i0 in range(n):
		surf += pts[i0].cross(pts[(i0 + 1) % n]) * 0.5
	surf = absf(surf)
	# deux pans si l'emprise remplit presque son rectangle et si la largeur est celle d'un chalet ou d'une résidence
	var plein: bool = surf > 0.82 * 4.0 * float(ro[1]) * float(ro[2])
	var pans: bool = style != 3 and plein and float(ro[2]) < 11.0
	ht = clampf(ht, 0.45 * float(ro[2]), 0.62 * float(ro[2])) if pans else ht
	# (hauteurs LiDAR depuis le sol le plus bas)
	var y1: float = maxf(y_min + hm, y_max + (2.4 if style == 0 else 2.8))
	var tir: int = hash(Vector2i(roundi(pts[0].x), roundi(pts[0].y)))
	var bois: String = ["f_bois", "f_bois2", "f_bois3", "f_bois"][tir % 4]
	var mur: String = bois if style == 0 else (bois if style != 3 else "f_vert")
	var bas: String = "f_pierre"
	var y_soub: float = minf(y_max + (1.3 if style == 0 else 3.0), y1 - 1.2) if style != 3 else y0
	var long_max: float = 0.0
	for i1 in range(n):
		long_max = maxf(long_max, pts[i1].distance_to(pts[(i1 + 1) % n]))
	var porte_faite: bool = false
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var lg: float = a.distance_to(b)
		if lg < 0.05:
			continue
		var base: bool = not bool(d.get("#detail", false))
		if style != 3 and base:
			_quad(_st(d, bas), Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y_soub, b.y), Vector3(a.x, y_soub, a.y))
		if base:
			_quad(_st(d, mur), Vector3(a.x, y_soub, a.y), Vector3(b.x, y_soub, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))
		var t: Vector2 = (b - a) / lg
		var nm: Vector2 = Vector2(-t.y, t.x)             # vers l'extérieur
		if style == 3 or lg < 2.2:
			continue
		# guirlande sous l'avant-toit (un bâtiment sur trois), dessinée par le nuanceur, la nuit seulement
		if base and posmod(tir, 3) == 0 and lg > 3.0:
			_guirlande(d, a, b, nm, y1 - 0.45)
		# poutres : d'angle, sous le toit, et au-dessus de la pierre
		_poutre(d, a, nm, t, y_soub - 0.1, y1, 0.30)
		_lisse(d, a, b, nm, y_soub - 0.12, 0.26, 0.03)
		_lisse(d, a, b, nm, y1 - 0.26, 0.26, 0.12)
		if lg < 3.0:
			continue
		var nf: int = maxi(1, int(lg / (2.9 if style == 0 else 3.1)))
		var etages: int = maxi(1, int((y1 - y_max - 0.2) / H_ETAGE))
		for e in range(etages):
			var yb: float = y_max + 0.95 + float(e) * H_ETAGE
			if yb + 1.15 > y1 - 0.35:
				break
			var balcon: bool = lg > 5.5 and (e > 0 or style == 0) and (e > 0 or lg > 0.8 * long_max) and etages > 1 and e > 0
			if e > 0:
				_lisse(d, a, b, nm, yb - 1.10, 0.20, 0.07)
			for k in range(nf):
				var u: float = (float(k) + 0.5) * lg / float(nf)
				if e == 0 and not porte_faite and lg > 0.75 * long_max and k == nf / 2:
					porte_faite = true
					_porte(d, a + t * u, t, nm, yb - 0.95, style)
					continue
				_fenetre(d, a + t * u, t, nm, yb - (0.75 if balcon else 0.0), 0.52 if style == 0 else 0.62, 1.15 + (0.75 if balcon else 0.0), style == 0 or tir % 2 == 0)
			if balcon:
				_balcon(d, a + t * 0.35, b - t * 0.35, nm, yb - 0.80, 1.25)
	if pans:
		_toit_deux_pans(d, pts, y1, ht, style, mur, tir)
	else:
		_toit_plat(d, pts, y1)


func _boite(d: Dictionary, mat: String, o: Vector3, x: Vector3, y: Vector3, z: Vector3, det: bool = false) -> void:
	if det != bool(d.get("#detail", false)):
		return
	# (o : un coin ; x, y, z : arêtes ; six faces tournées vers l'extérieur)
	var st: SurfaceTool = _st(d, mat)
	var c: Vector3 = o + (x + y + z) * 0.5
	for f in [[o, x, y], [o + z, x, y], [o, y, z], [o + x, y, z], [o, z, x], [o + y, z, x]]:
		var p: Vector3 = f[0]
		var e1: Vector3 = f[1]
		var e2: Vector3 = f[2]
		var nf: Vector3 = e1.cross(e2)
		if nf.dot(p + (e1 + e2) * 0.5 - c) > 0.0:
			_quad(st, p, p + e1, p + e1 + e2, p + e2)
		else:
			_quad(st, p, p + e2, p + e1 + e2, p + e1)


static func _v3(q: Vector2, y: float) -> Vector3:
	return Vector3(q.x, y, q.y)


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


## Fenêtre : encadrement de bois, vitre, petits bois, appui, volets ouverts.
func _fenetre(d: Dictionary, p: Vector2, t: Vector2, nm: Vector2, y: float, w: float, h: float, volets: bool) -> void:
	_panneau(d, "f_vitre", p + nm * 0.035, t, w, y, y + h)
	for e in [[-w - 0.09, 0.10, -0.06, h + 0.12], [w - 0.01, 0.10, -0.06, h + 0.12]]:
		_boite(d, "f_poutre", _v3(p + t * float(e[0]), y + float(e[2])), _v3(t * float(e[1]), 0.0), Vector3(0, float(e[3]), 0), _v3(nm * 0.09, 0.0), true)
	_boite(d, "f_poutre", _v3(p - t * (w + 0.16), y + h), _v3(t * (2.0 * w + 0.32), 0.0), Vector3(0, 0.16, 0), _v3(nm * 0.13, 0.0), true)
	_boite(d, "f_poutre", _v3(p - t * (w + 0.16), y - 0.12), _v3(t * (2.0 * w + 0.32), 0.0), Vector3(0, 0.10, 0), _v3(nm * 0.18, 0.0), true)
	# petits bois
	_boite(d, "cabine_blanche", _v3(p - t * 0.03, y), _v3(t * 0.06, 0.0), Vector3(0, h, 0), _v3(nm * 0.06, 0.0), true)
	_boite(d, "cabine_blanche", _v3(p - t * w, y + h * 0.60), _v3(t * 2.0 * w, 0.0), Vector3(0, 0.05, 0), _v3(nm * 0.055, 0.0), true)
	if volets:
		for sx in [-1.0, 1.0]:
			var q: Vector2 = p + t * (float(sx) * (w + 0.10 + w * 0.5) - w * 0.5)
			_boite(d, "f_vert", _v3(q, y - 0.04), _v3(t * w, 0.0), Vector3(0, h + 0.08, 0), _v3(nm * 0.07, 0.0), true)
			for yv in [0.18, 0.78]:
				_boite(d, "f_poutre", _v3(q, y + h * float(yv)), _v3(t * w, 0.0), Vector3(0, 0.09, 0), _v3(nm * 0.10, 0.0), true)


## Porte pleine sous son auvent.
func _porte(d: Dictionary, p: Vector2, t: Vector2, nm: Vector2, y: float, style: int) -> void:
	var w: float = 0.55 if style == 0 else 0.95
	_panneau(d, "f_vert" if style == 0 else "f_vitre", p + nm * 0.05, t, w, y, y + 2.15)
	for sx in [-1.0, 1.0]:
		_boite(d, "f_poutre", _v3(p + t * (float(sx) * (w + 0.07) - 0.08), y), _v3(t * 0.16, 0.0), Vector3(0, 2.25, 0), _v3(nm * 0.14, 0.0), true)
	_boite(d, "f_poutre", _v3(p - t * (w + 0.5), y + 2.35), _v3(t * (2.0 * w + 1.0), 0.0), Vector3(0, 0.12, 0), _v3(nm * 1.1, 0.0), true)
	_boite(d, "f_neige", _v3(p - t * (w + 0.5), y + 2.47), _v3(t * (2.0 * w + 1.0), 0.0), Vector3(0, 0.20, 0), _v3(nm * 1.1, 0.0), true)


func _panneau(d: Dictionary, mat: String, p: Vector2, t: Vector2, w: float, y0: float, y1: float, det: bool = false) -> void:
	if det != bool(d.get("#detail", false)):
		return
	var a: Vector2 = p - t * w
	var b: Vector2 = p + t * w
	_quad(_st(d, mat), Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))


## Balcon : plancher sur corbeaux, barreaux découpés, main courante, neige sur la lisse.
func _balcon(d: Dictionary, a: Vector2, b: Vector2, nm: Vector2, y: float, prof: float) -> void:
	var l: float = a.distance_to(b)
	var t: Vector2 = (b - a) / l
	_boite(d, "f_poutre", _v3(a, y - 0.14), _v3(b - a, 0.0), Vector3(0, 0.14, 0), _v3(nm * prof, 0.0))
	var nc: int = maxi(2, int(l / 2.6))
	for k in range(nc + 1):
		var q: Vector2 = a + t * (l * float(k) / float(nc) - 0.08)
		_boite(d, "f_poutre", _v3(q, y - 0.36), _v3(t * 0.16, 0.0), Vector3(0, 0.22, 0), _v3(nm * (prof - 0.15), 0.0), true)
		_boite(d, "f_poutre", _v3(q + nm * (prof - 0.12), y), _v3(t * 0.12, 0.0), Vector3(0, 1.02, 0), _v3(nm * 0.12, 0.0), true)
	for e in [[0.10, 0.10], [0.96, 0.10]]:
		_boite(d, "f_poutre", _v3(a + nm * (prof - 0.11), y + float(e[0])), _v3(b - a, 0.0), Vector3(0, float(e[1]), 0), _v3(nm * 0.10, 0.0))
	_boite(d, "f_neige", _v3(a + nm * (prof - 0.12), y + 1.06), _v3(b - a, 0.0), Vector3(0, 0.07, 0), _v3(nm * 0.13, 0.0))
	# barreaux (planches larges, un jour sur deux)
	if not bool(d.get("#detail", false)):
		return
	var nb: int = int(l / 0.30)
	for k2 in range(nb):
		var q2: Vector2 = a + t * (l * (float(k2) + 0.5) / float(nb)) + nm * (prof - 0.06)
		_panneau(d, "f_vert", q2, t, 0.09, y + 0.20, y + 0.96, true)
		_panneau(d, "f_vert", q2 - nm * 0.02, -t, 0.09, y + 0.20, y + 0.96, true)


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


## Toit à deux pans : chevrons et pannes apparents sous le débord, rives épaisses, lauze en bas de pente, manteau de
## neige, pignons de planches verticales avec leur lucarne, cheminée de pierre coiffée.
func _toit_deux_pans(d: Dictionary, pts: PackedVector2Array, y1: float, ht: float, style: int, mur: String, tir: int) -> void:
	var r: Array = _rect_oriente(pts)
	var c: Vector2 = r[0]
	var L: float = r[1]
	var W: float = r[2]
	var deb: float = 1.25 if style == 0 else 0.9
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
	var ep: float = 0.22
	var ne: float = 0.42 if tir % 2 == 0 else 0.55
	for s in [-1.0, 1.0]:
		var bas: Vector3 = P.call(-hl, s * hw, ye)
		var haut: Vector3 = P.call(-hl, 0.0, yr)
		var lon: Vector3 = (P.call(hl, 0.0, yr) as Vector3) - haut
		# voligeage (dessous, rives, égout) puis neige, un peu en retrait de l'égout (lauzes visibles)
		_boite(d, "f_poutre", bas, lon, haut - bas, Vector3(0, ep, 0))
		_boite(d, "f_lauze", bas + Vector3(0, ep, 0), lon, (haut - bas) * 0.10, Vector3(0, 0.06, 0))
		var b2: Vector3 = bas + (haut - bas) * 0.07 + Vector3(0, ep, 0) + lon.normalized() * 0.12
		_boite(d, "f_neige", b2, lon - lon.normalized() * 0.24, haut - bas - (haut - bas) * 0.07, Vector3(0, ne, 0))
		# chevrons sous l'égout
		var nch: int = int(2.0 * hl / 1.1)
		for k in range(nch + 1):
			var u: float = lerpf(-hl + 0.15, hl - 0.15, float(k) / float(nch))
			var p0: Vector3 = P.call(u - 0.06, s * hw, ye - 0.14)
			var p1: Vector3 = P.call(u - 0.06, s * (W - 0.1), ye - 0.14 + (deb + 0.1) * pente)
			_boite(d, "f_poutre", p0, _v3(ax * 0.12, 0.0), p1 - p0, Vector3(0, 0.14, 0), true)
	# pannes qui dépassent des pignons, faîtière comprise
	for su in [-1.0, 1.0]:
		for v in [0.0, -0.5 * W, 0.5 * W, -W, W]:
			var yv: float = yr - absf(v) * pente - 0.30
			var o: Vector3 = P.call(su * (L - 0.2), float(v) - 0.11, yv)
			_boite(d, "f_poutre", o, _v3(ax * su * (deb + 0.1), 0.0), _v3(nr * 0.22, 0.0), Vector3(0, 0.28, 0), true)
		# pignon
		var g0: Vector3 = P.call(su * L, -W, y1)
		var g1: Vector3 = P.call(su * L, W, y1)
		var g2: Vector3 = P.call(su * L, 0.0, yr)
		var mp: String = "f_vert" if mur != "f_crepi" else "f_bois"
		if bool(d.get("#detail", false)):
			pass
		elif su > 0.0:
			_tri(_st(d, mp), g0, g2, g1)
		else:
			_tri(_st(d, mp), g0, g1, g2)
		# lucarne du pignon, poinçon et entrait
		var nm: Vector2 = ax * su
		var t: Vector2 = Vector2(nm.y, -nm.x)
		var pc: Vector2 = c + ax * (su * L)
		_boite(d, "f_poutre", P.call(su * (L + 0.02), -W, y1 - 0.05), _v3(nr * 2.0 * W, 0.0), Vector3(0, 0.28, 0), _v3(nm * 0.14, 0.0))
		if ht > 2.0:
			_fenetre(d, pc, t, nm, y1 + 0.55, 0.45, minf(1.0, ht - 1.3), false)
			if style == 0 and W > 3.5:
				_balcon(d, pc - t * W * 0.45, pc + t * W * 0.45, nm, y1 - 0.02, 1.1)
	# cheminée
	if style == 0 or tir % 3 == 0:
		var pu: float = (0.35 if tir % 2 == 0 else -0.3) * L
		var pv: float = 0.35 * W
		var yc: float = yr - pv * pente
		_boite(d, "f_pierre", P.call(pu - 0.4, pv - 0.35, yc - 0.3), _v3(ax * 0.8, 0.0), _v3(nr * 0.7, 0.0), Vector3(0, ht * 0.35 + 1.5, 0))
		var ych: float = yc - 0.3 + ht * 0.35 + 1.5
		_boite(d, "f_lauze", P.call(pu - 0.55, pv - 0.5, ych + 0.22), _v3(ax * 1.1, 0.0), _v3(nr * 1.0, 0.0), Vector3(0, 0.09, 0))
		_boite(d, "f_neige", P.call(pu - 0.5, pv - 0.45, ych + 0.31), _v3(ax * 1.0, 0.0), _v3(nr * 0.9, 0.0), Vector3(0, 0.20, 0))
		for sq in [[-0.36, -0.31], [0.26, -0.31], [-0.36, 0.21], [0.26, 0.21]]:
			_boite(d, "f_pierre", P.call(pu + float(sq[0]), pv + float(sq[1]), ych), _v3(ax * 0.12, 0.0), _v3(nr * 0.12, 0.0), Vector3(0, 0.23, 0))


## Toit plat (grandes résidences) : neige sur l'emprise triangulée, bandeau de bois en débord.
func _toit_plat(d: Dictionary, pts: PackedVector2Array, y1: float) -> void:
	var n: int = pts.size()
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	for k in range(0, tri.size() if not bool(d.get("#detail", false)) else 0, 3):
		_tri(_st(d, "f_neige"), _v3(pts[tri[k]], y1 + 0.50), _v3(pts[tri[k + 1]], y1 + 0.50), _v3(pts[tri[k + 2]], y1 + 0.50), true)
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var lg: float = a.distance_to(b)
		if lg < 0.05:
			continue
		var t: Vector2 = (b - a) / lg
		var nm: Vector2 = Vector2(-t.y, t.x)
		_boite(d, "f_poutre", _v3(a - t * 0.3, y1 - 0.15), _v3(t * (lg + 0.6), 0.0), Vector3(0, 0.45, 0), _v3(nm * 0.55, 0.0))
		_boite(d, "f_neige", _v3(a - t * 0.2, y1 + 0.30), _v3(t * (lg + 0.4), 0.0), Vector3(0, 0.20, 0), _v3(nm * 0.42, 0.0))


## Route déneigée des villages et des accès : chaussée bombée, bas-côtés, bourrelets de neige du chasse-neige, ligne
## blanche sur les grandes. Seulement hors du domaine skiable : ni à moins de R_PISTE m d'une piste, ni au-dessus de
## Z_ROUTES (cols fermés l'hiver), ni les chemins (importance 6).
const R_PISTE: float = 80.0
const Z_ROUTES: float = 2160.0
var hors_piste: Callable = Callable()          # (Vector2) → loin des pistes ?
var y_mer: float = 0.0                         # altitude du zéro du relief


## Route : ce qui lit le relief et les pistes (fil principal). Rend [points, profil en long, gardés, largeur], ou [].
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
	return [fin, yl, ok, larg]


## Route : sa chaussée et ses bourrelets de neige (fil de travail).
func _route_tracer(routes: Dictionary, prep: Array, garder: Dictionary = {}) -> void:
	var fin: PackedVector2Array = prep[0]
	var yl: PackedFloat32Array = prep[1]
	var ok: Array = prep[2]
	var larg: float = prep[3]
	var demi: float = maxf(larg, 4.0) * 0.5
	# [écart intérieur, extérieur, matière, hauteur intérieure, extérieure]
	var bandes: Array = [[0.0, demi, "route", 0.06, 0.0], [demi, demi + 0.5, "bord_neige", 0.0, 0.05],
		[demi + 0.5, demi + 1.3, "bord_neige", 0.05, 0.75], [demi + 1.3, demi + 2.6, "bord_neige", 0.75, -0.5]]
	if larg >= 6.0:
		bandes.append([0.0, 0.07, "cabine_blanche", 0.085, 0.083])
	for k3 in range(fin.size() - 1):
		if not ok[k3] or not ok[k3 + 1]:
			continue
		var pa: Vector2 = fin[k3]
		var pb: Vector2 = fin[k3 + 1]
		var ta: Vector2 = (pb - fin[maxi(k3 - 1, 0)]).normalized()
		var tb: Vector2 = (fin[mini(k3 + 2, fin.size() - 1)] - pa).normalized()
		if ta == Vector2.ZERO or tb == Vector2.ZERO:
			continue
		var oa: Vector2 = Vector2(-ta.y, ta.x)
		var ob: Vector2 = Vector2(-tb.y, tb.x)
		var m: Vector2 = (pa + pb) * 0.5
		if not garder.is_empty() and not garder.has(Vector2i(floori(m.x / CARRE), floori(m.y / CARRE))):
			continue
		var d: Dictionary = _sts(routes, m)
		for e in bandes:
			for s in [-1.0, 1.0]:
				var v: Array = []
				for w in [[pa, oa, yl[k3], 0], [pa, oa, yl[k3], 1], [pb, ob, yl[k3 + 1], 1], [pb, ob, yl[k3 + 1], 0]]:
					var q: Vector2 = (w[0] as Vector2) + (w[1] as Vector2) * (float(e[int(w[3])]) * float(s))
					v.append(Vector3(q.x, float(w[2]) + float(e[3 + int(w[3])]), q.y))
				_quad_haut(_st(d, String(e[2])), v[0], v[1], v[2], v[3])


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
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		_quad(_st(d, "beton"), Vector3(a.x, minf(_sol(a), y_min) - 2.0, a.y), Vector3(b.x, minf(_sol(b), y_min) - 2.0, b.y),
			Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))
		_quad(_st(d, "beton"), Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y1 + 1.1, b.y), Vector3(a.x, y1 + 1.1, a.y))
	_toit_plat(d, pts, y1)


func _poser(carres: Dictionary, nom: String, portee: float) -> void:
	for k in carres:
		_poser_cuit(nom, k, _cuire(k, carres[k]), portee)
