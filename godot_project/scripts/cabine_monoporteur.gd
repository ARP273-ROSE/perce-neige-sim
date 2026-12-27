class_name CabineMonoporteur
extends RefCounted
## Cabines de téléphérique sur UN câble porteur, choisies par la fin de la livrée de la ligne :
##  « /lames »   : caisse grise à bas incliné, long chariot effilé en caisson, suspente en deux grandes lames cintrées ;
##  « /rivetee » : vieille caisse vitrée à ceinture de couleur, suspente pleine rivetée déportée au flanc, nacelle ;
##  « /courte »  : caisse vitrée à ceinture de couleur, chariot rouge enjambé par une suspente à quatre montants, nacelle.
## Formes dessinées d'après photos (libres ou de reportage, consultées le 25/12/2026, non reprises) ; aucune cote
## publiée : dimensions ESTIMÉES sur la place par personne (0,2 m²) et les rapports largeur / hauteur des photos.
## Sancy (reportages consultés le 26/12/2026, non repris) : chariot à HUIT galets sur le porteur unique, deux câbles
## tracteurs ; « /courte » : chariot bordeaux, suspente en treillis clair à quatre membrures qui enjambe le chariot
## (ligne sans pylône), nacelle de visite en cage et échelle, amortisseur d'oscillations ; « /rivetee » : chariot bleu,
## mât plein riveté au flanc (un pylône à franchir), échelle. Cotes ESTIMÉES sur les photos.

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
	# (« courte » : 3,0 m jusqu'au 26/12/2026 ; retour d'utilisateur du 25/12 : « bras un peu courts » — treillis de 3,3 m)
	return {"lames": 5.2, "rivetee": 3.0, "courte": 3.3}.get(forme(teinte), VehiculeRemontee.H_SUSP_TPH)


