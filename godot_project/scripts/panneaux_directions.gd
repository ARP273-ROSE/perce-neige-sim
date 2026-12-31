extends RefCounted
## Mâts de directions aux départs, aux croisements de pistes et aux arrivées de remontées (photos prises sur place les 15 et
## 21/12/2026) : poteau à matelas bordeaux lacé, flèches blanches à cadre sombre et pointe de bois empilées, une par piste qui
## part de là, pointée dans le sens de sa descente. Sur chaque flèche : la remontée où mène la piste (la plus proche de son
## bas), son pictogramme, puis une languette de la couleur de la piste avec son nom ; sans remontée en bas, le nom de la
## piste. Flèche bleue à lettres jaunes quand on change de secteur ; chapeau « secteur … ». Aucun logo ni marque.
## Tout vient des données de la station. Textes et couleurs : UN atlas dessiné une fois ; par mât, un maillage pour le bois et
## un pour les faces. Cotes ESTIMÉES sur les photos. Pas de collision, pas de repose sur le sol fin : le poteau descend
## sous le sol.

const Atlas: GDScript = preload("res://scripts/panneaux_atlas.gd")
const R_GROUPE: float = 35.0          # hauts de pistes réunis sous un même panneau
const R_CROISEMENT: float = 20.0      # piste dont l'axe passe à moins de cette distance : sa flèche aussi
const R_ARRIVEE: float = 45.0         # arrivée de remontée sans mât proche : le sien, si une piste passe à moins de
const R_DESTINATION: float = 160.0    # remontée dont le départ est à moins de cette distance du bas de la piste
const MAX_FLECHES: int = 6
const L_FLECHE: float = 1.45
const H_FLECHE: float = 0.235
const PAS_FLECHE: float = 0.285
const Y_BAS: float = 2.15             # dessous de la flèche du bas, au-dessus du sol (au-dessus du matelas)
const ENFONCE: float = 1.5
const PORTEE: float = 450.0           # distance d'affichage (m) ; les faces à 130 m
const PORTEE_FACES: float = 130.0
const PART: float = 0.70              # part de la destination dans la bande d'une flèche ; le reste : la languette
const COULEURS: Array = [Color(0.10, 0.50, 0.20), Color(0.06, 0.28, 0.72), Color(0.78, 0.09, 0.09), Color(0.07, 0.07, 0.08)]
const JAUNE: Color = Color(0.96, 0.80, 0.12)
const ORANGE: Color = Color(1.0, 0.55, 0.10)  # haute montagne (couleur 5), l'orange de la carte des pistes ; nom en noir

var dom: DomaineSkiable
var n_panneaux: int = 0
var mats: Array = []                  # bancs : [position, flèches]
var _bandes: Array = []               # atlas : [genre, texte, pictogramme, languette, couleur]
var _rangs: Dictionary = {}
var _grille: Vector2i = Vector2i.ONE
var _mat_faces: StandardMaterial3D = null
var _remontees: Array = []            # [nom, pictogramme, aval, amont]


func _init(d: DomaineSkiable) -> void:
	dom = d


func _sol(p: Vector2) -> float:
	var r: ReliefBuilder = dom.relief
	return r.hauteur_sol_ref(p.x, p.y) if r.has_method("hauteur_sol_ref") else r.hauteur_sol(p.x, p.y)


static func couleur(c: int) -> Color:
	return COULEURS[c] if c >= 0 and c < 4 else (ORANGE if c == PistesDonnees.HAUTE_MONTAGNE else JAUNE)


## Emprises bâties où rien ne se plante (panneaux, jalons, cordes, banderoles) : gares des remontées (du nez à l'arrière,
## voies et quais) et pièces des édifices de la station (halles, terrasses, tours : annexe des édifices). Un panneau
## « hors piste » se dressait dans la halle d'une gare d'altitude dont la piste longe le bâtiment (26/12/2026).
## [[centre, rayon, [[centre, axe, demi-longueur sur l'axe, demi-largeur, bas, haut (NAN : toute hauteur)]…]]…]
var _bati: Array = []
var _bati_pret: bool = false
const MARGE_BATI: float = 1.5


