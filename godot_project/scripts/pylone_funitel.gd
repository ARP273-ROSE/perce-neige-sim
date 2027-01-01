class_name PyloneFunitel
extends RefCounted
## Pylônes de funitel décrits par la station (réglage de ligne « dessin_pylones »), à la place des deux formes communes
## (PyloneRemontee._portique_bas_funitel, _tour_funitel). Rien n'est propre à une ligne : la fiche donne la forme et ses
## cotes, relevées sur les photos de chaque appareil (hors dépôt) et toutes ESTIMÉES, l'écart des câbles pour étalon.
##   {"forme": "monofut" | "treillis" | "tubes" | "portique",
##    "tete": [x, z], "fruit": [x, z]   côtés du fût en tête (m), élargissement vers le pied (m par m de hauteur),
##    "col": m                          hauteur du haut du fût, d'aplomb, avant que les jambes s'écartent,
##    "rayon": m                        jambe (rayon du tube, ou demi-côté d'une jambe en caisson) ; monofût : rayon en tête,
##    "caisson": bool                   jambes de section carrée,
##    "panneau": m, "croix": bool       hauteur des panneaux ; croix de Saint-André, ou ceintures seules,
##    "poutre": m, "mailles": n, "biais": bool   hauteur de la traverse, triangles de sa ferme, bouts en biais,
##    "ferme": "w" | "trapeze"          mailles égales, ou trois sommets seulement (milieu et quarts) entre deux montants,
##    "debord": m                       traverse au-delà du câble extérieur,
##    "virole": m, "manchon": [r, h]    monofût : hauteur constante des tronçons boulonnés, comptée depuis le haut ; pied élargi,
##    "balcons": "trains" | "secours" | ""       passerelle le long de chaque train ; nacelle d'accès au brin extérieur,
##    "echelle": "droite" | "crinoline" | "gainee", "matelas": bool, "matiere": nom de RemonteeKit.COULEURS,
##    "pas": m, "r_galet": m           entraxe et rayon des galets, quand ils ne sont pas à la norme des débrayables,
##    "cadres", "jambes", "bouts"      forme « cadres » : grand pylône de crête à train courbe (PyloneCadres),
##    "troncons": [{"de": d, "a": d, …}]         mêmes champs, pour les pylônes entre ces abscisses (m depuis l'aval)}
## Les jambes restent hors du passage des cabines : elles ne s'écartent que sous leur plancher.

const FORMES: Array = ["monofut", "treillis", "tubes", "portique", "tripode", "suspendu", "fut", "deux_futs", "cadres"]
const MATIERES: Array = ["galva_mat", "galva_pylone", "galva_patine", "galva_sombre", "peinture_gris", "peinture_anthracite", "blanc_plaque", "acier_noir", "beton"]
## Du câble au dessous des cabines (m), et de l'axe d'une voie à la face intérieure de sa cabine, balancement compris.
const SOUS_CABINE: float = 5.0
const DEMI_CABINE: float = 2.0
const DEFAUT: Dictionary = {"forme": "treillis", "tete": [1.8, 1.5], "fruit": [0.10, 0.06], "col": 0.0, "rayon": 0.16,
	"caisson": false, "panneau": 3.2, "croix": true, "poutre": 1.9, "mailles": 6, "biais": false, "ferme": "w", "debord": 0.25, "virole": 7.0, "manchon": [], "balcons": "",
	"echelle": "crinoline", "matelas": false, "matiere": "galva_pylone"}


## Fiche du pylône à l'abscisse d : défaut, ligne, puis tronçons qui le contiennent.
static func fiche(reglage: Variant, d: float) -> Dictionary:
	if not reglage is Dictionary or (reglage as Dictionary).is_empty():
		return {}
	var f: Dictionary = DEFAUT.duplicate()
	f.merge(reglage, true)
	for t in (reglage as Dictionary).get("troncons", []):
		if d >= float(t.get("de", -INF)) and d <= float(t.get("a", INF)):
			f.merge(t, true)
	return f if String(f["forme"]) in FORMES and String(f["matiere"]) in MATIERES else {}


