class_name PyloneTreillis
extends Node3D
## Pylône en treillis d'acier pour 3S et téléphérique va-et-vient : quatre
## membrures qui s'effilent, croisillons en X par panneau, chevêtre en tête
## portant les SABOTS des câbles porteurs (le câble y repose dans une gorge)
## et les poulies du câble tracteur. Repère : X en travers, −Z vers l'amont.

@export var hauteur: float = 30.0
@export var voie: float = 10.0             # 3S Olympique : 10 m ; téléphérique ~ 8 m
@export var porteurs_par_voie: int = 2     # 3S : 2 ; téléphérique : 1 ou 2
@export var ecart_porteurs: float = 0.60
@export var numero: int = 1
@export var l_sabot: float = 7.0         # longueur des sabots (porteurs) dans l'axe
@export var pente: float = 0.0           # pente des porteurs au pylône (rad, > 0 : monte vers −Z)
@export var deviation: float = 0.0       # déviation des porteurs (rad, > 0 : convexe)
## Téléphérique va-et-vient (Grande Motte, photos) : fût élancé à base
## étroite, élargi en tête jusqu'à la voie (évasement), un sabot court par
## voie posé directement sur la tête, portique de levage au-dessus.
@export var va_et_vient: bool = false
## Va-et-vient : matière du fût et de la tête, et côtés du fût dans le sens de la ligne (pied, tête), en mètres.
## Défaut : acier galvanisé, fût presque droit (Grande Motte). Réglages de ligne « pylones » et « fut_pylone ».
var matiere_fut: String = "galva_pylone"
## Va-et-vient : portique bas à deux poteaux au lieu du pylône en treillis (réglage de ligne « pylones » : « portiques »,
## ligne de service de l'Aiguille du Midi).
var portique: bool = false
## Va-et-vient : pylône d'un téléphérique ancien (réglage de ligne « pylones », PyloneTphAncien.FORMES).
var forme_ancienne: String = ""
var fut_ligne: Vector2 = Vector2(10.0, 9.0)
## Va-et-vient : tête des pylônes du 1er tronçon de l'Aiguille du Midi (réglage de ligne « tetes_pylones », un par pylône
## depuis la gare aval ; photos d'utilisateur du 16/12/2026, hors dépôt ; cotes ESTIMÉES) : "console" (grande tête en
## porte-à-faux, passerelles extérieures à garde-corps, grand écran de guidage en tôle sous la tête), "table" (poutre
## en travers et plate-forme, contreventement en V au-dessus des sabots, petit écran à mi-hauteur sous la tête),
## "portique" (pieds très écartés, tête en table à plates-formes des deux côtés, portique au-dessus). "" : Grande Motte.
var tete_midi: String = ""
## Va-et-vient : porteurs (sabots, galets du tracteur, poutre sous le sabot) à x0 − dx_porteur de l'axe, en dedans de
## l'axe des cabines (Aiguille du Midi, chariot du modèle : Telepherique.dx_porteur_tph).
var dx_porteur: float = 0.0
## Boîtes (repère du pylône) des pièces de la tête et des écrans de l'Aiguille du Midi proches du passage des cabines :
## le banc banc_pylones_midi y mesure la garde des véhicules.
var gabarits: Array[AABB] = []
## Pièces de la tête, dans le repère de la tête sans son inclinaison (y + z·tan(pente)) : la tête suit la pente des sabots.
var gabarits_tete: Array[AABB] = []
## Sol sous un point (0, ?, z) du pylône, relatif à sa base (tours accolées
## d'un long sabot, sur la crête) ; posé par la ligne.
var sol_z: Callable = Callable()
## 3S, posés par la ligne : forme ("ouvrage", "plots", "plots_bas"), câble (z, montée) et sol (x, z) relatifs à la
## base, abscisse du brin montant, longueurs de poutre vers l'amont (−z) et vers l'aval (+z).
var forme: String = "plots_bas"
var cable_y: Callable = Callable()
## 3S : galets du tracteur sur le sabot relevés d'autant (LigneRemontee.surhausse_tracteur_3s).
var surhausse_tracteur: float = 0.0
var sol_xz: Callable = Callable()
var x_montee: float = 1.0
var l_amont: float = 6.0
var l_aval: float = 6.0


## Échelle (même contrat que PyloneRemontee : RemonteesDomaine.echelle_proche, SkieurJoueur.prendre_echelle) : bas et haut
## dans le repère du pylône ; on grimpe face à −Z, le corps à RECUL_ECHELLE en +Z.
var a_echelle: bool = false
var echelle_bas: Vector3 = Vector3.ZERO
var echelle_haut: Vector3 = Vector3.ZERO


## Point de l'échelle à l'altitude y : on la prend (et on la lâche) à la hauteur où l'on se tient — le pied
## calculé sur le sol de la ligne pouvait être sous le relief affiché (P1 de l'Olympique : 1,8 m sous la neige).
func echelle_a_hauteur(y: float) -> Vector3:
	var b: Vector3 = global_transform * echelle_bas
	var u: Vector3 = (global_transform * echelle_haut) - b
	return b + u * minf((y - b.y) / maxf(u.y, 0.01), 0.8)


## Rayon de prise : on se tient entre les membrures du fût, parfois repoussé à ~2 m de l'échelle.
const RAYON_ECHELLE: float = 2.5


## Échelle droite à deux montants et barreaux tous les 35 cm, de `a` à `b` (repère du pylône), prenable.
func _echelle(a: Vector3, b: Vector3) -> void:
	a_echelle = true
	echelle_bas = a
	echelle_haut = b
	for sx in [-0.2, 0.2]:
		RemonteeKit.barre(self, a + Vector3(sx, 0, 0), b + Vector3(sx, 0, 0), 0.025, "galva", 6)
	var n: int = int((b.y - a.y) / 0.35)
	for k in range(n + 1):
		var p: Vector3 = a.lerp(b, float(k) / maxf(n, 1))
		RemonteeKit.barre(self, p + Vector3(-0.2, 0, 0), p + Vector3(0.2, 0, 0), 0.016, "galva", 4)


## Galets du câble tracteur (va-et-vient) : nœuds gardés hors de la fusion du pylône, ils tournent.
var mobiles: Array = []
var _galets: Array = []                  # [nœud, voie (±1), rayon]
static var _maillage_galet: ArrayMesh = null


## Le tracteur a avancé de ds (m, compté sur la voie +x ; l'autre brin va en sens inverse).
func tourner_galets(ds: float) -> void:
	for g in _galets:
		if is_instance_valid(g[0]):
			(g[0] as Node3D).rotate_object_local(Vector3.UP, float(g[1]) * ds / float(g[2]))


func construire() -> void:
	for f in _debut_construction():
		(f as Callable).call()


## construire() en étapes (sabots, rangs ou fût, têtes), `pause` attendue entre deux : un pylône du 3S faisait 21 ms
## en moyenne d'un bloc, 42 au pire (relevé du 07/11/2026).
func construire_par_tranches(pause: Callable) -> void:
	for f in _debut_construction():
		(f as Callable).call()
		await pause.call()


func _debut_construction() -> Array:
	for c in get_children():
		c.queue_free()
	mobiles.clear()
	_galets.clear()
	if va_et_vient:
		if forme_ancienne != "" and (forme_ancienne in PyloneTphAncien.FORMES or forme_ancienne == PyloneTphAncien.COMPRESSION):
			return [PyloneTphAncien.batir.bind(self)]
		return [_construire_portique] if portique else [_construire_vav]
	return _phases_3s()


## Pylônes du 3S. Commun : deux poutres de sabot, une par voie, qui suivent le câble (le porteur repose dessus
## sur toute leur longueur, sans lévitation), tête en T au-dessus du toit des cabines, portique de levage.
## Ouvrage du haut : longues poutres cintrées sur quatre rangées de deux pieds, porte-à-faux plongeant à l'aval.
## P1 : quatre montants sur de gros plots ronds, base rouge. P2 : tour élancée sur plots bas.
## Cotes estimées sur photo, d'après la voie de 10 m (±15 %).
func _phases_3s() -> Array:
	var m: String = "galva_pylone"
	var y_c := func(z: float, montee: bool = true) -> float:
		return float(cable_y.call(z, montee)) if cable_y.is_valid() else hauteur_porteurs() - z * sin(pente)
	var ouvrage: bool = forme == "ouvrage"
	var rangs: Array = RANGS_OUVRAGE if ouvrage else [-1.2, 1.2]
	var ph: Array = []
	for sx in [-1.0, 1.0]:
		ph.append_array(_phases_poutre_sabot(sx, y_c, m))
	if ouvrage:
		for z in rangs:
			ph.append(func() -> void: _rang_ouvrage(float(z), y_c, m))
		ph.append(func() -> void:
			for k in range(rangs.size() - 1):
				_entre_rangs(float(rangs[k]), float(rangs[k + 1]), y_c, m))
		ph.append(func() -> void:
			for z2 in [rangs[0], rangs[2]]:
				_tete(float(z2), y_c, m)
			var z_e: float = float(rangs[1]) + 2.5
			_escalier(z_e, y_c, m)
			# on grimpe le long de l'escalier, dans son axe (pas de collisions sur ses volées)
			a_echelle = true
			echelle_bas = Vector3(0, _sol(0.0, z_e) + 0.2, z_e)
			echelle_haut = Vector3(0, float(y_c.call(z_e)) - 1.0, z_e))
	elif Modeles3D.existe(MODELE_PYLONE_3S):
		ph.append(func() -> void: _pylone_3s_glb(y_c, m))
		# (tête du modèle : traverses, plate-forme et portique ; échelle du fût jusque sous la plate-forme)
		ph.append(func() -> void:
			_echelle(Vector3(0, _sol(0.0, 0.3) + 0.3, 0.3), Vector3(0, float(y_c.call(0.0)) + Y_BAS_TETE_3S, 0.3)))
		return ph
	else:
		ph.append(func() -> void: _fut_3s(y_c, m))
		ph.append(func() -> void:
			for z3 in rangs:
				_tete(float(z3), y_c, m)
			# échelle au milieu du fût, jusqu'à la plate-forme sous le portique
			var zp0: float = float(rangs[0])
			_echelle(Vector3(0, _sol(0.0, 0.3) + 0.3, 0.3), Vector3(0, float(y_c.call(zp0)) - 0.93, 0.3)))
	# plate-forme centrale, sous le portique
	ph.append(func() -> void:
		var zp: float = float(rangs[0])
		RemonteeKit.boite_en(self, Vector3(3.2, 0.04, 2.6), Vector3(0, float(y_c.call(zp)) - 0.95, zp), "caillebotis"))
	return ph


