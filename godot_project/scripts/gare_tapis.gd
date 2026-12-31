extends RefCounted
## Gares de télécabine débrayable d'avant les convoyeurs à pneus (Perdrix 1974 ; réglage de ligne « trainage ») : en ligne
## droite, une bande de caoutchouc sans fin entraîne la cabine par le dessous de sa caisse ; dans le contour, elle roule par gravité sur un second
## rail par ses deux ergots, un pneu la reprend ; le ralentisseur est une rampe qui monte, doublée d'une chaîne
## anti-retour ; le lanceur est la même rampe qui descend — sa chaîne n'a jamais servi, elle ne tourne pas.
##   {"convoyage": 0.6, "contour": 1.0, "bas_lanceur": 2.9 (m/s, mesurés : fiche et texte d'époque),
##    "aval" / "amont": {"montee": [longueurs des tapis, du nez vers le fond], "descente": [...], "massif": "moteur" | "contrepoids"}}
## Hauteur de la rampe : celle que la gravité demande de « convoyage » à « bas_lanceur », sans frottement (calculée).
## Tapis : bandes lisses posées sur des galets blancs montés sur ressorts, qui les plaquent sous la caisse. Un tronçon à deux
## bandes écartées, puis un tronçon à une seule, dans l'axe, qui s'engage entre les deux autres ; à la jonction son tambour
## est plus bas que le reste (témoignage d'un habitué, photo de l'arrivée en haut ; seconde photo : une seule file au bout du
## côté départ). À vide une bande est plus haute de COURSE ; la cabine enfonce les galets, ils remontent derrière.
## Course, effort, forme des ressorts, arbre du tambour central, et tronçons doubles ou simples de la gare du bas : ESTIMÉS.
## Longueurs d'après les plans d'époque, l'écart des deux voies pour échelle ; autres cotes ESTIMÉES sur photos.

const CabineModerne: GDScript = preload("res://scripts/cabine_moderne.gd")
const G: float = 9.81
const X_PLAT: float = 1.5              # m de plat au nez : la crémaillère y ouvre ou ferme les pinces
const X_RAMPE: float = 10.0            # haut de la rampe, compté du nez
const X_TAPIS: float = 10.6            # début des tapis
const CROISEMENT: float = 0.45         # m, entre les tambours de deux tronçons engagés l'un dans l'autre (photo : un pas de galet)
const ECART: float = 0.115             # m, de l'axe à chacune des deux bandes d'un tronçon double : juste la place de celle du milieu (ESTIMÉ)
const X_CHASSIS: float = ECART + 0.065         # m, longerons du châssis, bas, d'un seul trait sous tous les tronçons (photo)
const Y_CHASSIS: float = 0.25          # m, leur dessus sous le dessous des caisses
const PAS: float = 0.45                # pas des galets, mesuré sur la photo à 7 cm près (la caisse pour échelle)
const R_TAMBOUR: float = 0.11
const EP_BANDE: float = 0.010
const DEMI_BANDE: float = 0.035        # bande de 7 cm, mesurée à 1,5 cm près sur deux photos redressées (la caisse pour échelle)
const R_GALET: float = 0.045           # photo : diamètre d'un cinquième du pas
const COURSE: float = 0.030            # m, bande à vide au-dessus du dessous des caisses (ESTIMÉE)
const CREUX: float = 0.005             # m, la bande pend un peu entre deux galets quand rien ne la charge
const ENTREE: float = 0.52             # m, montée du tambour (plus bas que la caisse) aux galets : la caisse entre sans choc
const SOUS_TAMBOUR: float = 0.012
const SOUS_MILIEU: float = 0.045       # m, tambour de la bande du milieu à la jonction, plus bas que les autres (photo)
const ENTREE_MILIEU: float = 0.85
const RACCORD: float = 0.45            # m, la bande quitte la caisse et retrouve sa hauteur libre
const DEMI_FOND: float = 0.58          # Cabine1974 : demi-longueur du plat sous la caisse
## Ressorts d'un rang de galets (un, ou deux côte à côte) : 200 N pour la course entière. Deux ou trois rangs sous la caisse : 0,5 kN, un septième d'une cabine
## vide (400 kg) ; le reste pend au rail. Frottement du caoutchouc (0,5) : 0,25 kN, une fois et demie ce que demande une cabine pleine.
## Un galet de 2 kg sur ce ressort répond en 20 ms (1 cm de marche) : il suit la caisse, son enfoncement est géométrique.
const RAIDEUR: float = 200.0 / COURSE
const DESSOUS_CAISSE: float = 0.10 + 2.17        # sous le bas de la suspente (Cabine1974 : repère de la caisse, bas du profil)
const X_RAIL: float = 0.22             # galets de la pince (Cabine1974.pince)
const X_ERGOT: float = 0.43            # ergots : second rail, dans le contour
## Tapis et quais au-dessus du béton de la halle (photo : les blocs dépassent de leurs longerons, le caoutchouc du quai
## affleure le tapis, le reste du sol est plus bas) ; hauteur ESTIMÉE, sous le pas que le skieur franchit.
const RELEVE: float = 0.32
const L_RAMPE_QUAI: float = 1.9        # m, plan incliné à chaque bout d'un quai
const X_QUAI: float = 1.10             # m, bord du quai compté de l'axe des cabines (photo de la gare du haut)
const FIN_QUAI: float = 2.0            # m : le quai s'arrête avant l'axe de la poulie, la porte de la halle est derrière
const T_CHAINE: float = 8.0            # s de marche de la chaîne après chaque débrayage (texte d'époque)

var lg: LigneRemontee
var v_tapis: float = 0.6
var v_contour: float = 1.0
var v_bas: float = 2.9
var rampe: float = 0.4
var _rubans: Array = []                # [MultiMeshInstance3D, repère, longueur, pas, rayon, n, d, aval, "chaine" | "lanceur"]
var _bandes: Array = []                # [bandes, galets, repère, longueur, pas, s du premier tambour, avance, aval, caisses, matières (2), tambours, files]
var _t_chaine: Array = [0.0, 0.0]      # [aval, amont]


func _init(l: LigneRemontee, f: Dictionary) -> void:
	lg = l
	v_tapis = f.get("convoyage", 0.6)
	v_contour = f.get("contour", 1.0)
	v_bas = f.get("bas_lanceur", 2.9)
	rampe = (v_bas * v_bas - v_tapis * v_tapis) / (2.0 * G)


func fiche(aval: bool) -> Dictionary:
	return (lg.reglage("trainage", {}) as Dictionary).get("aval" if aval else "amont", {})


# --- marche -------------------------------------------------------------------------------------------------------

## Hauteur du rail au-dessus du câble, à u mètres du nez.
func hauteur(u: float) -> float:
	return rampe * smoothstep(X_PLAT, X_RAMPE, u)


func pente(u: float) -> float:
	var t: float = clampf((u - X_PLAT) / (X_RAMPE - X_PLAT), 0.0, 1.0)
	return rampe * 6.0 * t * (1.0 - t) / (X_RAMPE - X_PLAT)


## Vitesse à l'abscisse x d'une gare de longueur l. À l'arrivée, l'élan se perd dans la montée (v² = V² − 2 g h) ; s'il ne
## suffit pas, la chaîne finit la rampe à la vitesse des tapis. Au départ, la descente rend « bas_lanceur », puis le
## petit câble du bout du lanceur met la cabine à la vitesse du câble.
func vitesse(x: float, l: float, V: float) -> float:
	var u: float = minf(x, l - x)
	if u >= X_RAMPE:
		if u > lg.l_gare:
			return lerpf(v_tapis, v_contour, smoothstep(lg.l_gare, lg.l_gare + 1.2, u))
		if x < l * 0.5:
			var v_haut: float = sqrt(maxf(V * V - 2.0 * G * rampe, v_tapis * v_tapis))
			return lerpf(v_haut, v_tapis, smoothstep(X_RAMPE, X_TAPIS + 2.0, u))
		return v_tapis
	if x < l * 0.5:
		return sqrt(maxf(V * V - 2.0 * G * hauteur(u), v_tapis * v_tapis))
	var v: float = sqrt(v_tapis * v_tapis + 2.0 * G * (rampe - hauteur(u)))
	return lerpf(V, v, smoothstep(0.0, X_PLAT, u))


func sur_tapis(x: float, l: float) -> bool:
	var u: float = minf(x, l - x)
	return u >= X_TAPIS and u <= lg.l_gare


# --- quais --------------------------------------------------------------------------------------------------------

## Dessus du quai au-dessus du sol de la gare : 12 cm au-dessus du dessous des cabines, comme les autres quais bas.
func y_quai() -> float:
	return lg.h_rail_gare() - (float(VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), lg.famille, lg.places_tc())) + 2.35) + 0.20


func _bouts_quai() -> PackedFloat64Array:
	var a: float = X_TAPIS - 1.0
	var b: float = lg.l_gare - FIN_QUAI
	return PackedFloat64Array([a - L_RAMPE_QUAI, a, b, b + L_RAMPE_QUAI])


func _bords_quai(aval: bool) -> Vector2:
	var x0: float = lg.voie * 0.5 + X_QUAI
	return Vector2(x0, maxf(float(GareFunitel.cotes(lg, aval)["W"]) - 0.06, x0 + 1.5))


## Hauteur du quai en un point (repère de la ligne), au-dessus de la hauteur où marchent les gens ; 0 hors des quais.
func hauteur_quai(aval: bool, p: Vector3) -> float:
	var x: Vector2 = _bords_quai(aval)
	var d: float = p.z if aval else -lg.longueur_h() - p.z
	var q: PackedFloat64Array = _bouts_quai()
	if absf(p.x) < x.x - 0.02 or absf(p.x) > x.y + 0.1 or d <= q[0] or d >= q[3]:
		return 0.0
	return (y_quai() - 0.05) * clampf(minf((d - q[0]) / (q[1] - q[0]), (q[3] - d) / (q[3] - q[2])), 0.0, 1.0)


## Un quai le long de chaque voie droite (plans d'époque), un plan incliné à chaque bout, cornière d'acier au bord.
func quais(g: Node3D, aval: bool, dessus: Material) -> void:
	var x: Vector2 = _bords_quai(aval)
	var q: PackedFloat64Array = _bouts_quai()
	var y: float = y_quai()
	var h: Array = [0.03, y, y, 0.03]
	var sol: SurfaceTool = SurfaceTool.new()
	var bord: SurfaceTool = SurfaceTool.new()
	sol.begin(Mesh.PRIMITIVE_TRIANGLES)
	bord.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces: PackedVector3Array = PackedVector3Array()
	var L: float = lg.longueur_h()
	for sx in [-1.0, 1.0]:
		var pt: Callable = func(xa: float, k: int, dy: float) -> Vector3: return Vector3(sx * xa, dy, q[k] if aval else -L - q[k])
		for k in range(3):
			for z in [[sol, x.x + 0.03, x.y], [bord, x.x, x.x + 0.03]]:
				_quad(z[0], pt.call(z[1], k, h[k]), pt.call(z[1], k + 1, h[k + 1]), pt.call(z[2], k + 1, h[k + 1]), pt.call(z[2], k, h[k]), Vector3.UP)
			_quad(bord, pt.call(x.x, k, -0.02), pt.call(x.x, k + 1, -0.02), pt.call(x.x, k + 1, h[k + 1]), pt.call(x.x, k, h[k]), Vector3(-sx, 0, 0))
			for t in [[[x.x, k, h[k]], [x.x, k + 1, h[k + 1]], [x.y, k + 1, h[k + 1]]], [[x.x, k, h[k]], [x.y, k + 1, h[k + 1]], [x.y, k, h[k]]],
					[[x.x, k, 0.0], [x.x, k + 1, 0.0], [x.x, k + 1, h[k + 1]]], [[x.x, k, 0.0], [x.x, k + 1, h[k + 1]], [x.x, k, h[k]]]]:
				for v in t:
					faces.append(pt.call(v[0], v[1], v[2]))
	for z in [["Quai", sol, dessus], ["NezQuai", bord, RemonteeKit.mat("caoutchouc")]]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = z[0]
		mi.mesh = MeshMerge.valider(z[1])
		mi.material_override = z[2]
		g.add_child(mi)
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsQuai"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cc: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	cc.set_faces(faces)
	cc.backface_collision = true
	cs.shape = cc
	corps.add_child(cs)
	g.add_child(corps)


