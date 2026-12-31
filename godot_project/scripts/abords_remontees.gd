extends RefCounted
## Abords des départs et des arrivées, d'après photos d'utilisateur du 25/12/2026 (référence seulement ; cotes ESTIMÉES
## sur ces photos, aucune relevée ; aucune inscription de marque) :
##   borne_forfait()    borne de contrôle sur mât galvanisé, corps gris à bas rouge, deux tubes en U pendus ;
##   portique_sortie()  tourniquet de sortie galvanisé sur un poteau à matelas orange, deux cordes jusqu'à un piquet.
## Décor seul, sans collision, posé HORS du couloir d'attente, de la trace et du chemin des sièges. Hors Tignes –
## Val d'Isère. `sol` : hauteur du sol en (x, z) dans le repère du nœud (Callable ; gare à quai : zéro).

const PORTEE_DETAIL: float = 110.0
const H_POTEAU: float = 1.10             # m, poteau de bois hors neige — ESTIMÉ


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