const RANGS_OUVRAGE: Array = [-1.0, 6.0, 13.0, 20.0]
const X_PIED: float = 2.4
const X_TETE: float = 1.5
## Dessous de la poutre de sabot, sous le câble. Plus bas : la suspente passe sous elle vers le toit de la cabine.
const DESSOUS_POUTRE: float = 1.85


func _sol(x: float, z: float) -> float:
	if sol_xz.is_valid():
		return float(sol_xz.call(x, z))
	return float(sol_z.call(z)) if sol_z.is_valid() else 0.0


## La poutre de sabot en étapes : les segments par paquets de SEGMENTS_PAR_ETAPE, puis tubes et galets (17 ms d'un
## bloc par poutre à l'ouvrage du 3S, relevé du 10/11/2026). Mêmes pièces, dans le même ordre, qu'en une fois.
const SEGMENTS_PAR_ETAPE: int = 12


func _phases_poutre_sabot(sx: float, y_c: Callable, m: String) -> Array:
	var e: Dictionary = {"montee": signf(sx) == signf(x_montee), "x0": sx * voie * 0.5, "z0": -l_amont, "z1": l_aval,
		"dessus": [PackedVector3Array(), PackedVector3Array()], "rampe": PackedVector3Array(), "prec": []}
	var n: int = maxi(6, int((float(e["z1"]) - float(e["z0"])) / 1.5))
	e["n"] = n
	var ph: Array = []
	var i0: int = 0
	while i0 <= n:
		var i1: int = mini(i0 + SEGMENTS_PAR_ETAPE, n + 1)
		ph.append(_sabot_segments.bind(e, sx, y_c, m, i0, i1))
		i0 = i1
	ph.append(_sabot_fin.bind(e, y_c))
	return ph


func _poutre_sabot(sx: float, y_c: Callable, m: String) -> void:
	for f in _phases_poutre_sabot(sx, y_c, m):
		(f as Callable).call()


func _sabot_segments(e: Dictionary, sx: float, y_c: Callable, m: String, i_debut: int, i_fin: int) -> void:
	var montee: bool = e["montee"]
	var x0: float = e["x0"]
	var z0: float = e["z0"]
	var z1: float = e["z1"]
	var n: int = e["n"]
	var dessus: Array = e["dessus"]
	var rampe: PackedVector3Array = e["rampe"]
	var prec: Array = e["prec"]
	for i in range(i_debut, i_fin):
		var z: float = lerpf(z0, z1, float(i) / n)
		var y: float = float(y_c.call(z, montee))
		for k in range(2):
			(dessus[k] as PackedVector3Array).append(Vector3(x0 + (k - 0.5) * ecart_porteurs, y - 0.0285 - 0.05, z))
		var p: Vector3 = Vector3(x0 - sx * 1.0, y - 0.98, z)
		rampe.append(Vector3(x0 - sx * 1.42, y + 0.10, z))
		# joues : une plaque cintrée sous chaque porteur, de la poutre jusqu'à lui (il repose sur son chant) ; les
		# galets du tracteur tournent ENTRE les deux, sur un axe d'une joue à l'autre — la charpente entoure les
		# galets comme au sabot du téléphérique (retour d'essai PC du 29/11/2026 : « le support en métal est sous
		# les poulies alors qu'il devrait être autour, comme au TPH » — avant, montants grêles et chapes sur la poutre)
		var joues: Array = []
		for k3 in [-0.5, 0.5]:
			joues.append(Vector3(x0 + k3 * ecart_porteurs, y - 0.53, z))
		if i > 0:
			RemonteeKit.poutre(self, prec[0], p, 0.90, 0.04, "caillebotis")
			for k4 in range(2):
				RemonteeKit.poutre(self, prec[1][k4], joues[k4], 0.06, 0.92, m)
		# (plus de poutre pleine sous les galets — retour d'essai PC/PWA du 02/12/2026 : de fines traverses relient les
		# deux joues sous le passage des galets ; console jusqu'à la passerelle)
		RemonteeKit.poutre(self, Vector3(x0 - ecart_porteurs * 0.5, y - 0.99, z), Vector3(x0 + ecart_porteurs * 0.5, y - 0.99, z), 0.08, 0.08, m)
		if i % 2 == 0:
			RemonteeKit.poutre(self, Vector3(x0, y - 1.03, z), Vector3(x0 - sx * 1.42, y - 1.03, z), 0.08, 0.08, m)
			# garde-corps
			RemonteeKit.barre(self, Vector3(x0 - sx * 1.42, y - 0.98, z), Vector3(x0 - sx * 1.42, y + 0.10, z), 0.02, "galva", 5)
		prec = [p, joues]
	e["rampe"] = rampe
	e["prec"] = prec


func _sabot_fin(e: Dictionary, y_c: Callable) -> void:
	var montee: bool = e["montee"]
	var x0: float = e["x0"]
	var z0: float = e["z0"]
	var z1: float = e["z1"]
	var dessus: Array = e["dessus"]
	var rampe: PackedVector3Array = e["rampe"]
	for k2 in range(2):
		RemonteeKit.tube(self, dessus[k2], 0.05, "acier_noir", 6)
	RemonteeKit.tube(self, rampe, 0.022, "galva", 5)
	# galets du tracteur, sous lui, à pas régulier le long du sabot (son arc, pas sa projection)
	var zs: PackedFloat32Array = PackedFloat32Array()
	var ls: PackedFloat32Array = PackedFloat32Array()
	var lt: float = 0.0
	var ns: int = 120
	for j in range(ns + 1):
		var zj: float = lerpf(z0 + 0.6, z1 - 0.6, float(j) / ns)
		if j > 0:
			lt += Vector2(zj - zs[j - 1], float(y_c.call(zj, montee)) - float(y_c.call(zs[j - 1], montee))).length()
		zs.append(zj)
		ls.append(lt)
	var ng: int = maxi(3, int(lt / 2.4) + 1)
	var jj: int = 0
	for k4 in range(ng):
		var lk: float = lt * float(k4) / (ng - 1)
		while jj < ns - 1 and ls[jj + 1] < lk:
			jj += 1
		var zg: float = lerpf(zs[jj], zs[jj + 1], clampf((lk - ls[jj]) / maxf(ls[jj + 1] - ls[jj], 1e-6), 0.0, 1.0))
		var y_cz: float = float(y_c.call(zg, montee))
		var yg: float = y_cz + VehiculeRemontee.Y_TRACTEUR_3S + surhausse_tracteur - 0.03 - 0.21
		RemonteeKit.galet(self, Vector3(x0, yg, zg), 0.21)
		# axe d'une joue à l'autre, moyeux contre les joues
		RemonteeKit.cylindre(self, 0.03, 0.03, ecart_porteurs, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x0, yg, zg)), "acier_noir", 8)
		for sxc in [-0.5, 0.5]:
			RemonteeKit.cylindre(self, 0.07, 0.07, 0.04, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x0 + sxc * (ecart_porteurs - 0.10), yg, zg)), "galva_pylone", 10)


## Tête en T : traverse sous les poutres, centre qui monte au portique, haubans jusqu'à son bout.
func _tete(z: float, y_c: Callable, m: String) -> void:
	var y: float = float(y_c.call(z))
	var xe: float = voie * 0.5 + 0.7
	RemonteeKit.poutre(self, Vector3(-xe + 0.4, y - DESSOUS_POUTRE - 0.15, z), Vector3(xe - 0.4, y - DESSOUS_POUTRE - 0.15, z), 0.30, 0.20, m)
	for sx in [-1.0, 1.0]:
		# jambes de la traverse aux joues du sabot (la poutre pleine portait les joues)
		var y_s: float = float(y_c.call(z, signf(sx) == signf(x_montee)))
		for kj in [-0.5, 0.5]:
			var xj: float = sx * voie * 0.5 + kj * ecart_porteurs
			RemonteeKit.poutre(self, Vector3(xj, y - DESSOUS_POUTRE - 0.15, z), Vector3(xj, y_s - 0.95, z), 0.14, 0.14, m)
		var bas: Vector3 = Vector3(sx * X_TETE, y - DESSOUS_POUTRE, z)
		var haut: Vector3 = Vector3(sx * X_TETE, y + 2.5, z)
		RemonteeKit.poutre(self, bas, haut, 0.18, 0.18, m)
		RemonteeKit.poutre(self, Vector3(sx * X_TETE, y - 0.8, z), Vector3(sx * (voie * 0.5 - 1.40), y + 2.5, z), 0.10, 0.10, m)
		RemonteeKit.poutre(self, Vector3(sx * X_TETE, y + 0.6, z), Vector3(-sx * X_TETE, y + 2.5, z), 0.08, 0.08, m)
	RemonteeKit.poutre(self, Vector3(-xe, y + 2.55, z), Vector3(xe, y + 2.55, z), 0.26, 0.22, m)


