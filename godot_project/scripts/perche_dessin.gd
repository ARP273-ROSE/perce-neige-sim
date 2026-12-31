class_name PercheDessin
## Pièces des perches de téléski, redessinées d'après des photos prises sous le câble (21/12/2026 ; les photos restent
## privées). Deux familles :
##   - enrouleur (TKE, archets) : manchon fuselé sur le câble, pince fixe à axe en travers (ressort, écrou), bras tubulaire
##     en C à pans, boîtier rond en fonte d'aluminium (couvercle boulonné, oreilles), goulotte d'où sort la corde et où se
##     range la poignée, perche à rondelle ;
##   - débrayable (TKD) : douille courte enfilée avec du jeu, bras moulé en col de cygne, tourillon en travers, levier long
##     nervuré, maillons, ressort à spires jointives.
## Cotes relevées sur les photos en prenant le diamètre du câble (16 à 18 mm) pour échelle : ESTIMÉES à 10 % près.
## Version allégée (page web, iPad, PC allégé) : moitié moins de facettes, mêmes pièces.


static func leger() -> bool:
	return OS.has_feature("web") or PerfManager.allege


static func seg(n: int) -> int:
	return maxi(6, n / 2) if leger() else n


## Pièce tournée autour de l'axe Y de `xf` : profil (rayon, y) du haut vers le bas ; `doux` : normales lissées le long du
## profil (cône, renflement), sinon à arêtes vives (écrou, brides).
static func tournee(parent: Node3D, profil: Array, xf: Transform3D, m: String, n: int = 14, doux: bool = false) -> MeshInstance3D:
	var v: PackedVector3Array = PackedVector3Array()
	var nr: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var np: int = profil.size()
	var nrm: Array = []                         # normale (r, y) de chaque segment
	for i in range(np - 1):
		var d: Vector2 = (profil[i + 1] as Vector2) - (profil[i] as Vector2)
		nrm.append(Vector2(-d.y, d.x).normalized())
	for i in range(np - 1):
		var a: Vector2 = profil[i]
		var b: Vector2 = profil[i + 1]
		var na: Vector2 = nrm[i]
		var nb: Vector2 = nrm[i]
		if doux:
			na = ((nrm[maxi(i - 1, 0)] as Vector2) + na).normalized()
			nb = ((nrm[mini(i + 1, np - 2)] as Vector2) + nb).normalized()
		for k in range(n):
			var a0: float = TAU * k / n
			var a1: float = TAU * (k + 1) / n
			var c0: Vector3 = Vector3(cos(a0), 0, sin(a0))
			var c1: Vector3 = Vector3(cos(a1), 0, sin(a1))
			var p: Array = [c0 * a.x + Vector3.UP * a.y, c1 * a.x + Vector3.UP * a.y, c1 * b.x + Vector3.UP * b.y, c0 * b.x + Vector3.UP * b.y]
			var q: Array = [c0 * na.x + Vector3.UP * na.y, c1 * na.x + Vector3.UP * na.y, c1 * nb.x + Vector3.UP * nb.y, c0 * nb.x + Vector3.UP * nb.y]
			for t in ([[0, 2, 1], [0, 3, 2]] if a.x > 1e-5 and b.x > 1e-5 else ([[0, 3, 2]] if a.x <= 1e-5 else [[0, 2, 1]])):
				for j in t:
					v.append(p[j])
					nr.append(q[j])
					uv.append(Vector2.ZERO)
	return _poser(parent, v, nr, uv, xf, m)


