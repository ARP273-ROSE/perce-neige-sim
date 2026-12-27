extends RefCounted
## Gares de télésiège débrayable, deux époques (photos d'utilisateur du 25/12/2026, référence seulement ; toutes les
## cotes sont ESTIMÉES d'après ces photos, aucune n'est relevée) :
##   récente (année >= LigneRemontee.ANNEE_CHALET_MODERNE) : habillage posé PAR-DESSUS le carénage du constructeur —
##     dessous en lames de bois bordé de caissons gris, arceau de couleur par-dessus le toit, balcon de visite à
##     garde-corps en tôle perforée derrière la gare, échelle à crinoline, mât à manche à air et anémomètre,
##     déflecteurs galvanisés aux entrées, pile carrée en béton teinté ;
##   ancienne (avant) : toit en berceau de tôle nervurée sombre, pignons vitrés en demi-lune, caisson blanc à lames,
##     plaque au nom de la ligne sous le pignon arrière, une seule jambe inclinée en béton.
## Rien ne touche aux quais, aux collisions ni aux vitesses : les colonnes gardent leur emprise (LigneRemontee
## pose leurs collisions à part). Petites pièces à portée limitée (PORTEE_DETAIL), gardée par la fusion de la gare.
## Repère : celui de la gare (X en travers, Y vers le haut, −Z vers l'amont).

const PORTEE_DETAIL: float = 150.0        # m — lames, garde-corps, échelle, mâts, nervures
const H_TOIT: float = 3.0                 # m, du dessous au faîte des carénages récents — ESTIMÉ
const H_CAISSON: float = 1.15             # m, caisson blanc de la gare ancienne — ESTIMÉ
const FLECHE: float = 2.1                 # m, flèche du berceau — ESTIMÉ
const DEBORD: float = 0.30                # m, débord du toit sur le caisson — ESTIMÉ
const P_BALCON: float = 1.2               # m, profondeur du balcon — ESTIMÉ
const H_GARDE: float = 1.1                # m, garde-corps

var lg: LigneRemontee
var gc: GareCarenage


func _init(ligne: LigneRemontee, carenage: GareCarenage) -> void:
	lg = ligne
	gc = carenage


static func _debrayable(l: LigneRemontee) -> bool:
	return l.famille.begins_with("siege") and not l.fixe() and l.alpha == null


## Gare récente : même critère d'année que le chalet d'opérateur contemporain.
static func recente(l: LigneRemontee) -> bool:
	return _debrayable(l) and l.chalet_moderne()


## Gare ancienne à toit en berceau. Tignes – Val d'Isère garde ses carénages dessinés d'après ses propres gares ;
## les lignes continues ou jumelées gardent aussi le leur (caisse commune aux deux tronçons).
static func ancienne(l: LigneRemontee) -> bool:
	if not _debrayable(l) or l.annee <= 0 or l.chalet_moderne():
		return false
	if DonneesStation.id_station == "" or DonneesStation.id_station == "tignes-val-disere":
		return false
	if l.continu or l.jumelee != null:
		return false
	var st: String = l.style_gare()
	return st == "poma_classique" or (st == "doppelmayr_uni" and l.constructeur.to_lower().find("doppelmayr") < 0)


func _limiter(g: Node3D, n0: int) -> void:
	for i in range(n0, g.get_child_count()):
		var mi: GeometryInstance3D = g.get_child(i) as GeometryInstance3D
		if mi != null:
			mi.visibility_range_end = PORTEE_DETAIL
			mi.visibility_range_end_margin = 10.0


func _demi_ellipse(a: float, b: float, y: float, z: float, n: int = 20) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	for i in range(n + 1):
		var t: float = PI * float(i) / n
		pts.append(Vector3(a * cos(t), y + b * sin(t), z))
	return pts


## Garde-corps de a à b (au niveau du plancher) : poteaux, lisse, sous-lisse, tôle perforée.
func _garde_corps(g: Node3D, a: Vector3, b: Vector3) -> void:
	var l: float = a.distance_to(b)
	var n: int = maxi(int(ceil(l / 1.3)), 1)
	var h: Vector3 = Vector3(0, H_GARDE, 0)
	for i in range(n + 1):
		var p: Vector3 = a.lerp(b, float(i) / n)
		RemonteeKit.barre(g, p, p + h, 0.022, "galva", 6)
	RemonteeKit.barre(g, a + h, b + h, 0.024, "galva", 6)
	RemonteeKit.barre(g, a + h * 0.62, b + h * 0.62, 0.016, "galva", 5)
	RemonteeKit.poutre(g, a + h * 0.30, b + h * 0.30, 0.012, 0.52, "caillebotis")


