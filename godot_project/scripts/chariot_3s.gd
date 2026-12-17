class_name Chariot3S
extends RefCounted
## Chariot, pinces et suspente de la cabine 3S d'après le modèle acheté (hors dépôt, Cimes-modeles : chariot_3s.glb,
## outils/m16_chariot_3s.py), PIÈCE PAR PIÈCE et SANS DÉFORMATION : toutes les pièces à la même échelle S (étape 5 du
## chantier « mécanismes réels »). Sans le modèle : le chariot dessiné de VehiculeRemontee._zeta_chariot, aux mêmes
## cotes (voie, galets, pivot, pince : VehiculeRemontee.*_3S, tirées d'ici).
##
## Échelle (ESTIMÉE, choix de l'utilisateur du 17/12/2026) : le modèle est dessiné environ 1,4 fois trop grand (caisse :
## 2,87 m sous plafond, porte de 2,8 m, gorge des galets de 10 cm pour un porteur de 57 mm ; sa caisse est posée à 0,679
## en plan et 0,733 en hauteur, cabine_3s.glb) : S = 0,70, voie 1,05 m (aucune cote publique trouvée ; pylône du même
## vendeur : 14,9 diamètres de câble, 0,83 à 0,92 m). La suspente du modèle, intacte, fixe la hauteur de la caisse sous
## le chariot (VehiculeRemontee.H_SUSP_3S, gares recalées par hauteur_cable_gare).
##
## Repère : celui du nœud « Pince » du véhicule (x en travers, dehors de la boucle vers +x ; y en haut, 0 à l'axe des
## porteurs ; z le long de la voie). Une pièce du modèle de pivot p (PIVOTS, repère du chariot du modèle à l'échelle 1 :
## y depuis les axes des galets) est posée en (S·p.x, Y_GALET + S·p.y, S·p.z), à l'échelle S.
##   - galets (8), au contact du porteur dessiné : axe à R_GALET_CHARIOT + rayon du porteur (0,0285) au-dessus de lui,
##     tournant à v / R_GALET_CHARIOT (VehiculeRemontee.rouler) ;
##   - balanciers (4) et chapes de bout du cadre : dans le demi-chariot de leur bout ; ils suivent le porteur dessiné
##     en ligne (pylônes compris) et la courbe du demi-tour en gare (LigneRemontee._articuler_chariot_3s) ;
##   - cadre (corps, barres en U, crémaillères, poignées, auge) et articulation de la suspente : fixes sur « Pince » ;
##   - deux pinces tandem : levier (fourche, deux galets blancs, leurs axes) tournant autour de son axe ; le rail de
##     commande de la gare passe ENTRE le galet haut et le galet bas de chaque levier (LigneRemontee._rail_ouverture_3s,
##     rail()) : il monte de COURSE et fait tourner le levier de −A_OUV ; le ressort (spire et tige du modèle), entre sa
##     chape fixe sur le corps et la fourche du levier, se comprime d'autant ; le mors (dessiné : absent du modèle),
##     au bout du levier, s'écarte du flanc du tracteur. Serrage en ligne : serrage().
##   - tracteur serré sous l'auge (VehiculeRemontee.Y_PINCE_3S : sous le plan des galets, comme sur les 3S réels).

const MODELE: String = "chariot_3s"
## Échelle unique du modèle dans le jeu (voir plus haut). ESTIMÉE.
const S: float = 0.70
## Cotes du modèle à l'échelle 1 (m) : gorge et flasques des galets, demi-voie (axes des gorges), entraxe des galets
## d'un balancier, milieu d'un balancier, articulation de la suspente (x, y depuis les axes des galets), dessous de
## l'auge (le tracteur y est serré par en dessous), dessus des crémaillères (appui des pneus des lanceurs : x, y).
const R_GORGE_M: float = 0.1631
const R_FLASQUE_M: float = 0.218
const DEMI_VOIE_M: float = 0.7514
const ENTRAXE_M: float = 0.6025
const Z_BALANCIER_M: float = 0.8694
const ARTIC_M: Vector2 = Vector2(1.1240, -0.4930)
const Y_AUGE_M: float = -0.7506
const CREMAILLERE_M: Vector2 = Vector2(0.5263, 0.4954)
## Suspente : de l'articulation au toit de la caisse (m, échelle 1).
const SUSP_TOIT_M: float = 3.9626
## Rayon du tracteur serré (Ø 52 mm). ESTIMÉ.
const R_TRACTEUR: float = 0.026
## Levier : rotation de la pince ouverte (rad ; ≈ 2,6 cm au droit du mors, 1,5 cm de compression du ressort, galets
## blancs levés de 3,8 cm) ; ressort : effort pince fermée et raideur ; frottement mors-câble. ESTIMÉS (ordre de
## grandeur des pinces débrayables lourdes : 50 à 100 kN de serrage par pince).
const A_OUV: float = 0.10
const F_RESSORT_FERME: float = 50000.0
const K_RESSORT: float = 2.5e6
const MU_MORS: float = 0.20

