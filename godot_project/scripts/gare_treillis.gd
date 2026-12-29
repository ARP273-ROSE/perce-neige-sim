class_name GareTreillis
extends RefCounted
## Gares de téléphérique à beffroi de treillis décrites par la station (réglage de ligne « beffrois » : {"aval": fiche,
## "amont": fiche}) : par-dessus les supports de câble et les quais communs (Telepherique._gares_grande_motte), la grande
## charpente triangulée qui réunit les deux voies, sa couronne au-dessus des porteurs, ses jambes arrière ; en bas, le
## bâtiment derrière la tête d'acier (murs par bandes comme GareFunitel, toit cintré ou plat). Cotes ESTIMÉES sur photos.
##   {"matiere": matière, "couronne": m au-dessus des supports, "debord": m, "jambes": bool, "nom": bool,
##    "casque": {"mur": matière, "sous_toit": matière, "rive": matière, "bardage": bool}   grande coiffe inclinée ouverte
##        vers la ligne, au-dessus des quais, à la place de la couronne,
##    "murs": [bande, …], "toit": "cintre" | "plat", "toit_matiere": matière, "sous_toit": matière}

const TOITS: Array = ["cintre", "plat"]
const DX_POTEAU: float = 2.15          # poteaux des supports (Telepherique._sabots_tph), de part et d'autre de la voie


static func fiche(lg: LigneRemontee, aval: bool) -> Dictionary:
	var r: Variant = lg.reglage("beffrois", {})
	return (r as Dictionary).get("aval" if aval else "amont", {}) if r is Dictionary else {}


