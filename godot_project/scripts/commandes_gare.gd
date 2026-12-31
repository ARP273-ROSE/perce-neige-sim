class_name CommandesGare
extends RefCounted
## Commandes de gare (chantier « mécanismes réels », étapes 3 et 4) : portes de télécabine, garde-corps et bulles de
## télésiège, menés par une came fixe de la gare qui appuie sur un galet du véhicule.
##
## Repère du véhicule (VehiculeRemontee, balancement nul) : câble à l'origine le long de z, avant vers −z, dehors de la
## boucle vers +x (côté des portes), y en haut. Les consignes (portes t, garde-corps gc) viennent de
## LigneRemontee._placer (et du noyau C++, mêmes formules) : elles ne dépendent que de la place du véhicule dans la
## gare, jamais de la vitesse ; un arrêt normal ou d'urgence fige le véhicule et son galet sur la came, à la même pose.
## Les cames sont dessinées depuis les mêmes fonctions (galet_portes, galet_gc) : galet au contact par construction.
##
## Portes (brevets US3742864A, US3971324A, US4655144) : chaque vantail se déboîte d'abord vers l'extérieur
## (t de 0 à T_DEBOITE), puis coulisse le long de la caisse sur sa glissière ; un levier de commande à ressort porte un
## galet ; en gare, la came (fer sous le galet, le long du quai et autour de la poulie) le soulève : le levier tourne de
## PORTE_A et, par un câble sous gaine, le boîtier de commande du toit ouvre les deux vantaux et lève le verrou. Hors de
## la came, le ressort referme et verrouille.
##
## Garde-corps (US7984678B2, US8590458, CA2065528, CA2743213) : même levier à galet ; en gare une rampe, dessous, le
## soulève et relève le garde-corps (fin de la décélération) ; sièges à bulle : une rampe dessus le rabaisse au début du
## lanceur de sortie (bulle et garde-corps liés, même consigne) ; entre les deux, le garde-corps tient relevé seul.
## Sièges sans bulle : rampe de relevage seulement, les passagers baissent le garde-corps (comportement du jeu
## inchangé). Pinces fixes : rien en gare.
##
## Les leviers des télécabines et des télésièges débrayables sont AU MILIEU DE LA SUSPENTE, entre la pince et le toit de
## la cabine ou la poutre de tête du siège (retour d'utilisateur, 17/12/2026) : ils balancent avec elle, les cames de
## gare sont à leur hauteur. Ceux de la 3S restent sur le chariot. ESTIMÉ : longueurs, angles, place des leviers, transmission par câble sous
## gaine (ordres de grandeur du plan, § 2).

## --- portes ---
const T_DEBOITE: float = 0.2
## Levier : articulation (repère du véhicule, sur la pince), longueur, course (rad, symétrique autour de l'horizontale).
const PORTE_PIVOT: Vector3 = Vector3(0.42, -0.14, 0.17)
const PORTE_L: float = 0.26
const PORTE_A: float = 0.40
const R_GALET: float = 0.05
## Rayon du fer de la came et de la rampe (tube).
const R_FER: float = 0.02

## --- garde-corps ---
## Levier : articulation (repère du véhicule, sur la pince), longueur, course (rad, symétrique autour de
## l'horizontale : relevé en haut).
const GC_PIVOT: Vector3 = Vector3(0.42, -0.14, 0.17)
const GC_L: float = 0.26
const GC_A: float = 0.60


static func deboite(t: float) -> float:
	return smoothstep(0.0, T_DEBOITE, clampf(t, 0.0, 1.0))


static func coulisse(t: float) -> float:
	return smoothstep(T_DEBOITE, 1.0, clampf(t, 0.0, 1.0))


## Pose d'un vantail : `p0` fermé, `d` (x, y : déboîtement ; z : coulissement).
static func poser_vantail(n: Node3D, p0: Vector3, d: Vector3, t: float) -> void:
	var a: float = deboite(t)
	n.position = p0 + Vector3(d.x * a, d.y * a, d.z * coulisse(t))


