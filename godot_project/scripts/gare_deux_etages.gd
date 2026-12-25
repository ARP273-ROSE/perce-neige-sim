class_name GareDeuxEtages
extends RefCounted
## Gare d'un téléphérique à cabine à deux niveaux (CabineDeuxEtages) sur une voie unique : une baie d'accostage, un
## quai bas de part et d'autre au niveau du plancher bas de la cabine, un quai haut (mezzanine) au niveau du plancher
## haut, relié d'un côté à l'autre par une passerelle derrière la cabine, et un escalier du quai bas au quai haut.
## Halle ouverte en béton : poteaux, toit plat, poutre d'ancrage des porteurs, tour du renvoi du tracteur derrière la
## baie. Garde-corps aux bords, coupés devant les portes (portillons coulissants de Telepherique._portillons_quai).
##
## Le plan (plan) sert au dessin et aux collisions. Repère du plan : x en travers (repère de la ligne), y au-dessus du
## quai bas, t en mètres derrière le nez de la gare. Formes et cotes ESTIMÉES : aucun plan des gares réelles n'a été lu.

const T_FOND: float = 24.0            # fond de la dalle basse
const T_MEZZ: float = 13.0            # fond du quai haut (tête de l'escalier)
const T_NEZ_HAUT: float = 1.0         # le quai haut commence en retrait du nez
const L_QUAI: float = 4.6             # largeur d'un quai, côté sans ligne voisine
const L_ESCALIER: float = 1.5
const N_MARCHES: int = 18             # 18 hauteurs de 14,6 cm, 17 girons de 32 cm
const GIRON: float = 0.32
const EP_HAUT: float = 0.22           # épaisseur de la dalle haute (2,40 m de passage dessous)
const L_RAMPE: float = 8.0            # rampe d'accès derrière la gare, jusqu'au terrain


static func _local(l: Telepherique, aval: bool) -> Callable:
	var sg: float = 1.0 if aval else -1.0
	var z0: float = 0.0 if aval else -l.longueur_h()
	return func(x: float, y: float, t: float) -> Vector3:
		return Vector3(x, y, z0 + sg * t)