## Échelle à crinoline du sol à la hauteur h, au point (x, z) ; `sg` : côté des arceaux.
func _echelle(g: Node3D, x: float, z: float, h: float, sg: float) -> void:
	for dx in [-0.22, 0.22]:
		RemonteeKit.barre(g, Vector3(x + dx, 0.0, z), Vector3(x + dx, h + 1.1, z), 0.022, "galva", 6)
	for k in range(int(h / 0.30)):
		var y: float = 0.30 * (k + 1)
		RemonteeKit.barre(g, Vector3(x - 0.22, y, z), Vector3(x + 0.22, y, z), 0.013, "galva", 4)
	var rc: float = 0.36
	var y_c: float = 2.3
	while y_c <= h + 0.9:
		var pts: PackedVector3Array = PackedVector3Array()
		for i in range(9):
			var t: float = PI * float(i) / 8
			pts.append(Vector3(x + rc * cos(t), y_c, z + sg * rc * 1.9 * sin(t)))
		RemonteeKit.tube(g, pts, 0.012, "galva", 4)
		y_c += 0.9
	for t2 in [PI * 0.25, PI * 0.5, PI * 0.75]:
		var o: Vector3 = Vector3(x + rc * cos(t2), 0.0, z + sg * rc * 1.9 * sin(t2))
		RemonteeKit.barre(g, o + Vector3(0, 2.3, 0), o + Vector3(0, h + 0.9, 0), 0.010, "galva", 4)


# --- gare récente : habillage par-dessus le carénage du constructeur -------------------------------------------------

