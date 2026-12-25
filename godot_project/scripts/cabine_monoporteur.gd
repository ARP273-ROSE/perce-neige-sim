class_name CabineMonoporteur
extends RefCounted
## Cabines de téléphérique sur UN câble porteur, choisies par la fin de la livrée de la ligne :
##  « /lames »   : caisse grise à bas incliné, long chariot effilé en caisson, suspente en deux grandes lames cintrées ;
##  « /rivetee » : vieille caisse vitrée à ceinture de couleur, suspente pleine rivetée déportée au flanc, nacelle ;
##  « /courte »  : caisse vitrée à ceinture de couleur, chariot rouge enjambé par une suspente à quatre montants, nacelle.
## Formes dessinées d'après photos (libres ou de reportage, consultées le 25/12/2026, non reprises) ; aucune cote
## publiée : dimensions ESTIMÉES sur la place par personne (0,2 m²) et les rapports largeur / hauteur des photos.

const FORMES: Array = ["lames", "rivetee", "courte"]


static func forme(teinte: String) -> String:
	var k: int = teinte.rfind("/")
	var f: String = teinte.substr(k + 1) if k >= 0 else ""
	return f if f in FORMES else ""


## Caisse rapportée à celle du dessin (3,04 × 5,60 m) : 2,40 × 3,10 m pour 30 places, 2,50 × 4,60 m pour 56. ESTIMÉ.
static func echelle(teinte: String) -> Vector3:
	return {"rivetee": Vector3(0.79, 1.0, 0.554), "courte": Vector3(0.822, 1.0, 0.821)}.get(forme(teinte), Vector3.ONE)


## Du porteur au toit (m), à l'échelle de la caisse sur les photos. ESTIMÉ.
static func h_susp(teinte: String) -> float:
	return {"lames": 5.2, "rivetee": 3.0, "courte": 3.0}.get(forme(teinte), VehiculeRemontee.H_SUSP_TPH)


## Altitudes peintes en bout de la vieille caisse jaune (photo) : seulement sur une ligne qui part de là.
static func altitudes_peintes(teinte: String, aval: float) -> Array:
	return [1325, 1780] if forme(teinte) in ["rivetee", "courte"] and absf(aval - 1325.0) < 40.0 else []


