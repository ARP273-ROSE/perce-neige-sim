class_name GareOeuf
extends RefCounted
## Gare d'une ligne à télécabines œuf (pince_d : six galets porteurs, deux leviers à galet) : voie des pinces, cames
## d'embrayage et de débrayage, plongée du câble, guide de la suspente (retour d'essai du 21/12/2026 : « pour la vieille
## pince, il faut adapter le rail d'embrayage en gare »). Les autres pinces gardent leurs rails (LigneRemontee).
##
## Repère d'un point de la voie : x vers le dehors de la boucle, y au-dessus du câble des pinces, u le long de la zone de
## gare. Tout vient du gabarit de la pince (PinceCable.geo) :
##   - deux fers plats sous les galets : quatre galets contre le câble, deux au bout des barillets ;
##   - rampe SOUS les galets de levier (les deux leviers sont sous la pince, vers le câble : la rampe les pousse vers le
##     haut pour ouvrir — retour d'utilisateur du 23/12/2026 ; avant, bras vers le dehors et came au-dessus) : son profil
##     est la trajectoire du galet pour l'ouverture voulue ;
##   - les leviers n'ont AUCUNE animation : chacun prend l'angle où son galet touche la rampe (suivre), l'un après
##     l'autre ; son mors suit. Sans rampe dessous, le ressort le tient fermé ;
##   - mors ouverts, le câble plonge sous la gorge du sabot avant de s'écarter vers la poulie, et remonte à la sortie.
## Demi-tour à chaîne (pas de pneus), fers sur caisson bleu, tubes de guidage au sol sous les caisses : d'après des photos
## d'une gare de ce type. La chaîne porte sur le dos du sabot, comme les pneus des lignes droites, et l'entraîne.
## Longueurs de came, pentes et plongée ESTIMÉES (aucune cote publique) ; le principe est celui des gares réelles.

const U_OUVERT: float = 1.25            # m depuis l'entrée de zone : mors grands ouverts
const U_REFERME: float = 2.7            # la came remonte (câble dégagé), mors refermés à vide sur 1 m
const L_REFERME: float = 1.0
const D_POSE: float = 0.80              # à partir d'ici, tous les galets roulent sur la voie
const L_BOUT: float = 0.45              # rampe du bout de voie : le dernier galet se pose avant que le câble plonge
const U_PLONGE: float = 1.3             # le câble commence à plonger
const PENTE_PLONGE: float = 0.05
const R_PLONGE: float = 0.4             # longueur de chaque arrondi
const U_PLAT: float = 3.6               # câble de nouveau horizontal, à CHUTE plus bas
const CHUTE: float = 0.095
const L_RAIL: float = 0.07              # largeur du fer plat
const E_RAIL: float = 0.05
const X_MONTANT: float = -0.24          # montants du rail intérieur, de l'autre côté du câble

## Pas des cabines en gare : coques ouvertes à 30° et bacs compris, un œuf occupe 3,93 m de long (mesuré sur le modèle) ;
## il ne se laisse pas croiser à moins. La vitesse de contour s'en déduit, à cadence égale (ligne et débit inchangés).
static var PAS_CONTOUR: float = 4.2          # (banc_accroche --pas-contour= : pour comparer)


static func vitesse_contour(periode: float) -> float:
	return clampf(PAS_CONTOUR / maxf(periode, 1.0), 0.25, 0.6)


var l: LigneRemontee
var g: Dictionary
var pv: Vector2
var bras: Vector2                       # pivot → centre du galet de levier, mors serré
var r_came: float
var z_lev: Array
var y0: Dictionary = {}                 # aval / amont : hauteur de la voie (repère de la ligne)
var rails: Array = []                   # [points du dessus, demi-largeurs] : bancs
var cames: Array = []                   # points du dessous (repère de la ligne) : bancs
var chaines: Array = []                 # [nœud, sens, abscisse de zone du demi-tour, phase]
var cable: PackedVector3Array = PackedVector3Array()


func _init(ligne: LigneRemontee) -> void:
	l = ligne
	g = PinceCable.geo_ligne(ligne)
	pv = PinceCable._v2(g["pivot"])
	bras = PinceCable._v2(g["roue"]) - pv
	r_came = float(g["r_roue"])
	z_lev = g["z_leviers"]


