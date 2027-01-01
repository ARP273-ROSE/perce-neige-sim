class_name GareFunitel
extends RefCounted
## Gares de funitel décrites par la station (réglage de ligne « halles » : {"aval": fiche, "amont": fiche}), à la place du
## carénage de télécabine et du chalet. La machinerie, les quais et le terrassement restent ceux de LigneRemontee ; ici,
## l'enveloppe : halle fermée autour des deux voies et du demi-tour, salle des poulies plus étroite derrière elle, portes
## au fond (on sort de la cabine vers le bout de la gare) et sur les côtés. Rien n'est propre à une ligne ; les cotes des
## fiches viennent des photos de chaque gare (hors dépôt) et sont ESTIMÉES.
##   {"forme": "halle" | "ouverte",
##    "murs": [bande, …], "avant": [bande, …], "salle": [bande, …]    du bas vers le haut ; « avant », « salle » : « murs »,
##        bande : {"h": hauteur, "dx": saillie du haut par rapport au bas, "m": matière, "cadre": matière, "pas": m, "zig": bool}
##        (« zig » : treillis en triangles au lieu des montants, avec de grands losanges qui montent sur la bande du dessus ;
##        « cadre » : montants tous les « pas » m et lisses, pour un vitrage ou un bac nervuré),
##    "toit": matière, "neige": bool, "debord": m, "charpente": matière,
##    "porte_cote": bool, "auvent": bool, "nom": [r, v, b], "nom_y": m, "nom_px": m,
##    "forme_toit": "plat" | "deux_pans" | "voute" | "deux_pans_travers" (pignons sur les flancs), "faite": décalage du faîte (−1 à 1), "fleche": m,
##    "devant": {"forme": "capot" | "portiques", "l": m, "m": matière, "poteaux": matière, "jambes": bool}   avant la halle
##        fermée, la voie sous un capot porté par des poteaux centraux, ou sous des portiques à l'air libre,
##    "flancs": bool (false : longs pans ouverts entre les poteaux), "auvent_m": matière du toit des auvents,
##    "salle_haut": m en plus pour la salle des poulies,
##    "ailes": [{"x", "z": centre (repère de la gare), "l", "p": largeur et longueur, "angle": degrés, "h": hauteur, "y": sol,
##        "murs": [bande, …], "toit", "forme_toit", "faite", "fleche", "neige", "ouverte": toit sur poteaux, sans mur, "garage": GareGarage}]   corps de bâtiment accolés (garage…),
##    "verriere": matière du treillis   forme ouverte : toit vitré au-dessus des quais, "verriere_ronde": bool,
##    "vitres": bool   forme ouverte : longs pans vitrés sur un soubassement, une porte de chaque côté,
##    "pilotis": {"m": matière, "piles": [[z haut avant, z haut arrière, z pied avant, z pied arrière, demi-largeur au pied], …]}
##    "pied": matière   halle posée sur la pente : ses murs descendent jusqu'au sol naturel, sans remblai autour ni devant,
##    "renvoi": "vertical"   les câbles plongent sur des roues dressées de part et d'autre des cabines (RenvoiFunitel ; aux deux gares),
##    "sol_fosse", "guide", "rails", "loge_m": matières de la fosse, du rail bas, des poutres de roulement, de la loge (FosseFunitel),
##    "interieur": "beton_1974" (GareBeton74 : plafond nervuré, poteaux) ;
##    "galerie": GareGalerie   long couloir de tôle en porte-à-faux devant la halle, la ligne passe dedans,
##    "sol", "sol_voie", "dedans": matières du quai (béton), du chemin des cabines, du parement intérieur des murs pleins,
##        gare suspendue : plancher d'acier au niveau du quai, piles en treillis jusqu'au sol, pas de remblai dessous,
##    "details": [{"forme": "porte" | "porche" | "descente" | "garde_corps" | "antenne", "mur": "droite" | "gauche" | "salle_droite" |
##        "salle_gauche" | "fond", "u": place le long du mur (0 à 1 vers le fond ; -1 à 1 au fond), "y", "l", "h", "m"}]   équipements vus sur les photos,
##    "coque": bool   forme ouverte : local des poulies en coque blanche sur deux poteaux (sinon deux piles de béton)}

const Renvoi: GDScript = preload("res://scripts/renvoi_funitel.gd")          # câbles qui plongent sur des roues dressées
const FosseFunitel: GDScript = preload("res://scripts/fosse_funitel.gd")      # fosse, quai, garde-corps, loge
const LogosRemontees: GDScript = preload("res://scripts/logos_remontees.gd")
const FORMES: Array = ["halle", "ouverte"]
const FORMES_DETAIL: Array = ["porte", "porche", "descente", "garde_corps", "antenne", "triangles", "casquette"]
const MURS_DETAIL: Array = ["droite", "gauche", "salle_droite", "salle_gauche", "fond"]
const FORMES_TOIT: Array = ["plat", "deux_pans", "voute", "deux_pans_travers"]
const FORMES_DEVANT: Array = ["capot", "portiques"]
const PASSAGE: float = 2.7        # demi-largeur libre d'une voie (chariot à quatre pinces, cabine, balancement)
const PORTE_COTE: float = 5.0


static func fiche(lg: LigneRemontee, aval: bool) -> Dictionary:
	# (funitel, ou télécabine d'époque dont la station décrit les bâtiments)
	if not lg.funitel() and (lg.tricable() or not lg.famille.begins_with("cabine")):
		return {}
	var r: Variant = lg.reglage("halles", {})
	return (r as Dictionary).get("aval" if aval else "amont", {}) if r is Dictionary else {}


## Cotes communes au dessin et aux collisions (repère de la gare ; z compté depuis le nez vers le fond).
static func cotes(lg: LigneRemontee, aval: bool) -> Dictionary:
	var R: float = lg.voie * 0.5
	var zf: float = lg.l_gare + R + 4.7
	var zs: float = lg.l_gare + lg.recul_poulie(aval) + lg.rayon_poulie(aval) + 1.2
	if not lg.funitel():
		zs = zf + 0.35                       # (la poulie est dans la halle : fond plat, une porte de chaque côté)
	# (gare intermédiaire que les cabines traversent vers l'autre tronçon : la halle va d'un trait jusqu'au bout, sans
	# salle des poulies ni mur de fond)
	var traverse: bool = lg.lien(aval) != null
	return {"R": R, "W": R + 4.75, "z0": 0.4 + _devant(lg, aval), "zf": zs if traverse else zf, "zp": zf, "traverse": traverse,
		"xm": lg.rayon_poulie(aval) + (lg.e_funitel() * 0.5 if lg.funitel() else 0.0) + 0.7, "zs": zs,
		"y_ouv": lg.h_rail_gare() + 1.15, "y_plafond": lg.h_rail_gare() + LigneRemontee.Y_CAPOT}


## Longueur de voie, depuis le nez, laissée devant la halle fermée (capot ou portiques).
static func _devant(lg: LigneRemontee, aval: bool) -> float:
	return float((fiche(lg, aval).get("devant", {}) as Dictionary).get("l", 0.0))


static func construire(lg: LigneRemontee, g: Node3D, aval: bool) -> void:
	if GareHaute.voulue(lg, aval):
		GareHaute.construire(lg, g, aval)
	var f: Dictionary = fiche(lg, aval)
	if f.is_empty():
		return
	var n: Node3D = Node3D.new()
	n.name = "Halle"
	# repère de l'enveloppe : z vers le fond de la gare, x vers la droite quand on regarde de la ligne
	n.transform = Transform3D(Basis.IDENTITY if aval else Basis(Vector3.UP, PI), Vector3(0, 0, 0.0 if aval else -lg.longueur_h()))
	g.add_child(n)
	if String(f.get("forme", "halle")) == "ouverte":
		_ouverte(lg, n, f, aval)
	else:
		_halle(lg, n, f, aval)
	for a in f.get("ailes", []):
		_aile(n, a)
	for d in f.get("details", []):
		if String(d["forme"]) == "casquette":
			load("res://scripts/gare_casquette.gd").construire(n, d, cotes(lg, aval), f)
			continue
		_detail(n, d, cotes(lg, aval))
	if f.has("pilotis"):
		_pilotis(lg, n, f["pilotis"], aval)
	if f.has("galerie"):
		GareGalerie.construire(lg, n, f["galerie"])
	if aval and f.has("socle"):
		GareSocle.construire(lg, n, f["socle"])
	var garages: Array = []
	for a in f.get("ailes", []):
		if a.has("garage"):
			var w: Node3D = Node3D.new()
			w.transform = _repere_aile(a)
			n.add_child(w)
			garages.append(w)
			GareGarage.construire(w, a, f.get("charpente", "galva_pylone"), lg.livree_ligne())
	MeshMerge.merge(n, garages, "Halle")
	var corps: StaticBody3D = StaticBody3D.new()
	corps.name = "CollisionsHalle"
	corps.collision_layer = CollisionsJeu.COUCHE_DECOR
	corps.collision_mask = 0
	for b in boites(lg, f, aval):
		var cs: CollisionShape3D = CollisionShape3D.new()
		var forme: BoxShape3D = BoxShape3D.new()
		forme.size = b[0]
		cs.shape = forme
		cs.transform = Transform3D(b[2] if (b as Array).size() > 2 else Basis.IDENTITY, b[1])
		corps.add_child(cs)
	n.add_child(corps)
	FosseFunitel.garde(lg, g, aval)


