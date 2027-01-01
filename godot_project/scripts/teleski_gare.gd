class_name TeleskiGare
extends RefCounted
## Gares des téléskis (retour d'utilisateur, 25/10/2026 : « les téléskis, à
## refaire entièrement, deux familles »). Pas de quai ni de plate-forme : la
## gare est posée sur la neige, la trace part du sol réel.
##
## Débrayables (TKD, Poma et dérivés) — photos Commons « Plan du Jeu POMA »,
## « Platter lift machinery », « Arve téléski », « Platter lift final post » :
## un mât rond porte la poulie horizontale ; en aval, une potence au-dessus du
## départ tient le MAGASIN, rail incliné où les perches débrayées pendent
## côte à côte jusqu'au lanceur ; en amont, un anneau de guidage entoure la
## poulie. Contrepoids de tension pendu au bout de la potence.
##
## À enrouleurs (TKE, T-bar) — photo Commons « Hundseck Bühlertallift » :
## portique en treillis à deux jambes en A de chaque côté, poulie pendue
## sous la poutre ; les boîtiers à enrouleur font le tour sur le câble.
##
## Les deux : couloir de départ entre filets, tapis au point de départ,
## cabane du perchman, motoréducteur en amont.

var lg: LigneRemontee

const Logos: GDScript = preload("res://scripts/logos_remontees.gd")
const ParcoursDepart: GDScript = preload("res://scripts/parcours_depart.gd")          # tracé de la file d'attente
const DECALE_FILE_TKD: float = 0.55   # bord intérieur de la file des TKD, à côté de l'axe du départ (sous le magasin)
const DECALE_FILE_TKE: float = 1.35   # celle des enrouleurs : au-delà des jambes de la gare et des archets qui font le tour
const PAS_FILE: float = 1.6           # m entre deux skieurs de la file


## La file d'attente est À CÔTÉ de l'axe du départ, côté extérieur, au téléski débrayable (le rideau des perches pend
## au-dessus de l'axe) comme à l'enrouleur (les perches y font le tour de la poulie).
static func decale_file(l: LigneRemontee) -> float:
	return DECALE_FILE_TKD if l.famille == "perche_debrayable" else DECALE_FILE_TKE


## Place du rang `rg` de la file (repère de la ligne, x et z ; y nul), sur le tracé de ParcoursDepart : 0, au point de prise ; de
## 0 à 1, il s'y rend depuis le portillon ; 1 et plus, dans la file.
static func place_file(l: LigneRemontee, rg: float) -> Vector3:
	var c: PackedVector2Array = ParcoursDepart.de(l).chemin()
	var p: Vector2 = c[3].lerp(c[2], clampf(rg, 0.0, 1.0)) + Vector2(0.0, PAS_FILE * maxf(rg - 1.0, 0.0))
	return l.vers_ligne_aval(Vector3(p.x, 0.0, p.y))


## Entrée de la file (repère de la ligne) : [milieu, y nul ; largeur]. La banderole d'une ligne fermée s'y tend, en travers.
static func entree_file(l: LigneRemontee) -> Array:
	var e: Array = ParcoursDepart.de(l).entree()
	return [l.vers_ligne_aval(e[0]), e[1]]


## Entraxe des perches à la glissière : rideau douille contre douille (téléski de la Dore 1 fermé : une soixantaine de perches,
## tout le parc, sur 4 m environ ; 30/12/2026, 0,12 avant).
const PAS_MAGASIN: float = 0.07
const ECART_PREMIERE: float = 0.55   # la première perche, seule au bout, détachée du paquet


## Recul sur le rail de la k-ième perche de la file (0 : au déclencheur).
static func recul_magasin(k: int) -> float:
	return 0.0 if k == 0 else ECART_PREMIERE + (k - 1) * PAS_MAGASIN


func _init(l: LigneRemontee) -> void:
	lg = l


## Sol sous (x, z) du repère de la GARE (gare aval d'un TKD coudé : tournée de LigneRemontee.rot_aval autour du nez).
func _sol_g(x: float, z: float) -> float:
	if lg.rot_aval != 0.0 and z > -lg.longueur_h() * 0.5:
		var q: Vector3 = lg.vers_ligne_aval(Vector3(x, 0, z))
		return lg._sol(q.x, q.z)
	return lg._sol(x, z)


## Sol réel sous (x, z) du repère de la gare g, dans ce repère.
func _gy(g: Node3D, x: float, z: float) -> float:
	return _sol_g(x, z) - g.position.y


func construire(g: Node3D, aval: bool, znez: float, zc: float) -> void:
	if lg.famille == "perche_debrayable":
		if aval:
			_portique_tkd(g, zc)
			_glissiere(g, zc)
			_guides_tkd(g, zc)
		elif lsp():
			_arrivee_lsp(g, zc)
			_anneau_guidage(g, zc)
		elif lg.tkd_dessin_2026():
			_retour_suspendu(g, zc)
			_anneau_guidage(g, zc)
		else:
			_mat_poma(g, aval, zc)
			_anneau_guidage(g, zc)
	elif retour_photo(aval):
		RetourTeleski.enrouleurs(self, g, zc)
	else:
		_gare_enrouleurs(g, aval, zc)
	_tension_ou_motrice(g, aval, zc)
	if aval:
		_depart(g, znez, zc)
	else:
		_arrivee(g, zc)


## Retour d'un téléski à enrouleurs sur caisson incliné (RetourTeleski) : toutes les lignes, sauf le dessin Montaval.
func retour_photo(aval: bool) -> bool:
	return not aval and lg.famille != "perche_debrayable" and not montaval()


# --- structures ---------------------------------------------------------------------



## Téléskis Montaval (Signal, Montet, Savonnette…) : constructeur local, gares d'un autre dessin.
func montaval() -> bool:
	return lg.constructeur.to_lower().contains("montaval")


## TKD : tous à charpente et garage droit (reportages RM.net du Signal, du Chardonnet, du Col du Palet, de
## Combe Folle, du 3000 et du Pays Désert : charpente surélevée, perches en rideau au garage, poulie motrice
## en tête ; aucun n'a de tour à magasin en hélice).
func tkd() -> bool:
	return lg.famille == "perche_debrayable"


## Gare de départ (motrice) d'un TKD, refaite le 16/11/2026 sur le retour d'un utilisateur et les photos du
## Chardonnet (vues de l'amont, du côté et de l'arrière) : une charpente à poteaux carrés, AU MILIEU de la gare,
## porte une passerelle en caillebotis inclinée comme le câble, garde-corps des deux côtés, escalier raide qui
## redescend vers l'amont (matelas orange au pied). Le rail du magasin est fixé AU NIVEAU de la passerelle, par
## des consoles horizontales sur son limon ; les perches pendent le long de son bord. La roue motrice (Ø 1,8 m,
## décalée côté montée : LigneRemontee.x_poulie) est en porte-à-faux au bout arrière, inclinée dans l'axe du
## brin montée, réducteur et moteur sur elle, arceau tubulaire autour. Le brin retour passe sous une grande
## poulie pleine, verticale, 1 m avant la roue, sur le flanc de la passerelle (LigneRemontee.poulie_retour_tkd).
const L_PASSERELLE: float = 0.90     # largeur du caillebotis
const DY_PASSERELLE: float = 0.22    # caillebotis au-dessus du câble du brin montée (niveau du rail)
const Z_ESCALIER: float = 1.6        # haut de l'escalier (bout amont de la passerelle)
const PENTE_ESCALIER: float = 1.0    # 45° (55° avant le 29/11/2026 : infranchissable au pas du joueur)
const Z_PORTIQUES: Array = [3.1, 5.4]


## Hauteur (repère de la gare) du caillebotis de la passerelle à z.
func _y_passerelle(z: float) -> float:
	return lg.H_CABLE_GARE + LigneRemontee.PENTE_TKD * z + DY_PASSERELLE


## Bout arrière de la passerelle : au ras de la jante de la roue.
func _z_fin_passerelle(zc: float) -> float:
	return zc - LigneRemontee.R_POULIE_TKD - 0.15