## Deux pieds d'une rangée de l'ouvrage, croisillons dans son plan.
func _rang_ouvrage(z: float, y_c: Callable, m: String) -> void:
	var y_t: float = float(y_c.call(z)) - DESSOUS_POUTRE - 0.25
	var pieds: Array = []
	for sx in [-1.0, 1.0]:
		var y_b: float = _sol(sx * X_PIED, z)
		RemonteeKit.boite_en(self, Vector3(1.2, 0.8, 1.2), Vector3(sx * X_PIED, y_b, z), "beton")
		var a: Vector3 = Vector3(sx * X_PIED, y_b + 0.4, z)
		var b: Vector3 = Vector3(sx * X_TETE, y_t, z)
		RemonteeKit.poutre(self, a, b, 0.24, 0.24, m)
		pieds.append([a, b])
		# hauban de la traverse, sous la poutre et hors du passage des cabines
		RemonteeKit.poutre(self, a.lerp(b, 0.72), Vector3(sx * (voie * 0.5 - 1.75), y_t, z), 0.12, 0.12, m)
	var n: int = maxi(2, int((y_t - (pieds[0][0] as Vector3).y) / 4.0))
	for k in range(n):
		var u0: float = float(k) / n
		var u1: float = float(k + 1) / n
		var g0: Vector3 = (pieds[0][0] as Vector3).lerp(pieds[0][1], u0)
		var g1: Vector3 = (pieds[0][0] as Vector3).lerp(pieds[0][1], u1)
		var d0: Vector3 = (pieds[1][0] as Vector3).lerp(pieds[1][1], u0)
		var d1: Vector3 = (pieds[1][0] as Vector3).lerp(pieds[1][1], u1)
		RemonteeKit.poutre(self, g0, d1, 0.09, 0.09, m)
		RemonteeKit.poutre(self, d0, g1, 0.09, 0.09, m)
		RemonteeKit.poutre(self, g1, d1, 0.11, 0.11, m)


## Entre deux rangées : longrine haute et grand croisillon de tubes, de chaque côté.
func _entre_rangs(z0: float, z1: float, y_c: Callable, m: String) -> void:
	for sx in [-1.0, 1.0]:
		var y0: float = float(y_c.call(z0)) - DESSOUS_POUTRE - 0.25
		var y1: float = float(y_c.call(z1)) - DESSOUS_POUTRE - 0.25
		var b0: float = _sol(sx * X_PIED, z0) + 0.4
		var b1: float = _sol(sx * X_PIED, z1) + 0.4
		var hb: Vector3 = Vector3(sx * lerpf(X_PIED, X_TETE, 0.45), lerpf(b0, y0, 0.45), z0)
		var hc: Vector3 = Vector3(sx * lerpf(X_PIED, X_TETE, 0.45), lerpf(b1, y1, 0.45), z1)
		RemonteeKit.poutre(self, Vector3(sx * X_TETE, y0, z0), Vector3(sx * X_TETE, y1, z1), 0.14, 0.14, m)
		RemonteeKit.poutre(self, hb, hc, 0.11, 0.11, m)
		RemonteeKit.poutre(self, hb, Vector3(sx * X_TETE, y1, z1), 0.10, 0.10, m)
		RemonteeKit.poutre(self, Vector3(sx * X_TETE, y0, z0), hc, 0.10, 0.10, m)
		RemonteeKit.poutre(self, hb, Vector3(sx * X_PIED, b1, z1), 0.10, 0.10, m)
		RemonteeKit.poutre(self, Vector3(sx * X_PIED, b0, z0), hc, 0.10, 0.10, m)


## Escalier en zigzag, entre les pieds d'une travée.
func _escalier(z: float, y_c: Callable, m: String) -> void:
	var y_b: float = _sol(0.0, z) + 0.2
	var y_t: float = float(y_c.call(z)) - 1.0
	var n: int = maxi(2, int((y_t - y_b) / 2.6))
	for k in range(n):
		var ya: float = lerpf(y_b, y_t, float(k) / n)
		var yb: float = lerpf(y_b, y_t, float(k + 1) / n)
		var s: float = 1.0 if k % 2 == 0 else -1.0
		RemonteeKit.poutre(self, Vector3(0.45 * s, ya, z - s * 1.1), Vector3(0.45 * s, yb, z + s * 1.1), 0.70, 0.05, "caillebotis")
		RemonteeKit.boite_en(self, Vector3(1.7, 0.04, 0.8), Vector3(0, yb, z + s * 1.4), "caillebotis")
		RemonteeKit.barre(self, Vector3(0.82 * s, ya + 1.0, z - s * 1.1), Vector3(0.82 * s, yb + 1.0, z + s * 1.1), 0.02, "galva", 5)
		RemonteeKit.barre(self, Vector3(0.82 * s, yb, z + s * 1.4), Vector3(0.82 * s, yb + 1.0, z + s * 1.1), 0.02, "galva", 5)


## P1 et P2 : fût à quatre montants, sur ses plots.
## Pylône de 3S d'après un modèle 3D acheté (Modeles3D, res://modeles_prives/, hors dépôt ; sans lui, le dessin) :
## treillis à 4 pieds ancrés, découpé en trois pièces — tête (traverses, plate-forme, portique ; les poutres de sabot
## restent celles du moteur, qui suivent le câble), module (une travée en croix du fût, 2,70 m) et ancrage (pied d'une
## membrure). Fût : modules empilés en nombre entier depuis la tête, le dernier ajusté (0,5 à 1,5 fois) et tiré
## jusqu'aux ancrages, chacun sur le relief à sa propre altitude ; membrures écartées avec la descente (fruit du modèle).
const MODELE_PYLONE_3S: String = "pylone_3s"
const H_MODULE_3S: float = 2.70
## Bas de la tête sous le câble (haut du fût).
const Y_BAS_TETE_3S: float = -3.54
const H_ANCRAGE_3S: float = 0.60
## Membrures en haut du fût (demi-écarts, x en travers, z le long) et fruit (élargissement des demi-écarts par mètre
## de descente), mesurés sur le modèle.
const MEMBRURE_3S: Vector2 = Vector2(2.15, 1.70)
const FRUIT_3S: Vector2 = Vector2(0.094, 0.138)


func _ecart_3s(d: float) -> Vector2:
	return MEMBRURE_3S + FRUIT_3S * maxf(d, 0.0)


func _pylone_3s_glb(y_c: Callable, m: String) -> void:
	var mm: Dictionary = Modeles3D.maillages(MODELE_PYLONE_3S)
	var mat: Material = RemonteeKit.mat(m)
	var habille := func(nom: String) -> ArrayMesh:
		return Modeles3D.habiller(mm[nom], func(_n: String) -> Material: return mat)
	var y0: float = float(y_c.call(0.0))
	var yh: float = y0 + Y_BAS_TETE_3S
	var tete: MeshInstance3D = MeshInstance3D.new()
	tete.name = "Tete3S"
	tete.mesh = habille.call("tete")
	tete.position = Vector3(0, y0, 0)
	add_child(tete)
	# coins : position selon la descente, descente selon le sol au coin (deux passes)
	var plots: bool = forme == "plots"
	var coins: Array = []
	var d_moy: float = yh - _sol(0.0, 0.0)
	for passe in range(2):
		coins.clear()
		var somme: float = 0.0
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var e: Vector2 = _ecart_3s(d_moy)
				var x: float = sx * e.x
				var z: float = sz * e.y
				var y_b: float = _sol(x, z)
				var y_a: float = y_b + (3.8 if plots else 0.5)          # dessus du plot ou du massif
				coins.append([x, z, y_b, y_a])
				somme += yh - (y_a + H_ANCRAGE_3S)
		d_moy = somme / 4.0
	# massifs (comme le dessin) et ancrages du modèle
	var anc: ArrayMesh = habille.call("ancrage")
	for c in coins:
		var x: float = c[0]
		var z: float = c[1]
		if plots:
			RemonteeKit.cylindre(self, 0.72, 0.72, 4.3, Transform3D(Basis.IDENTITY, Vector3(x, float(c[2]) + 1.65, z)), "beton", 14)
			RemonteeKit.cylindre(self, 0.86, 0.86, 2.3, Transform3D(Basis.IDENTITY, Vector3(x, float(c[2]) + 0.65, z)), "matelas_piste", 14)
		else:
			RemonteeKit.cylindre(self, 0.75, 0.75, 1.0, Transform3D(Basis.IDENTITY, Vector3(x, float(c[2]), z)), "beton", 12)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = anc
		mi.transform = Transform3D(Basis.from_scale(Vector3(signf(x), 1.0, signf(z))), Vector3(x, float(c[3]), z))
		add_child(mi)
	# fût : modules empilés depuis la tête, le dernier tiré jusqu'au haut des ancrages (interpolation des 4 coins)
	var n: int = maxi(1, roundi(d_moy / H_MODULE_3S))
	var src: Array = (mm["module"] as Mesh).surface_get_arrays(0)
	var V0: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var N0: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var I0: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var V: PackedVector3Array = PackedVector3Array()
	var N: PackedVector3Array = PackedVector3Array()
	var I: PackedInt32Array = PackedInt32Array()
	for k in range(n):
		var y_haut: float = yh - k * H_MODULE_3S
		var base: int = V.size()
		for i in range(V0.size()):
			var p: Vector3 = V0[i]
			var t: float = p.y / H_MODULE_3S                  # 0 en bas du module, 1 en haut
			var y: float = y_haut - (1.0 - t) * H_MODULE_3S
			if k == n - 1:
				# bas du dernier module sur le haut des ancrages, coin par coin
				var u: float = clampf(0.5 + 0.5 * p.x / MEMBRURE_3S.x, 0.0, 1.0)
				var w: float = clampf(0.5 + 0.5 * p.z / MEMBRURE_3S.y, 0.0, 1.0)
				var g: float = lerpf(lerpf(float(coins[0][3]), float(coins[1][3]), w),
					lerpf(float(coins[2][3]), float(coins[3][3]), w), u) + H_ANCRAGE_3S
				y = lerpf(g, y_haut, t)
			var e: Vector2 = _ecart_3s(yh - y)
			V.append(Vector3(p.x * e.x / MEMBRURE_3S.x, y, p.z * e.y / MEMBRURE_3S.y))
			N.append(N0[i])
		for j in I0:
			I.append(base + j)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_INDEX] = I
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	var fut: MeshInstance3D = MeshInstance3D.new()
	fut.name = "Fut3S"
	fut.mesh = am
	add_child(fut)


