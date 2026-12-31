## Éclairages de nuit du domaine (19/11/2026) : candélabres aux gares des remontées (deux par gare, côté accès),
## vitres des cabines et des gares éclairées de l'intérieur, plafonnier de la cabine où l'on est assis.
## Peu de vraies lumières : les têtes des candélabres et les vitres sont émissives (aucun coût d'éclairage) ; seules
## quelques OmniLight3D, posées sur les candélabres les plus proches de la caméra, éclairent la neige — leur nombre
## suit la machine (PerfManager : carte dédiée 8, cran ≥ 3 4, puce intégrée 2 ou 3). PWA : AUCUNE vraie lumière
## (chaque type de lumière nouveau y fait compiler une variante de nuanceur pour tout ce qu'elle touche : gels de 3 à
## 4 s relevés sur iPad le 19/11/2026) ; la neige y est éclairée par LampesDecor et l'intérieur des gares et des
## cabines par l'ambiante chaude de main (lieu_lumiere). De jour, tout est éteint et caché : rien ne coûte.
## Intérieurs des gares (19/11/2026, retour d'essai : « intérieurs des gares non éclairés la nuit ») : plafonniers
## au-dessus des quais, aval et amont de chaque ligne, candidats aux vraies lumières comme les candélabres.
class_name EclairagesNuit
extends Node3D

const H_MAT: float = 6.5
const COULEUR: Color = Color(1.0, 0.80, 0.52)        # sodium-LED chaude ≈ 3 000 K
const PORTEE_LUMIERE: float = 24.0
const RAYON_CHOIX: float = 320.0
## Matériaux partagés des vitres (RemonteeKit) éclairés de l'intérieur la nuit, et la force de leur lueur.
## Vues de dehors, les cabines doivent se voir éclairées (retour d'essai du 19/11/2026) ; de dedans, la lueur est
## presque éteinte (on voit dehors à travers), voir regler(…, dedans).
## (22/12/2026 : 0,30 à 0,34 en sodium faisait de chaque cabine un bloc orange opaque, rien de visible au travers ;
## lueur discrète en blanc chaud : l'intérieur se voit, éclairé par les lumières des cabines proches, voir
## _choisir_cabines ; les gares gardent leur lueur.)
const VITRES: Dictionary = {"vitre": 0.10, "vitre_bleue": 0.09, "vitre_bleu_clair": 0.09, "vitre_teintee": 0.11,
	"vitrage_sombre": 0.22, "#funi": 0.12}
const COULEUR_VITRE: Color = Color(1.0, 0.90, 0.76)       # LED blanc chaud ≈ 3 500 K (intérieur des cabines)
const VITRES_DEDANS: float = 0.0
## Vitres des seuls bâtiments des gares (éteintes sous leur toit : on y est dedans).
const VITRES_GARES: Array = ["vitrage_sombre"]
## Vitres propres à un véhicule (copie d'une matière du kit : livrée, givre…), inscrites par leur dessin
## (inscrire_vitre) : même lueur que celles du kit, la nuit (22/12/2026 : vitres des Diamond récentes noires la nuit).
## Clé : identifiant de la matière ; valeur : [référence faible, force de sa lueur] (une rame déchargée la libère).
static var _inscrites: Dictionary = {}
static var _verrou_inscr: Mutex = Mutex.new()


## Inscrit une vitre propre à un dessin de véhicule. Son émission est activée tout de suite, à 0 (pas de variante de
## nuanceur à compiler à la tombée de la nuit) ; EclairagesNuit la règle ensuite comme celles du kit.
static func inscrire_vitre(m: StandardMaterial3D, force: float) -> void:
	if m == null:
		return
	if not m.emission_enabled:
		m.emission_enabled = true
		m.emission = COULEUR_VITRE
		m.emission_energy_multiplier = float(niveau_courant) * force
	_verrou_inscr.lock()
	_inscrites[m.get_instance_id()] = [weakref(m), force]
	_verrou_inscr.unlock()

