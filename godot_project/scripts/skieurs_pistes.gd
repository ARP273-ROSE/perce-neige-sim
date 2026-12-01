## Skieurs sur les pistes (16/11/2026, retour d'utilisateur : « on met des gens que dans le funi Perce-Neige et
## nulle part ailleurs sur d'autres remontées ou pistes »). Des skieurs descendent les pistes balisées autour de
## la caméra : chacun suit l'axe d'une piste (PistesDonnees) vers le bas, en virages réguliers de part et d'autre
## de l'axe, à sa vitesse ; au bout, il enchaîne sur une piste qui part de là, sinon il réapparaît ailleurs.
## Nombre selon l'heure (OccupationRemontees.affluence_pistes), rien au-delà de PORTEE ; ils apparaissent entre
## APPARITION_MIN et PORTEE de la caméra (pas sous les yeux du joueur). Corps et skis : un MultiMesh par maillage,
## mis à jour à chaque image.
## Des skieurs de toutes sortes (retour d'essai PC/PWA du 01/12/2026 : « des filles et des garçons, des compétiteurs, des
## moniteurs ESF rouges avec des élèves qui suivent en serpent, des gens pas très doués en chasse-neige ou tombés par
## terre déchaussés ; les phrases sarcastiques quand on les croise ») : filles (queue de cheval, cheveux longs) et
## garçons ; compétiteurs (combinaison, dossard, rapides, virages serrés et très inclinés) ; moniteur ESF (tout en
## rouge) suivi de ses élèves, petits, à 5 m l'un de l'autre DANS SA TRACE ; débutants en chasse-neige, lents ;
## skieurs à terre, couchés sur le flanc, skis posés à côté. Le type passe au nuanceur par INSTANCE_CUSTOM.a.
class_name SkieursPistes
extends Node3D

const PORTEE: float = 300.0
const APPARITION_MIN: float = 120.0
const PAS_ECH: float = 25.0                # échantillons des axes de pistes (m)
const CASE_ECH: float = 200.0

var relief: ReliefBuilder = null
var _axes: Array = []                     # PackedVector2Array par piste
var _longs: Array = []                    # PackedFloat32Array : abscisse cumulée de chaque sommet
var _ech_cases: Dictionary = {}           # Vector2i → [[piste, abscisse, point 2D], …]
var _agents: Array = []                   # Dictionary par skieur actif
var _mmi: Array = []                      # MM_* : corps (garçons, filles), skis, cuisses, tibias (2 places par skieur), skis posés
var _pose: Dictionary = {}                # bassin, hanches, longueurs (SkieurMesh.pose_chaussee)
var _pose_chasse: Dictionary = {}         # même chose, en chasse-neige (débutants)
## Parcours de course (TracesCourse) : {pts, l, v, disc, zone (Rect2), actif} ; leurs compétiteurs à dossard suivent la
## trajectoire des portes, en plus de la foule (retour d'essai PC/PWA du 01/12/2026).
var parcours: Array = []
var _coureurs: Array = []                 # {parc, s, v, fille, dossard, attente}
var _dossards: Array = []                 # Node3D par coureur dessiné : plastron blanc et numéro, devant et dans le dos
## (retour d'essai PC/PWA du 01/12/2026 : « je ne vois pas les vrais compétiteurs passer dans le tracé » — à 2 par
## tracé et 12 s d'attente, un passage toutes les 40 s environ ; 5 en piste, départs rapprochés)
const COUREURS_PAR_PARCOURS: int = 5
const ATTENTE_DEPART: float = 3.0         # s entre l'arrivée d'un coureur et son nouveau départ (dossard suivant)
const MM_SKIS: int = 4
const MM_CUISSES: int = 5
const MM_TIBIAS: int = 6
const MM_POSES: int = 7                   # skis posés à côté des skieurs tombés
## Type (INSTANCE_CUSTOM.a, lu par skieur.gdshader) : 1 skieur, 2 moniteur ESF, 3 compétiteur, 4 élève ESF.
const CODE: Dictionary = {"normal": 1.0, "debutant": 1.0, "tombe": 1.0, "esf": 2.0, "comp": 3.0, "eleve": 4.0}
const ECHELLE_ELEVE: float = 0.62
const PAS_ELEVES: float = 5.0             # m entre deux élèves, dans la trace du moniteur
## On croise un skieur particulier à moins de R_PIQUE : une pique, au plus une toutes les ATTENTE_PIQUE s.
const R_PIQUE: float = 16.0
const ATTENTE_PIQUE: float = 25.0
signal croise(type: String)
var _t_pique: float = 0.0
## Type imposé à chaque nouveau skieur (captures, bancs) ; "" : au hasard.
var type_force: String = ""
var _dernier_croise: int = -1
var _rng := RandomNumberGenerator.new()
var _t_maj: float = 0.0
var n_voulu: int = 0
var _n_ids: int = 0
var positions: PackedVector3Array = PackedVector3Array()     # pieds des skieurs dessinés (bancs)
## Tampons des MultiMesh (12 flottants de transformée + 4 de couleur par place), écrits d'un coup à chaque image :
## deux set_instance_transform par skieur pesaient autant que le reste (relevé du cœur, 17/11/2026).
var _tampons: Array = []
## Nuit (0..1, posé par main : CycleJour « eclairage ») : pistes fermées, mais un ou deux skieurs nocturnes, rares,
## descendent quand même, frontale allumée (19/11/2026).
var nuit: float = 0.0
## Forcer n skieurs nocturnes (bancs, captures) ; −1 : selon l'heure.
var nocturnes_forces: int = -1
var _frontales: Array = []                # Frontale (lumière sur le plus proche seulement)


