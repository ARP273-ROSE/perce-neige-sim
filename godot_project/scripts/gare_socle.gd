class_name GareSocle
extends RefCounted
## Gare de funitel à l'étage (clé « socle » d'une halle, GareFunitel) : quai au-dessus de la neige sur un socle de béton,
## rampe enneigée le long de la façade droite (côté montée) jusqu'à un porche de bois, d'où l'on entre dans la halle ;
## de l'autre côté, une loge en encorbellement sur poteaux avec son escalier à vis. D'après photos (Perdrix, départ).
## Rampe et porche : largeur, pente et place relevées au laser. Le niveau du quai est le réglage « quai_aval » de la ligne,
## et le terrain reste naturel autour (« gares_accrochees »).
## Repère : celui de l'enveloppe (z vers le fond, x à droite quand on regarde depuis la gare vers la ligne), gare aval seulement.

const ENTERRE: float = 0.15          # la rampe finit sous la neige : ni marche ni bord franc
const Z_MIN: float = -14.0           # la rampe ne va pas plus loin devant la gare
const E_PARAPET: float = 0.14
const H_PARAPET: float = 1.05


static func fiche(lg: LigneRemontee, aval: bool) -> Dictionary:
	return GareFunitel.fiche(lg, aval).get("socle", {}) if aval else {}


## Bord droit de la halle, bord extérieur de la rampe.
static func _x(lg: LigneRemontee, s: Dictionary) -> Vector2:
	var w: float = float(GareFunitel.cotes(lg, true)["W"]) + 0.08
	return Vector2(w, w + float(s["rampe"][0]))


## Sol sous un point, sous le quai (repère de la gare aval).
static func _sol(lg: LigneRemontee, x: float, z: float) -> float:
	return lg._sol(x, z) - lg.terrain(0.0)


## Pied de la rampe : premier z, en descendant vers la ligne, où elle est sous la neige sur toute sa largeur.
static func z_pied(lg: LigneRemontee, s: Dictionary) -> float:
	var x: Vector2 = _x(lg, s)
	var z: float = float(s["rampe"][2])
	while z > Z_MIN:
		var bas: float = INF
		for k in range(4):
			bas = minf(bas, _sol(lg, lerpf(x.x, x.y, k / 3.0), z))
		if y_rampe(s, z) <= bas - ENTERRE:
			break
		z -= 0.25
	return z


static func y_rampe(s: Dictionary, z: float) -> float:
	return minf((z - float(s["rampe"][2])) * float(s["rampe"][1]), 0.0)


## Pied de la rampe, au milieu, 2 m avant (repère de la ligne) : là où arrivent les skieurs ; INF sans socle.
static func acces(lg: LigneRemontee) -> Vector3:
	var s: Dictionary = fiche(lg, true)
	if s.is_empty():
		return Vector3.INF
	var x: Vector2 = _x(lg, s)
	var z: float = z_pied(lg, s) - 2.0
	return Vector3((x.x + x.y) * 0.5, lg._sol((x.x + x.y) * 0.5, z), z)


## Dessus de la halle, du porche et de la rampe (repère de la ligne), à la place du terrassement.
static func plancher(lg: LigneRemontee, s: Dictionary) -> PackedVector3Array:
	var c: Dictionary = GareFunitel.cotes(lg, true)
	var y0: float = lg.terrain(0.0)
	var W: float = c["W"]
	var x: Vector2 = _x(lg, s)
	var o: PackedVector3Array = PackedVector3Array()
	var rect := func(xa: float, xb: float, za: float, zb: float, ya: float, yb: float) -> void:
		var a: Vector3 = Vector3(xa, y0 + ya, za)
		var b: Vector3 = Vector3(xb, y0 + ya, za)
		var d: Vector3 = Vector3(xb, y0 + yb, zb)
		o.append_array(PackedVector3Array([a, b, d, a, d, Vector3(xa, y0 + yb, zb)]))
	rect.call(-W, W, float(c["z0"]) - 0.1, c["zf"], 0.0, 0.0)
	rect.call(-float(c["xm"]), c["xm"], c["zf"], c["zs"], 0.0, 0.0)
	var zh: float = s["rampe"][2]
	rect.call(W, x.y, zh, s["porche"][1], 0.0, 0.0)
	var z: float = z_pied(lg, s)
	var n: int = maxi(1, int(ceil((zh - z) / 2.0)))
	for i in range(n):
		var a: float = lerpf(z, zh, float(i) / n)
		var b: float = lerpf(z, zh, (i + 1.0) / n)
		rect.call(W, x.y, a, b, y_rampe(s, a), y_rampe(s, b))
	return o


