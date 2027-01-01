class_name LigneRemonteeGare
extends LigneRemonteeTrace
## Gares d'une ligne de remontée, base de LigneRemontee (qui en hérite) : nez, quais, terrassement et capot des gares,
## cabine du conducteur et chalets, poulies et leurs bâtis, rails de contour et de traversée, lanceurs et pneus posés,
## rails d'ouverture et guides, portillons, collisions fixes, fosses — et la géométrie dont elles se servent (boucle,
## zones, points d'arrêt). La marche, les véhicules, les câbles et l'affichage restent dans ligne_remontee.gd ; le tracé
## (profil, chaînette, pylônes) dans ligne_remontee_trace.gd.
##
## Sorti de ligne_remontee.gd tel quel (aucune ligne de calcul changée) : le fichier approchait le plafond de taille
## d'un script du moteur. Les appels restent des appels de méthodes de la même instance.

var vitesse: float = 5.25
var nom_ligne: String = ""
var constructeur: String = ""
var annee: int = 0


## Pinces fixes : télésièges fixes et téléskis (perches toujours sur le câble).
func fixe() -> bool:
	return famille.begins_with("siege_fixe") or teleski()


const LOGOS: GDScript = preload("res://scripts/logos_remontees.gd")
const L_FREIN: float = 18.0           # longueur du lanceur (freinage / accélération)
var _boucle: PackedVector3Array = PackedVector3Array()   # chemin des véhicules
var _cumul: PackedFloat32Array = PackedFloat32Array()
var _zones: Array = []          # [s0, s1, "gare_aval"/"gare_amont"] sur la boucle
var longueur_boucle: float = 0.0


## Repère monde de la ligne, relevé sur le fil principal (global_transform ne
## se lit pas depuis un autre fil ; les lignes ne bougent pas).
var xf_monde: Transform3D = Transform3D.IDENTITY


## Parent du contenu de la ligne : `_chantier` pendant le fil, sinon la ligne.
func _cont() -> Node3D:
	return _chantier if _chantier != null else self


## Enfant posé par la construction : sous `_chantier` pendant le fil.
func _enfant(n: Node) -> void:
	if _chantier != null:
		_chantier.add_child(n)
	else:
		add_child(n)


# --- tronçons jumelés (Bollin–Fresse, configuration d'avant 2019) -----------------
## Deux tronçons, chacun son câble, et un siège sur deux qui passe de l'un à
## l'autre par un aiguillage à la gare intermédiaire (remontees-mecaniques.net :
## « un siège sur deux de Bollin monte à Fresse ») ; en bas, double contour :
## une file et une zone d'embarquement par destination (retour d'utilisateur,
## 24/10/2026 : « je veux l'ancienne config »).
## Rendu : les sièges impairs du tronçon bas sont ceux de Fresse. En gare
## intermédiaire, ils filent tout droit du nez de Bollin au nez de Fresse
## (montée) au lieu de faire le tour de la poulie ; les sièges du tronçon
## haut, en gare aval, filent du nez de Fresse au nez de Bollin (descente).
## À la sortie de gare, un siège de Bollin et un siège de Fresse, identiques,
## échangent leur place au même instant : les deux tronçons sont calés pour
## que leurs sorties coïncident (même période, `synchroniser`).
var jumelee: LigneRemontee = null
var role: String = ""                 # "bas" (Bollin) ou "haut" (Fresse)

## Jumelage CONTINU (lignes à plusieurs tronçons des stations déduites, 11/12/2026) : TOUS les véhicules traversent la
## gare intermédiaire, aucun ne fait demi-tour ; pas de double embarquement en bas, même période des deux côtés.
var continu: bool = false

## Tronçons voisins, par bout (Bollin–Fresse comme lignes continues ; une ligne au milieu de trois tronçons a les
## deux) : celui du dessous (on est son tronçon haut) et celui du dessus (on est son tronçon bas). `jumelee` et `role`
## restent ceux de Bollin–Fresse seul (double embarquement, un siège sur deux, mode séparé).
var jum_aval: LigneRemontee = null
var jum_amont: LigneRemontee = null

## Gare intermédiaire à ARRÊT RÉEL de ce côté (compléments `troncons` [bas, haut, "arret"] → gares.json « arrets » ;
## Jardin Alpin, Poma 1979 : une ligne, deux gares en ligne à quai court) : les cabines la traversent toujours, portes
## ouvertes, mais on y descend (on se lève ; resté immobile, on se rassoit quand elle repart) et on y monte, dans les
## deux sens. Sans elle (Saulire Express, Olympe, Pas du Lac), on reste à bord.
var arret_aval: bool = false
var arret_amont: bool = false


func lien(aval: bool) -> LigneRemontee:
	var jm: LigneRemontee = jum_aval if aval else jum_amont
	return jm if jm != null and is_instance_valid(jm) else null


## La gare de la zone `nz` est-elle une intermédiaire (tronçon voisin de ce côté) ?
func _lie_zone(nz: String) -> bool:
	return lien(nz == "gare_aval") != null if nz in ["gare_aval", "gare_amont"] else false


## La gare de la zone `nz` est-elle une intermédiaire à arrêt réel (on y descend, on y monte) ?
func arret_inter(nz: String) -> bool:
	return _lie_zone(nz) and (arret_aval if nz == "gare_aval" else arret_amont)


const DECAL_CONTOUR: float = 3.6      # contour extérieur du double embarquement

## Gares de Bollin allongées : après les deux zones d'embarquement, le contour
## extérieur rejoint l'autre sur son rail, puis un seul lanceur (retour
## d'utilisateur, 25/10/2026 : « mettre le lanceur plus loin et un rail qui ramène
## les sièges de Fresse au début du lanceur »).
## 7,5 m (12 avant) : la jonction des deux contours (x_arret + 9 m) touche le début du lanceur, on accélère dès que la
## ligne est unique (retour d'essai du 03/12/2026 : « tes lanceurs sont trop longs »).
const ALLONGE_BAS: float = 7.5


## Gare aval du tronçon bas : élargie du contour extérieur (double
## embarquement : « deux fois plus large que les autres »).
func elargissement(aval: bool) -> float:
	# (seul le bas a le double contour ; les deux gares de l'intermédiaire sont normales, 02/12/2026)
	if jumelee == null or continu:
		return 0.0
	return DECAL_CONTOUR if (role == "bas" and aval) else 0.0


## Caches partagés par toutes les lignes (_periodes, _trou_vide, _mats_capot, _miroirs) : remplis pendant la construction,
## qui tourne sur un fil par ligne (construction_en_fond) pendant que le fil principal en bâtit d'autres. Deux écritures
## à la fois dans un dictionnaire le corrompent : lu et écrit sous ce verrou, pour la seule recherche ou insertion (rien
## d'autre n'est appelé dessous : aucun autre verrou pris, aucune attente).
static var _caches_verrou: Mutex = Mutex.new()


## Rail du contour extérieur (gare du bas de Bollin) : les sièges de Fresse
## y roulent, pince ouverte, de l'écart à la jonction avant le lanceur.
func _rail_contour() -> void:
	var s0: float = s_gare(true, 0.0)
	var l: float = longueur_zone(true)
	var pts: PackedVector3Array = PackedVector3Array()
	var x: float = 0.0
	while x <= l:
		var w: float = _w_contour(x, l)
		if w > 0.002:
			var s2: float = s0 + x
			var o: Vector3 = _dehors(s2)
			pts.append(point(s2)[0] + o * (DECAL_CONTOUR * w + 0.25) + Vector3(0, 0.01, 0))
		elif pts.size() > 2:
			break
		x += 0.5
	if pts.size() > 2:
		var n: Node3D = Node3D.new()
		n.name = "RailContour"
		_enfant(n)
		RemonteeKit.tube(n, pts, 0.045, "acier", 6)
		# suspentes du rail au carénage
		for k in range(0, pts.size(), 10):
			RemonteeKit.barre(n, pts[k], pts[k] + Vector3(0, Y_CAPOT + 0.9, 0), 0.05, "galva_pylone", 6)
			RemonteeKit.boite_en(n, Vector3(0.16, 0.10, 0.16), pts[k] + Vector3(0, 0.05, 0), "galva_pylone")
		# convoyeur à pneus sur le contour (croquis de l'utilisateur, point 37 : « en bas, convoyeur à pneus au
		# demi-tour + aiguillages ») : là où le contour est tout à fait écarté ; aiguillages à l'écart et à la jonction
		var chemin: PackedVector3Array = PackedVector3Array()
		var dehors: Array = []
		x = 0.0
		var x_ecart: float = -1.0
		var x_jonc: float = -1.0
		while x <= l:
			var w2: float = _w_contour(x, l)
			if w2 > 0.05 and x_ecart < 0.0:
				x_ecart = x
			if w2 < 0.05 and x_ecart >= 0.0 and x_jonc < 0.0:
				x_jonc = x
			if w2 > 0.9:
				var s3: float = s0 + x
				var o3: Vector3 = _dehors(s3)
				chemin.append(point(s3)[0] + o3 * (DECAL_CONTOUR * w2))
				dehors.append(o3)
			x += 0.31
		_convoyeur(n, chemin, dehors)
		for xa in [x_ecart, x_jonc]:
			if xa >= 0.0:
				var s4: float = s0 + xa
				var pt4: Array = point(s4)
				_aiguillage(n, (pt4[0] as Vector3), (pt4[1] as Vector3), _dehors(s4), xa == x_jonc)
		MeshMerge.merge(n, _pneus_conv_noeuds(), "Contour")
		_poser_pneus_conv()


## Pneus des convoyeurs (contour extérieur, traversée) : transformées au repos ; dessinés en une MultiMesh PAR GARE
## (_pneus_conv_mm, un appel par pièce) et tournés d'un bloc près de la gare (300 nœuds sinon, ~600 appels).
## (Une seule pour les deux gares de Bollin, sa portée se mesurait au centre de leur boîte, ~300 m plus haut : sur
## iPad, aux portées courtes, la ligne de déviation du bas n'avait plus que ses fourches — retour d'utilisateur du
## 08/12/2026. Et la liste n'était jamais vidée : une ligne démontée puis reconstruite y gardait ses anciens pneus.)
var _pneus_conv: Array = []
var _pneus_conv_mm: Array = []         # [MultiMesh, indices dans _pneus_conv, gare aval]


func _pneus_conv_noeuds() -> Array:
	return []


## MultiMesh des pneus des convoyeurs (après le contour et la traversée), une par gare.
func _poser_pneus_conv() -> void:
	if _pneus_conv.is_empty():
		return
	var tmp: Node3D = Node3D.new()
	RemonteeKit.cylindre(tmp, R_PNEU, R_PNEU, 0.10, Transform3D.IDENTITY, "caoutchouc", 18)
	RemonteeKit.cylindre(tmp, 0.12, 0.12, 0.16, Transform3D.IDENTITY, "galva_pylone", 10)
	var am: ArrayMesh = ArrayMesh.new()
	for c in tmp.get_children():
		var mi: MeshInstance3D = c
		var arr: Array = mi.mesh.surface_get_arrays(0)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		# (la pièce commune porte sa matière elle-même : sans elle, des disques gris — 02/12/2026)
		am.surface_set_material(am.get_surface_count() - 1, mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0))
	tmp.free()
	for old in _cont().get_children():
		if String(old.name).begins_with("PneusConvoyeurs"):
			old.free()
	_pneus_conv_mm = []
	var mi_l: float = -longueur_h() * 0.5
	for aval in [true, false]:
		var idx: PackedInt32Array = PackedInt32Array()
		for i in range(_pneus_conv.size()):
			if ((_pneus_conv[i] as Transform3D).origin.z > mi_l) == aval:
				idx.append(i)
		if idx.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = am
		mm.instance_count = idx.size()
		for j in range(idx.size()):
			mm.set_instance_transform(j, _pneus_conv[idx[j]])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "PneusConvoyeursAval" if aval else "PneusConvoyeursAmont"
		mmi.multimesh = mm
		mmi.layers = 1 | Cabin.LAYER_VOIE
		_enfant(mmi)
		_pneus_conv_mm.append([mm, idx, aval])


## Convoyeur à pneus le long d'un chemin de véhicules (points tous les ~0,31 m, côté `dehors` de chaque point) : un
## pneu tous les 0,62 m, sous sa fourche, comme aux lanceurs, et une poutre haute.
func _convoyeur(n: Node3D, chemin: PackedVector3Array, dehors: Array) -> void:
	var haut: PackedVector3Array = PackedVector3Array()
	for k in range(0, chemin.size(), 2):
		var p: Vector3 = chemin[k]
		var o: Vector3 = dehors[k]
		var t: Vector3 = (chemin[mini(k + 1, chemin.size() - 1)] - chemin[maxi(k - 1, 0)])
		t.y = 0.0
		if t.length() < 1e-4:
			continue
		t = t.normalized()
		var c: Vector3 = p + o * _x_plaque() + Vector3(0, _y_plaque() + R_PNEU, 0)
		_pneus_conv.append(Transform3D(Basis(t, o, t.cross(o)).orthonormalized(), c))
		for sy in [-0.09, 0.09]:
			RemonteeKit.poutre(n, c + o * sy, c + o * sy + Vector3(0, R_PNEU + 0.16, 0), 0.05, 0.012, "galva_pylone", o)
		haut.append(c + Vector3(0, R_PNEU + 0.16, 0))
	if haut.size() >= 2:
		RemonteeKit.tube(n, haut, 0.07, "galva_pylone", 6)


## Aiguillage du rail des pinces : deux lames effilées qui s'écartent sur 3 m (vers `o` à l'écart, depuis `o` à la
## jonction), moteur rouge et sa tringle sur le côté.
func _aiguillage(n: Node3D, p: Vector3, t: Vector3, o: Vector3, jonction: bool) -> void:
	t.y = 0.0
	t = t.normalized()
	var gp: Dictionary = PinceCable.geo_ligne(self)
	var r: Vector3 = p + o * float(gp.get("x_galet", VehiculeRemontee.A108_X_GALET)) + Vector3(0, float(gp.get("y_galet",
		VehiculeRemontee.A108_Y_GALET)) - float(gp.get("r_galet", VehiculeRemontee.A108_R_GALET)) - 0.047, 0)
	var sens: float = -1.0 if jonction else 1.0
	var bout_droit: Vector3 = r + t * 3.0 * sens
	var bout_devie: Vector3 = r + t * 3.0 * sens + o * 0.35
	RemonteeKit.barre(n, r, bout_droit, 0.035, "acier", 6)
	RemonteeKit.barre(n, r + o * 0.02, bout_devie, 0.03, "acier_noir", 6)
	var m: Vector3 = r + t * 1.2 * sens + o * 0.75
	RemonteeKit.boite_en(n, Vector3(0.45, 0.30, 0.55), m, "rouge_val")
	RemonteeKit.barre(n, m - o * 0.2, r + t * 1.2 * sens + o * 0.1, 0.02, "acier", 5)


## Rail de la traversée de l'intermédiaire (posé quand les deux tronçons
## sont construits : il dépend de la géométrie des deux).
func rail_traversee(aval: bool) -> void:
	var nom: String = "RailTraverseeAval" if aval else "RailTraversee"
	var par: Node = _chantier if _chantier != null else self
	if par.get_node_or_null(nom) != null or get_node_or_null(nom) != null or lien(aval) == null:
		return
	_construire_traversee(aval)
	var T: Array = _trav[aval]
	var n: Node3D = Node3D.new()
	n.name = nom
	_enfant(n)
	var pts: PackedVector3Array = PackedVector3Array()
	var haut: PackedVector3Array = PackedVector3Array()
	for p in T[0]:
		pts.append(p + Vector3(0, 0.01, 0))
		haut.append(p + Vector3(0, Y_CAPOT + 0.9, 0))
	RemonteeKit.tube(n, pts, 0.045, "acier", 6)
	# poutre d'une gare à l'autre, sans poteau (02/12/2026 : « il n'y a pas des poteaux en plein milieu ») ; le rail y pend
	for k0 in range(haut.size() - 1):
		RemonteeKit.poutre(n, haut[k0], haut[k0 + 1], 0.30, 0.45, "galva_pylone", Vector3.UP)
	for k in range(0, pts.size(), 4):
		RemonteeKit.barre(n, pts[k], haut[k], 0.03, "acier", 5)
	var chemin: PackedVector3Array = PackedVector3Array()
	var dehors: Array = []
	var tot: float = (T[1] as PackedFloat32Array)[(T[1] as PackedFloat32Array).size() - 1]
	var o_prec: Vector3 = Vector3.ZERO
	var u: float = 0.0
	while u <= tot:
		var p0: Vector3 = _sur_pneus(u, aval)
		var p1: Vector3 = _sur_pneus(minf(u + 0.5, tot), aval)
		var t: Vector3 = Vector3(p1.x - p0.x, 0, p1.z - p0.z)
		if t.length() < 1e-3:
			u += 0.31
			continue
		t = t.normalized()
		var o: Vector3 = Vector3(t.z, 0, -t.x)
		if o_prec == Vector3.ZERO:
			# (côté des pneus : celui du rail d'où partent les sièges)
			var e_t: Array = _bouts_traversee(aval)
			if o.dot(_dehors(float(e_t[0][0]) + float(e_t[2]) - 1.0)) < 0.0:
				o = -o
		elif o.dot(o_prec) < 0.0:
			o = -o
		o_prec = o
		chemin.append(p0)
		dehors.append(o)
		u += 0.31
	_convoyeur(n, chemin, dehors)
	if chemin.size() > 4:
		var t0: Vector3 = (chemin[2] - chemin[0]).normalized()
		var t1: Vector3 = (chemin[chemin.size() - 1] - chemin[chemin.size() - 3]).normalized()
		_aiguillage(n, chemin[0], t0, dehors[0], false)
		_aiguillage(n, chemin[chemin.size() - 1], t1, dehors[dehors.size() - 1], true)
	MeshMerge.merge(n, _pneus_conv_noeuds(), "Traversee")
	for v in n.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = 1 | Cabin.LAYER_VOIE          # (posé après la ligne : éclairé par le soleil)
	_poser_pneus_conv()


## Contour extérieur de la gare du bas : il s'écarte après le freinage,
## rejoint l'autre contour après la zone d'embarquement, avant le lanceur.
func _w_contour(x: float, l: float) -> float:
	var xa: float = x_arret(l)
	# (les deux lignes se séparent après le lanceur, juste avant le demi-tour : retour d'essai du 03/12/2026)
	return smoothstep(l_gare - 9.5, l_gare - 1.5, x) * (1.0 - smoothstep(xa + 2.0, xa + 9.0, x))


## Traversée de l'intermédiaire par les sièges de Fresse (repère de cette ligne). Deux gares normales tête-bêche
## (description du 02/12/2026) : le siège suit le rail de sa gare comme les autres jusqu'à l'amorce du demi-tour ;
## là, l'aiguillage l'envoie droit sur la ligne de pneus, qui rejoint l'autre gare à la fin de son demi-tour, puis son
## rail jusqu'au nez. Montée (tronçon bas) : nez de Bollin → nez de Fresse ; descente (tronçon haut) : l'inverse.
## Sur les deux parties communes, l'abscisse est celle de la boucle : les écarts avec les autres sièges sont gardés.
## Sur les pneus (_trav_pts), la vitesse raccorde sans saut celles des deux bouts.
## Par bout (vrai : gare aval) : [pneus (points), leurs abscisses cumulées, partie libre (points), abscisses].
var _trav: Dictionary = {}


## [zone de ce tronçon, zone de l'autre, abscisse du siège où commencent les pneus, distance à la fin où ils finissent]
func _bouts_traversee(aval: bool) -> Array:
	var jm: LigneRemontee = lien(aval)
	var z: Array = _zones[0] if aval else _zones[1]
	var zb: Array = jm._zones[1] if aval else jm._zones[0]
	var l: float = float(z[1]) - float(z[0])
	return [z, zb, minf(l_gare, l * 0.4) if aval else l_gare, jm.l_gare]


func _construire_traversee(aval: bool) -> void:
	var b: LigneRemontee = lien(aval)
	var xf: Transform3D = xf_monde.affine_inverse() * b.xf_monde
	var e: Array = _bouts_traversee(aval)
	var sa: float = float(e[0][0]) + float(e[2])
	var sb: float = float(e[1][1]) - float(e[3])
	var p0: Vector3 = point(sa)[0]
	var t0: Vector3 = (p0 - (point(sa - 0.5)[0] as Vector3)).normalized()
	var q0: Vector3 = xf * (b.point(sb)[0] as Vector3)
	var t1: Vector3 = ((xf * (b.point(sb + 0.5)[0] as Vector3)) - q0).normalized()
	var m: float = p0.distance_to(q0)
	var tp: PackedVector3Array = PackedVector3Array()
	for k in range(0, 41):
		tp.append(p0.bezier_interpolate(p0 + t0 * m * 0.4, q0 - t1 * m * 0.4, q0, float(k) / 40.0))
	var tc: PackedFloat32Array = PackedFloat32Array([0.0])
	for k2 in range(1, tp.size()):
		tc.append(tc[k2 - 1] + tp[k2].distance_to(tp[k2 - 1]))
	# partie libre : les pneus et le rail de Fresse, où ne passent que les sièges qui traversent (tous ceux de Fresse)
	var lp: PackedVector3Array = PackedVector3Array()
	if aval:
		for k3 in range(0, 13):
			lp.append(point(float(e[0][0]) + float(e[2]) * float(k3) / 12.0)[0])
	for k4 in range(1 if aval else 0, tp.size()):
		lp.append(tp[k4])
	if not aval:
		for k5 in range(1, 13):
			lp.append(xf * (b.point(sb + float(e[3]) * float(k5) / 12.0)[0] as Vector3))
	var lc: PackedFloat32Array = PackedFloat32Array([0.0])
	for k6 in range(1, lp.size()):
		lc.append(lc[k6 - 1] + lp[k6].distance_to(lp[k6 - 1]))
	_trav[aval] = [tp, tc, lp, lc]


static func _le_long(pts: PackedVector3Array, cum: PackedFloat32Array, d: float) -> Vector3:
	for k in range(1, pts.size()):
		if d <= cum[k]:
			var t: float = (d - cum[k - 1]) / maxf(cum[k] - cum[k - 1], 1e-4)
			return pts[k - 1].lerp(pts[k], clampf(t, 0.0, 1.0))
	return pts[pts.size() - 1]


## Point à la distance d (m) le long des pneus.
func _sur_pneus(d: float, aval: bool) -> Vector3:
	if not _trav.has(aval):
		_construire_traversee(aval)
	return _le_long(_trav[aval][0], _trav[aval][1], d)


## Cap local de l'axe au droit de d (radians, 0 : droit vers l'amont ; positif : vers +X).
func cap_axe(d: float) -> float:
	if not axe_coude:
		return 0.0
	return atan2(decalage_montee(d + 1.0) - decalage_montee(d - 1.0), 2.0)


## Point et direction (horizontale) de la boucle à l'abscisse s, pour un
## véhicule : le câble lui-même ne plonge pas (voir `_plongee`).
func point(s: float) -> Array:
	var r: Array = _point_cable(s)
	if trainage != null:
		var z: Array = zone(s)
		if z[0] != "ligne":
			var u: float = minf(z[1], float(z[2]) - float(z[1]))
			var d: Vector3 = r[1]
			r[0] = (r[0] as Vector3) + Vector3(0, trainage.hauteur(u), 0)
			r[1] = d + Vector3(0, d.length() * trainage.pente(u) * (1.0 if float(z[1]) < float(z[2]) * 0.5 else -1.0), 0)
		return r
	var dy: float = _plongee(s)
	if dy != 0.0:
		r[0] = (r[0] as Vector3) + Vector3(0, dy, 0)
	return r


## Embarquement des télésièges, comme dans les vraies gares : on attend
## derrière les PORTILLONS, ils s'ouvrent après le passage d'un siège, on
## avance jusqu'à la LIGNE D'ARRÊT et le siège suivant arrive par derrière.
## Pour passer au-dessus des portillons fermés, les sièges contournent la
## poulie 0,85 m plus haut et « plongent » à hauteur d'assise juste après
## eux (retour d'utilisateur, 22/10/2026).
## (plus de « plongée » : le rail reste au même niveau sur toute la gare,
## poulie comprise — retour d'utilisateur, 22/10/2026)
const PLONGEE: float = 0.0

## Le câble tourne sur une poulie un peu plus petite que la voie : rentré par
## les galets de déviation, il laisse passer les pinces débrayées autour.
const RETRAIT_POULIE: float = 0.45
const Z_DEVIATION: float = 2.5


## Arrivée d'un TKD (retour d'essai PC du 29/11/2026 : « les arrivées des TKD, refais-les d'après des photos, et ne mets
## pas d'angle fantôme du câble ») : sur les photos et le schéma Poma (poulie flottante, remontees-mecaniques.net), la
## roue d'arrivée est inclinée dans le plan des deux brins qui arrivent. Pente (m/m, > 0 : le câble monte vers l'amont)
## du câble au nez de la gare amont, moyenne des deux brins (chaînettes du dernier pylône au nez : pas de raccord aux
## téléskis) ; le câble la garde dans la gare jusqu'à la roue, inclinée d'autant. Bornée à ±0,4.
func pente_arrivee_tkd() -> float:
	if famille != "perche_debrayable":
		return 0.0
	var L: float = longueur_h()
	var e: float = minf(3.0, L * 0.25)
	var pm: float = (y_cable(L) - y_cable(L - e)) / e
	var pd: float = (y_cable(L, false) - y_cable(L - e, false)) / e
	return clampf((pm + pd) * 0.5, -0.4, 0.4)


## Hauteur de la roue d'arrivée d'un TKD au-dessus de la hauteur de câble en gare (m).
func dz_arrivee_tkd() -> float:
	return pente_arrivee_tkd() * l_gare


func dz_roue_tkd() -> float:
	return PENTE_TKD * l_gare


## Point du câble d'un brin en d, repère de la ligne (comme le tracé de la boucle).
func _point_brin(d: float, montee: bool) -> Vector3:
	if montee:
		return Vector3(x_brin_en(d, true) + decalage_montee(d), y_cable(d), -d)
	return Vector3(x_brin_en(d, false) + decalage_descente(d) + decalage_axe(d), y_cable(d, false), -d)


## Rayon du demi-tour des véhicules : ils contournent la poulie d'au moins le
## retrait. Sur une ligne dont la poulie vaut la voie, la gare s'évase pour cela.
func rayon_tour(aval: bool) -> float:
	var R: float = voie * 0.5
	if pulsee() and not funitel() or not DonneesStation.table("DIAMETRES_POULIES").has(String(name)):
		return R
	return maxf(R, rayon_poulie(aval) + RETRAIT_POULIE)