func _portique_tkd(g: Node3D, zc: float) -> void:
	var H: float = lg.H_CABLE_GARE
	var Rp: float = LigneRemontee.R_POULIE_TKD
	var xm: float = lg._x_brin(true)
	var sm: float = signf(xm)
	var cx: float = lg.x_poulie(true)
	var th: float = atan(LigneRemontee.PENTE_TKD)
	var yr: float = H + lg.dz_roue_tkd()
	var c: Vector3 = Vector3(cx, yr, zc)
	var b: Basis = Basis(Vector3.RIGHT, -th)
	var u: Vector3 = b * Vector3.UP
	var m: String = "galva"
	var dl: float = L_PASSERELLE * 0.5
	var z0: float = Z_ESCALIER
	var z1: float = _z_fin_passerelle(zc)
	# --- passerelle : caillebotis, deux limons, garde-corps des deux côtés ---
	var pa: Vector3 = Vector3(cx, _y_passerelle(z0), z0)
	var pb: Vector3 = Vector3(cx, _y_passerelle(z1), z1)
	RemonteeKit.poutre(g, pa, pb, L_PASSERELLE, 0.04, "caillebotis")
	for sx in [-1.0, 1.0]:
		var dx: Vector3 = Vector3(sx * dl, 0, 0)
		RemonteeKit.poutre(g, pa + dx + Vector3(0, -0.08, 0), pb + dx + Vector3(0, -0.08, 0), 0.06, 0.18, m)
		RemonteeKit.barre(g, pa + dx + Vector3(0, 1.05, 0), pb + dx + Vector3(0, 1.05, 0), 0.022, m, 6)
		RemonteeKit.barre(g, pa + dx + Vector3(0, 0.55, 0), pb + dx + Vector3(0, 0.55, 0), 0.014, m, 5)
		var nbp: int = 5
		for k in range(nbp + 1):
			var q: Vector3 = pa.lerp(pb, float(k) / nbp) + dx
			RemonteeKit.barre(g, q, q + Vector3(0, 1.05, 0), 0.018, m, 5)
	# garde-corps du bout arrière (devant la roue)
	RemonteeKit.barre(g, pb + Vector3(-dl, 1.05, 0), pb + Vector3(dl, 1.05, 0), 0.022, m, 6)
	RemonteeKit.barre(g, pb + Vector3(-dl, 0.55, 0), pb + Vector3(dl, 0.55, 0), 0.014, m, 5)
	# --- charpente : deux portiques de poteaux carrés au milieu de la gare, croix de contreventement ---
	var xp: float = dl - 0.06
	var pieds: Array = []
	for zp in Z_PORTIQUES:
		var yt: float = _y_passerelle(zp) - 0.17
		for sx2 in [-1.0, 1.0]:
			var x: float = cx + sx2 * xp
			var y0: float = _gy(g, x, zp)
			RemonteeKit.boite_en(g, Vector3(0.55, 0.30, 0.55), Vector3(x, y0 + 0.02, zp), "beton")
			RemonteeKit.boite_en(g, Vector3(0.16, yt - y0, 0.16), Vector3(x, (yt + y0) * 0.5, zp), m)
			pieds.append(Vector3(x, y0, zp))
		# traverses du portique (sous la passerelle et à mi-hauteur), croix dans son plan
		var yg: float = maxf(pieds[pieds.size() - 1].y, pieds[pieds.size() - 2].y)
		RemonteeKit.poutre(g, Vector3(cx - xp, yt - 0.06, zp), Vector3(cx + xp, yt - 0.06, zp), 0.10, 0.12, m)
		var ym: float = lerpf(yg, yt, 0.55)
		RemonteeKit.poutre(g, Vector3(cx - xp, ym, zp), Vector3(cx + xp, ym, zp), 0.08, 0.08, m)
		RemonteeKit.barre(g, Vector3(cx - xp, ym, zp), Vector3(cx + xp, yt - 0.1, zp), 0.016, m, 5)
		RemonteeKit.barre(g, Vector3(cx + xp, ym, zp), Vector3(cx - xp, yt - 0.1, zp), 0.016, m, 5)
	# lisses et croix entre les deux portiques, de chaque côté
	var za: float = Z_PORTIQUES[0]
	var zb: float = Z_PORTIQUES[1]
	for sx3 in [-1.0, 1.0]:
		var x3: float = cx + sx3 * xp
		var yb0: float = _gy(g, x3, za) + 0.5
		var yb1: float = _gy(g, x3, zb) + 0.5
		var yh0: float = _y_passerelle(za) - 0.35
		var yh1: float = _y_passerelle(zb) - 0.35
		var ymi0: float = (yb0 + yh0) * 0.5
		var ymi1: float = (yb1 + yh1) * 0.5
		RemonteeKit.poutre(g, Vector3(x3, ymi0, za), Vector3(x3, ymi1, zb), 0.08, 0.08, m)
		RemonteeKit.barre(g, Vector3(x3, yb0, za), Vector3(x3, ymi1, zb), 0.018, m, 5)
		RemonteeKit.barre(g, Vector3(x3, ymi0, za), Vector3(x3, yb1, zb), 0.018, m, 5)
		RemonteeKit.barre(g, Vector3(x3, ymi0, za), Vector3(x3, yh1, zb), 0.018, m, 5)
		RemonteeKit.barre(g, Vector3(x3, yh0, za), Vector3(x3, ymi1, zb), 0.018, m, 5)
	# --- escalier raide vers l'amont, mains courantes, matelas orange au pied ---
	var ysol: float = _gy(g, cx, z0 - 2.5)
	var hesc: float = pa.y - ysol
	var pe: Vector3 = Vector3(cx, ysol, z0 - hesc / PENTE_ESCALIER)
	for sx4 in [-1.0, 1.0]:
		var dx4: Vector3 = Vector3(sx4 * 0.36, 0, 0)
		RemonteeKit.poutre(g, pa + dx4, pe + dx4, 0.05, 0.16, m)
		RemonteeKit.barre(g, pa + dx4 + Vector3(0, 1.0, 0), pe + dx4 + Vector3(0, 1.0, 0), 0.02, m, 6)
		for k4 in [0.0, 0.33, 0.66, 1.0]:
			var q4: Vector3 = pa.lerp(pe, k4) + dx4
			RemonteeKit.barre(g, q4, q4 + Vector3(0, 1.0, 0), 0.016, m, 5)
	var nm: int = int(hesc / 0.22)
	for k5 in range(1, nm):
		var q5: Vector3 = pa.lerp(pe, float(k5) / nm)
		RemonteeKit.boite_en(g, Vector3(0.68, 0.025, 0.20), q5, "caillebotis")
	var bm: Basis = Basis(Vector3.RIGHT, -atan(PENTE_ESCALIER) + PI * 0.5)
	var pm: Vector3 = pa.lerp(pe, 1.0 - 1.0 / maxf(hesc, 1.2)) + Vector3(0, -0.05, -0.30)
	RemonteeKit.coussin(g, Vector3(1.05, 2.0, 0.40), Transform3D(bm, pm), "mousse_orange", 0.08)
	# --- roue motrice en porte-à-faux : deux longerons depuis le portique arrière, potence, arceau ---
	var tete: Vector3 = c + u * 0.80
	var yl: float = _y_passerelle(zb) - 0.17
	for sx6 in [-1.0, 1.0]:
		RemonteeKit.poutre(g, Vector3(cx + sx6 * xp, yl, zb), Vector3(cx + sx6 * 0.30, yr - 0.32, zc + 0.35), 0.10, 0.16, m)
	RemonteeKit.poutre(g, Vector3(cx - 0.30, yr - 0.32, zc + 0.35), Vector3(cx + 0.30, yr - 0.32, zc + 0.35), 0.12, 0.12, m)
	RemonteeKit.cylindre(g, 0.09, 0.09, 0.40, Transform3D(b, c - u * 0.18), "acier", 10)                # fusée de la roue
	RemonteeKit.boite(g, Vector3(0.60, 0.45, 0.60), Transform3D(b, c + u * 0.55), "blanc_plaque")      # réducteur
	RemonteeKit.coussin(g, Vector3(0.50, 0.55, 0.82), Transform3D(b, c + u * 0.56 + b * Vector3(0, 0, 0.72)), "assise_grise", 0.10)     # bâche du moteur
	RemonteeKit.barre(g, pb + Vector3(0, 1.05, 0), tete, 0.03, m, 6)
	var arceau: PackedVector3Array = PackedVector3Array()
	for k7 in range(13):
		var a7: float = PI * float(k7) / 12.0
		arceau.append(c + b * Vector3(-cos(a7) * (Rp + 0.28) * sm, 0.10, sin(a7) * (Rp + 0.28)))
	RemonteeKit.tube(g, arceau, 0.03, m, 6)
	RemonteeKit.barre(g, arceau[0], Vector3(arceau[0].x, _y_passerelle(z1) + 1.05, z1), 0.03, m, 6)
	RemonteeKit.barre(g, arceau[12], Vector3(arceau[12].x, _y_passerelle(z1) + 1.05, z1), 0.03, m, 6)
	# l'arceau redescend jusqu'au sol derrière la roue (photo de la roue vue de l'arrière)
	var ar: Vector3 = arceau[6]
	RemonteeKit.barre(g, ar, Vector3(ar.x, _gy(g, ar.x, ar.z), ar.z), 0.03, m, 6)
	# petite plate-forme d'entretien au-dessus du réducteur : caillebotis et garde-corps sur trois côtés
	var pf: Vector3 = c + Vector3(0, 0.95, 0.15)
	RemonteeKit.boite_en(g, Vector3(1.0, 0.03, 1.0), pf, "caillebotis")
	for q8 in [Vector3(-0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5), Vector3(0.5, 0, -0.5)]:
		RemonteeKit.barre(g, pf + q8, pf + q8 + Vector3(0, 0.95, 0), 0.016, m, 5)
	for y8 in [0.5, 0.95]:
		RemonteeKit.barre(g, pf + Vector3(-0.5, y8, -0.5), pf + Vector3(-0.5, y8, 0.5), 0.016, m, 5)
		RemonteeKit.barre(g, pf + Vector3(-0.5, y8, 0.5), pf + Vector3(0.5, y8, 0.5), 0.016, m, 5)
		RemonteeKit.barre(g, pf + Vector3(0.5, y8, 0.5), pf + Vector3(0.5, y8, -0.5), 0.016, m, 5)
	RemonteeKit.barre(g, pb + Vector3(0, 0, 0), pf + Vector3(0, 0, -0.5), 0.03, m, 6)       # échelle d'accès (montant)
	# --- grande poulie de renvoi du brin retour, sur le flanc de la passerelle : chape et jambe de force ---
	var pc: Vector3 = lg.poulie_retour_tkd() - Vector3(0, g.position.y, 0)
	# (dans le plan du brin retour qui file vers son premier pylône : LigneRemontee._tangence_retour_tkd)
	var w_r: Vector2 = lg._tangence_retour_tkd()[1]
	_poulie_verticale(g, pc, Rp, -1.0, atan2(-w_r.x, -w_r.y))
	var xl: float = cx - sm * dl
	RemonteeKit.poutre(g, Vector3(xl, pc.y, pc.z), Vector3(pc.x - sm * 0.20, pc.y, pc.z), 0.12, 0.12, m)
	RemonteeKit.poutre(g, Vector3(xl, _y_passerelle(pc.z) - 0.08, pc.z), Vector3(xl, pc.y + 0.06, pc.z), 0.10, 0.10, m)
	RemonteeKit.barre(g, Vector3(xl, _y_passerelle(pc.z - 0.9) - 0.08, pc.z - 0.9), Vector3(xl, pc.y, pc.z), 0.022, m, 5)
	RemonteeKit.barre(g, Vector3(xl, _y_passerelle(pc.z + 0.9) - 0.08, pc.z + 0.9), Vector3(xl, pc.y, pc.z), 0.022, m, 5)
	# --- poulie de compression du brin montée au nez (retour d'utilisateur du 26/11/2026 : « il manque une poulie
	# verticale au départ du TKD, sinon l'angle du câble est fantôme ») : le brin descend de la roue le long du
	# magasin (PENTE_TKD) puis remonte vers le premier pylône — le creux est tenu par-dessus. Potence au sol côté
	# extérieur, axe en porte-à-faux : la pince passe côté intérieur.
	# (Ø 1 m comme les poulies de pylône — retour d'essai PWA du 01/12/2026 : « elle doit être plus grosse »)
	var Rv: float = PyloneRemontee.R_POULIE_PYL_TKD
	var pv: Vector3 = Vector3(xm, lg.y_cable(0.0) - g.position.y + Rv + 0.02, 0.0)
	_poulie_verticale(g, pv, Rv)
	DepartTeleski.charpente(self, g, zc, pv)
	# panneau de la ligne sur le portique avant, face au départ
	var lab: MeshInstance3D = RemonteeKit.texte_fige(g, lg.nom_court().to_upper(), 64, 0.004, Color(0.08, 0.20, 0.55))
	var xs: float = cx - sm * xp
	lab.position = Vector3(xs, _gy(g, xs, za) + 2.6, za - 0.10)
	lab.rotation = Vector3(0, PI, 0)