## Pièce moulée : sections successives (même nombre de points, dans le même sens), faces à arêtes vives, bouts fermés.
static func moulee(parent: Node3D, sections: Array, m: String, xf: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var v: PackedVector3Array = PackedVector3Array()
	var nr: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var n: int = (sections[0] as PackedVector3Array).size()
	var centre: Array = []
	for s in sections:
		var c: Vector3 = Vector3.ZERO
		for p in s:
			c += p
		centre.append(c / n)
	var tri: Callable = func(a: Vector3, b: Vector3, c: Vector3, dehors: Vector3) -> void:
		var no: Vector3 = (c - a).cross(b - a)
		if no.length_squared() < 1e-16:
			return
		no = no.normalized()
		var l: Array = [a, b, c]
		if no.dot(dehors) < 0.0:
			no = -no
			l = [a, c, b]
		for q in l:
			v.append(q)
			nr.append(no)
			uv.append(Vector2.ZERO)
	for i in range(sections.size() - 1):
		for k in range(n):
			var a: Vector3 = sections[i][k]
			var b: Vector3 = sections[i][(k + 1) % n]
			var c: Vector3 = sections[i + 1][(k + 1) % n]
			var d: Vector3 = sections[i + 1][k]
			var de: Vector3 = (a + b + c + d) * 0.25 - ((centre[i] as Vector3) + (centre[i + 1] as Vector3)) * 0.5
			tri.call(a, b, c, de)
			tri.call(a, c, d, de)
	for e in [0, sections.size() - 1]:
		var de2: Vector3 = (centre[e] as Vector3) - (centre[1 if e == 0 else e - 1] as Vector3)
		for k in range(1, n - 1):
			tri.call(sections[e][0], sections[e][k], sections[e][k + 1], de2)
	return _poser(parent, v, nr, uv, xf, m)


static func _poser(parent: Node3D, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, xf: Transform3D,
		m: String) -> MeshInstance3D:
	var ar: Array = []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_NORMAL] = nr
	ar[Mesh.ARRAY_TEX_UV] = uv
	var mi: MeshInstance3D = RemonteeKit.tube_de_tableaux(parent, ar, m)
	mi.transform = xf
	return mi


## Section rectangulaire à coins abattus, centrée en c, de demi-côtés a (axe u) et b (axe w).
static func _section(c: Vector3, u: Vector3, a: float, w: Vector3, b: float, ch: float = 0.25) -> PackedVector3Array:
	var s: PackedVector3Array = PackedVector3Array()
	var k: float = 1.0 - ch
	for q in [[1.0, k], [k, 1.0], [-k, 1.0], [-1.0, k], [-1.0, -k], [-k, -1.0], [k, -1.0], [1.0, -k]]:
		s.append(c + u * (a * float(q[0])) + w * (b * float(q[1])))
	return s


## Ligne brisée à coudes cintrés (tube plié) : chaque sommet intérieur remplacé par un arc de `n` points à `r` du sommet.
static func coudes(pts: Array, r: float, n: int = 4) -> PackedVector3Array:
	var s: PackedVector3Array = PackedVector3Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var p: Vector3 = pts[i]
		var a: Vector3 = p + ((pts[i - 1] as Vector3) - p).limit_length(r)
		var b: Vector3 = p + ((pts[i + 1] as Vector3) - p).limit_length(r)
		for k in range(n + 1):
			var t: float = float(k) / n
			s.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	s.append(pts[pts.size() - 1])
	return s


const VERS_X: Basis = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))      # axe Y de la pièce → X
const VERS_Z: Basis = Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))     # axe Y de la pièce → Z


# --- enrouleur ----------------------------------------------------------------------

const TKE_Y_BOITIER: float = -0.80        # axe du tambour sous le câble (photos : ~1,0 m ; raccourci, la rondelle au repos
                                          # garde 1,9 m au-dessus du sol en gare)
const TKE_R_BOITIER: float = 0.17
const TKE_Y_GOULOTTE: float = -1.07       # bord de la goulotte, d'où sort la corde (à l'aplomb du câble)
const TKE_Z_BOITIER: float = -0.06        # boîtier décalé : la corde quitte le tambour à sa tangente


