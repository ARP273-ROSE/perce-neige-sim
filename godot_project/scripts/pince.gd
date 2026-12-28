class_name PinceCable
extends RefCounted
## Pinces de câble : cinématique et dessin (chantier « mécanismes réels », étapes 1 et 2).
##
## Repère de la pince (celui de VehiculeRemontee) : câble à l'origine le long de z, corps du côté x+, y en haut.
##
## Pince débrayable (toutes les lignes débrayables, dessin d'après les pinces à levier et galet de came des
## grands constructeurs) : UNE pièce articulée en bas du corps porte le mors mobile côté câble et, de
## l'autre côté, le bras qui remonte jusqu'au galet de came. En gare, le rail d'ouverture appuie sur le galet : la
## pièce tourne de ANGLE_MAX autour de l'articulation, le mors mobile se soulève du câble (OUVERTURE_MORS au droit
## du câble) et les deux ressorts, entre une coupelle portée par le bras et une coupelle fixe sur le corps, se
## compriment le long de leur axe. Ordres de grandeur (plan du chantier, § 2 ; ESTIMÉS) : course du galet 50 à 150 mm,
## ouverture du mors 10 à 15 mm, compression des ressorts 15 à 25 %.
## Le rail est dessiné depuis galet() : le galet reste au contact du rail sur toute sa longueur, par construction.
## La consigne t (0 serrée, 1 ouverte) vient de LigneRemontee.ouverture_pince (et du noyau C++, même formule) ;
## elle ne dépend que de la place du véhicule dans la gare : même pose quels que soient la vitesse, la charge, un
## freinage normal ou un arrêt d'urgence.
##
## Pince fixe : deux demi-coquilles boulonnées autour du câble, jamais ouvertes (aucune commande en gare).

## Articulation de la pièce mobile (en bas du corps, au niveau du câble).
const ARTICULATION: Vector2 = Vector2(0.10, 0.0)
## Centre du galet de came, pince fermée (0,43 m le long du bras depuis l'articulation).
const ROUE: Vector2 = Vector2(0.2930, 0.3144)
const R_ROUE: float = 0.07
## Rotation de la pièce mobile, pince grande ouverte : 0,15 rad (8,6°) → mors soulevé de 15 mm au droit du câble
## (0,10 m de l'articulation), galet descendu de 65 mm (0,43 m). ESTIMÉ (ordres de grandeur du § 2 du plan).
const ANGLE_MAX: float = 0.15
## Bras : direction depuis l'articulation et coupelle haute des ressorts, à 0,40 m le long du bras.
const DIR_BRAS: Vector2 = Vector2(0.6815, 0.7316)
const L_COUPELLE: float = 0.40
## Coupelle basse (fixe, sur le corps) : l'axe des ressorts fait ~35° avec le bras, du côté où la coupelle haute
## descend quand la pince s'ouvre → 34 mm de compression à l'ouverture (17 %). Longueur pince fermée L_RESSORT.
const L_RESSORT: float = 0.20
const R_RESSORT: float = 0.055
const Z_RESSORTS: float = 0.125


static func _tourne(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))


## Rotation de la pièce mobile (rad, sens horaire vu de z+) pour une consigne t ; `g` : gabarit de la famille (geo), {} :
## celui du moteur.
static func angle(t: float, g: Dictionary = {}) -> float:
	return float(g.get("angle_max", ANGLE_MAX)) * clampf(t, 0.0, 1.0)


## Point `q` du levier (repère de la pince, pince fermée) pour une consigne t, d'après le gabarit `g` (pivot de la famille).
static func sur_levier(q: Vector2, t: float, g: Dictionary) -> Vector2:
	var pv: Vector2 = _v2(g["pivot"])
	return pv + _tourne(q - pv, -angle(t, g))