## Charpente, dans le repère de la gare ; z_nez : z du nez de gare, s : +1 si l'arrière est vers +z ; hc : porteurs au
## quai ; lq : longueur du quai ; sol(x, z).
static func construire(lg: LigneRemontee, g: Node3D, f: Dictionary, z_nez: float, s: float, hc: float, lq: float, sol: Callable) -> void:
	var m: String = f.get("matiere", "galva_pylone")
	var xv: float = lg.voie * 0.5
	var xi: float = maxf(xv - DX_POTEAU, 0.8)
	var xe: float = xv + DX_POTEAU
	var hk: float = f.get("couronne", 2.6)
	var db: float = f.get("debord", 1.4)
	var y0: float = hc + 2.2                                 # dessus des portiques des supports
	var y1: float = y0 + hk
	var za: float = z_nez + s * 0.6
	var zb: float = z_nez + s * (lq - 0.6)
	var zm: float = (za + zb) * 0.5
	if f.has("casque"):
		_casque(lg, g, f["casque"], [z_nez, s, hc, lq, y0, xe], sol)
		return
	var P := func(x: float, y: float, z: float) -> Vector3:
		return Vector3(x, y, z)
	var b := func(p: Vector3, q: Vector3, w: float) -> void:
		RemonteeKit.poutre(g, p, q, w, w, m)
	# couronne : deux fermes en travers (nez et milieu du quai), poutre haute qui déborde, liens en long
	for z in [za, zm]:
		if z == zm:
			b.call(P.call(-xe, y0, z), P.call(xe, y0, z), 0.26)
		RemonteeKit.boite_en(g, Vector3(2.0 * (xe + db), 0.42, 0.30), Vector3(0, y1, z), m)
		var xs: Array = [-xe, -xi, 0.0, xi, xe]
		for k in range(xs.size()):
			if absf(xs[k]) == xi:
				b.call(P.call(xs[k], y0, z), P.call(xs[k], y1, z), 0.24)
			if k < xs.size() - 1:
				var bas_g: bool = k % 2 == 0
				b.call(P.call(xs[k], y0 if bas_g else y1, z), P.call(xs[k + 1], y1 if bas_g else y0, z), 0.15)
	for x in [-xe, -xi, xi, xe]:
		b.call(P.call(x, y0, za), P.call(x, y0, zb), 0.20)
		b.call(P.call(x, y1, za), P.call(x, y1, zm), 0.18)
		b.call(P.call(x, y0, za), P.call(x, y1, zm), 0.12)
		b.call(P.call(x, y1, zm), P.call(x, y0, zb), 0.18)
	for q in [[za, zm], [zm, zb]]:
		b.call(P.call(-xi, y0, q[0]), P.call(xi, y0, q[1]), 0.12)
		b.call(P.call(xi, y0, q[0]), P.call(-xi, y0, q[1]), 0.12)
	# passerelle d'entretien entre les voies, au niveau des supports
	RemonteeKit.boite_en(g, Vector3(2.0 * xi - 0.3, 0.05, absf(zb - za)), Vector3(0, y0 + 0.14, zm), "caillebotis")
	for sx in [-1.0, 1.0]:
		var xg: float = sx * (xi - 0.2)
		for h in [0.6, 1.15]:
			RemonteeKit.barre(g, Vector3(xg, y0 + h, za), Vector3(xg, y0 + h, zb), 0.025, "galva", 6)
	# tour centrale : panneaux croisés entre les poteaux intérieurs, au-dessus de la tête des passagers
	var ya: float = 3.4
	var np: int = maxi(1, int(round((y0 - ya) / 3.2)))
	for z in [za, zb]:
		for k in range(np):
			var u0: float = lerpf(ya, y0, float(k) / np)
			var u1: float = lerpf(ya, y0, float(k + 1) / np)
			b.call(P.call(-xi, u0, z), P.call(xi, u0, z), 0.18)
			b.call(P.call(-xi, u0, z), P.call(xi, u1, z), 0.13)
			b.call(P.call(xi, u0, z), P.call(-xi, u1, z), 0.13)
	for sx in [-1.0, 1.0]:
		for k in range(np):
			var v0: float = lerpf(ya, y0, float(k) / np)
			var v1: float = lerpf(ya, y0, float(k + 1) / np)
			b.call(P.call(sx * xi, v0, za), P.call(sx * xi, v0, zb), 0.16)
			b.call(P.call(sx * xi, v0, za), P.call(sx * xi, v1, zm), 0.12)
			b.call(P.call(sx * xi, v1, zm), P.call(sx * xi, v0, zb), 0.12)
	# jambes arrière écartées : elles reprennent la traction des porteurs
	if bool(f.get("jambes", false)):
		for sx in [-1.0, 1.0]:
			var xp: float = sx * (xe + 1.7)
			var zp: float = zb + s * 7.0
			var yp: float = float(sol.call(xp, zp))
			var pied: Vector3 = Vector3(xp, yp + 0.1, zp)
			var tete: Vector3 = Vector3(sx * xe, y0, zb)
			b.call(pied, tete, 0.34)
			RemonteeKit.boite_en(g, Vector3(1.3, 1.4, 1.3), Vector3(xp, yp - 0.45, zp), "beton")
			# contre-fiche vers le poteau, en deux points
			for u in [0.45, 0.72]:
				var r: Vector3 = pied.lerp(tete, u)
				b.call(r, P.call(sx * xe, r.y, zb), 0.14)
				b.call(r, P.call(sx * xe, minf(r.y + 2.4, y0), zb), 0.11)
	if bool(f.get("nom", false)):
		RemonteeKit.boite_en(g, Vector3(2.0 * xi + 1.4, 0.95, 0.10), Vector3(0, ya + 0.2, zb + s * 0.32), "peinture_anthracite")
		for face in [1.0, -1.0]:
			var lab: MeshInstance3D = RemonteeKit.texte_fige(g, lg.nom_ligne, 96, 0.0065, Color(0.95, 0.95, 0.95))
			lab.position = Vector3(0, ya + 0.2, zb + s * 0.32 + face * 0.08)
			lab.rotation.y = 0.0 if face > 0.0 else PI


## Plaque plane d'épaisseur `e` : quatre coins dans l'ordre.
static func _plaque(n: Node3D, q: Array, e: float, m: String) -> void:
	var nn: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized() * e * 0.5
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dehors: Vector3) -> void:
		var no: Vector3 = (b - a).cross(c - a).normalized()
		var t: Array = [a, b, c, a, c, d]
		# (Godot : faces avant dans le sens des aiguilles d'une montre)
		if no.dot(dehors) > 0.0:
			t = [a, c, b, a, d, c]
		for v in t:
			st.set_normal(dehors.normalized())
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
	face.call(q[0] + nn, q[1] + nn, q[2] + nn, q[3] + nn, nn)
	face.call(q[0] - nn, q[1] - nn, q[2] - nn, q[3] - nn, -nn)
	var c0: Vector3 = ((q[0] as Vector3) + q[1] + q[2] + q[3]) * 0.25
	for k in range(4):
		var a: Vector3 = q[k]
		var b: Vector3 = q[(k + 1) % 4]
		var o: Vector3 = (a + b) * 0.5 - c0
		o -= (b - a).normalized() * o.dot((b - a).normalized())
		face.call(a - nn, b - nn, b + nn, a + nn, o)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = MeshMerge.valider(st)
	mi.material_override = RemonteeKit.mat(m)
	n.add_child(mi)