## Masse pleine entre les deux voies (machine, ou massif des contrepoids) : [taille, centre], repère de la ligne.
func massif(aval: bool) -> Array:
	var ax: Array = _axe(aval)
	var h: float = lg.H_CABLE_GARE
	if String(fiche(aval).get("massif", "")) == "moteur":
		var l: float = 1.32 * lg.voie
		return [Vector3(0.41 * lg.voie, h, l), (ax[0] as Vector3) + (ax[1] as Vector3) * l * 0.5 + Vector3(0, h * 0.5, 0)]
	var sx: float = signf(lg._x_brin(true))
	return [Vector3(3.15, h - 1.5, BOUT_MASSIF - 2.8), (ax[0] as Vector3) - (ax[1] as Vector3) * (BOUT_MASSIF + 2.8) * 0.5 + Vector3(sx * 0.175, (h - 1.5) * 0.5, 0)]


## Ce que le joueur ne traverse pas, en plus de la masse du milieu : tapis entre leurs longerons, pupitre, armoires,
## poteaux. [taille, centre], repère de la ligne.
func obstacles(aval: bool) -> Array:
	var o: Array = []
	var y0: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var sg: float = 1.0 if aval else -1.0
	var h: float = lg.h_rail_gare() - float(VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), lg.famille, lg.places_tc())) - DESSOUS_CAISSE - 0.03
	for arrivee in [true, false]:
		var p: Vector3 = _lieu(aval, arrivee, X_TAPIS)[0]
		o.append([Vector3(0.95, h, lg.l_gare - X_TAPIS), Vector3(p.x, y0 + h * 0.5, p.z + sg * (lg.l_gare - X_TAPIS) * 0.5)])
	var f: Dictionary = fiche(aval)
	if f.has("pupitre"):
		var a: Array = _lieu(aval, false, f["pupitre"][0])
		var c: Vector3 = (a[0] as Vector3) + (a[1] as Vector3) * float(f["pupitre"][1])
		o.append([Vector3(0.9, 1.3, 1.8), Vector3(c.x, y0 + 0.65, c.z)])
		if aval:
			o.append([Vector3(0.45, 2.1, 2.2), Vector3(signf(lg._x_brin(true)) * 7.18, y0 + 1.05, 2.1)])
	return o


# --- dessin -------------------------------------------------------------------------------------------------------

func construire() -> void:
	_rubans.clear()
	_bandes.clear()
	for aval in [true, false]:
		var n: Node3D = Node3D.new()
		n.name = "Trainage" + ("Aval" if aval else "Amont")
		lg._enfant(n)
		_rails(n, aval)
		for arrivee in [true, false]:
			_tapis(n, aval, arrivee)
			_rampe(n, aval, arrivee)
			_cremailleres(n, aval, arrivee)
		_pneu(n, aval)
		if String(fiche(aval).get("massif", "")) == "moteur":
			_motrice(n, aval)
		elif fiche(aval).has("massif"):
			_contrepoids(n, aval)
		var f: Dictionary = fiche(aval)
		if f.has("pupitre"):
			_pupitre(n, aval, f["pupitre"])
		if f.has("panneau"):
			_panneau(n, aval, f["panneau"])
		if not aval and String(GareFunitel.fiche(lg, false).get("interieur", "")) == "beton_1974":
			_panneaux_arrivee(n)
		if f.has("barre"):
			_barre(n, aval, f["barre"])
		if f.has("galets"):
			_galets(n, aval, f["galets"])
		if f.has("poteaux"):
			_poteaux(n, aval, f["poteaux"])
		if aval and f.has("pupitre"):
			_armoires(n)
			_signaletique(n)
			GareGarage.nervures(n, Vector3(0, lg.terrain(0.0) + maxf(6.1, lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.7), 0), 7.5, 0.3, 31.4)
		if not aval:                                 # (néons : photos de la gare du haut ; nombre et places ESTIMÉS)
			for sx in [-1.0, 1.0]:
				for u in [7.0, 12.0, 17.0, 22.0]:
					GareGarage.neon(n, _axe(aval)[0] * Vector3(1, 1, 0) + Vector3(sx * 4.7, lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.02, -lg.longueur_h() - u))
		var garder: Array = []
		for r in _rubans:
			if bool(r[7]) == aval:
				garder.append(r[0])
		for r in _bandes:
			if bool(r[7]) == aval:
				garder.append_array([r[0], r[1]])
		MeshMerge.merge(n, garder, "Trainage")


## Point du chemin des cabines à u mètres du nez, d'un côté ou de l'autre : [point, dehors, marche].
func _lieu(aval: bool, arrivee: bool, u: float) -> Array:
	var s: float = lg.s_gare(aval, u if arrivee else lg.longueur_zone(aval) - u)
	var t: Vector3 = (lg.point(s + 0.2)[0] as Vector3) - (lg.point(s - 0.2)[0] as Vector3)
	return [lg.point(s)[0], lg._dehors(s), t.normalized()]


func _rails(n: Node3D, aval: bool) -> void:
	const M: String = "jaune_rail_use"
	var s0: float = lg.s_gare(aval, 0.0)
	var l: float = lg.longueur_zone(aval)
	# rail des galets, en ligne droite ; rail des ergots, plus bas et plus dehors, dans le contour
	for z in [[0.4, lg.l_gare + 0.9, X_RAIL, -0.095, 0.10, 0.16], [l - lg.l_gare - 0.9, l - 0.4, X_RAIL, -0.095, 0.10, 0.16],
			[lg.l_gare - 0.9, l - lg.l_gare + 0.9, X_ERGOT, -0.20, 0.08, 0.14]]:
		var x: float = z[0]
		while x < float(z[1]) - 0.05:
			var x1: float = minf(x + 0.45, z[1])
			var d0: Vector3 = lg._dehors(s0 + x)
			var d1: Vector3 = lg._dehors(s0 + x1)
			RemonteeKit.poutre(n, (lg.point(s0 + x)[0] as Vector3) + d0 * float(z[2]) + Vector3(0, z[3], 0),
				(lg.point(s0 + x1)[0] as Vector3) + d1 * float(z[2]) + Vector3(0, z[3], 0), z[4], z[5], M)
			x = x1
	# suspentes en équerre : du rail vers le dehors, puis à la poutre du plafond ; écharpe une fois sur deux
	var y_haut: float = lg.terrain(0.0 if aval else lg.longueur_h()) + lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.12
	var k: int = 0
	var xs: float = 1.2
	while xs < l - 1.0:
		var o: Vector3 = lg._dehors(s0 + xs)
		var p: Vector3 = (lg.point(s0 + xs)[0] as Vector3) + o * (X_RAIL + 0.02) + Vector3(0, -0.12, 0)
		var q: Vector3 = p + o * 0.44
		var h: Vector3 = Vector3(q.x, y_haut, q.z)
		RemonteeKit.poutre(n, p, q, 0.10, 0.12, M)
		RemonteeKit.poutre(n, q - Vector3(0, 0.06, 0), h, 0.12, 0.12, M, o)
		if k % 2 == 0:
			RemonteeKit.poutre(n, h - Vector3(0, 0.10, 0), Vector3(p.x, y_haut, p.z) - o * 0.55 + Vector3(0, -0.02, 0), 0.10, 0.10, M)
		k += 1
		xs += 2.4
	# poutre de tête, au-dessus du dehors de la voie
	xs = 1.2
	while xs < l - 1.3:
		var xe: float = minf(xs + 0.8, l - 1.2)
		var a: Vector3 = (lg.point(s0 + xs)[0] as Vector3) + lg._dehors(s0 + xs) * (X_RAIL + 0.46)
		var b: Vector3 = (lg.point(s0 + xe)[0] as Vector3) + lg._dehors(s0 + xe) * (X_RAIL + 0.46)
		RemonteeKit.poutre(n, Vector3(a.x, y_haut, a.z), Vector3(b.x, y_haut, b.z), 0.14, 0.20, M)
		xs = xe


## Prisme en travers de la voie : profil (z, y) fermé, de x0 à x1.
static func _prisme(st: SurfaceTool, prof: PackedVector2Array, x0: float, x1: float) -> void:
	var c: int = prof.size()
	for i in range(c):
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[(i + 1) % c]
		var nr: Vector3 = Vector3(0, -(b.x - a.x), b.y - a.y).normalized()       # (profil décrit dans le sens z → y)
		_quad(st, Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x), nr)
	for x in [x0, x1]:
		var sx: Vector3 = Vector3(signf(x - (x0 + x1) * 0.5), 0, 0)
		for i in range(1, c - 1):
			_tri(st, Vector3(x, prof[0].y, prof[0].x), Vector3(x, prof[i].y, prof[i].x), Vector3(x, prof[i + 1].y, prof[i + 1].x), sx)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, nr: Vector3) -> void:
	for v in ([a, c, b] if (b - a).cross(c - a).dot(nr) > 0.0 else [a, b, c]):
		st.set_normal(nr)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nr: Vector3) -> void:
	_tri(st, a, b, c, nr)
	_tri(st, a, c, d, nr)


static var _crochet: ArrayMesh = null
static var _galet: ArrayMesh = null


## Hauteur de la bande à z mètres du premier tambour, 0 = dessous des caisses ; `caisses` : milieux des caisses posées.
## Même calcul dans CODE_HAUTEUR, pour le dessin.
## `sous` : profondeur du premier et du dernier tambour.
static func hauteur_bande(z: float, l: float, pas: float, caisses: Vector4, sous: Vector2) -> float:
	var h: float = hauteur_libre(z, l, pas, sous)
	for k in range(4):
		h = minf(h, COURSE * smoothstep(DEMI_FOND, DEMI_FOND + RACCORD, absf(z - caisses[k])))
	return h


static func hauteur_libre(z: float, l: float, pas: float, sous: Vector2) -> float:
	var s: float = sous.x if z < l * 0.5 else sous.y
	var e: float = smoothstep(0.0, ENTREE_MILIEU if s > SOUS_TAMBOUR + 0.001 else ENTREE, minf(z, l - z))
	return lerpf(-s, COURSE, e) - CREUX * e * (0.5 - 0.5 * cos(TAU * (z - PAS) / pas))


const CODE_HAUTEUR: String = """
uniform vec4 caisses = vec4(-1000.0);
uniform float l = 4.0;
uniform float pas = 0.36;
uniform float avance = 0.0;
uniform vec2 sous = vec2(0.012);
float libre(float z) {
	float s = z < l * 0.5 ? sous.x : sous.y;
	float e = smoothstep(0.0, s > %f ? %f : %f, min(z, l - z));
	return mix(-s, %f, e) - %f * e * (0.5 - 0.5 * cos(6.2831853 * (z - %f) / pas));
}
float bande(float z) {
	float h = libre(z);
	for (int k = 0; k < 4; k++) {
		h = min(h, %f * smoothstep(%f, %f, abs(z - caisses[k])));
	}
	return h;
}
"""
## Bande : le brin du dessus suit les galets ; usure et joint avancent avec elle. UV : long de la bande, travers ;
## COLOR.r : 1 sur le brin du dessus.
const CODE_BANDE: String = """
varying vec2 lieu;
varying float dessus;
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 n = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)),
		dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + vec2(1.0, 1.0), vec2(12.99, 78.23)))) * 437.585);
	return mix(mix(n.x, n.y, f.x), mix(n.z, n.w, f.x), f.y);
}
void vertex() {
	float h = bande(VERTEX.z);
	float p = (bande(VERTEX.z + 0.02) - bande(VERTEX.z - 0.02)) / 0.04;
	VERTEX.y += h * COLOR.r;
	NORMAL = normalize(NORMAL - vec3(0.0, 0.0, p) * COLOR.r * NORMAL.y);
	lieu = UV;
	dessus = COLOR.g;
}
void fragment() {
	float tour = 2.0 * l + %f;
	float s = mod(lieu.x - avance, tour);
	float x = lieu.y;
	float usure = grain(vec2(s * 1.7, x * 9.0)) * 0.6 + grain(vec2(s * 9.0, x * 40.0)) * 0.4;
	float fil = grain(vec2(s * 0.8, x * 160.0));
	vec3 c = mix(vec3(0.030), vec3(0.085, 0.082, 0.078), usure * 0.75 + fil * 0.25);
	float joint = abs(s - 1.0 - x * 0.35);
	c = mix(c, vec3(0.012), (1.0 - smoothstep(0.004, 0.009, joint)) * dessus);
	c = mix(c, c * 1.5, (1.0 - smoothstep(0.05, 0.07, joint)) * 0.5 * dessus);
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.85, usure);
	SPECULAR = 0.35;
}
"""
## Galets et supports : UV.x, part de l'enfoncement suivie (1 support, 0 bâti, entre les deux le ressort) ; UV.y : 1, tourne.
const CODE_GALET: String = """
varying vec3 teinte;
void vertex() {
	float z = INSTANCE_CUSTOM.x;
	if (UV.y > 0.5) {
		float a = avance / %f;
		mat2 m = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.yz = m * VERTEX.yz;
		NORMAL.yz = m * NORMAL.yz;
	}
	VERTEX.y += bande(z) * UV.x;
	teinte = COLOR.rgb;
}
void fragment() {
	ALBEDO = teinte;
	ROUGHNESS = 0.55;
}
"""