func _fut_3s(y_c: Callable, m: String) -> void:
	var b0: float = 5.5
	var y_t: float = float(y_c.call(0.0)) - DESSOUS_POUTRE - 0.25
	var plots: bool = forme == "plots"
	var pieds: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = sx * b0 * 0.5
			var z: float = sz * b0 * 0.5
			var y_b: float = _sol(x, z)
			var y_h: float = y_b + 0.5
			if plots:
				# gros plot de béton, et autour de son pied le matelas de protection contre lequel un skieur
				# qui sort de la piste viendrait s'écraser
				RemonteeKit.cylindre(self, 0.72, 0.72, 4.3, Transform3D(Basis.IDENTITY, Vector3(x, y_b + 1.65, z)), "beton", 14)
				RemonteeKit.cylindre(self, 0.86, 0.86, 2.3, Transform3D(Basis.IDENTITY, Vector3(x, y_b + 0.65, z)), "matelas_piste", 14)
				y_h = y_b + 3.8
			else:
				RemonteeKit.cylindre(self, 0.75, 0.75, 1.0, Transform3D(Basis.IDENTITY, Vector3(x, y_b, z)), "beton", 12)
			var a: Vector3 = Vector3(x, y_h, z)
			var b: Vector3 = Vector3(sx * X_TETE, y_t, sz * 1.2)
			RemonteeKit.poutre(self, a, b, 0.22, 0.22, m)
			pieds.append([a, b])
	# ordre des faces autour du fût : 0 (−,−), 1 (−,+), 3 (+,+), 2 (+,−)
	var tour: Array = [0, 1, 3, 2]
	var y_moy: float = ((pieds[0][0] as Vector3).y + (pieds[3][0] as Vector3).y) * 0.5
	var n: int = maxi(3, int((y_t - y_moy) / 4.0))
	for f in range(4):
		var pa: Array = pieds[tour[f]]
		var pb: Array = pieds[tour[(f + 1) % 4]]
		for k in range(n):
			var a0: Vector3 = (pa[0] as Vector3).lerp(pa[1], float(k) / n)
			var a1: Vector3 = (pa[0] as Vector3).lerp(pa[1], float(k + 1) / n)
			var b0p: Vector3 = (pb[0] as Vector3).lerp(pb[1], float(k) / n)
			var b1p: Vector3 = (pb[0] as Vector3).lerp(pb[1], float(k + 1) / n)
			RemonteeKit.poutre(self, a0, b1p, 0.09, 0.09, m)
			RemonteeKit.poutre(self, b0p, a1, 0.09, 0.09, m)
			RemonteeKit.poutre(self, a1, b1p, 0.11, 0.11, m)


## Fût en treillis carré de b0 (base) à b1 (sommet), sur une hauteur h.
func _fut(b0: float, b1: float, h: float, m: String) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(self, Vector3(1.4, 0.8, 1.4), Vector3(sx * b0 * 0.5, -0.2, sz * b0 * 0.5), "beton")
			RemonteeKit.poutre(self, Vector3(sx * b0 * 0.5, 0.2, sz * b0 * 0.5), Vector3(sx * b1 * 0.5, h, sz * b1 * 0.5), 0.24, 0.24, m)
	var n_p: int = maxi(3, int(h / 4.0))
	for i in range(n_p):
		var ya: float = 0.2 + (h - 0.2) * float(i) / n_p
		var yb: float = 0.2 + (h - 0.2) * float(i + 1) / n_p
		var ba: float = lerpf(b0, b1, ya / h) * 0.5
		var bb: float = lerpf(b0, b1, yb / h) * 0.5
		for face in range(4):
			var a: float = PI * 0.5 * face
			var u: Vector3 = Vector3(cos(a), 0, sin(a))
			var v: Vector3 = Vector3(-sin(a), 0, cos(a))
			var p1: Vector3 = (u + v) * ba + Vector3(0, ya, 0)
			var p2: Vector3 = (u - v) * ba + Vector3(0, ya, 0)
			var p3: Vector3 = (u + v) * bb + Vector3(0, yb, 0)
			var p4: Vector3 = (u - v) * bb + Vector3(0, yb, 0)
			RemonteeKit.poutre(self, p1, p4, 0.09, 0.09, m)
			RemonteeKit.poutre(self, p2, p3, 0.09, 0.09, m)
			RemonteeKit.poutre(self, p3, p4, 0.11, 0.11, m)