## Entraxe des galets d'un train (m) : celui de la fiche, ou la norme des débrayables.
static func pas_galets(f: Dictionary) -> float:
	return float(f.get("pas", PyloneRemontee.PAS_GALET))


## Demi-côtés du fût à la hauteur y (repère du pylône) : col d'aplomb, puis fruit ; `yt` : haut du fût.
static func demi(f: Dictionary, y: float, yt: float, col: float) -> Vector2:
	var h: float = maxf(yt - col - y, 0.0)
	return Vector2(float(f["tete"][0]) + float(f["fruit"][0]) * h, float(f["tete"][1]) + float(f["fruit"][1]) * h) * 0.5


## Col assez long pour que le fût laisse passer les cabines jusque sous leur plancher.
static func col_utile(f: Dictionary, yt: float, y_cable: float, voie: float) -> float:
	var y_bas: float = y_cable - SOUS_CABINE
	var libre: float = 2.0 * (voie * 0.5 - DEMI_CABINE - float(f["rayon"]))
	var fx: float = float(f["fruit"][0])
	var col: float = float(f["col"])
	if fx <= 0.0:
		return col
	var permis: float = maxf(libre - float(f["tete"][0]), 0.0) / fx        # hauteur d'écartement permise au-dessus du plancher
	return maxf(col, yt - y_bas - permis)


static func fut(n: Node3D, f: Dictionary, y0: float, yt: float, y_cable: float, voie: float) -> void:
	if String(f["forme"]) == "monofut":
		_monofut(n, f, y0, yt)
		return
	if String(f["forme"]) == "tripode":
		_tripode(n, f, y0, yt, y_cable)
		return
	var m: String = f["matiere"]
	var r: float = f["rayon"]
	var col: float = clampf(col_utile(f, yt, y_cable, voie), 0.0, maxf(yt - y0 - 1.0, 0.0))
	var coin := func(sx: float, sz: float, y: float) -> Vector3:
		var c: Vector2 = demi(f, y, yt, col)
		return Vector3(sx * c.x, y, sz * c.y)
	var barre := func(a: Vector3, b: Vector3, e: float) -> void:
		if bool(f["caisson"]) or String(f["forme"]) == "treillis":
			RemonteeKit.poutre(n, a, b, 2.0 * e, 2.0 * e, m)
		else:
			RemonteeKit.barre(n, a, b, e, m, 12)
	var y_col: float = yt - col
	var pied: float = y0 + 0.35
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p: Vector3 = coin.call(sx, sz, pied)
			RemonteeKit.boite_en(n, Vector3(1.0 + 3.0 * r, 1.9, 1.0 + 3.0 * r), Vector3(p.x, y0 - 0.65, p.z), "beton")
			if y_col > pied + 0.5:
				barre.call(p, coin.call(sx, sz, y_col), r)
			if col > 0.05:
				barre.call(coin.call(sx, sz, maxf(y_col, pied)), coin.call(sx, sz, yt), r)
	# ceintures et croix : panneaux qui raccourcissent vers le haut, une ceinture au col
	var niv: Array = [pied]
	var bas: float = y_col - pied
	if bas > 1.0:
		var k: int = maxi(1, int(round(bas / float(f["panneau"]))))
		for i in range(1, k + 1):
			var u: float = float(i) / k
			niv.append(pied + bas * (u * 1.18 - u * u * 0.18))
	var kc: int = maxi(1, int(round(col / (float(f["panneau"]) * 0.8)))) if col > 0.5 else 0
	for i in range(1, kc + 1):
		niv.append(maxf(y_col, pied) + (yt - maxf(y_col, pied)) * float(i) / kc)
	var ec: float = maxf(r * 0.42, 0.045)
	var faces: Array = [[1.0, 1.0, -1.0, 1.0], [1.0, -1.0, -1.0, -1.0], [1.0, 1.0, 1.0, -1.0], [-1.0, 1.0, -1.0, -1.0]]
	for i in range(niv.size()):
		for fa in faces:
			if i > 0:
				barre.call(coin.call(fa[0], fa[1], niv[i]), coin.call(fa[2], fa[3], niv[i]), ec if bool(f["croix"]) else r * 0.8)
			if bool(f["croix"]) and i + 1 < niv.size():
				barre.call(coin.call(fa[0], fa[1], niv[i]), coin.call(fa[2], fa[3], niv[i + 1]), ec * 0.8)
				barre.call(coin.call(fa[2], fa[3], niv[i]), coin.call(fa[0], fa[1], niv[i + 1]), ec * 0.8)
	_echelle(n, f, y0, yt, 0.0, 0.0)


