class_name PyloneTph1976
extends RefCounted
## Pylônes des téléphériques pulsés à pinces fixes de 1976-1977 (bicâbles, un porteur et un tracteur par voie), bâtis dans un
## PyloneTreillis : X en travers, −Z vers l'amont, y = 0 au pied. Formes d'après photos (hors dépôt), hauteurs, longueurs des
## sabots, inclinaison des tours et écart des pieds d'après le LiDAR HD de l'IGN ; sections des fers ESTIMÉES.
## Quatre dessins, choisis par le type de galets et la longueur du sabot :
## - appui court : tour carrée de treillis penchée vers le versant, tête en V, portique de levage, passerelles ;
## - appui long (sabot de plus de LONG m) : deux palées reliées, sabot cintré ;
## - compression en ligne : trois palées, rail droit au-dessus du tracteur ;
## - sortie de gare (métadonnée « sortie » : distance du nez au bout de la courbe) : rails qui prennent la suite de ceux de la
##   gare, palée haute au bout, portique court, et entre les voies les roues qui renvoient les porteurs à leurs contrepoids.
## Tout suit le câble réel (`cable_y`, tracteur) ; ce qui porte est du côté de l'axe, la suspente passe dehors.

const FORMES: Dictionary = {"treillis_1976_brun": "brun_treillis_1976", "treillis_1976_blanc": "blanc_treillis_1976"}
const LONG: float = 13.0
const R_GALET: float = 0.17
const DX_JOUE: float = 0.20                  # la joue du sabot, du côté de l'axe


static func batir(py: PyloneTreillis) -> void:
	var m: String = FORMES[py.forme_ancienne]
	if py.has_meta("sortie"):
		_sortie_de_gare(py, m)
		return
	var c: bool = bool(py.get_meta("compression", false))
	_tete(py, m, c)
	if bool(py.get_meta("nu", false)):
		return                               # (jambes et quais : édifice de la station)
	if c or py.l_sabot > LONG:
		_palees(py, m, 3 if c else 2, c)
	else:
		_tour(py, m)


static func _y(py: PyloneTreillis, z: float, mt: bool) -> float:
	return float(py.cable_y.call(z, mt))


static func _montee(py: PyloneTreillis, sx: float) -> bool:
	return signf(py.x_montee) == sx


## Rail ou sabot d'une voie de z0 à z1, bouts effilés, et la file de galets du tracteur (dessous, ou dessus en compression).
static func _voie(py: PyloneTreillis, m: String, sx: float, z0: float, z1: float, n: int, compression: bool, rail: bool, g0: float = NAN, g1: float = NAN) -> void:
	var mt: bool = _montee(py, sx)
	var x: float = sx * py.voie * 0.5
	var yp: float = LigneRemontee.DY_PORTEUR_PULSE
	var k: int = maxi(8, int(ceil(absf(z1 - z0) / 1.0)))
	var gorge: PackedVector3Array = PackedVector3Array()
	var av: Vector3 = Vector3.ZERO
	for i in range(k + 1):
		var z: float = lerpf(z0, z1, float(i) / k)
		var yz: float = _y(py, z, mt) + yp
		var bout: float = clampf(minf(absf(z - z0), absf(z1 - z)) / 1.2, 0.0, 1.0)
		gorge.append(Vector3(x, yz - (0.045 if rail else PyloneRemontee.R_CABLE + 0.05), z))
		var h: float = lerpf(0.14, 0.42, bout)
		var q: Vector3 = Vector3(x - sx * DX_JOUE, yz - 0.08 - h * 0.5, z)
		if i > 0:
			RemonteeKit.poutre(py, av, q, 0.05, h, m)
			RemonteeKit.poutre(py, av + Vector3(sx * DX_JOUE * 0.5, 0.21, 0), q + Vector3(sx * DX_JOUE * 0.5, 0.21, 0), 0.26, 0.04, m)
			RemonteeKit.poutre(py, av + Vector3(-sx * 0.05, -0.19, 0), q + Vector3(-sx * 0.05, -0.19, 0), 0.16, 0.04, m)
			if i % 2 == 0:                       # raidisseurs de l'âme (photos)
				RemonteeKit.boite_en(py, Vector3(0.12, h * 0.9, 0.03), q + Vector3(-sx * 0.06, 0, 0), m)
		av = q
	RemonteeKit.tube(py, gorge, 0.07, m if rail else "acier_noir", 8)
	if PyloneTreillis._maillage_galet == null:
		PyloneTreillis._maillage_galet = RollerMesh.build_galet(true)
	var kg: float = R_GALET / RollerMesh.R_BANDE
	for i2 in range(n):
		var zg: float = lerpf(z0 if is_nan(g0) else g0, z1 if is_nan(g1) else g1, 0.03 + 0.94 * (i2 + 0.5) / n)
		var yg: float = _y(py, zg, mt) + (0.018 + R_GALET if compression else -0.02 - R_GALET)
		var g: MeshInstance3D = MeshInstance3D.new()
		g.name = "GaletTracteur"
		g.mesh = PyloneTreillis._maillage_galet
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5).scaled(Vector3(kg, kg, kg)), Vector3(x, yg, zg))
		py.add_child(g)
		py.mobiles.append(g)
		py._galets.append([g, sx, R_GALET])
		var xi: float = x - sx * (DX_JOUE + 0.03)
		RemonteeKit.barre(py, Vector3(x, yg, zg), Vector3(xi, yg, zg), 0.025, "acier_noir", 5)
		# flasque qui pend de l'âme : le balancier
		RemonteeKit.poutre(py, Vector3(xi, yg, zg), Vector3(xi, _y(py, zg, mt) + yp - 0.3, zg), 0.03, 0.10, m)