## Masse à vide (kg) de l'équipage mobile — chariot, suspente et caisse — quand elle est publiée ; 0 : inconnue (le
## téléphérique garde sa masse par défaut). « /rivetee » (ancien téléphérique du Sancy, 1936, 30 places) : 1 056 kg,
## dont 406 pour le chariot à huit galets d'alliage léger et 495 pour la caisse d'aluminium (reportage consulté le
## 27/12/2026 ; le reste, 155 kg, est la suspente de duralumin).
static func masse_vide(teinte: String) -> float:
	return 1056.0 if forme(teinte) == "rivetee" else 0.0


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
			# (rivetée : porte de secours au milieu du bout, encadrée ; vitres cintrées de part et d'autre. Courte,
			# photos : deux vitres et un meneau au milieu)
			for sx2 in [-1.0, 1.0]:
				if f == "courte":
					RemonteeKit.boite_en(cab, Vector3(0.06, hv, 0.03), Vector3(0, ym, sz * 2.815), corps)
				else:
					RemonteeKit.boite_en(cab, Vector3(0.05, hv - 0.10, 0.03), Vector3(sx2 * 0.42, ym - 0.05, sz * 2.815), corps)
				RemonteeKit.boite_en(cab, Vector3(0.035, hv, 0.03), Vector3(sx2 * 1.22, ym, sz * 2.79), "noir_mat")
			if f != "courte":
				RemonteeKit.boite_en(cab, Vector3(0.89, 0.05, 0.03), Vector3(0, y0 - 0.10, sz * 2.815), corps)
			for h in [0.35, 0.62]:
				RemonteeKit.barre(cab, Vector3(-1.25, y1 + h, sz * 2.70), Vector3(1.25, y1 + h, sz * 2.70), 0.016, "acier", 6)
			# pare-chocs de caoutchouc tout autour
			RemonteeKit.boite_en(cab, Vector3(2.60, 0.10, 0.06), Vector3(0, -2.37, sz * 2.82), "noir_mat")
		for sx3 in [-1.0, 1.0]:
			# flancs : montants à la couleur de la caisse, de part et d'autre de la baie de porte
			if f == "rivetee":
				# (photos : montant de porte à la couleur de la caisse ; au-delà, une grande vitre à cadre sombre, un
				# meneau fin et une traverse à mi-hauteur — les trois montants jaunes de part et d'autre faisaient cage)
				RemonteeKit.boite_en(cab, Vector3(0.05, hv + 0.04, 0.06), Vector3(sx3 * 1.515, ym, sz * 1.02), corps)
				for z_m in [1.80, 2.50]:
					RemonteeKit.boite_en(cab, Vector3(0.03, hv, 0.03), Vector3(sx3 * 1.52, ym, sz * float(z_m)), "noir_mat")
				RemonteeKit.boite_en(cab, Vector3(0.03, 0.03, 1.50), Vector3(sx3 * 1.52, ym + hv * 0.5 - 0.02, sz * 1.77), "noir_mat")
			else:
				for z in ([1.02, 2.56] if f == "lames" else [1.02, 1.85, 2.52]):
					RemonteeKit.boite_en(cab, Vector3(0.05, hv + 0.04, 0.14 if f == "lames" else 0.05), Vector3(sx3 * 1.515, ym, sz * float(z)), corps)
			if f != "lames":
				RemonteeKit.boite_en(cab, Vector3(0.06, 0.10, 4.90 * 0.5 - 0.95), Vector3(sx3 * (1.47 if f == "rivetee" else 1.53), -2.37, sz * 1.70), "noir_mat")
	for sx4 in [-1.0, 1.0]:
		# rail des portes au-dessus de la baie, gouttière
		RemonteeKit.boite_en(cab, Vector3(0.07, 0.07, 3.40), Vector3(sx4 * 1.555, -0.14, 0), "galva_pylone")
		RemonteeKit.boite_en(cab, Vector3(0.03, 0.03, 5.10), Vector3(sx4 * 1.46, 0.0, 0), "galva_pylone")
	# dessous : châssis en caissons, sombres ou crème (courte : grille claire sous le plancher, photos)
	var m_dessous: String = "creme_suspente" if f == "courte" else "peinture_anthracite"
	for x in [-0.90, -0.30, 0.30, 0.90]:
		RemonteeKit.boite_en(cab, Vector3(0.07, 0.07, 4.50), Vector3(x, -2.76, 0), m_dessous)
	for k in range(7):
		RemonteeKit.boite_en(cab, Vector3(2.20, 0.06, 0.06), Vector3(0, -2.755, -2.10 + 0.70 * k), m_dessous)
	if f == "courte":
		# toit de tôle d'aluminium à trappe vitrée ; dedans : soubassement d'aluminium sous les vitres, colonnes et
		# barres de maintien à pommeaux noirs en travers, de part et d'autre du passage des portes (photos)
		RemonteeKit.boite_en(cab, Vector3(0.95, 0.03, 0.95), Vector3(0.0, 0.015, -1.55), "vitre_teintee")
		for sz7 in [-1.0, 1.0]:
			RemonteeKit.boite_en(cab, Vector3(2.70, 0.86, 0.02), Vector3(0, y1 - 0.47, sz7 * 2.70), "alu_pince")
			for sx7 in [-1.0, 1.0]:
				RemonteeKit.boite_en(cab, Vector3(0.02, 0.86, 1.55), Vector3(sx7 * 1.43, y1 - 0.47, sz7 * 1.90), "alu_pince")
				RemonteeKit.barre(cab, Vector3(sx7 * 0.62, -2.56, sz7 * 1.10), Vector3(sx7 * 0.62, -0.20, sz7 * 1.10), 0.024, "alu_pince", 8)
			for h7 in [-1.05, -1.45]:
				RemonteeKit.barre(cab, Vector3(-1.40, h7, sz7 * 1.10), Vector3(1.40, h7, sz7 * 1.10), 0.018, "alu_pince", 6)
				for x7 in [-1.0, -0.62, 0.62, 1.0]:
					RemonteeKit.cylindre(cab, 0.035, 0.035, 0.05, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x7, h7, sz7 * 1.10)), "noir_mat", 8)
	var veh: VehiculeRemontee = cab.get_parent() as VehiculeRemontee
	if f != "lames" and veh != null:
		# numéro de la cabine, en bout, sous la vitre (cabines 1 et 2 : reportage)
		# (posé par véhicule, hors du modèle partagé : VehiculeRemontee._numero)
		for sz8 in [-1.0, 1.0]:
			veh._numero(cab, str(veh.numero), Vector3(0, -2.20, sz8 * 2.822), 0.0 if sz8 > 0.0 else PI, 80, 0.0030,
				Color(0.08, 0.08, 0.09) if f == "rivetee" else Color(0.92, 0.92, 0.90), 0.0, "%d")
	if altitudes.size() == 2 and f == "rivetee":
		# nom du lieu en lettres sombres sur le bas des flancs (photos ; nom de commune, aucun logo)
		for sx9 in [-1.0, 1.0]:
			var tl: MeshInstance3D = RemonteeKit.texte_fige(cab, "LE MONT-DORE", 80, 0.0030, Color(0.08, 0.08, 0.09))
			tl.visibility_range_end = 120.0
			tl.position = Vector3(sx9 * 1.512, -2.02, 0.0)
			tl.rotation.y = sx9 * PI * 0.5
			if miroir:
				tl.scale = Vector3(-1, 1, 1)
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
				[1.74, 1.52, 2.80, 0.26, "cadre"], [1.78, 1.52, 2.80, 0.26, "caisse"], [2.30, 1.46, 2.80, 0.26, "liseré"],
				[2.40, 1.45, 2.80, 0.26, "caisse"], [2.62, 1.36, 2.62, 0.22, "caisse"], [2.70, 1.26, 2.52, 0.20, ""]]
		"courte":
			c = [[0.00, 1.42, 2.68, 0.20, "toit"], [0.08, 1.50, 2.78, 0.24, "cadre"], [0.14, 1.52, 2.80, 0.24, "vitre"],
				[1.50, 1.52, 2.80, 0.24, "cadre"], [1.55, 1.52, 2.80, 0.24, "caisse"], [2.34, 1.47, 2.75, 0.24, "liseré"],
				[2.43, 1.46, 2.74, 0.24, "caisse"], [2.62, 1.38, 2.64, 0.20, "caisse"], [2.70, 1.28, 2.54, 0.18, ""]]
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
			_chariot_huit(v, ch, c, "bleu_chariot", false)
			_rivetee(v, c, y_toit)
		"courte":
			_chariot_huit(v, ch, c, "bordeaux_sancy", true)
			_treillis(v, c, y_toit)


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
	# échelle du toit à la nacelle, contre le mât (photo)
	for ze in [-0.17, 0.17]:
		RemonteeKit.barre(v, Vector3(c * 0.90, y_toit + 0.06, 0.45 + ze), Vector3(c * 0.90, -0.90, 0.45 + ze), 0.015, "galva", 6)
	for ke in range(1, int((-0.90 - y_toit) / 0.28) + 1):
		RemonteeKit.barre(v, Vector3(c * 0.90, y_toit + 0.06 + ke * 0.28, 0.28), Vector3(c * 0.90, y_toit + 0.06 + ke * 0.28, 0.62), 0.011, "galva", 5)