static func _v2(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## Centre du galet de came pour une consigne t (repère de la pince).
static func galet(t: float, g: Dictionary = {}) -> Vector2:
	if g.has("pivot"):
		return sur_levier(_v2(g["roue"]), t, g)
	return ARTICULATION + _tourne(ROUE, -angle(t))


## Coupelle haute (sur le bras) pour une consigne t.
static func coupelle(t: float, g: Dictionary = {}) -> Vector2:
	if g.has("coupelle"):
		return sur_levier(_v2(g["coupelle"]), t, g)
	return ARTICULATION + _tourne(DIR_BRAS * L_COUPELLE, -angle(t))


## Coupelle basse (fixe) : sur l'axe à ~35° du bras, à L_RESSORT de la coupelle haute pince fermée.
static func pied(g: Dictionary = {}) -> Vector2:
	if g.has("pied"):
		return _v2(g["pied"])
	var tg: Vector2 = Vector2(DIR_BRAS.y, -DIR_BRAS.x)            # sens où la coupelle haute descend
	var u: Vector2 = (DIR_BRAS * cos(0.61) - tg * sin(0.61)).normalized()
	return coupelle(0.0) - u * L_RESSORT


## Longueur des ressorts entre leurs coupelles (paquet à tige : longueur de repos moins la course de la tige).
static func longueur_ressort(t: float, g: Dictionary = {}) -> float:
	if g.has("tige"):
		return float(g["l_ressort"]) - course_tige(t, g)
	return (coupelle(t, g) - pied(g)).length()


## Course de la tige d'un paquet de ressorts logé dans le corps (pince b) : déplacement de son attache sur le levier, le
## long de la tige (positif : le paquet se comprime).
static func course_tige(t: float, g: Dictionary) -> float:
	if g.has("course_mors"):
		return ouverture_mors(t, g)          # (mors au bout de la tige du ressort : même course)
	var at: Vector2 = _v2(g["tige"]["attache"])
	return -(sur_levier(at, t, g) - at).dot(_v2(g["tige"]["axe"]))


## Écart du mors mobile au droit du câble (m) : soulèvement (dessin du moteur), déplacement du mors (gabarit `g`).
static func ouverture_mors(t: float, g: Dictionary = {}) -> float:
	if g.has("course_mors"):
		# (pince_d : tige à collier dans le barillet, tirée par le bras court du levier ; l'encoche de la tige laisse du jeu
		# à la rotule, la course du mors est plus courte que la sienne)
		return float(g["course_mors"]) * clampf(t, 0.0, 1.0)
	if g.has("mors"):
		return (sur_levier(_v2(g["mors"]), t, g) - _v2(g["mors"])).length()
	return ARTICULATION.x * sin(angle(t))


## Pose d'un ressort (nœud à la coupelle basse, ressort dessiné le long de son y local sur L_RESSORT) : son axe
## vise la coupelle haute, sa longueur suit l'écart des coupelles. Gabarit pris sur le nœud (meta « geo ») s'il y est ;
## tige d'un paquet logé dans le corps : elle coulisse le long de son axe.
static func poser_ressort(r: Node3D, t: float) -> void:
	var g: Dictionary = r.get_meta("geo", {})
	if g.has("tige"):
		var at: Vector2 = _v2(g["tige"]["attache"])
		var d: Vector2 = -_v2(g["tige"]["axe"]) * course_tige(t, g)
		r.position = Vector3(at.x + d.x, at.y + d.y, r.position.z)
		return
	var v: Vector2 = coupelle(t, g) - pied(g)
	var l: float = v.length()
	var y: Vector2 = v / l
	var l0: float = float(g.get("l_ressort", L_RESSORT))
	r.basis = Basis(Vector3(y.y, -y.x, 0), Vector3(y.x, y.y, 0) * (l / l0), Vector3.BACK)


## Physique du ressort : effort au mors = effort des ressorts × rapport de levier (distance du pivot à l'axe des ressorts
## / distance du pivot au mors) ; pince fermée, ressorts écrasés de PRECHARGE × leur longueur (précharge réglée par
## écrou — US4297951 ; serrage contrôlé à la sortie de gare par une rampe instrumentée — EP0582528A1). Serrage visé
## ESTIMÉ : tenue au glissement d'au moins 3 fois l'effort le long du câble (règle américaine citée par US4441430) pour
## une cabine de 10 places chargée (1 900 kg) sur 100 % de pente en arrêt d'urgence, frottement 0,25 sur deux mors.
## Raideur déduite pour SERRAGE_N pince fermée.
const SERRAGE_N: float = 100000.0
const PRECHARGE: float = 0.25


## Rapport de levier ressorts → mors (gabarit `g` ; dessin du moteur : bras de la coupelle / bras du mors).
static func rapport_levier(g: Dictionary = {}) -> float:
	if g.has("course_mors"):
		return 1.0                           # (ressort dans l'axe du mors)
	var pv: Vector2 = _v2(g["pivot"]) if g.has("pivot") else ARTICULATION
	var mors: Vector2 = _v2(g["mors"]) if g.has("mors") else Vector2.ZERO
	var d_r: float
	if g.has("tige"):
		var at: Vector2 = _v2(g["tige"]["attache"]) - pv
		var ax: Vector2 = _v2(g["tige"]["axe"])
		d_r = absf(at.x * ax.y - at.y * ax.x)
	else:
		var a: Vector2 = pied(g) - pv
		var u: Vector2 = (coupelle(0.0, g) - pied(g)).normalized()
		d_r = absf(a.x * u.y - a.y * u.x)
	return d_r / maxf((mors - pv).length(), 0.01)


## Raideur totale des ressorts (N/m) qui donne SERRAGE_N au mors pince fermée.
static func raideur(g: Dictionary = {}) -> float:
	return SERRAGE_N / rapport_levier(g) / (PRECHARGE * longueur_ressort(0.0, g))


## Effort des ressorts (N) pour une consigne t : raideur × écrasement (précharge + course d'ouverture).
static func effort_ressorts(t: float, g: Dictionary = {}) -> float:
	var l0: float = longueur_ressort(0.0, g)
	return raideur(g) * (PRECHARGE * l0 + l0 - longueur_ressort(t, g))


## Gabarit de la famille (extras « geo » du nœud corps de la pince du modèle privé) ; {} : pince du dépôt ou dessin du
## moteur (gabarit du moteur, constantes ci-dessus).
static var _geo: Dictionary = {}


static func geo(constructeur: String) -> Dictionary:
	var nom: String = nom_glb(constructeur)
	_mod_verrou.lock()
	var deja: Variant = _geo.get(nom)
	_mod_verrou.unlock()
	if deja != null:
		return deja
	var g: Dictionary = {}
	if Modeles3D.existe(nom):
		var pc: Dictionary = Modeles3D.pieces(nom)
		if pc.has("corps") and (pc["corps"][2] as Dictionary).has("geo"):
			var j: Variant = JSON.parse_string(String(pc["corps"][2]["geo"]))
			if j is Dictionary:
				g = j
	_mod_verrou.lock()
	_geo[nom] = g
	_mod_verrou.unlock()
	return g


## Attache de la suspente (gabarit « suspente », repère de la pince) : pince_c, sous le bras horizontal du corps au bout
## duquel tourne le galet blanc qui redresse le véhicule à l'entrée en gare (retour d'essai du 19/12/2026 ; avant, sous
## le corps au droit du câble) ; Vector3.INF sans gabarit (dessin du moteur : VehiculeRemontee.A108_PIVOT).
## L'axe du bras est remonté au MILIEU de la pièce de la pince qui le reçoit, à sa verticale (retour d'utilisateur du
## 22/12/2026, Lognan : « le trou du haut du bras est sous la pièce horizontale de la pince, il doit être dedans » ;
## pince_c : gabarit à y = 0,010, pièce de 0,005 à 0,067 → axe à 0,036, 26 mm plus haut ; banc_pinces, BRAS). Sans
## pièce à la verticale (pince_d des œufs : douille dans le prolongement de la poutre), le gabarit.
static var _attaches: Dictionary = {}


static func attache_suspente(constructeur: String) -> Vector3:
	var g: Dictionary = geo(constructeur)
	if not g.has("suspente"):
		return Vector3.INF
	var nom: String = nom_glb(constructeur)
	_mod_verrou.lock()
	var deja: Variant = _attaches.get(nom)
	_mod_verrou.unlock()
	if deja != null:
		return deja
	var t: Vector3 = Vector3(float(g["suspente"][0]), float(g["suspente"][1]), 0)
	var corps: Mesh = Modeles3D.maillages(nom).get("corps") if Modeles3D.existe(nom) else null
	if corps != null:
		var y: float = milieu_logement(corps, t)
		if not is_nan(y):
			t.y = y
	_mod_verrou.lock()
	_attaches[nom] = t
	_mod_verrou.unlock()
	return t


## Milieu (y) de la pièce de `m` traversée par la verticale de `p` (plan z = p.z) qui contient p.y ou en est la plus
## proche (à moins de 5 cm) ; NAN sinon. Traversées : intersections de la verticale avec les triangles, prises deux à deux.
static func milieu_logement(m: Mesh, p: Vector3) -> float:
	var ys: Array = []
	for k in range(m.get_surface_count()):
		var ar: Array = m.surface_get_arrays(k)
		var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V.size()))
		for t in range(0, I.size() - 2, 3):
			var a: Vector3 = V[I[t]]
			var b: Vector3 = V[I[t + 1]]
			var c: Vector3 = V[I[t + 2]]
			var d1: float = (b.x - a.x) * (p.z - a.z) - (b.z - a.z) * (p.x - a.x)
			var d2: float = (c.x - b.x) * (p.z - b.z) - (c.z - b.z) * (p.x - b.x)
			var d3: float = (a.x - c.x) * (p.z - c.z) - (a.z - c.z) * (p.x - c.x)
			var s: float = d1 + d2 + d3
			if absf(s) > 1e-12 and ((d1 >= 0.0 and d2 >= 0.0 and d3 >= 0.0) or (d1 <= 0.0 and d2 <= 0.0 and d3 <= 0.0)):
				ys.append((d2 * a.y + d3 * b.y + d1 * c.y) / s)
	ys.sort()
	var res: float = NAN
	var meilleur: float = 0.05
	var i: int = 0
	while i + 1 < ys.size():
		var lo: float = ys[i]
		var hi: float = ys[i + 1]
		var d: float = 0.0 if p.y >= lo and p.y <= hi else minf(absf(p.y - lo), absf(p.y - hi))
		if hi - lo > 0.004 and d <= meilleur:
			meilleur = d
			res = (lo + hi) * 0.5
		i += 2
	return res


