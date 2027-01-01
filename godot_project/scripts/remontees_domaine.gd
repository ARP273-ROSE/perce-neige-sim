class_name RemonteesDomaine
extends Node3D
## Remontées mécaniques du domaine posées dans le monde du jeu, à leur place
## réelle (positions OpenStreetMap), sur le relief affiché. Données :
## RemonteesDonnees (générées par le dossier des remontées).
##
## Économie (PWA) : véhicules invisibles au-delà de VEHICULES_JUSQUA m ; une
## ligne dont le milieu est à plus de ACTIVE_JUSQUA m de la caméra ne fait
## plus avancer ses véhicules.

## Origine du monde (latitude, longitude) : donnée de la station (DonneesStation.latitude / longitude).
const M_LAT: float = 111320.0
## (PWA : distances réduites — l'arrivée à Val Claret, au milieu de dizaines de
## lignes, saccadait sur iPad ; retour d'utilisateur, 24/10/2026)
var VEHICULES_JUSQUA: float = 450.0 if OS.has_feature("web") else 700.0
const PYLONES_JUSQUA: float = 3000.0
const GALETS_JUSQUA: float = 150.0
const PORTEES_PIECES_PYLONE: Dictionary = {
	"remontee_plaque_bleue": 200.0, "remontee_blanc_plaque": 200.0,
	"remontee_caillebotis": 300.0, "remontee_mousse_rouge": 300.0,
	"remontee_beton": 500.0, "remontee_acier_noir": 500.0,
}
const ACTIVE_JUSQUA: float = 2500.0
var DETAILS_JUSQUA: float = 180.0 if OS.has_feature("web") else 250.0

var relief: ReliefBuilder = null
## Gare amont du funiculaire : la gare de départ du téléphérique de la Grande
## Motte y existe déjà (bâtiment BD TOPO) — posé par main.gd.
var gare_amont: GareAmont = null
var skieur: SkieurJoueur = null
var lignes: Array = []          # [LigneRemontee, milieu monde]
var _t_lod: float = 0.0
## À bord d'un siège : [ligne, indice du véhicule, place, gare de départ aval ?]
var a_bord: Array = []:
	set(val):
		_charge_joueur(a_bord, false)
		a_bord = val
		_charge_joueur(a_bord, true)
var _repos: float = 0.0          # pas de nouvel embarquement juste après un débarquement
## Cabine dont les portes viennent de s'ouvrir : [ligne, véhicule, gare d'arrivée = aval].
## S'il y reste quand elle repart, il se rassoit (il restait debout, le temps d'attente
## d'après débarquement passant après le départ — retour d'utilisateur, 02/11/2026).
var _reste_cabine: Array = []
## Sorti de sa place à l'arrivée et libre de ses mouvements, mais encore dans la cabine : [ligne, i, gare aval ?].
## Tant que la cabine est en gare, il n'y est pas rassis (retour d'utilisateur du 18/11/2026, 3S en gare haute :
## « je n'ai pas été levé que déjà j'étais forcé assis pour redescendre, impossible de sortir » — le délai fixe de
## 8 s expiré, la cabine encore à quai portes ouvertes le reprenait comme un skieur qui monte) ; s'il y est encore
## quand elle quitte la gare, il repart assis.
var _sortie_cabine: Array = []
## Siège : [ligne, instant d'arrivée] pour reconnaître qui reprend aussitôt le siège en sens inverse.
var _arrivee_siege: Array = []
var _sous_terre: bool = false    # caméra sous terre (funiculaire) : remontées cachées
var _f_lod: float = 0.6 if OS.has_feature("web") else 1.0     # distances du niveau de détail
## Niveau de détail des remontées (0 = tout, 2 = minimum), posé par le
## PerfManager quand c'est le fil principal ou le fil de rendu qui sature :
## portées plus courtes, lignes lointaines simulées moins souvent.
var niveau_detail: int = 0
var _portees_base: Array = []


## PC à carte intégrée, dernier cran du régulateur : portées de la PWA.
## Véhicules plus loin au cran 0 du PC (1 400 m contre 700) : suivi du régulateur,
## appliqué par tranches comme tout changement de détail.
const VEHICULES_CRAN_0: float = 1400.0
const VEHICULES_PC: float = 700.0
var _portee_cran_0: bool = false


func _suivre_cran() -> void:
	if OS.has_feature("web"):
		return
	var oui: bool = PerfManager.cran_courant <= 0 and not _portees_pc_reduites
	if oui == _portee_cran_0:
		return
	_portee_cran_0 = oui
	if _portees_base.is_empty():
		_portees_base = [VEHICULES_JUSQUA, DETAILS_JUSQUA, _f_lod]
	_portees_base[0] = VEHICULES_CRAN_0 if oui else VEHICULES_PC
	var n: int = niveau_detail
	niveau_detail = -1
	set_niveau_detail(n)


var _portees_pc_reduites: bool = false


func set_portees_reduites(oui: bool) -> void:
	_portees_pc_reduites = oui
	_portee_cran_0 = false
	CONSTRUIRE_JUSQUA = 1200.0 if oui else 2000.0
	DEMOLIR_AU_DELA = 2200.0 if oui else 3500.0
	# les portées de base : set_niveau_detail en repart, à n'importe quel niveau
	var f_lod: float = float(_portees_base[2]) if not _portees_base.is_empty() else _f_lod
	_portees_base = [450.0 if oui else 700.0, 180.0 if oui else 250.0, f_lod]
	var n: int = 2 if oui else niveau_detail
	niveau_detail = -1
	set_niveau_detail(n)


## Sous terre, tout est caché : ligne par ligne, la plus proche montrée en premier. Le domaine
## entier d'un coup prenait 48 ms en sortant du tunnel, 24 ms en y entrant (relevé 4K, 02/11/2026).
var _lignes_montrees: bool = true
var _file_visibilite: Array = []
const BUDGET_VISIBILITE_US: int = 1500


func _montrer_lignes(oui: bool, p: Vector3, garde: Node = null) -> void:
	_lignes_montrees = oui
	_file_visibilite.clear()
	for c in get_children():
		if c is Node3D and c != garde and (c as Node3D).visible != oui:
			_file_visibilite.append(c)
	# (file lue par la fin : la plus lointaine au début)
	_file_visibilite.sort_custom(func(a, b): return (a as Node3D).global_position.distance_squared_to(p) > (b as Node3D).global_position.distance_squared_to(p))


func _avancer_visibilite() -> void:
	var t0: int = Time.get_ticks_usec()
	while not _file_visibilite.is_empty() and Time.get_ticks_usec() - t0 < BUDGET_VISIBILITE_US:
		var n: Variant = _file_visibilite.pop_back()
		if is_instance_valid(n):
			(n as Node3D).visible = _lignes_montrees


var _portees_a_revoir: Array = []
var _file_portees: Array = []
const BUDGET_PORTEES_US: int = 1500


func _revoir_portees() -> void:
	if _portees_a_revoir.is_empty() and _file_portees.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < BUDGET_PORTEES_US:
		if _file_portees.is_empty():
			if _portees_a_revoir.is_empty():
				return
			var lg_p: Variant = _portees_a_revoir.pop_back()
			if is_instance_valid(lg_p):
				_portees_amorce(lg_p, _file_portees)
				(lg_p as LigneRemontee).regler_portee_vehicules(VEHICULES_JUSQUA)
			continue
		var e: Array = _file_portees.pop_back()
		if is_instance_valid(e[0]) and is_instance_valid(e[1]):
			_portee_noeud(e, _file_portees)


func set_niveau_detail(n: int) -> void:
	n = clampi(n, 0, 2)
	if n == niveau_detail:
		return
	if _portees_base.is_empty():
		_portees_base = [VEHICULES_JUSQUA, DETAILS_JUSQUA, _f_lod]
	niveau_detail = n
	VEHICULES_JUSQUA = float(_portees_base[0]) * [1.0, 0.7, 0.5][n]
	DETAILS_JUSQUA = float(_portees_base[1]) * [1.0, 0.7, 0.5][n]
	_f_lod = float(_portees_base[2]) * [1.0, 0.75, 0.5][n]
	# par petites tranches : toutes les lignes d'un coup faisaient une image de 72 à 103 ms à
	# chaque changement de détail, et une ligne seule jusqu'à 26 ms (relevé 4K, 02/11/2026)
	_portees_a_revoir.clear()
	_file_portees.clear()
	for e in lignes:
		if (e[0] as LigneRemontee).pret:
			_portees_a_revoir.append(e[0])
signal message(texte: String)
## Pique sarcastique (PiquesRemontees) : événement, remontée.
signal pique(evt: String, lg: LigneRemontee)


static func monde(lat: float, lon: float) -> Vector2:
	var m_lon: float = M_LAT * cos(deg_to_rad(DonneesStation.latitude))
	return Vector2((lon - DonneesStation.longitude) * m_lon, -(lat - DonneesStation.latitude) * M_LAT)


var sons: SonsRemontees = null


## Lignes posées, jumelées, croisements faits.
var pret: bool = false


func construire(r: ReliefBuilder) -> void:
	RemonteeKit.preparer_matieres()
	relief = r
	# sons des remontées (gares, à bord, lanceurs, pylônes, arrêts)
	sons = SonsRemontees.new()
	sons.name = "Sons"
	sons.domaine = self
	add_child(sons)
	# (avec écran, une pause dès 4 ms de travail dans l'image : 150 ms d'un bloc à l'entrée en skieur, relevé du
	# 10/11/2026 ; sans écran, d'un trait)
	var t0: int = Time.get_ticks_usec()
	for D in RemonteesDonnees.LIGNES:
		_poser(D)
		if (DisplayServer.get_name() != "headless" or ReliefBuilder.tranches_forcees) and Time.get_ticks_usec() - t0 > 4000:
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
	_jumeler()
	await _croisements()
	LigneRemontee.prechauffer_maillages()
	_caisses_au_chargement()
	# double tapis de la tête de Solaise (demande d'utilisateur du 12/11/2026)
	TapisRoulant.poser_tous(self, relief)
	FilNeige.poser_tous(self, relief)
	pret = true
	print("[Remontees] %d lignes posées" % lignes.size())


## Sans fil de construction (PWA) : l'aigle des logos de Tignes, dessiné point par point (15 à 20 ms d'un bloc sur le
## fil principal à la première cabine marquée, relevé du 07/11/2026), calculé au chargement, derrière l'écran de
## préparation. (Les caisses des cabines, 5 ms chacune, restent faites à la demande : calculées toutes d'avance,
## celles des lignes jamais construites gardaient leurs tampons — +1 à 2 Mo sur la PWA, relevé du NAS.)
func _caisses_au_chargement() -> void:
	if LigneRemontee._fil_possible():
		return
	VehiculeRemontee._aigle()


## Tronçons jumelés : [bas, haut]. Bollin–Fresse dans sa configuration
## d'avant 2019 (aiguillage à la gare intermédiaire, double embarquement en
## bas — retour d'utilisateur, 24/10/2026 : « je veux l'ancienne config »).


## Décalage latéral de l'axe d'un téléski coudé au droit de d (points [d, x], interpolés).
static func _x_coude(coude: Array, d: float) -> float:
	if coude.is_empty():
		return 0.0
	for k in range(1, coude.size()):
		var p0: Vector2 = coude[k - 1]
		var p1: Vector2 = coude[k]
		if d <= p1.x:
			return lerpf(p0.y, p1.y, clampf((d - p0.x) / maxf(p1.x - p0.x, 0.01), 0.0, 1.0))
	return 0.0


## Points [d, x] de l'axe d'une remontée coudée des données (pour _x_coude), vide si elle est droite.
static func coude_de(D: Dictionary) -> Array:
	if not bool(D.get("axe_coude", false)):
		return []
	var out: Array = [Vector2.ZERO]
	for p in D["pylones"]:
		out.append(Vector2(float(p["d"]), float((p as Dictionary).get("x", 0.0))))
	out.append(Vector2(monde(float(D["aval"][0]), float(D["aval"][1])).distance_to(monde(float(D["amont"][0]), float(D["amont"][1]))), 0.0))
	return out


## Axe en plan (monde) d'une remontée des données : de la gare aval à la gare amont, par chaque pylône décalé d'une ligne
## coudée ; ses deux gares sinon.
static func axe_de(D: Dictionary) -> PackedVector2Array:
	var a: Vector2 = monde(float(D["aval"][0]), float(D["aval"][1]))
	var b: Vector2 = monde(float(D["amont"][0]), float(D["amont"][1]))
	var out: PackedVector2Array = PackedVector2Array([a])
	# (téléski dont seule la montée suit le virage, le retour allant droit : l'axe de la montée, où sont les skieurs)
	var tk_x: bool = String(D["famille"]).begins_with("perche") and not (D["pylones"] as Array).is_empty() \
			and (D["pylones"] as Array).all(func(p: Dictionary) -> bool: return p.has("x"))
	if (bool(D.get("axe_coude", false)) or tk_x) and a.distance_to(b) > 1.0:
		var u: Vector2 = (b - a).normalized()
		for p in D["pylones"]:
			out.append(a + u * float(p["d"]) + Vector2(-u.y, u.x) * float((p as Dictionary).get("x", 0.0)))
	out.append(b)
	return out


## Distances à la gare aval posée en `a` (axe `dirh`, longueur L) des pylônes des données, dans leur ordre : à leur place au
## sol, écartés des gares.
static func distances_pylones(D: Dictionary, a: Vector2, dirh: Vector2, L: float) -> PackedFloat32Array:
	var a0: Vector2 = monde(float(D["aval"][0]), float(D["aval"][1]))
	var b0: Vector2 = monde(float(D["amont"][0]), float(D["amont"][1]))
	var Ld: float = float(D["profil"][D["profil"].size() - 1][0])
	var L0: float = (b0 - a0).length()
	var u0: Vector2 = (b0 - a0) / maxf(L0, 1.0)
	var ds: PackedFloat32Array = PackedFloat32Array()
	var reportes_aval: int = 0
	for p in D["pylones"]:
		var w: Vector2 = a0 + u0 * (float(p["d"]) * L0 / maxf(Ld, 1.0))
		var d: float = (w - a).dot(dirh)
		# tombé dans une gare reportée : gardé juste au sortir de celle-ci, sinon le pylône manque et tout
		# le schéma de la ligne glisse d'un cran (retour d'utilisateur, 04/11/2026 : P1 du Vallon)
		if d < PYLONE_SORTIE_GARE:
			d = PYLONE_SORTIE_GARE + 12.0 * reportes_aval
			reportes_aval += 1
		elif d > L - PYLONE_SORTIE_GARE:
			d = L - PYLONE_SORTIE_GARE
		ds.append(d)
	# (plusieurs reportés côté amont : espacés depuis le dernier)
	for ip in range(ds.size() - 2, -1, -1):
		if ds[ip] > ds[ip + 1] - 12.0 and ds[ip + 1] >= L - PYLONE_SORTIE_GARE - 60.0:
			ds[ip] = ds[ip + 1] - 12.0
	return ds


## Pylônes tels que _poser les met sur la ligne, ceux ajoutés compris : [[distance, rang dans les données ou −1], …], du bas
## vers le haut. La trace damée des TKD s'appuie sur eux (CouloirsTkd) : même liste des deux côtés, sinon la ligne ne
## reconnaît pas ses têtes (dernier pylône des Signal, pylônes ajoutés du 3000 — 21/12/2026).
static func pylones_places(D: Dictionary, a: Vector2, dirh: Vector2, L: float) -> Array:
	var out: Array = []
	var ds: PackedFloat32Array = distances_pylones(D, a, dirh, L)
	for kp in range(ds.size()):
		out.append([ds[kp], kp])
	for e_a in DonneesStation.table("PYLONES_AJOUTES").get(String(D["cle"]), []):
		out.append([float(e_a["f"]) * L, -1])
	out.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	return out


func _ligne_nommee(cle: String) -> LigneRemontee:
	for e in lignes:
		if (e[0] as Node).name == cle:
			return e[0]
	return null


## Gares avancées le long de leur axe (m) : le TCD10 du Vallon de l'Iseran part
## APRÈS l'arrivée du téléphérique du Fornet — les deux gares se
## confondaient (retour d'utilisateur, 25/10/2026 ; traces GPS : on descend du
## Fornet 2 m après le nez OSM du Vallon, on embarque au Vallon 22 à 36 m plus
## loin ; la gare du Fornet déborde de 26 m de son nez, celle du Vallon de 34 m
## derrière le sien).
## Gares amont reculées vers l'aval (m) : la gare du haut de Fontaine Froide
## était dans le bâtiment de l'Olympique à Bellevarde (retour d'utilisateur,
## 27/10/2026 ; emprises : 3S x 4059-4103 / z 983-1009, Fontaine Froide
## z 987-1020).
## Distance au nez d'un pylône dont la position tombe dans une gare déplacée.
const PYLONE_SORTIE_GARE: float = 12.0
## Compositions de galets corrigées (rang dans les données → [[n, type]]), sur retour d'essai : TCD de la Daille, P3 en
## compression comme P1 et P2 (« trois compressions qui se suivent sur trois pylônes espacés », 29/11/2026 ; les données
## le donnaient porteur). Profil associé : LigneRemontee.TETES_IMPOSEES. Palafour, P15 : pylône de compression juste
## avant l'arrivée, le câble redescend de la bosse et repasse à plat dessous (« Palafour 15 c'était le pylône en
## compression avec câble au-dessus des poulies », 29/11/2026 : les données le donnaient porteur, le câble passait sur
## ses galets support du mauvais côté).
## Relevés « gauche / droite » lus « montée / descente » : sur ces six lignes, TOUS les pylônes support dont les deux
## brins diffèrent avaient plus de galets à la descente (33 sur 33), alors que la montée, plus chargée, en demande au
## moins autant ; les autres lignes qui diffèrent sont toutes dans le bon sens (audit des relevés, retour d'essai
## PC/PWA du 02/12/2026). Brins échangés.
## Relevés à un seul nombre par pylône (le même des deux côtés) : la descente avait pris 8 galets par défaut. Rangs
## concernés (vide : tous).
## Cascade, P8 « 4S/4C » et P14 « 6S/6C » dans ce relevé sans colonne de descente : galets dessous et dessus, les deux
## côtés pareils (lecture probable, comme les batteries mixtes « SC » des autres relevés).


static func _galets_cotes(cle_l: String, kp: int, q: Dictionary) -> void:
	if not q.has("montee") or not q.has("descente"):
		return
	var mixte: Dictionary = DonneesStation.table("BATTERIES_MIXTES").get(cle_l, {})
	if mixte.has(kp):
		q["montee"] = (mixte[kp] as Array).duplicate(true)
		q["descente"] = (mixte[kp] as Array).duplicate(true)
	elif DonneesStation.table("BRINS_EGAUX").has(cle_l) and ((DonneesStation.table("BRINS_EGAUX")[cle_l] as Array).is_empty() or kp in (DonneesStation.table("BRINS_EGAUX")[cle_l] as Array)):
		q["descente"] = (q["montee"] as Array).duplicate(true)
	elif cle_l in DonneesStation.table("BRINS_ECHANGES"):
		var m: Variant = q["montee"]
		q["montee"] = q["descente"]
		q["descente"] = m


## Croisements [dessus, dessous] : un pylône à deux étages au point de
## croisement, la ligne du dessous plafonnée, celle du dessus au moins
## ECART_CROISEMENT m plus haut (retour d'utilisateur, 25/10/2026 : « Pyramides
## passe au-dessus du Vallon, pylône à deux étages au croisement »).
## (Paquis / Tovière : retour d'essai PC du 29/11/2026, « faut que tu fasses un pylône à deux étages au croisement »)
const H_MAX_DESSOUS: float = 12.0
const ECART_CROISEMENT: float = 7.0


## Croisements où un pylône à deux étages est posé (table CROISEMENTS, et candidats retenus) : [dessus, dessous].
var croisements_poses: Array = []


## Rang d'une famille pour passer dessus (outils/completer_station.py, RANG_CROISEMENT) : à rang égal, c'est le câble
## calculé le plus haut qui passe dessus.
static func _rang_croisement(fam: String) -> int:
	if fam.begins_with("perche"):
		return 0
	if fam.begins_with("siege_fixe"):
		return 1
	if fam.begins_with("siege"):
		return 2
	if fam.begins_with("cabine"):
		return 3
	return 9


## Point de croisement en plan [t, u] (m de la gare aval de chaque ligne), ou [] s'il n'y en a pas à 20 m au moins des
## gares.
static func _point_croisement(hi: LigneRemontee, lo: LigneRemontee) -> Array:
	if hi.axe_coude or lo.axe_coude:
		return _point_croisement_coude(hi, lo)
	var a1: Vector2 = Vector2(hi.transform.origin.x, hi.transform.origin.z)
	var d1: Vector2 = Vector2(-hi.transform.basis.z.x, -hi.transform.basis.z.z).normalized()
	var a2: Vector2 = Vector2(lo.transform.origin.x, lo.transform.origin.z)
	var d2: Vector2 = Vector2(-lo.transform.basis.z.x, -lo.transform.basis.z.z).normalized()
	var den: float = d1.x * d2.y - d1.y * d2.x
	if absf(den) < 0.01:
		return []
	var w: Vector2 = a2 - a1
	var t: float = (w.x * d2.y - w.y * d2.x) / den
	var u: float = (w.x * d1.y - w.y * d1.x) / den
	if t < 20.0 or t > hi.longueur_h() - 20.0 or u < 20.0 or u > lo.longueur_h() - 20.0:
		return [t, u, false]
	return [t, u, true]


## Axe en plan d'une ligne, repère du domaine : [x, z, abscisse] de la gare aval, de chaque pylône d'une ligne coudée
## (décalé de son « x »), de la gare amont.
static func _axe_plan(lg: LigneRemontee) -> Array:
	var pts: Array = [lg.transform * Vector3.ZERO]
	var ds: Array = [0.0]
	if lg.axe_coude:
		for p in lg.pylones:
			pts.append(lg.transform * Vector3(float((p as Dictionary).get("x", 0.0)), 0.0, -float(p["d"])))
			ds.append(float(p["d"]))
	pts.append(lg.transform * Vector3(0.0, 0.0, -lg.longueur_h()))
	ds.append(lg.longueur_h())
	var axe: Array = []
	for k in range(pts.size()):
		axe.append(Vector3((pts[k] as Vector3).x, (pts[k] as Vector3).z, float(ds[k])))
	return axe


## Ligne coudée (axe_coude : Bellecôte passe à 214 m de la droite de ses gares) : le croisement se cherche sur l'axe
## coudé, portée par portée — sur la droite des gares, un pylône à deux étages était posé là où les lignes ne se
## croisent pas. [] si les axes ne se coupent pas.
static func _point_croisement_coude(hi: LigneRemontee, lo: LigneRemontee) -> Array:
	var a: Array = _axe_plan(hi)
	var b: Array = _axe_plan(lo)
	for i in range(a.size() - 1):
		var p: Vector2 = Vector2(a[i].x, a[i].y)
		var d1: Vector2 = Vector2(a[i + 1].x, a[i + 1].y) - p
		for j in range(b.size() - 1):
			var q: Vector2 = Vector2(b[j].x, b[j].y)
			var d2: Vector2 = Vector2(b[j + 1].x, b[j + 1].y) - q
			var den: float = d1.x * d2.y - d1.y * d2.x
			if absf(den) < 1e-6:
				continue
			var w: Vector2 = q - p
			var s1: float = (w.x * d2.y - w.y * d2.x) / den
			var s2: float = (w.x * d1.y - w.y * d1.x) / den
			if s1 < 0.0 or s1 > 1.0 or s2 < 0.0 or s2 > 1.0:
				continue
			var t: float = lerpf(a[i].z, a[i + 1].z, s1)
			var u: float = lerpf(b[j].z, b[j + 1].z, s2)
			return [t, u, t >= 20.0 and t <= hi.longueur_h() - 20.0 and u >= 20.0 and u <= lo.longueur_h() - 20.0]
	return []


## Ligne dont le câble se calcule à part (LigneRemontee.cable_calcule n'y vaut pas) : un candidat qui la touche est posé.
static func _cable_a_part(lg: LigneRemontee) -> bool:
	return lg is Telepherique or lg is Funival or lg.tricable() or lg.vaetvient()