var relief: ReliefBuilder = null
var remontees: RemonteesDomaine = null
var tetes: PackedVector3Array = PackedVector3Array()    # têtes des candélabres (monde)
var plafonds: PackedVector3Array = PackedVector3Array() # plafonniers des quais (monde)
## Gares des remontées, sous leur toit : [inverse du repère de la gare, demi-largeur, demi-longueur, bas, haut]
## (retour d'utilisateur du 21/11/2026, iPad, gare du 3S la nuit : « l'intérieur blafard » — une gare ouverte n'est
## pas un bâtiment pour le relief, le skieur y était « dehors », sous la lumière grise de la nuit).
var gares: Array = []
## Niveau d'éclairage de nuit en cours (0 à 1), lu par les commandes des véhicules (éclairage forcé à la main).
static var niveau_courant: float = 0.0


## Vrai si `p` (monde) est sous le toit d'une gare de remontée.
func sous_un_toit(p: Vector3) -> bool:
	return not gare_autour(p).is_empty()


## Emprise de la gare couverte où se trouve `p` : [repère inverse, demi-largeur, demi-longueur, bas, haut, ligne], ou [].
func gare_autour(p: Vector3) -> Array:
	for g in gares:
		var l: Vector3 = (g[0] as Transform3D) * p
		if absf(l.x) < float(g[1]) and absf(l.z) < float(g[2]) and l.y > float(g[3]) and l.y < float(g[4]):
			return g
	return []


var _dedans: int = 0                     # 0 dehors, 1 sous le toit d'une gare, 2 dans un véhicule
## Caméra dans une rame du Funival (on y entre à pied : pas de support ni de « à bord ») — retour d'utilisateur du
## 21/11/2026, vidéo iPad : de nuit, les vitres de la rame, lueur de l'intérieur vue de dehors, couvraient toute la
## vue de grands aplats gris dans leurs cadres ; de dedans, elles doivent être transparentes comme ailleurs.
var dans_rame: bool = false
var _funi_lumieres: Array = []           # lumière intérieure des véhicules du Funival (PC)
var _mm_mats: MultiMeshInstance3D = null
var _mm_tetes: MultiMeshInstance3D = null
var _mat_tete: StandardMaterial3D = null
var _lumieres: Array = []
var _t_choix: float = 0.0
var niveau: float = 0.0                  # 0 éteint, 1 allumé (CycleJour « eclairage »)
var _vitres_pretes: bool = false
var _plafonnier: OmniLight3D = null
var n_lumieres_max: int = 8
var _construit: bool = false
var _n_applique: float = -1.0             # niveau déjà appliqué aux matériaux (vitres, têtes)
var _t_vitres: float = 0.0                # repris toutes les 5 s (lignes cuites chargées entre-temps)


static func lumieres_max() -> int:
	if OS.has_feature("web") or RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return 0
	if PerfManager.allege or PerfManager.type_gpu == "integre":
		return 2 if PerfManager.cran_courant >= 3 else 3
	return 8 if PerfManager.cran_courant <= 2 else 4


func _init() -> void:
	name = "EclairagesNuit"


