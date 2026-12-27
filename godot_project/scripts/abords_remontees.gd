extends RefCounted
## Abords des départs et des arrivées, d'après photos d'utilisateur du 25/12/2026 (référence seulement ; cotes ESTIMÉES
## sur ces photos, aucune relevée ; aucune inscription de marque) :
##   corde()            corde de chanvre sur poteaux de bois carrés à platine d'acier ;
##   banderole()        banderole bleue à chevrons blancs et liseré blanc, sur piquets rouges à tête orange ;
##   borne_forfait()    borne de contrôle sur mât galvanisé, corps gris à bas rouge, deux tubes en U pendus ;
##   portique_sortie()  tourniquet de sortie galvanisé sur un poteau à matelas orange, deux cordes jusqu'à un piquet.
## Décor seul, sans collision, posé HORS du couloir d'attente, de la trace et du chemin des sièges. Hors Tignes –
## Val d'Isère. `sol` : hauteur du sol en (x, z) dans le repère du nœud (Callable ; gare à quai : zéro).

const PORTEE_DETAIL: float = 110.0
const H_POTEAU: float = 1.10             # m, poteau de bois hors neige — ESTIMÉ
const H_BANDE: float = 0.32              # m, hauteur de la banderole — ESTIMÉ
const PAS_CHEVRON: float = 0.42          # m — ESTIMÉ


static func hors_tignes() -> bool:
	return DonneesStation.id_station != "" and DonneesStation.id_station != "tignes-val-disere"


static func a_plat(_x: float, _z: float) -> float:
	return 0.0


static func _limiter(g: Node3D, n0: int) -> void:
	for i in range(n0, g.get_child_count()):
		var mi: GeometryInstance3D = g.get_child(i) as GeometryInstance3D
		if mi != null:
			mi.visibility_range_end = PORTEE_DETAIL
			mi.visibility_range_end_margin = 10.0


static func _pied(sol: Callable, p: Vector2) -> Vector3:
	return Vector3(p.x, float(sol.call(p.x, p.y)), p.y)


static func _poteau_bois(g: Node3D, o: Vector3) -> void:
	RemonteeKit.boite_en(g, Vector3(0.12, H_POTEAU + 0.4, 0.12), o + Vector3(0, (H_POTEAU - 0.4) * 0.5, 0), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(0.34, 0.02, 0.34), o + Vector3(0, 0.02, 0), "galva")


static func _corde_pendante(g: Node3D, a: Vector3, b: Vector3, fleche: float) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	for i in range(7):
		var u: float = i / 6.0
		pts.append(a.lerp(b, u) - Vector3(0, fleche * 4.0 * u * (1.0 - u), 0))
	RemonteeKit.tube(g, pts, 0.016, "corde_chanvre", 5)


## Corde sur poteaux de bois, le long des points `pts` (x, z).
static func corde(g: Node3D, pts: Array, sol: Callable) -> void:
	var n0: int = g.get_child_count()
	var avant: Vector3 = Vector3.ZERO
	for i in range(pts.size()):
		var o: Vector3 = _pied(sol, pts[i])
		_poteau_bois(g, o)
		var h: Vector3 = o + Vector3(0, H_POTEAU - 0.12, 0)
		if i > 0:
			_corde_pendante(g, avant, h, 0.14)
		avant = h
	_limiter(g, n0)


## Banderole à chevrons de a à b (x, z), un piquet tous les 2,2 m environ ; les chevrons pointent vers b.
static func banderole(g: Node3D, a: Vector2, b: Vector2, sol: Callable) -> void:
	var n0: int = g.get_child_count()
	var l: float = a.distance_to(b)
	var n: int = maxi(1, int(round(l / 2.2)))
	var y_bas: float = 0.62
	for i in range(n + 1):
		var o: Vector3 = _pied(sol, a.lerp(b, float(i) / n))
		RemonteeKit.barre(g, o + Vector3(0, -0.3, 0), o + Vector3(0, 1.35, 0), 0.013, "rouge_val", 5)
		RemonteeKit.cylindre(g, 0.032, 0.032, 0.11, Transform3D(Basis.IDENTITY, o + Vector3(0, 1.40, 0)), "mousse_orange", 8)
		if i == n:
			break
		var o2: Vector3 = _pied(sol, a.lerp(b, float(i + 1) / n))
		var p0: Vector3 = o + Vector3(0, y_bas + H_BANDE * 0.5, 0)
		var p1: Vector3 = o2 + Vector3(0, y_bas + H_BANDE * 0.5, 0)
		var d: Vector3 = (p1 - p0)
		var lt: float = d.length()
		var z: Vector3 = d / lt
		var x: Vector3 = Vector3.UP.cross(z).normalized()
		var bs: Basis = Basis(x, z.cross(x), z)
		var mil: Vector3 = (p0 + p1) * 0.5
		RemonteeKit.boite(g, Vector3(0.008, H_BANDE, lt), Transform3D(bs, mil), "filet_bleu")
		for sy in [-1.0, 1.0]:
			RemonteeKit.boite(g, Vector3(0.012, 0.03, lt), Transform3D(bs, mil + bs.y * sy * (H_BANDE * 0.5 - 0.015)), "blanc_plaque")
		# chevrons blancs : deux barrettes en V couché, plus épaisses que la toile (visibles des deux faces)
		var nc: int = maxi(1, int(lt / PAS_CHEVRON))
		for k in range(nc):
			var c: Vector3 = p0 + z * lt * (float(k) + 0.5) / nc
			for sy2 in [-1.0, 1.0]:
				var br: Basis = bs * Basis(Vector3.RIGHT, sy2 * 0.85)
				RemonteeKit.boite(g, Vector3(0.014, 0.05, 0.19), Transform3D(br, c + bs.y * sy2 * 0.062 - z * 0.035), "blanc_plaque")
	_limiter(g, n0)


