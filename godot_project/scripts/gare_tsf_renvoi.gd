extends RefCounted
## Gare de renvoi (sommet) d'un télésiège à pinces fixes, d'après photos d'utilisateur du 25/12/2026 (référence
## seulement ; toutes les cotes sont ESTIMÉES sur ces photos, rapportées au rayon de la poulie) :
##   grande poulie à plat, grise, à huit ouvertures en trapèze — couronne large rivetée, huit rayons plats nervurés,
##   disque central — posée sur la tête d'un fût carré ; jambe de force inclinée vers la ligne ; matelas orange lacés
##   aux pieds ; échelle orange le long de la jambe ; bras incliné et tirants au-dessus de la roue ; galet de guidage
##   à la sortie du demi-tour ; cabanon de vigie en bois sombre, toit à deux pans, sur pilotis verts.
## La motrice et la tension restent à la gare du bas (GareCarenage._fixe). Fût et jambe restent dans la boucle du câble,
## à moins de 0,5 m de l'axe : les sièges passent à ±voie/2. Rien ne touche aux quais, aux collisions ni aux vitesses
## (le pied de la jambe tombe sur l'emprise du poteau de quai de l'ancien dessin, GareCarenage.z_colonne).
## Repère : celui de la gare (X en travers, Y vers le haut, −Z vers l'amont).

const Matelas: GDScript = preload("res://scripts/matelas_pylone.gd")
const PORTEE_DETAIL: float = 150.0       # m — échelle, rivets, tirants
const MATIERE: String = "galva_pylone"
const C_FUT: float = 0.46                # m, côté du fût — ESTIMÉ
const H_PILOTIS: float = 0.75            # m, plancher du cabanon au-dessus de la neige — ESTIMÉ
const CABANON: Vector3 = Vector3(2.1, 2.0, 2.3)     # m : largeur, hauteur des murs, longueur — ESTIMÉ


## Renvoi fixe du haut : télésièges fixes des constructeurs dont la gare suit le dessin commun (GareCarenage._fixe),
## hors Tignes – Val d'Isère (ses gares gardent leur dessin), hors gares alpha, delta et retours en potence.
static func ici(l: LigneRemontee, aval: bool) -> bool:
	if aval and LigneRemontee.GareDelta.voulue(l):
		return true                              # (motrice et tension en haut : le renvoi fixe est en bas)
	if aval or not l.famille.begins_with("siege_fixe") or l.retour_en_potence():
		return false
	if String(l.reglage("modele_gares", "")) != "" or LigneRemontee.GareAlpha.cote(l) != "":
		return false
	return DonneesStation.id_station != "" and DonneesStation.id_station != "tignes-val-disere"


static func _limiter(g: Node3D, n0: int) -> void:
	for i in range(n0, g.get_child_count()):
		var mi: GeometryInstance3D = g.get_child(i) as GeometryInstance3D
		if mi != null:
			mi.visibility_range_end = PORTEE_DETAIL
			mi.visibility_range_end_margin = 10.0