## Candélabres des gares (une fois les remontées posées).
func construire(r: ReliefBuilder, rm: RemonteesDomaine) -> void:
	if _construit:
		return
	_construit = true
	relief = r
	remontees = rm
	var pieds: PackedVector3Array = PackedVector3Array()
	for e in rm.lignes:
		var lg: LigneRemontee = e[0]
		if lg is Funival:
			continue
		var xf: Transform3D = lg.global_transform if lg.is_inside_tree() else lg.xf_monde
		var L: float = lg.longueur_h()
		var lat: float = lg.voie * 0.5 + 3.2
		for aval in [true, false]:
			# (gare de funitel fermée : devant ses portes du fond, pas dans la halle)
			var rec: float = lg.l_gare + (2.5 if GareFunitel.fiche(lg, aval).is_empty() else lg.voie * 0.5 + 7.2)
			var z: float = rec if aval else (-L - rec)
			for sd in [-1.0, 1.0]:
				var p: Vector3 = xf * Vector3(sd * lat, 0.0, z)
				var h: float = relief.hauteur_sol(p.x, p.z) if relief != null else p.y
				if is_inf(h) or is_nan(h):
					continue
				pieds.append(Vector3(p.x, h, p.z))
			# plafonniers : au-dessus du quai (milieu de la gare), sous le toit
			var zq: float = (lg.l_gare * 0.5) if aval else (-L - lg.l_gare * 0.5)
			var cq: Vector3 = xf * Vector3(0.0, 0.0, zq)
			var hc: float = relief.hauteur_sol(cq.x, cq.z) if relief != null else cq.y
			if not (is_inf(hc) or is_nan(hc)):
				# emprise de la gare (sous le toit) : repère de la ligne, demi-largeur, demi-longueur, bas, haut
				var xg: Transform3D = Transform3D(xf.basis.orthonormalized(), Vector3(cq.x, hc, cq.z))
				gares.append([xg.affine_inverse(), lg.voie * 0.5 + 4.5, lg.l_gare * 0.5 + 1.5, -1.5, lg.H_CABLE_GARE + 2.5, lg])
			for dz in [-0.3, 0.3]:
				var q: Vector3 = xf * Vector3(0.0, 0.0, zq + dz * lg.l_gare)
				var hq: float = relief.hauteur_sol(q.x, q.z) if relief != null else q.y
				if not (is_inf(hq) or is_nan(hq)):
					plafonds.append(Vector3(q.x, hq + lg.H_CABLE_GARE + 1.2, q.z))
	var mat_mat := StandardMaterial3D.new()
	mat_mat.albedo_color = Color(0.25, 0.26, 0.28)
	mat_mat.metallic = 0.6
	mat_mat.roughness = 0.5
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.09
	cyl.height = H_MAT
	cyl.radial_segments = 6
	cyl.rings = 1
	cyl.material = mat_mat
	_mat_tete = StandardMaterial3D.new()
	_mat_tete.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tete.albedo_color = Color(0.12, 0.12, 0.12)
	var tete := BoxMesh.new()
	tete.size = Vector3(0.55, 0.14, 0.30)
	tete.material = _mat_tete
	var mm1 := MultiMesh.new()
	mm1.transform_format = MultiMesh.TRANSFORM_3D
	mm1.mesh = cyl
	mm1.instance_count = pieds.size()
	var mm2 := MultiMesh.new()
	mm2.transform_format = MultiMesh.TRANSFORM_3D
	mm2.mesh = tete
	mm2.instance_count = pieds.size() + plafonds.size()
	# plafonniers des quais : réglettes lumineuses sous le toit (même matière que les têtes des candélabres :
	# chaudes la nuit, éteintes le jour), étirées en long
	for k0 in range(plafonds.size()):
		mm2.set_instance_transform(pieds.size() + k0, Transform3D(Basis.from_scale(Vector3(2.4, 0.5, 0.6)), plafonds[k0]))
	tetes.resize(pieds.size())
	for k in range(pieds.size()):
		var p2: Vector3 = pieds[k]
		mm1.set_instance_transform(k, Transform3D(Basis.IDENTITY, p2 + Vector3(0.0, H_MAT * 0.5, 0.0)))
		var t: Vector3 = p2 + Vector3(0.0, H_MAT + 0.05, 0.0)
		mm2.set_instance_transform(k, Transform3D(Basis.IDENTITY, t))
		tetes[k] = t
	_mm_mats = MultiMeshInstance3D.new()
	_mm_mats.name = "Candelabres"
	_mm_mats.multimesh = mm1
	_mm_mats.layers = 1 | Cabin.LAYER_VOIE
	_mm_mats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm_mats)
	_mm_tetes = MultiMeshInstance3D.new()
	_mm_tetes.name = "TetesCandelabres"
	_mm_tetes.multimesh = mm2
	_mm_tetes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm_tetes)
	print("[Nuit] %d candélabres aux gares" % pieds.size())