func _preparer_bati() -> void:
	_bati_pret = true
	for D in RemonteesDonnees.LIGNES:
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		if a.distance_to(b) < 1.0:
			continue
		var u: Vector2 = (b - a).normalized()
		var lg: float = LigneRemontee.l_gare_pour(String(D["famille"])) + 2.0
		var hl: float = float(D["voie"]) * 0.5 + 3.5
		a += u * float(DonneesStation.table("AVANCES_AVAL").get(String(D["cle"]), 0.0))
		b -= u * float(DonneesStation.table("RECULS_AMONT").get(String(D["cle"]), 0.0))
		if String(D["famille"]).begins_with("perche"):
			# file d'attente et son entrée évasée (ParcoursDepart) : aucun jalon ni panneau de piste dedans
			var dr: Vector2 = Vector2(-u.y, u.x) * (1.0 if bool(D.get("sens_droite", true)) else -1.0)
			var ce: Vector2 = a - u * 9.0 + dr * (float(D["voie"]) * 0.5 + 3.0)
			_bati.append([ce, 13.0, [[ce, u, 10.0, 4.2, NAN, NAN]]])
		for bout in [[a, -u], [b, u]]:
			var c: Vector2 = (bout[0] as Vector2) + (bout[1] as Vector2) * (lg * 0.5 - 1.5)
			_bati.append([c, Vector2(lg * 0.5 + 1.5, hl).length(), [[c, u, lg * 0.5 + 1.5, hl, NAN, NAN]]])
	if ResourceLoader.exists("res://cimes/edifices_domaine.gd"):
		_bati.append_array(load("res://cimes/edifices_domaine.gd").emprises(func(x: float, z: float) -> float: return _sol(Vector2(x, z))))


## Le point est-il dans l'emprise d'une gare ou d'un édifice (pièce ni enterrée sous lui, ni à plus de 12 m au-dessus) ?
func dans_bati(q: Vector2, marge: float = MARGE_BATI) -> bool:
	if not _bati_pret:
		_preparer_bati()
	var y: float = NAN
	for g in _bati:
		if q.distance_to(g[0]) > float(g[1]) + marge:
			continue
		for r in g[2]:
			var v: Vector2 = q - (r[0] as Vector2)
			var u: Vector2 = r[1]
			if absf(v.dot(u)) > float(r[2]) + marge or absf(v.dot(Vector2(-u.y, u.x))) > float(r[3]) + marge:
				continue
			if is_nan(float(r[4])):
				return true
			if is_nan(y):
				y = _sol(q)
			if float(r[5]) > y - 1.0 and float(r[4]) < y + 12.0:
				return true
	return false


static func remontees() -> Array:
	var out: Array = []
	for D in RemonteesDonnees.LIGNES:
		var f: String = String(D["famille"])
		var g: String = "perche" if f.begins_with("perche") else ("siege" if f.begins_with("siege") else "cabine")
		var a: Vector2 = RemonteesDomaine.monde(float(D["aval"][0]), float(D["aval"][1]))
		var b: Vector2 = RemonteesDomaine.monde(float(D["amont"][0]), float(D["amont"][1]))
		# (télésiège qui passe une crête : on part des deux gares, on arrive au sommet)
		var haut: Vector2 = LigneRemontee.TelesiegeCrete.point(D, a, b)
		out.append([String(D["nom"]), g, a, haut])
		if haut != b:
			out.append([String(D["nom"]), g, b, haut])
	return out


## Axe de la piste ip, de haut en bas.
func _descente(ip: int) -> PackedVector2Array:
	var pts: PackedVector2Array = (dom._axes[ip] as PackedVector2Array).duplicate()
	if _sol(pts[0]) < _sol(pts[pts.size() - 1]):
		pts.reverse()
	return pts


