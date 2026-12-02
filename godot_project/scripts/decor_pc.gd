class_name DecorPC
extends Node3D
## Décors détaillés du PC (point 42 de la feuille de route : « routes, barrage du Chevril, bâtiments 3D des villes,
## selon les perfs ») : bâtiments, routes et barrages de l'IGN BD TOPO (tools_decor.py → data/decor/decor.bin,
## Licence Ouverte Etalab 2.0), posés sur le relief, par carrés de CARRE m (une surface par matière et par carré,
## portée de vue réglée). Chalets : soubassement de pierre, murs de mélèze, fenêtres, toit à deux pans enneigé ;
## immeubles et hôtels : crépi, bandeaux de fenêtres à chaque étage, toit plat ou à deux pans ; routes déneigées ;
## barrage du Chevril en béton, parapet sur la crête. Pas dans la PWA (fichier hors du paquet web).

const FICHIER: String = "res://data/decor/decor.bin"
const CARRE: float = 600.0
const PORTEE_BATI: float = 2600.0
const PORTEE_ROUTES: float = 1600.0
const H_ETAGE: float = 2.9

var relief: ReliefBuilder = null
var pret: bool = false
var _mats: Dictionary = {}


static func disponible() -> bool:
	return not OS.has_feature("web") and FileAccess.file_exists(FICHIER)


func _mat(nom: String) -> Material:
	if not _mats.has(nom):
		match nom:
			"route":
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.20, 0.20, 0.21)
				m.roughness = 0.95
				_mats[nom] = m
			"bord_neige":
				var m2 := StandardMaterial3D.new()
				m2.albedo_color = Color(0.93, 0.94, 0.97)
				m2.roughness = 0.9
				_mats[nom] = m2
			_:
				_mats[nom] = RemonteeKit.mat(nom)
	return _mats[nom]


func construire(r: ReliefBuilder) -> void:
	relief = r
	var f: FileAccess = FileAccess.open(FICHIER, FileAccess.READ)
	if f == null:
		return
	var tete: PackedByteArray = f.get_buffer(20)
	if tete.slice(0, 4).get_string_from_ascii() != "PNDC":
		return
	var nb: int = tete.decode_u32(8)
	var nr: int = tete.decode_u32(12)
	var nba: int = tete.decode_u32(16)
	var carres: Dictionary = {}           # Vector2i → {matière → SurfaceTool}
	var t0: int = Time.get_ticks_msec()
	var n_ecartes: int = 0
	_relever_gares()
	for i in range(nb):
		var h: PackedByteArray = f.get_buffer(6)
		var n: int = h[0]
		var style: int = h[1]
		var hm: float = float(h.decode_u16(2)) * 0.1
		var ht: float = float(h.decode_u16(4)) * 0.1
		var pts: PackedVector2Array = _suite(f, n)
		var c: Vector2 = _centre(pts)
		if _sur_gare(pts, c):
			n_ecartes += 1
			continue
		_batiment(_sts(carres, c), pts, style, hm, ht)
		if Time.get_ticks_msec() - t0 > 4:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	_poser(carres, "Bati", PORTEE_BATI)
	var n_bati: int = carres.size()
	carres = {}
	var routes: Dictionary = {}
	for i2 in range(nr):
		var h2: PackedByteArray = f.get_buffer(4)
		var n2: int = h2.decode_u16(0)
		var larg: float = float(h2[2]) * 0.2
		var pts2: PackedVector2Array = _suite(f, n2)
		_route(routes, pts2, larg, int(h2[3]))
		# (routes hors du domaine skiable seulement ; sur les pistes et en altitude, elles sont sous la neige — 02/12/2026)
		if Time.get_ticks_msec() - t0 > 4:
			await get_tree().process_frame
			t0 = Time.get_ticks_msec()
	for i3 in range(nba):
		var n3: int = f.get_buffer(1)[0]
		var pts3: PackedVector2Array = _suite(f, n3)
		_barrage(_sts(carres, _centre(pts3)), pts3)
	_poser(carres, "Barrage", PORTEE_BATI)
	_poser(routes, "Routes", PORTEE_ROUTES)
	pret = true
	print("[Decor] %d bâtiments (%d écartés : gares et lignes), %d barrages, %d carrés" % [nb - n_ecartes, n_ecartes, nba, n_bati])