## Bande de guidage blanche, à hauteur des caisses, du côté de l'axe : elle retient les cabines penchées par le vent (photos).
static func _guide(py: PyloneTreillis, sx: float, z0: float, z1: float, m: String, appuis: Array, x_appui: float) -> void:
	var mt: bool = _montee(py, sx)
	var xg: float = sx * (py.voie * 0.5 - 1.36)
	var k: int = maxi(6, int(absf(z1 - z0) / 1.3))
	var av: Vector3 = Vector3.ZERO
	for i in range(k + 1):
		var u: float = float(i) / k
		var z: float = lerpf(z0, z1, u)
		var ecart: float = 0.45 * pow(absf(2.0 * u - 1.0), 3.0)      # (les bouts rentrent vers l'axe)
		var q: Vector3 = Vector3(xg - sx * ecart, _y(py, z, mt) - 2.95, z)
		if i > 0:
			RemonteeKit.poutre(py, av, q, 0.05, 0.34, "cabine_blanche")
		av = q
	for za in appuis:
		var a: Vector3 = Vector3(xg - sx * 0.05, _y(py, za, mt) - 2.95, za)
		RemonteeKit.poutre(py, a, Vector3(sx * x_appui, a.y, za), 0.12, 0.12, m)


## Tête : deux sabots, poutres en travers dessous, portique de levage au-dessus, passerelle le long de chaque voie, numéro.
static func _tete(py: PyloneTreillis, m: String, compression: bool) -> void:
	var ls: float = py.l_sabot
	var x0: float = py.voie * 0.5
	var xi: float = x0 - 0.42                          # tout ce qui porte s'arrête là
	var yp: float = LigneRemontee.DY_PORTEUR_PULSE
	for sx in [-1.0, 1.0]:
		_voie(py, m, sx, ls * 0.5, -ls * 0.5, int(py.get_meta("n_montee" if _montee(py, sx) else "n_descente", 8)), compression, compression)
	var places: Array = _places(py, compression)
	for z in places:
		var y: float = minf(_y(py, z, true), _y(py, z, false))
		# poutre en travers, sous les galets ; consoles jusqu'aux âmes des sabots
		var yb: float = y - (0.62 if not compression else 0.30)
		RemonteeKit.poutre(py, Vector3(-xi, yb, z), Vector3(xi, yb, z), 0.18, 0.26, m)
		var yh: float = y + yp + 1.75
		for sx2 in [-1.0, 1.0]:
			RemonteeKit.poutre(py, Vector3(sx2 * xi, yb, z), Vector3(sx2 * (x0 - DX_JOUE - 0.05), y + yp - 0.38, z), 0.12, 0.14, m)
			# montant du portique de levage et sa jambe de force
			RemonteeKit.poutre(py, Vector3(sx2 * (xi - 0.25), yb, z), Vector3(sx2 * (xi - 0.25), yh, z), 0.13, 0.13, m)
			RemonteeKit.poutre(py, Vector3(sx2 * (xi - 0.25), yh - 0.1, z), Vector3(sx2 * (xi - 1.35), yb + 0.1, z), 0.08, 0.08, m)
		RemonteeKit.poutre(py, Vector3(-x0 - 0.12, yh, z), Vector3(x0 + 0.12, yh, z), 0.16, 0.20, m)
	# longerons d'une poutre à l'autre et passerelles inclinées à garde-corps (côté de l'axe)
	for sx3 in [-1.0, 1.0]:
		var mt: bool = _montee(py, sx3)
		var xw: float = sx3 * (xi - 0.72)
		var pas: int = maxi(2, int(ls / 2.2))
		var av: Vector3 = Vector3.ZERO
		for i in range(pas + 1):
			var zw: float = lerpf(ls * 0.46, -ls * 0.46, float(i) / pas)
			var q: Vector3 = Vector3(xw, _y(py, zw, mt) - 0.45, zw)
			if i > 0:
				RemonteeKit.poutre(py, av, q, 0.62, 0.05, "caillebotis")
				RemonteeKit.poutre(py, av + Vector3(sx3 * 0.38, -0.12, 0), q + Vector3(sx3 * 0.38, -0.12, 0), 0.10, 0.20, m)
				for h in [0.55, 1.05]:
					RemonteeKit.barre(py, av + Vector3(-sx3 * 0.31, h, 0), q + Vector3(-sx3 * 0.31, h, 0), 0.02, m, 4)
			RemonteeKit.barre(py, q + Vector3(-sx3 * 0.31, 0, 0), q + Vector3(-sx3 * 0.31, 1.05, 0), 0.02, m, 4)
			av = q
	# plaque jaune du numéro, tournée vers l'aval, près de la voie de gauche
	var z_n: float = float(places[0]) + 0.12
	var p_n: Vector3 = Vector3(-(xi - 0.62), minf(_y(py, z_n, true), _y(py, z_n, false)) + yp + 1.05, z_n)
	RemonteeKit.boite_en(py, Vector3(0.44, 0.50, 0.03), p_n, "jaune_poulie")
	RemonteeKit.texte_fige(py, str(py.numero), 64, 0.006, Color(0.05, 0.05, 0.05)).position = p_n + Vector3(0, 0, 0.02)