## Remontée la plus proche du bas de la piste (indice dans _remontees), -1 si aucune à R_DESTINATION. Jamais celle qui
## amène ici (son arrivée est à la tête de la piste) quand une autre part aussi près.
func _destination(bas: Vector2) -> int:
	var mieux: int = -1
	var dm: float = R_DESTINATION
	for k in range(_remontees.size()):
		var d: float = (_remontees[k][2] as Vector2).distance_to(bas)
		if d < dm:
			dm = d
			mieux = k
	return mieux


static func _secteur(p: Vector2) -> String:
	var mieux: String = ""
	var dm: float = INF
	for e in DomaineSkiable._points_secteurs():
		var d: float = (e[1] as Vector2).distance_squared_to(p)
		if d < dm:
			dm = d
			mieux = e[0]
	return mieux


func _bande(e: Array) -> int:
	var k: String = str(e)
	if not _rangs.has(k):
		_rangs[k] = _bandes.size()
		_bandes.append(e)
	return _rangs[k]


## Flèche d'une piste : [bande d'atlas, direction].
func _fleche_piste(ip: int, dir: Vector2) -> Array:
	var nom: String = DomaineSkiable.nom_affiche(String(PistesDonnees.PISTES[ip][0]))
	var c: int = int(PistesDonnees.PISTES[ip][1])
	var pts: PackedVector2Array = _descente(ip)
	var r: int = _destination(pts[pts.size() - 1])
	var e: Array = ["piste", nom, "", "", c]
	if r >= 0:
		e = ["piste", String(_remontees[r][0]), String(_remontees[r][1]), nom, c]
	return [_bande(e), dir, r]


## Itinéraire de haute montagne : un mât (flèche orange) seulement là où l'on arrive de la station, à moins de 150 m d'une
## arrivée de remontée ; un sommet ou un refuge isolé n'en porte pas.
func _depart_equipe(q: Vector2) -> bool:
	for rm in _remontees:
		if (rm[3] as Vector2).distance_to(q) < 150.0:
			return true
	return false