## Plongée du câble à `d` m du nez, en gare.
static func plongee(d: float) -> float:
	if d <= U_PLONGE:
		return 0.0
	if d >= U_PLAT:
		return CHUTE
	var a: float = minf(d - U_PLONGE, R_PLONGE)
	var y: float = PENTE_PLONGE * a * a / (2.0 * R_PLONGE) + PENTE_PLONGE * clampf(d - U_PLONGE - R_PLONGE, 0.0, U_PLAT - U_PLONGE - 2.0 * R_PLONGE)
	var b: float = maxf(d - (U_PLAT - R_PLONGE), 0.0)
	return y + PENTE_PLONGE * (b - b * b / (2.0 * R_PLONGE))


## Ouverture que la came donne au galet placé en u (zone de longueur lz) ; `garde` : relevage de la came aux bouts.
static func profil(u: float, lz: float) -> Array:
	var d: float = minf(u, lz - u)
	var t: float = smoothstep(0.0, U_OUVERT, d) * (1.0 - smoothstep(U_REFERME, U_REFERME + L_REFERME, d))
	var fin: float = U_REFERME + L_REFERME
	return [t, 0.03 * (smoothstep(0.0, 0.6, -d) + smoothstep(0.0, 0.4, d - fin)), d > -0.6 and d < fin + 0.4]


## Plongée des bouts de voie, à `d` m du nez (en gare : positif).
static func chute_bout(d: float) -> float:
	return 0.045 * smoothstep(-D_POSE, L_BOUT - D_POSE, -d)


## Dessus de la rampe en u (elle porte le galet de levier) ; INF : pas de rampe.
func y_came(u: float, lz: float) -> float:
	var p: Array = profil(u, lz)
	if not p[2]:
		return INF
	var a: float = float(g["angle_max"]) * float(p[0])
	return pv.y + bras.y * cos(a) - bras.x * sin(a) - r_came - float(p[1])


## Angle du levier dont le galet roule sur une rampe à `h` par rapport à son pivot (0 : mors serré, galet libre au-dessus).
## Bras vers le câble (x < 0) : le galet monte quand le levier tourne dans le sens d'ouverture.
func angle_contact(h: float) -> float:
	var ro: float = bras.length()
	return clampf(wrapf(atan2(bras.y, bras.x) + PI + asin(clampf((h + r_came) / ro, -1.0, 1.0)), -PI, PI), 0.0, 0.25)


## Leviers menés par la came : à chaque image, après la pose des véhicules (`ds` : course de l'image, m).
func suivre(ds: float) -> void:
	for c in chaines:
		if is_instance_valid(c[0]):
			c[3] = fposmod(float(c[3]) + ds * l.vitesse_en(float(c[2])) / (l.voie * 0.5), PAS_CHAINE)
			(c[0] as Node3D).rotation.y = float(c[1]) * float(c[3])
	for e in l._vehicules:
		var v: VehiculeRemontee = e[0]
		if v == null or not v.visible or v._machoire == null or v._pince == null:
			continue
		for k in range(2):
			var za: Array = l._zones[k]
			var lz: float = float(za[1]) - float(za[0])
			var x: float = fposmod(float(e[1]) - float(za[0]) + 2.0, l.longueur_boucle) - 2.0
			if x > lz + 2.0 or not y0.has(String(za[2])):
				continue
			var tp: Transform3D = v.transform * v._pince.transform
			var leviers: Array = [v._machoire] + v._machoires
			for i in range(leviers.size()):
				var m: Node3D = leviers[i]
				var y_c: float = y_came(x - m.position.z, lz)
				var a: float = 0.0
				if y_c != INF:
					a = angle_contact(float(y0[String(za[2])]) + y_c - (tp * m.position).y)
				m.rotation.z = -a
				PinceCable.poser_ressort(v._ressorts[i], a / float(g["angle_max"]))
				var gc: Node3D = m.get_node_or_null("GaletCame")
				if gc != null and a > 0.0:
					gc.rotate_object_local(Vector3.RIGHT, ds * l.vitesse_en(float(e[1])) / r_came)
			break