## Abscisses (z, de l'aval vers l'amont) des poutres en travers de la tête : ce sont aussi celles des palées.
static func _places(py: PyloneTreillis, compression: bool) -> Array:
	var ls: float = py.l_sabot
	if compression:
		return [ls * 0.36, 0.0, -ls * 0.36]
	if ls > LONG:
		return [ls * 0.29, -ls * 0.29]
	return [ls * 0.20, -ls * 0.20]


## Panneau de treillis entre deux montants (a0→a1, b0→b1) : croix et traverse haute.
static func _croix(py: PyloneTreillis, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, e: float, m: String) -> void:
	RemonteeKit.poutre(py, a0, b1, e, e, m)
	RemonteeKit.poutre(py, b0, a1, e, e, m)
	RemonteeKit.poutre(py, a1, b1, e, e, m)


## Tour carrée : quatre membrures évasées, penchées vers le versant des 0,7 de la pente du câble (LiDAR), croisillons, plots.
static func _tour(py: PyloneTreillis, m: String) -> void:
	var y_c: float = minf(_y(py, 0.0, true), _y(py, 0.0, false))
	var y_t: float = y_c - 3.5                              # tête de la tour, sous les bras en V
	var pen: float = tan(py.pente * 0.70)
	var demi := func(y: float) -> float: return 0.92 + 0.093 * maxf(y_t - y, 0.0)
	var en := func(sx: float, sz: float, y: float) -> Vector3:
		var d: float = float(demi.call(y))
		return Vector3(sx * d, y, sz * d - (y_t - y) * pen)
	var coins: Array = [[-1.0, 1.0], [1.0, 1.0], [1.0, -1.0], [-1.0, -1.0]]
	var bas: Array = []
	for c in coins:
		var y: float = 0.0
		for _i in range(12):
			var q: Vector3 = en.call(c[0], c[1], y)
			y = lerpf(y, py._sol(q.x, q.z), 0.7)
		bas.append(y)
		var pied: Vector3 = en.call(c[0], c[1], y - 0.3)
		RemonteeKit.poutre(py, pied, en.call(c[0], c[1], y_t), 0.17, 0.17, m)
		RemonteeKit.boite_en(py, Vector3(1.1, 1.9, 1.1), Vector3(pied.x, y - 0.45, pied.z), "beton")
	# panneaux : de plus en plus hauts vers le bas ; ceux qui entrent dans le sol sont coupés au pied le plus haut
	var haut: float = y_t
	var sol_max: float = float(bas.max())
	while haut > sol_max + 0.9:
		var h: float = maxf(2.0 * float(demi.call(haut)) * 0.95, 1.8)
		var bs: float = haut - h
		if bs < sol_max + 1.2:
			bs = sol_max + 0.35
		for k in range(4):
			var a: Array = coins[k]
			var b: Array = coins[(k + 1) % 4]
			_croix(py, en.call(a[0], a[1], bs), en.call(a[0], a[1], haut), en.call(b[0], b[1], bs), en.call(b[0], b[1], haut), 0.075, m)
		haut = bs
	# bras en V : des quatre coins de la tour aux bouts des poutres de tête, croisés de face
	var places: Array = _places(py, false)
	for sx in [-1.0, 1.0]:
		for k2 in range(2):
			var sz: float = 1.0 if k2 == 0 else -1.0
			var z: float = places[k2]
			var yb: float = minf(_y(py, z, true), _y(py, z, false)) - 0.75
			var coin: Vector3 = en.call(sx, sz, y_t)
			RemonteeKit.poutre(py, coin, Vector3(sx * (py.voie * 0.5 - 0.75), yb, z), 0.16, 0.16, m)
			RemonteeKit.poutre(py, coin, Vector3(sx * 0.95, yb, z), 0.14, 0.14, m)
			RemonteeKit.poutre(py, coin, Vector3(-sx * 0.95, yb, z), 0.08, 0.08, m)
		var g0: Vector3 = en.call(sx, 1.0, y_t)
		var g1: Vector3 = en.call(sx, -1.0, y_t)
		RemonteeKit.poutre(py, Vector3(sx * 0.95, minf(_y(py, places[0], true), _y(py, places[0], false)) - 0.75, places[0]), g1, 0.08, 0.08, m)
		RemonteeKit.poutre(py, Vector3(sx * 0.95, minf(_y(py, places[1], true), _y(py, places[1], false)) - 0.75, places[1]), g0, 0.08, 0.08, m)
		_guide(py, sx, py.l_sabot * 0.42, -py.l_sabot * 0.42, m, [places[0], places[1]], 0.85)
	# échelle à crinoline sur la face aval
	var e0: Vector3 = en.call(0.0, 1.0, sol_max + 0.3)
	var e1: Vector3 = en.call(0.0, 1.0, y_t + 0.2)
	_echelle(py, e0 + Vector3(0.45, 0, 0.12), e1 + Vector3(0.45, 0, 0.12))