func habiller(g: Node3D, znez: float, zc: float) -> void:
	var sg: float = signf(zc - znez)
	var R: float = lg.voie * 0.5
	var Ro: float = R + LigneRemontee.D_CAPOT + gc.elarg
	var y0: float = lg.H_CABLE_GARE + LigneRemontee.Y_CAPOT
	var z0: float = znez - sg * 0.55
	var z_ar: float = zc + sg * (Ro + 0.2)
	var r_in: float = R - 0.55
	var r_out: float = R + 0.60 + gc.elarg
	var couleur: String = "rouge_val" if gc._val() else "vert_treillis"
	# dessous en lames de bois (3,5 cm sous le dessous du carénage, bout arrondi autour de la poulie)
	gc._dessous(y0 - 0.035, z0, zc, sg, R, Ro - 0.28, zc, "bois_meleze")
	gc._valider(g, "DessousBois")
	# caissons gris : rive le long des flancs et autour du nez
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.30, 0.16, absf(zc - z0)), Vector3(sx * (Ro - 0.14), y0 - 0.08, (z0 + zc) * 0.5), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(Ro - 0.28 - r_out, 0.16, 0.30), Vector3(sx * (Ro - 0.28 + r_out) * 0.5, y0 - 0.08, z0 + sg * 0.15), "peinture_anthracite")
	RemonteeKit.boite_en(g, Vector3(2.0 * r_in, 0.16, 0.30), Vector3(0, y0 - 0.08, z0 + sg * 0.15), "peinture_anthracite")
	# arceau de couleur par-dessus le toit, au droit de la poulie et près du nez
	for z in [zc, z0 + sg * 0.6]:
		RemonteeKit.tube(g, _demi_ellipse(Ro + 0.32, H_TOIT + 0.55, y0 + 0.20, z), 0.13, couleur, 8)
	# pile carrée en béton teinté autour de la colonne du quai (même emprise que sa collision, à 8 cm près)
	RemonteeKit.boite_en(g, Vector3(1.16, y0, 1.16), Vector3(0, y0 * 0.5, GareCarenage.z_colonne(znez, zc)), "beton_ocre")
	# balcon de visite derrière la gare : plancher en caillebotis sur deux consoles
	var lb: float = Ro * 0.72            # demi-largeur
	var yb: float = y0 + 0.15
	var zb: float = z_ar + sg * P_BALCON
	RemonteeKit.boite_en(g, Vector3(2.0 * lb, 0.06, P_BALCON + 0.5), Vector3(0, yb - 0.03, z_ar + sg * (P_BALCON - 0.5) * 0.5), "caillebotis")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(0.10, 0.20, P_BALCON + 0.6), Vector3(sx * lb * 0.6, yb - 0.16, z_ar + sg * (P_BALCON - 0.6) * 0.5), "galva")
	var n0: int = _vitres(g, z0, zc, sg, Ro, y0)
	# --- pièces de près seulement ---
	# joints des lames et traverses des caissons, entre les deux fentes
	var n_l: int = int(absf(zc - z0) / 0.6)
	for k in range(1, n_l):
		var zk: float = z0 + sg * 0.6 * k
		var caisson: bool = k % 4 == 0
		RemonteeKit.boite_en(g, Vector3(2.0 * r_in, 0.05 if caisson else 0.012, 0.20 if caisson else 0.025),
				Vector3(0, y0 - 0.045, zk), "peinture_anthracite" if caisson else "bois_fonce")
	# garde-corps du balcon (ouvert au droit de l'échelle)
	var cote: float = -signf(lg._x_brin(gc.aval))       # côté sans skieurs
	if cote == 0.0:
		cote = 1.0
	var xe: float = cote * (lb - 0.45)
	_garde_corps(g, Vector3(-cote * lb, yb, zb), Vector3(xe - cote * 0.32, yb, zb))
	for sx in [-1.0, 1.0]:
		_garde_corps(g, Vector3(sx * lb, yb, z_ar - sg * 0.5), Vector3(sx * lb, yb, zb))
	_echelle(g, xe, zb + sg * 0.06, yb, sg)
	# accès au toit : deux crosses au-dessus du faîte, mât de la manche à air, mât de l'anémomètre
	var yt: float = y0 + H_TOIT
	for dx in [-0.25, 0.25]:
		var c: PackedVector3Array = PackedVector3Array()
		for i in range(7):
			var t: float = PI * float(i) / 6
			c.append(Vector3(cote * 1.2 + dx, yt + 0.9 + 0.35 * sin(t), zc + sg * (Ro * 0.55 - 0.35 * cos(t))))
		c.insert(0, c[0] - Vector3(0, 1.6, 0))
		c.append(c[c.size() - 1] - Vector3(0, 1.6, 0))
		RemonteeKit.tube(g, c, 0.02, "galva", 5)
	# (manche et anémomètre grossis le 26/12 : à 3 cm de mât et 10 cm de manche, on ne les voyait pas du quai)
	var pm: Vector3 = Vector3(-cote * 1.6, yt - 0.9, zc + sg * Ro * 0.45)
	RemonteeKit.barre(g, pm, pm + Vector3(0, 3.6, 0), 0.045, "galva", 8)
	# manche à air : cône tronqué à bandes orange et blanches, cerceau d'entrée — ESTIMÉ (1,2 m de long, 0,30 m d'entrée)
	var bm: Basis = Basis(Vector3.BACK, PI * 0.5 + 0.22)        # couchée, un peu pendante
	for k3 in range(5):
		var r0: float = 0.15 - 0.022 * k3
		RemonteeKit.cylindre(g, r0, r0 - 0.022, 0.24, Transform3D(bm, pm + Vector3(0, 3.45, 0) + bm.y * (0.14 + 0.24 * k3)), "mousse_orange" if k3 % 2 == 0 else "blanc_plaque", 10)
	RemonteeKit.tube(g, RemonteeKit.arc(pm + Vector3(0, 3.45, 0), bm.x, bm.z, 0.155, 0.0, TAU, 12), 0.012, "galva", 4)
	var pa: Vector3 = Vector3(cote * 0.2, yt - 0.3, zc + sg * Ro * 0.45)
	RemonteeKit.barre(g, pa, pa + Vector3(0, 2.6, 0), 0.035, "galva", 8)
	RemonteeKit.barre(g, pa + Vector3(-0.45, 2.4, 0), pa + Vector3(0.45, 2.4, 0), 0.02, "galva", 5)
	for i in range(3):
		var a: float = TAU * float(i) / 3.0
		var pc: Vector3 = pa + Vector3(-0.45 + 0.15 * cos(a), 2.54, 0.15 * sin(a))
		RemonteeKit.barre(g, pa + Vector3(-0.45, 2.54, 0), pc, 0.008, "acier_noir", 4)
		RemonteeKit.cylindre(g, 0.055, 0.02, 0.07, Transform3D(Basis.IDENTITY, pc), "acier_noir", 8)
	RemonteeKit.barre(g, pa + Vector3(-0.45, 2.4, 0), pa + Vector3(-0.45, 2.54, 0), 0.012, "acier_noir", 4)
	RemonteeKit.boite_en(g, Vector3(0.03, 0.26, 0.20), pa + Vector3(0.45, 2.62, 0.16), "peinture_gris")      # girouette : empennage
	RemonteeKit.barre(g, pa + Vector3(0.45, 2.56, -0.22), pa + Vector3(0.45, 2.56, 0.24), 0.012, "peinture_gris", 4)
	RemonteeKit.barre(g, pa + Vector3(0.45, 2.4, 0), pa + Vector3(0.45, 2.56, 0), 0.012, "acier_noir", 4)
	# déflecteurs galvanisés aux entrées : deux tôles en entonnoir sous chaque fente, devant le nez
	for sx in [-1.0, 1.0]:
		for d in [-1.0, 1.0]:
			var xd: float = sx * (R + gc.elarg * 0.5) + d * (0.72 + gc.elarg * 0.5)
			# (26/12 : tôle mince, bord bas roulé, deux pattes sous le caisson — la plaque de 3 cm faisait une poutre)
			var xf_d: Transform3D = Transform3D(Basis(Vector3.BACK, d * 0.42), Vector3(xd, y0 - 0.30, z0 - sg * 0.35))
			RemonteeKit.boite(g, Vector3(0.012, 0.50, 0.85), xf_d, "galva")
			RemonteeKit.barre(g, xf_d * Vector3(0, -0.25, -0.425), xf_d * Vector3(0, -0.25, 0.425), 0.018, "galva", 6)
			for dz2 in [-0.30, 0.30]:
				RemonteeKit.boite(g, Vector3(0.04, 0.10, 0.04), xf_d * Transform3D(Basis.IDENTITY, Vector3(0, 0.27, dz2)), "galva_pylone")
	_limiter(g, n0)