## Gare suspendue : dessus du plancher (repère de la ligne), à la place du terrassement ; vide si la gare est au sol.
static func plancher(lg: LigneRemontee, aval: bool) -> PackedVector3Array:
	if GareHaute.voulue(lg, aval):
		return GareHaute.plancher(lg, aval)
	if not GareSocle.fiche(lg, aval).is_empty():
		return GareSocle.plancher(lg, GareSocle.fiche(lg, aval))
	var L: float = lg.longueur_h()
	if fiche(lg, aval).has("pied"):
		var cp: Dictionary = cotes(lg, aval)
		var s: float = 1.0 if aval else -1.0
		var yp: float = lg.terrain(0.0 if aval else L)
		var o: PackedVector3Array = PackedVector3Array()
		for r in [[cp["W"], cp["z0"], cp["zf"]], [cp["xm"], cp["zf"], cp["zs"]]]:
			var xr: float = r[0]
			var z1: float = (0.0 if aval else -L) + s * float(r[1])
			var z2: float = (0.0 if aval else -L) + s * float(r[2])
			o.append_array([Vector3(-xr, yp, z1), Vector3(xr, yp, z1), Vector3(xr, yp, z2), Vector3(-xr, yp, z1), Vector3(xr, yp, z2), Vector3(-xr, yp, z2)])
		return o
	if not fiche(lg, aval).has("pilotis"):
		return PackedVector3Array()
	var c: Dictionary = cotes(lg, aval)
	var y: float = lg.terrain(0.0 if aval else L)
	var x: float = float(c["W"]) + 0.3
	var za: float = 0.0 if aval else -L
	var zb: float = za + (1.0 if aval else -1.0) * (float(c["zs"]) + DEBORD_PLANCHER)
	return PackedVector3Array([Vector3(-x, y, za), Vector3(x, y, za), Vector3(x, y, zb), Vector3(-x, y, za), Vector3(x, y, zb), Vector3(-x, y, zb)])


## Profondeur (m) des murs d'une halle posée sur la pente : 0,8 m sous la neige la plus basse à son pied.
static func profondeur_pied(lg: LigneRemontee, aval: bool) -> float:
	var c: Dictionary = cotes(lg, aval)
	var L: float = lg.longueur_h()
	var bas: float = 0.0
	for x in [-float(c["W"]), 0.0, float(c["W"])]:
		var z: float = 0.0
		while z <= float(c["zs"]):
			bas = minf(bas, lg._sol(x, z if aval else -L - z) - lg.terrain(0.0 if aval else L))
			z += 2.0
	return 0.8 - bas


## Garde-corps du plancher : [de, à] en (x, z), derrière la halle, côté du vide (à gauche vu de la ligne).
static func _garde_vide(c: Dictionary) -> Array:
	var W: float = c["W"]
	var zb: float = float(c["zs"]) + DEBORD_PLANCHER
	return [[Vector2(-W, c["zf"]), Vector2(-W, zb)], [Vector2(-W, zb), Vector2(-float(c["xm"]), zb)]]


static func _pilotis(lg: LigneRemontee, n: Node3D, f: Dictionary, aval: bool) -> void:
	var c: Dictionary = cotes(lg, aval)
	var m: String = f["m"]
	var W: float = c["W"]
	var zb: float = float(c["zs"]) + DEBORD_PLANCHER
	# plancher en caillebotis, longerons et traverses
	RemonteeKit.boite_en(n, Vector3(2.0 * W + 0.6, 0.10, zb), Vector3(0, -0.05, zb * 0.5), "tapis_fonce")
	for x in [-W, -1.9, 1.9, W]:
		RemonteeKit.boite_en(n, Vector3(0.24, 0.70, zb), Vector3(x, -0.45, zb * 0.5), m)
	var nt: int = int(zb / 4.0)
	for i in range(nt + 1):
		RemonteeKit.boite_en(n, Vector3(2.0 * W, 0.40, 0.18), Vector3(0, -0.32, lerpf(0.1, zb - 0.1, float(i) / nt)), m)
	for g in _garde_vide(c):
		var a: Vector2 = g[0]
		var b: Vector2 = g[1]
		var k: int = maxi(1, int(round(a.distance_to(b) / 2.0)))
		for i in range(k + 1):
			var p: Vector2 = a.lerp(b, float(i) / k)
			RemonteeKit.boite_en(n, Vector3(0.07, 1.1, 0.07), Vector3(p.x, 0.55, p.y), "galva_pylone")
		for h in [0.15, 0.6, 1.08]:
			RemonteeKit.poutre(n, Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), 0.06, 0.06, "galva_pylone")
	# piles : deux plans en travers (avant, arrière), quatre montants chacun, croix entre montants et ceintures
	var y0: float = lg.terrain(0.0 if aval else lg.longueur_h())
	for q in f["piles"]:
		var xs: Array = [[-W, -float(q[4])], [-1.9, -1.3], [1.9, 1.3], [W, float(q[4])]]
		var pl: Array = []
		for s in [0, 1]:
			var rang: Array = []
			for x in xs:
				var pied: Vector3 = n.transform * Vector3(x[1], 0, q[2 + s])
				var y: float = minf(lg._sol(pied.x, pied.z) - y0, -1.2)
				rang.append([Vector3(x[0], -0.7, q[s]), Vector3(x[1], y, q[2 + s])])
				RemonteeKit.boite_en(n, Vector3(1.3, 2.0, 1.3), Vector3(x[1], y - 0.7, q[2 + s]), "beton")
			pl.append(rang)
		var bas: float = 0.0
		for r in pl:
			for t in r:
				bas = minf(bas, (t[1] as Vector3).y)
		var ne: int = maxi(1, int(round(-bas / 4.5)))
		for s in [0, 1]:
			for i in range(4):
				var t: Array = pl[s][i]
				RemonteeKit.barre(n, t[0], t[1], 0.21 if i in [0, 3] else 0.17, m, 10)
				for e in range(ne):
					var u0: float = float(e) / ne
					var u1: float = (e + 1.0) / ne
					var v: Array = []
					if i < 3:
						v.append(pl[s][i + 1])
					if s == 0:
						v.append(pl[1][i])
					for w in v:
						var a0: Vector3 = (t[0] as Vector3).lerp(t[1], u0)
						var a1: Vector3 = (t[0] as Vector3).lerp(t[1], u1)
						var b0: Vector3 = (w[0] as Vector3).lerp(w[1], u0)
						var b1: Vector3 = (w[0] as Vector3).lerp(w[1], u1)
						RemonteeKit.barre(n, a0, b1, 0.085, m, 6)
						RemonteeKit.barre(n, b0, a1, 0.085, m, 6)
						if e < ne - 1:
							RemonteeKit.barre(n, a1, b1, 0.10, m, 6)


## Murs : [taille, centre] dans le repère de l'enveloppe.
static func boites(lg: LigneRemontee, f: Dictionary, aval: bool) -> Array:
	var c: Dictionary = cotes(lg, aval)
	var out: Array = []
	for a in f.get("ailes", []):
		if bool(a.get("ouverte", false)):
			continue
		var ta: Transform3D = _repere_aile(a)
		if a.has("garage"):
			for b in GareGarage.boites(a):
				out.append([b[0], ta * (b[1] as Vector3), ta.basis])
			continue
		out.append([Vector3(a["l"], float(a["h"]) + 3.0, a["p"]), ta * Vector3(0, (float(a["h"]) - 3.0) * 0.5, 0), ta.basis])
	if aval and f.has("socle"):
		out.append_array(GareSocle.boites(lg, f["socle"]))
	if f.has("pied"):
		# (massif sous la halle, dessus sous le fond de la fosse : c'est le plancher qui porte)
		var pf: float = profondeur_pied(lg, aval)
		out.append([Vector3(2.0 * float(c["W"]) + 0.14, pf - 1.4, float(c["zf"]) - float(c["z0"]) + 0.14), Vector3(0, -(pf + 1.4) * 0.5, (float(c["zf"]) + float(c["z0"])) * 0.5)])
	if FosseFunitel.active(lg, aval):
		out.append_array(FosseFunitel.boites(lg, aval))
	if f.has("galerie"):
		out.append_array(GareGalerie.boites(lg, f["galerie"], aval))
	if f.has("pilotis"):
		for g in _garde_vide(c):
			var d0: Vector2 = ((g[1] as Vector2) - (g[0] as Vector2)).abs()
			var m0: Vector2 = ((g[1] as Vector2) + (g[0] as Vector2)) * 0.5
			out.append([Vector3(maxf(d0.x, 0.12), 1.2, maxf(d0.y, 0.12)), Vector3(m0.x, 0.6, m0.y)])
	if String(f.get("forme", "halle")) == "ouverte":
		if bool(f.get("vitres", false)):
			for sx in [-1.0, 1.0]:
				for s in _pans_vitres(c, lg):
					out.append([Vector3(0.25, 4.0, float(s[1]) - float(s[0])), Vector3(sx * float(c["W"]), 1.4, (float(s[0]) + float(s[1])) * 0.5)])
		return out
	if String((f.get("devant", {}) as Dictionary).get("forme", "")) == "capot":
		for z in _poteaux(f["devant"]):
			out.append([Vector3(1.0, h_poteau(lg), 0.7), Vector3(0, h_poteau(lg) * 0.5, z)])
	var h: float = float(c["y_plafond"]) + 1.6
	var mur := func(a: Vector2, b: Vector2) -> void:
		var d: Vector2 = (b - a).abs()
		out.append([Vector3(maxf(d.x, 0.25), h, maxf(d.y, 0.25)), Vector3((a.x + b.x) * 0.5, h * 0.5 - 1.0, (a.y + b.y) * 0.5)])
	for sx in [-1.0, 1.0]:
		for s in (_cote(f, c, sx) if bool(f.get("flancs", true)) else []):
			mur.call(Vector2(sx * float(c["W"]), s[0]), Vector2(sx * float(c["W"]), s[1]))
		if not bool(c["traverse"]):
			mur.call(Vector2(sx * float(c["xm"]), c["zf"]), Vector2(sx * float(c["xm"]), c["zs"]))
			if f.has("socle"):                # (à l'étage : pas de portes au fond, elles donneraient sur le vide)
				mur.call(Vector2(sx * float(c["xm"]), c["zf"]), Vector2(sx * float(c["W"]), c["zf"]))
		if bool(f.get("flancs", true)):
			mur.call(Vector2(sx * (float(c["R"]) + PASSAGE), c["z0"]), Vector2(sx * float(c["W"]), c["z0"]))
	if not bool(c["traverse"]):
		mur.call(Vector2(-float(c["xm"]), c["zs"]), Vector2(c["xm"], c["zs"]))
	return out


