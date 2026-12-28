extends RefCounted
## Signalisation de sécurité des pistes (21/12/2026 ; formes et sources : docs/SIGNALETIQUE.md) : triangle jaune de
## croisement en amont des pistes qui se coupent, triangle « téléski » en amont d'une ligne de téléski qui traverse, banderole
## RALENTIR avant l'arrivée sur une gare, « zone débutants » en haut des petites vertes d'un téléski, panneau hors-piste et
## avalanche en tête des itinéraires non sécurisés. Seulement là où la géométrie de la station leur donne une raison.
## Un maillage par panneau, matière de PanneauxAtlas.

const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")
const ToileVent: GDScript = preload("res://scripts/toile_vent.gd")
const CASE: float = 60.0
const PORTEE: float = 160.0
const EN_AMONT: float = 38.0             # distance du panneau au point signalé
const ECART: float = 130.0               # entre deux panneaux du même genre sur la même piste

var dir: RefCounted                      # PanneauxDirections : axes orientés, remontées, sol
var dom: DomaineSkiable
var compte: Dictionary = {}
var poses: Array = []                    # bancs : [genre, position, sens de descente, point signalé]
var _racine: Node3D
var _faits: Dictionary = {}


func _init(d: RefCounted) -> void:
	dir = d
	dom = d.dom


func construire() -> void:
	_racine = Node3D.new()
	_racine.name = "PanneauxSecurite"
	dom.add_child(_racine)
	var axes: Array = []
	var cases: Dictionary = {}           # Vector2i → [[piste, segment]]
	for ip in range(PistesDonnees.PISTES.size()):
		var pts: PackedVector2Array = PackedVector2Array()
		var haute: bool = int(PistesDonnees.PISTES[ip][1]) == PistesDonnees.HAUTE_MONTAGNE
		if (haute or String(PistesDonnees.PISTES[ip][0]) != "") and (dom._axes[ip] as PackedVector2Array).size() > 2:
			pts = dir._descente(ip)
		axes.append(pts)
		if haute:
			await dom._tranche()
			if dom._abandon:
				return
			continue                     # (pas de triangle de croisement en pleine montagne)
		for i in range(pts.size() - 1):
			var a: Vector2i = Vector2i((pts[i].min(pts[i + 1]) / CASE).floor())
			var b: Vector2i = Vector2i((pts[i].max(pts[i + 1]) / CASE).floor())
			for cx in range(a.x, mini(b.x, a.x + 4) + 1):
				for cy in range(a.y, mini(b.y, a.y + 4) + 1):
					var q: Vector2i = Vector2i(cx, cy)
					if not cases.has(q):
						cases[q] = []
					(cases[q] as Array).append([ip, i])
		await dom._tranche()
		if dom._abandon:
			return
	# croisements de pistes : axes qui se coupent franchement, loin de leurs bouts (un bout : une jonction, pas un croisement)
	var n: int = 0
	for q in cases:
		var l: Array = cases[q]
		for a in range(l.size()):
			for b in range(a + 1, l.size()):
				if l[a][0] == l[b][0]:
					continue
				var A: PackedVector2Array = axes[l[a][0]]
				var B: PackedVector2Array = axes[l[b][0]]
				var ia: int = l[a][1]
				var ib: int = l[b][1]
				var x: Variant = Geometry2D.segment_intersects_segment(A[ia], A[ia + 1], B[ib], B[ib + 1])
				if x == null:
					continue
				var ang: float = absf((A[ia + 1] - A[ia]).angle_to(B[ib + 1] - B[ib]))
				if ang < 0.6 or ang > PI - 0.6 or _pres_d_un_bout(A, x, 60.0) or _pres_d_un_bout(B, x, 60.0):
					continue
				_triangle("croisement", l[a][0], A, ia, x)
				_triangle("croisement", l[b][0], B, ib, x)
		n += 1
		if n % 16 == 0:
			await dom._tranche()
			if dom._abandon:
				return
	for rm in dir._remontees:
		var av: Vector2 = rm[2]
		var am: Vector2 = rm[3]
		if String(rm[1]) == "perche":
			# téléski qui traverse une piste
			var vus: Dictionary = {}
			for k in range(ceili(av.distance_to(am) / (CASE * 0.5)) + 1):
				var p: Vector2 = av.move_toward(am, k * CASE * 0.5)
				for e in cases.get(Vector2i((p / CASE).floor()), []):
					var cle: int = int(e[0]) * 100000 + int(e[1])
					if vus.has(cle):
						continue
					vus[cle] = true
					var A: PackedVector2Array = axes[e[0]]
					var x: Variant = Geometry2D.segment_intersects_segment(av, am, A[e[1]], A[e[1] + 1])
					if x == null or (x as Vector2).distance_to(av) < 40.0 or (x as Vector2).distance_to(am) < 40.0 or _pres_d_un_bout(A, x, 30.0):
						continue
					var ang: float = absf((am - av).angle_to(A[int(e[1]) + 1] - A[e[1]]))
					if ang > 0.35 and ang < PI - 0.35:
						_triangle("croisement_tk", e[0], A, e[1], x)
		await dom._tranche()
		if dom._abandon:
			return
	for ip in range(axes.size()):
		var A: PackedVector2Array = axes[ip]
		if A.is_empty():
			continue
		var c: int = int(PistesDonnees.PISTES[ip][1])
		var bas: Vector2 = A[A.size() - 1]
		var long: float = 0.0
		for i in range(A.size() - 1):
			long += A[i].distance_to(A[i + 1])
		if c == PistesDonnees.HAUTE_MONTAGNE:
			if dir._depart_equipe(A[0]):
				_hors_piste(A)
			_passages_raides(ip, A)
			await dom._tranche()
			if dom._abandon:
				return
			continue
		if long > 220.0 and int(dir._destination(bas)) >= 0 and (dir._remontees[dir._destination(bas)][2] as Vector2).distance_to(bas) < 90.0:
			var e: Array = _amont(A, A.size() - 2, bas, 70.0)
			if _libre("ralentir", 0, e[0], 90.0):
				_banderole("ralentir", e[0], e[1], bas, 0.0)
		if c == 0 and long < 700.0:
			for rm in dir._remontees:
				if String(rm[1]) == "perche" and (rm[3] as Vector2).distance_to(A[0]) < 80.0 and _libre("debutants", 0, A[0], 150.0):
					var e2: Array = _amont(A, 0, A[0] + (A[1] - A[0]) * 0.01, 0.0)
					_banderole("debutants", A[0] + (e2[1] as Vector2) * 14.0, e2[1], A[0], 64.0)
					break
		await dom._tranche()
		if dom._abandon:
			return