## Galet à voile plein gris, boulonné, joues de part et d'autre de la gorge (photos) ; `r` : fond de gorge.
static func _galet_voile(v: VehiculeRemontee, pere: Node3D, p: Vector3, r: float) -> void:
	var gn: Node3D = Node3D.new()
	gn.name = "GaletChariot"
	gn.position = p
	gn.set_meta("r", r)
	pere.add_child(gn)
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	RemonteeKit.cylindre(gn, r, r, 0.060, Transform3D(ax, Vector3.ZERO), "noir_mat", 20)
	for sg in [-1.0, 1.0]:
		RemonteeKit.cylindre(gn, r * 1.24, r * 1.24, 0.016, Transform3D(ax, Vector3(sg * 0.036, 0, 0)), "peinture_gris", 24)
		RemonteeKit.cylindre(gn, r * 0.40, r * 0.40, 0.022, Transform3D(ax, Vector3(sg * 0.050, 0, 0)), "acier", 12)
		# (boulons du voile : la rotation du galet se voit)
		for k in range(6):
			var a: float = TAU * k / 6.0 + 0.2
			RemonteeKit.cylindre(gn, r * 0.08, r * 0.08, 0.012, Transform3D(ax, Vector3(sg * 0.048, cos(a) * r * 0.78, sin(a) * r * 0.78)), "acier_noir", 6)
	v._galets_roul.append(gn)