## Table CROISEMENTS (Tignes, écrite à la main ; compléments « imposer ») : pylône à deux étages posé.
## Table CROISEMENTS_CANDIDATS (déduits de la carte, outils/completer_station.py) : les deux câbles sont d'abord
## calculés sans pylône de croisement, comme le jeu les construira (LigneRemontee.cable_calcule) ; le pylône n'est posé
## que si l'écart vertical au croisement — plus bas brin du dessus, plus haut brin du dessous, véhicules chargés — est
## sous ECART_CROISEMENT (la hauteur estimée par la porte se trompait de -24 à +8 m par ligne : un pylône à chaque
## croisement, même à 26 m d'écart naturel, Ariondaz / Granges, audit du 12/12/2026). Par tours : les lignes
## retouchées par un pylône posé sont recalculées et leurs autres croisements remesurés, jusqu'à ce qu'aucun ne passe
## sous la garde. À rang égal (_rang_croisement), le câble calculé le plus haut passe dessus.
func _croisements() -> void:
	croisements_poses = []
	for c in DonneesStation.table("CROISEMENTS"):
		_poser_croisement(_ligne_nommee(c[0]), _ligne_nommee(c[1]), [c[0], c[1]])
	var candidats: Array = DonneesStation.table("CROISEMENTS_CANDIDATS")
	if candidats.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	# paires mesurables [dessus, dessous, t, u] ; les autres sont posées d'office (ligne à câble à part) ou dites
	# sans croisement en ligne, comme une paire imposée
	var paires: Array = []
	var abscisses: Dictionary = {}        # ligne → abscisses de ses croisements
	for c in candidats:
		var hi: LigneRemontee = _ligne_nommee(c[0])
		var lo: LigneRemontee = _ligne_nommee(c[1])
		var pt: Array = [] if hi == null or lo == null else _point_croisement(hi, lo)
		if pt.size() != 3 or not bool(pt[2]) or _cable_a_part(hi) or _cable_a_part(lo):
			_poser_croisement(hi, lo, c)
			continue
		paires.append([hi, lo, float(pt[0]), float(pt[1])])
		for e in [[hi, float(pt[0])], [lo, float(pt[1])]]:
			if not abscisses.has(e[0]):
				abscisses[e[0]] = []
			(abscisses[e[0]] as Array).append(e[1])
	var cables: Dictionary = {}          # ligne → {abscisse: [montée, descente]}, repère du domaine
	var ecarts: Array = []
	ecarts.resize(paires.size())
	var h_dessous_nat: Array = []        # hauteur du câble du dessous au-dessus du sol, au croisement, sans pylône
	h_dessous_nat.resize(paires.size())
	var h_dessus_nat: Array = []
	h_dessus_nat.resize(paires.size())
	var posees: Dictionary = {}
	var n_calculs: int = 0
	for tour in range(4):
		# lignes à (re)calculer : celles d'une paire encore à décider, sans câble à jour — en parallèle sur les autres
		# cœurs (0,1 à 0,5 s par ligne ; 36 lignes aux 3 Vallées : 7,4 s d'un bloc sur un seul fil) ; sans fils (PWA),
		# une ligne par image
		var a_calculer: Array = []
		for k in range(paires.size()):
			if posees.has(k):
				continue
			for lg in [paires[k][0], paires[k][1]]:
				if not cables.has(lg) and not lg in a_calculer:
					a_calculer.append(lg)
		if a_calculer.is_empty():
			break
		await _calculer_cables(a_calculer, abscisses)
		n_calculs += a_calculer.size()
		for lg in a_calculer:
			cables[lg] = _cables_par_d(lg, abscisses[lg])
		var nouvelles: Array = []
		for k in range(paires.size()):
			if posees.has(k):
				continue
			var hi: LigneRemontee = paires[k][0]
			var lo: LigneRemontee = paires[k][1]
			var y_hi: Array = cables[hi][paires[k][2]]
			var y_lo: Array = cables[lo][paires[k][3]]
			var bas_hi: float = minf((y_hi[0] as Vector3).y, (y_hi[1] as Vector3).y)
			var haut_hi: float = maxf((y_hi[0] as Vector3).y, (y_hi[1] as Vector3).y)
			var bas_lo: float = minf((y_lo[0] as Vector3).y, (y_lo[1] as Vector3).y)
			var haut_lo: float = maxf((y_lo[0] as Vector3).y, (y_lo[1] as Vector3).y)
			if _rang_croisement(hi.famille) == _rang_croisement(lo.famille) and bas_lo - haut_hi > bas_hi - haut_lo:
				paires[k] = [lo, hi, paires[k][3], paires[k][2]]
				ecarts[k] = bas_lo - haut_hi
				h_dessous_nat[k] = haut_hi - float(y_hi[2])
				h_dessus_nat[k] = bas_lo - float(y_lo[2])
			else:
				ecarts[k] = bas_hi - haut_lo
				h_dessous_nat[k] = haut_lo - float(y_lo[2])
				h_dessus_nat[k] = bas_hi - float(y_hi[2])
			if float(ecarts[k]) < ECART_CROISEMENT:
				nouvelles.append(k)
		if nouvelles.is_empty():
			break
		for k in nouvelles:
			var hi2: LigneRemontee = paires[k][0]
			var lo2: LigneRemontee = paires[k][1]
			print("[Croisement] %s / %s : écart des câbles %.1f m (%.1f et %.1f m du sol), pylône à deux étages" % [
				hi2.name, lo2.name, ecarts[k], h_dessus_nat[k], h_dessous_nat[k]])
			_poser_croisement(hi2, lo2, [String(hi2.name), String(lo2.name)], float(h_dessous_nat[k]))
			posees[k] = true
			# (retouchées : recalculées au tour suivant pour leurs autres croisements)
			cables.erase(hi2)
			cables.erase(lo2)
	for k in range(paires.size()):
		if not posees.has(k):
			print("[Croisement] %s / %s : écart des câbles %.1f m, pas de pylône à deux étages" % [
				paires[k][0].name, paires[k][1].name, ecarts[k]])
	print("[Croisement] %d candidat(s), %d posé(s), %d câble(s) calculé(s) en %d ms" % [candidats.size(),
		croisements_poses.size(), n_calculs, (Time.get_ticks_usec() - t0) / 1000])


## Pas plus de FILS_CABLES fils : au-delà ils se gênent (3 Vallées, 12 cœurs logiques, médiane de 3 chargements : 2,3 s
## à 2 fils, 1,7 à 3, 1,5 à 4, 1,3 à 6, 1,2 à 8, 1,6 à 12 ; 3,6 s sur un seul ; 13/12/2026). Seconde machine (Windows,
## 24 cœurs logiques, 38 câbles des 3 Vallées, médiane de 3) : 5,0 s sur un seul, 1,7 à 4, 1,5 à 6, 1,9 à 8, 3,4 à 12,
## 4,4 à 16, 5,6 à 23 — au-delà de 6 le temps remonte jusqu'à dépasser le calcul sur un seul fil (16/12/2026). 6 est
## au plus près du meilleur sur les deux machines. Et deux cœurs laissés au fil principal et au rendu.
const FILS_CABLES: int = 6
## (bancs : --cables-sans-fils mesure le calcul sur un seul fil, comme la version web)
static var cables_sans_fils: bool = "--cables-sans-fils" in OS.get_cmdline_user_args()
## (bancs : --fils-cables=N remplace le plafond FILS_CABLES, pour le mesurer sur d'autres machines — audit du 14/12, I10)
static var fils_cables: int = _fils_cables_demandes()


static func _fils_cables_demandes() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fils-cables="):
			return maxi(1, int(a.trim_prefix("--fils-cables=")))
	return FILS_CABLES


## Fils pour les câbles des croisements : le plafond (ou --fils-cables=N), sans prendre les deux cœurs du fil principal
## et du rendu ; au moins un.
static func fils_cables_retenus() -> int:
	return clampi(OS.get_processor_count() - 2, 1, fils_cables)


## Câbles calculés (LigneRemontee.cable_calcule) des lignes, sur les autres cœurs quand il y en a.
func _calculer_cables(lgs: Array, abscisses: Dictionary) -> void:
	var fils: bool = OS.get_processor_count() > 1 and not OS.has_feature("web") and not cables_sans_fils
	if not fils:
		for lg in lgs:
			await (lg as LigneRemontee).cable_calcule(abscisses[lg])
			if DisplayServer.get_name() != "headless" or ReliefBuilder.tranches_forcees:
				await get_tree().process_frame
		return
	var tache: int = WorkerThreadPool.add_group_task(func(i: int) -> void:
		await (lgs[i] as LigneRemontee).cable_calcule(abscisses[lgs[i]]), lgs.size(), fils_cables_retenus(), true, "câbles des croisements")
	if DisplayServer.get_name() != "headless" or ReliefBuilder.tranches_forcees:
		while not WorkerThreadPool.is_group_task_completed(tache):
			await get_tree().process_frame
	WorkerThreadPool.wait_for_group_task_completion(tache)


## Câble calculé d'une ligne, aux abscisses demandées : {abscisse: [montée, descente, sol]} (Vector3, Vector3, altitude ;
## repère du domaine).
static func _cables_par_d(lg: LigneRemontee, ds: Array) -> Dictionary:
	var par_d: Dictionary = {}
	for j in range(ds.size()):
		var dj: float = float(ds[j])
		par_d[dj] = [lg.transform * Vector3(0.0, float(lg.cable_mesure[j][0]), -dj),
			lg.transform * Vector3(0.0, float(lg.cable_mesure[j][1]), -dj), (lg.transform * Vector3(0.0, lg.terrain(dj), -dj)).y]
	return par_d


## Dessous plafonné à H_MAX_DESSOUS (ou à la borne de sa famille), dessus ECART_CROISEMENT plus haut. Candidats (`h_lo` :
## hauteur au-dessus du sol du câble du dessous calculé sans pylône de croisement) : un dessous qui passe plus bas n'est
## pas relevé jusque-là (au moins à la borne basse de sa famille), le dessus monte d'autant moins (Caron se relevait de
## 9 m au-dessus de la Moutière : compression qui décolle au P1, audit du 12/12/2026). (Écart manquant partagé moitié-
## moitié entre les deux lignes : essayé, 4 défauts d'audit de plus aux 3 Vallées — Plein Sud abaissé de 7 m sous le
## Cairn.)
func _poser_croisement(hi: LigneRemontee, lo: LigneRemontee, c: Array, h_lo: float = INF) -> void:
	if hi == null or lo == null:
		return
	var pt: Array = _point_croisement(hi, lo)
	if pt.is_empty():
		if hi.axe_coude or lo.axe_coude:
			print("[Croisement] %s / %s : pas de croisement sur l'axe coudé" % [c[0], c[1]])
		return
	var t: float = float(pt[0])
	var u: float = float(pt[1])
	if not bool(pt[2]):
		print("[Croisement] %s / %s : pas de croisement en ligne (t %.0f, u %.0f)" % [c[0], c[1], t, u])
		return
	print("[Croisement] %s à %.0f m, %s à %.0f m" % [c[0], t, c[1], u])
	# (dessous plafonné à H_MAX_DESSOUS, ou plus bas que sa famille le borne : téléski 9 m, le dessus à 16 m)
	var h_dessous: float = minf(H_MAX_DESSOUS, LigneRemontee.bornes_hauteur(lo.famille).y)
	if h_lo < h_dessous:
		h_dessous = maxf(h_lo, LigneRemontee.bornes_hauteur(lo.famille).x)
	_pylone_impose(lo, u, 0.0, h_dessous)
	_pylone_impose(hi, t, h_dessous + ECART_CROISEMENT, 999.0)
	croisements_poses.append([String(c[0]), String(c[1])])


## Pylône imposé à d (porteur), hauteur de câble au-dessus du sol bornée ;
## les pylônes à moins de 25 m sont retirés.
func _pylone_impose(lg: LigneRemontee, d: float, h_min: float, h_max: float) -> void:
	var py: Array = []
	for p in lg.pylones:
		if absf(float(p["d"]) - d) >= 25.0:
			py.append(p)
	var g: int = 4 if lg.teleski() else 8
	var n: Dictionary = {"d": d, "montee": [[g, "S"]], "descente": [[g, "S"]], "h_min": h_min, "h_max": h_max, "croisement": true}
	# (ligne aux galets composés d'après l'angle — stations importées — : celui-ci aussi, support ou compression selon
	# que la tête imposée est au-dessus ou au-dessous de la corde de ses voisins ; en support d'office, le câble en
	# décollait, audit des croisements du 12/12/2026)
	for p in py:
		if bool((p as Dictionary).get("compo_estimee", false)):
			n["compo_estimee"] = true
			break
	# (ligne aux hauteurs mesurées, « pylones_bas » : lui seul est à calculer ; sans cela elles étaient toutes oubliées et
	# la ligne entière recalculée — Blanchets, 15 pylônes mesurés sur 21 déplacés de plus de 1 m)
	if lg.pylones_bas():
		n["h_calcul"] = true
	# (axe coudé : écart à l'axe interpolé entre les voisins, comme PYLONES_AJOUTES)
	if not py.is_empty() and (py[0] as Dictionary).has("x"):
		var k: int = 0
		while k < py.size() and float(py[k]["d"]) < d:
			k += 1
		var d0: float = float(py[k - 1]["d"]) if k > 0 else 0.0
		var x0: float = float(py[k - 1]["x"]) if k > 0 else 0.0
		var d1: float = float(py[k]["d"]) if k < py.size() else lg.longueur_h()
		var x1: float = float(py[k]["x"]) if k < py.size() else 0.0
		n["x"] = lerpf(x0, x1, clampf((d - d0) / maxf(d1 - d0, 0.01), 0.0, 1.0))
	# hauteur précalculée (precalcul_geometrie.gd), retrouvée par la position
	for e in lg.get_meta("h_croisements", []):
		if absf(float(e[0]) - d) < 1.0:
			n["h"] = float(e[1])
	var j: int = 0
	while j < py.size() and float(py[j]["d"]) < d:
		j += 1
	py.insert(j, n)
	lg.pylones = py


func _jumeler() -> void:
	for j in DonneesStation.table("JUMELAGES"):
		var bas: LigneRemontee = _ligne_nommee(j[0])
		var haut: LigneRemontee = _ligne_nommee(j[1])
		if bas == null or haut == null:
			continue
		var cont: bool = (j as Array).size() > 2 and String(j[2]) == "continu"
		bas.jum_amont = haut
		haut.jum_aval = bas
		if cont:
			# (lignes à plusieurs tronçons : une ligne peut être le haut de l'une et le bas de l'autre — Olympe)
			bas.continu = true
			haut.continu = true
			# (gare intermédiaire à arrêt réel : Jardin Alpin)
			if (j as Array).size() > 3 and String(j[3]) == "arret":
				bas.arret_amont = true
				haut.arret_aval = true
			# (gare d'angle : passage débrayé sans arrêt, Grand Paradis)
			if (j as Array).size() > 3 and String(j[3]) == "angle":
				bas.angle_amont = true
				haut.angle_aval = true
		else:
			bas.jumelee = haut
			haut.jumelee = bas
			bas.role = "bas"
			haut.role = "haut"
		# un siège sur deux de Bollin monte à Fresse : Fresse au double de la
		# période ; chaque tronçon garde sa vitesse (4,6 et 5 m/s, fiche RM.net)
		haut.voie = bas.voie
		bas.periode_imposee = bas.espacement / bas.vitesse
		haut.periode_imposee = (1.0 if cont else 2.0) * bas.periode_imposee
		haut.espacement = haut.periode_imposee * haut.vitesse
		haut.rampes = [0.0, haut.rampes[1]]


## Hauteurs des pylônes sur le relief fin (precalcul_geometrie.gd sur ce sol-là), par-dessus
## celles des données, ligne par ligne. Suit le relief chargé, jamais le cran courant : le
## régulateur peut changer de cran sans que le câble bouge. Sans relief fin ou sans fichier :
## les hauteurs des données.
const GEOMETRIE_FIN: String = "res://data/station/geometrie_fin.json"
var _geo_fin: Variant = null
static var sans_geometrie_fin: bool = false    # (l'outil de précalcul part des hauteurs des données)


func _geometrie_fin() -> Dictionary:
	if _geo_fin == null:
		_geo_fin = {}
		if not sans_geometrie_fin and relief != null and relief.fin != null and FileAccess.file_exists(DonneesStation.chemin("geometrie_fin.json", GEOMETRIE_FIN)):
			var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(DonneesStation.chemin("geometrie_fin.json", GEOMETRIE_FIN)))
			if lu is Dictionary:
				_geo_fin = lu
	return _geo_fin


## Gares amont déplacées à un point imposé (lat, lon) : TKD du 3000 devant la bouche ouest du tunnel de la piste
## (TunnelPiste.A_LL) (retour d'essai PC du 29/11/2026 : « le TKD 3000 arrive trop
## haut, on est jeté de l'autre côté », « le tunnel en haut, j'arrive pas à rentrer dedans » — l'arrivée des données
## était sur la crête, 15 m au-dessus de la bouche et 30 m à côté). Les pylônes gardent leur place au sol : d et x
## recalculés sur le nouvel axe.
static func _amont_impose(cle: String) -> Vector2:
	if not cle.is_empty() and cle == TunnelPiste.ligne_liee():
		# devant la bouche OUEST du tunnel, côté de la montée : 10 m dehors et 9 m sur le côté (pas dans l'axe du tube) ;
		# l'arrivée des données était sur l'arête que le tunnel traverse, 16 m plus haut, et l'on basculait sur l'autre
		# versant ; posée devant la bouche est, au-delà de l'arête, le câble passait dans la bosse (bench_charge)
		var wa: Vector2 = monde(TunnelPiste.a_ll().x, TunnelPiste.a_ll().y)
		var wb: Vector2 = monde(TunnelPiste.b_ll().x, TunnelPiste.b_ll().y)
		var reglage: Dictionary = DonneesStation.table("TUNNEL_PISTE")
		var t: Vector2 = (wb - wa).normalized()
		var n: Vector2 = Vector2(-t.y, t.x)
		var D: Dictionary = {}
		for e in LIGNES_BRUTES:
			if String(e["cle"]) == cle:
				D = e
		if not D.is_empty():
			var w0: Vector2 = monde(float(D["amont"][0]), float(D["amont"][1]))
			if (w0 - wa).dot(n) < 0.0:
				n = -n
		var w: Vector2 = wa - t * float(reglage.get("devant", 10.0)) + n * float(reglage.get("cote", 9.0))
		return monde_inverse(w)
	return Vector2.INF


## (lat, lon) d'un point du monde (inverse de monde).
static func monde_inverse(w: Vector2) -> Vector2:
	var m_lon: float = M_LAT * cos(deg_to_rad(DonneesStation.latitude))
	return Vector2(DonneesStation.latitude - w.y / M_LAT, DonneesStation.longitude + w.x / m_lon)


static var LIGNES_BRUTES: Array = []
## Téléskis dont le retour va droit malgré le virage de la montée (voir _deplacer_amont)
## Pylônes ajoutés sur retour d'essai, en fraction de la longueur de la ligne (retour d'essai PWA du 01/12/2026, TKD du
## 3000 : « à un moment le câble à la montée est trop bas et touche par terre » — portée de 183 m entre P1 et P2 ; « en
## haut le câble rentre dans le sol à l'arrivée, faut rajouter un pylône » — bosse devant la gare amont). `retour` :
## false si le pylône ne porte que la montée (son décalage du virage suivi, x interpolé comme decalage_montee).
## Pylônes (rang dans les données) que le brin retour ne touche pas : le pylône de retour n'est pas construit (retour
## d'essai du 01/12/2026 : « le retour de tkd3000, enlève le pylône au milieu » — le retour va droit de la poulie de
## renvoi de la gare aval au pylône suivant).
## Hauteur minimale du câble au-dessus du sol (m) à un pylône, sur retour d'essai : TPH de la Grande Motte, pylône
## unique (« le pylône est trop bas, la cabine rase le sol », 01/12/2026) — câble à 19,6 m, bas de cabine à 11 m au
## droit du pylône ; la fiche RM.net (« un seul pylône treillis ») ne donne pas sa hauteur : relevé à 30 m.
## TKD du 3000, 2e virage de la montée (rang 1) : à 4,5 m le câble y était en creux (poulie par-dessus, sans guide de
## perche) ; relevé, il porte (03/12/2026).


static func _deplacer_amont(D: Dictionary, ll: Vector2) -> Dictionary:
	var D2: Dictionary = D.duplicate(true)
	var a0: Vector2 = monde(float(D["aval"][0]), float(D["aval"][1]))
	var b0: Vector2 = monde(float(D["amont"][0]), float(D["amont"][1]))
	var L0: float = (b0 - a0).length()
	var u0: Vector2 = (b0 - a0) / maxf(L0, 1.0)
	var l0: Vector2 = Vector2(-u0.y, u0.x)
	var Ld: float = float(D["profil"][D["profil"].size() - 1][0])
	var b1: Vector2 = monde(ll.x, ll.y)
	var L1: float = (b1 - a0).length()
	var u1: Vector2 = (b1 - a0) / maxf(L1, 1.0)
	var l1: Vector2 = Vector2(-u1.y, u1.x)
	D2["amont"] = [ll.x, ll.y]
	# (pylônes au-delà de la nouvelle gare : retirés)
	var gardes: Array = []
	for p0 in D2["pylones"]:
		var w0: Vector2 = a0 + u0 * (float(p0["d"]) * L0 / maxf(Ld, 1.0)) + l0 * float(p0.get("x", 0.0))
		if (w0 - a0).dot(u1) < L1 - 20.0:
			gardes.append(p0)
	D2["pylones"] = gardes
	for p in D2["pylones"]:
		var w: Vector2 = a0 + u0 * (float(p["d"]) * L0 / maxf(Ld, 1.0)) + l0 * float(p.get("x", 0.0))
		p["d"] = (w - a0).dot(u1) * Ld / maxf(L1, 1.0)
		if bool(D.get("axe_coude", false)) or p.has("x"):
			p["x"] = (w - a0).dot(l1)
	# TKD du 3000 : la montée suit le virage (pylônes décalés), le RETOUR va droit de gare à gare, porté par ses propres
	# pylônes (retour d'essai du 29/11/2026, point 24-bis : « retour en ligne droite avec son pylône à lui » ; « fini
	# retour tkd3000 », 30/11) — plus d'axe coudé, que les deux brins suivaient
	if String(D["cle"]) in DonneesStation.table("RETOUR_DROIT"):
		D2["axe_coude"] = false
	return D2