## Vitres fumées des gares récentes à flancs droits : bandeau vitré sombre le long des deux flancs, en travées, posé
## 3,5 cm devant la coque entre l'allège et la naissance du toit. Rien sur les carénages déjà vitrés ou à flancs
## inclinés. Le nom de la ligne (sous le bandeau, ou dans une travée laissée libre) reste lisible.
func _vitres(g: Node3D, z0: float, zc: float, sg: float, Ro: float, y0: float) -> int:
	var st: String = lg.style_gare()
	# (Tignes – Val d'Isère : ses carénages blancs dessinés d'après ses gares restent tels quels — essai du 26/12 à
	# Palafour et au Marais, le bandeau sombre effaçait le flanc blanc et son jonc)
	if (st != "doppelmayr_unig" and st != "poma_moderne") or DonneesStation.id_station == "" or DonneesStation.id_station == "tignes-val-disere":
		return g.get_child_count()
	var h0: float = 0.66 if st == "doppelmayr_unig" else 0.30
	var h1: float = 1.24
	var za: float = z0 + sg * 0.9
	var zb2: float = zc - sg * 0.3
	var n: int = maxi(2, int(round(absf(zb2 - za) / 1.9)))
	var z_nom: float = (z0 + zc) * 0.5 - sg * 3.0        # milieu du nom sur le flanc (poma_moderne)
	for sx in [-1.0, 1.0]:
		var x: float = sx * (Ro + 0.035)
		for k in range(n):
			var zk0: float = lerpf(za, zb2, float(k) / n)
			var zk1: float = lerpf(za, zb2, float(k + 1) / n)
			if st == "poma_moderne" and absf((zk0 + zk1) * 0.5 - z_nom) < 2.9:
				continue
			RemonteeKit.boite_en(g, Vector3(0.03, h1 - h0, absf(zk1 - zk0) - 0.09), Vector3(x, y0 + (h0 + h1) * 0.5, (zk0 + zk1) * 0.5), "vitrage_sombre")
	var n0: int = g.get_child_count()
	for sx2 in [-1.0, 1.0]:
		var x2: float = sx2 * (Ro + 0.045)
		for hy in [h0 - 0.03, h1 + 0.03]:
			RemonteeKit.boite_en(g, Vector3(0.05, 0.06, absf(zb2 - za)), Vector3(x2, y0 + hy, (za + zb2) * 0.5), "peinture_anthracite")
		for k2 in range(n + 1):
			RemonteeKit.boite_en(g, Vector3(0.05, h1 - h0, 0.09), Vector3(x2, y0 + (h0 + h1) * 0.5, lerpf(za, zb2, float(k2) / n)), "peinture_anthracite")
	return n0


## Texte figé centré en `pos`, face tournée de `rot` autour de la verticale, réduit pour tenir dans `l_max` m.
func _txt(g: Node3D, t: String, px: float, pos: Vector3, rot: float, coul: Color, l_max: float) -> void:
	var mi: MeshInstance3D = RemonteeKit.texte_fige(g, t, 96, px, coul)
	var k: float = minf(1.0, l_max / maxf(mi.mesh.get_aabb().size.x, 0.01))
	mi.transform = Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(k, k, 1.0)), pos)


static func _milliers(v: float) -> String:
	var t: String = str(int(roundf(v)))
	return t.substr(0, t.length() - 3) + " " + t.substr(t.length() - 3) if t.length() > 3 else t


## Plaque de caractéristiques sous le pignon arrière (photo du 25/12/2026) : nom de la ligne, profil en long entre les
## deux altitudes, places, vitesse, longueur, dénivelé, débit, année. Valeurs de la fiche de la remontée quand elle
## existe (FichesRemontees), sinon celles de la ligne du jeu ; une valeur inconnue n'est pas écrite. Ni constructeur
## ni exploitant.
func _plaque(g: Node3D, y0: float, zp: float, sg: float) -> void:
	poser_plaque(g, Transform3D(Basis(Vector3.UP, 0.0 if sg > 0.0 else PI), Vector3(0, y0, zp)))


## La même plaque dans un repère quelconque (face vers +Z, bas de la plaque 12 cm au-dessus de l'origine ; l'échelle de
## `xf` la réduit).
func poser_plaque(g: Node3D, xf: Transform3D) -> void:
	var n: Node3D = Node3D.new()
	_plaque_locale(n, 0.0, 0.0, 1.0)
	_verser(n, g, xf)