func rayon_poulie(aval: bool = true) -> float:
	var rf: Array = roues_fixes(aval)
	if not rf.is_empty():
		return float(rf[0]) + float(rf[1])          # (demi-écart des brins au droit de la roue)
	if aval and famille == "perche_debrayable":
		return R_POULIE_TKD
	if fixe() or pulsee() and not funitel():
		# le câble porte les sièges : poulie = voie (marche pulsée aussi, à pinces fixes : il passait 20 cm à côté des pinces
		# en gare, comme sur une ligne débrayable — vu à Charlannes le 01/01/2027)
		return voie * 0.5
	if DonneesStation.table("DIAMETRES_POULIES").has(String(name)):
		return float(DonneesStation.table("DIAMETRES_POULIES")[String(name)][0 if aval else 1]) * 0.5
	return voie * 0.5 - RETRAIT_POULIE


func x_arret(l: float) -> float:
	if fixe():
		return l_gare + PI * voie * 0.5 + 1.0   # juste après le demi-tour
	if jumelee != null and role == "bas" and not continu:
		return l - L_FREIN - 2.0 - ALLONGE_BAS
	return l - l_frein() - 2.0          # ligne d'arrêt, encore à vitesse d'embarquement


func x_portillons(l: float) -> float:
	return x_arret(l) - 2.2


func _plongee(s: float) -> float:
	if PLONGEE == 0.0 or famille.begins_with("cabine") or famille.begins_with("perche"):
		return 0.0
	var z: Array = zone(s)
	if z[0] == "ligne":
		return 0.0
	var x: float = z[1]
	var l: float = z[2]
	var monte: float = smoothstep(L_FREIN + 2.0, L_FREIN + 4.5, x)        # après le débarquement
	var descend: float = 1.0 - smoothstep(x_portillons(l) + 0.4, x_arret(l) - 0.5, x)
	return PLONGEE * monte * descend


func _point_cable(s: float) -> Array:
	s = fposmod(s, longueur_boucle)
	var n: int = _boucle.size()
	if s >= _cumul[n - 1]:
		var a: Vector3 = _boucle[n - 1]
		var b: Vector3 = _boucle[0]
		var u: float = (s - _cumul[n - 1]) / maxf(longueur_boucle - _cumul[n - 1], 0.001)
		return [a.lerp(b, u), (b - a)]
	var lo: int = 0
	var hi: int = n - 1
	while hi - lo > 1:
		var m: int = (lo + hi) / 2
		if _cumul[m] <= s:
			lo = m
		else:
			hi = m
	var u2: float = (s - _cumul[lo]) / maxf(_cumul[hi] - _cumul[lo], 0.001)
	return [_boucle[lo].lerp(_boucle[hi], u2), _boucle[hi] - _boucle[lo]]


## Dans quelle gare (et où) se trouve l'abscisse s : [zone, x depuis l'entrée, longueur de zone].
func zone(s: float) -> Array:
	s = fposmod(s, longueur_boucle)
	for z in _zones:
		if s >= z[0] and s <= z[1]:
			return [z[2], s - float(z[0]), float(z[1]) - float(z[0])]
	return ["ligne", 0.0, 0.0]


## Intermédiaire à ARRÊT RÉEL (Jardin Alpin, quai court) : partie lente réduite au quai (portes, descente puis montée),
## la cabine repart aussitôt (avance_lanceur). Avant le 12/12/2026, celle d'un terminus : 82 s par arrêt, 563 s au banc
## pour 451 réels (RM.net). ESTIMÉ, calé sur la fiche : 59,5 s au-delà de longueur / vitesse pour les deux arrêts.
const QUAI_ARRET: float = 4.0          # m à vitesse d'embarquement après le freinage (ESTIMÉ)


func _gare(aval: bool) -> void:
	var g: Node3D = Node3D.new()
	g.name = "GareAval" if aval else "GareAmont"
	var L: float = longueur_h()
	var y0: float = terrain(0.0 if aval else L)
	var zc: float = z_poulie(aval)     # axe de la poulie (funitel : derrière le demi-tour des cabines)
	var znez: float = 0.0 if aval else -L
	g.position = Vector3(0, y0, 0)
	if aval and rot_aval != 0.0:
		g.rotation.y = rot_aval
	_enfant(g)
	var dz: float = zc - znez
	var zm: float = (zc + znez) * 0.5 + signf(dz) * 4.0
	var long_g: float = absf(dz) + voie * 0.5 + 3.5 + 5.0      # + aire d'attente derrière la poulie
	# dalle et quais
	# plate-forme : quai (et rampe d'accès côté portillons) sur un
	# terrassement de neige damée dont chaque talus descend jusqu'au terrain
	# réel (retour d'utilisateur, 23/10/2026 : « le soubassement de toutes tes
	# gares, c'est n'importe quoi » — des troncs de pyramide de 6,4 m de
	# profondeur fixe, qui sortaient en surplomb quand le terrain plongeait)
	# (téléski : pas de quai, la gare est posée sur la neige)
	# gare déjà bâtie par la station (édifice : Panoramic Mont-Blanc à l'Aiguille du Midi) : la poulie seule
	var batie: String = String(reglage("gare_batie", ""))
	var deja_batie: bool = batie == "les_deux" or batie == ("aval" if aval else "amont")
	if not teleski() and not deja_batie and GareEnterree.fiche(self, aval).is_empty():
		var tri_t: PackedVector3Array = await _terrassement(aval)
		var mt: MeshInstance3D = await _mesh_terrassement(tri_t, y0, _socle_gare(aval), ReliefBuilder.niveau_palier(String(name), aval), aval)
		g.add_child(mt)
		if mt.has_meta("socle"):
			# (frère, pas enfant : la fusion de la gare libère le terrassement avant de reprendre ses enfants)
			g.add_child(mt.get_meta("socle"))
			mt.remove_meta("socle")
	await _pause("gare : terrassement")
	# carénage en gélule sur colonnes, cabine du conducteur (photos des
	# gares BMF du Marmottes Express, retour d'utilisateur, 23/10/2026)
	if deja_batie:
		pass
	elif tricable():
		_gare_3s(g, znez, zc, aval)
	elif teleski():
		TeleskiGare.new(self).construire(g, aval, znez, zc)
	elif not GareFunitel.fiche(self, aval).is_empty():
		pass                                # (enveloppe à part, posée après la fusion : GareFunitel)
	elif style_gare() == "bmf":
		_capot(g, znez, zc, aval)
		_cabine_conducteur(g, znez, dz, aval)
	else:
		# carénage du constructeur (Doppelmayr, Poma, Garaventa, fixes…)
		var gc: GareCarenage = GareCarenage.new(self)
		gc.elarg = elargissement(aval)
		gc.aval = aval
		# télésièges débrayables (photos du 25/12/2026) : gare ancienne à toit en berceau, habillage des gares récentes
		if GareTsd.ancienne(self):
			GareTsd.new(self, gc).tonneau(g, znez, zc)
		else:
			gc.construire(g, znez, zc, style_gare())
			if GareTsd.recente(self):
				GareTsd.new(self, gc).habiller(g, znez, zc)
		if famille.begins_with("cabine"):
			# (intermédiaire d'une ligne continue : un seul bâtiment, celui du tronçon du dessous)
			if not (continu and aval and lien(true) != null):
				if chalet_moderne():
					# (23/12/2026, demande d'utilisateur : « tu remplaces nos trucs par ce bâtiment, haut et bas, TCD
					# et TSD modernes ») le chalet contemporain remplace le grand chalet de gare
					_cabine_conducteur(g, znez, dz, aval)
				else:
					gc.batiment(g, aval)          # le bâtiment de la gare remplace la cabine du conducteur
		else:
			_cabine_conducteur(g, znez, dz, aval)
	if tricable():
		# 3S : pas de poulie au demi-tour — les cabines tournent sur leur rail,
		# le tracteur file derrière, vers la tension (aval) ou la motrice (amont)
		await _pause("gare : carénage")
		Machinerie3S.new(self).equipements(g, aval)
		await _pause("gare : machinerie 3S")
		Machinerie3S.new(self).maillage_quais(g, aval)
		await _pause("gare : quais 3S")
		MeshMerge.merge(g, [], "Gare")
		_logos_fronton(g, znez, zc)
		return
	await _pause("gare : carénage")
	# poulie de demi-tour (motrice en amont, retour-tension en aval)
	var R: float = voie * 0.5
	# la roue tourne (nœud à part) ; arbre et bâti restent dans la gare
	var cp: Vector3 = Vector3(x_poulie(aval), H_CABLE_GARE + (_haut_funitel() if funitel() else 0.0), zc)
	if trainage != null:
		cp.z -= signf(dz) * trainage.avance_roue(aval)      # (roue de tension : en avant du demi-tour des cabines, photos)
	if gare_oeuf() != null:
		cp.y -= GareOeuf.CHUTE          # (câble plongé sous les pinces ouvertes)
	var pivot: Node3D = g
	var bas_roue: Basis = Basis.IDENTITY
	if famille == "perche_debrayable":
		if aval:
			# TKD : roue haute, inclinée vers l'avant dans l'axe du brin montée
			cp.y += dz_roue_tkd()
			bas_roue = Basis(Vector3.RIGHT, -atan(PENTE_TKD))
		else:
			# arrivée : roue dans le plan du câble qui arrive (pente_arrivee_tkd), comme la poulie flottante Poma
			cp.y += dz_arrivee_tkd()
			bas_roue = Basis(Vector3.RIGHT, atan(pente_arrivee_tkd()))
		pivot = Node3D.new()
		pivot.name = "Inclinaison"
		pivot.transform = Transform3D(bas_roue, cp)
		g.add_child(pivot)
	if Renvoi.voulu(self):
		Renvoi.construire(self, g, aval)
		await _pause("gare : renvoi des câbles")
	else:
		var roue: Node3D = Node3D.new()
		roue.name = "Poulie"
		roue.position = cp if pivot == g else Vector3.ZERO
		pivot.add_child(roue)
		var rf: Array = roues_fixes(aval)
		_poulie(roue, Vector3.ZERO, rayon_poulie(aval) if rf.is_empty() else float(rf[0]), aval)
		await _pause("gare : poulie, pièces")
		var fixes: Array = roue.get_children().slice(_coupe_poulie)
		for n in fixes:
			roue.remove_child(n)
			if alpha != null and alpha.aval == aval:
				continue
			pivot.add_child(n)
			if pivot == g:
				(n as Node3D).position += cp
		if alpha != null and alpha.aval == aval:
			alpha.prendre_poulie(roue, fixes)
		MeshMerge.merge(roue, [], "Roue")
		await _pause("gare : poulie")
		# vitesse du câble en ligne, au rayon de la gorge ; sens de la boucle
		_poulies.append([roue, signf(_x_brin(true)) * vitesse / (rayon_poulie(aval) if rf.is_empty() else float(rf[0]))])
		if not rf.is_empty() and float(rf[1]) > 0.01:
			# deux roues de renvoi côte à côte (roues_fixes), un arbre chacune
			roue.position.x += float(rf[1])
			for n3 in fixes:
				(n3 as Node3D).position.x += float(rf[1])
				var n4: Node3D = (n3 as Node3D).duplicate() as Node3D
				n4.position.x -= 2.0 * float(rf[1])
				g.add_child(n4)
			var roue3: Node3D = roue.duplicate() as Node3D
			roue3.name = "Poulie2"
			roue3.position.x -= 2.0 * float(rf[1])
			pivot.add_child(roue3)
			_poulies.append([roue3, signf(_x_brin(true)) * vitesse / float(rf[0])])
		if funitel():
			# deux poulies côte à côte, décalées de l'écart des câbles, la seconde un peu plus bas (_boucles_tracteur) ;
			# arbre et bâti sur l'axe de la première
			roue.position.x += e_funitel() * 0.5
			for n2 in fixes:
				(n2 as Node3D).position.x += e_funitel() * 0.5
			var roue2: Node3D = roue.duplicate() as Node3D
			roue2.name = "Poulie2"
			roue2.position = roue.position + Vector3(-e_funitel(), -DY_POULIE_FUNITEL, 0.0)
			pivot.add_child(roue2)
			_poulies.append([roue2, signf(_x_brin(true)) * vitesse / rayon_poulie(aval)])
	# galets de déviation (axe vertical) : ils rentrent le câble de la voie
	# de ligne au diamètre de la poulie, juste après le nez de la gare
	for sx in ([] if fixe() or Renvoi.voulu(self) or rayon_poulie(aval) >= voie * 0.5 - 0.01 else [-1.0, 1.0]):
		for k in range(3):
			var zd: float = znez + signf(dz) * (Z_DEVIATION + 0.7 * k)
			# sous le câble, côté intérieur : là où il s'enroule (convexe)
			var xd: float = sx * (_x_rentre(Z_DEVIATION + 0.7 * k, aval) - 0.21 - diametre_cable * 0.0005)
			var yd: float = H_CABLE_GARE - (GareOeuf.plongee(Z_DEVIATION + 0.7 * k) if gare_oeuf() != null else 0.0)
			RemonteeKit.galet(g, Vector3(xd, yd, zd), 0.21)
			(g.get_child(g.get_child_count() - 1) as Node3D).transform.basis = Basis(Vector3.FORWARD, 0.0).scaled(Vector3.ONE * 0.21 / RollerMesh.R_BANDE)
			RemonteeKit.boite_en(g, Vector3(0.22, 0.04, 0.30), Vector3(xd, yd + 0.16, zd), "galva_pylone")
			if gares_1975():
				# (de même : bras court sous le longeron de la gare bâtie, la tige dépassait dans le vide)
				var h_l: float = DY_PORTEUR_PULSE + H_SUSPENTE_1975
				RemonteeKit.boite_en(g, Vector3(0.10, h_l - 0.10, 0.10), Vector3(xd, yd + (h_l + 0.16) * 0.5 + 0.02, zd), _m_charpente_pulse())
				RemonteeKit.boite_en(g, Vector3(absf(sx * voie * 0.5 - xd), 0.08, 0.10), Vector3((sx * voie * 0.5 + xd) * 0.5, yd + h_l + 0.01, zd), _m_charpente_pulse())
				continue
			RemonteeKit.boite_en(g, Vector3(0.10, 1.4, 0.10), Vector3(xd, yd + 0.86, zd), "galva_pylone")
	# ligne d'embarquement (bande jaune) côté montée en aval, côté descente en amont
	if teleski():
		# (et les poulies verticales des TKD, qui tournent : TeleskiGare._poulie_verticale)
		var garder: Array = [g.get_node("Inclinaison") if g.has_node("Inclinaison") else g.get_node("Poulie")]
		for c in g.get_children():
			if String(c.name).begins_with("PoulieVerticale"):
				garder.append(c)
		MeshMerge.merge(g, garder, "Gare")
		return
	var xb: float = _x_brin(aval)
	var l_th: float = 2.0 * l_gare + PI * voie * 0.5
	# (télésièges : plus de bande jaune, c'est le tapis et son « STOP » qui marquent l'arrêt — demande
	# d'utilisateur du 06/11/2026)
	if famille.begins_with("cabine") and not (monocable() and String(reglage("gare_batie", "")) in ["les_deux", "aval" if aval else "amont"]) and not GareTcdModerne.quai_releve(self) and GareFunitel.fiche(self, aval).is_empty():
		# (seuil de 5 cm, pied sous le sol : confondu avec le relief à 2 cm)
		RemonteeKit.boite_en(g, Vector3(voie * 0.5 + 0.8, 0.15, 0.12), Vector3(xb * 0.6, -0.025, znez + signf(dz) * (l_th - x_arret(l_th) + 0.5)), "jaune_securite")
	# (funitel : la seconde poulie aussi hors de la fusion — fondue dans le maillage fixe de la gare, son nœud tournait
	# à vide et elle restait immobile ; retour d'essai du 14/12/2026 : « il n'y en a qu'une qui tourne »)
	var tournent: Array = [g.get_node("Inclinaison") if g.has_node("Inclinaison") else g.get_node("Poulie")]
	if g.has_node("Poulie2"):
		tournent.append(g.get_node("Poulie2"))
	if g.has_node("ChariotAlpha"):
		tournent.append(g.get_node("ChariotAlpha"))
	if not deja_batie and not funitel():
		_logos_gare(g, znez, zc, aval)
		await _pause("gare : logos")
	MeshMerge.merge(g, tournent, "Gare")
	if not deja_batie:
		GareFunitel.construire(self, g, aval)
		_logos_fronton(g, znez, zc)


const FosseFunitel: GDScript = preload("res://scripts/fosse_funitel.gd")          # funitels : fosse et quai
const Renvoi: GDScript = preload("res://scripts/renvoi_funitel.gd")                # funitel : câbles sur des roues dressées
const GareTcdModerne: GDScript = preload("res://scripts/gare_tcd_moderne.gd")      # télécabines modernes : quai et fosse
const GareEnterree: GDScript = preload("res://scripts/gare_enterree.gd")          # gare sous une terrasse, garage derrière (table GARAGES)
const GareTsd: GDScript = preload("res://scripts/gare_tsd.gd")                    # télésièges débrayables : deux époques
const GareTsfRenvoi: GDScript = preload("res://scripts/gare_tsf_renvoi.gd")       # télésièges fixes : renvoi du haut
const Cabanes: GDScript = preload("res://scripts/cabanes_remontees.gd")           # cabane motrice, tableau ouvert / fermé
const Abords: GDScript = preload("res://scripts/abords_remontees.gd")             # cordes, banderoles, bornes, tourniquets
const PENTE_RAMPE: float = 0.10     # rampe d'accès côté portillons (10 %)

## Longueur de la rampe d'accès derrière chaque gare [aval, amont] : posée
## par RemonteesDomaine d'après le relief, pour que la piste arrive à
## niveau du quai côté portillons (retour d'utilisateur, 23/10/2026).
var rampes: Array = [0.0, 0.0]

## Bords du quai : [demi-largeur à gauche (x−), à droite (x+), pente du
## talus à gauche, à droite (base / hauteur)]. Télésiège : côté ARRIVÉE, le
## quai s'arrête 1,6 m après le couloir des sièges et descend en pente douce
## (1 pour 6) : le skieur qui se lève glisse dessus, hors du chemin du siège
## (retour d'utilisateur, 23/10/2026).
const PENTE_DEBARQUEMENT: float = 6.0
const L_DESCENTE: float = 4.0         # longueur de la descente de débarquement (m)


func _bords_quai(aval: bool) -> Array:
	var hw: float = (voie + 10.0) * 0.5 + elargissement(aval)
	var bq: Array = [hw, hw, PENTE_TALUS, PENTE_TALUS]
	if famille.begins_with("siege"):
		var cote: int = 1 if _x_brin(not aval) > 0.0 else 0
		bq[cote] = voie * 0.5 + 1.6
		bq[cote + 2] = PENTE_DEBARQUEMENT
	return bq

## Talus de neige damée raccordé en pente douce (environ 16°) : à 32°, les
## gares semblaient posées sur des troncs de pyramide (retour d'utilisateur,
## 25/10/2026 : « les plates-formes des gares, c'est pas comme ça en vrai »).
const PENTE_TALUS: float = 3.5      # base / hauteur


var _terrassements: Dictionary = {}


## Terrassement d'une gare (triangles, repère de la ligne) : dessus du quai
## et de la rampe d'accès, puis un talus le long de chaque bord, qui
## descend selon sa pente jusqu'à rencontrer le terrain (échantillonné tous
## les 50 cm) et s'y enfonce de 40 cm. Mis en cache : sert au maillage et
## à la collision.
## Longueur horizontale maximale d'un talus.
const TALUS_MAX: float = 20.0
## Gares posées sur un socle bâti plutôt que sur un remblai de neige : talus coupé court, puis mur raide
## jusqu'au sol, flancs dans le matériau du socle. Vallon de l'Iseran, aval : gare accolée à l'arrivée du
## Fornet sur l'éperon rocheux (bâtiment « Iseran », photos RM.net du Fornet) ; son remblai de neige
## descendait de 13 m sur 77 m de large (le « prisme blanc »).
## Le Vallon et l'arrivée du Fornet sont de plain-pied sur un palier commun (ReliefBuilder.PALIERS).


func _socle_gare(aval: bool) -> Array:
	return (DonneesStation.table("SOCLES_GARES").get(String(name), {}) as Dictionary).get(aval, [])


func _terrassement(aval: bool) -> PackedVector3Array:
	if _terrassements.has(aval):
		return _terrassements[aval]
	var pl: PackedVector3Array = GareFunitel.plancher(self, aval)
	if not pl.is_empty():
		_terrassements[aval] = FosseFunitel.creuser(self, aval, pl)
		return _terrassements[aval]
	var L: float = longueur_h()
	var y0: float = terrain(0.0 if aval else L)
	var zc: float = z_poulie(aval)
	var znez: float = 0.0 if aval else -L
	var dz: float = zc - znez
	var zm: float = (zc + znez) * 0.5 + signf(dz) * 4.0
	var long_g: float = absf(dz) + voie * 0.5 + 3.5 + 5.0
	if tricable():
		# salle de la tension (aval) ou des machines (amont) derrière le demi-tour
		var plus: float = Machinerie3S.FOND_GARE - (voie * 0.5 + 3.0)
		long_g += plus
		zm += signf(dz) * plus * 0.5
	var trou: Array = Machinerie3S.new(self).fosse(aval) if tricable() else []
	var sgr: float = signf(dz)                         # vers l'arrière de la gare
	var z_av: float = zm - sgr * long_g * 0.5
	var z_ar: float = zm + sgr * long_g * 0.5
	var lr: float = float(rampes[0 if aval else 1])
	var bq: Array = _bords_quai(aval)
	var xg: float = -float(bq[0])
	var xd: float = float(bq[1])
	# abscisses le long de la gare, de l'avant au bout de la rampe
	var zs: Array = []
	var n_q: int = int(ceil(long_g))
	for k in range(n_q + 1):
		zs.append(z_av + sgr * long_g * float(k) / n_q)
	if lr > 0.5:
		var n_r: int = int(ceil(lr))
		for k in range(1, n_r + 1):
			zs.append(z_ar + sgr * lr * float(k) / n_r)
	var haut := func(z: float) -> float:
		var au_dela: float = (z - z_ar) * sgr
		return y0 - maxf(au_dela, 0.0) * PENTE_RAMPE
	# pente douce (débarquement) sur L_DESCENTE m au plus, puis talus normal :
	# sinon, sur un terrain plus raide qu'elle, elle ne le rejoignait jamais
	var socle: Array = _socle_gare(aval)
	var t_max: float = float(socle[1]) if not socle.is_empty() else TALUS_MAX
	# (`avant` : dernier point du talus encore au-dessus du sol. Le talus y passe avant de plonger sous le relief : tiré
	# droit du sommet au pied, 0,4 m sous le sol, il coupait le relief sous un angle de quelques pour cent quand la
	# pente douce longeait le terrain, et les deux neiges étaient confondues sur une bande de plus d'un mètre de large
	# tout le long de la gare — banc_sols_gares, 20 à 30 m² par gare à Zermatt et à Poutran)
	var avant: Array = [Vector3.ZERO]
	var pied := func(p: Vector3, n: Vector3, pente: float) -> Vector3:
		var l_douce: float = L_DESCENTE if pente > PENTE_TALUS and socle.is_empty() else 0.0
		var t: float = 0.0
		var y: float = p.y
		avant[0] = p
		var releves: Array = []          # [t, hauteur du talus, sol] aux points encore au-dessus du sol
		while t < t_max + l_douce:
			var q: Vector3 = p + n * t
			y = p.y - minf(t, l_douce) / pente - maxf(t - l_douce, 0.0) / PENTE_TALUS
			var g: float = _sol(q.x, q.z)
			if y <= g:
				# (relief modelé le long du talus — pièce de plain-pied, son raccord suit la même pente : c'est le
				# talus tiré droit jusqu'au pied qui s'en écarte le plus vite ; on garde celui des deux qui rase le
				# sol, à moins de 3 cm, sur la plus petite longueur)
				var t_av0: float = Vector2(avant[0].x - p.x, avant[0].z - p.z).length()
				var rase_droit: float = 0.0
				var rase_avant: float = 0.0
				releves.append([t, g - 0.4, g])
				for k in range(1, releves.size()):
					var ra: Array = releves[k - 1]
					var rb: Array = releves[k]
					var lg_k: float = float(rb[0]) - float(ra[0])
					# [écart au sol au début, à la fin] du tronçon : talus tiré droit, puis talus par le dernier point
					for cas in [[lerpf(p.y, g - 0.4, float(ra[0]) / t) - float(ra[2]), lerpf(p.y, g - 0.4, float(rb[0]) / t) - float(rb[2]), true],
							[float(ra[1]) - float(ra[2]), float(rb[1]) - float(rb[2]), false]]:
						var d0: float = cas[0]
						var d1: float = cas[1]
						var part: float = (1.0 if absf(d0) < 0.03 else 0.0) if absf(d1 - d0) < 1e-4 \
							else maxf(minf(maxf(d0, d1), 0.03) - maxf(minf(d0, d1), -0.03), 0.0) / absf(d1 - d0)
						if bool(cas[2]):
							rase_droit += part * lg_k
						elif float(rb[0]) <= t_av0 + 0.01:
							rase_avant += part * lg_k
				if rase_droit < rase_avant - 0.05:
					avant[0] = p
				return Vector3(q.x, g - 0.4, q.z)
			releves.append([t, y, g])
			# (6 cm au moins au-dessus du sol : à 15 % de pente, le dernier demi-mètre le rasait encore)
			var pente_ici: float = 1.0 / (pente if t < l_douce else PENTE_TALUS)
			var t_av: float = maxf(t - maxf(0.06 - (y - g), 0.0) / pente_ici, 0.0)
			var q_av: Vector3 = p + n * t_av
			avant[0] = Vector3(q_av.x, p.y - minf(t_av, l_douce) / pente - maxf(t_av - l_douce, 0.0) / PENTE_TALUS, q_av.z)
			t += 0.5
		# le terrain tombe plus vite que le talus : tiré droit du quai jusqu'au sol, fondu
		# dans la pente (socle bâti : mur raide jusqu'au sol)
		if socle.is_empty():
			avant[0] = p
			for k in range(1, int(t * 2.0)):
				var qk: Vector3 = p + n * k * 0.5
				if p.y - k * 0.36 <= _sol(qk.x, qk.z):      # (36° : au plus court)
					t = k * 0.5
					break
		var q2: Vector3 = p + n * t
		return Vector3(q2.x, _sol(q2.x, q2.z) - 0.4, q2.z)
	var tri: PackedVector3Array = PackedVector3Array()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for t3 in [[a, b, c], [a, c, d]]:
			if ((t3[1] as Vector3) - (t3[0] as Vector3)).cross((t3[2] as Vector3) - (t3[0] as Vector3)).length_squared() > 1e-8:
				tri.append_array(PackedVector3Array(t3))
	# talus entre deux stations [sommet, pied, dernier point au-dessus du sol] : jusqu'à ce point, puis la plongée
	var pan := func(e0: Array, e1: Array) -> void:
		var m0: Vector3 = e0[2]
		var m1: Vector3 = e1[2]
		if m0.distance_to(e0[0]) < 0.01 and m1.distance_to(e1[0]) < 0.01:
			quad.call(e0[0], e1[0], e1[1], e0[1])
			return
		quad.call(e0[0], e1[0], m1, m0)
		quad.call(m0, m1, e1[1], e0[1])
	# dessus (percé de la fosse de la machinerie au 3S)
	if not trou.is_empty():
		var zt0: float = trou[2]
		var zt1: float = trou[3]
		for zt in [zt0, zt1]:
			if not zs.has(zt):
				zs.append(zt)
		zs.sort_custom(func(a: float, b: float) -> bool: return (a - b) * sgr < 0.0)
	for k in range(zs.size() - 1):
		var z0: float = zs[k]
		var z1: float = zs[k + 1]
		var zmid: float = (z0 + z1) * 0.5
		if not trou.is_empty() and zmid > float(trou[2]) and zmid < float(trou[3]):
			for bx in [[xg, float(trou[0])], [float(trou[1]), xd]]:
				quad.call(Vector3(bx[0], haut.call(z0), z0), Vector3(bx[1], haut.call(z0), z0), Vector3(bx[1], haut.call(z1), z1), Vector3(bx[0], haut.call(z1), z1))
			continue
		quad.call(Vector3(xg, haut.call(z0), z0), Vector3(xd, haut.call(z0), z0), Vector3(xd, haut.call(z1), z1), Vector3(xg, haut.call(z1), z1))
	# talus latéraux
	var bords: Array = [[xg, Vector3.LEFT, float(bq[2])], [xd, Vector3.RIGHT, float(bq[3])]]
	var pieds_cote: Array = []
	for bd in bords:
		var pts: Array = []
		for z in zs:
			var p: Vector3 = Vector3(bd[0], haut.call(z), z)
			var pd: Vector3 = pied.call(p, bd[1], bd[2])
			pts.append([p, pd, avant[0]])
			await _pause("gare : terrassement")      # (Leissières : 0,2 s d'un bloc sur PC)
		for k in range(pts.size() - 1):
			pan.call(pts[k], pts[k + 1])
		pieds_cote.append(pts)
	# talus des deux bouts (avant, bout de la rampe), et coins
	for bout in [[0, -sgr], [zs.size() - 1, sgr]]:
		var z: float = zs[bout[0]]
		var n: Vector3 = Vector3(0, 0, bout[1])
		var nx: int = int(ceil(xd - xg))
		var pts2: Array = []
		for k in range(nx + 1):
			var p: Vector3 = Vector3(lerpf(xg, xd, float(k) / nx), haut.call(z), z)
			var pd2: Vector3 = pied.call(p, n, PENTE_TALUS)
			pts2.append([p, pd2, avant[0]])
			await _pause("gare : terrassement")
		for k in range(pts2.size() - 1):
			pan.call(pts2[k], pts2[k + 1])
		# coins : du sommet aux pieds des deux talus voisins
		var g0: Array = pieds_cote[0][bout[0]]
		var d0: Array = pieds_cote[1][bout[0]]
		for cn in [[pts2[0], g0], [pts2[pts2.size() - 1], d0]]:
			var eb: Array = cn[0]
			var ec: Array = cn[1]
			if socle.is_empty() and (eb[1] as Vector3).distance_to(eb[0]) > 7.0:      # (grand talus fondu : coin arrondi)
				var av: Array = eb
				for kc in range(1, 7):
					var nc: Vector3 = n.slerp(Vector3(signf((eb[0] as Vector3).x), 0, 0), kc / 6.0)
					var ap: Array = [eb[0], pied.call(eb[0], nc, PENTE_TALUS), avant[0]] if kc < 6 else ec
					pan.call(av, ap)
					av = ap
				continue
			quad.call(eb[0], eb[2], ec[2], ec[2])
			quad.call(eb[2], ec[2], ec[1], eb[1])
	tri = FosseFunitel.creuser(self, aval, tri)
	_terrassements[aval] = tri
	return tri