## Trépied : trois tubes qui se rejoignent dans un nœud sous les cabines, puis deux bras en Y qui portent la traverse et
## finissent en potences coudées (double monocâble, photos).
static func _tripode(n: Node3D, f: Dictionary, y0: float, yt: float, y_cable: float) -> void:
	var m: String = f["matiere"]
	var r: float = f["rayon"]
	var yk: float = maxf(minf(y_cable - 3.4, yt - 3.0), y0 + 2.0)
	var h: float = yk - y0
	var ex: float = 0.35 + 0.17 * h
	var ez: float = 0.30 + 0.11 * h
	var pieds: Array = [Vector3(-ex, y0, -ez), Vector3(ex, y0, -ez), Vector3(0, y0, ez * 1.5)]
	for p in pieds:
		# (massif plus profond quand les pieds s'écartent : pas de jour dessous dans la pente)
		var prof: float = 1.6 + 0.6 * absf(p.z)
		RemonteeKit.boite_en(n, Vector3(1.7, prof + 0.3, 1.7), Vector3(p.x, y0 + (0.3 - prof) * 0.5, p.z), "beton")
		var haut: Vector3 = Vector3(signf(p.x) * 0.22, yk, signf(p.z) * 0.18)
		RemonteeKit.barre(n, p + Vector3(0, 0.25, 0), haut, r, m, 14)
		RemonteeKit.barre(n, p + Vector3(0, 0.27, 0), p.lerp(haut, minf(1.1 / h, 0.5)), r + 0.02, "orange_sabot", 14)
	# entretoise à mi-hauteur entre les deux jambes jumelles
	if h > 7.0:
		var t: float = 0.45
		RemonteeKit.barre(n, (pieds[0] as Vector3).lerp(Vector3(-0.22, yk, -0.18), t), (pieds[1] as Vector3).lerp(Vector3(0.22, yk, -0.18), t), r * 0.6, m, 10)
	# nœud en caisson boulonné, bras en Y, potences
	RemonteeKit.boite_en(n, Vector3(0.95, 1.7, 0.80), Vector3(0, yk + 0.35, 0), m)
	for sx in [-1.0, 1.0]:
		var a: Vector3 = Vector3(sx * 0.25, yk + 1.0, 0)
		var b: Vector3 = Vector3(sx * 2.75, yt + 1.9, 0)
		RemonteeKit.barre(n, a, b, r, m, 14)
		RemonteeKit.barre(n, b - Vector3(sx * 0.12, 0, 0), b + Vector3(sx * 1.3, 0.05, 0), r * 0.95, m, 14)
	_echelle(n, f, y0, yk, 0.0, 0.0)


## Traverse du trépied : poutre en caisson, garde-corps des deux côtés.
static func _traverse_caisson(n: Node3D, m: String, xb: float, yb: float) -> void:
	RemonteeKit.boite_en(n, Vector3(2.0 * xb + 0.6, 0.50, 0.60), Vector3(0, yb, 0), m)
	for sz in [-1.0, 1.0]:
		for y in [0.75, 1.25]:
			RemonteeKit.boite_en(n, Vector3(2.0 * xb + 0.6, 0.05, 0.05), Vector3(0, yb + y, sz * 0.55), m)
		for i in range(7):
			RemonteeKit.boite_en(n, Vector3(0.05, 1.15, 0.05), Vector3(lerpf(-xb - 0.25, xb + 0.25, i / 6.0), yb + 0.70, sz * 0.55), m)
		RemonteeKit.boite_en(n, Vector3(2.0 * xb + 0.6, 0.05, 0.35), Vector3(0, yb + 0.15, sz * 0.45), "caillebotis")