## Tronçons pleins du bas d'un mur latéral : [z0, z1] ; une porte vers le demi-tour si la fiche en a une.
## (gare à l'étage : la porte du porche seulement, à droite)
static func _garage(f: Dictionary, sx: float) -> bool:
	for a in f.get("ailes", []):
		if a.has("garage") and float(a["x"]) * sx > 0.0:
			return true
	return false


static func _cote(f: Dictionary, c: Dictionary, sx: float) -> Array:
	var z1: float = c["zf"]
	if not bool(f.get("porte_cote", false)) or (f.has("socle") and sx < 0.0 and not _garage(f, sx)):
		return [[c["z0"], z1]]
	for a in f.get("ailes", []):
		if a.has("garage") and float(a["x"]) * sx > 0.0:
			return GareGarage.bouts_mur(a, c["z0"], z1)
	var zp: float = c["zp"]
	return [[c["z0"], zp - 3.0 - PORTE_COTE], [zp - 3.0, z1]]


## Pans vitrés d'une gare sous verrière : [z0, z1], de part et d'autre de la porte des skieurs.
static func _pans_vitres(c: Dictionary, lg: LigneRemontee) -> Array:
	var zp: float = c["zp"]
	return [[0.6, zp - 3.0 - PORTE_COTE], [zp - 3.0, maxf(lg.l_gare + 1.2, zp - 2.0)]]


## Équipement d'une façade, d'après les photos. Repère du mur : x le long, z vers le dehors.
static func _detail(n: Node3D, d: Dictionary, c: Dictionary) -> void:
	var w: Node3D = Node3D.new()
	var mur: String = d["mur"]
	var u: float = d["u"]
	var sx: float = -1.0 if mur.ends_with("gauche") else 1.0
	if mur == "fond":
		w.position = Vector3(u * float(c["xm"]), 0, float(c["zs"]) + 0.06)
	else:
		var salle: bool = mur.begins_with("salle")
		var z: float = lerpf(c["zf"], c["zs"], u) if salle else lerpf(c["z0"], c["zf"], u)
		w.transform = Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * (float(c["xm" if salle else "W"]) + 0.06), 0, z))
	n.add_child(w)
	var y: float = d.get("y", 0.0)
	var l: float = d.get("l", 2.4)
	var h: float = d.get("h", 2.6)
	var m: String = d.get("m", "galva_sombre")
	match String(d["forme"]):
		"porte":
			# rideau roulant : cadre, tablier à lames, coffre
			RemonteeKit.boite_en(w, Vector3(l + 0.24, h + 0.40, 0.12), Vector3(0, y + h * 0.5 + 0.20, 0.03), m)
			RemonteeKit.boite_en(w, Vector3(l, h, 0.12), Vector3(0, y + h * 0.5, 0.06), "blanc_plaque")
			for k in range(1, 6):
				RemonteeKit.boite_en(w, Vector3(l, 0.03, 0.03), Vector3(0, y + h * k / 6.0, 0.12), "peinture_gris")
		"porche":
			# auvent à deux pans sur consoles, enneigé
			var q: float = 2.0
			var a: float = 0.42
			for s in [-1.0, 1.0]:
				var b: Basis = Basis(Vector3.BACK, -s * a)
				var lp: float = l * 0.5 / cos(a) + 0.15
				var ct: Vector3 = Vector3(s * l * 0.25, y + tan(a) * l * 0.25, q * 0.5)
				RemonteeKit.boite(w, Vector3(lp, 0.12, q), Transform3D(b, ct), m)
				RemonteeKit.boite(w, Vector3(lp, 0.20, q - 0.15), Transform3D(b, ct + Vector3(0, 0.17, 0)), "neige_damee")
				RemonteeKit.poutre(w, Vector3(s * (l * 0.5 - 0.3), y - 1.3, 0.0), Vector3(s * (l * 0.5 - 0.3), y, q - 0.3), 0.14, 0.14, m)
				RemonteeKit.poutre(w, Vector3(s * (l * 0.5 - 0.3), y, 0.0), Vector3(s * (l * 0.5 - 0.3), y, q), 0.14, 0.14, m)
			for z in [0.1, q - 0.1]:
				RemonteeKit.boite_en(w, Vector3(l - 0.5, 0.14, 0.14), Vector3(0, y, z), m)
				RemonteeKit.boite_en(w, Vector3(0.12, tan(a) * l * 0.5, 0.12), Vector3(0, y + tan(a) * l * 0.25, z), m)
		"descente":
			RemonteeKit.barre(w, Vector3(0, y - 0.5, 0.10), Vector3(0, y + h, 0.10), 0.06, m, 8)
			RemonteeKit.boite_en(w, Vector3(0.34, 0.36, 0.26), Vector3(0, y + h, 0.12), m)
		"garde_corps":
			var np: int = maxi(1, int(round(l / 2.0)))
			for i in range(np + 1):
				RemonteeKit.boite_en(w, Vector3(0.07, 1.0, 0.07), Vector3(lerpf(-l * 0.5, l * 0.5, float(i) / np), y + 0.5, -0.12), m)
			for k in [0.45, 0.98]:
				RemonteeKit.boite_en(w, Vector3(l, 0.07, 0.05), Vector3(0, y + k, -0.12), m)
		"triangles":
			# paire de baies triangulaires, pointes en bas au milieu : [montant, sommet du V]
			for s in [-1.0, 1.0]:
				var bord: Array = [Vector2(s * l * 0.5, y), Vector2(s * l * 0.5, y + h), Vector2(s * l * 0.08, y)]
				_prisme(w, PackedVector2Array(bord), -0.02, 0.03, m)
				for k in range(3):
					var p0: Vector2 = bord[k]
					var p1: Vector2 = bord[(k + 1) % 3]
					RemonteeKit.poutre(w, Vector3(p0.x, p0.y, 0.05), Vector3(p1.x, p1.y, 0.05), 0.16, 0.10, "blanc_plaque")
		"antenne":
			RemonteeKit.barre(w, Vector3(0, y, -0.6), Vector3(0, y + h, -0.6), 0.03, m, 6)


const Z_POTEAU: float = 1.6
const DEBORD_PLANCHER: float = 3.5     # passerelle derrière la salle des poulies d'une gare suspendue


## Appuis du capot, au milieu des deux voies.
static func _poteaux(d: Dictionary) -> Array:
	var out: Array = []
	var z: float = Z_POTEAU
	while z < float(d["l"]) - 1.5:
		out.append(z)
		z += 8.0 if bool(d.get("jambes", false)) else 4.6
	return out


static func h_poteau(lg: LigneRemontee) -> float:
	return lg.H_CABLE_GARE + LigneRemontee.Y_CAPOT


static func _repere_aile(a: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(a.get("angle", 0.0)))), Vector3(a["x"], a.get("y", 0.0), a["z"]))


## Contours des ailes, repère de la ligne (x, z) : le décor retire les bâtiments relevés qu'elles remplacent.
static func contours_ailes(lg: LigneRemontee) -> Array:
	var out: Array = []
	for aval in [true, false]:
		for a in fiche(lg, aval).get("ailes", []):
			var t: Transform3D = _repere_aile(a)
			var pts: Array = []
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = t * Vector3(c.x * float(a["l"]) * 0.5, 0, c.y * float(a["p"]) * 0.5)
				pts.append(p if aval else Vector3(-p.x, p.y, -lg.longueur_h() - p.z))
			out.append(pts)
	var r: Array = GareSocle.contour(lg)
	return out if r.is_empty() else out + [r]