## Skieurs nocturnes voulus : un tirage par tranche de 20 min (sans hasard d'une partie à l'autre), souvent aucun,
## parfois un, rarement deux.
func n_nocturnes() -> int:
	if nocturnes_forces >= 0:
		return nocturnes_forces
	if nuit < 0.5:
		return 0
	var r: float = float(hash(int(HeureJeu.unix_utc() / 1200.0)) & 0xFFFF) / 65535.0
	return 2 if r < 0.12 else (1 if r < 0.45 else 0)


static func n_max() -> int:
	if PerfManager.allege or OS.has_feature("web"):
		return 18
	if PerfManager.cran_courant >= 5:
		return 30
	return 60


## Places des MultiMesh : la foule (n_max), plus les élèves des groupes ESF et les coureurs des tracés.
static func _capacite() -> int:
	return n_max() * 2


func _n_eleves() -> int:
	var n: int = 0
	for a in _agents:
		if a.has("suit"):
			n += 1
	return n


func preparer(r: ReliefBuilder) -> void:
	relief = r
	_rng.seed = 2026
	for i in range(PistesDonnees.PISTES.size()):
		var a: PackedVector2Array = PistesDonnees.axe(i)
		_axes.append(a)
		var l: PackedFloat32Array = PackedFloat32Array([0.0])
		for k in range(1, a.size()):
			l.append(l[k - 1] + a[k - 1].distance_to(a[k]))
		_longs.append(l)
		if a.size() < 2 or l[l.size() - 1] < 60.0:
			continue
		var s: float = PAS_ECH * 0.5
		while s < l[l.size() - 1] - 20.0:
			var q: Vector2 = _point(i, s)
			var c: Vector2i = Vector2i(floori(q.x / CASE_ECH), floori(q.y / CASE_ECH))
			if not _ech_cases.has(c):
				_ech_cases[c] = []
			(_ech_cases[c] as Array).append([i, s, q])
			s += PAS_ECH
	var mat: ShaderMaterial = SkieurMesh.materiau()
	# (corps sans jambes ; skis chaussés, cuisses et tibias posés comme ceux du joueur : SkieurMesh.poser_carve —
	# demande d'utilisateur du 28/11/2026 : « le ski c'est beaucoup mieux, les skieurs auto peuvent faire pareil »)
	var sq: Dictionary = SkieurMesh.squelette_glisse()
	sq["sans_tibias"] = true
	_pose = SkieurMesh.pose_chaussee(sq)
	var sqc: Dictionary = SkieurMesh.squelette_chasse()
	sqc["sans_tibias"] = true
	_pose_chasse = SkieurMesh.pose_chaussee(sqc)
	var maill: Array = [SkieurMesh.passager_squelette(sq, "skis", "casque", mat),
		SkieurMesh.passager_squelette(sq, "skis", "bonnet", mat),
		SkieurMesh.passager_squelette(sq, "skis", "casque_f", mat),
		SkieurMesh.passager_squelette(sq, "skis", "bonnet_f", mat), SkieurMesh.skis_aux_pieds(mat, 0.0, true, true),
		SkieurMesh.cuisse(mat), SkieurMesh.tibia(mat), SkieurMesh.skis_aux_pieds(mat, 0.0, false, true)]
	var nm: int = _capacite()
	for k in range(maill.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = maill[k]
		var ni: int = nm if k < MM_SKIS else (8 if k == MM_POSES else 2 * nm)
		mm.instance_count = ni
		var tp: PackedFloat32Array = PackedFloat32Array()
		tp.resize(ni * 16)
		var cj: Color = Color.WHITE
		for j in range(ni):
			if k < MM_SKIS or j % 2 == 0:
				cj = Color(_rng.randf(), _rng.randf(), _rng.randf(), 1.0)
			mm.set_instance_custom_data(j, cj)
			tp[j * 16] = 1.0
			tp[j * 16 + 5] = 1.0
			tp[j * 16 + 10] = 1.0
			tp[j * 16 + 12] = cj.r
			tp[j * 16 + 13] = cj.g
			tp[j * 16 + 14] = cj.b
			tp[j * 16 + 15] = cj.a
		_tampons.append(tp)
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "Skieurs%d" % k
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = PORTEE
		mi.top_level = true
		add_child(mi)
		_mmi.append(mi)


func _point(i: int, s: float) -> Vector2:
	var a: PackedVector2Array = _axes[i]
	var l: PackedFloat32Array = _longs[i]
	s = clampf(s, 0.0, l[l.size() - 1])
	var k: int = l.bsearch(s, true) - 1
	k = clampi(k, 0, a.size() - 2)
	var t: float = (s - l[k]) / maxf(l[k + 1] - l[k], 1e-3)
	return a[k].lerp(a[k + 1], t)


func _hauteur(q: Vector2) -> float:
	return relief.hauteur_sol(q.x, q.y) if relief != null else 0.0


## Sens de la descente au point s de la piste i : +1 si l'abscisse croissante descend.
func _sens(i: int, s: float) -> float:
	var l: float = (_longs[i] as PackedFloat32Array)[(_longs[i] as PackedFloat32Array).size() - 1]
	var a: float = clampf(s - 15.0, 0.0, l)
	var b: float = clampf(s + 15.0, 0.0, l)
	return 1.0 if _hauteur(_point(i, b)) <= _hauteur(_point(i, a)) else -1.0


## Échantillons de piste entre r0 et r1 de c (2D).
func _echantillons(c: Vector2, r0: float, r1: float) -> Array:
	var out: Array = []
	var c0: Vector2i = Vector2i(floori((c.x - r1) / CASE_ECH), floori((c.y - r1) / CASE_ECH))
	var c1: Vector2i = Vector2i(floori((c.x + r1) / CASE_ECH), floori((c.y + r1) / CASE_ECH))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for e in _ech_cases.get(Vector2i(cx, cz), []):
				var d: float = (e[2] as Vector2).distance_to(c)
				if d >= r0 and d <= r1:
					out.append(e)
	return out


func _nouvel_agent(c: Vector2, r0: float) -> Dictionary:
	var ech: Array = _echantillons(c, r0, PORTEE)
	if ech.is_empty():
		return {}
	var e: Array = ech[_rng.randi_range(0, ech.size() - 1)]
	var i: int = e[0]
	var s: float = e[1]
	var coul: int = int(PistesDonnees.PISTES[i][1])
	# vitesse selon la piste (verte à noire) et le skieur ; virages : amplitude et période
	var v: float = _rng.randf_range(5.0, 9.0) + 1.5 * float(maxi(coul, 0))
	_n_ids += 1
	var ag: Dictionary = {"id": _n_ids, "i": i, "s": s, "sens": _sens(i, s), "v": v,
		"amp": _rng.randf_range(3.0, PistesDonnees.LARGEUR * 0.35), "per": _rng.randf_range(16.0, 32.0),
		"ph": _rng.randf() * TAU, "dec": _rng.randf_range(-3.0, 3.0), "casque": _rng.randf() < 0.72,
		"fille": _rng.randf() < 0.45, "type": "normal", "ech": 1.0}
	var r: float = _rng.randf()
	if type_force != "":
		r = {"comp": 0.0, "esf": 0.10, "debutant": 0.20, "tombe": 0.29, "normal": 0.9}.get(type_force, 0.9)
		coul = 2 if type_force != "esf" else 1
	if r < 0.07 and coul >= 2:
		# compétiteur : rapide, virages courts et très inclinés
		ag["type"] = "comp"
		ag["casque"] = true
		ag["v"] = _rng.randf_range(15.0, 21.0)
		ag["amp"] = _rng.randf_range(2.5, 4.0)
		ag["per"] = _rng.randf_range(9.0, 12.0)
	elif r < 0.17 and coul <= 2:
		ag["type"] = "esf"
		ag["casque"] = true
		ag["v"] = _rng.randf_range(4.0, 6.0)
		ag["amp"] = _rng.randf_range(3.0, 5.0)
		ag["per"] = _rng.randf_range(14.0, 18.0)
	elif r < 0.27:
		ag["type"] = "debutant"
		ag["v"] = _rng.randf_range(2.5, 4.0)
		ag["amp"] = _rng.randf_range(1.0, 3.0)
		ag["per"] = _rng.randf_range(10.0, 16.0)
	elif r < 0.31 or type_force == "tombe":
		ag["type"] = "tombe"
		ag["v"] = 0.0
		ag["casque"] = _rng.randf() < 0.5
	return ag


## Élèves du moniteur `chef` : de 3 à 6, dans sa trace, PAS_ELEVES m derrière l'un l'autre.
func _eleves(chef: Dictionary) -> Array:
	var out: Array = []
	for k in range(_rng.randi_range(3, 6)):
		_n_ids += 1
		var e: Dictionary = chef.duplicate()
		e["id"] = _n_ids
		e["type"] = "eleve"
		e["suit"] = int(chef["id"])
		e["rang"] = k + 1
		e["ech"] = ECHELLE_ELEVE
		e["casque"] = true
		e["fille"] = _rng.randf() < 0.5
		e.erase("q")
		out.append(e)
	return out


## Au bout de sa piste : une autre piste qui part à moins de 30 m, vers le bas ; sinon rien.
func _enchainer(ag: Dictionary) -> bool:
	var q: Vector2 = _point(int(ag["i"]), float(ag["s"]))
	var best: Array = []
	for e in _echantillons(q, 0.0, 30.0):
		if int(e[0]) == int(ag["i"]):
			continue
		var sn: float = _sens(int(e[0]), float(e[1]))
		var l: PackedFloat32Array = _longs[int(e[0])]
		var reste: float = (l[l.size() - 1] - float(e[1])) if sn > 0.0 else float(e[1])
		if reste > 80.0:
			best = [e[0], e[1], sn]
			break
	if best.is_empty():
		return false
	ag["i"] = best[0]
	ag["s"] = best[1]
	ag["sens"] = best[2]
	return true


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("skieurs_pistes", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	if relief == null or _mmi.is_empty() or not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var pc: Vector3 = cam.global_position
	var c: Vector2 = Vector2(pc.x, pc.z)
	_t_maj -= delta
	if _t_maj <= 0.0:
		_t_maj = 2.0
		n_voulu = mini(int(round(float(n_max()) * OccupationRemontees.affluence_pistes())),
			(_mmi[0] as MultiMeshInstance3D).multimesh.instance_count)
		if n_voulu == 0:
			n_voulu = n_nocturnes()
	# trop loin ou en trop : retirés ; manquants : ajoutés hors de la vue proche
	for k in range(_agents.size() - 1, -1, -1):
		# (position de l'image précédente, gardée au dessin)
		var q0: Vector2 = _agents[k]["q"] if _agents[k].has("q") else _point(int(_agents[k]["i"]), float(_agents[k]["s"]))
		if q0.distance_to(c) > PORTEE + 20.0:
			_agents.remove_at(k)
	# en trop : on compte les skieurs libres seulement (les élèves suivent leur moniteur sans compter : retirés en
	# trop, ils disparaissaient dès leur arrivée — « je ne vois pas grand monde derrière les moniteurs », 01/12/2026)
	var n_libres: int = 0
	for k1 in range(_agents.size()):
		if _agents[k1].has("suit"):
			continue
		n_libres += 1
		if n_libres > n_voulu:
			_agents[k1]["retirer"] = true
	for k in range(_agents.size() - 1, -1, -1):
		if _agents[k].has("retirer"):
			_agents.remove_at(k)
	# (élèves dont le moniteur est parti : partis aussi)
	var vivants: Dictionary = {}
	for ag0 in _agents:
		vivants[int(ag0["id"])] = ag0
	for k0 in range(_agents.size() - 1, -1, -1):
		if _agents[k0].has("suit") and not vivants.has(int(_agents[k0]["suit"])):
			_agents.remove_at(k0)
	var essais: int = 0
	while _agents.size() - _n_eleves() < n_voulu and essais < 4:
		essais += 1
		var ag: Dictionary = _nouvel_agent(c, APPARITION_MIN if not _agents.is_empty() or n_voulu < 2 else 0.0)
		if ag.is_empty():
			continue
		if String(ag["type"]) == "tombe" and _agents.filter(func(a): return String(a["type"]) == "tombe").size() >= 2:
			ag["type"] = "normal"
			ag["v"] = _rng.randf_range(5.0, 9.0)
		_agents.append(ag)
		if String(ag["type"]) == "esf":
			var el: Array = _eleves(ag)
			el.resize(clampi(_capacite() - COUREURS_PAR_PARCOURS * 2 - _agents.size(), 0, el.size()))
			_agents.append_array(el)
			vivants[int(ag["id"])] = ag
	# avance et dessin
	var n_c: Array = [0, 0, 0, 0, 0, 0]      # places prises : 4 corps, skieurs (jambes : × 2), skieurs tombés
	_t_pique -= delta
	positions.clear()
	var n_front: int = 0
	var d_front: float = 160.0
	var front_proche: int = -1
	_avancer_coureurs(delta, c, pc, n_c)
	for k2 in range(_agents.size() - 1, -1, -1):
		var ag2: Dictionary = _agents[k2]
		var i: int = ag2["i"]
		var l: PackedFloat32Array = _longs[i]
		var s: float = float(ag2["s"]) + float(ag2["sens"]) * float(ag2["v"]) * delta
		if ag2.has("suit"):
			# élève : la position du moniteur, PAS_ELEVES × rang plus haut sur SA trace (même piste, mêmes virages)
			var chef: Dictionary = vivants.get(int(ag2["suit"]), {})
			if chef.is_empty() or int(chef["i"]) != i:
				_agents.remove_at(k2)
				continue
			s = float(chef["s"]) - float(chef["sens"]) * PAS_ELEVES * float(ag2["rang"])
			if s < 0.0 or s > l[l.size() - 1]:
				continue
		if s < 0.0 or s > l[l.size() - 1]:
			ag2["s"] = clampf(s, 0.0, l[l.size() - 1])
			if not _enchainer(ag2):
				_agents.remove_at(k2)
			continue
		ag2["s"] = s
		var sg: float = float(ag2["sens"])
		# point et tangente d'une seule recherche dans l'axe (2 m plus loin sur le même segment : sa direction)
		var a: PackedVector2Array = _axes[i]
		var kk: int = clampi(l.bsearch(s, true) - 1, 0, a.size() - 2)
		var q: Vector2 = a[kk].lerp(a[kk + 1], (s - l[kk]) / maxf(l[kk + 1] - l[kk], 1e-3))
		var s2: float = clampf(s + sg * 2.0, 0.0, l[l.size() - 1])
		var q2: Vector2 = q + (a[kk + 1] - a[kk]) * ((s2 - s) / maxf(l[kk + 1] - l[kk], 1e-3)) 			if s2 >= l[kk] and s2 <= l[kk + 1] else _point(i, s2)
		ag2["q"] = q
		var tg: Vector2 = (q2 - q).normalized() if q2.distance_to(q) > 1e-3 else Vector2(0, -1)
		var nrm: Vector2 = Vector2(-tg.y, tg.x)
		var w: float = TAU / float(ag2["per"])
		var arg: float = s * sg * w + float(ag2["ph"])
		var lat: float = float(ag2["dec"]) + float(ag2["amp"]) * sin(arg)
		var p2: Vector2 = q + nrm * lat
		# cap le long de la trace (axe + balancement)
		var d_lat: float = float(ag2["amp"]) * w * cos(arg)
		var dir: Vector2 = (tg + nrm * d_lat).normalized()
		var cap: float = atan2(-dir.x, -dir.y)
		# penché dans le virage, VERS L'INTÉRIEUR : v²·courbure. kappa > 0 = la trace tourne à droite (nrm est la
		# droite du skieur) ; une rotation positive autour de +Z (Basis(BACK, roll)) porte la tête vers -X, sa
		# gauche : il faut donc l'opposé (retour d'essai du 19/11/2026 : « tes skieurs automatiques ne s'inclinent pas
		# du bon côté dans les virages » — ils penchaient vers l'extérieur)
		var kappa: float = -float(ag2["amp"]) * w * w * sin(arg)
		var typ: String = ag2["type"]
		var roll: float = -clampf(atan(float(ag2["v"]) * float(ag2["v"]) * kappa / 9.81), -(0.9 if typ == "comp" else 0.75), 0.9 if typ == "comp" else 0.75)
		if typ == "debutant":
			roll *= 0.25
		var dd: Dictionary = _dessiner(ag2, p2, cap, roll, n_c)
		if dd.is_empty():
			continue                 # (plus de place : un groupe ESF au complet dépasse le nombre voulu)
		var pos: Vector3 = dd["pos"]
		var tc: Transform3D = dd["tc"]
		var b: Basis = tc.basis
		# skieur particulier croisé : une pique
		if typ != "normal" and pos.distance_to(pc) < R_PIQUE and int(ag2.get("suit", ag2["id"])) != _dernier_croise \
				and _t_pique <= 0.0:
			_t_pique = ATTENTE_PIQUE
			_dernier_croise = int(ag2.get("suit", ag2["id"]))
			croise.emit("esf" if typ == "eleve" else typ)
		# frontale des skieurs nocturnes (casque : à 1,72 m, un peu en avant)
		if nuit > 0.3 and n_front < 2:
			if _frontales.size() <= n_front:
				var fr := Frontale.new(true)
				fr.top_level = true
				add_child(fr)
				_frontales.append(fr)
			var f: Frontale = _frontales[n_front]
			f.global_transform = Transform3D(b, tc * Vector3(0.0, Frontale.HAUTEUR, -0.13))
			f.allumer(true)
			var dcam: float = pos.distance_to(pc)
			if dcam < d_front:
				d_front = dcam
				front_proche = n_front
			n_front += 1
	for j in range(_frontales.size()):
		var fj: Frontale = _frontales[j]
		if j >= n_front:
			fj.allumer(false)
		else:
			fj.eclaire = j == front_proche
			if fj.lampe != null:
				fj.lampe.visible = fj.eclaire and Frontale.lumiere_reelle()
	for k3 in range(_mmi.size()):
		var mm3: MultiMesh = (_mmi[k3] as MultiMeshInstance3D).multimesh
		var nk: int = n_c[k3] if k3 < MM_SKIS else (2 * n_c[5] if k3 == MM_POSES else 2 * n_c[4])
		if nk > 0:
			mm3.buffer = _tampons[k3]
		mm3.visible_instance_count = nk


## Trajectoire d'un parcours de course (TracesCourse) : ses compétiteurs y descendent porte après porte.
func ajouter_parcours(trajet: PackedVector2Array, v: float, disc: String) -> int:
	var l: PackedFloat32Array = PackedFloat32Array([0.0])
	var r: Rect2 = Rect2(trajet[0], Vector2.ZERO)
	for k in range(1, trajet.size()):
		l.append(l[k - 1] + trajet[k - 1].distance_to(trajet[k]))
		r = r.expand(trajet[k])
	parcours.append({"pts": trajet, "l": l, "v": v, "disc": disc, "zone": r, "actif": true, "liste": [], "prochain": 0})
	return parcours.size() - 1


## Tracé refait (autre édition, autres altitudes) : nouvelle trajectoire, coureurs en route retirés.
func remplacer_trajet(j: int, trajet: PackedVector2Array) -> void:
	var pa: Dictionary = parcours[j]
	var l: PackedFloat32Array = PackedFloat32Array([0.0])
	var r: Rect2 = Rect2(trajet[0], Vector2.ZERO)
	for k in range(1, trajet.size()):
		l.append(l[k - 1] + trajet[k - 1].distance_to(trajet[k]))
		r = r.expand(trajet[k])
	pa["pts"] = trajet
	pa["l"] = l
	pa["zone"] = r
	for x in _coureurs.filter(func(x: Dictionary) -> bool: return int(x["parc"]) == j):
		_coureurs.erase(x)


func _sur_parcours(pa: Dictionary, s: float) -> Vector2:
	var a: PackedVector2Array = pa["pts"]
	var l: PackedFloat32Array = pa["l"]
	s = clampf(s, 0.0, l[l.size() - 1])
	var k: int = clampi(l.bsearch(s, true) - 1, 0, a.size() - 2)
	return a[k].lerp(a[k + 1], (s - l[k]) / maxf(l[k + 1] - l[k], 1e-3))


## Compétiteurs à dossard : COUREURS_PAR_PARCOURS par parcours proche de la caméra, de jour, pistes ouvertes ; au bout,
## une pause puis un nouveau départ avec le dossard suivant.
func _avancer_coureurs(delta: float, c: Vector2, pc: Vector3, n_c: Array) -> void:
	var nd: int = 0
	var ouvert: bool = nuit < 0.3 and OccupationRemontees.affluence_pistes() > 0.0
	for j in range(parcours.size()):
		var pa: Dictionary = parcours[j]
		var proche: bool = ouvert and bool(pa["actif"]) and (pa["zone"] as Rect2).grow(PORTEE).has_point(c)
		var siens: Array = _coureurs.filter(func(x: Dictionary) -> bool: return int(x["parc"]) == j)
		if not proche:
			for x in siens:
				_coureurs.erase(x)
			continue
		var l: PackedFloat32Array = pa["l"]
		var L: float = l[l.size() - 1]
		while siens.size() < COUREURS_PAR_PARCOURS:
			_n_ids += 1
			var x: Dictionary = {"id": _n_ids, "parc": j, "type": "comp", "casque": true, "ech": 1.0, "attente": 0.0}
			_prendre_depart(x, pa)
			# (le second déjà en course, à mi-tracé)
			x["s"] = L * float(siens.size()) / float(COUREURS_PAR_PARCOURS)
			x["chrono"] = float(x["s"]) / float(x["v"])
			siens.append(x)
			_coureurs.append(x)
		for x in siens:
			if float(x["attente"]) > 0.0:
				x["attente"] = float(x["attente"]) - delta
				if float(x["attente"]) <= 0.0:
					_prendre_depart(x, pa)
					x.erase("n")
				continue
			var s: float = float(x["s"]) + float(x["v"]) * delta
			x["chrono"] = float(x["chrono"]) + delta
			# (abandon réel : sorti du tracé en route)
			if s >= L or (float(x["dnf_s"]) > 0.0 and s >= float(x["dnf_s"])):
				x["attente"] = ATTENTE_DEPART * _rng.randf_range(0.7, 1.5)
				continue
			x["s"] = s
			var q: Vector2 = _sur_parcours(pa, s)
			var qa: Vector2 = _sur_parcours(pa, s - 2.0)
			var qb: Vector2 = _sur_parcours(pa, s + 2.0)
			var t1: Vector2 = (q - qa).normalized() if q.distance_to(qa) > 1e-3 else Vector2(0, -1)
			var t2: Vector2 = (qb - q).normalized() if qb.distance_to(q) > 1e-3 else t1
			var tg: Vector2 = (t1 + t2).normalized()
			var nrm: Vector2 = Vector2(-tg.y, tg.x)
			# (courbure signée : > 0 vers la droite du coureur ; penché vers l'intérieur, comme la foule)
			var kappa: float = (t2 - t1).dot(nrm) / 2.0
			var v: float = float(x["v"])
			var roll: float = -clampf(atan(v * v * kappa / 9.81), -0.95, 0.95)
			var dd: Dictionary = _dessiner(x, q, atan2(-tg.x, -tg.y), roll, n_c)
			if dd.is_empty():
				continue
			_poser_dossard(nd, dd["tc"], int(x["dossard"]), "%d · %s (%s)  %s" % [int(x["dossard"]), String(x["nom"]),
				String(x["nat"]), TracesCourse.chrono(float(x["chrono"]))])
			nd += 1
			if (dd["pos"] as Vector3).distance_to(pc) < R_PIQUE * 1.5 and _t_pique <= 0.0 and int(x["id"]) != _dernier_croise:
				_t_pique = ATTENTE_PIQUE
				_dernier_croise = int(x["id"])
				croise.emit("course")
	for k in range(nd, _dossards.size()):
		(_dossards[k] as Node3D).visible = false


## Coureur suivant de la liste de départ réelle du parcours (CoursesFis : dossard, nom, nation, temps de 1re manche) :
## vitesse réglée pour arriver en son vrai temps ; abandon réel : il sort en route. Sans liste : coureur anonyme.
func _prendre_depart(x: Dictionary, pa: Dictionary) -> void:
	var l: PackedFloat32Array = pa["l"]
	var L: float = l[l.size() - 1]
	var liste: Array = pa["liste"]
	x["s"] = 0.0
	x["chrono"] = 0.0
	x["dnf_s"] = -1.0
	x["fille"] = String(pa["disc"]) in ["DH", "SG"]        # (données : géant et slalom messieurs, vitesse dames)
	if liste.is_empty():
		x["dossard"] = _rng.randi_range(1, 40)
		x["nom"] = "?"
		x["nat"] = ""
		x["v"] = float(pa["v"]) * _rng.randf_range(0.92, 1.06)
		return
	var e: Array = liste[int(pa["prochain"]) % liste.size()]
	pa["prochain"] = int(pa["prochain"]) + 1
	x["dossard"] = int(e[0])
	x["nom"] = String(e[1])
	x["nat"] = String(e[2])
	var t: float = float(e[3])
	if t > 0.0:
		x["v"] = L / t
	else:
		x["v"] = float(pa["v"])
		x["dnf_s"] = L * _rng.randf_range(0.2, 0.85)


## Dossard n° k : plastron blanc devant et dans le dos, numéro noir des deux côtés ; suit le buste (repère `tc`).
const Y_DOSSARD: float = 1.13
const Z_DOSSARD: float = 0.165
func _poser_dossard(k: int, tc: Transform3D, no: int, etiquette: String = "") -> void:
	while _dossards.size() <= k:
		var d := Node3D.new()
		d.top_level = true
		var bm := BoxMesh.new()
		bm.size = Vector3(0.27, 0.30, 0.006)
		for sz in [-1.0, 1.0]:
			var pl := MeshInstance3D.new()
			pl.mesh = bm
			pl.material_override = RemonteeKit.mat("blanc_plaque")
			pl.position = Vector3(0.0, 0.0, sz * Z_DOSSARD)
			pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			d.add_child(pl)
			var nm := MeshInstance3D.new()
			nm.name = "No%d" % (0 if sz < 0.0 else 1)
			nm.material_override = RemonteeKit.mat("noir_mat")
			# (texte lisible depuis +Z : celui de devant, face à −Z, est retourné)
			nm.transform = Transform3D(Basis(Vector3.UP, PI if sz < 0.0 else 0.0), Vector3(0.0, -0.01, sz * (Z_DOSSARD + 0.0045)))
			nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			d.add_child(nm)
		# étiquette au-dessus du casque : dossard, nom, nation, chrono de la manche
		var et := Label3D.new()
		et.name = "Etiquette"
		et.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		# (taille fixe à l'écran : lisible de loin aussi, où un texte de 25 cm n'était qu'un point)
		et.font_size = 40
		et.fixed_size = true
		et.pixel_size = 0.0011
		et.outline_size = 14
		et.modulate = Color(1.0, 0.92, 0.25)
		et.outline_modulate = Color(0.0, 0.0, 0.0, 1.0)
		et.shaded = false
		et.position = Vector3(0.0, 0.95, 0.0)
		et.visibility_range_end = 450.0
		d.add_child(et)
		add_child(d)
		_dossards.append(d)
	var dn: Node3D = _dossards[k]
	dn.visible = true
	dn.global_transform = tc * Transform3D(Basis(), Vector3(0.0, Y_DOSSARD, 0.0))
	(dn.get_node("Etiquette") as Label3D).text = etiquette
	if int(dn.get_meta("no", -1)) != no:
		dn.set_meta("no", no)
		var m: ArrayMesh = RemonteeKit.maillage_texte(str(no), 64, 0.0028, 4.0, HORIZONTAL_ALIGNMENT_CENTER, true)
		(dn.get_node("No0") as MeshInstance3D).mesh = m
		(dn.get_node("No1") as MeshInstance3D).mesh = m

## Écrit le skieur `ag2` (pieds en p2, cap, inclinaison) dans les tampons : corps, skis, cuisses, tibias (et skis posés
## des tombés) ; {} s'il n'y a plus de place.
func _dessiner(ag2: Dictionary, p2: Vector2, cap: float, roll: float, n_c: Array) -> Dictionary:
	var typ: String = ag2["type"]
	var pos: Vector3 = Vector3(p2.x, _hauteur(p2) + 0.02, p2.y)
	# normale de la neige (relevée tous les 3 m) ; repère du skieur : d'aplomb à 70 %, comme le joueur
	if not ag2.has("n") or (ag2["qn"] as Vector2).distance_to(p2) > 3.0:
		ag2["n"] = relief.normale_sol(p2.x, p2.y, 2.0)
		ag2["qn"] = p2
	var n: Vector3 = ag2["n"]
	if n.y < cos(deg_to_rad(50.0)):
		n = Vector3(n.x, 0.0, n.z).normalized() * sin(deg_to_rad(50.0)) + Vector3.UP * cos(deg_to_rad(50.0))
	var nb: Vector3 = Vector3.UP.slerp(n, 0.3).normalized()
	var bv: Basis = Basis(Quaternion(Vector3.UP, nb)) * Basis(Vector3.UP, cap)
	var bi: Basis = bv.inverse()
	var ech: float = float(ag2["ech"])
	var tv: Transform3D = Transform3D(bv * Basis.from_scale(Vector3.ONE * ech), pos)
	var tombe: bool = typ == "tombe"
	var r: Dictionary = SkieurMesh.poser_carve(_pose_chasse if typ == "debutant" else _pose,
		(bi * n).normalized(), (bi * Vector3.UP).normalized(), 0.0 if tombe else roll)
	var tvc: Transform3D = tv
	if tombe:
		# couché sur le flanc, en travers de la pente, déchaussé : ses skis à côté de lui
		tvc = Transform3D(bv * Basis(Vector3.BACK, 1.42), pos + bv * Vector3(0.0, 0.22, 0.0))
	var tc: Transform3D = tvc * (r["corps"] as Transform3D)
	var b: Basis = tc.basis
	var cle: int = (0 if bool(ag2["casque"]) else 1) + (2 if bool(ag2["fille"]) else 0)
	if n_c[cle] >= (_mmi[cle] as MultiMeshInstance3D).multimesh.instance_count or 2 * n_c[4] + 2 > (_mmi[MM_SKIS] as MultiMeshInstance3D).multimesh.instance_count:
		return {}
	_ecrire(_tampons[cle], n_c[cle], tc.basis, tc.origin)
	_tampons[cle][n_c[cle] * 16 + 15] = float(CODE.get(typ, 1.0))
	# (jambes à la couleur du corps : le pantalon vient de la graine de la place)
	var ko: int = n_c[cle] * 16 + 12
	for k5 in range(3):
		for i5 in range(2):
			var j5: int = n_c[4] * 2 + i5
			var t5: Transform3D = tvc * (r[["skis", "cuisses", "tibias"][k5]][i5] as Transform3D)
			if tombe and k5 == 0:
				t5 = Transform3D(Basis(), Vector3(0, -1000, 0))        # (skis aux pieds : non, posés à côté)
			_ecrire(_tampons[MM_SKIS + k5], j5, t5.basis, t5.origin)
			if k5 > 0:
				for c5 in range(4):
					_tampons[MM_SKIS + k5][j5 * 16 + 12 + c5] = _tampons[cle][ko + c5]
	if tombe and n_c[5] < 4:
		for i6 in range(2):
			var t6: Transform3D = Transform3D(bv * Basis(Vector3.UP, 0.4 + 1.1 * i6), pos + bv * Vector3(0.9 + 0.5 * i6, 0.02, 1.2 - 2.6 * i6))
			_ecrire(_tampons[MM_POSES], n_c[5] * 2 + i6, t6.basis, t6.origin)
		n_c[5] += 1
	n_c[cle] += 1
	n_c[4] += 1
	positions.append(pos)
	return {"pos": pos, "tc": tc}

## Transformée de la place j dans un tampon de MultiMesh (lignes de la matrice 3 × 4).
static func _ecrire(tp: PackedFloat32Array, j: int, b: Basis, o: Vector3) -> void:
	var k: int = j * 16
	tp[k] = b.x.x
	tp[k + 1] = b.y.x
	tp[k + 2] = b.z.x
	tp[k + 3] = o.x
	tp[k + 4] = b.x.y
	tp[k + 5] = b.y.y
	tp[k + 6] = b.z.y
	tp[k + 7] = o.y
	tp[k + 8] = b.x.z
	tp[k + 9] = b.y.z
	tp[k + 10] = b.z.z
	tp[k + 11] = o.z