## Angle du levier des portes (symétrique autour de l'horizontale ; il monte en ouvrant).
static func angle_portes(t: float) -> float:
	return PORTE_A * (clampf(t, 0.0, 1.0) - 0.5)


## Centre du galet du levier de portes (repère du véhicule) pour une ouverture t.
static func galet_portes(cmd: Dictionary, t: float) -> Vector3:
	var e: Array = cmd["portes"]
	# (télécabine œuf : levier debout sur le toit, e[3] = angle de repos ; la came pousse sa tête vers le dehors de la caisse)
	var a: float = angle_portes(t) if e.size() < 4 else float(e[3]) + float(e[2]) * clampf(t, 0.0, 1.0)
	return (e[0] as Vector3) + Vector3(cos(a), sin(a), 0.0) * float(e[1])


## Angle du levier du garde-corps pour une consigne gc (1 baissé, 0 relevé).
static func angle_gc(gc: float) -> float:
	return GC_A * (0.5 - clampf(gc, 0.0, 1.0))


## Centre du galet du levier du garde-corps (repère du véhicule) pour une consigne gc.
static func galet_gc(cmd: Dictionary, gc: float) -> Vector3:
	var e: Array = cmd["gc"]
	var a: float = angle_gc(gc)
	return (e[0] as Vector3) + Vector3(cos(a), sin(a), 0.0) * float(e[1])


## Levier de commande (portes ou garde-corps) et son galet, sur la pince ou le chariot (`pince` : nœud qui ne balance
## pas : le galet garde sa place sur la came quel que soit le balancement de la cabine ou du siège ; la commande
## passe l'articulation de la suspente par un câble sous gaine, ESTIMÉ). `p` : axe du levier (repère du véhicule, axe
## le long du câble). Ajoute le levier à `mobiles`.
static func _levier(pince: Node3D, nom: String, p: Vector3, l: float, cmd: String, mobiles: Array,
		ancre: Vector3 = Vector3.INF) -> void:
	var m: String = "acier_noir"
	# console boulonnée à la chape de la suspente (dehors du rail des galets de roulement), ou collier sur la suspente
	# (`ancre` : axe de la suspente à la hauteur du levier), axe du levier
	var a: Vector3 = Vector3(p.x - 0.14, p.y + 0.15, p.z * 0.3) if not ancre.is_finite() else ancre
	RemonteeKit.poutre(pince, a, p + Vector3(-0.04, 0, 0), 0.05, 0.04, m, Vector3.UP)
	RemonteeKit.cylindre(pince, 0.016, 0.016, 0.09, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p), "acier", 8)
	var lev: Node3D = Node3D.new()
	lev.name = nom
	lev.position = p
	lev.set_meta("cmd", cmd)
	pince.add_child(lev)
	RemonteeKit.poutre(lev, Vector3.ZERO, Vector3(l, 0, 0), 0.032, 0.026, m, Vector3.BACK)
	RemonteeKit.boite_en(lev, Vector3(0.05, 0.05, 0.03), Vector3(0.05, -0.03, 0), m)       # attache de la gaine
	RemonteeKit.cylindre(lev, R_GALET, R_GALET, 0.035, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(l, 0, 0)), "polyurethane", 12)
	mobiles.append(lev)


## Levier des portes (télécabines débrayables, 3S) et boîtier de commande du toit (ouverture, verrou). Rend la consigne
## (VehiculeRemontee.commande).
static func levier_portes(v: Node3D, pince: Node3D, p: Vector3, x_toit: float, y_toit: float, mobiles: Array,
		ancre: Vector3 = Vector3.INF) -> Dictionary:
	_levier(pince, "LevierPortes", p, PORTE_L, "portes_rz", mobiles, ancre)
	# (bas et sombre, contre la poutre d'attache : le gros coffret gris à étiquette jaune n'est sur aucune photo ; ESTIMÉ)
	RemonteeKit.boite_en(v, Vector3(0.16, 0.08, 0.26), Vector3(x_toit - 0.10, y_toit + 0.035, 0), "acier_noir")
	return {"portes": [p, PORTE_L, PORTE_A]}