## Corps de bâtiment accolé à la gare : quatre murs à bandes sur un soubassement profond, et son toit.
static func _aile(n: Node3D, a: Dictionary) -> void:
	var w: Node3D = Node3D.new()
	w.transform = _repere_aile(a)
	n.add_child(w)
	var hx: float = float(a["l"]) * 0.5
	var hz: float = float(a["p"]) * 0.5
	var H: float = a["h"]
	var murs: Array = _bandes(a["murs"], H)
	if bool(a.get("ouverte", false)):
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 0.0, 1.0]:
				RemonteeKit.boite_en(w, Vector3(0.45, H + 1.5, 0.45), Vector3(sx * (hx - 0.4), H * 0.5 - 0.75, sz * (hz - 0.4)), String(murs[0]["m"]))
		_toit(w, a, hx, -hz, hz, H, String(murs[-1]["m"]))
		return
	var creux: bool = a.has("garage")
	RemonteeKit.boite_en(w, Vector3(2.0 * hx - 0.1, 8.0, 2.0 * hz - 0.1), Vector3(0, -3.88, 0), "beton")      # (dalle 12 cm au-dessus de la neige nivelée : jamais confondues)
	var y: float = 0.0
	var e: float = 0.0
	for b in murs:
		for s in [[Vector2(hx, -hz), Vector2(hx, hz), Vector2(1, 0)], [Vector2(-hx, -hz), Vector2(-hx, hz), Vector2(-1, 0)],
				[Vector2(-hx, hz), Vector2(hx, hz), Vector2(0, 1)], [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(0, -1)]]:
			if creux and (s[2] as Vector2).x * GareGarage.cote_halle(a) > 0.5:
				continue                   # (garage : ouvert sur la halle, dont le mur ferme ce côté)
			var bs: Dictionary = b
			if creux and String(b["m"]) == "vitre" and absf((s[2] as Vector2).x) > 0.5:
				bs = GareGarage.planches(b)
			_bande(w, s[0], s[1], s[2], y, e, bs)
		y += float(b["h"])
		e += float(b.get("dx", 0.0))
	if creux and (a["garage"] as Dictionary).has("plein"):
		var pl: Array = a["garage"]["plein"]
		RemonteeKit.boite_en(w, Vector3(pl[0], pl[1], 0.5), Vector3(GareGarage.cote_halle(a) * (hx - float(pl[0]) * 0.5), float(pl[1]) * 0.5, -hz - 0.16), String(a["garage"].get("plein_m", "beton")))
	_toit(w, a, hx + e, -hz - e, hz + e, H, String(murs[-1]["m"]))


## Toit au-dessus d'un rectangle (demi-largeur hx, de za à zb), posé à la hauteur H.
static func _toit(n: Node3D, f: Dictionary, hx: float, za: float, zb: float, H: float, pignon: String) -> void:
	var m: String = f.get("toit", "peinture_anthracite")
	var deb: float = f.get("debord", 0.35)
	var neige: bool = f.get("neige", true)
	var forme: String = f.get("forme_toit", "plat")
	var lz: float = zb - za + 2.0 * deb
	var zc: float = (za + zb) * 0.5
	if forme == "plat":
		RemonteeKit.boite_en(n, Vector3(2.0 * (hx + deb), 0.26, lz), Vector3(0, H + 0.13, zc), m)
		if neige:
			RemonteeKit.coussin(n, Vector3(2.0 * (hx + deb) - 0.5, 0.36, lz - 0.5), Transform3D(Basis.IDENTITY, Vector3(0, H + 0.40, zc)), "neige_damee", 0.15)
		return
	if forme == "deux_pans_travers":
		# le même toit tourné d'un quart de tour autour du milieu du rectangle
		var q0: Node3D = Node3D.new()
		q0.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, zc))
		n.add_child(q0)
		var f2: Dictionary = f.duplicate()
		f2["forme_toit"] = "deux_pans"
		_toit(q0, f2, (zb - za) * 0.5, -hx, hx, H, pignon)
		return
	var fl: float = f.get("fleche", 2.0)
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-hx, H)])
	if forme == "deux_pans":
		pts.append(Vector2(hx * float(f.get("faite", 0.0)), H + fl))
	else:
		for k in range(1, 12):
			var t: float = lerpf(-1.0, 1.0, k / 12.0)
			pts.append(Vector2(t * hx, H + fl * sqrt(1.0 - t * t * 0.96) - fl * 0.2 * absf(t)))
	pts.append(Vector2(hx, H))
	for z in [za, zb]:
		_prisme(n, pts, z - 0.07, z + 0.07, pignon)
	for i in range(pts.size() - 1):
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var u: Vector2 = (q - p).normalized()
		if i == 0:
			p -= u * deb
		if i == pts.size() - 2:
			q += u * deb
		var bs: Basis = Basis(Vector3.BACK, atan2(u.y, u.x))
		var v: Vector2 = Vector2(-u.y, u.x)
		var c: Vector2 = (p + q) * 0.5 + v * 0.12
		RemonteeKit.boite(n, Vector3(p.distance_to(q) + 0.06, 0.22, lz), Transform3D(bs, Vector3(c.x, c.y, zc)), m)
		if neige and absf(u.y) < 0.62:
			var cn: Vector2 = c + v * 0.22
			RemonteeKit.boite(n, Vector3(p.distance_to(q) + 0.04, 0.24, lz - 0.5), Transform3D(bs, Vector3(cn.x, cn.y, zc)), "neige_damee")


## Solide de section convexe (x, y) étiré de za à zb.
static func _prisme(n: Node3D, pts: PackedVector2Array, za: float, zb: float, m: String) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Vector2 = Vector2.ZERO
	for p in pts:
		c += p / pts.size()
	var tri := func(a: Vector3, b: Vector3, d: Vector3, o: Vector3) -> void:
		var l: Array = [a, b, d] if (b - a).cross(d - a).dot(o) < 0.0 else [a, d, b]
		for v in l:
			st.set_normal(o)
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	for i in range(pts.size()):
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		if p.distance_to(q) < 0.001:
			continue
		var o: Vector2 = Vector2(q.y - p.y, p.x - q.x).normalized()
		if o.dot((p + q) * 0.5 - c) < 0.0:
			o = -o
		var o3: Vector3 = Vector3(o.x, o.y, 0)
		tri.call(Vector3(p.x, p.y, za), Vector3(q.x, q.y, za), Vector3(q.x, q.y, zb), o3)
		tri.call(Vector3(p.x, p.y, za), Vector3(q.x, q.y, zb), Vector3(p.x, p.y, zb), o3)
		tri.call(Vector3(c.x, c.y, za), Vector3(p.x, p.y, za), Vector3(q.x, q.y, za), Vector3.FORWARD)
		tri.call(Vector3(c.x, c.y, zb), Vector3(p.x, p.y, zb), Vector3(q.x, q.y, zb), Vector3.BACK)
	st.set_material(RemonteeKit.mat(m))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	n.add_child(mi)


## Capot à pans coupés au-dessus des deux voies, devant la halle : porté au milieu par des poteaux larges, ou au nez par
## deux jambes inclinées en acier.
static func _capot(lg: LigneRemontee, n: Node3D, d: Dictionary, R: float, H: float, z1: float) -> void:
	var y: float = h_poteau(lg)
	var b: float = R + 2.6
	var h: float = maxf(H - y, 2.6)
	var m: String = d.get("m", "blanc_plaque")
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-b + 0.9, y), Vector2(b - 0.9, y), Vector2(b, y + 0.9),
		Vector2(b, y + h - 1.2), Vector2(b - 1.5, y + h), Vector2(-b + 1.5, y + h), Vector2(-b, y + h - 1.2), Vector2(-b, y + 0.9)])
	_prisme(n, pts, 0.1, z1, m)
	# joints du bardage, et bande de neige posée dessus
	var k: float = 1.2
	while k < z1 - 0.4:
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.05, h - 2.2, 0.08), Vector3(sx * (b + 0.02), y + (h - 0.3) * 0.5, k), m)
		k += 1.2
	RemonteeKit.coussin(n, Vector3(2.0 * b - 3.4, 0.30, z1 - 0.6), Transform3D(Basis.IDENTITY, Vector3(0, y + h + 0.13, z1 * 0.5 + 0.1)), "neige_damee", 0.12)
	var mp: String = d.get("poteaux", "blanc_plaque")
	for z in _poteaux(d):
		if bool(d.get("jambes", false)):
			for sx in [-1.0, 1.0]:
				RemonteeKit.poutre(n, Vector3(sx * 2.0, -4.0, z), Vector3(sx * 0.7, y + 0.1, z), 0.75, 0.75, mp)
			for t in [0.15, 0.55]:
				RemonteeKit.boite_en(n, Vector3(lerpf(3.4, 1.6, t), 0.4, 0.4), Vector3(0, y * t, z), mp)
		else:
			RemonteeKit.boite_en(n, Vector3(1.4, y + 2.0, 0.7), Vector3(0, y * 0.5 - 1.0, z), mp)