## Roue (tourne) puis bâti (fixe, après LigneRemontee._coupe_poulie), autour du centre c de la gorge.
static func roue(l: LigneRemontee, g: Node3D, c: Vector3, R: float) -> void:
	var m: String = MATIERE
	var rc: float = l.diametre_cable * 0.0005
	var n: int = 48
	# gorge : garniture sous le câble, joues plus basses que lui
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R - rc - 0.03, 0.0, TAU, n), 0.03, "caoutchouc", 8)
	for dy in [-1.0, 1.0]:
		RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, dy * (rc + 0.022), 0), Vector3.RIGHT, Vector3.BACK,
			R - 0.012, 0.0, TAU, n), 0.018, m, 6)
	# couronne plate, large, et son âme sous la gorge
	var yb: Vector3 = Vector3(0, -0.06, 0)
	var re: float = R - 0.05
	var lc: float = R * 0.20
	var rm: float = re - lc * 0.5
	for k in range(n):
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		RemonteeKit.poutre(g, c + yb + Vector3(cos(a0), 0, sin(a0)) * rm, c + yb + Vector3(cos(a1), 0, sin(a1)) * rm, lc, 0.035, m)
	RemonteeKit.tube(g, RemonteeKit.arc(c + Vector3(0, -0.02, 0), Vector3.RIGHT, Vector3.BACK, re - 0.03, 0.0, TAU, n), 0.045, m, 6)
	RemonteeKit.tube(g, RemonteeKit.arc(c + yb, Vector3.RIGHT, Vector3.BACK, re - lc, 0.0, TAU, n), 0.03, m, 6)
	# rivets de la couronne (dessous : la roue se voit d'en bas)
	var n0: int = g.get_child_count()
	for k in range(24):
		var a: float = TAU * (k + 0.5) / 24.0
		RemonteeKit.cylindre(g, 0.022, 0.022, 0.014, Transform3D(Basis.IDENTITY, c + yb + Vector3(cos(a) * rm, -0.022, sin(a) * rm)), "acier", 6)
	_limiter(g, n0)
	# disque central, huit rayons plats nervurés : entre eux, huit ouvertures en trapèze
	var rd: float = R * 0.24
	RemonteeKit.cylindre(g, rd, rd, 0.04, Transform3D(Basis.IDENTITY, c + yb), m, 24)
	for k in range(8):
		var a2: float = TAU * k / 8.0
		var u: Vector3 = Vector3(cos(a2), 0, sin(a2))
		RemonteeKit.poutre(g, c + yb + u * rd * 0.8, c + yb + u * (re - lc + 0.02), R * 0.10, 0.035, m)
		RemonteeKit.poutre(g, c + yb + u * rd * 0.5 + Vector3(0, -0.06, 0), c + yb + u * (re - lc) + Vector3(0, -0.05, 0), 0.02, 0.10, m)
	# moyeu
	RemonteeKit.cylindre(g, R * 0.11, R * 0.11, 0.26, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.02, 0)), m, 20)
	# --- ce qui ne tourne pas ---
	l._coupe_poulie = g.get_child_count()
	# palier sur la tête du fût, platine
	RemonteeKit.cylindre(g, 0.24, 0.27, 0.34, Transform3D(Basis.IDENTITY, c + Vector3(0, -0.32, 0)), "peinture_anthracite", 18)
	RemonteeKit.boite_en(g, Vector3(C_FUT + 0.24, 0.05, C_FUT + 0.24), c + Vector3(0, -0.515, 0), m)
	# axe au-dessus de la roue, bras incliné vers l'arrière, tirants fins (ils s'arrêtent avant la jante : les
	# suspentes des sièges montent au-dessus du câble)
	var sg: float = 1.0 if LigneRemontee.GareDelta.voulue(l) else -1.0       # l'arrière : −Z à la gare amont, +Z en bas
	var haut: Vector3 = c + Vector3(0, 0.62, 0)
	RemonteeKit.barre(g, c + Vector3(0, 0.10, 0), haut, 0.07, m, 10)
	RemonteeKit.barre(g, c + Vector3(0, 0.22, 0), c + Vector3(0, 1.05, sg * (R * 0.55 + 0.9)), 0.085, m, 10)
	n0 = g.get_child_count()
	for a3 in [0.0, TAU / 3.0, -TAU / 3.0]:
		var u3: Vector3 = Vector3(sin(a3), 0, -sg * cos(a3))
		RemonteeKit.barre(g, haut, c + Vector3(0, 0.16, 0) + u3 * R * 0.80, 0.014, "galva", 5)
	for a4 in [0.0, TAU / 3.0]:
		RemonteeKit.barre(g, c + Vector3(sin(a4), 0, -sg * cos(a4)) * R * 0.80 + Vector3(0, 0.16, 0),
			c + Vector3(sin(a4 + TAU / 3.0), 0, -sg * cos(a4 + TAU / 3.0)) * R * 0.80 + Vector3(0, 0.16, 0), 0.012, "galva", 5)
	_limiter(g, n0)


## Pied de la jambe de force (repère de la gare), côté ligne.
static func z_jambe(znez: float, zc: float) -> float:
	var sg: float = signf(zc - znez)
	var zp: float = GareCarenage.z_colonne(znez, zc)
	return zc - sg * clampf(absf(zc - zp), 2.6, 4.6)


