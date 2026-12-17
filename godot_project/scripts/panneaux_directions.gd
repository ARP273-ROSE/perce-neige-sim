extends RefCounted
## Panneaux indicateurs aux départs et aux croisements de pistes (photos prises sur place le 15/12/2026) : poteau
## gris, matelas orange au pied, flèches en bois à bord sombre empilées, une par piste qui part de là, pointée dans
## le sens de sa descente ; fond de la couleur de la piste (jaune pour une piste sans couleur : liaison), nom en
## noir (blanc sur une noire). Aucun logo ni marque : le nom de la piste en texte simple.
## Posés d'après PistesDonnees seulement : un panneau par groupe de hauts de pistes voisins (départs), avec en plus
## les pistes dont l'axe passe tout près (croisement, continuation). Cotes ESTIMÉES sur les photos.
## Pas de collision (comme les panneaux ronds), pas de repose sur le sol fin : le poteau descend sous le sol.

const R_GROUPE: float = 35.0          # hauts de pistes réunis sous un même panneau
const R_CROISEMENT: float = 20.0      # piste dont l'axe passe à moins de cette distance : sa flèche aussi
const MAX_FLECHES: int = 6
const L_FLECHE: float = 1.30
const H_FLECHE: float = 0.26
const PAS_FLECHE: float = 0.32
const Y_BAS: float = 2.0              # dessous de la flèche du bas, au-dessus du sol
const ENFONCE: float = 1.5
const PORTEE: float = 450.0           # distance d'affichage (m) ; les noms à 120 m
const COULEURS: Array = [Color(0.12, 0.55, 0.22), Color(0.10, 0.36, 0.82), Color(0.82, 0.12, 0.10), Color(0.10, 0.10, 0.10)]
const JAUNE: Color = Color(0.96, 0.80, 0.12)
const ORANGE: Color = Color(1.0, 0.55, 0.10)  # haute montagne (couleur 5), l'orange de la carte des pistes ; nom en noir

var dom: DomaineSkiable
var n_panneaux: int = 0
var _mats: Dictionary = {}


func _init(d: DomaineSkiable) -> void:
	dom = d


func _mat(c: Color) -> StandardMaterial3D:
	var k: String = c.to_html()
	if not _mats.has(k):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.6
		_mats[k] = m
	return _mats[k]


func _sol(p: Vector2) -> float:
	var r: ReliefBuilder = dom.relief
	return r.hauteur_sol_ref(p.x, p.y) if r.has_method("hauteur_sol_ref") else r.hauteur_sol(p.x, p.y)


## Flèches du panneau : [nom, couleur, direction (Vector2 unitaire, vers l'aval de la piste)].
func construire() -> void:
	var racine: Node3D = Node3D.new()
	racine.name = "PanneauxDirections"
	dom.add_child(racine)
	var hauts: Array = []                  # [point, direction, indice de piste]
	for ip in range(PistesDonnees.PISTES.size()):
		var nom: String = String(PistesDonnees.PISTES[ip][0])
		var pts: PackedVector2Array = dom._axes[ip]
		if nom == "" or pts.size() < 2 or not dom.relief.dans_le_bloc(pts[0].x, pts[0].y):
			continue
		var debut: bool = _sol(pts[0]) >= _sol(pts[pts.size() - 1])
		var a: Vector2 = pts[0] if debut else pts[pts.size() - 1]
		var b: Vector2 = pts[1] if debut else pts[pts.size() - 2]
		if a.distance_to(b) < 0.5:
			continue
		hauts.append([a, (b - a).normalized(), ip])
	var groupes: Array = []                # [centre, [hauts]]
	for h in hauts:
		var mis: bool = false
		for gr in groupes:
			if (gr[0] as Vector2).distance_to(h[0]) < R_GROUPE:
				(gr[1] as Array).append(h)
				mis = true
				break
		if not mis:
			groupes.append([h[0], [h]])
	var k: int = 0
	for gr in groupes:
		k += 1
		if k % 8 == 0:
			await dom._tranche()
			if dom._abandon:
				return
		var c: Vector2 = gr[0]
		var fleches: Array = []
		var noms: Dictionary = {}
		for h in gr[1]:
			var ip: int = h[2]
			var nom: String = String(PistesDonnees.PISTES[ip][0])
			if not noms.has(nom):
				noms[nom] = true
				fleches.append([nom, int(PistesDonnees.PISTES[ip][1]), h[1]])
		# croisements : pistes dont l'axe passe tout près sans y commencer, dans le sens de leur descente
		for ip in range(PistesDonnees.PISTES.size()):
			var nom2: String = String(PistesDonnees.PISTES[ip][0])
			if nom2 == "" or noms.has(nom2) or not (dom._cadres[ip] as Rect2).has_point(c):
				continue
			var pts: PackedVector2Array = dom._axes[ip]
			for i in range(pts.size() - 1):
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(c, pts[i], pts[i + 1])
				if q.distance_to(c) < R_CROISEMENT and pts[i].distance_to(pts[i + 1]) > 0.5:
					var t: Vector2 = (pts[i + 1] - pts[i]).normalized()
					if _sol(pts[i + 1]) > _sol(pts[i]):
						t = -t
					noms[nom2] = true
					fleches.append([nom2, int(PistesDonnees.PISTES[ip][1]), t])
					break
			if fleches.size() >= MAX_FLECHES:
				break
		# poteau au bord de la piste du premier départ (demi-largeur damée + 2 m), côté gauche en descendant
		var d0: Vector2 = fleches[0][2]
		var pos: Vector2 = c + Vector2(d0.y, -d0.x) * (PistesDonnees.LARGEUR * 0.5 + 2.0)
		if not dom.relief.dans_le_bloc(pos.x, pos.y):
			continue
		_poteau(racine, Vector3(pos.x, _sol(pos), pos.y), fleches.slice(0, MAX_FLECHES))
	dom.n_panneaux_directions = n_panneaux