## Poulie verticale de la gare de départ (plan vertical tourné de `lacet` autour de Y ; 0 : plan YZ). Dessin des
## poulies de pylône (retour d'essai PWA du 01/12/2026 : « mets le design poulie pylône aux deux poulies verticales des
## gares départs » — avant, voile plein à trous peints : PyloneRemontee.dessiner_roue_tkd). Elle TOURNE (retour d'essai
## PC du 29/11/2026) : nœud à part, axe local Y couché sur l'axe de la roue, entraîné par le câble qui passe dessous —
## `sens` +1 : le câble y file vers −Z (brin montée), −1 vers +Z (brin retour) ; vitesse angulaire v / R
## (LigneRemontee._poulies_3s).
func _poulie_verticale(g: Node3D, c: Vector3, R: float, sens: float = 1.0, lacet: float = 0.0) -> void:
	var pivot: Node3D = Node3D.new()
	pivot.name = "PoulieVerticale"
	pivot.transform = Transform3D(Basis(Vector3.UP, lacet) * Basis(Vector3.BACK, -PI * 0.5), c)     # local Y → axe de la roue
	g.add_child(pivot, true)
	var roue: Node3D = Node3D.new()
	roue.name = "Roue"
	roue.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)     # X de la roue → Y du pivot
	pivot.add_child(roue)
	PyloneRemontee.dessiner_roue_tkd(roue, R - 0.012)
	MeshMerge.merge(roue, [], "Roue")
	lg._poulies_3s.append([pivot, sens * lg.vitesse / maxf(R, 0.05)])


## Escalier et passerelle de la gare de départ d'un TKD praticables à pied (retour d'essai PC du 29/11/2026 : « je
## n'arrive pas à prendre l'escalier pour monter dans la gare du bas des TKD » — il n'avait aucune collision, et une
## boîte au pied, sous le matelas, le barrait). Repère de la ligne, boîtes alignées : marches pleines jusqu'au sol
## (contremarche de hesc / nm ≤ 0,22 m, sous SkieurJoueur.MARCHE_MAX), plancher de la passerelle en tronçons de
## 0,4 m qui suivent sa pente, garde-corps des deux côtés et au bout, côtés de l'escalier. Le matelas est mou : rien.
func _collisions_escalier(y0: float, zc: float) -> Array:
	var r: Array = []
	var cx: float = lg.x_poulie(true)
	var dl: float = L_PASSERELLE * 0.5
	var z0: float = Z_ESCALIER
	var z1: float = _z_fin_passerelle(zc)
	var ya: float = y0 + _y_passerelle(z0)
	var ysol: float = _sol_g(cx, z0 - 2.5)
	var hesc: float = ya - ysol
	# (micro-marches de 5 cm : une rampe à 45° pour le pas du joueur, qui avance de RAYON + 6 cm à 40 cm au plus
	# au-dessus de ses pieds — les vraies marches de 22 cm sur 22 le bloquaient sur la suivante)
	var nm: int = int(ceil(hesc / 0.05))
	if nm < 2:
		return r
	var dh: float = hesc / nm
	var t: float = dh / PENTE_ESCALIER                   # giron
	for k in range(1, nm):
		var yk: float = ya - dh * k
		var zk: float = z0 - t * k
		var yb: float = minf(_sol_g(cx, zk), yk - 0.05)
		r.append([Vector3(0.68, yk - yb, t + 0.005), Vector3(cx, (yk + yb) * 0.5, zk)])
	# palier du haut de l'escalier, puis le caillebotis
	var n_p: int = maxi(int(ceil((z1 - z0) / 0.4)), 1)
	for k2 in range(n_p):
		var za: float = lerpf(z0 - t * 0.5, z1, float(k2) / n_p)
		var zb: float = lerpf(z0 - t * 0.5, z1, float(k2 + 1) / n_p)
		var ym: float = y0 + _y_passerelle((za + zb) * 0.5)
		r.append([Vector3(L_PASSERELLE, 0.10, zb - za + 0.02), Vector3(cx, ym - 0.05, (za + zb) * 0.5)])
		for sx in [-1.0, 1.0]:
			r.append([Vector3(0.05, 1.05, zb - za + 0.02), Vector3(cx + sx * (dl + 0.03), ym + 0.52, (za + zb) * 0.5)])
	r.append([Vector3(L_PASSERELLE + 0.1, 1.05, 0.05), Vector3(cx, y0 + _y_passerelle(z1) + 0.52, z1 + 0.03)])
	# côtés de l'escalier (mains courantes à 1 m, limons) : tronçons de 0,4 m qui suivent sa pente
	var lz: float = hesc / PENTE_ESCALIER
	var n3: int = maxi(int(ceil(lz / 0.4)), 1)
	for k3 in range(n3):
		var zk3: float = z0 - lz * (k3 + 0.5) / n3
		var yk3: float = ya - hesc * (k3 + 0.5) / n3
		for sx3 in [-1.0, 1.0]:
			r.append([Vector3(0.05, 1.3, lz / n3 + 0.02), Vector3(cx + sx3 * 0.40, yk3 + 0.5, zk3)])
	return r


## Guides des perches au demi-tour de la gare motrice d'un TKD (schéma Poma de la gare, remontees-mecaniques.net tk24,
## repères 9.1 et 9.2 : « tubes et câbles de guidage empêchent tout écart latéral des suspentes dès leur arrivée sous la
## poulie motrice » ; retour d'essai PC du 29/11/2026 : « il faut des guides perches quand la perche fait demi-tour en
## haut et en bas, pour ne pas partir dans tous les sens ») : deux tubes d'acier cintrés en U, horizontaux dans le plan
## de la roue, à 0,7 et 1,4 m sous elle, qui en contournent l'arrière juste en dehors des perches (articulation à
## TKD_X_ATTACHE du câble) et se prolongent le long des deux brins ; suspentes jusqu'à la charpente.
func _guides_tkd(g: Node3D, zc: float) -> void:
	var H: float = lg.H_CABLE_GARE
	for niv in [0.7, 1.4]:
		var pts: PackedVector3Array = tube_guide(lg, zc, niv)
		var n: int = pts.size() - 3
		# (photos : tube noir le long du magasin et du retour, gaine bleue dans l'arrondi)
		RemonteeKit.tube(g, pts, 0.035, "noir_mat", 8)
		RemonteeKit.tube(g, pts.slice(1, n + 2), 0.041, "bleu_ressort", 8)
		# suspentes : aux bouts et au sommet du U, jusqu'au niveau du câble + 0,3 (charpente)
		for q in [pts[0], pts[pts.size() - 1]]:
			var qq: Vector3 = q
			if niv > 1.0 and qq == pts[0]:
				for po in DepartTeleski.poteaux(lg, zc):
					var zp: float = (po as Vector2).y
					var qp: Vector3 = pts[0].lerp(pts[1], clampf((zp - pts[0].z) / maxf(pts[1].z - pts[0].z, 0.01), 0.0, 1.0))
					RemonteeKit.barre(g, qp, Vector3((po as Vector2).x, qp.y, zp), 0.018, "galva", 6)
				continue
			RemonteeKit.barre(g, qq, Vector3(qq.x, H + lg.dz_roue_tkd() * 0.5 + 0.3, qq.z), 0.018, "galva", 6)
	# guide du bas (photos) : il ramène le pied des perches dans l'alignement du paquet ; gaine bleue dans l'arrondi
	var bas: PackedVector3Array = tube_bas(lg, zc)
	RemonteeKit.tube(g, bas, 0.035, "noir_mat", 8)
	RemonteeKit.tube(g, bas.slice(6, 23), 0.041, "bleu_ressort", 8)
	for po2 in DepartTeleski.poteaux(lg, zc):
		var zb: float = (po2 as Vector2).y
		var qb: Vector3 = bas[22].lerp(bas[23], clampf((bas[22].z - zb) / maxf(bas[22].z - bas[23].z, 0.01), 0.0, 1.0))
		RemonteeKit.barre(g, qb, Vector3((po2 as Vector2).x, qb.y, zb), 0.018, "galva", 6)
	# (bout du retour pendu au tube du dessus)
	RemonteeKit.barre(g, bas[1], tube_guide(lg, zc, 1.4)[18], 0.018, "galva", 6)
	# potence coudée derrière la roue (photos) : elle descend jusqu'au guide du bas et tient les autres par des chaînes
	var dos: Vector3 = bas[14]
	var y_p: float = H + lg.dz_roue_tkd() + 0.45
	var zp2: float = dos.z + 0.38
	RemonteeKit.tube(g, PackedVector3Array([Vector3(dos.x, y_p, zc + 0.2), Vector3(dos.x, y_p, zp2 - 0.30), Vector3(dos.x, y_p - 0.04, zp2 - 0.14),
		Vector3(dos.x, y_p - 0.14, zp2 - 0.04), Vector3(dos.x, y_p - 0.30, zp2), Vector3(dos.x, dos.y + 0.12, zp2)]), 0.032, "galva", 8)
	for niv in [0.7, 1.4, NIV_BAS]:
		var q2: Vector3 = tube_guide(lg, zc, niv)[9] if niv < NIV_BAS else dos
		RemonteeKit.tube(g, PackedVector3Array([Vector3(dos.x, q2.y + 0.16, zp2), Vector3(dos.x, q2.y + 0.05, (zp2 + q2.z) * 0.5), q2]), 0.009, "acier", 4)


## Guide du bas : à NIV_BAS sous le câble. `q` : chemin de la perche depuis l'entrée de l'arrondi (négatif : brin retour).
## Il s'évase sur le brin retour pour cueillir une perche qui se balance, la serre dans l'arrondi, puis longe le paquet.
const NIV_BAS: float = 2.6               # (photo de profil : juste au-dessus des têtes, aux 58 % de la perche)
const EVASE_BAS: float = 3.0