static func _verser(n: Node3D, g: Node3D, xf: Transform3D) -> void:
	for c in n.get_children():
		n.remove_child(c)
		(c as Node3D).transform = xf * (c as Node3D).transform
		g.add_child(c)
	n.free()


## Deux horloges « ouverture » (verte) et « fermeture » (brune) aux heures d'exploitation du jeu, côte à côte, centre
## en `xf`, face vers +Z (photo du 25/12/2026 ; dessin à nous, cotes ESTIMÉES).
func horloges(g: Node3D, xf: Transform3D) -> void:
	var n: Node3D = Node3D.new()
	RemonteeKit.boite_en(n, Vector3(1.50, 1.02, 0.03), Vector3(0, -0.08, 0), "blanc_plaque")
	var heures: Array = [OccupationRemontees.OUVERTURE, OccupationRemontees.FERMETURE]
	var noms: Array = ["OUVERTURE", "FERMETURE"]
	var fonds: Array = ["tapis_vert", "toit_brun"]
	for i in range(2):
		var c: Vector3 = Vector3(-0.38 + 0.76 * i, 0.08, 0.02)
		_disque(n, c, 0.30, fonds[i])
		_disque(n, c + Vector3(0, 0, 0.004), 0.25, "blanc_plaque")
		for k in range(12):
			var a: float = TAU * k / 12.0
			RemonteeKit.boite(n, Vector3(0.012, 0.04, 0.006), Transform3D(Basis(Vector3.BACK, -a), c + Vector3(sin(a), cos(a), 0) * 0.215 + Vector3(0, 0, 0.011)), "noir_mat")
		var h: float = float(heures[i])
		var ah: float = TAU * fmod(h, 12.0) / 12.0
		var am: float = TAU * (h - floorf(h))
		for e in [[ah, 0.13, 0.026], [am, 0.20, 0.016]]:
			var u: Vector3 = Vector3(sin(float(e[0])), cos(float(e[0])), 0)
			RemonteeKit.boite(n, Vector3(float(e[2]), float(e[1]), 0.006), Transform3D(Basis(Vector3.BACK, -float(e[0])), c + u * float(e[1]) * 0.5 + Vector3(0, 0, 0.014)), "noir_mat")
		_txt(n, noms[i], 0.0011, Vector3(c.x, -0.36, 0.02), 0.0, Color(0.12, 0.14, 0.18), 0.66)
		_txt(n, "%d h %02d" % [int(h), roundi((h - floorf(h)) * 60.0)], 0.0011, Vector3(c.x, -0.50, 0.02), 0.0, Color(0.12, 0.14, 0.18), 0.66)
	_limiter(n, 1)
	_verser(n, g, xf)


## Habillage de la caisse blanche d'une gare motrice de télésiège fixe (photo du 25/12/2026 : gare en bac acier blanc,
## neige sur le toit, plaque de caractéristiques et horloges). `c` : centre du dessous de la caisse, `t` : ses cotes,
## `sg` : vers l'arrière (la file). Décor seul, posé sur la face arrière.
func bac_acier(g: Node3D, c: Vector3, t: Vector3, sg: float) -> void:
	RemonteeKit.coussin(g, Vector3(t.x + 0.3, 0.34, t.z + 0.3), Transform3D(Basis.IDENTITY, c + Vector3(0, t.y + 0.35, 0)), "neige_damee", 0.12)
	var rot: Basis = Basis(Vector3.UP, 0.0 if sg > 0.0 else PI)
	var zf: float = c.z + sg * (t.z * 0.5 + 0.025)
	poser_plaque(g, Transform3D(rot.scaled(Vector3.ONE * 0.56), Vector3(c.x, c.y + t.y - 0.72, zf)))
	horloges(g, Transform3D(rot.scaled(Vector3.ONE * 0.80), Vector3(c.x, c.y + 0.90, zf)))
	var n0: int = g.get_child_count()
	# nervures horizontales du bac acier, sur les deux flancs (sous et au-dessus du vitrage) et la face arrière
	for yl in [0.22, 0.44, 0.66, 0.88, 2.02, 2.18]:
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.02, 0.025, t.z), c + Vector3(sx * (t.x * 0.5 + 0.008), yl, 0), "peinture_gris")
	_limiter(g, n0)


