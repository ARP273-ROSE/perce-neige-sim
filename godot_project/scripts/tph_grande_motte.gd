class_name TphGrandeMotte
extends RefCounted
## Gares du téléphérique de la Grande Motte (Von Roll 1975, bicâble va-et-vient),
## refaites d'après la fiche et les photos du reportage remontees-mecaniques.net
## (consultées comme référence, retour d'utilisateur du 24/10/2026 : « reprends-le
## de zéro, refais tout le design consciencieusement ») :
##  - gare aval (3034 m, motrice, tension des porteurs par contrepoids) : le
##    bâtiment à bardage gris de la gare du funiculaire, salle d'attente vitrée
##    à l'étage, grand escalier extérieur côté funiculaire ; côté ligne, une
##    TÊTE EN ACIER posée sur poteaux : quai surélevé au niveau de la salle,
##    deux baies où accostent les cabines, escaliers métalliques vers la neige,
##    rails-sabots des porteurs sur consoles (Telepherique._sabots_tph), une
##    entretoise en treillis côté façade avec sa flèche de levage ;
##  - gare amont (3456 m, retour, ancrage des porteurs) : ouverte au sommet,
##    massif de béton portant les deux tambours d'ancrage inclinés côte à côte,
##    portique à deux tours en A portant en tête les poulies de retour du
##    tracteur, quai en caillebotis, poste de vigie sous les tambours.
## Repère : celui de la gare (GareAval / GareAmont) : y = 0 au niveau du quai,
## −Z vers l'amont, X en travers.

const H_QUAI_AVAL: float = 5.5        # quai au-dessus du sol du bâtiment (étage vitré)
const H_QUAI_AMONT: float = 1.6       # quai au-dessus du sommet
const L_BAIE: float = 10.4            # longueur des baies d'accostage
## Du bâtiment au nez de la ligne (avant du quai, portiques en Λ) : la ligne
## part de là, les cabines accostent derrière, dans les baies.
const Z_NEZ: float = 2.2 + L_BAIE + 0.4
const M: String = "galva_pylone"


static func _poteau(g: Node3D, x: float, z: float, y_bas: float, y_haut: float, c: float = 0.32) -> void:
	if y_haut - y_bas < 0.05:
		return
	RemonteeKit.boite_en(g, Vector3(c, y_haut - y_bas, c), Vector3(x, (y_bas + y_haut) * 0.5, z), M)
	RemonteeKit.boite_en(g, Vector3(c + 0.5, 0.4, c + 0.5), Vector3(x, y_bas - 0.1, z), "beton")


## Garde-corps : lisse haute, lisse intermédiaire, potelets tous les 1,5 m.
static func _garde_corps(g: Node3D, a: Vector3, b: Vector3, h: float = 1.1) -> void:
	RemonteeKit.barre(g, a + Vector3.UP * h, b + Vector3.UP * h, 0.03, "galva", 6)
	RemonteeKit.barre(g, a + Vector3.UP * h * 0.5, b + Vector3.UP * h * 0.5, 0.02, "galva", 6)
	var n: int = maxi(1, int(a.distance_to(b) / 1.5))
	for k in range(n + 1):
		var p: Vector3 = a.lerp(b, float(k) / n)
		RemonteeKit.barre(g, p, p + Vector3.UP * h, 0.025, "galva", 6)


## Escalier métallique droit de `haut` (palier) à `bas` (sol) : limons,
## marches en caillebotis, deux mains courantes. Renvoie la longueur.
static func _escalier(g: Node3D, haut: Vector3, bas: Vector3, larg: float) -> void:
	var d: Vector3 = bas - haut
	var dh: Vector3 = Vector3(d.x, 0, d.z)
	var lat: Vector3 = Vector3(dh.z, 0, -dh.x).normalized()
	var n: int = maxi(2, int(absf(d.y) / 0.19))
	for k in range(n):
		var t: float = (float(k) + 0.5) / n
		var p: Vector3 = haut + d * t
		var b: Basis = Basis.looking_at(dh.normalized(), Vector3.UP)
		RemonteeKit.boite(g, Vector3(larg, 0.04, absf(dh.length()) / n + 0.04), Transform3D(b, p), "caillebotis")
	for s in [-0.5, 0.5]:
		var o: Vector3 = lat * (s * larg)
		RemonteeKit.poutre(g, haut + o + Vector3.DOWN * 0.15, bas + o + Vector3.DOWN * 0.15, 0.06, 0.25, M)
		RemonteeKit.barre(g, haut + o + Vector3.UP * 1.0, bas + o + Vector3.UP * 1.0, 0.025, "bleu_doppelmayr", 6)
		RemonteeKit.barre(g, bas + o, bas + o + Vector3.UP * 1.0, 0.025, "galva", 6)