## Détails de la caisse (repère : toit à y = 0), d'après photos : montants, encadrements, porte de secours en bout,
## dessous nervuré, pare-chocs, matériel de toit, feux, altitudes peintes.
static func habiller(cab: Node3D, f: String, altitudes: Array, miroir: bool) -> void:
	var y0: float = {"lames": -0.29, "rivetee": -0.12, "courte": -0.12}[f]
	var y1: float = {"lames": -1.66, "rivetee": -1.77, "courte": -1.53}[f]
	var ym: float = (y0 + y1) * 0.5
	var hv: float = y0 - y1
	var corps: String = {"lames": "peinture_gris", "rivetee": "jaune_securite", "courte": "noir_mat"}[f]
	for sz in [-1.0, 1.0]:
		# bouts
		if f == "lames":
			# (large cadre clair autour d'une seule grande vitre ; deux grilles et un feu sous elle)
			for sx in [-1.0, 1.0]:
				RemonteeKit.boite_en(cab, Vector3(0.16, hv + 0.06, 0.05), Vector3(sx * 1.36, ym, sz * 2.80), corps)
				RemonteeKit.boite_en(cab, Vector3(0.30, 0.13, 0.03), Vector3(sx * 0.98, -1.90, sz * 2.81), "noir_mat")
			for z_b in [y0 + 0.02, y1 - 0.02]:
				RemonteeKit.boite_en(cab, Vector3(2.80, 0.08, 0.05), Vector3(0, z_b, sz * 2.80), corps)
			RemonteeKit.boite_en(cab, Vector3(0.40, 0.10, 0.22), Vector3(-0.55, 0.12, sz * 2.45), "galva")
		else:
			# (porte de secours au milieu du bout, encadrée ; vitres cintrées de part et d'autre)
			for sx2 in [-1.0, 1.0]:
				RemonteeKit.boite_en(cab, Vector3(0.05, hv - 0.10, 0.03), Vector3(sx2 * 0.42, ym - 0.05, sz * 2.815), corps)
				RemonteeKit.boite_en(cab, Vector3(0.035, hv, 0.03), Vector3(sx2 * 1.22, ym, sz * 2.79), "noir_mat")
			RemonteeKit.boite_en(cab, Vector3(0.89, 0.05, 0.03), Vector3(0, y0 - 0.10, sz * 2.815), corps)
			for h in [0.35, 0.62]:
				RemonteeKit.barre(cab, Vector3(-1.25, y1 + h, sz * 2.70), Vector3(1.25, y1 + h, sz * 2.70), 0.016, "acier", 6)
			# pare-chocs de caoutchouc tout autour
			RemonteeKit.boite_en(cab, Vector3(2.60, 0.10, 0.06), Vector3(0, -2.37, sz * 2.82), "noir_mat")
		for sx3 in [-1.0, 1.0]:
			# flancs : montants à la couleur de la caisse, de part et d'autre de la baie de porte
			for z in ([1.02, 2.56] if f == "lames" else [1.02, 1.85, 2.52]):
				RemonteeKit.boite_en(cab, Vector3(0.05, hv + 0.04, 0.14 if f == "lames" else 0.05), Vector3(sx3 * 1.515, ym, sz * float(z)), corps)
			if f != "lames":
				RemonteeKit.boite_en(cab, Vector3(0.06, 0.10, 4.90 * 0.5 - 0.95), Vector3(sx3 * 1.53, -2.37, sz * 1.70), "noir_mat")
	for sx4 in [-1.0, 1.0]:
		# rail des portes au-dessus de la baie, gouttière
		RemonteeKit.boite_en(cab, Vector3(0.07, 0.07, 3.40), Vector3(sx4 * 1.555, -0.14, 0), "galva_pylone")
		RemonteeKit.boite_en(cab, Vector3(0.03, 0.03, 5.10), Vector3(sx4 * 1.46, 0.0, 0), "galva_pylone")
	# dessous : châssis en caissons sombres
	for x in [-0.90, -0.30, 0.30, 0.90]:
		RemonteeKit.boite_en(cab, Vector3(0.07, 0.07, 4.50), Vector3(x, -2.76, 0), "peinture_anthracite")
	for k in range(7):
		RemonteeKit.boite_en(cab, Vector3(2.20, 0.06, 0.06), Vector3(0, -2.755, -2.10 + 0.70 * k), "peinture_anthracite")
	RemonteeKit.boite_en(cab, Vector3(0.80, 0.03, 0.80), Vector3(0, -2.80, 0), "galva_pylone")
	# toit : cadre de service, coffre électrique, échelle couchée
	for sx5 in [-1.0, 1.0]:
		RemonteeKit.barre(cab, Vector3(sx5 * 1.15, 0.16, -1.05), Vector3(sx5 * 1.15, 0.16, 1.05), 0.022, "galva", 6)
		for z5 in [-1.05, 1.05]:
			RemonteeKit.barre(cab, Vector3(sx5 * 1.15, 0.0, z5), Vector3(sx5 * 1.15, 0.16, z5), 0.02, "galva", 6)
	RemonteeKit.boite_en(cab, Vector3(0.70, 0.26, 0.45), Vector3(-0.60, 0.15, 1.95), "peinture_gris")
	RemonteeKit.boite_en(cab, Vector3(0.36, 0.16, 0.30), Vector3(0.55, 0.10, 2.05), "galva_pylone")
	if altitudes.size() == 2:
		# (la plus basse d'un côté, la plus haute de l'autre, comme peint)
		for sz6 in [-1.0, 1.0]:
			for i in range(2):
				var t: MeshInstance3D = RemonteeKit.texte_fige(cab, str(altitudes[i]) + ("" if f == "rivetee" else " m"), 80,
					0.0030 if f == "rivetee" else 0.0018, Color(0.08, 0.08, 0.09) if f == "rivetee" else Color(0.92, 0.92, 0.90))
				t.visibility_range_end = 120.0
				t.position = Vector3((-0.90 if i == 0 else 0.90) * sz6, -2.06 if f == "rivetee" else -1.82, sz6 * 2.822)
				t.rotation.y = 0.0 if sz6 > 0.0 else PI
				if miroir:
					t.scale = Vector3(-1, 1, 1)