## Emprises de nos gares et couloirs des lignes [repère inverse, longueur, demi-largeur, longueur de gare] : la BD TOPO
## contient les gares réelles, qui se posaient sur les nôtres (retour d'essai PC/PWA du 02/12/2026).
var lignes: Array = []
var _emprises: Array = []
const MARGE_GARE: float = 22.0
## Rien à moins de R_GARE m d'un départ ou d'une arrivée (nos cabanes et nos gares y sont dessinées), ni des entrées du
## funiculaire ; pas de route à moins de R_ROUTE_GARE m (02/12/2026).
const R_GARE: float = 60.0
const R_ROUTE_GARE: float = 220.0
var points_gares: PackedVector2Array = PackedVector2Array()
const COULOIR: float = 7.0


func _relever_gares() -> void:
	_emprises.clear()
	for lg0 in lignes:
		if is_instance_valid(lg0):
			var xg: Transform3D = (lg0 as Node3D).global_transform
			var Lg: float = lg0.longueur_h()
			for zg in [0.0, float(lg0.l_gare), -Lg, -Lg - float(lg0.l_gare)]:
				var pg: Vector3 = xg * Vector3(0, 0, zg)
				points_gares.append(Vector2(pg.x, pg.z))
	for lg in lignes:
		if is_instance_valid(lg):
			_emprises.append([(lg as Node3D).global_transform.affine_inverse(), float(lg.longueur_h()), float(lg.l_gare)])


func _sur_gare(pts: PackedVector2Array, c: Vector2) -> bool:
	for pg in points_gares:
		for p0 in pts:
			if p0.distance_to(pg) < R_GARE:
				return true
	var tous: PackedVector2Array = pts.duplicate()
	tous.append(c)
	for e in _emprises:
		var inv: Transform3D = e[0]
		var L: float = e[1]
		var lgare: float = float(e[2]) + 12.0
		# (contour échantillonné : une gare peut tomber entre deux sommets d'un long bâtiment)
		for k in range(tous.size()):
			var a: Vector2 = tous[k]
			var b: Vector2 = tous[(k + 1) % tous.size()]
			var n: int = maxi(1, int(a.distance_to(b) / 5.0))
			for j in range(n):
				var q: Vector2 = a.lerp(b, float(j) / float(n))
				var l: Vector3 = inv * Vector3(q.x, inv.origin.y, q.y)
				var d: float = -l.z
				if absf(l.x) < COULOIR and d > -lgare and d < L + lgare:
					return true
				if absf(l.x) < MARGE_GARE and ((d > -lgare and d < 12.0) or (d > L - 12.0 and d < L + lgare)):
					return true
	return false


func _suite(f: FileAccess, n: int) -> PackedVector2Array:
	var b: PackedByteArray = f.get_buffer(8 + 4 * (n - 1))
	var x: int = b.decode_s32(0)
	var z: int = b.decode_s32(4)
	var out: PackedVector2Array = PackedVector2Array([Vector2(x, z) * 0.1])
	for k in range(n - 1):
		x += b.decode_s16(8 + 4 * k)
		z += b.decode_s16(10 + 4 * k)
		out.append(Vector2(x, z) * 0.1)
	return out


static func _centre(pts: PackedVector2Array) -> Vector2:
	var c: Vector2 = Vector2.ZERO
	for p in pts:
		c += p
	return c / float(maxi(pts.size(), 1))


func _sts(carres: Dictionary, c: Vector2) -> Dictionary:
	var k: Vector2i = Vector2i(floori(c.x / CARRE), floori(c.y / CARRE))
	if not carres.has(k):
		carres[k] = {}
	return carres[k]