## Plancher en caillebotis sur poutres (rectangle x0..x1, z0..z1 au niveau y).
static func _plancher(g: Node3D, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var c: Vector3 = Vector3((x0 + x1) * 0.5, y - 0.03, (z0 + z1) * 0.5)
	RemonteeKit.boite_en(g, Vector3(absf(x1 - x0), 0.06, absf(z1 - z0)), c, "caillebotis")
	RemonteeKit.boite_en(g, Vector3(absf(x1 - x0), 0.30, 0.20), Vector3(c.x, y - 0.21, z0), M)
	RemonteeKit.boite_en(g, Vector3(absf(x1 - x0), 0.30, 0.20), Vector3(c.x, y - 0.21, z1), M)
	RemonteeKit.boite_en(g, Vector3(0.20, 0.30, absf(z1 - z0)), Vector3(x0, y - 0.21, c.z), M)
	RemonteeKit.boite_en(g, Vector3(0.20, 0.30, absf(z1 - z0)), Vector3(x1, y - 0.21, c.z), M)


## Poutre en treillis (deux membrures et diagonales) de a à b, hauteur h dans
## le plan vertical.
static func _treillis(g: Node3D, a: Vector3, b: Vector3, h: float, m: String = M) -> void:
	var up: Vector3 = Vector3.UP * h
	RemonteeKit.poutre(g, a, b, 0.16, 0.16, m)
	RemonteeKit.poutre(g, a + up, b + up, 0.16, 0.16, m)
	var n: int = maxi(2, int(a.distance_to(b) / maxf(h, 0.8)))
	for k in range(n):
		var p0: Vector3 = a.lerp(b, float(k) / n)
		var p1: Vector3 = a.lerp(b, float(k + 1) / n)
		RemonteeKit.poutre(g, p0 + (up if k % 2 == 0 else Vector3.ZERO), p1 + (Vector3.ZERO if k % 2 == 0 else up), 0.09, 0.09, m)
		RemonteeKit.poutre(g, p0, p0 + up, 0.08, 0.08, m)
	RemonteeKit.poutre(g, b, b + up, 0.08, 0.08, m)


# --- plan des quais (dessin, collisions et portillons en sont tirés) ----------------

## Demi-largeur des baies : la caisse fait ±1,52 m, 4 cm de jeu (retour d'utilisateur du 11/11/2026 : « pas
## d'espace entre le quai et la cabine en gare, sinon je me tords la cheville »).
const DEMI_BAIE: float = 1.56
const RETRAIT_BARRIERE: float = 0.15    # barrières en retrait du bord : les vantaux coulissent devant
const DEMI_CAISSE_LONG: float = 2.80
const DEMI_PORTE: float = 0.85          # portillon devant la porte (vantaux de 2 × 0,75 m)


## Plan du quai d'une gare de la Grande Motte, repère de la gare (y = 0 au quai). `xs` : abscisses des deux
## voies ; `z_cab` : z du milieu de la cabine à quai. Retour d'utilisateur du 11/11/2026 : « en gare il y a des
## trous partout, je peux tomber tout le temps », « même autour du quai, quand je prends l'escalier latéral,
## je peux tomber partout en haut sur les côtés » ; « pour protéger les baies il y a des barrières, et en face
## des portes des barrières coulissantes ». Renvoie :
##  dalles : Rect2 (x, z) pleins ; garde_corps : [Vector2 a, Vector2 b] (bords du quai et des paliers, sauf
##  les départs d'escalier) ; barrieres : [a, b] le long des baies ; portillons : [x, z0, z1, voie] (devant
##  la porte, côté +x de la cabine) ; escaliers : [x, z_haut, sens (−1 : vers −z)].
## `db` : demi-largeur des baies (DEMI_BAIE ; caisse plus étroite : Telepherique.demi_baie).
static func plan_quai(aval: bool, xs: Array, z_cab: float, db: float = DEMI_BAIE) -> Dictionary:
	var xv: float = absf(float(xs[0]))
	var bi: float = xv - db
	var be: float = xv + db
	var W: float = be + (1.6 if aval else 1.4)
	var z_nez: float = -Z_NEZ if aval else 0.0
	var z_fond: float = (0.0 if aval else -L_BAIE - 3.4)       # fond du quai (façade, ou bout amont)
	var z_ar: float = z_cab + DEMI_CAISSE_LONG + 0.05            # bout des baies, derrière la cabine à quai
	if not aval:
		z_ar = z_cab - DEMI_CAISSE_LONG - 0.05
	var zlo: float = minf(z_nez, z_ar)
	var zhi: float = maxf(z_nez, z_ar)
	var dalles: Array = []
	# partie pleine derrière les baies, bandes entre et hors des baies
	if aval:
		dalles.append(Rect2(-W, z_ar, 2.0 * W, z_fond - z_ar))
		dalles.append(Rect2(-6.3, z_fond, 12.6, 1.8))        # sous le bâtiment (façade en biais, 12,9 m de large) ; 1,8 m : à 1,0 m
		# il restait une fente de 0 à 50 cm entre la dalle et le mur en biais, sans aucun sol dessous (chute sans fin)
	else:
		dalles.append(Rect2(-W, z_fond, 2.0 * W, z_ar - z_fond))
	dalles.append(Rect2(-bi, zlo, 2.0 * bi, zhi - zlo))
	for sx in [-1.0, 1.0]:
		dalles.append(Rect2(minf(sx * be, sx * W), zlo, W - be, zhi - zlo))
	# escaliers latéraux et leurs paliers (aval : deux, contre la façade ; amont : un, au fond, à gauche)
	var esc: Array = []
	var gc: Array = []
	var ouv: Array = []                 # [x du bord, z0, z1] : départs d'escalier, sans garde-corps
	if aval:
		for sx2 in [-1.0, 1.0]:
			dalles.append(Rect2(minf(sx2 * W, sx2 * (W + 1.6)), -2.2, 1.6, 2.2))
			esc.append([sx2 * (W + 0.8), -2.2, -1.0])
			ouv.append([sx2 * W, -2.2, 0.0])
	else:
		dalles.append(Rect2(-W - 1.6, z_fond, 1.6, 2.2))
		esc.append([-W - 0.8, z_fond + 2.2, 1.0])
		ouv.append([-W, z_fond, z_fond + 2.2])
	# garde-corps : bords latéraux (moins les ouvertures), bord avant hors des baies, bord du fond hors du
	# bâtiment (aval) ; paliers : bord extérieur et bout
	for sx3 in [-1.0, 1.0]:
		var za: float = minf(z_nez, z_fond)
		var zb: float = maxf(z_nez, z_fond)
		var coupe: Array = [za, zb]
		for o in ouv:
			if signf(float(o[0])) == sx3:
				coupe = [za, float(o[1]), float(o[2]), zb] if float(o[1]) > za else [float(o[2]), zb]
		for k in range(0, coupe.size(), 2):
			if float(coupe[k + 1]) - float(coupe[k]) > 0.05:
				gc.append([Vector2(sx3 * W, float(coupe[k])), Vector2(sx3 * W, float(coupe[k + 1]))])
		gc.append([Vector2(sx3 * be, z_nez), Vector2(sx3 * W, z_nez)])
	gc.append([Vector2(-bi, z_nez), Vector2(bi, z_nez)])
	if not aval:
		gc.append([Vector2(-W, z_fond), Vector2(W, z_fond)])
	else:
		for sx4 in [-1.0, 1.0]:
			gc.append([Vector2(sx4 * 6.3, z_fond), Vector2(sx4 * W, z_fond)])     # hors de la façade (12,9 m)
			gc.append([Vector2(sx4 * 6.3, z_fond), Vector2(sx4 * 6.3, z_fond + 1.0)])
	for o2 in ouv:
		var xo: float = float(o2[0])
		var sxo: float = signf(xo)
		var xe2: float = xo + sxo * 1.6
		gc.append([Vector2(xe2, float(o2[1])), Vector2(xe2, float(o2[2]))])
		# bout du palier opposé au départ de l'escalier
		var z_bout: float = float(o2[2]) if aval else float(o2[1])
		gc.append([Vector2(xo, z_bout), Vector2(xe2, z_bout)])
	# barrières le long des baies, portillons devant les portes (côté +x de chaque cabine)
	var bar: Array = []
	var port: Array = []
	for i in range(2):
		var x0: float = float(xs[i])
		for sb in [-1.0, 1.0]:
			var xb: float = x0 + sb * (db + RETRAIT_BARRIERE)
			# (portes des deux côtés de la cabine, 16/11/2026 : un portillon de chaque côté de la baie)
			bar.append([Vector2(xb, zlo), Vector2(xb, minf(z_cab - DEMI_PORTE, zhi))])
			bar.append([Vector2(xb, z_cab + DEMI_PORTE), Vector2(xb, zhi)])
			port.append([xb, z_cab - DEMI_PORTE, z_cab + DEMI_PORTE, i])
		# fond de baie, derrière la cabine
		var zr: float = z_ar + (RETRAIT_BARRIERE if aval else -RETRAIT_BARRIERE)
		bar.append([Vector2(x0 - db - RETRAIT_BARRIERE, zr), Vector2(x0 + db + RETRAIT_BARRIERE, zr)])
	return {"dalles": dalles, "garde_corps": gc, "barrieres": bar, "portillons": port, "escaliers": esc,
		"W": W, "bi": bi, "be": be, "z_nez": z_nez, "z_fond": z_fond}


## Quai à fleur de sol : sol à moins de GARDE_FLEUR sous le quai quelque part sous la dalle ; dessus du platelage
## REHAUT_FLEUR au-dessus du niveau du quai (plancher des cabines : 2 cm). Cotes ESTIMÉES.
const GARDE_FLEUR: float = 0.30
const REHAUT_FLEUR: float = 0.04


## Dessin d'un quai d'après son plan : planchers en caillebotis sur poutres, poteaux et croix sous le
## plancher, garde-corps, barrières de baie, escaliers vers le sol.
static func _quai_dessin(g: Node3D, P: Dictionary, sol: Callable) -> void:
	for r in P["dalles"]:
		var rc: Rect2 = r
		# quai à fleur de sol (gare posée au niveau d'un sol plat : celui d'une gare voisine de plain-pied, Saulire) : le
		# caillebotis, au millimètre du relief sur toute la dalle, lui disputait l'affichage (sol qui clignote, vu de
		# loin surtout — banc_sols_gares, 25/12/2026). Là, un platelage épais posé sur le sol, dessus REHAUT_FLEUR plus
		# haut, flancs fermés jusque sous le sol ; ni poutres ni poteaux (ils étaient dans la neige).
		var haut_sol: float = -INF
		for cx0 in [rc.position.x + 0.2, rc.get_center().x, rc.end.x - 0.2]:
			for cz0 in [rc.position.y + 0.2, rc.get_center().y, rc.end.y - 0.2]:
				haut_sol = maxf(haut_sol, float(sol.call(cx0, cz0)))
		if haut_sol > -GARDE_FLEUR:
			var y_bas: float = minf(haut_sol, 0.0) - GARDE_FLEUR
			RemonteeKit.boite_en(g, Vector3(rc.size.x, REHAUT_FLEUR - y_bas, rc.size.y),
				Vector3(rc.get_center().x, (REHAUT_FLEUR + y_bas) * 0.5, rc.get_center().y), "caillebotis")
			continue
		_plancher(g, rc.position.x, rc.end.x, rc.position.y, rc.end.y, 0.0)
		for cx in [rc.position.x + 0.2, rc.end.x - 0.2]:
			for cz in [rc.position.y + 0.2, rc.end.y - 0.2]:
				_poteau(g, cx, cz, float(sol.call(cx, cz)), -0.36, 0.26)
	for e in P["garde_corps"]:
		_garde_corps(g, Vector3((e[0] as Vector2).x, 0, (e[0] as Vector2).y), Vector3((e[1] as Vector2).x, 0, (e[1] as Vector2).y))
	for e2 in P["barrieres"]:
		_garde_corps(g, Vector3((e2[0] as Vector2).x, 0, (e2[0] as Vector2).y), Vector3((e2[1] as Vector2).x, 0, (e2[1] as Vector2).y), 1.2)
	for es in P["escaliers"]:
		var x: float = es[0]
		var z_h: float = es[1]
		var sens: float = es[2]
		var haut: Vector3 = Vector3(x, -0.02, z_h)
		var lg_: float = 9.0
		var bas: Vector3 = Vector3(x, float(sol.call(x, z_h + sens * lg_)) + 0.05, z_h + sens * lg_)
		# (quai de plain-pied avec le sol : pas d'escalier — couché à plat sur 9 m, ses marches en caillebotis disputaient
		# l'affichage au relief, banc_sols_gares)
		if absf(bas.y - haut.y) < 0.25:
			continue
		_escalier(g, haut, bas, 1.4)


# --- gare aval ---------------------------------------------------------------------

## Tête en acier côté ligne. `lg` : la ligne (voie, câble) ; `sol` : y du sol
## (repère de g) sous (x, z) ; `hc` : câble porteur au-dessus du quai ;
## z = 0 : façade du bâtiment, la tête s'avance vers −Z.
static func tete_aval(lg: LigneRemontee, g: Node3D, hc: float, sol: Callable) -> void:
	var xv: float = lg.voie * 0.5
	var zf: float = -2.2 - L_BAIE       # avant du quai
	var P: Dictionary = plan_quai(true, [-xv, xv], -Z_NEZ + Telepherique.D_QUAI, lg.call("demi_baie") if lg.has_method("demi_baie") else DEMI_BAIE)
	_quai_dessin(g, P, sol)
	# porteurs en gare : rails-sabots sur consoles latérales, posés par la ligne (Telepherique._sabots_tph ;
	# retour d'utilisateur du 11/11/2026 : l'ancienne charpente en treillis SOUS le câble et le portique en Λ
	# barraient le passage de la tête de suspente, qui file entre les deux porteurs)
	# entretoise côté façade seulement (devant, les suspentes passent)
	_treillis(g, Vector3(-xv, hc - 2.35, 0.0), Vector3(xv, hc - 2.35, 0.0), 1.8)
	# flèche de levage, au-dessus du bâtiment, qui s'avance vers la ligne
	var b0: Vector3 = Vector3(-xv - 0.5, hc + 3.0, 0.0)
	var b1: Vector3 = Vector3(-xv - 0.3, hc + 6.5, zf - 6.0)
	RemonteeKit.poutre(g, Vector3(-xv - 0.5, 0.0, 0.3), b0, 0.30, 0.30, M)
	_treillis(g, b0, b1, 0.9)
	RemonteeKit.cylindre(g, 0.35, 0.35, 0.12, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), b1 + Vector3(0, 0.9, 0)), "acier_noir", 16)