static func jeu_guide_bas(q: float) -> float:
	var arc: float = PI * LigneRemontee.R_POULIE_TKD
	if q < 0.0:
		return lerpf(0.22, 0.61, smoothstep(0.0, 1.0, clampf(-q / EVASE_BAS, 0.0, 1.0)))
	return lerpf(0.22, 0.10, smoothstep(0.0, 1.0, clampf((q / arc - 0.6) / 0.4, 0.0, 1.0)))


## Écart maximal (rad) d'une perche contre le guide du bas : jeu moins les rayons du tube et de la perche, à
## NIV_BAS − 0,45 m sous l'articulation.
static func plafond_guide_bas(q: float) -> float:
	return minf(LigneRemontee.PLAFOND_GUIDE_TKD, atan((jeu_guide_bas(q) - 0.055) / (NIV_BAS - VehiculeRemontee.TKD_ATTACHE)))


## 24 points, du brin retour (0 à 5) à l'arrondi (6 à 22) et au bout du magasin (23), repère de la gare.
static func tube_bas(l: LigneRemontee, zc: float) -> PackedVector3Array:
	var sm: float = signf(l._x_brin(true))
	var b: Basis = Basis(Vector3.RIGHT, -atan(LigneRemontee.PENTE_TKD))
	var c: Vector3 = Vector3(l.x_poulie(true), l.H_CABLE_GARE + l.dz_roue_tkd(), zc) - b * Vector3.UP * NIV_BAS
	var r0: float = LigneRemontee.R_POULIE_TKD + VehiculeRemontee.TKD_X_ATTACHE
	var ex: Vector3 = b * Vector3.RIGHT * sm
	var ez: Vector3 = b * Vector3.BACK
	var pts: PackedVector3Array = PackedVector3Array()
	for k in range(6):
		var d: float = EVASE_BAS * (1.0 - k / 6.0)
		pts.append(c - ex * (r0 + jeu_guide_bas(-d)) - ez * d)
	for k in range(17):
		var a: float = PI * k / 16.0
		var r: float = r0 + jeu_guide_bas(a * LigneRemontee.R_POULIE_TKD)
		pts.append(c - ex * (r * cos(a)) + ez * (r * sin(a)))
	pts.append(c + ex * (r0 + jeu_guide_bas(1.0e3)) - ez * (zc - DepartTeleski.Z_AVANT + 0.6))
	return pts


## Tube de guidage à `niv` m sous la roue (repère de la gare) : brin montée, demi-cercle derrière la roue, brin retour (3 m).
## Celui du bas (1,4) est la goulotte noire tout le long du magasin, tenue par le poteau côté piste.
static func tube_guide(l: LigneRemontee, zc: float, niv: float) -> PackedVector3Array:
	var sm: float = signf(l._x_brin(true))
	var b: Basis = Basis(Vector3.RIGHT, -atan(LigneRemontee.PENTE_TKD))
	var c: Vector3 = Vector3(l.x_poulie(true), l.H_CABLE_GARE + l.dz_roue_tkd(), zc) - b * Vector3.UP * niv
	var r: float = LigneRemontee.R_POULIE_TKD + VehiculeRemontee.TKD_X_ATTACHE + 0.22
	var ex: Vector3 = b * Vector3.RIGHT
	var ez: Vector3 = b * Vector3.BACK
	var pts: PackedVector3Array = PackedVector3Array([c + ex * (sm * r) - ez * (1.5 if niv < 1.0 else zc - DepartTeleski.Z_AVANT + 0.6)])
	for k in range(17):
		var a: float = PI * float(k) / 16.0
		pts.append(c + ex * (sm * r * cos(a)) + ez * (r * sin(a)))
	pts.append(c - ex * (sm * r) - ez * 3.0)
	return pts


## Point de la glissière à u (0 : débrayage, à la sortie de la roue ; 1 : déclencheur), repère de la ligne : l'axe du brin
## montée lui-même. Les douilles du magasin y sont enfilées, tenues par le rail (_glissiere) ; le câble passe au milieu de
## toutes sans les toucher (alésage plus large que lui).
func _rail_glissiere(u: float, Hc: float, zc: float) -> Vector3:
	var z: float = lerpf(zc - 0.6, 1.2, u)
	return Vector3(lg._x_brin(true), Hc + LigneRemontee.PENTE_TKD * z, z)


## Chalet du préposé Montaval : soubassement de pierre, bardage de mélèze, vitres, toit à deux pans enneigé.
func _chalet(g: Node3D, b: Vector3, t: Vector3, cote: float) -> void:
	RemonteeKit.boite_en(g, Vector3(t.x + 0.1, 1.0, t.z + 0.1), b + Vector3(0, 0.45, 0), "pierre")
	RemonteeKit.boite_en(g, Vector3(t.x, t.y - 0.9, t.z), b + Vector3(0, 0.95 + (t.y - 0.9) * 0.5, 0), "bois_meleze")
	RemonteeKit.boite_en(g, Vector3(0.04, 0.9, 1.6), b + Vector3(-cote * (t.x * 0.5 + 0.01), 1.55, 0), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(1.3, 0.9, 0.04), b + Vector3(0, 1.55, -(t.z * 0.5 + 0.01)), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(0.8, 1.9, 0.04), b + Vector3(0, 1.1, t.z * 0.5 + 0.01), "bois_fonce")
	for s in [-1.0, 1.0]:
		var pan: Transform3D = Transform3D(Basis(Vector3.BACK, -s * 0.45), b + Vector3(s * (t.x * 0.25 + 0.1), t.y + 0.30, 0))
		RemonteeKit.boite(g, Vector3(t.x * 0.62, 0.12, t.z + 0.7), pan, "toit_brun")
		RemonteeKit.boite(g, Vector3(t.x * 0.60, 0.14, t.z + 0.6), pan.translated_local(Vector3(0, 0.12, 0)), "neige_damee")


## Arrivées « lâcher sous poulie » à poulie flottante (reportages RM.net du Col du Palet et du Pays Désert) :
## la poulie de tension, sur un fût tubulaire blanc, est tirée vers l'arrière par des câbles qui montent au
## sommet d'un poussard (mât en treillis incliné vers elle) ; contrepoids cylindrique blanc au pied du
## poussard ; barres de protection rouges. Cotes estimées sur photo.


func lsp() -> bool:
	return String(lg.name) in DonneesStation.table("LIGNES_LSP")


func _arrivee_lsp(g: Node3D, zc: float) -> void:
	var R: float = lg.voie * 0.5
	var H: float = lg.H_CABLE_GARE + lg.dz_arrivee_tkd()          # (roue d'arrivée dans le plan du câble)
	var y0: float = _gy(g, 0.0, zc)
	# fût blanc sous la poulie, mousse rouge au pied
	RemonteeKit.boite_en(g, Vector3(1.0, 0.4, 1.0), Vector3(0, y0 - 0.1, zc), "beton")
	RemonteeKit.cylindre(g, 0.17, 0.17, H - 0.3 - y0, Transform3D(Basis.IDENTITY, Vector3(0, (H - 0.3 + y0) * 0.5, zc)), "blanc_plaque", 14)
	RemonteeKit.cylindre(g, 0.30, 0.30, 1.6, Transform3D(Basis.IDENTITY, Vector3(0, y0 + 0.8, zc)), "mousse_rouge", 12)
	# poussard : deux montants et des barreaux, du sol (en arrière) jusqu'au-dessus de la poulie
	var zb: float = zc - (R + 3.5)
	var yb: float = _gy(g, 0.0, zb)
	var haut: Vector3 = Vector3(0, H + 3.0, zc - (R + 1.6))
	var bas: Vector3 = Vector3(0, yb, zb)
	for sx in [-0.28, 0.28]:
		RemonteeKit.barre(g, bas + Vector3(sx, 0, 0), haut + Vector3(sx * 0.6, 0, 0), 0.05, "galva", 6)
	var n: int = int(bas.distance_to(haut) / 0.45)
	for k in range(1, n):
		var q: Vector3 = bas.lerp(haut, float(k) / n)
		var e: float = lerpf(0.28, 0.17, float(k) / n)
		RemonteeKit.barre(g, q - Vector3(e, 0, 0), q + Vector3(e, 0, 0), 0.02, "galva", 4)
	RemonteeKit.boite_en(g, Vector3(1.0, 0.4, 1.0), Vector3(0, yb - 0.1, zb), "beton")
	# câbles de tension, du sommet du poussard au chevêtre de la poulie
	for sx2 in [-0.25, 0.25]:
		RemonteeKit.barre(g, haut + Vector3(sx2, 0, 0), Vector3(sx2, H + 0.5, zc - 0.4), 0.012, "cable", 5)
	# contrepoids cylindrique blanc au pied du poussard
	var xc: float = 1.1
	var yc: float = _gy(g, xc, zb + 0.4)
	RemonteeKit.cylindre(g, 0.45, 0.45, 2.4, Transform3D(Basis.IDENTITY, Vector3(xc, yc + 1.2, zb + 0.4)), "blanc_plaque", 18)
	RemonteeKit.barre(g, haut, Vector3(xc, yc + 2.4, zb + 0.4), 0.012, "cable", 5)
	# barres de protection rouges, couchées vers la poulie de part et d'autre
	for sx3 in [-1.0, 1.0]:
		var pied: Vector3 = Vector3(sx3 * (R + 1.6), _gy(g, sx3 * (R + 1.6), zc - 1.0), zc - 1.0)
		RemonteeKit.poutre(g, pied, pied + Vector3(-sx3 * 0.9, 1.6, 0.5), 0.24, 0.24, "mousse_rouge")


## Magasin des perches débrayées : deux fers ronds de part et d'autre du haut des douilles, qui les tiennent dans l'axe du
## câble (RAIL_DOUILLE), tenu au niveau de la passerelle par des consoles horizontales ; déclencheur double au bout,
## au-dessus du skieur.
const RAIL_DOUILLE: float = 0.028        # m : fers à 45° au-dessus de la douille (rayon 26 mm), à 2 mm d'elle — ESTIMÉ