func construire() -> void:
	var racine: Node3D = Node3D.new()
	racine.name = "PanneauxDirections"
	dom.add_child(racine)
	_remontees = remontees()
	_mat_faces = Atlas.matiere_vide("atlas_directions")
	var hauts: Array = []                  # [point, direction, indice de piste]
	for ip in range(PistesDonnees.PISTES.size()):
		var nom: String = String(PistesDonnees.PISTES[ip][0])
		if nom == "" or (dom._axes[ip] as PackedVector2Array).size() < 2:
			continue
		var pts: PackedVector2Array = _descente(ip)
		if not dom.relief.dans_le_bloc(pts[0].x, pts[0].y) or pts[0].distance_to(pts[1]) < 0.5:
			continue
		if int(PistesDonnees.PISTES[ip][1]) == PistesDonnees.HAUTE_MONTAGNE and not _depart_equipe(pts[0]):
			continue
		hauts.append([pts[0], (pts[1] - pts[0]).normalized(), ip])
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
	# arrivées de remontées sans mât proche : au point de piste le plus près
	for rm in _remontees:
		var pr: Vector2 = rm[3]
		var libre: bool = dom.relief.dans_le_bloc(pr.x, pr.y)
		for gr in groupes:
			libre = libre and (gr[0] as Vector2).distance_to(pr) > R_ARRIVEE * 1.4
		if not libre:
			continue
		var q: Vector2 = dom.sur_piste(pr, R_ARRIVEE)
		if q != pr or not dom.hors_piste(Vector3(pr.x, 0, pr.y)):
			groupes.append([q, []])
	var a_poser: Array = []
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
			var nom: String = String(PistesDonnees.PISTES[h[2]][0])
			if not noms.has(nom):
				noms[nom] = true
				fleches.append(_fleche_piste(h[2], h[1]))
		# croisements : pistes dont l'axe passe tout près sans y commencer, dans le sens de leur descente
		var rayon: float = R_CROISEMENT if not (gr[1] as Array).is_empty() else R_ARRIVEE
		for ip in range(PistesDonnees.PISTES.size()):
			var nom2: String = String(PistesDonnees.PISTES[ip][0])
			if nom2 == "" or noms.has(nom2) or int(PistesDonnees.PISTES[ip][1]) == PistesDonnees.HAUTE_MONTAGNE or not (dom._cadres[ip] as Rect2).grow(rayon).has_point(c):
				continue
			var pts: PackedVector2Array = dom._axes[ip]
			for i in range(pts.size() - 1):
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(c, pts[i], pts[i + 1])
				if q.distance_to(c) < rayon and pts[i].distance_to(pts[i + 1]) > 0.5:
					var t: Vector2 = (pts[i + 1] - pts[i]).normalized()
					if _sol(pts[i + 1]) > _sol(pts[i]):
						t = -t
					noms[nom2] = true
					fleches.append(_fleche_piste(ip, t))
					break
			if fleches.size() >= MAX_FLECHES:
				break
		if fleches.is_empty():
			continue
		# autre secteur atteint par une de ces pistes : flèche bleue à lettres jaunes, dans le même sens
		var ici: String = _secteur(c)
		if ici != "":
			for f in fleches.duplicate():
				var la: String = _secteur(_remontees[f[2]][2]) if int(f[2]) >= 0 else ici
				if la != ici and fleches.size() < MAX_FLECHES:
					fleches.append([_bande(["secteur", la, "", "", 0]), f[1], -1])
					break
		# poteau au bord de la piste du premier départ (demi-largeur damée + 2 m), côté gauche en descendant
		var d0: Vector2 = fleches[0][1]
		var pos: Vector2 = c + Vector2(d0.y, -d0.x) * (PistesDonnees.LARGEUR * 0.5 + 2.0)
		if dans_bati(pos):
			# (dans une gare ou un édifice : à l'autre bord, sinon pas de mât)
			pos = c - Vector2(d0.y, -d0.x) * (PistesDonnees.LARGEUR * 0.5 + 2.0)
		if not dom.relief.dans_le_bloc(pos.x, pos.y) or dans_bati(pos):
			continue
		a_poser.append([Vector3(pos.x, _sol(pos), pos.y), fleches.slice(0, MAX_FLECHES),
				_bande(["chapeau", ici, "", "", 0]) if ici != "" else -1])
	# (l'atlas : sa grille est connue une fois toutes les bandes comptées)
	_preparer_atlas()
	for e in a_poser:
		_poteau(racine, e[0], e[1], e[2])
		await dom._tranche()
		if dom._abandon:
			return
	dom.n_panneaux_directions = n_panneaux


func _preparer_atlas() -> void:
	var n: int = maxi(1, _bandes.size())
	var web: bool = OS.has_feature("web")
	var lx: int = 256 if web else 448
	var cote: int = 2048 if web else 4096
	while ceili(float(n) / (cote / lx)) * lx / 8 > cote and lx > 96:
		lx -= 32
	var col: int = mini(cote / lx, ceili(sqrt(n / 8.0)))
	_grille = Vector2i(col, ceili(float(n) / col))
	if DisplayServer.get_name() == "headless":
		return
	var sv: SubViewport = SubViewport.new()
	sv.size = Vector2i(_grille.x * lx, _grille.y * lx / 8)
	sv.disable_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	Atlas.dessiner(sv, _mat_faces, _dessiner)