## Niveau d'éclairage (0..1, CycleJour « eclairage ») et caméra : allume, éteint, place les vraies lumières.
func regler(n: float, cam_pos: Vector3, dt: float, support: Node3D = null, tete: Vector3 = Vector3.ZERO,
		n_plafond: float = -1.0) -> void:
	niveau = n
	niveau_courant = n
	# (plafonnier de la cabine où l'on est : la nuit, ou allumé / éteint à la main — commande ÉCLAIRAGE, 24/11/2026)
	var np: float = n if n_plafond < 0.0 else n_plafond
	# dans un véhicule (2), sous le toit d'une gare seulement (1), dehors (0) : sous un toit, seules les vitres des
	# gares s'éteignent ; les cabines qui y passent restent éclairées (22/12/2026 : banc_nuit_vehicules, toutes les
	# cabines noires vues du quai — `dans_rame` comprend aussi « sous un toit »)
	# Assis dans une cabine (support) : seules SES vitres s'éteignent (copies sans lueur posées sur ses surfaces,
	# _vitres_du_support) ; les autres cabines, vues de la sienne, restent éclairées. Rame du Funival : à l'ancienne.
	var toit: bool = support == null and sous_un_toit(tete)
	var dedans: int = 2 if support == null and dans_rame and not toit else (1 if support == null and (dans_rame or toit) else 0)
	if dedans != _dedans:
		_dedans = dedans
		_n_applique = -1.0
	var allume: bool = n > 0.02
	visible = allume
	_t_vitres -= dt
	if absf(n - _n_applique) > 0.004 or (n == 0.0 and _n_applique != 0.0) or (n > 0.0 and _t_vitres <= 0.0):
		_t_vitres = 5.0
		_n_applique = n
		if _mat_tete != null:
			_mat_tete.albedo_color = Color(0.12, 0.12, 0.12).lerp(Color(1.6, 1.3, 0.9), n)
		_regler_vitres(n)
	_vitres_du_support(support if n > 0.02 else null)
	n_lumieres_max = lumieres_max()
	if not allume:
		for l in _lumieres:
			(l as Node).queue_free()
		_lumieres.clear()
		_liberer_cabines(0)
		_regler_plafonnier(support, np, tete)
		return
	_t_choix -= dt
	if _t_choix <= 0.0:
		_t_choix = 0.75
		_choisir(cam_pos)
		_choisir_cabines(cam_pos, support)
	for l in _lumieres:
		(l as OmniLight3D).light_energy = 2.2 * n
	for e in _cab_lumieres:
		if is_instance_valid(e[1]):
			(e[1] as OmniLight3D).light_energy = ENERGIE_CABINE * n
	_regler_plafonnier(support, np, tete)


# --- lumière des cabines proches ----------------------------------------------------------------------------------
## Les cabines les plus proches de la caméra (à moins de RAYON_CABINES) ont leur plafonnier : une petite lumière
## sans ombre accrochée à la caisse et une réglette lumineuse sous le toit. Vues de dehors, on voit leur intérieur,
## sièges et passagers, à travers la vitre (22/12/2026 : avant, une vitre sodium opaque). Leur nombre suit la machine
## (cabines_max) ; PWA : aucune, la lueur des vitres seule. Plus loin, la lueur discrète des vitres suffit.
const RAYON_CABINES: float = 90.0
const ENERGIE_CABINE: float = 2.4
const COULEUR_PLAFONNIER: Color = Color(1.0, 0.92, 0.80)
var _cab_lumieres: Array = []            # [véhicule, OmniLight3D]
static var _mat_reglette: StandardMaterial3D = null
static var _reglette: BoxMesh = null


static func cabines_max() -> int:
	var m: int = lumieres_max()
	if m == 0:
		return 0
	return 1 if m <= 3 else (3 if PerfManager.cran_courant <= 2 else 2)