func _st(d: Dictionary, nom: String) -> SurfaceTool:
	if not d.has(nom):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		d[nom] = st
	return d[nom]


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	# (face avant de Godot : sens horaire vu de devant — dans l'autre ordre, les murs tournés vers l'extérieur étaient
	# éliminés et l'on voyait l'intérieur des murs du fond, fenêtres flottantes ; retour d'essai PC/PWA du 02/12/2026)
	for v in [a, c, b, a, d, c]:
		st.set_normal(n)
		st.add_vertex(v)


## Quadrilatère tourné vers le ciel, quel que soit l'ordre donné.
func _quad_haut(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if (b - a).cross(c - a).y < 0.0:
		_quad(st, a, d, c, b)
	else:
		_quad(st, a, b, c, d)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, vers_haut: bool = false) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	if vers_haut and n.y < 0.0:
		# (dessus : toujours tourné vers le ciel, quel que soit le sens de l'emprise)
		var t: Vector3 = b
		b = c
		c = t
		n = -n
	for v in [a, c, b]:
		st.set_normal(n)
		st.add_vertex(v)


func _sol(p: Vector2) -> float:
	return relief.hauteur_sol(p.x, p.y)


## Sens trigonométrique vu de dessus (repère x est, z sud) : pour des faces tournées vers l'extérieur.
static func _orienter(pts: PackedVector2Array) -> PackedVector2Array:
	var s: float = 0.0
	for i in range(pts.size()):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		s += a.x * b.y - b.x * a.y
	if s > 0.0:
		var r: PackedVector2Array = pts.duplicate()
		r.reverse()
		return r
	return pts


## Bâtiment : murs extrudés sur l'emprise (soubassement, étage), fenêtres sur les longs murs, toit.
func _batiment(d: Dictionary, pts0: PackedVector2Array, style: int, hm: float, ht: float) -> void:
	var pts: PackedVector2Array = _orienter(pts0)
	var n: int = pts.size()
	var y_min: float = INF
	var y_max: float = -INF
	for p in pts:
		var y: float = _sol(p)
		y_min = minf(y_min, y)
		y_max = maxf(y_max, y)
	var y0: float = y_min - 0.4
	# deux pans seulement si l'emprise remplit presque son rectangle (sinon le toit déborde des bâtiments en L) et si la
	# pente est celle d'un toit (moins de 45°) : une grande hauteur LiDAR est plutôt un étage en retrait
	var ro: Array = _rect_oriente(pts)
	var surf: float = 0.0
	for i0 in range(n):
		surf += pts[i0].cross(pts[(i0 + 1) % n]) * 0.5
	var plein: bool = absf(surf) > 0.82 * 4.0 * float(ro[1]) * float(ro[2])
	var toit_pente: bool = ht > 1.2 and style != 3 and plein
	ht = minf(ht, 0.9 * float(ro[2]))
	# (hauteurs mesurées au LiDAR, depuis le sol le plus BAS de l'emprise : comptées du plus haut, les bâtiments en
	# pente étaient trop grands — retour d'essai PC/PWA du 02/12/2026)
	var y1: float = maxf(y_min + hm, y_max + 1.0)
	var mat_bas: String = "pierre" if style == 0 else ("beton" if style == 3 else "crepi")
	# chalets tout mélèze, résidences de Val d'Isère et Tignes : pierre ou crépi en bas, bois en haut ou partout (tirage
	# stable d'après la place du bâtiment)
	var tir: int = hash(Vector2i(roundi(pts[0].x), roundi(pts[0].y)))
	var mat_haut: String = "bois_meleze" if style == 0 else ("bois_fonce" if style == 3 else ["crepi", "bois_meleze", "bois_fonce"][tir % 3])
	if style == 0 and tir % 4 == 0:
		mat_haut = "bois_fonce"
	var y_soub: float = minf(y_max + (1.2 if style == 0 else 2.8), y1 - 0.5) if style != 3 else y0
	if style in [1, 2]:
		mat_bas = "pierre" if tir % 2 == 0 else "crepi"
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var lg: float = a.distance_to(b)
		if lg < 0.05:
			continue
		if style != 3:
			_quad(_st(d, mat_bas), Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y_soub, b.y), Vector3(a.x, y_soub, a.y))
		_quad(_st(d, mat_haut), Vector3(a.x, y_soub, a.y), Vector3(b.x, y_soub, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))
		if lg < 3.0 or style == 3:
			continue
		var t: Vector2 = (b - a) / lg
		var nm: Vector2 = Vector2(-t.y, t.x)             # vers l'extérieur
		var nf: int = int(lg / (3.4 if style == 0 else 3.0))
		var etages: int = maxi(1, int((y1 - y_max - 0.4) / H_ETAGE))
		for e in range(etages):
			var yb: float = y_max + 0.9 + float(e) * H_ETAGE
			if yb + 1.25 > y1 - 0.15:
				break
			for k in range(nf):
				var u: float = (float(k) + 0.5) * lg / float(nf)
				var w: float = 0.50 if style == 0 else 0.70
				var h_f: float = 1.15
				# (porte-fenêtre derrière un balcon)
				var balcon: bool = e > 0 and lg > 6.0
				var y_b: float = yb - (0.75 if balcon else 0.0)
				_fenetre(d, a + t * u, t, nm, y_b, w, h_f + (0.75 if balcon else 0.0), style == 0)
			# balcons de bois filants aux étages (longues façades)
			if e > 0 and lg > 6.0:
				var m0: float = 0.6
				_balcon(d, a + t * m0, b - t * m0, nm, yb - 0.80, 1.1)
	if toit_pente:
		_toit_deux_pans(d, pts, y1, ht, style)
	else:
		_toit_plat(d, pts, y1)