## Fût, jambe de force, matelas, échelle, galet de sortie.
static func structure(l: LigneRemontee, g: Node3D, znez: float, zc: float) -> void:
	var sg: float = signf(zc - znez)
	var R: float = l.voie * 0.5
	var H: float = l.H_CABLE_GARE
	var xp: float = l.x_poulie(sg > 0.0)
	var m: String = MATIERE
	var yt: float = H - 0.54                  # tête du fût, sous la platine du palier
	var zf: float = z_jambe(znez, zc)
	# fût carré, embase boulonnée, massif de béton à fleur de neige
	RemonteeKit.boite_en(g, Vector3(C_FUT, yt, C_FUT), Vector3(xp, yt * 0.5, zc), m)
	RemonteeKit.boite_en(g, Vector3(C_FUT + 0.30, 0.04, C_FUT + 0.30), Vector3(xp, 0.10, zc), m)
	RemonteeKit.boite_en(g, Vector3(1.3, 0.16, 1.3), Vector3(xp, 0.0, zc), "beton")
	# jambe de force : caisson incliné, du pied côté ligne jusque sous la tête du fût ; gousset en tête
	var tete: Vector3 = Vector3(xp, yt - 0.55, zc - sg * (C_FUT * 0.5 - 0.05))
	var pied: Vector3 = Vector3(xp, 0.0, zf)
	RemonteeKit.poutre(g, pied, tete, 0.34, 0.30, m, Vector3.RIGHT.cross(tete - pied))
	RemonteeKit.boite_en(g, Vector3(0.05, 0.60, 0.70), Vector3(xp, yt - 0.45, zc - sg * (C_FUT * 0.5 + 0.30)), m)
	RemonteeKit.boite_en(g, Vector3(0.9, 0.16, 1.1), Vector3(xp, 0.0, zf), "beton")
	# matelas orange lacés : autour du fût, et sur le pied de la jambe
	Matelas.poser(g, Vector3(xp, 0.0, zc), C_FUT * 0.5 + 0.14, 2.0, "mousse_orange")
	var dj: Vector3 = (tete - pied).normalized()
	var bj: Basis = Basis(Vector3.RIGHT, dj, Vector3.RIGHT.cross(dj))
	RemonteeKit.coussin(g, Vector3(0.62, 1.7, 0.58), Transform3D(bj, pied + dj * 1.0), "mousse_orange", 0.08)
	# échelle orange, appuyée contre la tête du fût, le long de la jambe (dans l'axe, hors du chemin des sièges)
	var n0: int = g.get_child_count()
	var e0: Vector3 = Vector3(xp, 0.0, lerpf(zc, zf, 0.62))
	var e1: Vector3 = Vector3(xp, yt + 0.25, zc - sg * (C_FUT * 0.5 + 0.06))
	for dx in [-0.2, 0.2]:
		RemonteeKit.barre(g, e0 + Vector3(dx + 0.42, 0, 0), e1 + Vector3(dx + 0.42, 0, 0), 0.024, "orange_perche", 5)
	var n_ech: int = int(e0.distance_to(e1) / 0.30)
	for k in range(1, n_ech):
		var p: Vector3 = e0.lerp(e1, float(k) / n_ech)
		RemonteeKit.barre(g, p + Vector3(0.22, 0, 0), p + Vector3(0.62, 0, 0), 0.014, "orange_perche", 4)
	# galet de guidage à la sortie du demi-tour (brin de descente), sous le câble côté intérieur, sur une console
	var sxo: float = -signf(l._x_brin(true))
	var zg: float = zc - sg * 0.9
	var xg: float = xp + sxo * (R - 0.21 - l.diametre_cable * 0.0005)
	RemonteeKit.galet(g, Vector3(xg, H, zg), 0.21)
	(g.get_child(g.get_child_count() - 1) as Node3D).transform.basis = Basis(Vector3.FORWARD, 0.0).scaled(Vector3.ONE * 0.21 / RollerMesh.R_BANDE)
	RemonteeKit.poutre(g, Vector3(xp + sxo * C_FUT * 0.4, yt - 0.20, zc - sg * 0.1), Vector3(xg, H - 0.22, zg), 0.10, 0.10, m)
	RemonteeKit.boite_en(g, Vector3(0.20, 0.05, 0.30), Vector3(xg, H - 0.16, zg), m)
	_limiter(g, n0)