## Triangle du dessus d'un terrassement coupé en deux par son plus grand côté jusqu'à 1,2 m, puis refusionné tant que le
## relief y est partout du même côté (sans la fusion : 125 000 triangles de trop sur neuf lignes, 28/12/2026). Range dans
## `du_dessus` l'abaissement de chaque sommet ; rend 0 (relief loin dessous), 1 (relief au niveau ou au-dessus), 2 (mêlé).
func _mailler_dessus(a: Vector3, b: Vector3, c: Vector3, bas_plat: float, du_dessus: Dictionary, fin: Array) -> int:
	var t: Array = [a, b, c]
	var im: int = 0
	for q in range(1, 3):
		if (t[q] as Vector3).distance_squared_to(t[(q + 1) % 3]) > (t[im] as Vector3).distance_squared_to(t[(im + 1) % 3]):
			im = q
	var u: Vector3 = t[im]
	var v: Vector3 = t[(im + 1) % 3]
	var w: Vector3 = t[(im + 2) % 3]
	var n0: int = fin.size()
	if u.distance_squared_to(v) > 1.44:
		var m: Vector3 = (u + v) * 0.5
		var c1: int = _mailler_dessus(u, m, w, bas_plat, du_dessus, fin)
		var c2: int = _mailler_dessus(m, v, w, bas_plat, du_dessus, fin)
		if c1 != c2 or c1 == 2:
			return 2
		fin.resize(n0)
		fin.append_array(t)
		return c1
	fin.append_array(t)
	var pres: int = 0
	for p in t:
		if not du_dessus.has(p):
			var ecart: float = _sol(p.x, p.z) - (p.y - bas_plat)      # relief au-dessus du dessus
			du_dessus[p] = bas_plat + (maxf(-ecart, 0.0) + 0.30 if ecart > -0.10 else 0.0)
		pres += 1 if float(du_dessus[p]) > bas_plat + 0.01 else 0
	return 0 if pres == 0 else (1 if pres == 3 else 2)


## Dessus des terrassements déjà bâtis : « ligne/bout » → [x, z, altitude] (les gares se bâtissent sur plusieurs fils).
static var _neiges: Dictionary = {}
static var _neiges_verrou: Mutex = Mutex.new()


## Deux gares accolées au même niveau (tronçons de part et d'autre d'une intermédiaire, départs voisins) : leurs deux
## terrassements de neige étaient confondus (banc_sols_gares, 3 Vallées : 7, 18 et 137 m²). La seconde bâtie abaisse le
## sien, de 6 cm par gare déjà à ce niveau. (Nez à 62 m l'un de l'autre quand deux tronçons se tournent le dos.) `y` : altitude prévue du dessus.
func _bas_voisin(aval: bool, y: float) -> float:
	if bouts_monde.size() < 2:
		return 0.0
	var p: Vector2 = bouts_monde[0 if aval else 1]
	var cle: String = "%s/%s" % [name, aval]
	var bas: float = 0.0
	_neiges_verrou.lock()
	var libre: bool = false
	while not libre and bas < 0.25:
		libre = true
		for k in _neiges:
			var g: Array = _neiges[k]
			if k != cle and Vector2(g[0], g[1]).distance_to(p) < 100.0 and absf(float(g[2]) - (y - bas)) < 0.045:
				libre = false
				bas += 0.06
				break
	_neiges[cle] = [p.x, p.y, y - bas]
	_neiges_verrou.unlock()
	return bas


## Maillage du terrassement (neige damée, double face, normales vers le
## haut et l'extérieur), dans le repère de la gare (posée à y0).
func _mesh_terrassement(tri: PackedVector3Array, y0: float, socle: Array = [], y_palier: float = NAN, aval: bool = true) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var palier: bool = not is_nan(y_palier)        # (altitude de la table PALIERS où la gare est posée)
	var bas_palier: float = 0.12
	var au_dessus: float = y_origine + y0 - y_palier       # (y_origine : la gare se bâtit hors du fil principal, position interdite)
	if palier and au_dessus > -0.02 and au_dessus < 0.15:
		bas_palier = au_dessus + ReliefBuilder.SOUS_PALIER + 0.12
	# hors palier : le relief passe tantôt au-dessus du dessus, tantôt juste dessous, à plat — deux neiges confondues sur
	# 6 à 13 m² par gare de télécabine (banc_sols_gares, Portes du Soleil, 28/12/2026 ; Zermatt, Poutran avant). Une
	# seule surface par endroit : sommet par sommet, là où le relief arrive à moins de 10 cm du dessus, celui-ci plonge
	# 30 cm sous le plus bas des deux et le relief reste seul ; ailleurs il est 5 cm sous le quai. Dessus redécoupé en
	# mailles de 1,2 m au plus là où le relief le traverse (_mailler_dessus) : le passage de l'un à l'autre est franc.
	var bas_plat: float = bas_palier if palier else 0.05
	bas_plat += _bas_voisin(aval, y_origine + y0 - bas_plat)
	# (gare au niveau de son palier : tout le terrassement reste abaissé d'un bloc, comme mesuré le 26/12/2026 — relief
	# plat tout autour, ses talus ne sortent nulle part)
	var tout_abaisse: bool = palier and au_dessus > -0.02 and au_dessus < 0.15
	var du_dessus: Dictionary = {}             # sommet du dessus ou de la rampe → abaissement
	if not tout_abaisse:
		var fin: Array = []
		var vus_t: int = 0
		for k in range(0, tri.size(), 3):
			# (dessus et rampe : eux seuls sont abaissés, pas les talus — abaissé lui aussi, le dernier point d'un talus
			# au-dessus du sol repassait dessous et le talus recoupait le relief en biseau)
			if absf((tri[k + 1] - tri[k]).cross(tri[k + 2] - tri[k]).normalized().y) <= 0.99:
				fin.append_array(Array(tri.slice(k, k + 3)))
				continue
			var n_av: int = du_dessus.size()
			_mailler_dessus(tri[k], tri[k + 1], tri[k + 2], bas_plat, du_dessus, fin)
			vus_t += du_dessus.size() - n_av
			if vus_t >= 60:
				vus_t = 0
				await _pause("gare : terrassement, relief")
		tri = PackedVector3Array(fin)
	# socle bâti : flancs (faces peu inclinées vers le haut) dans son matériau, dessus enneigé
	var st_f: SurfaceTool = null
	if not socle.is_empty():
		st_f = SurfaceTool.new()
		st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector3 = Vector3.ZERO
	for p in tri:
		c += p
	c /= maxf(tri.size(), 1)
	for k in range(0, tri.size(), 3):
		# (pause tous les 1 500 triangles : 20 ms d'un bloc à l'Olympique, relevé du 07/11/2026)
		if k > 0 and k % 4500 == 0:
			await _pause("gare : terrassement, maillage")
		var a: Vector3 = tri[k]
		var b: Vector3 = tri[k + 1]
		var d: Vector3 = tri[k + 2]
		var n: Vector3 = (b - a).cross(d - a).normalized()
		var m: Vector3 = (a + b + d) / 3.0
		var ref: Vector3 = Vector3.UP + Vector3(m.x - c.x, 0, m.z - c.z).normalized() * 0.5
		if n.dot(ref) < 0.0:
			n = -n
		# Godot : face avant dans le sens HORAIRE vue de la normale — sinon la
		# face est vue de dos et sa normale retournée (talus noirs)
		var ordre: Array = [a, b, d] if (b - a).cross(d - a).dot(n) < 0.0 else [a, d, b]
		var s_t: SurfaceTool = st_f if st_f != null and n.y < 0.6 else st
		# dessus du terrassement 5 cm sous son niveau : là où le relief est nivelé jusqu'au quai (pièces de plain-pied),
		# les deux surfaces étaient confondues et se disputaient l'affichage (plaques grises au pied de l'Aiguille Percée)
		# (gare sur un palier : le relief aplani au niveau du quai est la seule surface, le dessus passe 12 cm dessous —
		# à 5 cm, les deux se recoupaient à plat au bord du palier, banc_sols_gares)
		# (le relief du palier est SOUS_PALIER sous le niveau de la table, la gare parfois quelques centimètres au-dessus :
		# le dessus reste 12 cm sous ce relief ; gare nettement plus haute que le palier : 12 cm sous elle, comme avant)
		for v in ordre:
			var bas: float = 0.0
			if s_t == st:
				bas = bas_plat if tout_abaisse else float(du_dessus.get(v, 0.0))
			s_t.set_normal(n)
			s_t.add_vertex(v - Vector3(0, y0 + bas, 0))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Terrassement"
	await _pause("gare : terrassement, maillage")
	mi.mesh = MeshMerge.valider(st)
	# PC : la neige du relief elle-même (photo, neige, pistes, ombrage, été / hiver) ; la neige damée, blanche et
	# éclairée, faisait de chaque quai une dalle d'un blanc net aux bords francs sur la neige gris bleuté du relief
	# (tour des gares du 16/11/2026 : Rogoney, Cema, Madeleine, Merles, Marmottes Express…)
	var m_rel: ShaderMaterial = _neige_du_relief()
	mi.material_override = m_rel if m_rel != null \
		else FilPrincipal.copie(RemonteeKit.mat("neige_damee"), {"cull_mode": BaseMaterial3D.CULL_DISABLED})
	if st_f != null:
		var mf: MeshInstance3D = MeshInstance3D.new()
		mf.name = "Socle"
		mf.mesh = MeshMerge.valider(st_f)
		var m3: StandardMaterial3D = FilPrincipal.copie(RemonteeKit.mat(String(socle[0])), {"cull_mode": BaseMaterial3D.CULL_DISABLED})
		mf.material_override = m3
		mi.set_meta("socle", mf)
	return mi


## Matériau du sol du relief pour le dessus des terrassements (PC) : celui des pièces fines, sans trou ; null sur le
## web ou hors du jeu (cuissons, bancs sans relief).
static var _trou_vide: ImageTexture = null


func _neige_du_relief() -> ShaderMaterial:
	if OS.has_feature("web") or relief_trous == null or not is_instance_valid(relief_trous):
		return null
	var mt: Variant = relief_trous.get("_mat_terrain")
	if mt == null or not (mt is ShaderMaterial):
		return null
	_caches_verrou.lock()
	var trou: ImageTexture = _trou_vide
	_caches_verrou.unlock()
	if trou == null:
		var img: Image = Image.create(1, 1, false, Image.FORMAT_L8)
		img.fill(Color.BLACK)
		var neuf: ImageTexture = ImageTexture.create_from_image(img)
		_caches_verrou.lock()
		if _trou_vide == null:
			_trou_vide = neuf
		trou = _trou_vide
		_caches_verrou.unlock()
	var relief: Object = relief_trous
	return FilPrincipal.demander(func() -> ShaderMaterial:
		var m: ShaderMaterial = (mt as ShaderMaterial).duplicate()
		m.set_shader_parameter("piece", 1.0)
		m.set_shader_parameter("trous", trou)
		m.set_shader_parameter("emprise", Vector4(-1.0e6, -1.0e6, 1.0e6, 1.0e6))
		relief.call("_hiver_mat", m, true)
		return m)


# --- carénage de gare ------------------------------------------------------------

## Dessous du carénage au-dessus du câble (au-dessus de la poutre des pneus).
const Y_CAPOT: float = 1.25
const H_CAPOT: float = 2.9          # du dessous au faîte
const D_CAPOT: float = 1.35         # débord du carénage au-delà de la voie des véhicules


## Profil du carénage : [r, h] du bas extérieur au faîte (superellipse :
## flancs presque droits, toit bombé, comme une gélule).
func _profil_capot(Ro: float) -> Array:
	var out: Array = []
	var n: int = 14
	for i in range(n + 1):
		var a: float = PI * 0.5 * float(i) / n
		var c: float = pow(cos(a), 2.0 / 3.2)
		var sn: float = pow(sin(a), 2.0 / 3.2)
		out.append([Ro * c, H_CAPOT * sn])
	return out


static var _mats_capot: Dictionary = {}


func _mat_capot(nom: String) -> Material:
	_caches_verrou.lock()
	var deja: Material = _mats_capot.get(nom)
	_caches_verrou.unlock()
	if deja != null:
		return deja
	var m: StandardMaterial3D = FilPrincipal.copie(RemonteeKit.mat(nom), {"cull_mode": BaseMaterial3D.CULL_DISABLED})
	# (deux fils l'ont fabriqué à la fois : le premier rangé sert à tous)
	_caches_verrou.lock()
	if not _mats_capot.has(nom):
		_mats_capot[nom] = m
	var res: Material = _mats_capot[nom]
	_caches_verrou.unlock()
	return res


## Carénage BMF : coque blanche en gélule du nez de la gare jusqu'au-delà de
## la poulie, bout arrondi (en plan) vitré de grandes vitres sombres, flancs
## percés de hublots, nom de la ligne ; dessous plat avec la fente où
## passent les suspentes ; posé sur deux colonnes rondes, l'une sous la
## poulie (arbre vertical), l'autre au milieu du quai.
func _capot(g: Node3D, znez: float, zc: float, aval: bool) -> void:
	var sg: float = signf(zc - znez)
	var R: float = voie * 0.5
	var Ro: float = R + D_CAPOT
	var y0: float = H_CABLE_GARE + Y_CAPOT
	var z0: float = znez - sg * 0.6
	var prof: Array = _profil_capot(Ro)
	var st: Dictionary = {}
	var quad := func(mat: String, q: Array) -> void:
		if not st.has(mat):
			var s0: SurfaceTool = SurfaceTool.new()
			s0.begin(Mesh.PRIMITIVE_TRIANGLES)
			s0.set_smooth_group(0)
			st[mat] = s0
		var s1: SurfaceTool = st[mat]
		for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			s1.add_vertex(v)
	var h_vitre0: float = 0.18
	var h_vitre1: float = H_CAPOT * 0.74
	# partie droite : la section balayée de z0 à zc, flancs blancs
	for sx in [-1.0, 1.0]:
		for i in range(prof.size() - 1):
			var a: Array = prof[i]
			var b: Array = prof[i + 1]
			quad.call("blanc_plaque", [Vector3(sx * a[0], y0 + a[1], z0), Vector3(sx * b[0], y0 + b[1], z0),
				Vector3(sx * b[0], y0 + b[1], zc), Vector3(sx * a[0], y0 + a[1], zc)])
	# bout arrondi : le profil tourne de 180° autour de l'axe de la poulie ;
	# grande verrière sombre sur la bande centrale
	var nphi: int = 28
	for k in range(nphi):
		var p0: float = PI * float(k) / nphi
		var p1: float = PI * float(k + 1) / nphi
		for i in range(prof.size() - 1):
			var a2: Array = prof[i]
			var b2: Array = prof[i + 1]
			var pt := func(r: float, h: float, phi: float) -> Vector3:
				return Vector3(r * cos(phi), y0 + h, zc + sg * r * sin(phi))
			var hm: float = (float(a2[1]) + float(b2[1])) * 0.5
			var mat: String = "vitre_teintee" if hm > h_vitre0 and hm < h_vitre1 and k > 1 and k < nphi - 2 else "blanc_plaque"
			quad.call(mat, [pt.call(a2[0], a2[1], p0), pt.call(b2[0], b2[1], p0), pt.call(b2[0], b2[1], p1), pt.call(a2[0], a2[1], p1)])
	# dessous : bord extérieur (au-delà de la fente des suspentes) et
	# plafond intérieur ; la fente suit la boucle des véhicules
	var r_in: float = R - 0.55
	var r_out: float = R + 0.60
	for sx in [-1.0, 1.0]:
		quad.call("blanc_plaque", [Vector3(sx * r_out, y0, z0), Vector3(sx * Ro, y0, z0), Vector3(sx * Ro, y0, zc), Vector3(sx * r_out, y0, zc)])
	quad.call("blanc_plaque", [Vector3(-r_in, y0, z0), Vector3(r_in, y0, z0), Vector3(r_in, y0, zc), Vector3(-r_in, y0, zc)])
	for k in range(nphi):
		var p0b: float = PI * float(k) / nphi
		var p1b: float = PI * float(k + 1) / nphi
		var c0: Vector3 = Vector3(cos(p0b), 0, sg * sin(p0b))
		var c1: Vector3 = Vector3(cos(p1b), 0, sg * sin(p1b))
		var o: Vector3 = Vector3(0, y0, zc)
		quad.call("blanc_plaque", [o + c0 * r_out, o + c0 * Ro, o + c1 * Ro, o + c1 * r_out])
		quad.call("blanc_plaque", [o, o + c0 * r_in, o + c1 * r_in, o])
	var mesh: ArrayMesh = ArrayMesh.new()
	for mat in st.keys():
		var s2: SurfaceTool = st[mat]
		s2.index()
		s2.generate_normals()
		MeshMerge.valider(s2, mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat_capot(mat))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Capot"
	mi.mesh = mesh
	g.add_child(mi)
	# montants de la verrière, lisse basse et bandeau sous le toit
	var r_at := func(h: float) -> float:
		for i in range(prof.size() - 1):
			if h <= float(prof[i + 1][1]):
				var t: float = (h - float(prof[i][1])) / maxf(float(prof[i + 1][1]) - float(prof[i][1]), 0.001)
				return lerpf(float(prof[i][0]), float(prof[i + 1][0]), t)
		return 0.0
	for k in range(8):
		var phi: float = PI * (0.08 + 0.84 * float(k) / 7.0)
		var pts: PackedVector3Array = PackedVector3Array()
		for j in range(7):
			var h: float = lerpf(h_vitre0, h_vitre1, float(j) / 6.0)
			var r: float = r_at.call(h) + 0.02
			pts.append(Vector3(r * cos(phi), y0 + h, zc + sg * r * sin(phi)))
		RemonteeKit.tube(g, pts, 0.035, "blanc_plaque", 6)
	# hublots sombres et bandeau du nom le long des flancs
	var hh: float = 1.55
	var rh: float = r_at.call(hh)
	var lz: float = absf(zc - z0)
	var n_h: int = int(lz / 3.2)
	for sx in [-1.0, 1.0]:
		for k in range(n_h):
			var zh: float = z0 + sg * (2.0 + 3.2 * k)
			RemonteeKit.boite_en(g, Vector3(0.04, 0.42, 0.95), Vector3(sx * (rh + 0.005), y0 + hh, zh), "noir_mat")
		var rb: float = r_at.call(0.55)
		RemonteeKit.boite_en(g, Vector3(0.03, 0.30, lz * 0.55), Vector3(sx * (rb + 0.01), y0 + 0.55, (z0 + zc) * 0.5), "plaque_bleue")
		if nom_ligne == "":
			continue
		var lab: MeshInstance3D = RemonteeKit.texte_fige(g, nom_ligne.to_upper(), 96, 0.0028, Color(1, 1, 1))
		lab.position = Vector3(sx * (rb + 0.03), y0 + 0.55, (z0 + zc) * 0.5)
		lab.rotation.y = sx * PI * 0.5           # lisible de l'extérieur
	# bord de l'ouverture côté ligne : un cadre qui suit le profil
	var cadre: PackedVector3Array = PackedVector3Array()
	for i in range(prof.size()):
		cadre.append(Vector3(float(prof[i][0]), y0 + float(prof[i][1]), z0))
	for i in range(prof.size() - 2, -1, -1):
		cadre.append(Vector3(-float(prof[i][0]), y0 + float(prof[i][1]), z0))
	RemonteeKit.tube(g, cadre, 0.06, "blanc_plaque", 6)
	# colonnes rondes évasées en tête : sous la poulie, et au milieu du quai
	for zcol in [zc, (znez + zc) * 0.5 - sg * 1.0]:
		var hcol: float = (H_CABLE_GARE - 0.35) if zcol == zc else y0
		RemonteeKit.cylindre(g, 0.50, 0.50, hcol - 0.8, Transform3D(Basis.IDENTITY, Vector3(0, (hcol - 0.8) * 0.5, zcol)), "blanc_plaque", 24)
		RemonteeKit.cylindre(g, 0.50, 0.95, 0.8, Transform3D(Basis.IDENTITY, Vector3(0, hcol - 0.4, zcol)), "blanc_plaque", 24)


## Logos relevés sur les photos (LogosRemontees), sur les flancs et la face du carénage. (Pinces fixes : pas de carénage.)
func _logos_gare(g: Node3D, znez: float, zc: float, aval: bool) -> void:
	var l: Array = LOGOS.liste("gare", String(name), String(get("quartier")), String(get("station")))      # (déclarés par LigneRemontee)
	# (« …_aval » : gare du bas seulement)
	l = l.filter(func(e: Array) -> bool: return aval or not String(e[1]).ends_with("_aval")).map(func(e: Array) -> Array:
		return [e[0], String(e[1]).trim_suffix("_aval"), e[2]])
	if not l.is_empty() and not fixe():
		LOGOS.habiller_gare(g, l, H_CABLE_GARE + Y_CAPOT + 0.10, H_CABLE_GARE + Y_CAPOT + 1.9, znez, zc)


## Logos relevés sur le mur de la vraie gare : le mur le plus proche au-dessus du quai (halle de funitel : GareFunitel._fronton).
func _logos_fronton(g: Node3D, znez: float, zc: float) -> void:
	if fixe() or String(name) in CabineFunitel.SANS_PHOTO or not g.find_children("Logos*", "MeshInstance3D", true, false).is_empty():
		return
	var l: Array = LOGOS.liste("gare", String(name), String(get("quartier")), String(get("station")))
	# (gare à carénage : seulement ce qui est relevé sur un mur)
	l = LOGOS.en_fronton(l) if funitel() or tricable() else l
	LOGOS.habiller_fronton(g, l,
		Vector3(0, 0, signf(znez - zc)), H_CABLE_GARE - 1.0)


## Nom de la ligne sans le type (« TSD6 du Glacier (Glacier Express) » →
## « Glacier ») : celui des portiques et des carénages.
func nom_court() -> String:
	var re: RegEx = RegEx.create_from_string("^(TS|TC|TK|TPH)[A-Z0-9]*\\s+(de la |de l'|de l’|des |du |de )?")
	var t: String = re.sub(nom_ligne, "")
	var p: int = t.find(" (")
	if p > 0:
		t = t.substr(0, p)
	return t.strip_edges()


## Famille de carénage des gares, d'après le constructeur et l'année
## (photos des gares du domaine, reportages remontees-mecaniques.net).
## Gare du haut d'un télésiège fixe dessinée en retour à potence (GareCarenage._fixe_potence, photos du 15/12/2026,
## prises au sommet d'une ligne dont la motrice est en bas) : constructeurs alpins hors de ceux dont les gares fixes ont été dessinées sur leurs propres photos
## (Montaval, Skirail, GMM, Ingélo, Poma, Liftengineering : poutre noire et local de la motrice, inchangés), et sans
## modèle de gares imposé par la station.
func retour_en_potence() -> bool:
	if not famille.begins_with("siege_fixe") or String(reglage("modele_gares", "")) != "":
		return false
	var c: String = constructeur.to_lower()
	for k in ["montaval", "skirail", "gmm", "montaz", "ingelo", "ingélo", "poma", "liftengineering"]:
		if c.contains(k):
			return false
	return true