## Fenêtre : cadre clair, vitre sombre, volets de bois (chalets), devant le mur.
func _fenetre(d: Dictionary, p: Vector2, t: Vector2, nm: Vector2, y: float, w: float, h: float, volets: bool) -> void:
	var o: Vector2 = nm * 0.04
	var o2: Vector2 = nm * 0.07
	_panneau(d, "cabine_blanche", p + o, t, w + 0.09, y - 0.08, y + h + 0.08)
	_panneau(d, "vitre_teintee", p + o2, t, w, y, y + h)
	if volets:
		for sx in [-1.0, 1.0]:
			_panneau(d, "bois_fonce", p + o + t * (float(sx) * (w + 0.09 + w * 0.5)), t, w * 0.5, y - 0.05, y + h + 0.05)


func _panneau(d: Dictionary, mat: String, p: Vector2, t: Vector2, w: float, y0: float, y1: float) -> void:
	var a: Vector2 = p - t * w
	var b: Vector2 = p + t * w
	_quad(_st(d, mat), Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))


## Balcon de bois : dalle, garde-corps plein à mi-hauteur et main courante.
func _balcon(d: Dictionary, a: Vector2, b: Vector2, nm: Vector2, y: float, prof: float) -> void:
	var a2: Vector2 = a + nm * prof
	var b2: Vector2 = b + nm * prof
	var st: SurfaceTool = _st(d, "bois_fonce")
	_quad_haut(st, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b2.x, y, b2.y), Vector3(a2.x, y, a2.y))
	for e in [[y - 0.16, y + 0.12], [y + 0.22, y + 0.62], [y + 0.92, y + 1.02]]:
		_quad(st, Vector3(a2.x, e[0], a2.y), Vector3(b2.x, e[0], b2.y), Vector3(b2.x, e[1], b2.y), Vector3(a2.x, e[1], a2.y))
		_quad(st, Vector3(b2.x, e[0], b2.y), Vector3(a2.x, e[0], a2.y), Vector3(a2.x, e[1], a2.y), Vector3(b2.x, e[1], b2.y))
		_quad(st, Vector3(a.x, e[0], a.y), Vector3(a2.x, e[0], a2.y), Vector3(a2.x, e[1], a2.y), Vector3(a.x, e[1], a.y))
		_quad(st, Vector3(b2.x, e[0], b2.y), Vector3(b.x, e[0], b.y), Vector3(b.x, e[1], b.y), Vector3(b2.x, e[1], b2.y))
	_quad(st, Vector3(b.x, y - 0.16, b.y), Vector3(a.x, y - 0.16, a.y), Vector3(a2.x, y - 0.16, a2.y), Vector3(b2.x, y - 0.16, b2.y))