## Fût unique : tube conique en viroles boulonnées, embase, échelle au dos.
static func _monofut(n: Node3D, f: Dictionary, y0: float, yt: float) -> void:
	var m: String = f["matiere"]
	var r1: float = f["rayon"]
	var h: float = yt - y0
	var r0: float = r1 + 0.5 * float(f["fruit"][0]) * h
	RemonteeKit.boite_en(n, Vector3(2.0 * r0 + 1.8, 2.0, 2.0 * r0 + 1.8), Vector3(0, y0 - 0.72, 0), "beton")
	RemonteeKit.cylindre(n, r0 + 0.26, r0 + 0.26, 0.08, Transform3D(Basis.IDENTITY, Vector3(0, y0 + 0.31, 0)), m, 28)
	# (tronçons de hauteur constante comptés depuis le haut : seul celui du pied change avec la hauteur du pylône)
	var niv: Array = [yt]
	while float(niv[-1]) - float(f["virole"]) > y0 + 1.5:
		niv.append(float(niv[-1]) - float(f["virole"]))
	niv.append(y0 + 0.3)
	niv.reverse()
	for i in range(niv.size() - 1):
		var ya: float = niv[i]
		var yb: float = niv[i + 1]
		var ra: float = lerpf(r0, r1, (ya - y0) / h)
		var rb: float = lerpf(r0, r1, (yb - y0) / h)
		RemonteeKit.cylindre(n, ra, rb, yb - ya, Transform3D(Basis.IDENTITY, Vector3(0, (ya + yb) * 0.5, 0)), m, 28)
		if i > 0:
			RemonteeKit.cylindre(n, ra + 0.11, ra + 0.11, 0.12, Transform3D(Basis.IDENTITY, Vector3(0, ya, 0)), m, 28)
	var mc: Array = f["manchon"]
	if mc.size() == 2 and float(mc[1]) + 1.4 < h:
		var ym: float = y0 + float(mc[1])
		RemonteeKit.cylindre(n, mc[0], mc[0], float(mc[1]) - 0.3, Transform3D(Basis.IDENTITY, Vector3(0, (y0 + 0.3 + ym) * 0.5, 0)), m, 28)
		RemonteeKit.cylindre(n, mc[0], r1 + 0.01, 1.1, Transform3D(Basis.IDENTITY, Vector3(0, ym + 0.55, 0)), m, 28)
		RemonteeKit.cylindre(n, float(mc[0]) + 0.11, float(mc[0]) + 0.11, 0.10, Transform3D(Basis.IDENTITY, Vector3(0, ym, 0)), m, 28)
	# corolle de goussets sous la traverse
	for j in range(8):
		var a: float = TAU * (j + 0.5) / 8.0
		var d: Vector3 = Vector3(cos(a), 0, sin(a))
		RemonteeKit.poutre(n, d * r1 + Vector3(0, yt - 0.7, 0), d * (r1 + 0.22) + Vector3(0, yt, 0), 0.03, 0.26, m, d)
	RemonteeKit.cylindre(n, r1 + 0.32, r1 + 0.32, 0.08, Transform3D(Basis.IDENTITY, Vector3(0, yt - 0.04, 0)), m, 28)
	_echelle(n, f, y0, yt, r0, r1)