## Escalier extérieur côté funiculaire (photo : grand escalier à rampes bleues
## le long de la façade, palier devant la porte de l'étage). `porte` : seuil
## (repère de g), `dehors` : direction horizontale vers l'extérieur ; il
## descend le long de la façade.
static func escalier_salle(g: Node3D, porte: Vector3, dehors: Vector3, sol: Callable) -> void:
	var lat: Vector3 = Vector3(dehors.z, 0, -dehors.x).normalized()
	var palier: Vector3 = porte + dehors * 1.4
	RemonteeKit.boite_en(g, Vector3(3.0, 0.08, 2.6), palier + Vector3.DOWN * 0.04, "caillebotis")
	_garde_corps(g, palier + dehors * 1.3 - lat * 1.5, palier + dehors * 1.3 + lat * 1.5)
	var depart: Vector3 = palier + lat * 1.5
	var y_bas: float = float(sol.call(depart.x + lat.x * 8.0, depart.z + lat.z * 8.0))
	var long: float = maxf(absf(porte.y - y_bas) / 0.62, 2.0)
	var bas: Vector3 = depart + lat * long
	bas.y = float(sol.call(bas.x, bas.z)) + 0.05
	_escalier(g, depart, bas, 2.2)
	for k in range(3):
		var p: Vector3 = depart.lerp(bas, float(k) / 3.0) + dehors * 1.0
		_poteau(g, p.x, p.z, float(sol.call(p.x, p.z)), p.y - 0.15, 0.16)
	for s in [-1.0, 1.0]:
		var p2: Vector3 = palier + lat * (s * 1.4) + dehors * 1.1
		_poteau(g, p2.x, p2.z, float(sol.call(p2.x, p2.z)), porte.y - 0.1, 0.18)