func _poser(D: Dictionary) -> void:
	var a: Vector2 = monde(float(D["aval"][0]), float(D["aval"][1]))
	var b: Vector2 = monde(float(D["amont"][0]), float(D["amont"][1]))
	var a0: Vector2 = a                       # gares des données (avant tout report)
	var b0: Vector2 = b
	# téléphérique de la Grande Motte : il part de sa gare existante, à côté
	# de la gare du funiculaire (le point OSM est 24 m plus au sud ; une
	# seconde gare y était construite — retour d'utilisateur, 24/10/2026)
	var quai_tph: Dictionary = {}
	# (réglage gare_aval_funiculaire de la ligne : aucune clé de ligne dans le code)
	if gare_amont != null and bool((DonneesStation.table("REGLAGES") as Dictionary).get(String(D["cle"]), {}).get("gare_aval_funiculaire", false)):
		quai_tph = gare_amont.tph_quai()
		var face: Vector2 = Vector2((quai_tph["nez"] as Vector3).x, (quai_tph["nez"] as Vector3).z)
		var sortie: Vector2 = (b - face).normalized()
		a = face + sortie * TphGrandeMotte.Z_NEZ          # nez : avant du quai de la tête en acier
	var dirh: Vector2 = b - a
	var L: float = dirh.length()
	if L < 10.0:
		return
	dirh /= L
	for j in DonneesStation.table("JUMELAGES"):
		# gare intermédiaire : chaque tronçon a sa partie, sa poulie à 7 m du coude
		if String(D["cle"]) == j[1]:
			var lh: float = LigneRemontee.L_GARE + 7.0
			a += dirh * lh
			L -= lh
		elif String(D["cle"]) == j[0]:
			var cont: bool = (j as Array).size() > 2 and String(j[2]) == "continu"
			var lb: float = LigneRemontee.L_GARE + (0.0 if cont else LigneRemontee.ALLONGE_BAS) + 7.0
			b -= dirh * lb
			L -= lb
	var av: float = float(DonneesStation.table("AVANCES_AVAL").get(String(D["cle"]), 0.0))
	if av > 0.0:
		a += dirh * av
		L -= av
	var rc: float = float(DonneesStation.table("RECULS_AMONT").get(String(D["cle"]), 0.0))
	if rc > 0.0:
		b -= dirh * rc
		L -= rc
	var h0: float = relief.hauteur_ligne(a.x, a.y)
	if not quai_tph.is_empty():
		h0 = (quai_tph["nez"] as Vector3).y
	# profil sous l'axe, pris sur le relief AFFICHÉ (pas l'IGN) : pylônes et
	# gares posés sur le sol que l'on voit
	var prof: PackedVector2Array = PackedVector2Array()
	# téléski coudé : profil pris sous l'axe coudé (décalé de x à chaque pylône, nul aux gares)
	var coude: Array = []
	if bool(D.get("axe_coude", false)):
		coude.append(Vector2(0.0, 0.0))
		for pc in D["pylones"]:
			coude.append(Vector2(float(pc["d"]), float((pc as Dictionary).get("x", 0.0))))
		coude.append(Vector2(L, 0.0))
	var lat_m: Vector2 = Vector2(-dirh.y, dirh.x)     # +X local du repère de la ligne
	var d: float = 0.0
	while d < L:
		var p: Vector2 = a + dirh * d + lat_m * _x_coude(coude, d)
		prof.append(Vector2(d, relief.hauteur_ligne(p.x, p.y) - h0))
		d += 10.0
	prof.append(Vector2(L, relief.hauteur_ligne(b.x, b.y) - h0))
	# chaque gare au plus haut du terrain sous son emprise (quai, poulie,
	# largeur) : sur un versant, la gare amont était enterrée côté pente
	# (retour d'utilisateur, 23/10/2026)
	# (sous le QUAI et la poulie seulement : en comptant aussi 12 m d'aire
	# d'attente derrière et 5 m de chaque côté, une gare sur un versant était
	# perchée sur des terrassements immenses — retour d'utilisateur, 27/10/2026 :
	# « terrassements surdimensionnés »)
	var lat: Vector2 = Vector2(-dirh.y, dirh.x)
	var demi: float = float(D["voie"]) * 0.5 + 1.5
	var long_g: float = LigneRemontee.l_gare_pour(String(D["famille"])) + 2.0
	var demi_r: float = float(D["voie"]) * 0.5 + 5.0
	for bout in [[0, a, -1.0], [prof.size() - 1, b, 1.0]]:
		var o: Vector2 = bout[1]
		var haut: float = prof[bout[0]].y
		var t: float = -2.0
		while t <= long_g:
			for x in [-demi, 0.0, demi]:
				var q2: Vector2 = o + dirh * (t * float(bout[2])) + lat * x
				haut = maxf(haut, relief.hauteur_ligne(q2.x, q2.y) - h0)
			t += 3.0
		# (TKD : le niveau que sa trace damée a prévu ; la trace d'un téléski voisin relevait la gare de 2 m)
		if String(D["famille"]) == "perche_debrayable" and relief.couloirs != null and av <= 0.0 and rc <= 0.0:
			var yg: float = relief.couloirs.gare(String(D["cle"]), bout[0] == 0)
			if not is_nan(yg):
				haut = yg - h0
		# (gare sur un palier : à l'altitude de la table, le relief est aplani 6 cm dessous — ReliefBuilder.SOUS_PALIER)
		var y_pal: float = ReliefBuilder.niveau_palier(String(D["cle"]), bout[0] == 0)
		if not is_nan(y_pal):
			haut = maxf(haut, y_pal - h0)
		prof[bout[0]] = Vector2(prof[bout[0]].x, haut)
	# rampe d'accès derrière chaque gare (côté portillons) : jusqu'où faut-il
	# aller, en descendant de 10 %, pour retrouver la piste ?
	var bq: float = LigneRemontee.l_gare_pour(String(D["famille"])) + float(D["voie"]) * 0.25 + 8.25
	var rampes: Array = [0.0, 0.0]
	# (télésièges seulement : on monte en cabine à pied, sans portillons ;
	# 40 m au plus, au-delà le terrain plonge trop pour qu'on y arrive)
	for k in (range(2) if String(D["famille"]).begins_with("siege") else []):
		var o2: Vector2 = a if k == 0 else b
		var dirb: Vector2 = -dirh if k == 0 else dirh
		var y_q: float = prof[0 if k == 0 else prof.size() - 1].y
		var t2: float = 0.0
		while t2 < 40.0:
			# sur toute la largeur de la rampe : le terrain le plus bas décide
			var bas: float = INF
			for xl in [-demi_r, -demi_r * 0.5, 0.0, demi_r * 0.5, demi_r]:
				var q3: Vector2 = o2 + dirb * (bq + t2) + lat * xl
				bas = minf(bas, relief.hauteur_relief(q3.x, q3.y) - h0)
			if bas >= y_q - LigneRemontee.PENTE_RAMPE * t2:
				break
			t2 += 1.0
		rampes[k] = t2
	# quai amont imposé par la station (réglage « quai_amont », altitude) : gare bâtie par un édifice hors du relief affiché
	var qa: Variant = (DonneesStation.table("REGLAGES") as Dictionary).get(String(D["cle"]), {}).get("quai_amont")
	if qa is float:
		prof[prof.size() - 1] = Vector2(prof[prof.size() - 1].x, float(qa) - h0)
	# quai aval imposé de même (réglage « quai_aval ») : quai à l'étage d'une gare bâtie, au-dessus du terrain
	var qv: Variant = (DonneesStation.table("REGLAGES") as Dictionary).get(String(D["cle"]), {}).get("quai_aval")
	if qv is float:
		prof[0] = Vector2(prof[0].x, float(qv) - h0)
	if not quai_tph.is_empty():
		# quais à leur niveau réel : l'étage du bâtiment à l'aval, le
		# caillebotis au-dessus du sommet à l'amont
		prof[0] = Vector2(0.0, TphGrandeMotte.H_QUAI_AVAL)
		prof[prof.size() - 1] = prof[prof.size() - 1] + Vector2(0.0, TphGrandeMotte.H_QUAI_AMONT)
	# (une seule instance : une LigneRemontee créée puis remplacée par le Funival restait hors de l'arbre, jamais
	# libérée, et le programme plantait à la fermeture — trouvé par le PC, 08/11/2026)
	var lg: LigneRemontee = null
	if String(D["famille"]) == "cabine_funi":
		# (funiculaire tout souterrain : réglage « souterrain » de la ligne, données de la station)
		# (funiculaire à l'air libre sur tracé courbe : réglage « air_libre » ; ancien, à voitures de bois : « historique »)
		var regl_f: Dictionary = LigneRemontee.reglages_de(String(D["cle"]))
		lg = FuniSouterrain.new() if bool(regl_f.get("souterrain", false)) else ((FuniHistorique.new() if bool(regl_f.get("historique", false)) else FuniAirLibre.new()) if bool(regl_f.get("air_libre", false)) else Funival.new())
		(lg as Funival).portail_d = float(D.get("portail_d", 496.2))
	else:
		lg = Telepherique.new() if String(D["famille"]) == "cabine_tph" else LigneRemontee.new()
	if not quai_tph.is_empty():
		(lg as Telepherique).gare_aval_existante = true
		# coins du bâtiment dans le repère de la ligne (origine au nez, −Z vers l'amont)
		var xf_l: Transform3D = Transform3D(Basis.looking_at(Vector3(dirh.x, 0.0, dirh.y), Vector3.UP), Vector3(a.x, h0, a.y)).affine_inverse()
		var coins: PackedVector2Array = PackedVector2Array()
		for w in quai_tph["coins"]:
			var l3: Vector3 = xf_l * (w as Vector3)
			coins.append(Vector2(l3.x, l3.z))
		(lg as Telepherique).emprise_batiment = coins
	lg.name = String(D["cle"])
	lg.profil = prof
	lg.rampes = rampes
	lg.axe_coude = not coude.is_empty()
	# sol réel sous la gare (terrassements) : relief affiché, repère de la ligne
	var xf0: Transform3D = Transform3D(Basis.looking_at(Vector3(dirh.x, 0.0, dirh.y), Vector3.UP), Vector3(a.x, h0, a.y))
	lg.relief_trous = relief
	lg.sol_local = func(x: float, z: float) -> float:
		var w: Vector3 = xf0 * Vector3(x, 0.0, z)
		return relief.hauteur_relief(w.x, w.z) - h0
	lg.sol_garde = func(x: float, z: float) -> float:
		var w: Vector3 = xf0 * Vector3(x, 0.0, z)
		return relief.hauteur_ligne(w.x, w.z) - h0
	lg.tete_trace = func(z: float) -> float:
		var w: Vector3 = xf0 * Vector3(0.0, 0.0, z)
		return relief.couloirs.tete(lg.name, w.x, w.z) - h0 if relief.couloirs != null else NAN
	# pylônes : à leur place au sol (distance des données ramenée à la longueur
	# gare-à-gare des données), puis projetés sur la ligne posée. Avant, la
	# distance était mise à l'échelle de la ligne posée : quand une gare était
	# reportée (Fresse avancé de 24 m à l'intermédiaire, Bollin raccourci, le
	# téléphérique sur sa gare existante), chaque pylône glissait jusqu'à 24 m
	# de sa place, sur un terrain d'une autre altitude (retour d'utilisateur,
	# 25/10/2026 : « t'es sûr que le 13e pylône de Fresse, l'altitude est la bonne ? »)
	var Ld: float = float(D["profil"][D["profil"].size() - 1][0])
	var L0: float = (b0 - a0).length()
	var u0: Vector2 = (b0 - a0) / maxf(L0, 1.0)
	var places: PackedFloat32Array = distances_pylones(D, a, dirh, L)
	var py: Array = []
	# 4 galets au moins : télécabines et télésièges, sauf les fixes pour débutants ;
	# téléskis non concernés (retour d'utilisateur, 02/11/2026)
	var cle_l: String = String(D["cle"])
	var mini_galets: bool = cle_l.begins_with("tcd") or cle_l.begins_with("tsd") \
			or (cle_l.begins_with("tsf") and not cle_l in DonneesStation.table("TSF_DEBUTANTS"))
	var fines: Dictionary = {}
	var croisements_fins: Array = []
	for e_f in _geometrie_fin().get(cle_l, []):
		if (e_f as Dictionary).has("k"):
			fines[int(e_f["k"])] = float(e_f["h"])
		else:
			croisements_fins.append([float(e_f["croisement_d"]), float(e_f["h"])])
	for kp in range((D["pylones"] as Array).size()):
		var p: Dictionary = D["pylones"][kp]
		var q: Dictionary = p.duplicate()
		q["k"] = kp                     # (rang dans les données : géométrie précalculée)
		if fines.has(kp):
			q["h"] = float(fines[kp])
		if mini_galets:
			for sens in ["montee", "descente"]:
				if q.has(sens):
					q[sens] = PyloneRemontee.compo_mini(q[sens])
		_galets_cotes(cle_l, kp, q)
		# (compositions corrigées sur retour d'essai : voir COMPOS_IMPOSEES)
		var ci: Dictionary = DonneesStation.table("COMPOS_IMPOSEES").get(cle_l, {})
		if kp in (DonneesStation.table("RETOUR_SANS").get(cle_l, []) as Array):
			q["sans_retour"] = true
		if (DonneesStation.table("HAUTEURS_MIN").get(cle_l, {}) as Dictionary).has(kp):
			q["h_min"] = float(DonneesStation.table("HAUTEURS_MIN")[cle_l][kp])
		# pylône voisin d'un croisement sans pylône à deux étages (portée d'un téléphérique, d'un funitel ; compléments
		# « croisements.pylones ») : hauteur bornée (tenue comme un pylône de croisement — tête figée au premier calcul —,
		# le P12 de Planpraz retombait de 19,8 à 10,3 m, en compression)
		var hc: Dictionary = DonneesStation.table("HAUTEURS_CROISEMENT").get(cle_l, {})
		if hc.has(kp):
			q["h_min"] = float(hc[kp][0])
			q["h_max"] = float(hc[kp][1])
		if ci.has(kp):
			# ([[n, type]] pour les deux brins, ou {"montee": …, "descente": …})
			var cv: Variant = ci[kp]
			q.erase("compo_estimee")
			q["montee"] = ((cv as Dictionary)["montee"] if cv is Dictionary else cv as Array).duplicate(true)
			q["descente"] = ((cv as Dictionary)["descente"] if cv is Dictionary else cv as Array).duplicate(true)
		q["d"] = places[kp]
		py.append(q)
	for e_a in DonneesStation.table("PYLONES_AJOUTES").get(cle_l, []):
		var d_a: float = float(e_a["f"]) * L
		var i_a: int = 0
		while i_a < py.size() and float(py[i_a]["d"]) < d_a:
			i_a += 1
		var nv: Dictionary = {"d": d_a, "montee": [[4, "S"]], "descente": [[4, "S"]], "k": -1}
		if not py.is_empty() and (py[0] as Dictionary).has("x"):
			var d0: float = float(py[i_a - 1]["d"]) if i_a > 0 else 0.0
			var x0: float = float(py[i_a - 1]["x"]) if i_a > 0 else 0.0
			var d1: float = float(py[i_a]["d"]) if i_a < py.size() else L
			var x1: float = float(py[i_a]["x"]) if i_a < py.size() else 0.0
			nv["x"] = lerpf(x0, x1, clampf((d_a - d0) / maxf(d1 - d0, 0.01), 0.0, 1.0))
		if not bool(e_a.get("retour", true)):
			nv["sans_retour"] = true
		py.insert(i_a, nv)
	lg.pylones = py
	# hauteurs mesurées (traces GPS) : même projection que les pylônes
	var hm: PackedVector2Array = PackedVector2Array()
	for g in D.get("gps", []):
		var wg: Vector2 = a0 + u0 * float(g[0])
		var dg: float = (wg - a).dot(dirh)
		if dg > 0.0 and dg < L:
			hm.append(Vector2(dg, float(g[1])))
	lg.hauteurs_mesurees = hm
	lg.set_meta("h_croisements", croisements_fins if not croisements_fins.is_empty() else D.get("h_croisements", []))
	var ru: PackedFloat32Array = PackedFloat32Array()
	for dr in D.get("ruisseaux", []):
		var wr: Vector2 = a0 + u0 * (float(dr) * L0 / maxf(Ld, 1.0))
		var drl: float = (wr - a).dot(dirh)
		if drl > 0.0 and drl < L:
			ru.append(drl)
	lg.ruisseaux = ru
	lg.voie = float(D["voie"])
	lg.vitesse = float(D["vitesse"])
	lg.espacement = float(D["espacement"])
	lg.famille = String(D["famille"])
	lg.prendre_reglages(D)
	lg.sens_droite = bool(D["sens_droite"])
	lg.numeros_inverses = bool(D.get("numeros_inverses", false))
	lg.diametre_cable = float(D.get("diametre_cable", 47.0))
	lg.nom_ligne = String(D["nom"])
	lg.constructeur = String(D.get("constructeur", ""))
	lg.annee = int(str(D.get("annee", "0")))
	lg.station = String(D.get("station", ""))
	lg.balanciers_estimes = String(D.get("balanciers", "")) == "estimés"
	lg.quartier = String(D.get("quartier", ""))
	lg.altitude_aval = float(D.get("altitude_aval", 0.0))
	lg.debit = float(D.get("debit", 0.0))
	# télésiège à un seul câble par-dessus une crête : le sommet, à sa place au sol comme les pylônes
	if lg.fixe() and lg.reglages.has("crete"):
		var ws: Vector2 = a0 + u0 * (float(lg.reglages["crete"]) * L0 / maxf(Ld, 1.0))
		LigneRemontee.TelesiegeCrete.preparer(lg, (ws - a).dot(dirh), func(ds: float) -> float:
			var qs: Vector2 = a + dirh * ds
			return relief.hauteur_ligne(qs.x, qs.y) - h0)
	# repère : origine au sol de la gare aval, −Z local vers l'amont
	var fwd: Vector3 = Vector3(dirh.x, 0.0, dirh.y)
	lg.transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3(a.x, h0, a.y))
	lg.y_origine = h0
	lg.bouts_monde = [a, a + dirh * L]
	lg.avec_collisions = true
	lg.progressif = true
	if OS.has_feature("web"):
		lg.budget_ms = 2.5                # construction plus étalée sur iPad
	lg.set_process(false)
	add_child(lg)
	# construite plus tard, quand le skieur approche (_construire_proches)
	# construite sur un autre fil : portées et couche posées sur le contenu
	# avant son entrée dans la scène, sur ce fil-là (sur le fil principal, ces
	# milliers d'appels au rendu coûtaient 15 à 35 ms d'un bloc)
	lg.prepa_contenu = func(racine: Node) -> void:
		_portees(racine, lg)
		LigneRemontee.fusionner_pylones_loin(racine, PYLONES_JUSQUA)
		Cabin.tag_layer(racine, Cabin.LAYER_VOIE)
	lg.construite.connect(func() -> void:
		if lg.contenu_prepare:
			for c in lg.get_children():
				if c is MultiMeshInstance3D:           # (véhicules lointains, posés à la fin)
					Cabin.tag_layer(c, Cabin.LAYER_VOIE)
		else:
			_portees(lg, lg)
			LigneRemontee.fusionner_pylones_loin(lg, PYLONES_JUSQUA)
			Cabin.tag_layer(lg, Cabin.LAYER_VOIE)
		_en_cours = null)
	var m: Vector2 = (a + b) * 0.5
	lignes.append([lg, Vector3(m.x, relief.hauteur_sol(m.x, m.y), m.y)])


## Distances de visibilité : véhicules proches seulement, pylônes et câble loin.
## (`racine` : la ligne, ou le contenu en construction hors de la scène)
func _portees(racine: Node, lg: LigneRemontee = null) -> void:
	var file: Array = []
	_portees_amorce(racine, file)
	while not file.is_empty():
		_portee_noeud(file.pop_back(), file)
	if lg != null and relais_vehicules():
		for c in racine.get_children():
			if c is VehiculeRemontee:
				_relais_vehicule(c as VehiculeRemontee, lg)


## PC à puce intégrée : au-delà de RELAIS_DES, le véhicule allégé de la PWA (un maillage, un appel) à la place du
## véhicule complet (7 000 à 9 000 triangles, 20 à 29 appels). Relevé du 15/11/2026, quai du funi en puce
## intégrée simulée : une vingtaine de sièges du Bollin en gare, à 110-150 m, dessinés complets — le noyau ne
## remplace que les véhicules en ligne. Par les portées de visibilité, sans rien à suivre. Carte dédiée et PWA :
## rien ne change.
const RELAIS_DES: float = 80.0


static func relais_vehicules() -> bool:
	return PerfManager.type_gpu == "integre" and not OS.has_feature("web") and not LigneRemontee.lod_voulu_pwa() \
			and not "--sans-relais" in OS.get_cmdline_user_args()


func _relais_vehicule(v: VehiculeRemontee, lg: LigneRemontee) -> void:
	var cle: String = "%s|%s|%s|%s|%s" % [v.famille, v.livree, v.teinte, str(v.pince_a108), v.style_tph]
	var m: ArrayMesh = VehiculesLod.maillage(cle, "L1", not lg.sens_droite,
		v.h_susp_cabine - VehiculeRemontee.H_SUSP_CABINE if v.cabine else 0.0)
	if m == null or v.has_node("RelaisLod"):
		return
	for g0 in v.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = g0
		if g.visibility_range_end <= 0.0 or g.visibility_range_end > RELAIS_DES:
			g.visibility_range_end = RELAIS_DES
			g.visibility_range_end_margin = 4.0
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "RelaisLod"
	mi.mesh = m
	mi.set_meta("relais_lod", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = RELAIS_DES
	mi.visibility_range_begin_margin = 4.0
	mi.visibility_range_end = VEHICULES_JUSQUA
	mi.visibility_range_end_margin = VEHICULES_JUSQUA * 0.05
	v.add_child(mi)


func _portees_amorce(racine: Node, file: Array) -> void:
	for c in racine.get_children():
		# (véhicules lointains en MultiMesh : leur portée est gérée par le noyau,
		# instance par instance — mesurée d'ici, depuis la gare aval, une portée
		# les faisait disparaître à 250 m de la gare)
		if c is MultiMeshInstance3D and (String(c.name).begins_with("VehiculesLoin") or String(c.name).begins_with("VehiculesLod")):
			continue
		if String(c.name).begins_with("PyloneLod_"):
			continue
		var portee: float = VEHICULES_JUSQUA if c is VehiculeRemontee else PYLONES_JUSQUA
		if c.has_meta("lod_loin"):
			# (c'est la ligne qui l'échange contre le pylône allégé, à sa position : ici, juste une marge)
			portee = VehiculesLod.PYLONE_DES + 60.0
		# pneus, rails et portillons des gares : détails de près seulement
		# (les pylônes en treillis du 3S ne sont pas des PyloneRemontee : ils
		# disparaissaient à 250 m — retour d'utilisateur, 26/10/2026 : « le pylône
		# qui se matérialise 20 s avant d'y arriver »)
		# (pylônes fusionnés pour le loin, LigneRemontee.fusionner_pylones_loin : un maillage pour toute la
		# ligne, portée mesurée depuis son centre ; revus à 125-250 m à chaque changement de détail, seuls
		# les pylônes proches de ce centre restaient — P2 de l'Olympique visible, P1 et P3 jamais, retour
		# du 07/11/2026)
		if not (c is VehiculeRemontee or c is PyloneRemontee or c is PyloneTreillis) and not String(c.name).begins_with("Gare") \
				and String(c.name) != "Cable" and not (c is StaticBody3D) and not String(c.name).begins_with(LigneRemontee.PYLONES_LOIN) \
				and not c.has_meta("portee_loin"):
			portee = DETAILS_JUSQUA
		file.append([c, c, portee])


## Une pièce : sa portée, puis ses enfants dans la file.
func _portee_noeud(e: Array, file: Array) -> void:
	var c: Node = e[0]
	var n: Node = e[1]
	var pn: float = e[2]
	# pièces de détail des véhicules, plaques des pylônes : de près seulement
	if n.has_meta("detail") or n is Label3D:
		pn = minf(pn, DETAILS_JUSQUA)
	# pneus qui tournent : de près (au-delà, PneusFixes ; la marge couvre la longueur du lanceur)
	if c.has_meta("pneu_tourne"):
		pn = minf(pn, LigneRemontee.PNEUS_JUSQUA + 30.0)
	if c.has_meta("portee_max"):
		pn = minf(pn, float(c.get_meta("portee_max")))
	if n.has_meta("portillon_mobile"):
		pn = minf(pn, LigneRemontee.PORTILLONS_MOBILES + 8.0)
	# paires de galets des pylônes (un objet chacune, pour s'animer au
	# passage des pinces) : 7 800 objets visibles jusqu'à 3 km au pied
	# des pistes (relevés de l'iPad du 27/10/2026) — à 150 m un galet ne
	# se distingue plus
	if String(n.name).begins_with("Paire"):
		pn = minf(pn, GALETS_JUSQUA)
	# pylônes : au loin, le fût et la tête seulement — plaques, caillebotis,
	# massif et petites pièces de détail (1 850 objets pour 278 pylônes
	# jusqu'à 3 km, un par matériau)
	if c is PyloneRemontee and n is MeshInstance3D and (n as MeshInstance3D).mesh != null \
			and (n as MeshInstance3D).mesh.get_surface_count() > 0:
		var mt: Material = (n as MeshInstance3D).mesh.surface_get_material(0)
		if mt != null and PORTEES_PIECES_PYLONE.has(mt.resource_name):
			pn = minf(pn, float(PORTEES_PIECES_PYLONE[mt.resource_name]))
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).visibility_range_end = pn
		(n as GeometryInstance3D).visibility_range_end_margin = pn * 0.05
		if _sans_ombre(c, n):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in n.get_children():
		file.append([c, k, pn])


## Pièces dont l'ombre portée ne se voit pas (le soleil des ombres n'éclaire que la neige) : pneus et fourches des
## lanceurs, sous le toit des gares ; paires de galets ; pince, mâchoires et vantaux des véhicules, que la caisse
## ombrage déjà. Au sommet de la Tovière, 1 700 des 2 700 surfaces portant ombre dans les 600 m du soleil, chacune
## redessinée dans jusqu'à 4 tranches (audit du moteur, 16/11/2026).
const _PIECES_SANS_OMBRE: Array = ["Pince", "MachoireMobile", "VantailAvant", "VantailArriere", "Fourches", "PneusFixes"]


static func _sans_ombre(c: Node, n: Node) -> bool:
	if c.has_meta("pneu_tourne") or String(n.name).begins_with("Paire"):
		return true
	var p: Node = n
	for _i in range(3):
		if p == null:
			break
		var nom: String = String(p.name)
		for k in _PIECES_SANS_OMBRE:
			if nom.begins_with(k):
				return true
		p = p.get_parent()
	return false


## Monter ou descendre déplace le centre de gravité du véhicule.
func _charge_joueur(ab: Array, present: bool) -> void:
	if ab.size() < 3 or not is_instance_valid(ab[0]) or not ab[0].has_method("regler_charge"):
		return
	ab[0].regler_charge(int(ab[1]), int(ab[2]), ab.size() > 4 and bool(ab[4]), present)