## Profondeur du socle : jusque sous la neige la plus basse autour de la halle.
static func _fond(lg: LigneRemontee, c: Dictionary, xe: float) -> float:
	var bas: float = 0.0
	for x in [-float(c["W"]), 0.0, float(c["W"]), xe]:
		var z: float = 0.0
		while z <= float(c["zs"]):
			bas = minf(bas, _sol(lg, x, z))
			z += 3.0
	return bas - 0.8


static func construire(lg: LigneRemontee, n: Node3D, s: Dictionary) -> void:
	var c: Dictionary = GareFunitel.cotes(lg, true)
	var W: float = c["W"]
	var xm: float = c["xm"]
	var x: Vector2 = _x(lg, s)
	var m: String = s["m"]
	var fond: float = _fond(lg, c, x.y)
	# murs du socle, au nu des murs de la halle
	var mur: Dictionary = {"h": -fond - 0.02, "m": m}
	for q in [[Vector2(-W, c["z0"]), Vector2(-W, c["zf"]), Vector2(-1, 0)], [Vector2(W, c["z0"]), Vector2(W, c["zf"]), Vector2(1, 0)],
			[Vector2(-W, c["zf"]), Vector2(-xm, c["zf"]), Vector2(0, 1)], [Vector2(xm, c["zf"]), Vector2(W, c["zf"]), Vector2(0, 1)],
			[Vector2(-xm, c["zf"]), Vector2(-xm, c["zs"]), Vector2(-1, 0)], [Vector2(xm, c["zf"]), Vector2(xm, c["zs"]), Vector2(1, 0)],
			[Vector2(-xm, c["zs"]), Vector2(xm, c["zs"]), Vector2(0, 1)]]:
		GareFunitel._bande(n, q[0], q[1], q[2], fond, 0.0, mur)
	GareFunitel.FosseFunitel.mur_avant(lg, n, true, float(c["z0"]), W, fond, m)
	# bavette de tôle au bord avant des deux voies, au fond de la fosse (photos : ni garde-corps ni liseré, un seuil d'acier sur le béton)
	var rr: float = c["R"]
	var yb0: float = -GareFunitel.FosseFunitel.PROF - 0.04 if GareFunitel.FosseFunitel.active(lg, true) else 0.0
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(2.0 * GareFunitel.PASSAGE, 0.10, 0.42), Vector3(sx * rr, yb0, float(c["z0"]) - 0.12), "galva_pylone")
		RemonteeKit.boite_en(n, Vector3(2.0 * GareFunitel.PASSAGE, 0.22, 0.03), Vector3(sx * rr, yb0 - 0.13, float(c["z0"]) - 0.34), "galva_pylone")
	# portes de service dans le socle, à gauche : [z, largeur, hauteur], au niveau de la neige
	for p in s.get("portes", []):
		var yb: float = _sol(lg, -W - 0.5, p[0])
		RemonteeKit.boite_en(n, Vector3(0.10, float(p[2]), float(p[1])), Vector3(-W - 0.10, yb + float(p[2]) * 0.5, p[0]), "galva_sombre")
	_rampe(lg, n, s, x, fond, m)
	if not bool(s.get("brut", false)):
		_porche(n, s, x)
	if s.has("loge"):
		_loge(lg, n, s["loge"], W)


