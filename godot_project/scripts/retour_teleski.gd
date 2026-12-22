class_name RetourTeleski
extends RefCounted
## Gares de retour des téléskis, d'après des photos de lignes réelles (21/12/2026) : à enrouleurs, une grande poulie au bout
## d'une poutre portée par un caisson effilé très incliné ; débrayables à tension, une poulie flottante tirée par un moufle
## vers la tête d'un fût incliné, où pend le contrepoids. Cotes relevées sur photo (ESTIMÉES à 10 % près) : elles suivent la
## voie et la hauteur du câble de chaque ligne. Dessin par TeleskiGare, collisions : boites().


## Fût conique de a (rayon ra) à b (rayon rb).
static func fut(g: Node3D, a: Vector3, b: Vector3, ra: float, rb: float, m: String, seg: int = 18) -> void:
	var y: Vector3 = (b - a).normalized()
	var x: Vector3 = Vector3.RIGHT
	var z: Vector3 = x.cross(y).normalized()
	RemonteeKit.cylindre(g, ra, rb, a.distance_to(b), Transform3D(Basis(x, y, z), (a + b) * 0.5), m, seg)


## Caisson effilé dans le plan YZ : section (largeur en x, profondeur en z) `sa` en a, `sb` en b.
static func caisson(g: Node3D, a: Vector3, b: Vector3, sa: Vector2, sb: Vector2, m: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: Array = []
	for e in [[a, sa], [b, sb]]:
		var s: Vector2 = e[1]
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append((e[0] as Vector3) + Vector3(c.x * s.x * 0.5, 0, c.y * s.y * 0.5))
	var centre: Vector3 = (a + b) * 0.5
	for f in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [0, 1, 2, 3]]:
		var q: Array = [p[f[0]], p[f[1]], p[f[2]], p[f[3]]]
		var n: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).normalized()
		var tri: Array = [0, 1, 2, 0, 2, 3]
		if n.dot((q[0] + q[2]) * 0.5 - centre) > 0.0:
			tri = [0, 2, 1, 0, 3, 2]          # (Godot : face avant dans le sens des aiguilles d'une montre)
		else:
			n = -n
		st.set_normal(n)
		for k in tri:
			st.add_vertex(q[k])
	var aj: Array = st.commit_to_arrays()
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, aj)
	MeshMerge.retenir(mesh, 0, aj)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = RemonteeKit.mat(m)
	g.add_child(mi)


## Petite poulie de renvoi verticale (axe x) : jante et rayons blancs.
static func renvoi(g: Node3D, c: Vector3, r: float) -> void:
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.BACK, Vector3.UP, r, 0.0, TAU, 24), 0.022, "blanc_plaque", 6)
	for k in range(6):
		var a: float = TAU * k / 6.0
		RemonteeKit.barre(g, c, c + Vector3(0, sin(a), cos(a)) * r, 0.013, "blanc_plaque", 5)
	RemonteeKit.cylindre(g, 0.06, 0.06, 0.12, Transform3D(Basis(Vector3.BACK, PI * 0.5), c), "acier", 10)


static func garde_corps(g: Node3D, c: Vector3, lx: float, lz: float) -> void:
	RemonteeKit.boite_en(g, Vector3(lx, 0.04, lz), c, "caillebotis")
	var q: Array = [Vector3(-lx, 0, lz) * 0.5, Vector3(-lx, 0, -lz) * 0.5, Vector3(lx, 0, -lz) * 0.5, Vector3(lx, 0, lz) * 0.5]
	for k in range(4):
		RemonteeKit.barre(g, c + q[k], c + q[k] + Vector3(0, 1.05, 0), 0.018, "galva", 5)
		if k < 3:
			for h in [0.55, 1.05]:
				RemonteeKit.barre(g, c + q[k] + Vector3(0, h, 0), c + q[k + 1] + Vector3(0, h, 0), 0.016, "galva", 5)