## Glissières des portes d'une caisse dessinée : rail haut au-dessus des vantaux (ils y pendent par deux chariots), guide bas
## au seuil. `vantaux` : nœuds des vantaux (fermés), dans `cab` ; `forme` : profondeur sous le toit → (face du vantail,
## demi-largeur du vantail, demi-largeur de la caisse). Chaque pièce est à la face du vantail À SA HAUTEUR (la caisse est
## bombée : posées à l'aplomb du ventre, elles flottaient à 20 cm de la coque — retour d'utilisateur du 29/12/2026) et
## tenue à la caisse par des consoles.
static func glissieres(cab: Node3D, vantaux: Array, course: float, forme: Callable) -> void:
	var y_haut: float = -INF
	var y_bas: float = INF
	for vn in vantaux:
		var n: Node3D = vn
		if n.get_child_count() == 0 or not (n.get_child(0) is MeshInstance3D) or (n.get_child(0) as MeshInstance3D).mesh == null:
			return
		var mi: MeshInstance3D = n.get_child(0)
		var b2: AABB = LigneRemontee._relatif(cab, mi) * mi.mesh.get_aabb()
		y_haut = maxf(y_haut, b2.end.y)
		y_bas = minf(y_bas, b2.position.y)
	if vantaux.is_empty():
		return
	var h: Vector3 = forme.call(-y_haut)
	var bas: Vector3 = forme.call(-y_bas)
	# rail : la largeur de la caisse à cette hauteur (une caisse étroite du haut : au plus le chemin des chariots)
	var l: float = minf(course + h.y, maxf(h.z, course + 0.07))
	var xr: float = h.x + 0.05
	var yr: float = y_haut + 0.035
	RemonteeKit.boite_en(cab, Vector3(0.05, 0.04, 2.0 * l), Vector3(xr, yr, 0), "acier_noir")
	for z in [-0.72 * l, -0.24 * l, 0.24 * l, 0.72 * l]:
		RemonteeKit.boite_en(cab, Vector3(0.20, 0.025, 0.04), Vector3(xr - 0.09, yr + 0.02, z), "acier_noir")
	# seuil : tôle fixée sous la caisse, à la largeur de sa face, du plancher au vantail ouvert
	RemonteeKit.boite_en(cab, Vector3(0.22, 0.025, 2.0 * (bas.z - 0.02)), Vector3(bas.x - 0.03, y_bas - 0.014, 0), "acier_noir")
	# chariots des vantaux (pendus au rail haut ; ils suivent le vantail, qui s'écarte de 6 cm en s'ouvrant)
	for k in range(vantaux.size()):
		var n2: Node3D = vantaux[k]
		var sz: float = -1.0 if k == 0 else 1.0
		# (deux galets sur une même platine ; caisse large du haut : un second chariot au bord du vantail)
		for z2 in [0.045] + ([l - course - 0.05] if l - course > 0.20 else []):
			RemonteeKit.boite_en(n2, Vector3(0.09, 0.07, 0.08), Vector3(h.x + 0.025, y_haut + 0.01, sz * z2) - n2.position, "acier")


## Levier du garde-corps (sièges débrayables) et renvoi de la poutre de tête. Rend la consigne.
static func levier_gc(v: Node3D, pince: Node3D, y_tete: float, mobiles: Array, p: Vector3 = GC_PIVOT,
		ancre: Vector3 = Vector3.INF) -> Dictionary:
	_levier(pince, "LevierGardeCorps", p, GC_L, "gc_rz", mobiles, ancre)
	RemonteeKit.boite_en(v, Vector3(0.10, 0.08, 0.08), Vector3(0.14, y_tete + 0.02, 0.10), "peinture_gris")
	return {"gc": [p, GC_L, GC_A]}