static func _rampe(lg: LigneRemontee, n: Node3D, s: Dictionary, x: Vector2, fond: float, m: String) -> void:
	var zh: float = s["rampe"][2]
	var zp: float = z_pied(lg, s)
	var ze: float = s["porche"][1]
	var brut: bool = s.get("brut", false)
	# corps : profil en long (z, y) extrudé en travers ; le dessus reste sous la neige de la rampe
	var w: Node3D = Node3D.new()
	w.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO)      # (x du profil → z de la gare, z → −x)
	n.add_child(w)
	GareFunitel._prisme(w, PackedVector2Array([Vector2(zp, y_rampe(s, zp) - 0.14), Vector2(zh, -0.14), Vector2(ze, -0.14), Vector2(ze, fond), Vector2(zp, fond)]),
		-x.y, -x.x, m)
	RemonteeKit.boite_en(n, Vector3(x.y - x.x, 0.18, ze - zh), Vector3((x.x + x.y) * 0.5, -0.03, (zh + ze) * 0.5), "beton")
	# parapet de bois : bord extérieur, puis bout du porche ; main courante des deux côtés
	var za: float = zp + 1.2
	var k: int = maxi(1, int(round((zh - za) / 2.0)))
	for i in range(k):
		var a: float = lerpf(za, zh, float(i) / k)
		var b: float = lerpf(za, zh, (i + 1.0) / k)
		_pan(n, Vector3(x.y, y_rampe(s, a), a), Vector3(x.y, y_rampe(s, b), b), brut)
	_pan(n, Vector3(x.y, 0, zh), Vector3(x.y, 0, ze), brut)
	_pan(n, Vector3(x.x, 0, ze), Vector3(x.y, 0, ze), brut)
	var zm: float = maxf(za, float(GareFunitel.cotes(lg, true)["z0"]) + 0.3)       # (main courante sur le mur : pas au-delà de son coin)
	RemonteeKit.barre(n, Vector3(x.x + 0.16, y_rampe(s, zm) + 0.95, zm), Vector3(x.x + 0.16, 0.95, zh), 0.025, "galva_pylone", 6)
	for i in range(k + 1):
		var z: float = lerpf(zm, zh, float(i) / k)
		RemonteeKit.barre(n, Vector3(x.x + 0.02, y_rampe(s, z) + 0.95, z), Vector3(x.x + 0.16, y_rampe(s, z) + 0.95, z), 0.02, "galva_pylone", 6)


## Pan de parapet entre deux points de son pied : poteaux, lisse haute, lames.
## `brut` : muret de béton (gare des années 1970), sans bois.
static func _pan(n: Node3D, a: Vector3, b: Vector3, brut: bool = false) -> void:
	if brut:
		RemonteeKit.poutre(n, a + Vector3(0, H_PARAPET * 0.5 - 0.15, 0), b + Vector3(0, H_PARAPET * 0.5 - 0.15, 0), 0.16, H_PARAPET + 0.3, "beton")
		return
	for p in [a, b]:
		RemonteeKit.boite_en(n, Vector3(0.14, H_PARAPET + 0.3, 0.14), (p as Vector3) + Vector3(0, H_PARAPET * 0.5 - 0.15, 0), "bois_blond")
	for h in [0.22, 0.52, 0.82]:
		RemonteeKit.poutre(n, a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.05, 0.24, "bois_blond")
	RemonteeKit.poutre(n, a + Vector3(0, H_PARAPET, 0), b + Vector3(0, H_PARAPET, 0), 0.18, 0.07, "bois_blond")


## Porche : quatre poteaux, ferme apparente face à la rampe, toit à deux pans enneigé.
static func _porche(n: Node3D, s: Dictionary, x: Vector2) -> void:
	const H: float = 3.3
	const A: float = 0.40
	var za: float = s["porche"][0]
	var zb: float = s["porche"][1]
	var xc: float = (x.x + x.y) * 0.5
	var l: float = x.y - x.x
	for z in [za + 0.1, zb - 0.12]:
		for px in [x.x + 0.14, x.y]:
			RemonteeKit.boite_en(n, Vector3(0.22, H + 0.2, 0.22), Vector3(px, H * 0.5 - 0.1, z), "bois_blond")
		RemonteeKit.boite_en(n, Vector3(l + 0.3, 0.24, 0.18), Vector3(xc, H, z), "bois_blond")
		RemonteeKit.boite_en(n, Vector3(0.16, tan(A) * l * 0.5, 0.16), Vector3(xc, H + tan(A) * l * 0.25, z), "bois_blond")
		for sx in [-1.0, 1.0]:
			RemonteeKit.poutre(n, Vector3(xc + sx * l * 0.5, H, z), Vector3(xc, H + tan(A) * l * 0.5, z), 0.16, 0.20, "bois_blond")
			RemonteeKit.poutre(n, Vector3(xc, H + 0.1, z), Vector3(xc + sx * l * 0.25, H + tan(A) * l * 0.25, z), 0.10, 0.12, "bois_blond")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(0.18, 0.24, zb - za), Vector3(xc + sx * l * 0.5, H, (za + zb) * 0.5), "bois_blond")
		var bs: Basis = Basis(Vector3.BACK, -sx * A)
		var lp: float = (l * 0.5 + 0.25) / cos(A)
		var ct: Vector3 = Vector3(xc + sx * (l * 0.5 + 0.25) * 0.5, H + 0.22 + tan(A) * (l * 0.5 - 0.25) * 0.5, (za + zb) * 0.5 - 0.2)
		RemonteeKit.boite(n, Vector3(lp, 0.12, zb - za + 0.8), Transform3D(bs, ct), "bois_blond")
		RemonteeKit.boite(n, Vector3(lp, 0.22, zb - za + 0.6), Transform3D(bs, ct + Vector3(0, 0.18, 0)), "neige_damee")