## Ligne à télécabines œuf du kit complet (mêmes critères que LigneRemontee, à la création des véhicules).
static func ligne_oeuf(l: LigneRemontee) -> bool:
	if not (String(l.name) in VehiculeRemontee.OEUF_LIGNES or (l.famille == "cabine_ancienne"
			and l.constructeur.to_lower().contains("poma") and l.annee > 0 and l.annee < 1980 and l.places_tc() <= 4)):
		return false
	return Modeles3D.existe("pince_d") and Modeles3D.existe("telecabine_oeuf") and Modeles3D.maillages("telecabine_oeuf").has("structure")


## Gabarit des pinces d'une ligne (famille de ses véhicules).
static func geo_ligne(l: LigneRemontee) -> Dictionary:
	if ligne_oeuf(l):
		return geo("oeuf")
	return geo(String(VehiculeRemontee.DESCRIPTIONS.get(l.famille, ["", 6, "doppelmayr"])[2]))


## Pièces de la pince à levier du modèle acheté (hors dépôt, Cimes-modeles : pince_levier.glb, tirée d'une cabine
## achetée), chacune dans son repère canonique (m12_pince_levier.py) : ressort (base à l'origine, axe +y, longueur
## MOD_L_RESSORT, rayon MOD_R_RESSORT), galets (centre à l'origine, axe x), levier (articulation à l'origine, galet de
## came en MOD_GALET). Posées sur le gabarit de la pince du moteur (rail, pneus, guides de gare inchangés), à l'échelle.
## Sans le modèle : le dessin du moteur.
const MODELE_LEVIER: String = "pince_levier"
const MOD_L_RESSORT: float = 0.3284
const MOD_R_RESSORT: float = 0.0746
const MOD_R_ROULEMENT: float = 0.1027
const MOD_GALET: Vector2 = Vector2(0.3709, 0.3694)
static var _mod: Dictionary = {}
static var _mod_verrou: Mutex = Mutex.new()


## Maillages habillés du modèle (ressorts à la couleur `rc`) ; {} sans le modèle.
static func pieces_levier(rc: String) -> Dictionary:
	if not Modeles3D.existe(MODELE_LEVIER):
		return {}
	_mod_verrou.lock()
	var deja: Dictionary = _mod.get(rc, {})
	_mod_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var src: Dictionary = Modeles3D.maillages(MODELE_LEVIER)
	for k in src:
		res[k] = Modeles3D.habiller(src[k], func(n: String) -> Material: return RemonteeKit.mat(rc if n == "ressort" else n))
	_mod_verrou.lock()
	if not _mod.has(rc):
		_mod[rc] = res
	res = _mod[rc]
	_mod_verrou.unlock()
	return res


## Pinces à pièces séparées du dépôt (moteur/modeles/{complet,leger}/pince_a|b|c|fixe.glb, outils/pinces_pieces.py,
## modélisation originale) : corps (détail de près) et corps_loin (silhouette, toujours dessinée), levier (origine à
## l'articulation), galet_came, ressort (base au pied, axe +y, longueur L_RESSORT), galet_roulement (axe x), au gabarit
## exact de cette cinématique. Famille par constructeur (formes ESTIMÉES) ; sans le fichier : le dessin du moteur.
const PORTEE_DETAIL: float = 60.0
static var _glb: Dictionary = {}


## UNE seule pince débrayable pour toutes les lignes (consigne du 17/12/2026 : un modèle fidèle et complet plutôt que des
## variantes par constructeur) : pince_c, tirée de la télécabine Diamond (.blend, échelle 1, pièces nommées : levier,
## galet de came, deux ressorts sur leurs axes, galets de roulement ; suspente attachée au bras du galet blanc). pince_a et
## pince_b restent dans les dossiers, hors du choix.
static func nom_glb(constructeur: String) -> String:
	# (télécabine œuf : la pince de son kit, à deux barillets et six galets, pince_d ; VehiculeRemontee.cle_pince)
	return "pince_fixe" if constructeur == "fixe" else ("pince_d" if constructeur == "oeuf" else "pince_c")


## {pièce : maillage habillé} (ressorts à la couleur `rc`) ; {} sans le fichier.
static func pieces_glb(nom: String, rc: String) -> Dictionary:
	if not Modeles3D.existe(nom):
		return {}
	var cle: String = nom + "|" + rc
	_mod_verrou.lock()
	var deja: Dictionary = _glb.get(cle, {})
	_mod_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var src: Dictionary = Modeles3D.pieces(nom)
	for k in src:
		if src[k][0] != null:
			res[k] = Modeles3D.habiller(src[k][0], func(n: String) -> Material: return RemonteeKit.mat(rc if n == "ressort" else n))
	_mod_verrou.lock()
	if not _glb.has(cle):
		_glb[cle] = res
	res = _glb[cle]
	_mod_verrou.unlock()
	return res


## Corps de près, silhouette au-delà de PORTEE_DETAIL seulement (elle était dessinée aussi de près, par-dessus le
## détail : doublon visible, retiré le 17/12/2026).
static func _corps_glb(p: Node3D, g: Dictionary) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = g["corps"]
	mi.visibility_range_end = PORTEE_DETAIL
	p.add_child(mi)
	if g.has("corps_loin"):
		var ml: MeshInstance3D = MeshInstance3D.new()
		ml.mesh = g["corps_loin"]
		ml.visibility_range_begin = PORTEE_DETAIL
		p.add_child(ml)