func _plaque_locale(g: Node3D, y0: float, zp: float, sg: float) -> void:
	var d: Dictionary = FichesRemontees.fiche(String(lg.name))
	var nombre := func(cle: String, defaut: float) -> float:
		return float(d[cle]) if d.has(cle) and (d[cle] is float or str(d[cle]).is_valid_float()) else defaut
	var L: float = lg.longueur_h()
	var dz: float = lg.terrain(L) - lg.terrain(0.0)
	var alt0: float = nombre.call("z_aval", lg.altitude_aval)
	var alt1: float = nombre.call("z_amont", alt0 + dz)
	var places: int = int(nombre.call("capacite", float(VehiculeRemontee.DESCRIPTIONS.get(lg.famille, ["", 4, ""])[1])))
	var bleu: Color = Color(0.10, 0.24, 0.62)
	var rot: float = 0.0 if sg > 0.0 else PI
	var zt: float = zp + sg * 0.035
	RemonteeKit.boite_en(g, Vector3(5.4, 0.96, 0.04), Vector3(0, y0 + 0.60, zp), "blanc_plaque")
	_txt(g, "Télésiège " + lg.nom_court(), 0.0023, Vector3(0, y0 + 0.87, zt), rot, bleu, 5.0)
	var n0: int = g.get_child_count()
	RemonteeKit.boite_en(g, Vector3(5.0, 0.012, 0.01), Vector3(0, y0 + 0.70, zt), "bleu_doppelmayr")
	# profil en long : palier, rampe, palier, entre les deux altitudes
	var xg: float = -2.62
	var prof: PackedVector3Array = PackedVector3Array([Vector3(xg + 0.62, 0.34, 0), Vector3(xg + 0.80, 0.34, 0), Vector3(xg + 1.30, 0.56, 0), Vector3(xg + 1.48, 0.56, 0)])
	for i in range(prof.size() - 1):
		RemonteeKit.poutre(g, Vector3(sg * prof[i].x, y0 + prof[i].y, zt), Vector3(sg * prof[i + 1].x, y0 + prof[i + 1].y, zt), 0.03, 0.01, "bleu_doppelmayr", Vector3(0, 0, sg))
	if alt0 > 0.0:
		_txt(g, "%d m" % roundi(alt0), 0.0012, Vector3(sg * (xg + 0.30), y0 + 0.35, zt), rot, bleu, 0.56)
		_txt(g, "%d m" % roundi(alt1), 0.0012, Vector3(sg * (xg + 1.80), y0 + 0.56, zt), rot, bleu, 0.56)
	var l1: PackedStringArray = PackedStringArray(["sièges %d places" % places, "vitesse %s m/s" % String.num(nombre.call("vitesse", lg.vitesse), 1).replace(".", ",").trim_suffix(",0")])
	var debit: float = nombre.call("debit", lg.debit)
	if debit > 0.0:
		l1.append("débit maxi %s p/h" % _milliers(debit))
	var l2: PackedStringArray = PackedStringArray(["longueur %s m" % _milliers(nombre.call("longueur", sqrt(L * L + dz * dz))), "dénivelé %s m" % _milliers(nombre.call("denivele", absf(alt1 - alt0) if alt0 > 0.0 else absf(dz)))])
	var an: int = int(nombre.call("annee", float(lg.annee)))
	if an > 0:
		l2.append("mise en service %d" % an)
	var gris: Color = Color(0.16, 0.20, 0.34)
	_txt(g, "   ·   ".join(l1), 0.0014, Vector3(sg * 1.05, y0 + 0.54, zt), rot, gris, 3.1)
	_txt(g, "   ·   ".join(l2), 0.0014, Vector3(sg * 1.05, y0 + 0.33, zt), rot, gris, 3.1)
	_limiter(g, n0)


# --- gare ancienne : toit en berceau, pignons en demi-lune, jambe unique ---------------------------------------------