static func _matiere(code: String) -> ShaderMaterial:
	return FilPrincipal.demander(func() -> ShaderMaterial:
		if not _nuanceurs.has(code):
			var n: Shader = Shader.new()
			n.code = code
			_nuanceurs[code] = n
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = _nuanceurs[code]
		return m) as ShaderMaterial


static var _nuanceurs: Dictionary = {}


static func _code(galet: bool) -> String:
	var h: String = CODE_HAUTEUR % [SOUS_TAMBOUR + 0.001, ENTREE_MILIEU, ENTREE, COURSE, CREUX, PAS, COURSE, DEMI_FOND, DEMI_FOND + RACCORD]
	if galet:
		return "shader_type spatial;\nrender_mode cull_disabled;\n" + h + CODE_GALET % (R_GALET)
	return "shader_type spatial;\n" + h + CODE_BANDE % (TAU * R_TAMBOUR)


## Bandes sans fin de longueur l entre deux tambours, une par écart à l'axe `xs` ; le brin du dessus à la hauteur 0, celle
## du dessous des caisses, le nuanceur le déplace.
static func _maillage_bande(l: float, xs: Array, sous: Vector2) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []                          # [z, y, normale (z, y), long de la bande, suit les galets]
	var n: int = int(ceil(l / 0.06))
	for k in range(n + 1):
		pts.append([l * k / n, 0.0, Vector2(0, 1), l * k / n, 1.0])
	for k in range(1, 9):
		var a: float = PI * k / 8.0
		pts.append([l + sin(a) * R_TAMBOUR, -sous.y - R_TAMBOUR * (1.0 - cos(a)), Vector2(sin(a), cos(a)), l + a * R_TAMBOUR, 0.0])
	for k in range(9):
		var a: float = PI * k / 8.0
		pts.append([-sin(a) * R_TAMBOUR, -sous.x - R_TAMBOUR * (1.0 + cos(a)), Vector2(-sin(a), -cos(a)), 2.0 * l + (PI + a) * R_TAMBOUR, 0.0])
	for x0 in xs:
		for k in range(pts.size() - 1):
			var a: Array = pts[k]
			var b: Array = pts[k + 1]
			for f in [1.0, 0.0, 2.0, 3.0]:           # dehors, dedans, deux chants
				var q: Array = []
				for e in [[a, 0], [b, 0], [b, 1], [a, 1]]:
					var c: Array = e[0]
					var nr: Vector2 = c[2]
					var x: float = DEMI_BANDE * (1.0 if int(e[1]) == 0 else -1.0)
					var ep: float = 0.0 if f == 1.0 else EP_BANDE
					if f >= 2.0:
						x = DEMI_BANDE * (1.0 if f == 2.0 else -1.0)
						ep = 0.0 if int(e[1]) == 0 else EP_BANDE
					var nn: Vector3 = Vector3(0, nr.y, nr.x) * (1.0 if f == 1.0 else -1.0) if f < 2.0 else Vector3(signf(x), 0, 0)
					q.append([Vector3(float(x0) + x, float(c[1]) - nr.y * ep, float(c[0]) - nr.x * ep), nn, Vector2(c[3], x), Color(c[4], 1.0 if f == 1.0 else 0.0, 0)])
				var g: Vector3 = ((q[1][0] as Vector3) - (q[0][0] as Vector3)).cross((q[2][0] as Vector3) - (q[0][0] as Vector3))
				for i in ([0, 2, 1, 0, 3, 2] if g.dot(q[0][1]) > 0.0 else [0, 1, 2, 0, 2, 3]):
					st.set_color(q[i][3])
					st.set_normal(q[i][1])
					st.set_uv(q[i][2])
					st.add_vertex(q[i][0])
	st.index()
	return st.commit()


## Un galet et son support, axe du galet à l'origine : rouleau blanc à peine plus large que la bande, deux flasques verts en
## équerre, pointe en bas (photos), ressort à boudin dessous. Les couleurs sont dans les sommets.
static func _maillage_galet() -> ArrayMesh:
	if _galet != null:
		return _galet
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blanc: Color = Color(0.80, 0.80, 0.77)
	var vert: Color = Color(0.42, 0.50, 0.43)
	var acier: Color = Color(0.36, 0.36, 0.37)
	var x1: float = DEMI_BANDE + 0.008
	_rouleau(st, R_GALET, -x1, x1, 12, blanc.srgb_to_linear(), Vector2(1, 1))
	_rouleau(st, 0.010, -x1 - 0.018, x1 + 0.018, 6, acier.srgb_to_linear(), Vector2(1, 0))
	st.set_color(vert.srgb_to_linear())
	st.set_uv(Vector2(1, 0))
	for sx in [-1.0, 1.0]:
		var xa: float = sx * (x1 + 0.008)
		_prisme(st, PackedVector2Array([Vector2(-0.035, -0.20), Vector2(0.0, -0.20), Vector2(0.19, 0.005), Vector2(0.17, 0.018), Vector2(-0.035, 0.018)]), minf(xa, xa + sx * 0.006), maxf(xa, xa + sx * 0.006))
	_prisme(st, PackedVector2Array([Vector2(-0.030, -0.12), Vector2(0.0, -0.12), Vector2(0.0, -0.105), Vector2(-0.030, -0.105)]), -x1 - 0.01, x1 + 0.01)
	# ressorts : cinq spires entre la traverse et le bâti, de part et d'autre du brin de retour
	st.set_color(acier.srgb_to_linear())
	var y1: float = -0.12
	var y2: float = -0.235
	var np: int = 30
	for sx in [-1.0, 1.0]:
		for k in range(np):
			var q: Array = []
			for e in [0, 1]:
				var u: float = float(k + e) / np
				var a: float = u * TAU * 5.0
				q.append([Vector3(sx * (DEMI_BANDE + 0.015) + cos(a) * 0.011, lerpf(y1, y2, u), -0.015 + sin(a) * 0.011), 1.0 - u, Vector3(cos(a), 0, sin(a))])
			for i in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]:
				var c: Array = q[i[0]]
				st.set_uv(Vector2(c[1], 0))
				st.set_normal(c[2])
				st.add_vertex((c[0] as Vector3) + Vector3(0, 0.003 * i[1], 0))
	_galet = st.commit()
	return _galet


static func _rouleau(st: SurfaceTool, r: float, x0: float, x1: float, n: int, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_uv(uv)
	for k in range(n):
		var a: Vector3 = Vector3(0, cos(TAU * k / n), sin(TAU * k / n))
		var b: Vector3 = Vector3(0, cos(TAU * (k + 1) / n), sin(TAU * (k + 1) / n))
		var x: Vector3 = Vector3(x0, 0, 0)
		var y: Vector3 = Vector3(x1, 0, 0)
		_quad(st, x + a * r, y + a * r, y + b * r, x + b * r, (a + b).normalized())
		_tri(st, x, x + a * r, x + b * r, Vector3.LEFT)
		_tri(st, y, y + a * r, y + b * r, Vector3.RIGHT)


static func _maillage_crochet() -> ArrayMesh:
	if _crochet == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_prisme(st, PackedVector2Array([Vector2(-0.05, -0.04), Vector2(0.03, -0.04), Vector2(0.09, 0.09), Vector2(0.05, 0.09)]), -0.03, 0.03)
		_prisme(st, PackedVector2Array([Vector2(-0.22, -0.05), Vector2(0.22, -0.05), Vector2(0.22, -0.02), Vector2(-0.22, -0.02)]), -0.02, 0.02)
		var m: ArrayMesh = st.commit()
		m.surface_set_material(0, RemonteeKit.mat("acier_noir"))
		_crochet = m
	return _crochet


## Ruban sans fin de a à b (dessus), dans le sens de la marche : les pièces du brin du dessus, celles qui tournent sur les
## tambours. Le brin du dessous est caché par le bâti. `envers` : les pièces travaillent sous la chaîne.
func _ruban(n: Node3D, aval: bool, genre: String, a: Vector3, b: Vector3, m: ArrayMesh, pas: float, r: float, envers: bool = false) -> void:
	var t: Vector3 = (b - a).normalized()
	var haut: Vector3 = (Vector3.UP - t * t.y).normalized() * (-1.0 if envers else 1.0)
	var l: float = a.distance_to(b)
	var nb: int = int(floor(l / pas)) + 2
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = nb
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = genre.capitalize()
	mi.multimesh = mm
	mi.transform = Transform3D(Basis(haut.cross(t), haut, t), a)
	mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 0.8, l + 1.0))
	mi.visibility_range_end = 120.0
	n.add_child(mi)
	var e: Array = [mi, mi.transform, l, pas, r, nb, 0.0, aval, genre]
	_rubans.append(e)
	_poser(e)


static func _poser(e: Array) -> void:
	var mm: MultiMesh = (e[0] as MultiMeshInstance3D).multimesh
	var l: float = e[2]
	var r: float = e[4]
	for k in range(int(e[5])):
		var p: float = float(e[6]) + (k - 1) * float(e[3])
		var x: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 0, p))
		if p < 0.0:
			var a: float = minf(-p / r, PI)
			x = Transform3D(Basis(Vector3.RIGHT, -a), Vector3(0, -r * (1.0 - cos(a)), -r * sin(a)))
		elif p > l:
			var a2: float = minf((p - l) / r, PI)
			x = Transform3D(Basis(Vector3.RIGHT, a2), Vector3(0, -r * (1.0 - cos(a2)), l + r * sin(a2)))
		mm.set_instance_transform(k, x)


## Tapis et chaînes en marche (par LigneRemontee._tourner_pneus) : le tapis va à la vitesse de la cabine qu'il porte.
func avancer(delta: float, reg: float, pres_aval: bool, pres_amont: bool) -> void:
	_bouger_tension(delta, reg)
	for g in [0, 1]:
		_t_chaine[g] = maxf(float(_t_chaine[g]) - delta, 0.0)
		var s1: float = lg.s_gare(g == 0, X_PLAT)
		for v in lg._vehicules:
			if float(v[1]) >= s1 and float(v[1]) < s1 + 1.0:
				_t_chaine[g] = T_CHAINE
				break
	if reg <= 0.001:
		return
	for b in _bandes:
		if pres_aval if b[7] else pres_amont:
			b[6] = fposmod(float(b[6]) + v_tapis * reg * delta, 2.0 * float(b[3]) + TAU * R_TAMBOUR)
			_presser(b)
	for e in _rubans:
		if not (pres_aval if e[7] else pres_amont) or e[8] == "lanceur":
			continue
		if e[8] == "chaine" and float(_t_chaine[0 if e[7] else 1]) <= 0.0:
			continue
		e[6] = fposmod(float(e[6]) + v_tapis * reg * delta, float(e[3]))
		_poser(e)