## TKD dessiné d'après les photos du 15/12/2026 (retour suspendu : TeleskiGare._retour_suspendu ; pylônes :
## PyloneRemontee._details_tkd_2026) : constructeurs hors de ceux dont les TKD ont été dessinés sur leurs propres
## photos (Montaval, Transcâble, Montaz-Mautino, Ingélo, Bühler : inchangés).
func tkd_dessin_2026() -> bool:
	if famille != "perche_debrayable":
		return false
	var c: String = constructeur.to_lower()
	for k in ["montaval", "transc", "montaz", "ingelo", "ingélo", "bühler"]:
		if c.contains(k):
			return false
	return true


func style_gare() -> String:
	# ligne continue : un seul appareil, le style du premier tronçon partout (les tronçons du haut n'ont souvent ni
	# constructeur ni année relevés : deux styles se faisaient face à l'intermédiaire de Saulire Express)
	var base: LigneRemontee = self
	while base.continu and base.jum_aval != null and base.jum_aval != self:
		base = base.jum_aval
	return GareCarenage.style_pour(base.constructeur, base.annee, famille)


## Gare du 3S de l'Olympique (photos des deux gares, reportage
## remontees-mecaniques.net) : grand bâtiment rectangulaire, soubassement et
## piliers d'angle en pierre, grandes verrières sur les côtés et au fond,
## toit sombre débordant, bandeau noir au nom de la ligne ; ouvert côté
## ligne au-dessus des cabines ; dedans, la charpente rouge qui porte les
## rails et les lanceurs autour de la poulie.
func _emprise_3s(aval: bool) -> Array:
	var L: float = longueur_h()
	var znez: float = 0.0 if aval else -L
	var sg: float = 1.0 if aval else -1.0
	var zc: float = znez + sg * l_gare
	var z_av: float = znez - sg * 1.0
	var z_ar: float = zc + sg * Machinerie3S.FOND_GARE
	var hx: float = voie * 0.5 + 3.4
	var hr: float = H_CABLE_GARE + 3.4
	return [hx, z_av, z_ar, hr, sg]


## Baie de porte des gares du 3S, dans les murs latéraux : [z0, z1].
func porte_3s(aval: bool) -> Array:
	var zc: float = l_gare if aval else -longueur_h() - l_gare
	var sg: float = 1.0 if aval else -1.0
	var zp: float = zc - sg * 3.0
	return [zp - sg * 1.5, zp + sg * 1.5]


func _gare_3s(g: Node3D, znez: float, zc: float, aval: bool) -> void:
	var e: Array = _emprise_3s(aval)
	var hx: float = e[0]
	var z_av: float = e[1]
	var z_ar: float = e[2]
	var hr: float = e[3]
	var sg: float = e[4]
	var zm: float = (z_av + z_ar) * 0.5
	var lz: float = absf(z_ar - z_av)
	# dalle de béton de la salle, sous les quais, autour de la fosse (sinon la neige du terrassement y entrait)
	# (en haut aussi pour une gare à l'allure propre : salle fermée de béton, la neige et ses traces de ski en
	# couvraient le sol — vues du 26/12/2026 ; la ligne d'origine garde sa salle ouverte sur la neige)
	if aval or String(reglage("style_gare", "")) != "":
		var fo: Array = Machinerie3S.new(self).fosse(aval)
		var z0_d: float = minf(z_av, z_ar)
		var z1_d: float = maxf(z_av, z_ar)
		var x0_f: float = float(fo[0])
		var x1_f: float = float(fo[1])
		var z0_f: float = clampf(float(fo[2]), z0_d, z1_d)
		var z1_f: float = clampf(float(fo[3]), z0_d, z1_d)
		for bd in [[-hx, x0_f, z0_d, z1_d], [x1_f, hx, z0_d, z1_d], [x0_f, x1_f, z0_d, z0_f], [x0_f, x1_f, z1_f, z1_d]]:
			if float(bd[1]) - float(bd[0]) > 0.01 and float(bd[3]) - float(bd[2]) > 0.01:
				RemonteeKit.boite_en(g, Vector3(float(bd[1]) - float(bd[0]), 0.06, float(bd[3]) - float(bd[2])),
					Vector3((float(bd[0]) + float(bd[1])) * 0.5, 0.0, (float(bd[2]) + float(bd[3])) * 0.5), "beton")
	# allure de la gare (réglage « style_gare ») : toit, parements et teintes dans Habillage3S
	var style: String = String(reglage("style_gare", ""))
	var m_h: Array = Habillage3S.matieres(style, aval)                    # piliers, soubassement, fronton ; parois pleines
	var m_p: String = m_h[0]
	var m_b: String = m_h[1]
	if style != "":
		Habillage3S.toit(self, g, style, aval, hx, hr, z_av, z_ar, sg)
	elif aval:
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.14, 2.0, lz + 0.2), Vector3(sx * (hx + 0.07), hr - 1.0, zm), "bois_fonce")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx, 2.0, 0.14), Vector3(0, hr - 1.0, z_av - sg * 0.07), "bois_fonce")
		var pente_t: float = deg_to_rad(28.0)
		var hp: float = (hx * 0.5 + 0.8) * tan(pente_t)
		for c in [-0.5, 0.5]:
			var xc: float = c * hx                       # faîtage de chaque chalet
			for side in [-1.0, 1.0]:
				var w: float = (hx * 0.5 + 0.9) / cos(pente_t)
				var ctr: Vector3 = Vector3(xc + side * (hx * 0.5 + 0.9) * 0.5, hr + hp * 0.5, zm)
				RemonteeKit.boite(g, Vector3(w, 0.22, lz + 1.8), Transform3D(Basis(Vector3.BACK, -side * pente_t), ctr), "toit_brun")
			for zg in [z_av - sg * 0.05, z_ar + sg * 0.05]:
				_pignon(g, xc - hx * 0.5, xc + hx * 0.5, hr, hp, zg, "bois_fonce")
	else:
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.6, 0.35, lz + 1.6), Vector3(0, hr + 0.175, zm), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(2.0 * hx + 1.7, 0.9, 0.12), Vector3(0, hr - 0.45, z_av - sg * 0.86), "cabine_noire")
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.12, 0.9, lz + 1.7), Vector3(sx * (hx + 0.86), hr - 0.45, zm), "cabine_noire")
		# panneaux solaires en sheds sur le toit
		var nz: int = int(lz / 2.6)
		for k in range(nz):
			var zk: float = lerpf(z_av, z_ar, (k + 0.5) / nz)
			RemonteeKit.boite(g, Vector3(2.0 * hx - 1.0, 0.05, 1.9), Transform3D(Basis(Vector3.RIGHT, -sg * 0.45), Vector3(0, hr + 0.75, zk)), "panneau_solaire")
	if nom_ligne != "":
		var lab: MeshInstance3D = RemonteeKit.texte_fige(g, "Téléphérique de l'Olympique" if nom_ligne.find("Olympique") >= 0 \
				else nom_ligne, 140, 0.0045, Color(1, 1, 1))
		lab.position = Vector3(0, hr - 0.45, z_av - sg * 0.93)
		lab.rotation.y = 0.0 if sg < 0.0 else PI
	# piliers d'angle et trumeaux en pierre, soubassement en pierre,
	# verrières entre eux (côtés et fond) ; ouvert côté ligne
	var piliers: Array = []
	for sx in [-1.0, 1.0]:
		var n_p: int = int(ceil(lz / 7.0))
		for k in range(n_p + 1):
			piliers.append(Vector3(sx * hx, 0, lerpf(z_av, z_ar, float(k) / n_p)))
	for k in range(1, 4):
		piliers.append(Vector3(lerpf(-hx, hx, float(k) / 4.0), 0, z_ar))
	for p in piliers:
		RemonteeKit.boite_en(g, Vector3(1.1, hr, 1.1), p + Vector3(0, hr * 0.5, 0), m_p)
	# verrières le long de la salle d'embarquement ; derrière le demi-tour, la
	# salle de la tension (aval) ou des machines (amont), bardée, sans vitres
	var z_cl: float = zc + sg * (voie * 0.5 + 3.0)
	var lz_v: float = absf(z_cl - z_av)
	var zm_v: float = (z_av + z_cl) * 0.5
	var lz_m: float = absf(z_ar - z_cl)
	var zm_m: float = (z_cl + z_ar) * 0.5
	# portes : une baie de 3 m dans chaque mur latéral, au droit du
	# demi-tour où l'on embarque (retour d'utilisateur, 25/10/2026 : « entrées des
	# gares — on passe à travers les murs »)
	var zp: Array = porte_3s(aval)
	for sx in [-1.0, 1.0]:
		for seg in [[z_av, zp[0]], [zp[1], z_ar]]:
			var la: float = absf(float(seg[1]) - float(seg[0]))
			RemonteeKit.boite_en(g, Vector3(0.5, 1.0, la), Vector3(sx * hx, 0.5, (float(seg[0]) + float(seg[1])) * 0.5), m_p)
		for seg2 in [[z_av, zp[0]], [zp[1], z_cl]]:
			var lb: float = absf(float(seg2[1]) - float(seg2[0]))
			RemonteeKit.boite_en(g, Vector3(0.06, hr - 1.0, lb), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, (float(seg2[0]) + float(seg2[1])) * 0.5), "vitre_teintee")
		# baie : linteau, montants, seuil, panneau
		var zpm: float = (float(zp[0]) + float(zp[1])) * 0.5
		RemonteeKit.boite_en(g, Vector3(0.5, hr - 2.6, 3.2), Vector3(sx * hx, 2.6 + (hr - 2.6) * 0.5, zpm), m_p)
		for zz in zp:
			RemonteeKit.boite_en(g, Vector3(0.6, 2.6, 0.2), Vector3(sx * hx, 1.3, float(zz)), "noir_mat")
		var lab: MeshInstance3D = RemonteeKit.texte_fige(g, "ENTRÉE\nSORTIE", 40, 0.004, Color(0.55, 0.05, 0.08))
		lab.position = Vector3(sx * (hx + 0.27), 3.0, zpm)
		lab.rotation.y = sx * PI * 0.5
		var n_m: int = int(lz_v / 1.8)
		for k in range(n_m + 1):
			var zz: float = lerpf(z_av, z_cl, float(k) / n_m)
			RemonteeKit.boite_en(g, Vector3(0.10, hr - 1.0, 0.08), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, zz), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(0.10, 0.10, lz_v), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, zm_v), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(0.25, hr - 1.0, lz_m), Vector3(sx * hx, 1.0 + (hr - 1.0) * 0.5, zm_m), m_b)
	RemonteeKit.boite_en(g, Vector3(2.0 * hx, 1.0, 0.5), Vector3(0, 0.5, z_ar), m_p)
	RemonteeKit.boite_en(g, Vector3(2.0 * hx, hr - 1.0, 0.25), Vector3(0, 1.0 + (hr - 1.0) * 0.5, z_ar), m_b)
	# cloison entre la salle d'embarquement et la machinerie : deux trumeaux
	# de part et d'autre du passage des câbles, imposte au-dessus
	var rp3: float = rayon_poulie()
	for sx2 in [-1.0, 1.0]:
		var xa: float = rp3 + 1.3
		RemonteeKit.boite_en(g, Vector3(hx - xa, hr, 0.3), Vector3(sx2 * (xa + hx) * 0.5, hr * 0.5, z_cl), m_p)
	# (imposte au-dessus des grandes poulies bleues de renvoi, à cheval sur la cloison côté aval : elles tournaient
	# dans l'imposte — retour d'essai PC/PWA du 01/12/2026 : « les poulies bleues en bas du 3S tournent dans le
	# plafond » ; sommet des poulies à y_plafond − 1,05, imposte 0,25 m au-dessus)
	var y_imp: float = H_CABLE_GARE + 1.4
	if aval:
		y_imp = maxf(y_imp, hr - 0.2 - Machinerie3S.H_RENVOIS + 0.25)
	RemonteeKit.boite_en(g, Vector3(2.0 * (rp3 + 1.3), hr - y_imp, 0.3), Vector3(0, hr - (hr - y_imp) * 0.5, z_cl), m_p)
	# fronton côté ligne, au-dessus du passage des cabines
	var h_pass: float = H_CABLE_GARE + 1.6
	RemonteeKit.boite_en(g, Vector3(2.0 * hx, hr - h_pass, 0.5), Vector3(0, h_pass + (hr - h_pass) * 0.5, z_av), m_p)
	# gros pilier rond au centre du demi-tour, sous l'anneau rouge (vidéos :
	# anthracite en bas, blanc à bande grise en haut)
	var hpil: float = Y_CAPOT + H_CABLE_GARE + 0.2
	RemonteeKit.cylindre(g, 1.1, 1.1, hpil, Transform3D(Basis.IDENTITY, Vector3(0, hpil * 0.5, zc)), Habillage3S.pilier(style, aval), 32)
	if not aval and style == "":
		RemonteeKit.cylindre(g, 1.12, 1.12, 2.0, Transform3D(Basis.IDENTITY, Vector3(0, 1.0, zc)), "peinture_anthracite", 32)
	RemonteeKit.boite_en(g, Vector3(0.9, H_CABLE_GARE - 0.4, 0.9), Vector3(0, (H_CABLE_GARE - 0.4) * 0.5, (znez + zc) * 0.5), Habillage3S.charpente(style))
	# sabots de nez (vidéos de la ligne) : de chaque côté, un long caisson
	# gris sort du bâtiment en porte-à-faux sous les porteurs et suit leur
	# arrondi jusqu'à la ligne ; au bout, de grandes béquilles inclinées
	# posées au sol devant la gare, entretoisées entre les deux voies
	# (retour d'utilisateur, 25/10/2026 : « faut faire les supports métalliques
	# qui permettent l'arrondi du câble à l'entrée des gares »)
	# Deux JOUES par voie, une sous chaque porteur (gorge sur le dessus, au ras du câble), et le tracteur dans la
	# fente entre elles, sur ses galets (retour d'utilisateur du 28/11/2026 : « le câble du 3S a tendance à rentrer
	# à l'intérieur des supports qui sont en sortie des gares » — le caisson plein de 0,9 m, centré sur la voie,
	# englobait le tracteur, 0,42 m sous les porteurs ; même dessin qu'aux gares du Fornet le 12/11)
	var L3: float = longueur_h()
	var d_bout: float = NEZ_3S + 1.0
	var ext: Array = []
	var e_p: float = VehiculeRemontee.E_PORTEURS_3S * 0.5
	# (joues amincies par le bas, le dessus et sa gorge inchangés — retour d'essai PC/PWA du 01/12/2026 : « le support
	# des câbles du 3S est trop épais, réduis son épaisseur par le bas mais garde le haut qui est bien dessiné » ;
	# 0,8 m avant ; les galets du tracteur pendent dessous dans des chapes)
	var h_j: float = 0.45
	for sx3 in [-1.0, 1.0]:
		var xb: float = sx3 * voie * 0.5
		var montee3: bool = sx3 == signf(_x_brin(true))
		var pts: Array = []
		for k3 in range(15):
			var dd: float = lerpf(-6.0, d_bout, float(k3) / 14.0)      # depuis le nez, vers la ligne
			var dl: float = dd if aval else L3 - dd
			var yc: float = y_cable(clampf(dl, 0.0, L3), montee3) if dd > 0.0 else terrain(0.0 if aval else L3) + H_CABLE_GARE
			pts.append(Vector3(xb, yc - g.position.y - 0.55, -dl))
		for k4 in range(pts.size() - 1):
			var pa: Vector3 = pts[k4] + Vector3(0, 0.55, 0)          # axe des porteurs
			var pb: Vector3 = pts[k4 + 1] + Vector3(0, 0.55, 0)
			for side in [-1.0, 1.0]:
				# (dessus des joues 3 cm sous la garniture de la gorge : à 5 mm, les deux gris se disputaient l'affichage)
				var oj: Vector3 = Vector3(side * e_p, -0.06 - (h_j - 0.03) * 0.5, 0)
				RemonteeKit.poutre(g, pa + oj, pb + oj, 0.24, h_j - 0.03, "peinture_gris")
				var og: Vector3 = Vector3(side * e_p, -0.04, 0)
				RemonteeKit.poutre(g, pa + og, pb + og, 0.11, 0.03, "acier_noir")    # gorge garnie
			# galets du tracteur dans la fente, axe d'une joue à l'autre ; entretoise dessous
			if k4 % 2 == 0:
				var pm: Vector3 = (pa + pb) * 0.5
				var yg: float = pm.y + VehiculeRemontee.Y_TRACTEUR_3S - diametre_cable * 0.0005 - 0.15
				RemonteeKit.galet(g, Vector3(xb, yg, pm.z), 0.15)
				RemonteeKit.cylindre(g, 0.02, 0.02, 2.0 * e_p, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(xb, yg, pm.z)), "acier_noir", 8)
				var y_bas_j: float = pm.y - 0.03 - h_j
				if yg - 0.05 < y_bas_j:
					# chapes : sous chaque joue, une plaque descend jusqu'à l'axe du galet
					for side2 in [-1.0, 1.0]:
						var hc: float = y_bas_j - (yg - 0.06)
						RemonteeKit.boite_en(g, Vector3(0.04, hc, 0.26), Vector3(xb + side2 * e_p, y_bas_j - hc * 0.5, pm.z), "peinture_gris")
				else:
					RemonteeKit.boite_en(g, Vector3(2.0 * e_p + 0.24, 0.10, 0.20), Vector3(xb, y_bas_j + 0.05, pm.z), "peinture_gris")
		ext.append(pts[pts.size() - 1])
		# béquilles depuis le sol ENTRE les deux voies (retour d'utilisateur,
		# 27/10/2026 : posées de part et d'autre de chaque voie, on les
		# traversait en cabine et à pied), au bout et au milieu du porte-à-faux :
		# un pied côté intérieur, incliné vers le caisson
		for p4 in [pts[pts.size() - 1], pts[pts.size() - 4]]:
			var zp4: float = (p4 as Vector3).z + sg * 3.0
			# poteau droit hors du gabarit des cabines (2 m de l'axe de la voie),
			# bras horizontal sous le caisson
			var xs: float = xb - sx3 * minf(voie * 0.5 - 0.6, 2.0)
			var ys4: float = _sol(xs, zp4) - g.position.y
			var y_bras: float = (p4 as Vector3).y + 0.55 - 0.03 - h_j - 0.14
			RemonteeKit.poutre(g, Vector3(xs, ys4, zp4), Vector3(xs, y_bras, zp4), 0.32, 0.32, "galva_pylone")
			RemonteeKit.poutre(g, Vector3(xs, y_bras, zp4), Vector3(xb, y_bras, zp4), 0.28, 0.28, "galva_pylone")
			RemonteeKit.boite_en(g, Vector3(0.9, 0.5, 0.9), Vector3(xs, ys4 - 0.1, zp4), "beton")
	# entretoise entre les deux voies, au bout
	var y_ent: float = 0.55 - 0.03 - h_j - 0.25
	RemonteeKit.poutre(g, (ext[0] as Vector3) + Vector3(0, y_ent, 0), (ext[1] as Vector3) + Vector3(0, y_ent, 0), 0.35, 0.5, "galva_pylone")