## Décalage du câble vers la boucle à `u` de l'entrée de zone (négatif).
func _x_cable(u: float, lz: float, aval: bool) -> float:
	var d: float = minf(u, lz - u)
	if d < l.l_gare:
		return l._x_rentre(maxf(d, 0.0), aval) - l.voie * 0.5
	return l.rayon_poulie(aval) - l.voie * 0.5


func dessiner(aval: bool) -> void:
	var s0: float = l.s_gare(aval, 0.0)
	var lz: float = l.longueur_zone(aval)
	var n: Node3D = Node3D.new()
	n.name = "RailOeuf" + ("Aval" if aval else "Amont")
	l._enfant(n)
	var y_v: float = (l.point(s0 + 1.0)[0] as Vector3).y
	y0[String((l._zones[0] if aval else l._zones[1])[2])] = y_v
	var y_toit: float = y_v + LigneRemontee.Y_CAPOT
	# galets par file : [x, plus grand |z|]
	var files: Dictionary = {}
	for c in g["galets"]:
		var kx: float = snappedf(float(c[0]), 0.001)
		files[kx] = maxf(float(files.get(kx, 0.0)), absf(float(c[2])))
	var R: float = l.voie * 0.5
	for xf in files:
		var exterieur: bool = float(xf) > 0.4
		# (galets hauts de la pince, plus petits : leur rail est plus haut — PinceCable.r_galet)
		var y_r: float = float(g["y_galet"]) - PinceCable.r_galet(g, float(xf))
		# dans le demi-tour, les galets de tête et de queue de la pince (droite) s'écartent de la courbe : fer plus large
		var ec: float = sqrt((R + float(xf)) * (R + float(xf)) + float(files[xf]) * float(files[xf])) - R - float(xf)
		var pts: PackedVector3Array = PackedVector3Array()
		var dl: PackedFloat32Array = PackedFloat32Array()
		var prec: Vector3 = Vector3.INF
		# (bouts plongeants : tous les 5 cm, sinon la corde s'écarte de la rampe de 10 mm)
		var us: PackedFloat32Array = PackedFloat32Array()
		var nb: int = int(ceil((lz - 2.0) / 0.25))
		for k in range(36):
			us.append(-0.8 + 0.05 * k)
		for k in range(nb + 1):
			us.append(1.0 + (lz - 2.0) * k / nb)
		for k in range(36):
			us.append(lz - 0.95 + 0.05 * k)
		for u in us:
			var p: Vector3 = l.point(s0 + u)[0]
			var o: Vector3 = l._dehors(s0 + u)
			var tour: float = smoothstep(l.l_gare - 1.4, l.l_gare - 0.95, minf(u, lz - u))
			# bouts plongeants : la pince est encore portée par le câble, incliné comme la ligne ; les galets se posent un à
			# un, sans choc, avant que le câble ne plonge (U_PLONGE)
			var y: float = y_r - chute_bout(minf(u, lz - u))
			var q: Vector3 = Vector3(p.x, p.y + y, p.z) + o * (float(xf) + 0.5 * ec * tour)
			var w: float = L_RAIL + ec * tour
			if prec != Vector3.INF:
				# (fer plat de 12 mm sur son support : le dessus du support bleu, 12 mm sous celui du fer, lui disputait
				# l'affichage sur 20 m² par gare — banc_sols_gares, 25/12/2026 ; le support s'arrête sous le fer, 4 cm plus bas)
				RemonteeKit.poutre(n, prec - Vector3(0, 0.020, 0), q - Vector3(0, 0.020, 0), w, 0.040, "acier")
				RemonteeKit.poutre(n, prec - Vector3(0, 0.040 + E_RAIL * 0.5, 0), q - Vector3(0, 0.040 + E_RAIL * 0.5, 0), w - 0.012, E_RAIL, "bleu_doppelmayr")
			pts.append(q)
			dl.append(w * 0.5)
			prec = q
		rails.append([pts, dl])
		# supports, tous les 2,5 m : rien ne passe dehors au-dessus des bras de levier ; dedans, sous le câble puis au-delà
		var u2: float = 0.6
		while u2 < lz:
			var p2: Vector3 = l.point(s0 + u2)[0]
			var o2: Vector3 = l._dehors(s0 + u2)
			var a: Vector3 = p2 + o2 * float(xf) + Vector3(0, y_r - E_RAIL * 0.5, 0)
			var x_m: float = 0.80 if exterieur else X_MONTANT
			var d2: float = minf(u2, lz - u2)
			if exterieur or (absf(_x_cable(u2, lz, aval) - X_MONTANT) > 0.11 and (d2 < 2.2 or d2 > 4.4)):
				var bas: float = 0.0 if exterieur else 0.055
				var b: Vector3 = p2 + o2 * x_m + Vector3(0, y_r - E_RAIL * 0.5 - bas, 0)
				if not exterieur:
					RemonteeKit.barre(n, a, a - Vector3(0, bas, 0), 0.016, "galva_pylone", 6)
				RemonteeKit.barre(n, a - Vector3(0, bas, 0), b, 0.016, "galva_pylone", 6)
				RemonteeKit.barre(n, b, Vector3(b.x, y_toit, b.z), 0.02, "galva_pylone", 6)
			u2 += 2.5
	_cames(n, aval, s0, lz, y_toit)
	_renvois(n, aval, s0, lz, y_toit)
	_chaine(n, s0, lz)
	_tubes_sol(n, s0, lz)
	_guide(n, s0, -1.0)
	_guide(n, s0 + lz, 1.0)
	MeshMerge.merge(n, [], "Rail")