func _glissiere(g: Node3D, zc: float) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var s0: float = lg.s_debrayage()
	var s1: float = lg.s_lancement()
	var nb: int = 60
	for k in range(nb + 1):
		var s: float = lerpf(s0, s1, float(k) / nb)
		pts.append(rail_local(s) - Vector3(0, g.position.y, 0) + Vector3(0, RAIL_DOUILLE, 0))
	for dx in [-RAIL_DOUILLE, RAIL_DOUILLE]:
		var pts2: PackedVector3Array = PackedVector3Array()
		for p in pts:
			pts2.append(p + Vector3(dx, 0, 0))
		RemonteeKit.tube(g, pts2, 0.012, "acier", 6)
	# consoles horizontales du limon de la passerelle au rail (même niveau), une par mètre
	var sm: float = signf(lg._x_brin(true))
	var xl: float = lg.x_poulie(true) + sm * L_PASSERELLE * 0.5
	var z_cons: float = -1.0e9
	for k2 in range(nb + 1):
		var p2: Vector3 = pts[k2]
		if absf(p2.z - z_cons) < 0.9 or p2.z < Z_ESCALIER or p2.z > _z_fin_passerelle(zc):
			continue
		z_cons = p2.z
		RemonteeKit.poutre(g, Vector3(xl, p2.y + 0.035, p2.z), Vector3(p2.x - sm * 0.05, p2.y + 0.035, p2.z), 0.05, 0.03, "galva")
		RemonteeKit.barre(g, Vector3(xl, _y_passerelle(p2.z) - 0.08, p2.z), Vector3(xl, p2.y + 0.035, p2.z), 0.016, "galva", 5)
	# lâcheur, au bout du rail
	var pl: Vector3 = pts[nb]
	DepartTeleski.lacheur(g, pl, sm)
	# le bout du rail, au-delà de la passerelle, tenu par une console depuis le haut de l'escalier
	RemonteeKit.barre(g, Vector3(xl, _y_passerelle(Z_ESCALIER) + 0.5, Z_ESCALIER), pl + Vector3(0, 0.05, 0), 0.02, "galva", 5)
	RemonteeKit.barre(g, Vector3(xl, _y_passerelle(Z_ESCALIER) - 0.08, Z_ESCALIER), pl + Vector3(0, 0.05, 0), 0.02, "galva", 5)


## Point de la glissière à l'abscisse s de la boucle (repère de la ligne), du débrayage au déclencheur.
func rail_local(s: float) -> Vector3:
	var Hc: float = lg.H_CABLE_GARE + lg.terrain(0.0)
	var s0: float = lg.s_debrayage()
	var s1: float = lg.s_lancement()
	return _rail_glissiere(clampf((s - s0) / maxf(s1 - s0, 0.01), 0.0, 1.0), Hc, lg.l_gare)


## Mât Poma : fût rond sous la poulie, massif de béton, mousse jaune au pied.
func _mat_poma(g: Node3D, aval: bool, zc: float) -> void:
	var H: float = lg.H_CABLE_GARE + (lg.dz_arrivee_tkd() if not aval and tkd() else 0.0)
	var y0: float = _gy(g, 0.0, zc)
	var h: float = H - 0.30 - y0
	RemonteeKit.boite_en(g, Vector3(1.6, 0.6, 1.6), Vector3(0, y0 - 0.15, zc), "beton")
	RemonteeKit.cylindre(g, 0.30, 0.24, h, Transform3D(Basis.IDENTITY, Vector3(0, y0 + h * 0.5, zc)), "galva", 18)
	RemonteeKit.cylindre(g, 0.42, 0.42, 1.8, Transform3D(Basis.IDENTITY, Vector3(0, y0 + 0.9, zc)), "mousse_jaune", 16)
	# échelons soudés côté arrière
	var sg: float = 1.0 if aval else -1.0
	var y: float = y0 + 2.2
	while y < H - 0.6:
		RemonteeKit.barre(g, Vector3(-0.2, y, zc + sg * 0.30), Vector3(0.2, y, zc + sg * 0.30), 0.015, "galva", 5)
		y += 0.32
	if not aval and tkd():
		_jambe_et_contrepoids(g, zc, y0)
	# plate-forme de visite à claire-voie autour de la tête, garde-corps
	var yp: float = H + 0.78
	RemonteeKit.boite_en(g, Vector3(2.6, 0.06, 2.6), Vector3(0, yp, zc), "caillebotis")
	for k in range(4):
		var a: float = PI * 0.5 * k
		var u: Vector3 = Vector3(cos(a), 0, sin(a))
		var t: Vector3 = Vector3(-sin(a), 0, cos(a))
		RemonteeKit.barre(g, Vector3(0, yp + 1.0, zc) + u * 1.3 - t * 1.3, Vector3(0, yp + 1.0, zc) + u * 1.3 + t * 1.3, 0.025, "galva", 6)
		RemonteeKit.barre(g, Vector3(0, yp, zc) + u * 1.3 + t * 1.3, Vector3(0, yp + 1.0, zc) + u * 1.3 + t * 1.3, 0.025, "galva", 6)


## Gare amont des TKD (photos du Chardonnet, de Combe Folle, du 3000) : une jambe de force inclinée part du
## sol, en arrière de la poulie, jusqu'à un cadre en tête qui la relie au fût ; contrepoids de tension (bloc
## de béton entre deux glissières) le long du fût. Cotes estimées sur photo.
func _jambe_et_contrepoids(g: Node3D, zc: float, y0: float) -> void:
	var H: float = lg.H_CABLE_GARE + lg.dz_arrivee_tkd()          # (roue d'arrivée dans le plan du câble)
	var sg: float = -1.0                                # arrière de la gare amont (−z)
	var zj: float = zc + sg * (lg.voie * 0.5 + 3.5)
	var yj: float = _gy(g, 0.0, zj)
	var haut: Vector3 = Vector3(0, H + 0.75, zc + sg * 0.8)
	RemonteeKit.boite_en(g, Vector3(1.0, 0.5, 1.0), Vector3(0, yj - 0.1, zj), "beton")
	RemonteeKit.poutre(g, Vector3(0, yj, zj), haut, 0.32, 0.32, "galva")
	RemonteeKit.poutre(g, Vector3(0, H + 0.75, zc), haut, 0.22, 0.30, "galva")
	for sx in [-0.9, 0.9]:
		RemonteeKit.poutre(g, Vector3(sx, H + 0.75, zc - 0.9), Vector3(sx, H + 0.75, zc + 0.9), 0.14, 0.20, "galva")
	# contrepoids
	var xc: float = -0.75
	var yc: float = lerpf(y0, H, 0.45)
	for dz in [-0.32, 0.32]:
		RemonteeKit.barre(g, Vector3(xc, y0 + 0.4, zc + dz), Vector3(xc, H - 0.4, zc + dz), 0.035, "galva", 6)
	RemonteeKit.boite_en(g, Vector3(0.7, 1.5, 0.55), Vector3(xc, yc, zc), "beton")
	RemonteeKit.barre(g, Vector3(xc, yc + 0.75, zc), Vector3(xc, H - 0.3, zc), 0.012, "cable", 5)


## Retour suspendu d'un TKD (photo d'un retour prise sur place, 15/12/2026) : la roue à rayons, inclinée dans le
## plan du câble qui arrive, FLOTTE au bout du câble : un moufle la tire vers la tête d'un fût incliné planté derrière elle
## (hors du tour des perches), où pend le contrepoids (RetourTeleski.contrepoids, photos du 21/12/2026) ; une petite poulie de déviation sur poteau sous chaque brin, côté ligne. Cotes ESTIMÉES.
func _retour_suspendu(g: Node3D, zc: float) -> void:
	RetourTeleski.contrepoids(self, g, zc)
	var R: float = lg.voie * 0.5
	var bas: Basis = Basis(Vector3.RIGHT, atan(lg.pente_arrivee_tkd()))
	var cp: Vector3 = Vector3(lg.x_poulie(false), lg.H_CABLE_GARE + lg.dz_arrivee_tkd(), zc)
	# poulies de déviation sur poteaux, sous chaque brin, côté ligne (axe en travers, dans le plan de la roue)
	for montee in [true, false]:
		var xb: float = lg._x_brin(montee)
		var pt: Vector3 = cp + bas * Vector3(xb - cp.x, 0.0, R + 2.5)
		var c: Vector3 = pt - Vector3(0, 0.27, 0)
		var xpo: float = xb + signf(xb) * 0.95          # (hors du couloir du skieur tracté)
		var yp: float = _gy(g, xpo, c.z)
		RemonteeKit.cylindre(g, 0.25, 0.25, 0.08, Transform3D(Basis(Vector3.BACK, PI * 0.5), c), "peinture_anthracite", 16)
		RemonteeKit.boite_en(g, Vector3(absf(xpo - xb) + 0.1, 0.10, 0.10), Vector3((xpo + xb) * 0.5, c.y, c.z), "galva")
		RemonteeKit.cylindre(g, 0.09, 0.08, c.y + 0.05 - yp, Transform3D(Basis.IDENTITY, Vector3(xpo, (c.y + yp) * 0.5, c.z)), "galva", 10)
		RemonteeKit.cylindre(g, 0.22, 0.22, 1.5, Transform3D(Basis.IDENTITY, Vector3(xpo, yp + 0.75, c.z)), "mousse_orange", 12)


## Anneau de guidage de la gare amont Poma : les perches tournent avec le
## câble autour de la poulie, l'anneau les tient à l'écart du mât.
func _anneau_guidage(g: Node3D, zc: float) -> void:
	var H: float = lg.H_CABLE_GARE + lg.dz_arrivee_tkd()          # (roue d'arrivée dans le plan du câble)
	var R: float = lg.voie * 0.5
	var c: Vector3 = Vector3(0, H - 0.9, zc)
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.RIGHT, Vector3.BACK, R + 0.55, 0.0, TAU, 48), 0.04, "galva", 8)
	for k in range(6):
		var a: float = TAU * k / 6.0
		var u: Vector3 = Vector3(cos(a), 0, sin(a))
		RemonteeKit.barre(g, c + u * (R + 0.55), Vector3(0, H + 0.6, zc) + u * 0.9, 0.03, "galva", 6)