## Coiffe de gare : deux flancs qui s'évasent vers le haut, toit montant vers la ligne et débordant devant le nez,
## sous-face de bois, retombée à l'arrière. Rien sous 3,2 m : on circule librement dessous.
const Y_FLANC: float = 3.2
const EVASEMENT: float = 0.16


static func _casque(lg: LigneRemontee, g: Node3D, c: Dictionary, r: Array, sol: Callable) -> void:
	var z_nez: float = r[0]
	var s: float = r[1]
	var hc: float = r[2]
	var lq: float = r[3]
	var y0: float = r[4]
	var xb: float = float(r[5]) + 0.9
	var aval: bool = s > 0.0
	var mur: String = c.get("mur", "peinture_anthracite")
	var ss: String = c.get("sous_toit", "bois_blond")
	var rive: String = c.get("rive", mur)
	const AV: float = 5.0                    # débord devant le nez
	# au-dessus du chariot au bout du débord, où le câble est déjà plus haut qu'au quai
	var L: float = lg.longueur_h()
	var y_l: float = lg.y_cable(AV if aval else L - AV, true) - lg.terrain(0.0 if aval else L)
	var y_av: float = maxf(y0 + 3.0, maxf(y_l, hc) + 3.6)
	var za: float = z_nez - s * AV
	var zm: float = z_nez + s * (lq - 0.2)
	var y_m: float = y0 + 0.9
	var zr: float = zm + s * (5.0 if aval else 7.0)
	var y_r: float = 5.6 if aval else hc + 1.7
	var x := func(y: float) -> float:
		return xb + EVASEMENT * (y - Y_FLANC)
	for sx in [-1.0, 1.0]:
		var p := func(y: float, z: float) -> Vector3:
			return Vector3(sx * float(x.call(y)), y, z)
		_plaque(g, [p.call(Y_FLANC, z_nez + s * 1.5), p.call(y_av, za), p.call(y_m, zm), p.call(Y_FLANC, zm)], 0.24, mur)
		_plaque(g, [p.call(Y_FLANC, zm), p.call(y_m, zm), p.call(y_r, zr), p.call(Y_FLANC, zr)], 0.24, mur)
		if bool(c.get("bardage", false)):
			# joints de bardage, dans le sens de la pente
			for k in range(1, 14):
				var u: float = k / 14.0
				var a: Vector3 = (p.call(Y_FLANC, z_nez + s * 1.5) as Vector3).lerp(p.call(Y_FLANC, zm), u)
				var b: Vector3 = (p.call(y_av, za) as Vector3).lerp(p.call(y_m, zm), u)
				RemonteeKit.poutre(g, a + Vector3(sx * 0.13, 0, 0), b + Vector3(sx * 0.13, 0, 0), 0.06, 0.06, mur)
		# poteaux inclinés qui portent les flancs
		for z in [z_nez + s * 1.7, zm - s * 0.2]:
			var xs: float = sx * (xb - 0.05)
			var ys: float = minf(float(sol.call(xs, z)), 0.0)
			RemonteeKit.poutre(g, Vector3(xs, ys - 0.6, z), Vector3(xs, Y_FLANC + 0.5, z), 0.36, 0.36, "galva_pylone")
		RemonteeKit.poutre(g, Vector3(sx * (xb - 0.3), Y_FLANC + 0.2, z_nez + s * 1.7), Vector3(sx * (float(x.call(y_av)) - 0.7), y_av - 0.7, za + s * 1.0), 0.26, 0.26, "galva_pylone")
	var t := func(y: float, z: float, sx: float) -> Vector3:
		return Vector3(sx * (float(x.call(y)) + 0.25), y, z)
	for pan in [[y_av, za, y_m, zm], [y_m, zm, y_r, zr]]:
		var q: Array = [t.call(pan[0], pan[1], -1.0), t.call(pan[0], pan[1], 1.0), t.call(pan[2], pan[3], 1.0), t.call(pan[2], pan[3], -1.0)]
		var bas: Array = []
		var neige: Array = []
		for v in q:
			bas.append((v as Vector3) + Vector3(-signf(v.x) * 0.45, -0.26, 0))
			neige.append((v as Vector3) + Vector3(-signf(v.x) * 0.3, 0.24, 0))
		_plaque(g, q, 0.26, mur)
		_plaque(g, bas, 0.16, ss)
		_plaque(g, neige, 0.20, "neige_damee")
		# pannes sous le toit
		for k in range(1, 5):
			var a2: Vector3 = (bas[0] as Vector3).lerp(bas[3], k / 5.0) + Vector3(0.1, -0.2, 0)
			var b2: Vector3 = (bas[1] as Vector3).lerp(bas[2], k / 5.0) + Vector3(-0.1, -0.2, 0)
			RemonteeKit.poutre(g, a2, b2, 0.18, 0.28, "galva_pylone")
	# rive de façade
	RemonteeKit.boite_en(g, Vector3(2.0 * float(x.call(y_av)) + 0.5, 1.0, 0.30), Vector3(0, y_av - 0.28, za), rive)