## Sur le câble, à sa pente : manchon fuselé, pince courte serrée, axe en travers vers l'extérieur (X+).
static func tke_pince(p: Node3D) -> void:
	var s: int = seg(12)
	tournee(p, [Vector2(0.0085, 0.25), Vector2(0.0125, 0.16), Vector2(0.0175, 0.06), Vector2(0.0175, -0.06), Vector2(0.0125, -0.16),
		Vector2(0.0085, -0.25)], Transform3D(VERS_Z, Vector3.ZERO), "acier_noir", s, true)
	# mors : bloc court qui enserre le manchon, s'évase, puis se resserre en fusée vers l'axe
	var se: Array = []
	for q in [[-0.024, 0.020, 0.036], [0.004, 0.030, 0.050], [0.040, 0.034, 0.050], [0.062, 0.026, 0.034], [0.082, 0.018, 0.020]]:
		se.append(_section(Vector3(q[0], 0, 0), Vector3.UP, q[1], Vector3.BACK, q[2]))
	moulee(p, se, "galva")
	RemonteeKit.cylindre(p, 0.013, 0.013, 0.22, Transform3D(VERS_X, Vector3(0.18, 0, 0)), "acier", s)
	tournee(p, [Vector2(0.0, 0.012), Vector2(0.024, 0.012), Vector2(0.024, -0.012), Vector2(0.0, -0.012)], Transform3D(VERS_X, Vector3(0.112, 0, 0)), "acier", s)
	# ressort (rondelles empilées) et écrou au bout
	var pr: Array = []
	var nr: int = 3 if leger() else 5
	for k in range(nr):
		var y: float = 0.024 - 0.048 * k / nr
		pr.append(Vector2(0.018, y))
		pr.append(Vector2(0.025, y - 0.024 / nr))
	pr.append(Vector2(0.018, -0.024))
	tournee(p, pr, Transform3D(VERS_X, Vector3(0.232, 0, 0)), "acier_noir", s)
	tournee(p, [Vector2(0.0, 0.011), Vector2(0.022, 0.011), Vector2(0.022, -0.011), Vector2(0.0, -0.011)], Transform3D(VERS_X, Vector3(0.270, 0, 0)), "galva", 6)


## Bras en C, boîtier de l'enrouleur et goulotte (repère du bras : articulation sur l'axe de la pince, −Y vers la perche).
static func tke_bras(b: Node3D) -> void:
	var s: int = seg(12)
	tournee(b, [Vector2(0.020, 0.030), Vector2(0.030, 0.030), Vector2(0.030, -0.030), Vector2(0.020, -0.030)], Transform3D(VERS_X, Vector3(0.165, 0, 0)), "galva", s)
	RemonteeKit.tube(b, coudes([Vector3(0.150, -0.012, 0), Vector3(0.290, -0.085, 0), Vector3(0.330, -0.42, 0), Vector3(0.225, -0.655, -0.02),
		Vector3(0.045, -0.745, -0.05)], 0.07, 2 if leger() else 4), 0.0225, "galva", s)
	var x0: Transform3D = Transform3D(VERS_X, Vector3(0, TKE_Y_BOITIER, TKE_Z_BOITIER))
	var R: float = TKE_R_BOITIER
	var sb: int = seg(28)
	# corps côté bras, bride, couvercle bombé côté opposé (axe du tambour en travers : profil de X+ vers X−)
	tournee(b, [Vector2(0.0, 0.082), Vector2(0.075, 0.082), Vector2(0.085, 0.070), Vector2(R - 0.02, 0.066), Vector2(R, 0.050), Vector2(R, -0.030),
		Vector2(R + 0.014, -0.032), Vector2(R + 0.014, -0.050), Vector2(R + 0.002, -0.052), Vector2(R - 0.002, -0.145), Vector2(R - 0.016, -0.160), Vector2(0.0, -0.166)],
		x0, "alu_boitier", sb)
	# quatre oreilles boulonnées sur la bride
	for k in range(4):
		var a: float = PI * 0.25 + PI * 0.5 * k
		var c: Vector3 = x0.origin + Vector3(-0.041, sin(a) * (R + 0.018), cos(a) * (R + 0.018))
		RemonteeKit.boite(b, Vector3(0.036, 0.034, 0.040), Transform3D(Basis(Vector3.RIGHT, -a), c), "alu_boitier")
		if not leger():
			RemonteeKit.cylindre(b, 0.007, 0.007, 0.056, Transform3D(VERS_X, c), "acier_noir", 6)
	# goulotte : cornet ovale évasé, lèvre et bouche noires
	var ob: Transform3D = Transform3D(Basis.from_scale(Vector3(0.80, 1.0, 1.25)), Vector3.ZERO)
	tournee(b, [Vector2(0.048, -0.93), Vector2(0.040, -1.015), Vector2(0.050, TKE_Y_GOULOTTE + 0.010)], ob, "alu_boitier", seg(16))
	tournee(b, [Vector2(0.049, TKE_Y_GOULOTTE + 0.028), Vector2(0.063, TKE_Y_GOULOTTE + 0.006), Vector2(0.063, TKE_Y_GOULOTTE - 0.004), Vector2(0.047, TKE_Y_GOULOTTE)],
		ob, "caoutchouc", seg(16))
	tournee(b, [Vector2(0.047, TKE_Y_GOULOTTE), Vector2(0.032, TKE_Y_GOULOTTE + 0.05), Vector2(0.0, TKE_Y_GOULOTTE + 0.05)], ob, "caoutchouc", seg(16))


