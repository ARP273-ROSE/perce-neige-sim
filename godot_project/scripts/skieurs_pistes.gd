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
## Hors du champ de vision élargi de cette marge, un skieur n'est pas posé, sauf à moins de PRES_TOUJOURS mètres.
const MARGE_CHAMP: float = 0.26             # rad (15°)
const PRES_TOUJOURS: float = 40.0
## Tout poser, comme avant : sans écran (les bancs lisent positions et poses de tous les skieurs), ou sur demande.
## `--skieurs-champ` : le tri par le champ de vision même sans écran (mesures).
static var tout_dessiner: bool = "--skieurs-tous" in OS.get_cmdline_user_args() \
	or (DisplayServer.get_name() == "headless" and not ("--skieurs-champ" in OS.get_cmdline_user_args()))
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
## Pistes de course fermées au public (indices de PistesDonnees, posés par TracesCourse) : la foule n'y va pas
## (retour d'essai PC/PWA du 01/12/2026 : « il y a plein de bédouins sur la piste de compét »).
var pistes_fermees: Dictionary = {}
var fermees_reglage: Dictionary = {}      # celles du réglage (DomaineSkiable.fermer_piste), gardées quand les courses changent
## Flux réel (point 40, retour d'essai PC/PWA : « on les voit marcher / skier vers la remontée et en repartir, plus de
## vidage / remplissage par enchantement ; remontée arrêtée → moins de skieurs sur la piste ; nombre sur piste
## fonction du débit réel des remontées ») : lignes du domaine (posé par main) ; autour de la caméra, gares
## {aval, amont (Vector3), debit (pers./h nominal), eff (débit × régime)}, relevées toutes les 2 s.
var lignes: Callable = Callable()
var _stations: Array = []
const R_GARE_FIN: float = 70.0            # fin de piste à moins de R_GARE_FIN d'une gare aval : on y va
const V_PATIN: float = 2.6                # m/s, en patinant vers la remontée
const ATTENTE_MAX_QUEUE: float = 90.0     # s à attendre une remontée arrêtée, puis on s'en va
var _coureurs: Array = []                 # {parc, s, v, fille, dossard, attente}
var _dossards: Array = []                 # Node3D par coureur dessiné : plastron blanc et numéro, devant et dans le dos
## (retour d'essai PC/PWA du 01/12/2026 : « je ne vois pas les vrais compétiteurs passer dans le tracé » — à 2 par
## tracé et 12 s d'attente, un passage toutes les 40 s environ ; 5 en piste, départs rapprochés)
## (puis « 5 c'est pas beaucoup, mets les 30 premiers » : 30 en piste sur PC, dossards 1 à 30 d'abord)
static func coureurs_par_parcours() -> int:
	return 12 if (PerfManager.allege or OS.has_feature("web")) else 30