## Pignon triangulaire (x0..x1 à la base y, sommet + h au milieu), plan z.
func _pignon(g: Node3D, x0: float, x1: float, y: float, h: float, z: float, m: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a: Vector3 = Vector3(x0, y, z)
	var b: Vector3 = Vector3(x1, y, z)
	var c: Vector3 = Vector3((x0 + x1) * 0.5, y + h, z)
	for tri in [[a, b, c, Vector3.BACK], [a, c, b, Vector3.FORWARD]]:
		for k in range(3):
			st.set_normal(tri[3])
			st.add_vertex(tri[k])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshMerge.valider(st)
	mi.material_override = RemonteeKit.mat(m)
	g.add_child(mi)


## Fosses de l'Olympique (contrepoids, motrice) : le relief y est percé tant
## que la ligne est construite (posé par RemonteesDomaine).
var relief_trous: ReliefBuilder = null


func _percer_fosses() -> void:
	if relief_trous != null and Renvoi.voulu(self):
		for a in [true, false]:
			var vol: Array = FosseFunitel.volumes(self, a)
			if not vol.is_empty():
				relief_trous.percer_volume("%s_%s_fosse" % [name, "aval" if a else "amont"], vol, true)
		return
	if relief_trous == null or not tricable():
		return
	var m: Machinerie3S = Machinerie3S.new(self)
	for aval in [true, false]:
		var f: Array = m.fosse(aval)
		var bb: Rect2 = Rect2()
		var prem: bool = true
		for x in [f[0], f[1]]:
			for z in [f[2], f[3]]:
				var w: Vector3 = global_transform * Vector3(float(x), 0.0, float(z))
				if prem:
					bb = Rect2(w.x, w.z, 0.0, 0.0)
					prem = false
				else:
					bb = bb.expand(Vector2(w.x, w.z))
		relief_trous.percer("%s_%s" % [name, "aval" if aval else "amont"], bb)
		# salle à dalle de béton (_gare_3s) : le relief n'est pas dessiné dans l'épaisseur de la dalle et juste au-dessus —
		# il l'affleurait à 2 cm sur 35 m² en haut des Prodains (banc_sols_gares, 28/12/2026)
		if aval or String(reglage("style_gare", "")) != "":
			var e: Array = _emprise_3s(aval)
			var y_d: float = terrain(0.0 if aval else longueur_h())
			relief_trous.percer_volume("%s_%s_dalle" % [name, "aval" if aval else "amont"], [global_transform * Transform3D(
				Basis.from_scale(Vector3(float(e[0]), 0.6, absf(float(e[2]) - float(e[1])) * 0.5)),
				Vector3(0.0, y_d - 0.5, (float(e[1]) + float(e[2])) * 0.5))])


func _reboucher_fosses() -> void:
	if relief_trous != null and Renvoi.voulu(self):
		for a in ["aval", "amont"]:
			relief_trous.reboucher_volume("%s_%s_fosse" % [name, a])
		return
	if relief_trous == null or not tricable():
		return
	for k in ["aval", "amont"]:
		relief_trous.reboucher("%s_%s" % [name, k])
		relief_trous.reboucher_volume("%s_%s_dalle" % [name, k])


## Cabine du conducteur en pierre (photos des deux gares) : à côté du quai
## d'embarquement, côté extérieur, toit à deux pans en bardeaux sombres.
func _cabine_conducteur(g: Node3D, _znez: float, dz: float, aval: bool) -> void:
	if GareHaute.voulue(self, aval) or not GareEnterree.fiche(self, aval).is_empty():
		return
	var c: Vector3 = _pos_cabine_conducteur(aval)
	c.y = 0.0
	if not aval and Abords.hors_tignes() and (GareTsfRenvoi.ici(self, aval) or GareTsd.ancienne(self)):
		# portique de sortie, au-delà de la cabane (hors du quai et du chemin des sièges)
		var sxc: float = signf(_x_brin(aval))
		var op: Vector3 = c + Vector3(sxc * 2.9, 0, 0)
		Abords.portique_sortie(g, op, op + Vector3(sxc * 0.2, 0, -signf(dz) * 2.8), -sxc)
	if GareTsfRenvoi.ici(self, aval) or GareDelta.voulue(self):
		GareTsfRenvoi.cabanon(g, c, signf(_x_brin(aval)), signf(dz))
	elif not aval and GareTsd.ancienne(self):
		Cabanes.motrice(self, g, c, signf(_x_brin(aval)), signf(dz))
	elif aval and GareTsd.ancienne(self):
		Cabanes.local_blanc(self, g, c, signf(_x_brin(aval)), signf(dz))
	elif chalet_moderne():
		_chalet_moderne(g, c, signf(_x_brin(aval)), signf(dz))
	else:
		_chalet(g, c, signf(_x_brin(aval)), signf(dz))
		if aval and Cabanes.hors_tignes():       # tableau « ouvert / fermé » sur le pignon tourné vers la file
			Cabanes.tableau(self, g, c + Vector3(0, 1.75, signf(dz) * 1.84), 0.0 if dz > 0.0 else PI)


## Installation récente (année connue, 2005 ou après) : chalet d'opérateur contemporain, aux deux gares des télésièges
## et des télécabines ; sinon le petit chalet à deux pans (télésièges) ou le grand chalet de gare (télécabines). Année
## inconnue : l'ancien.
const ANNEE_CHALET_MODERNE: int = 2005
const CHALET_MODERNE: Vector3 = Vector3(3.2, 2.75, 5.4)       # profondeur, hauteur des murs, longueur (m)


func chalet_moderne() -> bool:
	return annee >= ANNEE_CHALET_MODERNE


## Chalet d'opérateur contemporain, d'après photo d'utilisateur (23/12/2026, « joli chalet de remontée mécanique ») :
## bardage de mélèze clair à lames verticales, toit plat débordant à rive anthracite qui se retourne en arrondi sur un
## pignon et descend jusqu'au sol, auvent à chevrons apparents de l'autre côté (porte dessous), bandeau vitré d'angle
## vers le quai (intérieur éclairé : « vitre_chalet »), corbeaux de bois sous la rive, projecteur, totem noir au nom
## de la remontée, neige sur le toit. Vitre du côté opposé à xb ; auvent vers la poulie (sg), totem vers l'arrivée.
func _chalet_moderne(g: Node3D, c: Vector3, xb: float, sg: float) -> void:
	const LX: float = CHALET_MODERNE.x
	const H: float = CHALET_MODERNE.y
	const LZ: float = CHALET_MODERNE.z
	const DEB: float = 0.30          # débord de la rive, devant et derrière
	const AUV: float = 1.5           # auvent
	const E_TOIT: float = 0.24
	const R: float = 0.45            # rayon intérieur du retour arrondi
	const E_PEAU: float = 0.14
	var gris: String = "peinture_anthracite"
	var f: float = -xb
	c += Vector3(xb * 0.1, 0, 0)
	var lt: float = LX + 2.0 * DEB
	RemonteeKit.boite_en(g, Vector3(LX + 0.04, 0.12, LZ + 0.04), c + Vector3(0, 0.06, 0), gris)
	RemonteeKit.boite_en(g, Vector3(LX, H - 0.12, LZ), c + Vector3(0, 0.12 + (H - 0.12) * 0.5, 0), "bardage_clair")
	# toit plat, de l'arrondi au bout de l'auvent ; sous-face et chevrons de l'auvent en bois
	var z0: float = -sg * (LZ * 0.5 - R)
	var z1: float = sg * (LZ * 0.5 + AUV)
	RemonteeKit.boite_en(g, Vector3(lt, E_TOIT, absf(z1 - z0)), c + Vector3(0, H + E_TOIT * 0.5, (z0 + z1) * 0.5), gris)
	RemonteeKit.boite_en(g, Vector3(lt - 0.10, 0.04, AUV - 0.05), c + Vector3(0, H - 0.02, sg * (LZ * 0.5 + AUV * 0.5)), "bardage_clair")
	for i in range(7):
		var xc: float = -lt * 0.5 + 0.12 + (lt - 0.24) * i / 6.0
		RemonteeKit.boite_en(g, Vector3(0.08, 0.16, AUV - 0.10 - 0.05 * absf(i - 3.0)), c + Vector3(xc, H - 0.12, sg * (LZ * 0.5 + AUV * 0.5 - 0.03 * absf(i - 3.0))), "bois_meleze")
	# retour arrondi de la rive sur le pignon côté arrivée, puis peau jusqu'au sol
	var ro: float = R + E_PEAU
	var yc: float = H + E_TOIT - ro
	const N_ARC: int = 6
	for i in range(N_ARC):
		var a: float = (i + 0.5) * PI * 0.5 / N_ARC
		var p: Vector3 = c + Vector3(0, yc + cos(a) * (ro - E_PEAU * 0.5), z0 - sg * sin(a) * (ro - E_PEAU * 0.5))
		RemonteeKit.boite(g, Vector3(lt, E_PEAU, ro * PI * 0.5 / N_ARC * 1.06), Transform3D(Basis(Vector3.RIGHT, -sg * a), p), gris)
	RemonteeKit.boite_en(g, Vector3(lt, yc, E_PEAU), c + Vector3(0, yc * 0.5, z0 - sg * (ro - E_PEAU * 0.5)), gris)
	# neige sur le toit
	RemonteeKit.coussin(g, Vector3(lt - 0.06, 0.34, absf(z1 - z0) + 0.30), Transform3D(Basis.IDENTITY, c + Vector3(0, H + E_TOIT + 0.16, (z0 + z1) * 0.5 - sg * 0.12)), "neige_damee", 0.15)
	# corbeaux de bois sous la rive, côté quai
	for i in range(4):
		RemonteeKit.boite_en(g, Vector3(0.20, 0.24, 0.14), c + Vector3(f * (LX * 0.5 + 0.10), H - 0.12, -sg * (LZ * 0.5 - 0.9) + sg * i * 1.15), "bois_meleze")
	# bandeau vitré d'angle : façade côté quai, retour sur le pignon de l'auvent
	const Y_V: float = 1.55
	const H_V: float = 1.15
	const L_V: float = 3.5
	const L_RET: float = 1.1
	var zv: float = sg * (LZ * 0.5 - L_V * 0.5)
	var xf_: float = f * LX * 0.5
	RemonteeKit.boite_en(g, Vector3(0.06, H_V + 0.14, L_V + 0.06), c + Vector3(xf_ + f * 0.02, Y_V, zv + sg * 0.03), gris)
	RemonteeKit.boite_en(g, Vector3(0.03, H_V, L_V - 0.08), c + Vector3(xf_ + f * 0.045, Y_V, zv), "vitre_chalet")
	for k in [-0.5, 0.5, 1.5]:
		RemonteeKit.boite_en(g, Vector3(0.05, H_V, 0.07), c + Vector3(xf_ + f * 0.055, Y_V, zv + sg * (k - 0.5) * (L_V / 3.0) + sg * L_V / 6.0), gris)
	RemonteeKit.boite_en(g, Vector3(0.12, 0.05, L_V + 0.16), c + Vector3(xf_ + f * 0.05, Y_V - H_V * 0.5 - 0.09, zv), "bois_meleze")
	var zp: float = sg * LZ * 0.5
	RemonteeKit.boite_en(g, Vector3(L_RET + 0.06, H_V + 0.14, 0.06), c + Vector3(xf_ - f * L_RET * 0.5 + f * 0.03, Y_V, zp + sg * 0.02), gris)
	RemonteeKit.boite_en(g, Vector3(L_RET - 0.08, H_V, 0.03), c + Vector3(xf_ - f * L_RET * 0.5, Y_V, zp + sg * 0.045), "vitre_chalet")
	RemonteeKit.boite_en(g, Vector3(0.09, H_V + 0.14, 0.09), c + Vector3(xf_ + f * 0.03, Y_V, zp + sg * 0.03), gris)
	# porte sous l'auvent
	RemonteeKit.boite_en(g, Vector3(1.02, 2.12, 0.04), c + Vector3(-f * 0.75, 0.12 + 1.06, zp + sg * 0.02), gris)
	RemonteeKit.boite_en(g, Vector3(0.88, 2.02, 0.05), c + Vector3(-f * 0.75, 0.12 + 1.03, zp + sg * 0.03), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(0.03, 0.03, 0.12), c + Vector3(-f * 0.42, 1.15, zp + sg * 0.09), "acier")
	# projecteur au-dessus du bandeau vitré
	RemonteeKit.boite_en(g, Vector3(0.07, 0.16, 0.22), c + Vector3(xf_ + f * 0.06, Y_V + H_V * 0.5 + 0.22, zv - sg * 0.6), gris)
	# totem noir au nom de la remontée, contre la façade, vers l'arrivée
	const H_TOT: float = 2.3
	const L_TOT: float = 0.82
	var pt: Vector3 = c + Vector3(xf_ + f * 0.10, 0.25 + H_TOT * 0.5, -sg * (LZ * 0.5 - 0.75))
	RemonteeKit.boite_en(g, Vector3(0.07, H_TOT, L_TOT), pt, "noir_mat")
	RemonteeKit.boite_en(g, Vector3(0.02, 0.10, 0.20), pt + Vector3(f * 0.036, 0.42, sg * 0.13), "vert_sol_machine")
	RemonteeKit.boite_en(g, Vector3(0.02, 0.10, 0.20), pt + Vector3(f * 0.036, 0.42, -sg * 0.13), "rouge_val")
	var mots: PackedStringArray = nom_ligne.to_upper().split(" ", false)
	var lignes_t: Array = []
	var cour: String = ""
	for mot in mots:
		if cour != "" and (cour + " " + mot).length() > 12:
			lignes_t.append(cour)
			cour = mot
		else:
			cour = mot if cour == "" else cour + " " + mot
	if cour != "":
		lignes_t.append(cour)
	lignes_t = lignes_t.slice(0, 3)
	var plus_long: int = 1
	for t in lignes_t:
		plus_long = maxi(plus_long, String(t).length())
	var px: float = minf(0.0020, (L_TOT - 0.12) / (plus_long * 64.0 * 0.62))
	for i in range(lignes_t.size()):
		var tx: MeshInstance3D = RemonteeKit.texte_fige(g, String(lignes_t[i]), 64, px, Color(0.95, 0.95, 0.95), HORIZONTAL_ALIGNMENT_CENTER, true)
		tx.transform = Transform3D(Basis(Vector3.UP, f * PI * 0.5), pt + Vector3(f * 0.04, 0.78 - i * px * 64.0 * 1.25, 0))


## Chalet du conducteur (gares) ou du perchman (sommet d'un télésiège de crête) : vitre du côté opposé à xb.
func _chalet(g: Node3D, c: Vector3, xb: float, sg: float) -> void:
	# petit chalet de bois (retour d'utilisateur, 04/11/2026) : soubassement de pierre, bardage, toit à deux pans
	const LX: float = 3.0
	const LZ: float = 3.6
	const H_MUR: float = 2.5
	const PENTE: float = 0.48
	var h_toit: float = LX * 0.5 * tan(PENTE)
	RemonteeKit.boite_en(g, Vector3(LX + 0.06, 0.5, LZ + 0.06), c + Vector3(0, 0.25, 0), "pierre")
	RemonteeKit.boite_en(g, Vector3(LX, H_MUR - 0.5, LZ), c + Vector3(0, 0.5 + (H_MUR - 0.5) * 0.5, 0), "bois_meleze")
	# lames du bardage
	for yl in [0.95, 1.4, 1.85, 2.3]:
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.02, 0.03, LZ), c + Vector3(sx * (LX * 0.5 + 0.01), yl, 0), "bois_fonce")
			RemonteeKit.boite_en(g, Vector3(LX, 0.03, 0.02), c + Vector3(0, yl, sx * (LZ * 0.5 + 0.01)), "bois_fonce")
	# pignons
	for sz in [-1.0, 1.0]:
		for j in range(4):
			var yp: float = H_MUR + (j + 0.5) * h_toit / 4.0
			var demi_p: float = (H_MUR + h_toit - yp) / tan(PENTE)
			RemonteeKit.boite_en(g, Vector3(demi_p * 2.0, h_toit / 4.0 + 0.01, 0.10), c + Vector3(0, yp, sz * (LZ * 0.5 - 0.05)), "bois_meleze")
	# deux pans qui descendent du faîtage, avec débord
	for sx in [-1.0, 1.0]:
		var lp: float = (LX * 0.5 + 0.35) / cos(PENTE)
		var xm: float = sx * (LX * 0.5 + 0.35) * 0.5
		var pan: Transform3D = Transform3D(Basis(Vector3.BACK, -sx * PENTE), c + Vector3(xm, H_MUR + h_toit - absf(xm) * tan(PENTE) + 0.06, 0))
		RemonteeKit.boite(g, Vector3(lp, 0.10, LZ + 0.5), pan, "toit_brun")
	# grande vitre côté quai, porte côté aval
	RemonteeKit.boite_en(g, Vector3(0.05, 1.0, 2.2), c + Vector3(-xb * 1.52, 1.45, 0), "vitre_teintee")
	RemonteeKit.boite_en(g, Vector3(0.9, 2.0, 0.05), c + Vector3(0, 1.0, sg * -1.82), "bois_fonce")


func _pos_cabine_conducteur(aval: bool) -> Vector3:
	if not GareEnterree.fiche(self, aval).is_empty():
		return GareEnterree.local(self, aval)
	var L: float = longueur_h()
	var znez: float = 0.0 if aval else -L
	var sg: float = 1.0 if aval else -1.0
	var xb: float = signf(_x_brin(aval))
	if not aval and GareDelta.voulue(self):
		var pd: Vector2 = GareDelta.place_cabanon(self)
		return Vector3(xb * pd.x, terrain(L), znez - l_gare - pd.y)
	# télécabine : à 4,5 m du capot, comme son ancien bâtiment de gare (le quai reste libre le long des cabines)
	var ecart: float = 4.5 + CHALET_MODERNE.x * 0.5 if famille.begins_with("cabine") and style_gare() != "bmf" else 1.8
	return Vector3(xb * (voie * 0.5 + D_CAPOT + ecart + elargissement(aval)), terrain(0.0 if aval else L), znez + sg * (minf(L_FREIN, l_gare * 0.4) + 3.0))


func _collisions_fixes() -> void:
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsLigne"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	_enfant(corps)
	var boite := func(taille: Vector3, centre: Vector3) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = taille
		cs.shape = b
		cs.position = centre
		corps.add_child(cs)
	if teleski():
		# fûts des potences, là où elles sont (virage : à côté de l'axe)
		for q in _pyl:
			var py: PyloneRemontee = q[0]
			if py.style != "teleski" or py.hauteur < 0.1:
				continue          # (hauteur nulle ou négative : rien à heurter)
			var cs1: CollisionShape3D = CollisionShape3D.new()
			var cy1: CylinderShape3D = CylinderShape3D.new()
			cy1.radius = 0.22
			cy1.height = py.hauteur
			cs1.shape = cy1
			cs1.position = py.position + Vector3(py.x_fut, py.hauteur * 0.5, 0)
			corps.add_child(cs1)
	for i in range(0 if teleski() else pylones.size()):
		var d: float = float(pylones[i]["d"])
		# (au sol affiché, comme le fût dessiné : sur le profil de la ligne, le massif du P7 de Brévières, au bord du
		# remblai du palier des Boisses, flottait 4 m au-dessus du sol — banc des garde-fous, 25/11/2026)
		var dx: float = decalage_axe(d)            # (ligne à virage : le fût est sous l'axe coudé, pas sur la droite des gares)
		var t: float = minf(terrain(d), _sol(dx, -d))
		var h: float = _tetes[i] - t - (PyloneRemontee.DESSUS_TRAVERSE_COMPRESSION if _compression(pylones[i]) else _dessus_traverse())
		if tricable():
			h = _tetes[i] - t - 3.0
			boite.call(Vector3(clampf(h * 0.22, 4.0, 12.0), h, clampf(h * 0.22, 4.0, 12.0) * 0.6), Vector3(0, t + h * 0.5, -d))
			continue
		var e_c: float = 4.0
		var fd: Dictionary = {} if funitel() else PyloneFunitel.fiche(reglage("dessin_pylones", {}), d)
		var fo: String = PyloneTripode.forme(fd)
		if fo == "deux_futs":
			for j in PyloneTripode.tubes(voie):
				var pj: Vector2 = Vector2(dx, -d) + Vector2(j.x, 0.0).rotated((cap_axe(d - 2.0) + cap_axe(d + 2.0)) * 0.5)
				boite.call(Vector3(0.6, 9.0, 0.6), Vector3(pj.x, t + 3.5, pj.y))
			continue
		if fo in ["portique", "suspendu"]:
			# (portique d'un monocâble : ses quatre jambes, rien dans l'axe ; poutre portée par la gare : rien au sol)
			for j in (PyloneTripode.jambes(voie, _tetes[i] - t + PyloneTripode.H_POUTRE) if fo == "portique" else []):
				boite.call(Vector3(1.0, 5.0, 1.0), Vector3(j.x, t + 1.2, -d + j.y))
			continue
		var incl: float = 0.0 if pylones[i].get("croisement", false) or not fo.is_empty() else PyloneRemontee.inclinaison_pour(atan2(y_cable(d + e_c) - y_cable(d - e_c), 2.0 * e_c))
		var pd: Vector3 = _pied_pylone(d, t, h, incl)
		if pd == Vector3.ZERO:
			incl = 0.0
		var haut_c: Vector3 = Vector3(dx, t + h, -d)
		var bas_c: Vector3 = Vector3(dx, t, -d) + pd
		var base_c: Basis = Basis(Vector3.RIGHT, incl)
		var cs_m: CollisionShape3D = CollisionShape3D.new()
		var bm: BoxShape3D = BoxShape3D.new()
		bm.size = Vector3(2.4, 1.95, 2.4)      # aussi profond que le béton affiché
		cs_m.shape = bm
		cs_m.transform = Transform3D(base_c, bas_c + base_c * Vector3(0, -0.775, 0))
		corps.add_child(cs_m)
		var cs2: CollisionShape3D = CollisionShape3D.new()
		var cy: CylinderShape3D = CylinderShape3D.new()
		cy.radius = 0.45 + h * 0.003
		cy.height = bas_c.distance_to(haut_c)
		cs2.shape = cy
		cs2.position = (bas_c + haut_c) * 0.5
		cs2.basis = base_c
		corps.add_child(cs2)
		boite.call(Vector3(voie - 2.0 * PyloneRemontee.RETRAIT_TRAVERSE + 0.06, 0.55, 0.5), Vector3(0, t + h - 0.275, -d))
	var L: float = longueur_h()
	for aval in [true, false]:
		var y0: float = terrain(0.0 if aval else L)
		var zc: float = z_poulie(aval)
		var znez: float = 0.0 if aval else -L
		var dz: float = zc - znez
		var zm: float = (zc + znez) * 0.5 + signf(dz) * 4.0
		var long_g: float = absf(dz) + voie * 0.5 + 3.5 + 5.0      # + aire d'attente derrière la poulie
		if teleski():
			for e in TeleskiGare.new(self).collisions(aval):
				boite.call(e[0], e[1])
			continue
		var tal: CollisionShape3D = CollisionShape3D.new()
		var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		# (calculé à la construction de la gare, qui le garde)
		cc.set_faces(_terrassements.get(aval, PackedVector3Array()))
		cc.backface_collision = true
		tal.shape = cc
		corps.add_child(tal)
		if tricable():
			var qs: CollisionShape3D = CollisionShape3D.new()
			var cq: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
			cq.set_faces(Machinerie3S.new(self).quais(aval))
			cq.backface_collision = true
			qs.shape = cq
			corps.add_child(qs)
			var f3: Array = Machinerie3S.new(self).fosse(aval)
			var lx3: float = float(f3[1]) - float(f3[0])
			var lz3: float = float(f3[3]) - float(f3[2])
			var cz3: float = (float(f3[2]) + float(f3[3])) * 0.5
			for s3 in [-1.0, 1.0]:
				boite.call(Vector3(0.1, 1.1, lz3), Vector3(s3 * lx3 * 0.5, y0 + 0.55, cz3))
				boite.call(Vector3(lx3, 1.1, 0.1), Vector3(0, y0 + 0.55, cz3 + s3 * lz3 * 0.5))
			# murs latéraux (sauf la baie de porte), fond, cloison de la machinerie
			var e3: Array = _emprise_3s(aval)
			var hx3: float = e3[0]
			var hr3: float = e3[3]
			var zp3: Array = porte_3s(aval)
			for sx3 in [-1.0, 1.0]:
				for seg in [[float(e3[1]), float(zp3[0])], [float(zp3[1]), float(e3[2])]]:
					boite.call(Vector3(0.5, hr3, absf(seg[1] - seg[0])), Vector3(sx3 * hx3, y0 + hr3 * 0.5, (seg[0] + seg[1]) * 0.5))
			boite.call(Vector3(2.0 * hx3, hr3, 0.4), Vector3(0, y0 + hr3 * 0.5, float(e3[2])))
			var z_cl3: float = zc + float(e3[4]) * (voie * 0.5 + 3.0)
			var xa3: float = rayon_poulie() + 1.3
			for sx4 in [-1.0, 1.0]:
				boite.call(Vector3(hx3 - xa3, hr3, 0.3), Vector3(sx4 * (xa3 + hx3) * 0.5, y0 + hr3 * 0.5, z_cl3))
			boite.call(Vector3(0.9, H_CABLE_GARE, 0.9), Vector3(0, y0 + H_CABLE_GARE * 0.5, zc))
			boite.call(Vector3(0.9, H_CABLE_GARE, 0.9), Vector3(0, y0 + H_CABLE_GARE * 0.5, (znez + zc) * 0.5))
			# (murs bas et verrières sans collision : on sort de la gare à pied
			# par les côtés, comme par les passerelles réelles)
			continue
		# colonnes du carénage et cabine du conducteur (téléski : portique
		# hors de la trace, pas de colonne)
		var delta: bool = not aval and GareDelta.voulue(self)
		if delta:
			for q_d in GareDelta.collisions(self):
				boite.call(q_d[0], (q_d[1] as Vector3) + Vector3(0, y0, 0))
		if not teleski() and not delta and not (alpha != null and alpha.aval == aval):       # (gare alpha : rien sous la poulie)
			# (gare ancienne à toit en berceau : une seule jambe, au quai ; rien sous la poulie, donc pas de collision là)
			if trainage != null:
				var ms: Array = trainage.massif(aval)
				boite.call(ms[0], ms[1])
				for ob in trainage.obstacles(aval):
					boite.call(ob[0], ob[1])
			elif not GareTsd.ancienne(self):
				boite.call(Vector3(1.0, H_CABLE_GARE, 1.0), Vector3(0, y0 + H_CABLE_GARE * 0.5, zc))
			if trainage == null:
				boite.call(Vector3(1.0, H_CABLE_GARE + Y_CAPOT, 1.0), Vector3(0, y0 + (H_CABLE_GARE + Y_CAPOT) * 0.5, GareCarenage.z_colonne(znez, zc)))
		# (gare déjà bâtie par la station, réglage « gare_batie » : ni chalet ni cabine du conducteur n'y sont dessinés)
		var batie: String = String(reglage("gare_batie", ""))
		if batie == "les_deux" or batie == ("aval" if aval else "amont") or not GareFunitel.fiche(self, aval).is_empty():
			pass
		elif famille.begins_with("cabine") and style_gare() != "bmf" and not chalet_moderne():
			var e: Array = GareCarenage.emprise_batiment(self, aval)
			var t: Vector3 = e[1]
			boite.call(Vector3(t.x, t.y + 4.0, t.z), (e[0] as Vector3) + Vector3(0, y0 + (t.y - 4.0) * 0.5, 0))
		else:
			if chalet_moderne():
				boite.call(Vector3(CHALET_MODERNE.x, CHALET_MODERNE.y + 0.3, CHALET_MODERNE.z),
						_pos_cabine_conducteur(aval) + Vector3(signf(_x_brin(aval)) * 0.1, CHALET_MODERNE.y * 0.5, 0))
			else:
				boite.call(Vector3(3.0, 2.5, 3.6), _pos_cabine_conducteur(aval) + Vector3(0, 1.25, 0))
		if not teleski():
			boite.call(Vector3(2.2, 1.0, 2.6), Vector3(0, y0 + H_CABLE_GARE + 1.9, zc))
		if alpha != null and alpha.aval == aval:
			for q in alpha.collisions():
				boite.call(q[0], (q[1] as Vector3) + Vector3(0, y0, 0))


const GareAlpha: GDScript = preload("res://scripts/gare_alpha.gd")
const GareDelta: GDScript = preload("res://scripts/gare_delta.gd")       # motrice et tension « Delta » en haut (réglage « modele_gares »)
var alpha: RefCounted = null            # GareAlpha : motrice et tension sur un chariot (réglage « gare_alpha »)
var _portillons_gares: Array = []      # [aval, [vantaux], [formes de collision], t depuis passage, x précédent]


func position_portillons(aval: bool) -> Vector3:
	var L: float = longueur_h()
	var zc: float = l_gare if aval else -L - l_gare
	var places: int = VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	var W: float = 0.50 * places + 0.20
	# (double embarquement du bas de Bollin : le contour extérieur fait son demi-tour DECAL_CONTOUR m plus loin ; à la
	# même distance que les autres, ses sièges traversaient les portillons — retour d'utilisateur du 08/12/2026)
	var recul: float = voie * 0.5 + W * 0.5 + 2.0 + elargissement(aval)
	return Vector3(_x_brin(aval), terrain(0.0 if aval else L), zc + (recul if aval else -recul))


func _portillons(aval: bool) -> void:
	var l: float = longueur_zone(aval)
	var q0: Vector3 = position_portillons(aval)
	var p: Vector3 = q0
	# face à la ligne d'arrêt (vers le nez de la gare)
	var dirh: Vector3 = Vector3(0, 0, -1) if aval else Vector3(0, 0, 1)
	var y0: float = q0.y
	var g: Node3D = Node3D.new()
	g.name = "Portillons" + ("Aval" if aval else "Amont")
	g.transform = Transform3D(Basis.looking_at(dirh, Vector3.UP), Vector3(p.x, y0, p.z))
	_enfant(g)
	var places: int = VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	var W: float = 0.50 * places + 0.20
	if TapisTsf.voulu(self, aval):
		await TapisTsf.construire(self, g, places, W)
		return
	# un portillon par place (retour d'utilisateur, 24/10/2026), par paires : une
	# borne tous les deux vantaux, l'un pivote à gauche, l'autre à droite
	var n: int = maxi(1, places)
	var nb: int = int(ceil(n / 2.0))
	var lb2: float = W / nb                       # largeur d'une paire
	var vantaux: Array = []
	var formes: Array = []
	var corps: StaticBody3D = StaticBody3D.new()
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	g.add_child(corps)
	# bornes de contrôle (photos : Palafour, Paquis) : piliers gris arrondis
	# avec lecteur de forfait et petit écran
	var anc: bool = GareTsd.ancienne(self)       # gare ancienne : bornes bleues, bras blancs à plaque « stop », toise
	for k in range(nb + 1):
		var x: float = -W * 0.5 + k * lb2
		if anc:
			GareTsd.borne_ancienne(g, x)
			continue
		RemonteeKit.coussin(g, Vector3(0.22, 1.10, 0.36), Transform3D(Basis.IDENTITY, Vector3(x, 0.55, 0.12)), "alu_pince", 0.10)
		RemonteeKit.boite_en(g, Vector3(0.20, 0.12, 0.012), Vector3(x, 0.92, -0.065), "noir_mat")
		RemonteeKit.boite_en(g, Vector3(0.12, 0.06, 0.006), Vector3(x, 0.93, -0.073), "vitre_bleue")
		RemonteeKit.boite_en(g, Vector3(0.10, 0.10, 0.012), Vector3(x, 0.70, -0.065), "cabine_rouge")
	for k in range(n):
		var paire: int = k / 2
		var droite: bool = k % 2 == 1
		var xg: float = -W * 0.5 + paire * lb2
		var lv: float = (lb2 - 0.26) * (0.5 if (paire < n / 2) else 1.0)
		var v: Node3D = Node3D.new()
		var sens: float = 1.0
		if droite:
			v.position = Vector3(xg + lb2 - 0.12, 0, 0)
			sens = -1.0
		else:
			v.position = Vector3(xg + 0.12, 0, 0)
		v.set_meta("sens", sens)
		g.add_child(v)
		# vantail : cadre en tube inox, deux lisses et un montant
		var lb: float = lv * sens
		if anc:
			GareTsd.bras_ancien(v, lb)
		else:
			RemonteeKit.barre(v, Vector3(0, 0.95, 0), Vector3(lb, 0.95, 0), 0.022, "acier", 8)
			RemonteeKit.barre(v, Vector3(0, 0.55, 0), Vector3(lb, 0.55, 0), 0.018, "acier", 8)
			RemonteeKit.barre(v, Vector3(lb, 0.55, 0), Vector3(lb, 0.95, 0), 0.018, "acier", 8)
			RemonteeKit.boite_en(v, Vector3(0.05, 0.08, 0.05), Vector3(lb, 0.95, 0), "jaune_securite")
			# plaque rouge « STOP » au milieu du vantail (photo de la Datcha)
			RemonteeKit.boite_en(v, Vector3(minf(0.36, absf(lb) - 0.04), 0.15, 0.02), Vector3(lb * 0.5, 0.75, 0), "rouge_val")
		for sz in [-1.0, 1.0]:
			# (maillage de texte partagé, calculé sur le fil de construction : RemonteeKit.texte_fige)
			var stop: MeshInstance3D = RemonteeKit.texte_fige(v, "STOP", 64, 0.0010 if anc else 0.0013, Color(1, 1, 1))
			stop.position = Vector3(lb * 0.5, 0.75, sz * (0.019 if anc else 0.012))
			stop.rotation.y = 0.0 if sz > 0.0 else PI
		vantaux.append(v)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = Vector3(absf(lb) + 0.05, 1.0, 0.08)
		cs.shape = b
		cs.position = v.position + Vector3(lb * 0.5, 0.5, 0)
		corps.add_child(cs)
		formes.append(cs)
	# portique d'information à l'entrée de la file, 3 m derrière les
	# portillons (photos de la Madeleine, de la Fontaine Froide et de
	# l'Aiguille Percée : voir PortiqueEntree)
	if anc:
		GareTsd.depart_ancien(g, W, signf(p.x) if p.x != 0.0 else 1.0)
	var ent: Node3D = Node3D.new()
	ent.name = "Portique"
	ent.position = Vector3(0, 0, 3.0)
	g.add_child(ent)
	# (vantaux, portique, tapis : chacun sa tranche — 16 ms d'un bloc à Bellevarde, relevé du 07/11/2026)
	await _pause("portillons : vantaux")
	if GareEnterree.fiche(self, aval).is_empty():      # (dans un hall, pas de bandeau d'extérieur)
		await PortiqueEntree.construire(ent, self, W * 0.5 + 0.9, _pause.bind("portillons : portique"))
	await _pause("portillons : portique")
	# ligne d'arrêt : le bout du tapis, marqué d'un grand « STOP » (plus de bande jaune, demande
	# d'utilisateur du 06/11/2026)
	var q: Vector3 = point_embarquement(aval)
	var ls: Node3D = Node3D.new()
	ls.transform = Transform3D(Basis.looking_at(dirh, Vector3.UP), Vector3(q.x, y0 + 0.01, q.z))
	_enfant(ls)
	_tapis(ls, absf(q0.z - q.z), W, places)
	if OS.has_feature("web"):
		await _pause("portillons : tapis")
		_portillons_fixes(g, vantaux)
	_portillons_gares.append([aval, vantaux, formes, 99.0, 0.0])