## Échelle de service, au milieu d'un fût à jambes ou au dos (+Z) d'un monofût ; crinoline à partir de 2,5 m, ou gaine
## souple noire contre le givre.
static func _echelle(n: Node3D, f: Dictionary, y0: float, yt: float, r0: float, r1: float) -> void:
	var a: Vector3 = Vector3(0, y0 + 0.4, (r0 + 0.24) if r1 > 0.0 else 0.0)
	var b: Vector3 = Vector3(0, yt, (r1 + 0.24) if r1 > 0.0 else 0.0)
	for sx in [-0.2, 0.2]:
		RemonteeKit.poutre(n, a + Vector3(sx, 0, 0), b + Vector3(sx, 0, 0), 0.05, 0.05, "galva")
	var k: int = int((b.y - a.y) / 0.3)
	for i in range(1, k):
		var p: Vector3 = a.lerp(b, float(i) / k)
		RemonteeKit.boite_en(n, Vector3(0.40, 0.03, 0.03), p, "galva")
	var genre: String = f["echelle"]
	if genre == "droite" or b.y - a.y < 4.0:
		return
	if genre == "gainee":
		var g0: Vector3 = a.lerp(b, 3.0 / (b.y - a.y))
		RemonteeKit.barre(n, g0 + Vector3(0, 0, 0.22), b + Vector3(0, -0.6, 0.22), 0.42, "noir_mat", 14)
		return
	var tours: int = int((b.y - a.y - 2.5) / 1.4)
	for i in range(tours + 1):
		var c: Vector3 = a.lerp(b, (2.5 + 1.4 * i) / (b.y - a.y))
		var pts: PackedVector3Array = PackedVector3Array()
		for j in range(7):
			var t: float = PI * float(j) / 6.0
			pts.append(c + Vector3(0.34 * cos(t), 0, 0.62 * sin(t)))
		RemonteeKit.tube(n, pts, 0.018, "galva", 4)
	for t2 in [PI * 0.25, PI * 0.5, PI * 0.75]:
		var o: Vector3 = Vector3(0.34 * cos(t2), 0, 0.62 * sin(t2))
		RemonteeKit.poutre(n, a.lerp(b, 2.5 / (b.y - a.y)) + o, b + o, 0.03, 0.02, "galva")


## Traverse : deux fermes en treillis (membrures en caisson, mailles en W), caillebotis sur la membrure basse entre les
## deux, garde-corps, chevalets de levage. xb : demi-largeur ; yb : milieu de la membrure basse.
static func traverse(n: Node3D, f: Dictionary, xb: float, yb: float) -> void:
	if String(f["forme"]) == "tripode":
		_traverse_caisson(n, f["matiere"], xb, yb)
		return
	var m: String = f["matiere"]
	var ht: float = f["poutre"]
	var k: int = maxi(2, int(f["mailles"]))
	var zf: float = maxf(float(f["tete"][1]) * 0.5, 0.70)
	var L: float = xb + float(f["debord"])
	var trap: bool = String(f["ferme"]) == "trapeze"
	var Lh: float = L - (ht * 0.9 if bool(f["biais"]) else (0.35 if trap else 0.0))          # demi-longueur de la membrure haute
	var eb: float = 0.30 if String(f["forme"]) != "treillis" else 0.24
	for sz in [-1.0, 1.0]:
		var z: float = sz * zf
		RemonteeKit.boite_en(n, Vector3(2.0 * L, eb, 0.24), Vector3(0, yb, z), m)
		RemonteeKit.boite_en(n, Vector3(2.0 * Lh, 0.20, 0.20), Vector3(0, yb + ht, z), m)
		if trap:
			# montants penchés aux bouts, sommets aux quarts et au milieu, pieds serrés de part et d'autre du fût
			for sx in [-1.0, 1.0]:
				var nd: Array = [Vector2(Lh - 0.1, ht), Vector2(L - 0.55, 0.0), Vector2(L * 0.45, ht), Vector2(L * 0.12, 0.0), Vector2(0.12, ht)]
				for i in range(4):
					var p: Vector2 = nd[i]
					var q: Vector2 = nd[i + 1]
					RemonteeKit.poutre(n, Vector3(sx * p.x, yb + p.y, z), Vector3(sx * q.x, yb + q.y, z), 0.18, 0.16, m)
		for i in range(0 if trap else k):
			# mailles : nœuds bas aux bouts et entre les mailles, nœuds hauts au milieu — un W continu
			var x0: float = lerpf(-L + 0.15, L - 0.15, float(i) / k)
			var x1: float = lerpf(-L + 0.15, L - 0.15, float(i + 1) / k)
			var xm: float = clampf((x0 + x1) * 0.5, -Lh + 0.1, Lh - 0.1)
			RemonteeKit.poutre(n, Vector3(x0, yb, z), Vector3(xm, yb + ht, z), 0.13, 0.13, m)
			RemonteeKit.poutre(n, Vector3(xm, yb + ht, z), Vector3(x1, yb, z), 0.13, 0.13, m)
		if not bool(f["biais"]) and not trap:
			for sx in [-1.0, 1.0]:
				RemonteeKit.boite_en(n, Vector3(0.18, ht, 0.18), Vector3(sx * (L - 0.1), yb + ht * 0.5, z), m)
		# garde-corps
		for y in [0.55, 1.05]:
			RemonteeKit.poutre(n, Vector3(-L, yb + 0.15 + y, z * 0.98), Vector3(L, yb + 0.15 + y, z * 0.98), 0.035, 0.035, "galva")
	for i in range(k + 1):
		var x: float = lerpf(-L + 0.12, L - 0.12, float(i) / k)
		RemonteeKit.boite_en(n, Vector3(0.16, 0.18, 2.0 * zf), Vector3(x, yb, 0), m)
		if absf(x) < Lh:
			RemonteeKit.boite_en(n, Vector3(0.10, 0.10, 2.0 * zf), Vector3(x, yb + ht, 0), m)
	RemonteeKit.boite_en(n, Vector3(2.0 * L, 0.04, 2.0 * zf - 0.24), Vector3(0, yb + 0.14, 0), "caillebotis")