static func echelle(g: Node3D, a: Vector3, b: Vector3, ecart: Vector3) -> void:
	for sx in [-0.2, 0.2]:
		RemonteeKit.barre(g, a + ecart + Vector3(sx, 0, 0), b + ecart + Vector3(sx, 0, 0), 0.016, "galva", 5)
	var n: int = int(a.distance_to(b) / 0.32)
	for k in range(1, n):
		var q: Vector3 = a.lerp(b, float(k) / n) + ecart
		RemonteeKit.barre(g, q - Vector3(0.2, 0, 0), q + Vector3(0.2, 0, 0), 0.012, "galva", 4)
	for f in [0.15, 0.5, 0.85]:
		RemonteeKit.barre(g, a.lerp(b, f), a.lerp(b, f) + ecart, 0.014, "galva", 4)


# --- à enrouleurs ---------------------------------------------------------------------------------------------------

## Pied et tête du caisson, entre les deux brins, côté ligne (le câble tire vers la ligne : le caisson penche à l'opposé).
static func _axe_tke(lg: LigneRemontee, tg: TeleskiGare, g_y: float, zc: float) -> Array:
	var zt: float = zc + lg.rayon_poulie(false) + 0.75
	var zb: float = zt + 2.3
	return [Vector3(0, tg._sol_g(0.0, zb) - g_y, zb), Vector3(0, lg.H_CABLE_GARE + 1.75, zt)]


static func enrouleurs(tg: TeleskiGare, g: Node3D, zc: float) -> void:
	var lg: LigneRemontee = tg.lg
	var H: float = lg.H_CABLE_GARE
	var Rp: float = lg.rayon_poulie(false)
	var ax: Array = _axe_tke(lg, tg, g.position.y, zc)
	var pied: Vector3 = ax[0]
	var tete: Vector3 = ax[1]
	RemonteeKit.boite_en(g, Vector3(1.2, 0.8, 1.7), pied + Vector3(0, -0.12, 0), "beton")
	RemonteeKit.boite_en(g, Vector3(0.75, 0.04, 1.25), pied + Vector3(0, 0.30, 0), "galva")
	caisson(g, pied + Vector3(0, 0.28, 0), tete, Vector2(0.50, 1.00), Vector2(0.36, 0.46), "galva")
	# tête, poutre jusqu'au palier de la poulie (dessus à 1,32 m : LigneRemontee._poulie)
	RemonteeKit.boite_en(g, Vector3(0.50, 0.42, 0.62), tete + Vector3(0, -0.12, 0), "galva")
	var yb: float = H + 1.47
	caisson(g, Vector3(0, yb - 0.17, (zc - 0.45 + tete.z) * 0.5), Vector3(0, yb + 0.17, (zc - 0.45 + tete.z) * 0.5),
		Vector2(0.34, tete.z - zc + 0.45), Vector2(0.34, tete.z - zc + 0.45), "galva")
	RemonteeKit.poutre(g, tete + Vector3(0, -1.15, 0.45), Vector3(0, yb - 0.15, tete.z - 0.85), 0.14, 0.14, "galva")
	# anneau de garde autour de la poulie, tenu par quatre consoles
	RemonteeKit.tube(g, RemonteeKit.arc(Vector3(0, H + 0.24, zc), Vector3.RIGHT, Vector3.BACK, Rp + 0.05, 0.0, TAU, 40), 0.024, "galva", 6)
	for k in range(4):
		var u: Vector3 = Vector3(cos(TAU * (k + 0.5) / 4.0), 0, sin(TAU * (k + 0.5) / 4.0))
		RemonteeKit.barre(g, Vector3(0, H + 1.05, zc) + u * 0.42, Vector3(0, H + 0.24, zc) + u * (Rp + 0.05), 0.022, "galva", 6)
	# batterie de deux galets sous chaque brin, à l'entrée et à la sortie de la poulie
	var rc: float = lg.diametre_cable * 0.0005
	for montee in [true, false]:
		var xb: float = lg._x_brin(montee)
		var zg: float = tete.z - 0.1
		var yg: float = lg.y_cable(lg.longueur_h(), montee) - g.position.y - rc - 0.16
		for dz in [-0.24, 0.24]:
			RemonteeKit.cylindre(g, 0.16, 0.16, 0.06, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xb, yg, zg + dz)), "caoutchouc", 18)
			RemonteeKit.cylindre(g, 0.07, 0.07, 0.08, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xb, yg, zg + dz)), "galva", 10)
		var xi: float = xb - signf(xb) * 0.10
		RemonteeKit.poutre(g, Vector3(xi, yg, zg - 0.34), Vector3(xi, yg, zg + 0.34), 0.03, 0.12, "galva")
		RemonteeKit.poutre(g, Vector3(xi, yg - 0.02, zg), Vector3(0, yg - 0.02, zg), 0.12, 0.12, "galva")
	# coffret, haut-parleur, gaine le long du caisson
	var m: Vector3 = pied.lerp(tete, 0.32)
	RemonteeKit.boite_en(g, Vector3(0.18, 0.55, 0.42), m + Vector3(0.32, 0, 0), "blanc_plaque")
	RemonteeKit.barre(g, m + Vector3(0.27, -0.25, 0), pied + Vector3(0.29, 0.3, 0), 0.014, "noir_mat", 5)
	RemonteeKit.barre(g, m + Vector3(0.27, 0.25, 0), tete + Vector3(0.22, -0.3, 0), 0.014, "noir_mat", 5)
	var hp: Vector3 = tete + Vector3(-0.30, -0.55, 0.12)
	RemonteeKit.cylindre(g, 0.05, 0.13, 0.22, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hp), "gris_rondelle", 12)
	echelle(g, pied.lerp(tete, 0.36), tete + Vector3(0, -0.2, 0), Vector3(0, 0.12, 0.62).lerp(Vector3(0, 0.08, 0.40), 0.6))