## Bandes de 8 × 1 : destination et pictogramme (PART), puis languette.
func _dessiner(c: Control) -> void:
	var f: Font = PanneauPiste.police_arrondie(700)
	var g: Font = PanneauPiste.police_arrondie(800)
	var lx: float = c.size.x / _grille.x
	var h: float = lx / 8.0
	for k in range(_bandes.size()):
		var e: Array = _bandes[k]
		var o: Vector2 = Vector2((k % _grille.x) * lx, (k / _grille.x) * h)
		var ld: float = lx * PART
		match String(e[0]):
			"chapeau":
				c.draw_rect(Rect2(o, Vector2(lx, h)), Color(0.95, 0.93, 0.82))
				_ecrire(c, f, "SECTEUR", Rect2(o + Vector2(lx * 0.30, h * 0.06), Vector2(lx * 0.40, h * 0.30)), Color(0.45, 0.10, 0.08), true)
				_ecrire(c, g, String(e[1]), Rect2(o + Vector2(lx * 0.06, h * 0.36), Vector2(lx * 0.88, h * 0.58)), Color(0.45, 0.10, 0.08), true)
			"secteur":
				c.draw_rect(Rect2(o, Vector2(lx, h)), Color(0.05, 0.20, 0.58))
				_ecrire(c, g, String(e[1]), Rect2(o + Vector2(h * 0.3, h * 0.14), Vector2(lx - h * 0.6, h * 0.72)), JAUNE, true)
			_:
				var coul: Color = couleur(int(e[4]))
				c.draw_rect(Rect2(o, Vector2(lx, h)), Color(0.94, 0.94, 0.92))
				var picto: bool = String(e[2]) != ""
				_ecrire(c, f, String(e[1]), Rect2(o + Vector2(h * 0.18, h * 0.13), Vector2(ld - h * (1.15 if picto else 0.3), h * 0.74)), Color(0.04, 0.04, 0.05))
				if picto:
					_picto(c, String(e[2]), o + Vector2(ld - h * 0.90, h * 0.10), h * 0.80)
				c.draw_rect(Rect2(o + Vector2(ld, 0), Vector2(lx - ld, h)), coul)
				if String(e[3]) != "":
					_ecrire(c, g, String(e[3]), Rect2(o + Vector2(ld + h * 0.12, h * 0.20), Vector2(lx - ld - h * 0.24, h * 0.60)),
							Color(0.04, 0.04, 0.05) if coul.get_luminance() > 0.45 else Color(0.97, 0.97, 0.96), true)


## Texte à la plus grande taille qui tient dans le cadre ; trop long, resserré jusqu'à 0,62 puis sur deux lignes.
static func _ecrire(c: Control, f: Font, t: String, r: Rect2, coul: Color, centre: bool = false) -> void:
	var fs: int = maxi(6, int(r.size.y * 0.98))
	var l: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var k: float = minf(1.0, r.size.x / maxf(l, 1.0))
	if k < 0.62:
		var m: int = -1
		for i in range(t.length()):
			if t[i] == " " and (m < 0 or absi(i - t.length() / 2) < absi(m - t.length() / 2)):
				m = i
		if m > 0:
			var hh: Vector2 = Vector2(r.size.x, r.size.y * 0.52)
			_ligne(c, f, t.left(m), Rect2(r.position - Vector2(0, r.size.y * 0.04), hh), coul, centre)
			_ligne(c, f, t.substr(m + 1), Rect2(r.position + Vector2(0, r.size.y * 0.52), hh), coul, centre)
			return
	_ligne(c, f, t, r, coul, centre)


static func _ligne(c: Control, f: Font, t: String, r: Rect2, coul: Color, centre: bool) -> void:
	var fs: int = maxi(6, int(r.size.y * 0.98))
	var l: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var k: float = minf(1.0, r.size.x / maxf(l, 1.0))
	var ky: float = maxf(k, minf(1.0, k * 1.35))            # (resserré en largeur plus qu'en hauteur)
	var x: float = r.position.x + ((r.size.x - l * k) * 0.5 if centre else 0.0)
	c.draw_set_transform(Vector2(x, r.position.y + r.size.y * 0.5 + fs * ky * 0.35), 0.0, Vector2(k, ky))
	c.draw_string(f, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, coul)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Pictogramme de remontée dans un carré de côté s : câble, puis siège, cabine ou perche.