## Tapis synthétique d'embarquement, de la ligne d'arrêt (origine de `ls`, sens de marche −Z) jusqu'aux
## portillons (`long` m derrière) : une voie par place, alignée sur le portillon et la place du siège, gris
## clair et gris foncé alternés, liserés rouges, « STOP » peint au bout de chaque voie (retour d'utilisateur
## du 06/11/2026 ; vidéo des Merles : tapis gris clair à bords rouges — couleurs et cotes estimées sur vidéo).
const Y_TAPIS: float = 0.025


func _tapis(ls: Node3D, long: float, W: float, places: int) -> void:
	if long < 1.0:
		return
	var t: Node3D = Node3D.new()
	t.name = "Tapis"
	ls.add_child(t)
	var z0: float = -0.10                      # le tapis finit un peu au-delà de la ligne d'arrêt
	var z1: float = long - 0.15                # devant les portillons
	var lz: float = z1 - z0
	var zc: float = (z0 + z1) * 0.5
	# (dessus à Y_TAPIS au-dessus de l'origine de `ls`, elle-même 1 cm au-dessus du sol, pied 10 cm sous le sol : à 1,2 cm
	# du relief nivelé, les voies du tapis lui disputaient l'affichage sur 35 m² par gare — banc_sols_gares, 25/12/2026)
	if GareTsd.ancienne(self):
		# gare ancienne (photos du 25/12/2026) : tapis de caoutchouc noir alvéolé d'un seul tenant, sans voies ni « STOP »
		RemonteeKit.boite_en(t, Vector3(W + 0.5, Y_TAPIS + 0.11, lz), Vector3(0, (Y_TAPIS - 0.11) * 0.5, zc), "caoutchouc")
		var n_r: int = int(lz / 0.5)
		for k3 in range(1, n_r):
			var rainure: MeshInstance3D = RemonteeKit.boite_en(t, Vector3(W + 0.5, 0.004, 0.03), Vector3(0, Y_TAPIS + 0.001, z0 + lz * k3 / n_r), "tapis_fonce")
			rainure.visibility_range_end = 25.0         # (3 mm de haut : plus loin, elle se confond avec le tapis)
		return
	for k in range(places):
		var xc: float = -W * 0.5 + 0.10 + 0.25 + 0.50 * k
		RemonteeKit.boite_en(t, Vector3(0.48, Y_TAPIS + 0.11, lz), Vector3(xc, (Y_TAPIS - 0.11) * 0.5, zc), "tapis_clair" if k % 2 == 0 else "tapis_fonce")
	# un grand « STOP » rouge en travers de toutes les voies, au bout, lisible en arrivant des portillons
	var stop: MeshInstance3D = RemonteeKit.texte_fige(t, "STOP", 128, W * 0.0027, Color(0.82, 0.06, 0.06))
	stop.position = Vector3(0, Y_TAPIS + 0.004, z0 + 0.30 + W * 0.18)
	stop.rotation.x = -PI * 0.5
	# liserés rouges entre les voies et sur les bords
	for k2 in range(places + 1):
		var xs: float = -W * 0.5 + 0.10 + 0.50 * k2
		RemonteeKit.boite_en(t, Vector3(0.03, Y_TAPIS + 0.112, lz), Vector3(xs, (Y_TAPIS + 0.002 - 0.11) * 0.5, zc), "rouge_val")


## PWA : bornes et portique fusionnés ; au-delà de 60 m, des vantaux immobiles et fermés fusionnés aussi
## (85 à 162 appels par groupe de portillons vus vers une gare, relevés du 04/11/2026).
func _portillons_fixes(g: Node3D, vantaux: Array) -> void:
	# (le portique reste à part : fusionné, il sortait délavé)
	var portique: Node = g.get_node_or_null("Portique")
	MeshMerge.merge(g, vantaux + ([portique] if portique != null else []), "Bornes")
	var fixe: Node3D = Node3D.new()
	fixe.name = "PortillonsFixes"
	g.add_child(fixe)
	for v in vantaux:
		var v2: Node3D = (v as Node3D).duplicate()
		fixe.add_child(v2)
		for l in v2.find_children("*", "Label3D", true, false):
			(l as Node).get_parent().remove_child(l)
			(l as Node).queue_free()
		(v as Node3D).set_meta("portillon_mobile", true)
	MeshMerge.merge(fixe, [], "Vantaux")
	for m in fixe.find_children("*", "MeshInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_begin = PORTILLONS_MOBILES


## Double embarquement de Bollin–Fresse : un second groupe de portillons et
## sa ligne d'arrêt sur le contour extérieur ; un seul portique, élargi sur
## les deux files, avec un panneau bleu par destination au-dessus de chacune.
func _double_embarquement() -> void:
	var g0: Node3D = _cont().get_node_or_null("PortillonsAval")
	var n0: int = _cont().get_child_count()
	await _portillons(true)
	var dh: Vector3 = _dehors(s_gare(true, x_arret(longueur_zone(true)))) * DECAL_CONTOUR
	for k in range(n0, _cont().get_child_count()):
		var c: Node3D = _cont().get_child(k)
		c.position += dh
		var po: Node = c.get_node_or_null("Portique")
		if po != null:
			po.queue_free()
	# parité des groupes : intérieur (le premier groupe aval) et extérieur (le dernier)
	for pg in _portillons_gares:
		if pg[0] and pg.size() == 5:
			pg.append(0)
			break
	(_portillons_gares[_portillons_gares.size() - 1] as Array).append(1)
	if g0 == null:
		return
	# portique : recentré entre les deux files et élargi
	var ancien: Node = g0.get_node_or_null("Portique")
	if ancien != null:
		ancien.queue_free()
	var places: int = VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[1]
	var W: float = 0.50 * places + 0.20
	var ent: Node3D = Node3D.new()
	ent.name = "Portique"
	_enfant(ent)
	ent.transform = g0.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 3.0))
	ent.position += dh * 0.5
	PortiqueEntree.construire(ent, self, W * 0.5 + 0.9 + DECAL_CONTOUR * 0.5)
	# panneaux des files (repère du portique : +Z vers le skieur qui arrive)
	var dl: Vector3 = ent.basis.inverse() * (dh * 0.5)
	var ext: String = jumelee.nom_court() if sens_droite else nom_court()
	var int_: String = nom_court() if sens_droite else jumelee.nom_court()
	for e in [[-dl, int_], [dl, ext]]:
		var c2: Vector3 = (e[0] as Vector3) + Vector3(0, 2.25, 0.05)
		RemonteeKit.boite_en(ent, Vector3(W * 0.8, 0.55, 0.06), c2, "plaque_bleue")
		for sx in [-1.0, 1.0]:
			RemonteeKit.barre(ent, c2 + Vector3(sx * W * 0.3, 0.27, 0), c2 + Vector3(sx * W * 0.3, 0.95, 0), 0.015, "acier", 5)
		var lab: MeshInstance3D = RemonteeKit.texte_fige(ent, "↑ " + String(e[1]).to_upper(), 96, 0.0034, Color(1, 1, 1))
		lab.position = c2 + Vector3(0, 0, 0.04)


const PORTILLONS_MOBILES: float = 60.0


# --- embarquement ------------------------------------------------------------------

## Abscisse (boucle) du lanceur des TKD, et du passage des perches au droit
## du tapis de départ des téléskis à enrouleurs : 1 m après la poulie.
func s_lancement() -> float:
	if famille == "perche_debrayable":
		return longueur_zone(true) - 1.2         # bout de la glissière, 1,2 m derrière le nez
	return s_gare(true, x_arret(longueur_zone(true)))


## Où le skieur attend sa perche (repère de la ligne, sur la neige) : au nez de la gare, Z_PRISE_TK derrière lui, là où la
## pince arrive au-dessus de lui (LigneRemontee.ecart_prise). Avant (30/12/2026) : 1,8 m derrière le nez aux TKD, dans le
## rideau des perches du magasin, et 4,6 m aux enrouleurs, sous la poulie.
const Z_PRISE_TK: float = 0.3


func point_depart_teleski() -> Vector3:
	var p: Vector3 = _point_cable(longueur_zone(true) - Z_PRISE_TK)[0]
	p.y = _sol(p.x, p.z) + 0.02
	return p


## Abscisse (boucle) d'un point de la gare : x depuis l'entrée de sa zone.
## Tapis roulants et rampes à la place des pneus (GareTapis), ou null.
const GareTapis: GDScript = preload("res://scripts/gare_tapis.gd")
var trainage: RefCounted = null


## Longueur de freinage et de lancement, du nez au début du quai.
func l_frein() -> float:
	return L_FREIN if trainage == null else GareTapis.X_TAPIS


## Les gens attendent et descendent sur un quai plus haut que le sol de la gare (GareTcdModerne.hauteur).
func quai_au_dessus() -> bool:
	return trainage != null or GareTcdModerne.quai_releve(self)


## Hauteur du rail au quai, au-dessus du sol de la gare : celle du câble, plus la rampe s'il y en a une.
func h_rail_gare() -> float:
	return H_CABLE_GARE + (trainage.rampe if trainage != null else 0.0)


func s_gare(aval: bool, x: float) -> float:
	var z: Array = _zones[0] if aval else _zones[1]
	return float(z[0]) + x


func longueur_zone(aval: bool) -> float:
	var z: Array = _zones[0] if aval else _zones[1]
	return float(z[1]) - float(z[0])


## Télécabine ou 3S à une intermédiaire à arrêt réel : la cabine à prendre pour continuer dans le sens de cette ligne est
## encore sur le tronçon voisin (monte_en_gare), portes ouvertes sur les QUAI_ARRET m qui suivent son freinage —
## [tronçon voisin, abscisse du milieu de ce quai dans sa zone de gare], ou []. (25/12/2026 : le point d'embarquement
## était de l'autre côté, au départ des cabines du sens opposé, qui y passent portes fermées : on n'y montait jamais.)
func quai_inter(aval: bool) -> Array:
	if not famille.begins_with("cabine") or not continu or not arret_inter("gare_aval" if aval else "gare_amont"):
		return []
	var b: LigneRemontee = lien(aval)
	if b == null or b._zones.size() < 2 or b._boucle.is_empty():
		return []
	return [b, L_FREIN + QUAI_ARRET * 0.5]


## Point (local) de la ligne d'arrêt : sur le quai, au droit du passage
## des véhicules, là où l'on attend le siège.
func point_embarquement(aval: bool) -> Vector3:
	if teleski() and aval:
		return point_depart_teleski()
	if navette():
		var pn: Vector3 = FunitelMarche.point_quai(self, aval)
		return Vector3(pn.x - (signf(pn.x) * 1.9 if quai_central() else 0.0), terrain(0.0 if aval else longueur_h()) + 0.05, pn.z)
	var qi: Array = quai_inter(aval)
	if not qi.is_empty():
		var b: LigneRemontee = qi[0]
		var sb: float = b.s_gare(not aval, float(qi[1]))
		var pb: Vector3 = b._point_cable(sb)[0]
		pb.y = b.terrain(b.longueur_h() if aval else 0.0) + 0.05
		if GareTcdModerne.quai_releve(b):
			pb += b._dehors(sb) * 2.1
			pb.y += GareTcdModerne.hauteur(b, not aval, pb)
		return global_transform.affine_inverse() * (b.global_transform * pb)
	var p: Vector3 = _point_cable(s_gare(aval, x_arret(longueur_zone(aval))))[0]
	if quai_au_dessus():
		# (sur le quai : le chemin des cabines passe au-dessus de la fosse)
		p += _dehors(s_gare(aval, x_arret(longueur_zone(aval)))) * 2.1
		p.y = terrain(0.0 if aval else longueur_h()) + 0.05
		return p + Vector3(0, GareTcdModerne.hauteur(self, aval, p), 0)
	return Vector3(p.x, terrain(0.0 if aval else longueur_h()) + 0.05, p.z)


## Poulie de demi-tour, d'après photo (Wikimedia Commons, « Chairlift
## bullwheel ») : grande roue horizontale, jante en U garnie de caoutchouc
## au fond de la gorge (le câble y repose), huit rayons en caisson avec
## leurs semelles, anneau raidisseur, gros moyeu sur arbre vertical ; au-
## dessus, le bâti (réducteur et moteur en amont, chariot de tension en aval).
var _coupe_poulie: int = 0
var _poulies: Array = []        # [roue, vitesse angulaire (rad/s)]


func _poulie(g: Node3D, c: Vector3, R: float, aval: bool) -> void:
	# (retour suspendu d'un TKD, photo du 15/12/2026 : roue à rayons galvanisée, comme celle d'un TSF)
	# (retour d'un téléski à enrouleurs : même roue, au bout de sa poutre — RetourTeleski)
	var rayons_tkd: bool = not aval and (tkd_dessin_2026() or (teleski() and TeleskiGare.new(self).retour_photo(false)))
	if famille == "perche_debrayable":
		# téléski débrayable : sa roue à lui aux deux bouts (photos de la tête motrice et du retour) ; le bâti reste
		# celui de chaque dessin de gare
		_roue_tkd(g, c, R, "galva" if rayons_tkd else _couleur_poulie_tkd())
		if rayons_tkd:
			_bati_fixe(g, c, aval, true, false)
		else:
			_bati_debrayable(g, c, aval)
		return
	if not VehiculeRemontee.DESCRIPTIONS.get(famille, ["", 6, ""])[2] == "fixe" and not rayons_tkd:
		_poulie_debrayable(g, c, R, aval)
		return
	if not teleski():
		_poulie_ajouree(g, c, R, aval)
		return
	# téléski à enrouleurs : roue galvanisée à huit rayons plats (photos du retour, 12/2026) ; Montaval : blanche
	# (photos du TKE2 du Montet)
	var m: String = "blanc_plaque" if constructeur.to_lower().contains("montaval") and not rayons_tkd else "galva"
	_roue_tke(g, c, R, m)
	_bati_fixe(g, c, aval, rayons_tkd, false)


## Roue de demi-tour d'un téléski à enrouleurs, d'après photos : jante à gorge, large couronne plate, huit rayons
## plats nervurés qui s'élargissent vers le moyeu, petit moyeu à flasque ronde, cerceau de garde sous la jante.
func _roue_tke(g: Node3D, c: Vector3, R: float, m: String) -> void:
	var rc: float = diametre_cable * 0.0005
	var n: int = 48
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.025, 0.0, TAU, n), 0.025, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.018), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.010, 0.0, TAU, n), 0.014, m, 6)
	var yb: float = -0.055                   # plan des rayons, sous la gorge
	var rj: float = R - 0.05                 # âme de la jante
	var lc: float = R * 0.17                 # largeur de la couronne plate
	for k in range(n):
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		var u0: Vector3 = Vector3(cos(a0), 0, sin(a0))
		var u1: Vector3 = Vector3(cos(a1), 0, sin(a1))
		RemonteeKit.poutre(g, c + u0 * rj, c + u1 * rj, 0.014, 0.12, m)
		# (segments allongés d'un demi-écart : pas de fente en coin au bord extérieur de la couronne)
		var al: Vector3 = (u1 - u0).normalized() * lc * 0.5 * tan(PI / n)
		RemonteeKit.poutre(g, c + u0 * (rj - lc * 0.5) + Vector3(0, yb, 0) - al, c + u1 * (rj - lc * 0.5) + Vector3(0, yb, 0) + al, lc, 0.012, m)
	# huit rayons plats : large au moyeu, plus étroit à la couronne (deux fers en coin), nervure dessous
	var rm: float = R * 0.20
	for k in range(8):
		var a: float = TAU * (k + 0.5) / 8.0
		var d3: Vector3 = Vector3(cos(a), 0, sin(a))
		var bas: Vector3 = Vector3(0, yb, 0)
		var t3: Vector3 = Vector3(-sin(a), 0, cos(a))
		for sg in [-1.0, 1.0]:
			RemonteeKit.poutre(g, c + d3 * rm * 0.6 + t3 * sg * R * 0.035 + bas, c + d3 * (rj - lc * 0.6) + bas, R * 0.085, 0.012, m)
		RemonteeKit.poutre(g, c + d3 * rm + bas + Vector3(0, -0.03, 0), c + d3 * (rj - lc) + bas + Vector3(0, -0.03, 0), 0.010, 0.05, m)
		# patte du cerceau de garde, au droit de chaque rayon
		RemonteeKit.poutre(g, c + d3 * (rj - 0.01) + Vector3(0, -0.06, 0), c + d3 * (R + 0.02) + Vector3(0, -0.16, 0), 0.03, 0.008, m)
	# cerceau de garde (rattrape le câble s'il saute de la gorge)
	RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, -0.16, 0), Vector3.RIGHT, Vector3.BACK, R + 0.02, 0.0, TAU, n), 0.012, m, 6)
	# moyeu : flasque ronde, bossage, chapeau de palier dessous
	RemonteeKit.cylindre(g, rm, rm, 0.014, Transform3D(Basis.IDENTITY, c + Vector3(0, yb, 0)), m, 28)
	RemonteeKit.cylindre(g, R * 0.10, R * 0.10, 0.14, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.01, 0)), m, 20)
	RemonteeKit.cylindre(g, R * 0.075, R * 0.075, 0.05, Transform3D(Basis.IDENTITY, c + Vector3(0, yb - 0.04, 0)), "acier", 18)
	for k in range(8):
		var ab: float = TAU * k / 8.0
		RemonteeKit.cylindre(g, 0.012, 0.012, 0.012, Transform3D(Basis.IDENTITY, c + Vector3(cos(ab), 0, sin(ab)) * R * 0.15 + Vector3(0, yb - 0.012, 0)), "acier_noir", 6)

## Arbre et bâti d'une poulie de ligne à pince fixe : ne tournent pas (tout ce qui suit _coupe_poulie).
func _bati_fixe(g: Node3D, c: Vector3, aval: bool, rayons_tkd: bool, potence: bool) -> void:
	_coupe_poulie = g.get_child_count()
	RemonteeKit.cylindre(g, 0.20, 0.20, 0.30, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.38, 0)), "acier", 16)
	RemonteeKit.cylindre(g, 0.55, 0.55, 0.20, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.62, 0)), "galva_pylone", 24)
	if rayons_tkd:
		# (retour suspendu : palier compact sous la suspente, dessus à 1,32 m — TeleskiGare._retour_suspendu)
		RemonteeKit.boite_en(g, Vector3(0.9, 0.6, 0.9), c + Vector3(0, 1.02, 0), "galva_pylone")
	elif not (aval and famille == "perche_debrayable"):           # (TKD : tête du fût, TeleskiGare)
		RemonteeKit.boite_en(g, Vector3(2.0, 0.9, 2.2), c + Vector3(0, 1.17, 0), "galva_pylone")
	if teleski():
		pass         # (TKD : moteur sur la charpente du départ, contrepoids au fût de l'arrivée — TeleskiGare)
	elif GareAlpha.cote(self) != "" or GareDelta.voulue(self):
		pass         # (gare alpha : moteur et vérins sur son chariot ; à l'autre bout, simple renvoi)
	elif aval:
		# chariot de tension : glissières et vérin vers l'arrière de la gare
		for sx in [-0.8, 0.8]:
			RemonteeKit.poutre(g, c + Vector3(sx, 1.65, -1.8), c + Vector3(sx, 1.65, 2.6), 0.18, 0.22, "galva_pylone")
		RemonteeKit.cylindre(g, 0.09, 0.09, 1.6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 1.30, 1.9)), "acier", 12)
	elif not potence:
		# réducteur et moteur (retour en potence : la motrice est en bas)
		RemonteeKit.boite_en(g, Vector3(1.4, 1.0, 1.4), c + Vector3(0, 2.1, 0), "peinture_anthracite")
		RemonteeKit.cylindre(g, 0.45, 0.45, 1.6, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), c + Vector3(1.4, 2.1, 0)), "peinture_anthracite", 20)


## Roue ajourée des télésièges et télécabines (photos d'une poulie de retour, 22/12/2026 : « tes poulies de demi-tour
## de TSF, TSD, TCD, tu les fais sur ce design-là ») : disque rouge épais à dix fenêtres identiques, dix rayons
## égaux bordés de deux files de boulons, gros palier sombre sous le moyeu ; la gorge garnie porte le
## câble au rayon R. (ESTIMÉ : cotes, rapportées au rayon.)
func _roue_ajouree(g: Node3D, c: Vector3, R: float) -> void:
	var m: String = "acier" if monocable() else "rouge_poulie"          # (acier galvanisé sur les va-et-vient, photos)
	var rc: float = diametre_cable * 0.0005
	var n: int = 72
	# gorge : garniture sous le câble, joues plus basses que lui (le câble reste visible dans le demi-tour)
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.03, 0.0, TAU, n), 0.03, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.022), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.012, 0.0, TAU, n), 0.018, m, 6)
	var re: float = R - 0.055
	RemonteeKit.roue_ajouree(g, re, 0.16, Transform3D(Basis.IDENTITY, c), m)
	# filet de la couronne, dessous
	RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, -0.08, 0), Vector3.RIGHT, Vector3.BACK, re * 0.93, 0.0, TAU, n), 0.012, m, 5)
	# boulons : une file le long de chaque bord des dix rayons (dessous seulement, le dessus est sous le bâti)
	var tb: Vector3 = Vector3(0.045, 0.02, 0.045)
	for k in range(RemonteeKit.N_RAYONS_ROUE):
		var a: float = TAU * k / float(RemonteeKit.N_RAYONS_ROUE)
		var d3: Vector3 = Vector3(cos(a), 0, sin(a))
		var t3: Vector3 = Vector3(-sin(a), 0, cos(a))
		for sx in [-1.0, 1.0]:
			for i in range(6):
				RemonteeKit.boite(g, tb, Transform3D(Basis(Vector3.UP, -a),
					c + d3 * re * (0.34 + 0.088 * i) + t3 * sx * re * 0.042 + Vector3(0, -0.088, 0)), m)
	# moyeu : bossage rouge, palier sombre et son chapeau en dessous
	RemonteeKit.cylindre(g, re * 0.20, re * 0.20, 0.24, Transform3D(Basis.IDENTITY, c), m, 24)
	RemonteeKit.cylindre(g, re * 0.115, re * 0.125, 0.20, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.20, 0)), "peinture_anthracite", 24)
	RemonteeKit.cylindre(g, re * 0.075, re * 0.085, 0.07, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.33, 0)), "acier_noir", 18)


func _poulie_ajouree(g: Node3D, c: Vector3, R: float, aval: bool) -> void:
	if GareTsfRenvoi.ici(self, aval) or GareDelta.voulue(self):
		GareTsfRenvoi.roue(self, g, c, R)
		return
	_roue_ajouree(g, c, R)
	_bati_fixe(g, c, aval, false, not aval and retour_en_potence())


## Jante d'une poulie de demi-tour autour du câble enroulé au rayon R (rayon du câble ~2,4 cm) : garniture de
## caoutchouc au fond de la gorge, juste sous le câble, joues de part et d'autre dont le bord reste 1 cm sous le
## dessus du câble, et bandeau de jante plus à l'intérieur.
func _gorge_poulie(g: Node3D, c: Vector3, R: float, m: String, n: int) -> void:
	var rc: float = diametre_cable * 0.0005
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.03, 0.0, TAU, n), 0.03, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.022), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.012, 0.0, TAU, n), 0.018, m, 6)
	RemonteeKit.cylindre(g, R - 0.06, R - 0.06, 0.13, Transform3D(Basis.IDENTITY, c), m, n)


## Roue de demi-tour d'un téléski débrayable (photos d'une tête motrice et d'un retour à contrepoids, 12/2026) : roue
## légère en tôle — jante à gorge garnie de noir, couronne plate, seize rayons en fers plats groupés par deux en V
## depuis un disque central nervuré, moyeu cylindrique dessous. (ESTIMÉ : cotes, rapportées au rayon.)
func _roue_tkd(g: Node3D, c: Vector3, R: float, m: String) -> void:
	var rc: float = diametre_cable * 0.0005
	var n: int = 48
	# gorge : garniture sous le câble, joues plus basses que lui
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.025, 0.0, TAU, n), 0.025, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.018), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.010, 0.0, TAU, n), 0.014, m, 6)
	var yb: float = -0.045                   # plan des rayons, sous la gorge
	var rj: float = R - 0.05                 # âme de la jante
	var lc: float = R * 0.09                 # largeur de la couronne plate
	for k in range(n):
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		var u0: Vector3 = Vector3(cos(a0), 0, sin(a0))
		var u1: Vector3 = Vector3(cos(a1), 0, sin(a1))
		RemonteeKit.poutre(g, c + u0 * rj, c + u1 * rj, 0.014, 0.10, m)
		RemonteeKit.poutre(g, c + u0 * (rj - lc * 0.5) + Vector3(0, yb, 0), c + u1 * (rj - lc * 0.5) + Vector3(0, yb, 0), lc, 0.010, m)
	# disque central et ses nervures
	var rd: float = R * 0.33
	RemonteeKit.cylindre(g, rd, rd, 0.010, Transform3D(Basis.IDENTITY, c + Vector3(0, yb, 0)), m, 32)
	for k in range(16):
		var a: float = TAU * k / 16.0
		var d3: Vector3 = Vector3(cos(a), 0, sin(a))
		RemonteeKit.poutre(g, c + d3 * R * 0.13 + Vector3(0, yb - 0.018, 0), c + d3 * rd + Vector3(0, yb - 0.018, 0), 0.010, 0.030, m)
	# huit paires de fers plats en V, du bord du disque à la couronne
	for k in range(8):
		var a2: float = TAU * (k + 0.5) / 8.0
		var p_in: Vector3 = c + Vector3(cos(a2), 0, sin(a2)) * (rd - 0.03) + Vector3(0, yb, 0)
		for sg in [-1.0, 1.0]:
			var a3: float = a2 + sg * TAU / 32.0
			RemonteeKit.poutre(g, p_in, c + Vector3(cos(a3), 0, sin(a3)) * (rj - lc * 0.5) + Vector3(0, yb, 0), 0.050, 0.010, m)
	# moyeu : bossage dessus, palier cylindrique dessous
	RemonteeKit.cylindre(g, R * 0.15, R * 0.15, 0.10, Transform3D(Basis.IDENTITY, c), m, 20)
	RemonteeKit.cylindre(g, R * 0.12, R * 0.12, 0.12, Transform3D(Basis.IDENTITY, c + Vector3(0, yb - 0.07, 0)), "galva", 20)