## Haut commun des perches à enrouleur (origine : attache de la perche) : embout conique, poignée renflée. Rentrée, la
## poignée loge dans la goulotte et le boîtier.
const TKE_H_POIGNEE: float = 0.40


static func tke_poignee(p: Node3D) -> void:
	tournee(p, [Vector2(0.0, 0.400), Vector2(0.010, 0.396), Vector2(0.013, 0.386), Vector2(0.010, 0.376), Vector2(0.008, 0.368), Vector2(0.018, 0.285),
		Vector2(0.027, 0.272), Vector2(0.032, 0.23), Vector2(0.033, 0.11), Vector2(0.029, 0.03), Vector2(0.024, 0.0), Vector2(0.0, 0.0)],
		Transform3D.IDENTITY, "caoutchouc", seg(14), true)


## Perche à rondelle : manchon noir, tube peint (écaillé au milieu : métal à nu), coude en S vers le bas, soufflet noir,
## rondelle au bout (centre à 1,13 m, sur la ligne de la corde : la traction passe par elle). Proportions mesurées sur
## photo, en diamètres de carter (perche : 3,2). `rouge` : rondelle rouge-orange, sinon noire (les deux sur une ligne).
static func tke_perche(p: Node3D, peinture: String, rouge: bool) -> void:
	var bout: Vector3 = Vector3(0, -1.115, -0.012)
	var s: int = seg(12)
	RemonteeKit.barre(p, Vector3(0, 0.02, 0), Vector3(0, -0.20, 0), 0.0195, "caoutchouc", s)
	RemonteeKit.barre(p, Vector3(0, -0.19, 0), Vector3(0, -0.46, 0), 0.0160, peinture, s)
	RemonteeKit.barre(p, Vector3(0, -0.46, 0), Vector3(0, -0.76, 0), 0.0155, "acier", s)
	RemonteeKit.barre(p, Vector3(0, -0.76, 0), Vector3(0, -0.86, 0), 0.0160, peinture, s)
	var bas: Vector3 = Vector3(0, -1.035, -0.085)
	RemonteeKit.tube(p, coudes([Vector3(0, -0.86, 0), Vector3(0, -0.92, 0), Vector3(0, -0.985, -0.095), bas, bas.lerp(bout, 0.3)], 0.035, 2 if leger() else 4),
		0.0155, "acier", s)
	var ax: Vector3 = (bas - bout).normalized()
	var xf: Transform3D = Transform3D(Basis(Vector3.RIGHT, ax, Vector3.RIGHT.cross(ax)), bout)
	# soufflet : trois bourrelets
	var so: Array = [Vector2(0.016, 0.105)]
	for k in range(3):
		so.append(Vector2(0.021 + 0.003 * k, 0.092 - 0.025 * k))
		so.append(Vector2(0.018 + 0.003 * k, 0.080 - 0.025 * k))
	so.append(Vector2(0.030, 0.015))
	tournee(p, so, xf, "caoutchouc", s, true)
	rondelle(p, xf, 0.13, "rouge_rondelle" if rouge else "gris_rondelle")