## Gare d'un téléski à enrouleurs (vidéo du TKE2 du Montet) : deux colonnes-
## caissons en acier de part et d'autre de la poulie, une poutre en travers
## qui la porte, une plate-forme à garde-corps au-dessus ; en aval, le local
## blanc de la motrice sur la plate-forme ; mousses rouges au pied, échelle.
func _gare_enrouleurs(g: Node3D, aval: bool, zc: float) -> void:
	var H: float = lg.H_CABLE_GARE
	var R: float = lg.voie * 0.5
	var xc: float = R + 0.9
	var yb: float = H + 0.55                          # dessous de la poutre
	if montaval():
		if aval:
			_futs_montaval(g, zc, yb, xc)
		else:
			_colonnes_arrivee_montaval(g, zc, yb)
	for sx in ([] if montaval() else [-1.0, 1.0]):
		var y0: float = _gy(g, sx * xc, zc)
		RemonteeKit.boite_en(g, Vector3(0.9, 0.5, 0.9), Vector3(sx * xc, y0 - 0.1, zc), "beton")
		RemonteeKit.boite_en(g, Vector3(0.42, yb + 0.5 - y0, 0.42), Vector3(sx * xc, (yb + 0.5 + y0) * 0.5, zc), "galva")
		RemonteeKit.boite_en(g, Vector3(0.62, 1.9, 0.62), Vector3(sx * xc, y0 + 0.95, zc), "mousse_rouge")
		# échelle sur la colonne côté extérieur
		var xe: float = sx * (xc + 0.32)
		for dz in [-0.22, 0.22]:
			RemonteeKit.barre(g, Vector3(xe, y0 + 2.0, zc + dz), Vector3(xe, yb + 1.6, zc + dz), 0.018, "galva", 5)
		var y2: float = y0 + 2.2
		while y2 < yb + 1.5:
			RemonteeKit.barre(g, Vector3(xe, y2, zc - 0.22), Vector3(xe, y2, zc + 0.22), 0.014, "galva", 4)
			y2 += 0.3
	# poutre en travers, palier de la poulie dessous
	RemonteeKit.boite_en(g, Vector3(2.0 * xc + 0.5, 0.5, 0.6), Vector3(0, yb + 0.25, zc), "galva")
	RemonteeKit.boite_en(g, Vector3(0.7, H + 0.55 - (H + 0.15), 0.7), Vector3(0, (yb + H + 0.15) * 0.5, zc), "acier_noir")
	# plate-forme et garde-corps
	var yp: float = yb + 0.55
	var lx: float = 2.0 * xc + 1.4
	var lz: float = 3.6
	RemonteeKit.boite_en(g, Vector3(lx, 0.06, lz), Vector3(0, yp, zc), "caillebotis")
	for c in [[Vector3(-lx * 0.5, 0, -lz * 0.5), Vector3(lx * 0.5, 0, -lz * 0.5)], [Vector3(lx * 0.5, 0, -lz * 0.5), Vector3(lx * 0.5, 0, lz * 0.5)],
			[Vector3(lx * 0.5, 0, lz * 0.5), Vector3(-lx * 0.5, 0, lz * 0.5)], [Vector3(-lx * 0.5, 0, lz * 0.5), Vector3(-lx * 0.5, 0, -lz * 0.5)]]:
		var a: Vector3 = (c[0] as Vector3) + Vector3(0, yp, zc)
		var b: Vector3 = (c[1] as Vector3) + Vector3(0, yp, zc)
		RemonteeKit.barre(g, a + Vector3(0, 1.05, 0), b + Vector3(0, 1.05, 0), 0.025, "galva", 6)
		RemonteeKit.barre(g, a + Vector3(0, 0.55, 0), b + Vector3(0, 0.55, 0), 0.02, "galva", 6)
		var n: int = maxi(1, int(a.distance_to(b) / 1.2))
		for k in range(n + 1):
			var q: Vector3 = a.lerp(b, float(k) / n)
			RemonteeKit.barre(g, q, q + Vector3(0, 1.05, 0), 0.022, "galva", 5)
	if aval:
		# local de la motrice : caisse blanche, vitres sombres, toit plat (Montaval : plus large, bandeau
		# vitré tout autour, photos du Montet)
		var c2: Vector3 = Vector3(0, yp, zc + 0.3)
		if montaval():
			RemonteeKit.boite_en(g, Vector3(2.0 * xc, 2.0, 2.6), c2 + Vector3(0, 1.0, 0), "blanc_plaque")
			RemonteeKit.boite_en(g, Vector3(2.0 * xc + 0.02, 0.7, 2.62), c2 + Vector3(0, 1.4, 0), "vitrage_sombre")
			RemonteeKit.boite_en(g, Vector3(2.0 * xc + 0.2, 0.10, 2.8), c2 + Vector3(0, 2.05, 0), "blanc_plaque")
		RemonteeKit.boite_en(g, Vector3(2.4, 2.1, 2.4), c2 + Vector3(0, 1.05, 0), "blanc_plaque")
		RemonteeKit.boite_en(g, Vector3(2.6, 0.12, 2.6), c2 + Vector3(0, 2.16, 0), "peinture_anthracite")
		for sx2 in [-1.0, 1.0]:
			RemonteeKit.boite_en(g, Vector3(0.03, 0.8, 1.6), c2 + Vector3(sx2 * 1.215, 1.35, 0), "vitrage_sombre")
		RemonteeKit.boite_en(g, Vector3(1.6, 0.8, 0.03), c2 + Vector3(0, 1.35, -1.215), "vitrage_sombre")


## TKE Montaval (photos du Montet) : trois fûts tubulaires galvanisés ancrés au rocher, deux à l'arrière et un
## seul à l'avant, vérins de réglage en tête des fûts, mousses rouges au pied, échelle au fût avant.
func _futs_montaval(g: Node3D, zc: float, yb: float, xc: float) -> void:
	for p in [Vector2(-xc, zc + 1.2), Vector2(xc, zc + 1.2), Vector2(0.0, zc - 1.4)]:
		var y0: float = _gy(g, p.x, p.y)
		RemonteeKit.boite_en(g, Vector3(0.9, 0.5, 0.9), Vector3(p.x, y0 - 0.1, p.y), "beton")
		RemonteeKit.cylindre(g, 0.26, 0.26, yb + 0.5 - y0, Transform3D(Basis.IDENTITY, Vector3(p.x, (yb + 0.5 + y0) * 0.5, p.y)), "galva", 16)
		RemonteeKit.cylindre(g, 0.36, 0.36, 1.9, Transform3D(Basis.IDENTITY, Vector3(p.x, y0 + 0.95, p.y)), "mousse_rouge", 14)
		RemonteeKit.cylindre(g, 0.12, 0.12, 0.9, Transform3D(Basis.IDENTITY, Vector3(p.x + 0.3, yb - 0.4, p.y)), "acier", 10)
	# poutres en long qui relient les fûts arrière au fût avant, sous la plate-forme
	for sx in [-1.0, 1.0]:
		RemonteeKit.poutre(g, Vector3(sx * xc, yb + 0.25, zc + 1.2), Vector3(0, yb + 0.25, zc - 1.4), 0.24, 0.4, "galva")
	var ya: float = _gy(g, 0.0, zc - 1.4)
	for dx in [-0.22, 0.22]:
		RemonteeKit.barre(g, Vector3(dx, ya + 2.0, zc - 1.75), Vector3(dx, yb + 1.6, zc - 1.75), 0.018, "galva", 5)
	var y2: float = ya + 2.2
	while y2 < yb + 1.5:
		RemonteeKit.barre(g, Vector3(-0.22, y2, zc - 1.75), Vector3(0.22, y2, zc - 1.75), 0.014, "galva", 4)
		y2 += 0.3


## Arrivée d'un TKE Montaval (photos de la gare amont du Montet) : deux colonnes galvanisées carrées dans l'axe,
## une à chaque bout du cadre, sans mousse ; portique en tête au-dessus de la plate-forme ; échelle sur la
## colonne arrière. Cotes estimées sur photo.
const Z_COLONNES_ARRIVEE: float = 1.9


func _colonnes_arrivee_montaval(g: Node3D, zc: float, yb: float) -> void:
	for sz in [-1.0, 1.0]:
		var z: float = zc + sz * Z_COLONNES_ARRIVEE
		var y0: float = _gy(g, 0.0, z)
		RemonteeKit.boite_en(g, Vector3(1.0, 0.5, 1.0), Vector3(0, y0 - 0.1, z), "beton")
		RemonteeKit.boite_en(g, Vector3(0.55, yb + 0.5 - y0, 0.55), Vector3(0, (yb + 0.5 + y0) * 0.5, z), "galva")
		# plats de renfort en tête de colonne
		RemonteeKit.boite_en(g, Vector3(0.75, 0.5, 0.75), Vector3(0, yb + 0.1, z), "galva")
	# poutre en long sous la plate-forme, d'une colonne à l'autre
	RemonteeKit.poutre(g, Vector3(0, yb + 0.25, zc - Z_COLONNES_ARRIVEE), Vector3(0, yb + 0.25, zc + Z_COLONNES_ARRIVEE), 0.4, 0.5, "galva")
	# portique en tête : deux montants et une traverse au-dessus de la plate-forme
	var yp: float = yb + 0.55
	for sx in [-1.4, 1.4]:
		RemonteeKit.poutre(g, Vector3(sx, yp, zc), Vector3(sx, yp + 2.6, zc), 0.16, 0.16, "galva")
	RemonteeKit.poutre(g, Vector3(-1.9, yp + 2.6, zc), Vector3(1.9, yp + 2.6, zc), 0.18, 0.24, "galva")
	# échelle sur la colonne arrière (côté opposé à la ligne : −z à l'amont)
	var ze: float = zc - Z_COLONNES_ARRIVEE - 0.35
	var ye: float = _gy(g, 0.0, ze)
	for dx in [-0.22, 0.22]:
		RemonteeKit.barre(g, Vector3(dx, ye, ze), Vector3(dx, yp + 1.0, ze), 0.018, "galva", 5)
	var y2: float = ye + 0.3
	while y2 < yp:
		RemonteeKit.barre(g, Vector3(-0.22, y2, ze), Vector3(0.22, y2, ze), 0.014, "galva", 4)
		y2 += 0.3


## Portique en treillis (enrouleurs) : poutre en long au-dessus de la poulie,
## deux jambes en A à chaque bout, hors de la boucle des perches.
func _portique(g: Node3D, aval: bool, zc: float) -> void:
	var H: float = lg.H_CABLE_GARE
	var R: float = lg.voie * 0.5
	var m: String = "vert_treillis" if lg.constructeur.to_lower().contains("doppelmayr") else "galva"
	var yb: float = H + 1.0
	var z0: float = zc - (R + 1.2)
	var z1: float = zc + (R + 1.2)
	_poutre_treillis(g, Vector3(0, yb, z0), Vector3(0, yb, z1), 0.55, m)
	for z in [z0, z1]:
		for sx in [-1.0, 1.0]:
			var pied: Vector3 = Vector3(sx * (R + 1.0), _gy(g, sx * (R + 1.0), z), z)
			_poutre_treillis(g, pied, Vector3(sx * 0.15, yb - 0.3, z), 0.35, m, Vector3(0, 0, 1))
			RemonteeKit.boite_en(g, Vector3(0.7, 0.4, 0.7), pied + Vector3(0, -0.1, 0), "beton")
			RemonteeKit.cylindre(g, 0.20, 0.20, 1.2, Transform3D(Basis.IDENTITY, pied + Vector3(-sx * 0.10, 0.6, 0)), "mousse_rouge", 12)
		RemonteeKit.poutre(g, Vector3(-(R + 0.6), yb - 1.6, z), Vector3(R + 0.6, yb - 1.6, z), 0.10, 0.10, m)