## Pivots des pièces du chariot du modèle (repère du chariot à l'échelle 1 : x en travers, y en haut depuis les
## axes des galets, z le long de la voie ; mètres) — écrit par Cimes-modeles/outils/m16_chariot_3s.py.
const PIVOTS: Dictionary = {
	"articulation": Vector3(1.1240, -0.4930, -0.0014),
	"balancier_0": Vector3(0.7514, -0.0000, 0.8694),
	"balancier_1": Vector3(0.7514, -0.0000, -0.8694),
	"balancier_2": Vector3(-0.7514, -0.0000, 0.8694),
	"balancier_3": Vector3(-0.7514, -0.0000, -0.8694),
	"bout_ar": Vector3(-0.0000, 0.0000, 0.8694),
	"bout_av": Vector3(-0.0000, 0.0000, -0.8694),
	"cadre": Vector3(-0.0000, 0.0000, -0.0000),
	"galet_0": Vector3(0.7514, -0.0000, 1.1707),
	"galet_1": Vector3(0.7514, -0.0000, 0.5682),
	"galet_2": Vector3(0.7514, -0.0000, -0.5682),
	"galet_3": Vector3(0.7514, -0.0000, -1.1707),
	"galet_4": Vector3(-0.7514, -0.0000, 1.1707),
	"galet_5": Vector3(-0.7514, -0.0000, 0.5682),
	"galet_6": Vector3(-0.7514, -0.0000, -0.5682),
	"galet_7": Vector3(-0.7514, -0.0000, -1.1707),
	"galet_bas_0": Vector3(-1.1568, -0.2663, -0.1922),
	"galet_bas_1": Vector3(-1.1568, -0.2663, 0.1922),
	"galet_haut_0": Vector3(-1.2305, 0.2218, -0.1922),
	"galet_haut_1": Vector3(-1.2305, 0.2218, 0.1922),
	"levier_0": Vector3(-0.4140, -0.6146, -0.1916),
	"levier_1": Vector3(-0.4140, -0.6146, 0.1916),
	"ressort_0": Vector3(-0.4209, -0.2140, -0.1899),
	"ressort_0_haut": Vector3(-1.0464, 0.3124, -0.1933),
	"ressort_1": Vector3(-0.4209, -0.2140, 0.1899),
	"ressort_1_haut": Vector3(-1.0464, 0.3124, 0.1933),
	"suspente": Vector3(1.1240, -0.4930, -0.0014),
}
## Galets blancs du modèle : rayon (m, échelle 1).
const R_GALET_BLANC_M: float = 0.1114
## Rail de commande : jeu total entre le rail et les deux galets blancs (m).
const JEU_RAIL: float = 0.004
## Épaisseur de la lame du rail de commande (m ; fer plat sur chant, ESTIMÉE ; 0,07 avant le 17/12/2026, trop épaisse) :
## les deux galets d'un levier, décalés de 5 cm en travers, la chevauchent chacun par sa bande de roulement.
const L_RAIL: float = 0.03
## Largeur de la bande de roulement des galets blancs du modèle (m, échelle 1 ; mesurée dans chariot_3s.glb).
const BANDE_GALET_BLANC_M: float = 0.08

static var _mailles: Dictionary = {}
static var _verrou: Mutex = Mutex.new()


static func existe() -> bool:
	return Modeles3D.existe(MODELE)