static func _echelle(py: PyloneTreillis, a: Vector3, b: Vector3) -> void:
	for dx in [-0.2, 0.2]:
		RemonteeKit.barre(py, a + Vector3(dx, 0, 0), b + Vector3(dx, 0, 0), 0.022, "galva_pylone", 4)
	var n: int = int(a.distance_to(b) / 0.45)
	for k in range(n):
		var q: Vector3 = a.lerp(b, float(k) / n)
		RemonteeKit.barre(py, q + Vector3(-0.2, 0, 0), q + Vector3(0.2, 0, 0), 0.013, "galva_pylone", 3)


## Palées : sous chaque poutre de la tête, deux jambes évasées et leurs croix ; d'une palée à l'autre, longerons et diagonales.
static func _palees(py: PyloneTreillis, m: String, n: int, compression: bool) -> void:
	var places: Array = _places(py, compression)
	var jambes: Array = []
	var x_h: float = 1.25
	for k in range(n):
		var z: float = places[k]
		var yb: float = minf(_y(py, z, true), _y(py, z, false)) - (0.55 if compression else 0.75)
		var zp: float = z - (yb * tan(py.pente * 0.45) if compression else -signf(z) * 0.5)      # pieds vers l'amont en pente ; écartés sinon
		var paire: Array = []
		for sx in [-1.0, 1.0]:
			var haut: Vector3 = Vector3(sx * x_h, yb, z)
			var x_p: float = sx * (x_h + 0.075 * yb)
			var ys: float = py._sol(x_p, zp)
			var bas: Vector3 = Vector3(x_p, ys - 0.3, zp)
			RemonteeKit.poutre(py, bas, haut, 0.24, 0.24, m)
			RemonteeKit.boite_en(py, Vector3(1.2, 1.9, 1.2), Vector3(x_p, ys - 0.45, zp), "beton")
			# bras vers le bout de la poutre de tête
			RemonteeKit.poutre(py, haut.lerp(bas, clampf(2.4 / maxf(haut.distance_to(bas), 2.5), 0.0, 0.8)), Vector3(sx * (py.voie * 0.5 - 0.75), yb, z), 0.13, 0.13, m)
			paire.append([bas, haut])
		var h: float = paire[0][1].y - maxf(paire[0][0].y, paire[1][0].y)
		var np: int = maxi(1, int(round(h / 3.6)))
		for j in range(np):
			var u0: float = lerpf(0.06, 1.0, float(j) / np)
			var u1: float = lerpf(0.06, 1.0, float(j + 1) / np)
			_croix(py, paire[0][0].lerp(paire[0][1], u0), paire[0][0].lerp(paire[0][1], u1), paire[1][0].lerp(paire[1][1], u0), paire[1][0].lerp(paire[1][1], u1), 0.09, m)
		jambes.append(paire)
	for k2 in range(n - 1):
		for c in range(2):
			var a: Array = jambes[k2][c]
			var b: Array = jambes[k2 + 1][c]
			for u in [0.42, 0.97]:
				RemonteeKit.poutre(py, (a[0] as Vector3).lerp(a[1], u), (b[0] as Vector3).lerp(b[1], u), 0.12, 0.16, m)
			RemonteeKit.poutre(py, (a[0] as Vector3).lerp(a[1], 0.42), (b[0] as Vector3).lerp(b[1], 0.97), 0.09, 0.09, m)
			RemonteeKit.poutre(py, (b[0] as Vector3).lerp(b[1], 0.42), (a[0] as Vector3).lerp(a[1], 0.97), 0.09, 0.09, m)
	for sx2 in [-1.0, 1.0]:
		_guide(py, sx2, py.l_sabot * 0.44, -py.l_sabot * 0.44, m, places, x_h)
	var j0: Array = jambes[0][1]
	_echelle(py, (j0[0] as Vector3) + Vector3(0.3, 0.4, 0.25), (j0[1] as Vector3) + Vector3(0.3, 0.2, 0.25))