# --- gare amont --------------------------------------------------------------------

## Renvoi du tracteur en gare amont (photos de l'utilisateur, 01/12/2026 : « à la fin du support il y a deux poulies
## pour descendre le tracteur, pas complètement à la verticale, puis deux poulies en bas pour lui faire son demi-tour ;
## les câbles porteurs passent par-dessus et vont s'ancrer derrière » ; puis « les poulies du haut qui descendent ont
## la même taille que celles du bas qui font le demi-tour ; celles du bas ne sont pas dans le quai mais le long de la
## structure derrière le quai ; elles tournent ») : au bout du support, le tracteur passe sur une grande roue de tête
## (plan vertical de la voie), s'enroule par l'arrière et descend en reculant un peu, le long de la tour, jusqu'à une
## roue du bas de même taille, derrière le quai ; il s'y enroule d'un quart de tour vers l'intérieur et file en travers
## jusqu'à l'axe (x = 0) où il rejoint celui de l'autre voie.
## `p_arr` : tracteur au bout du support (hauteur du tracteur) ; `y_sol` : sol sous la roue du bas ; `fond` : sens du
## fond de la gare en z (−1 : vers −z). Repère quelconque (ligne ou gare), le même pour tout. Rend les points du
## câble depuis p_arr et les roues [centre, axe, rayon, sens de rotation pour un tracteur qui entre].
const R_ROUE_RENVOI: float = 1.5
const RECUL_DESCENTE: float = 0.6
const H_SOUS_QUAI: float = 0.3         # du niveau du quai (y = 0 de la gare) au haut de la roue du bas (derrière le quai)
static func renvoi_amont(p_arr: Vector3, y_sol: float, fond: float, y_quai: float = 0.0) -> Dictionary:
	var sg: float = signf(p_arr.x)
	var R: float = R_ROUE_RENVOI
	var pts: PackedVector3Array = PackedVector3Array([p_arr])
	# roue de tête : sommet à p_arr + R vers le fond
	var top: Vector3 = p_arr + Vector3(0, 0, fond * R)
	var ct: Vector3 = top - Vector3(0, R, 0)
	# roue du bas : derrière le bout du quai (z_fond de plan_quai), contre la face avant de la tour, son sommet juste
	# sous le niveau du quai (au-dessus du sol : le quai est sur pilotis)
	var yb: float = maxf(y_quai - R - H_SOUS_QUAI, y_sol + R + 0.6)
	var h: float = maxf(ct.y - yb, 1.0)
	var d: Vector3 = Vector3(0.0, -h, fond * RECUL_DESCENTE).normalized()
	# sur la roue de tête : point = ct + R·(0, sin a, −fond·cos a), de a = 90° (sommet, tangente vers le fond) à a1
	# (tangente = d : cos a1 = d.y, sin a1 = fond·d.z)
	var a1: float = atan2(fond * d.z, d.y)
	for k in range(13):
		var a: float = lerpf(PI * 0.5, a1, float(k) / 12.0)
		pts.append(ct + Vector3(0.0, sin(a), -fond * cos(a)) * R)
	var q1: Vector3 = pts[pts.size() - 1]
	# descente jusqu'à la roue du bas : point de tangence à la hauteur de son centre
	var t: Vector3 = q1 + d * ((q1.y - yb) / -d.y)
	var u: Vector3 = Vector3.RIGHT
	var cb: Vector3 = t - u * sg * R
	pts.append(t)
	for k2 in range(1, 13):
		var an: float = -PI * 0.5 * float(k2) / 12.0
		pts.append(cb + u * sg * R * cos(an) - d * R * sin(an))
	var bas: Vector3 = pts[pts.size() - 1]
	pts.append(Vector3(0.0, bas.y, bas.z))
	var ax_t: Vector3 = Vector3.RIGHT
	var ax_b: Vector3 = u.cross(-d).normalized()
	# sens de rotation (autour de l'axe) quand le tracteur entre dans la gare : signe de ((p − c) × direction)·axe
	var s_t: float = signf((top - ct).cross(Vector3(0, 0, fond)).dot(ax_t))
	var s_b: float = signf((t - cb).cross(d).dot(ax_b))
	return {"pts": pts, "roues": [[ct, ax_t, R, s_t], [cb, ax_b, R, s_b]], "centre": cb, "axe": ax_b, "haut": -d}