## Caisses posées sur une bande (milieux, comptés de son premier tambour), et ce que le dessin en reçoit.
func _presser(b: Array) -> void:
	var c: Vector4 = Vector4(-1000, -1000, -1000, -1000)
	var k: int = 0
	var l: float = b[3]
	var tour: float = lg.longueur_boucle
	for v in lg._vehicules:
		var z: float = float(v[1]) - float(b[5])
		if z < -tour * 0.5:
			z += tour
		if z > -1.1 and z < l + 1.1 and k < 4:
			c[k] = z
			k += 1
	b[8] = c
	for i in [0, 1]:
		var m: ShaderMaterial = b[9 + i]
		m.set_shader_parameter("caisses", c)
		m.set_shader_parameter("avance", b[6])


func _tapis(n: Node3D, aval: bool, arrivee: bool) -> void:
	var y: float = -float(VehiculeRemontee.h_susp_cabine_ligne(String(lg.name), lg.famille, lg.places_tc())) - DESSOUS_CAISSE - 0.001
	var y_sol: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var u: float = X_TAPIS
	var lgs: Array = fiche(aval).get("montee" if aval != arrivee else "descente", [])
	for i in range(lgs.size()):
		# double et simple en alternance : double au nez à l'arrivée, simple au fond au départ (photos de la gare du haut)
		var double: bool = i % 2 == 0 if arrivee else (lgs.size() - 1 - i) % 2 == 1
		var u1: float = minf(u + float(lgs[i]), lg.l_gare + 0.3)
		var joint0: bool = i > 0
		var joint1: bool = i < lgs.size() - 1
		var ua: float = u - CROISEMENT * 0.5 if joint0 else u + R_TAMBOUR + EP_BANDE
		var ub: float = u1 + CROISEMENT * 0.5 if joint1 else u1 - R_TAMBOUR - EP_BANDE
		var sa: float = SOUS_MILIEU if joint0 and not double else SOUS_TAMBOUR
		var sb: float = SOUS_MILIEU if joint1 and not double else SOUS_TAMBOUR
		var a: Array = _lieu(aval, arrivee, ua)
		var b: Array = _lieu(aval, arrivee, ub)
		var pa: Vector3 = (a[0] as Vector3) + Vector3(0, y, 0)
		var pb: Vector3 = (b[0] as Vector3) + Vector3(0, y, 0)
		var lz: float = lg.longueur_zone(aval)
		var xs: Array = [-ECART, ECART] if double else [0.0]
		_bande(n, aval, pa if arrivee else pb, pb if arrivee else pa, lg.s_gare(aval, ua if arrivee else lz - ub), y_sol, xs, Vector2(sa, sb) if arrivee else Vector2(sb, sa))
		var o: Vector3 = a[1]
		var t: Vector3 = (pb - pa).normalized()
		var bo: Basis = Basis(Quaternion(Vector3.UP, o))
		# châssis (photos) : deux longerons bas, d'un bout à l'autre des tapis ; les supports des galets sont posés entre eux
		var qa: Vector3 = (_lieu(aval, arrivee, u - (0.0 if joint0 else 0.05))[0] as Vector3) + Vector3(0, y, 0)
		var qb: Vector3 = (_lieu(aval, arrivee, u1 + (0.0 if joint1 else 0.05))[0] as Vector3) + Vector3(0, y, 0)
		for sx in [-1.0, 1.0]:
			var d: Vector3 = o * X_CHASSIS * float(sx) - Vector3(0, Y_CHASSIS + 0.03, 0)
			RemonteeKit.poutre(n, qa + d, qb + d, 0.04, 0.06, "vert_noir" if sx < 0.0 else "vert_wagon_fonce")
		# creux sombre entre le quai et le tapis (photo)
		var fo: Vector3 = o * 0.455 + Vector3(0, y_sol + 0.060 - pa.y, 0)
		RemonteeKit.poutre(n, (_lieu(aval, arrivee, u)[0] as Vector3) + Vector3(0, y, 0) + fo - t * (0.0 if joint0 else 0.2),
			(_lieu(aval, arrivee, u1)[0] as Vector3) + Vector3(0, y, 0) + fo + t * (0.0 if joint1 else 0.2), 1.27, 0.02, "beton_gras")
		for e in [[pa, sa], [pb, sb]]:
			var c: Vector3 = (e[0] as Vector3) - Vector3(0, float(e[1]) + R_TAMBOUR, 0)
			for x in xs:
				RemonteeKit.cylindre(n, R_TAMBOUR - EP_BANDE, R_TAMBOUR - EP_BANDE, DEMI_BANDE * 2.0 + 0.02, Transform3D(bo, c + o * float(x)), "acier", 16)
			# arbre ; celui du tambour central passe sous les deux autres bandes, entre leurs brins, et les entraînerait (ESTIMÉ)
			RemonteeKit.cylindre(n, 0.02, 0.02, 0.36 if double or float(e[1]) > SOUS_TAMBOUR else 0.14, Transform3D(bo, c), "acier", 8)
		RemonteeKit.boite_en(n, Vector3(0.30, 0.26, 0.42), Vector3(pb.x, y_sol + 0.19, pb.z) - o * (X_CHASSIS + 0.19) - t * 0.9, "vert_bouteille")
		u = u1


## Bandes et galets d'un tronçon, de a à b dans le sens de la marche ; s0 : abscisse du premier tambour sur la boucle ;
## xs : écart de chaque bande à l'axe ; sous : profondeur des deux tambours.
func _bande(n: Node3D, aval: bool, a: Vector3, b: Vector3, s0: float, y_sol: float, xs: Array, sous: Vector2) -> void:
	var t: Vector3 = (b - a).normalized()
	var haut: Vector3 = (Vector3.UP - t * t.y).normalized()
	var l: float = a.distance_to(b)
	var ng: int = maxi(2, int(round((l - 2.0 * PAS) / PAS)) + 1)
	var pas: float = (l - 2.0 * PAS) / (ng - 1)
	var re: Transform3D = Transform3D(Basis(haut.cross(t), haut, t), a)
	var boite: AABB = AABB(Vector3(-0.45, -0.5, -0.3), Vector3(0.9, 0.7, l + 0.6))
	var mats: Array = [_matiere(_code(false)), _matiere(_code(true))]
	for m in mats:
		m.set_shader_parameter("l", l)
		m.set_shader_parameter("pas", pas)
		m.set_shader_parameter("sous", sous)
	var bande: MeshInstance3D = MeshInstance3D.new()
	bande.name = "Bande"
	bande.mesh = _maillage_bande(l, xs, sous)
	bande.material_override = mats[0]
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _maillage_galet()
	mm.instance_count = ng * xs.size()
	for k in range(ng * xs.size()):
		var z: float = PAS + (k % ng) * pas
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(xs[k / ng], -EP_BANDE - R_GALET, z)))
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, Color(z, 0, 0, 0))
	var galets: MultiMeshInstance3D = MultiMeshInstance3D.new()
	galets.name = "Galets"
	galets.multimesh = mm
	galets.material_override = mats[1]
	for g in [bande, galets]:
		g.transform = re
		g.custom_aabb = boite
		n.add_child(g)
	bande.visibility_range_end = 120.0
	galets.visibility_range_end = 45.0
	# traverse au pied des ressorts
	var yp: float = maxf(a.y - EP_BANDE - R_GALET - 0.235, y_sol + 0.065)
	for x in xs:
		var dx: Vector3 = re.basis.x * float(x)
		RemonteeKit.poutre(n, Vector3(a.x, yp - 0.02, a.z) + dx, Vector3(b.x, yp - 0.02, b.z) + dx, 0.12, 0.03, "vert_wagon_fonce")
	var e: Array = [bande, galets, re, l, pas, s0, 0.0, aval, Vector4(-1000, -1000, -1000, -1000), mats[0], mats[1], sous, xs.size()]
	_bandes.append(e)


## Rampe : chaîne à crochets au-dessus du rail (anti-retour à l'arrivée ; au départ, la chaîne de lancement arrêtée).
func _rampe(n: Node3D, aval: bool, arrivee: bool) -> void:
	var a: Array = _lieu(aval, arrivee, 5.4 if arrivee else 3.0)
	var b: Array = _lieu(aval, arrivee, X_RAMPE - 0.4)
	var o: Vector3 = a[1]
	var pa: Vector3 = (a[0] as Vector3) + o * 0.14 + Vector3(0, 0.42, 0)
	var pb: Vector3 = (b[0] as Vector3) + o * 0.14 + Vector3(0, 0.42, 0)
	if arrivee:
		_ruban(n, aval, "chaine", pa, pb, _maillage_crochet(), 0.44, 0.10, true)
	else:
		_ruban(n, aval, "lanceur", pb, pa, _maillage_crochet(), 0.44, 0.10, true)
	var m: String = "rouge_carmin" if arrivee else "vert_bouteille"
	for s in [-0.09, 0.09]:
		RemonteeKit.poutre(n, pa + o * s + Vector3(0, 0.12, 0), pb + o * s + Vector3(0, 0.12, 0), 0.03, 0.16, m)
	for e in [pa, pb]:
		RemonteeKit.cylindre(n, 0.09, 0.09, 0.05, Transform3D(Basis(Quaternion(Vector3.UP, o)), (e as Vector3) + Vector3(0, 0.10, 0)), "acier", 14)
	RemonteeKit.boite_en(n, Vector3(0.26, 0.24, 0.40), pb + o * 0.26 + Vector3(0, 0.22, 0), "vert_bouteille")
	for q in [0.1, 0.5, 0.9]:
		var c: Vector3 = pa.lerp(pb, q)
		RemonteeKit.barre(n, c + Vector3(0, 0.18, 0), Vector3(c.x, lg.terrain(0.0 if aval else lg.longueur_h()) + lg.h_rail_gare() + LigneRemontee.Y_CAPOT + 0.1, c.z), 0.03, "jaune_rail_use", 6)
	if not arrivee:
		# petit câble du bout du lanceur : deux poulies, il met la cabine à la vitesse du câble porteur
		var c0: Array = _lieu(aval, false, 0.5)
		var c1: Array = _lieu(aval, false, 1.5)
		var r: float = 0.13
		var t: Vector3 = ((c1[0] as Vector3) - (c0[0] as Vector3)).normalized()
		var p0: Vector3 = (c0[0] as Vector3) + o * 0.17 + Vector3(0, 0.27 + r, 0)
		var p1: Vector3 = (c1[0] as Vector3) + o * 0.17 + Vector3(0, 0.27 + r, 0)
		for e in [p0, p1]:
			RemonteeKit.cylindre(n, r, r, 0.05, Transform3D(Basis(Quaternion(Vector3.UP, o)), e), "acier", 18)
		for sy in [-1.0, 1.0]:
			RemonteeKit.barre(n, p0 + Vector3(0, r * sy, 0) - t * 0.02, p1 + Vector3(0, r * sy, 0) + t * 0.02, 0.012, "cable", 6)


## Crémaillères : elles vissent et dévissent les pinces. Au nez, au-dessus du rail à l'arrivée, au-dessous au départ ; au
## départ, après les tapis : la remise à zéro (peigne blanc au-dessus) et le doigt qui redonne 1/8 de tour (vert, dessous).
func _cremailleres(n: Node3D, aval: bool, arrivee: bool) -> void:
	var l: Array = [[0.4, 1.4, 0.150 if arrivee else 0.000, "acier"]]
	if not arrivee:
		l.append([18.2, 18.44, 0.150, "blanc_plaque"])
		l.append([17.0, 17.12, 0.000, "vert_bouteille"])
	for c in l:
		var a: Array = _lieu(aval, arrivee, c[0])
		var b: Array = _lieu(aval, arrivee, c[1])
		var o: Vector3 = a[1]
		var d: Vector3 = o * 0.10 + Vector3(0, c[2], 0)
		var pa: Vector3 = (a[0] as Vector3) + d
		var pb: Vector3 = (b[0] as Vector3) + d
		var sy: float = -1.0 if float(c[2]) > 0.0 else 1.0
		RemonteeKit.poutre(n, pa - Vector3(0, sy * 0.03, 0), pb - Vector3(0, sy * 0.03, 0), 0.05, 0.03, c[3])
		var nd: int = maxi(2, int(round(pa.distance_to(pb) / 0.08)))
		for k in range(nd):
			RemonteeKit.boite_en(n, Vector3(0.05, 0.035, 0.03), pa.lerp(pb, (k + 0.5) / nd), c[3])
		if sy < 0.0:
			RemonteeKit.barre(n, pa.lerp(pb, 0.5) + Vector3(0, 0.04, 0), pa.lerp(pb, 0.5) + Vector3(0, 0.55, 0) + o * 0.3, 0.02, "vert_bouteille", 6)