## Réglette du plafonnier : petit pavé lumineux (sans éclairage, partagé), enfant d'une lumière de cabine.
static func reglette() -> MeshInstance3D:
	if _reglette == null:
		_mat_reglette = StandardMaterial3D.new()
		_mat_reglette.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_reglette.albedo_color = Color(1.35, 1.25, 1.08)
		_reglette = BoxMesh.new()
		_reglette.size = Vector3(0.55, 0.03, 0.12)
		_reglette.material = _mat_reglette
	var mi := MeshInstance3D.new()
	mi.name = "Reglette"
	mi.mesh = _reglette
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, 0.55, 0.0)
	return mi


## Milieu de la caisse sous son toit, dans le repère du véhicule (gardé dans le véhicule), et rayon de la caisse.
static func centre_caisse(v: Node3D) -> Array:
	if v.has_meta("centre_nuit"):
		return v.get_meta("centre_nuit")
	var ca: Node3D = v.find_child("Caisse", true, false) as Node3D     # (Omega V : sous « Suspendu »)
	var bb: AABB = _boite_locale(v, ca if ca != null else v)
	var r: Array = [Vector3(0.0, -2.0, 0.0), 2.6]
	if bb.size.length() > 0.5 and bb.size.length() < 30.0:
		# hauteur : 0,95 m au-dessus d'une assise, à mi-chemin du plafond et des sièges (réglette 55 cm plus haut, sous le
		# plafond ; plus haut, le plafond brûlait et les sièges restaient noirs) ; la boîte de la caisse
		# comprend la suspente, son haut est au-dessus du toit (22/12/2026, capture du Vallon de l'Iseran)
		var haut: float = bb.get_center().y
		if v is VehiculeRemontee and (v as VehiculeRemontee).cabine:
			var vr: VehiculeRemontee = v
			haut = vr.place_assise(0).y + (1.60 if vr.famille == "cabine_tph" else 0.95)   # (téléphérique : debout)
		r = [Vector3(bb.get_center().x, haut, bb.get_center().z), clampf(maxf(bb.size.x, bb.size.z) * 1.2, 3.0, 5.0)]
	v.set_meta("centre_nuit", r)
	return r


func _liberer_cabines(garder: int) -> void:
	while _cab_lumieres.size() > garder:
		var e: Array = _cab_lumieres.pop_back()
		if is_instance_valid(e[1]):
			(e[1] as Node).queue_free()


func _choisir_cabines(cam_pos: Vector3, support: Node3D) -> void:
	var nmax: int = cabines_max()
	var proches: Array = []
	if nmax > 0 and remontees != null and is_instance_valid(remontees):
		var r2: float = RAYON_CABINES * RAYON_CABINES
		for e in remontees.lignes:
			var lg: LigneRemontee = e[0]
			if not is_instance_valid(lg) or lg is Funival or not lg.is_visible_in_tree() \
					or not (lg.famille.begins_with("cabine") or lg.vaetvient() or lg.tricable()):
				continue
			# (ligne loin de la caméra : son segment, à RAYON_CABINES près)
			var o: Vector3 = lg.global_position
			var dir: Vector3 = -lg.global_transform.basis.z.normalized()
			var t: float = clampf((cam_pos - o).dot(dir), 0.0, lg.longueur_h())
			if (o + dir * t).distance_squared_to(cam_pos) > (RAYON_CABINES + 200.0) * (RAYON_CABINES + 200.0):
				continue
			for ev in lg._vehicules:
				var v: Node3D = ev[0]
				if not is_instance_valid(v) or v == support or not v.is_inside_tree() or not v.is_visible_in_tree():
					continue
				var d: float = v.global_position.distance_squared_to(cam_pos)
				if d < r2:
					proches.append([d, v])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var voulus: Array = []
	for j in range(mini(nmax, proches.size())):
		voulus.append(proches[j][1])
	# garder celles déjà posées sur un véhicule voulu, reposer les autres
	var libres: Array = []
	var gardes: Array = []
	for e2 in _cab_lumieres:
		if is_instance_valid(e2[0]) and is_instance_valid(e2[1]) and e2[0] in voulus:
			gardes.append(e2)
			voulus.erase(e2[0])
		elif is_instance_valid(e2[1]):
			libres.append(e2[1])
	for v2 in voulus:
		var l: OmniLight3D = libres.pop_back() if not libres.is_empty() else null
		if l == null:
			l = OmniLight3D.new()
			l.name = "PlafonnierCabine"
			l.light_color = COULEUR_PLAFONNIER
			l.shadow_enabled = false
			l.light_specular = 0.2
			l.light_volumetric_fog_energy = 0.0
			l.add_child(reglette())
		if l.get_parent() != null:
			l.get_parent().remove_child(l)
		var c: Array = centre_caisse(v2)
		l.position = c[0]
		l.omni_range = float(c[1])
		l.light_energy = ENERGIE_CABINE * niveau
		(v2 as Node3D).add_child(l)
		gardes.append([v2, l])
	for l2 in libres:
		(l2 as Node).queue_free()
	_cab_lumieres = gardes


