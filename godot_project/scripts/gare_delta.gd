extends RefCounted
## Gare motrice et tension « Delta » (Poma, années 1980) en HAUT d'un télésiège à pinces fixes, renvoi fixe en bas :
## réglage « modele_gares » = « delta_amont ». Formes et proportions relevées sur photos de face, d'arrière et de côté
## (télésiège de 1983) ; longueur d'après la photo aérienne IGN de 2013 (premier cadre à 10 m de la poulie) ; cotes
## ESTIMÉES à partir de ces proportions.
##   deux grands cadres en A (le delta) à cheval sur la capsule : le premier à son nez, il porte la dernière batterie de
##   galets ; le second l'enjambe aux quatre dixièmes de sa longueur. L'arrière, au-dessus de la poulie, est porté par deux
##   jambes de force qui montent des pieds du second cadre : rien d'autre ne touche le sol (31/12/2026 : les deux A étaient
##   devant la gare, dans le vide, et l'arrière sur des jambes à part). Capsule vitrée en berceau, bouts blancs.
## Au bas de la ligne : le renvoi à roue plate sur fût carré (GareTsfRenvoi).

const NOM: String = "delta_amont"
const X_PIED: float = 5.8                 # demi-écart des pieds
const DY_PLANCHER: float = 1.72           # plancher de la capsule au-dessus du câble (le bâti de la poulie est dessous)
const SOMMET: float = 1.95                # sommet des A : hauteur du plancher multipliée par ce rapport (photos)
const PART_2: float = 0.40                # place du second A, du nez vers l'arrière de la plate-forme (photo de côté)
const ARRIERE: float = 3.6                # bout arrière de la capsule, derrière l'axe de la poulie
const R_CAPSULE: float = 2.2
const H_MUR: float = 0.12                 # partie droite sous le berceau
const ACIER: String = "acier_delta"


static func voulue(l: LigneRemontee) -> bool:
	return l.famille.begins_with("siege_fixe") and String(l.reglage("modele_gares", "")) == NOM


## Abscisse du premier cadre devant la poulie : au droit de la batterie de nez.
static func _b_cadre(l: LigneRemontee) -> float:
	return -(l.l_gare + maxf(float(l._h_nez[1]), 1.5))


## Abscisses des deux A, derrière l'axe de la poulie comptées positives.
static func _cadres(l: LigneRemontee) -> Array:
	var b1: float = _b_cadre(l)
	return [b1, lerpf(b1, ARRIERE, PART_2)]


## Cabanon de l'opérateur : entre les deux A, dehors (photos de face et de côté).
static func place_cabanon(l: LigneRemontee) -> Vector2:
	var c: Array = _cadres(l)
	return Vector2(5.5, lerpf(c[0], c[1], 0.48))


## Pieds [x, b] des jambes (dessin et collisions) : ceux des deux A, rien derrière.
static func pieds(l: LigneRemontee) -> Array:
	var o: Array = []
	for sx in [-1.0, 1.0]:
		for b in _cadres(l):
			o.append(Vector2(sx * X_PIED, b))
	return o