## Pince débrayable du modèle privé (gabarit « geo » de la famille : pièces à leurs vraies cotes, pivot, galets) : corps,
## levier portant le mors mobile et le galet de came, ressorts (ou tige du paquet logé dans le corps), galets de
## roulement. Rien du dessin du moteur par-dessus. Rend [pièce mobile, ressorts, galets de roulement, autres pièces mobiles].
static func _debrayable_reel(p: Node3D, g: Dictionary, geo_f: Dictionary) -> Array:
	_corps_glb(p, g)
	var pv: Vector2 = _v2(geo_f["pivot"])
	var ro: Vector2 = _v2(geo_f["roue"]) - pv
	var ressorts: Array = []
	var leviers: Array = []
	# (pince_d : deux leviers indépendants, chacun son mors, gabarit « z_leviers » ; les autres : un seul, au milieu)
	for z in geo_f.get("z_leviers", [0.0]):
		var mk: Node3D = Node3D.new()
		mk.name = "MachoireMobile" if leviers.is_empty() else "MachoireMobile2"
		mk.position = Vector3(pv.x, pv.y, float(z))
		mk.set_meta("geo", geo_f)
		p.add_child(mk)
		_piece(mk, g["levier"], Transform3D.IDENTITY)
		if g.has("galet_came"):
			var gc: Node3D = Node3D.new()
			gc.name = "GaletCame"
			gc.position = Vector3(ro.x, ro.y, 0)
			mk.add_child(gc)
			_piece(gc, g["galet_came"], Transform3D.IDENTITY)
		leviers.append(mk)
		if geo_f.has("tige"):
			var at: Vector2 = _v2(geo_f["tige"]["attache"])
			var r0: Node3D = Node3D.new()
			r0.position = Vector3(at.x, at.y, float(z))
			r0.set_meta("geo", geo_f)
			p.add_child(r0)
			_piece(r0, g["ressort"], Transform3D.IDENTITY)
			ressorts.append(r0)
	var mach: Node3D = leviers[0]
	var autres: Array = leviers.slice(1)
	if not geo_f.has("tige"):
		var pd: Vector2 = pied(geo_f)
		for z in geo_f["z_ressorts"]:
			var r: Node3D = Node3D.new()
			r.position = Vector3(pd.x, pd.y, float(z))
			r.set_meta("geo", geo_f)
			p.add_child(r)
			_piece(r, g["ressort"], Transform3D.IDENTITY)      # (pièce canonique : base au pied, axe +y, centrée en z)
			poser_ressort(r, 0.0)
			ressorts.append(r)
	var galets: Array = []
	# (pince des « œufs » : galets hauts bleu-gris, galet blanc du bout, boulons des flasques, barillets rouille)
	var po: Dictionary = pieces_oeuf(geo_f) if String(geo_f.get("famille", "")) == "d" else {}
	for c in geo_f["galets"]:
		var gr: Node3D = Node3D.new()
		gr.position = Vector3(float(c[0]), float(c[1]), float(c[2]))
		gr.set_meta("r", r_galet(geo_f, float(c[0])))
		p.add_child(gr)
		if not po.is_empty() and float(c[0]) > D_X_HAUT:
			_piece(gr, po["galet_haut"], Transform3D.IDENTITY)
		elif not po.is_empty() and galets.is_empty():
			_piece(gr, po["galet_blanc"], Transform3D.IDENTITY)
		else:
			_piece(gr, g["galet_roulement"], Transform3D.IDENTITY)
			if po.has("boulons"):
				_piece_pres(gr, po["boulons"])
		galets.append(gr)
	if po.has("barillets"):
		_piece_pres(p, po["barillets"])
	return [mach, ressorts, galets, autres]


# --- pince des télécabines « œuf » : habillage d'après photos (24/12/2026) -------------------------------------------
## Le modèle (pince_d) donne l'architecture et le mécanisme ; le moteur y ajoute ce que montrent des photos d'une
## pince de ce type en ligne, vue de dessous et de côté. Cotes ESTIMÉES à l'échelle du câble (49 mm) :
##  - les deux galets du bout des barillets : bandage bleu-gris, flasques et moyeu de métal clair, Ø 136 × 56 mm
##    (ils étaient deux grands disques noirs de Ø 248 mm) ; le rail extérieur des gares monte d'autant (r_galet) ;
##  - les barillets : brun rouille mat (fourreau posé sur ceux du modèle) ;
##  - les flasques rondes au bord du câble : boulonnées, six boulons traversants ; le galet du bout de la poutre :
##    bandage blanc, jante claire ;
##  - la suspente : tête en tube carré ouvert en haut, traversée par l'axe rond, tube galvanisé, deux étriers en
##    travers et un catadioptre rouge au-dessus du coude.
const D_X_HAUT: float = 0.4
const D_R_HAUT: float = 0.068
const D_L_HAUT: float = 0.056
static var _oeuf: Dictionary = {}


## Rayon du galet de roulement de la file d'abscisse `x` (gabarit `g`) : celui du gabarit, sauf les galets hauts de la
## pince des œufs.
static func r_galet(g: Dictionary, x: float) -> float:
	return D_R_HAUT if String(g.get("famille", "")) == "d" and x > D_X_HAUT else float(g["r_galet"])