## Cabanon de vigie : bois sombre, toit à deux pans (faîtage dans le sens de la ligne), sur pilotis verts. `c` : centre
## au sol (place de la cabine du conducteur, dont la collision reste) ; xb : côté de la gare où il se tient ; sg : vers
## la poulie.
static func cabanon(g: Node3D, c: Vector3, xb: float, sg: float) -> void:
	var t: Vector3 = CABANON
	var yp: float = H_PILOTIS
	var vert: String = "vert_treillis"
	# pilotis : quatre poteaux, ceinture, croix de contreventement sur les deux longs côtés
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.12, yp + 0.4, 0.12), c + Vector3(sx * (t.x * 0.5 - 0.10), (yp - 0.4) * 0.5, sz * (t.z * 0.5 - 0.10)), vert)
		RemonteeKit.boite_en(g, Vector3(0.10, 0.16, t.z), c + Vector3(sx * (t.x * 0.5 - 0.10), yp - 0.08, 0), vert)
		var xa: float = sx * (t.x * 0.5 - 0.10)
		RemonteeKit.barre(g, c + Vector3(xa, 0.05, -(t.z * 0.5 - 0.12)), c + Vector3(xa, yp - 0.15, t.z * 0.5 - 0.12), 0.022, vert, 5)
		RemonteeKit.barre(g, c + Vector3(xa, 0.05, t.z * 0.5 - 0.12), c + Vector3(xa, yp - 0.15, -(t.z * 0.5 - 0.12)), 0.022, vert, 5)
	for sz2 in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(t.x, 0.16, 0.10), c + Vector3(0, yp - 0.08, sz2 * (t.z * 0.5 - 0.10)), vert)
	# plancher débordant, caisse en bois sombre, cornières d'angle plus claires
	RemonteeKit.boite_en(g, Vector3(t.x + 0.16, 0.06, t.z + 0.16), c + Vector3(0, yp + 0.03, 0), "bois_fonce")
	RemonteeKit.boite_en(g, t, c + Vector3(0, yp + 0.06 + t.y * 0.5, 0), "bois_fonce")
	for sx2 in [-1.0, 1.0]:
		for sz3 in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.09, t.y, 0.09), c + Vector3(sx2 * t.x * 0.5, yp + 0.06 + t.y * 0.5, sz3 * t.z * 0.5), "toit_brun")
	# baies : grande vers les sièges qui arrivent (côté opposé à la poulie), une de chaque long côté ; cadres clairs
	var yv: float = yp + 0.06 + 1.35
	RemonteeKit.boite_en(g, Vector3(t.x * 0.72, 0.85, 0.05), c + Vector3(0, yv, -sg * (t.z * 0.5 + 0.005)), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(t.x * 0.72 + 0.10, 0.06, 0.07), c + Vector3(0, yv - 0.45, -sg * (t.z * 0.5 + 0.005)), "bois_meleze")
	for sx3 in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.05, 0.85, t.z * 0.55), c + Vector3(sx3 * (t.x * 0.5 + 0.005), yv, -sg * 0.25), "vitrage_sombre")
		RemonteeKit.boite_en(g, Vector3(0.07, 0.06, t.z * 0.55 + 0.10), c + Vector3(sx3 * (t.x * 0.5 + 0.005), yv - 0.45, -sg * 0.25), "bois_meleze")
	# porte du côté de la poulie, trois marches en caillebotis vert
	RemonteeKit.boite_en(g, Vector3(0.75, 1.8, 0.05), c + Vector3(xb * 0.2, yp + 0.06 + 0.92, sg * (t.z * 0.5 + 0.005)), "toit_brun")
	for k in range(3):
		RemonteeKit.boite_en(g, Vector3(0.85, 0.04, 0.26), c + Vector3(xb * 0.2, yp * (1.0 - (k + 1) / 4.0) + 0.04, sg * (t.z * 0.5 + 0.16 + 0.27 * k)), vert)
	# pignons et toit à deux pans, débord, neige
	var hp: float = 0.50
	var ym: float = yp + 0.06 + t.y
	for sz4 in [-1.0, 1.0]:
		for i in range(4):
			var f: float = 1.0 - (i + 0.5) / 4.0
			RemonteeKit.boite_en(g, Vector3(t.x * f, hp / 4.0, 0.06), c + Vector3(0, ym + hp * (i + 0.5) / 4.0, sz4 * (t.z * 0.5 - 0.03)), "bois_fonce")
	var pente: float = atan2(hp, t.x * 0.5)
	var lp: float = (t.x * 0.5 + 0.30) / cos(pente)
	for s in [-1.0, 1.0]:
		var pan: Transform3D = Transform3D(Basis(Vector3.BACK, -s * pente), c + Vector3(s * (t.x * 0.5 + 0.30) * 0.5, ym + hp * 0.5 - 0.30 * tan(pente) * 0.5 + 0.05, 0))
		RemonteeKit.boite(g, Vector3(lp, 0.07, t.z + 0.6), pan, "toit_brun")
		RemonteeKit.boite(g, Vector3(lp - 0.06, 0.16, t.z + 0.5), pan.translated_local(Vector3(0, 0.11, 0)), "neige_damee")