## Anneaux de la caisse : [profondeur sous le toit, demi-largeur, demi-longueur, rayon d'angle, bande].
static func profil(f: String) -> Array:
	var c: Array = []
	match f:
		"lames":
			c = [[0.00, 1.44, 2.70, 0.10, "toit"], [0.07, 1.50, 2.78, 0.12, "caisse"], [0.26, 1.52, 2.80, 0.12, "cadre"],
				[0.31, 1.52, 2.80, 0.12, "vitre"], [1.62, 1.52, 2.80, 0.12, "cadre"], [1.68, 1.52, 2.80, 0.12, "caisse"],
				[2.16, 1.51, 2.79, 0.12, "liseré"], [2.20, 1.50, 2.78, 0.12, "caisse"], [2.62, 1.40, 2.48, 0.10, "caisse"],
				[2.70, 1.34, 2.40, 0.10, ""]]
		"rivetee":
			c = [[0.00, 1.40, 2.66, 0.22, "caisse"], [0.09, 1.50, 2.78, 0.26, "cadre"], [0.14, 1.52, 2.80, 0.26, "vitre"],
				[1.74, 1.52, 2.80, 0.26, "cadre"], [1.78, 1.52, 2.80, 0.26, "caisse"], [2.30, 1.52, 2.80, 0.26, "liseré"],
				[2.40, 1.52, 2.80, 0.26, "caisse"], [2.62, 1.36, 2.62, 0.22, "caisse"], [2.70, 1.26, 2.52, 0.20, ""]]
		"courte":
			c = [[0.00, 1.42, 2.68, 0.20, "toit"], [0.08, 1.50, 2.78, 0.24, "cadre"], [0.14, 1.52, 2.80, 0.24, "vitre"],
				[1.50, 1.52, 2.80, 0.24, "cadre"], [1.55, 1.52, 2.80, 0.24, "caisse"], [2.34, 1.52, 2.80, 0.24, "liseré"],
				[2.43, 1.51, 2.79, 0.24, "caisse"], [2.62, 1.38, 2.64, 0.20, "caisse"], [2.70, 1.28, 2.54, 0.18, ""]]
	var out: Array = []
	for r in c:
		out.append([-float(r[0]), r[1], r[2], r[3], r[4]])
	return out


## Chariot et suspente ; `ch` : nœud du chariot, `v` : véhicule (origine sur le porteur, toit à −hs).
static func monter(v: VehiculeRemontee, ch: Node3D, f: String, hs: float) -> void:
	var c: float = v.cote_tph
	if c == 0.0:
		c = 1.0
	var y_toit: float = -hs - 0.06
	match f:
		"lames":
			_chariot(v, ch, c, 6, 0.17, 0.62, "peinture_gris", true)
			_lames(v, c, y_toit)
		"rivetee":
			_chariot(v, ch, c, 2, 0.19, 0.56, "peinture_anthracite", false)
			_rivetee(v, c, y_toit)
		"courte":
			_chariot(v, ch, c, 3, 0.18, 0.54, "cabine_rouge", false)
			_courte(v, c, y_toit)


## Une rangée de 2 × `paires` galets sur le porteur, par paires sur balanciers. Rien ne passe sous le câble dans l'axe
## (le sabot des pylônes l'y porte) : la charge descend par un longeron au flanc, côté suspente.
static func _chariot(v: VehiculeRemontee, ch: Node3D, c: float, paires: int, r: float, e: float, m: String, effile: bool) -> void:
	var yg: float = r + PyloneRemontee.R_CABLE
	var dl: float = float(paires) * e            # demi-longueur de la rangée
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	for k in range(paires):
		var z0: float = (k - (paires - 1) * 0.5) * 2.0 * e
		var pn: Node3D = v._paire_tph(ch, 0.0, z0, e)
		for sj in [-1.0, 1.0]:
			v._galet_tph(pn, Vector3(0, yg, sj * e * 0.5), r)
		for sf in [-1.0, 1.0]:
			RemonteeKit.boite_en(pn, Vector3(0.022, 0.12, e + 0.16), Vector3(sf * 0.125, yg + 0.02, 0), m)
		RemonteeKit.cylindre(pn, 0.045, 0.045, 0.32, Transform3D(ax, Vector3(0, yg + 0.02, 0)), "acier", 10)
	if effile:
		# caisson en fuseau, haut au milieu et fin aux deux bouts, de part et d'autre du câble (photos)
		for sf2 in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				RemonteeKit.caisson(ch, PackedVector3Array([Vector3(sf2 * 0.20, yg + 0.10, 0), Vector3(sf2 * 0.20, yg + 0.02, sz * (dl + 0.25))]),
					0.62, 0.20, 0.06, m, Vector3.RIGHT)
		RemonteeKit.boite_en(ch, Vector3(0.44, 0.05, dl * 1.1), Vector3(0, yg + r * 1.28 + 0.07, 0), m)
	else:
		for sp in [-1.0, 1.0]:
			for sf3 in [-1.0, 1.0]:
				RemonteeKit.boite_en(ch, Vector3(0.03, 0.20, dl * 0.75), Vector3(sf3 * 0.17, yg + 0.10, sp * dl * 0.5), m)
	for sl in ([-1.0, 1.0] if m == "cabine_rouge" else [c]):
		RemonteeKit.boite_en(ch, Vector3(0.10, 0.30, dl * 1.5), Vector3(sl * 0.27, yg - 0.06, 0), m)
	# frein de chariot, au-dessus du câble, en bout ; attaches des tracteurs sous le milieu
	RemonteeKit.boite_en(ch, Vector3(0.26, 0.20, 0.42), Vector3(0, yg + 0.04, -dl - 0.32), "peinture_anthracite")
	var yt: float = -Telepherique.Y_TRACTEUR_TPH
	RemonteeKit.boite_en(ch, Vector3(0.36, 0.09, 0.70), Vector3(c * 0.06, yt, 0), "acier")
	RemonteeKit.boite_en(ch, Vector3(0.06, yg - 0.06 - yt, 0.50), Vector3(c * 0.27, (yg - 0.06 + yt) * 0.5, 0), m)