## Bâtiment derrière la tête d'acier (repère de la gare, façade à z = 0,3) : mêmes demi-largeur, longueur et pied que le
## bâtiment commun, dont les collisions restent justes. Rend faux si la fiche n'en décrit pas.
static func batiment(lg: LigneRemontee, bat: Node3D, f: Dictionary, hx: float, prof: float, y_bas: float) -> bool:
	var murs: Array = f.get("murs", [])
	if murs.is_empty():
		return false
	const H: float = 5.0
	var z0: float = 0.3
	var z1: float = z0 + prof
	# (dessus 7,5 cm au-dessus du quai, 3,5 au-dessus du platelage : gare de plain-pied, le relief affleurait la dalle sur 131 m² —
	# bas de la Saulire, banc_sols_gares, 28/12/2026)
	RemonteeKit.boite_en(bat, Vector3(2.0 * hx, 0.075 - y_bas, prof), Vector3(0, (0.075 + y_bas) * 0.5, (z0 + z1) * 0.5), "beton")
	for c in [[Vector2(-hx, z0), Vector2(-hx, z1), Vector2(-1, 0)], [Vector2(hx, z0), Vector2(hx, z1), Vector2(1, 0)],
			[Vector2(-hx, z1), Vector2(hx, z1), Vector2(0, 1)], [Vector2(-hx, z0), Vector2(hx, z0), Vector2(0, -1)]]:
		var y: float = 0.0
		var l: Array = GareFunitel._bandes(murs, H)
		for bd in l:
			GareFunitel._bande(bat, c[0], c[1], c[2], y, 0.0, bd)
			y += float(bd["h"])
	var mt: String = f.get("toit_matiere", "peinture_anthracite")
	var ms: String = f.get("sous_toit", mt)
	if String(f.get("toit", "plat")) == "plat":
		RemonteeKit.boite_en(bat, Vector3(2.0 * hx + 0.8, 0.35, prof + 0.8), Vector3(0, H + 0.17, (z0 + z1) * 0.5), mt)
		RemonteeKit.coussin(bat, Vector3(2.0 * hx + 0.4, 0.34, prof + 0.4), Transform3D(Basis.IDENTITY, Vector3(0, H + 0.48, (z0 + z1) * 0.5)), "neige_damee", 0.15)
		return true
	# toit cintré en travers : arc de 1,9 m de flèche, sous-face de bois, pignons vitrés sous l'arc
	const N: int = 10
	const FL: float = 1.9
	var xb: float = hx + 1.0
	var arc := func(k: float) -> Vector2:
		var x: float = lerpf(-xb, xb, k / N)
		return Vector2(x, H - 0.25 + FL * (1.0 - pow(x / xb, 2.0)))
	for k in range(N):
		var p: Vector2 = arc.call(float(k))
		var q: Vector2 = arc.call(float(k + 1))
		var bs: Basis = Basis(Vector3.BACK, atan2(q.y - p.y, q.x - p.x))
		var c: Vector3 = Vector3((p.x + q.x) * 0.5, (p.y + q.y) * 0.5, (z0 + z1) * 0.5)
		var w: float = p.distance_to(q) + 0.05
		RemonteeKit.boite(bat, Vector3(w, 0.30, prof + 1.8), Transform3D(bs, c + bs.y * 0.17), ms)
		RemonteeKit.boite(bat, Vector3(w, 0.12, prof + 2.0), Transform3D(bs, c + bs.y * 0.38), mt)
		RemonteeKit.boite(bat, Vector3(w, 0.26, prof + 1.7), Transform3D(bs, c + bs.y * 0.57), "neige_damee")
		var xm: float = clampf(c.x, -hx + 0.1, hx - 0.1)
		var hv: float = H - 0.25 + FL * (1.0 - pow(xm / xb, 2.0)) - H + 0.1
		if hv > 0.15 and absf(c.x) < hx:
			for z in [z0 + 0.02, z1 - 0.02]:
				RemonteeKit.boite_en(bat, Vector3(q.x - p.x - 0.12, hv, 0.10), Vector3(c.x, H + hv * 0.5, z), "vitrage_sombre")
				RemonteeKit.boite_en(bat, Vector3(0.12, hv, 0.14), Vector3(p.x, H + hv * 0.5, z), ms)
	return true