## Poulies des TKD selon le constructeur (photos RM.net) : Montaval bleue (Signal), Ingélo rouge (3000),
## Montaz-Mautino blanche (Pays Désert, Combe Folle), les autres blanches, comme sur les photos de 12/2026.
func _couleur_poulie_tkd() -> String:
	if not teleski():
		return "peinture_anthracite"
	var c: String = constructeur.to_lower()
	if c.contains("montaval"):
		return "bleu_doppelmayr"
	if c.contains("ingélo") or c.contains("ingelo"):
		return "rouge_val"
	if c.contains("montaz"):
		return "blanc_plaque"
	return "blanc_plaque"          # (constructeur inconnu : la roue blanche des photos de 12/2026)


## Poulie d'une gare DÉBRAYABLE (retour d'utilisateur, 22/10/2026 : la roue à rayons
## « c'est pour un TS à pince fixe ») : disque plein en deux flasques soudées
## avec trous d'allègement, jante à gorge garnie, gros moyeu, enfermée sous
## la charpente de la gare sur son bâti (chariot de tension en aval,
## réducteur et moteur en amont) — les pinces débrayées passent en dehors,
## sur le rail.
func _poulie_debrayable(g: Node3D, c: Vector3, R: float, aval: bool) -> void:
	if trainage != null:
		GareTapis.poulie(g, c, R)
		_coupe_poulie = g.get_child_count()
		RemonteeKit.cylindre(g, 0.16, 0.16, 0.9, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.55, 0)), "acier", 16)
		RemonteeKit.boite_en(g, Vector3(voie + 1.6, 0.30, 0.40), c + Vector3(0, 1.10, 0), "jaune_rail_use")
		return
	if gares_1976():
		_roue_1976(g, c, R, aval)
		return
	if not teleski() and not gares_1975():
		_roue_ajouree(g, c, R)
		if monocable() and String(reglage("gare_batie", "")) in ["les_deux", "aval" if aval else "amont"]:
			# (arbre seul : moteur, tension et charpente sont à la gare bâtie)
			_coupe_poulie = g.get_child_count()
			RemonteeKit.cylindre(g, 0.18, 0.18, 0.60, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.25, 0)), "acier", 16)
			return
		_bati_debrayable(g, c, aval)
		return
	var m: String = _m_charpente_pulse() if gares_1975() else _couleur_poulie_tkd()      # (1975 : disque percé de trous ronds, photos)
	_gorge_poulie(g, c, R, m, 56)
	for dy in [-0.10, 0.10]:
		RemonteeKit.cylindre(g, R - 0.10, R - 0.30, 0.02, Transform3D(Basis.IDENTITY, c + Vector3(0, dy * 1.4, 0)), m, 56)
	# trous d'allègement (deux couronnes), vus comme des disques sombres sur les flasques
	for couronne in [[0.62, 10, 0.32], [0.36, 6, 0.20]]:
		for k in range(int(couronne[1])):
			var a: float = TAU * (k + 0.5) / float(couronne[1])
			var q: Vector3 = c + Vector3(cos(a), 0, sin(a)) * R * float(couronne[0])
			for dy2 in [-0.155, 0.155]:
				RemonteeKit.cylindre(g, couronne[2], couronne[2], 0.006, Transform3D(Basis.IDENTITY, q + Vector3(0, dy2, 0)), "noir_mat", 18)
	RemonteeKit.cylindre(g, 0.50, 0.50, 0.46, Transform3D(Basis.IDENTITY, c), m, 24)
	for k in range(12):
		var a2: float = TAU * k / 12.0
		RemonteeKit.cylindre(g, 0.025, 0.025, 0.50, Transform3D(Basis.IDENTITY, c + Vector3(cos(a2), 0, sin(a2)) * 0.40), "acier", 6)
	if gares_1975():
		# (arbre seul : le massif de la machine et les poteaux de béton sont à la gare bâtie)
		_coupe_poulie = g.get_child_count()
		RemonteeKit.cylindre(g, 0.18, 0.18, 0.95, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.45, 0)), "acier", 16)
		return
	_bati_debrayable(g, c, aval)


## Roue jaune de 1976 (photos) : motrice à voile percé de grands trous ; renvoi à dix rayons et moyeu en cône, tous deux suspendus.
func _roue_1976(g: Node3D, c: Vector3, R: float, motrice: bool) -> void:
	var m: String = "jaune_poulie"
	_gorge_poulie(g, c, R, "acier_noir", 48)
	var n: int = 8 if motrice else 10
	RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, -0.05, 0), Vector3.RIGHT, Vector3.BACK, R - 0.17, 0.0, TAU, 48), 0.10, m, 6)
	for k in range(n):
		var a: float = TAU * k / float(n)
		var d: Vector3 = Vector3(cos(a), 0, sin(a))
		RemonteeKit.poutre(g, c + d * 0.22 + Vector3(0, -0.10, 0), c + d * (R - 0.2) + Vector3(0, -0.04, 0), 0.34 if motrice else 0.16, 0.10, m)
		if motrice:
			var a1: float = TAU * (k + 0.5) / float(n)
			var d1: Vector3 = Vector3(cos(a1), 0, sin(a1))
			RemonteeKit.poutre(g, c + d * R * 0.62, c + Vector3(cos(a + TAU / n), 0, sin(a + TAU / n)) * R * 0.62, 0.22, 0.05, m)
			RemonteeKit.poutre(g, c + d1 * R * 0.60, c + d1 * (R - 0.2), 0.20, 0.05, m)
	RemonteeKit.cylindre(g, 0.30 if motrice else 0.20, 0.30, 0.34, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.12 if motrice else -0.24, 0)), m, 20)
	_coupe_poulie = g.get_child_count()
	# (arbre : la motrice sur son massif, le renvoi pendu à son chariot ; le bâti est à la gare de l'édifice)
	RemonteeKit.cylindre(g, 0.13, 0.13, 0.7, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.5 if motrice else 0.38, 0)), "acier", 14)


## Arbre et bâti d'une poulie de gare débrayable : ne tournent pas (tout ce qui suit _coupe_poulie).
func _bati_debrayable(g: Node3D, c: Vector3, aval: bool) -> void:
	_coupe_poulie = g.get_child_count()
	RemonteeKit.cylindre(g, 0.20, 0.20, 0.30, Transform3D(Basis.IDENTITY, c + Vector3(0, 0.38, 0)), "acier", 16)
	if not (famille == "perche_debrayable" and aval):       # (TKD au départ : réducteur posé sur la roue — TeleskiGare)
		# (dessus 5 cm sous le dessous du capot : à 2 cm, les deux tôles se disputaient l'affichage — banc_sols_gares)
		RemonteeKit.boite_en(g, Vector3(1.8, 0.67, 2.0), c + Vector3(0, 0.865, 0), "galva_pylone")
	# entraînement (réglage « entrainement », outils/completer_station.py) : « cardan_aval » / « cardan_amont » quand la
	# fiche met motrice et tension dans la même gare et que l'appareil date d'avant 2010 (ESTIMÉ : entraînements directs
	# fréquents ensuite) — la poulie motrice est portée par le chariot de tension, le réducteur reste fixe au sol et lui
	# transmet le couple par un arbre vertical à cardans (photos de la gare amont de Super-Morzine, 15/12/2026) ; l'autre
	# gare n'a qu'un retour simple. Sans réglage : motrice en amont (réducteur sur la poulie), tension en aval.
	var entr: String = String(reglage("entrainement", ""))
	var ici: String = "cardan_" + ("aval" if aval else "amont")
	if teleski():
		pass         # (TKD : moteur sur la charpente du départ, contrepoids au fût de l'arrivée — TeleskiGare)
	elif entr.begins_with("cardan_") and entr != ici:
		pass         # retour simple
	elif aval or entr == ici:
		for sx in [-0.8, 0.8]:
			RemonteeKit.poutre(g, c + Vector3(sx, 1.30, -1.6), c + Vector3(sx, 1.30, 2.6), 0.18, 0.22, "galva_pylone")
		RemonteeKit.cylindre(g, 0.09, 0.09, 1.6, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 1.0, 1.9)), "acier", 12)
		if entr == ici:
			# socle et réducteur bleus au sol, à 1,3 m du moyeu en travers de la ligne (hors du pilier central, en deçà
			# des caisses qui tournent à ~1,9 m de l'axe) ; arbre incliné du réducteur au moyeu, un cardan à chaque bout
			# (ESTIMÉ : cotes ; c est le centre de la roue, le sol de la gare — niveau du quai — est H_CABLE_GARE plus bas)
			var q_red: Vector3 = Vector3(c.x + 1.3, c.y - H_CABLE_GARE, c.z)
			RemonteeKit.boite_en(g, Vector3(0.8, 0.40, 0.8), q_red + Vector3(0, 0.20, 0), "bleu_reducteur")
			RemonteeKit.boite_en(g, Vector3(0.6, 0.70, 0.6), q_red + Vector3(0, 0.75, 0), "bleu_reducteur")
			var j0: Vector3 = q_red + Vector3(0, 1.25, 0)
			var j1: Vector3 = Vector3(c.x, c.y - 0.35, c.z)
			if j1.y - j0.y > 0.8:
				RemonteeKit.barre(g, j0, j1, 0.07, "acier", 10)
				for j in [j0, j1]:
					RemonteeKit.boite_en(g, Vector3(0.24, 0.16, 0.24), j, "bleu_reducteur")
	else:
		RemonteeKit.boite_en(g, Vector3(1.4, 0.9, 1.4), c + Vector3(0, 1.68, 0), "peinture_anthracite")
		RemonteeKit.cylindre(g, 0.42, 0.42, 1.5, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), c + Vector3(1.3, 1.68, 0)), "peinture_anthracite", 20)


# --- lanceurs : rail et pneus -----------------------------------------------------

var _pneus: Array = []      # [nœud, abscisse sur la boucle, base au repos, angle]
const R_PNEU: float = 0.21


## Dehors de la boucle (horizontal) à l'abscisse s : en ligne droite le
## côté du brin, sur la poulie la direction radiale.
func _dehors(s: float) -> Vector3:
	var p: Vector3 = _point_cable(s)[0]
	var L: float = longueur_h()
	for z in [[l_gare, true], [-L - l_gare, false]]:
		var zc: float = z[0]
		var dans_tour: bool = (p.z > zc) if z[1] else (p.z < zc)
		if dans_tour and absf(p.z - zc) < voie:
			var r: Vector3 = Vector3(p.x, 0, p.z - zc)
			if r.length() > 0.01:
				return r.normalized()
	return Vector3(signf(p.x) if p.x != 0.0 else 1.0, 0, 0)


## Rail des pinces débrayées et lanceur de pneus au-dessus, sur toute la
## zone de gare (lanceurs, demi-tour, partie lente). Chaque pneu tourne à
## la vitesse du véhicule à SA position : rapides à l'entrée, lents au
## milieu, rapides à la sortie (retour d'utilisateur, 22/10/2026).
## Ouverture de la pince à x m de l'entrée d'une zone de gare de longueur
## l : le rail d'ouverture appuie progressivement sur le galet du levier
## sur les L_OUVERTURE premiers mètres (la pince lâche le câble au début de
## la décélération), et le relâche de même à la sortie.
const L_OUVERTURE: float = 2.5
const L_REFERMETURE: float = 1.0


func ouverture_pince(x: float, l: float) -> float:
	if fixe() or navette() or monocable():
		return 0.0
	if trainage != null:
		return VehiculeRemontee.Cabine1974.consigne(x, l)      # (pinces à vis : la crémaillère les ouvre, elles le restent)
	# (retour d'utilisateur, 03/11/2026) à chaque bout du lanceur : le rail comprime les
	# ressorts jusqu'au débrayage, puis sa pente s'inverse, plus raide, et le mors se
	# referme à vide. Rien le long du quai.
	var u: float = minf(x, l - x)
	return smoothstep(0.0, L_OUVERTURE, u) * (1.0 - smoothstep(L_OUVERTURE, L_OUVERTURE + L_REFERMETURE, u))


## Rails, cames et guide propres à la pince des télécabines œuf ; null pour toutes les autres lignes.
var _gare_oeuf: GareOeuf = null
var _gare_oeuf_vu: bool = false


func gare_oeuf() -> GareOeuf:
	if not _gare_oeuf_vu:
		_gare_oeuf_vu = true
		if not fixe() and not teleski() and not tricable() and not vaetvient() and not pulsee() and PinceCable.ligne_oeuf(self) \
				and PinceCable.geo_ligne(self).has("z_leviers"):
			_gare_oeuf = GareOeuf.new(self)
	return _gare_oeuf


## Écarts (vers le dehors) où tombe, sur le véhicule, une pièce placée à `x` du câble dans le repère de la pince. Un seul d'ordinaire ;
## deux au funitel, dont les pinces tournent le dos aux câbles, une paire de chaque côté : deux rails de roulement, deux rails de came,
## deux guides, et les pneus au milieu (photos : Grand Fond, Péclet). Avant le 30/12/2026, un seul rail passait au milieu de la voie.
func _ecarts_pinces(x: float) -> Array:
	if not Renvoi.voulu(self):
		return [x]
	var u: float = e_funitel() * 0.5 - x
	return [u, -u]


## Rail d'ouverture des pinces : un fer plat au-dessus de la roue, à chaque bout du lanceur
## seulement : pente descendante (la roue descend, les ressorts se compriment, le mors
## s'ouvre), compression maximale au débrayage, puis pente inverse plus raide (le mors se
## referme à vide). Suspendu au carénage.
func _rail_ouverture(aval: bool) -> void:
	if gare_oeuf() != null:
		gare_oeuf().dessiner(aval)
		return
	var s0: float = s_gare(aval, 0.0)
	var l: float = longueur_zone(aval)
	var r_node: Node3D = Node3D.new()
	r_node.name = "RailOuverture" + ("Aval" if aval else "Amont")
	_enfant(r_node)
	var y_toit: float = terrain(0.0 if aval else longueur_h()) + H_CABLE_GARE + (DY_PORTEUR_PULSE + H_SUSPENTE_1975 if gares_1975() else Y_CAPOT)
	# seulement aux deux bouts du lanceur, de part et d'autre du point de débrayage
	var bout: float = L_OUVERTURE + L_REFERMETURE + 0.4
	var gp: Dictionary = PinceCable.geo_ligne(self)      # (gabarit des pinces de la famille)
	var sortie: PackedVector3Array = PackedVector3Array()
	var cotes_p: int = _ecarts_pinces(0.0).size()
	for ic in range(2 * cotes_p):
		var tr: Array = [-0.8, bout] if ic < cotes_p else [l - bout, l + 0.8]
		var pts: PackedVector3Array = PackedVector3Array()
		var x: float = tr[0]
		while x <= float(tr[1]) + 0.001:
			var p: Vector3 = point(s0 + x)[0]
			var o: Vector3 = _dehors(s0 + x)
			var gl: Vector2 = PinceCable.galet(ouverture_pince(clampf(x, 0.0, l), l), gp)
			pts.append(p + o * float(_ecarts_pinces(gl.x)[ic % cotes_p]) + Vector3(0, gl.y + float(gp.get("r_roue", VehiculeRemontee.A108_R_ROUE)) + 0.024, 0))
			x += 0.2
		RemonteeKit.tube(r_node, pts, 0.022, "acier", 6)
		for k in [0, pts.size() / 2, pts.size() - 1]:
			RemonteeKit.barre(r_node, pts[k], Vector3(pts[k].x, y_toit, pts[k].z), 0.018, "galva_pylone", 6)
			if gares_1975():          # console jusqu'au longeron, au-dessus de la voie
				var au_rail: Vector3 = point(s0 + float(tr[0]) + 0.2 * k)[0]
				RemonteeKit.barre(r_node, Vector3(pts[k].x, y_toit, pts[k].z), Vector3(au_rail.x, y_toit, au_rail.z), 0.022, _m_charpente_pulse(), 6)
		sortie = pts
		# contrôle de serrage à la sortie (x de l à l + 0,8 : pince refermée, galet au contact)
		if ic >= cotes_p:
			PinceCable.rampe_controle(r_node, sortie.slice(sortie.size() - 5), y_toit)
	MeshMerge.merge(r_node, [], "Rail")


## 3S : rail de débrayage et d'embrayage de la pince (retour d'utilisateur du 06/11/2026 : « comme sur les TSD
## et les TCD »). Fer plat au-dessus de la paire de galets d'ouverture de la pince (côté intérieur de la boucle,
## voir VehiculeRemontee._chariot_3s), à chaque bout du lanceur : à 6 cm au-dessus d'eux pince fermée, posé sur
## eux pince ouverte. Cotes de la pince estimées sur photo ; le tracé du rail suit celui des véhicules en gare.
func _rail_ouverture_3s(aval: bool) -> void:
	var s0: float = s_gare(aval, 0.0)
	var l: float = longueur_zone(aval)
	var r_node: Node3D = Node3D.new()
	r_node.name = "RailOuverture" + ("Aval" if aval else "Amont")
	_enfant(r_node)
	var bout: float = L_OUVERTURE + L_REFERMETURE + 0.4
	# galets d'ouverture dans le repère du véhicule (VehiculeRemontee : pied + ressort, puis −0,07 / +0,02),
	# dessus des galets (rayon 0,09) et demi-épaisseur du fer
	var gx: float = -0.915
	var gy: float = 0.155 + 0.09 + 0.022
	var modele: bool = true          # (rail de Chariot3S, chariot du modèle ou dessiné : mêmes leviers)
	for tr in [[-0.8, bout], [l - bout, l + 0.8]]:
		var pts: PackedVector3Array = PackedVector3Array()
		var haut: Array = []
		var dehors: Array = []
		var x: float = tr[0]
		while x <= float(tr[1]) + 0.001:
			var p: Vector3 = point(s0 + x)[0]
			var dirh: Vector3 = (point(s0 + x + 1.5)[0] as Vector3) - (point(s0 + x - 1.5)[0] as Vector3)
			dirh.y = 0.0
			if dirh.length() < 0.001:
				dirh = Vector3.FORWARD
			var b: Basis = Basis.looking_at(dirh.normalized(), Vector3.UP)
			if not sens_droite:
				b = b * Basis.from_scale(Vector3(-1, 1, 1))
			var ouv: float = ouverture_pince(clampf(x, 0.0, l), l)
			if modele:
				# (chariot du modèle : lame entre le galet haut et le galet bas des leviers, Chariot3S.rail)
				var rl: Array = Chariot3S.rail(ouv)
				pts.append(p + b * Vector3(rl[0], rl[1], 0))
				haut.append(rl[2])
				dehors.append(b * Vector3(-1, 0, 0))
			else:
				pts.append(p + b * Vector3(gx, gy + 0.06 * (1.0 - ouv), 0))
			x += 0.2
		if modele:
			for k in range(pts.size() - 1):
				RemonteeKit.poutre(r_node, pts[k], pts[k + 1], Chariot3S.L_RAIL, (float(haut[k]) + float(haut[k + 1])) * 0.5, "acier")
			# consoles : de la lame vers le dehors, entre les galets, puis montant
			for k in [0, pts.size() / 2, pts.size() - 1]:
				var c: Vector3 = pts[k] + (dehors[k] as Vector3) * 0.22
				RemonteeKit.barre(r_node, pts[k], c, 0.018, "galva_pylone", 6)
				RemonteeKit.barre(r_node, c, c + Vector3(0, 0.9, 0), 0.018, "galva_pylone", 6)
		else:
			RemonteeKit.tube(r_node, pts, 0.022, "acier", 6)
			for k in [0, pts.size() / 2, pts.size() - 1]:
				RemonteeKit.barre(r_node, pts[k], pts[k] + Vector3(0, 0.9, 0), 0.018, "galva_pylone", 6)
	MeshMerge.merge(r_node, [], "Rail")


## Guide évasé à chaque entrée et sortie de gare d'un débrayable : le roulement de la tige y entre, le jeu se
## referme, et le balancement latéral est rendu à zéro avant le débrayage. Longueur et jeux : estimations, faute
## de cote constructeur ; seul le principe (entrée évasée qui se resserre) est celui des guides réels.
const GUIDE_L: float = 4.0
const GUIDE_GORGE: float = 0.01
const GUIDE_OUVERT: float = 0.22


func guide_psi() -> bool:
	return not (famille.begins_with("perche") or fixe() or tricable() or vaetvient())


## Jeu vertical du roulement à `d` mètres de la gare.
func _jeu_guide(d: float) -> float:
	return lerpf(GUIDE_GORGE, GUIDE_OUVERT, smoothstep(0.5, GUIDE_L, d))


func _guide_entonnoir(parent: Node3D, s_bord: float, sens: float, x_t: float) -> void:
	var y_t: float = VehiculeRemontee.A108_PIVOT.y
	var r: float = VehiculeRemontee.A108_R_ROULEMENT
	var y_haut: float = _y_plaque() + 2.0 * R_PNEU + 0.16
	var prec_h: Vector3
	var prec_b: Vector3
	var poutre: PackedVector3Array = PackedVector3Array()
	# joue pleine côté extérieur, de la tôle haute à la tôle basse (retour d'utilisateur, 07/11/2026 : « ton entonnoir n'est
	# pas plein » — deux bandes seules laissaient voir au travers)
	var joue: SurfaceTool = SurfaceTool.new()
	joue.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k: int = 0
	var n: int = int(ceil(GUIDE_L / 0.5))
	while k <= n:
		var d: float = GUIDE_L * k / n
		var s: float = fposmod(s_bord + sens * d, longueur_boucle)
		var p: Vector3 = point(s)[0]
		var o: Vector3 = _dehors(s)
		var e: float = _jeu_guide(d) + r + 0.01
		# plaques décalées vers l'extérieur : elles se rejoignent par les montants, qui passent derrière le roulement
		var c: Vector3 = p + o * (x_t + 0.02 * signf(x_t)) + Vector3(0, y_t, 0)
		var h: Vector3 = c + Vector3(0, e, 0)
		var b: Vector3 = c - Vector3(0, e, 0)
		var dessus: Vector3 = p + o * _x_plaque() + Vector3(0, y_haut, 0)
		poutre.append(dessus)
		if k > 0:
			RemonteeKit.poutre(parent, prec_h, h, 0.18, 0.012, "acier")
			RemonteeKit.poutre(parent, prec_b, b, 0.18, 0.012, "acier")
			var ox: Vector3 = o * 0.11 * signf(x_t)
			var q: Array = [prec_h + ox, h + ox, b + ox, prec_b + ox]
			for face in [[0, 1, 2, 0, 2, 3, o], [0, 2, 1, 0, 3, 2, -o]]:
				joue.set_normal(face[6])
				for t in range(6):
					joue.add_vertex(q[face[t]])
		if k % 4 == 0:
			RemonteeKit.barre(parent, b + o * 0.07 * signf(x_t), h + o * 0.07 * signf(x_t), 0.014, "acier", 6)
			RemonteeKit.barre(parent, h, dessus, 0.025, "galva_pylone", 6)
		prec_h = h
		prec_b = b
		k += 1
	var mj: MeshInstance3D = MeshInstance3D.new()
	mj.name = "JoueEntonnoir"
	# (tableaux gardés : la fusion des rails les relisait sur la carte, ~32 ms de blocage du fil principal)
	var aj: Array = joue.commit_to_arrays()
	var mjm: ArrayMesh = ArrayMesh.new()
	mjm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, aj)
	MeshMerge.retenir(mjm, 0, aj)
	mj.mesh = mjm
	mj.material_override = RemonteeKit.mat("acier")
	parent.add_child(mj)
	RemonteeKit.tube(parent, poutre, 0.07, "galva_pylone", 6)


## Appui des pneus du lanceur (repère du véhicule : dehors, haut) : la
## plaque de friction de la pince ; au 3S, le dessus du chariot.
func _x_plaque() -> float:
	if Renvoi.voulu(self):
		return 0.0                    # (plaque au milieu du cadre, CabineFunitel.cadre)
	if tricable():
		return Chariot3S.CREMAILLERE_M.x * Chariot3S.S if Chariot3S.existe() else 0.0      # (crémaillère extérieure du modèle)
	return float(PinceCable.geo_ligne(self).get("x_plaque", VehiculeRemontee.A108_X_PATIN))


func _y_plaque() -> float:
	if tricable():
		return Chariot3S.y_galet() + Chariot3S.CREMAILLERE_M.y * Chariot3S.S if Chariot3S.existe() else 0.46
	return float(PinceCable.geo_ligne(self).get("y_plaque", VehiculeRemontee.A108_Y_PATIN))