func _choisir(cam_pos: Vector3) -> void:
	# les têtes les plus proches de la caméra (à moins de RAYON_CHOIX)
	var proches: Array = []
	for k in range(tetes.size()):
		var d: float = tetes[k].distance_squared_to(cam_pos)
		if d < RAYON_CHOIX * RAYON_CHOIX:
			proches.append([d, tetes[k] - Vector3(0.0, 0.35, 0.0)])
	for k2 in range(plafonds.size()):
		var d2: float = plafonds[k2].distance_squared_to(cam_pos)
		if d2 < RAYON_CHOIX * RAYON_CHOIX:
			proches.append([d2 * 0.8, plafonds[k2]])      # (un peu favorisés : l'intérieur de la gare d'abord)
	proches.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var n: int = mini(proches.size(), n_lumieres_max)
	while _lumieres.size() < n:
		var o := OmniLight3D.new()
		o.light_color = COULEUR
		o.omni_range = PORTEE_LUMIERE
		o.omni_attenuation = 1.2
		o.shadow_enabled = false
		o.light_specular = 0.3
		add_child(o)
		_lumieres.append(o)
	while _lumieres.size() > n:
		(_lumieres.pop_back() as Node).queue_free()
	for j in range(n):
		(_lumieres[j] as OmniLight3D).global_position = proches[j][1]


## Vitres des cabines, des téléphériques et des gares : lueur chaude de l'intérieur. L'émission n'est activée
## qu'à la première tombée de la nuit (une variante de nuanceur de plus) et reste ensuite à 0 de jour.
func _regler_vitres(n: float) -> void:
	if n <= 0.0 and not _vitres_pretes:
		return
	var mats: Array = []
	var k_d: float = VITRES_DEDANS if _dedans == 2 else 1.0
	for nom in VITRES:
		var mk: StandardMaterial3D = VehiculeFunival.vitre_funi() if nom == "#funi" else RemonteeKit.mat(nom)
		var k_g: float = VITRES_DEDANS if _dedans == 1 and nom in VITRES_GARES else k_d
		mats.append([mk, float(VITRES[nom]) * k_g])
	# copies des lignes cuites (vues de loin) : mêmes couleurs que celles du kit
	LigneCuite._verrou.lock()
	for m in LigneCuite._materiaux_communs.values():
		if m is StandardMaterial3D:
			var sm: StandardMaterial3D = m
			if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				continue
			for nom2 in VITRES:
				if nom2 != "#funi" and sm.albedo_color.is_equal_approx(RemonteeKit.mat(nom2).albedo_color):
					mats.append([sm, float(VITRES[nom2]) * (VITRES_DEDANS if _dedans == 1 and nom2 in VITRES_GARES else k_d)])
	LigneCuite._verrou.unlock()
	_verrou_inscr.lock()
	for id in _inscrites.keys():
		var m4: Variant = (_inscrites[id][0] as WeakRef).get_ref()
		if m4 == null:
			_inscrites.erase(id)
		else:
			mats.append([m4, float(_inscrites[id][1]) * k_d])
	_verrou_inscr.unlock()
	for e in mats:
		var m2: StandardMaterial3D = e[0]
		if not m2.emission_enabled:
			if n <= 0.0:
				continue
			m2.emission_enabled = true
		m2.emission = COULEUR if m2 == RemonteeKit.mat("vitrage_sombre") else COULEUR_VITRE
		m2.emission_energy_multiplier = float(e[1]) * n
	if n > 0.0:
		_vitres_pretes = true