## Une bande de mur entre a et b (x, z), du pied y0 (saillie e0 vers `o`) au haut y0 + h (saillie e1).
static func _bande(n: Node3D, a: Vector2, b: Vector2, o: Vector2, y0: float, e0: float, bd: Dictionary) -> void:
	var h: float = bd["h"]
	var e1: float = e0 + float(bd.get("dx", 0.0))
	var u: Vector2 = (b - a).normalized()
	var l: float = a.distance_to(b)
	if l < 0.05:
		return
	var pt := func(s: float, t: float, de: float) -> Vector3:
		var q: Vector2 = a + u * s + o * (lerpf(e0, e1, t) + de)
		return Vector3(q.x, y0 + h * t, q.y)
	var haut: Vector3 = (pt.call(0.0, 1.0, 0.0) - pt.call(0.0, 0.0, 0.0)) as Vector3
	var dir: Vector3 = Vector3(u.x, 0, u.y)
	var base: Basis = Basis(dir, haut.normalized(), dir.cross(haut.normalized()))
	# (chaque bande dépasse aux angles de sa saillie : les pans inclinés s'y rejoignent sans jour)
	var dep: float = maxf(maxf(e0, e1), 0.0) + 0.06
	RemonteeKit.boite(n, Vector3(l + 2.0 * dep, haut.length(), 0.14), Transform3D(base, pt.call(l * 0.5, 0.5, 0.0)), String(bd["m"]))
	var cadre: String = bd.get("cadre", "")
	if cadre == "":
		return
	var pas: float = maxf(float(bd.get("pas", 1.6)), 0.4)
	var k: int = maxi(1, int(round(l / pas)))
	var fin: bool = cadre == String(bd["m"])                # bac nervuré : nervures fines, sans lisses
	var w: float = 0.10 if fin else 0.14
	if bool(bd.get("zig", false)):
		for i in range(k):
			for s in [[i, 0.0, i + 0.5, 1.0], [i + 0.5, 1.0, i + 1.0, 0.0]]:
				RemonteeKit.poutre(n, pt.call(l * float(s[0]) / k, s[1], 0.10), pt.call(l * float(s[2]) / k, s[3], 0.10), 0.13, 0.10, cadre)
			if i % 6 == 2 and i + 2 < k:
				for s in [[i + 0.5, 1.0, i + 1.0, 1.85], [i + 1.0, 1.85, i + 1.5, 1.0]]:
					RemonteeKit.poutre(n, pt.call(l * float(s[0]) / k, s[1], 0.13), pt.call(l * float(s[2]) / k, s[3], 0.13), 0.16, 0.12, cadre)
	for i in range(k + 1 if not bool(bd.get("zig", false)) else 0):
		RemonteeKit.poutre(n, pt.call(l * float(i) / k, 0.0, 0.07), pt.call(l * float(i) / k, 1.0, 0.07), w, 0.06 if fin else 0.12, cadre, dir)
	if not fin:
		for t in [0.0, 1.0]:
			RemonteeKit.poutre(n, pt.call(-dep, t, 0.07), pt.call(l + dep, t, 0.07), 0.16, 0.16, cadre)


## Bandes d'un mur, la dernière étirée pour atteindre la hauteur commune.
static func _bandes(l: Array, htot: float, transparent: bool = false) -> Array:
	var out: Array = []
	var y: float = 0.0
	for b in l:
		out.append((b as Dictionary).duplicate())
		# (halle : on voit l'intérieur à travers ses vitres, de jour comme éclairé la nuit)
		if transparent and String(b["m"]) == "vitrage_sombre":
			out[-1]["m"] = "vitre_teintee"
		y += float(b["h"])
	if not out.is_empty():
		out[-1]["h"] = maxf(float(out[-1]["h"]) + htot - y, 0.3)
	return out