## Axe d'articulation du bras au longeron du chariot.
static func _axe(v: VehiculeRemontee, c: float, x: float) -> void:
	RemonteeKit.cylindre(v, 0.07, 0.07, x - 0.16, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(c * (0.24 + (x - 0.16) * 0.5), 0.02, 0)), "acier", 14)


## Deux grandes lames cintrées : serrées en tête, écartées au toit et ramenées au-dessus de la caisse ; traverses ;
## petite nacelle de visite en tête.
static func _lames(v: VehiculeRemontee, c: float, y_toit: float) -> void:
	var m: String = "cabine_blanche"
	_axe(v, c, 0.62)
	RemonteeKit.boite_en(v, Vector3(0.26, 0.62, 0.66), Vector3(c * 0.52, -0.08, 0), m)
	var pied: Array = []
	for sz in [-1.0, 1.0]:
		var a: Vector3 = Vector3(c * 0.52, -0.30, sz * 0.24)
		var b1: Vector3 = Vector3(c * 1.05, lerpf(-0.30, y_toit, 0.40), sz * 0.55)
		var b2: Vector3 = Vector3(c * 1.10, y_toit + 0.35, sz * 1.15)
		var p: Vector3 = Vector3(c * 0.30, y_toit + 0.10, sz * 1.45)
		var arc: PackedVector3Array = PackedVector3Array()
		for k in range(17):
			var u: float = float(k) / 16.0
			var w: float = 1.0 - u
			arc.append(a * w * w * w + b1 * 3.0 * w * w * u + b2 * 3.0 * w * u * u + p * u * u * u)
		RemonteeKit.caisson(v, arc, 0.46, 0.72, 0.20, m, Vector3.BACK)
		# joints de tôle et boulons des pieds
		for kj in [4, 8, 12]:
			var tj: Vector3 = (arc[kj + 1] - arc[kj - 1]).normalized()
			RemonteeKit.boite(v, Vector3(lerpf(0.47, 0.73, float(kj) / 16.0), 0.02, 0.215), Transform3D(Basis(Vector3(tj.y, -tj.x, 0).normalized(), Vector3(tj.x, tj.y, 0).normalized(), Vector3.BACK), arc[kj]), "peinture_gris")
		for xb in [-0.12, 0.42]:
			RemonteeKit.cylindre(v, 0.05, 0.05, 0.06, Transform3D(Basis.IDENTITY, Vector3(c * xb, y_toit + 0.11, sz * 1.45)), "acier", 10)
		pied.append(arc)
		RemonteeKit.boite_en(v, Vector3(0.70, 0.12, 0.34), Vector3(c * 0.20, y_toit + 0.03, sz * 1.45), m)
	for k2 in [5, 8, 11]:
		var pa: Vector3 = (pied[0] as PackedVector3Array)[k2]
		var pb: Vector3 = (pied[1] as PackedVector3Array)[k2]
		for dx in [-0.16, 0.16]:
			RemonteeKit.barre(v, pa + Vector3(dx, 0, 0), pb + Vector3(dx, 0, 0), 0.032, m, 8)
	# échelons le long d'une lame
	for k3 in range(3, 13):
		var pe: Vector3 = (pied[1] as PackedVector3Array)[k3]
		RemonteeKit.barre(v, pe + Vector3(c * 0.34, 0, -0.10), pe + Vector3(c * 0.34, 0, 0.14), 0.014, "acier", 6)
	_nacelle(v, Vector3(c * 0.98, -0.62, 0), c)