# --- en gare -------------------------------------------------------------------------------------------------------

## Point du repère du véhicule `g`, véhicule à l'abscisse x de la zone de gare (pince sur le câble : même pose que
## LigneRemontee._placer en gare, balancement nul).
static func _monde(l: LigneRemontee, s0: float, x: float, g: Vector3) -> Vector3:
	var s: float = s0 + x
	var av: Vector3 = (l.point(s + 1.5)[0] as Vector3) - (l.point(s - 1.5)[0] as Vector3)
	av.y = 0.0
	av = av.normalized() if av.length() > 1e-4 else Vector3.FORWARD
	# (x du véhicule : comme la base de LigneRemontee._placer, perpendiculaire à la corde, en miroir sur les lignes « Gauche »)
	var ax: Vector3 = av.cross(Vector3.UP) * (1.0 if l.sens_droite else -1.0)
	return (l.point(s)[0] as Vector3) + ax * g.x + Vector3(0, g.y, 0) - av * g.z


## Fer de came : centres du tube, au contact du galet (décalé de R_GALET + R_FER du centre du galet, du côté opposé
## au mouvement « hors repos » du galet : la came pousse en ouvrant / relevant, retient en refermant / rabattant).
## `galet` : Callable(x) → centre du galet (repère de la ligne) ; `loin` : Callable(x) → le même, consigne poussée.
static func _fer(l: LigneRemontee, s0: float, xs: Array, galet: Callable, loin: Callable) -> Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var dh: PackedVector3Array = PackedVector3Array()
	var n_prec: Vector3 = Vector3.UP
	for x in xs:
		var c: Vector3 = galet.call(x)
		var d: Vector3 = (galet.call(x + 0.05) as Vector3) - (galet.call(x - 0.05) as Vector3)
		var tg: Vector3 = d.normalized() if d.length() > 1e-5 else Vector3.FORWARD
		var a: Vector3 = (loin.call(x) as Vector3) - c          # sens du mouvement « hors repos »
		a -= tg * a.dot(tg)
		var n: Vector3 = (-a).normalized() if a.length() > 1e-4 else n_prec
		n_prec = n
		pts.append(c + n * (R_GALET + R_FER))
		dh.append(l._dehors(s0 + float(x)))
	# bouts écartés du galet de 2 cm (ils le cueillent sans choc)
	for k in [0, pts.size() - 1]:
		var e: Vector3 = (pts[k] - (galet.call(xs[k]) as Vector3)).normalized()
		pts[k] += e * 0.02
	return [pts, dh]


## Abscisses d'échantillonnage : fines dans les transitions, larges ailleurs.
static func _abscisses(a: float, b: float, fines: Array) -> Array:
	var xs: Array = []
	var x: float = a
	while x < b:
		xs.append(x)
		var pas: float = 0.6
		for f in fines:
			if x > float(f[0]) - 0.3 and x < float(f[1]) + 0.3:
				pas = 0.15
		x += pas
	xs.append(b)
	return xs