static func _halle(lg: LigneRemontee, n: Node3D, f: Dictionary, aval: bool) -> void:
	var c: Dictionary = cotes(lg, aval)
	var W: float = c["W"]
	var R: float = c["R"]
	var xm: float = c["xm"]
	var z0: float = c["z0"]
	var zf: float = c["zf"]
	var zs: float = c["zs"]
	var somme: float = 0.0
	for b in f["murs"]:
		somme += float(b["h"])
	var H: float = maxf(somme, float(c["y_plafond"]) + 0.7)
	var clair: bool = FosseFunitel.active(lg, aval)
	var murs: Array = _bandes(f["murs"], H, clair)
	var avant: Array = _bandes(f.get("avant", f["murs"]), H, clair)
	var salle: Array = _bandes(f.get("salle", f["murs"]), H)
	var acier: String = f.get("charpente", "galva_pylone")
	var flancs: bool = f.get("flancs", true)
	var H_s: float = H + float(f.get("salle_haut", 0.0))
	salle = _bandes(f.get("salle", f["murs"]), H_s, clair)
	var socle: bool = f.has("socle")
	var pied: float = 0.8 if f.has("pilotis") else (0.1 if socle else (profondeur_pied(lg, aval) if f.has("pied") else 1.6))       # enterré sous la neige : pas de jour dans la pente
	var n_porte: int = 2 if socle else 1          # (bandes du bas ouvertes aux portes)
	var dedans: String = f.get("dedans", "")
	# longs pans, fond, salle des poulies, façade côté ligne
	var poser := func(l: Array, segs: Array, o: Vector2, porte: Array) -> void:
		var y: float = 0.0
		var e: float = 0.0
		for i in range(l.size()):
			for s in (porte if i < int(l[0].get("ouvertes", n_porte)) else segs):
				if i == 0:
					var b0: Dictionary = {"h": pied, "m": String(f["pilotis"]["m"]) if f.has("pilotis") else String(f.get("pied", "beton"))}
					b0["h"] = pied - 0.06
					_bande(n, s[0], s[1], o, -pied, 0.0, b0)
					# (le mur descend 6 cm sous la neige : le dessus des fondations ne se confond pas avec elle)
					var b1: Dictionary = (l[0] as Dictionary).duplicate()
					b1["h"] = float(b1["h"]) + 0.06
					_bande(n, s[0], s[1], o, -0.06, 0.0, b1)
					continue
				_bande(n, s[0], s[1], o, y, e, l[i])
			if dedans != "" and not String(l[i]["m"]).contains("vitr" if clair else "vitrage"):
				for s in (porte if i < int(l[0].get("ouvertes", n_porte)) else segs):
					_doublage(n, s[0], s[1], o, y, e, l[i], dedans)
			y += float(l[i]["h"])
			e += float(l[i].get("dx", 0.0))
	for sx in [-1.0, 1.0]:
		var bas: Array = []
		for s in (_cote(f, c, sx) if flancs else []):
			bas.append([Vector2(sx * W, s[0]), Vector2(sx * W, s[1])])
		if flancs:
			var mc: Array = murs
			for a in f.get("ailes", []):
				if a.has("garage") and float(a["x"]) * sx > 0.0:
					mc = GareGarage.bandes_mur(murs, a)
			poser.call(mc, [[Vector2(sx * W, z0), Vector2(sx * W, zf)]], Vector2(sx, 0), bas)
		if bool(c["traverse"]):
			continue
		# fond : ouvert en bas de part et d'autre de la salle des poulies, bandes hautes en linteau
		poser.call(murs, [[Vector2(sx * xm, zf), Vector2(sx * W, zf)]], Vector2(0, 1), [[Vector2(sx * xm, zf), Vector2(sx * W, zf)]] if socle else [])
		poser.call(salle, [[Vector2(sx * xm, zf), Vector2(sx * xm, zs)]], Vector2(sx, 0), [[Vector2(sx * xm, zf), Vector2(sx * xm, zs)]])
		# jambages des portes
		for x in ([] if socle else [xm + 0.1, W - 0.12]):
			RemonteeKit.boite_en(n, Vector3(0.24, float(murs[0]["h"]) + 1.0, 0.24), Vector3(sx * x, float(murs[0]["h"]) * 0.5 - 0.5, zf), acier)
	if not bool(c["traverse"]):
		poser.call(salle, [[Vector2(-xm, zs), Vector2(xm, zs)]], Vector2(0, 1), [[Vector2(-xm, zs), Vector2(xm, zs)]])
	# façade : pleine au-dessus des deux passages, trumeau au milieu, jambages aux angles
	var y_o: float = c["y_ouv"]
	var y: float = 0.0
	var e: float = 0.0
	for b in avant:
		var h: float = b["h"]
		var bas_h: float = clampf(y_o - y, 0.0, h)
		var dx: float = b.get("dx", 0.0)
		if bas_h > 0.05 and flancs:
			var b1: Dictionary = b.duplicate()
			b1["h"] = bas_h
			b1["dx"] = dx * bas_h / h
			for s in [[Vector2(-W, z0), Vector2(-R - PASSAGE, z0)], [Vector2(R + PASSAGE, z0), Vector2(W, z0)],
					[Vector2(-R + PASSAGE, z0), Vector2(R - PASSAGE, z0)]]:
				# (couloir de tôle devant : la halle s'ouvre dessus d'un trait, sans trumeau entre les voies — vidéo d'arrivée)
				if (s[1] as Vector2).x - (s[0] as Vector2).x > 0.4 and not (f.has("galerie") and (s[0] as Vector2).x < 0.0 and (s[1] as Vector2).x > 0.0):
					_bande(n, s[0], s[1], Vector2(0, -1), y, e, b1)
		if h - bas_h > 0.05:
			var b2: Dictionary = b.duplicate()
			b2["h"] = h - bas_h
			b2["dx"] = dx * (h - bas_h) / h
			_bande(n, Vector2(-W, z0), Vector2(W, z0), Vector2(0, -1), y + bas_h, e + dx * bas_h / h, b2)
		y += h
		e += dx
	# socle de la façade : la voie passe au-dessus d'un vide, entre des murs de béton
	for sx in [-1.0, 0.0, 1.0]:
		var lx: float = maxf(W - R - PASSAGE, 0.3) if sx != 0.0 else maxf(2.0 * (R - PASSAGE), 0.6)
		RemonteeKit.boite_en(n, Vector3(lx, pied, 0.3), Vector3(sx * (W + R + PASSAGE) * 0.5, 0.04 - pied * 0.5, z0), "beton")
	if f.has("pied"):
		# (halle au bord de la pente : le mur de béton ferme aussi le bas des deux passages, sous le plancher des cabines)
		RemonteeKit.boite_en(n, Vector3(2.0 * W + 0.14, pied - FosseFunitel.PROF - 0.02, 0.26), Vector3(0, -(pied + FosseFunitel.PROF + 0.02) * 0.5, z0), String(f["pied"]))
	# charpente : portiques, poutres au-dessus des voies (les lanceurs y sont suspendus), piles sous les poulies
	# (murs qui rentrent vers le haut : le poteau suit la pente du mur au-dessus de son genou, sans le percer)
	var y_g: float = 0.0
	var e_h: float = 0.0
	for b in murs:
		e_h += float(b.get("dx", 0.0))
	var y_k: float = 0.0
	var e_k: float = 0.0
	for b in murs:
		y_k += float(b["h"])
		e_k += float(b.get("dx", 0.0))
		if e_k >= minf(e_h, 0.0) and float(b.get("dx", 0.0)) >= 0.0:
			y_g = y_k
	var x_h: float = W - 0.26 + minf(e_h, 0.0)
	if e_h >= 0.0:
		y_g = H
	var np: int = maxi(2, int(round((zf - z0) / 6.0)))
	if String(f.get("interieur", "")) == "beton_1974":
		GareBeton74.halle(n, W, H, z0, zf, np)
		np = 0
	for i in range(1, np):
		var z: float = lerpf(z0, zf, float(i) / np)
		RemonteeKit.boite_en(n, Vector3(2.0 * x_h, 0.34, 0.20), Vector3(0, H - 0.20, z), acier)
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.24, y_g + 0.8, 0.24), Vector3(sx * (W - 0.26), y_g * 0.5 - 0.4, z), acier)
			if y_g < H:
				RemonteeKit.poutre(n, Vector3(sx * (W - 0.26), y_g, z), Vector3(sx * x_h, H - 0.2, z), 0.20, 0.24, acier)
			else:
				RemonteeKit.poutre(n, Vector3(sx * (W - 0.30), H - 1.5, z), Vector3(sx * (W - 1.6), H - 0.3, z), 0.12, 0.14, acier)
	for sx in [-1.0, 1.0]:
		for dxr in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.16, 0.24, lg.l_gare), Vector3(sx * (R + dxr), float(c["y_plafond"]) + 0.12, lg.l_gare * 0.5 + 0.4), acier)
	if lg.trainage == null:                      # (GareTapis : poulie portée par la machine ou pendue, aucune pile au milieu)
		_piles(lg, n, aval, float(c["y_plafond"]))
	# toits
	var deb: float = f.get("debord", 0.35)
	var et: float = 0.0
	for b in murs:
		et += float(b.get("dx", 0.0))
	var es: float = 0.0
	for b in salle:
		es += float(b.get("dx", 0.0))
	var toit: String = f.get("toit", "peinture_anthracite")
	_toit(n, f, W + et, z0 - et, zf + et, H, String(murs[-1]["m"]))
	if FosseFunitel.active(lg, aval) and String(f.get("forme_toit", "plat")) == "plat":
		FosseFunitel.sous_face(n, W, z0, zf, H)
	if not bool(c["traverse"]):
		RemonteeKit.boite_en(n, Vector3(2.0 * (xm + es + deb), 0.22, zs - zf + es + deb), Vector3(0, H_s + 0.02, (zf + zs + es + deb) * 0.5), toit)
	if H_s > H + 0.3:
		_bande(n, Vector2(-xm, zf), Vector2(xm, zf), Vector2(0, -1), H, 0.0, {"h": H_s - H, "m": String(salle[-1]["m"])})
	if bool(f.get("auvent", false)):
		_auvents(n, xm, W, zf, float(murs[0]["h"]), String(f.get("auvent_m", "toit_brun")))
	var dv: Dictionary = f.get("devant", {})
	if String(dv.get("forme", "")) == "capot":
		_capot(lg, n, dv, R, H, z0)
	elif not dv.is_empty():
		_portiques(n, W, float(c["y_plafond"]) + 0.25, 1.0, z0 - 1.2, String(dv.get("m", acier)))
	if FosseFunitel.active(lg, aval):
		FosseFunitel.construire(lg, n, f, aval)
	else:
		if lg.navette():
			_quais_navette(lg, n, R, W)
		_sol(lg, n, f, z0 + 0.16, zs if bool(c["traverse"]) else zf + 0.06, R, W - 0.08)
	if not bool(c["traverse"]):
		_dalle(n, -xm + 0.08, xm - 0.08, zf + 0.06, zs - 0.08, "beton")       # (salle des poulies)
	_noms(lg, n, f, c, murs)
	_fronton(lg, n, c)


## Deux piles aux places où LigneRemontee pose ses collisions : au milieu du quai et sous l'arbre des poulies.
static func _piles(lg: LigneRemontee, n: Node3D, aval: bool, h: float) -> void:
	var zp: float = lg.l_gare + lg.recul_poulie(aval)
	RemonteeKit.boite_en(n, Vector3(0.9, h + 1.0, 0.9), Vector3(0, h * 0.5 - 0.5, zp * 0.5 - 1.0), "beton")
	if Renvoi.voulu(lg):
		return                                # (les roues sont devant, RenvoiFunitel : local technique derrière)
	RemonteeKit.boite_en(n, Vector3(0.95, lg.H_CABLE_GARE - 0.6 + 1.0, 0.95), Vector3(0, (lg.H_CABLE_GARE - 0.6 - 1.0) * 0.5, zp), "beton")


## Auvents à deux pans, en bois, devant les portes du fond.
static func _auvents(n: Node3D, xm: float, W: float, zf: float, h: float, m: String) -> void:
	for sx in [-1.0, 1.0]:
		var xc: float = sx * (xm + W) * 0.5
		var l: float = (W - xm) * 0.5 + 0.5
		for s in [-1.0, 1.0]:
			RemonteeKit.boite(n, Vector3(l / cos(0.42), 0.16, 2.6), Transform3D(Basis(Vector3.BACK, -s * 0.42), Vector3(xc + s * l * 0.5, h + 0.15 + l * tan(0.42) * 0.5, zf + 1.4)), m)
			RemonteeKit.poutre(n, Vector3(xc + s * (l - 0.3), h - 1.1, zf + 0.15), Vector3(xc + s * (l - 0.3), h + 0.1, zf + 2.3), 0.16, 0.16, "bois_meleze")


static func _noms(lg: LigneRemontee, n: Node3D, f: Dictionary, c: Dictionary, murs: Array) -> void:
	var col: Variant = f.get("nom")
	if not col is Array or (col as Array).size() != 3:
		return
	var y: float = f.get("nom_y", 3.6)
	var e: float = 0.0
	var y1: float = 0.0
	for b in murs:
		var h: float = b["h"]
		if y <= y1 + h:
			e += float(b.get("dx", 0.0)) * (y - y1) / h
			break
		e += float(b.get("dx", 0.0))
		y1 += h
	for sx in [-1.0, 1.0]:
		var lab: MeshInstance3D = RemonteeKit.texte_fige(n, lg.nom_ligne, 96, float(f.get("nom_px", 0.010)), Color(col[0], col[1], col[2]))
		# (au nu extérieur des montants : lisible, sans confondre deux surfaces)
		lab.position = Vector3(sx * (float(c["W"]) + e + 0.22), y, lerpf(float(c["z0"]), float(c["zf"]), 0.55))
		lab.rotation.y = sx * PI * 0.5


## Logos de la vraie gare, en façade au-dessus des deux voies (LogosRemontees : redessinés), sur la tôle même, penchée ou non.
static func _fronton(lg: LigneRemontee, n: Node3D, c: Dictionary) -> void:
	if not String(lg.name) in CabineFunitel.SANS_PHOTO:
		LogosRemontees.habiller_fronton(n, LogosRemontees.en_fronton(LogosRemontees.liste("gare", String(lg.name), lg.quartier, lg.station)),
			Vector3(0, 0, -1), float(c["y_ouv"]))