const PAS_CHAINE: float = TAU / 132.0   # rad : maillon de 12 cm environ


## Demi-tour : cornière courbe et chaîne au-dessus du dos des sabots. Les maillons tournent autour de l'axe du demi-tour,
## d'un pas au plus (suivre) : même vitesse que les véhicules.
func _chaine(n: Node3D, s0: float, lz: float) -> void:
	var R: float = l.voie * 0.5
	var u0: float = l.l_gare
	var pa: Vector3 = l.point(s0 + u0)[0]
	var pm: Vector3 = l.point(s0 + lz * 0.5)[0]
	var c: Vector3 = Vector3(0.0, pa.y, pa.z)
	var a0: Vector3 = Vector3(pa.x, 0, 0).normalized()
	var sens: float = signf(a0.cross(Vector3(pm.x, 0, pm.z - c.z)).y)
	var y_d: float = float(g["y_plaque"])
	var roue: Node3D = Node3D.new()
	roue.name = "Chaine"
	roue.position = c
	l._enfant(roue)
	var nb: int = int(PI / PAS_CHAINE)
	for k in range(nb):
		var b: Basis = Basis(Vector3.UP, sens * PAS_CHAINE * (k + 0.0))
		var r: Vector3 = b * a0
		var t: Vector3 = r.cross(Vector3.UP)
		var m: Vector3 = r * R + Vector3(0, y_d + 0.017, 0)
		var cote: float = 0.014 if k % 2 == 0 else 0.021
		for e in [-cote, cote]:
			RemonteeKit.boite(roue, Vector3(0.006, 0.034, R * PAS_CHAINE * 1.12), Transform3D(Basis(r, Vector3.UP, r.cross(Vector3.UP)).orthonormalized(), m + r * e), "acier_noir")
		RemonteeKit.boite(roue, Vector3(0.036, 0.022, 0.022), Transform3D(Basis(r, Vector3.UP, r.cross(Vector3.UP)).orthonormalized(), m + t * R * PAS_CHAINE * 0.5), "galva_sombre")
	MeshMerge.merge(roue, [], "Chaine")
	chaines.append([roue, sens, s0 + lz * 0.5, 0.0])
	var ail: PackedVector3Array = PackedVector3Array()
	var ame: PackedVector3Array = PackedVector3Array()
	for k2 in range(25):
		var r2: Vector3 = Basis(Vector3.UP, sens * PI * k2 / 24.0) * a0
		ail.append(c + r2 * R + Vector3(0, y_d + 0.044, 0))
		ame.append(c + r2 * (R - 0.055) + Vector3(0, y_d + 0.090, 0))
		if k2 > 0:
			RemonteeKit.poutre(n, ail[k2 - 1], ail[k2], 0.12, 0.010, "bleu_doppelmayr")
			RemonteeKit.poutre(n, ame[k2 - 1], ame[k2], 0.010, 0.10, "bleu_doppelmayr")
		if k2 % 4 == 0:
			RemonteeKit.barre(n, ame[k2] + Vector3(0, 0.03, 0), Vector3(ame[k2].x, c.y + y_d + 2.0 * LigneRemontee.R_PNEU + 0.16, ame[k2].z), 0.02, "galva_pylone", 6)