## Fers des cames des portes et des rampes des garde-corps : [[aval, centres, dehors], …] (repère de la ligne). La
## géométrie vient du premier véhicule (tous identiques sur une ligne).
static func fers(l: LigneRemontee) -> Array:
	var out: Array = []
	if l._vehicules.is_empty():
		return out
	var v: VehiculeRemontee = l._vehicules[0][0]
	var cmd: Dictionary = v.commande
	if cmd.is_empty():
		return out
	var lf: float = l.l_frein()
	for aval in [true, false]:
		var s0: float = l.s_gare(aval, 0.0)
		var lz: float = l.longueur_zone(aval)
		if cmd.has("portes"):
			# (mêmes consignes que LigneRemontee._placer ; bouts : 0,4 m de fer pour cueillir le galet)
			var f_p: Callable = func(x: float) -> float: return clampf((minf(x, lz - x) - lf) / 2.0, 0.0, 1.0)
			var g_p: Callable = func(x: float) -> Vector3: return _monde(l, s0, x, galet_portes(cmd, f_p.call(x)))
			var o_p: Callable = func(x: float) -> Vector3: return _monde(l, s0, x, galet_portes(cmd, minf(f_p.call(x) + 0.1, 1.0)))
			var xs: Array = _abscisses(lf - 0.4, lz - lf + 0.4, [[lf, lf + 2.0], [lz - lf - 2.0, lz - lf]])
			out.append([aval] + _fer(l, s0, xs, g_p, o_p) + [true])       # (true : portes — dessiné en deux rampes)
		if cmd.has("gc"):
			var xh: float = lf - 2.0
			var xb: float = lz - lf
			var f_g: Callable = func(x: float) -> float: return 1.0 - clampf((x - xh) / 2.0, 0.0, 1.0) * clampf((xb - x) / 2.0, 0.0, 1.0)
			var g_g: Callable = func(x: float) -> Vector3: return _monde(l, s0, x, galet_gc(cmd, f_g.call(x)))
			# relevage : rampe dessous, qui pousse le galet vers le haut ; sièges à bulle, rabattement au début du
			# lanceur de sortie : rampe dessus, qui le pousse vers le bas (entre les deux, le garde-corps reste relevé
			# de lui-même, sans rampe)
			var o_h: Callable = func(x: float) -> Vector3: return _monde(l, s0, x, galet_gc(cmd, maxf(f_g.call(x) - 0.1, 0.0)))
			out.append([aval] + _fer(l, s0, _abscisses(xh - 0.4, xh + 2.3, [[xh, xh + 2.0]]), g_g, o_h))
			if v._bulle != null:
				var o_b: Callable = func(x: float) -> Vector3: return _monde(l, s0, x, galet_gc(cmd, minf(f_g.call(x) + 0.1, 1.0)))
				out.append([aval] + _fer(l, s0, _abscisses(xb - 2.3, xb + 0.4, [[xb - 2.0, xb]]), g_g, o_b))
	return out


## Cames et rampes dessinées dans les deux gares (après le peuplement de la ligne).
static func rails(l: LigneRemontee) -> void:
	if LigneRemontee.GareTcdModerne.ligne(l):
		LigneRemontee.GareTcdModerne.rampes(l)      # (deux paires de rampes, levier à deux positions)
		return
	var fs: Array = fers(l)
	if fs.is_empty():
		return
	for aval in [true, false]:
		var nd: Node3D = Node3D.new()
		nd.name = "Commandes" + ("Aval" if aval else "Amont")
		l._enfant(nd)
		var y_toit: float = l.terrain(0.0 if aval else l.longueur_h()) + l.H_CABLE_GARE + LigneRemontee.Y_CAPOT
		for f in fs:
			if bool(f[0]) != aval:
				continue
			if (f as Array).size() > 3:
				_poser_rampes_portes(nd, f[1], y_toit)
			else:
				_poser_fer(nd, f[1], f[2], y_toit)
		MeshMerge.merge(nd, [], "Commandes")


## Portes : pas de fer continu d'un bout à l'autre de la gare, mais DEUX rampes courtes sous le carénage — une qui ouvre à
## l'arrivée, une qui referme avant le lanceur (retour d'utilisateur du 23/12/2026, photos d'une gare de télécabine de
## 10 places : « le système d'ouverture comme sur mes photos, pas une barre continue »). Entre les deux, le levier de la
## cabine tient sa position seul. Chaque rampe : une lame de 2,9 m le long du passage du galet (le début et la fin du
## fer de came, mêmes points), pendue par deux bras articulés à une traverse fixée au carénage par deux potences, un
## vérin à ressort en diagonale (la lame s'efface si un levier force). Cotes ESTIMÉES d'après les photos.
const L_RAMPE_PORTES: float = 2.9