## Pièces de révolution et boîtes rangées par matière, puis un seul ArrayMesh partagé (matières de RemonteeKit).
class Tour:
	var s: Dictionary = {}

	func tri(m: String, p: Array, n: Array) -> void:
		var c: Vector3 = ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0])
		if c.length_squared() < 1e-14:
			return
		if not s.has(m):
			s[m] = [[], []]
		var nm: Vector3 = (n[0] as Vector3) + (n[1] as Vector3) + (n[2] as Vector3)
		for k in ([0, 1, 2] if c.dot(nm) < 0.0 else [0, 2, 1]):
			(s[m][0] as Array).append(p[k])
			(s[m][1] as Array).append((n[k] as Vector3).normalized())

	## Révolution autour de l'axe `axe` passant par `c` : profil de points (abscisse le long de l'axe, rayon), parcouru
	## dans le sens de l'axe, la matière à gauche (un flasque fermé part de l'axe et y revient).
	func rev(m: String, c: Vector3, axe: Vector3, prof: Array, n: int = 16) -> void:
		var a: Vector3 = axe.normalized()
		var u: Vector3 = a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized()
		var w: Vector3 = a.cross(u)
		for i in range(prof.size() - 1):
			var p0: Vector2 = prof[i]
			var p1: Vector2 = prof[i + 1]
			if p0.distance_to(p1) < 1e-6:
				continue
			var nn: Vector2 = Vector2(p0.y - p1.y, p1.x - p0.x).normalized()
			for j in range(n):
				var q: Array = []
				var nq: Array = []
				for e in [[p0, j], [p1, j], [p1, j + 1], [p0, j + 1]]:
					var rad: Vector3 = u * cos(TAU * int(e[1]) / n) + w * sin(TAU * int(e[1]) / n)
					q.append(c + a * (e[0] as Vector2).x + rad * (e[0] as Vector2).y)
					nq.append(a * nn.x + rad * nn.y)
				tri(m, [q[0], q[1], q[2]], [nq[0], nq[1], nq[2]])
				tri(m, [q[0], q[2], q[3]], [nq[0], nq[2], nq[3]])

	func boite(m: String, t: Vector3, c: Vector3, b: Basis = Basis.IDENTITY) -> void:
		for ax in range(3):
			var u: Vector3 = Vector3.ZERO
			var v: Vector3 = Vector3.ZERO
			u[(ax + 1) % 3] = t[(ax + 1) % 3] * 0.5
			v[(ax + 2) % 3] = t[(ax + 2) % 3] * 0.5
			for sg in [-1.0, 1.0]:
				var o: Vector3 = Vector3.ZERO
				o[ax] = sg * t[ax] * 0.5
				var q: Array = [c + b * (o - u - v), c + b * (o + u - v), c + b * (o + u + v), c + b * (o - u + v)]
				var nb: Vector3 = (b * o).normalized()
				tri(m, [q[0], q[1], q[2]], [nb, nb, nb])
				tri(m, [q[0], q[2], q[3]], [nb, nb, nb])

	func maillage() -> ArrayMesh:
		var out: ArrayMesh = ArrayMesh.new()
		for m in s:
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = PackedVector3Array(s[m][0])
			a[Mesh.ARRAY_NORMAL] = PackedVector3Array(s[m][1])
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var i: int = out.get_surface_count() - 1
			MeshMerge.retenir(out, i, a)
			out.surface_set_material(i, RemonteeKit.mat(m))
		return out