## Chariot des téléphériques du Sancy (photos) : huit galets par paires sur quatre balanciers, deux demi-chariots en
## caisson de part et d'autre d'une tête centrale où s'articule la suspente ; plaques de bout et butoir, freins de
## chariot (mâchoires sur le porteur, leviers noirs), attache et culots des deux tracteurs sous la tête. `enjambe` :
## la tête descend des deux côtés du porteur (ligne sans pylône) ; sinon d'un seul, côté suspente. Galets Ø 0,31 m hors
## joues au pas de 0,36 m, chariot de 3,3 m : ESTIMÉS sur les photos (un dixième de la longueur par galet).
## Retour d'utilisateur du 26/12/2026 (« le chariot à améliorer ») : la poutre cachait les galets à mi-hauteur et
## n'était qu'une boîte. Elle est en fuseau (haute à la tête, fine aux bouts : photo prise sous le chariot), posée
## AU-DESSUS des galets qu'on voit entiers ; chaque balancier pend à sa chape par un axe apparent ; garde-câbles
## et racleurs aux deux bouts ; frein de chariot avec sa centrale jaune, ses vérins et sa manivelle noire ; chapes et
## axes des culots des tracteurs ; écrou et couronne de boulons de l'axe de la suspente. Cotes ESTIMÉES.
static func _chariot_huit(v: VehiculeRemontee, ch: Node3D, c: float, m: String, enjambe: bool) -> void:
	var r: float = 0.125
	var e: float = 0.36
	var yg: float = r + PyloneRemontee.R_CABLE
	var ax: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var flancs: Array = [-1.0, 1.0] if enjambe else [c]
	var y_bas: float = yg + 0.125                 # dessous des longerons : les joues des galets (r × 1,24) passent juste dessous
	var h_tete: float = 0.40                      # hauteur de la poutre à la tête, et au bout
	var h_bout: float = 0.17
	for z0 in [-1.20, -0.52, 0.52, 1.20]:
		var pn: Node3D = v._paire_tph(ch, 0.0, z0, e)
		for sj in [-1.0, 1.0]:
			_galet_voile(v, pn, Vector3(0, yg, sj * e * 0.5), r)
			# axe du galet, tête apparente de chaque côté du balancier
			RemonteeKit.cylindre(pn, 0.026, 0.026, 0.25, Transform3D(ax, Vector3(0, yg, sj * e * 0.5)), "acier_noir", 8)
		for sf in [-1.0, 1.0]:
			# flasque du balancier : à hauteur des axes des galets, relevée au milieu vers son pivot
			RemonteeKit.boite_en(pn, Vector3(0.018, 0.085, e + 0.16), Vector3(sf * 0.100, yg, 0), m)
			RemonteeKit.boite_en(pn, Vector3(0.018, 0.13, 0.15), Vector3(sf * 0.100, yg + 0.085, 0), m)
		RemonteeKit.cylindre(pn, 0.034, 0.034, 0.30, Transform3D(ax, Vector3(0, yg + 0.105, 0)), "acier", 10)
		# chape qui descend du longeron, de part et d'autre du balancier, et l'écrou de son axe
		for sf4 in [-1.0, 1.0]:
			RemonteeKit.boite_en(ch, Vector3(0.022, 0.15, 0.17), Vector3(sf4 * 0.128, y_bas - 0.045, z0), m)
			RemonteeKit.cylindre(ch, 0.052, 0.052, 0.022, Transform3D(ax, Vector3(sf4 * 0.150, yg + 0.105, z0)), "acier_noir", 6)
	for sp in [-1.0, 1.0]:
		# demi-chariot : deux longerons en fuseau et leur semelle, au-dessus des galets
		var z_t: float = sp * 0.22
		var z_b: float = sp * 1.60
		for sf2 in [-1.0, 1.0]:
			RemonteeKit.caisson(ch, PackedVector3Array([Vector3(sf2 * 0.145, y_bas + h_tete * 0.5, z_t), Vector3(sf2 * 0.145, y_bas + h_bout * 0.5, z_b)]),
				h_tete, h_bout, 0.035, m, Vector3.RIGHT)
			for kb in range(6):
				var ub: float = (0.10 + 0.16 * kb)
				var zb: float = lerpf(z_t, z_b, ub)
				RemonteeKit.cylindre(ch, 0.015, 0.015, 0.02, Transform3D(ax, Vector3(sf2 * 0.168, y_bas + 0.035, zb)), "acier", 6)
				RemonteeKit.cylindre(ch, 0.015, 0.015, 0.02, Transform3D(ax, Vector3(sf2 * 0.168, y_bas + lerpf(h_tete, h_bout, ub) - 0.035, zb)), "acier", 6)
			# raidisseurs verticaux, au droit des chapes
			for zr in [0.52, 1.20]:
				var ur: float = (zr - 0.22) / 1.38
				RemonteeKit.boite_en(ch, Vector3(0.014, lerpf(h_tete, h_bout, ur) - 0.02, 0.05), Vector3(sf2 * 0.168, y_bas + lerpf(h_tete, h_bout, ur) * 0.5, sp * zr), m)
		RemonteeKit.caisson(ch, PackedVector3Array([Vector3(0, y_bas + h_tete, z_t), Vector3(0, y_bas + h_bout, z_b)]), 0.03, 0.03, 0.325, m, Vector3.RIGHT)
		# plaque de bout et butoir (il vient sur l'amortisseur de fin de voie de la gare)
		RemonteeKit.boite_en(ch, Vector3(0.38, h_bout + 0.10, 0.04), Vector3(0, y_bas + h_bout * 0.5 - 0.02, sp * 1.62), m)
		RemonteeKit.boite_en(ch, Vector3(0.16, 0.12, 0.07), Vector3(0, y_bas + h_bout * 0.5, sp * 1.67), "orange_sabot" if sp < 0.0 else "noir_mat")
		# garde-câble : deux joues qui descendent de part et d'autre du porteur (rien dessous dans l'axe : le sabot) ;
		# racleur de givre incliné devant le premier galet
		for sg in [-1.0, 1.0]:
			RemonteeKit.boite_en(ch, Vector3(0.014, y_bas + 0.075, 0.13), Vector3(sg * 0.062, (y_bas - 0.075) * 0.5, sp * 1.53), m)
			RemonteeKit.cylindre(ch, 0.014, 0.014, 0.02, Transform3D(ax, Vector3(sg * 0.074, -0.04, sp * 1.53)), "acier", 6)
		RemonteeKit.boite(ch, Vector3(0.10, 0.012, 0.13), Transform3D(Basis(Vector3.RIGHT, sp * 0.6), Vector3(0, 0.085, sp * 1.50)), "acier")
		# frein de chariot : mâchoires de part et d'autre du porteur, au-dessus du sabot ; levier noir et sa tringle
		for sm in [-1.0, 1.0]:
			RemonteeKit.boite_en(ch, Vector3(0.045, 0.11, 0.30), Vector3(sm * 0.060, 0.015, sp * 0.26), "peinture_anthracite")
			RemonteeKit.boite_en(ch, Vector3(0.012, 0.09, 0.26), Vector3(sm * 0.034, 0.015, sp * 0.26), "laiton")        # garniture
		for sl in flancs:
			var pl: Vector3 = Vector3(sl * 0.190, yg + 0.14, sp * 0.33)
			RemonteeKit.cylindre(ch, 0.05, 0.05, 0.04, Transform3D(ax, pl), "noir_mat", 10)
			RemonteeKit.barre(ch, pl, pl + Vector3(0, 0.22, sp * 0.10), 0.02, "noir_mat", 6)
			RemonteeKit.cylindre(ch, 0.035, 0.035, 0.05, Transform3D(ax, pl + Vector3(0, 0.22, sp * 0.10)), "noir_mat", 8)
			RemonteeKit.barre(ch, pl + Vector3(0, -0.06, 0), Vector3(sl * 0.190, yg + 0.06, sp * 1.50), 0.010, "acier", 5)
		# vérin du frein, couché sur la semelle : corps sombre, tige claire, chape au bout
		var va: Vector3 = Vector3(0, y_bas + h_tete + 0.06, sp * 0.26)
		var vb: Vector3 = Vector3(0, y_bas + lerpf(h_tete, h_bout, 0.34) + 0.06, sp * 0.70)
		RemonteeKit.barre(ch, va, va.lerp(vb, 0.66), 0.042, "peinture_anthracite", 10)
		RemonteeKit.barre(ch, va.lerp(vb, 0.66), vb, 0.018, "acier", 6)
		RemonteeKit.boite_en(ch, Vector3(0.07, 0.09, 0.05), vb + Vector3(0, -0.02, 0), m)
	# tête centrale, au-dessus du porteur ; sa centrale hydraulique jaune (photo) et l'accumulateur
	RemonteeKit.boite_en(ch, Vector3(0.37, h_tete + 0.125, 0.50), Vector3(0, yg + (h_tete + 0.125) * 0.5, 0), m)
	RemonteeKit.boite_en(ch, Vector3(0.26, 0.15, 0.30), Vector3(0, y_bas + h_tete + 0.075, 0), "jaune_securite")
	RemonteeKit.cylindre(ch, 0.035, 0.035, 0.22, Transform3D(ax, Vector3(0, y_bas + h_tete + 0.185, 0.06)), "acier_noir", 10)
	# manivelle noire du frein (desserrage à la main), au flanc de la tête, côté nacelle de visite
	var pm: Vector3 = Vector3(c * 0.200, y_bas + h_tete - 0.11, 0.0)
	RemonteeKit.cylindre(ch, 0.022, 0.022, 0.10, Transform3D(ax, pm + Vector3(c * 0.04, 0, 0)), "acier", 8)
	RemonteeKit.barre(ch, pm + Vector3(c * 0.09, 0, 0), pm + Vector3(c * 0.09, 0.03, 0.15), 0.014, "noir_mat", 6)
	RemonteeKit.cylindre(ch, 0.020, 0.020, 0.10, Transform3D(ax, pm + Vector3(c * 0.14, 0.03, 0.15)), "noir_mat", 8)
	var yt: float = -Telepherique.Y_TRACTEUR_TPH
	for sl2 in flancs:
		# flasque qui descend au flanc du porteur : palier de l'axe de la suspente (moyeu clair), puis l'attache
		RemonteeKit.boite_en(ch, Vector3(0.04, yg + 0.20 - (yt - 0.07), 0.46), Vector3(sl2 * 0.20, (yg + 0.20 + yt - 0.07) * 0.5, 0), m)
		RemonteeKit.cylindre(ch, 0.115, 0.115, 0.05, Transform3D(ax, Vector3(sl2 * 0.235, 0.02, 0)), "cabine_blanche", 16)
		RemonteeKit.cylindre(ch, 0.05, 0.05, 0.07, Transform3D(ax, Vector3(sl2 * 0.25, 0.02, 0)), "acier", 10)
		for kc in range(8):
			var ac: float = TAU * kc / 8.0
			RemonteeKit.cylindre(ch, 0.012, 0.012, 0.016, Transform3D(ax, Vector3(sl2 * 0.264, 0.02 + cos(ac) * 0.088, sin(ac) * 0.088)), "acier_noir", 6)
		# nervures de la flasque
		for zn in [-0.19, 0.19]:
			RemonteeKit.boite_en(ch, Vector3(0.05, yg + 0.10 - yt, 0.016), Vector3(sl2 * 0.225, (yg + 0.10 + yt) * 0.5, zn), m)
	# attache des deux tracteurs sous la tête : mordaches, chapes et leurs axes, culots coniques de part et d'autre
	RemonteeKit.boite_en(ch, Vector3(0.44, 0.10, 0.44), Vector3(0.0 if enjambe else c * 0.02, yt, 0), m)
	for xt in [-Telepherique.E_TRACTEURS, Telepherique.E_TRACTEURS]:
		for st in [-1.0, 1.0]:
			RemonteeKit.cylindre(ch, 0.026, 0.05, 0.34, Transform3D(Basis(Vector3.RIGHT, st * PI * 0.5), Vector3(xt, yt, st * 0.39)), "acier", 10)
			RemonteeKit.boite_en(ch, Vector3(0.085, 0.13, 0.07), Vector3(xt, yt, st * 0.245), "acier_noir")
			RemonteeKit.cylindre(ch, 0.016, 0.016, 0.17, Transform3D(Basis.IDENTITY, Vector3(xt, yt, st * 0.245)), "acier", 6)