func _ready() -> void:
	load("res://scripts/rangement_station.gd").poser(self)
	message.connect(_noter_message)
	if not OS.has_feature("web") and (PerfManager.cran_courant >= PerfManager.CRAN_MAX_PC or PerfManager.allege):
		set_portees_reduites(true)
	if OS.has_feature("web"):
		# (l'iPad se présente en Mac : on le reconnaît au tactile. WebGL y a lâché à 265 Mo, puis à 199 Mo
		# en secours 1, au Lac de Tignes, le 03/11/2026)
		var telephone: bool = bool(JavaScriptBridge.eval("/Mobile|Android/.test(navigator.userAgent)||(/Macintosh/.test(navigator.userAgent)&&navigator.maxTouchPoints>1)", true))
		# (sommets soudés et tampons 2D réduits, 03/11/2026 : base skieur ~50 Mo au lieu de 145 ; à budget
		# égal, on construisait davantage de lignes, donc davantage de tampons)
		_budget_tampons_mo = [100.0 if telephone else 300.0, 75.0 if telephone else 130.0, 60.0 if telephone else 90.0][clampi(PerfManager.secours_web, 0, 2)]
		if telephone and PerfManager.secours_web > 0:
			# (secours 2 : seule la ligne où l'on arrive ; perte à 160 Mo le 03/11/2026)
			_budget_proche = 250.0 if PerfManager.secours_web == 1 else 120.0
	if PerfManager.secours_web > 0:
		var fort: bool = PerfManager.secours_web >= 2 or _budget_proche < BUDGET_PROCHE
		CONSTRUIRE_JUSQUA = 500.0 if fort else 800.0
		DEMOLIR_AU_DELA = 900.0 if fort else 1400.0
		VEHICULES_JUSQUA = 200.0 if fort else 300.0
		DETAILS_JUSQUA = 80.0 if fort else 120.0
	# après les lignes (véhicules déjà déplacés), avant le skieur (priorité 100)
	process_priority = 50


## Construction à la demande : la ligne non construite la plus proche du
## skieur (à moins de CONSTRUIRE_JUSQUA m), une à la fois, par tranches.
var CONSTRUIRE_JUSQUA: float = 1200.0 if OS.has_feature("web") else 2000.0
## Au-delà, une ligne construite est démontée (mémoire) ; écart avec la
## distance de construction pour ne pas battre.
var DEMOLIR_AU_DELA: float = 2200.0 if OS.has_feature("web") else 3500.0
## PWA : plafond des tampons de la carte graphique. Sur téléphone Android, WebGL
## s'est perdu à 325 Mo (47 775 tampons) après 368 s (02/11/2026) ; en un même lieu,
## sans bouger, le total monte en 200 s jusqu'à 285 Mo puis ne bouge plus (mesure
## à 824×384) : c'est le nombre de lignes construites, pas une fuite.
var _budget_tampons_mo: float = 0.0
const BUDGET_PROCHE: float = 400.0
var _budget_proche: float = BUDGET_PROCHE
var _en_cours: LigneRemontee = null


const PREPARATION_PROCHE: float = 60.0


## Skieur tout près d'une ligne encore en construction : elle passe avant le reste, et il le sait.
func _presser_construction() -> void:
	if _en_cours == null or _en_cours.pret or not _en_cours.construction_cachee or skieur == null or not skieur.actif:
		return
	var d: float = _distance_ligne(_en_cours, skieur.global_position)
	if d < PREPARATION_PROCHE:
		_en_cours.budget_ms = maxf(_en_cours.budget_ms, 8.0)
		var t: int = Time.get_ticks_msec()
		if t - _t_message_preparation > 8000 and d < 25.0 and _pres_d_une_gare(_en_cours, skieur.global_position):
			_t_message_preparation = t
			var m: Node = get_parent()
			if m != null and m.get("commandes_skieur") != null:
				m.commandes_skieur.message("Remontée en préparation, encore un instant…", 4.0)


## (Un passant sous la ligne n'a pas à le savoir : seulement celui qui veut embarquer.)
func _pres_d_une_gare(lg: LigneRemontee, p: Vector3) -> bool:
	var a: Vector3 = lg.global_transform.origin
	var c: Vector3 = lg.global_transform * Vector3(0, 0, -lg.longueur_h())
	return Vector2(p.x - a.x, p.z - a.z).length() < 40.0 or Vector2(p.x - c.x, p.z - c.z).length() < 40.0


var _t_message_preparation: int = -100000


var _tour_construire: int = 0


## Lignes au repos repassées une à la fois, chacune toutes les 8 passes (2 s) : voir lointains_au_repos.
var _tour_repos: int = 0


func _repasse_repos(lg: LigneRemontee) -> bool:
	return (_tour_repos + int(lg.get_index())) % 8 == 0


func _construire_proches() -> void:
	_presser_construction()
	if _en_cours != null or skieur == null or not skieur.actif or _sous_terre:
		return
	# (recherche une image sur quatre : 66 lignes parcourues à chaque image, 0,07 à 0,14 ms, pour un départ de
	# construction avancé de 50 ms au plus ; relevé du 07/11/2026)
	_tour_construire = (_tour_construire + 1) % 4
	if _tour_construire != 0:
		return
	var p: Vector3 = skieur.global_position
	var best: LigneRemontee = null
	var d_best: float = INF
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if lg.pret or lg.get_meta("lancee", false):
			continue
		# distance au TRACÉ (aval–amont), pas au milieu moins la demi-longueur :
		# celle-ci faisait passer les longues lignes voisines avant le petit
		# téléski au pied duquel on est (Slalom, Snow Park : pas construits
		# en 120 s, banc du 24/10/2026)
		var xf: Transform3D = lg.global_transform
		var a: Vector3 = xf.origin
		var b: Vector3 = xf * Vector3(0, 0, -lg.longueur_h())
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		var d: float = q.distance_to(Vector2(p.x, p.z))
		# (tronçons jumelés : l'un ne tourne pas sans l'autre, construits ensemble ; l'embarquement est en bas)
		# (lignes à plusieurs tronçons : toute la chaîne, le tronçon du haut est loin quand on embarque en bas — Olympe)
		if lg.jumele() and (_a_cuit(lg) or lg.continu):
			for jm in lg.chaine():
				d = minf(d, _distance_ligne(jm, p))
		if not forcees.is_empty() and forcees.has(String(lg.name)):
			d = 0.0
		if d < _construire_jusqua(lg) and d < d_best:
			d_best = d
			best = lg
	if best != null and _budget_tampons_mo > 0.0 \
			and Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0 > _budget_tampons_mo:
		# budget atteint : on ne construit plus que la ligne où l'on arrive,
		# en démontant d'abord la plus lointaine
		if d_best > _budget_proche or not _poubelle.is_empty() or _faire_place(p, d_best):
			return
	if best != null:
		_en_cours = best
		best.set_meta("lancee", true)
		best.construction_cachee = _a_cuit(best)
		best.construire()


## Écran de chargement de l'entrée à ski : lignes encore à construire (celle en cours comprise) à moins de `rayon` m
## de p. Leur première image à l'écran gelait l'iPad 0,4 à 1,3 s chacune (relevés de la PWA du 08/12/2026 : Lanches,
## Tichot, Tufs l'une après l'autre au pied du Perce-Neige) : on les laisse se poser derrière l'écran.
func lignes_a_construire_pres(p: Vector3, rayon: float) -> Array:
	var r: Array = []
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if lg.pret or (lg.get_meta("lancee", false) and lg != _en_cours):
			continue
		if _distance_ligne(lg, p) < minf(rayon, _construire_jusqua(lg)):
			r.append(lg)
	return r


## Démonte la ligne construite la plus lointaine, à 200 m au moins au-delà de
## d_min ; faux s'il n'y en a pas (la ligne proche passe alors quand même).
func _faire_place(p: Vector3, d_min: float) -> bool:
	var loin: LigneRemontee = null
	var d_loin: float = d_min + 200.0
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if not lg.pret or lg == _en_cours or (not a_bord.is_empty() and (a_bord[0] == lg or a_bord[0] in lg.chaine())):
			continue
		var d: float = _distance_ligne(lg, p)
		for jm in lg.voisines():
			d = minf(d, _distance_ligne(jm, p))
		if d > d_loin:
			d_loin = d
			loin = lg
	if loin == null:
		return false
	loin.demolir(_poubelle)
	loin.set_meta("lancee", false)
	return true


var _poubelle: Array = []


## Lignes démontées : leurs nœuds libérés par paquets, 1,5 ms par image au plus.
func _vider_poubelle() -> void:
	var t0: int = Time.get_ticks_usec()
	while not _poubelle.is_empty() and Time.get_ticks_usec() - t0 < 1500:
		# (sans type : un nœud déjà libéré avec son parent ferait une erreur dès l'affectation)
		var n: Variant = _poubelle.pop_back()
		if is_instance_valid(n):
			(n as Node).free()


# --- lignes cuites : vues de loin sans nœud --------------------------------------
## De loin, le fichier écrit par cuisson_ligne.gd (LigneCuite) ; de près, la ligne construite, seule à
## porter le jeu : collisions, embarquement, portes. Une ligne cuite reste « non construite » pour tout
## le reste. Sans fichier, ou sans --cuit : les seuils habituels.
const CUIT_PROCHE: float = 450.0
const CUIT_DEMOLIR: float = 650.0
## PWA : la mémoire compte, une ligne construite libère sa version cuite, reprise avant la démolition
## (rechargée au-delà de CUIT_RECHARGER, encore cachée tant que la ligne construite est là).
const CUIT_LIBERER: float = 500.0
const CUIT_RECHARGER: float = 560.0
static var dossier_cuites: String = "user://cuites"
var _cuit_actif: bool = "--cuit" in OS.get_cmdline_user_args() or OS.has_feature("web")
var _cuit_http: HTTPRequest = null
var _cuit_attente: bool = false
var _fichiers_cuits: Dictionary = {}
var _cuites: Dictionary = {}                # clé → LigneCuite posée
var _cuit_tache: int = -1
var _cuit_en_cours: LigneCuite = null
var _cuit_ligne: LigneRemontee = null
var _cuit_scenario: RID
var _t_cuit: float = 0.0
var _t_cuit_veh: float = 0.0
var _t_cuit_dist: float = 0.0
var _cuit_sous_terre: bool = false
var _cuit_tour: int = 0
const CUITES_LOIN_PAR_TIC: int = 3


var _communs_faits: bool = false


func _preparer_communs() -> void:
	_communs_faits = true
	var t0: int = Time.get_ticks_usec()
	var n: int = LigneCuite.preparer_communs(dossier_cuites, OS.has_feature("web"))
	print("[Cuites] %d matériaux préparés en %.1f ms" % [n, (Time.get_ticks_usec() - t0) / 1000.0])


func _a_cuit(lg: LigneRemontee) -> bool:
	if not _cuit_actif:
		return false
	var nom: String = String(lg.name)
	if OS.has_feature("web"):
		return _fichiers_cuits.get(nom, true)     # (sur le serveur ; faux dès qu'un téléchargement échoue)
	if not _fichiers_cuits.has(nom):
		_fichiers_cuits[nom] = FileAccess.file_exists(LigneCuite.chemin(dossier_cuites, nom, OS.has_feature("web")))
	return _fichiers_cuits[nom]


func _construire_jusqua(lg: LigneRemontee) -> float:
	return minf(CUIT_PROCHE, CONSTRUIRE_JUSQUA) if _a_cuit(lg) else CONSTRUIRE_JUSQUA


func _demolir_au_dela(lg: LigneRemontee) -> float:
	return minf(CUIT_DEMOLIR, DEMOLIR_AU_DELA) if _a_cuit(lg) else DEMOLIR_AU_DELA


func _point_cuit() -> Variant:
	if skieur != null and skieur.actif:
		return skieur.global_position
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam.global_position if cam != null else null


## Une pose à la fois, sur un fil de travail ; montrées tant que la ligne construite n'est pas prête.
func _gerer_cuites(delta: float) -> void:
	if not _cuit_actif:
		return
	if not _communs_faits:
		_preparer_communs()
	if _cuit_tache >= 0 and WorkerThreadPool.is_task_completed(_cuit_tache):
		WorkerThreadPool.wait_for_task_completion(_cuit_tache)
		_cuit_tache = -1
		if _cuit_en_cours != null and _cuit_en_cours.cle != "":
			_cuites[_cuit_en_cours.cle] = _cuit_en_cours
		_cuit_en_cours = null
	var pv: Variant = _point_cuit()
	if pv == null:
		return
	var p: Vector3 = pv
	_t_cuit_veh += delta
	var bouge: bool = _t_cuit_veh >= 0.066
	var dt_veh: float = _t_cuit_veh
	if bouge:
		_t_cuit_veh = 0.0
	var montrer_tout: bool = not _sous_terre
	# (de loin, les véhicules s'arrêtaient net au-delà de la portée, cabines du 3S figées vues du télésiège
	# voisin, retour d'utilisateur, 05/11/2026) : quelques lignes lointaines à la fois, chacune rattrape son temps
	var loin_restant: int = CUITES_LOIN_PAR_TIC
	for e in lignes:
		var lg: LigneRemontee = e[0]
		var nom: String = String(lg.name)
		if not _cuites.has(nom):
			continue
		var lc: LigneCuite = _cuites[nom]
		lc.montrer(montrer_tout and not lg.pret)
		# (fermée : rien ne bouge, et rien sur le câble si tout est au garage)
		var ferme: bool = lg.rangement != null and lg.rangement.au_repos()
		lc.vehicules(not (ferme and lg.rangement.tout_au_garage()))
		if ferme:
			lc.retard = 0.0
			continue
		if bouge and montrer_tout and not lg.pret:
			if _distance_ligne(lg, p) < VEHICULES_JUSQUA + 50.0:
				lc.avancer(dt_veh + lc.retard)
				lc.retard = 0.0
			else:
				lc.retard += dt_veh
	if bouge and montrer_tout:
		var n_lignes: int = lignes.size()
		for _k in range(n_lignes):
			if loin_restant <= 0:
				break
			_cuit_tour = (_cuit_tour + 1) % n_lignes
			var lg2: LigneRemontee = lignes[_cuit_tour][0]
			var lc2: LigneCuite = _cuites.get(String(lg2.name))
			if lc2 != null and lc2.retard > 0.0 and not lg2.pret:
				lc2.avancer(lc2.retard)
				lc2.retard = 0.0
				loin_restant -= 1
	_t_cuit_dist -= delta
	if _t_cuit_dist > 0.0:
		return
	_t_cuit_dist = 0.25
	if _cuit_tache >= 0 or _cuit_attente:
		return
	var web: bool = OS.has_feature("web")
	var best: LigneRemontee = null
	var d_best: float = INF
	for e in lignes:
		var lg: LigneRemontee = e[0]
		var nom: String = String(lg.name)
		if not _a_cuit(lg):
			continue
		var d: float = _distance_ligne(lg, p)
		if _cuites.has(nom):
			if d > DEMOLIR_AU_DELA or (web and lg.pret and d < CUIT_LIBERER):
				(_cuites[nom] as LigneCuite).liberer()
				_cuites.erase(nom)
		elif d < CONSTRUIRE_JUSQUA and d < d_best and (not web or not lg.pret or d > CUIT_RECHARGER):
			d_best = d
			best = lg
	if best != null:
		_cuit_en_cours = LigneCuite.new()
		_cuit_ligne = best
		_cuit_scenario = get_world_3d().scenario
		_cuit_en_cours.preparer_chemin(LigneCuite.chemin(dossier_cuites, String(best.name), OS.has_feature("web")))
		if OS.has_feature("web"):
			_telecharger_cuite(String(best.name))
		elif LigneRemontee._fil_possible():
			FilPrincipal.brancher()
			_cuit_tache = WorkerThreadPool.add_task(_poser_cuite, false, "ligne cuite")
		else:
			# (PWA sans fils : d'un bloc sur le fil principal, une ligne à la fois, 25 + 22 ms à Tovière sous
			# WebKit. Bancs sans écran aussi : leur rendu factice ne crée pas de maillages depuis un autre fil)
			_cuit_en_cours.charger(_cuit_scenario, false)
			if _cuit_en_cours.cle != "":
				_cuites[_cuit_en_cours.cle] = _cuit_en_cours
			_cuit_en_cours = null


## PWA : le fichier vient du serveur, une ligne à la fois, à la version près ; si ça échoue (hors
## ligne, fichier absent) la ligne reprend les seuils de construction habituels.
func _telecharger_cuite(nom: String) -> void:
	if _cuit_http == null:
		_cuit_http = HTTPRequest.new()
		add_child(_cuit_http)
		_cuit_http.request_completed.connect(_cuite_recue)
	var base: String = str(JavaScriptBridge.eval("new URL('cuites/',location.href).href", true))
	_cuit_attente = true
	if _cuit_http.request("%s%s.web.cuit?v=%s" % [base, nom, PNConstants.VERSION_APP]) != OK:
		_cuit_attente = false
		_fichiers_cuits[nom] = false
		_cuit_en_cours = null


func _cuite_recue(resultat: int, code: int, _entetes: PackedStringArray, corps: PackedByteArray) -> void:
	_cuit_attente = false
	var lc: LigneCuite = _cuit_en_cours
	_cuit_en_cours = null
	if lc == null or _cuit_ligne == null:
		return
	var nom: String = String(_cuit_ligne.name)
	if resultat != HTTPRequest.RESULT_SUCCESS or code != 200 or not lc.lire_octets(corps):
		_fichiers_cuits[nom] = false
		return
	lc.poser(get_world_3d().scenario, false)
	if lc.cle != "":
		_cuites[lc.cle] = lc


func _poser_cuite() -> void:
	_cuit_en_cours.charger(_cuit_scenario, true)


func _exit_tree() -> void:
	if _cuit_tache >= 0:
		if _cuit_en_cours != null:
			_cuit_en_cours.abandon = true        # (le fil n'attend plus les images : il finit d'un trait)
		LigneRemontee.attendre_fil(_cuit_tache)
		_cuit_tache = -1
		if _cuit_en_cours != null and _cuit_en_cours.cle != "":
			_cuites[_cuit_en_cours.cle] = _cuit_en_cours
		_cuit_en_cours = null
	for k in _cuites:
		(_cuites[k] as LigneCuite).liberer()
	_cuites.clear()
	VehiculeRemontee.vider_modeles()
	(load("res://scripts/chaine_anti_retour.gd") as GDScript).call("vider")
	LigneRemontee._tires_maillages = []
	MeshMerge.vider_partages()
	RemonteeKit.vider_primitives()


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("remontees_domaine", t0_prof)
	else:
		_process_corps(delta)


func _process_corps(delta: float) -> void:
	if not pret:
		return
	_suivre_cran()
	_gerer_cuites(delta)
	_revoir_portees()
	_avancer_visibilite()
	_vider_poubelle()
	_construire_proches()
	_embarquement()
	_t_lod -= delta
	if _t_lod > 0.0:
		return
	_t_lod = 0.25
	_tour_repos += 1
	# distance au skieur quand il est là (sa caméra le suit), sinon à la caméra
	var p: Vector3
	if skieur != null and skieur.actif:
		p = skieur.global_position
	else:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null:
			return
		p = cam.global_position
	# sous terre (trajet en funiculaire, galerie) : rien des remontées n'est
	# visible — tout est caché et figé (le défilement du tunnel n'était pas
	# fluide sur la PWA, retour d'utilisateur, 24/10/2026)
	# (sous le relief ET sous le terrain posé par un édifice : ni une salle creusée sous un piton rapporté, ni un sommet
	# rapporté plus haut que le relief ne cachent les lignes)
	_sous_terre = relief != null and p.y < minf(relief.hauteur_sol(p.x, p.z), relief.hauteur_relief(p.x, p.z)) - 6.0 and a_bord.is_empty() and not relief.dans_salle(p) \
		and not (Funival.actif != null and is_instance_valid(Funival.actif) and Funival.actif.skieur_dedans(skieur.global_position))
	if _sous_terre:
		# (sauf le funiculaire dont on est dans le souterrain — tunnel, salle, quais : il continue de tourner et reste
		# dessiné ; gelé lui aussi, un piéton sorti de la caisse dans le tunnel arrêtait la rame pour toujours,
		# bench_funival_3d du 17/12/2026 : « arrivé en haut » jamais atteint)
		var garde: Node = null
		for e in lignes:
			if e[0] is Funival and (e[0] as Funival).souterrain(p):
				garde = e[0]
		if _lignes_montrees:
			_montrer_lignes(false, p, garde)
			for e in lignes:
				if e[0] != garde:
					(e[0] as LigneRemontee).set_process(false)
		if garde != null and (garde as LigneRemontee).roule and not garde.is_processing():
			garde.set_process(true)
			(garde as Node3D).visible = true
		return
	if not _lignes_montrees:
		_montrer_lignes(true, p)
	# niveau de détail par ligne, selon la distance à la LIGNE (segment
	# gare aval – gare amont) : véhicules invisibles au-delà de
	# VEHICULES_JUSQUA → ligne figée ; au-delà de 300 m, une image sur
	# trois ; la ligne où l'on est assis, toujours à pleine cadence
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if lg.pret and lg != _en_cours and (a_bord.is_empty() or (a_bord[0] != lg and not (a_bord[0] in lg.chaine()))) \
				and not (lg is Funival and (lg as Funival).skieur_dedans(skieur.global_position)) \
				and _distance_ligne(lg, p) > _demolir_au_dela(lg) \
				and lg.chaine().all(func(jm: LigneRemontee) -> bool: return jm == lg or _distance_ligne(jm, p) > _demolir_au_dela(jm)):
			lg.demolir(_poubelle)
			lg.set_meta("lancee", false)
			continue
		if not lg.roule:
			continue
		var d: float = _distance_ligne(lg, p)
		var a_bord_ici: bool = (not a_bord.is_empty() and a_bord[0] == lg) or (lg is Funival and (lg as Funival).skieur_dedans(skieur.global_position))
		# tronçons jumelés : ils tournent ensemble, au même pas (sinon les
		# sièges qui passent de l'un à l'autre se décalent)
		# (une ligne n'attend que le tronçon du dessous, sur lequel elle se cale : sinon, sur trois tronçons, le bas
		# attendait le milieu qui attendait le haut)
		var vs: Array = lg.voisines()
		if lg.continu:
			vs = [lg.lien(true)] if lg.lien(true) != null else []
		if lg.jumele() and vs.all(func(jm: LigneRemontee) -> bool: return jm.roule):
			# (au même pas que toute la chaîne : la plus proche des lignes qui tournent)
			for jm in (lg.chaine() if lg.continu else vs):
				if jm != lg and (jm as LigneRemontee).roule:
					d = minf(d, _distance_ligne(jm, p))
					a_bord_ici = a_bord_ici or (not a_bord.is_empty() and a_bord[0] == jm)
			if lg.lien(true) != null and not lg._synchro:
				lg.synchroniser()
		elif not vs.is_empty():
			lg.set_process(false)          # il attend son jumeau
			# (au repos comme les autres : ses véhicules restaient dessinés, figés)
			if not lg.get_meta("au_repos", false) or _repasse_repos(lg):
				lg.lointains_au_repos()
				lg.set_meta("au_repos", true)
			continue
		# (ligne à version cuite : ni figée ni sans véhicules entre la portée et sa démolition, où la version
		# cuite ne les remplace pas ; cabines du 3S figées vues du télésiège voisin, 05/11/2026)
		var jusqua: float = VEHICULES_JUSQUA
		if _a_cuit(lg):
			jusqua = maxf(jusqua, _demolir_au_dela(lg) + 50.0)
			lg._vehicules_jusqua = jusqua
		var actif: bool = a_bord_ici or d < jusqua + 50.0
		# (aussi une ligne jamais avancée depuis sa construction : ses véhicules, posés au départ, restaient dessinés
		# et figés sur la PWA — LigneRemontee.lointains_au_repos)
		if not actif and (lg.is_processing() or not lg.get_meta("au_repos", false)):
			lg.lointains_au_repos()
			lg.set_meta("au_repos", true)
		elif not actif and _repasse_repos(lg):
			# (repassée toutes les 2 s : un nœud remontré après la mise au repos — fin de construction, set_lointains,
			# jumelage — restait dessiné et figé, sièges de Bollin au PC une partie sur deux, bench_vehicules_lointains
			# avec le noyau ; rien à faire, et presque rien à payer, s'ils sont tous cachés)
			lg.lointains_au_repos()
		elif actif:
			lg.set_meta("au_repos", false)
		lg.set_process(actif)
		# (téléphériques : deux cabines seulement, et des portées de plus d'un kilomètre qui se voient de loin — mis à
		# jour une image sur 2 ou 4, leurs câbles fléchis sous la cabine avançaient par saccades : « les câbles
		# oscillent encore pour les TPH », retour d'utilisateur du 18/11/2026)
		lg.pas_lod = 1 if (a_bord_ici or lg.vaetvient() or d < 150.0 * _f_lod) else (2 if d < 300.0 * _f_lod else 4)
		lg.details_visibles = d < DETAILS_JUSQUA + 50.0
		lg.collisions_actives = a_bord_ici or d < 120.0
		lg.point_vue = lg.global_transform.affine_inverse() * p
		# (à bord aussi, depuis le 28/12/2026 : la ligne prise gardait tous ses véhicules en nœuds complets jusqu'à l'autre
		# bout — 51 cabines posées, animées et dessinées pièce par pièce — au lieu du MultiMesh des lointains, le même
		# que pour une ligne vue de la piste ; va-et-vient et funiculaire : deux véhicules, comme avant)
		lg.vue_active = not a_bord_ici or not (lg.vaetvient() or lg is Funival)