## Deux tubes au ras du sol sous les caisses, le long des lignes droites : le fond bombé de l'œuf y est tenu s'il se
## balance. Bouts rayés jaune et noir. Écartement d'après la courbure du fond (11 cm de jeu au repos) : ESTIMÉ.
func _tubes_sol(n: Node3D, s0: float, lz: float) -> void:
	var dy: float = -l.H_CABLE_GARE + 0.10
	for bout in [[5.0, l.l_gare], [lz - l.l_gare, lz - 5.0]]:
		for x in [-0.62, 0.62]:
			var pts: Array = []
			for u in [bout[0], bout[1]]:
				pts.append((l.point(s0 + float(u))[0] as Vector3) + l._dehors(s0 + float(u)) * float(x) + Vector3(0, dy, 0))
			var a: Vector3 = pts[0]
			var b: Vector3 = pts[1]
			var d: Vector3 = (b - a).normalized()
			var lg: float = a.distance_to(b)
			if lg < 2.0:
				continue
			RemonteeKit.barre(n, a, b, 0.030, "galva", 8)
			for k in range(6):
				var m: String = "jaune_securite" if k % 2 == 0 else "noir_mat"
				RemonteeKit.barre(n, a + d * 0.12 * k, a + d * 0.12 * (k + 1), 0.0315, m, 8)
				RemonteeKit.barre(n, b - d * 0.12 * k, b - d * 0.12 * (k + 1), 0.0315, m, 8)
			var np: int = int(ceil(lg / 2.0))
			for k2 in range(np + 1):
				var q: Vector3 = a + d * lerpf(0.3, lg - 0.3, float(k2) / np)
				RemonteeKit.barre(n, q, q - Vector3(0, 0.12, 0), 0.02, "galva", 6)


## Rampe : fer plat sous les galets de levier, à chaque bout du lanceur, bouts abaissés ; portée par des potences qui
## passent sous le câble jusqu'aux montants du dedans de la boucle.
func _cames(n: Node3D, aval: bool, s0: float, lz: float, y_toit: float) -> void:
	var x_c: float = pv.x + bras.x - 0.008            # (le galet rentre de 1,7 cm en montant)
	var fin: float = U_REFERME + L_REFERME + 0.4
	for bout in [false, true]:
		var pts: PackedVector3Array = PackedVector3Array()
		for k in range(48):
			var d: float = lerpf(-0.59, fin - 0.01, k / 47.0)
			var u: float = lz - d if bout else d
			pts.append((l.point(s0 + u)[0] as Vector3) + l._dehors(s0 + u) * x_c + Vector3(0, y_came(u, lz), 0))
			if k > 0:
				RemonteeKit.poutre(n, pts[k - 1] - Vector3(0, 0.0125, 0), pts[k] - Vector3(0, 0.0125, 0), 0.08, 0.025, "acier")
			if k % 11 == 3 and absf(_x_cable(u, lz, aval) - X_MONTANT) > 0.11:
				var bas: Vector3 = pts[k] - Vector3(0, 0.075, 0)
				var pied: Vector3 = bas + l._dehors(s0 + u) * (X_MONTANT - x_c)
				RemonteeKit.barre(n, pts[k] - Vector3(0, 0.02, 0), bas, 0.016, "galva_pylone", 6)
				RemonteeKit.barre(n, bas, pied, 0.016, "galva_pylone", 6)
				RemonteeKit.barre(n, pied, Vector3(pied.x, y_toit, pied.z), 0.02, "galva_pylone", 6)
		cames.append(pts)
		if bout:
			# contrôle du serrage : le galet relâché quitte la came, mors sur le câble
			# (capteurs au pied des potences, du côté des montants : au-dessus de la rampe passent les leviers)
			var dc: Array = []
			for kc in [17, 14, 11]:
				var uc: float = lz - lerpf(-0.59, fin - 0.01, kc / 47.0)
				dc.append(pts[kc] + l._dehors(s0 + uc) * (X_MONTANT - x_c) - Vector3(0, 0.135, 0))
			PinceCable.rampe_controle(n, PackedVector3Array(dc), y_toit)