func tonneau(g: Node3D, znez: float, zc: float) -> void:
	var sg: float = signf(zc - znez)
	var R: float = lg.voie * 0.5
	var Ro: float = R + LigneRemontee.D_CAPOT + gc.elarg
	var y0: float = lg.H_CABLE_GARE + LigneRemontee.Y_CAPOT
	var z0: float = znez - sg * 1.0
	var z_ar: float = zc + sg * (Ro + 0.2)
	var rt: float = Ro + DEBORD
	var prof: Array = [[Ro, 0.0], [Ro + 0.10, H_CAISSON], [rt, H_CAISSON]]
	prof.append_array(GareCarenage._voute(rt, H_CAISSON, H_CAISSON + FLECHE, 2.0, 14))
	var mat := func(h: float) -> String: return "blanc_plaque" if h < H_CAISSON else "toit_bardeaux"
	var pignon := func(h: float) -> String: return "blanc_plaque" if h < H_CAISSON else "bois_grise"
	gc._balayer(prof, y0, z0, z_ar, mat)
	gc._face(prof, y0, z0, pignon)
	gc._face(prof, y0, z_ar, pignon)
	gc._dessous(y0, z0, zc, sg, R, Ro, z_ar, "blanc_plaque")
	# vitrage en demi-lune des deux pignons
	var rv: float = rt * 0.80
	var hb: float = H_CAISSON + 0.22
	var hv: float = H_CAISSON + FLECHE * 0.86
	var lune: Array = [[rv, hb]]
	lune.append_array(GareCarenage._voute(rv, hb, hv, 2.0, 10))
	var verre := func(_h: float) -> String: return "vitrage_sombre"
	gc._face(lune, y0, z0 - sg * 0.03, verre)
	gc._face(lune, y0, z_ar + sg * 0.03, verre)
	gc._valider(g, "Capot")
	# rive du toit aux deux pignons
	for z in [z0, z_ar]:
		gc._cadre(g, prof.slice(2), y0, z, 0.07, "bois_grise")
	# jambe unique inclinée en béton, pied à la colonne du quai (sa collision reste à cette place)
	var zj: float = GareCarenage.z_colonne(znez, zc)
	RemonteeKit.poutre(g, Vector3(0, -0.5, zj - sg * 0.25), Vector3(0, y0 + 0.05, zj + sg * 1.45), 1.5, 1.9, "beton_ocre")
	RemonteeKit.boite_en(g, Vector3(2.4, 0.5, 2.6), Vector3(0, y0 - 0.25, zj + sg * 1.45), "beton_ocre")      # chapiteau
	# plaque au nom de la ligne sous le pignon arrière
	var zp: float = z_ar + sg * 0.04
	_plaque(g, y0, zp, sg)
	var n0: int = g.get_child_count()
	# --- pièces de près seulement ---
	# meneaux des demi-lunes : un montant d'axe, deux montants de côté, l'appui
	for zf in [z0 - sg * 0.05, z_ar + sg * 0.05]:
		for fx in [-0.45, 0.0, 0.45]:
			var x: float = rv * fx
			var hx: float = hb + (hv - hb) * sqrt(1.0 - fx * fx)
			RemonteeKit.boite_en(g, Vector3(0.10, hx - hb, 0.05), Vector3(x, y0 + (hb + hx) * 0.5, zf), "bois_grise")
		RemonteeKit.boite_en(g, Vector3(2.0 * rv, 0.10, 0.06), Vector3(0, y0 + hb, zf), "bois_grise")
	# nervures de la tôle du toit
	var n_n: int = int(absf(z_ar - z0) / 1.2)
	for k in range(1, n_n):
		gc._cadre(g, prof.slice(2), y0, lerpf(z0, z_ar, float(k) / n_n), 0.03, "toit_noir", 0.01)
	# lames du caisson blanc
	for sx in [-1.0, 1.0]:
		for i in range(1, 5):
			var h: float = H_CAISSON * i / 5.0
			var x2: float = sx * (Ro + 0.10 * h / H_CAISSON + 0.008)
			RemonteeKit.barre(g, Vector3(x2, y0 + h, z0), Vector3(x2, y0 + h, z_ar), 0.012, "peinture_gris", 4)
	_limiter(g, n0)


# --- départ d'une gare ancienne : portillons bleus à bras « stop », toise, panneaux ronds (photos du 25/12/2026) ------
# Repère des portillons : X en travers, +Z vers le skieur qui arrive, sol à y = 0. Décor seul ; les vantaux gardent leur
# pivot, leur largeur et leur collision (LigneRemontee._portillons). Cotes ESTIMÉES sur les photos.

const BLEU: String = "bleu_doppelmayr"      # (nom de matière seulement : bleu soutenu, sans inscription)


## Borne ancienne : potelet blanc carré coiffé d'un capot bleu arrondi.
static func borne_ancienne(g: Node3D, x: float) -> void:
	RemonteeKit.boite_en(g, Vector3(0.09, 0.80, 0.09), Vector3(x, 0.40, 0.12), "blanc_plaque")
	RemonteeKit.coussin(g, Vector3(0.20, 0.46, 0.38), Transform3D(Basis.IDENTITY, Vector3(x, 0.86, 0.12)), BLEU, 0.07)
	RemonteeKit.boite_en(g, Vector3(0.10, 0.07, 0.012), Vector3(x, 0.93, 0.312), "noir_mat")       # lecteur, face au skieur


## Bras d'un vantail ancien : lame blanche, plaque rouge « STOP » en bout (texte posé par l'appelant, comme avant).
static func bras_ancien(v: Node3D, lb: float) -> void:
	RemonteeKit.boite_en(v, Vector3(absf(lb), 0.07, 0.025), Vector3(lb * 0.5, 0.75, 0), "blanc_plaque")
	RemonteeKit.boite_en(v, Vector3(minf(0.30, absf(lb) - 0.04), 0.11, 0.035), Vector3(lb * 0.5, 0.75, 0), "rouge_val")


static func _disque(g: Node3D, c: Vector3, r: float, m: String, e: float = 0.012) -> void:
	RemonteeKit.cylindre(g, r, r, e, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c), m, 24)