## Distance horizontale de p à l'axe de la ligne (segment entre les nez).
## Bancs (bench_reseau) : lignes tenues construites et actives où que soit le skieur (vide en jeu : aucun coût).
static var forcees: PackedStringArray = PackedStringArray()


func _distance_ligne(lg: LigneRemontee, p: Vector3) -> float:
	if not forcees.is_empty() and forcees.has(String(lg.name)):
		return 0.0
	var xf: Transform3D = lg.global_transform
	var a: Vector3 = xf.origin
	var b: Vector3 = xf * Vector3(0, 0, -lg.longueur_h())
	var ab: Vector2 = Vector2(b.x - a.x, b.z - a.z)
	var ap: Vector2 = Vector2(p.x - a.x, p.z - a.z)
	var t: float = clampf(ap.dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
	return (ap - ab * t).length()


# --- monter à bord d'un télésiège -----------------------------------------------------

## Le siège arrivant par derrière « ramasse » le skieur qui attend à la ligne
## d'arrêt : il s'assoit tout seul, se laisse emporter, et se lève à la
## gare d'arrivée. Dans une cabine on entre à pied, portes ouvertes, et
## l'on est assis d'office sur la banquette face à l'amont, porté par la
## cabine comme sur un siège : en physique, le skieur passait au travers du
## plancher dès que la cabine quittait la gare (retour d'utilisateur, 22/10/2026).
## Piques (retour d'utilisateur, 25/10/2026) : forfait validé sous le portique,
## dépose depuis la carte (pas de pique pour ce qu'on n'a pas choisi), siège ou
## cabine qui part sans lui.
var _t: float = 0.0
var _valide: Dictionary = {}       # id de la ligne → instant du passage sous le portique
var _t_depose: float = -1000.0     # dernier saut de position (dépose depuis la carte)
var _p_prec: Vector3 = Vector3.INF
var _guet: Array = []              # [ligne, véhicule] qui peut partir sans lui
var _gares: Dictionary = {}        # id de la ligne → [repère, bout aval, bout amont] (monde)

## Au-delà, ni embarquement ni portique : les lignes loin de leurs gares ne sont plus parcourues, véhicule par
## véhicule, à chaque image (rd.embarquement : 0,06 à 0,14 ms par image pour les 66 lignes). Les gares, lanceurs
## et portiques tiennent largement dans 250 m des bouts de la ligne.
const PORTEE_GARES: float = 250.0


## Lignes dont une gare peut être à moins de PORTEE_GARES du skieur : relevées à PORTEE_GARES + 40 m, et
## refaites dès qu'il s'est écarté de 40 m du point du relevé (ou chaque seconde). Même filtre que
## _pres_des_gares sur les 66 lignes à chaque image, deux fois (embarquement, portiques), à 0,1 à 0,15 ms
## par image (relevé du 07/11/2026).
var _l_gares: Array = []
var _p_gares: Vector3 = Vector3.INF
var _t_gares: float = -1000.0
const ECART_GARES: float = 40.0


func _lignes_gares(p: Vector3) -> Array:
	if p.distance_squared_to(_p_gares) > ECART_GARES * ECART_GARES or _t - _t_gares > 1.0:
		_p_gares = p
		_t_gares = _t
		_l_gares = []
		for e in lignes:
			if _pres_des_gares(e[0], p, PORTEE_GARES + ECART_GARES):
				_l_gares.append(e[0])
	return _l_gares


func _pres_des_gares(lg: LigneRemontee, p: Vector3, portee: float = PORTEE_GARES) -> bool:
	var id: int = lg.get_instance_id()
	var g: Transform3D = lg.global_transform
	var c: Array = _gares.get(id, [])
	if c.is_empty() or c[0] != g:
		# (bouts de la ligne, gares au-delà : point_embarquement lit des tableaux encore vides sur un
		# téléphérique en construction, hors limites — le pack de mesure en mourait)
		c = [g, g * Vector3.ZERO, g * Vector3(0, 0, -lg.longueur_h())]
		_gares[id] = c
	# distance EN PLAN : les bouts sont pris à l'altitude de l'origine (gare aval) ; en 3D, la gare amont d'une
	# ligne de plus de 250 m de dénivelé n'était jamais « proche » (3S : pas d'embarquement à la descente,
	# retour d'utilisateur du 08/11/2026)
	var a: Vector3 = c[1]
	var b: Vector3 = c[2]
	var r2: float = portee * portee
	if lg.d_crete > 0.0:
		var s: Vector3 = g * Vector3(0, 0, -lg.d_crete)
		if Vector2(p.x - s.x, p.z - s.z).length_squared() < r2:
			return true
	return Vector2(p.x - a.x, p.z - a.z).length_squared() < r2 or Vector2(p.x - b.x, p.z - b.z).length_squared() < r2
var _t_loupe: float = -1000.0
var _etat_bord: String = "marche"
var _arret_guet: bool = false        # ligne passée à l'arrêt : pique quand elle est immobile


## Vitesse de la ligne (m/s) : câble, ou cabine d'un téléphérique / funiculaire.
static func vitesse_ligne(lg: LigneRemontee) -> float:
	if lg is Telepherique:
		return (lg as Telepherique)._v
	return maxf(lg.vitesse_reelle, 0.0)


## Remontées qui se prennent dans les deux sens : pas de pique « à la descente »
## (retour d'utilisateur, 25/10/2026).


static func _evt_exploitation(evt: String) -> bool:
	return evt.begins_with("PANNE_") or evt in ["REPRISE", "SECOURS", "REMISE", "DEPANNAGE", "REFUS", "STOP_REPRISE"]


func _piquer(evt: String, lg: LigneRemontee) -> void:
	if not is_instance_valid(lg) or _muet:
		return
	if evt == "DESCENTE" and String(lg.name) in DonneesStation.table("DEUX_SENS"):
		return
	# pannes et exploitation (pique de la ligne suivie) : seulement si l'on est concerné — à bord, ou dans sa gare
	# ou sa file (40 m) ; la ligne suivie est la plus proche à 400 m, et ses arrêts piquaient le skieur qui passait
	# à côté (retour d'utilisateur du 24/11/2026)
	if _evt_exploitation(evt):
		var concerne: bool = not a_bord.is_empty() and a_bord[0] == lg
		if not concerne and skieur != null:
			concerne = _pres_des_gares(lg, skieur.global_position, 40.0)
		if not concerne:
			return
	# resquille : la file d'attente proteste (« whouuu »)
	if evt == "FRAUDE" and sons != null:
		sons._coup(lg, "file_huees")
	pique.emit(evt, lg)


func _depose_recente() -> bool:
	return _t - _t_depose < 120.0


func _portiques(lg: LigneRemontee) -> Array:
	var l: Array = lg.get_meta("portiques", [])
	for n in l:
		if not is_instance_valid(n):
			l = []
			break
	if l.is_empty() and float(lg.get_meta("t_portiques", -10.0)) < _t - 5.0:
		lg.set_meta("t_portiques", _t)
		l = lg.find_children("Portique", "Node3D", true, false)
		lg.set_meta("portiques", l)
	return l


## Fraude : l'embarquement a un portique et il n'est pas passé dessous.
func _fraude(lg: LigneRemontee, aval: bool) -> bool:
	if _depose_recente() or _t - float(_valide.get(lg.get_instance_id(), -1000.0)) < 90.0:
		return false
	var q: Vector3 = lg.global_transform * lg.point_embarquement(aval)
	for n in _portiques(lg):
		if (n as Node3D).global_position.distance_to(q) < 25.0:
			return true
	return false


func _surveiller_approche(p: Vector3) -> void:
	if _p_prec != Vector3.INF and p.distance_to(_p_prec) > 8.0:
		_t_depose = _t
	_p_prec = p
	for lg0 in _lignes_gares(p):
		var lg: LigneRemontee = lg0
		if not lg.pret or not lg.is_processing() or not _pres_des_gares(lg, p):
			continue
		for n in _portiques(lg):
			var c: Vector3 = (n as Node3D).global_position
			if Vector2(p.x - c.x, p.z - c.z).length() < 1.8 and absf(p.y - c.y) < 3.0:
				_valide[lg.get_instance_id()] = _t
	# siège ou cabine guetté : parti sans lui
	if not _guet.is_empty():
		var lg: LigneRemontee = _guet[0]
		if not is_instance_valid(lg) or not lg.pret or int(_guet[1]) >= lg.nombre_vehicules():
			_guet = []
		elif lg.famille.begins_with("cabine") or lg.tricable() or lg.vaetvient():
			var v: VehiculeRemontee = lg.vehicule(_guet[1])
			if v.global_position.distance_to(p) > 8.0:
				_guet = []
			elif lg.zone_vehicule(_guet[1]) == "ligne":
				_loupe(lg)
		elif lg.vehicule_a_embarquer(_guet[2]) != int(_guet[1]):
			var q: Vector3 = lg.global_transform * lg.point_embarquement(_guet[2])
			if p.distance_to(q) < 2.5:
				_loupe(lg)
			_guet = []


func _loupe(lg: LigneRemontee) -> void:
	_guet = []
	if _t - _t_loupe > 25.0 and lg.regime() > 0.3:
		_t_loupe = _t
		_piquer("LOUPE", lg)


func _embarquement() -> void:
	if skieur == null or not skieur.actif:
		return
	_t += get_process_delta_time()
	_annoncer_pulse()
	if a_bord.is_empty():
		ensemble_id = -1
	else:
		_quittee = [a_bord[0], _t]
	if a_bord.is_empty() and (sur_toit or _toit_h > 0.0):
		sur_toit = false
		_toit_h = 0.0
	if a_bord.is_empty() and _attente_tk == null:
		_surveiller_approche(skieur.global_position)
	else:
		_p_prec = skieur.global_position
	if not a_bord.is_empty():
		_suivre_siege()
		return
	if _attente_tk != null:
		if _rejoindre_compagnon(skieur.global_position):
			return
		_attendre_perche()
		return
	_surveiller_reste_cabine()
	_surveiller_sortie_cabine()
	if not a_bord.is_empty():
		return
	_repos = maxf(0.0, _repos - get_process_delta_time())
	var p: Vector3 = skieur.global_position
	if _debout_sur_siege(p):
		return
	if _repos > 0.0:
		return
	if _rejoindre_compagnon(p):
		return
	var depose: LigneRemontee = _ligne_deposee(p)
	for lg0 in _lignes_gares(p):
		var lg: LigneRemontee = lg0
		if not lg.pret or not lg.is_processing() or not _pres_des_gares(lg, p):
			continue
		if depose != null and lg != depose and not (lg in depose.chaine()):
			continue
		# (Funival : on y marche librement, porté par le véhicule comme dans le Perce-Neige — pas de place assignée)
		if lg is Funival:
			continue
		if lg.rangement != null and lg.rangement.refuse(p):
			continue
		if lg.teleski():
			if _prendre_perche(lg, p):
				return
			continue
		if lg.famille.begins_with("cabine"):
			if _entrer_cabine(lg, p):
				return
			continue
		for aval in [true, false]:
			var q: Vector3 = lg.global_transform * lg.point_embarquement(aval)
			if p.distance_to(q) > 6.0:
				continue
			var cands: Array = lg.vehicules_a_embarquer(aval)
			if cands.is_empty():
				continue
			if p.distance_to(q) < 2.5 and (_guet.is_empty() or _guet[0] != lg):
				_guet = [lg, int(cands[0]), aval]
			# (fenêtre élargie : elle peut contenir deux sièges, chacun est essayé)
			for i in cands:
				if _essayer_siege(lg, int(i), aval, p):
					return


## Marche pulsée expliquée (retour d'utilisateur du 11/12/2026 : « marche pulsée incompréhensible ») : le principe
## ne change pas (tout le câble s'arrête quand un train de cabines est en gare), mais la ligne d'état dit pourquoi
## et quand ça repart — à bord, arrêté en ligne ou en gare de départ ; à pied, sur le quai ou à 40 m d'une gare
## (à 20 m près en hauteur) : départ dans N s, ou prochain train à quai dans N s (durée du dernier trajet mesurée,
## LigneRemontee.pulse_prochain_arret). Choix le plus sobre : rien en marche à bord, aucune autre fenêtre ; le texte
## ne change qu'une fois par seconde et laisse 3 s aux autres messages.
var _pulse_msg: String = ""
var _t_pulse_msg: float = 0.0
var _t_autre_msg: float = -1000.0
var _emet_pulse: bool = false
const PORTEE_PULSE: float = 40.0


func _noter_message(_t_txt: String) -> void:
	if not _emet_pulse:
		_t_autre_msg = _t


func _annoncer_pulse() -> void:
	if _t < _t_pulse_msg:
		return
	_t_pulse_msg = _t + 0.25
	var txt: String = texte_pulse()
	if txt == _pulse_msg or (txt != "" and _t - _t_autre_msg < 3.0):
		return
	_pulse_msg = txt
	if txt != "":
		_emet_pulse = true
		message.emit(txt)
		_emet_pulse = false


## Texte de la ligne d'état pour la marche pulsée ("" : rien à dire).
func texte_pulse() -> String:
	var lg: LigneRemontee = null
	var p: Vector3 = skieur.global_position
	if not a_bord.is_empty():
		if a_bord.size() > 5 or not is_instance_valid(a_bord[0]) or not (a_bord[0] as LigneRemontee).pulsee():
			return ""
		lg = a_bord[0]
		if lg.navette():
			return LigneRemontee.FunitelMarche.texte(lg, int(a_bord[1]))
		var r: float = lg.pulse_reprise()
		if r <= 0.0 or int(a_bord[1]) >= lg.nombre_vehicules():
			return ""
		var zn: String = lg.zone_vehicule(a_bord[1])
		if zn == "ligne":
			return "Marche pulsée : arrêt en ligne, un autre train de cabines est en gare — reprise dans %d s" % ceili(r)
		if (zn == "gare_aval") == bool(a_bord[3]):
			return "Marche pulsée : départ dans %d s" % ceili(r)
		return ""
	for lg0 in _lignes_gares(p):
		var l2: LigneRemontee = lg0
		if l2.pret and l2.pulsee() and _pres_des_gares(l2, p, PORTEE_PULSE):
			for aval in [true, false]:
				var y_quai: float = (l2.global_transform * Vector3(0, l2.terrain(0.0 if aval else l2.longueur_h()), -(0.0 if aval else l2.longueur_h()))).y
				if absf(p.y - y_quai) < 20.0:
					lg = l2
			if lg != null:
				break
	if lg == null:
		return ""
	if lg.navette():
		return LigneRemontee.FunitelMarche.texte(lg, -1)
	var r2: float = lg.pulse_reprise()
	if r2 > 0.0 and lg.pulse_attend_joueur():
		# (arrêt prolongé pour un joueur sur le quai : le vrai délai, il partait « dans 1 s » pendant 40 s)
		return "Marche pulsée : train de cabines à quai, il attend qu'on monte — départ au plus tard dans %d s" % ceili(r2)
	if r2 > 0.0:
		return "Marche pulsée : train de cabines à quai, départ dans %d s" % ceili(r2)
	var n: float = lg.pulse_prochain_arret()
	if n >= 0.0:
		return "Marche pulsée : prochain train à quai dans %d s" % ceili(n)
	return ""


## Toit des téléphériques : trappe au plafond (x, z de la cabine), hauteur du plancher au dessus du toit.
const TRAPPE: Vector2 = Vector2(-0.5, -1.6)
const H_TOIT_TPH: float = 2.64
var sur_toit: bool = false
var _toit_h: float = 0.0


## Le skieur est à bord d'un téléphérique (pas du Funival) : il peut monter sur le toit.
func toit_possible() -> bool:
	return not a_bord.is_empty() and a_bord.size() <= 5 and is_instance_valid(a_bord[0]) \
		and (a_bord[0] as LigneRemontee).vaetvient() and not (a_bord[0] is Funival)


## TOIT : monter sur le toit de la cabine, ou redescendre.
func basculer_toit() -> void:
	if not toit_possible():
		return
	if skieur.assis:
		skieur.lever()
	sur_toit = not sur_toit
	message.emit("Trappe ouverte : on monte sur le toit" if sur_toit else "Retour dans la cabine")
	_piquer("TOIT" if sur_toit else "TOIT_RETOUR", a_bord[0])


## Mode réseau (ReseauClient.compagnons) : joueurs à bord de la ligne → [[véhicule, décalage en travers], …].
static var compagnons: Callable = Callable()
const R_COMPAGNON: float = 30.0          # m (demandes des 02 et 03/12/2026)
## Mode réseau (ReseauClient.autres_joueurs) : [[position, ligne où il est à bord ou ""], …], états récents.
static var autres_joueurs: Callable = Callable()


## Deux joueurs près de la même gare montent ensemble (demandes des 02 et 03/12/2026) : quand l'autre vient de prendre un
## siège, une cabine (télécabine, 3S, téléphérique) ou un archet biplace encore au départ, à moins de R_COMPAGNON de nous
## (tout le quai pour les cabines : R_CABINE), on prend place avec lui. Véhicule complet ou parti : chacun prend le
## suivant. Funival : on y entre librement à pied. Perche à une place : chacun la sienne.
const R_CABINE: float = 64.0
## Retour d'utilisateur du 07/12/2026 (deux tablettes) : « à l'arrivée, une fois sorti, on a été rembarqué de force et
## ensuite impossible de descendre de la cabine. Pareil pour un télésiège en arrivant en haut ». Le compagnon encore
## vu à bord en gare d'arrivée (un peu en retard chez nous, ou dans le véhicule voisin) nous reprenait avec lui.
## Monter ensemble ne vaut qu'AU DÉPART : pas sur la ligne qu'on vient de quitter, pas avec quelqu'un à bord depuis
## longtemps (il arrive, il ne part pas).
const REPIT_QUITTEE_S: float = 90.0
const AGE_DEPART_S: float = 45.0
var _quittee: Array = []                 # [ligne, instant] : la dernière où l'on était à bord
## Identifiant du joueur dont on a rejoint le véhicule (-1 : personne) — publié, pour être dessinés dans le même.
var ensemble_id: int = -1
const V_REJOINDRE: float = 6.0           # m/s : plus vite, on ne fait que passer


func _rejoindre_compagnon(p: Vector3) -> bool:
	if not compagnons.is_valid() or Vector2(skieur.velocity.x, skieur.velocity.z).length() > V_REJOINDRE:
		return false
	for lg0 in _lignes_gares(p):
		var lg: LigneRemontee = lg0
		if not lg.pret or not lg.is_processing() or lg is Funival or not _pres_des_gares(lg, p):
			continue
		if not _quittee.is_empty() and _t - float(_quittee[1]) < REPIT_QUITTEE_S and is_instance_valid(_quittee[0]) \
				and (_quittee[0] == lg or lg in (_quittee[0] as LigneRemontee).voisines()):
			continue
		for e in compagnons.call(lg):
			var i: int = int(e[0])
			if e.size() > 4 and not lg.vaetvient() and float(e[4]) > AGE_DEPART_S:
				continue
			if i < 0 or i >= lg.nombre_vehicules() or not lg.vehicule_a_jour(i):
				continue
			var v: VehiculeRemontee = lg.vehicule(i)
			if v.cabine:
				if _rejoindre_cabine(lg, i, v, p):
					ensemble_id = int(e[3]) if e.size() > 3 else -1
					return true
				continue
			var pv: Vector3 = v.global_position
			if Vector2(pv.x - p.x, pv.z - p.z).length() > R_COMPAGNON:
				continue
			for aval in [true, false]:
				if lg.teleski() and not aval:
					continue
				var q: Vector3 = lg.global_transform * lg.point_embarquement(aval)
				if Vector2(q.x - p.x, q.z - p.z).length() > R_COMPAGNON or Vector2(q.x - pv.x, q.z - pv.z).length() > R_COMPAGNON:
					continue
				if absf(q.y - p.y) > 8.0 or not lg.teleski() and not lg.embarquement_ouvert(aval):
					continue
				if lg.teleski():
					if VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 1, ""])[1] < 2 or _places_prises(lg, i).size() >= 2 or not skieur.chausse:
						continue
					_attente_tk = null
					_prendre_archet(lg, i)
					ensemble_id = int(e[3]) if e.size() > 3 else -1
					return true
				var k: int = _place_libre(_places_prises(lg, i), v.places)
				if k < 0:
					continue
				_asseoir_siege(lg, i, k, aval)
				ensemble_id = int(e[3]) if e.size() > 3 else -1
				message.emit("Ensemble — %s" % lg.nom_ligne)
				return true
	return false


## La cabine `i` d'un compagnon est encore au départ, portes ouvertes ou sur le quai, et on est sur ce quai : on y entre.
func _rejoindre_cabine(lg: LigneRemontee, i: int, v: VehiculeRemontee, p: Vector3) -> bool:
	var zn: String = lg.zone_vehicule(i)
	if zn == "ligne" or (not _sortie_cabine.is_empty() and _sortie_cabine[0] == lg and int(_sortie_cabine[1]) == i) \
			or (not _reste_cabine.is_empty() and _reste_cabine[0] == lg and int(_reste_cabine[1]) == i):
		return false
	var pv: Vector3 = v.global_position
	if Vector2(pv.x - p.x, pv.z - p.z).length() > (R_COMPAGNON if not lg.tricable() else R_CABINE) \
			or absf(p.y - v.to_global(v.place_assise(0)).y) > 4.0:
		return false
	var aval: bool = zn == "gare_aval"
	if lg.vaetvient():
		if not (lg as Telepherique).portes_ouvertes():
			return false
	else:
		# (moitié arrivée : on y descend ; au départ, jusqu'à la sortie de la gare)
		var z: Array = lg.zone(float(lg._vehicules[i][1]))
		if not lg.embarquement_ouvert(aval) or float(z[1]) < float(z[2]) * 0.5:
			return false
	var k: int = _place_libre(_places_prises(lg, i), v.places_banquette() if not lg.tricable() else 6)
	if k < 0:
		return false
	_asseoir_cabine(lg, i, k, zn, not lg.monte_en_gare(i, zn))
	message.emit("Ensemble — %s" % lg.nom_ligne)
	return true


## Place libre la plus proche d'un compagnon (-1 : complet).
static func _place_libre(prises: Array, n: int) -> int:
	var kp: int = int(prises[0]) if not prises.is_empty() else 0
	for d in range(0 if prises.is_empty() else 1, n):
		for sg in [1, -1]:
			var k: int = kp + d * int(sg)
			if k >= 0 and k < n and not k in prises:
				return k
	return -1


## Places prises par les autres joueurs du véhicule i (d'après leur décalage, en travers ; en long au téléphérique).
func _places_prises(lg: LigneRemontee, i: int) -> Array:
	var out: Array = []
	if not compagnons.is_valid():
		return out
	var v: VehiculeRemontee = lg.vehicule(i)
	for e in compagnons.call(lg):
		if int(e[0]) != i:
			continue
		var x: float = float(e[1])
		if lg.teleski():
			out.append(1 if x > 0.0 else 0)
		elif lg.vaetvient():
			out.append(clampi(int(round(float(e[2]) if e.size() > 2 else 0.0)) + 2, 0, 4))
		elif v.cabine:
			out.append(clampi(int(round(x / 0.45 + 2.5)), 0, 5) if lg.tricable() else v.place_cabine(x))
		else:
			out.append(clampi(int(floor((x + (0.50 * v.places + 0.20) * 0.5 - 0.10) / 0.50)), 0, v.places - 1))
	return out


## Archet biplace `i` pris avec un compagnon déjà dessus : l'autre place.
func _prendre_archet(lg: LigneRemontee, i: int) -> void:
	_perche_demandee = false
	lg.annuler_lancer()
	a_bord = [lg, i, _choisir_place_perche(lg, i), true, false, "perche"]
	skieur.embarque = true
	_perche_lat = 0.0
	lg.perche_joueur = i
	_etat_bord = lg.etat
	_perche_x = RECUL_PERCHE
	_perche_prise = true
	_perche_u = 2.0             # (archet déjà tendu par le compagnon)
	_suivre_perche()
	message.emit("Ensemble — %s" % lg.nom_ligne)