## Vitres de la cabine où l'on est : copies sans lueur posées sur ses surfaces (reprises en partant). Une copie
## par matière, partagée ; couleur et texture (givre, gouttes) reprises de la matière d'origine à chaque réglage.
var _sup_vitres: Node3D = null
var _surcharges: Array = []              # [MeshInstance3D, surface, ancienne surcharge]
static var _sans_lueur: Dictionary = {}  # identifiant de la matière d'origine → copie sans lueur


func _vitres_du_support(support: Node3D) -> void:
	if support == _sup_vitres and (support == null or is_instance_valid(support)):
		for e in _surcharges:
			_suivre_copie(e[3])
		return
	for e in _surcharges:
		if is_instance_valid(e[0]):
			(e[0] as MeshInstance3D).set_surface_override_material(int(e[1]), e[2])
	_surcharges.clear()
	_sup_vitres = support if support != null and is_instance_valid(support) else null
	if _sup_vitres == null:
		return
	for n in _sup_vitres.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		for k in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_active_material(k)
			if not (m is StandardMaterial3D):
				continue
			var sm: StandardMaterial3D = m
			if sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or not sm.emission_enabled \
					or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				continue
			var id: int = sm.get_instance_id()
			if not _sans_lueur.has(id):
				var c: StandardMaterial3D = sm.duplicate()
				c.emission_energy_multiplier = 0.0
				c.albedo_color = _verre_vu_dedans(sm.albedo_color)
				c.set_meta("origine", sm)
				_sans_lueur[id] = c
			_surcharges.append([mi, k, mi.get_surface_override_material(k), _sans_lueur[id]])
			mi.set_surface_override_material(k, _sans_lueur[id])


static func _suivre_copie(c: StandardMaterial3D) -> void:
	var o: Variant = c.get_meta("origine", null)
	if o is StandardMaterial3D:
		c.albedo_color = _verre_vu_dedans((o as StandardMaterial3D).albedo_color)
		c.albedo_texture = (o as StandardMaterial3D).albedo_texture


## Vitre de sa cabine, vue de dedans la nuit : sombre et claire (on voit dehors) ; éclairée de près par le plafonnier,
## la teinte de jour en faisait un mur cyan ou gris opaque (capture du 3S, 22/12/2026).
static func _verre_vu_dedans(c: Color) -> Color:
	return Color(c.r * 0.25, c.g * 0.25, c.b * 0.25, c.a * 0.6)