static func construire(l: LigneRemontee, g: Node3D, znez: float, zc: float) -> void:
	var sg: float = signf(zc - znez)
	var H: float = l.H_CABLE_GARE
	var yp: float = H + DY_PLANCHER
	var ys: float = yp * SOMMET
	var Z := func(b: float) -> float: return zc + sg * b
	var X := func(y: float) -> float: return X_PIED * (1.0 - y / ys)
	var cadres: Array = _cadres(l)
	for b in cadres:
		var z: float = Z.call(float(b))
		for sx in [-1.0, 1.0]:
			RemonteeKit.poutre(g, Vector3(sx * X_PIED, 0.0, z), Vector3(sx * 0.06, ys, z), 0.30, 0.34, ACIER, Vector3.BACK)
			RemonteeKit.boite_en(g, Vector3(1.1, 1.4, 1.3), Vector3(sx * (X_PIED + 0.1), -0.55, z), "beton")
		# entrait au-dessus de la capsule, traverse dessous : elle porte les longerons
		var yh: float = yp + H_MUR + R_CAPSULE + 0.30
		RemonteeKit.boite_en(g, Vector3(2.0 * X.call(yh), 0.18, 0.18), Vector3(0, yh, z), ACIER)
		RemonteeKit.boite_en(g, Vector3(2.0 * X.call(yp - 0.45) + 0.2, 0.30, 0.26), Vector3(0, yp - 0.45, z), ACIER)
	var z1: float = Z.call(float(cadres[0]))
	var b2: float = cadres[1]
	var br: float = ARRIERE - 0.4               # traverse arrière, au-dessus des jambes de force
	RemonteeKit.boite_en(g, Vector3(6.7, 0.28, 0.26), Vector3(0, yp - 0.45, Z.call(br)), ACIER)
	for sx in [-1.0, 1.0]:
		# potelets du premier cadre, dehors : du sol à un mètre au-dessus de la traverse, et la traverse prolongée jusqu'à eux
		RemonteeKit.poutre(g, Vector3(sx * (X_PIED - 0.1), 0.0, z1), Vector3(sx * 4.45, yp + 0.55, z1), 0.26, 0.28, ACIER, Vector3.BACK)
		RemonteeKit.boite_en(g, Vector3(2.2, 0.22, 0.22), Vector3(sx * 3.5, yp - 0.45, z1), ACIER)
		# longerons, d'un bout à l'autre de la plate-forme
		RemonteeKit.poutre(g, Vector3(sx * (R_CAPSULE + 0.05), yp - 0.20, Z.call(float(cadres[0]) - 0.3)), Vector3(sx * (R_CAPSULE + 0.05), yp - 0.20, Z.call(ARRIERE + 0.3)), 0.16, 0.34, ACIER, Vector3.UP)
		# jambe de force : du pied du second A à l'arrière de la plate-forme
		RemonteeKit.poutre(g, Vector3(sx * X_PIED, 0.0, Z.call(b2 + 0.35)), Vector3(sx * 3.3, yp - 0.30, Z.call(br)), 0.30, 0.32, ACIER, Vector3.RIGHT)
	# bâti de la poulie, pendu sous la plate-forme : deux poutres en long, arbre au milieu
	for sx in [-0.55, 0.55]:
		RemonteeKit.boite_en(g, Vector3(0.20, 0.34, br - b2), Vector3(sx, yp - 0.62, Z.call((br + b2) * 0.5)), ACIER)
	RemonteeKit.boite_en(g, Vector3(1.5, 0.22, 1.5), Vector3(0, yp - 0.85, Z.call(0.0)), ACIER)
	RemonteeKit.barre(g, Vector3(0, H, Z.call(0.0)), Vector3(0, yp - 0.75, Z.call(0.0)), 0.16, ACIER, 12)
	_capsule(l, g, yp, Z, sg, float(cadres[0]) + 0.35)
	# plate-forme arrière à garde-corps
	var za: float = Z.call(ARRIERE)
	var zb: float = Z.call(ARRIERE + 0.9)
	RemonteeKit.boite_en(g, Vector3(4.4, 0.06, 0.9), Vector3(0, yp - 0.03, (za + zb) * 0.5), "caillebotis")
	for y in [0.55, 1.05]:
		RemonteeKit.barre(g, Vector3(-2.15, yp + y, zb), Vector3(2.15, yp + y, zb), 0.022, "galva", 5)
		for sx in [-2.15, 2.15]:
			RemonteeKit.barre(g, Vector3(sx, yp + y, za), Vector3(sx, yp + y, zb), 0.022, "galva", 5)
	for k in range(5):
		RemonteeKit.barre(g, Vector3(lerpf(-2.15, 2.15, k / 4.0), yp, zb), Vector3(lerpf(-2.15, 2.15, k / 4.0), yp + 1.05, zb), 0.022, "galva", 5)
	# plaque du constructeur (dessinée ici : jaune, bout blanc)
	RemonteeKit.boite_en(g, Vector3(1.7, 0.55, 0.03), Vector3(0.25, yp + 0.80, zb + sg * 0.03), "jaune_securite")
	RemonteeKit.boite_en(g, Vector3(0.55, 0.55, 0.031), Vector3(-0.85, yp + 0.80, zb + sg * 0.03), "blanc_plaque")
	var t: MeshInstance3D = RemonteeKit.texte_fige(g, "POMA", 90, 0.0014, Color(0.05, 0.15, 0.45))
	t.position = Vector3(-0.85, yp + 0.80, zb + sg * 0.05)
	t.rotation.y = 0.0 if sg > 0.0 else PI
	# échelle orange le long d'une jambe du second cadre, matelas orange au pied
	var z2: float = Z.call(b2 - 0.28)
	var sxl: float = -signf(l._x_brin(true))
	var a: Vector3 = Vector3(sxl * X_PIED, 0.0, z2)
	var e2: Vector3 = Vector3(sxl * float(X.call(yp)), yp, z2)
	for d in [-0.17, 0.17]:
		RemonteeKit.barre(g, a + Vector3(d, 0, 0), e2 + Vector3(d, 0, 0), 0.022, "orange_perche", 5)
	var n: int = int(a.distance_to(e2) / 0.3)
	for k in range(1, n):
		var p: Vector3 = a.lerp(e2, float(k) / n)
		RemonteeKit.barre(g, p - Vector3(0.17, 0, 0), p + Vector3(0.17, 0, 0), 0.013, "orange_perche", 4)
	var dj: Vector3 = Vector3(-sxl * X_PIED, ys, 0.0).normalized()
	RemonteeKit.coussin(g, Vector3(0.62, 1.5, 0.66), Transform3D(Basis(dj.cross(Vector3.BACK), dj, Vector3.BACK), Vector3(sxl * X_PIED, 0, Z.call(b2)) + dj * 0.95), "mousse_orange", 0.08)