## Touche REJOINDRE (RejoindreJoueur, demande d'utilisateur du 16/12/2026) : à bord de la ligne `lg`, avec le joueur
## `id` qui y est (ReseauClient.compagnons_a_bord : son véhicule chez nous) — sa place libre, sinon le véhicule suivant ;
## au téléski, la perche suivante, ou la place libre de son archet biplace. Nom de la ligne, ou "" si impossible.
var _muet: bool = false                  # (pas de pique pendant un saut de REJOINDRE)


func rejoindre_a_bord(lg: LigneRemontee, id: int) -> String:
	if skieur == null or lg == null or not lg.pret or lg._vehicules.is_empty() or not compagnons.is_valid():
		return ""
	var iv: int = -1
	for e in compagnons.call(lg):
		if e.size() > 3 and int(e[3]) == id:
			iv = int(e[0])
	if iv < 0 or iv >= lg.nombre_vehicules():
		return ""
	_muet = true
	quitter()
	skieur.support = null
	skieur.embarque = false
	_t_depose = _t                       # (comme une dépose depuis la carte : ni fraude ni piéton)
	var monte: bool = _brin_montant(lg, iv)
	var j: int = iv
	if lg.teleski():
		if VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 1, ""])[1] < 2 or _places_prises(lg, iv).size() >= 2:
			j = _vehicule_suivant(lg, iv)
		if j < 0:
			_muet = false
			return ""
		if not skieur.chausse:
			skieur.basculer_ski(true)
		_attente_tk = null
		_prendre_archet(lg, j)
	else:
		var v: VehiculeRemontee = lg.vehicule(iv)
		var cab: bool = v.cabine or lg.vaetvient()
		var n: int = (5 if lg.vaetvient() else (6 if lg.tricable() else v.places_banquette())) if cab else v.places
		var k: int = _place_libre(_places_prises(lg, iv), n)
		if k < 0:
			# complet : le suivant (un va-et-vient n'en a pas : debout, dans la foule)
			j = iv if lg.vaetvient() else _vehicule_suivant(lg, iv)
			k = 0 if j != iv else n / 2
		if j < 0:
			_muet = false
			return ""
		if cab:
			var zn: String = lg.zone_vehicule(j)
			_asseoir_cabine(lg, j, k, zn, not monte)
			a_bord[3] = monte
		else:
			if not skieur.chausse:
				skieur.basculer_ski(true)
			_asseoir_siege(lg, j, k, monte)
	ensemble_id = id if j == iv else -1
	_muet = false
	return lg.nom_ligne


## Le véhicule i est-il sur le brin montant (de la gare aval à la gare amont) ?
func _brin_montant(lg: LigneRemontee, i: int) -> bool:
	var zn: String = lg.zone_vehicule(i)
	if zn != "ligne":
		return lg.monte_en_gare(i, zn)
	if lg is Telepherique:
		# (_sens : +1, la cabine 0 monte ; la 1 descend alors)
		return (lg as Telepherique)._sens * (1.0 if i == 0 else -1.0) > 0.0
	if lg.navette():
		return LigneRemontee.FunitelMarche.monte(lg, i)
	var s: float = fposmod(float(lg._vehicules[i][1]), maxf(lg.longueur_boucle, 1.0))
	for z in lg._zones:
		if String(z[2]) == "gare_amont":
			return s < float(z[0])
	return true


## Véhicule qui suit le véhicule i sur la boucle (juste derrière lui), -1 sans.
func _vehicule_suivant(lg: LigneRemontee, i: int) -> int:
	if lg.vaetvient() or lg.longueur_boucle <= 0.0:
		return -1
	var si: float = float(lg._vehicules[i][1])
	var best: int = -1
	var dmin: float = INF
	for j in range(lg._vehicules.size()):
		var d: float = fposmod(si - float(lg._vehicules[j][1]), lg.longueur_boucle)
		if j != i and d > 0.5 and d < dmin and lg.vehicule_a_jour(j):
			dmin = d
			best = j
	return best


## Le skieur est-il à la place du siège `i` qui arrive ? Si oui, il s'assoit.
## Siège arrivé sous le skieur pendant le répit (posé là par « Aller à » à l'instant où il passait) : il le portait DEBOUT
## jusqu'en haut, jamais assis (Chalet de Bellecôte après les Adrets, banc du 27/12/2026). On l'assied dès la gare aval.
func _debout_sur_siege(p: Vector3) -> bool:
	var corps: Node3D = skieur.support
	var pousse: bool = false
	if corps == null and _repos > 0.0:
		corps = _siege_qui_pousse()
		pousse = corps != null
	if corps == null or not is_instance_valid(corps) or not (corps.get_parent() is LigneRemontee):
		return false
	var lg: LigneRemontee = corps.get_parent()
	if pousse and lg == _ligne_deposee(p):
		return false
	if lg.teleski() or lg.famille.begins_with("cabine") or not lg.pret or not lg.embarquement_ouvert(true):
		return false
	for i in lg.vehicules_a_embarquer(true):
		if corps.name != "Corps_%d" % int(i) or not lg.vehicule_a_jour(int(i)):
			continue
		var v: VehiculeRemontee = lg.vehicule(int(i))
		var loc: Vector3 = v.global_transform.affine_inverse() * p
		var x: float = loc.x
		if pousse and (absf(x) > 0.25 * v.places + 0.25 or absf(loc.z - v.place_assise(0).z) > 1.3 or absf(loc.y - v.place_assise(0).y) > 1.2):
			continue
		_repos = 0.0
		_asseoir_siege(lg, int(i), clampi(floori((x + 0.25 * v.places) / 0.50), 0, v.places - 1), true)
		return true
	return false


## Corps de siège que le skieur touche de face (null : aucun). Pendant le répit, le siège qui arrivait dans son dos le
## poussait devant lui hors de la gare, jusqu'à 28 m, sans jamais l'asseoir (Lauberhorn, banc du 28/12/2026).
func _siege_qui_pousse() -> Node3D:
	for i in range(skieur.get_slide_collision_count()):
		var c: Object = skieur.get_slide_collision(i).get_collider()
		if c is Node3D and (c as Node).get_parent() is LigneRemontee and String((c as Node).name).begins_with("Corps_"):
			return c
	return null


func _essayer_siege(lg: LigneRemontee, i: int, aval: bool, p: Vector3) -> bool:
	if not lg.vehicule_a_jour(i):
		return false
	var v: VehiculeRemontee = lg.vehicule(i)
	var loc: Vector3 = v.global_transform.affine_inverse() * p
	var place0: Vector3 = v.place_assise(0)
	var W: float = 0.50 * v.places + 0.20
	# le siège arrive par derrière : le skieur est devant l'assise
	if absf(loc.x) < W * 0.5 + 0.15 and loc.z > place0.z - 0.6 and loc.z < place0.z + 0.35 \
			and absf(loc.y - place0.y) < 1.2:
		var k: int = clampi(int(floor((absf(loc.x) * signf(loc.x) + W * 0.5 - 0.10) / 0.50)), 0, v.places - 1)
		_asseoir_siege(lg, i, k, aval)
		return true
	return false


## Assis à la place `k` du siège `i`.
func _asseoir_siege(lg: LigneRemontee, i: int, k: int, aval: bool) -> void:
	var v: VehiculeRemontee = lg.vehicule(i)
	# le télésiège se prend chaussé (retour d'utilisateur, 23/10/2026) :
	# à pied, on chausse au portillon
	var evt: String = "FRAUDE" if _fraude(lg, aval) else ""
	if not skieur.chausse:
		skieur.basculer_ski(true)
		if evt == "" and not _depose_recente():
			evt = "PIETON"
	if evt == "" and not aval and lg.d_crete <= 0.0:        # (crête : la gare amont est au bas de l'autre versant)
		evt = "RESTE" if not _arrivee_siege.is_empty() and _arrivee_siege[0] == lg \
				and _t - float(_arrivee_siege[1]) < 90.0 else "DESCENTE"
	_guet = []
	a_bord = [lg, i, k, aval, false]
	_etat_bord = lg.etat
	skieur.support = null
	skieur.embarque = true
	skieur.asseoir(_cap(v), true, v.pose_assise(), v.xf_assise(), v.xf_assise() * v.skis_assis())
	_suivre_siege()
	var dest: String = lg.jumelee.nom_ligne if (aval and lg.role == "bas" and lg.traverse(i)) else lg.nom_ligne
	message.emit("Assis — %s" % dest)
	if evt != "":
		_piquer(evt, lg)


## Pylône dont l'échelle est à portée de main (demande d'utilisateur, 03/11/2026), sinon null.
## Pylônes tubulaires (PyloneRemontee) et en treillis (PyloneTreillis : 3S, téléphériques), même contrat.
## Appelée à chaque image (bouton GRIMPER) : les lignes dont on est loin sont écartées sur leur repère, sans
## parcourir leurs pylônes ni rien allouer.
## Croisements (pylône à deux étages : un pylône de chaque ligne au même endroit) : l'échelle qui monte le plus haut
## (retour d'essai PC du 29/11/2026 : « sur les pylônes à deux étages, on ne peut pas grimper jusqu'en haut » — la
## première trouvée, souvent celle de l'étage bas, l'emportait).
func echelle_proche(p: Vector3) -> Node3D:
	var meilleur: Node3D = null
	var y_meilleur: float = -INF
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if not lg.pret:
			continue
		var lp: Vector3 = lg.global_transform.affine_inverse() * p
		if lp.z > 60.0 or -lp.z > lg.longueur_h() + 60.0 or absf(lp.x) > 60.0:
			continue
		for q in lg._pyl:
			var py: PyloneRemontee = q[0]
			if py.a_echelle and _echelle_a_portee(p, py.echelle_a_hauteur(p.y), 1.8):
				var yh: float = (py.global_transform * py.echelle_haut).y
				if yh > y_meilleur:
					meilleur = py
					y_meilleur = yh
		for py2 in lg._pyl_treillis:
			var pt: PyloneTreillis = py2
			if is_instance_valid(pt) and pt.a_echelle and _echelle_a_portee(p, pt.echelle_a_hauteur(p.y), PyloneTreillis.RAYON_ECHELLE):
				var yh2: float = (pt.global_transform * pt.echelle_haut).y
				if yh2 > y_meilleur:
					meilleur = pt
					y_meilleur = yh2
	return meilleur


static func _echelle_a_portee(p: Vector3, b: Vector3, rayon: float) -> bool:
	return Vector2(p.x - b.x, p.z - b.z).length() < rayon and absf(p.y - b.y) < 4.0


## Remontée « courante » pour le poste de commande : celle où l'on est
## assis, sinon celle dont une gare est la plus proche, à moins de 400 m.
## Funival où se trouve le skieur (dans une rame, ou sous terre dans sa voie et ses gares) : on y monte à pied,
## la rame le porte, sans passer par `a_bord` (retour d'utilisateur du 12/11/2026 : « dedans, tu ne m'affiches
## pas le bon poste de conduite, tu gardes la vitesse à 0 »).
## Ligne par son nom de nœud (commandes du pupitre du PC).
func ligne_par_id(id: String) -> LigneRemontee:
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if is_instance_valid(lg) and String(lg.name) == id:
			return lg
	return null


func funival_ou(p: Vector3, dans_rame_seulement: bool = false) -> LigneRemontee:
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if lg is Funival and lg.pret:
			var fu: Funival = lg
			if fu.skieur_dedans(p) or (not dans_rame_seulement and fu.souterrain(p)):
				return lg
	return null


## Remontée et véhicule où se trouve le skieur (assis, debout dans sa cabine, ou dans le Funival) : [ligne, indice]
## (indice −1 : tout le Funival), sinon []. Sert aux commandes du véhicule (phares, éclairage, klaxon : celles du
## véhicule où l'on est, pas celles du Perce-Neige, demande d'utilisateur du 24/11/2026).
func vehicule_du_skieur() -> Array:
	if not a_bord.is_empty():
		return [a_bord[0], int(a_bord[1])]
	for t in [_reste_cabine, _sortie_cabine]:
		if not (t as Array).is_empty() and is_instance_valid((t as Array)[0]):
			return [(t as Array)[0], int((t as Array)[1])]
	var fu: Funival = Funival.actif if Funival.actif != null and is_instance_valid(Funival.actif) else null
	if skieur != null and fu != null and fu.skieur_dedans(skieur.global_position):
		return [fu, -1]
	return []


func ligne_courante(p: Vector3) -> LigneRemontee:
	if not a_bord.is_empty():
		return a_bord[0]
	var fu: LigneRemontee = funival_ou(p)
	if fu != null:
		return fu
	var best: LigneRemontee = null
	var dm: float = 400.0
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if not lg.pret:
			continue
		var xf: Transform3D = lg.global_transform
		for d in [0.0, lg.longueur_h()]:
			# (Funival : gares au niveau de la voie, sous le relief)
			var g: Vector3 = xf * Vector3(0, (lg as Funival).y_voie(d) if lg is Funival else lg.terrain(d), -d)
			var dd: float = g.distance_to(p)
			if dd < dm:
				dm = dd
				best = lg
	return best


## Remontées dont une gare est à moins de `rayon` m, de la plus proche à la plus lointaine.
func lignes_proches(p: Vector3, rayon: float = 150.0) -> Array:
	var l: Array = []
	for e in lignes:
		var lg: LigneRemontee = e[0]
		if not lg.pret:
			continue
		var dd: float = INF
		for d in [0.0, lg.longueur_h()]:
			dd = minf(dd, (lg.global_transform * Vector3(0, (lg as Funival).y_voie(d) if lg is Funival else lg.terrain(d), -d)).distance_to(p))
		if dd < rayon:
			l.append([dd, lg])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return l.map(func(x: Array) -> LigneRemontee: return x[1])


## Resté dans la cabine au-delà de la gare : assis pour le retour, avec le commentaire de rigueur.
func _surveiller_reste_cabine() -> void:
	if _reste_cabine.is_empty():
		return
	var lg: LigneRemontee = _reste_cabine[0]
	if not is_instance_valid(lg) or not lg.pret:
		_lacher_reste_cabine()
		return
	var i: int = _reste_cabine[1]
	var v: VehiculeRemontee = lg.vehicule(i)
	# tant qu'il ne bouge pas, il suit la cabine (rien ne le portait : elle partait sans
	# lui, ou le poussait sur le quai) ; au premier pas, il est libre de sortir
	# (clavier ou joystick : sur iPad, le joystick n'était pas vu et le skieur restait prisonnier de la cabine)
	if skieur._clavier() != Vector2.ZERO or skieur.entree.length() > 0.12:
		_sortie_cabine = [lg, i, _reste_cabine[2]]
		_reste_cabine = []
		skieur.embarque = false
		return
	var xf: Transform3D = v.global_transform
	if _reste_cabine.size() < 4:
		_reste_cabine.append(xf.affine_inverse() * skieur.global_position)
		skieur.embarque = true
	var loc: Vector3 = _reste_cabine[3]
	# (sortie de gare d'abord : à l'intermédiaire, la cabine sortie est déjà reposée sur le brin de retour de son
	# tronçon — la suivre jetait le skieur à 61 m, banc du 11/12/2026, Jardin Alpin ; le relais le pose dans celle
	# du tronçon voisin, au même endroit)
	if lg.zone_vehicule(i) != "ligne":
		# (le véhicule peut être reposé une image avant que sa zone change : on ne le suit pas à l'autre bout de la gare —
		# 62 m pendant une image, Olympe 2 → 3, banc du 28/12/2026)
		var p: Vector3 = xf * loc
		if p.distance_to(skieur.global_position) < 15.0:
			skieur.global_position = p
		return
	var aval: bool = _reste_cabine[2]
	_reste_cabine = []
	_rasseoir_reste(lg, i, aval, loc)


## Encore dans la cabine quand elle quitte la gare : assis pour le retour, avec le commentaire de rigueur.
func _rasseoir_reste(lg: LigneRemontee, i: int, aval: bool, loc: Vector3) -> void:
	var v: VehiculeRemontee = lg.vehicule(i)
	var k: int = clampi(int(round(loc.x / 0.40 + 2.5)), 0, 5) if lg.tricable() else v.place_cabine(loc.x)
	if lg.vaetvient():
		k = clampi(int(round(loc.z / 1.0)) + 2, 0, 4)
	_sortie_cabine = []
	_guet = []
	_etat_bord = lg.etat
	v.porte_skis(false)
	a_bord = [lg, i, k, aval, not aval]
	skieur.support = null
	skieur.embarque = true
	if not (lg.vaetvient() or v.debout()):
		skieur.asseoir(_cap(v, not aval), true, v.pose_assise(), v.xf_assise())
	else:
		skieur.velocity = Vector3.ZERO
	skieur._skis.visible = false
	_suivre_siege()
	_piquer("RESTE", lg)


func _surveiller_sortie_cabine() -> void:
	if _sortie_cabine.is_empty():
		return
	var lg: LigneRemontee = _sortie_cabine[0]
	if not is_instance_valid(lg) or not lg.pret:
		_sortie_cabine = []
		return
	var i: int = _sortie_cabine[1]
	var v: VehiculeRemontee = lg.vehicule(i)
	var loc: Vector3 = v.global_transform.affine_inverse() * skieur.global_position
	var lim: Vector2 = lg.demi_interieur()
	var y_pl: float = v.place_assise(0).y
	if absf(loc.x) > lim.x + 0.3 or absf(loc.z) > lim.y + 0.3 or loc.y < y_pl - 1.0 or loc.y > y_pl + 2.0:
		_sortie_cabine = []          # sorti
		return
	if lg.zone_vehicule(i) == "ligne":
		_rasseoir_reste(lg, i, bool(_sortie_cabine[2]), loc)


func _cap(v: Node3D, avant: bool = false) -> float:
	var f: Vector3 = -v.global_transform.basis.z
	return atan2(-f.x, -f.z) + (PI if avant else 0.0)


## Skieur entré dans une cabine en gare : assis sur la banquette d'où l'on
## regarde vers l'amont, à la place la plus proche.
func _entrer_cabine(lg: LigneRemontee, p: Vector3) -> bool:
	# (avec le noyau : les cabines en gare de sa dernière étape, dans le même ordre — les autres sont en ligne, ou à
	# plus de 250 m ; zone_vehicule pour chaque cabine, à chaque image : 0,1 ms à Tovière, relevé du 07/11/2026)
	var ids: Variant = range(lg.nombre_vehicules())
	if lg._noyau != null and lg._noyau_valide() and not lg.jumele():
		ids = lg._noyau.en_gare()
	for i in ids:
		var zn: String = lg.zone_vehicule(i)
		if zn == "ligne" or not lg.vehicule_a_jour(i):
			continue
		if (not _sortie_cabine.is_empty() and _sortie_cabine[0] == lg and int(_sortie_cabine[1]) == i) \
				or (not _reste_cabine.is_empty() and _reste_cabine[0] == lg and int(_reste_cabine[1]) == i):
			continue          # (la cabine qu'il quitte : rassis seulement quand elle sort de la gare, pas à quai)
		# (resté immobile à l'intermédiaire : la cabine jumelle du tronçon voisin, qui prendra le relais, arrive au même
		# endroit avant que la sienne sorte — assis dedans trop tôt, il repartait en descente ; banc du 12/12/2026,
		# Jardin Alpin, tronçons 2 → 3)
		if not _reste_cabine.is_empty() and is_instance_valid(_reste_cabine[0]) and _reste_cabine[0] != lg \
				and lg in (_reste_cabine[0] as LigneRemontee).chaine():
			continue
		# (téléphérique portes fermées : on n'y entre pas à travers la paroi — comme _rejoindre_cabine ; relevé au banc
		# Blauherd–Rothorn du 13/12/2026)
		if lg.vaetvient() and lg is Telepherique and not (lg as Telepherique).portes_ouvertes():
			continue
		# (toutes les cabines, 28/12/2026 : poussé contre une cabine de 10 places aux portes fermées, il s'y retrouvait assis)
		if not lg.vaetvient() and lg.portes_fermees(i):
			continue
		var v: VehiculeRemontee = lg.vehicule(i)
		var loc: Vector3 = v.global_transform.affine_inverse() * p
		v.choisir_niveau(loc.y)            # (cabine à deux niveaux : le niveau où il marche)
		var y_pl: float = v.place_assise(0).y
		var lim: Vector2 = lg.demi_interieur()
		# (marche pulsée : on monte dans le train arrêté à quai, pas dans une cabine qui traverse la gare)
		if lg.pulsee() and lg.vitesse_reelle > 0.0 or lg.navette() and LigneRemontee.FunitelMarche.porte(lg) < 0.5:
			continue
		if absf(loc.x) > lim.x or absf(loc.z) > lim.y or loc.y < y_pl - 0.4 or loc.y > y_pl + 1.6:
			if _guet.is_empty() and Vector2(loc.x, loc.z).length() < maxf(lim.x, lim.y) + 2.5 \
					and absf(loc.y - y_pl) < 2.0 and lg.regime() > 0.3:
				_guet = [lg, i, zn == "gare_aval"]
			continue
		# la cabine roule vers son −Z : en montant (gare aval), la banquette
		# arrière regarde l'amont ; en descendant, la banquette avant
		var avant: bool = not lg.monte_en_gare(i, zn)
		var k: int = clampi(int(round(loc.x / 0.40 + 2.5)), 0, 5) if lg.tricable() else v.place_cabine(loc.x)
		if lg.vaetvient():
			k = clampi(int(round(loc.z / 1.0)) + 2, 0, 4)
		elif v.debout():
			k = clampi(int(round(loc.x / 0.45)) + 2, 0, 4)
		_asseoir_cabine(lg, i, k, zn, avant)
		return true
	return false


## Assis à la place `k` de la cabine `i` (en gare `zn`), banquette avant ou arrière.
func _asseoir_cabine(lg: LigneRemontee, i: int, k: int, zn: String, avant: bool) -> void:
	var v: VehiculeRemontee = lg.vehicule(i)
	# on monte en cabine à pied : chaussé, on déchausse et les skis vont
	# au porte-skis, sur les vantaux des portes (retour d'utilisateur, 23/10/2026)
	# (télécabine moderne : déjà déchaussé au pied du quai, skis à la main — GareTcdModerne.Garde)
	var skis: bool = skieur.chausse or skieur.has_meta("skis_main") and LigneRemontee.GareTcdModerne.quai_releve(lg)
	if skieur.has_meta("skis_main"):
		skieur.remove_meta("skis_main")
	_guet = []
	_etat_bord = lg.etat
	# (à l'intermédiaire, le véhicule qui traverse garde son sens : LigneRemontee.monte_en_gare)
	var monte: bool = lg.monte_en_gare(i, zn)
	var evt: String = "CHAUSSE" if skis else ("DESCENTE" if not monte and not lg.vaetvient() else "")
	if not _reste_cabine.is_empty() and _reste_cabine[0] == lg and _reste_cabine[1] == i:
		evt = "RESTE"
	_reste_cabine = []
	if skieur.chausse:
		skieur.basculer_ski()
	v.porte_skis(skis)
	_skis_cabine = skis
	a_bord = [lg, i, k, monte, avant]
	_inter_embarque = [lg, i] if lg.traverse(i) and lg._lie_zone(zn) else []
	_bord_cle = ""                     # (à sa place, pas au bout de la cabine du trajet d'avant)
	_n_pulse = 0
	_pulse_pique = false
	skieur.support = null
	skieur.embarque = true
	if not (lg.vaetvient() or v.debout()):
		skieur.asseoir(_cap(v, avant), true, v.pose_assise(), v.xf_assise())
	else:
		skieur.velocity = Vector3.ZERO          # debout, à la barre
	skieur._skis.visible = false        # skis au porte-skis, ou à ses pieds
	_suivre_siege()
	message.emit((("Skis à la main — debout — %s" if skis else "Debout — %s") if v.debout()
			else ("Skis au porte-skis — assis — %s" if skis else "Assis — %s")) % lg.nom_ligne)
	if evt != "":
		_piquer(evt, lg)


## Ressortir d'une cabine avant son départ (demande d'utilisateur du 22/12/2026) : assis dans une cabine à quai (télécabine,
## 3S, funitel, téléphérique), tant que ses portes ne se ferment pas, la touche E (bouton SORTIR) relève le skieur et le
## pose sur le quai devant la porte, côté quai (extérieur du brin, comme à l'arrivée), skis rendus à la main, sans pique ;
## au téléphérique, debout dans la cabine, libre d'en sortir à pied. Portes en fermeture : refus poli, il reste assis.
## Réseau : a_bord vidé, l'état envoyé (ReseauClient) ne porte plus la ligne — la place est libérée chez les autres.
## 0 : sans objet, 1 : possible, 2 : trop tard (portes en fermeture).
var _skis_cabine: bool = false          # (skis laissés au porte-skis en montant : rendus à la main en ressortant)