## Pièce de détail : de près seulement (comme le corps détaillé du modèle).
static func _piece_pres(parent: Node3D, m: Mesh, xf: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.transform = xf
	mi.visibility_range_end = PORTEE_DETAIL
	parent.add_child(mi)
	return mi


## {galet_haut, galet_blanc, boulons, barillets, tete_suspente} : maillages partagés par toutes les pinces des œufs
## (version allégée : moins de facettes, ni boulons ni étriers).
static func pieces_oeuf(g: Dictionary) -> Dictionary:
	var leger: bool = OS.has_feature("web") or PerfManager.allege
	_mod_verrou.lock()
	var deja: Dictionary = _oeuf.get(leger, {})
	_mod_verrou.unlock()
	if not deja.is_empty():
		return deja
	var n: int = 10 if leger else 20
	var ax: Vector3 = Vector3.RIGHT
	var res: Dictionary = {}
	# galet haut (axe x, centre à l'origine) : bandage bombé, flasques, moyeu, trois boulons qui montrent la rotation
	var t: Tour = Tour.new()
	var e: float = D_L_HAUT * 0.5
	var r: float = D_R_HAUT
	t.rev("bandage_bleu", Vector3.ZERO, ax, [Vector2(-e, r - 0.018), Vector2(-e, r - 0.005), Vector2(-e * 0.7, r), Vector2(e * 0.7, r),
		Vector2(e, r - 0.005), Vector2(e, r - 0.018)], n)
	t.rev("moyeu", Vector3.ZERO, ax, [Vector2(-e - 0.003, 0), Vector2(-e - 0.003, r - 0.016), Vector2(e + 0.003, r - 0.016), Vector2(e + 0.003, 0)], n)
	t.rev("acier_noir", Vector3.ZERO, ax, [Vector2(-e - 0.009, 0), Vector2(-e - 0.009, 0.020), Vector2(e + 0.009, 0.020), Vector2(e + 0.009, 0)], n / 2)
	if not leger:
		for i in range(3):
			var c3: Vector3 = Vector3(0, cos(TAU * i / 3.0), sin(TAU * i / 3.0)) * 0.036
			t.rev("acier", c3, ax, [Vector2(-e - 0.007, 0), Vector2(-e - 0.007, 0.006), Vector2(e + 0.007, 0.006), Vector2(e + 0.007, 0)], 6)
	res["galet_haut"] = t.maillage()
	# galet blanc du bout de la poutre : au rayon et à la largeur des galets du modèle (il roule sur le même rail)
	t = Tour.new()
	r = float(g["r_galet"])
	e = 0.0225
	t.rev("polyurethane", Vector3.ZERO, ax, [Vector2(-e, r * 0.60), Vector2(-e, r - 0.011), Vector2(-e * 0.7, r), Vector2(e * 0.7, r),
		Vector2(e, r - 0.011), Vector2(e, r * 0.60)], n + 4)
	t.rev("moyeu", Vector3.ZERO, ax, [Vector2(-e - 0.002, 0), Vector2(-e - 0.002, r * 0.62), Vector2(e + 0.002, r * 0.62), Vector2(e + 0.002, 0)], n)
	t.rev("acier", Vector3.ZERO, ax, [Vector2(-e - 0.007, 0), Vector2(-e - 0.007, 0.034), Vector2(e + 0.007, 0.034), Vector2(e + 0.007, 0)], n / 2)
	t.boite("noir_mat", Vector3(2.0 * e + 0.018, 0.012, 0.060), Vector3.ZERO)
	res["galet_blanc"] = t.maillage()
	if not leger:
		# boulons traversants des flasques (écrous des deux côtés)
		t = Tour.new()
		for i in range(6):
			var c6: Vector3 = Vector3(0, cos(TAU * i / 6.0), sin(TAU * i / 6.0)) * (r * 0.70)
			t.rev("acier", c6, ax, [Vector2(-e - 0.011, 0), Vector2(-e - 0.011, 0.011), Vector2(e + 0.011, 0.011), Vector2(e + 0.011, 0)], 6)
		res["boulons"] = t.maillage()
	# fourreaux des barillets (repère de la pince) : cylindre puis cône, 2 mm hors de ceux du modèle
	t = Tour.new()
	for z in g.get("z_leviers", []):
		t.rev("rouille_mate", Vector3(0, float(g["y_galet"]), float(z)), ax, [Vector2(0.2235, 0.105), Vector2(0.2235, 0.1134), Vector2(0.4984, 0.1134),
			Vector2(0.6424, 0.063), Vector2(0.6424, 0.045)], n)
	res["barillets"] = t.maillage()
	res["tete_suspente"] = _tete_suspente(leger)
	_mod_verrou.lock()
	if not _oeuf.has(leger):
		_oeuf[leger] = res
	res = _oeuf[leger]
	_mod_verrou.unlock()
	return res


## Tête et accessoires de la suspente des œufs, dans le repère du bras du modèle (suspente_oeuf : câble à l'origine,
## douille de l'axe en (0,523 ; 0,020), fibre du tube relevée dans le maillage). ESTIMÉ sur photos.
static func _tete_suspente(leger: bool) -> ArrayMesh:
	var t: Tour = Tour.new()
	# tube carré de 160 mm, ouvert en haut : quatre parois le long du tube rond, de 9 cm au-dessus de l'axe à 40 cm dessous
	var a: Vector3 = Vector3(0.514, 0.110, 0)
	var b: Vector3 = Vector3(0.566, -0.400, 0)
	var d: Vector3 = (b - a).normalized()
	var bs: Basis = Basis((-d).cross(Vector3.BACK), -d, Vector3.BACK)
	var l: float = a.distance_to(b)
	var c: float = 0.160
	var ep: float = 0.007
	var o: Vector3 = (a + b) * 0.5
	for sg in [-1.0, 1.0]:
		t.boite("galva", Vector3(ep, l, c), o + bs.x * sg * (c - ep) * 0.5, bs)
		t.boite("galva", Vector3(c, l, ep), o + bs.z * sg * (c - ep) * 0.5, bs)
	t.boite("galva", Vector3(c, 0.010, c), b, bs)                       # fond : le tube rond en sort
	t.boite("acier_noir", Vector3(c - 2.0 * ep, 0.004, c - 2.0 * ep), a - bs.y * 0.20, bs)     # (intérieur sombre sous l'axe)
	if leger:
		return t.maillage()
	# étrier du haut : collier et deux ailettes plates en travers (le long du câble)
	var p1: Vector3 = Vector3(0.581, -0.600, 0)
	t.rev("acier", p1 + Vector3(0, -0.018, 0), Vector3.UP, [Vector2(0, 0.056), Vector2(0, 0.061), Vector2(0.036, 0.061), Vector2(0.036, 0.056)], 12)
	for sz in [-1.0, 1.0]:
		t.boite("galva", Vector3(0.050, 0.008, 0.15), p1 + Vector3(0, -0.012, sz * 0.132), Basis(Vector3.RIGHT, sz * 0.16))
		t.boite("galva", Vector3(0.008, 0.030, 0.15), p1 + Vector3(0, 0.0, sz * 0.132), Basis(Vector3.RIGHT, sz * 0.16))
	# étrier du bas, au-dessus du coude : collier, barreau rond en travers à bouts ronds, catadioptre rouge
	var p2: Vector3 = Vector3(0.553, -0.800, 0)
	var d2: Vector3 = Vector3(0.073, 0.20, 0).normalized()
	t.rev("acier", p2 - d2 * 0.020, d2, [Vector2(0, 0.056), Vector2(0, 0.062), Vector2(0.040, 0.062), Vector2(0.040, 0.056)], 12)
	var pb: Vector3 = p2 + Vector3(0.072, 0, 0)
	t.rev("galva", pb, Vector3.BACK, [Vector2(-0.215, 0), Vector2(-0.215, 0.020), Vector2(-0.205, 0.020), Vector2(-0.205, 0.010), Vector2(0.205, 0.010),
		Vector2(0.205, 0.020), Vector2(0.215, 0.020), Vector2(0.215, 0)], 8)
	t.boite("catadioptre", Vector3(0.010, 0.062, 0.036), p2 + Vector3(0.030, 0.012, 0.088))
	t.boite("acier", Vector3(0.006, 0.070, 0.016), p2 + Vector3(0.024, 0.012, 0.070))
	return t.maillage()


## Suspente des œufs (`bk` : le bras du modèle) : tube galvanisé au lieu de peint, tête carrée, étriers et catadioptre.
static func habiller_suspente_oeuf(v: VehiculeRemontee, bk: MeshInstance3D) -> void:
	var g: Dictionary = geo(v.cle_pince())
	if String(g.get("famille", "")) != "d" or bk.mesh == null:
		return
	var peint: Color = RemonteeKit.mat("peinture_gris").albedo_color
	for i in range(bk.mesh.get_surface_count()):
		var m0: StandardMaterial3D = bk.mesh.surface_get_material(i) as StandardMaterial3D
		if m0 != null and m0.albedo_color.is_equal_approx(peint):
			bk.set_surface_override_material(i, RemonteeKit.mat("galva"))
	_piece_pres(bk, pieces_oeuf(g)["tete_suspente"])


## Pince débrayable d'après le modèle à pièces : rend [pièce mobile, ressorts, galets de roulement], ou [] sans le
## modèle. Mors (au rayon du câble) et gaines : dessin du moteur, comme avant.
static func debrayable_glb(v: VehiculeRemontee, p: Node3D, corps_m: String, rc: String) -> Array:
	var g: Dictionary = pieces_glb(nom_glb(v.cle_pince()), rc)
	if not (g.has("corps") and g.has("levier") and g.has("ressort") and g.has("galet_roulement")):
		return []
	var geo_f: Dictionary = geo(v.cle_pince())
	if geo_f.has("pivot"):
		return _debrayable_reel(p, g, geo_f)
	var L: float = 0.30
	_corps_glb(p, g)
	v._mors(p, -1.0, Vector3.ZERO, corps_m)
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(p, Vector3(0, 0, sz * L * 0.5), Vector3(0, 0, sz * (L * 0.5 + 0.34)), 0.055, 0.0245, "noir_mat", 12)
	var h: Vector3 = Vector3(ARTICULATION.x, ARTICULATION.y, 0)
	var mach: Node3D = Node3D.new()
	mach.name = "MachoireMobile"
	mach.position = h
	p.add_child(mach)
	v._mors(mach, 1.0, -h, corps_m)
	_piece(mach, g["levier"], Transform3D.IDENTITY)
	if g.has("galet_came"):
		_piece(mach, g["galet_came"], Transform3D(Basis.IDENTITY, Vector3(ROUE.x, ROUE.y, 0)))
	var ressorts: Array = []
	var pd: Vector2 = pied()
	for sz in [-1.0, 1.0]:
		var r: Node3D = Node3D.new()
		r.position = Vector3(pd.x, pd.y, sz * Z_RESSORTS)
		p.add_child(r)
		_piece(r, g["ressort"], Transform3D.IDENTITY)
		poser_ressort(r, 0.0)
		ressorts.append(r)
	var galets: Array = []
	for sz in [-1.0, 1.0]:
		var gr: Node3D = Node3D.new()
		gr.position = Vector3(VehiculeRemontee.A108_X_GALET, VehiculeRemontee.A108_Y_GALET, sz * 0.19)
		gr.set_meta("r", VehiculeRemontee.A108_R_GALET)
		p.add_child(gr)
		_piece(gr, g["galet_roulement"], Transform3D.IDENTITY)
		galets.append(gr)
	return [mach, ressorts, galets]


## Tête du bras de suspente du modèle (œil sur l'axe de la suspente, épaule jusqu'à la tige) dans `t` (partie
## suspendue, repère de la pince) ; false sans le modèle.
static func epaule(v: VehiculeRemontee, t: Node3D) -> bool:
	var g: Dictionary = pieces_glb(nom_glb(v.cle_pince()), "")
	if not g.has("epaule") or geo(v.cle_pince()).has("pivot"):
		return false
	_piece(t, g["epaule"], Transform3D.IDENTITY)
	return true


## Pince fixe d'après le modèle (corps à pièces boulonnées) ; false sans le modèle. Mors et gaines : dessin du moteur.
static func fixe_glb(v: VehiculeRemontee, p: Node3D) -> bool:
	var g: Dictionary = pieces_glb("pince_fixe", "")
	if not g.has("corps"):
		return false
	_corps_glb(p, g)
	if geo("fixe").has("r_cable"):
		return true            # (modèle privé : collier serré sur le câble et attache, à ses cotes ; rien du moteur)
	for sz in [-0.5, 0.5]:
		v._mors(p, -1.0, Vector3(0, 0, sz * 0.13), "galva")
		v._mors(p, 1.0, Vector3(0, 0, sz * 0.13), "galva")
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(p, Vector3(0, 0, sz * 0.15), Vector3(0, 0, sz * 0.41), 0.05, 0.0245, "noir_mat", 12)
	return true


static func _piece(parent: Node3D, m: Mesh, xf: Transform3D) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.transform = xf
	parent.add_child(mi)


## Galets de roulement de la pince (rail de gare) : pivot à part, tourné par VehiculeRemontee.rouler.
static func galet_roulant(parent: Node3D, centre: Vector3, r: float, ep: float, m: String, mod: Dictionary = {}) -> Node3D:
	var g: Node3D = Node3D.new()
	g.position = centre
	g.set_meta("r", r)
	parent.add_child(g)
	if mod.has("galet_roulement"):
		_piece(g, mod["galet_roulement"], Transform3D(Basis.from_scale(Vector3.ONE * (r / MOD_R_ROULEMENT)), Vector3.ZERO))
		return g
	RemonteeKit.cylindre(g, r, r, ep, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), m, 16)
	# moyeu sombre : la rotation se voit
	RemonteeKit.boite_en(g, Vector3(ep + 0.004, r * 1.2, 0.022), Vector3.ZERO, "noir_mat")
	return g