## Parement clair à l'intérieur d'une bande de mur pleine (photos : bardages sombres dehors, murs blancs dedans).
static func _doublage(n: Node3D, a: Vector2, b: Vector2, o: Vector2, y: float, e: float, bd: Dictionary, m: String) -> void:
	if a.distance_to(b) < 0.8:
		return
	var u: Vector2 = (b - a).normalized() * 0.2
	_bande(n, a + u - o * 0.11, b - u - o * 0.11, o, y, e, {"h": bd["h"], "dx": bd.get("dx", 0.0), "m": m})


const Y_SOL: float = 0.06      # sol fini au-dessus de la neige nivelée : de plain-pied, sans deux surfaces confondues
## (chemin des cabines au même niveau : abaissé à 2 cm, il se confondait avec la neige nivelée sur 150 à 270 m² — banc_sols_gares)


static func _dalle(n: Node3D, x0: float, x1: float, z0: float, z1: float, m: String, bas: float = 0.0) -> void:
	if x1 - x0 > 0.02 and z1 - z0 > 0.02:
		RemonteeKit.boite_en(n, Vector3(x1 - x0, 0.46, z1 - z0), Vector3((x0 + x1) * 0.5, Y_SOL - bas - 0.23, (z0 + z1) * 0.5), m)


## Dalle à quatre coins : [x, x] en za puis [x, x] en zb, dessus au niveau du sol fini.
static func _dalle_biaise(n: Node3D, x: Array, za: float, zb: float, m: String, bas: float = 0.0) -> void:
	var w: Node3D = Node3D.new()
	w.rotation.x = PI * 0.5
	n.add_child(w)
	_prisme(w, PackedVector2Array([Vector2(x[0], za), Vector2(x[1], za), Vector2(x[2], zb), Vector2(x[3], zb)]), bas - Y_SOL, 0.46 + bas - Y_SOL, m)


## Sol fini d'une gare couverte, de za à zb : la neige s'arrête à la façade. Quais (« sol ») autour du chemin des cabines
## (« sol_voie » : deux voies droites et leur demi-tour, photos de Péclet), liseré jaune au bord du quai. Dalles côte à
## côte : aucune n'en recouvre une autre.
static func _sol(lg: LigneRemontee, n: Node3D, f: Dictionary, za: float, zb: float, R: float, W: float) -> void:
	const LISERE: float = 0.12
	var quai: String = f.get("sol", "beton")
	var voie: String = f.get("sol_voie", "tapis_fonce" if lg.trainage == null else quai)
	# (voie 1 cm au-dessus des quais : le plancher d'une cabine arrêtée passe à 2,3 cm sous le sol fini, les deux tapis se confondaient)
	var creux: float = -0.01 if lg.trainage == null else 0.0
	var r: float = minf(R + 1.60, W - 0.2)
	if lg.navette():
		# les quais droits sont déjà là (_quais_navette) : la voie entre eux, et le reste de la halle devant et derrière
		var zm: float = LigneRemontee.FunitelMarche.milieu_quai(lg)
		var l: float = (LigneRemontee.FunitelMarche.groupe(lg) - 1) * LigneRemontee.FunitelMarche.ecart(lg) + 2.0 * LigneRemontee.FunitelMarche.DEMI_CAISSE + 1.2
		var q0: float = maxf(zm - l * 0.5, za)
		var q1: float = minf(zm + l * 0.5, zb)
		_dalle(n, -r, r, za, q1, voie, creux)
		_dalle(n, -W, W, q1, zb, quai)
		for sx in [-1.0, 1.0]:
			_dalle(n, minf(sx * r, sx * W), maxf(sx * r, sx * W), za, q0, quai)
			_dalle(n, minf(sx * (W - 0.22), sx * W), maxf(sx * (W - 0.22), sx * W), q0, q1, quai)
		return
	# (gare traversée d'un tronçon à l'autre : les voies vont jusqu'au bout)
	var z_t: float = zb if zb < lg.l_gare + r else lg.l_gare
	# contour de la voie : [z, demi-largeur], droit puis en demi-cercle
	var tour: Array = [[za, r], [z_t, r]]
	if z_t < zb:
		for k in range(1, 13):
			var t: float = PI * 0.5 * k / 12.0
			tour.append([lg.l_gare + r * sin(t), maxf(r * cos(t), 0.0)])
	for i in range(tour.size() - 1):
		var a: float = tour[i][0]
		var b: float = tour[i + 1][0]
		var xa: float = tour[i][1]
		var xb: float = tour[i + 1][1]
		_dalle_biaise(n, [-xa, xa, xb, -xb], a, b, voie, creux)
		# (liseré pris sur la voie : il garde sa largeur en travers jusqu'au fond du demi-tour)
		for sx in [-1.0, 1.0]:
			_dalle_biaise(n, [sx * xa, sx * W, sx * W, sx * xb], a, b, quai)
			if lg.trainage == null:                  # (pas de bande jaune dans une gare de 1974 : photos)
				RemonteeKit.poutre(n, Vector3(sx * xa, Y_SOL - 0.035, a), Vector3(sx * xb, Y_SOL - 0.035, b), LISERE, 0.15, "jaune_securite")
	if z_t < zb:
		_dalle(n, -W, W, lg.l_gare + r, zb, quai)


## Va-et-vient : un quai droit par voie, côté extérieur, long comme le train arrêté ; liseré jaune au bord.
static func _quais_navette(lg: LigneRemontee, n: Node3D, R: float, W: float) -> void:
	const JEU: float = 0.14
	var zm: float = LigneRemontee.FunitelMarche.milieu_quai(lg)
	var l: float = (LigneRemontee.FunitelMarche.groupe(lg) - 1) * LigneRemontee.FunitelMarche.ecart(lg) + 2.0 * LigneRemontee.FunitelMarche.DEMI_CAISSE + 1.2
	var x0: float = R + 1.46 + JEU
	var x1: float = W - 0.30
	for sx in [-1.0, 1.0]:
		# (6 cm au-dessus du sol nivelé : on y monte de plain-pied, sans deux surfaces confondues)
		RemonteeKit.boite_en(n, Vector3(x1 - x0, 0.46, l), Vector3(sx * (x0 + x1) * 0.5, -0.17, zm), "beton")
		RemonteeKit.boite_en(n, Vector3(0.14, 0.04, l), Vector3(sx * (x0 + 0.09), 0.09, zm), "jaune_securite")


## Portiques d'acier en travers des deux voies, tous les 8 à 9 m, de za à zb.
static func _portiques(n: Node3D, W: float, y: float, za: float, zb: float, m: String) -> void:
	const HT: float = 1.7
	var np: int = maxi(1, int(round((zb - za) / 8.5)))
	for i in range(np + 1):
		var z: float = lerpf(za, zb, float(i) / np)
		for sx in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(1.2, 1.4, 1.2), Vector3(sx * W, -0.5, z), "beton")
			RemonteeKit.barre(n, Vector3(sx * W, 0.0, z), Vector3(sx * (W - 0.5), y, z), 0.24, m, 12)
		RemonteeKit.boite_en(n, Vector3(2.0 * W - 0.6, 0.26, 0.26), Vector3(0, y, z), m)
		RemonteeKit.boite_en(n, Vector3(2.0 * W - 4.6, 0.20, 0.20), Vector3(0, y + HT, z), m)
		for k in range(6):
			var x0: float = lerpf(-W + 0.5, W - 0.5, k / 6.0)
			var x1: float = lerpf(-W + 0.5, W - 0.5, (k + 1) / 6.0)
			var xm: float = clampf((x0 + x1) * 0.5, -W + 2.4, W - 2.4)
			RemonteeKit.poutre(n, Vector3(x0, y, z), Vector3(xm, y + HT, z), 0.12, 0.12, m)
			RemonteeKit.poutre(n, Vector3(xm, y + HT, z), Vector3(x1, y, z), 0.12, 0.12, m)