## Plan de la gare : {"dalles": [[Rect2 (x, t), y du dessus, épaisseur]…], "garde": [[a, b]…] (Vector3 x, y, t ; pied du
## garde-corps), "escalier": [x du milieu, t du haut, t du bas], "pile": Rect2, "cote": côté de l'escalier (±1),
## "bords": [x du bord côté voisine, x du bord extérieur]}.
static func plan(l: Telepherique, aval: bool) -> Dictionary:
	var c: float = l.cote_unique()
	var b: float = l.demi_baie()
	var jum: float = absf(l.jumelle(aval))
	var w_ext: float = L_QUAI
	var w_int: float = maxf(jum * 0.5 - b, 1.2) if jum > 0.0 else L_QUAI
	var x_ext: float = c * (b + w_ext)
	var x_int: float = -c * (b + w_int)
	var t_baie: float = Telepherique.D_QUAI + TphGrandeMotte.DEMI_CAISSE_LONG + 1.0
	var he: float = CabineDeuxEtages.H_ETAGE
	var bande := func(xa: float, xb: float, ta: float, tb: float) -> Rect2:
		return Rect2(minf(xa, xb), ta, absf(xb - xa), tb - ta)
	var dalles: Array = [
		[bande.call(c * b, x_ext, 0.0, T_FOND), 0.0, 0.4],
		[bande.call(-c * b, x_int, 0.0, T_FOND), 0.0, 0.4],
		[bande.call(-b, b, t_baie, T_FOND), 0.0, 0.4],
		[bande.call(c * b, x_ext, T_NEZ_HAUT, T_MEZZ), he, EP_HAUT],
		[bande.call(-c * b, x_int, T_NEZ_HAUT, T_MEZZ), he, EP_HAUT],
		[bande.call(-b, b, t_baie, T_MEZZ), he, EP_HAUT],
		# fond de la baie, sous la cabine (personne n'y tombe plus bas)
		[bande.call(-b, b, 0.5, t_baie), -1.4, 0.4],
	]
	var garde: Array = []
	var d0: float = Telepherique.D_QUAI - TphGrandeMotte.DEMI_PORTE
	var d1: float = Telepherique.D_QUAI + TphGrandeMotte.DEMI_PORTE
	var x_esc: float = x_ext - c * L_ESCALIER
	var t_bas: float = T_MEZZ + GIRON * float(N_MARCHES - 1)
	for niv in [0, 1]:
		var y: float = he * niv
		var t_n: float = T_NEZ_HAUT if niv == 1 else 0.0
		for s in [-1.0, 1.0]:
			# bords de la baie, ouverts devant la porte de la cabine à quai
			var xg: float = s * (b + TphGrandeMotte.RETRAIT_BARRIERE)
			garde.append([Vector3(xg, y, t_n), Vector3(xg, y, d0)])
			garde.append([Vector3(xg, y, d1), Vector3(xg, y, t_baie)])
		garde.append([Vector3(-b - TphGrandeMotte.RETRAIT_BARRIERE, y, t_baie), Vector3(b + TphGrandeMotte.RETRAIT_BARRIERE, y, t_baie)])
		# bords du côté du vide (nez) et bord extérieur ; côté voisine : rien si le quai est commun aux deux lignes
		garde.append([Vector3(c * b, y, t_n), Vector3(x_ext, y, t_n)])
		garde.append([Vector3(-c * b, y, t_n), Vector3(x_int, y, t_n)])
		garde.append([Vector3(x_ext, y, t_n), Vector3(x_ext, y, T_MEZZ if niv == 1 else T_FOND)])
		if jum <= 0.0:
			garde.append([Vector3(x_int, y, t_n), Vector3(x_int, y, T_MEZZ if niv == 1 else T_FOND)])
	# fond du quai haut, jusqu'à la tête de l'escalier ; fond du quai bas, hors de la rampe d'accès
	garde.append([Vector3(x_int, he, T_MEZZ), Vector3(x_esc, he, T_MEZZ)])
	garde.append([Vector3(x_int, 0.0, T_FOND), Vector3(c * b, 0.0, T_FOND)])
	# escalier : garde-corps du côté du quai (le bord extérieur en a déjà un au quai bas ; il monte avec les marches)
	garde.append([Vector3(x_esc, he, T_MEZZ), Vector3(x_esc, 0.0, t_bas)])
	garde.append([Vector3(x_ext, he, T_MEZZ), Vector3(x_ext, 0.0, t_bas)])
	return {"dalles": dalles, "garde": garde, "escalier": [(x_esc + x_ext) * 0.5, T_MEZZ, t_bas], "cote": c,
		"pile": bande.call(-1.0, 1.0, 17.0, 18.4), "bords": [x_int, x_ext], "t_baie": t_baie}