static func _pres_d_un_bout(A: PackedVector2Array, x: Vector2, r: float) -> bool:
	return A[0].distance_to(x) < r or A[A.size() - 1].distance_to(x) < r


func _libre(genre: String, ip: int, p: Vector2, ecart: float) -> bool:
	var cle: String = "%s%d" % [genre, ip]
	for q in _faits.get(cle, []):
		if (q as Vector2).distance_to(p) < ecart:
			return false
	if not _faits.has(cle):
		_faits[cle] = []
	(_faits[cle] as Array).append(p)
	return true


## Point de l'axe A à d mètres en amont de x (sur le segment i) et sens de la descente à cet endroit.
static func _amont(A: PackedVector2Array, i: int, x: Vector2, d: float) -> Array:
	var p: Vector2 = x
	while true:
		var l: float = p.distance_to(A[i])
		var t: Vector2 = (A[i + 1] - A[i]).normalized()
		if d <= l or i == 0:
			return [p - t * minf(d, l), t]
		d -= l
		p = A[i]
		i -= 1
	return [p, Vector2.RIGHT]


## Au bord droit de la piste, face à qui descend.
func _repere(p: Vector2, t: Vector2, y: float, dehors: float) -> Transform3D:
	var q: Vector2 = p + Vector2(-t.y, t.x) * (PistesDonnees.LARGEUR * 0.5 + dehors)
	return Transform3D(Basis.looking_at(Vector3(t.x, 0, t.y), Vector3.UP), Vector3(q.x, dir._sol(q) + y, q.y))


func _fini(l: RefCounted, genre: String, b: Transform3D, t: Vector2, x: Vector2) -> void:
	# (rien dans l'emprise d'une gare ou d'un édifice : PanneauxDirections.dans_bati)
	if dir.dans_bati(Vector2(b.origin.x, b.origin.z)):
		return
	_racine.add_child(l.noeud("Securite", PORTEE))
	compte[genre] = int(compte.get(genre, 0)) + 1
	poses.append([genre, b.origin, t, x])


func _triangle(genre: String, ip: int, A: PackedVector2Array, i: int, x: Vector2) -> void:
	var e: Array = _amont(A, i, x, EN_AMONT)
	if not _libre(genre, ip, e[0], ECART) or not dom.relief.dans_le_bloc((e[0] as Vector2).x, (e[0] as Vector2).y):
		return
	var b: Transform3D = _repere(e[0], e[1], 1.75, 1.0)
	var l: RefCounted = Atlas.Lot.new()
	l.barre(b.origin + Vector3(0, -2.6, 0), b.origin + Vector3(0, 0.30, 0), 0.05, 0.05, 3)
	l.triangle(b * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.03)), Atlas.rang(genre), 0.80)
	_fini(l, genre, b, e[1], x)