static func _picto(c: Control, g: String, o: Vector2, s: float) -> void:
	var n: Color = Color(0.04, 0.04, 0.05)
	var w: float = s * 0.09
	c.draw_line(o + Vector2(0.05, 0.22) * s, o + Vector2(0.95, 0.04) * s, n, w * 0.7, true)
	match g:
		"siege":
			c.draw_polyline(PackedVector2Array([o + Vector2(0.45, 0.13) * s, o + Vector2(0.28, 0.32) * s, o + Vector2(0.28, 0.74) * s, o + Vector2(0.66, 0.74) * s]), n, w, true)
			c.draw_circle(o + Vector2(0.48, 0.40) * s, s * 0.10, n)
			c.draw_polyline(PackedVector2Array([o + Vector2(0.44, 0.52) * s, o + Vector2(0.44, 0.64) * s, o + Vector2(0.70, 0.64) * s, o + Vector2(0.76, 0.90) * s]), n, w * 1.7, true)
			c.draw_line(o + Vector2(0.58, 0.95) * s, o + Vector2(0.98, 0.93) * s, n, w * 0.8, true)
		"cabine":
			c.draw_line(o + Vector2(0.5, 0.13) * s, o + Vector2(0.5, 0.36) * s, n, w, true)
			c.draw_rect(Rect2(o + Vector2(0.18, 0.34) * s, Vector2(0.64, 0.58) * s), n)
			for x in [0.25, 0.54]:
				c.draw_rect(Rect2(o + Vector2(x, 0.42) * s, Vector2(0.21, 0.24) * s), Color(0.94, 0.94, 0.92))
		_:
			c.draw_polyline(PackedVector2Array([o + Vector2(0.62, 0.11) * s, o + Vector2(0.50, 0.62) * s]), n, w * 0.8, true)
			c.draw_circle(o + Vector2(0.36, 0.36) * s, s * 0.10, n)
			c.draw_polyline(PackedVector2Array([o + Vector2(0.38, 0.50) * s, o + Vector2(0.44, 0.68) * s, o + Vector2(0.40, 0.90) * s]), n, w * 1.8, true)
			c.draw_line(o + Vector2(0.14, 0.95) * s, o + Vector2(0.80, 0.93) * s, n, w * 0.8, true)


func _uv(k: int, x0: float, x1: float) -> Rect2:
	var u: Vector2 = Vector2.ONE / Vector2(_grille)
	return Rect2(Vector2((k % _grille.x) + x0, k / _grille.x + 0.02) * u, Vector2(x1 - x0, 0.96) * u)