func _poteau(racine: Node3D, p: Vector3, fleches: Array) -> void:
	var n: Node3D = Node3D.new()
	n.name = "Panneau%d" % n_panneaux
	n.position = p
	racine.add_child(n)
	n_panneaux += 1
	var h: float = Y_BAS + PAS_FLECHE * fleches.size() + 0.25
	RemonteeKit.cylindre(n, 0.05, 0.05, h + ENFONCE, Transform3D(Basis.IDENTITY, Vector3(0, (h - ENFONCE) * 0.5, 0)), "peinture_gris", 8)
	RemonteeKit.cylindre(n, 0.20, 0.20, 1.9, Transform3D(Basis.IDENTITY, Vector3(0, 0.65, 0)), "mousse_orange", 12)
	var textes: Array = []
	for i in range(fleches.size()):
		var f: Array = fleches[i]
		var d: Vector2 = f[2]
		var ex: Vector3 = Vector3(d.x, 0, d.y)
		var ez: Vector3 = Vector3(-d.y, 0, d.x)
		var bas: Basis = Basis(ex, Vector3.UP, ez)
		var y: float = Y_BAS + PAS_FLECHE * (fleches.size() - 1 - i) + H_FLECHE * 0.5
		var o: Vector3 = Vector3(0, y, 0) + ex * (L_FLECHE * 0.5 - 0.15)
		var coul: int = f[1]
		var fond: Color = COULEURS[coul] if coul >= 0 and coul < 4 else (ORANGE if coul == PistesDonnees.HAUTE_MONTAGNE else JAUNE)
		# planche de bois à bord sombre, pointe en biais au bout (côté destination), fond coloré des deux côtés
		RemonteeKit.boite(n, Vector3(L_FLECHE - 0.12, H_FLECHE, 0.045), Transform3D(bas, o - ex * 0.06), "bois_fonce")
		RemonteeKit.boite(n, Vector3(0.19, 0.19, 0.045), Transform3D(bas * Basis(Vector3.BACK, PI * 0.25), o + ex * (L_FLECHE * 0.5 - 0.12)), "bois_fonce")
		for s in [-1.0, 1.0]:
			var face: MeshInstance3D = RemonteeKit.boite(n, Vector3(L_FLECHE - 0.26, H_FLECHE - 0.07, 0.01), Transform3D(bas, o - ex * 0.06 + ez * s * 0.026), "bois_fonce")
			face.material_override = _mat(fond)
			textes.append([String(f[0]), Transform3D(bas.rotated(Vector3.UP, 0.0 if s > 0.0 else PI), o - ex * 0.06 + ez * s * 0.033),
				Color(0.95, 0.95, 0.95) if coul == 3 else Color(0.05, 0.05, 0.05)])
	MeshMerge.merge(n, [], "Panneau")
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visibility_range_end = PORTEE
	for t in textes:
		var nom: String = t[0]
		var px: float = minf(0.0026, (L_FLECHE - 0.40) / (maxf(nom.length(), 1) * 0.62 * 48.0))
		var mi: MeshInstance3D = RemonteeKit.texte_fige(n, nom, 48, px, t[2])
		mi.transform = t[1]
		mi.visibility_range_end = 120.0