## Dessin de la gare dans `g` (posé au nez, y = 0 au quai bas ; repère de la ligne en x et z).
static func construire(l: Telepherique, g: Node3D, aval: bool) -> void:
	var P: Dictionary = plan(l, aval)
	var loc: Callable = _local(l, aval)
	var he: float = CabineDeuxEtages.H_ETAGE
	var hc: float = l.H_CABLE_GARE
	var c: float = P["cote"]
	var x_int: float = P["bords"][0]
	var x_ext: float = P["bords"][1]
	var prof: float = l._profondeur_quai(aval) + 0.6
	var boite := func(r: Rect2, y_haut: float, ep: float, m: String) -> void:
		var q: Vector3 = loc.call(r.get_center().x, y_haut - ep * 0.5, r.get_center().y)
		RemonteeKit.boite_en(g, Vector3(r.size.x, ep, r.size.y), q, m)
	for k in range((P["dalles"] as Array).size()):
		var d: Array = P["dalles"][k]
		boite.call(d[0], float(d[1]), float(d[2]), "beton")
		# socle des dalles basses jusqu'au terrain le plus bas (la gare ne flotte pas au-dessus de la pente)
		if float(d[1]) == 0.0:
			boite.call((d[0] as Rect2).grow(-0.15), -0.4, prof, "beton")
	# garde-corps : deux lisses et des potelets (les rampants de l'escalier suivent sa pente)
	for e in P["garde"]:
		var a: Vector3 = e[0]
		var b2: Vector3 = e[1]
		var pa: Vector3 = loc.call(a.x, a.y, a.z)
		var pb: Vector3 = loc.call(b2.x, b2.y, b2.z)
		if pa.distance_to(pb) < 0.05:
			continue
		for yy in [0.55, 1.1]:
			RemonteeKit.barre(g, pa + Vector3(0, yy, 0), pb + Vector3(0, yy, 0), 0.025, "galva", 6)
		var n: int = maxi(1, int(ceil(pa.distance_to(pb) / 1.8)))
		for k2 in range(n + 1):
			var q2: Vector3 = pa.lerp(pb, float(k2) / n)
			RemonteeKit.barre(g, q2, q2 + Vector3(0, 1.1, 0), 0.03, "galva", 6)
	# escalier : marches pleines sur deux limons
	var es: Array = P["escalier"]
	var hm: float = he / float(N_MARCHES)
	for k3 in range(N_MARCHES - 1):
		var y_m: float = he - hm * float(k3 + 1)
		var t_m: float = float(es[1]) + GIRON * (float(k3) + 0.5)
		RemonteeKit.boite_en(g, Vector3(L_ESCALIER - 0.1, 0.05, GIRON + 0.02), loc.call(float(es[0]), y_m - 0.025, t_m), "caillebotis")
	for sl in [-1.0, 1.0]:
		var xl: float = float(es[0]) + sl * (L_ESCALIER * 0.5 - 0.04)
		RemonteeKit.poutre(g, loc.call(xl, he - 0.15, float(es[1])), loc.call(xl, -0.10, float(es[2])), 0.06, 0.24, "peinture_anthracite")
	# bande jaune au bord de la baie, aux deux niveaux
	for niv in [0, 1]:
		for s in [-1.0, 1.0]:
			var t_a: float = T_NEZ_HAUT if niv == 1 else 0.0
			var xb: float = s * (l.demi_baie() + 0.32)
			RemonteeKit.boite_en(g, Vector3(0.10, 0.01, float(P["t_baie"]) - t_a), loc.call(xb, he * niv + 0.006, (t_a + float(P["t_baie"])) * 0.5), "jaune_securite")
	# poteaux de la halle (du socle au toit), aux bords des quais ; toit plat ; bandeau de rive
	var y_toit: float = hc + 2.6
	for xp in [x_int, x_ext]:
		for tp in [0.4, 6.6, 12.8]:
			RemonteeKit.boite_en(g, Vector3(0.45, y_toit + 1.0, 0.45), loc.call(xp - signf(xp) * 0.02, (y_toit - 1.0) * 0.5, tp), "beton")
	var toit: Rect2 = Rect2(minf(x_int, x_ext) - 0.5, -2.0, absf(x_ext - x_int) + 1.0, T_MEZZ + 3.0)
	boite.call(toit, y_toit + 0.35, 0.35, "beton")
	boite.call(toit.grow(0.25), y_toit + 0.50, 0.15, "peinture_anthracite")
	# poutre d'ancrage des porteurs (ils s'y arrêtent, D_QUAI + 6 m derrière le nez), d'un poteau à l'autre, au-dessus
	# du tracteur qui file vers son renvoi
	var t_anc: float = Telepherique.D_QUAI + 6.0
	RemonteeKit.boite_en(g, Vector3(absf(x_ext - x_int), 1.0, 0.8), loc.call((x_ext + x_int) * 0.5, hc + 0.35, t_anc + 0.3), "beton")
	var e2: float = 0.0 if l.porteur_unique() else VehiculeRemontee.E_PORTEURS_TPH * 0.5
	for sx in ([0.0] if l.porteur_unique() else [-1.0, 1.0]):
		RemonteeKit.cylindre(g, 0.11, 0.11, 0.7, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), loc.call(sx * e2, hc, t_anc - 0.3)), "peinture_anthracite", 12)
	# appui des porteurs dans la gare : garniture sous chaque porteur et joues, du nez à l'ancrage, tenues par des
	# consoles pendues au toit du côté opposé à la suspente (elle passe du côté `c`)
	var xj: float = 0.12 if l.porteur_unique() else e2 + 0.10
	var pa2: Vector3 = loc.call(0.0, hc, 0.0)
	var pb3: Vector3 = loc.call(0.0, hc, t_anc)
	for sx2 in ([0.0] if l.porteur_unique() else [-1.0, 1.0]):
		var og: Vector3 = Vector3(sx2 * e2, -0.075 - 0.5 * l.r_porteur(), 0)
		RemonteeKit.poutre(g, pa2 + og, pb3 + og, 0.09, 0.09, "orange_sabot")
	for sj in [-1.0, 1.0]:
		var oj: Vector3 = Vector3(sj * xj, -0.50, 0)
		RemonteeKit.poutre(g, pa2 + oj, pb3 + oj, 0.04, 0.64, "peinture_anthracite")
	for tc in [1.5, 5.5, 9.5, 12.4]:
		var xh: float = -c * 1.25
		RemonteeKit.boite_en(g, Vector3(0.20, y_toit - (hc - 0.95), 0.20), loc.call(xh, (y_toit + hc - 0.95) * 0.5, tc), "peinture_anthracite")
		RemonteeKit.boite_en(g, Vector3(1.25 + xj, 0.18, 0.20), loc.call(xh * 0.5 + c * xj * 0.5, hc - 0.90, tc), "peinture_anthracite")
	# tour du renvoi du tracteur, derrière la baie : il s'enroule sur sa poulie et plonge sous le quai
	var pile: Rect2 = P["pile"]
	boite.call(pile, hc + 0.6, hc + 0.6, "beton")
	var lq: float = l._lq_tph(aval)
	RemonteeKit.galet(g, loc.call(0.0, hc - Telepherique.Y_TRACTEUR_TPH - Telepherique.R_RENVOI_TPH - 0.02, lq), Telepherique.R_RENVOI_TPH)
	RemonteeKit.boite_en(g, Vector3(0.5, 0.25, 17.0 - lq + 0.2), loc.call(0.0, hc - Telepherique.Y_TRACTEUR_TPH - Telepherique.R_RENVOI_TPH, (17.0 + lq) * 0.5), "peinture_anthracite")
	# brin de retour du tracteur et ses deux câbles porteurs (Telepherique._brin_retour) : selle au nez, ancrage au fond
	var xr: float = c * Telepherique.X_RETOUR
	RemonteeKit.boite_en(g, Vector3(0.9, 0.25, 1.2), loc.call(xr, hc - 0.02, 0.3), "peinture_anthracite")
	RemonteeKit.boite_en(g, Vector3(0.20, y_toit - hc, 0.20), loc.call(xr, (y_toit + hc) * 0.5, 0.3), "peinture_anthracite")
	# rampe d'accès derrière la gare, du quai bas au terrain, côté extérieur
	var R: Array = rampe(l, aval, P)
	RemonteeKit.poutre(g, loc.call(float(R[0]), -0.10, T_FOND), loc.call(float(R[0]), float(R[1]) - 0.10, T_FOND + L_RAMPE), float(R[2]), 0.20, "beton")