## Rectangle orienté de l'emprise (axe du plus long côté) : [centre, demi-longueur, demi-largeur, axe].
static func _rect_oriente(pts: PackedVector2Array) -> Array:
	var best: float = 0.0
	var ax: Vector2 = Vector2.RIGHT
	for i in range(pts.size()):
		var e: Vector2 = pts[(i + 1) % pts.size()] - pts[i]
		if e.length() > best:
			best = e.length()
			ax = e.normalized()
	var ext: Array = _etendues(pts, ax)
	if float(ext[3]) - float(ext[2]) > float(ext[1]) - float(ext[0]):
		# (le faîtage suit la plus grande dimension)
		ax = Vector2(-ax.y, ax.x)
		ext = _etendues(pts, ax)
	var nr: Vector2 = Vector2(-ax.y, ax.x)
	var c: Vector2 = ax * (float(ext[0]) + float(ext[1])) * 0.5 + nr * (float(ext[2]) + float(ext[3])) * 0.5
	return [c, (float(ext[1]) - float(ext[0])) * 0.5, (float(ext[3]) - float(ext[2])) * 0.5, ax]


static func _etendues(pts: PackedVector2Array, ax: Vector2) -> Array:
	var nr: Vector2 = Vector2(-ax.y, ax.x)
	var a0: float = INF
	var a1: float = -INF
	var b0: float = INF
	var b1: float = -INF
	for p in pts:
		a0 = minf(a0, p.dot(ax))
		a1 = maxf(a1, p.dot(ax))
		b0 = minf(b0, p.dot(nr))
		b1 = maxf(b1, p.dot(nr))
	return [a0, a1, b0, b1]


## Toit à deux pans sur le rectangle orienté, débord de 0,7 m, faîtage selon la longueur ; neige dessus, rives
## sombres, pignons de mélèze (chalets) ou crépi.
func _toit_deux_pans(d: Dictionary, pts: PackedVector2Array, y1: float, ht: float, style: int) -> void:
	var r: Array = _rect_oriente(pts)
	var c: Vector2 = r[0]
	var deb: float = 1.1 if style == 0 else 0.8
	var hl: float = float(r[1]) + deb
	var hw: float = float(r[2]) + deb
	var ax: Vector2 = r[3]
	var nr: Vector2 = Vector2(-ax.y, ax.x)
	var yr: float = y1 + ht
	var ye: float = y1 - deb * ht / maxf(float(r[2]), 0.5)        # bas du pan au débord
	var P := func(u: float, v: float, y: float) -> Vector3:
		var q: Vector2 = c + ax * u + nr * v
		return Vector3(q.x, y, q.y)
	for s in [-1.0, 1.0]:
		var a: Vector3 = P.call(-hl, s * hw, ye)
		var b: Vector3 = P.call(hl, s * hw, ye)
		var cc: Vector3 = P.call(hl, 0.0, yr)
		var dd: Vector3 = P.call(-hl, 0.0, yr)
		var n_haut: Vector3 = Vector3(0, 0.45, 0)         # (manteau de neige)
		# neige (dessus), tôle sombre (dessous et tranche)
		_quad_haut(_st(d, "neige_damee"), a + n_haut, b + n_haut, cc + n_haut, dd + n_haut)
		# (dessous du débord : face tournée vers le sol)
		if (b - a).cross(cc - a).y > 0.0:
			_quad(_st(d, "toit_brun"), a, dd, cc, b)
		else:
			_quad(_st(d, "toit_brun"), a, b, cc, dd)
		_quad(_st(d, "toit_brun"), a, a + n_haut, b + n_haut, b)
	# pignons (triangles du mur jusqu'au faîtage)
	var mat_p: String = "bois_meleze" if style == 0 else "crepi"
	for su in [-1.0, 1.0]:
		var u0: float = su * float(r[1])
		var g0: Vector3 = P.call(u0, -float(r[2]), y1)
		var g1: Vector3 = P.call(u0, float(r[2]), y1)
		var g2: Vector3 = P.call(u0, 0.0, yr)
		if su > 0.0:
			_tri(_st(d, mat_p), g0, g2, g1)
		else:
			_tri(_st(d, mat_p), g0, g1, g2)