## Toit vitré des quais (photo aérienne) : grandes dalles sombres à traverses claires ; tout autour, sauf derrière, une
## poutre en treillis inclinée, plus large que le toit, qui se prolonge en pointe vers les poulies. « rond » : sans
## treillis, bord arrière coupé en trois pans.
static func _verriere(n: Node3D, m: String, W: float, y: float, za: float, zb: float, rond: bool) -> void:
	RemonteeKit.boite_en(n, Vector3(2.0 * W, 0.12, zb - za), Vector3(0, y, (za + zb) * 0.5), "panneau_solaire")
	var nt: int = maxi(3, int(round((zb - za) / 2.4)))
	for i in range(nt + 1):
		RemonteeKit.boite_en(n, Vector3(2.0 * W, 0.22, 0.09), Vector3(0, y, lerpf(za, zb, float(i) / nt)), "peinture_gris")
	for i in range(9):
		RemonteeKit.boite_en(n, Vector3(0.05, 0.19, zb - za), Vector3(lerpf(-W, W, i / 8.0), y, (za + zb) * 0.5), "peinture_gris")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(0.24, 0.30, zb - za), Vector3(sx * W, y, (za + zb) * 0.5), m)
		for z in [za + 1.4, (za + zb) * 0.5, zb - 0.4]:
			RemonteeKit.barre(n, Vector3(sx * (W - 0.4), y - 2.1, z), Vector3(sx * (W - 0.1), y, z), 0.12, m, 8)
	if rond:
		for k in range(3):
			RemonteeKit.boite_en(n, Vector3(2.0 * W * [0.92, 0.78, 0.55][k], 0.12, 0.9), Vector3(0, y, zb + 0.45 + 0.9 * k), "panneau_solaire")
			RemonteeKit.boite_en(n, Vector3(2.0 * W * [0.92, 0.78, 0.55][k], 0.22, 0.10), Vector3(0, y, zb + 0.9 + 0.9 * k), m)
		return
	const D: float = 2.0
	const B: float = 1.5
	var ze: float = zb + 8.0
	# membrures : intérieure au bord du toit, extérieure plus basse ; elles se rejoignent en pointe derrière
	for sx in [-1.0, 1.0]:
		RemonteeKit.poutre(n, Vector3(sx * (W + D), y - B, za - D), Vector3(sx * (W + D), y - B, zb), 0.26, 0.26, m)
		RemonteeKit.poutre(n, Vector3(sx * (W + D), y - B, zb), Vector3(sx * (W + 0.8), y - B * 0.5, ze), 0.26, 0.26, m)
		RemonteeKit.poutre(n, Vector3(sx * W, y, zb), Vector3(sx * (W + 0.8), y - B * 0.5, ze), 0.24, 0.24, m)
		var nk: int = int(round((zb - za) / 2.2))
		for k in range(nk):
			var z0: float = lerpf(za, zb, float(k) / nk)
			var z1: float = lerpf(za, zb, (k + 1.0) / nk)
			var zm: float = (z0 + z1) * 0.5
			RemonteeKit.poutre(n, Vector3(sx * W, y, z0), Vector3(sx * (W + D), y - B, zm), 0.13, 0.13, m)
			RemonteeKit.poutre(n, Vector3(sx * (W + D), y - B, zm), Vector3(sx * W, y, z1), 0.13, 0.13, m)
		RemonteeKit.poutre(n, Vector3(sx * W, y, za), Vector3(sx * (W + D), y - B, za - D), 0.2, 0.2, m)
		# appuis au sol, au droit de la membrure extérieure
		for z in [za + 3.0, zb - 2.0]:
			RemonteeKit.boite_en(n, Vector3(1.0, 1.4, 1.0), Vector3(sx * (W + D), -0.5, z), "beton")
			RemonteeKit.barre(n, Vector3(sx * (W + D), 0.0, z), Vector3(sx * (W + D), y - B, z), 0.17, m, 10)
	RemonteeKit.poutre(n, Vector3(-W - D, y - B, za - D), Vector3(W + D, y - B, za - D), 0.26, 0.26, m)
	RemonteeKit.boite_en(n, Vector3(2.0 * W, 0.30, 0.24), Vector3(0, y, za), m)
	var nx: int = int(round(2.0 * W / 2.2))
	for k in range(nx):
		var xa: float = lerpf(-W, W, float(k) / nx)
		var xb: float = lerpf(-W, W, (k + 1.0) / nx)
		RemonteeKit.poutre(n, Vector3(xa, y, za), Vector3((xa + xb) * 0.5, y - B, za - D), 0.13, 0.13, m)
		RemonteeKit.poutre(n, Vector3((xa + xb) * 0.5, y - B, za - D), Vector3(xb, y, za), 0.13, 0.13, m)


## Gare à l'air libre : portiques d'acier au-dessus des quais, poulies sur deux piles ou dans une coque sur poteaux.
static func _ouverte(lg: LigneRemontee, n: Node3D, f: Dictionary, aval: bool) -> void:
	var c: Dictionary = cotes(lg, aval)
	var R: float = c["R"]
	var W: float = c["W"]
	var m: String = f.get("charpente", "galva_pylone")
	var y: float = float(c["y_plafond"]) + 0.25
	_portiques(n, W, y, 1.0, lg.l_gare, m)
	for sx in [-1.0, 1.0]:
		for dx in [-1.0, 1.0]:
			RemonteeKit.boite_en(n, Vector3(0.16, 0.26, lg.l_gare + 1.0), Vector3(sx * (R + dx), float(c["y_plafond"]) + 0.12, lg.l_gare * 0.5 + 0.5), m)
	if lg.navette():
		_quais_navette(lg, n, R, W)
	if f.has("verriere"):
		_verriere(n, String(f["verriere"]), W, y + 2.3, -0.4, lg.l_gare + 1.4, bool(f.get("verriere_ronde", false)))
	if bool(f.get("vitres", false)):
		_sol(lg, n, f, 0.6, lg.l_gare + 0.9, R, W - 0.08)
		for sx in [-1.0, 1.0]:
			for s in _pans_vitres(c, lg):
				var lp: float = float(s[1]) - float(s[0])
				var zm: float = (float(s[0]) + float(s[1])) * 0.5
				RemonteeKit.boite_en(n, Vector3(0.14, 2.0, lp), Vector3(sx * W, 0.1, zm), "peinture_gris")
				RemonteeKit.boite_en(n, Vector3(0.05, y + 0.9, lp), Vector3(sx * W, 1.1 + (y + 0.9) * 0.5, zm), "vitre")
				var nm: int = maxi(1, int(round(lp / 1.8)))
				for i in range(nm + 1):
					RemonteeKit.boite_en(n, Vector3(0.12, y + 0.9, 0.07), Vector3(sx * W, 1.1 + (y + 0.9) * 0.5, lerpf(float(s[0]), float(s[1]), float(i) / nm)), m)
			RemonteeKit.boite_en(n, Vector3(0.14, 0.14, lg.l_gare + 0.6), Vector3(sx * W, 2.75, 0.6 + (lg.l_gare + 0.6) * 0.5), m)
	var zp: float = lg.l_gare + lg.recul_poulie(aval)
	var h: float = lg.H_CABLE_GARE
	if not bool(f.get("coque", false)):
		_piles(lg, n, aval, h - 0.7)
		return
	RemonteeKit.boite_en(n, Vector3(0.9, float(c["y_plafond"]) + 1.0, 0.9), Vector3(0, float(c["y_plafond"]) * 0.5 - 0.5, zp * 0.5 - 1.0), m)
	RemonteeKit.boite_en(n, Vector3(1.3, h, 2.6), Vector3(0, h * 0.5 - 1.3, zp), "beton")
	# coque à pans arrondis autour des poulies : profil en travers balayé dans la longueur, fermé aux bouts
	var xb: float = c["xm"]
	var prof: Array = [[xb - 1.0, h - 1.7], [xb - 0.2, h - 1.3], [xb + 0.2, h - 0.4], [xb + 0.2, h + 1.2], [xb - 0.2, h + 2.3], [xb - 1.2, h + 2.9]]
	var za: float = float(c["zf"]) - 0.6
	var zb: float = c["zs"]
	for sx in [-1.0, 1.0]:
		for i in range(prof.size() - 1):
			var a: Vector3 = Vector3(sx * float(prof[i][0]), prof[i][1], (za + zb) * 0.5)
			var b: Vector3 = Vector3(sx * float(prof[i + 1][0]), prof[i + 1][1], (za + zb) * 0.5)
			RemonteeKit.boite(n, Vector3(0.14, a.distance_to(b) + 0.06, zb - za), Transform3D(Basis(Vector3.BACK, -atan2(b.x - a.x, b.y - a.y)), (a + b) * 0.5), "blanc_plaque")
		# bandeau de vitres hautes sur le flanc
		var nv: int = 8
		for k in range(nv):
			var z: float = lerpf(za + 1.2, zb - 1.2, (k + 0.5) / nv)
			RemonteeKit.boite_en(n, Vector3(0.06, 1.0, (zb - za - 2.4) / nv - 0.18), Vector3(sx * (xb + 0.29), h + 0.55, z), "vitrage_sombre")
	RemonteeKit.boite_en(n, Vector3(2.0 * xb - 2.3, 0.14, zb - za), Vector3(0, h + 2.9, (za + zb) * 0.5), "blanc_plaque")
	RemonteeKit.boite_en(n, Vector3(2.0 * xb - 1.9, 0.14, zb - za), Vector3(0, h - 1.7, (za + zb) * 0.5), "blanc_plaque")
	RemonteeKit.boite_en(n, Vector3(2.0 * xb - 0.2, 3.9, 0.14), Vector3(0, h + 0.55, zb - 0.05), "blanc_plaque")
	# côté ligne : fermé au-dessus des câbles qui entrent
	RemonteeKit.boite_en(n, Vector3(2.0 * xb - 0.2, 1.2, 0.14), Vector3(0, h + 2.1, za + 0.05), "blanc_plaque")
	for sx in [-1.0, 1.0]:
		RemonteeKit.boite_en(n, Vector3(1.3, 0.8, 0.06), Vector3(sx * 2.2, h + 2.0, za - 0.05), "vitrage_sombre")