## Hauteur des axes des galets au-dessus de l'axe des porteurs.
static func y_galet() -> float:
	return R_GORGE_M * S + 0.0285


## Point du modèle (repère du chariot à l'échelle 1) dans le repère « Pince ».
static func au_jeu(p: Vector3) -> Vector3:
	return Vector3(S * p.x, y_galet() + S * p.y, S * p.z)


## Maillages habillés (matières du moteur), partagés.
static func mailles() -> Dictionary:
	_verrou.lock()
	var deja: Dictionary = _mailles
	_verrou.unlock()
	if not deja.is_empty():
		return deja
	var res: Dictionary = {}
	var src: Dictionary = Modeles3D.maillages(MODELE)
	var habit: Callable = func(n: String) -> Material:
		return RemonteeKit.mat(n if not n.is_empty() else "noir_mat")
	for k in src:
		res[k] = Modeles3D.habiller(src[k], habit)
	_verrou.lock()
	if _mailles.is_empty():
		_mailles = res
	res = _mailles
	_verrou.unlock()
	return res


static func _piece(parent: Node3D, m: Dictionary, nom: String, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nom.to_pascal_case()
	mi.mesh = m.get(nom)
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * S), pos)
	parent.add_child(mi)
	return mi


## Chariot du modèle : galets, balanciers et chapes de bout dans les demi-chariots ({-1 : z < 0, +1 : z > 0}), cadre,
## pinces et articulation sur `ch` (« Pince »). Rend [galets (à faire tourner), pièces animées des pinces : [levier,
## ressort] × 2, liste plate].
static func construire(ch: Node3D, demis: Dictionary) -> Array:
	var m: Dictionary = mailles()
	var galets: Array = []
	var anim: Array = []
	for nom in PIVOTS:
		var n: String = nom
		var p: Vector3 = au_jeu(PIVOTS[n])
		if n.begins_with("galet_") and n.length() == 7:
			var dc: Node3D = demis[signf(p.z)]
			var g: Node3D = Node3D.new()
			g.name = "GaletChariot"
			g.position = p - dc.position
			g.set_meta("r", R_GORGE_M * S)
			dc.add_child(g)
			_piece(g, m, n, Vector3.ZERO)
			galets.append(g)
		elif n.begins_with("balancier_") or n.begins_with("bout_"):
			var dc2: Node3D = demis[signf(p.z)]
			_piece(dc2, m, n, p - dc2.position)
		elif n == "cadre" or n == "articulation":
			_piece(ch, m, n, p)
	for k in range(2):
		var lev: Node3D = Node3D.new()
		lev.name = "LevierPince3S"
		lev.position = au_jeu(PIVOTS["levier_%d" % k])
		ch.add_child(lev)
		_piece(lev, m, "levier_%d" % k, Vector3.ZERO)
		_mors(lev)
		var res: MeshInstance3D = MeshInstance3D.new()
		res.name = "RessortPince3S"
		res.mesh = m.get("ressort_%d" % k)
		ch.add_child(res)
		poser_pince([lev, res, k], 0.0)
		anim.append_array([lev, res])
	return [galets, anim]


## Mors (absents du modèle, dessinés) : le tracteur est serré de côté, à hauteur de son axe (rien sous sa génératrice
## basse : les galets de sabot des pylônes passent dessous), entre un mors fixe sous l'auge (côté +x, sur `ch`) et le
## mors mobile au bout d'un bras du levier (côté −x) ; à l'ouverture le levier tourne et le mors mobile s'écarte et
## descend. Repère du levier (non tourné) ; pince fermée, les deux mors touchent le tracteur.
static func _mors(lev: Node3D) -> void:
	var c: Vector3 = Vector3(-R_TRACTEUR - 0.02, VehiculeRemontee.Y_PINCE_3S, 0) - Vector3(lev.position.x, lev.position.y, 0)
	RemonteeKit.boite_en(lev, Vector3(0.04, 0.06, 0.16), c, "acier_noir")
	RemonteeKit.poutre(lev, Vector3(0, 0, 0), c + Vector3(-0.02, 0.0, 0), 0.05, 0.05, "acier_noir", Vector3.BACK)
	var ch: Node3D = lev.get_parent()
	var f: Vector3 = Vector3(R_TRACTEUR + 0.02, VehiculeRemontee.Y_PINCE_3S, lev.position.z)
	RemonteeKit.boite_en(ch, Vector3(0.04, 0.06, 0.16), f, "acier_noir")