## Pneu du contour (1 m/s) : il reprend la cabine lancée par gravité ; moteur et support verts.
func _pneu(n: Node3D, aval: bool) -> void:
	var l: float = lg.longueur_zone(aval)
	var s: float = lg.s_gare(aval, lerpf(lg.l_gare, l - lg.l_gare, 0.72))
	var p: Vector3 = lg.point(s)[0]
	var o: Vector3 = lg._dehors(s)
	var t: Vector3 = (lg.point(s)[1] as Vector3)
	t.y = 0.0
	t = t.normalized()
	var c: Vector3 = p + o * 0.312 + Vector3(0, 0.138 + LigneRemontee.R_PNEU, 0)      # (sur le tube qui relie les deux pinces)
	var pn: Node3D = Node3D.new()
	var base: Basis = Basis(t, o, t.cross(o)).orthonormalized()
	pn.transform = Transform3D(base, c)
	lg._enfant(pn)
	RemonteeKit.cylindre(pn, LigneRemontee.R_PNEU, LigneRemontee.R_PNEU, 0.10, Transform3D.IDENTITY, "caoutchouc", 20)
	RemonteeKit.cylindre(pn, 0.12, 0.12, 0.14, Transform3D.IDENTITY, "vert_bouteille", 12)
	for b in range(5):
		RemonteeKit.cylindre(pn, 0.012, 0.012, 0.16, Transform3D(Basis.IDENTITY, Vector3(cos(TAU * b / 5.0) * 0.08, 0, sin(TAU * b / 5.0) * 0.08)), "acier_noir", 6)
	MeshMerge.fusion_partagee(pn, "PneuContour")
	pn.set_meta("pneu_tourne", true)
	lg._pneus.append([pn, s, base, 0.0])
	var bm: Basis = Basis(o, Vector3.UP, o.cross(Vector3.UP))
	RemonteeKit.boite(n, Vector3(0.50, 0.24, 0.24), Transform3D(bm, c + o * 0.44), "vert_bouteille")
	RemonteeKit.boite(n, Vector3(0.16, 0.30, 0.34), Transform3D(bm, c + o * 0.17), "vert_bouteille")
	RemonteeKit.barre(n, c + o * 0.44, c + o * 0.44 + Vector3(0, 0.75, 0), 0.05, "vert_bouteille", 8)


## Repère de la poulie : [centre au sol, vers la ligne].
func _axe(aval: bool) -> Array:
	var z: float = lg.z_poulie(aval) + (-1.0 if aval else 1.0) * avance_roue(aval)
	return [Vector3(lg.x_poulie(aval), lg.terrain(0.0 if aval else lg.longueur_h()), z), Vector3(0, 0, -1.0 if aval else 1.0)]


## Gare motrice : la poulie est portée par des poutres bleues sur le bâti vert de la machine, au milieu des deux voies.
func _motrice(n: Node3D, aval: bool) -> void:
	var ax: Array = _axe(aval)
	var c: Vector3 = ax[0]
	var v: Vector3 = ax[1]
	var e: float = lg.voie
	var h: float = lg.H_CABLE_GARE - 0.42
	var l: float = 1.32 * e                      # (rectangle du plan)
	var w: float = 0.41 * e
	var m: Vector3 = c + v * l * 0.5
	var y0: float = 0.40
	var hc: float = h - 0.75                     # dessus du coffret
	RemonteeKit.boite_en(n, Vector3(w, 0.35, l), m + Vector3(0, 0.23, 0), "beton_use")
	RemonteeKit.boite_en(n, Vector3(w - 0.42, hc - y0, l - 0.42), m + Vector3(0, (hc + y0) * 0.5, 0), "tole_machine")
	# ossature verte : montants, lisses basse, médiane et haute, sur les quatre faces
	var zs: Array = [-l * 0.5 + 0.12, -l * 0.17, l * 0.17, l * 0.5 - 0.12]
	for sx in [-1.0, 1.0]:
		var xf: float = sx * (w * 0.5 - 0.12)
		for z in zs:
			RemonteeKit.boite_en(n, Vector3(0.14, h - 0.40 - y0, 0.14), m + Vector3(xf, (h - 0.40 + y0) * 0.5, z), "vert_machine")
			RemonteeKit.boite_en(n, Vector3(0.20, 0.16, 0.20), m + Vector3(xf, h - 0.48, z), "bleu_chassis")
		for y in [y0 + 0.06, y0 + (hc - y0) * 0.36, hc - 0.06]:
			RemonteeKit.boite_en(n, Vector3(0.09, 0.10, l - 0.24), m + Vector3(xf, y, 0), "vert_machine")
		# panneaux : portes grises à nervures en haut, tôles pleines et ouïes en bas
		for k in range(3):
			var za: float = float(zs[k]) + 0.10
			var zb: float = float(zs[k + 1]) - 0.10
			var ya: float = y0 + (hc - y0) * 0.36 + 0.08
			var yb: float = hc - 0.14
			var xp: float = sx * (w * 0.5 - 0.19)
			RemonteeKit.boite_en(n, Vector3(0.04, yb - ya, zb - za), m + Vector3(xp, (ya + yb) * 0.5, (za + zb) * 0.5), "tole_grise" if k != 1 else "tole_machine")
			if k != 1:
				var nb: int = int((zb - za) / 0.16)
				for q in range(1, nb):
					RemonteeKit.boite_en(n, Vector3(0.04, yb - ya - 0.10, 0.04), m + Vector3(xp + sx * 0.03, (ya + yb) * 0.5, lerpf(za, zb, float(q) / nb)), "tole_grise")
				RemonteeKit.boite_en(n, Vector3(0.05, 0.34, 0.05), m + Vector3(xp + sx * 0.07, (ya + yb) * 0.5, zb - 0.12), "acier_noir")
			for g in range(5):
				RemonteeKit.boite_en(n, Vector3(0.05, 0.03, zb - za - 0.16), m + Vector3(xp + sx * 0.01, y0 + 0.24 + 0.10 * g, (za + zb) * 0.5), "acier_noir")
	for sz in [-1.0, 1.0]:
		for y in [y0 + 0.06, hc - 0.06]:
			RemonteeKit.boite_en(n, Vector3(w - 0.24, 0.10, 0.09), m + Vector3(0, y, sz * (l * 0.5 - 0.12)), "vert_machine")
		RemonteeKit.boite_en(n, Vector3(0.10, hc - y0, 0.09), m + Vector3(0, (hc + y0) * 0.5, sz * (l * 0.5 - 0.12)), "vert_machine")
	# châssis bleu : deux longerons sous la poulie, qui la dépassent, platines aux bouts, traverses sur les montants
	var r: float = lg.rayon_poulie(aval)
	var zl0: Vector3 = c - v * (r * 0.92)
	var zl1: Vector3 = c + v * (l + 0.15)
	for sx in [-0.62, 0.62]:
		var x: Vector3 = Vector3(sx, h - 0.10, 0)
		RemonteeKit.poutre(n, zl0 + x, zl1 + x, 0.12, 0.30, "bleu_chassis")
		for y in [-0.15, 0.15]:
			RemonteeKit.poutre(n, zl0 + x + Vector3(0, y, 0), zl1 + x + Vector3(0, y, 0), 0.22, 0.03, "bleu_chassis")
		RemonteeKit.boite_en(n, Vector3(0.24, 0.52, 0.04), zl0 + x + Vector3(0, 0.08, 0), "bleu_chassis")
	for z in zs:
		RemonteeKit.boite_en(n, Vector3(w + 0.30, 0.18, 0.18), m + Vector3(0, h - 0.33, z), "bleu_chassis")
	# réducteur et arbre sous la poulie, conduit de ventilation incliné, armoire électrique au bout côté ligne
	RemonteeKit.cylindre(n, 0.34, 0.40, 0.55, Transform3D(Basis.IDENTITY, c + v * 0.35 + Vector3(0, h - 0.52, 0)), "bleu_chassis", 20)
	var ca: Vector3 = c + v * (l + 0.05)
	RemonteeKit.barre(n, ca - v * 0.10 + Vector3(0.30, hc - 0.15, 0), ca + v * 0.55 + Vector3(0.30, 1.95, 0), 0.15, "galva_patine", 14)
	RemonteeKit.boite_en(n, Vector3(1.10, 1.95, 0.55), ca + v * 0.55 + Vector3(0.30, 1.03, 0), "tole_machine")
	RemonteeKit.boite_en(n, Vector3(0.03, 1.75, 0.02), ca + v * 0.835 + Vector3(0.30, 1.03, 0), "acier_noir")
	for q in [0.20, 0.40]:
		RemonteeKit.boite_en(n, Vector3(0.03, 0.16, 0.05), ca + v * 0.85 + Vector3(q, 1.10, 0), "acier")


## Gare de tension : la ligne tire la grande roue vers l'aval, les contrepoids la retiennent vers l'amont. Place et cotes
## retrouvées par recalage d'une photo (la cabine et ses fuyantes pour échelle) et vérifiées sur une seconde, prise de
## l'autre bout : la roue est à la hauteur des tapis, AVANCE_ROUE avant le centre du demi-tour des cabines ; derrière elle,
## le massif de béton, bas et incliné du côté de la roue ; au bout, quatre poulies verticales ; leurs câbles descendent droit
## dans le plancher de bois, à l'intérieur du demi-tour. À un demi-mètre près. Deux poulies horizontales sur le chariot de la
## roue (une seule se voit, la seconde ESTIMÉE) partagent l'effort entre les quatre brins.
## Repère : X vers la voie d'arrivée, y depuis le câble, Z vers l'amont depuis l'axe de la roue.
const AVANCE_ROUE: float = 6.1
const R4: float = 0.67
const Z4: float = 6.75
const X4: Array = [-0.23, 0.30, 0.83, 1.36]
const BOUT_MASSIF: float = 6.60          # (les poulies dépassent du béton : leurs câbles tombent 0,8 m devant sa face)
const COURSE_CHARIOT: float = 0.03      # m de part et d'autre, du câble arrêté à la pleine marche — ESTIMÉ
var _tension: Array = []                # [chariot, roue, poulies, contrepoids, position, z de la roue]


func avance_roue(aval: bool) -> float:
	return AVANCE_ROUE if String(fiche(aval).get("massif", "")) == "contrepoids" else 0.0


## Câble de la gare de tension, du nez au nez par la grande roue, côté `sx` d'abord ; y : sa hauteur.
func trace_cable(aval: bool, sx: float, y: float) -> PackedVector3Array:
	var o: PackedVector3Array = PackedVector3Array()
	var sg: float = 1.0 if aval else -1.0
	var nez: float = 0.0 if aval else -lg.longueur_h()
	var c: float = lg.l_gare - avance_roue(aval)
	var r: float = lg.rayon_poulie(aval)
	var fin: float = (lg._tangente_deviation(aval)[3] as Vector2).x
	var n: int = int(ceil(fin / 0.4))
	for k in range(1, n + 1):
		var d: float = fin * k / n
		o.append(Vector3(sx * lg._x_rentre(d, aval), y, nez + sg * d))
	var a0: float = asin(clampf((fin - c) / r, -1.0, 1.0))
	for k in range(1, 40):
		var a: float = lerpf(a0, PI - a0, k / 40.0)
		o.append(Vector3(sx * cos(a) * r, y, nez + sg * (c + sin(a) * r)))
	for k in range(n, 0, -1):
		var d2: float = fin * k / n
		o.append(Vector3(-sx * lg._x_rentre(d2, aval), y, nez + sg * d2))
	return o