## Pylône de téléphérique va-et-vient (photos de la Grande Motte) : fût
## carré élancé (base 0,15 h), évasement en tête jusqu'à la voie, poutre de
## tête en caisson, un sabot par voie avec ses galets de tracteur, échelle,
## plate-forme et portique de levage au-dessus des sabots.
func _construire_vav() -> void:
	# Pylône de téléphérique va-et-vient, refait d'après les photos d'utilisateur du 11/11/2026 (Grande Motte, de
	# profil et depuis la cabine ; « il manque la partie supérieure, le truc pour empêcher la collision de la
	# cabine avec le pylône en cas de vent, le treillis, la forme, la largeur ») :
	#  - fût de quatre membrures droites, large au pied, étroit en travers dans sa partie haute (voie de 6,1 m,
	#    cabines de 3 m : la paroi intérieure passe à 1,5 m de l'axe), presque droit dans le sens de la ligne ;
	#    ceintures, croix de Saint-André sur chaque face, contreventement en plan, échelle au milieu ;
	#  - tête : deux fermes en travers sous les poutres de sabot, porte-à-faux le long de la ligne, passerelles
	#    côté intérieur ; au-dessus des porteurs, quelques potelets seulement (pas de portique : photos) ;
	#  - guides anti-collision : lisses verticales le long du passage des cabines, becs recourbés aux bouts ;
	#  - sabots de 12 m cintrés de toute la déviation, sur la tête.
	# Rien ne passe dans le gabarit du chariot (|x − x0| < 0,6 m au-dessus de −0,3 m), du bras de suspente
	# (x0 + 0,85 m, à l'extérieur) ni de la cabine (|x − x0| < 1,55 m sous le toit, 5,2 m sous les porteurs).
	var m: String = matiere_fut
	var yc: float = hauteur_porteurs()                # porteurs sur le sabot
	var x0: float = voie * 0.5
	var y_s: float = yc - 1.2                         # dessus de la tête (= hauteur)
	var yt: float = yc - 4.2                          # haut du fût
	# cotes relevées sur les photos (cabine de 6,4 m pour étalon) : fût droit, ~10 m au pied et ~9 m en tête
	# dans le sens de la ligne ; en travers ~9,5 m au pied et ~2,6 m en tête — borné pour que le fût reste à
	# 0,45 m au moins de la paroi intérieure des cabines (x0 − 1,5) jusqu'à leur bas (yc − 8,6)
	var bx1: float = 2.6
	var y_cb: float = yc - 8.6
	# (Aiguille du Midi : 0,8 m, l'écran de guidage pris dedans)
	var w_cb: float = 2.0 * (x0 - 1.5 - (0.8 if tete_midi != "" else 0.45))
	var bx0: float = 9.5
	if y_cb > 0.5 and y_cb < yt:
		bx0 = minf(bx0, (w_cb * yt - bx1 * y_cb) / (yt - y_cb))
	bx0 = maxf(bx0, bx1 + 1.0)
	var bz0: float = fut_ligne.x
	var bz1: float = fut_ligne.y
	# « portique » : jambes très écartées sous un genou pris sous le bas des cabines (le fût au-dessus reste celui du
	# gabarit) ; pied ESTIMÉ à 0,5 fois la hauteur du fût en travers, 0,4 fois dans le sens de la ligne
	var y_genou: float = -1.0
	var pied: Vector2 = Vector2(bx0, bz0)
	if tete_midi == "portique" and y_cb > 4.0:
		y_genou = minf(y_cb - 1.0, yt * 0.6)
		pied = Vector2(maxf(bx0, 0.5 * yt), maxf(bz0, 0.4 * yt))
	var demi := func(y: float) -> Vector2:
		var u: float = clampf(y / yt, 0.0, 1.0)
		var dd: Vector2 = Vector2(lerpf(bx0, bx1, u), lerpf(bz0, bz1, u))
		if y_genou > 0.0 and y < y_genou:
			var g: Vector2 = Vector2(lerpf(bx0, bx1, y_genou / yt), lerpf(bz0, bz1, y_genou / yt))
			dd = pied.lerp(g, clampf(y / y_genou, 0.0, 1.0))
		return dd * 0.5
	var coin := func(sx: float, sz: float, y: float) -> Vector3:
		var h: Vector2 = demi.call(y)
		return Vector3(sx * h.x, y, sz * h.y)
	var COINS: Array = [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
	# niveaux des ceintures
	var niv: Array = [0.0]
	var n1: int = maxi(3, int(ceil(yt / 2.8)))
	for k in range(1, n1 + 1):
		niv.append(yt * float(k) / n1)
	if y_genou > 0.0:
		# ceinture au genou (la membrure y casse)
		var kg0: int = 1
		while kg0 < niv.size() and float(niv[kg0]) < y_genou:
			kg0 += 1
		if absf(float(niv[kg0 - 1]) - y_genou) > 0.8 and absf(float(niv[mini(kg0, niv.size() - 1)]) - y_genou) > 0.8:
			niv.insert(kg0, y_genou)
	# membrures (au pied : massif de béton au terrain)
	for c in COINS:
		var pb: Vector3 = coin.call(c[0], c[1], 0.0)
		var y_b: float = _sol(pb.x, pb.z)
		RemonteeKit.poutre(self, Vector3(pb.x, y_b, pb.z), coin.call(c[0], c[1], niv[1]), 0.32, 0.32, m)
		for i in range(1, niv.size() - 1):
			RemonteeKit.poutre(self, coin.call(c[0], c[1], niv[i]), coin.call(c[0], c[1], niv[i + 1]), 0.30, 0.30, m)
		RemonteeKit.boite_en(self, Vector3(1.2, 1.0, 1.2), Vector3(pb.x, y_b - 0.1, pb.z), "beton")
		RemonteeKit.boite_en(self, Vector3(0.7, 0.12, 0.7), Vector3(pb.x, y_b + 0.46, pb.z), m)
	# ceintures, croix de Saint-André, contreventement en plan
	for i3 in range(1, niv.size()):
		var ya: float = niv[i3 - 1]
		var yb: float = niv[i3]
		for f in range(4):
			var c0: Array = COINS[f]
			var c1: Array = COINS[(f + 1) % 4]
			RemonteeKit.poutre(self, coin.call(c0[0], c0[1], yb), coin.call(c1[0], c1[1], yb), 0.16, 0.16, m)
			var a0: Vector3 = coin.call(c0[0], c0[1], ya)
			var a1: Vector3 = coin.call(c1[0], c1[1], ya)
			var b0: Vector3 = coin.call(c0[0], c0[1], yb)
			var b1: Vector3 = coin.call(c1[0], c1[1], yb)
			RemonteeKit.poutre(self, a0, b1, 0.11, 0.11, m)
			RemonteeKit.poutre(self, a1, b0, 0.11, 0.11, m)
		if i3 % 2 == 0:
			var s0: Array = COINS[i3 % 4]
			var s1: Array = COINS[(i3 + 2) % 4]
			RemonteeKit.poutre(self, coin.call(s0[0], s0[1], yb), coin.call(s1[0], s1[1], yb), 0.10, 0.10, m)
	# échelle au milieu du fût, paliers de repos ; prenable (retour d'utilisateur du 12/11/2026)
	# (jusqu'aux passerelles de la tête, pas seulement au haut du fût 3 m dessous : « on ne peut pas grimper jusqu'en
	# haut », retour d'utilisateur du 18/11/2026) ; montants prolongés en main courante au-dessus du palier
	var y_e: float = 0.4
	var y_h: float = yc - 1.2
	a_echelle = true
	echelle_bas = Vector3(0, y_e, 0)
	echelle_haut = Vector3(0, y_h, 0)
	RemonteeKit.barre(self, Vector3(-0.2, y_e, 0), Vector3(-0.2, y_h + 1.0, 0), 0.025, "galva", 6)
	RemonteeKit.barre(self, Vector3(0.2, y_e, 0), Vector3(0.2, y_h + 1.0, 0), 0.025, "galva", 6)
	var y_r: float = y_e
	while y_r < y_h:
		RemonteeKit.barre(self, Vector3(-0.2, y_r, 0), Vector3(0.2, y_r, 0), 0.016, "galva", 4)
		y_r += 0.35
	for i4 in range(2, niv.size() - 1, 3):
		RemonteeKit.boite_en(self, Vector3(1.0, 0.04, 1.0), Vector3(0, float(niv[i4]), 0.0), "caillebotis")
	# palier en haut de l'échelle, en travers, jusqu'aux passerelles intérieures (au droit de l'échelle, z = 0 : la
	# tête n'y est pas décalée par la pente du sabot) ; trémie ouverte devant l'échelle
	var xi0: float = voie * 0.5 - 1.9
	for sxp in [-1.0, 1.0]:
		RemonteeKit.boite_en(self, Vector3(xi0 - 0.3, 0.05, 1.0), Vector3(sxp * (0.3 + (xi0 - 0.3) * 0.5), y_h - 0.05, 0.0), "caillebotis")
	RemonteeKit.boite_en(self, Vector3(0.6, 0.05, 0.5), Vector3(0, y_h - 0.05, -0.45), "caillebotis")
	# --- tête --------------------------------------------------------------------------------------------
	# La tête suit la pente du sabot (retour d'utilisateur du 16/11/2026 : « une structure du pylône traverse la bande
	# de roulement » — tête horizontale sous un sabot incliné de la pente de la ligne : côté aval, fermes et poutres
	# coupaient les porteurs et le passage du chariot). Chaque point est décalé en hauteur de −z·tan(pente), en entier
	# au niveau de la tête et au-dessus, pas du tout au sommet du fût.
	var tg_p: float = tan(pente)
	var th_ := func(v: Vector3) -> Vector3:
		return Vector3(v.x, v.y - v.z * tg_p * clampf((v.y - yt) / maxf(y_s - 0.25 - yt, 0.1), 0.0, 1.0), v.z)
	var tp_ := func(a: Vector3, b: Vector3, w: float, e: float, mm: String) -> void:
		RemonteeKit.poutre(self, th_.call(a), th_.call(b), w, e, mm)
	var tb_ := func(a: Vector3, b: Vector3, r: float, mm: String, seg: int = 8) -> void:
		RemonteeKit.barre(self, th_.call(a), th_.call(b), r, mm, seg)
	var ls: float = l_sabot
	var lt: float = ls * 0.85
	var zt: float = bz1 * 0.5
	var xb: float = x0 + 0.45                         # bout des fermes (le bras passe à x0 + 0,7 et au-delà)
	var y_bc: float = yc - 3.4                        # membrure basse au droit des voies (garde-corps du toit à yc − 4,2)
	for sz in [-1.0, 1.0]:
		var z: float = sz * zt
		tp_.call(Vector3(-xb, y_s, z), Vector3(xb, y_s, z), 0.32, 0.45, m)
		for sx in [-1.0, 1.0]:
			var pt: Vector3 = Vector3(sx * bx1 * 0.5, yt, z)
			var pe: Vector3 = Vector3(sx * xb, y_bc, z)
			tp_.call(pt, pe, 0.24, 0.24, m)
			tp_.call(pe, Vector3(sx * xb, y_s, z), 0.20, 0.20, m)
			# montants et diagonales de la ferme
			for u in [0.35, 0.7]:
				var q: Vector3 = pt.lerp(pe, u)
				tp_.call(q, Vector3(q.x, y_s, z), 0.12, 0.12, m)
				tp_.call(pt.lerp(pe, u - 0.35), Vector3(q.x, y_s, z), 0.10, 0.10, m)
			tp_.call(Vector3(sx * bx1 * 0.5, yt, z), Vector3(sx * bx1 * 0.5, y_s, z), 0.16, 0.16, m)
		tp_.call(Vector3(-bx1 * 0.5, yt, z), Vector3(bx1 * 0.5, y_s, z), 0.12, 0.12, m)
	for sx2 in [-1.0, 1.0]:
		var xv: float = sx2 * (x0 - dx_porteur)
		# poutre longitudinale sous le sabot, et porte-à-faux le long de la ligne (membrure basse et diagonales)
		tp_.call(Vector3(xv, y_s, -lt * 0.5), Vector3(xv, y_s, lt * 0.5), 0.40, 0.55, m)
		for sz2 in [-1.0, 1.0]:
			var pa: Vector3 = Vector3(xv, y_bc, sz2 * zt)
			var pz: Vector3 = Vector3(xv, y_s - 0.25, sz2 * lt * 0.5)
			tp_.call(pa, pz, 0.20, 0.20, m)
			for u3 in [0.33, 0.66]:
				var q3: Vector3 = pa.lerp(pz, u3)
				tp_.call(q3, Vector3(xv, y_s, q3.z), 0.10, 0.10, m)
				tp_.call(pa.lerp(pz, u3 - 0.33), Vector3(xv, y_s, q3.z), 0.08, 0.08, m)
		# passerelle côté intérieur, le long de la ligne, au-delà des sabots ; et cadre bas en porte-à-faux
		var xi: float = sx2 * (x0 - 1.9)                 # en dedans de la paroi des cabines (x0 − 1,5)
		var lc: float = ls + 3.0
		tp_.call(Vector3(xi, y_s - 0.05, -lc * 0.5), Vector3(xi, y_s - 0.05, lc * 0.5), 0.8, 0.05, "caillebotis")
		tp_.call(Vector3(xi, y_s - 0.2, -lc * 0.5), Vector3(xi, y_s - 0.2, lc * 0.5), 0.14, 0.22, m)
		tb_.call(Vector3(xi - sx2 * 0.4, y_s + 1.1, -lc * 0.5), Vector3(xi - sx2 * 0.4, y_s + 1.1, lc * 0.5), 0.025, "galva", 6)
		for kz in range(7):
			var zz: float = lerpf(-lc * 0.5, lc * 0.5, float(kz) / 6.0)
			tb_.call(Vector3(xi - sx2 * 0.4, y_s, zz), Vector3(xi - sx2 * 0.4, y_s + 1.1, zz), 0.022, "galva", 6)
		for zz2 in [-zt, zt]:
			tp_.call(Vector3(sx2 * bx1 * 0.5, y_s - 0.2, zz2), Vector3(xi, y_s - 0.2, zz2), 0.12, 0.12, m)
		var lb: float = ls + 4.0
		var y_lb: float = yc - 4.6
		tp_.call(Vector3(xi, y_lb, -lb * 0.5), Vector3(xi, y_lb, lb * 0.5), 0.16, 0.16, m)
		for sz3 in [-1.0, 1.0]:
			tp_.call(Vector3(sx2 * bx1 * 0.5, yt, sz3 * zt), Vector3(xi, y_lb, sz3 * lb * 0.5), 0.14, 0.14, m)
			tp_.call(Vector3(xi, y_lb, sz3 * lb * 0.5), Vector3(xi, y_s - 0.2, sz3 * (ls + 3.0) * 0.5), 0.10, 0.10, m)
		# au-dessus des porteurs (photos RM.net du pylône 1, de profil et depuis la cabine ; retours d'utilisateur du
		# 16/11/2026 : « la cage en métal au-dessus de la bande de roulement, ça n'existe pas », puis « il y a une
		# structure au sommet du pylône que tu ne reproduis pas ») : pas de cadre le long de la voie, mais une couronne
		# au centre du pylône — quatre poteaux entre les voies et deux poutres de levage EN TRAVERS, qui débordent
		# au-dessus de chaque sabot, 2,3 m au-dessus des porteurs ; posée après la boucle (voir plus bas).
		var y_cour: float = yc + 2.3
		for zm in [-1.6, 1.6]:
			tp_.call(Vector3(xi, y_s, zm), Vector3(xi, y_cour, zm), 0.16, 0.16, m)
			# jambe de force vers le bout de la poutre, au-dessus de la voie
			tp_.call(Vector3(xi, y_s + 1.1, zm), Vector3(sx2 * (x0 + 0.2), y_cour - 0.12, zm), 0.08, 0.08, m)
		tp_.call(Vector3(xi, y_cour, -1.6), Vector3(xi, y_cour, 1.6), 0.12, 0.12, m)
		tp_.call(Vector3(xi, y_s + 0.2, -1.6), Vector3(xi, y_cour, 1.6), 0.07, 0.07, m)
		# guides anti-collision : lisses le long du passage des cabines, à 0,25 m des faces du fût, becs
		# recourbés vers l'axe aux deux bouts
		var yg0: float = yc - 8.0
		var yg1: float = yc - 5.6
		var lg2: float = bz1 + 4.0
		if tete_midi != "":
			_ecran_midi(sx2, demi, yc, bz1, m)
			continue
		var xg0: float = sx2 * (float((demi.call(yg0) as Vector2).x) + 0.25)
		var xg1: float = sx2 * (float((demi.call(yg1) as Vector2).x) + 0.25)
		for gg in [[yg0, xg0], [yg1, xg1]]:
			var pts: PackedVector3Array = PackedVector3Array()
			for kk in range(13):
				var w: float = lerpf(-1.0, 1.0, float(kk) / 12.0)
				var bec: float = maxf(absf(w) - 0.7, 0.0) / 0.3
				pts.append(th_.call(Vector3(float(gg[1]) - sx2 * 0.45 * bec * bec, float(gg[0]), w * lg2 * 0.5)))
			RemonteeKit.tube(self, pts, 0.07, m, 8)
		for zg in [-lg2 * 0.35, 0.0, lg2 * 0.35]:
			tp_.call(Vector3(xg0, yg0, zg), Vector3(xg1, yg1, zg), 0.09, 0.09, m)
		for sz4 in [-1.0, 1.0]:
			for gy in [[yg0, xg0], [yg1, xg1]]:
				var hc: Vector2 = demi.call(float(gy[0]))
				tp_.call(Vector3(sx2 * hc.x, float(gy[0]), sz4 * hc.y), Vector3(float(gy[1]), float(gy[0]), sz4 * lg2 * 0.35), 0.10, 0.10, m)
	# couronne : poutres de levage en travers, de part et d'autre du centre, et mât d'antenne avec son échelle rouge
	for zc in [-1.6, 1.6]:
		tp_.call(Vector3(-x0 - 0.9, yc + 2.3, zc), Vector3(x0 + 0.9, yc + 2.3, zc), 0.20, 0.30, m)
	tp_.call(Vector3(0, yc + 2.3, -1.6), Vector3(0, yc + 2.3, 1.6), 0.10, 0.10, m)
	tb_.call(Vector3(0.0, yc + 2.3, 0.0), Vector3(0.0, yc + 4.6, 0.0), 0.03, "galva", 6)
	for se in [-0.15, 0.15]:
		tb_.call(Vector3(-0.9 + se, y_s + 0.3, 1.6), Vector3(-0.9 + se, yc + 2.9, 1.6), 0.018, "rouge_ressort", 4)
	# plate-forme entre les voies, garde-corps
	tp_.call(Vector3(0, y_s + 0.25, -(bz1 + 1.0) * 0.5), Vector3(0, y_s + 0.25, (bz1 + 1.0) * 0.5), 2.0 * (x0 - 1.75), 0.04, "caillebotis")
	if tete_midi != "":
		_tete_midi(tp_, tb_, th_, x0, y_s, yc, ls, bz1, m)
	# --- sabots : poutre cintrée de toute la déviation sous chaque paire de porteurs --------------------------
	var sab: Node3D = Node3D.new()
	sab.position = Vector3(0, yc, 0)
	sab.rotation.x = pente
	add_child(sab)
	var kappa: float = maxf(deviation, 0.004) / maxf(ls, 1.0)
	for sx in [-1.0, 1.0]:
		var x0b: float = sx * (x0 - dx_porteur)
		for kp in range(porteurs_par_voie):
			var xp: float = x0b + (kp - (porteurs_par_voie - 1) * 0.5) * ecart_porteurs
			var pts2: PackedVector3Array = PackedVector3Array()
			for i2 in range(17):
				var z2: float = lerpf(-ls * 0.5, ls * 0.5, float(i2) / 16.0)
				pts2.append(Vector3(xp, -PyloneRemontee.R_CABLE - 0.05 - kappa * z2 * z2 * 0.5, z2))
			RemonteeKit.tube(sab, pts2, 0.08, "acier_noir", 8)
		# une joue cintrée sous chaque porteur ; le tracteur (0,45 m sous les porteurs) file dans la fente entre
		# les deux, posé sur des galets à pas régulier (retour d'utilisateur du 12/11/2026 : « le câble fin ne
		# se pose pas aux galets mais passe au plafond » — un caisson plein l'avalait, galets 0,3 m plus bas)
		var e_j: float = (porteurs_par_voie - 1) * ecart_porteurs * 0.5
		for sj in ([-1.0, 1.0] if porteurs_par_voie > 1 else [0.0]):
			var arc: PackedVector3Array = PackedVector3Array()
			for i3b in range(17):
				var z3: float = lerpf(-ls * 0.48, ls * 0.48, float(i3b) / 16.0)
				arc.append(Vector3(x0b + sj * e_j, -0.42 - kappa * z3 * z3 * 0.5, z3))
			RemonteeKit.caisson(sab, arc, 0.60, 0.60, 0.22, m, Vector3.RIGHT)
		var r_t: float = 0.20
		var n_t: int = maxi(3, int(ls / 2.0) + 1)
		for k5 in range(n_t):
			var sz5: float = lerpf(-ls * 0.46, ls * 0.46, float(k5) / (n_t - 1))
			var yg: float = -0.45 - 0.02 - r_t - kappa * sz5 * sz5 * 0.5
			# galet à rayons, gardé hors de la fusion : il tourne avec le tracteur (retour d'utilisateur du 16/11/2026 :
			# « les galets ne tournent pas »)
			if _maillage_galet == null:
				_maillage_galet = RollerMesh.build_galet(true)
			var kg: float = r_t / RollerMesh.R_BANDE
			var gmi: MeshInstance3D = MeshInstance3D.new()
			gmi.name = "GaletTracteur"
			gmi.mesh = _maillage_galet
			gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gmi.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(x0b, yg, sz5))
			sab.add_child(gmi)
			mobiles.append(gmi)
			_galets.append([gmi, sx, r_t])
			if porteurs_par_voie > 1:
				# axe du galet d'une joue à l'autre
				RemonteeKit.cylindre(sab, 0.025, 0.025, 2.0 * e_j, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x0b, yg, sz5)), "acier_noir", 8)
		for sz6 in [-lt * 0.35, lt * 0.35]:
			# entretoise sous la fente, d'une joue à l'autre, puis la jambe jusqu'à la tête
			RemonteeKit.boite_en(sab, Vector3(2.0 * e_j + 0.22, 0.14, 0.30), Vector3(x0b, -0.97 - kappa * sz6 * sz6 * 0.5, sz6), m)
			RemonteeKit.poutre(sab, Vector3(x0b, -0.98 - kappa * sz6 * sz6 * 0.5, sz6), Vector3(x0b, (y_s - yc) * cos(pente), sz6), 0.30, 0.30, m)