## Berceau vitré entre des arceaux clairs, bouts blancs à grande baie, machine dedans.
static func _capsule(l: LigneRemontee, g: Node3D, yp: float, Z: Callable, sg: float, avant: float) -> void:
	var r: float = R_CAPSULE
	var n: int = 10
	var prof: Array = [Vector2(-r, 0.0)]
	for k in range(n + 1):
		var a: float = PI - PI * k / n
		prof.append(Vector2(cos(a) * r, H_MUR + sin(a) * r))
	prof.append(Vector2(r, 0.0))
	var z0: float = Z.call(avant)
	var z1: float = Z.call(ARRIERE)
	var c: Vector3 = Vector3(0, yp + H_MUR, (z0 + z1) * 0.5)
	RemonteeKit.boite_en(g, Vector3(2.0 * r + 0.2, 0.10, absf(z1 - z0)), Vector3(0, yp - 0.05, c.z), "blanc_plaque")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sb := SurfaceTool.new()
	sb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dz: Vector3 = Vector3(0, 0, z1 - z0)
	for k in range(prof.size() - 1):
		var p: Vector3 = Vector3(prof[k].x, yp + prof[k].y, z0)
		var q: Vector3 = Vector3(prof[k + 1].x, yp + prof[k + 1].y, z0)
		var nn: Vector3 = Vector3(p.x + q.x, p.y + q.y - 2.0 * c.y, 0.0).normalized() if k > 0 and k < prof.size() - 2 else Vector3(signf(p.x), 0, 0)
		var s: SurfaceTool = sb if k == 0 or k == prof.size() - 2 else st
		LigneRemontee.GareAlpha._tri(s, p, q, q + dz, nn)
		LigneRemontee.GareAlpha._tri(s, p, q + dz, p + dz, nn)
		for e in [[z0, -sg], [z1, sg]]:
			var o: Vector3 = Vector3(0, yp + 0.2, float(e[0]))
			LigneRemontee.GareAlpha._tri(sb, o, Vector3(p.x, p.y, float(e[0])), Vector3(q.x, q.y, float(e[0])), Vector3(0, 0, float(e[1])))
	for e2 in [[z0, -sg], [z1, sg]]:
		LigneRemontee.GareAlpha._tri(sb, Vector3(0, yp + 0.2, float(e2[0])), Vector3(-r, yp, float(e2[0])), Vector3(r, yp, float(e2[0])), Vector3(0, 0, float(e2[1])))
		RemonteeKit.boite_en(g, Vector3(2.0, 1.05, 0.05), Vector3(0, yp + 1.20, float(e2[0]) + float(e2[1]) * 0.02), "vitrage_sombre")
	LigneRemontee.GareAlpha._poser(g, st, "vitre")
	LigneRemontee.GareAlpha._poser(g, sb, "blanc_plaque")
	for i in range(10):
		var z: float = lerpf(z0, z1, i / 9.0)
		RemonteeKit.tube(g, RemonteeKit.arc(Vector3(0, c.y, z), Vector3.RIGHT, Vector3.UP, r + 0.01, 0.0, PI, n), 0.035, "blanc_plaque", 5)


	# machine : moteur, frein, réducteur au droit de la poulie, armoire (volumes ESTIMÉS, vus à travers le vitrage)
	for m in [[Vector3(1.1, 1.0, 1.7), Vector3(0, 0.5, -2.3), "bleu_doppelmayr"], [Vector3(0.7, 0.7, 0.5), Vector3(0, 0.55, -1.2), "acier_noir"],
			[Vector3(1.5, 1.1, 1.5), Vector3(0, 0.55, 0.0), "peinture_gris"], [Vector3(0.5, 1.5, 1.6), Vector3(-1.35, 0.75, -4.6), "peinture_gris"]]:
		RemonteeKit.boite_en(g, m[0], Vector3(m[1].x, yp + m[1].y, Z.call(m[1].z)), m[2])


## Boîtes de collision [taille, centre], repère de la ligne (sol de la gare à y = 0).
static func collisions(l: LigneRemontee) -> Array:
	var o: Array = []
	for p in pieds(l):
		o.append([Vector3(1.0, 2.6, 0.8), Vector3(p.x - signf(p.x) * 0.45, 1.2, -l.longueur_h() - l.l_gare - p.y)])
	return o