func _contrepoids(n: Node3D, aval: bool) -> void:
	var ax: Array = _axe(aval)
	var b: Transform3D = Transform3D(Basis(Vector3(signf(lg._x_brin(aval)) if aval else signf(lg._x_brin(true)), 0, 0), Vector3.UP, -(ax[1] as Vector3)),
		(ax[0] as Vector3) + Vector3(0, lg.H_CABLE_GARE, 0))
	var sol: float = -lg.H_CABLE_GARE
	var p: CabineModerne.Pile = CabineModerne.Pile.new()
	# massif : [x0, x1, profil (Z, y du dessus)]
	for q in [[-1.05, 0.50, [[2.80, -2.42], [3.60, -1.93], [BOUT_MASSIF, -1.88]]], [0.50, 1.75, [[3.50, -1.90], [BOUT_MASSIF, -1.84]]], [-1.40, 1.75, [[5.50, -1.42], [5.95, -1.42]]], [-0.75, 1.75, [[5.95, -1.62], [BOUT_MASSIF, -1.62]]]]:
		var an: Array = []
		for e in q[2]:
			an.append([Vector3(q[0], sol, e[0]), Vector3(q[0], e[1], e[0]), Vector3(q[1], e[1], e[0]), Vector3(q[1], sol, e[0])])
		p.profile("beton_tache", an, true)
	# plancher de bois au bout, trémie sombre au pied du massif, quatre passages de câble
	p.boite("bois_grise", Vector3(3.4, 0.03, 1.80), Vector3(0.45, sol + 0.075, BOUT_MASSIF + 0.92))
	for k in range(1, 12):
		p.boite("bois_fonce", Vector3(0.012, 0.032, 1.80), Vector3(-1.25 + 3.4 * k / 12.0, sol + 0.077, BOUT_MASSIF + 0.92))
	p.boite("noir_mat", Vector3(2.7, 0.036, 0.42), Vector3(0.40, sol + 0.078, BOUT_MASSIF + 0.23))
	for x in X4:
		p.boite("acier_noir", Vector3(0.12, 0.05, 0.12), Vector3(x, sol + 0.11, Z4 + R4 + 0.014))
		# bras de chaque poulie : caisson rouge incliné, du béton (vers la grande roue) jusqu'au moyeu (photo)
		p.barre("rouge_carmin", Vector3(x - 0.17, -1.66, 6.08), Vector3(x - 0.17, -0.10 - R4 + 0.10, Z4 + 0.05), 0.17, 0.09, Vector3.RIGHT)
		p.boite("acier_noir", Vector3(0.12, 0.13, 0.15), Vector3(x - 0.155, -0.10 - R4, Z4))
	# deux longerons jaunes au-dessus de la roue, où roule le chariot
	for sx in [-0.75, 0.75]:
		p.boite("jaune_rail_use", Vector3(0.14, 0.26, 7.4), Vector3(sx, 1.02, 1.9))
	for z in [-1.7, 2.0, 5.5]:
		p.boite("jaune_rail_use", Vector3(5.2, 0.18, 0.14), Vector3(0, 1.22, z))
	# garde-corps vert entre le massif et la voie d'arrivée
	for z in [2.6, 4.4, 6.2]:
		p.boite("vert_bouteille", Vector3(0.07, 1.02, 0.07), Vector3(1.92, sol + 0.51, z))
	p.barre("acier_noir", Vector3(1.92, sol + 1.02, 2.6), Vector3(1.92, sol + 1.02, 6.2), 0.06, 0.06)
	p.barre("vert_bouteille", Vector3(1.92, sol + 0.98, 2.6), Vector3(1.40, sol + 1.12, 3.4), 0.05, 0.05)
	_poser_pile(n, p, b, "Massif")
	# pièces qui suivent la tension : chariot (bras, deux poulies horizontales, brins), poulies, contrepoids sous le plancher
	var ch: CabineModerne.Pile = CabineModerne.Pile.new()
	for sx in [-0.75, 0.75]:
		ch.boite("jaune_rail_use", Vector3(0.10, 0.16, 5.0), Vector3(sx, 0.78, 1.5))
		for z in [-0.8, 3.7]:
			VehiculeRemontee.Cabine1974._rond(ch, "acier_noir", Vector3(sx * 1.16 - 0.03, 0.83, z), Vector3.RIGHT, [[0.0, 0.07], [0.06, 0.07]], 12)
	for z in [-0.35, 0.35, 3.5]:
		ch.boite("jaune_rail_use", Vector3(1.60, 0.14, 0.14), Vector3(0, 0.70, z))
	ch.boite("jaune_rail_use", Vector3(1.75, 0.10, 0.22), Vector3(0.56, 0.12, 3.5))
	ch.boite("jaune_rail_use", Vector3(0.12, 0.55, 0.12), Vector3(0.56, 0.42, 3.5))
	var ye: float = -0.10 + 0.014
	for k in [0, 2]:
		var xc: float = (float(X4[k]) + float(X4[k + 1])) * 0.5
		var re: float = (float(X4[k + 1]) - float(X4[k])) * 0.5
		VehiculeRemontee.Cabine1974._rond(ch, "acier_noir", Vector3(xc, ye - 0.03, 3.5), Vector3.UP, [[0.0, re - 0.01], [0.012, re - 0.03], [0.048, re - 0.03], [0.06, re - 0.01]], 20)
		VehiculeRemontee.Cabine1974._rond(ch, "acier", Vector3(xc, ye - 0.05, 3.5), Vector3.UP, [[0.0, 0.03], [0.20, 0.03]], 10)
		var pt: Array = [Vector3(float(X4[k]), ye, Z4)]
		for i in range(9):
			var a: float = PI + PI * i / 8.0
			pt.append(Vector3(xc + cos(a) * re, ye, 3.5 + sin(a) * re))
		pt.append(Vector3(float(X4[k + 1]), ye, Z4))
		for i in range(pt.size() - 1):
			VehiculeRemontee.Cabine1974._rond(ch, "cable", pt[i], (pt[i + 1] as Vector3) - pt[i], [[0.0, 0.014], [(pt[i] as Vector3).distance_to(pt[i + 1]), 0.014]], 6)
	var chariot: Node3D = _poser_pile(n, ch, b, "ChariotTension")
	var pp: CabineModerne.Pile = CabineModerne.Pile.new()
	_poulie_verticale(pp)
	var m4: ArrayMesh = pp.maillage(func(m: String) -> Material: return RemonteeKit.mat(m))
	var roues: Array = []
	for x in X4:
		var r4: MeshInstance3D = MeshInstance3D.new()
		r4.name = "PoulieContrepoids"
		r4.mesh = m4
		r4.transform = b * Transform3D(Basis.IDENTITY, Vector3(x, -0.10 - R4, Z4))
		lg._enfant(r4)
		roues.append([r4, r4.transform])
	# brins verticaux et contrepoids (dans le puits : on ne les voit pas, leurs câbles bougent avec eux)
	var cp: CabineModerne.Pile = CabineModerne.Pile.new()
	for x in X4:
		VehiculeRemontee.Cabine1974._rond(cp, "cable", Vector3(x, -0.10 - R4, Z4 + R4 + 0.014), Vector3.DOWN, [[0.0, 0.014], [lg.H_CABLE_GARE - 0.10 - R4 + 0.3, 0.014]], 6)
	var poids: Node3D = _poser_pile(n, cp, b, "BrinsContrepoids")
	_tension = [chariot, roues, poids, chariot.transform, poids.transform, -(ax[1] as Vector3), 0.0, 99.0]


func _poser_pile(_n: Node3D, p: CabineModerne.Pile, b: Transform3D, nom: String) -> Node3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom
	mi.mesh = p.maillage(func(m: String) -> Material: return RemonteeKit.mat(m))
	mi.transform = b
	lg._enfant(mi)
	return mi


## Poulie verticale à six bras, gorge ouverte ; axe le long de x, câble au rayon R4 (photos).
static func _poulie_verticale(p: CabineModerne.Pile) -> void:
	const N: int = 36
	const M: String = "rouge_carmin"
	var sec: Array = [[-0.045, R4 + 0.035], [-0.030, R4 + 0.035], [-0.012, R4 - 0.012], [0.012, R4 - 0.012], [0.030, R4 + 0.035], [0.045, R4 + 0.035], [0.045, R4 - 0.055], [0.012, R4 - 0.075], [-0.012, R4 - 0.075], [-0.045, R4 - 0.055], [-0.045, R4 + 0.035]]
	for k in range(N):
		var a: Vector3 = Vector3(0, cos(TAU * k / N), sin(TAU * k / N))
		var c: Vector3 = Vector3(0, cos(TAU * (k + 1) / N), sin(TAU * (k + 1) / N))
		for i in range(sec.size() - 1):
			var u: Vector2 = Vector2(sec[i][0], sec[i][1])
			var v: Vector2 = Vector2(sec[i + 1][0], sec[i + 1][1])
			var e: Vector2 = (v - u).orthogonal()
			var vers: Vector3 = Vector3(-e.x, 0, 0) - (a + c) * 0.5 * e.y
			p.quad(M if i not in [2] else "acier_noir", Vector3(u.x, 0, 0) + a * u.y, Vector3(u.x, 0, 0) + c * u.y, Vector3(v.x, 0, 0) + c * v.y, Vector3(v.x, 0, 0) + a * v.y, vers)
	for k in range(6):
		var d: Vector3 = Vector3(0, cos(TAU * k / 6.0), sin(TAU * k / 6.0))
		p.barre(M, d * 0.06, d * (R4 - 0.06), 0.022, 0.11, d.cross(Vector3.RIGHT))
		p.barre(M, d * 0.06, d * (R4 - 0.06), 0.070, 0.022, d.cross(Vector3.RIGHT))
	VehiculeRemontee.Cabine1974._rond(p, M, Vector3(-0.075, 0, 0), Vector3.RIGHT, [[0.0, 0.085], [0.15, 0.085]], 16)
	VehiculeRemontee.Cabine1974._rond(p, "acier_noir", Vector3(-0.125, 0, 0), Vector3.RIGHT, [[0.0, 0.035], [0.25, 0.035]], 10)


## Tension : le câble qui se met en marche tire la roue vers l'aval ; chariot, brins, poulies et contrepoids suivent ensemble.
func _bouger_tension(delta: float, reg: float) -> void:
	if _tension.is_empty() or not is_instance_valid(_tension[0]):
		return
	var but: float = COURSE_CHARIOT * (1.0 - 2.0 * clampf(reg, 0.0, 1.0))        # + : vers l'amont, contrepoids bas
	var x: float = lerpf(float(_tension[6]), but, 1.0 - exp(-delta / 3.0))
	if absf(x - float(_tension[7])) < 0.0002:
		_tension[6] = x
		return
	_tension[6] = x
	_tension[7] = x
	(_tension[0] as Node3D).transform = (_tension[3] as Transform3D).translated((_tension[5] as Vector3) * x)
	(_tension[2] as Node3D).transform = (_tension[4] as Transform3D).translated(Vector3(0, -x, 0))
	for r in _tension[1]:
		(r[0] as Node3D).transform = (r[1] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, x / R4), Vector3.ZERO)