## Écran de guidage en tôle (Aiguille du Midi, 1er tronçon) le long du passage des cabines côté `sx`, à la hauteur de
## leur caisse : bande cintrée à 0,15 m des faces du fût, bouts recourbés vers l'axe, consoles jusqu'au fût. « console » :
## grand écran (2,0 m de haut, 5 m de plus que la tête), juste sous la tête ; sinon petit (1,2 m, 2 m de plus), à
## mi-hauteur de la caisse. Cotes ESTIMÉES (photos).
func _ecran_midi(sx: float, demi: Callable, yc: float, bz1: float, m: String) -> void:
	var grand: bool = tete_midi == "console"
	var hh: float = 2.0 if grand else 1.2
	var y_m: float = yc - (6.4 if grand else 7.0)              # milieu de l'écran (caisse : yc − 5,2 à yc − 8,6)
	var lg: float = bz1 + (5.0 if grand else 2.0)
	var xe: float = sx * (float((demi.call(y_m - hh * 0.5) as Vector2).x) + 0.15)
	var pts: Array = []
	for k in range(17):
		var w: float = lerpf(-1.0, 1.0, float(k) / 16.0)
		var bec: float = maxf(absf(w) - 0.72, 0.0) / 0.28
		pts.append(Vector3(xe - sx * 0.8 * bec * bec, y_m, w * lg * 0.5))
	for k2 in range(16):
		RemonteeKit.poutre(self, pts[k2], pts[k2 + 1], 0.04, hh, "peinture_gris")
		var bo: AABB = AABB(pts[k2] - Vector3(0.02, hh * 0.5, 0), Vector3(0.04, hh, 0)).expand(pts[k2 + 1] + Vector3(0.02, hh * 0.5, 0))
		gabarits.append(bo.expand(pts[k2 + 1] - Vector3(0.02, hh * 0.5, 0)))
	# lisses haute et basse au dos de la tôle, consoles jusqu'aux membrures
	for dy in [-hh * 0.5 + 0.1, hh * 0.5 - 0.1]:
		for k3 in range(16):
			RemonteeKit.poutre(self, pts[k3] + Vector3(-sx * 0.06, dy, 0), pts[k3 + 1] + Vector3(-sx * 0.06, dy, 0), 0.08, 0.10, m)
	for zc in [-lg * 0.3, 0.0, lg * 0.3]:
		for dy2 in [-hh * 0.5 + 0.1, hh * 0.5 - 0.1]:
			var hc: Vector2 = demi.call(y_m + dy2)
			var zf: float = clampf(zc, -hc.y, hc.y)
			RemonteeKit.poutre(self, Vector3(sx * hc.x, y_m + dy2, zf), Vector3(xe - sx * 0.08, y_m + dy2, zc), 0.10, 0.10, m)