## Loge en encorbellement à gauche : [z avant, z arrière, saillie] ; pignon vers le dehors, quatre poteaux, escalier à vis.
static func _loge(lg: LigneRemontee, n: Node3D, d: Array, W: float) -> void:
	const H: float = 3.4
	const A: float = 0.42
	var za: float = d[0]
	var zb: float = d[1]
	var xe: float = -W - float(d[2])
	var zc: float = (za + zb) * 0.5
	var lz: float = zb - za
	for bd in [[-0.25, {"h": 1.45, "m": "bois_blond", "cadre": "bois_blond", "pas": 0.9}], [1.2, {"h": 1.3, "m": "vitrage_sombre", "cadre": "bois_blond", "pas": 1.6}],
			[2.5, {"h": H - 2.5, "m": "bois_blond", "cadre": "bois_blond", "pas": 0.9}]]:
		for q in [[Vector2(xe, za), Vector2(xe, zb), Vector2(-1, 0)], [Vector2(xe, za), Vector2(-W, za), Vector2(0, -1)], [Vector2(xe, zb), Vector2(-W, zb), Vector2(0, 1)]]:
			GareFunitel._bande(n, q[0], q[1], q[2], bd[0], 0.0, bd[1])
	var l: float = float(d[2])
	var xc: float = (xe - W) * 0.5
	RemonteeKit.boite_en(n, Vector3(l - 0.1, 0.2, lz - 0.1), Vector3(xc, -0.2, zc), "bois_blond")
	# pignon et toit, faîte vers le dehors
	var w: Node3D = Node3D.new()
	w.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, H, zc))      # (x du profil → z, z → −x)
	n.add_child(w)
	GareFunitel._prisme(w, PackedVector2Array([Vector2(-lz * 0.5, 0), Vector2(lz * 0.5, 0), Vector2(0, tan(A) * lz * 0.5)]), W, -xe, "bois_blond")
	for sz in [-1.0, 1.0]:
		var lp: float = (lz * 0.5 + 0.35) / cos(A)
		var ct: Vector3 = Vector3(xc - 0.25, H + 0.08 + tan(A) * (lz * 0.5 - 0.35) * 0.5, zc + sz * (lz * 0.5 + 0.35) * 0.5)
		var bs: Basis = Basis(Vector3.RIGHT, sz * A)
		RemonteeKit.boite(n, Vector3(l + 0.7, 0.12, lp), Transform3D(bs, ct), "bois_blond")
		RemonteeKit.boite(n, Vector3(l + 0.5, 0.22, lp), Transform3D(bs, ct + Vector3(0, 0.18, 0)), "neige_damee")
		for px in [xe + 0.25, -W - 0.5]:
			var y1: float = _sol(lg, px, zc + sz * (lz * 0.5 - 0.3))
			RemonteeKit.barre(n, Vector3(px, y1 - 0.8, zc + sz * (lz * 0.5 - 0.3)), Vector3(px, -0.25, zc + sz * (lz * 0.5 - 0.3)), 0.10, "galva_pylone", 8)
	# escalier à vis, du sol à la loge
	var y0: float = _sol(lg, xc, zc)
	var nm: int = maxi(4, int(round((-0.1 - y0) / 0.2)))
	RemonteeKit.barre(n, Vector3(xc, y0 - 0.5, zc), Vector3(xc, -0.2, zc), 0.09, "galva_pylone", 8)
	var garde: PackedVector3Array = PackedVector3Array()
	for i in range(nm):
		var t: float = TAU * 1.15 * i / nm
		var y: float = lerpf(y0, -0.2, (i + 1.0) / nm)
		var u: Vector3 = Vector3(cos(t), 0, sin(t))
		RemonteeKit.boite(n, Vector3(1.0, 0.05, 0.30), Transform3D(Basis(Vector3.UP, -t), Vector3(xc, y - 0.02, zc) + u * 0.55), "galva_pylone")
		RemonteeKit.barre(n, Vector3(xc, y, zc) + u * 1.02, Vector3(xc, y + minf(0.95, -0.3 - y), zc) + u * 1.02 if y < -0.35 else Vector3(xc, y + 0.05, zc) + u * 1.02, 0.018, "galva_pylone", 5)
		if y < -1.2:
			garde.append(Vector3(xc, y + 0.95, zc) + u * 1.02)
	for i in range(garde.size() - 1):
		RemonteeKit.barre(n, garde[i], garde[i + 1], 0.024, "galva_pylone", 6)