## Passerelles d'un train de galets (nœud de tête `t`, repère du train : câble à l'origine, z le long de la ligne) :
## « trains » : caillebotis à garde-corps le long du train, côté opposé à la cabine ; « secours » : petite nacelle à
## l'extérieur du seul brin extérieur. ext : côté opposé à la cabine (±1) ; dehors : brin extérieur de la ligne.
static func balcon(t: Node3D, f: Dictionary, ext: float, dehors: bool, lt: float, y_haut: float) -> void:
	var genre: String = f["balcons"]
	var m: String = f["matiere"]
	if genre == "trains":
		var x0: float = ext * 0.62
		var x1: float = ext * 1.30
		var y: float = -0.95
		var l: float = maxf(lt + 1.0, 2.4)
		RemonteeKit.boite_en(t, Vector3(0.68, 0.05, l), Vector3((x0 + x1) * 0.5, y, 0), "caillebotis")
		for yy in [0.55, 1.05]:
			RemonteeKit.poutre(t, Vector3(x1, y + yy, -l * 0.5), Vector3(x1, y + yy, l * 0.5), 0.035, 0.035, "galva")
		var k: int = maxi(2, int(l / 1.5))
		for i in range(k + 1):
			var z: float = lerpf(-l * 0.5, l * 0.5, float(i) / k)
			RemonteeKit.boite_en(t, Vector3(0.04, 1.05, 0.04), Vector3(x1, y + 0.52, z), "galva")
			RemonteeKit.boite_en(t, Vector3(0.72, 0.07, 0.07), Vector3((x0 + x1) * 0.5, y - 0.06, z), m)
		for sz in [-0.45, 0.45]:
			RemonteeKit.boite_en(t, Vector3(0.09, y_haut - y, 0.09), Vector3(x0, (y_haut + y) * 0.5, sz), m)
	elif genre == "secours" and dehors:
		var xa: float = ext * 0.75
		var xe: float = ext * 1.75
		RemonteeKit.boite_en(t, Vector3(1.0, 0.10, 0.9), Vector3((xa + xe) * 0.5, -1.25, 0), "caillebotis")
		for sz2 in [-0.32, 0.32]:
			var pts: PackedVector3Array = PackedVector3Array([Vector3(ext * 0.55, y_haut, sz2), Vector3(xa, y_haut - 0.25, sz2),
				Vector3(xa + ext * 0.1, -0.6, sz2), Vector3(xa + ext * 0.1, -1.7, sz2)])
			RemonteeKit.tube(t, pts, 0.045, m, 6)