## Tête des pylônes de l'Aiguille du Midi (voir `tete_midi`) : `tp_` / `tb_` posent poutres et barres dans le repère
## incliné de la tête. Rien dans le gabarit du chariot ni du bras (|x| entre x0 − 0,6 et x0 + 1,2 au-dessus de y_s) :
## passerelles extérieures au-delà de x0 + 1,4, portique sur poteaux à x0 + 1,6.
func _tete_midi(tp_: Callable, tb_: Callable, th_: Callable, x0: float, y_s: float, yc: float, ls: float, bz1: float, m: String) -> void:
	var lc: float = ls + 3.0
	var y_cour: float = yc + 2.3
	if tete_midi == "table":
		# contreventement en V au-dessus des sabots : du milieu de la tête aux poteaux de la couronne
		var xi: float = x0 - 1.9
		for zm in [-1.6, 1.6]:
			for sx in [-1.0, 1.0]:
				tp_.call(Vector3(0, y_s + 0.3, zm), Vector3(sx * xi, y_cour, zm), 0.12, 0.12, m)
		return
	# passerelles extérieures, caillebotis et garde-corps, SUSPENDUES aux poutres de levage prolongées au-dessus des
	# chariots (2,3 m au-dessus des porteurs) : rien en travers sous les porteurs entre x0 − 0,6 et x0 + 1,4, où passent
	# le chariot, le bras de suspente et la cabine (banc_pylones_midi : une console sous la voie coupait le passage du bras)
	var xa: float = x0 + 1.9                  # (0,4 m hors de la paroi des cabines, x0 + 1,52)
	var xb2: float = x0 + 3.0
	var y_p: float = y_s - 0.6
	for sx in [-1.0, 1.0]:
		var xm: float = sx * (xa + xb2) * 0.5
		tp_.call(Vector3(xm, y_p, -lc * 0.5), Vector3(xm, y_p, lc * 0.5), xb2 - xa, 0.05, "caillebotis")
		# (gabarits : passerelle, suspentes et garde-corps ; prolongement des poutres de levage)
		gabarits_tete.append(AABB(Vector3(sx * (xa - 0.08), y_p - 0.4, -lc * 0.5), Vector3.ZERO).expand(
			Vector3(sx * (xb2 + 0.1), y_cour + 0.2, lc * 0.5)))
		gabarits_tete.append(AABB(Vector3(sx * (x0 + 0.9), y_cour - 0.2, -1.8), Vector3.ZERO).expand(
			Vector3(sx * xb2, y_cour + 0.2, 1.8)))
		for xl in [xa, xb2]:
			tp_.call(Vector3(sx * xl, y_p - 0.15, -lc * 0.5), Vector3(sx * xl, y_p - 0.15, lc * 0.5), 0.14, 0.24, m)
			tb_.call(Vector3(sx * xl, y_p + 1.1, -lc * 0.5), Vector3(sx * xl, y_p + 1.1, lc * 0.5), 0.025, "galva", 6)
		tb_.call(Vector3(sx * xb2, y_p + 0.55, -lc * 0.5), Vector3(sx * xb2, y_p + 0.55, lc * 0.5), 0.018, "galva", 6)
		for kz in range(7):
			var zz: float = lerpf(-lc * 0.5, lc * 0.5, float(kz) / 6.0)
			for xl2 in [xa, xb2]:
				tb_.call(Vector3(sx * xl2, y_p, zz), Vector3(sx * xl2, y_p + 1.1, zz), 0.022, "galva", 6)
		for zm in [-1.6, 1.6]:
			# poutre de levage prolongée, suspentes jusqu'aux deux longerons, traverse sous le caillebotis
			tp_.call(Vector3(sx * (x0 + 0.9), y_cour, zm), Vector3(sx * xb2, y_cour, zm), 0.18, 0.26, m)
			for xl3 in [xa, xb2]:
				tp_.call(Vector3(sx * xl3, y_p - 0.15, zm), Vector3(sx * xl3, y_cour, zm), 0.12, 0.12, m)
			tp_.call(Vector3(sx * xa, y_p - 0.2, zm), Vector3(sx * xb2, y_p - 0.2, zm), 0.14, 0.18, m)
		for sz in [-1.0, 1.0]:
			# contreventement des longerons vers les suspentes
			tp_.call(Vector3(sx * xb2, y_p - 0.15, sz * lc * 0.5), Vector3(sx * xb2, y_cour, sz * 1.6), 0.08, 0.08, m)
	if tete_midi == "portique":
		# portique au-dessus de toute la tête : deux poteaux par côté hors des voies, traverses en haut
		var y_t: float = yc + 3.2
		var xp: float = xb2                       # (sur les longerons extérieurs des passerelles)
		for zm2 in [-1.8, 1.8]:
			for sx3 in [-1.0, 1.0]:
				tp_.call(Vector3(sx3 * xp, y_p, zm2), Vector3(sx3 * xp, y_t, zm2), 0.22, 0.22, m)
				gabarits_tete.append(AABB(Vector3(sx3 * xp - 0.11, y_p, zm2 - 0.11), Vector3(0.22, y_t - y_p, 0.22)))
			tp_.call(Vector3(-xp - 0.3, y_t, zm2), Vector3(xp + 0.3, y_t, zm2), 0.26, 0.34, m)
		for sx4 in [-1.0, 1.0]:
			tp_.call(Vector3(sx4 * xp, y_t, -1.8), Vector3(sx4 * xp, y_t, 1.8), 0.16, 0.16, m)
			tp_.call(Vector3(sx4 * xp, y_p + 0.5, -1.8), Vector3(sx4 * xp, y_t - 0.3, 1.8), 0.08, 0.08, m)
	else:
		# « console » : fanion au sommet de la couronne
		tb_.call(Vector3(-x0 + 0.5, y_cour, 0.0), Vector3(-x0 + 0.5, y_cour + 2.5, 0.0), 0.025, "galva", 6)
		RemonteeKit.boite_en(self, Vector3(0.02, 0.35, 0.55), Vector3(-x0 + 0.5, y_cour + 2.3, 0.3), "jaune_securite")