## Toit plat : dalle enneigée sur l'emprise (éventail depuis le centre), acrotère.
func _toit_plat(d: Dictionary, pts: PackedVector2Array, y1: float) -> void:
	var c: Vector2 = _centre(pts)
	var n: int = pts.size()
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		_tri(_st(d, "neige_damee"), Vector3(c.x, y1 + 0.3, c.y), Vector3(b.x, y1 + 0.3, b.y), Vector3(a.x, y1 + 0.3, a.y), true)
		_quad(_st(d, "toit_bardeaux"), Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y1 + 0.35, b.y), Vector3(a.x, y1 + 0.35, a.y))


## Route déneigée des villages et des accès : chaussée bombée, bas-côtés, bourrelets de neige du chasse-neige, ligne
## blanche sur les grandes. Seulement hors du domaine skiable : ni à moins de R_PISTE m d'une piste, ni au-dessus de
## Z_ROUTES (cols fermés l'hiver), ni les chemins (importance 6).
const R_PISTE: float = 80.0
const Z_ROUTES: float = 2160.0
var hors_piste: Callable = Callable()          # (Vector2) → loin des pistes ?
var y_mer: float = 0.0                         # altitude du zéro du relief


func _route(routes: Dictionary, pts: PackedVector2Array, larg: float, importance: int) -> void:
	if importance >= 6:
		return
	var fin: PackedVector2Array = PackedVector2Array()
	for k in range(pts.size() - 1):
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n: int = maxi(1, int(ceil(a.distance_to(b) / 3.0)))
		for i in range(n):
			fin.append(a.lerp(b, float(i) / float(n)))
	fin.append(pts[pts.size() - 1])
	var ok: Array = []
	var ys: PackedFloat32Array = PackedFloat32Array()
	var libre: bool = true
	for kp in range(fin.size()):
		var p: Vector2 = fin[kp]
		var y: float = _sol(p)
		ys.append(y)
		# (piste cherchée tous les 12 m seulement : c'est le plus long)
		if kp % 4 == 0 and y + y_mer < Z_ROUTES:
			libre = not hors_piste.is_valid() or bool(hors_piste.call(p))
			for pg in points_gares:
				if libre and p.distance_to(pg) < R_ROUTE_GARE:
					libre = false
		ok.append(y + y_mer < Z_ROUTES and libre)
	# profil en long lissé : une route ne suit pas chaque bosse
	var yl: PackedFloat32Array = PackedFloat32Array()
	for k2 in range(ys.size()):
		var s0: float = 0.0
		var nb: int = 0
		for j in range(maxi(k2 - 3, 0), mini(k2 + 3, ys.size() - 1) + 1):
			s0 += ys[j]
			nb += 1
		yl.append(maxf(s0 / float(nb), ys[k2] - 0.05) + 0.12)
	var demi: float = maxf(larg, 4.0) * 0.5
	# [écart intérieur, extérieur, matière, hauteur intérieure, extérieure]
	var bandes: Array = [[0.0, demi, "route", 0.06, 0.0], [demi, demi + 0.5, "bord_neige", 0.0, 0.05],
		[demi + 0.5, demi + 1.3, "bord_neige", 0.05, 0.75], [demi + 1.3, demi + 2.6, "bord_neige", 0.75, -0.5]]
	if larg >= 6.0:
		bandes.append([0.0, 0.07, "cabine_blanche", 0.085, 0.083])
	for k3 in range(fin.size() - 1):
		if not ok[k3] or not ok[k3 + 1]:
			continue
		var pa: Vector2 = fin[k3]
		var pb: Vector2 = fin[k3 + 1]
		var ta: Vector2 = (pb - fin[maxi(k3 - 1, 0)]).normalized()
		var tb: Vector2 = (fin[mini(k3 + 2, fin.size() - 1)] - pa).normalized()
		if ta == Vector2.ZERO or tb == Vector2.ZERO:
			continue
		var oa: Vector2 = Vector2(-ta.y, ta.x)
		var ob: Vector2 = Vector2(-tb.y, tb.x)
		var d: Dictionary = _sts(routes, (pa + pb) * 0.5)
		for e in bandes:
			for s in [-1.0, 1.0]:
				var v: Array = []
				for w in [[pa, oa, yl[k3], 0], [pa, oa, yl[k3], 1], [pb, ob, yl[k3 + 1], 1], [pb, ob, yl[k3 + 1], 0]]:
					var q: Vector2 = (w[0] as Vector2) + (w[1] as Vector2) * (float(e[int(w[3])]) * float(s))
					v.append(Vector3(q.x, float(w[2]) + float(e[3 + int(w[3])]), q.y))
				_quad_haut(_st(d, String(e[2])), v[0], v[1], v[2], v[3])