## Roue de renvoi qui tourne : nœud à part (hors de la fusion de la gare, méta « tourne »), axe local Y = `axe`.
static func roue_tournante(g: Node3D, c: Vector3, axe: Vector3, r: float) -> Node3D:
	var nd: Node3D = Node3D.new()
	nd.name = "RoueRenvoi"
	var x: Vector3 = axe.cross(Vector3.FORWARD if absf(axe.z) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(axe).normalized()
	nd.transform = Transform3D(Basis(x, axe, z), c)
	nd.set_meta("tourne", true)
	g.add_child(nd)
	_roue(nd, Vector3.ZERO, Vector3.UP, r)
	MeshMerge.merge(nd, [], "Roue")
	return nd


## Roue à rayons (renvoi du tracteur) : jante à gorge, 8 rayons, moyeu ; `axe` : axe de rotation.
static func _roue(g: Node3D, c: Vector3, axe: Vector3, r: float) -> void:
	var b1: Vector3 = axe.cross(Vector3.UP if absf(axe.y) < 0.9 else Vector3.RIGHT).normalized()
	var b2: Vector3 = axe.cross(b1).normalized()
	var n: int = 28
	for k in range(n):
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		RemonteeKit.poutre(g, c + (b1 * cos(a0) + b2 * sin(a0)) * r, c + (b1 * cos(a1) + b2 * sin(a1)) * r, 0.16, 0.16, "peinture_anthracite")
	for k2 in range(8):
		var a2: float = TAU * k2 / 8.0
		RemonteeKit.poutre(g, c, c + (b1 * cos(a2) + b2 * sin(a2)) * (r - 0.08), 0.07, 0.12, "peinture_anthracite")
	var bm: Basis = Basis(b1, axe, b2)
	RemonteeKit.cylindre(g, 0.22, 0.22, 0.35, Transform3D(bm, c), "acier", 12)


## Gare amont ouverte (photos de l'utilisateur, 01/12/2026). z = 0 : nez, la gare s'étend vers −Z. Au bout du support
## de chaque voie, une tour d'acier : poulie de tête du tracteur, sabot cintré où les porteurs passent par-dessus ;
## en bas, les deux grandes roues du demi-tour du tracteur, à moitié sous la dalle ; derrière, sur un massif de béton,
## les deux tambours d'ancrage couchés à plat, le porteur enroulé de plusieurs spires.
## `y_tracteur` : tracteur sous le porteur ; `r_renvoi` : rayon de la poulie de tête ; `lq` : du nez au bout du support.
static func gare_amont(lg: LigneRemontee, g: Node3D, hc: float, sol: Callable, y_tracteur: float = 0.32,
		r_renvoi: float = 0.30, lq: float = L_BAIE + 1.0) -> Array:
	var xv: float = lg.voie * 0.5
	var zf: float = -lq                   # bout des supports (fond des baies)
	var y_sol: float = float(sol.call(0.0, -10.0))
	var P: Dictionary = plan_quai(false, [-xv, xv], -Telepherique.D_QUAI, lg.call("demi_baie") if lg.has_method("demi_baie") else DEMI_BAIE)
	_quai_dessin(g, P, sol)
	# porteurs en gare : rails-sabots posés par la ligne (Telepherique._sabots_tph)
	var e2: float = VehiculeRemontee.E_PORTEURS_TPH * 0.5
	var zs: float = zf - 2.0 * R_ROUE_RENVOI - 2.4   # tours, derrière la roue de tête et la roue du bas
	var roues: Array = []
	var y_selle: float = hc + 0.9                 # sabot cintré des porteurs, en tête de tour
	var zt: float = zf - 16.0                     # tambours d'ancrage
	var y_massif: float = minf(float(sol.call(-xv, zt)), float(sol.call(xv, zt))) + 0.4
	var r_t: float = 2.6
	# tambours couchés à l'air libre : la Grande Motte seulement (photos). Les autres téléphériques, qui empruntent ces
	# gares, les avaient aussi : deux grandes roues noires sur une dalle beige derrière la gare, sans rien autour
	# (retour d'essai du 17/12/2026, Saulire) ; chez eux, massif d'ancrage fermé, tambours dedans.
	var tambours_vus: bool = String(lg.name).contains("grande_motte")
	for s4 in [-1.0, 1.0]:
		var x0: float = s4 * xv
		# tour : quatre montants, croix, échelle, plate-forme sous le sabot
		var yb: float = minf(float(sol.call(x0, zs)), 0.0) - 0.3
		for dx in [-1.0, 1.0]:
			for dz in [-1.0, 1.0]:
				RemonteeKit.poutre(g, Vector3(x0 + dx * 1.1, yb, zs + dz * 1.2), Vector3(x0 + dx * 0.7, y_selle - 0.3, zs + dz * 0.8), 0.26, 0.26, M)
		for k in range(1, 4):
			var y: float = lerpf(yb, y_selle - 0.3, float(k) / 4.0)
			RemonteeKit.boite_en(g, Vector3(2.0, 0.14, 0.14), Vector3(x0, y, zs - 1.0), M)
			RemonteeKit.boite_en(g, Vector3(2.0, 0.14, 0.14), Vector3(x0, y, zs + 1.0), M)
		RemonteeKit.barre(g, Vector3(x0 + s4 * 1.3, yb, zs), Vector3(x0 + s4 * 1.3, y_selle, zs), 0.03, "galva", 6)
		RemonteeKit.boite_en(g, Vector3(2.8, 0.12, 3.0), Vector3(x0, y_selle - 0.35, zs), "caillebotis")
		# sabot cintré : les porteurs y montent depuis le bout du support et en redescendent vers l'arrière
		for k2 in range(6):
			var a0: float = PI * 0.15 + PI * 0.7 * k2 / 6.0
			var a1: float = PI * 0.15 + PI * 0.7 * (k2 + 1) / 6.0
			var rs: float = 1.6
			var cs: Vector3 = Vector3(x0, y_selle - rs, zs)
			RemonteeKit.poutre(g, cs + Vector3(0, sin(a0), cos(a0)) * rs, cs + Vector3(0, sin(a1), cos(a1)) * rs, 2.0 * e2 + 0.4, 0.35, "galva_pylone")
		# porteurs : du bout du support au sommet du sabot, puis vers le tambour couché derrière
		for sp in [-1.0, 1.0]:
			var xe: float = x0 + sp * e2
			var p_selle: Vector3 = Vector3(xe, y_selle + 0.05, zs)
			RemonteeKit.barre(g, Vector3(xe, hc, zf + 1.0), p_selle, 0.025, "cable", 6)
			var p_t: Vector3 = Vector3(x0 + sp * (r_t - 0.3) * 0.5, y_massif + 0.75 + 0.15 * sp, zt + r_t * 0.85)
			RemonteeKit.barre(g, p_selle, p_t, 0.025, "cable", 6)
		# roues de tête et du bas, de même taille, qui tournent (calcul commun avec le câble : Telepherique.renvoi_gm)
		var R: Dictionary = lg.call("renvoi_gm", x0)
		for rw in R["roues"]:
			var c_l: Vector3 = (rw[0] as Vector3) - g.position
			roues.append([roue_tournante(g, c_l, rw[1], R_ROUE_RENVOI), float(rw[3]), x0])
		# roue de tête : arbre sur deux consoles jusqu'à la face avant de la tour
		var c_tete: Vector3 = (R["roues"][0][0] as Vector3) - g.position
		for sa2 in [-1.0, 1.0]:
			var pa2: Vector3 = c_tete + Vector3(sa2 * 0.35, 0, 0)
			RemonteeKit.poutre(g, pa2, Vector3(pa2.x, pa2.y, zs + 1.2), 0.22, 0.35, M)
		RemonteeKit.cylindre(g, 0.12, 0.12, 0.9, Transform3D(Basis(Vector3.BACK, PI * 0.5), c_tete), "acier", 12)
		# palier de la roue du bas : deux flasques jusqu'à la semelle
		var cr: Vector3 = (R["centre"] as Vector3) - g.position
		# (palier sur deux jambes jusqu'au sol : le quai est sur pilotis, 6 à 8 m au-dessus de la pente)
		var y_pied: float = float(sol.call(cr.x, cr.z)) - 0.3
		for sa in [-1.0, 1.0]:
			var pa: Vector3 = cr + (R["axe"] as Vector3) * sa * 0.35
			RemonteeKit.poutre(g, pa, Vector3(pa.x, y_pied, pa.z), 0.25, 0.4, M)
			RemonteeKit.boite_en(g, Vector3(0.9, 0.4, 0.9), Vector3(pa.x, y_pied, pa.z), "beton")
		# tambour couché à plat sur le massif, câble enroulé (Grande Motte seulement : ailleurs, dans le massif fermé)
		if not tambours_vus:
			continue
		var ct: Vector3 = Vector3(x0, y_massif + 0.5, zt)
		RemonteeKit.cylindre(g, r_t, r_t, 0.9, Transform3D(Basis(), ct), "peinture_anthracite", 40)
		for k3 in range(6):
			RemonteeKit.cylindre(g, r_t + 0.05, r_t + 0.05, 0.07, Transform3D(Basis(), ct + Vector3(0, -0.35 + 0.14 * k3, 0)), "cable", 40)
		for k4 in range(6):
			var a4: float = TAU * k4 / 6.0
			RemonteeKit.poutre(g, ct + Vector3(0, 0.5, 0), ct + Vector3(cos(a4), 0, sin(a4)) * r_t + Vector3(0, 0.5, 0), 0.12, 0.12, "acier_noir")
	# massif des tambours
	if tambours_vus:
		var h_m: float = maxf(y_massif - y_sol + 1.0, 1.0)
		var y_m: float = (y_massif + y_sol - 1.0) * 0.5
		if absf(y_m + h_m * 0.5) < 0.06:
			y_m = -0.06 - h_m * 0.5      # (jamais à fleur du quai : le béton lui disputait l'affichage — banc_sols_gares, 28/12/2026)
		RemonteeKit.boite_en(g, Vector3(2.0 * xv + 8.0, h_m, 9.0), Vector3(0, y_m, zt), "beton")
	else:
		# massif d'ancrage fermé (cotes ESTIMÉES) : du sol le plus bas de son emprise à 1,3 m au-dessus des tambours
		# couverts, les porteurs entrent par sa face avant ; chape grise en couronnement
		var lx: float = 2.0 * xv + 8.0
		var y_pied_m: float = INF
		for cx in [-0.5 * lx, 0.0, 0.5 * lx]:
			for cz in [zt - 4.5, zt, zt + 4.5]:
				y_pied_m = minf(y_pied_m, float(sol.call(cx, cz)))
		y_pied_m -= 0.5
		var y_tete: float = y_massif + 1.3
		RemonteeKit.boite_en(g, Vector3(lx, y_tete - y_pied_m, 9.0), Vector3(0, (y_tete + y_pied_m) * 0.5, zt), "beton")
		RemonteeKit.boite_en(g, Vector3(lx + 0.3, 0.2, 9.3), Vector3(0, y_tete + 0.1, zt), "peinture_gris")
	# poste de vigie à côté du massif
	var pv: Vector3 = Vector3(xv + 5.5, float(sol.call(xv + 5.5, zt + 3.5)), zt + 3.5)
	RemonteeKit.boite_en(g, Vector3(3.2, 2.6, 2.8), pv + Vector3(0, 1.3, 0), "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(3.25, 1.0, 2.85), pv + Vector3(0, 1.7, 0), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(3.5, 0.15, 3.1), pv + Vector3(0, 2.68, 0), "peinture_anthracite")
	return roues