## Bras de la pièce mobile et galet de came (dans `mach`, origine à l'articulation).
static func bras(mach: Node3D, mod: Dictionary) -> void:
	var roue: Vector3 = Vector3(ROUE.x, ROUE.y, 0)
	if mod.has("levier") and mod.has("galet_came"):
		# levier du modèle tourné et mis à l'échelle : son galet de came sur celui du gabarit
		var k: float = ROUE.length() / MOD_GALET.length()
		var rot: float = ROUE.angle() - MOD_GALET.angle()
		_piece(mach, mod["levier"], Transform3D(Basis(Vector3.BACK, rot).scaled(Vector3.ONE * k), Vector3.ZERO))
		_piece(mach, mod["galet_came"], Transform3D(Basis(Vector3.BACK, rot), roue))
		return
	RemonteeKit.poutre(mach, Vector3.ZERO, Vector3(DIR_BRAS.x, DIR_BRAS.y, 0) * 0.45, 0.04, 0.035, "galva_pylone", Vector3.BACK)
	# au sommet, la roue cylindrique sur laquelle appuie le rail d'ouverture du lanceur ;
	# elle roule le long du câble (retour d'utilisateur, 02/11/2026)
	RemonteeKit.cylindre(mach, R_ROUE, R_ROUE, 0.11, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), roue), "polyurethane", 18)


## Ressorts et coupelles d'une pince débrayable (le reste : VehiculeRemontee._pince_debrayable_dans).
## `mach` : la pièce mobile (origine à l'articulation). Rend les nœuds des ressorts (PinceCable.poser_ressort).
static func mecanisme(p: Node3D, mach: Node3D, corps_m: String, rc: String, mod: Dictionary = {}) -> Array:
	var ressorts: Array = []
	var pd: Vector2 = pied()
	var q0: Vector2 = coupelle(0.0)
	var a: Vector3 = Vector3(ARTICULATION.x, ARTICULATION.y, 0)
	# coupelle haute : traverse du bras, une rondelle sous chaque ressort
	var u0: Vector2 = (q0 - pd).normalized()
	var qb: Vector3 = Vector3(q0.x, q0.y, 0) - a
	RemonteeKit.poutre(mach, qb - Vector3(0, 0, 0.18), qb + Vector3(0, 0, 0.18), 0.06, 0.02, corps_m, Vector3(-u0.y, u0.x, 0))
	# coupelles basses : deux flasques du dos du corps à la coupelle, de part et d'autre du bras, et un axe
	# d'articulation (l'axe du ressort pivote un peu quand le bras tourne)
	for sz in [-1.0, 1.0]:
		var z: float = sz * Z_RESSORTS
		RemonteeKit.poutre(p, Vector3(0.15, 0.08, z), Vector3(pd.x + 0.04, pd.y - 0.012, z), 0.035, 0.04, corps_m, Vector3.UP)
		RemonteeKit.cylindre(p, 0.016, 0.016, 0.07, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(pd.x, pd.y - 0.012, z)), "acier", 8)
		var r: Node3D = Node3D.new()
		r.position = Vector3(pd.x, pd.y, z)
		p.add_child(r)
		RemonteeKit.cylindre(r, R_RESSORT + 0.012, R_RESSORT + 0.012, 0.012, Transform3D(Basis.IDENTITY, Vector3(0, 0.006, 0)), corps_m, 12)
		if mod.has("ressort"):
			var e: Vector3 = Vector3(R_RESSORT / MOD_R_RESSORT, (L_RESSORT - 0.024) / MOD_L_RESSORT, R_RESSORT / MOD_R_RESSORT)
			_piece(r, mod["ressort"], Transform3D(Basis.from_scale(e), Vector3(0, 0.012, 0)))
		else:
			RemonteeKit.ressort(r, Vector3(0, 0.012, 0), Vector3.UP, L_RESSORT - 0.024, R_RESSORT, 0.011, 8, rc)
		RemonteeKit.cylindre(r, R_RESSORT + 0.012, R_RESSORT + 0.012, 0.012, Transform3D(Basis.IDENTITY, Vector3(0, L_RESSORT - 0.006, 0)), corps_m, 12)
		poser_ressort(r, 0.0)
		ressorts.append(r)
	return ressorts