## Plafonnier dans la cabine où le skieur est assis (une seule petite lumière).
func _regler_plafonnier(support: Node3D, n: float, tete: Vector3) -> void:
	if support == null or n <= 0.02 or lumieres_max() == 0:
		if _plafonnier != null:
			_plafonnier.queue_free()
			_plafonnier = null
		return
	if _plafonnier != null and _plafonnier.get_parent() != support:
		_plafonnier.queue_free()
		_plafonnier = null
	if _plafonnier == null:
		_plafonnier = OmniLight3D.new()
		_plafonnier.name = "PlafonnierNuit"
		_plafonnier.light_color = COULEUR_PLAFONNIER
		_plafonnier.add_child(reglette())
		_plafonnier.omni_range = 4.2
		_plafonnier.shadow_enabled = false
		_plafonnier.light_specular = 0.15
		support.add_child(_plafonnier)
		# au plafond de la caisse : le haut de la boîte des vitres (sinon au-dessus de la tête de la caméra)
		var vit: Array = support.find_children("Vitres*", "MeshInstance3D", true, false)
		if support is VehiculeRemontee and (support as VehiculeRemontee).cabine:
			_plafonnier.position = centre_caisse(support)[0]    # (comme les cabines voisines : même règle)
			_plafonnier.omni_range = float(centre_caisse(support)[1])
		elif not vit.is_empty():
			var mv: MeshInstance3D = vit[0]
			var bb: AABB = mv.get_aabb()
			var c_loc: Vector3 = support.to_local(mv.global_transform * (bb.get_center() + Vector3(0.0, bb.size.y * 0.35, 0.0)))
			_plafonnier.position = c_loc
		else:
			_plafonnier.position = support.to_local(tete + Vector3(0.0, 0.55, 0.0))
			# (caisse d'un modèle 3D ou dessinée sans « Vitres » : au milieu de la caisse, sous son toit — avant, au-dessus
			# de la tête du passager, le fond de la cabine restait noir ; 22/12/2026, banc_nuit_vehicules)
			if support.find_child("Caisse", true, false) != null:
				_plafonnier.position = centre_caisse(support)[0]
	# (voiture de train : grande caisse, réglettes déjà lumineuses ; la lampe au-dessus de la tête éblouissait)
	_plafonnier.light_energy = (0.8 if support.has_meta("rame_de_train") else 2.0) * n


## Boîte des maillages de `ca` dans le repère de `support`.
static func _boite_locale(support: Node3D, ca: Node3D) -> AABB:
	var bb: AABB = AABB()
	var premier: bool = true
	var inv: Transform3D = support.global_transform.affine_inverse()
	for n in ca.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
		bb = b if premier else bb.merge(b)
		premier = false
	return bb


## Têtes de candélabres les plus proches (lampes du décor : la neige éclairée autour des gares).
func lampes_decor(cam_pos: Vector3) -> Array:
	var out: Array = []
	if niveau <= 0.02:
		return out
	var proches: Array = []
	for k in range(tetes.size()):
		var d: float = tetes[k].distance_squared_to(cam_pos)
		if d < 250000.0:
			proches.append([d, k])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for j in range(mini(proches.size(), LampesDecor.N)):
		out.append({"p": tetes[int(proches[j][1])] - Vector3(0.0, 0.3, 0.0), "r": PORTEE_LUMIERE, "c": COULEUR * 1.1 * niveau})
	return out


## Lumière intérieure des véhicules du Funival, la nuit (PC ; la PWA a l'ambiante de main) : une OmniLight au plafond
## de chaque véhicule, retour d'essai du 19/11/2026 (« rame du Funival dans le noir complet la nuit »).
func regler_funival(n: float) -> void:
	var fu: Funival = Funival.actif if Funival.actif != null and is_instance_valid(Funival.actif) else null
	var voulu: bool = n > 0.02 and fu != null and lumieres_max() > 0
	if not voulu:
		for l in _funi_lumieres:
			if is_instance_valid(l):
				(l as Node).queue_free()
		_funi_lumieres.clear()
		return
	if _funi_lumieres.is_empty():
		for e in fu._vehicules:
			var v: Node3D = e[0]
			if not is_instance_valid(v):
				continue
			for dz in [-8.0, 8.0]:
				var o := OmniLight3D.new()
				o.name = "PlafondNuit"
				o.light_color = Color(1.0, 0.93, 0.80)
				o.omni_range = 9.0
				o.shadow_enabled = false
				o.position = Vector3(0.0, 2.4, dz)
				v.add_child(o)
				_funi_lumieres.append(o)
	for l2 in _funi_lumieres:
		if is_instance_valid(l2):
			(l2 as OmniLight3D).light_energy = 1.4 * n