## Rondelle : disque mince à bord arrondi, nervures rayonnantes dessous, moyeu et écrou (axe Y vers la perche).
static func rondelle(p: Node3D, xf: Transform3D, r: float, m: String) -> void:
	tournee(p, [Vector2(0.0, 0.020), Vector2(0.032, 0.018), Vector2(0.042, 0.006), Vector2(r - 0.010, 0.004), Vector2(r, -0.004), Vector2(r, -0.018),
		Vector2(r - 0.012, -0.022), Vector2(r - 0.018, -0.008), Vector2(0.030, -0.008), Vector2(0.028, -0.020), Vector2(0.0, -0.020)], xf, m, seg(24))
	tournee(p, [Vector2(0.0, -0.019), Vector2(0.012, -0.019), Vector2(0.012, -0.027), Vector2(0.0, -0.027)], Transform3D(xf.basis, xf.origin), "acier", 6)
	if not leger():
		for k in range(6):
			var b: Basis = xf.basis * Basis(Vector3.UP, TAU * k / 6.0)
			RemonteeKit.boite(p, Vector3(r - 0.045, 0.011, 0.008), Transform3D(b, xf.origin + b * Vector3((r + 0.015) * 0.5, -0.013, 0)), m)


# --- débrayable ---------------------------------------------------------------------

# (retour d'utilisateur du 24/12/2026, photo prise depuis la perche : la douille est côté skieur, le col de cygne part
# vers l'AMONT jusqu'au tourillon, et le levier revient de là sous le câble vers le skieur — l'inverse d'avant)
const TKD_TOURILLON: Vector3 = Vector3(0.105, -0.03, -0.105)    # axe du levier, repère de la douille (Z+ : vers le skieur)
const TKD_LEVIER_BOUT: Vector3 = Vector3(-0.115, -0.31, 0.0)     # œil du bas, depuis le tourillon : il repasse sous le câble
const TKD_MAILLONS: float = 0.11                                 # chaîne, sous l'œil


## Douille et col de cygne (repère : axe du câble, X+ dehors, Z+ vers le skieur).
static func tkd_douille(p: Node3D) -> void:
	var s: int = seg(18)
	# manchon ouvert aux deux bouts : le câble y passe avec du jeu (alésage 28 mm)
	tournee(p, [Vector2(0.014, 0.032), Vector2(0.0235, 0.032), Vector2(0.026, 0.028), Vector2(0.026, -0.028), Vector2(0.0235, -0.032), Vector2(0.014, -0.032)],
		Transform3D(VERS_Z, Vector3.ZERO), "acier", s)
	tournee(p, [Vector2(0.014, -0.032), Vector2(0.014, 0.032)], Transform3D(VERS_Z, Vector3.ZERO), "acier_noir", s)
	# deux trous de goupille sur le flanc bas
	for z in [0.012, -0.016]:
		RemonteeKit.cylindre(p, 0.0045, 0.0045, 0.002, Transform3D(Basis.IDENTITY, Vector3(-0.004, -0.0262, z)), "caoutchouc", 6)
	# col de cygne : du flanc extérieur, coude, montée le long du câble vers l'amont, talon sur le tourillon
	var t: Vector3 = TKD_TOURILLON
	var se: Array = [
		_section(Vector3(0.020, 0.0, 0.002), Vector3.UP, 0.021, Vector3.BACK, 0.024),
		_section(Vector3(0.042, -0.001, 0.000), Vector3.UP, 0.018, Vector3.BACK, 0.022),
		_section(Vector3(0.062, -0.005, -0.014), Vector3.UP, 0.016, Vector3(-0.7, 0, 0.7), 0.021),
		_section(Vector3(0.074, -0.014, -0.045), Vector3.UP, 0.014, Vector3.LEFT, 0.019),
		_section(Vector3(0.082, -0.024, -0.080), Vector3.UP, 0.015, Vector3.LEFT, 0.018),
		_section(Vector3(0.086, t.y, -0.126), Vector3.UP, 0.021, Vector3.LEFT, 0.017)]
	moulee(p, se, "fonte_noire")
	# tourillon en travers : bout d'axe qui dépasse dehors, écrou côté câble
	RemonteeKit.cylindre(p, 0.011, 0.011, 0.135, Transform3D(VERS_X, Vector3(0.121, t.y, t.z)), "acier_noir", seg(10))
	tournee(p, [Vector2(0.0, 0.007), Vector2(0.017, 0.007), Vector2(0.017, -0.007), Vector2(0.0, -0.007)], Transform3D(VERS_X, Vector3(0.060, t.y, t.z)), "galva", 6)