## Panneau rond d'interdiction : cerclé et barré de rouge, silhouette noire (dessin à nous).
static func _rond_interdit(g: Node3D, c: Vector3, r: float) -> void:
	_disque(g, c, r, "rouge_val")
	_disque(g, c + Vector3(0, 0, 0.004), r * 0.80, "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(r * 0.50, r * 0.10, 0.006), c + Vector3(0, -r * 0.10, 0.011), "noir_mat")       # siège
	RemonteeKit.boite_en(g, Vector3(r * 0.10, r * 0.55, 0.006), c + Vector3(r * 0.22, r * 0.18, 0.011), "noir_mat")   # suspente
	RemonteeKit.boite_en(g, Vector3(r * 0.16, r * 0.34, 0.006), c + Vector3(-r * 0.10, r * 0.12, 0.011), "noir_mat")  # passager
	RemonteeKit.boite(g, Vector3(r * 1.72, r * 0.15, 0.008), Transform3D(Basis(Vector3.BACK, -PI * 0.25), c + Vector3(0, 0, 0.016)), "rouge_val")


## Panneau rond bleu : adulte et enfant, repère de taille.
static func _rond_bleu(g: Node3D, c: Vector3, r: float) -> void:
	_disque(g, c, r, "blanc_plaque")
	_disque(g, c + Vector3(0, 0, 0.004), r * 0.93, BLEU)
	for e in [[-0.30, 0.95], [0.22, 0.55]]:
		var x: float = r * float(e[0])
		var h: float = r * float(e[1])
		RemonteeKit.boite_en(g, Vector3(r * 0.20, h, 0.006), c + Vector3(x, -r * 0.55 + h * 0.5, 0.011), "blanc_plaque")
		_disque(g, c + Vector3(x, -r * 0.55 + h + r * 0.14, 0.011), r * 0.11, "blanc_plaque", 0.006)
	RemonteeKit.boite_en(g, Vector3(r * 0.42, r * 0.04, 0.006), c + Vector3(r * 0.36, r * 0.16, 0.011), "blanc_plaque")     # trait de la toise
	RemonteeKit.boite_en(g, Vector3(r * 0.04, r * 0.72, 0.006), c + Vector3(r * 0.56, -r * 0.19, 0.011), "blanc_plaque")


## Plaque bleue carrée : siège vu de face, garde-corps baissé.
static func _carre_bleu(g: Node3D, c: Vector3, l: float) -> void:
	RemonteeKit.boite_en(g, Vector3(l, l * 1.15, 0.012), c, "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(l * 0.92, l * 1.07, 0.012), c + Vector3(0, 0, 0.004), BLEU)
	RemonteeKit.boite_en(g, Vector3(l * 0.62, l * 0.07, 0.006), c + Vector3(0, -l * 0.12, 0.012), "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(l * 0.62, l * 0.05, 0.006), c + Vector3(0, l * 0.10, 0.012), "blanc_plaque")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(g, Vector3(l * 0.05, l * 0.40, 0.006), c + Vector3(sx * l * 0.31, l * 0.02, 0.012), "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(l * 0.05, l * 0.30, 0.006), c + Vector3(0, l * 0.30, 0.012), "blanc_plaque")


## Toise et panneaux du départ, hors des voies : mât rouge à pied vert gradué à 1,25 m du côté `cote`, potelet blanc
## de l'autre. `W` : largeur des voies.
static func depart_ancien(g: Node3D, W: float, cote: float) -> void:
	var n0: int = g.get_child_count()
	var xt: float = cote * (W * 0.5 + 0.34)
	var z: float = 0.30
	RemonteeKit.boite_en(g, Vector3(0.07, 2.75, 0.05), Vector3(xt, 1.375 - 0.3, z), "rouge_val")
	RemonteeKit.boite_en(g, Vector3(0.074, 1.25, 0.054), Vector3(xt, 0.625, z), "tapis_vert")
	RemonteeKit.boite_en(g, Vector3(0.20, 0.035, 0.056), Vector3(xt, 1.25, z), "blanc_plaque")
	var cote_txt: MeshInstance3D = RemonteeKit.texte_fige(g, "1,25 m", 64, 0.0011, Color(1, 1, 1))
	cote_txt.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(xt, 0.95, z + 0.030))
	var zs: float = z + 0.035
	_rond_interdit(g, Vector3(xt, 2.20, zs), 0.21)
	_rond_bleu(g, Vector3(xt, 1.74, zs), 0.21)
	_carre_bleu(g, Vector3(xt + cote * 0.30, 1.30, zs), 0.34)
	RemonteeKit.boite_en(g, Vector3(0.30, 0.03, 0.03), Vector3(xt + cote * 0.15, 1.30, z), "galva")
	var xo: float = -cote * (W * 0.5 + 0.34)
	RemonteeKit.boite_en(g, Vector3(0.09, 2.2, 0.09), Vector3(xo, 0.95, z), "blanc_plaque")
	_rond_interdit(g, Vector3(xo, 1.92, z + 0.05), 0.19)
	_carre_bleu(g, Vector3(xo, 1.38, z + 0.05), 0.30)
	for i in range(n0, g.get_child_count()):
		var mi: GeometryInstance3D = g.get_child(i) as GeometryInstance3D
		if mi != null:
			mi.visibility_range_end = 110.0
			mi.visibility_range_end_margin = 10.0