## Poutre en treillis de a à b : deux membrures et des diagonales en zigzag
## dans le plan qui contient `plan` (vertical par défaut).
func _poutre_treillis(g: Node3D, a: Vector3, b: Vector3, h: float, m: String, plan: Vector3 = Vector3.UP) -> void:
	var t: Vector3 = (b - a).normalized()
	var n: Vector3 = (plan - t * plan.dot(t)).normalized() * h * 0.5
	RemonteeKit.poutre(g, a + n, b + n, 0.09, 0.09, m)
	RemonteeKit.poutre(g, a - n, b - n, 0.09, 0.09, m)
	var l: float = a.distance_to(b)
	var nb: int = maxi(int(l / (h * 1.1)), 1)
	for k in range(nb):
		var p0: Vector3 = a.lerp(b, float(k) / nb)
		var p1: Vector3 = a.lerp(b, float(k + 1) / nb)
		var sgn: float = 1.0 if k % 2 == 0 else -1.0
		RemonteeKit.barre(g, p0 + n * sgn, p1 - n * sgn, 0.025, m, 5)
		RemonteeKit.barre(g, p0 + n, p0 - n, 0.022, m, 5)


## Aval : contrepoids de tension pendu à une poulie verticale au bout de
## la gare ; amont : motoréducteur sur la tête (posé par la poulie).
func _tension_ou_motrice(g: Node3D, aval: bool, zc: float) -> void:
	if true:
		return       # (motrice en aval, tension en amont : pas de contrepoids au départ)
	var H: float = lg.H_CABLE_GARE
	var R: float = lg.voie * 0.5
	var zt: float = zc + R + 1.3
	var c: Vector3 = Vector3(0, H + 0.95, zt)
	RemonteeKit.tube(g, RemonteeKit.arc(c, Vector3.BACK, Vector3.UP, 0.55, 0.0, TAU, 28), 0.05, "acier_noir", 6)
	for k in range(6):
		var a: float = TAU * k / 6.0
		RemonteeKit.barre(g, c, c + Vector3(0, sin(a), cos(a)) * 0.55, 0.02, "acier_noir", 5)
	RemonteeKit.poutre(g, Vector3(0, H + 1.2, zc), c + Vector3(0, 0.25, 0), 0.16, 0.16, "galva")
	# câble de tension et bloc de béton pendu, guidé par deux rails
	var yb: float = _gy(g, 0.0, zt + 0.55)
	var ybloc: float = yb + 1.4
	RemonteeKit.barre(g, c + Vector3(0, 0, 0.55), Vector3(0, ybloc + 0.6, zt + 0.55), 0.012, "cable", 5)
	RemonteeKit.boite_en(g, Vector3(0.9, 1.1, 0.9), Vector3(0, ybloc, zt + 0.55), "beton")
	for sx in [-0.55, 0.55]:
		RemonteeKit.barre(g, Vector3(sx, yb - 0.2, zt + 0.55), Vector3(sx, H + 0.6, zt + 0.55), 0.04, "galva", 6)


# --- abords -------------------------------------------------------------------------

## Départ : tapis au point de départ, couloir d'attente entre deux filets
## bleus derrière lui, panneau, cabane du perchman à côté.
func _depart(g: Node3D, znez: float, zc: float) -> void:
	var q: Vector3 = lg.vers_gare_aval(lg.point_depart_teleski())
	var xb: float = q.x
	var sx: float = signf(xb)
	var y: float = _gy(g, xb, q.z)
	# tapis de caoutchouc vert sous les skis
	RemonteeKit.boite_en(g, Vector3(1.0, 0.04, 2.2), Vector3(xb, y + 0.01, q.z + 0.6), "tapis_vert")
	# couloir : de 1 m avant le tapis à 9 m derrière (filets orange sur piquets noirs, photos du Signal et du
	# Montet). TKD : le magasin des perches pend au-dessus de l'axe du départ ; la file attend À CÔTÉ, côté extérieur,
	# séparée du rideau des perches, et rejoint le tapis par l'avant (photos du Chardonnet ; mesures du 16/11/2026 :
	# le couloir passait sous 5 à 17 perches, à 1,2-1,6 m du sol, et autour du pied de l'arceau de la roue)
	var pc: RefCounted = ParcoursDepart.de(lg)
	var c_int: float = pc.x_int
	var c_ext: float = pc.x_ext
	var za_int: float = q.z + ParcoursDepart.Z_PORTILLON
	for cote in [c_int, c_ext]:
		var x: float = cote
		var za: float = za_int if cote == c_int else q.z - 0.5
		var zb: float = q.z + ParcoursDepart.Z_ENTREE
		var n: int = 6
		for k in range(n + 1):
			var z: float = lerpf(za, zb, float(k) / n)
			var yp: float = _gy(g, x, z)
			RemonteeKit.barre(g, Vector3(x, yp - 0.2, z), Vector3(x, yp + 1.15, z), 0.022, "acier_noir", 5)
			if k < n:
				var z2: float = lerpf(za, zb, float(k + 1) / n)
				var y2: float = _gy(g, x, z2)
				var mid: Vector3 = Vector3(x, (yp + y2) * 0.5 + 0.6, (z + z2) * 0.5)
				var pan: Transform3D = Transform3D(Basis(Vector3.RIGHT, atan2(y2 - yp, -(z2 - z))), mid)
				RemonteeKit.boite(g, Vector3(0.02, 0.85, absf(z2 - z)), pan, "filet_orange")
	# portillon de départ, en tête de la file : poteau jaune et barre, ouverte, rabattue le long du filet (fermée en travers du
	# passage, les gens la traversaient)
	var xpo: float = c_ext
	var zpo: float = za_int
	var yp2: float = _gy(g, xpo, zpo)
	RemonteeKit.cylindre(g, 0.08, 0.08, 1.0, Transform3D(Basis.IDENTITY, Vector3(xpo, yp2 + 0.5, zpo)), "mousse_jaune", 10)
	RemonteeKit.barre(g, Vector3(xpo - sx * 0.06, yp2 + 0.6, zpo), Vector3(xpo - sx * 0.10, yp2 + 0.6, zpo - 1.7), 0.03, "rouge_val", 6)
	# feu vert / rouge et coup-de-poing d'arrêt sur un poteau au bord de la trace
	var xf: float = xb - sx * 1.1
	var zf: float = q.z - 0.8
	var yf: float = _gy(g, xf, zf)
	RemonteeKit.cylindre(g, 0.05, 0.05, 1.6, Transform3D(Basis.IDENTITY, Vector3(xf, yf + 0.8, zf)), "acier_noir", 8)
	RemonteeKit.boite_en(g, Vector3(0.16, 0.34, 0.14), Vector3(xf, yf + 1.75, zf), "noir_mat")
	RemonteeKit.boite_en(g, Vector3(0.10, 0.10, 0.02), Vector3(xf, yf + 1.83, zf + 0.08), "feu_vert")
	RemonteeKit.boite_en(g, Vector3(0.10, 0.10, 0.02), Vector3(xf, yf + 1.67, zf + 0.08), "rouge_val")
	RemonteeKit.boite_en(g, Vector3(0.22, 0.22, 0.16), Vector3(xf, yf + 1.15, zf), "jaune_securite")
	RemonteeKit.cylindre(g, 0.06, 0.06, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(xf, yf + 1.15, zf + 0.09)), "rouge_val", 12)
	# panneau « départ » et logo de la station à CÔTÉ de la file, sur leur poteau (avant : à cheval sur le filet)
	var zp3: float = pc.q.z + ParcoursDepart.Z_ENTREE - 0.3
	var xp3: float = c_ext + sx * 0.95
	plaque(g, "DÉPART\n%s" % lg.nom_court(), 56, Color(0.08, 0.20, 0.55), Vector3(xp3, _gy(g, xp3, zp3) + 1.6, zp3), _gy(g, xp3, zp3))
	_logo_station(g, Vector3(xp3, _gy(g, xp3, zp3), zp3))
	# borne de contrôle des forfaits, dans la file, contre le filet extérieur
	var bo: Vector2 = pc.borne()
	Abords.borne_forfait(g, Vector3(bo.x, _gy(g, bo.x, bo.y), bo.y), 0.0)
	_cabane(g, Vector3(xb + sx * x_cabane(), 0, q.z + 2.5), sx)


## Logo de la station (LogosRemontees : fiche de la ligne, sinon du secteur) sur un panneau au-dessus de « DÉPART », face à
## la file. Le premier de la fiche est celui de la station ; le constructeur, relevé sur des télésièges, n'est pas repris.
## ESTIMÉ : aucune photo de téléski ne montre la place ni la taille.
func _logo_station(g: Node3D, pied: Vector3) -> void:
	var fiche: Array = Logos.liste("panneau", String(lg.name), lg.quartier)
	if fiche.is_empty():
		return
	var logo: String = String(fiche[0][0])
	var t: Vector3 = Vector3(0.80, 0.42, 0.03)
	var c: Vector3 = pied + Vector3(0, 2.25, 0)
	var l: float = Logos.largeur_dans(logo, 0.70, t.x - 0.08, t.y - 0.08)
	if l <= 0.0:
		return
	RemonteeKit.boite_en(g, t, c, "peinture_anthracite" if logo.ends_with("_blanc") else "blanc_plaque")
	RemonteeKit.barre(g, pied + Vector3(0, 0, -t.z), c + Vector3(0, t.y * 0.5, -t.z), 0.03, "peinture_gris", 6)
	Logos.poser_groupe(g, [[logo, c + Vector3(0, 0, t.z * 0.5), Vector3.BACK, l]])