## Levier (repère : tourillon à l'origine) : bossage, corps long en U nervuré, œil.
static func tkd_levier(p: Node3D) -> void:
	var b: Vector3 = TKD_LEVIER_BOUT
	var o: Vector3 = Vector3(0.026, 0.0, 0.0)              # (levier dehors du col de cygne)
	tournee(p, [Vector2(0.0, 0.019), Vector2(0.022, 0.019), Vector2(0.024, 0.0), Vector2(0.022, -0.019), Vector2(0.0, -0.019)], Transform3D(VERS_X, o), "fonte_noire", seg(14))
	var u: Vector3 = (b - o).normalized()
	var w: Vector3 = u.cross(Vector3.BACK).normalized()      # (épaisseur, dans le plan en travers)
	# âme et deux ailes : section en U ouverte vers le haut de la ligne
	var ame: Array = []
	var ailes: Array = [[], []]
	for q in [[0.0, 0.022], [0.12, 0.021], [0.70, 0.018], [0.94, 0.018], [1.03, 0.012]]:
		var c: Vector3 = o.lerp(b, q[0])
		ame.append(_section(c, w, 0.0055, Vector3.BACK, q[1]))
		for k in range(2):
			ailes[k].append(_section(c + Vector3.BACK * ((float(q[1]) - 0.004) * (1.0 if k == 0 else -1.0)) + w * 0.004, w, 0.0115, Vector3.BACK, 0.004, 0.0 if leger() else 0.25))
	moulee(p, ame, "fonte_noire")
	for k2 in range(2):
		moulee(p, ailes[k2], "fonte_noire")


## Quatre anneaux en chaîne, de l'œil du levier à l'embout du ressort (repère : articulation de la perche à l'origine).
static func tkd_anneaux(p: Node3D) -> void:
	var n: int = 4
	var pas: float = TKD_MAILLONS / n
	for k3 in range(n):
		var dir: Vector3 = Vector3.BACK if k3 % 2 == 0 else Vector3.RIGHT
		RemonteeKit.tube(p, RemonteeKit.arc(Vector3(0, TKD_MAILLONS - pas * (k3 + 0.5) + 0.006, 0), dir, Vector3.UP, 0.0185, 0.0, TAU, 8 if leger() else 12), 0.0055, "acier", 4 if leger() else 5)


## Ressort à spires jointives, plus gros que le tube (longueur l vers le bas, étiré en Y par le véhicule) : embouts coniques.
static func tkd_ressort(p: Node3D, l: float) -> void:
	var pr: Array = [Vector2(0.012, 0.0), Vector2(0.021, -0.012)]
	var n: int = 14 if leger() else 44
	var y0: float = -0.03
	var y1: float = -l + 0.02
	for k in range(n):
		var t: float = float(k) / n
		pr.append(Vector2(0.0275, lerpf(y0, y1, t)))
		pr.append(Vector2(0.0300, lerpf(y0, y1, t + 0.5 / n)))
	pr.append(Vector2(0.0275, y1))
	pr.append(Vector2(0.020, -l))
	tournee(p, pr, Transform3D.IDENTITY, "ressort_brun", 7 if leger() else 10, true)