## Pince dessinée (sans le modèle) : mêmes leviers, galets blancs, ressorts et cinématique que le modèle (le rail de la
## gare est le même), en poutres et cylindres. Rend [levier, ressort] × 2.
static func pince_dessin(ch: Node3D) -> Array:
	var anim: Array = []
	for k in range(2):
		var lev: Node3D = Node3D.new()
		lev.name = "LevierPince3S"
		var o: Vector3 = PIVOTS["levier_%d" % k]
		lev.position = au_jeu(o)
		ch.add_child(lev)
		var gb: Vector3 = ((PIVOTS["galet_bas_%d" % k] as Vector3) - o) * S
		var gh: Vector3 = ((PIVOTS["galet_haut_%d" % k] as Vector3) - o) * S
		var fh: Vector3 = ((PIVOTS["ressort_%d_haut" % k] as Vector3) - o) * S
		gb.z = 0.0
		gh.z = 0.0
		fh.z = 0.0
		RemonteeKit.poutre(lev, Vector3.ZERO, gb, 0.05, 0.05, "alu_pince", Vector3.BACK)
		RemonteeKit.poutre(lev, Vector3.ZERO, fh, 0.05, 0.05, "alu_pince", Vector3.BACK)
		RemonteeKit.poutre(lev, fh, gh, 0.05, 0.05, "alu_pince", Vector3.BACK)
		_mors(lev)
		for g in [gb, gh]:
			RemonteeKit.cylindre(lev, R_GALET_BLANC_M * S, R_GALET_BLANC_M * S, 0.06, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), g), "polyurethane", 16)
		var res: Node3D = Node3D.new()
		res.name = "RessortPince3S"
		ch.add_child(res)
		var l0: float = ((PIVOTS["ressort_%d_haut" % k] as Vector3) - (PIVOTS["ressort_%d" % k] as Vector3)).length()
		RemonteeKit.ressort(res, Vector3.ZERO, Vector3.UP, l0, 0.10, 0.02, 9, "bleu_ressort")
		poser_pince([lev, res, k], 0.0)
		anim.append_array([lev, res])
	return anim


## Suspente du modèle (à l'échelle S), pendue à l'articulation (`pivot`, repère du véhicule). `y_toit` : contrôle
## seulement (toit de la caisse).
static func suspente(v: Node3D, pivot: Vector3, _y_toit: float) -> void:
	var mi: MeshInstance3D = _piece(v, mailles(), "suspente", pivot)
	mi.name = "Suspente3S"


## Angle du levier pour l'ouverture t (0 fermée, 1 ouverte).
static func angle_levier(t: float) -> float:
	return -A_OUV * clampf(t, 0.0, 1.0)


static func _tourne(p: Vector3, a: float) -> Vector3:
	return Vector3(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a), p.z)


## Point du levier k (pivot du modèle `nom`) dans le repère « Pince », levier tourné pour l'ouverture t.
static func point_levier(k: int, nom: String, t: float) -> Vector3:
	var o: Vector3 = PIVOTS["levier_%d" % k]
	return au_jeu(o) + _tourne(((PIVOTS[nom] as Vector3) - o) * S, angle_levier(t))


## Extrémités du ressort k (chape fixe, chape de la fourche) pour l'ouverture t.
static func ressort(k: int, t: float) -> Array:
	return [au_jeu(PIVOTS["ressort_%d" % k]), point_levier(k, "ressort_%d_haut" % k, t)]


static func longueur_ressort(t: float) -> float:
	var r: Array = ressort(0, t)
	return (r[0] as Vector3).distance_to(r[1])