## Pince fixe (étape 2) : deux demi-coquilles serrées sur le câble par quatre boulons traversants au-dessus de lui,
## rondelles élastiques (Belleville) sous les écrous du côté de la suspente ; oreille de la suspente en (0,17 ; 0,02) ;
## gaines coniques aux deux bouts. Rien sous la génératrice basse du câble (galets des pylônes). Cotes ESTIMÉES.
static func construire_fixe(v: VehiculeRemontee, p: Node3D) -> void:
	if fixe_glb(v, p):
		return
	var m: String = "galva"
	var travers: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var lz: float = 0.30
	# mors : les deux coquilles au rayon du câble (celles des pinces débrayables), sur toute la longueur
	for sz in [-0.5, 0.5]:
		v._mors(p, -1.0, Vector3(0, 0, sz * 0.13), m)
		v._mors(p, 1.0, Vector3(0, 0, sz * 0.13), m)
	# flasques des deux coquilles, du bas des mors au-dessus des boulons
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(p, Vector3(0.026, 0.115, lz), Vector3(sx * 0.057, 0.04, 0), m)
	# nervure haute (sur la coquille extérieure) et oreille de la suspente
	RemonteeKit.boite_en(p, Vector3(0.05, 0.03, lz - 0.04), Vector3(0.045, 0.105, 0), m)
	RemonteeKit.boite_en(p, Vector3(0.13, 0.05, 0.13), Vector3(0.13, 0.02, 0), m)
	RemonteeKit.cylindre(p, 0.022, 0.022, 0.15, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.17, 0.02, 0)), "acier", 8)
	# boulons traversants, écrous, rondelles élastiques
	for z in [-0.115, -0.04, 0.04, 0.115]:
		RemonteeKit.cylindre(p, 0.010, 0.010, 0.19, Transform3D(travers, Vector3(0, 0.07, z)), "acier", 6)
		RemonteeKit.cylindre(p, 0.020, 0.020, 0.016, Transform3D(travers, Vector3(-0.078, 0.07, z)), "acier_noir", 6)
		RemonteeKit.cylindre(p, 0.024, 0.024, 0.022, Transform3D(travers, Vector3(0.081, 0.07, z)), "acier", 8)
		RemonteeKit.cylindre(p, 0.020, 0.020, 0.016, Transform3D(travers, Vector3(0.100, 0.07, z)), "acier_noir", 6)
	for sz in [-1.0, 1.0]:
		RemonteeKit.demi_cone(p, Vector3(0, 0, sz * lz * 0.5), Vector3(0, 0, sz * (lz * 0.5 + 0.26)), 0.05, 0.0245, "noir_mat", 12)


## Rampe de contrôle de serrage, à la sortie du rail d'ouverture (après la refermeture, galet au contact, pince
## serrée) : tronçon de rail séparé, posé sur deux pesons ; un boîtier de mesure et son câble. Principe : la réaction
## du galet, rapportée par le bras de levier, donne la force de serrage (brevets EP0582528, US4617829) ; un défaut
## arrêterait la ligne avant que le véhicule ne quitte la gare. Cotes ESTIMÉES. `pts` : points du rail (bout de
## sortie), `y_toit` : sous-face du carénage.
static func rampe_controle(parent: Node3D, pts: PackedVector3Array, y_toit: float) -> void:
	if pts.size() < 2:
		return
	for k in [0, pts.size() - 1]:
		var q: Vector3 = pts[k]
		RemonteeKit.boite_en(parent, Vector3(0.08, 0.07, 0.08), q + Vector3(0, 0.06, 0), "jaune_securite")
		RemonteeKit.barre(parent, q + Vector3(0, 0.095, 0), Vector3(q.x, y_toit, q.z), 0.016, "galva_pylone", 6)
	var mi: Vector3 = (pts[0] + pts[pts.size() - 1]) * 0.5
	var bt: Vector3 = Vector3(mi.x, minf(mi.y + 0.45, y_toit - 0.12), mi.z)
	RemonteeKit.boite_en(parent, Vector3(0.16, 0.20, 0.10), bt, "peinture_gris")
	RemonteeKit.tube(parent, PackedVector3Array([pts[0] + Vector3(0, 0.095, 0), bt + Vector3(0, -0.10, 0)]), 0.006, "noir_mat", 4)
	RemonteeKit.tube(parent, PackedVector3Array([pts[pts.size() - 1] + Vector3(0, 0.095, 0), bt + Vector3(0, -0.10, 0)]), 0.006, "noir_mat", 4)


## Galets de roulement des pinces débrayables : ils tournent sur le rail de gare, à la vitesse du véhicule (v/r),
## seulement en gare et sur une ligne proche (les deux chemins : boucle GDScript et noyau C++).
static func rouler_en_gare(l: LigneRemontee, dt: float) -> void:
	if dt <= 0.0 or not l._corps_proche or l.tricable() or l.fixe() or l.navette() or l.famille.begins_with("perche"):
		return
	var reg: float = l.regime()
	if l.gare_oeuf() != null:
		l.gare_oeuf().suivre(dt * reg)
	if reg == 0.0:
		return
	for i in range(l._vehicules.size()):
		var v: VehiculeRemontee = l._vehicules[i][0]
		if v == null or v._galets_roul.is_empty() or not v.visible:
			continue
		var s: float = float(l._vehicules[i][1])
		if String(l.zone(s)[0]) == "ligne":
			continue
		v.rouler(l.vitesse_en(s) * reg * dt)