## Rampe d'accès : [x du milieu, y du pied (au-dessus du quai bas, négatif si le terrain est plus bas), largeur].
static func rampe(l: Telepherique, aval: bool, P: Dictionary) -> Array:
	var c: float = P["cote"]
	var x_m: float = (c * l.demi_baie() + float(P["bords"][1])) * 0.5
	var loc: Callable = _local(l, aval)
	var q: Vector3 = loc.call(x_m, 0.0, T_FOND + L_RAMPE)
	var y0: float = l.terrain(0.0 if aval else l.longueur_h())
	return [x_m, clampf(l._sol(q.x, q.z) - y0, -6.0, 6.0), absf(float(P["bords"][1]) - c * l.demi_baie())]


## Collisions de la gare (repère de la ligne) : dalles, garde-corps en murs de 1,3 m, escalier et rampe d'accès en
## plans inclinés, tour du renvoi.
static func collisions(l: Telepherique, corps: StaticBody3D, aval: bool) -> void:
	var P: Dictionary = plan(l, aval)
	var loc: Callable = _local(l, aval)
	var y0: float = l.terrain(0.0 if aval else l.longueur_h())
	var haut: Vector3 = Vector3(0, y0, 0)
	var boite := func(taille: Vector3, centre: Vector3, b: Basis = Basis.IDENTITY) -> void:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = taille
		cs.shape = bx
		cs.transform = Transform3D(b, centre + haut)
		corps.add_child(cs)
	for d in P["dalles"]:
		var r: Rect2 = d[0]
		boite.call(Vector3(r.size.x, float(d[2]), r.size.y), loc.call(r.get_center().x, float(d[1]) - float(d[2]) * 0.5, r.get_center().y))
	for e in P["garde"]:
		var a: Vector3 = loc.call((e[0] as Vector3).x, (e[0] as Vector3).y, (e[0] as Vector3).z)
		var b2: Vector3 = loc.call((e[1] as Vector3).x, (e[1] as Vector3).y, (e[1] as Vector3).z)
		var u: Vector3 = b2 - a
		if u.length() < 0.05:
			continue
		# (mur droit de bout en bout ; le long de l'escalier, il monte avec lui)
		var bz: Vector3 = u.normalized()
		var bx2: Vector3 = Vector3.UP.cross(bz).normalized()
		boite.call(Vector3(0.12, 1.3, u.length() + 0.1), (a + b2) * 0.5 + Vector3(0, 0.65, 0), Basis(bx2, bz.cross(bx2), bz))
	var es: Array = P["escalier"]
	var he: float = CabineDeuxEtages.H_ETAGE
	var pa: Vector3 = loc.call(float(es[0]), he, float(es[1]))
	var pb: Vector3 = loc.call(float(es[0]), 0.0, float(es[2]))
	var ue: Vector3 = (pb - pa).normalized()
	var xe: Vector3 = Vector3.UP.cross(ue).normalized()
	boite.call(Vector3(L_ESCALIER, 0.2, pa.distance_to(pb)), (pa + pb) * 0.5 - ue.cross(xe) * 0.1, Basis(xe, ue.cross(xe), ue))
	var R: Array = rampe(l, aval, P)
	var ra: Vector3 = loc.call(float(R[0]), 0.0, T_FOND)
	var rb: Vector3 = loc.call(float(R[0]), float(R[1]), T_FOND + L_RAMPE)
	var ur: Vector3 = (rb - ra).normalized()
	var xr: Vector3 = Vector3.UP.cross(ur).normalized()
	boite.call(Vector3(float(R[2]), 0.2, ra.distance_to(rb)), (ra + rb) * 0.5 - ur.cross(xr) * 0.1, Basis(xr, ur.cross(xr), ur))
	var pile: Rect2 = P["pile"]
	boite.call(Vector3(pile.size.x, l.H_CABLE_GARE, pile.size.y), loc.call(pile.get_center().x, l.H_CABLE_GARE * 0.5, pile.get_center().y))