## Portique de la ligne de service de l'Aiguille du Midi (photo d'utilisateur du 16/12/2026, hors dépôt ; toutes les cotes
## ESTIMÉES) : deux poteaux en profilé de part et d'autre des deux voies, traverse haute au-dessus des chariots, sous elle
## un balancier de galets doubles par voie (le porteur sur deux galets, le tracteur sur deux galets plus bas, entre deux
## joues suspendues côté intérieur) ; traverse basse sous le passage des nacelles portant deux galets, croix de
## contreventement sous elle, jambes de force dans le sens de la ligne, massifs au ras du sol.
## Gabarit gardé libre : chariot (|x − x0| < 0,2 m au-dessus du câble), barre de suspente (x0 + 0,3 m vers l'extérieur),
## nacelle (|x − x0| < 0,8 m, jusqu'à 3,8 m sous le câble, plus la pente sur sa demi-longueur).
func _construire_portique() -> void:
	var m: String = matiere_fut
	var yc: float = hauteur_porteurs()
	var x0: float = voie * 0.5
	var xp: float = x0 + 1.8                          # axe des poteaux
	var y_top: float = yc + 1.1                       # traverse haute
	var tg: float = absf(tan(pente))
	var y_low: float = yc - 3.9 - 1.1 * tg - 0.3      # traverse basse, sous la nacelle à 1 m du plan du portique
	var basse: bool = y_low > 1.0
	var pieds: Array = []
	for sx in [-1.0, 1.0]:
		var y_b: float = _sol(sx * xp, 0.0)
		pieds.append(y_b)
		# poteau en profilé (âme et deux semelles), massif de béton au ras du sol
		RemonteeKit.boite_en(self, Vector3(0.30, y_top + 0.15 - y_b, 0.04), Vector3(sx * xp, (y_top + 0.15 + y_b) * 0.5, 0), m)
		for sf in [-1.0, 1.0]:
			RemonteeKit.boite_en(self, Vector3(0.04, y_top + 0.15 - y_b, 0.30), Vector3(sx * xp + sf * 0.15, (y_top + 0.15 + y_b) * 0.5, 0), m)
		RemonteeKit.boite_en(self, Vector3(1.2, 1.0, 1.2), Vector3(sx * xp, y_b - 0.2, 0), "beton")
		RemonteeKit.boite_en(self, Vector3(0.6, 0.06, 0.6), Vector3(sx * xp, y_b + 0.33, 0), m)
		# jambes de force dans le sens de la ligne, vers l'amont et vers l'aval
		var y_j: float = (y_low if basse else yc - 4.0)
		y_j = maxf(y_j, y_b + 1.0)
		for sz in [-1.0, 1.0]:
			var zj: float = sz * clampf((y_j - y_b) * 0.45, 1.0, 2.5)
			var yj0: float = _sol(sx * xp, zj)
			RemonteeKit.poutre(self, Vector3(sx * xp, yj0 + 0.2, zj), Vector3(sx * xp, y_j, sz * 0.15), 0.14, 0.14, m)
			RemonteeKit.boite_en(self, Vector3(0.7, 0.6, 0.7), Vector3(sx * xp, yj0 - 0.05, zj), "beton")
	# traverse haute (au-dessus des chariots), goussets aux angles
	RemonteeKit.boite_en(self, Vector3(2.0 * xp + 0.6, 0.36, 0.30), Vector3(0, y_top, 0), m)
	for sx2 in [-1.0, 1.0]:
		RemonteeKit.poutre(self, Vector3(sx2 * xp, y_top - 1.0, 0), Vector3(sx2 * (xp - 1.0), y_top - 0.18, 0), 0.10, 0.10, m)
	# balanciers de galets doubles, suspendus sous la traverse haute, un par voie
	var sab: Node3D = Node3D.new()
	sab.position = Vector3(0, yc, 0)
	sab.rotation.x = pente
	add_child(sab)
	var rc: float = PyloneRemontee.R_CABLE
	for sx3 in [-1.0, 1.0]:
		var xv: float = sx3 * x0
		var si: float = -sx3                              # côté intérieur (la barre de suspente est à l'extérieur)
		# suspente du balancier : deux tirants côté intérieur, de la traverse au niveau des galets
		for sz2 in [-0.35, 0.35]:
			RemonteeKit.barre(self, Vector3(xv + si * 0.32, y_top - 0.18, sz2 * 0.3), Vector3(xv + si * 0.32, yc - 0.15 + sz2 * 0.3 * tan(pente), sz2 * 0.3), 0.04, m, 6)
		RemonteeKit.boite_en(sab, Vector3(0.24, 0.10, 0.50), Vector3(xv + si * 0.22, -0.15, 0), m)
		# deux joues de 2,4 m, porteur et tracteur entre elles
		# (joues ajourées : deux flasques étroits à la hauteur des axes, les galets restent visibles)
		for sj in [-1.0, 1.0]:
			RemonteeKit.boite_en(sab, Vector3(0.03, 0.14, 2.0), Vector3(xv + sj * 0.12, -rc - 0.15, 0), m)
			RemonteeKit.boite_en(sab, Vector3(0.03, 0.12, 2.0), Vector3(xv + sj * 0.12, -0.57, 0), m)
			for kz2 in [-0.95, 0.0, 0.95]:
				RemonteeKit.boite_en(sab, Vector3(0.03, 0.50, 0.10), Vector3(xv + sj * 0.12, -0.38, kz2), m)
		for kz in [-0.7, 0.7]:
			# galet du porteur, juste sous le câble ; galet du tracteur dessous (Y_TRACTEUR 0,45 m), qui tourne
			var r_p: float = 0.15
			RemonteeKit.cylindre(sab, r_p, r_p, 0.12, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(xv, -rc - r_p, kz)), "acier_noir", 12)
			RemonteeKit.cylindre(sab, 0.025, 0.025, 0.26, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(xv, -rc - r_p, kz)), "acier_noir", 6)
			var r_t: float = 0.10
			var yg: float = -0.45 - 0.02 - r_t
			if _maillage_galet == null:
				_maillage_galet = RollerMesh.build_galet(true)
			var kg: float = r_t / RollerMesh.R_BANDE
			var gmi: MeshInstance3D = MeshInstance3D.new()
			gmi.name = "GaletTracteur"
			gmi.mesh = _maillage_galet
			gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gmi.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(xv, yg, kz))
			sab.add_child(gmi)
			mobiles.append(gmi)
			_galets.append([gmi, sx3, r_t])
			RemonteeKit.cylindre(sab, 0.02, 0.02, 0.26, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(xv, yg, kz)), "acier_noir", 6)
	# traverse basse à mi-hauteur, sous le passage des nacelles : deux sabots à galet ; croix de contreventement dessous
	if basse:
		RemonteeKit.boite_en(self, Vector3(2.0 * xp, 0.28, 0.26), Vector3(0, y_low, 0), m)
		for sx4 in [-1.0, 1.0]:
			RemonteeKit.boite_en(self, Vector3(0.30, 0.22, 0.9), Vector3(sx4 * x0, y_low + 0.25, 0), m)
			RemonteeKit.cylindre(self, 0.16, 0.16, 0.12, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx4 * x0, y_low + 0.45, 0)), "acier_noir", 12)
		var yb0: float = maxf(float(pieds[0]), float(pieds[1])) + 0.5
		if y_low - yb0 > 1.0:
			RemonteeKit.poutre(self, Vector3(-xp, float(pieds[0]) + 0.5, 0), Vector3(xp, y_low - 0.14, 0), 0.10, 0.10, m)
			RemonteeKit.poutre(self, Vector3(xp, float(pieds[1]) + 0.5, 0), Vector3(-xp, y_low - 0.14, 0), 0.10, 0.10, m)
	# échelle sur la face extérieure d'un poteau, jusqu'à la traverse haute ; prenable
	_echelle(Vector3(xp + 0.45, float(pieds[1]) + 0.4, 0), Vector3(xp + 0.45, y_top + 0.2, 0))


## Hauteur (locale) d'appui des porteurs.
func hauteur_porteurs() -> float:
	if va_et_vient:
		return hauteur + 0.25 + 0.95
	return hauteur + 2.2 + 0.24 + 0.55