## Sortie de gare : z = 0 au milieu de la courbe ; le nez de la gare est à +sortie[0], le bout de la courbe à −sortie[1].
static func _sortie_de_gare(py: PyloneTreillis, m: String) -> void:
	var so: Vector2 = py.get_meta("sortie")
	var x0: float = py.voie * 0.5
	var yp: float = LigneRemontee.DY_PORTEUR_PULSE
	for sx in [-1.0, 1.0]:
		_voie(py, m, sx, so.x, -so.y - 1.0, int(py.get_meta("n_montee" if _montee(py, sx) else "n_descente", 17)), true, true, so.y, -so.y)
	# portique court au départ de la courbe, palée haute à son bout
	var z_p: float = so.y * 0.55
	var z_h: float = -so.y * 0.72
	var y_p: float = minf(_y(py, z_p, true), _y(py, z_p, false)) + yp
	var y_h: float = minf(_y(py, z_h, true), _y(py, z_h, false)) + yp
	for sx2 in [-1.0, 1.0]:
		var xs: float = sx2 * 1.15
		RemonteeKit.poutre(py, Vector3(xs, py._sol(xs, z_p) - 0.3, z_p), Vector3(xs, y_p - 0.55, z_p), 0.24, 0.24, m)
		RemonteeKit.poutre(py, Vector3(xs, y_p - 1.7, z_p), Vector3(sx2 * (x0 - 0.35), y_p - 0.35, z_p), 0.14, 0.14, m)
	RemonteeKit.poutre(py, Vector3(-x0 + DX_JOUE, y_p - 0.45, z_p), Vector3(x0 - DX_JOUE, y_p - 0.45, z_p), 0.20, 0.24, m)
	# palée haute : quatre montants, croix de face et de côté, traverses, plots
	var dz: float = 0.95
	var mon: Array = []
	for z in [z_h + dz, z_h - dz]:
		var paire: Array = []
		for sx3 in [-1.0, 1.0]:
			var xb: float = sx3 * 1.55
			var bas: Vector3 = Vector3(xb, py._sol(xb, z) - 0.3, z)
			var haut: Vector3 = Vector3(sx3 * 1.35, minf(_y(py, z, true), _y(py, z, false)) + yp - 0.5, z)
			RemonteeKit.poutre(py, bas, haut, 0.22, 0.22, m)
			RemonteeKit.boite_en(py, Vector3(0.9, 1.5, 0.9), Vector3(xb, bas.y + 0.05, z), "beton")
			RemonteeKit.poutre(py, bas.lerp(haut, 0.66), Vector3(sx3 * (x0 - 0.35), haut.y + 0.15, z), 0.16, 0.16, m)
			paire.append([bas, haut])
		RemonteeKit.poutre(py, Vector3(-x0 + DX_JOUE, paire[0][1].y + 0.05, z), Vector3(x0 - DX_JOUE, paire[0][1].y + 0.05, z), 0.20, 0.28, m)
		for u in [[0.05, 0.5], [0.5, 1.0]]:
			_croix(py, paire[0][0].lerp(paire[0][1], u[0]), paire[0][0].lerp(paire[0][1], u[1]), paire[1][0].lerp(paire[1][1], u[0]), paire[1][0].lerp(paire[1][1], u[1]), 0.10, m)
		mon.append(paire)
	for c in range(2):
		_croix(py, mon[0][c][0], mon[0][c][1], mon[1][c][0], mon[1][c][1], 0.09, m)
	# contreventement à plat, d'un rail à l'autre, du nez à la palée (photo : grandes diagonales et traverses rondes)
	var z_t: Array = [so.x - 0.6, lerpf(so.x, z_p, 0.5), z_p, lerpf(z_p, z_h, 0.5), z_h + dz]
	for k in range(z_t.size()):
		var zt: float = z_t[k]
		var yt: float = minf(_y(py, zt, true), _y(py, zt, false)) + yp - 0.28
		var a: Vector3 = Vector3(-x0 + DX_JOUE, yt, zt)
		var b: Vector3 = Vector3(x0 - DX_JOUE, yt, zt)
		if k != 2:
			RemonteeKit.barre(py, a, b, 0.07, m, 6)
		if k > 0:
			var za: float = z_t[k - 1]
			var ya: float = minf(_y(py, za, true), _y(py, za, false)) + yp - 0.28
			RemonteeKit.barre(py, Vector3((-x0 + DX_JOUE) * (1.0 if k % 2 == 0 else -1.0), ya, za), Vector3((x0 - DX_JOUE) * (1.0 if k % 2 == 0 else -1.0), yt, zt), 0.05, m, 6)
	for sx4 in [-1.0, 1.0]:
		_guide(py, sx4, so.x, -so.y, m, [z_p, z_h], 1.25)
	# renvoi des porteurs : deux roues pleines à six trous sur leur massif, câbles tendus du bout de la courbe à la roue, fosse couverte
	var zr: float = lerpf(z_p, z_h, 0.28)
	var ys: float = py._sol(0.0, zr)
	var rr: float = 1.45
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	for sx5 in [-1.0, 1.0]:
		var o: Vector3 = Vector3(sx5 * 0.42, ys + 0.75, zr)
		RemonteeKit.cylindre(py, rr, rr, 0.10, Transform3D(ax, o), m, 28)
		RemonteeKit.cylindre(py, rr + 0.06, rr + 0.06, 0.05, Transform3D(ax, o + Vector3(0.06, 0, 0)), m, 28)
		RemonteeKit.cylindre(py, rr + 0.06, rr + 0.06, 0.05, Transform3D(ax, o + Vector3(-0.06, 0, 0)), m, 28)
		for i in range(6):
			var an: float = TAU * i / 6.0
			RemonteeKit.cylindre(py, 0.17, 0.17, 0.19, Transform3D(ax, o + Vector3(0, sin(an), cos(an)) * 0.92), "noir_mat", 12)
		var h_c: Vector3 = Vector3(sx5 * (x0 - 0.30), minf(_y(py, z_h, true), _y(py, z_h, false)) + yp - 0.18, z_h - dz)
		RemonteeKit.barre(py, h_c, o + Vector3(0, rr * 0.94, -rr * 0.34), 0.026, "acier_noir", 5)
	RemonteeKit.barre(py, Vector3(-0.7, ys + 0.75, zr), Vector3(0.7, ys + 0.75, zr), 0.10, "acier", 10)
	RemonteeKit.boite_en(py, Vector3(2.0, 1.5, 1.5), Vector3(0, ys - 0.1, zr - 0.4), "beton")
	RemonteeKit.boite_en(py, Vector3(2.6, 1.3, 3.4), Vector3(0, ys + 0.05, zr + 2.6), "beton")
	RemonteeKit.boite_en(py, Vector3(2.8, 0.16, 3.6), Vector3(0, ys + 0.78, zr + 2.6), m)
	# plancher de service en bois au pied de la palée
	RemonteeKit.boite_en(py, Vector3(5.2, 0.16, 3.4), Vector3(0, maxf(py._sol(-1.6, z_h), py._sol(1.6, z_h)) + 0.35, z_h), m)