## Suspente en treillis du Sancy (photos) : quatre membrures claires, serrées en tête de part et d'autre du chariot,
## écartées jusqu'au toit ; ceintures, croix de Saint-André sur les flancs, plancher à mi-hauteur ; elle ENJAMBE le
## porteur et les deux tracteurs (retour d'utilisateur du 25/12/2026 : accrochée des deux côtés du chariot), ce que
## permet une ligne sans pylône. Rien ne traverse au-dessus de 1 m sous le porteur : les tracteurs y passent.
## Nacelle de visite en cage, côté aval, et son échelle ; amortisseur d'oscillations en tête.
static func _treillis(v: VehiculeRemontee, c: float, y_toit: float) -> void:
	var m: String = "galva_pylone"
	var y0: float = -0.20
	var yb: float = y_toit + 0.10
	var pt: Callable = func(sx: float, sz: float, u: float) -> Vector3:
		return Vector3(sx * lerpf(0.33, 0.60, u), lerpf(y0, yb, u), sz * lerpf(0.20, 0.98, u))
	var niv: Array = [0.0, 0.36, 0.68, 1.0]
	for sx in [-1.0, 1.0]:
		_axe(v, sx, 0.42)
		RemonteeKit.boite_en(v, Vector3(0.045, 0.50, 0.54), Vector3(sx * 0.33, -0.05, 0), m)
		for sz in [-1.0, 1.0]:
			RemonteeKit.caisson(v, PackedVector3Array([pt.call(sx, sz, 0.0), pt.call(sx, sz, 1.0)]), 0.09, 0.09, 0.09, m, Vector3.RIGHT)
			RemonteeKit.boite_en(v, Vector3(0.26, 0.10, 0.26), Vector3(sx * 0.60, y_toit + 0.05, sz * 0.98), m)
		for k in range(3):
			# flanc : ceinture basse du panneau et croix de Saint-André
			var u0: float = niv[k]
			var u1: float = niv[k + 1]
			RemonteeKit.barre(v, pt.call(sx, -1.0, u1), pt.call(sx, 1.0, u1), 0.026, m, 6)
			RemonteeKit.barre(v, pt.call(sx, -1.0, u0), pt.call(sx, 1.0, u1), 0.017, m, 5)
			RemonteeKit.barre(v, pt.call(sx, 1.0, u0), pt.call(sx, -1.0, u1), 0.017, m, 5)
			# goussets aux nœuds
			for sz2 in [-1.0, 1.0]:
				RemonteeKit.boite_en(v, Vector3(0.012, 0.16, 0.16), (pt.call(sx, sz2, u1) as Vector3) + Vector3(sx * 0.05, 0.02, -sz2 * 0.03), m)
	for sz3 in [-1.0, 1.0]:
		for k2 in range(1, 4):
			RemonteeKit.barre(v, pt.call(-1.0, sz3, niv[k2]), pt.call(1.0, sz3, niv[k2]), 0.026, m, 6)
		for k3 in range(1, 3):
			var s: float = sz3 if k3 == 1 else -sz3
			RemonteeKit.barre(v, pt.call(-s, sz3, niv[k3]), pt.call(s, sz3, niv[k3 + 1]), 0.017, m, 5)
	# plancher de visite à mi-hauteur, dans le treillis
	var pm: Vector3 = pt.call(1.0, 1.0, niv[2])
	RemonteeKit.boite_en(v, Vector3(2.0 * pm.x - 0.10, 0.03, 2.0 * pm.z - 0.10), Vector3(0, pm.y + 0.03, 0), "caillebotis")
	# nacelle en cage, hors du treillis, plancher au niveau de la première ceinture ; échelle depuis le toit
	var pc: Vector3 = pt.call(1.0, 1.0, niv[1])
	var z0: float = pc.z + 0.04
	var z1: float = z0 + 0.72
	RemonteeKit.boite_en(v, Vector3(0.92, 0.04, z1 - z0), Vector3(0, pc.y, (z0 + z1) * 0.5), "caillebotis")
	for sx2 in [-1.0, 1.0]:
		for z in [z0, z1]:
			RemonteeKit.barre(v, Vector3(sx2 * 0.45, pc.y, z), Vector3(sx2 * 0.45, pc.y + 1.05, z), 0.018, "galva", 6)
		for h in [0.10, 0.55, 1.05]:
			RemonteeKit.barre(v, Vector3(sx2 * 0.45, pc.y + h, z0), Vector3(sx2 * 0.45, pc.y + h, z1), 0.016, "galva", 6)
		# échelle
		RemonteeKit.barre(v, Vector3(sx2 * 0.20, y_toit, z1 + 0.34), Vector3(sx2 * 0.20, pc.y + 0.90, z1 + 0.04), 0.016, "galva", 6)
	for h2 in [0.10, 0.55, 1.05]:
		RemonteeKit.barre(v, Vector3(-0.45, pc.y + h2, z1), Vector3(-0.20, pc.y + h2, z1), 0.016, "galva", 6)
		RemonteeKit.barre(v, Vector3(0.20, pc.y + h2, z1), Vector3(0.45, pc.y + h2, z1), 0.016, "galva", 6)
	var n_e: int = int((pc.y - y_toit) / 0.28)
	for ke in range(1, n_e + 1):
		var ue: float = float(ke) * 0.28 / (pc.y + 0.90 - y_toit)
		var ze: float = lerpf(z1 + 0.34, z1 + 0.04, ue)
		RemonteeKit.barre(v, Vector3(-0.20, y_toit + ke * 0.28, ze), Vector3(0.20, y_toit + ke * 0.28, ze), 0.012, "galva", 5)
	# amortisseur d'oscillations, de la tête du chariot à la première ceinture (corps noir, tige claire)
	var a0: Vector3 = Vector3(c * 0.40, -0.10, -0.40)
	var a1: Vector3 = (pt.call(c, -1.0, niv[1]) as Vector3) + Vector3(c * 0.06, 0.05, 0.10)
	RemonteeKit.barre(v, a0, a0.lerp(a1, 0.62), 0.042, "noir_mat", 8)
	RemonteeKit.barre(v, a0.lerp(a1, 0.62), a1, 0.020, "acier", 6)
	RemonteeKit.cylindre(v, 0.05, 0.05, 0.10, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), a0), "acier", 8)


## Nacelle de visite : caillebotis, montants et lisses, ouverte côté bras.
static func _nacelle(v: VehiculeRemontee, p: Vector3, c: float) -> void:
	RemonteeKit.boite_en(v, Vector3(0.60, 0.04, 0.90), p, "galva")
	var xe: float = p.x + c * 0.28
	for z in [-0.43, 0.43]:
		RemonteeKit.barre(v, Vector3(xe, p.y, z), Vector3(xe, p.y + 1.05, z), 0.018, "galva", 6)
		RemonteeKit.barre(v, Vector3(p.x - c * 0.28, p.y + 1.05, z), Vector3(xe, p.y + 1.05, z), 0.018, "galva", 6)
	for h in [0.55, 1.05]:
		RemonteeKit.barre(v, Vector3(xe, p.y + h, -0.43), Vector3(xe, p.y + h, 0.43), 0.018, "galva", 6)