## Galets qui font plonger le câble : un dessous au début de la pente, un dessus à la fin, là où le câble s'est déjà
## écarté des pinces ; les galets de déviation (LigneRemontee) et la poulie sont à la hauteur du câble abaissé.
func _renvois(n: Node3D, aval: bool, s0: float, lz: float, y_toit: float) -> void:
	var rc: float = l.diametre_cable * 0.0005
	for bout in [false, true]:
		for e in [[U_PLONGE + 0.2, -1.0], [U_PLAT - 0.2, 1.0]]:
			var u: float = lz - float(e[0]) if bout else float(e[0])
			var o: Vector3 = l._dehors(s0 + u)
			var sg: float = e[1]
			var c: Vector3 = (l.point(s0 + u)[0] as Vector3) + o * _x_cable(u, lz, aval) + Vector3(0, -plongee(float(e[0])) + sg * (rc + 0.14), 0)
			var ax: Basis = Basis(o.cross(Vector3.UP), o, Vector3.UP).orthonormalized()
			RemonteeKit.cylindre(n, 0.14, 0.14, 0.04, Transform3D(ax, c), "caoutchouc", 16)
			RemonteeKit.cylindre(n, 0.05, 0.05, 0.06, Transform3D(ax, c), "galva_pylone", 10)
			var b: Vector3 = c - o * (0.24 if sg < 0.0 else 0.07)
			RemonteeKit.barre(n, c, b, 0.018, "acier", 6)
			RemonteeKit.barre(n, b, Vector3(b.x, y_toit, b.z), 0.022, "galva_pylone", 6)


## Guide évasé devant la gare : cette suspente n'a pas de galet de tige ; deux lisses tiennent son tube, sous les têtes de
## levier, et se resserrent jusqu'à la gare. Même jeu, donc même balancement permis, que le guide des autres pinces.
func _guide(n: Node3D, s_bord: float, sens: float) -> void:
	var gu: Array = g["guide"]
	var y_haut: float = float(g["y_plaque"]) + 2.0 * LigneRemontee.R_PNEU + 0.16
	var prec: Array = []
	var poutre: PackedVector3Array = PackedVector3Array()
	for k in range(9):
		var d: float = LigneRemontee.GUIDE_L * k / 8.0
		var s: float = fposmod(s_bord + sens * d, l.longueur_boucle)
		var p: Vector3 = l.point(s)[0]
		var o: Vector3 = l._dehors(s)
		var e: float = float(gu[2]) + l._jeu_guide(d) + 0.012
		var a: Array = []
		for c in [-1.0, 1.0]:
			a.append(p + o * (float(gu[0]) + c * e) + Vector3(0, float(gu[1]), 0))
		var dessus: Vector3 = p + Vector3(0, y_haut, 0)
		poutre.append(dessus)
		for c2 in range(prec.size()):
			RemonteeKit.poutre(n, prec[c2], a[c2], 0.024, 0.10, "blanc_plaque")
		if k % 4 == 0:
			for c3 in range(2):
				var m: Vector3 = p + o * (X_MONTANT if c3 == 0 else 0.92) + Vector3(0, float(gu[1]), 0)
				var h: Vector3 = Vector3(m.x, dessus.y, m.z)
				RemonteeKit.barre(n, a[c3], m, 0.02, "galva_pylone", 6)
				RemonteeKit.barre(n, m, h, 0.025, "galva_pylone", 6)
				RemonteeKit.barre(n, h, dessus, 0.025, "galva_pylone", 6)
		prec = a
	RemonteeKit.tube(n, poutre, 0.07, "galva_pylone", 6)