## Mât plein à âme rivetée, déporté au flanc et coudé en tête vers le chariot ; nacelle de visite de l'autre côté.
static func _rivetee(v: VehiculeRemontee, c: float, y_toit: float) -> void:
	var m: String = "galva_pylone"
	_axe(v, c, 0.50)
	var arc: PackedVector3Array = PackedVector3Array([Vector3(c * 0.42, 0.06, 0), Vector3(c * 0.72, -0.52, 0), Vector3(c * 0.72, y_toit + 0.06, 0)])
	for i in range(2):
		RemonteeKit.caisson(v, PackedVector3Array([arc[i], arc[i + 1]]), 0.50, 0.50 if i == 0 else 0.62, 0.26, m, Vector3.RIGHT)
	RemonteeKit.boite_en(v, Vector3(0.30, 0.30, 0.52), arc[1], m)
	# rivets : deux files par face, le long du mât
	var n: int = int((arc[1].y - arc[2].y) / 0.16)
	for k in range(n):
		var y: float = arc[1].y - 0.10 - k * 0.16
		for sx in [-1.0, 1.0]:
			for z in [-0.20, 0.20]:
				RemonteeKit.boite_en(v, Vector3(0.02, 0.035, 0.035), Vector3(c * 0.72 + sx * 0.135, y, z), "acier")
	RemonteeKit.boite_en(v, Vector3(1.40, 0.12, 0.90), Vector3(c * 0.15, y_toit + 0.03, 0), m)
	_nacelle(v, Vector3(c * 1.24, -0.90, 0), c)


## Suspente à quatre montants clairs, accrochée des DEUX côtés du chariot (retour d'utilisateur du 25/12/2026) : elle
## enjambe le porteur, ce que permet une ligne sans pylône — aucun sabot à franchir ; nacelle au flanc.
static func _courte(v: VehiculeRemontee, c: float, y_toit: float) -> void:
	var m: String = "creme_suspente"
	for sx in [-1.0, 1.0]:
		_axe(v, sx, 0.58)
		RemonteeKit.boite_en(v, Vector3(0.16, 0.46, 1.10), Vector3(sx * 0.50, -0.02, 0), m)
		for sz in [-1.0, 1.0]:
			RemonteeKit.caisson(v, PackedVector3Array([Vector3(sx * 0.50, -0.20, sz * 0.45), Vector3(sx * 0.62, y_toit + 0.10, sz * 0.80)]),
				0.30, 0.38, 0.18, m, Vector3.RIGHT)
			RemonteeKit.boite_en(v, Vector3(0.40, 0.12, 0.44), Vector3(sx * 0.62, y_toit + 0.03, sz * 0.80), m)
		for u in [0.35, 0.70]:
			var y: float = lerpf(-0.20, y_toit, u)
			var dz: float = lerpf(0.45, 0.80, u)
			var x: float = sx * lerpf(0.50, 0.62, u)
			RemonteeKit.barre(v, Vector3(x, y, -dz), Vector3(x, y, dz), 0.035, m, 8)
	# traverses d'un côté à l'autre, loin sous les tracteurs
	for u2 in [0.35, 0.70]:
		var y2: float = lerpf(-0.20, y_toit, u2)
		var x2: float = lerpf(0.50, 0.62, u2)
		for sz2 in [-1.0, 1.0]:
			RemonteeKit.barre(v, Vector3(-x2, y2, sz2 * lerpf(0.45, 0.80, u2)), Vector3(x2, y2, sz2 * lerpf(0.45, 0.80, u2)), 0.035, m, 8)
	_nacelle(v, Vector3(c * 1.00, -0.90, 0), c)


## Nacelle de visite : caillebotis, montants et lisses, ouverte côté bras.
static func _nacelle(v: VehiculeRemontee, p: Vector3, c: float) -> void:
	RemonteeKit.boite_en(v, Vector3(0.60, 0.04, 0.90), p, "galva")
	var xe: float = p.x + c * 0.28
	for z in [-0.43, 0.43]:
		RemonteeKit.barre(v, Vector3(xe, p.y, z), Vector3(xe, p.y + 1.05, z), 0.018, "galva", 6)
		RemonteeKit.barre(v, Vector3(p.x - c * 0.28, p.y + 1.05, z), Vector3(xe, p.y + 1.05, z), 0.018, "galva", 6)
	for h in [0.55, 1.05]:
		RemonteeKit.barre(v, Vector3(xe, p.y + h, -0.43), Vector3(xe, p.y + h, 0.43), 0.018, "galva", 6)