## Banderole de 2,7 × 0,9 m entre deux piquets, au bord droit ; `y0` : haut de sa bande dans les deux premières cases.
func _banderole(genre: String, p: Vector2, t: Vector2, x: Vector2, y0: float) -> void:
	if not dom.relief.dans_le_bloc(p.x, p.y):
		return
	var b: Transform3D = _repere(p, t, 1.35, 1.6)
	var l: RefCounted = Atlas.Lot.new()
	var toile: RefCounted = ToileVent.Lot.new()          # (toile tendue entre les piquets, gonflée par le vent)
	for s in [-1.0, 1.0]:
		var q: Vector3 = b * Vector3(s * 1.38, 0, 0)
		var y: float = dir._sol(Vector2(q.x, q.z))
		l.barre(Vector3(q.x, y - 0.7, q.z), Vector3(q.x, maxf(b.origin.y, y + 0.9) + 0.6, q.z), 0.05, 0.05, 3)
		toile.pan(b, Atlas.Lot, 0 if s < 0.0 else 1, Rect2(0.5 if s < 0.0 else 0.0, y0 + 0.5, 95.5, 63), 2, Rect2(10, 40, 24, 16), 2.70, 0.90, s)
	if not dir.dans_bati(Vector2(b.origin.x, b.origin.z)):
		_racine.add_child(toile.noeud("Toile", PORTEE, ToileVent.matiere_toile()))
	_fini(l, genre, b, t, x)


## Barre rocheuse, rimaye ou ressaut du relief sur un itinéraire de haute montagne : triangle DANGER au-dessus. Le terrain
## n'est pas retouché : c'est au skieur de contourner ou de descendre à pied.
const MARCHE_RAIDE: float = 12.0            # m de chute sur 4 m


func _passages_raides(ip: int, A: PackedVector2Array) -> void:
	for i in range(A.size() - 1):
		var n: int = maxi(1, int(A[i].distance_to(A[i + 1]) / 4.0))
		var u: int = 0
		while u < n:
			# (par bonds de 16 m : on ne regarde de près que là où ça tombe)
			var v: int = mini(u + 4, n)
			if absf(dir._sol(A[i].lerp(A[i + 1], float(u) / n)) - dir._sol(A[i].lerp(A[i + 1], float(v) / n))) > MARCHE_RAIDE * 0.7:
				for w in range(u, v):
					var x: Vector2 = A[i].lerp(A[i + 1], float(w) / n)
					if absf(dir._sol(x) - dir._sol(A[i].lerp(A[i + 1], float(w + 1) / n))) > MARCHE_RAIDE:
						var e: Array = _amont(A, i, x, 20.0)
						if _libre("danger", ip, e[0], 60.0) and dom.relief.dans_le_bloc((e[0] as Vector2).x, (e[0] as Vector2).y):
							var t: Vector2 = e[1]
							var q: Vector2 = (e[0] as Vector2) + Vector2(-t.y, t.x) * 3.0
							var b: Transform3D = Transform3D(Basis.looking_at(Vector3(t.x, 0, t.y), Vector3.UP), Vector3(q.x, dir._sol(q) + 1.75, q.y))
							var l: RefCounted = Atlas.Lot.new()
							l.barre(b.origin + Vector3(0, -2.6, 0), b.origin + Vector3(0, 0.30, 0), 0.05, 0.05, 3)
							l.triangle(b * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.03)), Atlas.rang("danger"), 0.80)
							_fini(l, "danger", b, t, x)
						break
			u = v


func _hors_piste(A: PackedVector2Array) -> void:
	var t: Vector2 = (A[1] - A[0]).normalized()
	if not dom.relief.dans_le_bloc(A[0].x, A[0].y) or not _libre("hors_piste", 0, A[0], 40.0):
		return
	var q: Vector2 = A[0] + Vector2(-t.y, t.x) * 4.0 + t * 3.0
	var b: Transform3D = Transform3D(Basis.looking_at(Vector3(t.x, 0, t.y), Vector3.UP), Vector3(q.x, dir._sol(q) + 1.5, q.y))
	var l: RefCounted = Atlas.Lot.new()
	l.barre(b.origin + Vector3(0, -2.3, 0), b.origin + Vector3(0, 1.0, 0), 0.06, 0.06, 5)
	l.plaque(b * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.035)), Atlas.rang("hors_piste"), 0.75, 1.0)
	l.triangle(b * Transform3D(Basis.IDENTITY, Vector3(0, 0.80, 0.035)), Atlas.rang("avalanche"), 0.62)
	_fini(l, "hors_piste", b, t, A[0])