## Mât : fleches = [[bande, direction, …], …] de haut en bas ; chapeau : bande, -1 sans.
func _poteau(racine: Node3D, p: Vector3, fleches: Array, chapeau: int) -> void:
	var bois: RefCounted = Atlas.Lot.new()
	var faces: RefCounted = Atlas.Lot.new()
	bois.o = p + Vector3(0, 2.0, 0)
	faces.o = bois.o
	var n: int = fleches.size()
	var h: float = Y_BAS + PAS_FLECHE * n + (0.36 if chapeau >= 0 else 0.10)
	# (au-dessus du matelas, un fer plat plus mince que les planches : il ne barre pas les noms)
	# mât de bois clair (photos du 25/12/2026)
	bois.barre(p + Vector3(0, -ENFONCE, 0), p + Vector3(0, Y_BAS - 0.06, 0), 0.09, 0.09, 8)
	bois.barre(p + Vector3(0, Y_BAS - 0.06, 0), p + Vector3(0, h, 0), 0.036, 0.036, 8)
	# matelas rouge lacé, jusqu'au ras des flèches (photo)
	var d0: Vector2 = fleches[0][1]
	bois.barre(p + Vector3(0, -0.6, 0), p + Vector3(0, 1.95, 0), 0.44, 0.44, 2)
	bois.barre(p + Vector3(0, 1.95, 0), p + Vector3(0, 2.0, 0), 0.38, 0.38, 2)
	for k in range(7):
		var s: float = 1.0 if k % 2 == 0 else -1.0
		bois.barre(p + Vector3(-s * 0.13, 0.05 + k * 0.27, 0.225), p + Vector3(s * 0.13, 0.27 + k * 0.27, 0.225), 0.018, 0.012, 0)
	for i in range(n):
		var d: Vector2 = fleches[i][1]
		var ex: Vector3 = Vector3(d.x, 0, d.y)
		var ez: Vector3 = Vector3(-d.y, 0, d.x)
		var o: Vector3 = p + Vector3(0, Y_BAS + PAS_FLECHE * (n - 1 - i) + H_FLECHE * 0.5, 0) + ex * 0.12
		var b: Transform3D = Transform3D(Basis(ex, Vector3.UP, ez), o)
		var bande: int = fleches[i][0]
		_planche(bois, b, uni_piste(int(_bandes[bande][4])) if String(_bandes[bande][0]) == "piste" else 1)
		var lf: float = L_FLECHE - 0.26
		for s in [1.0, -1.0]:
			# (languette côté pointe des deux côtés ; de dos, la pointe est à gauche : les deux parties s'échangent)
			var bf: Transform3D = Transform3D(b.basis if s > 0.0 else b.basis * Basis(Vector3.UP, PI), o + ez * s * 0.0265 - ex * 0.07)
			if String(_bandes[bande][0]) == "secteur":
				faces.quad_uv(bf, _uv(bande, 0.0, 1.0), lf, H_FLECHE - 0.045)
				continue
			faces.quad_uv(bf * Transform3D(Basis.IDENTITY, Vector3(-s * lf * (1.0 - PART) * 0.5, 0, 0)), _uv(bande, 0.0, PART), lf * PART, H_FLECHE - 0.045)
			faces.quad_uv(bf * Transform3D(Basis.IDENTITY, Vector3(s * lf * PART * 0.5, 0, 0)), _uv(bande, PART, 1.0), lf * (1.0 - PART), H_FLECHE - 0.045)
	if chapeau >= 0:
		var yc: float = Y_BAS + PAS_FLECHE * n + 0.14
		var bc: Transform3D = Transform3D(Basis(Vector3(d0.x, 0, d0.y), Vector3.UP, Vector3(-d0.y, 0, d0.x)), p + Vector3(0, yc, 0))
		var toit: PackedVector2Array = PackedVector2Array([Vector2(-0.40, 0.10), Vector2(0, 0.24), Vector2(0.40, 0.10), Vector2(0.40, -0.11), Vector2(-0.40, -0.11)])
		var u: PackedVector2Array = PackedVector2Array()
		for _k in range(5):
			u.append(Atlas.Lot.uv_uni(4))
		bois.contour(bc * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.02)), toit, u, 0.04, 4)
		for a in [0.0, PI]:
			faces.quad_uv(bc * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.024)), _uv(chapeau, 0.0, 1.0), 0.76, 0.17)
	racine.add_child(bois.noeud("Panneau%d" % n_panneaux, PORTEE))
	racine.add_child(faces.noeud("PanneauFaces%d" % n_panneaux, PORTEE_FACES, _mat_faces))
	mats.append([p, fleches])
	n_panneaux += 1


## Planche de bois sombre en flèche (pointe vers +X), 5 cm d'épaisseur.
func _planche(l: RefCounted, b: Transform3D, pointe: int = 4) -> void:
	var x0: float = -L_FLECHE * 0.5
	var x1: float = L_FLECHE * 0.5 - 0.15
	var y: float = H_FLECHE * 0.5
	var pts: PackedVector2Array = PackedVector2Array([Vector2(x0, y), Vector2(x1, y), Vector2(x1 + 0.15, 0), Vector2(x1, -y), Vector2(x0, -y)])
	var u: PackedVector2Array = PackedVector2Array()
	for _k in range(5):
		u.append(Atlas.Lot.uv_uni(4))
	l.contour(b * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.025)), pts, u, 0.05, 4)
	# pointe de la couleur de la piste, un rien plus épaisse que la planche (photos du 25/12/2026)
	var tp: PackedVector2Array = PackedVector2Array([Vector2(x1 - 0.02, y), Vector2(x1 + 0.15, 0), Vector2(x1 - 0.02, -y)])
	var ut: PackedVector2Array = PackedVector2Array()
	for _k in range(3):
		ut.append(Atlas.Lot.uv_uni(pointe))
	l.contour(b * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.029)), tp, ut, 0.058, pointe, true)


## Rang d'uni (PanneauxAtlas) de la couleur d'une piste.
static func uni_piste(c: int) -> int:
	return [6, 1, 2, 4][c] if c >= 0 and c < 4 else (9 if c == PistesDonnees.HAUTE_MONTAGNE else 3)