func ressortie_cabine() -> int:
	if a_bord.size() != 5 or skieur == null or not is_instance_valid(a_bord[0]):
		return 0
	var lg: LigneRemontee = a_bord[0]
	var i: int = a_bord[1]
	if lg is Funival or not (lg.famille.begins_with("cabine") or lg.vaetvient()) or not lg.vehicule_a_jour(i):
		return 0
	if lg.vaetvient():
		var tp: Telepherique = lg as Telepherique
		if tp == null or tp._phase != "quai" or sur_toit or _toit_h > 0.0:
			return 0
		# (attente à quai décomptée de T_QUAI à 0 : portes qui s'ouvrent au début, qui se ferment à la fin — au pupitre,
		# selon leur commande)
		if tp.portes_manu:
			return 1 if tp._porte_cible > 0.5 else 2
		return 1 if tp.ouverture_portes() > 0.999 or tp._t_quai > Telepherique.T_QUAI * 0.5 else 2
	var z: Array = lg.zone(float(lg._vehicules[i][1]))
	if String(z[0]) == "ligne":
		return 0
	if lg.navette():
		return (1 if LigneRemontee.FunitelMarche.porte(lg) > 0.9 and lg._pulse_attente > 2.2 else 2) if lg._pulse_attente > 0.0 else 0
	var x: float = z[1]
	var l: float = z[2]
	# (mêmes portes que LigneRemontee._placer : ouvertes de L_FREIN + 2 m à l − L_FREIN − 2 m ; quai court de
	# l'intermédiaire à arrêt réel : fermées en PORTES_ARRET m avant fin_quai_arret)
	if lg.traverse(i) and lg.arret_inter(String(z[0])):
		return 1 if lg.fin_quai_arret() - x > LigneRemontee.PORTES_ARRET and x - LigneRemontee.L_FREIN > 0.0 else 2
	if lg.traverse(i) and lg._lie_zone(String(z[0])):
		return 0              # (intermédiaire traversée sans arrêt)
	if x < l * 0.5:
		return 1 if x - lg.l_frein() > 0.0 else 0
	return 1 if l - x - lg.l_frein() >= 2.0 else 2


## Touche E / bouton SORTIR : ressortir de la cabine (ressortie_cabine), ou le refus. "" : sans objet.
func ressortir_cabine() -> String:
	var r: int = ressortie_cabine()
	if r == 0:
		return ""
	var lg: LigneRemontee = a_bord[0]
	if r == 2:
		message.emit("Portes en fermeture : trop tard pour descendre — %s" % lg.nom_ligne)
		return "refus"
	var i: int = a_bord[1]
	var v: VehiculeRemontee = lg.vehicule(i)
	var monte: bool = a_bord[3]
	var p_place: Vector3 = v.vers_monde(v.place_assise(a_bord[2], a_bord[4]))
	v.porte_skis(false)
	skieur.embarque = false
	skieur.marche_a_bord = false
	skieur.lever()
	skieur.velocity = Vector3.ZERO
	skieur.support = null
	skieur._skis.visible = true
	if _skis_cabine and LigneRemontee.GareTcdModerne.quai_releve(lg):
		skieur.set_meta("skis_main", true)
	_skis_cabine = false
	var pied: Vector3 = skieur.global_position if lg.vaetvient() else p_place + Vector3(0, 0.05, 0)
	if not lg.vaetvient():
		# quai : à l'extérieur du brin (côté portes, comme à l'arrivée), juste devant la porte, s'il y a un sol
		var dir: Vector3 = lg.global_transform.basis.x * lg.cote_vehicule(i, monte)
		dir.y = 0.0
		dir = dir.normalized()
		var ex: Vector3 = v.global_transform.basis.x
		ex.y = 0.0
		ex = ex.normalized()
		if ex.dot(dir) < 0.0:
			ex = -ex
		var c0: Vector3 = v.vers_monde(Vector3(0.0, v.place_assise(0).y, 0.0))
		var q: Vector3 = c0 + ex * (lg.demi_interieur().x + 0.8)
		var sol: Dictionary = skieur.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(q + Vector3(0, 1.0, 0), q - Vector3(0, 0.8, 0), 0xFFFFFFFF, [skieur.get_rid()]))
		if not sol.is_empty():
			pied = (sol["position"] as Vector3) + Vector3(0, 0.05, 0)
		skieur._cap = atan2(-ex.x, -ex.z)
		skieur.cam_yaw = skieur._cap
	skieur.global_position = pied
	skieur.dernier_sol = pied
	_guet = []
	_reste_cabine = []
	_inter_embarque = []
	# (encore dans la cabine — téléphérique, ou quai introuvable : pas rassis tant qu'elle est à quai)
	_sortie_cabine = [lg, i, monte]
	_repos = 2.5
	a_bord = []
	message.emit("Ressorti de la cabine, portes encore ouvertes — %s" % lg.nom_ligne)
	return "sorti"


## Monté dans une cabine à une gare intermédiaire (arrêt réel) : [ligne, véhicule] tant qu'elle y est encore — son quai
## d'arrivée, qu'elle longe, n'est pas une arrivée pour lui.
var _inter_embarque: Array = []


## Assis dans un siège de Fresse sur le tronçon de Bollin : à la sortie de la
## gare intermédiaire, il continue dans le siège du tronçon haut qui en sort
## au même instant, au même endroit (les deux tronçons sont calés).
## Vrai si le relais attend : le siège du bas est sorti (posé sur sa descente) mais celui du haut pas encore — les deux
## sorties tombent parfois à une image d'écart ; le skieur reste alors une image sur place (il sautait de 61 m, banc de
## station du 11/12/2026, Pas du Lac).
## Dans les deux sens (11/12/2026, Jardin Alpin : on descend aussi d'un bout à l'autre) : en montant (a_bord[3] vrai),
## de la gare amont du tronçon vers la gare aval de celui du dessus ; en descendant, de sa gare aval vers la gare amont
## de celui du dessous (les deux sorties de l'intermédiaire sont calées au même instant, `synchroniser`). Avant, le
## relais ne regardait que la montée : en descendant, on repartait vers le haut sur le tronçon du dessus.
func _relais_jumele() -> bool:
	var lg: LigneRemontee = a_bord[0]
	var i: int = a_bord[1]
	if lg.rangement != null and lg.rangement.masque():
		return false                   # (la ligne se range : c'est elle qui fait passer le skieur au tronçon suivant)
	var monte: bool = bool(a_bord[3])
	var h: LigneRemontee = lg.lien(not monte)
	if h == null or not lg.traverse(i) or not h.roule or (not monte and not lg.continu):
		return false                   # (Bollin–Fresse : inchangé, relais à la montée seulement)
	var s: float = lg._vehicules[i][1]
	var fin: float = float(lg._zones[1 if monte else 0][1])
	var x: float = fposmod(s - fin, lg.longueur_boucle)
	if x > 6.0:
		return false                   # pas encore sorti de l'intermédiaire
	var sortie: float = float(h._zones[0 if monte else 1][1])
	var best: int = -1
	var dmin: float = 8.0
	for j in range(h._vehicules.size()):
		var dx: float = fposmod(float(h._vehicules[j][1]) - sortie, h.longueur_boucle)
		if dx < dmin:
			dmin = dx
			best = j
	if best < 0:
		return true
	a_bord = [h, best, a_bord[2], a_bord[3], a_bord[4]]
	_inter_embarque = []
	h._placer(best)
	return false


## Quitter la remontée (aller à une autre depuis la carte) : on lâche la
## perche ou l'on se lève du siège sur place.
## Le skieur resté immobile dans la cabine arrivée la suit (voir _surveiller_reste_cabine) : s'il part autrement que
## par un pas (déposé ailleurs par la carte, ligne démontée au loin), il faut le libérer — sinon il restait
## « embarqué » sans être à bord de rien, et plus aucune remontée ne le prenait (banc de station du 05/12/2026 :
## dix modèles refusés à la suite après une télécabine).
func _lacher_reste_cabine() -> void:
	if _reste_cabine.size() >= 4 and skieur != null and a_bord.is_empty():
		skieur.embarque = false
	_reste_cabine = []


## Descente demandée à la prochaine gare intermédiaire d'une ligne continue (Olympe, Saulire Express, Pas du Lac ;
## demande du 11/12/2026) : sans elle, la cabine traverse l'intermédiaire et l'on reste à bord.
var descente_inter: bool = false


func descente_inter_possible() -> bool:
	if a_bord.size() != 5 or not is_instance_valid(a_bord[0]):
		return false
	var lg: LigneRemontee = a_bord[0]
	# (gare intermédiaire à arrêt réel : la cabine s'y arrête déjà, rien à demander)
	return lg.continu and lg.lien(false) != null and not lg.arret_inter("gare_amont") and bool(a_bord[3]) \
			and lg.vehicule(a_bord[1]).cabine


func basculer_descente_inter() -> void:
	if not descente_inter_possible():
		descente_inter = false
		return
	descente_inter = not descente_inter
	var lg: LigneRemontee = a_bord[0]
	message.emit(("Descente à la gare intermédiaire — %s" if descente_inter else "Vous restez à bord — %s") % lg.nom_ligne)


## Dépose « Aller à » une remontée (main.aller_a_remontee) : tant que le skieur n'a pas quitté le point où il a été
## posé, seule cette remontée (et ses tronçons) l'embarque. Derrière la gare d'un 3S, le point de dépose tombait sur le
## passage des sièges du télésiège voisin, qui l'emportait dès la pose, avant même que la gare demandée soit construite
## (banc_station, 16/12/2026 : Funitel des 3 Vallées → TSD4 des 3 Vallées, déposé à 409 m de la gare amont visée).
var _depose: Array = []                # [ligne, point de dépose (monde)]
const ECART_DEPOSE: float = 2.0       # m, en plan : au-delà, il a bougé de lui-même


func deposer_vers(lg: LigneRemontee, p: Vector3) -> void:
	_depose = [lg, p]


func _ligne_deposee(p: Vector3) -> LigneRemontee:
	if _depose.is_empty():
		return null
	var q: Vector3 = _depose[1]
	if not is_instance_valid(_depose[0]) or Vector2(p.x - q.x, p.z - q.z).length() > ECART_DEPOSE:
		_depose = []
		return null
	return _depose[0]


func quitter() -> void:
	_depose = []
	descente_inter = false
	_lacher_reste_cabine()
	_sortie_cabine = []
	if _attente_tk != null:
		_attente_tk = null
		if skieur != null:
			skieur.embarque = false
		_repos = 3.0
	if a_bord.is_empty():
		return
	_finir_corde()
	var lg: LigneRemontee = a_bord[0]
	if is_instance_valid(lg) and lg.zone_vehicule(a_bord[1]) == "ligne":
		_piquer("SAUT", lg)
	if a_bord.size() > 5:
		lg.vehicule(a_bord[1]).longueur_perche(0.0)
	if skieur != null:
		skieur.embarque = false
		skieur.lever()
		skieur._skis.visible = true
	_quittee = [lg, _t]
	a_bord = []
	_repos = 3.0


## Téléski : on entre dans le couloir de départ (à pied, on chausse
## d'office, comme au télésiège), on glisse jusqu'au tapis et l'on attend
## la perche — au TKD, le lanceur l'envoie dès qu'on est en place ; aux
## enrouleurs, on prend la suivante qui passe (retour d'utilisateur,
## 25/10/2026 : « impossible d'en prendre un, à pied rien ne se passe »).
var _attente_tk: LigneRemontee = null
var _t_attente: float = 0.0
const RAYON_DEPART: float = 3.5


func _prendre_perche(lg: LigneRemontee, p: Vector3) -> bool:
	var q: Vector3 = lg.global_transform * lg.point_embarquement(true)
	# (au niveau de la neige : à 3 m près, on « prenait la perche » en montant l'escalier de la gare du TKD, juste à
	# côté — retour d'essai PC du 29/11/2026, bench_escalier_tkd)
	if Vector2(p.x - q.x, p.z - q.z).length() > RAYON_DEPART or absf(p.y - q.y) > 1.2:
		return false
	# (à pied : seulement du côté de la file, derrière le point de prise ; devant, c'est le bas de l'escalier de la gare,
	# d'où l'on était pris d'office — bench_escalier_tkd)
	if not skieur.chausse and lg.vers_gare_aval(lg.global_transform.affine_inverse() * p).z < lg.vers_gare_aval(lg.point_depart_teleski()).z - 1.2:
		return false
	if lg.regime() < 0.3:
		return false
	if not skieur.chausse:
		skieur.basculer_ski(true)
		if not _depose_recente():
			_piquer("PIETON", lg)
	skieur.support = null
	skieur.embarque = true
	skieur.velocity = Vector3.ZERO
	skieur._v_ski = Vector3.ZERO
	_attente_tk = lg
	_t_attente = 0.0
	_perche_demandee = false
	message.emit("Départ — %s : attendez la perche" % lg.nom_ligne)
	return true


var _perche_demandee: bool = false


func _attendre_perche() -> void:
	var lg: LigneRemontee = _attente_tk
	var dt: float = get_process_delta_time()
	if not is_instance_valid(lg) or not lg.roule:
		_attente_tk = null
		skieur.embarque = false
		return
	_t_attente += dt
	var q: Vector3 = lg.global_transform * lg.point_embarquement(true)
	var p: Vector3 = skieur.global_position
	var h: Vector2 = Vector2(p.x, p.z).move_toward(Vector2(q.x, q.z), 2.5 * dt)
	var y: float = q.y
	if relief != null:
		y = relief.hauteur_sol(h.x, h.y) + 0.02
	p = Vector3(h.x, y, h.y)
	skieur.global_position = p
	skieur.dernier_sol = p
	skieur.velocity = Vector3.ZERO
	skieur._v_ski = Vector3.ZERO
	var f: Vector3 = lg.global_transform.basis * Vector3(0, 0, -1)
	var cap: float = atan2(-f.x, -f.z)
	skieur.poser_skis_au_sol(cap, dt)
	skieur._cap = cap
	var en_place: bool = Vector2(p.x - q.x, p.z - q.z).length() < 0.3
	# (perche à une place, en réseau : chacun la sienne — retour de jeu à deux, 03/12/2026 : « montés ensemble sur la même
	# perche d'un TKD à une seule personne »)
	if en_place and VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 1, ""])[1] < 2 and perche_libre.is_valid() \
			and not bool(perche_libre.call(lg, q, _t_attente)):
		if _perche_demandee:
			_perche_demandee = false
			lg.annuler_lancer()
		en_place = false
	if en_place:
		# une seule demande par skieur (retour d'utilisateur du 16/11/2026 : « à chaque fois tu me fais partir une
		# deuxième perche dans mon dos » — la demande était refaite à chaque image tant qu'il était en place, et
		# restait armée après qu'il eut pris la sienne : la suivante partait 4 m derrière lui)
		if not _perche_demandee:
			_perche_demandee = true
			lg.lancer_perche()
		var i: int = lg.vehicule_a_embarquer(true)
		if i >= 0:
			_perche_demandee = false
			lg.annuler_lancer()
			_attente_tk = null
			a_bord = [lg, i, _choisir_place_perche(lg, i), true, false, "perche"]
			_perche_lat = 0.0
			lg.perche_joueur = i
			_etat_bord = lg.etat
			_perche_x = 0.3
			_perche_prise = true
			_perche_u = 0.0
			_suivre_perche()
			message.emit("Perche prise — %s" % lg.nom_ligne)
			return
	if _t_attente > 90.0:
		_attente_tk = null
		skieur.embarque = false
		_repos = 5.0
		message.emit("Pas de perche — %s est-il en marche ?" % lg.nom_ligne)


const RECUL_PERCHE: float = 2.2
## Perche biplace en T (Montet) : un skieur de chaque côté de l'archet, au droit du caoutchouc (0,20 à 0,50 m du
## manche). Retour d'utilisateur du 21/11/2026 : à deux sur la même perche en réseau, chacun voyait l'autre DANS lui (une
## seule place, au milieu) — « devant moi au lieu d'à côté ».
const ECART_PLACE_PERCHE: float = 0.35
## Mode réseau : place prise sur une perche (ReseauClient.place_perche : l'autre place si un autre joueur est déjà
## sur cette perche), sinon la première.
static var choix_place_perche: Callable = Callable()
## Mode réseau : la prochaine perche à une place est-elle pour nous (ReseauClient.perche_libre) ?
static var perche_libre: Callable = Callable()
var _perche_lat: float = 0.0            # décalage en travers du skieur sur l'archet (m), vers sa place


## Décalage en travers (repère du véhicule, x) de la place `k` d'une perche : ±ECART_PLACE_PERCHE aux perches
## biplaces, 0 aux monoplaces.
static func x_place_perche(lg: LigneRemontee, k: int) -> float:
	if lg == null or VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 1, ""])[1] < 2:
		return 0.0
	return -ECART_PLACE_PERCHE if k == 0 else ECART_PLACE_PERCHE


## Place du joueur sur sa perche (0 hors perche).
func place_perche() -> int:
	return int(a_bord[2]) if a_bord.size() >= 6 and String(a_bord[5]) == "perche" else 0


## Mode réseau : l'autre joueur a pris la même place sur la même perche (départs simultanés) — l'un des deux change
## de côté (ReseauClient décide lequel) ; le skieur glisse vers sa nouvelle place.
func changer_place_perche(k: int) -> void:
	if a_bord.size() >= 6 and String(a_bord[5]) == "perche":
		a_bord[2] = clampi(k, 0, 1)


func _choisir_place_perche(lg: LigneRemontee, i: int) -> int:
	if VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 1, ""])[1] < 2:
		return 0
	if choix_place_perche.is_valid():
		return clampi(int(choix_place_perche.call(lg, i)), 0, 1)
	return 0
## Départ à l'enrouleur (audit du 14/11/2026 : le skieur passait de 0 à la vitesse du câble en une
## image) : la corde se déroule, son ressort et le frein du tambour l'emmènent en ~2 s (1,6 m/s² au
## plus), puis il se tient où la traction équilibre la pente, le frottement et l'élan (TractionTeleski).
var _perche_x: float = RECUL_PERCHE     # recul du skieur derrière la pince (m)
var _perche_prise: bool = false        # vient de prendre sa perche : départ arrêté
var _perche_u: float = 0.0              # course de la pince depuis la prise (m)


func _suivre_perche() -> void:
	var lg: LigneRemontee = a_bord[0]
	var i: int = a_bord[1]
	var v: VehiculeRemontee = lg.vehicule(i)
	var pc: Vector3 = v.global_position
	var arriere: Vector3 = PercheMeca.arriere_tire(lg, v)
	# les skis sur la trace, 0,6 m derrière la pince : sol sous l'axe de la
	# ligne (profil du relief, quais des gares compris)
	# 2,2 m derrière la pince : corde et perche en biais jusqu'à lui (vidéo
	# du Montet, retour d'utilisateur, 25/10/2026 — il était presque sous le câble,
	# perche verticale et archet devant lui)
	var dt_p: float = get_process_delta_time()
	# (écart et traction calculés : TractionTeleski, comme pour les skieurs dessinés ; prise : départ arrêté)
	if _perche_prise:
		_perche_prise = false
		v.traction = TractionTeleski.new()
		v.traction.partir(_perche_x)
		v.traction.image = Engine.get_process_frames() - 1
	var n_t: int = 2 if lg.famille == "perche_tbar" and lg.passagers(i, true) > 1 else 1
	_perche_x = PercheMeca.suivre_traction(lg, v, float(lg._vehicules[i][1]), relief, n_t, INF).x
	_perche_u += maxf(lg.vitesse_reelle, 0.0) * dt_p
	var pos: Vector3 = pc + arriere * _perche_x
	# sa place sur l'archet biplace : de côté, en travers de la ligne
	var travers: Vector3 = v.global_transform.basis.x
	travers.y = 0.0
	travers = travers.normalized()
	_perche_lat = move_toward(_perche_lat, x_place_perche(lg, int(a_bord[2])), 0.8 * dt_p)
	var centre: Vector3 = pos
	pos += travers * _perche_lat
	var loc: Vector3 = lg.global_transform.affine_inverse() * pos
	var yl: float = lg.terrain(clampf(-loc.z, 0.0, lg.longueur_h()))
	var y: float = (lg.global_transform * Vector3(loc.x, yl, loc.z)).y
	if relief != null:
		# en ligne, le relief sous les skis ; aux gares, le quai s'il est plus haut
		# (pas de quai aux téléskis : la neige partout)
		y = relief.hauteur_sol(pos.x, pos.z)
	pos.y = y + 0.02
	skieur.global_position = pos
	skieur.dernier_sol = pos
	skieur.velocity = Vector3.ZERO
	var cap: float = _cap(v)
	skieur.poser_skis_au_sol(cap, get_process_delta_time())
	skieur._cap = cap
	# archet sous les fesses, rondelle entre les jambes
	# (l'archet reste au milieu des deux places : le manche ne suit pas le skieur sur le côté)
	centre.y = pos.y
	# (à la prise, l'appui part de sa place au repos)
	var pris: float = smoothstep(0.0, 1.5, _perche_u)
	v.tendre_perche(v.bout_perche_repos().lerp(v.to_local(centre + arriere * TractionTeleski.RETRAIT
		+ Vector3.UP * TractionTeleski.HAUTEUR), pris), pris)
	# en haut, on lâche la perche avant la poulie et l'on s'écarte en
	# traversée lente, sans élan vers l'avant : lancé à 2 m/s vers l'avant, au
	# 3000 il passait la crête et dévalait dans le vallon de l'Iseran sans
	# pouvoir prendre le tunnel (retour d'utilisateur, 25/10/2026) ; lâché à
	# l'arrêt plus bas, il repartait en arrière dans la pente
	var arr: Array = lg.arrivee(i)
	if not arr.is_empty() and not bool(arr[0]):
		_lacher_perche(false)


## Lâcher la perche : en haut, à l'aire de lâcher ; en pleine ligne, quand le
## skieur le décide (touche E ou bouton LÂCHER — retour d'utilisateur, 26/10/2026 :
## « on fait comment pour descendre en pleine ligne d'un tk ? »), un pas de
## côté hors de la trace pour la perche suivante. À l'arrêt, skis EN TRAVERS
## de la pente (les carres le retiennent), tournés vers l'extérieur ;
## chasse-neige tant qu'il ne commande rien.
func _lacher_perche(en_ligne: bool) -> void:
	var lg: LigneRemontee = a_bord[0]
	var v: VehiculeRemontee = lg.vehicule(a_bord[1])
	v.longueur_perche(0.0)
	lg.perche_joueur = -1
	skieur.embarque = false
	var dehors: Vector3 = lg.global_transform.basis.x * signf(lg._x_brin(true))
	if en_ligne:
		var p: Vector3 = skieur.global_position + dehors * 1.8
		if relief != null:
			p.y = relief.hauteur_sol(p.x, p.z) + 0.02
		skieur.global_position = p
		skieur.dernier_sol = p
	var ns: Vector3 = relief.normale_sol(skieur.global_position.x, skieur.global_position.z) if relief != null else Vector3.UP
	var chute: Vector3 = Vector3(ns.x, 0.0, ns.z)
	var vit: Vector3 = dehors
	if chute.length() > 0.05:
		var trav: Vector3 = Vector3(-chute.z, 0.0, chute.x).normalized()
		vit = trav if trav.dot(dehors) >= 0.0 else -trav
	skieur._v_ski = Vector3.ZERO
	skieur.frein_auto = 4.0
	skieur._cap_ski = atan2(-vit.x, -vit.z)
	skieur._cap = skieur._cap_ski
	skieur.cam_yaw = skieur._cap_ski
	message.emit("Perche lâchée — %s" % lg.nom_ligne)
	if en_ligne:
		_piquer("SAUT", lg)
	elif randf() < 0.33:
		_piquer("ARRIVEE", lg)
	a_bord = []
	_repos = 4.0


# --- évacuation d'une ligne déraillée ------------------------------------------------------------------------------
## Question d'utilisateur du 15/11/2026 : « si TS, TC, TPH ou 3S déraille, il faut descendre à la corde ». Le skieur à
## bord attend les secouristes (passage réparti le long de la ligne : ExploitationRemontee.tour_evacuation), puis il
## est descendu à la corde, assis dans le triangle d'évacuation, à la vitesse d'un descendeur, jusqu'au sol ; sur une
## perche, il la lâche et redescend à ski.
const V_DESCENTE_CORDE: float = 0.9          # m/s, descente contrôlée au descendeur
var _corde: Dictionary = {}
var _corde_mi: MeshInstance3D = null            # brin libre, de l'évacué au sac à corde au sol
var _corde_haut_mi: MeshInstance3D = null       # brin porteur, de l'ancrage à l'évacué (incliné quand il balance)
## Profil du descendeur (secouriste) : la corde est tenue le temps que le mou se tende, puis filée à
## V_DESCENTE_CORDE ; arrêt court à ~1,2 m du sol (rebond de la corde), puis posé lentement.
const T_TENU_CORDE: float = 1.2
const H_ARRET_CORDE: float = 1.2
const T_ARRET_CORDE: float = 0.7
const V_POSE_CORDE: float = 0.5
var _evac_annonce: String = ""
## Mode réseau (21/11/2026, « chacun son tour ») : le client du salon (ReseauClient), posé à la connexion ; la descente
## attend son tour dans la file des joueurs voisins (corde_demander) et se publie (corde_publier).
static var corde_reseau: Object = null
var _corde_attente: LigneRemontee = null
var _t_ind_corde: float = 0.0