func _lanceurs() -> void:
	_pneus.clear()
	if famille.begins_with("perche") or fixe() or navette():
		return
	if trainage != null:
		await _pause("lanceurs : tapis")
		trainage.construire()
		return
	var gp: Dictionary = PinceCable.geo_ligne(self)
	var y_rail: float = float(gp.get("y_galet", VehiculeRemontee.A108_Y_GALET)) - float(gp.get("r_galet", VehiculeRemontee.A108_R_GALET)) - 0.047
	var x_rail: float = float(gp.get("x_galet", VehiculeRemontee.A108_X_GALET))
	if tricable():
		# les galets du chariot quittent les porteurs pour un rail de même voie, à la même hauteur
		y_rail = 0.0
		x_rail = VehiculeRemontee.E_PORTEURS_3S * 0.5
	if pulsee() and not tricable():
		if not monocable():
			await _rail_pulse()
		return
	for aval in [true, false]:
		var s0: float = s_gare(aval, 0.0)
		var l: float = longueur_zone(aval)
		var rail: PackedVector3Array = PackedVector3Array()
		var poutre_haut: PackedVector3Array = PackedVector3Array()
		var x: float = -1.0
		while x <= l + 1.0:
			var s: float = s0 + x
			var p: Vector3 = point(s)[0]
			var o: Vector3 = _dehors(s)
			rail.append(p + o * x_rail + Vector3(0, y_rail, 0))
			poutre_haut.append(p + o * _x_plaque() + Vector3(0, _y_plaque() + 2.0 * R_PNEU + 0.16, 0))
			x += 0.5
		var r_node: Node3D = Node3D.new()
		r_node.name = "Rail" + ("Aval" if aval else "Amont")
		_enfant(r_node)
		if Renvoi.voulu(self):
			_rails_funitel(r_node, s0, l, x_rail, y_rail)
		elif gare_oeuf() == null:
			RemonteeKit.tube(r_node, rail, 0.03 if tricable() else 0.045, "acier", 6)
		if tricable():
			var rail2: PackedVector3Array = PackedVector3Array()
			var ame1: PackedVector3Array = PackedVector3Array()
			var ame2: PackedVector3Array = PackedVector3Array()
			for q in range(rail.size()):
				var s3: float = s0 - 1.0 + 0.5 * q
				rail2.append(rail[q] - _dehors(s3) * 2.0 * x_rail)
				ame1.append(rail[q] + Vector3(0, -0.075, 0))
				ame2.append(rail2[q] + Vector3(0, -0.075, 0))
			RemonteeKit.tube(r_node, rail2, 0.03, "acier", 6)
			# la couronne rouge qui porte le rail
			var m_ame: String = Habillage3S.charpente(String(reglage("style_gare", "")))
			RemonteeKit.tube(r_node, ame1, 0.05, m_ame, 4)
			RemonteeKit.tube(r_node, ame2, 0.05, m_ame, 4)
		RemonteeKit.tube(r_node, poutre_haut, 0.07, "galva_pylone", 6)
		# suspentes du lanceur à la charpente, tous les 3 m
		var k: int = 0
		while k < poutre_haut.size():
			var l_s: float = Y_CAPOT - (_y_plaque() + 2.0 * R_PNEU + 0.16)
			if not _sous_cable_funitel(poutre_haut[k], aval):
				RemonteeKit.barre(r_node, poutre_haut[k], poutre_haut[k] + Vector3(0, l_s, 0), 0.035, "galva_pylone", 6)
			k += 6
		if guide_psi() and gare_oeuf() == null:
			await _pause("lanceurs : rails")
			for x_g in _ecarts_pinces(VehiculeRemontee.A108_X_ROULEMENT):
				_guide_entonnoir(r_node, s0, -1.0, x_g)
				_guide_entonnoir(r_node, s0 + l, 1.0, x_g)
		await _pause("lanceurs : rails")
		MeshMerge.merge(r_node, [], "Rail")
		await _pause("lanceurs : fusion des rails")
		# pneus au pas de 0,62 m
		var fourches: Node3D = Node3D.new()
		fourches.name = "Fourches"
		_enfant(fourches)
		var pneus_zone: Array = []
		x = 0.3
		while x < l - 0.3:
			if gare_oeuf() != null and x > l_gare and x < l - l_gare:
				x += 0.62
				continue          # (œufs : demi-tour à chaîne, GareOeuf)
			var s2: float = s0 + x
			var pt: Array = point(s2)
			var p2: Vector3 = pt[0]
			var o2: Vector3 = _dehors(s2)
			var t2: Vector3 = (pt[1] as Vector3)
			t2.y = 0.0
			t2 = t2.normalized()
			var c: Vector3 = p2 + o2 * _x_plaque() + Vector3(0, _y_plaque() + R_PNEU, 0)
			# axe du pneu = dehors (horizontal, en travers) ; il tourne dans le plan vertical de la marche
			var base: Basis = Basis(t2, o2, t2.cross(o2)).orthonormalized()
			var pn: Node3D = Node3D.new()
			pn.transform = Transform3D(base, c)
			_enfant(pn)
			if not MeshMerge.poser_partage(pn, "pneu"):
				RemonteeKit.cylindre(pn, R_PNEU, R_PNEU, 0.10, Transform3D.IDENTITY, "caoutchouc", 18)
				RemonteeKit.cylindre(pn, 0.12, 0.12, 0.16, Transform3D.IDENTITY, "galva_pylone", 12)
				for b in range(5):
					var a2: float = TAU * b / 5.0
					RemonteeKit.cylindre(pn, 0.012, 0.012, 0.17, Transform3D(Basis.IDENTITY, Vector3(cos(a2) * 0.08, 0, sin(a2) * 0.08)), "acier_noir", 6)
			# fourche : deux flasques jusqu'à la poutre haute
			for sy in [-0.09, 0.09]:
				RemonteeKit.poutre(fourches, c + o2 * sy, c + o2 * sy + Vector3(0, R_PNEU + 0.16, 0), 0.05, 0.012, "galva_pylone", o2)
			MeshMerge.fusion_partagee(pn, "Pneu")
			_pneus.append([pn, s2, base, 0.0])
			pn.set_meta("pneu_tourne", true)
			pneus_zone.append(pn)
			x += 0.62
			await _pause("lanceurs")
		# (un appel par fourche et par pièce de pneu sinon : 600 appels de près d'une gare, relevés du 04/11/2026)
		MeshMerge.merge(fourches, [], "Fourches")
		await _pause("lanceurs : fourches")
		_pneus_fixes(pneus_zone, aval)
		await _pause("lanceurs : pneus fixes")


## Funitel : un rail de roulement par paire de pinces, porté par une poutre en caisson et des potences à la charpente, d'un bout à l'autre
## de la gare (photos : Grand Fond, Péclet). Les potences passent en dehors des pinces, du côté du câble qui a quitté le véhicule.
func _rails_funitel(r_node: Node3D, s0: float, l: float, x_rail: float, y_rail: float) -> void:
	var m: String = String(GareFunitel.fiche(self, s0 == s_gare(true, 0.0)).get("rails", "galva_pylone"))
	for k in range(2):
		var u: float = _ecarts_pinces(x_rail)[k]
		var rail: PackedVector3Array = PackedVector3Array()
		var ame: PackedVector3Array = PackedVector3Array()
		var x: float = -1.0
		while x <= l + 1.0:
			var p: Vector3 = point(s0 + x)[0]
			rail.append(p + _dehors(s0 + x) * u + Vector3(0, y_rail, 0))
			ame.append(rail[rail.size() - 1] + Vector3(0, -0.16, 0))
			x += 0.5
		RemonteeKit.tube(r_node, rail, 0.045, "acier", 6)
		for i in range(ame.size() - 1):
			RemonteeKit.poutre(r_node, ame[i], ame[i + 1], 0.10, 0.24, m)
		for i in range(2, ame.size() - 2, 8):
			var o: Vector3 = _dehors(s0 - 1.0 + 0.5 * i) * signf(u)
			var b: Vector3 = ame[i] + o * POTENCE_FUNITEL
			RemonteeKit.poutre(r_node, ame[i], b, 0.10, 0.12, m)
			RemonteeKit.poutre(r_node, b - Vector3(0, 0.06, 0), Vector3(b.x, ame[i].y + 0.16 - y_rail + Y_CAPOT, b.z), 0.10, 0.10, m)


const POTENCE_FUNITEL: float = 0.62        # m, du rail au montant : dehors du câble et des ressorts (ESTIMÉ)


const H_SUSPENTE_1975: float = 0.32          # du rail au longeron — ESTIMÉ
const M_1975: String = "vert_pylone_1975"


## Trains de cabines à pinces fixes roulant sur un câble porteur, menés par un tracteur (Panoramic, Charlannes, La Grave).
func pulsee_bicable() -> bool:
	return pulsee() and not funitel() and not monocable()


## Ligne pulsée de 1975 à charpentes vertes (Charlannes, réglage « pylones » : « chevalet_1975 ») : rail et roue de la même
## peinture, suspentes courtes jusqu'au longeron que la gare bâtie pose au-dessus de chaque voie (photos).
func gares_1975() -> bool:
	return pulsee() and (String(reglage("pylones", "")) == "chevalet_1975" or gares_1976())


## De même pour les lignes à charpentes de treillis de 1976 (PyloneTph1976) : longerons de la teinte des pylônes, roues jaunes.
func gares_1976() -> bool:
	return pulsee() and PyloneTph1976.FORMES.has(String(reglage("pylones", "")))


func _m_charpente_pulse() -> String:
	return "brun_treillis_1976" if gares_1976() else M_1975


## Roues de gare d'une ligne à pinces FIXES (réglage « roues_gare » : [diamètre aval, entraxe aval, diamètre amont, entraxe
## amont], entraxe nul : une seule roue) : la cabine ne quitte pas le câble, elle en suit le tracé. Une roue : le câble se
## resserre de la voie au diamètre sur les galets de déviation. Deux roues côte à côte : il garde la voie et tourne en deux
## quarts de tour. Rend [rayon, demi-entraxe], ou [] sans ce réglage.
func roues_fixes(aval: bool) -> Array:
	var r: Array = reglage("roues_gare", [])
	if r.size() != 4 or not pulsee():
		return []
	var k: int = 0 if aval else 2
	return [float(r[k]) * 0.5, float(r[k + 1]) * 0.5]


## Tracé du câble et des cabines dans une gare à roues_fixes, du nez au nez : [demi-écart signé (+ côté d'entrée), recul depuis le nez].
func trace_roues_fixes(aval: bool) -> PackedVector2Array:
	var rf: Array = roues_fixes(aval)
	var o: PackedVector2Array = PackedVector2Array()
	var u: float = 0.0
	while u < l_gare - 0.001:
		o.append(Vector2(_x_rentre(u, aval), u))
		u += 0.25 if u < 4.0 else 1.0
	for k in range(0, 13):
		var a: float = PI * 0.5 * float(k) / 12.0
		o.append(Vector2(float(rf[1]) + cos(a) * float(rf[0]), l_gare + sin(a) * float(rf[0])))
	var n: int = o.size()
	for i in range(n - 1, -1, -1):
		if i == n - 1 and float(rf[1]) < 0.01:
			continue
		o.append(Vector2(-o[i].x, o[i].y))
	return o


static func _rail_decale(l: PackedVector3Array, dy: float) -> PackedVector3Array:
	var r: PackedVector3Array = PackedVector3Array()
	for p in l:
		r.append(p + Vector3(0, dy, 0))
	return r


## Marche pulsée : en gare, les deux galets du chariot (chariot_pulse) roulent sur un rail de demi-tour jaune, dans le
## prolongement du porteur (même hauteur au-dessus du tracteur), suspendu à la charpente ; ni pneus ni convoyeur.
func _rail_pulse() -> void:
	for aval in [true, false]:
		var s0: float = s_gare(aval, 0.0)
		var l: float = longueur_zone(aval)
		var rail: PackedVector3Array = PackedVector3Array()
		var x: float = -1.0
		while x <= l + 1.0:
			# (dessus du rail au niveau du dessus du porteur : les galets roulent dessus, ils y entraient de 26 mm)
			rail.append(point(s0 + x)[0] + Vector3(0, DY_PORTEUR_PULSE - 0.05 + R_PORTEUR_PULSE, 0))
			x += 0.5
		var r_node: Node3D = Node3D.new()
		r_node.name = "Rail" + ("Aval" if aval else "Amont")
		_enfant(r_node)
		var m_rail: String = _m_charpente_pulse() if gares_1975() else "jaune_poulie"
		if gares_1975():
			# (bourrelet de la largeur du porteur, où roulent les galets à gorge, sur une âme plus large en dessous)
			RemonteeKit.tube(r_node, _rail_decale(rail, 0.05 - R_PORTEUR_PULSE), R_PORTEUR_PULSE, m_rail, 8)
			RemonteeKit.tube(r_node, _rail_decale(rail, -0.045), 0.05, m_rail, 8)
		else:
			RemonteeKit.tube(r_node, rail, 0.05, m_rail, 8)
		# suspentes du rail à la charpente, tous les 3 m, côté extérieur (les cabines passent dessous, le chariot dessus)
		var k: int = 0
		while k < rail.size():
			var o: Vector3 = _dehors(s0 - 1.0 + 0.5 * k)
			var pied: Vector3 = rail[k] + o * 0.12
			RemonteeKit.barre(r_node, rail[k], pied, 0.03, m_rail, 6)
			RemonteeKit.barre(r_node, pied, pied + Vector3(0, H_SUSPENTE_1975 if gares_1975() else maxf(Y_CAPOT - DY_PORTEUR_PULSE, 0.5), 0), 0.035,
				m_rail if gares_1975() else "galva_pylone", 6)
			k += 6
		await _pause("rail de demi-tour")
		MeshMerge.merge(r_node, [], "Rail")
		await _pause("rail de demi-tour : fusion")


## Pneus d'un lanceur en MultiMesh, un appel par pièce. PC : immobiles, de plus loin qu'on ne les voit
## tourner. PWA : les seuls dessinés ; ils tournent à moins de PNEUS_JUSQUA (_pneus_mm).
func _pneus_fixes(pneus: Array, aval: bool) -> void:
	if pneus.is_empty():
		return
	var web: bool = OS.has_feature("web")
	var pieces: Array = (pneus[0] as Node).find_children("*", "MeshInstance3D", true, false)
	var mms: Array = []
	var rels: Array = []
	for k in range(pieces.size()):
		var mi0: MeshInstance3D = pieces[k]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi0.mesh
		mm.instance_count = pneus.size()
		var rel: Transform3D = mi0.transform
		for i in range(pneus.size()):
			mm.set_instance_transform(i, (pneus[i] as Node3D).transform * rel)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "PneusFixes"
		mmi.multimesh = mm
		mmi.material_override = mi0.material_override
		mmi.cast_shadow = mi0.cast_shadow
		mmi.layers = mi0.layers
		if not web:
			mmi.visibility_range_begin = PNEUS_JUSQUA
		_enfant(mmi)
		mms.append(mm)
		rels.append(rel)
	if web:
		var fin: int = _pneus.size()
		_pn_lots.append([aval, mms, rels, _pneus.slice(fin - pneus.size(), fin)])
		for pn in pneus:
			(pn as Node3D).visible = false


var _pn_lots: Array = []                # PWA : [gare aval ?, MultiMesh, transformations relatives, pneus]


func _dessus_traverse() -> float:
	return PyloneRemontee.DESSUS_TRAVERSE_CABINE if famille.begins_with("cabine") else PyloneRemontee.DESSUS_TRAVERSE_CABLE


## Pied du fût incliné (repère du pylône) : là où son axe, passant par la tête, touche le
## sol réel (le profil de la ligne s'en écarte de plus d'un mètre par endroits). ZERO si le pylône reste droit.
func _pied_pylone(d: float, t: float, h: float, incl: float) -> Vector3:
	if absf(incl) < deg_to_rad(0.5) or h < 3.0:
		return Vector3.ZERO
	var dp: float = d
	var tp: float = t
	for _k in range(5):
		tp = _sol(0.0, -dp)
		dp = clampf(d + (t + h - tp) * tan(incl), 0.0, longueur_h())
	tp = _sol(0.0, -dp)
	if t + h - tp < 2.0:
		return Vector3.ZERO
	return Vector3(0.0, tp - t, -(dp - d))


func _batterie_gare(aval: bool) -> void:
	if tricable():
		return
	var L: float = longueur_h()
	var h: float = _h_nez[0] if aval else _h_nez[1]
	if h <= 0.0:
		return
	if gares_1976():
		return                    # (les rails de PyloneTph1976 partent du nez en bas ; en haut le câble arrive à plat du dernier sabot)
	if aval and pulsee() and not funitel() and String(reglage("pylones", "")) == "chevalet_1975":
		_poser_compression_ancienne(2.0 * h)
		return
	# au milieu de la batterie : le raccord y a la moitié de la pente de la
	# ligne, et passe h·q/4 au-dessus de l'horizontale de la gare
	var d: float = h if aval else L - h
	# (pente de la ligne au bout de la batterie, en s'éloignant de la gare : celle que le raccord rejoint)
	var q: float = _pente_chainette(2.0 * h + 0.25, true) if aval else -_pente_chainette(L - 2.0 * h - 0.25, true)
	var y_c: float = y_cable(d, true)     # (raccord d'Hermite : à peu près q·h/4 au-dessus de l'horizontale de la gare)
	var pente_ligne: float = atan(q) if aval else -atan(q)      # > 0 : monte vers −Z
	# déviation = pente aval − pente amont ; la gare est horizontale
	var dev: float = -pente_ligne if aval else pente_ligne
	var nat: String = "C" if dev < 0.0 else "S"
	var n: int = _galets_batterie(dev)
	if axe_coude:
		# batterie tournée : la tête d'un brin avance de voie/2·sin(cap) vers la gare, son dernier galet passait le
		# nez, où le câble se redresse dans l'axe de la gare (39 mm à côté, banc_batteries) — reculée d'autant
		var dl: float = absf(voie * 0.5 * sin(cap_axe(d)))
		d += dl if aval else -dl
		y_c = y_cable(d, true)
	var py: PyloneRemontee = PyloneRemontee.new()
	py.construit_par_la_ligne = true
	py.style = "gare"
	py.voie = voie
	py.ecart_funitel = e_funitel() if funitel() else 0.0
	py.sens_montee_droite = sens_droite
	# ligne coudée (Panoramic : dernier pylône décalé, le câble arrive en biais au nez de la gare amont) : batterie sur
	# l'axe décalé et tournée sur son cap, comme les pylônes — droite dans l'axe de la gare, le câble passait à côté
	# des galets, de travers (retour d'essai du 19/12/2026)
	var dx: float = decalage_axe(d)
	# (poteau jusqu'au sol réel, pas celui du profil de l'axe : batterie à 4 m du sol à Fresse)
	var sol_b: float = minf(terrain(d), _sol(dx, -d))
	# (gare bâtie de 1975 : la batterie est posée sur la tête du premier portique de béton de l'édifice, sans poteau à elle)
	if gares_1975() and String(reglage("gare_batie", "")) != "":
		sol_b = y_c - PyloneRemontee.DESSUS_TRAVERSE_CABLE - 0.6
	py.hauteur = y_c - sol_b - PyloneRemontee.DESSUS_TRAVERSE_CABLE
	py.compo_montee = [[n, nat]]
	py.compo_descente = [[n, nat]]
	py.pente = pente_ligne * 0.5
	py.deviation = dev
	py.position = Vector3(dx, sol_b, -d)
	if axe_coude:
		py.rotation.y = -cap_axe(d)
		# (les deux brins sont dessinés à ±voie/2 en x du repère de la ligne : en biais, ils ne sont plus qu'à
		# voie·cos(cap) l'un de l'autre perpendiculairement — à voie, les galets débordaient de 21 mm, banc_batteries)
		py.voie = voie * cos(py.rotation.y)
	py.sans_fut = not aval and GareDelta.voulue(self)       # (portée par le premier cadre de la gare)
	py.name = "Batterie%s" % ("Aval" if aval else "Amont")
	var y_b0: float = py.position.y + py.hauteur_cable()
	for brin in [true, false]:
		py.cable_repos[brin] = func(z: float) -> float:
			return y_cable(_d_calage(py, d, z, brin), brin) - y_b0
		if axe_coude:
			py.cable_lat[brin] = _lat_cable(py, d, brin)
	_enfant(py)
	py.construire()
	MeshMerge.merge(py, py.mobiles, "Batterie")
	for m in py.mobiles:
		MeshMerge.fusion_partagee(m, "Paire")
	_pyl.append([py, d])


## Ouvrage de compression dessiné (PyloneTphAncien.COMPRESSION), du nez de la gare du bas au bout de la courbe du câble.
func _poser_compression_ancienne(fin: float) -> void:
	var py: PyloneTreillis = PyloneTreillis.new()
	var t: float = terrain(0.0)
	py.voie = voie
	py.va_et_vient = true
	py.forme_ancienne = PyloneTphAncien.COMPRESSION
	py.x_montee = _x_brin(true)
	py.l_amont = fin
	py.cable_y = func(z: float, montee: bool) -> float: return y_cable(maxf(-z, 0.0), montee) - t
	py.sol_xz = func(x: float, z: float) -> float: return _sol(x, z) - t
	py.position = Vector3(0, t, 0)
	py.name = "CompressionAval"
	_enfant(py)
	(get("_pyl_treillis") as Array).append(py)
	py.construire()
	MeshMerge.merge(py, py.mobiles, "Compression")


## Abscisse de la ligne sous le point `z` (repère du pylône, le long de l'axe) de la tête du brin, pylône posé en `d` :
## d − z sauf sur un pylône tourné (ligne coudée, Panoramic) — la tête d'un brin, à x = ±voie/2, y est alors avancée
## ou reculée de x·sin(cap) le long de la ligne. Lue en d − z, la pente du câble décalait ses galets : jusqu'à 15 cm
## dans le câble à un bout de la batterie amont du Panoramic, 15 cm au-dessus de l'autre côté (banc_batteries, 19/12/2026).
func _d_calage(py: Node3D, d: float, z: float, montee: bool) -> float:
	var th: float = py.rotation.y
	if th == 0.0 or not (py is PyloneRemontee):
		return d - z
	return d - z * cos(th) + (py as PyloneRemontee)._x_brin(montee) * sin(th)


## Écart latéral du câble à l'axe de la tête du brin (repère du pylône), au point `z` de la tête : ligne coudée.
func _lat_cable(py: PyloneRemontee, d: float, montee: bool) -> Callable:
	var inv: Transform3D = py.transform.affine_inverse()
	var xt: float = py._x_brin(montee)
	return func(z: float) -> float:
		return (inv * _point_brin(_d_calage(py, d, z, montee), montee)).x - xt


## Demi-écartement du câble à `dz` m du nez, en gare : de la voie de ligne
## au diamètre de la poulie (les galets de déviation suivent la même courbe).
func _x_rentre(dz: float, aval: bool) -> float:
	# le câble arrive droit (voie de ligne), s'enroule sur les galets de
	# déviation (côté INTÉRIEUR : convexe), file en ligne droite et arrive
	# tangent à la poulie (convexe aussi) — la tangente commune aux deux
	# cercles (retour d'utilisateur, 23/10/2026 : la courbe en S faisait le câble
	# concave contre des galets du mauvais côté)
	if fixe():
		return voie * 0.5
	if not roues_fixes(aval).is_empty() and rayon_poulie(aval) >= voie * 0.5 - 0.01:
		return voie * 0.5
	var t: Array = _tangente_deviation(aval)
	var R: float = voie * 0.5
	var cA: Vector2 = t[0]
	var TA: Vector2 = t[2]
	var TB: Vector2 = t[3]
	if dz <= cA.x:
		return R
	if dz <= TA.x:
		return cA.y + sqrt(maxf(R_DEVIATION * R_DEVIATION - (dz - cA.x) * (dz - cA.x), 0.0))
	if dz <= TB.x:
		return lerpf(TA.y, TB.y, (dz - TA.x) / maxf(TB.x - TA.x, 1e-4))
	var Rp: float = rayon_poulie(aval)
	return sqrt(maxf(Rp * Rp - (dz - t[1].x) * (dz - t[1].x), 0.0))


## Rayon de l'enroulement du câble sur la batterie de galets de déviation.
const R_DEVIATION: float = 1.5


## Géométrie de la déviation en gare, dans le plan (u = distance au nez,
## w = demi-écartement) : [centre A des galets, centre B de la poulie,
## point de départ TA sur A, point d'arrivée TB sur B] — tangente
## extérieure commune aux deux cercles, tous deux côté intérieur du câble.
func _tangente_deviation(aval: bool) -> Array:
	var R: float = voie * 0.5
	var Rp: float = rayon_poulie(aval)
	var cA: Vector2 = Vector2(Z_DEVIATION, R - R_DEVIATION)
	var cB: Vector2 = Vector2(l_gare - (trainage.avance_roue(aval) if trainage != null else 0.0), 0.0)
	var d: Vector2 = cB - cA
	var D: float = d.length()
	var dn: Vector2 = d / D
	var perp: Vector2 = Vector2(-dn.y, dn.x)
	if perp.y < 0.0:
		perp = -perp
	var cphi: float = clampf((R_DEVIATION - Rp) / D, -1.0, 1.0)
	var n: Vector2 = dn * cphi + perp * sqrt(1.0 - cphi * cphi)
	return [cA, cB, cA + n * R_DEVIATION, cB + n * Rp]


## Funitel : deux tracteurs par voie, la cabine au milieu. Toute la boucle décalée de ±e/2 en travers : en ligne, les
## deux câbles de chaque voie ; en gare, deux poulies côte à côte de même rayon, décalées de e — l'extérieur d'une voie
## y devient l'intérieur de l'autre (retour d'utilisateur du 11/12/2026, qui l'a décrit ainsi). La seconde poulie est
## un peu plus bas, pour que les deux câbles ne se coupent pas derrière les poulies. Monocâble : la boucle seule.
const DY_POULIE_FUNITEL: float = 0.70


func funitel() -> bool:
	return famille == "cabine_funitel"


## Poulies du funitel DERRIÈRE la boucle des cabines (retour d'essai du 14/12/2026 : « les roues de demi-tour, il faut
## les mettre derrière le demi-tour des cabines, avec le câble qui passe au-dessus des chariots ») — comme aux funitels
## débrayables réels (Péclet, Grand Fond, Funitel 3 Vallées), où les câbles lâchés par les pinces filent au-dessus de
## la boucle vers les poulies du fond de la gare, sans jamais croiser la trajectoire des cabines. Le câble se relève de
## Y_HAUT_FUNITEL dès que les pinces l'ont lâché (L_OUVERTURE), sur L_LEVE_FUNITEL ; il passe au-dessus des pinces
## (dessus à ~0,45 m), des poutres des lanceurs (dessus à 0,91 m) et sous le carénage (Y_CAPOT = 1,25 m). Derrière la
## boucle (JEU_POULIE_FUNITEL au-delà des pinces extérieures), sur L_DESCENTE_FUNITEL, il rentre au rayon de la poulie
## et la seconde descend de DY_POULIE_FUNITEL. Cotes ESTIMÉES (pas de plan des gares réelles).
const Y_HAUT_FUNITEL: float = 1.05


## Relevé du câble en gare : 0 au va-et-vient (les pinces gardent le câble, les cabines ne contournent pas).
func _haut_funitel() -> float:
	return 0.0 if navette() else Y_HAUT_FUNITEL


const JEU_POULIE_FUNITEL: float = 0.6
const L_DESCENTE_FUNITEL: float = 3.0


## Du centre du demi-tour des cabines au début de la descente du câble (funitel) : pinces extérieures, plus le jeu.
func _fin_tour_funitel() -> float:
	return maxf(rayon_tour(true), rayon_tour(false)) + e_funitel() * 0.5 + JEU_POULIE_FUNITEL


## Recul de l'axe des poulies derrière le centre du demi-tour des cabines (0 hors funitel).
func recul_poulie(aval: bool) -> float:
	if not funitel():
		return 0.0
	return _fin_tour_funitel() + L_DESCENTE_FUNITEL + rayon_poulie(aval)


## Axe de la poulie de demi-tour (z, repère de la ligne).
func z_poulie(aval: bool) -> float:
	return (l_gare + recul_poulie(true)) if aval else (-longueur_h() - l_gare - recul_poulie(false))


## Suspente du lanceur sur le passage d'un câble relevé du funitel (à moins de 0,6 m, à plat) : on ne la pose pas.
func _sous_cable_funitel(p: Vector3, aval: bool) -> bool:
	if not funitel() or Renvoi.voulu(self):
		return false
	var L: float = longueur_h()
	var znez: float = 0.0 if aval else -L
	var sg: float = 1.0 if aval else -1.0
	var dedans: float = (p.z - znez) * sg
	if dedans < L_OUVERTURE:
		return false
	for sx in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			if absf(p.x - (sx * voie * 0.5 + k * e_funitel() * 0.5)) < 0.6:
				return true
	return false


## Télécabine pulsée bicâble (Panoramic) : un porteur lisse par voie, au-dessus du tracteur, du nez d'une gare à
## l'autre ; les cabines y roulent par un chariot à deux galets (chariot_pulse). Écart porteur-tracteur ESTIMÉ
## (aucune cote publiée) ; le porteur prend la flèche du tracteur (même nuanceur, mêmes charges) et reste parallèle.
const DY_PORTEUR_PULSE: float = 0.55
const R_PORTEUR_PULSE: float = 0.024           # rayon du câble porteur (le rail des gares arrive à la hauteur de son dessus)
var _pyl: Array = []            # [PyloneRemontee, d]
static var PNEUS_JUSQUA: float = 45.0 if OS.has_feature("web") else 90.0