## Pupitre du conducteur, tourné vers la voie : meuble bleu clair, plan incliné gris, voyants (photos des deux gares).
## [u depuis le nez, écart au dehors de la voie], côté départ.
func _pupitre(n: Node3D, aval: bool, d: Array) -> void:
	var a: Array = _lieu(aval, false, d[0])
	var o: Vector3 = a[1]
	var c: Vector3 = (a[0] as Vector3) + o * float(d[1])
	c.y = lg.terrain(0.0 if aval else lg.longueur_h()) + 0.05 + hauteur_quai(aval, c)
	var b: Transform3D = Transform3D(Basis(Vector3.UP.cross(-o), Vector3.UP, -o), c)
	var w: Node3D = Node3D.new()
	w.transform = b
	n.add_child(w)
	RemonteeKit.boite_en(w, Vector3(1.7, 0.78, 0.62), Vector3(0, 0.39, 0), "bleu_moteur")
	var pl: Basis = Basis(Vector3.RIGHT, -0.22)
	RemonteeKit.boite(w, Vector3(1.8, 0.06, 0.85), Transform3D(pl, Vector3(0, 0.87, 0)), "bleu_moteur")
	RemonteeKit.boite(w, Vector3(1.68, 0.02, 0.74), Transform3D(pl, Vector3(0, 0.905, 0)), "peinture_gris")
	if aval:
		# tableau vertical des cadrans, au fond
		RemonteeKit.boite_en(w, Vector3(1.8, 0.55, 0.12), Vector3(0, 1.22, 0.42), "bleu_moteur")
		RemonteeKit.boite_en(w, Vector3(1.68, 0.45, 0.02), Vector3(0, 1.24, 0.35), "peinture_gris")
		for i in range(6):
			RemonteeKit.boite_en(w, Vector3(0.11, 0.10, 0.02), Vector3(0.72 - 0.13 * (i % 3), 1.33 - 0.15 * int(i / 3.0), 0.335), "blanc_plaque")
		# compteur de cadencement : quatre chiffres rouges (photo : C089), quatre molettes dessous
		RemonteeKit.boite_en(w, Vector3(0.34, 0.20, 0.06), Vector3(0.0, 1.30, 0.32), "noir_mat")
		for i in range(4):
			_chiffre(w, Vector3(0.115 - 0.077 * i, 1.325, 0.286), "C089"[i])
			RemonteeKit.boite_en(w, Vector3(0.03, 0.03, 0.02), Vector3(0.115 - 0.077 * i, 1.235, 0.285), "tole_grise")
		for i in range(12):
			RemonteeKit.boite_en(w, Vector3(0.06, 0.045, 0.02), Vector3(-0.33 - 0.085 * (i % 4), 1.36 - 0.10 * int(i / 4.0), 0.335), ["orange_perche", "orange_perche", "vert_sortie"][int(i / 4.0)])
	const VOYANTS: Array = ["orange_perche", "vert_sortie", "rouge_val", "blanc_plaque", "orange_perche", "jaune_securite"]
	for i in range(24):
		var q: Vector3 = Vector3(-0.72 + 0.205 * (i % 8), 0.02, -0.24 + 0.17 * int(i / 8.0) + 0.03 * (i % 3))
		RemonteeKit.boite(w, Vector3(0.035, 0.02, 0.035), Transform3D(pl, Vector3(0, 0.905, 0)) * Transform3D(Basis.IDENTITY, q), VOYANTS[(i * 5 + int(i / 8.0)) % 6])


## Chiffre à sept segments, 6 cm de haut, vu de −z.
static func _chiffre(w: Node3D, c: Vector3, k: String) -> void:
	var seg: String = {"C": "afed", "0": "abcdef", "8": "abcdefg", "9": "abcdfg"}[k]
	var pos: Dictionary = {"a": Vector3(0, 0.030, 0), "g": Vector3.ZERO, "d": Vector3(0, -0.030, 0), "f": Vector3(0.016, 0.015, 0), "e": Vector3(0.016, -0.015, 0),
		"b": Vector3(-0.016, 0.015, 0), "c": Vector3(-0.016, -0.015, 0)}
	for s in seg:
		RemonteeKit.boite_en(w, Vector3(0.028, 0.006, 0.004) if s in ["a", "g", "d"] else Vector3(0.006, 0.026, 0.004), c + pos[s], "rouge_val")


## Armoires de l'automate, contre le mur du quai de départ : montants bleus, rangées de relais et de bornes, voyants orange,
## fils rouges (photo ; place ESTIMÉE).
func _armoires(n: Node3D) -> void:
	var sx: float = signf(lg._x_brin(true))
	var y: float = lg.terrain(0.0) + 0.05
	var x: float = sx * 7.18
	for z0 in [1.55, 2.65]:
		RemonteeKit.boite_en(n, Vector3(0.40, 2.10, 1.06), Vector3(x, y + 1.05, z0), "bleu_moteur")
		RemonteeKit.boite_en(n, Vector3(0.02, 1.94, 0.94), Vector3(x - sx * 0.20, y + 1.05, z0), "tole_grise")
		var rangees: int = 9 if z0 > 2.0 else 5
		for r in range(rangees):
			var h: float = 1.90 / rangees
			var yr: float = y + 0.12 + h * (r + 0.5)
			RemonteeKit.boite_en(n, Vector3(0.03, 0.03, 0.94), Vector3(x - sx * 0.215, yr - h * 0.42, z0), "bleu_chassis")
			for q in range(8):
				RemonteeKit.boite_en(n, Vector3(0.05, h * (0.40 if rangees == 9 else 0.55), 0.085), Vector3(x - sx * 0.22, yr, z0 - 0.40 + 0.114 * q),
					"blanc_use" if rangees == 9 or (q + r) % 3 == 0 else ("noir_mat" if (q * 5 + r) % 4 < 2 else "tole_grise"))
			for q in range(2):
				RemonteeKit.boite_en(n, Vector3(0.03, 0.035, 0.035), Vector3(x - sx * 0.255, yr, z0 - 0.32 + 0.114 * ((r * 3 + q * 4) % 7)), "orange_perche")
			if rangees == 5:
				RemonteeKit.barre(n, Vector3(x - sx * 0.25, yr + h * 0.36, z0 - 0.44), Vector3(x - sx * 0.25, yr + h * 0.30, z0 + 0.44), 0.02, "rouge_carmin", 5)


## Panneau d'accueil, dehors, au long de la rampe : bandeau, nom, plan de la ligne, ouvert et fermé (photo ; sans logo ni
## marque, place ESTIMÉE).
func _signaletique(n: Node3D) -> void:
	var sx: float = signf(lg._x_brin(true))
	var w: Node3D = Node3D.new()
	w.transform = Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * 7.92, lg.terrain(0.0) + 1.95, 20.6))
	n.add_child(w)
	RemonteeKit.boite_en(w, Vector3(1.30, 1.86, 0.05), Vector3(0, 0, 0), "vert_machine")
	RemonteeKit.boite_en(w, Vector3(1.24, 0.30, 0.02), Vector3(0, 0.74, 0.03), "blanc_plaque")
	RemonteeKit.boite_en(w, Vector3(1.24, 0.34, 0.02), Vector3(0, 0.40, 0.03), "bois_blond")
	RemonteeKit.boite_en(w, Vector3(1.24, 1.10, 0.02), Vector3(0, -0.34, 0.03), "bois_blond")
	RemonteeKit.boite_en(w, Vector3(0.50, 0.66, 0.01), Vector3(-0.32, -0.18, 0.045), "blanc_plaque")
	for q in [["BIENVENUE", 0.0, 0.79, 0.0017, Color(0.10, 0.25, 0.60)], ["Welcome  Willkommen  Benvenuto", 0.0, 0.67, 0.0007, Color(0.75, 0.10, 0.12)],
			["TÉLÉCABINE", -0.10, 0.47, 0.0015, Color(0.08, 0.08, 0.08)], ["DE LA PERDRIX", -0.06, 0.34, 0.0015, Color(0.08, 0.08, 0.08)],
			["1800 m", -0.32, 0.10, 0.0006, Color(0.1, 0.1, 0.1)], ["1300 m", -0.32, -0.46, 0.0006, Color(0.1, 0.1, 0.1)],
			["longueur : 2000 m   dénivelé : 500 m", -0.12, -0.60, 0.0006, Color(0.1, 0.1, 0.1)],
			["LE TITRE DE TRANSPORT EST OBLIGATOIRE", 0.0, -0.78, 0.0006, Color(0.72, 0.10, 0.10)]]:
		var l: MeshInstance3D = RemonteeKit.texte_fige(w, String(q[0]), 64, float(q[3]), q[4])
		l.position = Vector3(q[1], q[2], 0.056)
	var pl: Array = [[[-0.32, 0.06], [-0.44, -0.10], [-0.36, -0.28], [-0.32, -0.42]], [[-0.32, 0.06], [-0.16, -0.04], [-0.22, -0.24], [-0.32, -0.42]]]
	for k in range(2):
		for i in range(3):
			RemonteeKit.barre(w, Vector3(pl[k][i][0], pl[k][i][1], 0.053), Vector3(pl[k][i + 1][0], pl[k][i + 1][1], 0.053), 0.005, ["noir_mat", "rouge_val"][k], 5)
	for i in range(5):
		RemonteeKit.boite_en(w, Vector3(0.44, 0.055, 0.01), Vector3(0.32, 0.02 - 0.085 * i, 0.045), "blanc_plaque")
		RemonteeKit.boite_en(w, Vector3(0.16, 0.05, 0.012), Vector3(0.26, 0.02 - 0.085 * i, 0.048), "vert_sortie")


## Deux poteaux jaunes contreventés en croix, tête en V sous la poutre, du côté intérieur du tapis d'arrivée (photo).
## [u du premier, écart entre les deux]
func _poteaux(n: Node3D, aval: bool, d: Array) -> void:
	const M: String = "jaune_rail_use"
	var y: float = lg.terrain(0.0 if aval else lg.longueur_h()) + 0.05
	var ht: float = lg.h_rail_gare() - 0.75
	var pied: Array = []
	for k in range(2):
		var a: Array = _lieu(aval, true, float(d[0]) + k * float(d[1]))
		var p: Vector3 = (a[0] as Vector3) - (a[1] as Vector3) * 1.32
		p.y = y
		pied.append(p)
		RemonteeKit.boite_en(n, Vector3(0.17, ht, 0.17), p + Vector3(0, ht * 0.5, 0), M)
		RemonteeKit.boite_en(n, Vector3(0.34, 0.03, 0.34), p + Vector3(0, 0.015, 0), M)
		var t: Vector3 = a[2]
		t.y = 0.0
		t = t.normalized()
		RemonteeKit.poutre(n, p + Vector3(0, ht, 0) - t * 0.24, p + Vector3(0, ht, 0) + t * 0.24, 0.17, 0.06, M)
		for s in [-1.0, 1.0]:
			RemonteeKit.poutre(n, p + Vector3(0, ht, 0) + t * 0.20 * s, p + Vector3(0, ht + 0.62, 0) + t * 0.36 * s, 0.08, 0.06, M)
		RemonteeKit.poutre(n, p + Vector3(0, ht + 0.66, 0) - t * 0.42, p + Vector3(0, ht + 0.66, 0) + t * 0.42, 0.14, 0.12, M)
	var u: Vector3 = ((pied[1] as Vector3) - (pied[0] as Vector3))
	RemonteeKit.poutre(n, (pied[0] as Vector3) + Vector3(0, ht * 0.70, 0), (pied[0] as Vector3) + u * 0.72, 0.08, 0.05, M)
	RemonteeKit.poutre(n, (pied[1] as Vector3) + Vector3(0, ht * 0.70, 0), (pied[1] as Vector3) - u * 0.72, 0.05, 0.08, M)
	# bas de la croix boulonné au sol
	for q in [0.28, 0.72]:
		RemonteeKit.boite_en(n, Vector3(0.20, 0.02, 0.20), (pied[0] as Vector3) + u * q + Vector3(0, 0.01, 0), M)