## Pose d'une pince ([levier, ressort, k]) pour l'ouverture t.
static func poser_pince(a: Array, t: float) -> void:
	var lev: Node3D = a[0]
	var res: Node3D = a[1]
	var k: int = a[2]
	lev.rotation = Vector3(0, 0, angle_levier(t))
	var r: Array = ressort(k, t)
	var b: Vector3 = r[0]
	var d: Vector3 = (r[1] as Vector3) - b
	var l: float = d.length()
	d /= l
	var e3: Vector3 = (Vector3.BACK - d * d.z).normalized()
	var e1: Vector3 = d.cross(e3)
	var l0: float = ((PIVOTS["ressort_%d_haut" % k] as Vector3) - (PIVOTS["ressort_%d" % k] as Vector3)).length()
	res.transform = Transform3D(Basis(e1 * S, d * (l / l0), e3 * S), b)


## Pose des deux pinces d'un véhicule (VehiculeRemontee._pieces_3s : [levier, ressort] × 2, liste plate de nœuds,
## copiée par indices avec le véhicule).
static func poser(pieces: Array, t: float) -> void:
	for i in range(0, pieces.size() - 1, 2):
		poser_pince([pieces[i], pieces[i + 1], i / 2], t)


## Rail de commande de la gare pour l'ouverture t, repère « Pince » : [x, y du milieu, hauteur] (lame verticale entre
## le galet haut et le galet bas des leviers, au contact des deux à JEU_RAIL près).
static func rail(t: float) -> Array:
	var b: Vector3 = point_levier(0, "galet_bas_0", t)
	var h: Vector3 = point_levier(0, "galet_haut_0", t)
	var r: float = R_GALET_BLANC_M * S
	var y0: float = b.y + r
	var y1: float = h.y - r
	return [(b.x + h.x) * 0.5, (y0 + y1) * 0.5, y1 - y0 - JEU_RAIL]


## Écart (m) entre les galets blancs d'une pince posée ([levier, ressort, k]) et le rail de l'ouverture t : 0 si
## chaque galet touche le rail (au jeu près).
static func ecart_rail(a: Array, t: float) -> float:
	var lev: Node3D = a[0]
	var k: int = a[2]
	var o: Vector3 = PIVOTS["levier_%d" % k]
	var rl: Array = rail(t)
	var r: float = R_GALET_BLANC_M * S
	var e: float = 0.0
	for nom in ["galet_bas_%d" % k, "galet_haut_%d" % k]:
		var g: Vector3 = lev.transform * (((PIVOTS[nom] as Vector3) - o) * S)
		var bord: float = float(rl[1]) + (-1.0 if nom.begins_with("galet_bas") else 1.0) * float(rl[2]) * 0.5
		e = maxf(e, absf(absf(g.y - bord) - r) - JEU_RAIL * 0.5)
		e = maxf(e, absf(g.x - float(rl[0])) - (L_RAIL + BANDE_GALET_BLANC_M * S) * 0.5)   # (galet à cheval sur la lame)
	return e


## Effort du ressort (N) et serrage du mors sur le tracteur (N) pour l'ouverture t : ressort précomprimé
## (F_RESSORT_FERME, K_RESSORT), moment autour de l'axe du levier, porté sur le mors (bras horizontal axe → tracteur).
static func efforts(t: float) -> Vector2:
	var r0: Array = ressort(0, 0.0)
	var r: Array = ressort(0, t)
	var l0: float = (r0[0] as Vector3).distance_to(r0[1])
	var l: float = (r[0] as Vector3).distance_to(r[1])
	var f: float = F_RESSORT_FERME + K_RESSORT * (l0 - l)
	var o: Vector3 = au_jeu(PIVOTS["levier_0"])
	var d: Vector3 = ((r[1] as Vector3) - (r[0] as Vector3)).normalized()
	var w: Vector3 = (r[0] as Vector3) - o
	var bras_r: float = absf(w.x * d.y - w.y * d.x)
	var bras_m: float = absf(o.y - VehiculeRemontee.Y_PINCE_3S)      # (serrage horizontal : bras vertical)
	return Vector2(f, f * bras_r / bras_m if t <= 0.0 else 0.0)


## Serrage d'une pince en ligne (N).
static func serrage() -> float:
	return efforts(0.0).y


## Effort longitudinal que les deux pinces tiennent sans glisser (N) : deux faces de serrage par pince (mors et auge).
static func tenue() -> float:
	return 2.0 * 2.0 * MU_MORS * serrage()