## Barrage : voile de béton extrudé sur son emprise, du fond de la vallée à la crête (le relief est un MNT : la
## retenue et le parement aval y sont du terrain), dessus en route de crête, parapets.
func _barrage(d: Dictionary, pts0: PackedVector2Array) -> void:
	var pts: PackedVector2Array = _orienter(pts0)
	var y_min: float = INF
	var y_max: float = -INF
	for p in pts:
		y_min = minf(y_min, _sol(p))
		y_max = maxf(y_max, _sol(p))
	var y1: float = y_max + 1.5
	var n: int = pts.size()
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		_quad(_st(d, "beton"), Vector3(a.x, minf(_sol(a), y_min) - 2.0, a.y), Vector3(b.x, minf(_sol(b), y_min) - 2.0, b.y),
			Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y))
		_quad(_st(d, "beton"), Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y1 + 1.1, b.y), Vector3(a.x, y1 + 1.1, a.y))
	_toit_plat(d, pts, y1)


func _poser(carres: Dictionary, nom: String, portee: float) -> void:
	for k in carres:
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d_%d" % [nom, (k as Vector2i).x, (k as Vector2i).y]
		# (sommets relatifs au centre du carré : la portée de vue se mesure depuis l'origine de l'instance)
		var c: Vector3 = Vector3((float((k as Vector2i).x) + 0.5) * CARRE, 0.0, (float((k as Vector2i).y) + 0.5) * CARRE)
		var am := ArrayMesh.new()
		var y_moy: float = 0.0
		for m in carres[k]:
			var st: SurfaceTool = carres[k][m]
			var arr: Array = st.commit_to_arrays()
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if vs.is_empty():
				continue
			if y_moy == 0.0:
				y_moy = vs[0].y
				c.y = y_moy
			for iv in range(vs.size()):
				vs[iv] -= c
			arr[Mesh.ARRAY_VERTEX] = vs
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, _mat(String(m)))
		if am.get_surface_count() == 0:
			continue
		mi.mesh = am
		mi.layers = 1 | Cabin.LAYER_VOIE          # (le soleil n'éclaire que cette couche)
		mi.position = c
		mi.visibility_range_end = portee
		mi.visibility_range_end_margin = 100.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if nom == "Bati" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