## Borne de forfait, pied en o, lecteur tourné de rot_y depuis +Z (vers le skieur qui arrive).
static func borne_forfait(g: Node3D, o: Vector3, rot_y: float) -> void:
	var n0: int = g.get_child_count()
	var b: Basis = Basis(Vector3.UP, rot_y)
	var xf: Transform3D = Transform3D(b, o)
	RemonteeKit.boite(g, Vector3(0.10, 2.75, 0.10), xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.08, 0)), "galva")
	RemonteeKit.boite(g, Vector3(0.34, 0.16, 0.20), xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.38, 0)), "galva")
	# corps gris arrondi, bas rouge, petit écran sombre
	RemonteeKit.coussin(g, Vector3(0.40, 0.72, 0.30), xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.12, 0.20)), "alu_pince", 0.08)
	RemonteeKit.coussin(g, Vector3(0.34, 0.36, 0.26), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.58, 0.20)), "cabine_rouge", 0.06)
	RemonteeKit.boite(g, Vector3(0.16, 0.10, 0.01), xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.30, 0.352)), "noir_mat")
	# deux tubes en U pendus à la tête du mât, de part et d'autre du corps
	for sx in [-1.0, 1.0]:
		var pts: PackedVector3Array = PackedVector3Array()
		var xu: float = sx * 0.16
		pts.append(xf * Vector3(xu, 2.36, -0.06))
		pts.append(xf * Vector3(xu, 0.62, -0.06))
		for i in range(1, 8):
			var a: float = PI * i / 8.0
			pts.append(xf * Vector3(xu, 0.62 - 0.22 * sin(a), 0.16 - 0.22 * cos(a)))
		pts.append(xf * Vector3(xu, 0.62, 0.38))
		pts.append(xf * Vector3(xu, 2.36, 0.38))
		RemonteeKit.tube(g, pts, 0.030, "galva", 6)
		RemonteeKit.barre(g, xf * Vector3(xu, 2.36, -0.06), xf * Vector3(xu, 2.36, 0.38), 0.030, "galva", 6)
	_limiter(g, n0)


## Portique de tourniquets de sortie : pied en o, second montant du côté `vers` (signe en X), passage dans l'axe Z ; cordes jusqu'à un piquet de bois en `piquet`.
static func portique_sortie(g: Node3D, o: Vector3, piquet: Vector3, vers: float = -1.0) -> void:
	var n0: int = g.get_child_count()
	# poteau porteur à matelas orange, cadre galvanisé, traverse haute
	RemonteeKit.boite_en(g, Vector3(0.12, 2.6, 0.12), o + Vector3(0, 0.9, 0), "galva")
	RemonteeKit.coussin(g, Vector3(0.34, 1.5, 0.34), Transform3D(Basis.IDENTITY, o + Vector3(0, 0.80, 0)), "mousse_orange", 0.07)
	var l: float = 0.95 * -vers
	RemonteeKit.boite_en(g, Vector3(0.08, 2.5, 0.08), o + Vector3(-l, 0.85, 0), "galva")
	RemonteeKit.boite_en(g, Vector3(absf(l) + 0.08, 0.08, 0.08), o + Vector3(-l * 0.5, 2.06, 0), "galva")
	# tourniquet : axe vertical au milieu, trois peignes de quatre bras
	var ax: Vector3 = o + Vector3(-l * 0.5, 0, 0)
	RemonteeKit.barre(g, ax + Vector3(0, 0.25, 0), ax + Vector3(0, 2.02, 0), 0.035, "galva", 8)
	for k in range(3):
		var a: float = TAU * k / 3.0 + 0.5
		var u: Vector3 = Vector3(cos(a), 0, sin(a))
		for j in range(4):
			var y: float = 0.55 + 0.36 * j
			RemonteeKit.barre(g, ax + Vector3(0, y, 0), ax + Vector3(0, y, 0) + u * (absf(l) * 0.5 - 0.07), 0.024, "galva", 6)
	# deux cordes du poteau au piquet de bois
	_poteau_bois(g, piquet)
	for h in [0.55, H_POTEAU - 0.12]:
		_corde_pendante(g, o + Vector3(0, h + 0.1, 0), piquet + Vector3(0, h, 0), 0.10)
	_limiter(g, n0)


## Abords du départ d'un téléski : `xb`, `zq` : axe et point du départ ; `sx` : côté extérieur ; `c_ext` : bord
## extérieur du couloir d'attente (qui va de zq − 0,5 à zq + 9) ; `x_cab` : écart de la cabane à l'axe. Tout est posé
## à l'extérieur du couloir, au-delà de son bord, jamais du côté du brin de retour.
static func depart_teleski(g: Node3D, xb: float, zq: float, sx: float, c_ext: float, x_cab: float, sol: Callable) -> void:
	# borne de forfait à l'entrée du couloir, contre son bord extérieur
	var pb: Vector2 = Vector2(c_ext + sx * 0.40, zq + 8.3)
	borne_forfait(g, _pied(sol, pb), 0.0)
	# cordes sur poteaux de bois : entonnoir qui ramène vers l'entrée
	corde(g, [Vector2(c_ext + sx * 0.25, zq + 9.4), Vector2(c_ext + sx * 1.3, zq + 11.6), Vector2(c_ext + sx * 2.6, zq + 13.6)], sol)
	# banderole à chevrons : du bout des cordes jusque devant la cabane (les chevrons pointent vers l'entrée)
	banderole(g, Vector2(xb + sx * (x_cab + 1.6), zq + 5.4), Vector2(c_ext + sx * 2.75, zq + 13.75), sol)