## Arrivée : fanions de l'aire de lâcher et panneau « lâchez la perche ».
func _arrivee(g: Node3D, zc: float) -> void:
	var L: float = lg.longueur_h()
	var xb: float = lg._x_brin(true)
	var z: float = -L - lg.x_debarquement() + 2.5
	for k in range(3):
		var zz: float = z + 3.0 * k
		var x: float = xb + signf(xb) * 1.4
		var yp: float = _gy(g, x, zz)
		RemonteeKit.barre(g, Vector3(x, yp - 0.2, zz), Vector3(x, yp + 1.6, zz), 0.022, "jaune_securite", 5)
		RemonteeKit.boite_en(g, Vector3(0.02, 0.30, 0.42), Vector3(x, yp + 1.4, zz - 0.21), "rouge_val")
	# (« lâchez ici », flèche de dégagement, arrêt d'urgence : PanneauxRemontees)
	_cabane(g, Vector3(-signf(xb) * (lg.voie * 0.5 + 3.0), 0, zc + 3.0), -signf(xb))
	_rail_lacher(g)


## Rail de décrochage (LigneRemontee.point_rail_lacher) : tube galvanisé sous le chemin de la rondelle, du point de
## lâcher (hanches du skieur) à la place de la rondelle au repos, bout d'entrée relevé vers le haut ; deux consoles
## jusqu'à deux poteaux plantés à l'extérieur du couloir (le skieur qui lâche passe sous le câble, pas à côté).
func _rail_lacher(g: Node3D) -> void:
	if not lg.rail_lacher():
		return
	var y0: Vector3 = Vector3(0, g.position.y, 0)
	var r_tube: float = 0.035
	var dessous: Vector3 = Vector3(0, 0.05 + r_tube, 0)          # (la rondelle, Ø ~0,1 m, posée dessus)
	var pts: PackedVector3Array = PackedVector3Array()
	var a: Vector3 = lg.point_rail_lacher(0.0) - y0 - dessous
	var b: Vector3 = lg.point_rail_lacher(1.0) - y0 - dessous
	var dir: Vector3 = (b - a).normalized()
	pts.append(a - dir * 0.25 + Vector3(0, 0.10, 0))      # (bout d'entrée relevé : rien ne s'y accroche)
	for k in range(9):
		pts.append(a.lerp(b, k / 8.0))
	pts.append(b + dir * 0.20)
	RemonteeKit.tube(g, pts, r_tube, "galva_pylone", 8)
	var sx: float = signf(lg._x_brin(true))
	for k2 in [0.45, 1.0]:
		var q: Vector3 = a.lerp(b, k2)
		var xp: float = q.x + sx * 0.75
		var yp: float = _gy(g, xp, q.z)
		RemonteeKit.barre(g, q, Vector3(xp, q.y, q.z), 0.025, "galva_pylone", 6)
		RemonteeKit.barre(g, Vector3(xp, yp - 0.3, q.z), Vector3(xp, q.y + 0.05, q.z), 0.04, "galva_pylone", 8)


## Panneau : plaque blanche opaque cernée de rouge, texte des deux côtés (lisible de face comme de dos), face vers
## +Z ; poteau gris jusqu'à `y_pied` s'il est donné. Le texte seul, sans plaque, flottait et paraissait transparent
## (retour d'utilisateur, 16/12/2026 : panneau « lâchez la perche » transparent).
static func plaque(g: Node3D, texte: String, taille: int, coul: Color, pos: Vector3, y_pied: float = NAN) -> void:
	var av: MeshInstance3D = RemonteeKit.texte_fige(g, texte, taille, 0.004, coul)
	av.position = pos
	var bb: AABB = av.mesh.get_aabb()
	var t: Vector3 = Vector3(bb.size.x + 0.18, bb.size.y + 0.14, 0.03)
	var zc: float = pos.z + bb.position.z - 0.004 - t.z * 0.5
	var c: Vector3 = Vector3(pos.x + bb.get_center().x, pos.y + bb.get_center().y, zc)
	RemonteeKit.boite_en(g, t, c, "blanc_plaque")
	RemonteeKit.boite_en(g, Vector3(t.x + 0.06, t.y + 0.06, t.z * 0.6), c, "rouge_val")
	var ar: MeshInstance3D = RemonteeKit.texte_fige(g, texte, taille, 0.004, coul)
	ar.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x + bb.get_center().x, pos.y, zc - t.z * 0.5 - 0.004 + bb.position.z))
	if not is_nan(y_pied):
		RemonteeKit.barre(g, Vector3(c.x, y_pied, zc), Vector3(c.x, c.y - t.y * 0.5, zc), 0.035, "peinture_gris", 6)


## Cabane du perchman : planches vertes, grandes vitres, toit d'un pan. Montaval (photos du Signal et du
## Montet) : chalet de pierre jusqu'aux allèges, bardage de mélèze, toit à deux pans couvert de neige.
const Cabanes: GDScript = preload("res://scripts/cabanes_remontees.gd")
const Abords: GDScript = preload("res://scripts/abords_remontees.gd")
func _cabane(g: Node3D, c: Vector3, cote: float) -> void:
	var y: float = _gy(g, c.x, c.z)
	var t: Vector3 = Vector3(2.0, 2.3, 2.4)
	var b: Vector3 = Vector3(c.x, y, c.z)
	if not montaval() and Cabanes.hors_tignes():
		Cabanes.teleski(lg, g, b, t, cote, g.name == "GareAval")
		return
	if montaval() or tkd():
		_chalet(g, b, t, cote)
		return
	RemonteeKit.boite_en(g, Vector3(t.x + 0.2, 0.3, t.z + 0.2), b + Vector3(0, 0.0, 0), "beton")
	RemonteeKit.boite_en(g, t, b + Vector3(0, t.y * 0.5 + 0.15, 0), "bois_vert")
	# vitres côté trace et vers l'amont
	RemonteeKit.boite_en(g, Vector3(0.04, 0.9, 1.6), b + Vector3(-cote * (t.x * 0.5 + 0.01), 1.55, 0), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(1.3, 0.9, 0.04), b + Vector3(0, 1.55, -(t.z * 0.5 + 0.01)), "vitrage_sombre")
	RemonteeKit.boite_en(g, Vector3(0.8, 1.9, 0.04), b + Vector3(0, 1.1, t.z * 0.5 + 0.01), "peinture_anthracite")
	var toit: Transform3D = Transform3D(Basis(Vector3.BACK, cote * 0.12), b + Vector3(0, t.y + 0.3, 0))
	RemonteeKit.boite(g, Vector3(t.x + 0.6, 0.10, t.z + 0.6), toit, "toit_noir")


## Écart latéral de la cabane du perchman à l'axe du départ (TKD : au-delà de la file d'attente décalée).
func x_cabane() -> float:
	return decale_file(lg) + 3.3


func xb0_bois() -> float:
	return lg._x_brin(true) + signf(lg._x_brin(true)) * 0.49


## Emprises à protéger d'une collision (centres, tailles) dans le repère de
## la ligne : mât ou jambes, cabane.
func collisions(aval: bool) -> Array:
	var L: float = lg.longueur_h()
	var zc: float = lg.l_gare if aval else -L - lg.l_gare
	var R: float = lg.voie * 0.5
	var H: float = lg.H_CABLE_GARE
	var r: Array = []
	var y0: float = lg.terrain(0.0 if aval else L)
	if tkd() and aval:
		var cx: float = lg.x_poulie(true)                     # poteaux des deux portiques, pied de l'escalier
		for zp in Z_PORTIQUES:
			var ys3: float = _sol_g(cx, zp)
			r.append([Vector3(L_PASSERELLE + 0.2, H - ys3 + y0, 0.3), Vector3(cx, (ys3 + y0 + H) * 0.5, zp)])
		r.append_array(_collisions_escalier(y0, zc))
		var pos: Array = DepartTeleski.poteaux(lg, zc)
		for po in pos:
			var yp5: float = _sol_g(po.x, po.y)
			r.append([Vector3(0.26, 3.0, 0.28), Vector3(po.x, yp5 + 1.5, po.y)])
		var xb5: float = xb0_bois()
		var zm5: float = (pos[0].y + pos[1].y) * 0.5
		r.append([Vector3(0.08, 0.9, pos[1].y - pos[0].y), Vector3(xb5, _sol_g(xb5, zm5) + 0.42, zm5)])
	elif lg.famille != "perche_debrayable" and montaval():
		var pts3: Array = [Vector2(-(R + 0.9), zc + 1.2), Vector2(R + 0.9, zc + 1.2), Vector2(0.0, zc - 1.4)] if aval \
			else [Vector2(0.0, zc - Z_COLONNES_ARRIVEE), Vector2(0.0, zc + Z_COLONNES_ARRIVEE)]
		for p3 in pts3:
			var ys4: float = _sol_g(p3.x, p3.y)
			r.append([Vector3(0.75, 2.4, 0.75), Vector3(p3.x, ys4 + 1.2, p3.y)])
	elif retour_photo(aval) or (not aval and tkd() and lg.tkd_dessin_2026() and not lsp()):
		for e2 in RetourTeleski.boites(self, zc):
			r.append(e2)
	elif lg.famille == "perche_debrayable":
		var ys: float = _sol_g(0.0, zc)
		var lt: float = 0.84                            # mât de l'arrivée (le départ : poteaux de la charpente, plus haut)
		var Ha: float = H + lg.dz_arrivee_tkd()
		r.append([Vector3(lt, Ha - ys + y0, lt), Vector3(0, (ys + y0 + Ha) * 0.5, zc)])
	else:
		for sx in [-1.0, 1.0]:
			var ys2: float = _sol_g(sx * (R + 0.9), zc)
			r.append([Vector3(0.62, 2.4, 0.62), Vector3(sx * (R + 0.9), ys2 + 1.2, zc)])
	var c: Vector3
	var xb: float = lg._x_brin(true)
	if aval:
		var q: Vector3 = lg.vers_gare_aval(lg.point_depart_teleski())
		c = Vector3(q.x + signf(q.x) * x_cabane(), 0, q.z + 2.5)
	else:
		c = Vector3(-signf(xb) * (lg.voie * 0.5 + 3.0), 0, zc + 3.0)
	var yc: float = _sol_g(c.x, c.z)
	r.append([Vector3(2.0, 2.6, 2.4), Vector3(c.x, yc + 1.3, c.z)])
	# (gare aval tournée : boîtes posées dans le repère de la ligne)
	if aval and lg.rot_aval != 0.0:
		for e in r:
			e[1] = lg.vers_ligne_aval(e[1])
	return r