# --- débrayables, tension par contrepoids ----------------------------------------------------------------------------

static func _axe_tkd(lg: LigneRemontee, tg: TeleskiGare, g_y: float, zc: float) -> Array:
	var R: float = lg.voie * 0.5
	var zb: float = zc - (R + 2.0)
	var a: float = atan(lg.pente_arrivee_tkd())
	var haut: float = lg.H_CABLE_GARE + lg.dz_arrivee_tkd() + (Basis(Vector3.RIGHT, a) * Vector3(0, 1.44, -(R + 0.7))).y
	return [Vector3(0, tg._sol_g(0.0, zb) - g_y, zb), Vector3(0, haut + 0.75, zb - 2.4)]


static func contrepoids(tg: TeleskiGare, g: Node3D, zc: float) -> void:
	var lg: LigneRemontee = tg.lg
	var R: float = lg.voie * 0.5
	var bas: Basis = Basis(Vector3.RIGHT, atan(lg.pente_arrivee_tkd()))
	var cp: Vector3 = Vector3(lg.x_poulie(false), lg.H_CABLE_GARE + lg.dz_arrivee_tkd(), zc)
	var ax: Array = _axe_tkd(lg, tg, g.position.y, zc)
	var pied: Vector3 = ax[0]
	var tete: Vector3 = ax[1]
	# chariot de la poulie flottante : deux longerons au-dessus de la roue, dans son plan, réunis derrière elle
	var att: Vector3 = cp + bas * Vector3(-cp.x, 1.44, -(R + 0.7))
	for sx in [-0.38, 0.38]:
		RemonteeKit.poutre(g, cp + bas * Vector3(sx, 1.40, 0.55), cp + bas * Vector3(sx * 0.5, 1.40, -(R + 0.7)), 0.09, 0.16, "galva", bas * Vector3.UP)
	for z in [0.5, -0.5, -R * 0.75]:
		RemonteeKit.poutre(g, cp + bas * Vector3(-0.38, 1.40, z), cp + bas * Vector3(0.38, 1.40, z), 0.08, 0.10, "galva", bas * Vector3.UP)
	# fût incliné, collier, matelas du pied, échelle, petite passerelle
	RemonteeKit.boite_en(g, Vector3(1.4, 0.7, 1.4), pied + Vector3(0, -0.15, 0), "beton")
	fut(g, pied, tete, 0.26, 0.20, "galva")
	var ux: Vector3 = (tete - pied).normalized()
	fut(g, pied + ux * 0.2, pied + ux * 1.9, 0.38, 0.38, "mousse_orange", 14)
	fut(g, pied.lerp(tete, 0.45) - ux * 0.05, pied.lerp(tete, 0.45) + ux * 0.05, 0.29, 0.28, "galva")
	echelle(g, pied + ux * 2.1, tete - ux * 0.3, Vector3(0, 0.12, 0.34))
	garde_corps(g, pied + Vector3(0.95, 1.5, -0.35), 1.1, 1.1)
	RemonteeKit.poutre(g, pied + ux * 1.45, pied + Vector3(1.4, 1.44, -0.45), 0.10, 0.10, "galva")
	# renvois en tête, moufle au bout du chariot, câbles de tension
	var r: float = 0.36
	var c1: Vector3 = tete + Vector3(0, 0.30, 0.40)
	var c2: Vector3 = tete + Vector3(0, 0.30, -0.40)
	for c in [c1, c2]:
		renvoi(g, c, r)
	for sx2 in [-0.09, 0.09]:
		RemonteeKit.poutre(g, c2 + Vector3(sx2, 0, -0.15), c1 + Vector3(sx2, 0, 0.15), 0.02, 0.16, "galva")
		RemonteeKit.poutre(g, tete + Vector3(sx2, -0.1, 0), tete + Vector3(sx2, 0.32, 0), 0.02, 0.30, "galva")
	var mo: Vector3 = att + (c1 - att).normalized() * 0.95
	renvoi(g, mo, r)
	RemonteeKit.poutre(g, att, mo, 0.10, 0.03, "galva")
	for dy in [-1.0, 1.0]:
		RemonteeKit.barre(g, mo + Vector3(0, dy * r, 0), c1 + Vector3(0, dy * r, 0), 0.010, "cable", 5)
	RemonteeKit.barre(g, c1 + Vector3(0, r, 0), c2 + Vector3(0, r, 0), 0.010, "cable", 5)
	# contrepoids : bloc de béton entre deux guides, à l'aplomb du renvoi arrière
	var zp: float = c2.z - r
	var ys: float = tg._sol_g(0.0, zp) - g.position.y
	for sx3 in [-0.62, 0.62]:
		RemonteeKit.poutre(g, Vector3(sx3, ys - 0.3, zp), Vector3(sx3, tete.y - 0.1, zp), 0.09, 0.09, "galva_sombre", Vector3.BACK)
	RemonteeKit.poutre(g, Vector3(-0.62, tete.y - 0.1, zp), Vector3(0.62, tete.y - 0.1, zp), 0.10, 0.12, "galva")
	RemonteeKit.poutre(g, Vector3(0, tete.y - 0.1, zp), tete + Vector3(0, -0.1, 0), 0.14, 0.12, "galva")
	var yb: float = ys + 0.9
	RemonteeKit.boite_en(g, Vector3(1.10, 1.55, 0.95), Vector3(0, yb + 0.775, zp), "beton")
	renvoi(g, Vector3(0, yb + 2.05, zp), 0.30)
	RemonteeKit.barre(g, Vector3(0, yb + 1.5, zp), Vector3(0, yb + 2.05, zp), 0.03, "galva", 6)
	RemonteeKit.barre(g, Vector3(0, yb + 2.05, zp - 0.30), Vector3(0, tete.y - 0.1, zp - 0.05), 0.010, "cable", 5)
	RemonteeKit.barre(g, Vector3(0, yb + 2.05, zp + 0.30), Vector3(0, c2.y, zp), 0.010, "cable", 5)
	# câble de sécurité sous gaine rouge, du chariot à la tête du fût : il pend hors du tour des perches
	var ga: PackedVector3Array = PackedVector3Array()
	var g0: Vector3 = att + Vector3(0.2, -0.05, 0)
	var g1: Vector3 = tete + Vector3(0.2, -0.4, 0.1)
	for k in range(13):
		var t: float = k / 12.0
		ga.append(g0.lerp(g1, t) - Vector3(0, 3.2 * t * (1.0 - t), 0))
	RemonteeKit.tube(g, ga, 0.018, "rouge_val", 6)


## Collisions : [taille, centre] (repère de la ligne).
static func boites(tg: TeleskiGare, zc: float) -> Array:
	var tkd: bool = tg.tkd()
	var ax: Array = _axe_tkd(tg.lg, tg, 0.0, zc) if tkd else _axe_tke(tg.lg, tg, 0.0, zc)
	var p: Vector3 = ax[0]
	var r: Array = [[Vector3(0.9, 2.4, 1.3), p + Vector3(0, 1.2, -0.25)]]
	if tkd:
		var zp: float = (ax[1] as Vector3).z - 0.76
		r.append([Vector3(1.4, 3.0, 1.1), Vector3(0, tg._sol_g(0.0, zp) + 1.5, zp)])
	return r