## Panneaux du quai d'arrivée du haut (vidéo d'arrivée) : « ARRIVÉE DESCENDEZ » pendu entre deux poteaux, face aux cabines, « SORTIE »
## dessous ; plaque jaune du ticket sur le poteau. Textes lus sur la vidéo, tailles et places ESTIMÉES.
func _panneaux_arrivee(n: Node3D) -> void:
	var a: Array = _lieu(false, true, 13.2)
	var o: Vector3 = a[1]
	var t: Vector3 = a[2]
	t = Vector3(t.x, 0.0, t.z).normalized()
	var c: Vector3 = (a[0] as Vector3) + o * 2.7
	c.y = lg.terrain(lg.longueur_h()) + 2.75
	for q in [[["ARRIVÉE", "DESCENDEZ"], 1.05, 0.50, 0.0, 0.0024, "blanc_plaque", Color(0.72, 0.10, 0.10)], [["SORTIE"], 0.62, 0.20, -0.42, 0.0016, "blanc_plaque", Color(0.12, 0.12, 0.12)],
			[["PRÉSENTATION", "DU TICKET", "OBLIGATOIRE"], 0.62, 0.46, -0.82, 0.0010, "jaune_rail_use", Color(0.62, 0.10, 0.08)]]:
		var w: Node3D = Node3D.new()
		w.transform = Transform3D(Basis(Vector3.UP.cross(t), Vector3.UP, t), c + Vector3(0, float(q[3]), 0))
		n.add_child(w)
		RemonteeKit.boite_en(w, Vector3(q[1], q[2], 0.03), Vector3.ZERO, String(q[5]))
		var l: Array = q[0]
		for z in [1.0, -1.0]:
			for i in l.size():
				var m: MeshInstance3D = RemonteeKit.texte_fige(w, String(l[i]), 64, float(q[4]), q[6])
				m.position = Vector3(0, float(q[2]) * (0.5 - (i + 0.5) / l.size()) * 0.86, 0.021 * z)
				m.rotation.y = 0.0 if z > 0.0 else PI
		if float(q[3]) == 0.0:
			for x in [-0.46, 0.46]:
				RemonteeKit.barre(w, Vector3(x, -1.0, 0), Vector3(x, 2.2, 0), 0.014, "acier_noir", 6)


## Pancarte pendue à la charpente, côté débarquement : deux ou trois lignes, celle du milieu en petit.
func _panneau(n: Node3D, aval: bool, t: Array) -> void:
	var a: Array = _lieu(aval, true, 14.6)
	var o: Vector3 = a[1]
	var c: Vector3 = (a[0] as Vector3) - o * 1.9 + Vector3(0, -0.55, 0)
	var vers: Vector3 = o                    # (lue du quai, de l'autre côté du tapis)
	var w: Node3D = Node3D.new()
	w.transform = Transform3D(Basis(Vector3.UP.cross(vers), Vector3.UP, vers), c)
	n.add_child(w)
	RemonteeKit.boite_en(w, Vector3(1.25, 0.42, 0.03), Vector3.ZERO, "blanc_plaque")
	for z in [1.0, -1.0]:
		for i in range(t.size()):
			var petit: bool = t.size() == 3 and i == 1
			var l: MeshInstance3D = RemonteeKit.texte_fige(w, String(t[i]), 64, 0.0011 if petit else 0.0018, Color(0.72, 0.10, 0.10))
			l.position = Vector3(0, lerpf(0.12, -0.12, float(i) / maxf(t.size() - 1.0, 1.0)), 0.021 * z)
			l.rotation.y = 0.0 if z > 0.0 else PI
	for x in [-0.55, 0.55]:
		RemonteeKit.barre(w, Vector3(x, 0.2, 0), Vector3(x, 1.75, 0), 0.012, "acier_noir", 6)


## Dernier appui du câble, dans la gare : [distance devant le nez, nombre de galets par brin]. Galets sous le câble, pendus
## à une poutre comme ceux du pylône d'entrée. Nombre d'après le reportage, place et support ESTIMÉS.
func _galets(n: Node3D, aval: bool, d: Array) -> void:
	var L: float = lg.longueur_h()
	var z: float = -float(d[0]) if aval else -L + float(d[0])
	var y: float = lg.y_cable(-z)
	var r: float = PyloneRemontee.R_GALET
	var k: int = int(d[1])
	var h: float = PyloneTripode.H_POUTRE
	RemonteeKit.boite_en(n, Vector3(lg.voie + 2.0 * PyloneTripode.X_JAMBE + 0.4, 0.34, 0.30), Vector3(0, y + h, z), "tole_brune")
	for montee in [true, false]:
		var x: float = lg._x_brin(montee)
		var ext: float = signf(x)
		var bas: float = -r - PyloneRemontee.R_CABLE
		RemonteeKit.boite_en(n, Vector3(0.14, h - bas + 0.10, 0.18), Vector3(x - ext * 0.46, y + (h + bas) * 0.5 - 0.10, z), "tole_brune")
		RemonteeKit.boite_en(n, Vector3(0.44, 0.12, 0.14), Vector3(x - ext * 0.28, y + bas - 0.05, z), "tole_brune")
		RemonteeKit.boite_en(n, Vector3(0.06, 0.16, 0.50 * k), Vector3(x - ext * 0.13, y + bas - 0.05, z), "tole_brune")
		for i in range(k):
			RemonteeKit.galet(n, Vector3(x, y + bas, z + (float(i) - 0.5 * (k - 1)) * 0.50), r, 0.10, "moyeu", "garniture", true)


## Barre anti-balancement : sur ressort, entre les deux voies, elle arrête la ligne si une cabine la heurte.
## [distance devant le nez, longueur, décalage vers la voie montante], hauteur ESTIMÉE.
func _barre(n: Node3D, aval: bool, d: Array) -> void:
	var sg: float = 1.0 if aval else -1.0
	var y: float = lg.terrain(0.0 if aval else lg.longueur_h())
	var x: float = signf(lg._x_brin(true)) * float(d[2])
	var z0: float = (0.0 if aval else -lg.longueur_h()) - sg * float(d[0])
	var z1: float = z0 - sg * float(d[1])
	for z in [z0, z1]:
		RemonteeKit.boite_en(n, Vector3(0.14, 1.9, 0.14), Vector3(x, y + 0.95, z), "jaune_rail_use")
		RemonteeKit.boite_en(n, Vector3(0.44, 0.14, 0.10), Vector3(x, y + 1.80, z), "jaune_rail_use")
	RemonteeKit.poutre(n, Vector3(x, y + 1.55, z0), Vector3(x, y + 1.55, z1), 0.08, 0.08, "jaune_rail_use")


## Poulie de ligne en tôle pleine (photos des deux gares) : voile rouge presque plat, trous ronds à bord roulé et fond sombre,
## cercle clair en retrait du bord, jante sombre épaisse, câble au fond de la gorge. Nombre et place des trous mesurés sur la
## photo du contrepoids redressée (trois trous à 0,77 rayon, un tous les 16 à 17°) ; ceux de la roue du bas : ESTIMÉS pareils.
const TROUS: int = 22
static var _roues: Dictionary = {}


static func poulie(g: Node3D, c: Vector3, R: float) -> void:
	if not _roues.has(R):
		_roues[R] = _maillages_roue(R)
	for e in _roues[R]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = e[0]
		mi.material_override = RemonteeKit.mat(e[1])
		mi.position = c
		g.add_child(mi)


## Surface de révolution autour de Y : `prof` = [rayon, hauteur], lue de l'axe vers le bord pour une face vue d'en dessous.
static func _tour(st: SurfaceTool, prof: Array, n: int, o: Vector3 = Vector3.ZERO) -> void:
	for k in range(prof.size() - 1):
		var a: Vector2 = prof[k]
		var b: Vector2 = prof[k + 1]
		var t: Vector2 = (b - a).normalized()
		for i in n:
			var u: Vector2 = Vector2.from_angle(TAU * i / n)
			var w: Vector2 = Vector2.from_angle(TAU * (i + 1) / n)
			var q: Array = []
			for e in [[a, u], [b, u], [b, w], [a, w]]:
				var p: Vector2 = e[0]
				var d: Vector2 = e[1]
				q.append([o + Vector3(d.x * p.x, p.y, d.y * p.x), Vector3(d.x * t.y, -t.x, d.y * t.y)])
			for m in [0, 2, 1, 0, 3, 2]:
				st.set_normal(q[m][1])
				st.add_vertex(q[m][0])


static func _maillages_roue(R: float) -> Array:
	const N: int = 88
	var o: Array = []
	var st: Dictionary = {}
	for m in ["rouge_roue", "cercle_roue", "jante_roue", "noir_mat"]:
		st[m] = SurfaceTool.new()
		(st[m] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var rt: float = 0.77 * R                 # cercle des trous
	var ra: float = 0.67 * R
	var rb: float = 0.87 * R
	var r0: float = 0.050 * R                # trou ; bord roulé jusqu'à r1
	var r1: float = 0.070 * R
	var y: float = -0.115                    # dessous du voile
	# moyeu, voile presque plat, puis le rouge au-delà du cercle clair
	_tour(st["rouge_roue"], [Vector2(0.0, y - 0.09), Vector2(0.30, y - 0.09), Vector2(0.34, y - 0.05), Vector2(0.36, y - 0.012), Vector2(ra, y)], N)
	_tour(st["rouge_roue"], [Vector2(rb, y), Vector2(0.938 * R, y), Vector2(0.944 * R, y - 0.010)], N)
	_tour(st["cercle_roue"], [Vector2(0.944 * R, y - 0.010), Vector2(0.950 * R, y - 0.022), Vector2(0.957 * R, y - 0.016), Vector2(0.962 * R, y + 0.004)], N)
	_tour(st["rouge_roue"], [Vector2(0.962 * R, y + 0.004), Vector2(R - 0.075, y + 0.018)], N)
	# jante : flasque du bas, gorge au câble, flasque du haut
	_tour(st["jante_roue"], [Vector2(R - 0.075, y + 0.018), Vector2(R - 0.070, y - 0.012), Vector2(R + 0.035, y - 0.012), Vector2(R + 0.055, y + 0.015), Vector2(R + 0.045, -0.060),
		Vector2(R - 0.020, -0.024), Vector2(R - 0.026, 0.0), Vector2(R - 0.020, 0.024), Vector2(R + 0.045, 0.060), Vector2(R + 0.055, 0.105), Vector2(R + 0.035, 0.127), Vector2(R - 0.070, 0.127), Vector2(R - 0.075, 0.097)], N)
	# dessus du voile, uni
	_tour(st["rouge_roue"], [Vector2(R - 0.075, 0.097), Vector2(0.36, 0.105), Vector2(0.30, 0.20), Vector2(0.0, 0.20)], N)
	# couronne percée
	var sr: SurfaceTool = st["rouge_roue"]
	for k in TROUS:
		var a: float = TAU * k / TROUS
		var ca: Vector2 = Vector2.from_angle(a) * rt
		var bord: Array = []
		for j in 4:                                       # secteur de la couronne, par le tour : bas, droite, haut, gauche
			for i in 6:
				var f: float = float(i) / 6.0
				var h: float = PI / TROUS
				var p: Vector2 = [Vector2(ra, lerpf(-h, h, f)), Vector2(lerpf(ra, rb, f), h), Vector2(rb, lerpf(h, -h, f)), Vector2(lerpf(rb, ra, f), -h)][j]
				bord.append(Vector2.from_angle(a + p.y) * p.x)
		var cercle: Array = []
		for p in bord:
			cercle.append(ca + ((p as Vector2) - ca).normalized() * r1)
		for i in bord.size():
			var i2: int = (i + 1) % bord.size()
			# (sens relevé sur l'aire : la face regarde en bas)
			for tri in [[bord[i], cercle[i], cercle[i2]], [bord[i], cercle[i2], bord[i2]]]:
				var t0: Vector2 = tri[0]
				var t1: Vector2 = tri[1]
				var t2: Vector2 = tri[2]
				if (t1 - t0).cross(t2 - t0) < 0.0:
					var z: Vector2 = t1
					t1 = t2
					t2 = z
				for p in [t0, t2, t1]:
					sr.set_normal(Vector3.DOWN)
					sr.add_vertex(Vector3((p as Vector2).x, y, (p as Vector2).y))
		# bord roulé vers le dedans, puis fond noir ; `_tour` va vers l'axe : le profil est lu du fond au bord
		var oc: Vector3 = Vector3(ca.x, 0, ca.y)
		_tour(sr, [Vector2(r0, y + 0.070), Vector2(r0 * 1.02, y + 0.030), Vector2(lerpf(r0, r1, 0.35), y + 0.008), Vector2(r1, y)], 18, oc)
		_tour(st["noir_mat"], [Vector2(0.0, y + 0.070), Vector2(r0, y + 0.070)], 14, oc)
	RemonteeKit.mat("rouge_roue").metallic_specular = 0.22      # (peinture mate : le ciel la délavait en rose)
	for m in st:
		o.append([(st[m] as SurfaceTool).commit(), m])
	return o