const MM_SKIS: int = 4
const MEMBRES: Array = ["skis", "cuisses", "tibias"]     # clés des poses, dans l'ordre de MM_SKIS, MM_CUISSES, MM_TIBIAS
const MM_CUISSES: int = 5
const MM_TIBIAS: int = 6
const MM_POSES: int = 7                   # skis posés à côté des skieurs tombés, skis portés à la main
const MM_BOTTES: int = 8                  # chaussures des skieurs à pied
const TOMBES_MAX: int = 4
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
var a_terre: Array = []                 # pieds des skieurs tombés dessinés à cette image (ArretUsager)
## Tampons des MultiMesh (12 flottants de transformée + 4 de couleur par place), écrits d'un coup à chaque image :
## deux set_instance_transform par skieur pesaient autant que le reste (relevé du cœur, 17/11/2026).
var _tampons: Array = []
var _carve_debout: Array = [null, null]   # poses debout sans roulis (pose, chasse-neige), invalidées avec _pose
var _marche_immobile: Dictionary = {}     # pose à pied immobile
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
	return n_max() * 2 + coureurs_par_parcours() * 2 + PLACES_GARES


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
		# (haute montagne : glacier, couloirs, non sécurisés — aucun skieur automatique n'y part)
		if a.size() < 2 or l[l.size() - 1] < 60.0 or int(PistesDonnees.PISTES[i][1]) == PistesDonnees.HAUTE_MONTAGNE:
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
	_carve_debout = [null, null]
	_marche_immobile = {}
	var maill: Array = [SkieurMesh.passager_squelette(sq, "skis", "casque", mat),
		SkieurMesh.passager_squelette(sq, "skis", "bonnet", mat),
		SkieurMesh.passager_squelette(sq, "skis", "casque_f", mat),
		SkieurMesh.passager_squelette(sq, "skis", "bonnet_f", mat), SkieurMesh.skis_aux_pieds(mat, 0.0, true, true),
		SkieurMesh.cuisse(mat), SkieurMesh.tibia(mat), SkieurMesh.skis_aux_pieds(mat, 0.0, false, true), SkieurMesh.botte(mat)]
	var nm: int = _capacite()
	for k in range(maill.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = maill[k]
		var ni: int = nm if k < MM_SKIS else (2 * (TOMBES_MAX + PLACES_GARES) if k == MM_POSES else 2 * nm)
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
	# (la moitié des nouveaux sortent de l'arrivée d'une remontée qui tourne, au prorata de son débit effectif)
	var tot: float = 0.0
	for st0 in _stations:
		tot += float(st0["eff"])
	if tot > 1.0 and _rng.randf() < 0.5:
		var r: float = _rng.randf() * tot
		for st1 in _stations:
			r -= float(st1["eff"])
			if r <= 0.0:
				var a: Vector3 = st1["amont"]
				var e2: Array = _echantillons(Vector2(a.x, a.z), 0.0, 45.0)
				if not e2.is_empty() and Vector2(a.x, a.z).distance_to(c) < PORTEE:
					ech = e2
				break
	if ech.is_empty():
		return {}
	var e: Array = ech[_rng.randi_range(0, ech.size() - 1)]
	var i: int = e[0]
	if pistes_fermees.has(i):
		return {}
	var s: float = e[1]
	# (itinéraire non damé : skié comme une noire)
	var coul: int = mini(int(PistesDonnees.PISTES[i][1]), 3)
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
	elif (r < 0.31 and not _pres_d_une_gare(_point(i, s))) or type_force == "tombe":
		ag["type"] = "tombe"
		ag["v"] = 0.0
		ag["casque"] = _rng.randf() < 0.5
	return ag


## Personne ne reste couché dans une gare : la moitié des nouveaux skieurs apparaissent à l'arrivée d'une remontée, et
## un sur vingt-cinq est « tombé » (immobile, sur le flanc, skis à côté) — l'un d'eux gisait sur le tapis de débarquement
## d'un télésiège (26/12/2026). À moins de R_GARE_TOMBE m d'une gare (quai, aire de départ et d'arrivée), il skie.
const R_GARE_TOMBE: float = 60.0


func _pres_d_une_gare(p: Vector2) -> bool:
	for st in _stations:
		for bout in ["aval", "amont"]:
			var g: Vector3 = st[bout]
			if Vector2(g.x, g.z).distance_to(p) < R_GARE_TOMBE:
				return true
	return false


## Moniteur parti, ou passé sur une autre piste : l'élève finit sa descente seul (il s'effaçait devant le joueur).
func _seul(ag: Dictionary) -> void:
	ag.erase("suit")
	ag.erase("rang")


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


## Gares des remontées construites autour de la caméra : débit nominal (places × vitesse / espacement) et effectif
## (× régime : 0 à l'arrêt).
func _relever_stations(c: Vector2) -> void:
	_stations.clear()
	if not lignes.is_valid():
		return
	for lg in lignes.call():
		if not is_instance_valid(lg) or not (lg as Node).is_inside_tree():
			continue
		var L: float = lg.longueur_h()
		var av: Vector3 = lg.global_transform * Vector3(0, lg.terrain(0.0), 0)
		# (gare de départ à l'étage : on la rejoint au pied de sa rampe, pas sous son quai)
		var acces: Vector3 = GareSocle.acces(lg)
		if acces != Vector3.INF:
			av = lg.global_transform * acces
		var am: Vector3 = lg.global_transform * Vector3(0, lg.terrain(L), -L)
		if Vector2(av.x, av.z).distance_to(c) > PORTEE * 2.0 and Vector2(am.x, am.z).distance_to(c) > PORTEE * 2.0 and lg.d_crete <= 0.0:
			continue
		var deb: float = float(lg.places_vehicule()) * float(lg.vitesse) / maxf(float(lg.espacement), 1.0) * 3600.0
		if lg.vaetvient():
			deb = float(lg.places_vehicule()) * 2.0 * 3600.0 / maxf(L / maxf(float(lg.vitesse), 1.0) + 90.0, 60.0)
		var reg: float = clampf(lg.regime(), 0.0, 1.0)
		_stations.append({"lg": lg, "aval": av, "amont": am, "debit": deb, "eff": deb * reg,
			"marche": reg > 0.05})
		if not OccupationRemontees.accueille(lg):
			_stations[-1]["eff"] = 0.0            # (fermée ou qui ferme : plus personne n'en sort ni n'y va)
		if lg.d_crete > 0.0:
			# (une ligne, deux versants : on part de chaque gare, tout le monde arrive au sommet)
			var so: Vector3 = lg.global_transform * Vector3(0, lg.terrain(lg.d_crete), -lg.d_crete)
			var st1: Dictionary = _stations[-1]
			st1["amont"] = so
			st1["versant"] = true
			_stations.append(st1.merged({"aval": am, "versant": false}, true))


## Part du débit des remontées proches qui tourne (0,35 à 1) ; 1 sans remontée proche.
func _part_debit() -> float:
	var nom: float = 0.0
	var eff: float = 0.0
	for st0 in _stations:
		nom += float(st0["debit"])
		eff += float(st0["eff"])
	if nom < 1.0:
		return 1.0
	return 0.35 + 0.65 * eff / nom


func _gare_proche(q: Vector2, r: float) -> Dictionary:
	var best: Dictionary = {}
	var d_best: float = r
	for st0 in _stations:
		if not is_instance_valid(st0["lg"]) or not OccupationRemontees.accueille(st0["lg"]):
			continue
		var a: Vector3 = st0["aval"]
		var d: float = Vector2(a.x, a.z).distance_to(q)
		if d < d_best:
			d_best = d
			best = st0
	return best


## Vers la remontée : en patinant jusqu'à la gare aval, puis embarqué (retiré) si elle tourne ; sinon il attend dans
## la queue, puis repart au bout de ATTENTE_MAX_QUEUE. Rend false quand l'agent disparaît.
func _vers_remontee(ag: Dictionary, delta: float, n_c: Array, pc: Vector3) -> bool:
	var q: Vector2 = ag["q"]
	var cible3: Vector3 = ag["cible"]
	var cible: Vector2 = Vector2(cible3.x, cible3.z)
	var g: Dictionary = ag["ligne"]
	var marche: bool = is_instance_valid(g.get("lg")) and float((g["lg"] as Node).call("regime")) > 0.05
	var d: Vector2 = cible - q
	# (la queue : on s'arrête à 2 m de la borne, en file, rang selon l'ordre d'arrivée)
	var rang: int = int(ag.get("rang_q", 0))
	var arret: float = 2.0 + float(rang) * 1.2
	if d.length() > arret:
		q += d.normalized() * minf(V_PATIN * delta, d.length() - arret)
		ag["q"] = q
	elif marche:
		return false                          # embarqué
	else:
		ag["attente_q"] = float(ag["attente_q"]) + delta
		if float(ag["attente_q"]) > ATTENTE_MAX_QUEUE:
			return false
	if not ag.has("rang_q"):
		ag["rang_q"] = _agents.filter(func(a: Dictionary) -> bool: return a.has("cible") and a["cible"] == ag["cible"] and a.has("rang_q")).size()
	var cap: float = atan2(-d.x, -d.y) if d.length() > 0.1 else float(ag.get("cap_q", 0.0))
	ag["cap_q"] = cap
	var dd: Dictionary = _dessiner(ag, q, cap, 0.0, n_c)
	return true


# --- remontée qui ferme : tout le monde s'en va (29/12/2026) -----------------------------------------------------------
## Dès l'ordre de fermer (OccupationRemontees.accueille), personne ne vient plus attendre : ceux de la file et ceux qui
## arrivaient repartent en skiant vers une piste proche, ou s'éloignent ; ceux qui descendent une piste passant dans la
## gare la contournent. À la réouverture, la file revient de RETOUR_FILE m.
const MARGE_EMPRISE: float = 3.0          # m autour des véhicules rangés
const RETOUR_FILE: float = 22.0           # m — ESTIMÉ
const D_VUE: float = 160.0                # m : plus loin, un skieur qui s'efface ne se remarque pas — ESTIMÉ
var _files: Dictionary = {}               # ligne → ceux de sa file à l'image d'avant : [skieur, place, altitude, cap, à pied]
var _file_de: Array = []                  # file en train d'être dessinée, tant que _releve
var _releve: bool = false
var _ouvertes: Dictionary = {}            # ligne → s depuis la réouverture ; −1 : fermée
var _emprises: Array = []                 # gares fermées proches : [ligne, aval ?, rectangle dans le repère de la ligne]
var _rects: Dictionary = {}               # [ligne, aval ?, construction] → rectangle


func _hors_vue(q: Vector2) -> bool:
	return q.distance_to(Vector2(_oeil.x, _oeil.z)) > D_VUE or _hors_champ(Vector3(q.x, _hauteur(q), q.y))


## Vrai tant que la remontée accueille du monde.
func _suivre_ouverture(lg: LigneRemontee, delta: float) -> bool:
	var cle: int = lg.get_instance_id()
	if not OccupationRemontees.accueille(lg):
		_ouvertes[cle] = -1.0
		return false
	var t: float = float(_ouvertes.get(cle, 1000.0))
	_ouvertes[cle] = 0.0 if t < 0.0 else t + delta
	return true


## Ce qu'il reste à parcourir à la file qui revient, après la réouverture (m).
func _recul_retour(lg: LigneRemontee, v: float) -> float:
	return maxf(0.0, RETOUR_FILE * minf(1.0, v / V_PATIN) - v * maxf(float(_ouvertes.get(lg.get_instance_id(), 1000.0)), 0.0))


## Rectangle, dans le repère de la ligne, du parcours des véhicules dans une gare, élargi de MARGE_EMPRISE.
func _rect_gare(lg: LigneRemontee, aval: bool) -> Rect2:
	var cle: Array = [lg.get_instance_id(), aval, lg.fois_pret]
	if _rects.has(cle):
		return _rects[cle]
	var r: Rect2
	if lg.vaetvient() or lg.teleski():
		r = Rect2(-3.0, (0.0 if aval else -lg.longueur_h()) - 5.0, 6.0, 10.0)
	else:
		var l: float = lg.longueur_zone(aval)
		for k in range(17):
			var p: Vector3 = lg._point_cable(lg.s_gare(aval, l * float(k) / 16.0))[0]
			r = Rect2(p.x, p.z, 0.0, 0.0) if k == 0 else r.expand(Vector2(p.x, p.z))
	r = r.grow(MARGE_EMPRISE)
	_rects[cle] = r
	return r


func _relever_emprises() -> void:
	_emprises.clear()
	var vues: Dictionary = {}
	for st0 in _stations:
		if not is_instance_valid(st0["lg"]) or vues.has(st0["lg"]):
			continue
		var lg: LigneRemontee = st0["lg"]
		vues[lg] = true
		if lg.pret and not lg._vehicules.is_empty() and not OccupationRemontees.accueille(lg):
			for aval in [true, false]:
				_emprises.append([lg, aval, _rect_gare(lg, aval)])


static func _local(lg: Node3D, q: Vector2) -> Vector2:
	var p: Vector3 = lg.global_transform.affine_inverse() * Vector3(q.x, lg.global_position.y, q.y)
	return Vector2(p.x, p.z)


static func _monde(lg: Node3D, l: Vector2) -> Vector2:
	var p: Vector3 = lg.global_transform * Vector3(l.x, 0.0, l.y)
	return Vector2(p.x, p.z)


## Gare fermée à moins de r m du point q ; [] : aucune.
func _gare_fermee(q: Vector2, r: float) -> Array:
	for e in _emprises:
		if (e[2] as Rect2).grow(r).has_point(_local(e[0], q)):
			return e
	return []


## Un point de piste que l'on peut rejoindre depuis q : sans traverser une gare fermée, et assez de descente devant soi.
func _piste_libre(e: Array, q: Vector2) -> bool:
	if pistes_fermees.has(int(e[0])) or not _gare_fermee(e[2], 6.0).is_empty():
		return false
	for k in range(1, 8):
		if not _gare_fermee(q.lerp(e[2], float(k) / 8.0), 0.0).is_empty():
			return false
	var l: PackedFloat32Array = _longs[int(e[0])]
	return ((l[l.size() - 1] - float(e[1])) if _sens(int(e[0]), float(e[1])) > 0.0 else float(e[1])) > 60.0


## Trace qui passe dans une gare fermée : déportée le long de son côté, en s'écartant 15 m avant. Deux gares qui se touchent
## (tronçons enchaînés) : écarté de l'une, il peut tomber dans l'autre — jusqu'à trois passes.
func _contourner(ag: Dictionary, p: Vector2) -> Vector2:
	for passe in range(3):
		var bouge: bool = false
		for e in _emprises:
			var r: Rect2 = e[2]
			var cle: int = (e[0] as Node).get_instance_id() * 2 + int(e[1])
			var l: Vector2 = _local(e[0], p)
			var dz: float = maxf(maxf(r.position.y - l.y, l.y - r.end.y), 0.0)
			if dz > 15.0 or absf(l.x - r.get_center().x) > r.size.x * 0.5 + 15.0:
				if ag.has("cotes"):
					(ag["cotes"] as Dictionary).erase(cle)
				continue
			var cotes: Dictionary = ag.get_or_add("cotes", {})
			if not cotes.has(cle):
				cotes[cle] = 1.0 if l.x > r.get_center().x else -1.0
			var x: float = maxf(l.x, r.end.x) if float(cotes[cle]) > 0.0 else minf(l.x, r.position.x)
			if absf(x - l.x) > 0.01:
				p = _monde(e[0], Vector2(lerpf(l.x, x, smoothstep(15.0, 0.0, dz)), l.y))
				bouge = bouge or dz <= 0.0
		if not bouge:
			break
	return p


## Direction pour s'éloigner d'une remontée depuis q : le plus court chemin hors de la gare, sinon en s'en écartant.
func _dir_depart(lg: LigneRemontee, q: Vector2, aval: bool) -> Vector2:
	var r: Rect2 = _rect_gare(lg, aval)
	var l: Vector2 = _local(lg, q)
	var ec: Vector2 = l - r.get_center()
	# (jamais vers la ligne : par le côté ou par le bout de la gare)
	var bout: float = 1.0 if aval else -1.0
	var cote: float = signf(ec.x) if absf(ec.x) > 0.1 else 1.0
	var d: Vector2 = Vector2(cote, 0.35 * bout) if r.size.x * 0.5 - absf(ec.x) < bout * ec.y + r.size.y * 0.5 or not r.has_point(l) else Vector2(0.35 * cote, bout)
	if not r.has_point(l) and bout * ec.y > r.size.y * 0.5:
		d = Vector2(0.8 * cote, bout)
	return (_monde(lg, d) - _monde(lg, Vector2.ZERO)).normalized()


## L'agent k quitte la remontée fermée (ses élèves avec lui).
func _repartir(ag: Dictionary, k: int, n_c: Array) -> void:
	_agents.remove_at(k)
	var q: Vector2 = ag["q"] if ag.has("cible") else ag.get("vu", ag["q"])
	var lg: LigneRemontee = null
	var aval: bool = true
	if ag.has("cible") and is_instance_valid(ag["ligne"].get("lg")):
		lg = ag["ligne"]["lg"]
	else:
		var e: Array = _gare_fermee(q, R_GARE_FIN)
		if not e.is_empty():
			lg = e[0]
			aval = e[1]
	if lg == null or not lg.pret:
		return
	var v: Vector2 = _dir_depart(lg, q, aval) * V_PATIN
	_partir(ag, q, v)
	_dessiner(_descendus[-1], q, atan2(-v.x, -v.y), 0.0, n_c)
	for a in _agents:
		if int(a.get("suit", -1)) == int(ag["id"]) and a.has("vu") and not a.has("retirer"):
			_partir(a, a["vu"], _dir_depart(lg, a["vu"], aval) * V_PATIN)
			a["retirer"] = true
			a.erase("vu")


## Débarqués en cours de sortie (ceux qui quittent une remontée fermée ne prennent pas leur place).
func _n_debarques() -> int:
	return _descendus.reduce(func(n: int, d: Dictionary) -> int: return n + int(not d.has("part")), 0)


func _partir(ag: Dictionary, q: Vector2, v: Vector2) -> void:
	_n_ids += 1
	_descendus.append({"id": int(ag["id"]), "type": ag["type"] if String(ag["type"]) != "tombe" else "normal", "ech": ag["ech"], "casque": ag["casque"], "fille": ag["fille"],
		"q": q, "v": v, "t": 0.0, "e": 0.0, "part": true})


## Ceux de la file à l'image d'avant s'en vont, à ski ou à pied ; une seule fois.
func _disperser(lg: LigneRemontee, f: Array) -> void:
	if f.is_empty():
		return
	var L: float = lg.longueur_h()
	for e in f:
		var q: Vector2 = e[1]
		var aval: bool = _local(lg, q).y > -L * 0.5
		if not bool(e[4]):
			_partir(e[0], q, _dir_depart(lg, q, aval) * V_PATIN)
			continue
		var fond: Vector3 = lg.global_transform.basis * Vector3(0, 0, 1.0 if aval else -1.0)
		var d1: Vector2 = Vector2(sin(float(e[3])), cos(float(e[3])))        # (dos à la cabine)
		var d: Dictionary = (e[0] as Dictionary).duplicate()
		d.merge({"pied": true, "q": q, "y": float(e[2]), "v": d1 * 0.1, "t": 0.0, "e": 0.0, "dir1": d1, "dir2": Vector2(fond.x, fond.z).normalized(),
			"e1": 0.6, "e_quai": 10.0, "skie": not aval, "cap": float(e[3]), "part": true}, true)
		if lg is Funival:
			d["funi"] = lg
			d["e_quai"] = 14.0
		elif lg.vaetvient():
			d["tph"] = true
			d["e_quai"] = _long_quai_tph(lg as Telepherique, aval)
		else:
			_quai_de_sortie(d, lg, aval, Vector3(q.x, float(e[2]), q.y))
		_descendus.append(d)


## Fin du quai pour un passager à pied d'une télécabine (halle, gare à l'étage, quai au-dessus de sa fosse).
func _quai_de_sortie(d: Dictionary, lg: LigneRemontee, aval: bool, p: Vector3) -> void:
	var cotes_h: Dictionary = GareFunitel.cotes(lg, aval) if String(GareFunitel.fiche(lg, aval).get("forme", "ouverte")) == "halle" else {}
	# (gare à l'étage : ils s'arrêtent au fond de la halle, hors de vue — au-delà, c'est le vide)
	# (halle à tapis de convoyage, longue : passé 10 m, ils descendaient vers la neige dans la halle même, enfoncés
	# dans le sol jusqu'au cou ; ils vont au fond)
	var longue: bool = lg.trainage != null and not cotes_h.is_empty()
	if (not GareSocle.fiche(lg, aval).is_empty() or longue) and not cotes_h.is_empty():
		var z_l: float = (lg.global_transform.affine_inverse() * p).z
		d["e_quai"] = clampf(float(cotes_h["zf"]) - 1.0 - (z_l if aval else -lg.longueur_h() - z_l), 0.5, 30.0 if longue else 10.0)
		d["tph"] = true
	if lg.quai_au_dessus():
		d["quai"] = [lg, aval, (lg.global_transform * Vector3(0, lg.terrain(0.0 if aval else lg.longueur_h()) + 0.05, 0)).y]


# --- gares de télésiège : la file, le portillon, l'embarquement, le débarquement (demande du 02/12/2026) ------------
## En bas : des rangs attendent derrière les portillons ; le premier avance vers la ligne d'arrêt au rythme du siège qui
## arrive et disparaît quand ses passagers apparaissent assis (LigneRemontee._maj_passagers_dessines, même instant) ; les
## autres avancent d'un rang, un nouveau arrive en patinant. Mêmes nombres que les passagers du siège. En haut : ceux du
## siège se lèvent, glissent devant, s'écartent, puis rejoignent une piste proche et continuent à ski.
const PLACES_GARES: int = 70
const R_GARES: float = 120.0
const PAS_RANG: float = 1.4
const COURSE_RANG: float = 5.0            # m de siège pendant lesquels le rang va du portillon à la ligne d'arrêt
const RECUL_ARRIVEE: float = 22.0
var _descendus: Array = []                # {id, type, ech, casque, fille, q, v (Vector2), t, e}
var _vus_haut: Dictionary = {}            # [ligne, siège] → déjà débarqué à ce passage
var _rangs_passes: Dictionary = {}        # ligne → rangs déjà partis (identité des skieurs)
var _dernier_siege: Dictionary = {}       # ligne → siège en cours d'embarquement


## Véhicules près d'une gare (indices), relevés deux fois par seconde : parcourir toute la ligne à chaque image faisait
## chuter le rythme du jeu (relevé du banc réseau, 02/12/2026).
var _proches_cache: Dictionary = {}       # [ligne, aval ?] → [instant, indices]
const RELEVE_PROCHES: float = 0.5
const AMONT_GARE: float = 320.0           # m avant la gare : les prochains véhicules de la file


func _proches(lg: LigneRemontee, aval: bool) -> PackedInt32Array:
	var cle: int = lg.get_instance_id() * 2 + int(aval)
	var t: float = float(Time.get_ticks_msec()) * 0.001
	var e: Array = _proches_cache.get(cle, [])
	if not e.is_empty() and t - float(e[0]) < RELEVE_PROCHES and t >= float(e[0]) and lg.nombre_vehicules() == int(e[2]):
		return e[1]
	var s0: float = float(lg._zones[0 if aval else 1][0]) - AMONT_GARE
	var l: float = AMONT_GARE + lg.longueur_zone(aval) + 12.0
	var out := PackedInt32Array()
	for i in range(lg.nombre_vehicules()):
		if fposmod(float(lg._vehicules[i][1]) - s0, lg.longueur_boucle) < l:
			out.append(i)
	_proches_cache[cle] = [t, out, lg.nombre_vehicules()]
	return out


func _profil_skieur(graine: int) -> Dictionary:
	var h: int = hash(graine)
	var r: float = float(h & 0xFFFF) / 65535.0
	var t: String = "esf" if r < 0.05 else ("eleve" if r < 0.15 else ("comp" if r < 0.19 else "normal"))
	return {"id": graine, "type": t, "ech": ECHELLE_ELEVE if t == "eleve" else 0.94 + 0.12 * float((h >> 16) & 0xFF) / 255.0,
		"casque": t != "normal" or ((h >> 4) & 0xFF) < 184, "fille": ((h >> 9) & 1) == 1}


func _gares_sieges(delta: float, pc: Vector3, n_c: Array) -> void:
	# (pistes fermées : plus personne aux gares)
	if OccupationRemontees.affluence_pistes() <= 0.0:
		_descendus.clear()
		return
	var rangs_max: int = 2 if PerfManager.allege or OS.has_feature("web") else 4
	_relever_emprises()
	var suivies: Dictionary = {}
	for st0 in _stations:
		if not is_instance_valid(st0["lg"]) or not (st0["lg"] as LigneRemontee).pret:
			continue
		var lg: LigneRemontee = st0["lg"]
		_file_de = _files.get_or_add([lg.get_instance_id(), st0.get("versant", true)], [])
		suivies[[lg.get_instance_id(), st0.get("versant", true)]] = true
		if not _suivre_ouverture(lg, delta):
			_disperser(lg, _file_de)
		_file_de.clear()
		_releve = true
		if lg is Funival:
			for av_f in [true, false]:
				if (st0["aval" if av_f else "amont"] as Vector3).distance_to(pc) < R_GARES:
					_quai_funival(lg as Funival, av_f, n_c)
			continue
		if lg.teleski():
			if (st0["aval"] as Vector3).distance_to(pc) < R_GARES:
				_file_teleski(lg, delta, rangs_max, n_c)
			if (st0["amont"] as Vector3).distance_to(pc) < R_GARES:
				_sortie_teleski(lg)
			continue
		if lg.famille.begins_with("cabine"):
			for aval in [true, false]:
				# (gare intermédiaire traversée sans arrêt : ni file ni sortie ; à arrêt réel, on y descend et l'on y monte)
				if lg.lien(aval) != null and not lg.arret_inter("gare_aval" if aval else "gare_amont"):
					continue
				if (st0["aval" if aval else "amont"] as Vector3).distance_to(pc) < R_GARES:
					if lg.vaetvient():
						_quai_tph(lg as Telepherique, aval, n_c)
					else:
						_quai_cabines(lg, aval, n_c)
			continue
		if st0.has("versant"):
			if (st0["aval"] as Vector3).distance_to(pc) < R_GARES:
				_file_aval(lg, rangs_max, n_c, bool(st0["versant"]))
			if (st0["amont"] as Vector3).distance_to(pc) < R_GARES and lg.crete != null:
				_sortie_sommet(lg, bool(st0["versant"]))
			continue
		if lg.embarquement_ouvert(true) and (st0["aval"] as Vector3).distance_to(pc) < R_GARES:
			_file_aval(lg, rangs_max, n_c)
		if (st0["amont"] as Vector3).distance_to(pc) < R_GARES and lg.lien(false) == null:
			_sortie_amont(lg)
	_releve = false
	for kf in _files.keys():
		if not suivies.has(kf):
			_files.erase(kf)                  # (remontée quittée des yeux : sa file ne repart pas à notre retour)
	for k in range(_descendus.size() - 1, -1, -1):
		var d: Dictionary = _descendus[k]
		d["t"] = float(d["t"]) + delta
		var v: Vector2 = d["v"]
		var q: Vector2 = (d["q"] as Vector2) + v * delta
		d["q"] = q
		d["e"] = float(d["e"]) + v.length() * delta
		if d.has("pied"):
			if _marcher(d, delta, n_c):
				_descendus.remove_at(k)
			continue
		if not _emprises.is_empty():
			# (sorti d'une gare fermée, il ne retraverse ni celle-là ni sa voisine : il oblique 8 m avant)
			if not d.has("sorti"):
				if _gare_fermee(q, 0.0).is_empty():
					d["sorti"] = true
			elif v.length() > 0.1:
				var ob: Array = _gare_fermee(q + v.normalized() * 8.0, 0.0)
				if not ob.is_empty():
					var lat: Vector2 = _monde(ob[0], Vector2(1.0, 0.0)) - _monde(ob[0], Vector2.ZERO)
					lat = lat.normalized() * (1.0 if _local(ob[0], q).x > (ob[2] as Rect2).get_center().x else -1.0)
					v = v.lerp(lat * 4.0, minf(1.0, 4.0 * delta))
					d["v"] = v
		if d.get("but", 0) == null and d.has("part") and float(d["e"]) < 120.0 and _gare_fermee(q, 15.0).is_empty():
			# (pas de piste à rejoindre : il se laisse descendre, puis file droit — au fond d'un creux, il tournait en rond)
			var np: Vector3 = relief.normale_sol(q.x, q.y, 4.0)
			d["v"] = v.lerp((v.normalized() + Vector2(np.x, np.z) * 4.0).normalized() * 4.0, minf(1.0, 0.6 * delta))
		if float(d["e"]) > 14.0 and not d.has("but") and (float(d["e"]) > 40.0 or _gare_fermee(q, 0.0).is_empty()):
			# vers la piste la plus proche
			var ech: Array = _echantillons(q, 0.0, 70.0)
			ech = ech.filter(_piste_libre.bind(q))
			if ech.is_empty() or _agents.filter(func(a: Dictionary) -> bool: return not a.has("suit") and not a.has("retirer")).size() > n_voulu + 10:
				d["but"] = null
			else:
				var best: Array = ech[0]
				for e in ech:
					if (e[2] as Vector2).distance_to(q) < (best[2] as Vector2).distance_to(q) and not pistes_fermees.has(int(e[0])):
						best = e
				d["but"] = best
		if d.has("but") and d["but"] != null:
			var b: Array = d["but"]
			var vers: Vector2 = (b[2] as Vector2) - q
			d["v"] = v.lerp(vers.normalized() * 4.0, minf(1.0, 1.2 * delta))
			if vers.length() < 4.5:             # (plus que son rayon de virage, 3,3 m : il tournait autour)
				_descendus.remove_at(k)
				if pistes_fermees.has(int(b[0])):
					continue
				var i: int = int(b[0])
				_agents.append({"id": d["id"], "i": i, "s": float(b[1]), "sens": _sens(i, float(b[1])), "v": 5.0 + 4.0 * float(int(d["id"]) % 7) / 6.0,
					"amp": 3.0, "per": 20.0, "ph": 0.0, "dec": 0.0, "casque": d["casque"], "fille": d["fille"],
					"type": "normal" if String(d["type"]) in ["esf", "eleve"] else d["type"], "ech": d["ech"], "vu": q})
				continue
		if float(d["e"]) > 90.0 or float(d["t"]) > 60.0:
			d["part"] = true                  # (il ne prend plus la place d'un débarqué, mais ne s'efface pas devant le joueur)
			if float(d["e"]) > 400.0 or _hors_vue(q):
				_descendus.remove_at(k)
				continue
		_dessiner(d, q, atan2(-(d["v"] as Vector2).x, -(d["v"] as Vector2).y), 0.0, n_c)


## Passagers qu'aura le siège i à son prochain départ (même tirage que LigneRemontee.passagers, sans le déclencher).
func _prevus(lg: LigneRemontee, i: int, aval: bool = true) -> int:
	if lg.crete != null:
		return lg.crete.prevus(i, aval)
	var e: Array = lg._pax_veh.get(i, [])
	if not e.is_empty() and bool(e[0]):
		return int(e[2])
	var tour: int = (int(e[1]) + 1) if not e.is_empty() else int(OccupationRemontees.heure() * 6.0)
	return OccupationRemontees.occupants(lg, lg.places_vehicule(), i, tour, true)


## (`aval` faux : gare amont d'un télésiège de crête, au bas de l'autre versant.)
func _file_aval(lg: LigneRemontee, rangs_max: int, n_c: Array, aval: bool = true) -> void:
	if OccupationRemontees.taux(lg, true) <= 0.0:
		return
	var l: float = lg.longueur_zone(aval)
	var xa: float = lg.x_arret(l)
	var s_a: float = lg.s_gare(aval, xa)
	var arr: float = 1.0 if aval else -1.0          # derrière les portillons, en z
	# sièges dans l'ordre où ils vont se présenter à la ligne d'arrêt
	var ordre: Array = []
	for i in _proches(lg, aval):
		if lg.role == "bas" and lg.contour_exterieur(i):
			continue
		var d: float = fposmod(s_a - float(lg._vehicules[i][1]), lg.longueur_boucle)
		if d < lg.longueur_boucle * 0.4:
			ordre.append([d, i])
	ordre.sort()
	if ordre.is_empty():
		return
	var cle: int = lg.get_instance_id() * (1 if aval else -1)
	if int(_dernier_siege.get(cle, -1)) != int(ordre[0][1]):
		if _dernier_siege.has(cle):
			_rangs_passes[cle] = int(_rangs_passes.get(cle, 0)) + 1
		_dernier_siege[cle] = int(ordre[0][1])
	var u: float = clampf(1.0 - float(ordre[0][0]) / COURSE_RANG, 0.0, 1.0)
	var p0: Vector3 = lg.position_portillons(aval) + Vector3(0, 0, 0.7 * arr)
	var p1: Vector3 = lg.point_embarquement(aval)
	var f: Vector3 = lg.global_transform.basis * Vector3(0, 0, -arr)
	var cap: float = atan2(-f.x, -f.z)
	var passes: int = int(_rangs_passes.get(cle, 0))
	var recul: float = _recul_retour(lg, V_PATIN)
	p0.z += arr * recul
	if recul > 0.0:
		u = 0.0
	if lg.tapis != null:
		if recul > 0.0:
			return
		# (tapis roulant : chaque rang est là où la bande l'a porté, pieds à l'aplomb de sa place)
		for e in lg.tapis.rangs(ordre, rangs_max):
			var np: int = _prevus(lg, int(ordre[int(e[0])][1]))
			for k in range(np):
				var gt: Vector3 = lg.global_transform * Vector3(lg.tapis.x + (float(k) - 0.5 * float(np - 1)) * 0.50, 0, float(e[1]))
				_dessiner(_profil_skieur(hash([cle, passes + int(e[0]), k])).merged({"n": Vector3.UP, "qn": Vector2(gt.x, gt.z)}), Vector2(gt.x, gt.z), cap, 0.0, n_c)
		return
	for r in range(mini(rangs_max + 1, ordre.size())):
		var n: int = _prevus(lg, int(ordre[r][1]), aval)
		var centre: Vector3
		if r == 0:
			centre = p0.lerp(p1, u)
		elif r < rangs_max:
			centre = p0 + Vector3(0, 0, arr * PAS_RANG * (float(r) - smoothstep(0.0, 1.0, u)))
		else:
			# rang qui arrive, en patinant
			centre = p0 + Vector3(0, 0, arr * (PAS_RANG * (float(r) - smoothstep(0.0, 1.0, u)) + RECUL_ARRIVEE * (1.0 - smoothstep(0.0, 1.0, u))))
			if u <= 0.001:
				continue
		for k in range(n):
			var g: Vector3 = lg.global_transform * (centre + Vector3((float(k) - 0.5 * float(n - 1)) * 0.62, 0, 0.18 * float(k % 2)))
			_dessiner(_profil_skieur(hash([cle, passes + r, k])).merged({"n": Vector3.UP, "qn": Vector2(g.x, g.z)}), Vector2(g.x, g.z), cap, 0.0, n_c)


## Sommet d'un télésiège de crête : ceux du siège qui passe le quai de ce brin se lèvent, tous.
func _sortie_sommet(lg: LigneRemontee, montee: bool) -> void:
	if _n_debarques() > PLACES_GARES / 2:
		return
	for i in range(lg.nombre_vehicules()):
		var x: float = lg.crete.avance(i, montee)
		var cle: Array = [lg.get_instance_id(), i]
		if x < 0.0 or x > 20.0:
			if x > 20.0 and x < 60.0:
				_vus_haut.erase(cle)
			continue
		if _vus_haut.has(cle):
			continue
		_vus_haut[cle] = true
		if x > 2.0:
			continue          # (déjà passé quand on est arrivé)
		var e: Array = lg._pax_veh.get(i, [])
		_debarquer(lg.vehicule(i), int(e[2]) if not e.is_empty() and bool(e[0]) == montee else 0)


func _sortie_amont(lg: LigneRemontee) -> void:
	if _n_debarques() > PLACES_GARES / 2:
		return
	var xd: float = lg.x_debarquement(false)
	for i in _proches(lg, false):
		var z: Array = lg.zone(lg._vehicules[i][1])
		var cle: Array = [lg.get_instance_id(), i]
		if z[0] != "gare_amont" or float(z[1]) < xd:
			_vus_haut.erase(cle)
			continue
		if _vus_haut.has(cle):
			continue
		_vus_haut[cle] = true
		if float(z[1]) > xd + 2.0:
			continue          # (déjà passé quand on est arrivé)
		var e: Array = lg._pax_veh.get(i, [])
		var n: int = int(e[2]) if not e.is_empty() and bool(e[0]) else 0
		_debarquer(lg.vehicule(i), n)


## Les n passagers du siège v se lèvent et glissent devant lui en s'écartant.
func _debarquer(v: VehiculeRemontee, n: int) -> void:
	var av: Vector3 = -v.global_transform.basis.z
	var lat: Vector3 = v.global_transform.basis.x
	for k in range(n):
		var w: float = (float(k) - 0.5 * float(n - 1)) * 0.5
		var p: Vector3 = v.global_position + lat * w + av * 0.9
		_n_ids += 1
		var d: Dictionary = _profil_skieur(_n_ids)
		var dirv: Vector3 = av * 2.4 + lat * (signf(w) if absf(w) > 0.1 else 0.4) * (0.5 + 0.5 * absf(w))
		d.merge({"q": Vector2(p.x, p.z), "v": Vector2(dirv.x, dirv.z), "t": 0.0, "e": 0.0})
		_descendus.append(d)


# --- à pied : télécabines, 3S, téléphériques (demande du 02/12/2026) --------------------------------------------------
## On sort, on marche vers le bout de la gare skis à la main, puis on chausse (T_CHAUSSE) et l'on part à ski.
const V_PIED: float = 1.2
const T_CHAUSSE: float = 3.0


## Un passager sorti, à pied. Rend true quand il disparaît.
func _marcher(d: Dictionary, delta: float, n_c: Array) -> bool:
	var q: Vector2 = d["q"]
	var y: float = maxf(float(d["y"]), 0.0)
	var sol: float = _hauteur(q) + 0.02
	if d.has("chausse"):
		d["chausse"] = float(d["chausse"]) - delta
		_dessiner_pied(d, Vector3(q.x, y, q.y), float(d["cap"]), float(d["e"]), 0.0, n_c)
		if float(d["chausse"]) <= 0.0:
			d.erase("pied")
			d.erase("chausse")
			d["v"] = Vector2(-sin(float(d["cap"])), -cos(float(d["cap"]))) * 2.0
			d["e"] = 15.0
			d["t"] = 0.0
		return false
	# (Funival : le long des gradins, à la hauteur du quai ; hors de vue au bout)
	if d.has("funi"):
		var lf: Funival = d["funi"]
		if not is_instance_valid(lf) or float(d["e"]) > float(d["e1"]) + float(d["e_quai"]):
			return true
		var loc_f: Vector3 = lf.global_transform.affine_inverse() * Vector3(q.x, 0.0, q.y)
		d["y"] = (lf.global_transform * Vector3(0, VehiculeFunival.y_plancher_monde(lf, clampf(-loc_f.z, 0.0, lf.longueur_h())), 0)).y
	# (télécabine moderne : du quai au-dessus de sa fosse au sol, par le plan incliné)
	if d.has("quai") and is_instance_valid(d["quai"][0]):
		d["y"] = float(d["quai"][2]) + LigneRemontee.GareTcdModerne.haut_monde(d["quai"][0], d["quai"][1], Vector3(q.x, 0.0, q.y))
	# (téléphérique : au fond du quai, on passe la porte du bâtiment ou l'escalier — hors de vue)
	if d.has("tph") and float(d["e"]) > float(d["e1"]) + float(d["e_quai"]):
		return true
	# (gare enterrée : du quai à la porte du vitrage, puis la piste)
	if d.has("route"):
		var ro: PackedVector3Array = d["route"]
		var v_r: Vector2 = Vector2(ro[0].x, ro[0].z) - q
		if v_r.length() < 0.35:
			ro.remove_at(0)
			d["route"] = ro
			if ro.is_empty():
				d.erase("route")
				d.erase("quai")
				d["dir2"] = Vector2(-sin(float(d["cap"])), -cos(float(d["cap"])))
				d["e"] = maxf(float(d["e"]), float(d["e1"]) + float(d["e_quai"]) + 0.01)
		if d.has("route"):
			d["dir1"] = v_r.normalized()
			d["dir2"] = d["dir1"]
			d["e"] = minf(float(d["e"]), float(d["e1"]))        # (toujours « dans la gare »)
			if ro.size() <= 1 and d.has("quai"):
				d.erase("quai")                                # (dehors : au sol de la piste)
			if not d.has("quai"):
				d["y"] = move_toward(float(d["y"]), sol, delta)
	# (passé le quai, il fait le tour d'une gare fermée voisine au lieu de la traverser)
	if not _emprises.is_empty() and float(d["e"]) > float(d["e1"]) + float(d["e_quai"]):
		var ob: Array = _gare_fermee(q + (d["dir2"] as Vector2) * 5.0, 0.0)
		if not ob.is_empty():
			var ec: float = 1.0 if _local(ob[0], q).x > (ob[2] as Rect2).get_center().x else -1.0
			d["dir2"] = (_monde(ob[0], Vector2(ec, 0.0)) - _monde(ob[0], Vector2.ZERO)).normalized()
	# d'abord droit dehors, puis vers le bout de la gare
	var dir: Vector2 = d["dir1"] if float(d["e"]) < float(d["e1"]) else d["dir2"]
	d["v"] = (d["v"] as Vector2).lerp(dir * V_PIED, minf(1.0, 3.0 * delta))
	d["cap"] = atan2(-(d["v"] as Vector2).x, -(d["v"] as Vector2).y)
	if float(d["e"]) > float(d["e1"]) + float(d["e_quai"]):
		# hors de la gare : on rejoint la neige
		d["y"] = move_toward(y, sol, 1.0 * delta)
		if absf(float(d["y"]) - sol) < 0.05 and float(d["e"]) > float(d["e1"]) + float(d["e_quai"]) + 2.0:
			if bool(d["skie"]):
				d["chausse"] = T_CHAUSSE
				d["v"] = Vector2.ZERO                  # (il chausse sur place : il glissait debout, puis tombait à la hauteur du sol)
			elif float(d["e"]) > 45.0 and (_hors_vue(q) or float(d["e"]) > 250.0):
				return true
	_dessiner_pied(d, Vector3(q.x, float(d["y"]), q.y), float(d["cap"]), float(d["e"]), 1.0, n_c)
	return float(d["t"]) > 70.0 and (_hors_vue(q) or float(d["t"]) > 220.0)


func _sortir_a_pied(p: Vector3, dehors: Vector3, long: Vector3, e1: float, e_quai: float, skie: bool) -> void:
	if _n_debarques() >= PLACES_GARES / 2:
		return
	_n_ids += 1
	var d: Dictionary = _profil_skieur(_n_ids)
	var d1: Vector2 = Vector2(dehors.x, dehors.z).normalized()
	var d2: Vector2 = (Vector2(long.x, long.z).normalized() + d1 * (0.15 * float(_n_ids % 3 - 1))).normalized()
	d.merge({"pied": true, "q": Vector2(p.x, p.z), "y": p.y, "v": d1 * V_PIED, "t": 0.0, "e": 0.0, "dir1": d1, "dir2": d2,
		"e1": e1 + 0.5 * float(_n_ids % 3), "e_quai": e_quai, "skie": skie, "cap": 0.0})
	_descendus.append(d)


var _a_bord_prec: Dictionary = {}         # [ligne, cabine] → passagers dessinés à l'image précédente (sorties)
const GROUPE_VU: int = 8


func _quai_cabines(lg: LigneRemontee, aval: bool, n_c: Array) -> void:
	var l: float = lg.longueur_zone(aval)
	var nz: String = "gare_aval" if aval else "gare_amont"
	# gare intermédiaire à arrêt réel (Jardin Alpin) : quai court, on descend puis on monte dans le sens de la cabine,
	# qui la traverse (LigneRemontee.echange_inter) ; ceux qui en sortent repartent à ski
	var inter: bool = lg.arret_inter(nz)
	var m: Vector2 = lg.x_montee_cabine(l, nz)
	var s_m: float = lg.s_gare(aval, m.y)
	var L: float = lg.longueur_h()
	var y: float = (lg.global_transform * Vector3(0, lg.terrain(0.0 if aval else L) + 0.05, 0)).y
	var moderne: bool = lg.quai_au_dessus()
	var enterree: bool = not LigneRemontee.GareEnterree.fiche(lg, aval).is_empty()
	# halle fermée : les rangs se serrent entre le bord du quai et le mur (le dernier le traversait)
	var cotes_h: Dictionary = GareFunitel.cotes(lg, aval) if String(GareFunitel.fiche(lg, aval).get("forme", "ouverte")) == "halle" else {}
	var etage: bool = not GareSocle.fiche(lg, aval).is_empty()
	var serre: float = 1.0 if cotes_h.is_empty() else clampf((float(cotes_h["W"]) - float(cotes_h["R"]) - 0.5 - 2.2) / 3.0, 0.3, 1.0)
	var bg: Basis = lg.global_transform.basis
	var fond: Vector3 = bg * Vector3(0, 0, 1.0 if aval else -1.0)      # vers le bout de la gare, loin de la ligne
	var ordre: Array = []
	for i in _proches(lg, aval):
		var z: Array = lg.zone(lg._vehicules[i][1])
		var d: float = fposmod(s_m - float(lg._vehicules[i][1]), lg.longueur_boucle)
		if d < lg.longueur_boucle * 0.4:
			ordre.append([d, i])
		# sorties : la cabine s'est vidée d'un passager depuis l'image précédente
		var cle: Array = [lg.get_instance_id(), i]
		if String(z[0]) != ("gare_aval" if aval else "gare_amont"):
			if String(z[0]) == "ligne":
				_a_bord_prec.erase(cle)
			continue
		var n: int = lg.a_bord_cabine(i)
		if float(z[1]) < l * 0.5 and _a_bord_prec.has(cle):
			var o: Vector3 = bg * lg._dehors(float(lg._vehicules[i][1]))
			var v: VehiculeRemontee = lg.vehicule(i)
			for k in range(int(_a_bord_prec[cle]) - n):
				var p: Vector3 = v.global_position + o * 1.3
				p.y = y
				var n_d: int = _descendus.size()
				_sortir_a_pied(p, o, fond, 1.6, 10.0, not aval or inter)
				if _descendus.size() > n_d:
					_quai_de_sortie(_descendus[-1], lg, aval, p)
					if enterree:
						_descendus[-1]["route"] = LigneRemontee.GareEnterree.sortie(lg, aval, _n_ids)
		_a_bord_prec[cle] = n
	ordre.sort()
	# (à l'intermédiaire, on monte dans le sens de la cabine qui traverse : vers le haut au tronçon du dessous)
	if ordre.is_empty() or OccupationRemontees.taux(lg, (not aval) if inter else aval) <= 0.0:
		return
	var course: float = m.y - m.x
	var s_mi: float = lg.s_gare(aval, (m.x + m.y) * 0.5)
	# (intermédiaire : la cabine qui traverse quitte la boucle de sa ligne, la file suit son chemin — _pos_vehicule)
	var recul: Vector3 = fond * _recul_retour(lg, V_PIED)
	if recul != Vector3.ZERO and (etage or not cotes_h.is_empty()):
		return                                # (gare close : ils en ressortent quand la file y est revenue)
	var pm: Vector3 = lg.global_transform * ((lg._pos_vehicule(int(ordre[0][1]), s_mi) if inter else lg._point_cable(s_mi)[0]) as Vector3)
	var om: Vector3 = bg * lg._dehors(lg.s_gare(aval, (m.x + m.y) * 0.5))
	var tm: Vector3 = om.cross(Vector3.UP)
	var u0: float = clampf(1.0 - float(ordre[0][0]) / course, 0.0, 1.0)
	for r in range(mini(2, ordre.size())):
		var i2: int = ordre[r][1]
		var n2: int = mini(_prevus_sens(lg, i2, aval), GROUPE_VU)
		if inter:
			var ech: Vector3i = lg.echange_inter(i2, nz)
			n2 = mini(maxi(ech.z - ech.y, 0), GROUPE_VU)
		var d2: float = float(ordre[r][0])
		for k in range(n2):
			var base: Vector3 = pm + om * (2.2 + serre * (0.8 * float(k / 4) + 2.2 * (float(r) - (smoothstep(0.0, 1.0, u0) if r > 0 else 0.0)))) + tm * ((float(k % 4) - 1.5) * 0.75 + 0.2 * float(k / 4)) + recul
			var d_k: float = course * (1.0 - float(k + 1) / float(n2))           # monte quand il reste d_k
			if d2 <= d_k:
				continue
			var u: float = clampf(1.0 - (d2 - d_k) / 1.6, 0.0, 1.0) if recul == Vector3.ZERO else 0.0
			var but: Vector3 = base
			if u > 0.0:
				var vc: VehiculeRemontee = lg.vehicule(i2)
				but = vc.global_position + bg * lg._dehors(float(lg._vehicules[i2][1])) * 0.9
			var p2: Vector3 = base.lerp(but, u)
			p2.y = y + (LigneRemontee.GareTcdModerne.haut_monde(lg, aval, p2) if moderne else 0.0)
			var f: Vector3 = (but - base) if u > 0.0 else -om
			_dessiner_pied(_profil_skieur(hash([lg.get_instance_id(), i2, k, int(lg._pax_veh.get(i2, [0, 0])[1])])), p2,
				atan2(-f.x, -f.z), u * base.distance_to(but), 1.0 if (u > 0.0 or recul != Vector3.ZERO or (r == 1 and u0 > 0.0)) else 0.0, n_c)


## Passagers qu'aura le véhicule i au prochain départ dans ce sens.
func _prevus_sens(lg: LigneRemontee, i: int, montee: bool) -> int:
	var e: Array = lg._pax_veh.get(i, [])
	if not e.is_empty() and bool(e[0]) == montee:
		return int(e[2])
	var tour: int = (int(e[1]) + 1) if not e.is_empty() else int(OccupationRemontees.heure() * 6.0)
	return OccupationRemontees.occupants(lg, lg.places_vehicule(), i, tour, montee)


## Téléphérique à quai : ceux qui sortent, ceux qui attendent puis entrent (Telepherique.passagers_vus).
func _quai_tph(lg: Telepherique, aval: bool, n_c: Array) -> void:
	var bg: Basis = lg.global_transform.basis
	var fond: Vector3 = bg * Vector3(0, 0, 1.0 if aval else -1.0)
	var y: float = (lg.global_transform * Vector3(0, lg.terrain(0.0 if aval else lg.longueur_h()) + 0.05, 0)).y
	for i in range(mini(2, lg._vehicules.size())):
		var cle: Array = [lg.get_instance_id(), i]
		if lg.zone_vehicule(i) != ("gare_aval" if aval else "gare_amont"):
			continue
		var v: VehiculeRemontee = lg.vehicule(i)
		# (côté des portes : vers l'extérieur de la voie)
		var o: Vector3 = bg * Vector3(signf(lg._x_brin(i == 0)), 0, 0)
		var n: int = lg.passagers_vus(i)
		var lq: float = _long_quai_tph(lg, aval)
		var a_quai: bool = String(lg._phase) == "quai"
		var sort: bool = a_quai and Telepherique.T_QUAI - lg._t_quai < Telepherique.T_QUAI * 0.45
		if sort and _a_bord_prec.has(cle):
			# (une sortie dessinée pour deux passagers : 60 personnes d'un coup dépasseraient les places)
			for k in range(int(_a_bord_prec[cle]) / 2 - n / 2):
				var p: Vector3 = v.global_position + o * 1.7 + fond * (float(_n_ids % 3 - 1) * 0.5)
				p.y = y
				var n0: int = _descendus.size()
				_sortir_a_pied(p, o, fond, 0.3, lq, not aval)
				if _descendus.size() > n0:
					_descendus[n0]["tph"] = true
		_a_bord_prec[cle] = n
		# attente : les derniers entrent en fin d'arrêt ; on ne dessine que les GROUPE_TPH plus proches de la porte
		var total: int = lg.passagers_cabine(i)
		var reste: int = 0
		if a_quai and not sort:
			reste = total - n
		elif a_quai:
			reste = total
		var vus: int = mini(mini(reste, 14), int((lq - 0.5) / 0.55) + 1)
		var u_f: float = 0.0
		if a_quai and not sort and total > 0:
			u_f = fposmod(float(total) * clampf((Telepherique.T_QUAI - lg._t_quai - Telepherique.T_QUAI * 0.48) / (Telepherique.T_QUAI * 0.42), 0.0, 1.0) + 0.5, 1.0)
		for k2 in range(vus):
			var rg: float = maxf(float(k2) - u_f, 0.0)
			# file le long du quai, sur la bande hors des baies, vers le fond de la gare : vers le dehors, elle sortait
			# du quai (1,4 à 1,6 m de bande) et les gens marchaient dans le vide (essai PC du 06/12/2026, Grande Motte)
			var p2: Vector3 = v.global_position + o * (2.2 + 0.15 * sin(float(k2) * 2.4)) + fond * (0.55 * rg)
			p2.y = y
			var cap: float = atan2(fond.x, fond.z) if rg > 0.3 else atan2(o.x, o.z)
			_dessiner_pied(_profil_skieur(hash([cle, lg._tour_cab, total - reste + k2])), p2, cap, u_f * 0.55, 1.0 if u_f > 0.0 else 0.0, n_c)


## Longueur de quai derrière la cabine à quai, de son centre au fond de la gare (plans de TphGrandeMotte.plan_quai et
## Telepherique._plan_quai_fornet) : la file d'attente et ceux qui sortent n'en dépassent pas.
func _long_quai_tph(lg: Telepherique, aval: bool) -> float:
	# (gare du bâtiment existant, reconnue par ses données — pas par la clé de la ligne, que le moteur ne connaît pas)
	if lg.gare_aval_existante:
		# aval : façade du bâtiment à 6 m du centre de la cabine ; amont : bout du quai à 6,8 m
		return 5.6 if aval else 6.4
	return Telepherique.D_QUAI + 1.6


## Funival à quai : deux rangs à chaque porte, des deux côtés, qui entrent peu à peu ; ceux du voyage fini sortent par les
## portes et suivent les gradins (un dessiné pour FUNI_PART passagers).
const FUNI_PART: int = 6


func _quai_funival(lg: Funival, aval: bool, n_c: Array) -> void:
	var fond: Vector3 = lg.global_transform.basis * Vector3(0, 0, 1.0 if aval else -1.0)
	for i in range(mini(2, lg._vehicules.size())):
		if lg.zone_vehicule(i) != ("gare_aval" if aval else "gare_amont") or not (lg.vehicule(i) is VehiculeFunival):
			continue
		var v: VehiculeFunival = lg.vehicule(i)
		var cle: Array = [lg.get_instance_id(), i]
		var a_quai: bool = String(lg._phase) == "quai"
		var te: float = Telepherique.T_QUAI - lg._t_quai
		var sort: bool = a_quai and te < Telepherique.T_QUAI * 0.45
		var n: int = lg.passagers_vus(i)
		if sort and _a_bord_prec.has(cle):
			for k in range(int(_a_bord_prec[cle]) / FUNI_PART - n / FUNI_PART):
				var kp: int = (_n_ids * 5) % VehiculeFunival.N_COMP
				var sx: float = 1.0 if _n_ids % 2 == 0 else -1.0
				var z: float = VehiculeFunival.z_comp(kp)
				var p: Vector3 = v.global_transform * Vector3(sx * (VehiculeFunival.DEMI_LARGEUR + 0.3), v.y_plancher(z), z)
				_sortir_a_pied(p, v.global_transform.basis.x * sx, fond, 0.7, 14.0, false)
				if not _descendus.is_empty():
					(_descendus[_descendus.size() - 1] as Dictionary)["funi"] = lg
		_a_bord_prec[cle] = n
		var total: int = lg.passagers_cabine(i)
		if not a_quai or total <= 0:
			continue
		var q: float = 2.0 * (1.0 if sort else clampf(1.0 - (te - Telepherique.T_QUAI * 0.48) / (Telepherique.T_QUAI * 0.42), 0.0, 1.0)) * clampf(float(total) / float(lg.places_cabine()) * 1.6, 0.0, 1.0)
		for kc in range(VehiculeFunival.N_COMP):
			for sx2 in [-1.0, 1.0]:
				for pr in range(2):
					var rang: float = q - 1.0 - float(pr)
					if rang <= -1.0:
						continue
					var z2: float = VehiculeFunival.z_comp(kc) + 0.22 * float(pr) - 0.1
					var w: Vector3 = v.global_transform * Vector3(sx2 * (VehiculeFunival.DEMI_LARGEUR + 0.95 + 0.75 * rang), v.y_plancher(VehiculeFunival.z_comp(kc)), z2)
					var dv: Vector3 = v.global_transform.basis.x * sx2
					_dessiner_pied(_profil_skieur(hash([cle, lg._tour_cab, kc, sx2, pr])), w, atan2(dv.x, dv.z), q * 0.75, 0.0 if sort or q >= 2.0 else 1.0, n_c)


# --- téléskis : la file, le départ, l'arrivée (demande du 02/12/2026) --------------------------------------------------
var _tk: Dictionary = {}                  # ligne → {"vus": {i: true}, "t": avance, "passes": rangs partis, "haut": {i: [pos]}}


func _etat_tk(lg: LigneRemontee) -> Dictionary:
	var c: int = lg.get_instance_id()
	if not _tk.has(c):
		_tk[c] = {"vus": {}, "t": 1.0, "passes": 0, "haut": {}}
	return _tk[c]


## La file derrière le départ : un rang avance chaque fois qu'une perche emmène le premier (LigneRemontee l'y dessine).
func _file_teleski(lg: LigneRemontee, delta: float, rangs_max: int, n_c: Array) -> void:
	if OccupationRemontees.taux(lg, true) <= 0.0 or lg.regime() <= 0.0:
		return
	var e: Dictionary = _etat_tk(lg)
	var s0: float = float(lg._zones[0][1]) + 0.3
	var pc0: Vector3 = lg.global_transform * (lg._point_cable(s0)[0] as Vector3)
	var f: Vector3 = lg.global_transform.basis * Vector3(0, 0, -1)
	f.y = 0.0
	f = f.normalized()
	var p0: Vector3 = lg.global_transform * TeleskiGare.place_file(lg, 0.0)
	p0.y = pc0.y
	var recul: float = _recul_retour(lg, V_PATIN) / TeleskiGare.PAS_FILE
	var vus: Dictionary = {}
	for k in range(lg.tires_indices.size()):
		if lg.tires_positions[k].distance_to(p0) < 12.0:
			var i: int = lg.tires_indices[k]
			vus[i] = true
			if not (e["vus"] as Dictionary).has(i) and lg.tires_positions[k].distance_to(p0) < 4.0 and float(e["t"]) >= 1.0:
				e["t"] = 0.0
				e["passes"] = int(e["passes"]) + 1
	e["vus"] = vus
	e["t"] = minf(1.0, float(e["t"]) + delta / 1.6)
	var u: float = smoothstep(0.0, 1.0, float(e["t"]))
	# (le joueur au départ ou dans la file : on lui laisse la place)
	var jp: Vector3 = Vector3.INF
	for m in get_tree().get_nodes_in_group("skieur_joueur"):
		jp = (m as Node3D).global_position
	var deux: bool = lg.famille == "perche_tbar"
	var lat: Vector3 = f.cross(Vector3.UP)
	var cap: float = atan2(-f.x, -f.z)
	for r in range(rangs_max + 1):
		var rg: float = float(r) + 1.0 - u
		if r == rangs_max:
			rg += 6.0 * (1.0 - u)              # (celui qui arrive)
		var n: int = 1 if not deux or hash([int(e["passes"]) + r, 5]) % 4 == 0 else 2
		for k2 in range(n):
			var p: Vector3 = lg.global_transform * TeleskiGare.place_file(lg, rg + recul) + lat * ((float(k2) - 0.5 * float(n - 1)) * 0.76)
			p.y = pc0.y
			if p.distance_to(jp) < 1.4:
				continue
			_dessiner(_profil_skieur(hash([lg.get_instance_id(), int(e["passes"]) + r, k2])), Vector2(p.x, p.z), cap, 0.0, n_c)


## En haut : la perche lâchée, on s'écarte de la ligne et l'on part à ski.
func _sortie_teleski(lg: LigneRemontee) -> void:
	var e: Dictionary = _etat_tk(lg)
	var s1: float = float(lg._zones[1][0])
	var haut: Dictionary = {}
	for k in range(lg.tires_indices.size()):
		var i: int = lg.tires_indices[k]
		if s1 - float(lg._vehicules[i][1]) < 25.0 and s1 - float(lg._vehicules[i][1]) > -1.0:
			if not haut.has(i):
				haut[i] = []
			(haut[i] as Array).append(lg.tires_positions[k])
	var f: Vector3 = lg.global_transform.basis * Vector3(0, 0, -1)
	var cote: Vector3 = lg.global_transform.basis * Vector3(signf(lg._x_brin(true)), 0, 0)
	for i2 in (e["haut"] as Dictionary):
		if haut.has(i2) or String(lg.zone(lg._vehicules[i2][1])[0]) == "ligne" or _n_debarques() > PLACES_GARES / 2:
			continue
		for p in e["haut"][i2]:
			_n_ids += 1
			var d: Dictionary = _profil_skieur(_n_ids)
			var dv: Vector3 = f * 1.8 + cote * 1.6
			d.merge({"q": Vector2(p.x, p.z), "v": Vector2(dv.x, dv.z), "t": 0.0, "e": 0.0})
			_descendus.append(d)
	e["haut"] = haut


## Au bout de sa piste : une autre piste qui part à moins de 30 m, vers le bas ; sinon rien.
func _enchainer(ag: Dictionary) -> bool:
	var q: Vector2 = _point(int(ag["i"]), float(ag["s"]))
	var best: Array = []
	for e in _echantillons(q, 0.0, 30.0):
		if int(e[0]) == int(ag["i"]) or pistes_fermees.has(int(e[0])):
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


## Vitesse d'un skieur de la foule qui descend à `v` par vent nul, avec un vent `w` le long de sa course (> 0 : de dos),
## à hauteur d'homme. Même traînée que le joueur (SkieurJoueur.K_AIR, par kilo) : à l'équilibre, la pente moins le
## frottement (MOTEUR_FOULE, ESTIMÉ : celui de la pente de 10° de banc_vent_effets) paie l'air, k·(v − w)·|v − w|, et le
## travail des carres dans les virages, b·v², b tiré de l'allure sans vent. De face, il ralentit ; au pire il pousse sur
## ses bâtons à V_FACE_MIN.
const MOTEUR_FOULE: float = 1.2          # m/s²
const V_FACE_MIN: float = 1.2            # m/s — ESTIMÉ
static func vitesse_vent(v: float, w: float) -> float:
	if v < 0.5:
		return v
	var ka: float = SkieurJoueur.K_AIR
	var m: float = maxf(MOTEUR_FOULE, 1.5 * ka * v * v)
	var b: float = (m - ka * v * v) / (v * v)
	var x: float
	if m >= b * w * w or w <= 0.0:                     # il va plus vite que le vent
		var a: float = ka + b
		x = (ka * w + sqrt(maxf(ka * ka * w * w - a * (ka * w * w - m), 0.0))) / a
	else:                                              # le vent le pousse
		var a2: float = b - ka
		x = w if absf(a2) < 1e-6 else (-ka * w + sqrt(maxf(ka * ka * w * w + a2 * (ka * w * w + m), 0.0))) / a2
	return clampf(x, minf(V_FACE_MIN, v), 1.6 * v)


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
		_relever_stations(c)
		n_voulu = mini(int(round(float(n_max()) * OccupationRemontees.affluence_pistes() * _part_debit())),
			(_mmi[0] as MultiMeshInstance3D).multimesh.instance_count)
		if n_voulu == 0:
			n_voulu = n_nocturnes()
	# trop loin ou en trop : retirés ; manquants : ajoutés hors de la vue proche
	for k in range(_agents.size() - 1, -1, -1):
		# (position de l'image précédente, gardée au dessin)
		var q0: Vector2 = _agents[k]["q"] if _agents[k].has("q") else _point(int(_agents[k]["i"]), float(_agents[k]["s"]))
		if q0.distance_to(c) > PORTEE + 20.0 or pistes_fermees.has(int(_agents[k]["i"])):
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
		# (hors de vue seulement : à la fermeture d'une remontée, les skieurs en trop s'effaçaient devant le joueur)
		if _agents[k].has("retirer") and (n_voulu == 0 or not _agents[k].has("q") or _hors_vue(_agents[k]["q"])):
			_agents.remove_at(k)
	# (élèves dont le moniteur est parti : ils finissent seuls)
	var vivants: Dictionary = {}
	for ag0 in _agents:
		vivants[int(ag0["id"])] = ag0
	for k0 in range(_agents.size() - 1, -1, -1):
		if _agents[k0].has("suit") and not vivants.has(int(_agents[k0]["suit"])):
			_seul(_agents[k0])
	var essais: int = 0
	# (ceux qui quittent une remontée fermée comptent encore : ils vont reprendre une piste)
	var n_partis: int = _descendus.size() - _n_debarques()
	while _agents.size() - _n_eleves() + n_partis < n_voulu and essais < 4:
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
			el.resize(clampi(_capacite() - coureurs_par_parcours() * 2 - _agents.size(), 0, el.size()))
			_agents.append_array(el)
			vivants[int(ag["id"])] = ag
	# avance et dessin
	var n_c: Array = [0, 0, 0, 0, 0, 0, 0]      # places prises : 4 corps, skieurs (jambes : × 2), skieurs tombés
	# champ de vision : demi-angle de la diagonale de l'image, plus une marge (corps, ombre portée vers le champ)
	_axe_vue = -cam.global_transform.basis.z
	_oeil = pc
	var taille_vue: Vector2 = get_viewport().get_visible_rect().size
	var format: float = taille_vue.x / maxf(taille_vue.y, 1.0)
	_cos_champ = cos(minf(atan(tan(deg_to_rad(cam.fov) * 0.5) * sqrt(1.0 + format * format)) + MARGE_CHAMP, PI))
	_t_pique -= delta
	positions.clear()
	a_terre.clear()
	var n_front: int = 0
	var d_front: float = 160.0
	var front_proche: int = -1
	_avancer_coureurs(delta, c, pc, n_c)
	var vent: Vector3 = Meteo.vent_monde(Meteo.horloge(), pc.y) * Meteo.K_SOL if Meteo.actif else Vector3.ZERO
	_gares_sieges(delta, pc, n_c)
	for k2 in range(_agents.size() - 1, -1, -1):
		var ag2: Dictionary = _agents[k2]
		var i: int = ag2["i"]
		var l: PackedFloat32Array = _longs[i]
		var s: float = float(ag2["s"]) + float(ag2["sens"]) * float(ag2.get("v_vent", ag2["v"])) * delta
		if ag2.has("suit"):
			# élève : la position du moniteur, PAS_ELEVES × rang plus haut sur SA trace (même piste, mêmes virages)
			var chef: Dictionary = vivants.get(int(ag2["suit"]), {})
			if chef.is_empty() or int(chef["i"]) != i:
				_seul(ag2)
				continue
			s = float(chef["s"]) - float(chef["sens"]) * PAS_ELEVES * float(ag2["rang"])
			if s < 0.0 or s > l[l.size() - 1]:
				continue
		if ag2.has("cible"):
			if not is_instance_valid(ag2["ligne"].get("lg")) or not OccupationRemontees.accueille(ag2["ligne"]["lg"]):
				_repartir(ag2, k2, n_c)
				continue
			if not _vers_remontee(ag2, delta, n_c, pc):
				_agents.remove_at(k2)
			continue
		if s < 0.0 or s > l[l.size() - 1]:
			ag2["s"] = clampf(s, 0.0, l[l.size() - 1])
			# (au bout de la piste, une remontée tout près : on y va en patinant, on embarque)
			var g: Dictionary = _gare_proche(_point(i, float(ag2["s"])), R_GARE_FIN) if not ag2.has("suit") else {}
			if not g.is_empty() and _rng.randf() < 0.85:
				ag2["cible"] = g["aval"]
				ag2["ligne"] = g
				ag2["attente_q"] = 0.0
				ag2["q"] = _point(i, float(ag2["s"]))
				continue
			if not _enchainer(ag2):
				if ag2.has("vu") and not _gare_fermee(ag2["vu"], R_GARE_FIN).is_empty():
					_repartir(ag2, k2, n_c)            # (remontée fermée au bout de la piste : il s'éloigne)
				else:
					_agents.remove_at(k2)
					if ag2.has("vu") and not _hors_vue(ag2["vu"]):
						# (bout de piste sous les yeux du joueur : il continue sur sa lancée au lieu de s'effacer)
						var sf: float = float(ag2["s"])
						var vf: Vector2 = _point(i, sf) - _point(i, clampf(sf - float(ag2["sens"]) * 6.0, 0.0, l[l.size() - 1]))
						_partir(ag2, ag2["vu"], vf.normalized() * V_PATIN)
						_dessiner(_descendus[-1], ag2["vu"], atan2(-vf.x, -vf.y), 0.0, n_c)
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
		if vent.length_squared() > 9.0:
			ag2["v_vent"] = vitesse_vent(float(ag2["v"]), vent.x * tg.x + vent.z * tg.y)
		elif ag2.has("v_vent"):
			ag2.erase("v_vent")
		var nrm: Vector2 = Vector2(-tg.y, tg.x)
		var w: float = TAU / float(ag2["per"])
		var arg: float = s * sg * w + float(ag2["ph"])
		var lat: float = float(ag2["dec"]) + float(ag2["amp"]) * sin(arg)
		var p2: Vector2 = q + nrm * lat
		if not _emprises.is_empty():
			p2 = _contourner(ag2, p2)
		ag2["vu"] = p2
		# cap le long de la trace (axe + balancement)
		# hors du champ et pas tout près : il avance, mais on ne le pose pas (jambes, skis, sept écritures par skieur —
		# les deux tiers du temps de cette boucle, mesuré à Tignes le 05/12/2026)
		if not tout_dessiner and Vector2(p2.x - pc.x, p2.y - pc.z).length_squared() > PRES_TOUJOURS * PRES_TOUJOURS \
				and _hors_champ(Vector3(p2.x, _hauteur(p2), p2.y)):
			continue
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
		# (skieur ordinaire : une fois sur trois, selon la couleur de la piste — 02/12/2026)
		var coul_p: int = int(PistesDonnees.PISTES[i][1])
		if (typ != "normal" or (int(ag2["id"]) % 3 == 0 and coul_p >= 0 and coul_p <= 3)) and pos.distance_to(pc) < R_PIQUE and int(ag2.get("suit", ag2["id"])) != _dernier_croise \
				and _t_pique <= 0.0:
			_t_pique = ATTENTE_PIQUE
			_dernier_croise = int(ag2.get("suit", ag2["id"]))
			croise.emit("esf" if typ == "eleve" else ("croise_piste_%d" % coul_p if typ == "normal" else typ))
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
		var nk: int = n_c[k3] if k3 < MM_SKIS else (2 * n_c[5] if k3 == MM_POSES else (2 * n_c[6] if k3 == MM_BOTTES else 2 * n_c[4]))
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


## Compétiteurs à dossard, comme une vraie course (retour d'essai PC/PWA du 01/12/2026 : « ils apparaissent comme des
## fantômes et déjà à pleine vitesse ; ils attendent, s'avancent dans la cabane, s'élancent ») : les 30 premiers
## dossards de l'édition. En file derrière la cabane ; le premier entre dans la cabane, attend le top, pousse sur
## ses bâtons à travers la baguette et accélère ; un départ toutes les INTERVALLE[disc] s ; arrivé (ou sorti en
## route), il freine, s'arrête, puis retourne au bout de la file avec le dossard suivant de la liste.
const INTERVALLE: Dictionary = {"SL": 8.0, "GS": 10.0, "SG": 14.0, "DH": 16.0}
const T_CABANE: float = 4.0               # s dans la cabane avant le top
const A_ELAN: float = 5.0                 # m/s² : poussée des bâtons et pente au départ
const DEC_ARRIVEE: float = 7.0            # m/s² : dérapage d'arrêt après la ligne
const T_ARRET: float = 4.0                # s arrêté dans l'aire d'arrivée
var _n_file: int = 0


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
		var a: PackedVector2Array = pa["pts"]
		var iv: float = float(INTERVALLE.get(String(pa["disc"]), 10.0))
		var n_tot: int = coureurs_par_parcours()
		if siens.is_empty():
			# première vue : les premiers dossards déjà en piste, espacés d'un intervalle, les autres en file
			pa["prochain"] = 0
			pa["t_dep"] = iv
			var m: int = -1
			for k in range(n_tot):
				_n_ids += 1
				var x: Dictionary = {"id": _n_ids, "parc": j, "type": "comp", "casque": true, "ech": 1.0}
				_prendre_depart(x, pa)
				if m < 0:
					m = int(floor(L / float(x["v"]) / iv))          # (coureurs en piste à intervalle régulier)
				var t_course: float = float(m - k) * iv
				if k < m and t_course < L / float(x["v"]) * 0.95 and float(x["dnf_s"]) < 0.0:
					x["etat"] = "course"
					x["s"] = minf(float(x["v"]) * t_course, L - 1.0)
					x["v_cur"] = float(x["v"])
					x["chrono"] = t_course
				else:
					_en_file(x)
				siens.append(x)
				_coureurs.append(x)
		# départ et repères du haut (cabane : 1,6 m en amont du portillon, porte au fond à 3,2 m)
		var q0: Vector2 = a[0]
		var tg0: Vector2 = (_sur_parcours(pa, 6.0) - q0).normalized()
		var nr0: Vector2 = Vector2(-tg0.y, tg0.x)
		var cap0: float = atan2(-tg0.x, -tg0.y)
		var file: Array = siens.filter(func(x: Dictionary) -> bool: return x["etat"] == "file")
		file.sort_custom(func(u: Dictionary, v: Dictionary) -> bool: return int(u["rang"]) < int(v["rang"]))
		var dans_cabane: bool = siens.any(func(x: Dictionary) -> bool: return x["etat"] == "cabane")
		pa["t_dep"] = float(pa.get("t_dep", iv)) - delta
		if not dans_cabane and not file.is_empty() and float(pa["t_dep"]) <= T_CABANE:
			var x5: Dictionary = file.pop_front()
			x5["etat"] = "cabane"
			x5["t"] = maxf(float(pa["t_dep"]), 1.0)
		for x in siens:
			var etat: String = x["etat"]
			var q: Vector2
			var cap: float = cap0
			var roll: float = 0.0
			var txt: String = "%d · %s (%s)" % [int(x["dossard"]), String(x["nom"]), String(x["nat"])]
			if etat == "file":
				var r: int = file.find(x)
				q = q0 - tg0 * (8.2 + 1.5 * float(r / 3)) + nr0 * (float(r % 3) - 1.0) * 1.3
			elif etat == "cabane":
				q = q0 - tg0 * 0.9
				x["t"] = float(x["t"]) - delta
				if float(x["t"]) <= 0.0:
					x["etat"] = "course"
					x["s"] = 0.0
					x["v_cur"] = 0.0
					x["chrono"] = 0.0
					pa["t_dep"] = iv
			elif etat == "course":
				x["v_cur"] = minf(float(x["v_cur"]) + A_ELAN * delta, float(x["v"]))
				var sx: float = float(x["s"]) + float(x["v_cur"]) * delta
				x["chrono"] = float(x["chrono"]) + delta
				if sx >= L or (float(x["dnf_s"]) > 0.0 and sx >= float(x["dnf_s"])):
					# fin de manche : arrivée (ou sortie du tracé) ; freinage à partir d'ici
					var qe: Vector2 = _sur_parcours(pa, minf(sx, L))
					var te: Vector2 = (qe - _sur_parcours(pa, minf(sx, L) - 3.0)).normalized()
					if float(x["dnf_s"]) > 0.0 and sx < L:
						te = te.rotated(0.6 * (1.0 if _rng.randf() < 0.5 else -1.0))     # (il sort du tracé)
					x["etat"] = "arrivee"
					x["q_fin"] = qe
					x["t_fin"] = te
					x["e"] = 0.0
					x["fini"] = sx >= L
					sx = minf(sx, L)
				x["s"] = sx
				q = _sur_parcours(pa, sx)
				var qa: Vector2 = _sur_parcours(pa, sx - 2.0)
				var qb: Vector2 = _sur_parcours(pa, sx + 2.0)
				var t1: Vector2 = (q - qa).normalized() if q.distance_to(qa) > 1e-3 else tg0
				var t2: Vector2 = (qb - q).normalized() if qb.distance_to(q) > 1e-3 else t1
				var tg: Vector2 = (t1 + t2).normalized()
				var nrm: Vector2 = Vector2(-tg.y, tg.x)
				# (courbure signée : > 0 vers la droite du coureur ; penché vers l'intérieur, comme la foule)
				var kappa: float = (t2 - t1).dot(nrm) / 2.0
				var v: float = float(x["v_cur"])
				roll = -clampf(atan(v * v * kappa / 9.81), -0.95, 0.95)
				cap = atan2(-tg.x, -tg.y)
				txt += "  " + TracesCourse.chrono(float(x["chrono"]))
			else:
				# arrivée : dérapage d'arrêt dans le prolongement, puis arrêté, puis retour en file
				var v2: float = maxf(float(x["v_cur"]) - DEC_ARRIVEE * delta, 0.0)
				x["e"] = float(x["e"]) + 0.5 * (v2 + float(x["v_cur"])) * delta
				x["v_cur"] = v2
				var te2: Vector2 = x["t_fin"]
				q = (x["q_fin"] as Vector2) + te2 * float(x["e"])
				cap = atan2(-te2.x, -te2.y) + (0.9 if v2 < 6.0 else 0.0)        # (de travers pour freiner)
				txt += ("  " + TracesCourse.chrono(float(x["chrono"]))) if bool(x["fini"]) else "  DNF"
				if v2 <= 0.0:
					x["arret"] = float(x.get("arret", 0.0)) + delta
					if float(x["arret"]) > T_ARRET:
						x.erase("arret")
						_prendre_depart(x, pa)
						_en_file(x)
			var dd: Dictionary = _dessiner(x, q, cap, roll, n_c)
			if dd.is_empty():
				continue
			# (en file, seul le premier a son étiquette : sinon un paquet illisible)
			if etat == "file" and file.find(x) >= 1:
				txt = ""
			_poser_dossard(nd, dd["tc"], int(x["dossard"]), txt)
			nd += 1
			if etat == "course" and (dd["pos"] as Vector3).distance_to(pc) < R_PIQUE * 1.5 and _t_pique <= 0.0 \
					and int(x["id"]) != _dernier_croise:
				_t_pique = ATTENTE_PIQUE
				_dernier_croise = int(x["id"])
				croise.emit("course")
	for k in range(nd, _dossards.size()):
		(_dossards[k] as Node3D).visible = false


func _en_file(x: Dictionary) -> void:
	_n_file += 1
	x["etat"] = "file"
	x["rang"] = _n_file
	x.erase("n")


## Coureur suivant de la liste de départ réelle du parcours (CoursesFis : dossard, nom, nation, temps de 1re manche ;
## les coureurs_par_parcours() premiers dossards) : vitesse réglée pour arriver en son vrai temps, élan compris ;
## abandon réel : il sort en route. Sans liste : coureur anonyme.
func _prendre_depart(x: Dictionary, pa: Dictionary) -> void:
	var l: PackedFloat32Array = pa["l"]
	var L: float = l[l.size() - 1]
	var liste: Array = pa["liste"]
	x["s"] = 0.0
	x["chrono"] = 0.0
	x["dnf_s"] = -1.0
	x["v_cur"] = 0.0
	x["fille"] = String(pa["disc"]) in ["DH", "SG"]        # (données : géant et slalom messieurs, vitesse dames)
	if liste.is_empty():
		x["dossard"] = _rng.randi_range(1, 40)
		x["nom"] = "?"
		x["nat"] = ""
		x["v"] = float(pa["v"]) * _rng.randf_range(0.92, 1.06)
		return
	var n_l: int = mini(liste.size(), coureurs_par_parcours())
	var e: Array = liste[int(pa["prochain"]) % n_l]
	pa["prochain"] = int(pa["prochain"]) + 1
	x["dossard"] = int(e[0])
	x["nom"] = String(e[1])
	x["nat"] = String(e[2])
	var t: float = float(e[3])
	if t > 0.0:
		# (élan de 0 à v en v / A_ELAN : il perd v / (2 A_ELAN) s ; v corrigée pour finir en t)
		var v: float = L / t
		for it in range(4):
			v = L / maxf(t - v / (2.0 * A_ELAN), t * 0.5)
		x["v"] = v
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
		et.font_size = 32
		et.fixed_size = true
		et.pixel_size = 0.0006
		et.outline_size = 8
		et.modulate = Color(1.0, 0.92, 0.25)
		et.outline_modulate = Color(0.0, 0.0, 0.0, 1.0)
		et.shaded = false
		et.position = Vector3(0.0, 0.95, 0.0)
		et.visibility_range_end = 220.0
		d.add_child(et)
		add_child(d)
		_dossards.append(d)
	var dn: Node3D = _dossards[k]
	dn.visible = true
	dn.global_transform = tc * Transform3D(Basis(), Vector3(0.0, Y_DOSSARD, 0.0))
	var et2: Label3D = dn.get_node("Etiquette")
	et2.text = etiquette
	# (d'aplomb au-dessus des pieds : dans le repère du buste, elle passait sous la neige quand il se couche en virage —
	# retour d'essai PC/PWA du 02/12/2026)
	et2.global_position = tc.origin + Vector3.UP * 2.35
	if int(dn.get_meta("no", -1)) != no:
		dn.set_meta("no", no)
		var m: ArrayMesh = RemonteeKit.maillage_texte(str(no), 64, 0.0028, 4.0, HORIZONTAL_ALIGNMENT_CENTER, true)
		(dn.get_node("No0") as MeshInstance3D).mesh = m
		(dn.get_node("No1") as MeshInstance3D).mesh = m

## Écrit le skieur `ag2` (pieds en p2, cap, inclinaison) dans les tampons : corps, skis, cuisses, tibias (et skis posés
## des tombés) ; {} s'il n'y a plus de place.
var _axe_vue: Vector3 = Vector3.FORWARD
var _oeil: Vector3 = Vector3.ZERO
var _cos_champ: float = -1.0

## Vrai si un skieur posé là (pieds) n'a pas à être dessiné : hors du champ de vision élargi, et pas tout près.
func _hors_champ(pieds: Vector3) -> bool:
	if tout_dessiner:
		return false
	var vers: Vector3 = pieds + Vector3(0.0, 1.0, 0.0) - _oeil
	return vers.length_squared() > PRES_TOUJOURS * PRES_TOUJOURS and vers.normalized().dot(_axe_vue) < _cos_champ


func _dessiner(ag2: Dictionary, p2: Vector2, cap: float, roll: float, n_c: Array) -> Dictionary:
	var typ: String = ag2["type"]
	var pos: Vector3 = Vector3(p2.x, _hauteur(p2) + 0.02, p2.y)
	if _releve:
		_file_de.append([ag2, p2, pos.y, cap, false])
	if _hors_champ(pos):
		return {}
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
	var roll_e: float = 0.0 if tombe else roll
	var r: Dictionary
	if n == Vector3.UP and roll_e == 0.0:
		# (debout sur le plat, sans roulis — files des gares : la pose ne dépend que du gabarit, calculée une fois)
		var kd: int = 1 if typ == "debutant" else 0
		if _carve_debout[kd] == null:
			_carve_debout[kd] = SkieurMesh.poser_carve(_pose_chasse if kd == 1 else _pose, Vector3.UP, Vector3.UP, 0.0)
		r = _carve_debout[kd]
	else:
		r = SkieurMesh.poser_carve(_pose_chasse if typ == "debutant" else _pose,
			(bi * n).normalized(), (bi * Vector3.UP).normalized(), roll_e)
	var tvc: Transform3D = tv
	if tombe:
		# couché sur le flanc, en travers de la pente, déchaussé : ses skis à côté de lui
		tvc = Transform3D(bv * Basis(Vector3.BACK, 1.42), pos + bv * Vector3(0.0, 0.22, 0.0))
	var tc: Transform3D = tvc * (r["corps"] as Transform3D)
	var b: Basis = tc.basis
	var cle: int = (0 if bool(ag2["casque"]) else 1) + (2 if bool(ag2["fille"]) else 0)
	if n_c[cle] >= (_mmi[cle] as MultiMeshInstance3D).multimesh.instance_count or 2 * n_c[4] + 2 > (_mmi[MM_SKIS] as MultiMeshInstance3D).multimesh.instance_count:
		return {}
	# (tampons pris une fois dans des variables typées : mêmes tableaux, sans repasser par le tableau des tampons à
	# chaque écriture)
	var tp_c: PackedFloat32Array = _tampons[cle]
	var nc: int = n_c[cle]
	_ecrire(tp_c, nc, tc.basis, tc.origin)
	var ko: int = nc * 16 + 12
	# (couleurs propres au skieur, pas à sa place dans le tampon : il gardait sinon les habits d'un autre quand l'ordre changeait)
	if ag2.has("id"):
		var gr: int = hash(int(ag2["id"]) * 7919 + 13)
		tp_c[ko] = float(gr & 0xFF) / 255.0
		tp_c[ko + 1] = float((gr >> 8) & 0xFF) / 255.0
		tp_c[ko + 2] = float((gr >> 16) & 0xFF) / 255.0
	tp_c[ko + 3] = float(CODE.get(typ, 1.0))
	# (jambes à la couleur du corps : le pantalon vient de la graine de la place)
	var c0: float = tp_c[ko]
	var c1: float = tp_c[ko + 1]
	var c2: float = tp_c[ko + 2]
	var c3: float = tp_c[ko + 3]
	var n4: int = n_c[4]
	for k5 in range(3):
		var tp_k: PackedFloat32Array = _tampons[MM_SKIS + k5]
		var membres: Array = r[MEMBRES[k5]]
		for i5 in range(2):
			var j5: int = n4 * 2 + i5
			var t5: Transform3D = tvc * (membres[i5] as Transform3D)
			if tombe and k5 == 0:
				t5 = Transform3D(Basis(), Vector3(0, -1000, 0))        # (skis aux pieds : non, posés à côté)
			_ecrire(tp_k, j5, t5.basis, t5.origin)
			if k5 > 0:
				var kj: int = j5 * 16 + 12
				tp_k[kj] = c0
				tp_k[kj + 1] = c1
				tp_k[kj + 2] = c2
				tp_k[kj + 3] = c3
	if tombe and n_c[5] < TOMBES_MAX:
		for i6 in range(2):
			var t6: Transform3D = Transform3D(bv * Basis(Vector3.UP, 0.4 + 1.1 * i6), pos + bv * Vector3(0.9 + 0.5 * i6, 0.02, 1.2 - 2.6 * i6))
			_ecrire(_tampons[MM_POSES], n_c[5] * 2 + i6, t6.basis, t6.origin)
		n_c[5] += 1
	n_c[cle] += 1
	n_c[4] += 1
	positions.append(pos)
	if tombe:
		a_terre.append(pos)
	return {"pos": pos, "tc": tc}

## Skieur à pied, skis à la main : ag {id, casque, fille, ech}, pieds en `pos` (monde), `allure` 0..1, `phase` (m).
func _dessiner_pied(ag: Dictionary, pos: Vector3, cap: float, phase: float, allure: float, n_c: Array) -> void:
	if _releve:
		_file_de.append([ag, Vector2(pos.x, pos.z), pos.y, cap, true])
	if _hors_champ(pos):
		return
	var cle: int = (0 if bool(ag["casque"]) else 1) + (2 if bool(ag["fille"]) else 0)
	if n_c[cle] >= (_mmi[cle] as MultiMeshInstance3D).multimesh.instance_count or 2 * n_c[4] + 2 > (_mmi[MM_SKIS] as MultiMeshInstance3D).multimesh.instance_count:
		return
	var tv: Transform3D = Transform3D(Basis(Vector3.UP, cap) * Basis.from_scale(Vector3.ONE * float(ag["ech"])), pos)
	var r: Dictionary
	if allure == 0.0:
		# (immobile : la pose ne dépend pas de la phase — quais, calculée une fois)
		if _marche_immobile.is_empty():
			_marche_immobile = SkieurMesh.poser_marche(_pose, 0.0, 0.0)
		r = _marche_immobile
	else:
		r = SkieurMesh.poser_marche(_pose, phase, allure)
	var tc: Transform3D = tv * (r["corps"] as Transform3D)
	var tp_c: PackedFloat32Array = _tampons[cle]
	_ecrire(tp_c, n_c[cle], tc.basis, tc.origin)
	var gr: int = hash(int(ag["id"]) * 7919 + 13)
	var c0: float = float(gr & 0xFF) / 255.0
	var c1: float = float((gr >> 8) & 0xFF) / 255.0
	var c2: float = float((gr >> 16) & 0xFF) / 255.0
	var c3: float = float(CODE.get(String(ag["type"]), 1.0))
	var ko: int = n_c[cle] * 16 + 12
	tp_c[ko] = c0
	tp_c[ko + 1] = c1
	tp_c[ko + 2] = c2
	tp_c[ko + 3] = c3
	var tp_skis: PackedFloat32Array = _tampons[MM_SKIS]
	var tp_bottes: PackedFloat32Array = _tampons[MM_BOTTES]
	var tp_poses: PackedFloat32Array = _tampons[MM_POSES]
	var cap_bottes: bool = 2 * n_c[6] + 2 <= (_mmi[MM_BOTTES] as MultiMeshInstance3D).multimesh.instance_count
	var cap_poses: bool = 2 * n_c[5] + 2 <= (_mmi[MM_POSES] as MultiMeshInstance3D).multimesh.instance_count
	for i in range(2):
		var j: int = n_c[4] * 2 + i
		_ecrire(tp_skis, j, Basis(), Vector3(0, -1000, 0))
		for k in range(MM_CUISSES, MM_TIBIAS + 1):
			var tp_k: PackedFloat32Array = _tampons[k]
			var t: Transform3D = tv * (r[MEMBRES[k - MM_SKIS]][i] as Transform3D)
			_ecrire(tp_k, j, t.basis, t.origin)
			var kj: int = j * 16 + 12
			tp_k[kj] = c0
			tp_k[kj + 1] = c1
			tp_k[kj + 2] = c2
			tp_k[kj + 3] = c3
		if cap_bottes:
			var tb: Transform3D = tv * (r["bottes"][i] as Transform3D)
			_ecrire(tp_bottes, n_c[6] * 2 + i, tb.basis, tb.origin)
		if cap_poses:
			var ts: Transform3D = tv * (r["skis"][i] as Transform3D)
			_ecrire(tp_poses, n_c[5] * 2 + i, ts.basis, ts.origin)
	n_c[cle] += 1
	n_c[4] += 1
	if 2 * n_c[6] + 2 <= (_mmi[MM_BOTTES] as MultiMeshInstance3D).multimesh.instance_count:
		n_c[6] += 1
	if 2 * n_c[5] + 2 <= (_mmi[MM_POSES] as MultiMeshInstance3D).multimesh.instance_count:
		n_c[5] += 1
	positions.append(pos)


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