## Collisions : [taille, centre(, base)] — massif du socle, corps de la rampe à l'extérieur, parapets, fond du porche, loge.
static func boites(lg: LigneRemontee, s: Dictionary) -> Array:
	var c: Dictionary = GareFunitel.cotes(lg, true)
	var W: float = c["W"]
	var x: Vector2 = _x(lg, s)
	var f: float = _fond(lg, c, x.y)
	var o: Array = []
	# (dessus 30 cm sous le quai : c'est le plancher qui porte)
	o.append([Vector3(2.0 * W + 0.14, -f - 0.3, float(c["zf"]) - float(c["z0"]) + 0.14), Vector3(0, (f - 0.3) * 0.5, (float(c["zf"]) + float(c["z0"])) * 0.5)])
	o.append([Vector3(2.0 * float(c["xm"]) + 0.14, -f - 0.3, float(c["zs"]) - float(c["zf"])), Vector3(0, (f - 0.3) * 0.5, (float(c["zf"]) + float(c["zs"])) * 0.5)])
	var zh: float = s["rampe"][2]
	var zp: float = z_pied(lg, s)
	var ze: float = s["porche"][1]
	var za: float = zp + 1.2
	# parapet de la rampe : prolongé jusqu'au sol, c'est aussi le flanc de la rampe
	var hp: float = H_PARAPET - f
	var a: float = atan(float(s["rampe"][1]))
	var ln: float = (zh - za) / cos(a)
	o.append([Vector3(E_PARAPET, hp * cos(a), ln), Vector3(x.y, y_rampe(s, (za + zh) * 0.5) + H_PARAPET - hp * 0.5, (za + zh) * 0.5), Basis(Vector3.RIGHT, -a)])
	o.append([Vector3(E_PARAPET, hp, ze - zh), Vector3(x.y, H_PARAPET - hp * 0.5, (zh + ze) * 0.5)])
	o.append([Vector3(x.y - x.x, hp, E_PARAPET), Vector3((x.x + x.y) * 0.5, H_PARAPET - hp * 0.5, ze)])
	for z in ([] if bool(s.get("brut", false)) else [float(s["porche"][0]) + 0.1, ze - 0.12]):
		o.append([Vector3(0.24, 3.4, 0.24), Vector3(x.y, 1.6, z)])
	if s.has("loge"):
		var d: Array = s["loge"]
		o.append([Vector3(d[2], 4.6, float(d[1]) - float(d[0])), Vector3(-W - float(d[2]) * 0.5, 2.05, (float(d[0]) + float(d[1])) * 0.5)])
	return o


## Contour de la rampe et du porche (repère de la ligne) : le décor en retire les bâtiments relevés.
static func contour(lg: LigneRemontee) -> Array:
	var s: Dictionary = fiche(lg, true)
	if s.is_empty():
		return []
	var x: Vector2 = _x(lg, s)
	var z: float = float(s["porche"][1])
	return [Vector3(x.x, 0, 0), Vector3(x.y, 0, 0), Vector3(x.y, 0, z), Vector3(x.x, 0, z)]