func _evacuer_skieur(lg: LigneRemontee) -> bool:
	var ex: ExploitationRemontee = lg._exploit
	if ex == null or ex.evacuation() == "":
		_evac_annonce = ""
		return false
	if lg.zone_vehicule(a_bord[1]) != "ligne":
		return false
	var cle: String = String(lg.name) + ex.evacuation()
	if _evac_annonce != cle:
		_evac_annonce = cle
		if ex.evacuation() == "corde":
			message.emit("Ligne déraillée — restez assis, barre baissée : les secouristes arrivent")
	var av: float = ex.avancement_evacuation()
	if ex.evacuation() == "ski":
		if a_bord.size() > 5 and av > 0.0:
			_lacher_perche(true)
			message.emit("Ligne arrêtée — perche lâchée, redescendez à ski hors de la trace")
			return true
		return false
	if ex.evacuation() == "corde" and a_bord.size() <= 5 and av >= ExploitationRemontee.tour_evacuation(int(a_bord[1])):
		_corde_attente = lg
		return _attendre_corde()
	return false


## Évacuation à la demande (retour d'utilisateur du 16/11/2026 : « évacuer la cabine ou le siège où je suis par la
## corde dès que je suis à l'arrêt, que ce soit par une panne ou moi qui ai arrêté ») : assis ou debout à bord d'un
## siège ou d'une cabine, en ligne, ligne à l'arrêt, au-dessus du sol.
func corde_possible() -> bool:
	if a_bord.is_empty() or a_bord.size() > 5 or not _corde.is_empty() or skieur == null:
		return false
	var lg: LigneRemontee = a_bord[0]
	if not is_instance_valid(lg) or lg.vitesse_reelle > 0.01 or lg.zone_vehicule(a_bord[1]) != "ligne":
		return false
	var p: Vector3 = skieur.global_position
	return relief == null or p.y - relief.hauteur_sol(p.x, p.z) > 1.0


func descendre_corde() -> void:
	if corde_possible():
		_corde_attente = a_bord[0]
		_attendre_corde()


## Descente demandée : tout de suite hors réseau ; en réseau, à notre tour dans la file des joueurs voisins
## (indicateur « à toi dans … » en attendant). Vrai si elle a commencé.
func _attendre_corde() -> bool:
	var lg: LigneRemontee = _corde_attente
	if lg == null or not is_instance_valid(lg) or a_bord.size() < 2 or a_bord[0] != lg or not _corde.is_empty() \
			or skieur == null:
		_corde_attente = null
		return false
	var rc: Object = corde_reseau
	if rc != null and is_instance_valid(rc) and bool(rc.get("connecte")):
		var i: int = int(a_bord[1])
		var s: float = fposmod(float(lg._vehicules[i][1]), maxf(lg.longueur_boucle, 1.0))
		var p: Vector3 = skieur.global_position
		var h: float = p.y - (relief.hauteur_sol(p.x, p.z) if relief != null else p.y - 10.0)
		var r: Dictionary = rc.call("corde_demander", String(lg.name), s, h)
		if not bool(r.get("go", true)):
			_t_ind_corde -= get_process_delta_time()
			if _t_ind_corde <= 0.0:
				_t_ind_corde = 4.0
				var eta: int = maxi(roundi(float(r.get("eta", 0.0)) / 5.0) * 5, 5)
				var dv: String = String(r.get("devant", ""))
				if dv != "":
					message.emit("Évacuation à la corde : %s d'abord — à toi dans ~%d s" % [dv, eta])
				elif int(r.get("rang", -1)) < 0:
					message.emit("Évacuation à la corde : l'équipe organise la file…")
				else:
					message.emit("Évacuation à la corde : %d avant toi — à toi dans ~%d s" % [int(r["rang"]), eta])
			return false
	_corde_attente = null
	_t_ind_corde = 0.0
	_commencer_corde(lg)
	return true


func _commencer_corde(lg: LigneRemontee) -> void:
	var v: VehiculeRemontee = lg.vehicule(a_bord[1])
	var p: Vector3 = skieur.global_position
	var sol: float = relief.hauteur_sol(p.x, p.z) if relief != null else p.y - 10.0
	# descente comptée SOUS le point d'ancrage (retour d'utilisateur du 16/11/2026 : resté à l'altitude de l'arrêt
	# pendant que le téléphérique continuait à descendre, il lévitait au-dessus) ; la ligne est tenue à l'arrêt
	var haut0: Vector3 = _ancrage_corde(lg, a_bord[1], v.cabine)
	_corde = {"lg": lg, "i": a_bord[1], "sous": maxf(haut0.y - p.y, 0.0), "sol": sol, "cap": skieur._cap, "cabine": v.cabine,
		"t": 0.0, "arret": 0.0, "s": fposmod(float(lg._vehicules[int(a_bord[1])][1]), maxf(lg.longueur_boucle, 1.0))}
	# pendule (21/11/2026) : l'évacué glisse du bord avec un peu de vitesse latérale (le véhicule arrêté balance
	# encore) et une corde légèrement vrillée ; sens tirés du véhicule, mêmes d'une partie à l'autre
	var pend: PenduleCorde = PenduleCorde.new()
	var cote: float = 1.0 if int(a_bord[1]) % 2 == 0 else -1.0
	var lat: Vector3 = Vector3(cos(skieur._cap), 0.0, -sin(skieur._cap)) * (0.45 * cote)
	pend.lancer(haut0, p, lat + Vector3(0, -0.2, 0), 0.5 * cote, 0.35 * cote)
	_corde["pendule"] = pend
	if _corde_haut_mi == null:
		_corde_haut_mi = MeshInstance3D.new()
		_corde_haut_mi.name = "CordeEvacuationHaut"
		_corde_haut_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_corde_haut_mi)
	lg.corde_en_cours = true
	if _corde_mi == null:
		_corde_mi = MeshInstance3D.new()
		_corde_mi.name = "CordeEvacuation"
		var cy: CylinderMesh = CylinderMesh.new()
		cy.top_radius = 0.011
		cy.bottom_radius = 0.011
		cy.height = 1.0
		cy.radial_segments = 6
		cy.rings = 1
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.35, 0.10)      # corde statique orange
		cy.material = m
		_corde_mi.mesh = cy
		_corde_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_corde_mi)
		_corde_haut_mi.mesh = cy
	_corde_mi.visible = true
	if v.cabine:
		v.porte_skis(false)
	message.emit("Secouriste à bord — triangle d'évacuation en place, descente à la corde (%d m)" % roundi(p.y - sol))
	_piquer("CORDE", lg)


## Sol sous l'évacué : la neige calculée, ou ce qui est solide plus haut (retour de jeu à deux, 02/12/2026 : « mon frère a
## été treuillé sous terre ») ; `defaut` si le relief n'est pas prêt.
func _sol_corde(p: Vector3, defaut: float) -> float:
	var y: float = relief.hauteur_sol(p.x, p.z) if relief != null else defaut
	if not is_finite(y):
		y = defaut
	if is_inside_tree():
		var rq := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 80.0,
			CollisionsJeu.COUCHE_DECOR | CollisionsJeu.COUCHE_RELIEF)
		if skieur != null and is_instance_valid(skieur):
			rq.exclude = [skieur.get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(rq)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.4:
			y = maxf(y, (hit["position"] as Vector3).y)
	return y


func _descendre_corde(delta: float) -> void:
	var lg: LigneRemontee = _corde["lg"]
	if not is_instance_valid(lg) or not is_instance_valid(skieur):
		_finir_corde()
		return
	var haut: Vector3 = _ancrage_corde(lg, int(_corde["i"]), bool(_corde["cabine"]))
	var pend: PenduleCorde = _corde["pendule"]
	var sol: float = _sol_corde(pend.p, float(_corde["sol"]))
	_corde["sol"] = sol
	var t: float = float(_corde["t"]) + delta
	_corde["t"] = t
	# descendeur : tenu, filé, arrêt court près du sol (rebond), posé
	var h_sol: float = pend.p.y - sol
	var v_dev: float = V_DESCENTE_CORDE
	if t < T_TENU_CORDE:
		v_dev = 0.0
	elif h_sol < H_ARRET_CORDE:
		if float(_corde["arret"]) < T_ARRET_CORDE:
			_corde["arret"] = float(_corde["arret"]) + delta
			v_dev = 0.0
		else:
			v_dev = V_POSE_CORDE
	pend.vent = LigneRemontee.vent_monde(t + float(int(_corde["i"]) * 17))
	pend.avancer(delta, haut, v_dev, sol)
	# piques sur la physique réelle du pendule (21/11/2026)
	var ev: String = PiquesRemontees.evenement_corde({"t": t, "angle": pend.angle(haut), "omega": pend.omega,
		"tension": pend.tension, "poids": PenduleCorde.M * PenduleCorde.G,
		"vent": Vector2(pend.vent.x, pend.vent.z).length()}, _corde.get_or_add("piques", {}))
	if ev != "":
		_piquer(ev, lg)
	_corde["sous"] = pend.l0
	var p: Vector3 = pend.p
	skieur.global_position = p
	skieur.velocity = Vector3.ZERO
	# corps incliné le long de la corde et tourné par sa torsion ; la caméra suit (SkieurJoueur._camera)
	skieur.corde_axe = haut - p
	skieur.corde_lacet = float(_corde["cap"]) + pend.psi
	var axe_n: Vector3 = (haut - p).normalized() if (haut - p).length() > 0.3 else Vector3.UP
	skieur._visuel.basis = Basis(Quaternion(Vector3.UP, axe_n)) * Basis(Vector3.UP, skieur.corde_lacet)
	skieur._skis.basis = Basis.IDENTITY
	# brin porteur de l'ancrage (siège ou plancher de la cabine) à l'évacué, incliné quand il balance ; brin libre
	# jusqu'au sol où le secouriste a jeté le sac à corde (retour d'utilisateur du 16/11/2026 : « la corde était 10
	# fois trop courte pour atteindre le sol »)
	_poser_brin(_corde_haut_mi, haut, p + Vector3(0, 0.9, 0))
	_poser_brin(_corde_mi, p + Vector3(0, 0.9, 0), Vector3(p.x, sol, p.z))
	var rc: Object = corde_reseau
	if rc != null and is_instance_valid(rc):
		rc.call("corde_publier", 1, {"l": String(lg.name), "s": float(_corde["s"]), "a": haut, "p": p, "psi": pend.psi,
			"lc": pend.l0})
	# (fin : posé au sol, à 5 cm près — à 1 mm, un descendeur arrêté juste au-dessus ne finissait jamais. La ligne
	# ne repart pas pendant la descente, même si on la relance : elle attend qu'on soit au sol et la corde retirée,
	# puis repart d'elle-même — retour d'essai PC/PWA du 02/12/2026 « si on est sous la corde et que ça redémarre,
	# t'attends qu'on soit au sol, t'enlèves la corde puis tu redémarres ». Filet de sécurité seulement : véhicule
	# déplacé de plus de 15 m par autre chose (resynchronisation réseau) → posé au sol sous l'évacué.)
	var a0: Vector3 = _corde.get_or_add("a0", haut)
	var repartie: bool = Vector2(haut.x - a0.x, haut.z - a0.z).length() > 15.0
	if (p.y <= sol + 0.05 and t > T_TENU_CORDE) or repartie:
		var pied: Vector3 = Vector3(p.x, float(_corde["sol"]) + 0.02, p.z)
		skieur.embarque = false
		skieur.lever()
		skieur.global_position = pied
		skieur.dernier_sol = pied
		skieur.support = null
		skieur._skis.visible = true
		message.emit("Au sol — évacué à la corde (%s)" % lg.nom_ligne)
		_piquer("CORDE_SOL", lg)
		a_bord = []
		_repos = 6.0
		_finir_corde()


## Brin de corde droit de `a` à `b` (cylindre d'un mètre étiré et orienté).
static func _poser_brin(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	if mi == null:
		return
	var d: Vector3 = a - b
	var l: float = d.length()
	if l < 0.05:
		mi.visible = false
		return
	var y: Vector3 = d / l
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y)
	mi.visible = true
	mi.global_transform = Transform3D(Basis(x, y * l, z), (a + b) * 0.5)


## Point d'ancrage de la corde : sous le siège, ou trappe au plancher de la cabine.
func _ancrage_corde(lg: LigneRemontee, i: int, cabine: bool) -> Vector3:
	var v: VehiculeRemontee = lg.vehicule(i)
	return v.vers_monde(v.place_assise(a_bord[2], a_bord[4])) + Vector3(0, 0.25 if not cabine else -0.2, 0)


func _finir_corde() -> void:
	if skieur != null and is_instance_valid(skieur):
		skieur.corde_axe = Vector3.ZERO
		skieur.corde_lacet = NAN
	if not _corde.is_empty() and is_instance_valid(_corde.get("lg")):
		(_corde["lg"] as LigneRemontee).corde_en_cours = false
		# (en réseau : au sol, ou descente interrompue — la file passe au suivant)
		var rc: Object = corde_reseau
		if rc != null and is_instance_valid(rc):
			rc.call("corde_publier", 2, {"l": String((_corde["lg"] as Node).name), "s": float(_corde.get("s", 0.0))})
	_corde = {}
	if _corde_mi != null:
		_corde_mi.visible = false
	if _corde_haut_mi != null:
		_corde_haut_mi.visible = false


## Tiré par une perche, en ligne : on peut la lâcher.
func sur_perche() -> bool:
	return a_bord.size() > 5 and is_instance_valid(a_bord[0])


func lacher_perche() -> void:
	if sur_perche():
		_lacher_perche(true)


## Descendu au sommet d'un télésiège de crête (TelesiegeCrete) ; `pique` : arrivée ordinaire, sans arrêt de la ligne.
func descendu_au_sommet(lg: LigneRemontee, pique: bool) -> void:
	_t_loupe = _t
	if pique and randf() < 0.33:
		_piquer("ARRIVEE", lg)
	_arrivee_siege = [lg, _t]
	a_bord = []
	_repos = 6.0


## Pas fait à bord d'une grande cabine, depuis la place (repère du véhicule), et le véhicule où il vaut.
var _bord_off: Vector3 = Vector3.ZERO
var _bord_cle: String = ""
var _pulse_pique: bool = false     # pique déjà tirée pour cet arrêt du train pulsé
var _n_pulse: int = 0              # arrêts pulsés vécus à bord (la première pique sort à coup sûr)


func _suivre_siege() -> void:
	if not _corde.is_empty():
		_descendre_corde(get_process_delta_time())
		return
	if _corde_attente != null and _attendre_corde():
		return
	var lg0: LigneRemontee = a_bord[0]
	if is_instance_valid(lg0):
		# pique d'arrêt quand le véhicule est ARRÊTÉ, pas dès qu'il ralentit (retour d'utilisateur du 19/11/2026)
		if lg0.etat != "marche" and _etat_bord == "marche" and lg0.zone_vehicule(a_bord[1]) == "ligne":
			_arret_guet = true
		if _arret_guet:
			if lg0.etat == "marche":
				_arret_guet = false
			elif absf(vitesse_ligne(lg0)) < 0.05:
				_arret_guet = false
				_piquer("ARRET", lg0)
		_etat_bord = lg0.etat
		# train pulsé à l'arrêt en ligne (marche normale : un autre train est en gare) — piques propres à la ligne
		if lg0.pulsee() and lg0.etat == "marche" and lg0._pulse_attente > 0.0 and lg0.zone_vehicule(a_bord[1]) == "ligne":
			if not _pulse_pique:
				_pulse_pique = true
				_n_pulse += 1
				if _n_pulse == 1 or randf() < 0.5:
					_piquer("PULSE", lg0)
		elif _pulse_pique and lg0._pulse_attente <= 0.0:
			_pulse_pique = false
		if _evacuer_skieur(lg0):
			return
	if a_bord.size() > 5:
		_suivre_perche()
		return
	if _relais_jumele():
		return
	var lg: LigneRemontee = a_bord[0]
	var i: int = a_bord[1]
	var v: VehiculeRemontee = lg.vehicule(i)
	var p0: Vector3 = v.place_assise(a_bord[2], a_bord[4])
	var cap: float = _cap(v, a_bord[4])
	# grandes cabines (téléphériques, 3S) : on y marche, dans la caisse (retour d'utilisateur du 25/11/2026)
	var grande: bool = lg.vaetvient() or lg.tricable() or v.debout()
	skieur.marche_a_bord = grande
	if grande:
		var cle: String = "%d:%d" % [lg.get_instance_id(), i]
		if cle != _bord_cle:
			_bord_cle = cle
			_bord_off = Vector3.ZERO
		var pas: Vector3 = skieur.pas_a_bord
		if pas.length() > 0.05:
			var ex: Vector3 = v.vers_monde(p0 + Vector3.RIGHT) - v.vers_monde(p0)
			var ez: Vector3 = v.vers_monde(p0 + Vector3.BACK) - v.vers_monde(p0)
			var dt: float = get_process_delta_time()
			_bord_off += Vector3(pas.dot(ex), 0.0, pas.dot(ez)) * SkieurJoueur.V_MARCHE * dt
			if lg.tricable():
				_bord_off.y = -0.035            # debout sur le plancher, plus sur la banquette
		if _bord_off != Vector3.ZERO:
			var bx: Vector2 = Vector2(1.25, 2.50) if lg.vaetvient() else (Vector2(1.0, 0.95) if v.debout() else Vector2(1.20, 0.38))
			if sur_toit:
				bx = Vector2(1.05, 2.35)          # (en deçà des garde-corps du toit : on ne peut pas tomber)
			var pq: Vector3 = p0 + _bord_off
			pq.x = clampf(pq.x, -bx.x, bx.x)
			pq.z = clampf(pq.z, -bx.y, bx.y)
			_bord_off = pq - p0
			cap = skieur.cam_yaw
		# toit des téléphériques (demande du 03/12/2026) : on monte et descend par l'échelle, sous la trappe
		if lg.vaetvient() and not (lg is Funival):
			_toit_h = move_toward(_toit_h, 1.0 if sur_toit else 0.0, get_process_delta_time() / 2.0)
			if _toit_h > 0.0 and _toit_h < 1.0:
				_bord_off = Vector3(TRAPPE.x - p0.x, 0.0, TRAPPE.y - p0.z)
				cap = skieur.cam_yaw
			_bord_off.y = _toit_h * H_TOIT_TPH
	skieur.global_position = v.vers_monde(p0 + (_bord_off if grande else Vector3.ZERO))
	skieur.velocity = Vector3.ZERO
	# il balance avec le siège ou la cabine (assis bien droit, sa tête entrait dans la vitre)
	var penche: Basis = v.balancement_monde()
	skieur._visuel.basis = penche * Basis(Vector3.UP, cap)
	# (skis aux pieds du siège : inclinés comme ceux des passagers, SkieurJoueur.asseoir)
	if skieur.assis and skieur.chausse:
		skieur._skis.transform = skieur.skis_assis_xf
	else:
		skieur._skis.basis = Basis.IDENTITY
	skieur._visuel.position = penche * (Vector3(sin(cap), 0.0, cos(cap)) * SkieurJoueur.RECUL_ASSIS) if skieur.assis else Vector3.ZERO
	# arrivée à l'autre gare : il se lève sur la rampe, devant le siège ;
	# en cabine, seulement portes ouvertes (il était éjecté avant —
	# retour d'utilisateur, 23/10/2026)
	if lg.crete != null and lg.crete.suivre(self, i, bool(a_bord[3])):
		return
	var arr: Array = lg.arrivee(i) if not v.cabine else lg.arrivee_cabine(i)
	if arr.is_empty() and descente_inter and v.cabine and bool(a_bord[3]):
		arr = lg.arrivee_intermediaire(i)
	# monté à la gare intermédiaire (arrêt réel) : son quai d'arrivée n'est pas une arrivée pour lui
	if not _inter_embarque.is_empty():
		if _inter_embarque[0] != lg or int(_inter_embarque[1]) != i or lg.zone_vehicule(i) == "ligne":
			_inter_embarque = []
		else:
			arr = []
	if sur_toit and not arr.is_empty() and bool(arr[0]) != bool(a_bord[3]):
		# arrivé, encore sur le toit : on redescend par la trappe avant de sortir
		sur_toit = false
	if _toit_h > 0.0 and not sur_toit:
		return
	if not arr.is_empty() and bool(arr[0]) != bool(a_bord[3]):
		var aval_arr: bool = arr[0]
		var y_quai: float = (lg.global_transform * Vector3(0, lg.terrain(0.0 if aval_arr else lg.longueur_h()), 0)).y
		# hors du couloir des sièges (2,2 m à l'extérieur) : le siège continue,
		# remonte et contourne la poulie — posé devant lui, le skieur était
		# rattrapé, porté par l'assise et rassis pour la descente
		var loc: Vector3 = lg.global_transform.affine_inverse() * v.vers_monde(v.place_assise(a_bord[2], a_bord[4]))
		var cote: float = lg.cote_vehicule(i, not aval_arr)        # extérieur du brin d'arrivée
		if v.cabine:
			# portes ouvertes : il se lève dans la cabine et sort à pied
			# (retour d'utilisateur, 23/10/2026) ; skis rendus, à la main
			v.porte_skis(false)
			descente_inter = false
			skieur.embarque = false
			skieur.lever()
			if not lg.vaetvient():
				# debout face aux portes du côté du quai (extérieur du brin d'arrivée) : il sort droit devant
				# (retour d'utilisateur du 18/11/2026 : face à la paroi, il ne sortait pas du 3S en gare haute)
				var dir: Vector3 = lg.global_transform.basis.x * cote
				skieur._cap = atan2(-dir.x, -dir.z)
			var pied: Vector3 = v.vers_monde(v.place_assise(a_bord[2], a_bord[4])) + Vector3(0, 0.05, 0)
			skieur.global_position = pied
			skieur.dernier_sol = pied
			skieur.support = null
			skieur._skis.visible = true
			# gare intermédiaire à arrêt réel : on sort, ou, resté immobile, on se rassoit dans le MÊME sens quand la
			# cabine repart (elle passe au tronçon suivant par le relais)
			var inter: bool = lg.arret_inter(lg.zone_vehicule(i))
			message.emit(("Gare intermédiaire, portes ouvertes — %s (immobile : on continue)" if inter else "Portes ouvertes — %s") % lg.nom_ligne)
			_t_loupe = _t          # en sortant, les cabines qui repartent ne sont pas « loupées »
			if randf() < 0.33 and not inter:
				_piquer("ARRIVEE_BAS" if aval_arr else "ARRIVEE", lg)
			_reste_cabine = [lg, i, bool(a_bord[3]) if inter else aval_arr]
			a_bord = []
			_repos = 8.0          # le temps de sortir avant d'être rassis
			return
		var glisse: bool = skieur.chausse and not v.cabine
		if not glisse:
			loc.x = cote * (lg.voie * 0.5 + 2.2)
		var pos: Vector3 = lg.global_transform * loc
		pos.y = y_quai + (0.02 if glisse else 0.15)
		skieur.embarque = false
		skieur.lever()
		skieur.global_position = pos
		skieur.dernier_sol = pos
		skieur.support = null
		if glisse:
			# chaussé : il se lève à sa place et glisse en avant vers
			# l'extérieur, sur la pente de débarquement, pendant que le
			# siège continue et tourne autour de la poulie (retour
			# d'utilisateur, 23/10/2026 : « se lever du siège et glisser
			# doucement avec la petite descente qui va bien »)
			var avant: Vector3 = -v.global_transform.basis.z
			avant.y = 0.0
			avant = avant.normalized()
			var dehors: Vector3 = lg.global_transform.basis.x * cote
			var vit: Vector3 = avant * 2.2 + dehors * 1.6
			skieur._v_ski = vit
			skieur._cap_ski = atan2(-vit.x, -vit.z)
			skieur._cap = skieur._cap_ski
			skieur.cam_yaw = skieur._cap_ski
		message.emit("Arrivé — %s" % lg.nom_ligne)
		_t_loupe = _t
		if randf() < 0.33:
			_piquer("ARRIVEE_BAS" if aval_arr else "ARRIVEE", lg)
		_arrivee_siege = [lg, _t]
		a_bord = []
		_repos = 6.0