static func _poser_rampes_portes(nd: Node3D, pts: PackedVector3Array, y_toit: float) -> void:
	if pts.size() < 4:
		return
	for bout in [false, true]:
		var lame: PackedVector3Array = PackedVector3Array()
		var cumul: float = 0.0
		var n: int = pts.size()
		for k in range(n):
			var q: Vector3 = pts[n - 1 - k] if bout else pts[k]
			if k > 0:
				cumul += q.distance_to(lame[lame.size() - 1])
			lame.append(q)
			if cumul >= L_RAMPE_PORTES:
				break
		if lame.size() < 2:
			continue
		RemonteeKit.tube(nd, lame, R_FER, "acier", 6)
		var a: Vector3 = lame[0]
		var b: Vector3 = lame[lame.size() - 1]
		var tg: Vector3 = (b - a).normalized()
		# (articulations au quart et aux trois quarts de la lame, bras couchés vers l'entrée de la rampe)
		var haut: Array = []
		for fr in [0.25, 0.75]:
			var h: Vector3 = a.lerp(b, fr)
			var best: float = INF
			for q2 in lame:
				if q2.distance_to(a.lerp(b, fr)) < best:
					best = q2.distance_to(a.lerp(b, fr))
					h = q2
			var piv: Vector3 = h + Vector3(0, 0.34, 0) - tg * 0.30
			RemonteeKit.barre(nd, h, piv, 0.016, "blanc_plaque", 6)
			RemonteeKit.barre(nd, h + Vector3(0, -0.03, 0), h + Vector3(0, 0.05, 0), 0.03, "galva_pylone", 6)
			RemonteeKit.barre(nd, piv, Vector3(piv.x, y_toit, piv.z), 0.022, "galva_pylone", 6)
			RemonteeKit.boite_en(nd, Vector3(0.16, 0.02, 0.16), Vector3(piv.x, y_toit - 0.01, piv.z), "galva_pylone")
			haut.append(piv)
		RemonteeKit.barre(nd, haut[0], haut[1], 0.02, "galva_pylone", 6)
		# vérin à ressort : de la traverse à la lame, en diagonale
		var pied: Vector3 = a.lerp(b, 0.55)
		RemonteeKit.barre(nd, (haut[0] as Vector3).lerp(haut[1], 0.15), pied + Vector3(0, 0.03, 0), 0.011, "acier", 6)
		RemonteeKit.barre(nd, (haut[0] as Vector3).lerp(haut[1], 0.15), ((haut[0] as Vector3).lerp(haut[1], 0.15)).lerp(pied + Vector3(0, 0.03, 0), 0.55), 0.02, "blanc_plaque", 6)


## Un fer de came (tube) et ses suspentes jusqu'au carénage : bras horizontal vers le dehors, puis montant (hors du
## passage des véhicules, de la pince et du guide de gare).
static func _poser_fer(nd: Node3D, pts: PackedVector3Array, dh: PackedVector3Array, y_toit: float) -> void:
	if pts.size() < 2:
		return
	var p2: PackedVector3Array = pts
	RemonteeKit.tube(nd, p2, R_FER, "acier", 6)
	var cumul: float = 0.0
	var dernier: float = -10.0
	for k in range(p2.size()):
		if k > 0:
			cumul += p2[k].distance_to(p2[k - 1])
		if cumul - dernier < 3.0 and k != p2.size() - 1:
			continue
		dernier = cumul
		var q: Vector3 = p2[k]
		var bout: Vector3 = q + dh[k] * 0.38
		RemonteeKit.barre(nd, q, bout, 0.014, "galva_pylone", 6)
		RemonteeKit.barre(nd, bout, Vector3(bout.x, y_toit, bout.z), 0.016, "galva_pylone", 6)
